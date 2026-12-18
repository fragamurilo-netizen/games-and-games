import * as T from 'three/webgpu';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { WORLD, LANDMARKS, PAVING_POINTS, PAVING_HALF_WIDTH, pavedPathAt, clamp, smooth, terrainHeight, coastDistance, bathymetryAt, dayAt, sampleWave, waveAt, seededRandom } from './world.js';

const color = n => new T.Color(n);
const mat = (c, roughness = 0.85) => new T.MeshStandardMaterial({ color: c, roughness, flatShading: true });
function mesh(geometry, material, parent, x=0,y=0,z=0) { const m = new T.Mesh(geometry, material); m.position.set(x,y,z); m.castShadow = true; m.receiveShadow = true; parent.add(m); return m; }
function box(parent, material, x,y,z,w,h,d) { return mesh(new T.BoxGeometry(w,h,d),material,parent,x,y,z); }
function cone(parent, material,x,y,z,r,h,segments=8) { return mesh(new T.ConeGeometry(r,h,segments),material,parent,x,y,z); }
export async function createScene(canvas, forceWebGL = false) {
  const renderer = new T.WebGPURenderer({ canvas, antialias: true, forceWebGL });
  renderer.setPixelRatio(Math.min(devicePixelRatio, 1.5));
  renderer.setSize(innerWidth, innerHeight);
  await renderer.init();
  renderer.toneMapping = T.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.12;
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFShadowMap;
  const backend = renderer.backend.isWebGPUBackend ? 'WebGPU' : 'WebGL2 (compatibilidade)';
  const scene = new T.Scene(); scene.background = color('#9fd8de'); scene.fog = new T.FogExp2('#a6d5d6', 0.0023);
  const camera = new T.PerspectiveCamera(54, innerWidth/innerHeight, 0.1, 1200);
  camera.position.set(64,47,-95);
  const skyLight=new T.HemisphereLight('#cff1f7','#847556',2.5);scene.add(skyLight);
  const sun = new T.DirectionalLight('#fff2ce',3.5); sun.position.set(-70,105,-55); sun.castShadow=true;
  sun.shadow.mapSize.set(1024,1024); Object.assign(sun.shadow.camera,{left:-90,right:90,top:110,bottom:-80,near:1,far:270}); sun.shadow.bias=-0.001; scene.add(sun);
  const sunDisc=new T.Mesh(new T.SphereGeometry(13,22,12),new T.MeshBasicMaterial({color:'#fff4c4',fog:false}));
  const moonDisc=new T.Mesh(new T.SphereGeometry(8,16,10),new T.MeshBasicMaterial({color:'#dae9e6',fog:false}));
  scene.add(sunDisc,moonDisc);
  const skyDay=color('#a4d5dd'),skyNight=color('#16283f'),skyDusk=color('#d6a289'),sunDusk=color('#ffc09a'),sunDay=color('#fff2ce');
  const skyLightDay=color('#cff1f7'),skyLightNight=color('#8fb4e1'),fogDay=color('#a6d5d6'),fogNight=color('#243744');
  const cloudDay=color('#e9f0df'),cloudNight=color('#415776');
  let lastLighting=-Infinity, lastOffset=NaN;
  function lightAt(time,offset){
    if(time>=lastLighting && time-lastLighting<.14 && offset===lastOffset)return;
    lastLighting=time;lastOffset=offset;
    const d=dayAt(time,offset),h=Math.sin(d.solarAngle), daylight=smooth(-.18,.44,h), twilight=smooth(-.22,.015,h)*(1-smooth(.04,.43,h));
    scene.background.copy(skyNight).lerp(skyDay,daylight).lerp(skyDusk,twilight*.68);
    scene.fog.color.copy(fogNight).lerp(fogDay,daylight).lerp(skyDusk,twilight*.26);
    skyLight.color.copy(skyLightNight).lerp(skyLightDay,daylight);skyLight.intensity=.84+1.51*daylight;
    sun.color.copy(sunDusk).lerp(sunDay,daylight);sun.intensity=3.3*smooth(-.02,.46,h)+.12;
    sun.position.set(-Math.cos(d.solarAngle)*112,Math.max(11,h*109),-47);
    sun.castShadow=h>.08;
    sunDisc.position.set(-Math.cos(d.solarAngle)*398,h*388,-212);sunDisc.visible=h>-.015;
    moonDisc.position.set(Math.cos(d.solarAngle)*348,-h*315-7,233);moonDisc.visible=h<-.02;
    cloudMat.color.copy(cloudNight).lerp(cloudDay,daylight);
    nightBeacon.visible=daylight<.3;
    coastLamp.visible=daylight<.51; coastLamp.intensity=24*(1-daylight);
    coastGlow.visible=coastLamp.visible;
  }
  const landGeo = new T.PlaneGeometry(320,340,128,136); landGeo.rotateX(-Math.PI/2); landGeo.translate(0,0,100);
  const lp=landGeo.attributes.position, lcols=[];
  const sand=color('#e4c997'), wetsand=color('#a69673'), grass=color('#657851'), rock=color('#818274'), lush=color('#405e49');
  for(let i=0;i<lp.count;i++) {
    const x=lp.getX(i), z=lp.getZ(i), h=terrainHeight(x,z), dist=coastDistance(x,z); lp.setY(i,h);
    const variation=(Math.sin(x*.35+z*.19)*Math.sin(z*.42+x*.07))*.025;
    let c=sand.clone().lerp(wetsand,1-smooth(-4,6,dist)); if(dist>12) c.lerp(grass,clamp((dist-12)/9,0,1)); if(h>14)c.lerp(lush,.28); if(h>28)c.lerp(rock,clamp((h-28)/14,0,0.85)); c.offsetHSL(variation,0,variation); lcols.push(c.r,c.g,c.b);
  }
  landGeo.setAttribute('color',new T.Float32BufferAttribute(lcols,3)); landGeo.computeVertexNormals();
  mesh(landGeo,new T.MeshStandardMaterial({vertexColors:true,roughness:1,flatShading:false}),scene);
  // The visible lane and surface classification share one list of center-line points.
  const pavingMat=mat('#a59879');
  const dirtLane=(a,b)=>{
    const dx=b.x-a.x,dz=b.z-a.z,dist=Math.hypot(dx,dz),geo=new T.PlaneGeometry(PAVING_HALF_WIDTH*2,dist+.18,3,Math.ceil(dist/.55));
    geo.rotateX(-Math.PI/2);geo.rotateY(Math.atan2(dx,dz));geo.translate((a.x+b.x)/2,0,(a.z+b.z)/2);
    const p=geo.attributes.position; for(let i=0;i<p.count;i++)p.setY(i,terrainHeight(p.getX(i),p.getZ(i))+.055);
    geo.computeVertexNormals();const m=mesh(geo,pavingMat,scene);m.castShadow=false;m.userData.dynamic=true;
  };
  for(let i=1;i<PAVING_POINTS.length;i++)dirtLane(PAVING_POINTS[i-1],PAVING_POINTS[i]);
  for(const point of PAVING_POINTS){
    const g=new T.CircleGeometry(PAVING_HALF_WIDTH,18);g.rotateX(-Math.PI/2);g.translate(point.x,0,point.z);
    const p=g.attributes.position;for(let i=0;i<p.count;i++)p.setY(i,terrainHeight(p.getX(i),p.getZ(i))+.066);
    g.computeVertexNormals();const cap=mesh(g,pavingMat,scene);cap.castShadow=false;cap.userData.dynamic=true;
  }
  const distantMat = new T.MeshStandardMaterial({color:'#28687e',roughness:.46,metalness:.06});
  for(const [wide,long,x,z] of [[1400,704,0,-548],[1400,786,0,507],[500,310,-450,-41],[500,310,450,-41]]){
    const waterRing=mesh(new T.PlaneGeometry(wide,long),distantMat,scene,x,-.066,z);
    waterRing.rotation.x=-Math.PI/2;waterRing.castShadow=false; waterRing.userData.dynamic=true;
  }
  // Vertex heights and normal vectors are updated from the same model as the board.
  // A hidden render grid never updates. Both profiles use the same bathymetry/gameplay.
  const waterMat = new T.MeshPhysicalMaterial({vertexColors:true, roughness:.27,metalness:.06,clearcoat:.55,clearcoatRoughness:.18,transparent:true,depthWrite:false});
  const makeWater=(nx,nz)=>{
    const geo=new T.PlaneGeometry(400,310,nx,nz);
    geo.rotateX(-Math.PI/2); geo.translate(0,0,-41);
    const p=geo.attributes.position,n=geo.attributes.normal,rgba=new Float32Array(p.count*4), bed=[];
    p.setUsage(T.DynamicDrawUsage); n.setUsage(T.DynamicDrawUsage);
    const colors=new T.BufferAttribute(rgba,4).setUsage(T.DynamicDrawUsage);geo.setAttribute('color',colors);
    for(let i=0;i<p.count;i++){
      const x=p.getX(i),z=p.getZ(i);
      bed.push({ ...bathymetryAt(x,z), x, z, edge:smooth(0,27,Math.min(200-Math.abs(x),155-Math.abs(z+41))) });
    }
    const object=mesh(geo,waterMat,scene);object.castShadow=false; object.renderOrder=1; object.frustumCulled=false; object.visible=false;object.userData.dynamic=true;
    return{object,p,n,colors,rgba,bed};
  };
  const water = { alto:makeWater(144,126),leve:makeWater(89,81) };
  const deep=color('#1d6078'),teal=color('#249f9a'),shallow=color('#55bbad'),foam=color('#f0f4e0'),edgeColor=color('#28687e');
  const swatch=new T.Color(),ws={};
  function drawWater(quality,time){
    const {p,n,colors,rgba,bed}=water[quality];
    for(let i=0;i<p.count;i++){
      const d=bed[i], w=sampleWave(ws,d.x,d.z,time,d), edge=d.edge;
      p.setY(i,(w.height+.065)*edge-.065);
      n.setXYZ(i,w.nx*edge,1+(w.ny-1)*edge,w.nz*edge);
      const a=smooth(.3,3.3,w.depth);
      swatch.copy(shallow).lerp(teal,a).lerp(deep,smooth(3.1,11,w.depth)).lerp(foam,w.foam*.82).lerp(edgeColor,1-edge);
      const dim=1+.027*Math.sin(d.x*.5+d.z*.19+time*.9)+w.slopeZ*.18;
      rgba[i*4]=swatch.r*dim;rgba[i*4+1]=swatch.g*dim;rgba[i*4+2]=swatch.b*dim;
      rgba[i*4+3]=w.height < d.ground-.03 ? 0 : Math.max(w.foam*.93,.24+.73*smooth(.02,3.3,w.depth))*smooth(.004,.11,w.depth);
    }
    p.needsUpdate=true;n.needsUpdate=true;colors.needsUpdate=true;
  }
  water.alto.object.visible=true;
  // Instanced pebbles and trees share geometry. Biome placements are deterministic.
  const rnd=seededRandom(931), solid=[];
  const access=(x,z)=>pavedPathAt(x,z)||(x>-4&&x<4&&z<14)||(x>-33&&x<-21&&z>22&&z<37)||(x>16&&x<24&&z>10&&z<21)||(x>-69&&x<-61&&z>63&&z<69)||[[9,8],[31,12],[40,23]].some(([a,b])=>Math.hypot(x-a,z-b)<2.1);
  const addSolid=(x,z,r)=>solid.push({x,z,r});
  const solidAt=(x,z)=>solid.some(p=>(x-p.x)**2+(z-p.z)**2<(p.r+.15)**2);
  const rocks=[]; for(let i=0;i<230;i++){const x=(rnd()-.5)*230,z=rnd()*220;const d=coastDistance(x,z);if(d>0&&d<17){const size=.25+rnd()*1.8;if(!access(x,z)){rocks.push({x,z,y:terrainHeight(x,z),s:size});if(size>.51)addSolid(x,z,size*.78);}}}
  const rockMesh=new T.InstancedMesh(new T.DodecahedronGeometry(1,0),mat('#899183'),rocks.length), dummy=new T.Object3D();
  rocks.forEach((p,i)=>{dummy.position.set(p.x,p.y+p.s*.35,p.z);dummy.rotation.set(rnd(),rnd()*6,rnd());dummy.scale.set(p.s,p.s*.65,p.s*.8);dummy.updateMatrix();rockMesh.setMatrixAt(i,dummy.matrix);}); rockMesh.castShadow=true; scene.add(rockMesh);
  const trunkMat=mat('#76644a'),leafMat=mat('#3e6852'),frondGeo=new T.ConeGeometry(.65,5,3);
  const trunkGeo=new T.CylinderGeometry(.15,.29,5.4,6);
  for(let i=0;i<48;i++){const x=(rnd()-.5)*200,z=rnd()*215;const d=coastDistance(x,z);if(d<15||d>62||access(x,z)||Math.abs(x)<9&&z<45)continue;
    const root=new T.Group();root.position.set(x,terrainHeight(x,z),z);root.rotation.z=(rnd()-.5)*.2;scene.add(root);
    mesh(trunkGeo,trunkMat,root,0,2.7,0);addSolid(x,z,.32);
    for(let j=0;j<6;j++){const a=j*Math.PI/3;const leaf=mesh(frondGeo,leafMat,root,Math.sin(a)*1.6,5.25,Math.cos(a)*1.6);leaf.rotation.set(Math.cos(a)*1.16,0,-Math.sin(a)*1.16);}
  }
  // Rounded hill vegetation gives a readable island silhouette, without millions of leaves.
  const treeMat=mat('#385a48'); for(let i=0;i<100;i++){const x=(rnd()-.5)*170,z=25+rnd()*175,d=coastDistance(x,z);if(d<35||access(x,z))continue; const y=terrainHeight(x,z);const r=2+rnd()*2.8,t=mesh(new T.IcosahedronGeometry(r,1),treeMat,scene,x,y+2.5,z);t.scale.y=1.25;addSolid(x,z,r*.54);}
  const chalk=mat('#e8dfc4'),red=mat('#b75945'),wood=mat('#6f5341'),dark=mat('#1b4147'),yellow=mat('#e7b65c');
  const farol=LANDMARKS.find(l=>l.kind==='lighthouse'),fy=terrainHeight(farol.x,farol.z);addSolid(farol.x,farol.z,2.8);
  mesh(new T.CylinderGeometry(2,3,13,12),chalk,scene,farol.x,fy+6.5,farol.z);
  mesh(new T.CylinderGeometry(2.15,2.35,2.2,12),red,scene,farol.x,fy+9.7,farol.z);
  mesh(new T.CylinderGeometry(2.65,2.65,.5,12),dark,scene,farol.x,fy+13,farol.z);
  mesh(new T.CylinderGeometry(1.4,1.4,2,10),mat('#9abdc0',.18),scene,farol.x,fy+14,farol.z);cone(scene,red,farol.x,fy+15.8,farol.z,2.5,1.8);
  const nightBeacon=new T.Mesh(new T.CylinderGeometry(1.12,1.12,1.04,10),new T.MeshBasicMaterial({color:'#ffde9d'}));
  nightBeacon.position.set(farol.x,fy+14.2,farol.z);nightBeacon.scale.set(1.27,1,1.27);scene.add(nightBeacon);
  const coastLamp=new T.PointLight('#ffcf8b',0,18,1.7);
  coastLamp.position.set(15,terrainHeight(15,13)+3.6,13);scene.add(coastLamp);
  const post=mesh(new T.CylinderGeometry(.07,.12,3.5,6),wood,scene,15,coastLamp.position.y-1.82,13);
  const coastGlow=new T.Mesh(new T.SphereGeometry(.19,8,6),new T.MeshBasicMaterial({color:'#ffe0a9'}));
  coastGlow.position.copy(coastLamp.position);scene.add(coastGlow);
  const hut=new T.Group();hut.position.set(21,terrainHeight(21,18),18);hut.rotation.y=-.2;scene.add(hut);addSolid(21,18,2);
  box(hut,wood,0,1.7,0,6,3.4,4);box(hut,dark,0,2,-2.05,4.8,1.9,.1);const roof=box(hut,red,0,3.7,0,7,.35,5.5);roof.rotation.z=.07;
  box(hut,chalk,0,.5,-3,7,.15,2.5);
  for(const x of [-2.8,2.8])box(hut,wood,x,1.8,-4,.17,3.6,.17);
  const shade=box(hut,yellow,0,3.3,-3,6.7,.1,3.8);shade.rotation.x=.1;
  for(let i=0;i<4;i++){const b=mesh(new T.CapsuleGeometry(.33,2.1,3,6),mat(['#d66a4e','#e8c674','#537c83','#e8e1cf'][i]),hut,-2+i*1.2,1.2,-2.6);b.scale.z=.22;b.rotation.z=-.15;}
  // Lineup buoys are visible targets, not collision obstacles.
  const buoys=[];for(const x of [-16,16]){const g=new T.Group();g.userData.dynamic=true;g.position.set(x,0,-66);mesh(new T.SphereGeometry(.65,10,8),yellow,g,0,0,0);mesh(new T.CylinderGeometry(.06,.06,2.3,5),wood,g,0,.7,0);const flag=mesh(new T.PlaneGeometry(1,.6),red,g,.5,1.6,0);flag.material.side=T.DoubleSide;scene.add(g);buoys.push(g);}
  const clouds=[]; const cloudMat=new T.MeshBasicMaterial({color:'#e9f0df',transparent:true,opacity:.6}); for(let i=0;i<12;i++){const g=new T.Group();g.userData.dynamic=true;g.position.set((rnd()-.5)*650,70+rnd()*60,100+rnd()*200);g.userData.worldX=g.position.x;for(let j=0;j<3;j++){const c=mesh(new T.SphereGeometry(9,10,6),cloudMat,g,j*10,0,0);c.scale.set(2,0.25,1);c.castShadow=false;}scene.add(g);clouds.push(g);}
  // Bake static props by material: one draw call per material, not per leaf/tree.
  scene.updateMatrixWorld(true);const batches=new Map(),remove=[];
  scene.traverse(o=>{if(!o.isMesh||o.isInstancedMesh||o.geometry===landGeo||o===sunDisc||o===moonDisc||o===nightBeacon||o===coastGlow)return;let p=o,dynamic=false;while(p){if(p.userData.dynamic)dynamic=true;p=p.parent;}if(dynamic)return;const key=o.material.uuid;if(!batches.has(key))batches.set(key,{material:o.material,geometries:[]});batches.get(key).geometries.push(o.geometry.clone().applyMatrix4(o.matrixWorld));remove.push(o);});
  remove.forEach(o=>o.removeFromParent());for(const b of batches.values()){const geometry=mergeGeometries(b.geometries,false);if(geometry)mesh(geometry,b.material,scene);b.geometries.forEach(g=>g.dispose());}
  const rider=createRider();scene.add(rider.root);
  let wide=false,quality='alto',tick=0,lastWater=-Infinity;let lastX=0,lastZ=7,lastRevision=0;const target=new T.Vector3(), wanted=new T.Vector3(), look=new T.Vector3();
  function update(s,dt,menu=false){
    tick++;
    lightAt(s.time,s.dayOffset);
    if(s.time-lastWater >= (quality==='alto'?1/40:1/24)-.001 || s.time<lastWater){
      drawWater(quality,s.time);lastWater=s.time;
    }
    buoys.forEach(g=>{g.position.y=waveAt(g.position.x,g.position.z,s.time).height+.25;g.rotation.z=Math.sin(s.time*1.5)*.08;});
    clouds.forEach((g,i)=>g.position.x=((s.time*(.4+i*.03)+g.userData.worldX+400)%800)-400);
    rider.update(s);
    if(menu){wanted.set(57,36,-82);look.set(0,6,36);}else{
      const dist=wide?25:s.mode==='walk'?11:14, height=wide?14:s.mode==='walk'?6:7;
      wanted.set(s.x-Math.sin(s.yaw)*dist,s.y+height,s.z-Math.cos(s.yaw)*dist);
      wanted.y=Math.max(wanted.y,terrainHeight(wanted.x,wanted.z)+3.5);
      look.set(s.x+Math.sin(s.yaw)*6,s.y+1,s.z+Math.cos(s.yaw)*6);
    }
    if(!menu&&(s.motionRevision!==lastRevision||Math.hypot(s.x-lastX,s.z-lastZ)>15)){camera.position.copy(wanted);target.copy(look);}else{camera.position.lerp(wanted,1-Math.exp(-dt*3));target.lerp(look,1-Math.exp(-dt*6));}lastX=s.x;lastZ=s.z;lastRevision=s.motionRevision;camera.lookAt(target);
    renderer.render(scene,camera);
  }
  function resize(){camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix();renderer.setSize(innerWidth,innerHeight);}
  function setQuality(q){if(!water[q])return;water[quality].object.visible=false;quality=q;drawWater(q,Number.isFinite(lastWater)?lastWater:0);water[q].object.visible=true;renderer.setPixelRatio(Math.min(devicePixelRatio,q==='alto'?1.5:1));renderer.shadowMap.enabled=q==='alto';resize();}
  addEventListener('resize',resize);
  return{renderer,scene,camera,backend,solidAt,update,resize,setQuality,toggleCamera(){wide=!wide;return wide;},getStats(){return{backend,drawCalls:renderer.info.render.calls,triangles:renderer.info.render.triangles,quality,frames:tick,waterVertices:water[quality].p.count};}};
}
function createRider(){
 const root=new T.Group(),boardRoot=new T.Group(),body=new T.Group();root.add(boardRoot,body);
 const boardMat=mat('#efe4c6',.4),stripe=mat('#db7152'),skin=mat('#9f704e'),shirt=mat('#234b57'),shorts=mat('#d16f45'),hair=mat('#312f29');
 const board=mesh(new T.CapsuleGeometry(.42,2,4,10),boardMat,boardRoot);board.rotation.x=Math.PI/2;board.scale.z=.18;
 box(boardRoot,stripe,0,.09,0,.09,.02,2.55);const fin=box(boardRoot,mat('#28494d'),0,-.25,-.85,.05,.4,.3);fin.rotation.x=-.25;
 const torso=box(body,shirt,0,1,0,.55,.72,.32),head=mesh(new T.SphereGeometry(.23,12,10),skin,body,0,1.62,0);mesh(new T.SphereGeometry(.24,12,8),hair,body,0,1.72,-.04).scale.y=.55;
 const hips=box(body,shorts,0,.58,0,.52,.25,.34);
 const limbs=[];for(const side of[-1,1]){const leg=box(body,skin,side*.18,.25,0,.15,.52,.18);const arm=box(body,skin,side*.36,1,0,.13,.6,.14);limbs.push({leg,arm,side});}
 return{root,update(s){root.position.set(s.x,s.y+.14,s.z);root.rotation.y=s.yaw;boardRoot.visible=!['wipeout','bike','skate'].includes(s.mode);body.visible=s.mode!=='wipeout';
   if(s.mode==='walk'){body.rotation.set(0,0,0);body.position.set(0,0,0);boardRoot.position.set(.65,.9,0);boardRoot.rotation.set(0,0,Math.PI/2);limbs.forEach(l=>{l.arm.rotation.z=0;l.leg.rotation.x=Math.sin(s.time*8)*Math.min(Math.abs(s.speed)/6,.6)*l.side;l.arm.rotation.x=-l.leg.rotation.x;});}
   else if(s.mode==='bike'||s.mode==='skate'){
     const bike=s.mode==='bike';body.position.set(0,bike?.41:.08,0);body.rotation.set(bike?.23:.10,0,s.roll||0);
     limbs.forEach(l=>{l.leg.rotation.x=bike?Math.sin(s.time*9+l.side*1.57)*Math.min(Math.abs(s.speed)*.14,.62):l.side*.34;l.arm.rotation.x=bike?-1.35:-.52;l.arm.rotation.z=bike?0:-l.side*.55;});
   }
   else if(s.mode==='paddle'){boardRoot.position.set(0,0,0);boardRoot.rotation.set(s.pitch,0,s.roll);body.position.set(0,.27,.25);body.rotation.set(Math.PI/2,0,0);limbs.forEach(l=>{l.arm.rotation.z=0;l.leg.rotation.x=0;l.arm.rotation.x=Math.sin(s.time*6+l.side)*Math.min(s.speed/3,1)*1.1;});}
   else{boardRoot.position.set(0,0,0);boardRoot.rotation.set(s.pitch,0,s.roll);body.position.set(0,.1,0);body.rotation.set(s.pitch*.45,.45,s.roll*.95);limbs.forEach(l=>{l.leg.rotation.x=l.side*.24;l.arm.rotation.z=l.side*-.8;l.arm.rotation.x=-.3;});}
 }};
}

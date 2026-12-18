import * as T from 'three/webgpu';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { WORLD, SWELL, LANDMARKS, clamp, terrainHeight, coastDistance, waveAt, seededRandom } from './world.js';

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
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFSoftShadowMap;
  const backend = renderer.backend.isWebGPUBackend ? 'WebGPU' : 'WebGL2 (compatibilidade)';
  const scene = new T.Scene(); scene.background = color('#9fd8de'); scene.fog = new T.FogExp2('#a6d5d6', 0.0023);
  const camera = new T.PerspectiveCamera(54, innerWidth/innerHeight, 0.1, 1200);
  camera.position.set(64,47,-95);
  scene.add(new T.HemisphereLight('#cff1f7','#847556',2.5));
  const sun = new T.DirectionalLight('#fff2ce',3.5); sun.position.set(-70,105,-55); sun.castShadow=true;
  sun.shadow.mapSize.set(1024,1024); Object.assign(sun.shadow.camera,{left:-90,right:90,top:110,bottom:-80,near:1,far:270}); sun.shadow.bias=-0.001; scene.add(sun);
  const landGeo = new T.PlaneGeometry(320,340,128,136); landGeo.rotateX(-Math.PI/2); landGeo.translate(0,0,100);
  const lp=landGeo.attributes.position, lcols=[];
  const sand=color('#dec795'), grass=color('#657851'), rock=color('#818274'), lush=color('#405e49');
  for(let i=0;i<lp.count;i++) {
    const x=lp.getX(i), z=lp.getZ(i), h=terrainHeight(x,z), dist=coastDistance(x,z); lp.setY(i,h);
    const variation=(Math.sin(x*.35+z*.19)*Math.sin(z*.42+x*.07))*.025;
    let c=sand.clone(); if(dist>12) c.lerp(grass,clamp((dist-12)/9,0,1)); if(h>14)c.lerp(lush,.28); if(h>28)c.lerp(rock,clamp((h-28)/14,0,0.85)); c.offsetHSL(variation,0,variation); lcols.push(c.r,c.g,c.b);
  }
  landGeo.setAttribute('color',new T.Float32BufferAttribute(lcols,3)); landGeo.computeVertexNormals();
  mesh(landGeo,new T.MeshStandardMaterial({vertexColors:true,roughness:1,flatShading:false}),scene);
  const distantWater=mesh(new T.PlaneGeometry(1800,1800),new T.MeshStandardMaterial({color:'#276978',roughness:0.47,metalness:.12}),scene,0,-1.6,0); distantWater.rotation.x=-Math.PI/2; distantWater.castShadow=false;
  const seaGeo=new T.PlaneGeometry(430,360,96,84); seaGeo.rotateX(-Math.PI/2); seaGeo.translate(0,0,-55);
  const sp=seaGeo.attributes.position, seaColors=new Float32Array(sp.count*3); seaGeo.setAttribute('color',new T.BufferAttribute(seaColors,3));
  const ocean=mesh(seaGeo,new T.MeshStandardMaterial({vertexColors:true,roughness:.3,metalness:.12,flatShading:false}),scene); ocean.castShadow=false;
  const teal=color('#36b9ad'), blue=color('#23768b'), foam=color('#cce9dc');
  const depthData=[]; for(let i=0;i<sp.count;i++) { const x=sp.getX(i),z=sp.getZ(i); depthData.push({x,z,ground:terrainHeight(x,z),base:blue.clone().lerp(teal,clamp(1+terrainHeight(x,z)/12,0,1))}); }
  // Instanced pebbles and trees share geometry. Biome placements are deterministic.
  const rnd=seededRandom(931);
  const rocks=[]; for(let i=0;i<230;i++){const x=(rnd()-.5)*230,z=rnd()*220;const d=coastDistance(x,z);if(d>0&&d<17)rocks.push({x,z,y:terrainHeight(x,z),s:.25+rnd()*1.8});}
  const rockMesh=new T.InstancedMesh(new T.DodecahedronGeometry(1,0),mat('#899183'),rocks.length), dummy=new T.Object3D();
  rocks.forEach((p,i)=>{dummy.position.set(p.x,p.y+p.s*.35,p.z);dummy.rotation.set(rnd(),rnd()*6,rnd());dummy.scale.set(p.s,p.s*.65,p.s*.8);dummy.updateMatrix();rockMesh.setMatrixAt(i,dummy.matrix);}); rockMesh.castShadow=true; scene.add(rockMesh);
  const trunkMat=mat('#76644a'),leafMat=mat('#3e6852'),frondGeo=new T.ConeGeometry(.65,5,3);
  const trunkGeo=new T.CylinderGeometry(.15,.29,5.4,6);
  for(let i=0;i<48;i++){const x=(rnd()-.5)*200,z=rnd()*215;const d=coastDistance(x,z);if(d<15||d>62||Math.abs(x)<9&&z<45)continue;
    const root=new T.Group();root.position.set(x,terrainHeight(x,z),z);root.rotation.z=(rnd()-.5)*.2;scene.add(root);
    mesh(trunkGeo,trunkMat,root,0,2.7,0);
    for(let j=0;j<6;j++){const a=j*Math.PI/3;const leaf=mesh(frondGeo,leafMat,root,Math.sin(a)*1.6,5.25,Math.cos(a)*1.6);leaf.rotation.set(Math.cos(a)*1.16,0,-Math.sin(a)*1.16);}
  }
  // Rounded hill vegetation gives a readable island silhouette, without millions of leaves.
  const treeMat=mat('#385a48'); for(let i=0;i<100;i++){const x=(rnd()-.5)*170,z=25+rnd()*175,d=coastDistance(x,z);if(d<35)continue; const y=terrainHeight(x,z);const t=mesh(new T.IcosahedronGeometry(2+rnd()*2.8,1),treeMat,scene,x,y+2.5,z);t.scale.y=1.25;}
  const chalk=mat('#e8dfc4'),red=mat('#b75945'),wood=mat('#6f5341'),dark=mat('#1b4147'),yellow=mat('#e7b65c');
  const farol=LANDMARKS.find(l=>l.kind==='lighthouse'),fy=terrainHeight(farol.x,farol.z);
  mesh(new T.CylinderGeometry(2,3,13,12),chalk,scene,farol.x,fy+6.5,farol.z);
  mesh(new T.CylinderGeometry(2.15,2.35,2.2,12),red,scene,farol.x,fy+9.7,farol.z);
  mesh(new T.CylinderGeometry(2.65,2.65,.5,12),dark,scene,farol.x,fy+13,farol.z);
  mesh(new T.CylinderGeometry(1.4,1.4,2,10),mat('#9abdc0',.18),scene,farol.x,fy+14,farol.z);cone(scene,red,farol.x,fy+15.8,farol.z,2.5,1.8);
  const hut=new T.Group();hut.position.set(21,terrainHeight(21,18),18);hut.rotation.y=-.2;scene.add(hut);
  box(hut,wood,0,1.7,0,6,3.4,4);box(hut,dark,0,2,-2.05,4.8,1.9,.1);const roof=box(hut,red,0,3.7,0,7,.35,5.5);roof.rotation.z=.07;
  box(hut,chalk,0,.5,-3,7,.15,2.5);
  for(const x of [-2.8,2.8])box(hut,wood,x,1.8,-4,.17,3.6,.17);
  const shade=box(hut,yellow,0,3.3,-3,6.7,.1,3.8);shade.rotation.x=.1;
  for(let i=0;i<4;i++){const b=mesh(new T.CapsuleGeometry(.33,2.1,3,6),mat(['#d66a4e','#e8c674','#537c83','#e8e1cf'][i]),hut,-2+i*1.2,1.2,-2.6);b.scale.z=.22;b.rotation.z=-.15;}
  // Lineup buoys are visible targets, not collision obstacles.
  const buoys=[];for(const x of [-16,16]){const g=new T.Group();g.userData.dynamic=true;g.position.set(x,0,-66);mesh(new T.SphereGeometry(.65,10,8),yellow,g,0,0,0);mesh(new T.CylinderGeometry(.06,.06,2.3,5),wood,g,0,.7,0);const flag=mesh(new T.PlaneGeometry(1,.6),red,g,.5,1.6,0);flag.material.side=T.DoubleSide;scene.add(g);buoys.push(g);}
  const clouds=[]; const cloudMat=new T.MeshBasicMaterial({color:'#e9f0df',transparent:true,opacity:.6}); for(let i=0;i<12;i++){const g=new T.Group();g.userData.dynamic=true;g.position.set((rnd()-.5)*650,70+rnd()*60,100+rnd()*200);for(let j=0;j<3;j++){const c=mesh(new T.SphereGeometry(9,10,6),cloudMat,g,j*10,0,0);c.scale.set(2,0.25,1);c.castShadow=false;}scene.add(g);clouds.push(g);}
  // Bake static props by material: one draw call per material, not per leaf/tree.
  scene.updateMatrixWorld(true);const batches=new Map(),remove=[];
  scene.traverse(o=>{if(!o.isMesh||o.isInstancedMesh||o===ocean||o===distantWater||o.geometry===landGeo)return;let p=o,dynamic=false;while(p){if(p.userData.dynamic)dynamic=true;p=p.parent;}if(dynamic)return;const key=o.material.uuid;if(!batches.has(key))batches.set(key,{material:o.material,geometries:[]});batches.get(key).geometries.push(o.geometry.clone().applyMatrix4(o.matrixWorld));remove.push(o);});
  remove.forEach(o=>o.removeFromParent());for(const b of batches.values()){const geometry=mergeGeometries(b.geometries,false);if(geometry)mesh(geometry,b.material,scene);b.geometries.forEach(g=>g.dispose());}
  const rider=createRider();scene.add(rider.root);
  const waterColor=new T.Color();let wide=false,quality='alto',tick=0;let lastX=0,lastZ=7;const target=new T.Vector3(), wanted=new T.Vector3(), look=new T.Vector3();
  function update(s,dt,menu=false){
    tick++;
    for(let i=0;i<sp.count;i++){const d=depthData[i],w=waveAt(d.x,d.z,s.time,d.ground);sp.setY(i,w.height);const c=waterColor.copy(d.base).lerp(foam,w.foam*.7);seaColors[i*3]=c.r;seaColors[i*3+1]=c.g;seaColors[i*3+2]=c.b;}
    sp.needsUpdate=true;seaGeo.attributes.color.needsUpdate=true;if(tick%3===0)seaGeo.computeVertexNormals();
    buoys.forEach(g=>{g.position.y=waveAt(g.position.x,g.position.z,s.time).height+.25;g.rotation.z=Math.sin(s.time*1.5)*.08;});
    clouds.forEach((g,i)=>g.position.x+=dt*(.4+i*.03));
    rider.update(s);
    if(menu){wanted.set(57,36,-82);look.set(0,6,36);}else{
      const dist=wide?25:s.mode==='walk'?11:14, height=wide?14:s.mode==='walk'?6:7;
      wanted.set(s.x-Math.sin(s.yaw)*dist,s.y+height,s.z-Math.cos(s.yaw)*dist);
      wanted.y=Math.max(wanted.y,terrainHeight(wanted.x,wanted.z)+3.5);
      look.set(s.x+Math.sin(s.yaw)*6,s.y+1,s.z+Math.cos(s.yaw)*6);
    }
    if(!menu&&Math.hypot(s.x-lastX,s.z-lastZ)>15){camera.position.copy(wanted);target.copy(look);}else{camera.position.lerp(wanted,1-Math.exp(-dt*3));target.lerp(look,1-Math.exp(-dt*6));}lastX=s.x;lastZ=s.z;camera.lookAt(target);
    renderer.render(scene,camera);
  }
  function resize(){camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix();renderer.setSize(innerWidth,innerHeight);}
  function setQuality(q){quality=q;renderer.setPixelRatio(Math.min(devicePixelRatio,q==='alto'?1.5:1));renderer.shadowMap.enabled=q==='alto';resize();}
  addEventListener('resize',resize);
  return{renderer,scene,camera,backend,update,resize,setQuality,toggleCamera(){wide=!wide;return wide;},getStats(){return{backend,drawCalls:renderer.info.render.calls,triangles:renderer.info.render.triangles,quality,frames:tick};}};
}
function createRider(){
 const root=new T.Group(),boardRoot=new T.Group(),body=new T.Group();root.add(boardRoot,body);
 const boardMat=mat('#efe4c6',.4),stripe=mat('#db7152'),skin=mat('#9f704e'),shirt=mat('#234b57'),shorts=mat('#d16f45'),hair=mat('#312f29');
 const board=mesh(new T.CapsuleGeometry(.42,2,4,10),boardMat,boardRoot);board.rotation.x=Math.PI/2;board.scale.z=.18;
 box(boardRoot,stripe,0,.09,0,.09,.02,2.55);const fin=box(boardRoot,mat('#28494d'),0,-.25,-.85,.05,.4,.3);fin.rotation.x=-.25;
 const torso=box(body,shirt,0,1,0,.55,.72,.32),head=mesh(new T.SphereGeometry(.23,12,10),skin,body,0,1.62,0);mesh(new T.SphereGeometry(.24,12,8),hair,body,0,1.72,-.04).scale.y=.55;
 const hips=box(body,shorts,0,.58,0,.52,.25,.34);
 const limbs=[];for(const side of[-1,1]){const leg=box(body,skin,side*.18,.25,0,.15,.52,.18);const arm=box(body,skin,side*.36,1,0,.13,.6,.14);limbs.push({leg,arm,side});}
 return{root,update(s){root.position.set(s.x,s.y+.14,s.z);root.rotation.y=s.yaw;boardRoot.visible=s.mode!=='wipeout';body.visible=s.mode!=='wipeout';
   if(s.mode==='walk'){body.rotation.set(0,0,0);body.position.set(0,0,0);boardRoot.position.set(.65,.9,0);boardRoot.rotation.set(0,0,Math.PI/2);limbs.forEach(l=>{l.arm.rotation.z=0;l.leg.rotation.x=Math.sin(s.time*8)*Math.min(Math.abs(s.speed)/6,.6)*l.side;l.arm.rotation.x=-l.leg.rotation.x;});}
   else if(s.mode==='paddle'){boardRoot.position.set(0,0,0);boardRoot.rotation.set(0,0,0);body.position.set(0,.3,.25);body.rotation.set(Math.PI/2,0,0);limbs.forEach(l=>{l.arm.rotation.z=0;l.leg.rotation.x=0;l.arm.rotation.x=Math.sin(s.time*6+l.side)*Math.min(s.speed/3,1)*1.1;});}
   else{boardRoot.position.set(0,0,0);boardRoot.rotation.set(0,0,Math.sin(s.yaw)*-.14);body.position.set(0,.1,0);body.rotation.set(0,.45,Math.sin(s.yaw)*-.13);limbs.forEach(l=>{l.leg.rotation.x=l.side*.24;l.arm.rotation.z=l.side*-.8;l.arm.rotation.x=-.3;});}
 }};
}

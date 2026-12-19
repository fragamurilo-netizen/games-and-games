import {ROOM,inWorkshopRoom,shopFloorDatum,shopWalkHeight,openRoom} from './workshop-room.js';
import * as T from 'three/webgpu';
import {mergeGeometries} from 'three/addons/utils/BufferGeometryUtils.js';
import {DISTRICT_ROADS,DISTRICT_PLACES,SHAPING_BAY,districtSolidAt,districtRoadDistance} from './beach-district.js';

// The original bay is rendered on a 2 m triangular lattice, not a continuous surface.
// Sample the visible triangle for ribbons only, while locomotion keeps the real terrainHeight.
function surface(h,x,z){
  const X=Math.floor(x/2)*2,Z=Math.floor(z/2)*2,u=(x-X)/2,v=(z-Z)/2;
  return u+v<=1?h(X,Z)*(1-u-v)+h(X+2,Z)*u+h(X,Z+2)*v:h(X+2,Z+2)*(u+v-1)+h(X+2,Z)*(1-v)+h(X,Z+2)*(1-u);
}
function makeRibbon(h,r){
  const positions=[],colors=[],uv=[],indices=[];
  const swatches=[new T.Color('#9a8b72'),new T.Color('#c0ab89'),new T.Color('#a69172')];
  for(let i=1;i<r.points.length;i++){
    const a=r.points[i-1],b=r.points[i],dx=b.x-a.x,dz=b.z-a.z,d=Math.hypot(dx,dz),n=Math.ceil(d/.33),cols=7,start=positions.length/3;
    for(let j=0;j<=n;j++)for(let c=0;c<cols;c++){
      const side=(c/3-1)*r.width,p=j/n,x=a.x+dx*p+dz/d*side,z=a.z+dz*p-dx/d*side;
      positions.push(x,surface(h,x,z)+.07,z);uv.push(x*.47,z*.47);
      const color=swatches[c===0||c===6?0:c===1||c===5?1:2]; colors.push(color.r,color.g,color.b);
    }
    for(let j=0;j<n;j++)for(let c=0;c<cols-1;c++){const v=start+j*cols+c;indices.push(v,v+cols,v+1,v+1,v+cols,v+cols+1);}
    // Circle caps remove the seam at corners; sample the cap with the same height lattice.
    const center=positions.length/3;positions.push(b.x,surface(h,b.x,b.z)+.075,b.z);uv.push(b.x*.47,b.z*.47);colors.push(...swatches[2].toArray());
    for(let k=0;k<16;k++){const t=k*Math.PI/8,x=b.x+Math.cos(t)*r.width,z=b.z+Math.sin(t)*r.width;positions.push(x,surface(h,x,z)+.076,z);uv.push(x*.47,z*.47);colors.push(...swatches[2].toArray());indices.push(center,center+1+(k+1)%16,center+1+k);}
  }
  const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(positions,3));g.setAttribute('color',new T.Float32BufferAttribute(colors,3));g.setAttribute('uv',new T.Float32BufferAttribute(uv,2));g.setIndex(indices);g.computeVertexNormals();return g;
}
function grainTexture(){
  const size=64,data=new Uint8Array(size*size*4);let seed=784352;
  for(let i=0;i<size*size;i++){seed=(Math.imul(seed,1664525)+1013904223)>>>0;const x=i%size,z=i>>6,c=224+((seed>>>27)&23)+5*Math.sin(x*Math.PI/32)*Math.cos(z*Math.PI/32);data.set([c,c,c,255],i*4);}
  const t=new T.DataTexture(data,size,size);t.wrapS=t.wrapT=T.RepeatWrapping;t.colorSpace=T.SRGBColorSpace;t.magFilter=T.LinearFilter;t.minFilter=T.LinearMipmapLinearFilter;t.generateMipmaps=true;t.needsUpdate=true;return t;
}
function signTexture(title,description,accent){
  if(typeof document==='undefined')return null;
  const c=document.createElement('canvas');c.width=512;c.height=176;const g=c.getContext('2d');
  if(!g)return null;g.fillStyle='#e1d3b2';g.fillRect(0,0,512,176);g.fillStyle='#564b3c';g.fillRect(7,7,498,162);g.fillStyle='#eee2c8';g.fillRect(12,12,488,152);g.fillStyle=accent;g.fillRect(12,12,22,152);g.fillStyle='#262b25';g.font='bold 37px system-ui';g.fillText(title,56,82,417);g.font='22px system-ui';g.fillText(description,58,123,417);
  const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=2;return t;
}
export function createBeachDistrictView(height){
  const root=new T.Group();root.name='Beco da Restinga';root.userData.dynamic=true;
  const grain=grainTexture(),batches=new Map(),own=[],signs=[],roofBatches=new Map(),cutaway=[];let currentBatches=batches,doorMesh=null,sampleDeck=null,sampleStripe=null,lastSample=null,roomActive=false,interiorLamp=null;
  const M=(color,roughness=.88,textured=true)=>{const mat=new T.MeshStandardMaterial({color,roughness,map:textured?grain:null});own.push(mat);return mat;};
  const wall=M('#c7c4a7'),plinth=M('#343e3a'),timber=M('#6e5139'),frame=M('#344e4b'),tile=M('#a45b43'),seam=M('#7a4233'),glass=M('#365561',.37,false),brass=M('#c08f53'),shade=M('#87916d'),metal=M('#647979'),soil=M('#5b4c39'),leaf=M('#4f7443'),bud=M('#687d4c'),board=M('#cc9e63'),chalk=M('#e3d3ad'),rope=M('#bdb096');
  const pavement=new T.MeshStandardMaterial({vertexColors:true,map:grain,roughness:1,side:T.DoubleSide});own.push(pavement);
  for(const r of DISTRICT_ROADS){const m=new T.Mesh(makeRibbon(height,r),pavement);m.receiveShadow=true;root.add(m);}
  const base=new T.Object3D();
  function add(g,mat,x,y,z,rx=0,ry=0,rz=0){base.position.set(x,y,z);base.rotation.set(rx,ry,rz);base.updateMatrix();if(g.index){const source=g;g=source.toNonIndexed();source.dispose();}g.applyMatrix4(base.matrix);if(!currentBatches.has(mat))currentBatches.set(mat,[]);currentBatches.get(mat).push(g);}
  function box(m,x,y,z,w,h,d,rx=0,ry=0,rz=0){add(new T.BoxGeometry(w,h,d),m,x,y,z,rx,ry,rz);}
  function post(m,x,z,h,w=.12,y=height(x,z)){box(m,x,y+h/2,z,w,h,w);}
  function rod(m,a,b,r=.05){const d=new T.Vector3(b.x-a.x,b.y-a.y,b.z-a.z),center=new T.Vector3((a.x+b.x)/2,(a.y+b.y)/2,(a.z+b.z)/2);const q=new T.Quaternion().setFromUnitVectors(new T.Vector3(0,1,0),d.clone().normalize());const euler=new T.Euler().setFromQuaternion(q);add(new T.CylinderGeometry(r,r,d.length(),6),m,...center.toArray(),euler.x,euler.y,euler.z);}
  function sign(x,y,z,w,title,description,accent,ry=0){const tex=signTexture(title,description,accent);if(!tex)return;const mat=new T.MeshStandardMaterial({map:tex,roughness:1,side:T.DoubleSide});own.push(mat);signs.push(tex);const s=new T.Mesh(new T.PlaneGeometry(w,w*.344),mat);s.position.set(x,y,z);s.rotation.y=ry;s.receiveShadow=true;root.add(s);}
  // Oficina: squat plaster walls on basalt, clay roof, a shaded open repair counter.
  {
    const x=-46,z=34.1,y=shopFloorDatum(height);
    // A level timber floor over the slope, continuous with a short graded threshold.
    box(plinth,x,y-1.01,z,7.35,1.96,4.82);box(board,x,y-.057,z,7.24,.114,4.76);
    for(let i=1;i<15;i++)box(timber,x-3.62+i*.48,y+.002,z,.013,.006,4.70);
    box(wall,x,y+1.22,ROOM.back,7.25,2.44,.15);
    for(const xx of [ROOM.left,ROOM.right]){box(wall,xx,y+1.22,z,.15,2.44,4.77);box(frame,xx+(xx<x?.08:-.08),y+.15,z,.07,.23,4.70);}
    for(const xx of [x-2.255,x+2.255])box(wall,xx,y+1.22,ROOM.front,2.73,2.44,.16);
    box(frame,x,y+2.31,ROOM.front,ROOM.doorWidth,.27,.18);
    for(const xx of [x-.94,x+.94])box(frame,xx,y+1.05,ROOM.front,.10,2.11,.17);
    const rp=[],ri=[];for(let j=0;j<5;j++)for(let i=0;i<5;i++){const xx=x-.87+i*.435,zz=ROOM.front+(ROOM.rampEnd-ROOM.front)*j/4;rp.push(xx,shopWalkHeight(xx,zz,height)+.012,zz);if(i<4&&j<4){let k=j*5+i;ri.push(k,k+5,k+1,k+1,k+5,k+6);}}
    const rampGeo=new T.BufferGeometry();rampGeo.setAttribute('position',new T.Float32BufferAttribute(rp,3));rampGeo.setAttribute('uv',new T.Float32BufferAttribute(rp.filter((v,i)=>i%3!==1).map(v=>v*.8),2));rampGeo.setIndex(ri);rampGeo.computeVertexNormals();add(rampGeo,plinth,0,0,0);
    doorMesh=new T.Mesh(new T.BoxGeometry(1.78,2.15,.105),timber);doorMesh.position.set(x,y+1.075,ROOM.front+.111);root.add(doorMesh);
    currentBatches=roofBatches;
    for(const u of [-1,1]){
      box(tile,x+u*1.93,y+2.96,z,4.12,.16,5.75,0,0,-u*.22);
      for(let i=0;i<13;i++){const dz=z-2.6+i*.43;box(seam,x+u*1.92,y+3.05,dz,4.10,.045,.032,0,0,-u*.22);}
    }
    box(seam,x,y+3.42,z,.21,.15,5.8);currentBatches=batches;
    for(const dx of [-2.45,2.45]){box(frame,x+dx,y+1.39,z+2.43,1.53,1.13,.1);box(glass,x+dx,y+1.39,z+2.495,1.30,.91,.02);box(timber,x+dx,y+1.39,z+2.52,1.4,.07,.041);box(timber,x+dx,y+1.39,z+2.52,.07,.94,.041);}
    for(const dx of [-2.65,2.65])post(timber,x+dx,37.1,y+2.62-height(x+dx,37.1),.18);
    currentBatches=roofBatches;box(shade,x,y+2.64,37.15,6.9,.08,2.2,-.08);box(timber,x,y+2.55,38.2,6.9,.14,.10);currentBatches=batches;box(chalk,x,y+2.33,36.63,3.1,.93,.13);
    sign(x,y+2.33,36.704,3.04,'Oficina das Quilhas','REPAROS · QUADRO DE SERVIÇOS','#a4573c');
    const shelfX=x+2.19,shelfZ=36.67;box(timber,shelfX,y+.85,shelfZ,1.15,.09,.46);box(frame,shelfX+.38,y+.44,shelfZ,.07,.85,.35);box(frame,shelfX-.38,y+.44,shelfZ,.07,.85,.35);
    for(let i=0;i<3;i++){const g=new T.CapsuleGeometry(.23,1.46,4,10);g.scale(1,1,.21);add(g,[board,chalk,tile][i],x-2.92+i*.49,y+.97,36.63,.11,-.35,-.14);}
    // Interior: purpose-built racks, press, work samples. The exterior collection counter stays put.
    const rx=-48.98,rz=33.5;
    for(const h of [.24,1.62])box(frame,rx,y+h,rz,.48,.13,2.63);
    for(const zz of [rz-1.24,rz+1.24])box(timber,rx,y+.87,zz,.10,1.74,.09);
    for(let i=0;i<4;i++){const g=new T.CapsuleGeometry(.20,1.19,3,8);g.scale(.26,1,1);add(g,[chalk,tile,board,shade][i],rx+.10,y+.91,rz-.91+i*.58,-.08,i*.04,-.09);}
    box(timber,-46.1,y+.79,32.15,1.80,.12,.53);
    for(const xx of [-46.8,-45.4])box(frame,xx,y+.38,32.15,.11,.75,.42);
    box(metal,-45.76,y+.96,32.15,.30,.23,.24);box(frame,-45.76,y+1.12,32.15,.44,.08,.26);
    const tx=-43.31,tz=32.44;box(timber,tx,y+.85,tz,1.39,.13,.66);
    for(const xx of [tx-.54,tx+.54])box(frame,xx,y+.4,tz,.10,.8,.53);
    sampleDeck=new T.Mesh(new T.SphereGeometry(1,16,8),M('#e4d7b1',.52,false));sampleDeck.scale.set(.57,.039,.164);sampleDeck.position.set(tx,y+.953,tz);root.add(sampleDeck);
    sampleStripe=new T.Mesh(new T.BoxGeometry(.84,.008,.022),M('#a56c47',.61,false));sampleStripe.position.set(tx,y+.992,tz);root.add(sampleStripe);
    sign(-43.45,y+1.62,ROOM.back+.091,1.9,'Mesa de amostras','COMPARE AS CORES · SEM CUSTO','#3e6c70');
    interiorLamp=new T.PointLight('#ffe0a4',0,5.6,2);interiorLamp.position.set(-44.75,y+2.16,33.55);root.add(interiorLamp);
    box(brass,-44.75,y+2.22,ROOM.back+.19,.69,.12,.32);
    const fixture=M('#f7e8bb',.65,false);fixture.emissive.set('#ffdca1');fixture.emissiveIntensity=.56;box(fixture,-44.75,y+2.15,ROOM.back+.22,.54,.022,.23);
    box(brass,-47.15,y+1.55,ROOM.back+.10,.70,.25,.03);
    // Paper ledger on the open service counter; the player can reach the counter from the lane.
    box(chalk,shelfX-.2,y+.93,shelfZ,.27,.018,.19);box(brass,shelfX-.03,y+.95,shelfZ+.1,.02,.021,.18,0,-.24);
  }
  // A dry shaping bench outside the west wall: tiled end, trestles, blank and masking tape.
  // No ceiling over the access aisle: rear camera, rival routes and night pickup remain unobstructed.
  {
    const {x,z}=SHAPING_BAY.table, y=height(x,z)+.12;
    for(const u of [-.87,.87]){
      box(timber,x+u,y+.44,z-.2,.12,.95,.13,0,0,.09);
      box(timber,x+u,y+.44,z+.2,.12,.95,.13,0,0,-.09);
    }
    box(timber,x,y+.43,z,1.84,.10,.09);box(frame,x,y+.91,z,2.5,.11,.75);
    const blank=new T.SphereGeometry(1,16,8);blank.scale(1.03,.047,.21);add(blank,chalk,x-.12,y+1.025,z);
    box(brass,x-.12,y+1.07,z,1.71,.012,.020);
    add(new T.TorusGeometry(.065,.019,6,12),tile,x+1.06,y+.99,z+.11,Math.PI/2);
    for(const u of [-1.1,1.1])post(frame,x+u,z-.32,1.90,.08);
    box(timber,x,y+1.64,z-.33,2.31,.55,.10);
    sign(x,y+1.64,z-.268,2.25,'Bancada de cor','ACABAMENTO · 1 KIT / PRANCHA','#3b7374');
  }
  // Viveiro: open shade frame over raised beds, with its own access and no fake door.
  {
    const p=DISTRICT_PLACES.nursery,plot=p.plot,y=height(-62,48.6);
    for(const [x,z] of [[-64.95,50.7],[-59.05,50.7],[-64.95,46.2],[-59.05,46.2]])post(metal,x,z,2.8,.105);
    box(shade,-62,y+2.77,48.45,6.2,.052,4.95,.08);
    for(let i=0;i<11;i++)box(frame,-64.9+i*.58,y+2.81,48.43,.027,.033,4.9,.08);
    for(const [x,z,w,d] of [[-64.95,48.8,.26,4.6],[-62,46.2,5.9,.26],[-59.05,47.2,.26,2.1]])box(plinth,x,height(x,z)+.23,z,w,.57,d);
    for(let i=0;i<3;i++){
      const x=-63.38+i*1.16,z=47.8,gy=height(x,z);
      box(timber,x,gy+.23,z,.62,.42,2.3);box(soil,x,gy+.454,z,.54,.043,2.17);
      for(let j=0;j<6;j++){const zz=z-.91+j*.35;for(const s of [-1,1]){const g=new T.IcosahedronGeometry(.18,0);g.scale(.65,.8,1.25);add(g,(i+j)%3?leaf:bud,x+s*.13,gy+.60+((j+i)%3)*.025,zz,.38*s,j*.39);}}
    }
    post(timber,-58.7,50.15,1.7,.13);sign(-58.7,height(-58.7,50.15)+1.49,50.26,1.6,'Viveiro de Restinga','MUDAS · RECUPERAÇÃO DAS DUNAS','#4c724b');
    const tank=new T.CylinderGeometry(.36,.38,.95,12);add(tank,metal,plot.minX+.75,height(plot.minX+.75,50.22)+.49,50.22);box(brass,plot.minX+.75,height(plot.minX+.75,50.22)+.56,50.62,.23,.07,.23);
  }
  // Vigia: outward sea view behind a low basalt edge, timber bench and trail sign.
  {
    for(const [a,b] of [[[-79.85,59.55],[-79.85,62.55]],[[-79.85,59.55],[-76.35,59.55]]]){
      const steps=Math.ceil(Math.hypot(a[0]-b[0],a[1]-b[1])/.56);
      for(let i=0;i<=steps;i++){const x=a[0]+(b[0]-a[0])*i/steps,z=a[1]+(b[1]-a[1])*i/steps,y=height(x,z);box(plinth,x,y+.11,z,.55,.29,.55,0,(i*.87)%1);if(i%2===0)post(timber,x,z,.79,.12);if(i>0){const u=a[0]+(b[0]-a[0])*(i-1)/steps,v=a[1]+(b[1]-a[1])*(i-1)/steps;rod(rope,{x:u,y:height(u,v)+.66,z:v},{x,y:y+.66,z},.036);}}
    }
    const x=-78.15,z=61.1,y=height(x,z);box(plinth,x-.27,y+.2,z,.18,.4,.4);box(plinth,x+.27,y+.2,z,.18,.4,.4);box(timber,x,y+.46,z,.90,.11,.41);box(timber,x,y+.76,z-.19,.9,.12,.06);
    post(timber,-75.35,61.28,1.62,.14);sign(-75.35,height(-75.35,61.28)+1.41,61.39,1.75,'Mirante da Vigia','FAROL →  ·  TRILHA DO ABRIGO ↑','#43676b');
  }
  // Small stone edge markers give a readable line without a fence across the navigable road.
  const center=DISTRICT_ROADS[0],branch=DISTRICT_ROADS.slice(1);
  for(let i=2;i<center.points.length-1;i++){
    const p=center.points[i],a=center.points[i-1],b=center.points[i+1],len=Math.hypot(b.x-a.x,b.z-a.z),side=i%2?1:-1;
    const x=p.x+(b.z-a.z)/len*3.0*side,z=p.z-(b.x-a.x)/len*3.0*side;
    if(districtSolidAt(x,z,.4)||branch.some(r=>districtRoadDistance(x,z,r)<r.width+.5))continue;
    const stone=new T.DodecahedronGeometry(.22,0);stone.scale(1,.56,.79);add(stone,plinth,x,height(x,z)+.065,z,0,i*.86);
  }
  for(const source of [batches,roofBatches])for(const [m,list] of source){const g=mergeGeometries(list,false);list.forEach(v=>v.dispose());if(!g)continue;const mesh=new T.Mesh(g,m);mesh.receiveShadow=true;mesh.castShadow=m===wall||m===tile||m===shade||m===timber;root.add(mesh);if(source===roofBatches)cutaway.push(mesh);}
  let detail=true;
  function update(camera,quality='alto',actor=null,now=null,dt=null){
    roomActive=!!actor&&actor.mode==='walk'&&inWorkshopRoom(actor.x,actor.z);cutaway.forEach(m=>{m.visible=!roomActive;});
    if(interiorLamp){const m=now?.minuteOfDay??600;interiorLamp.visible=roomActive;interiorLamp.intensity=roomActive&&(m>=1065||m<520)?6.8:0;}
    if(doorMesh){const target=ROOM.doorX+((!now||openRoom(now.minuteOfDay)||roomActive)?1.84:0);
      doorMesh.position.x+=(target-doorMesh.position.x)*(Number.isFinite(dt)?1-Math.exp(-Math.min(.1,Math.max(0,dt))*9):1);
    }
    const d=Math.hypot(camera.position.x+57,camera.position.z-49);root.visible=d<500;
    const next=quality==='alto'&&d<155;if(next!==detail){detail=next;root.traverse(o=>{if(o.isMesh&&[wall,tile,shade,timber].includes(o.material))o.castShadow=detail;});}}
  function dispose(){root.removeFromParent();root.traverse(o=>{if(o.isMesh)o.geometry.dispose();});own.forEach(m=>m.dispose());signs.forEach(t=>t.dispose());grain.dispose();}
  return{root,solidAt:districtSolidAt,update,dispose,setSample(f){if(lastSample===f)return;lastSample=f;sampleDeck.material.color.set(f?.deck||'#e4d7b1');sampleStripe.material.color.set(f?.stripe||'#a56c47');},getStats:()=>({inRoom:roomActive,roofHidden:roomActive,doorOpen:Math.abs(doorMesh.position.x-ROOM.doorX)>.9,sampleColor:sampleDeck.material.color.getHexString(),visible:root.visible,meshes:root.children.length,triangles:root.children.reduce((n,m)=>n+(m.geometry?.index?.count??m.geometry?.attributes.position.count??0)/3,0)})};
}

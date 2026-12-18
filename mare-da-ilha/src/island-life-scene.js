import * as T from 'three/webgpu';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { LIFE_PLACES, CLEANUP_SPOTS, getLifeObjective } from './island-life.js';

/** Geometria própria e leve. Sem assets de terceiros e sem rede. */
export function createIslandLifeScene(terrainHeight) {
  const root = new T.Group(); root.name = 'Vida da ilha'; root.userData.dynamic = true;
  const geometries = new Set(), materials = new Set(), textures = new Set();
  const standard = (color, roughness = .8) => { const m = new T.MeshStandardMaterial({ color, roughness }); materials.add(m); return m; };
  const wall = standard('#eee1bd'), timber = standard('#75513a'), roofMat = standard('#9f5945'), teal = standard('#245f65'), sand = standard('#e1c391'), dark = standard('#273d43'), cloth = standard('#e5e5cb'), gold = standard('#e8b850'), green = standard('#416c4d'), paper = standard('#d6c096');
  const house = new T.Group(), roof = new T.Group(), front = new T.Group(), shell = new T.Group(), cutWalls = new T.Group(), staticHome = new T.Group(), fixed = new T.Group(); root.add(house, fixed); house.add(roof, front, shell, cutWalls, staticHome);
  const h = terrainHeight(LIFE_PLACES.home.x, LIFE_PLACES.home.z);
  const box = (group, x, y, z, sx, sy, sz, material) => { const g = new T.BoxGeometry(sx, sy, sz); geometries.add(g); const m = new T.Mesh(g, material); m.position.set(x,y,z); m.castShadow = true; m.receiveShadow = true; group.add(m); return m; };
  const cyl = (group,x,y,z,r,sy,material) => { const g=new T.CylinderGeometry(r,r,sy,8);geometries.add(g);const m=new T.Mesh(g,material);m.position.set(x,y,z);m.castShadow=true;group.add(m);return m; };
  function sign(group, text, x, y, z, w = 3.2, color = '#f5e8c7') {
    const canvas = document.createElement('canvas'); canvas.width = 512; canvas.height = 128;
    const ctx=canvas.getContext('2d');ctx.fillStyle='#23464c';ctx.fillRect(0,0,512,128);ctx.fillStyle=color;ctx.font='600 35px sans-serif';ctx.textAlign='center';ctx.textBaseline='middle';ctx.fillText(text,256,64,470);
    const tex=new T.CanvasTexture(canvas);tex.colorSpace=T.SRGBColorSpace;textures.add(tex);
    const material=new T.MeshBasicMaterial({map:tex,side:T.DoubleSide});materials.add(material);
    const geo=new T.PlaneGeometry(w,w/4);geometries.add(geo);const mesh=new T.Mesh(geo,material);mesh.position.set(x,y,z);mesh.rotation.y=Math.PI;group.add(mesh);return mesh;
  }
  // Casa com porta, janela, piso, cama, mesa, cadeira, armário, tapete e varanda.
  box(staticHome,-27,h-.12,30.5,8.2,.3,9.2,timber);
  box(staticHome,-27,h+.025,30.5,7.6,.05,8.7,sand);
  box(shell,-31,h+1.7,30.5,.24,3.4,9,wall);box(shell,-23,h+1.7,30.5,.24,3.4,9,wall);box(shell,-27,h+1.7,35,8.2,3.4,.24,wall);
  box(cutWalls,-31,h+.32,30.5,.24,.64,9,wall);box(cutWalls,-23,h+.32,30.5,.24,.64,9,wall);box(cutWalls,-27,h+.32,35,8.2,.64,.24,wall);cutWalls.visible=false;
  box(front,-29.5,h+1.7,26,3,3.4,.24,wall);box(front,-24.5,h+1.7,26,3,3.4,.24,wall);box(front,-27,h+3,26,2,.8,.24,wall);
  const door=box(front,-27,h+1.2,25.96,1.84,2.4,.12,teal);cyl(front,-26.45,h+1.2,25.83,.055,.12,gold).rotation.x=Math.PI/2;
  const pane=standard('#95c3be',.2);box(front,-29.6,h+1.9,25.84,1.55,1.2,.08,pane);box(front,-29.6,h+1.9,25.77,.07,1.3,.08,timber);box(front,-29.6,h+1.9,25.77,1.65,.07,.08,timber);
  box(roof,-27,h+3.5,30.5,9,.24,10,roofMat);box(roof,-27,h+3.8,30.5,.14,.5,10,roofMat);
  box(staticHome,-27,h-.04,24.8,4,.15,2.2,timber);sign(front,'CASA DA PRAIA',-27,h+2.9,25.75,2.8);
  box(staticHome,-29.3,h+.25,33,1.8,.5,2.9,timber);box(staticHome,-29.3,h+.61,33,1.75,.22,2.8,cloth);box(staticHome,-29.3,h+.77,33.9,1.4,.14,.55,cloth);box(staticHome,-29.3,h+.76,32.6,1.76,.08,1.6,teal);
  box(staticHome,-23.7,h+.9,32.6,1.15,.13,2.3,timber);for(const z of[31.7,33.5])box(staticHome,-23.7,h+.44,z,.12,.85,.12,timber);
  box(staticHome,-23.8,h+1.01,32.6,.6,.04,.8,paper);box(staticHome,-24.9,h+.5,32.6,.7,.15,.7,teal);box(staticHome,-25.2,h+.93,32.6,.13,.8,.7,timber);
  box(staticHome,-29.5,h+1.2,28.4,1.1,2.4,1.1,timber);box(staticHome,-27,h+.07,30,2.2,.03,2.5,teal);
  cyl(staticHome,-23.65,h+.3,34.3,.3,.6,sand);const leaf=box(staticHome,-23.65,h+1,34.3,.55,1.2,.55,green);leaf.rotation.y=.6;
  // Quiosque existente: balcão, coletor e caixa identificável, sem duplicar o edifício.
  const ky=terrainHeight(21,13);box(fixed,21,ky+.72,14,3.3,1.3,.55,teal);sign(fixed,'TRABALHOS  /  SURF',21,ky+2.1,14,4.5);
  cyl(fixed,18.5,terrainHeight(18.5,13)+.55,13,.5,1.1,green);box(fixed,18.5,terrainHeight(18.5,13)+1.15,13,1.15,.12,1.15,dark);
  const parcel=new T.Group();root.add(parcel);box(parcel,22,ky+1,13.6,.75,.65,.65,paper);box(parcel,22,ky+1.34,13.6,.12,.025,.65,timber);
  const dy=terrainHeight(-65,67);box(fixed,-65,dy+.7,68,2.8,1.4,1.4,timber);sign(fixed,'DEPÓSITO DO FAROL',-65,dy+2,67.3,4.3);
  const trash=CLEANUP_SPOTS.map((p,i)=>{const g=new T.Group();root.add(g);g.position.set(p.x,terrainHeight(p.x,p.z)+.1,p.z);const m=box(g,0,.12,0,.35,.22,.55,i%2?teal:paper);m.rotation.y=i*1.2;const bottle=cyl(g,.35,.13,.1,.09,.38,green);bottle.rotation.z=1.3;return g;});
  const carry=new T.Group();root.add(carry);box(carry,0,0,0,.48,.5,.43,paper);box(carry,0,.26,0,.07,.02,.43,timber);
  const marker=new T.Group();root.add(marker);const ringGeo=new T.TorusGeometry(.65,.045,5,18);geometries.add(ringGeo);const ring=new T.Mesh(ringGeo,gold);ring.rotation.x=Math.PI/2;marker.add(ring);cyl(marker,0,.45,0,.04,.9,gold);
  // Batch architectural meshes by shared material. Roof/front stay separate for cutaway.
  function batch(group) {
    group.updateMatrixWorld(true);const inv=new T.Matrix4().copy(group.matrixWorld).invert(),byMaterial=new Map(),old=[];
    group.traverse(m=>{if(m===group||!m.isMesh||m.material.map)return;const key=m.material.uuid;if(!byMaterial.has(key))byMaterial.set(key,{mat:m.material,parts:[]});const g=m.geometry.clone().applyMatrix4(new T.Matrix4().multiplyMatrices(inv,m.matrixWorld));byMaterial.get(key).parts.push(g);old.push(m);});
    old.forEach(m=>m.removeFromParent());for(const b of byMaterial.values()){const g=mergeGeometries(b.parts,false);b.parts.forEach(g=>g.dispose());if(!g)continue;geometries.add(g);const m=new T.Mesh(g,b.mat);m.castShadow=true;m.receiveShadow=true;group.add(m);}
  }
  // Batch only leaf groups; avoid baking dynamic house cutaway or carry state together.
  batch(fixed);batch(roof);batch(front);batch(shell);batch(cutWalls);batch(staticHome);
  function blockers() {
    return [
      {minX:-31.15,maxX:-30.85,minZ:25.85,maxZ:35.15},
      {minX:-23.15,maxX:-22.85,minZ:25.85,maxZ:35.15},
      {minX:-31.15,maxX:-22.85,minZ:34.85,maxZ:35.15},
      {minX:-31.15,maxX:-22.85,minZ:25.85,maxZ:26.15},
      {minX:-30.2,maxX:-28.4,minZ:31.55,maxZ:34.45},
      {minX:-24.3,maxX:-23.1,minZ:31.4,maxZ:33.85},
      {minX:-30.1,maxX:-28.9,minZ:27.8,maxZ:29},
      {minX:19.2,maxX:22.8,minZ:13.7,maxZ:14.4},
      {minX:-66.4,maxX:-63.6,minZ:67.3,maxZ:68.7},
    ];
  }
  function update(life, actor) {
    roof.visible=!life.atHome;front.visible=!life.atHome;shell.visible=!life.atHome;cutWalls.visible=life.atHome;
    parcel.visible=life.job?.kind!=='delivery'||life.job.stage==='pickup';
    trash.forEach((g,i)=>{g.visible=life.job?.kind==='cleanup'&&!life.job.collected.includes(CLEANUP_SPOTS[i].id);});
    carry.visible=!!((life.job?.kind==='delivery'&&life.job.stage==='carrying')||(life.job?.kind==='cleanup'&&life.job.collected.length));
    carry.position.set(actor.x+.5*Math.cos(actor.yaw||0),(actor.y??terrainHeight(actor.x,actor.z))+.9,actor.z-.5*Math.sin(actor.yaw||0));carry.rotation.y=actor.yaw||0;
    const p=getLifeObjective(life).target;marker.visible=!!p&&!life.atHome; if(p){marker.position.set(p.x,Math.max(0,terrainHeight(p.x,p.z))+.08,p.z);ring.scale.setScalar(1+.08*Math.sin((actor.time||0)*3));}
  }
  return {root,update,blockers,dispose(){root.removeFromParent();geometries.forEach(g=>g.dispose());materials.forEach(m=>m.dispose());textures.forEach(t=>t.dispose());}};
}

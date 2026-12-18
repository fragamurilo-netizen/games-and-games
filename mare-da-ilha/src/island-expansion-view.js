import * as T from 'three/webgpu';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { EXPANSION, EXPANSION_ROUTES, EXPANSION_LANDMARKS, expansionColor, makeExpansionProps, createExpansionSolids, sampleExpansionRoute, routeDistance } from './island-expansion.js';
// Original procedural detail only: no imported photographs, map data, or external assets.
function noiseTexture(normal=false){
  const side=128,data=new Uint8Array(side*side*4);
  const hash=(x,y,period)=>{x=((x%period)+period)%period;y=((y%period)+period)%period;let n=Math.imul(x+17,374761393)^Math.imul(y+29,668265263);n=Math.imul(n^(n>>>13),1274126177);return ((n^(n>>>16))>>>0)/4294967296-.5;};
  const noise=(x,y,scale)=>{const ix=Math.floor(x/scale),iy=Math.floor(y/scale),u=x/scale-ix,v=y/scale-iy,su=u*u*(3-2*u),sv=v*v*(3-2*v),p=side/scale;const a=hash(ix,iy,p),b=hash(ix+1,iy,p),c=hash(ix,iy+1,p),d=hash(ix+1,iy+1,p);return(a+(b-a)*su)*(1-sv)+(c+(d-c)*su)*sv;};
  const sample=(x,y)=>noise(x,y,16)*.5+noise(x,y,4)*.4+noise(x,y,1)*.22;
  for(let y=0;y<side;y++)for(let x=0;x<side;x++){
    const i=(y*side+x)*4;
    if(normal){data[i]=128+(sample(x+1,y)-sample(x-1,y))*28;data[i+1]=128+(sample(x,y+1)-sample(x,y-1))*28;data[i+2]=254;}
    else{const c=232+sample(x,y)*31;data[i]=data[i+1]=data[i+2]=c;}data[i+3]=255;
  }
  const tex=new T.DataTexture(data,side,side,T.RGBAFormat);tex.wrapS=tex.wrapT=T.RepeatWrapping;tex.magFilter=T.LinearFilter;tex.minFilter=T.LinearMipmapLinearFilter;tex.generateMipmaps=true;tex.needsUpdate=true;
  tex.colorSpace=normal?T.NoColorSpace:T.SRGBColorSpace;return tex;
}
function terrainGeometry(x0,z0,size,n,height,coast,useSkirts=true){
  const g=new T.PlaneGeometry(size,size,n,n);g.rotateX(-Math.PI/2);g.translate(x0+size/2,0,z0+size/2);
  const p=g.attributes.position,uv=g.attributes.uv,colors=new Float32Array(p.count*3);
  for(let i=0;i<p.count;i++){
    const x=p.getX(i),z=p.getZ(i),y=height(x,z),d=coast(x,z),slope=Math.hypot(height(x+1,z)-height(x-1,z),height(x,z+1)-height(x,z-1))/2;
    p.setY(i,y);uv.setXY(i,x*.19,z*.19);
    let c=expansionColor(x,z,y,d,slope);
    // Preserve the training coast's pale sand/grass language under the new surface detail.
    if(z<180){
      const sm=(a,b,v)=>{const t=Math.min(1,Math.max(0,(v-a)/(b-a)));return t*t*(3-2*t);},blend=sm(92,180,z);
      const blendColor=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*t);
      let original=blendColor([.894,.788,.592],[.651,.588,.451],1-sm(-4,6,d));
      if(d>12)original=blendColor(original,[.396,.470,.318],Math.min(1,(d-12)/9));
      if(y>14)original=blendColor(original,[.251,.368,.286],.28);
      if(y>28)original=blendColor(original,[.506,.510,.455],Math.min(.85,(y-28)/14));
      c=blendColor(original,c,blend);
    }
    colors.set(c.map(v=>v<=.04045?v/12.92:((v+.055)/1.055)**2.4),i*3);
  }
  g.setAttribute('color',new T.BufferAttribute(colors,3));g.computeVertexNormals();
  // Lowered skirts close T-junctions at mixed LOD edges; collision still samples the exact surface.
  const perimeter=[];if(useSkirts){for(let i=0;i<=n;i++)perimeter.push(i);for(let i=1;i<=n;i++)perimeter.push(i*(n+1)+n);for(let i=n-1;i>=0;i--)perimeter.push(n*(n+1)+i);for(let i=n-1;i>0;i--)perimeter.push(i*(n+1));}
  const positions=Array.from(p.array),texcoords=Array.from(uv.array),vcols=Array.from(colors),indices=Array.from(g.index.array),start=p.count;
  for(let i=0;i<perimeter.length;i++){const v=perimeter[i];for(const lower of [0,6]){positions.push(p.getX(v),p.getY(v)-lower,p.getZ(v));texcoords.push(uv.getX(v),uv.getY(v));vcols.push(colors[v*3],colors[v*3+1],colors[v*3+2]);}}
  for(let i=0;i<perimeter.length;i++){const j=(i+1)%perimeter.length;if(p.getY(perimeter[i])<1||p.getY(perimeter[j])<1)continue;indices.push(start+i*2,start+i*2+1,start+j*2,start+j*2,start+i*2+1,start+j*2+1);}
  g.setAttribute('position',new T.Float32BufferAttribute(positions,3));g.setAttribute('uv',new T.Float32BufferAttribute(texcoords,2));g.setAttribute('color',new T.Float32BufferAttribute(vcols,3));g.setIndex(indices);g.computeVertexNormals();const normal=g.attributes.normal;for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i),sx=(height(x+.5,z)-height(x-.5,z)),sz=(height(x,z+.5)-height(x,z-.5)),len=Math.hypot(sx,1,sz);normal.setXYZ(i,-sx/len,1/len,-sz/len);}g.computeBoundingBox();g.computeBoundingSphere();return g;
}
function branchGeometry(){
  const g=new T.CylinderGeometry(.027,.043,1,7,7);g.translate(0,.5,0);
  const p=g.attributes.position;for(let i=0;i<p.count;i++){const h=p.getY(i);p.setX(i,p.getX(i)+.09*h*h);}
  g.computeVertexNormals();return g;
}
function frondGeometry(){
  const vertices=[],indices=[],uv=[];
  for(let leaf=0;leaf<7;leaf++){
    const angle=leaf*Math.PI*2/7,base=vertices.length/3;
    for(let i=0;i<=6;i++){
      const t=i/6,r=.47*t,h=1.02+.13*Math.sin(t*Math.PI)-.2*t*t,w=.07*Math.sin(Math.PI*t)+.001;
      for(const side of [-1,1]){vertices.push(.09+Math.cos(angle)*r-Math.sin(angle)*w*side,h,Math.sin(angle)*r+Math.cos(angle)*w*side);uv.push(t,(side+1)/2);}
    }
    for(let i=0;i<6;i++){const a=base+i*2;indices.push(a,a+1,a+2,a+1,a+3,a+2);}
  }
  const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(vertices,3));g.setAttribute('uv',new T.Float32BufferAttribute(uv,2));g.setIndex(indices);g.computeVertexNormals();return g;
}
function ribbonGeometry(route,height){
  const points=sampleExpansionRoute(route.id,height,1.4).points,positions=[],uvs=[],index=[];
  for(let i=0;i<points.length;i++){
    const p=points[i],a=points[Math.max(0,i-1)],b=points[Math.min(points.length-1,i+1)],dx=b.x-a.x,dz=b.z-a.z,len=Math.hypot(dx,dz)||1;
    for(const side of [-1,1]){const x=p.x+dz/len*route.halfWidth*side,z=p.z-dx/len*route.halfWidth*side;positions.push(x,height(x,z)+.15,z);uvs.push(x*.21,z*.21);}
    if(i<points.length-1){const a=i*2;index.push(a,a+2,a+1,a+1,a+2,a+3);}
  }
  const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(positions,3));g.setAttribute('uv',new T.Float32BufferAttribute(uvs,2));g.setIndex(index);g.computeVertexNormals();return g;
}
export function createIslandExpansionView(scene,{terrainHeight,coastDistance,terrainMaterial=null,propCount=EXPANSION.maxProps}={}){
  if(typeof terrainHeight!=='function'||typeof coastDistance!=='function')throw new Error('Height and coast callbacks are required');
  const root=new T.Group();root.name='Original volcanic island';root.userData.dynamic=true;scene.add(root);
  const detail=noiseTexture(),normal=noiseTexture(true);
  const landMaterial=new T.MeshStandardMaterial({vertexColors:true,map:detail,normalMap:normal,normalScale:new T.Vector2(.25,.25),roughness:.98});
  const pathMaterial=new T.MeshStandardMaterial({color:'#a79269',map:detail,normalMap:normal,normalScale:new T.Vector2(.15,.15),roughness:1});
  const tiles=[],bayMeshes=[];
  for(let z=EXPANSION.minZ;z<EXPANSION.maxZ;z+=128)for(let x=EXPANSION.minX;x<EXPANSION.maxX;x+=128){
    const bay=x>=-128&&x<128&&z>=-128&&z<128;
    const high=terrainGeometry(x,z,128,bay?64:32,terrainHeight,coastDistance,!bay);
    const routeTile=EXPANSION_ROUTES.some(r=>routeDistance(x+64,z+64,r).distance<94);
    const low=bay||routeTile?high:terrainGeometry(x,z,128,16,terrainHeight,coastDistance);
    const mesh=new T.Mesh(high,bay&&terrainMaterial?terrainMaterial:landMaterial);mesh.receiveShadow=true;mesh.castShadow=false;root.add(mesh);
    tiles.push({mesh,high,low,x:x+64,z:z+64,bay,routeTile});if(bay)bayMeshes.push(mesh);
  }
  for(const route of EXPANSION_ROUTES){const mesh=new T.Mesh(ribbonGeometry(route,terrainHeight),pathMaterial);mesh.receiveShadow=true;root.add(mesh);}
  const props=makeExpansionProps(terrainHeight,coastDistance,427,propCount),solidAt=createExpansionSolids(props);
  const bark=new T.MeshStandardMaterial({color:'#655647',roughness:1,map:detail});
  const leaf=new T.MeshStandardMaterial({color:'#385e30',map:detail,roughness:.88,side:T.DoubleSide});
  const basalt=new T.MeshStandardMaterial({color:'#424b46',roughness:.93,map:detail,normalMap:normal});
  const trunk=branchGeometry(),fronds=frondGeometry(),crown=new T.IcosahedronGeometry(1,1),rock=new T.DodecahedronGeometry(1,0);
  const canopyParts=[];for(const [x,y,z,scale] of [[-.35,.02,-.1,.72],[.34,.08,.04,.72],[0,.39,.0,.72],[.02,-.18,.3,.62]]){const g=new T.IcosahedronGeometry(scale,1);const p=g.attributes.position;for(let i=0;i<p.count;i++){const a=p.getX(i),b=p.getY(i),c=p.getZ(i),r=1+.08*Math.sin(a*13+b*4)*Math.cos(c*11-b*6);p.setXYZ(i,a*r+x,b*r+y,c*r+z);}canopyParts.push(g);}const nearCrown=mergeGeometries(canopyParts,false);canopyParts.forEach(g=>g.dispose());
  const cp=crown.attributes.position;for(let i=0;i<cp.count;i++){const x=cp.getX(i),y=cp.getY(i),z=cp.getZ(i),r=1+.09*Math.sin(x*12+y*4)*Math.cos(z*9-y*7);cp.setXYZ(i,x*r,y*r,z*r);}
  const sectors=new Map(),instances=[],dummy=new T.Object3D(),color=new T.Color();
  for(const p of props){const key=`${Math.floor(p.x/256)},${Math.floor(p.z/256)}`;if(!sectors.has(key))sectors.set(key,[]);sectors.get(key).push(p);}
  function batch(points,geometry,material,kind,transform){
    if(!points.length)return;const inst=new T.InstancedMesh(geometry,material,points.length);
    for(let i=0;i<points.length;i++){
      const p=points[i];dummy.position.set(p.x,p.y,p.z);dummy.rotation.set(0,p.yaw,0);dummy.scale.setScalar(p.scale);transform(dummy,p);dummy.updateMatrix();inst.setMatrixAt(i,dummy.matrix);
      color.setRGB(p.shade,p.shade,p.shade);inst.setColorAt(i,color);
    }
    inst.castShadow=kind!=='shrub';inst.receiveShadow=true;inst.computeBoundingSphere();root.add(inst);
    const centre=inst.boundingSphere.center;instances.push({mesh:inst,x:centre.x,z:centre.z,kind});
  }
  for(const points of sectors.values()){
    const palms=points.filter(p=>p.type==='palm'),trees=points.filter(p=>p.type==='tree'),shrubs=points.filter(p=>p.type==='shrub'),rocks=points.filter(p=>p.type==='rock');
    batch(palms,trunk,bark,'palm',()=>{});batch(palms,fronds,leaf,'palm',()=>{});
    batch(trees,trunk,bark,'tree',d=>d.scale.set(d.scale.x*1.5,d.scale.y*.8,d.scale.z*1.5));
    batch(trees,crown,leaf,'canopy',(d,p)=>{d.position.y+=p.scale*.79;d.scale.set(p.scale*.47,p.scale*.43,p.scale*.42);});
    batch(shrubs,crown,leaf,'shrub',(d,p)=>{d.position.y+=p.scale*.35;d.scale.set(p.scale,p.scale*.4,p.scale*.7);});
    batch(rocks,rock,basalt,'rock',(d,p)=>{d.position.y+=p.scale*.3;d.scale.set(p.scale,p.scale*.65,p.scale*.74);d.rotation.set(.15,p.yaw,.14);});
  }
  // Sparse trail wayfinding and a lookout frame. These are props, not finished buildings.
  const timber=new T.MeshStandardMaterial({color:'#88755b',roughness:1,map:detail});
  const waypoints=EXPANSION_ROUTES.flatMap(r=>r.points.filter((p,i)=>i%2===0&&p.z>100));
  for(const p of waypoints){const mark=new T.Mesh(new T.BoxGeometry(.14,1.1,.14),timber);mark.position.set(p.x+3,terrainHeight(p.x+3,p.z)+.55,p.z);root.add(mark);}
  const lookout=EXPANSION_LANDMARKS.find(l=>l.id==='mirante-enseada');
  for(let i=0;i<5;i++){const x=lookout.x-4+i*2,z=lookout.z-4;const post=new T.Mesh(new T.BoxGeometry(.15,1.1,.15),timber);post.position.set(x,terrainHeight(x,z)+.55,z);root.add(post);}
  let lastUpdate=null,quality='alto',updates=0;
  function update(camera,nextQuality='alto'){
    if(!camera?.position)return;
    const cx=camera.position.x,cz=camera.position.z;
    if(lastUpdate&&Math.hypot(cx-lastUpdate.x,cz-lastUpdate.z)<9&&quality===nextQuality)return;
    lastUpdate={x:cx,z:cz};quality=nextQuality;updates++;
    for(const tile of tiles){const d=Math.hypot(cx-tile.x,cz-tile.z);tile.mesh.geometry=tile.bay||tile.routeTile||d<(quality==='leve'?150:230)?tile.high:tile.low;tile.mesh.visible=true;}
    for(const item of instances){const d=Math.hypot(cx-item.x,cz-item.z);if(item.kind==='canopy')item.mesh.geometry=d<(quality==='leve'?80:170)?nearCrown:crown;item.mesh.visible=d<(item.kind==='shrub'?(quality==='leve'?250:390):780);item.mesh.castShadow=quality!=='leve'&&d<240&&item.kind!=='shrub';}
  }
  function getStats(){return{terrainTiles:tiles.length,bayTiles:bayMeshes.length,highTiles:tiles.filter(t=>t.mesh.geometry===t.high).length,props:props.length,propDrawCalls:instances.filter(i=>i.mesh.visible).length,terrainTriangles:tiles.reduce((sum,t)=>sum+t.mesh.geometry.index.count/3,0),lodUpdates:updates};}
  function dispose(){root.removeFromParent();const geometries=new Set();root.traverse(o=>{if(o.isMesh)geometries.add(o.geometry);});tiles.forEach(t=>{geometries.add(t.high);geometries.add(t.low);});geometries.add(nearCrown);geometries.add(crown);geometries.forEach(g=>g.dispose());[landMaterial,pathMaterial,bark,leaf,basalt,timber].forEach(m=>m.dispose());detail.dispose();normal.dispose();}
  return{root,update,solidAt,getStats,dispose,getBayMeshes:()=>bayMeshes,landmarks:EXPANSION_LANDMARKS,routes:EXPANSION_ROUTES};
}

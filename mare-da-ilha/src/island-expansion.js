// Original island morphology. Metres, +Z north. Not a map of a real Hawaiian island.
// The entire v0.2 training coast (z <= 92) is preserved byte-for-byte via callbacks.
export const EXPANSION = Object.freeze({ minX: -512, maxX: 512, minZ: -128, maxZ: 1152,
  playableRadius: 1100, protectedNorth: 92, blendNorth: 180, tileSize: 128,
  highSegments: 32, lowSegments: 16, detailRadius: 210, maxProps: 1040 });
const clamp = (v,a,b)=>Math.max(a,Math.min(b,v));
const smooth = (a,b,v)=>{const t=clamp((v-a)/(b-a),0,1);return t*t*(3-2*t);};
const gauss = (x,z,cx,cz,rx,rz)=>Math.exp(-(((x-cx)/rx)**2+((z-cz)/rz)**2));
const mix=(a,b,t)=>a+(b-a)*t;
const rand=(seed)=>()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;};
export const EXPANSION_LANDMARKS = Object.freeze([
  {id:'trilha-basaltos',label:'Trilha dos Basaltos',x:-85,z:190,kind:'trail'},
  {id:'mirante-enseada',label:'Mirante da Enseada',x:-126,z:307,kind:'viewpoint'},
  {id:'enseada-abrigo',label:'Enseada do Abrigo',x:-248,z:390,kind:'cove'},
  {id:'serra-vento',label:'Serra do Vento',x:94,z:548,kind:'nature'},
  {id:'praia-norte',label:'Praia da Corrente',x:112,z:908,kind:'beach'}
]);
// These are named places, not completed districts or simulated settlements.
export const EXPANSION_ROUTES = Object.freeze([
  {id:'farol-abrigo',label:'Farol → Enseada do Abrigo',halfWidth:2.25,surface:'dirt',points:[
    {x:-65,z:82},{x:-77,z:110},{x:-89,z:144},{x:-85,z:190},{x:-109,z:244},
    {x:-126,z:307},{x:-173,z:337},{x:-207,z:361},{x:-238,z:387}]},
  {id:'serra-vento',label:'Subida da Serra do Vento',halfWidth:1.5,surface:'dirt',points:[
    {x:-85,z:190},{x:-41,z:239},{x:6,z:285},{x:47,z:349},{x:35,z:408},
    {x:69,z:458},{x:57,z:507},{x:94,z:548}]}
]);
export function expansionBlend(z){return smooth(EXPANSION.protectedNorth,EXPANSION.blendNorth,z);}
export function expansionCoast(x,z){
  const nx=x/383,nz=(z-494)/453,theta=Math.atan2(nz,nx);
  const contour=1+.035*Math.sin(theta*3+.8)+.024*Math.sin(theta*7-.4);
  const ellipse=(contour-Math.hypot(nx,nz))*370;
  // A soft western indentation creates a sheltered cove, not a perfectly round coastline.
  const cove=115*gauss(x,z,-325,402,122,87);
  const exposedNotch=36*gauss(x,z,314,686,94,73);
  return ellipse-cove-exposedNotch;
}
export function expandedCoastDistance(baseCoast,x,z){
  const original=typeof baseCoast==='function'?baseCoast(x,z):baseCoast;
  if(z<=EXPANSION.protectedNorth)return original;
  return mix(original,Math.max(original,expansionCoast(x,z)),expansionBlend(z));
}
function rawExpansionHeight(x,z){
  const d=expansionCoast(x,z);
  if(d<0)return Math.max(-24,d*.19);
  const coastalRamp=d*.105;
  // Broad shield-like hills, weathered ridges, then a contrasting basalt eastern wall.
  const shield=77*gauss(x,z,54,549,174,210);
  const flank=29*gauss(x,z,-135,653,124,185);
  const ridge=23*gauss(x,z,167,711,62,150);
  const valley=15*gauss(x,z,-8,635,27,173);
  const eastWall=23*smooth(9,21,d)*(1-smooth(55,92,d))*smooth(148,235,x)*smooth(420,510,z)*(1-smooth(800,890,z));
  const strata=(1.6*Math.sin(x*.026+z*.013)+.7*Math.sin(x*.079-z*.037))*smooth(15,50,d);
  return Math.max(.02,coastalRamp+(shield+flank+ridge-valley)*smooth(20,84,d)+eastWall+strata);
}
export function expandedTerrainHeight(baseHeight,x,z){
  const original=typeof baseHeight==='function'?baseHeight(x,z):baseHeight;
  if(z<=EXPANSION.protectedNorth)return original;
  return mix(original,Math.max(original,rawExpansionHeight(x,z)),expansionBlend(z));
}
export function routeDistance(x,z,route){
  let best=Infinity,index=-1,fraction=0;
  for(let i=1;i<route.points.length;i++){
    const a=route.points[i-1],b=route.points[i],dx=b.x-a.x,dz=b.z-a.z;
    const t=clamp(((x-a.x)*dx+(z-a.z)*dz)/(dx*dx+dz*dz),0,1);
    const d=Math.hypot(x-a.x-t*dx,z-a.z-t*dz);
    if(d<best){best=d;index=i-1;fraction=t;}
  }
  return {distance:best,index,fraction};
}
export function expansionPathAt(x,z){return z>92&&EXPANSION_ROUTES.some(r=>routeDistance(x,z,r).distance<=r.halfWidth);}
export function expansionAccessAt(x,z,margin=1){
  return EXPANSION_ROUTES.some(r=>routeDistance(x,z,r).distance<=r.halfWidth+margin)||EXPANSION_LANDMARKS.some(l=>Math.hypot(x-l.x,z-l.z)<7+margin);
}
export function sampleExpansionRoute(id,terrainHeight,step=1){
  const route=EXPANSION_ROUTES.find(r=>r.id===id);if(!route)throw new Error('Unknown route '+id);
  const points=[];let distance=0,maxGrade=0,minHeight=Infinity;
  for(let i=1;i<route.points.length;i++){
    const a=route.points[i-1],b=route.points[i],length=Math.hypot(b.x-a.x,b.z-a.z),n=Math.ceil(length/Math.max(.25,step));
    for(let j=i===1?0:1;j<=n;j++){
      const x=mix(a.x,b.x,j/n),z=mix(a.z,b.z,j/n),y=terrainHeight(x,z),previous=points.at(-1);
      if(previous){const dx=Math.hypot(x-previous.x,z-previous.z);distance+=dx;maxGrade=Math.max(maxGrade,Math.abs(y-previous.y)/dx);}
      minHeight=Math.min(minHeight,y);points.push({x,y,z,distance});
    }
  }
  return {points,distance,maxGrade,minHeight};
}
export function expansionBiome(x,z,height,coast,slope=0){
  if(coast<0)return 'seabed';
  if(coast<14)return x>150&&z>380&&z<840?'black-sand':'sand';
  if((x>180&&z>400&&z<850)||slope>.6)return 'basalt';
  if(expansionPathAt(x,z))return 'trail';
  return x>0&&z>250?'wet-forest':'dry-grass';
}
export function expansionColor(x,z,height,coast,slope=0){
  const biome=expansionBiome(x,z,height,coast,slope);
  const palette={seabed:[.30,.35,.29],sand:[.76,.69,.52],'black-sand':[.19,.20,.19],basalt:[.24,.27,.25],trail:[.47,.40,.28],'wet-forest':[.22,.34,.22],'dry-grass':[.39,.43,.25]};
  const c=palette[biome];
  const noise=.94+.055*Math.sin(x*.53+z*.37)*Math.cos(z*.31-x*.17)+.025*Math.sin(z*2.3+x*1.7);
  return c.map(v=>v*noise);
}
export function makeExpansionProps(terrainHeight,coastDistance,seed=427,max=EXPANSION.maxProps){
  const random=rand(seed),props=[];
  // Candidate pools are finite. Clumps have empty meadow gaps rather than a uniform scatter.
  for(let i=0;i<max*4&&props.length<max;i++){
    const x=(random()-.5)*830,z=150+random()*815,h=terrainHeight(x,z),coast=coastDistance(x,z);
    if(h<1||coast<6||expansionAccessAt(x,z,1.9))continue;
    const density=.5+.24*Math.sin(x*.037)*Math.sin(z*.031)+.26*Math.sin(x*.014+z*.019);
    if(random()>density)continue;
    const slope=Math.hypot(terrainHeight(x+1,z)-terrainHeight(x-1,z),terrainHeight(x,z+1)-terrainHeight(x,z-1))/2;
    const biome=expansionBiome(x,z,h,coast,slope);
    const type=biome==='basalt'||biome==='black-sand'?'rock':coast<35?'palm':biome==='wet-forest'?'tree':random()>.65?'tree':'shrub';
    const scale=type==='rock'?1.2+random()*4:type==='palm'?3.8+random()*2.5:type==='tree'?5+random()*5:1.1+random()*1.5;
    props.push({x,y:h,z,type,scale,yaw:random()*Math.PI*2,radius:type==='tree'?.38: type==='palm'?.27:type==='rock'?scale*.55:0,shade:.8+random()*.3});
  }
  return props;
}
export function createExpansionSolids(props){
  const cells=new Map(),size=24;
  for(const p of props){if(p.radius<=0)continue;const key=`${Math.floor(p.x/size)},${Math.floor(p.z/size)}`;if(!cells.has(key))cells.set(key,[]);cells.get(key).push(p);}
  return (x,z,radius=.2)=>{
    const cx=Math.floor(x/size),cz=Math.floor(z/size);
    for(let dz=-1;dz<=1;dz++)for(let dx=-1;dx<=1;dx++)for(const p of cells.get(`${cx+dx},${cz+dz}`)||[])if((x-p.x)**2+(z-p.z)**2<(p.radius+radius)**2)return true;
    return false;
  };
}
export const ISLAND_REFERENCE_NOTES=Object.freeze([
  {url:'https://www.nps.gov/thingstodo/walk-to-holei-sea-arch.htm',use:'Sea-eroded basalt cliffs inform original coast relief; no source photographs used.'},
  {url:'https://www.usgs.gov/observatories/hvo/news/volcano-watch-complex-interactions-between-air-and-land-help-shape-hawaii',use:'Wet windward ridges and drier gentle leeward slopes inform biome contrast, not a geographic reproduction.'}
]);

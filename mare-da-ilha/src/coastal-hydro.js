/** Shore optical state and local board wake. Shared wave elevations stay in world.js.
 * SI metres/seconds; not a fluid/foam solver. Persistent effects are bounded.
 */
const clamp=(x,a,b)=>Math.max(a,Math.min(b,x));
const smooth=(a,b,x)=>{const u=clamp((x-a)/(b-a),0,1);return u*u*(3-2*u);};

export function coastalFoam(w) {
  const depth=w.depth, br=w.breaking;
  // Crest front spills while its back leaves a moving widening ribbon of bubbles.
  const fast=Math.max(.85,w.phaseSpeed-Math.max(0,w.currentZ)*.58);
  const age=Math.max(0,-w.crestDistance/fast);
  const rear=1-smooth(-1.8,.5,w.crestDistance);
  const life=smooth(.03,.19,age)*(1-smooth(.4,2.9,age))*Math.exp(-age*.43);
  const crest=(1-smooth(.6,3.8,Math.abs(w.crestDistance-1.05)))*smooth(.15,1.2,depth)*br;
  const back=br*rear*life*(1-smooth(3.1,5.1,depth));
  const swash=(1-smooth(.055,.38,depth))*smooth(.006,.11,depth)*smooth(.025,.3,Math.max(0,w.height));
  return clamp(Math.max(w.foam*.42,crest*.96)+back*.91+swash*.72,0,1);
}

export function shoreWetness(x,z,t,bed,readWave) {
  if(bed.ground>.42||bed.ground<-.62)return 0;
  // Shallow film darkens previously washed sand for several seconds after the trough.
  const now=readWave(x,z,t,bed).depth;
  if(now>.065)return 1;
  const prev1=readWave(x,z,t-.54,bed).depth, prev2=readWave(x,z,t-1.45,bed).depth, prev3=readWave(x,z,t-3.3,bed).depth;
  return Math.max(smooth(.002,.065,now),smooth(.004,.078,prev1)*.85,smooth(.01,.095,prev2)*.61,smooth(.017,.11,prev3)*.31);
}

export function createWake(max=70) {
  return { points:Array.from({length:clamp(Math.floor(max)||70,1,96)},()=>({active:false})), cursor:0,last:null,lastTime:null };
}

export function stepWake(wake,s,waveAt) {
  if(!Number.isFinite(s.time)||s.time===wake.lastTime)return wake;
  const elapsed=wake.lastTime===null?0:clamp(s.time-wake.lastTime,0,.1);
  wake.lastTime=s.time;
  for(const p of wake.points) if(p.active){
    if(s.time-p.born>=p.life){p.active=false;continue;}
    const w=waveAt(p.x,p.z,s.time);if(w.depth<.036){p.active=false;continue;}
    p.x+=w.currentX*elapsed*.63;p.z+=w.currentZ*elapsed*.63;
    p.y=w.height+.017;p.nx=w.nx;p.ny=w.ny;p.nz=w.nz;
  }
  const prev=wake.last;
  const moved=prev?Math.hypot(s.x-prev.x,s.z-prev.z):0;
  const valid=(s.mode==='ride'||s.mode==='paddle')&&s.speed>1.15&&s.waterDepth>.14;
  if(!valid||!prev||s.motionRevision!==prev.revision||moved>3.0){
    wake.last={x:s.x,z:s.z,revision:s.motionRevision};return wake;
  }
  const interval=s.mode==='ride'?.51:.75;if(moved<interval)return wake;
  wake.last={x:s.x,z:s.z,revision:s.motionRevision};
  const p=wake.points[wake.cursor];wake.cursor=(wake.cursor+1)%wake.points.length;
  const lx=Math.cos(s.yaw),lz=-Math.sin(s.yaw),body=s.mode==='ride'?1:.62;
  const turn=s.mode==='ride'?s.railTurn:null;
  const spray=clamp(turn?.spray||0,0,1);
  const rail=(s.lean||0)*.38+(turn?.side||0)*spray*.12;
  const side=s.mode==='ride'?rail+(wake.cursor%2?-.15:.15):(wake.cursor%2?-.29:.29);
  const x=s.x-Math.sin(s.yaw)*.57+lx*side,z=s.z-Math.cos(s.yaw)*.57+lz*side;
  const wave=waveAt(x,z,s.time);
  Object.assign(p,{active:true,x,z,y:wave.height+.017,born:s.time,life:(1.46+Math.min(1,s.speed*.13))*body,
    width:(.27+Math.abs(s.lean||0)*.33+spray*.22)*body,length:(.65+Math.min(1,s.speed*.09))*body,yaw:s.yaw,nx:wave.nx,ny:wave.ny,nz:wave.nz});
  return wake;
}

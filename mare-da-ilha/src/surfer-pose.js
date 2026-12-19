// Original, renderer-independent adult surfer animation. Visual only: never writes simulation.
const clamp=(x,a,b)=>Math.max(a,Math.min(b,x));
const ease=x=>{x=clamp(x,0,1);return x*x*(3-2*x);};
const add=(a,b)=>a.map((v,i)=>v+b[i]);
const sub=(a,b)=>a.map((v,i)=>v-b[i]);
const mul=(a,s)=>a.map(v=>v*s);
const dot=(a,b)=>a.reduce((r,v,i)=>r+v*b[i],0);
const norm=a=>{const d=Math.hypot(...a);return d>1e-8?mul(a,1/d):[0,1,0];};
const mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*t);
export const SURFER_DIMENSIONS=Object.freeze({height:1.79,upperArm:.31,forearm:.29,thigh:.44,calf:.43,deck:.075,popDuration:.82});
// Two-link IK, with a stable bend pole. Clamps unreachable targets, never stretches bones.
export function solveLimb(origin,target,pole,a,b){
 const delta=sub(target,origin),n=norm(delta),d=clamp(Math.hypot(...delta),Math.abs(a-b)+.0001,a+b-.0001);
 const base=dot(pole,n),bend=norm(sub(pole,mul(n,base)));
 const along=(a*a-b*b+d*d)/(2*d),height=Math.sqrt(Math.max(0,a*a-along*along));
 return {joint:add(origin,add(mul(n,along),mul(bend,height))),end:add(origin,mul(n,d))};
}
function idle(s){
 const walk=s.mode==='walk'||s.mode==='landed',amount=walk?clamp(Math.abs(s.speed||0)/4,0,1):0;
 const cycle=(s.time||0)*(5+amount*3.2),gait=Math.sin(cycle)*.31*amount,bob=Math.cos(cycle*2)*.018*amount;
 return{pelvis:[0,.89+bob,0],chest:[0,1.37+bob,.025],head:[0,1.64+bob,.04],
  leftHip:[-.12,.88+bob,0],rightHip:[.12,.88+bob,0],leftShoulder:[-.225,1.36+bob,.01],rightShoulder:[.225,1.36+bob,.01],
  leftFoot:[-.12,.035+Math.max(0,Math.cos(cycle))*.10*amount,gait],rightFoot:[.12,.035+Math.max(0,-Math.cos(cycle))*.10*amount,-gait],
  leftHand:[-.27,.83,-gait*.65],rightHand:[.48,1.12,.05],kneePole:[0,.05,1],elbowPole:[0,.12,-1],
  footYaw:[0,0],headYaw:0,bodyYaw:0,phase:amount>.08?'walk':'idle',boardVisible:true,boardPosition:[.52,.86,.03],boardRotation:[0,0,Math.PI/2]};
}
function paddle(s){
 const moving=clamp(Math.abs(s.speed||0)/1.6,0,1),phase=(s.phase??s.time*4.3)||0;
 const hand=side=>{const a=phase+(side>0?Math.PI:0);return[side*(.34+Math.max(0,Math.sin(a))*.12),.08+Math.sin(a)*.25* moving,.43+Math.cos(a)*.49*moving];};
 return{pelvis:[0,.21,-.20],chest:[0,.31,.43],head:[0,.43,.69],leftHip:[-.12,.20,-.2],rightHip:[.12,.20,-.2],leftShoulder:[-.225,.30,.48],rightShoulder:[.225,.30,.48],
  leftFoot:[-.11,.15,-1.03],rightFoot:[.11,.15,-1.03],leftHand:hand(-1),rightHand:hand(1),kneePole:[0,1,0],elbowPole:[0,1,-.1],
  footYaw:[0,0],headYaw:0,bodyYaw:0,phase:'paddle',boardVisible:true,boardPosition:[0,0,0],boardRotation:[s.pitch||0,0,s.roll||0]};
}
function ride(s){
 const lean=clamp(s.lean||0,-1,1),load=clamp(Math.abs(lean)*.10+(s.balance||0)*.025,0,.14),y=.68-load;
 const yaw=1.08-lean*.20,c=Math.cos(yaw),n=Math.sin(yaw),pelvis=[lean*.14,y,-.08],chest=[lean*.20,y+.43,.08+Math.abs(lean)*.04];
 const joint=(p,side,w)=>[p[0]+side*c*w,p[1],p[2]-side*n*w];
 const pose={pelvis,chest,head:[lean*.18,y+.69,.14],leftHip:joint(pelvis,-1,.12),rightHip:joint(pelvis,1,.12),leftShoulder:joint(chest,-1,.23),rightShoulder:joint(chest,1,.23),
  leftFoot:[-.055,.075,.51],rightFoot:[.065,.075,-.56],leftHand:[-.36+lean*.12,y+.18,.54],rightHand:[.40+lean*.1,y+.33,-.35],
  kneePole:[.85,.03,.2],elbowPole:[0,-1,-.2],footYaw:[1.03,1.25],headYaw:lean*.25,bodyYaw:yaw,phase:Math.abs(lean)>.12?'carve':'ride',boardVisible:true,boardPosition:[0,0,0],boardRotation:[s.pitch||0,0,s.roll||0]};
 // Anchored feet are the constraint; hips and shoulders move independently around them.
 // Signs follow the physical inside rail; this is not a clock-driven trick clip.
 const r=s.railTurn;
 if(!r||(!(r.pressure>.012)&&!(r.crouch>.012)))return pose;
 const side=r.side,p=r.pressure,crouch=r.crouch,rear=r.rear-.50;
 const torsoYaw=yaw+r.torso*.64,pelvisYaw=yaw+r.torso*.20;
 const lift=(r.move==='top'||r.move==='cutback')?p*Math.max(0,1-crouch):0;
 const hips=[lean*.13+side*p*.095,y-.13*crouch,-.08-.54*rear];
 const ribs=[lean*.17+side*(.22*crouch-.08*lift),hips[1]+.42+.08*lift,.085-.24*rear+.08*crouch];
 const point=(o,az,x)=>[o[0]+Math.cos(az)*x,o[1],o[2]-Math.sin(az)*x];
 pose.pelvis=hips;pose.chest=ribs;pose.bodyYaw=torsoYaw;pose.pelvisYaw=pelvisYaw;
 pose.leftHip=point(hips,pelvisYaw,-.12);pose.rightHip=point(hips,pelvisYaw,.12);
 pose.leftShoulder=point(ribs,torsoYaw,-.23);pose.rightShoulder=point(ribs,torsoYaw,.23);
 pose.head=[ribs[0]-.035*side*p,ribs[1]+.256,.15-.24*rear+.08*crouch];
 pose.headYaw+=r.torso*.72;pose.footYaw=[1.03+r.torso*.08,1.25+r.torso*.14];
 const left=side<0?'leftHand':'rightHand',right=side<0?'rightHand':'leftHand';
 pose[left]=[side*(.38+.16*p)+lean*.10,hips[1]+.15-.16*crouch+.18*lift,.22+.14*crouch];
 pose[right]=[-side*(.36+.09*p)+lean*.12,hips[1]+.32+.11*lift,.02-.22*crouch];
 pose.kneePole=[.85+side*.15*p,.03,.2+.24*rear];
 if(r.move)pose.phase=(r.move==='bottom'?'bottom-turn':r.move==='cutback'?'cutback':'top-turn')+'-'+r.stage;
 return pose;
}
function blend(a,b,t){
 const out={}; for(const k of Object.keys(b)){out[k]=Array.isArray(b[k])?mix(a[k],b[k],t):typeof b[k]==='number'?(a[k]??a.bodyYaw??b[k])+(b[k]-(a[k]??a.bodyYaw??b[k]))*t:b[k];}return out;
}
export function sampleSurferPose(s){
 const t=Math.max(0,s.modeTime??s.rideTime??0);let p;
 if(s.mode==='paddle'||['paddle_out','paddle_home','lineup','takeoff'].includes(s.mode))p=paddle(s);
 else if(s.mode==='ride'){
  const prone=paddle(s),standing=ride(s);
  // Palms first, then feet under hips, then hands release. Contact is measurable by phase.
  const push={...prone,pelvis:[0,.40,-.24],chest:[0,.52,.35],head:[0,.74,.61],leftHip:[-.12,.40,-.24],rightHip:[.12,.40,-.24],leftShoulder:[-.225,.52,.35],rightShoulder:[.225,.52,.35],leftHand:[-.245,.075,.48],rightHand:[.245,.075,.48]};
  const tuck={...standing,pelvis:[.04,.48,-.10],chest:[.07,.61,.19],head:[.06,.85,.32],leftHip:[-.03,.48,-.02],rightHip:[.11,.48,-.18],leftShoulder:[-.18,.61,.30],rightShoulder:[.23,.61,.30],leftHand:push.leftHand,rightHand:push.rightHand};
  p=t<.18?blend(prone,push,ease(t/.18)):t<.48?blend(push,tuck,ease((t-.18)/.30)):t<.82?blend(tuck,standing,ease((t-.48)/.34)):standing;
  if(t<.82)p.phase=t<.18?'pop-plant':t<.48?'pop-tuck':'pop-rise';
 }else if(s.mode==='wipeout'){
  const fallen={...paddle(s),pelvis:[-.58,.11,-.1],chest:[-.85,.18,.32],head:[-.88,.44,.63],leftHip:[-.72,.10,-.1],rightHip:[-.45,.1,-.1],leftShoulder:[-1.04,.18,.32],rightShoulder:[-.66,.18,.32],leftFoot:[-.3,-.02,-.8],rightFoot:[-.02,.10,-.6],leftHand:[-1.30,.12,.10],rightHand:[-.30,.1,.5],boardPosition:[.2,.10,0],boardRotation:[(s.pitch||0)+Math.sin(t*3)*.12,0,(s.roll||0)-.2],phase:t<.8?'fall':'float'};
  p=blend(ride({...s,modeTime:10}),fallen,ease(t/.8));p.phase=fallen.phase;
 }else if(s.mode==='bike'||s.mode==='skate'){
  p=ride({...s,modeTime:10});const bike=s.mode==='bike';p.phase=s.mode;p.bodyYaw=0;p.boardVisible=false;
  if(bike){p.pelvis=[0,1.06,-.15];p.chest=[0,1.40,.10];p.head=[0,1.65,.20];p.leftHip=[-.13,1.06,-.15];p.rightHip=[.13,1.06,-.15];p.leftShoulder=[-.22,1.4,.1];p.rightShoulder=[.22,1.4,.1];p.leftHand=[-.28,1.18,.61];p.rightHand=[.28,1.18,.61];const a=s.time*6.2;p.leftFoot=[-.16,.53+Math.sin(a)*.15,Math.cos(a)*.15];p.rightFoot=[.16,.53-Math.sin(a)*.15,-Math.cos(a)*.15];p.kneePole=[0,0,1];p.footYaw=[0,0];}
 }else p=idle(s);
 // Rig segments use the same joints in all modes. Bend poles avoid knee flips.
 const l=solveLimb(p.leftHip,p.leftFoot,p.kneePole,.44,.43),r=solveLimb(p.rightHip,p.rightFoot,p.kneePole,.44,.43);
 const al=solveLimb(p.leftShoulder,p.leftHand,add(p.elbowPole,[-.3,0,0]),.31,.29),ar=solveLimb(p.rightShoulder,p.rightHand,add(p.elbowPole,[.3,0,0]),.31,.29);
 p.pelvisYaw??=p.bodyYaw;
 p.leftKnee=l.joint;p.rightKnee=r.joint;p.leftFoot=l.end;p.rightFoot=r.end;p.leftElbow=al.joint;p.rightElbow=ar.joint;p.leftHand=al.end;p.rightHand=ar.end;
 return p;
}
export function blendSurferPose(a,b,t){return blend(a,b,clamp(t,0,1));}

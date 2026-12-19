import * as T from 'three/webgpu';
import { sampleSurferPose, blendSurferPose } from './surfer-pose.js';
// Authored procedural art: no borrowed game models, textures, fonts or runtime downloads.
const Y=new T.Vector3(0,1,0),V=new T.Vector3(),W=new T.Vector3(),Q=new T.Quaternion();
function surface(rings,segments=16){
 const v=[],uv=[],ix=[];for(let j=0;j<rings.length;j++){const [y,rx,rz,cz=0]=rings[j];for(let i=0;i<=segments;i++){const a=i/segments*Math.PI*2;v.push(Math.sin(a)*rx,y,Math.cos(a)*rz+cz);uv.push(i/segments,j/(rings.length-1));}}
 for(let j=0;j<rings.length-1;j++)for(let i=0;i<segments;i++){const a=j*(segments+1)+i,b=a+segments+1;ix.push(a,a+1,b,a+1,b+1,b);}
 const start=v.length/3;v.push(0,rings[0][0],rings[0][3]||0,0,rings.at(-1)[0],rings.at(-1)[3]||0);uv.push(.5,0,.5,1);for(let i=0;i<segments;i++){ix.push(start,i+1,i);const t=(rings.length-1)*(segments+1)+i;ix.push(start+1,t,t+1);}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(v,3));g.setAttribute('uv',new T.Float32BufferAttribute(uv,2));g.setIndex(ix);g.computeVertexNormals();return g;
}
export function createSurfboardGeometry(){
 const v=[],uv=[],ix=[],n=48,m=16;
 // Longitudinal sections: soft rails, shallow double-concave underside, rising nose rocker.
 for(let j=0;j<=n;j++){const u=j/n,z=-1.29+u*2.69;
  const width=.292*Math.pow(Math.sin(Math.PI*u),.55)*(1-.08*u);
  const rocker=.025+Math.pow(Math.max(0,(u-.55)/.45),2)*.105+Math.pow(Math.max(0,(.15-u)/.15),2)*.018;
  for(let i=0;i<=m;i++){const a=i/m*Math.PI*2,x=Math.sin(a)*Math.max(.004,width),side=Math.cos(a);const y=rocker+side*(side>0?.048:.037)-Math.max(0,-side)*Math.pow(Math.sin(a*2),2)*.005;
   v.push(x,y,z);uv.push(i/m,u);}
 }
 for(let j=0;j<n;j++)for(let i=0;i<m;i++){const a=j*(m+1)+i,b=a+m+1;ix.push(a,b,a+1,b,b+1,a+1);}
 const cap=v.length/3;for(const j of[0,n]){const a=j*(m+1)*3;let y=0;for(let i=0;i<m;i++)y+=v[a+i*3+1];v.push(0,y/m,v[a+2]);uv.push(.5,j/n);}for(let i=0;i<m;i++){ix.push(cap,i,i+1);const a=n*(m+1)+i;ix.push(cap+1,a+1,a);}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(v,3));g.setAttribute('uv',new T.Float32BufferAttribute(uv,2));g.setIndex(ix);g.computeVertexNormals();return g;
}
function panelTexture(){
 if(typeof document==='undefined')return null;
 const c=document.createElement('canvas');c.width=128;c.height=128;const x=c.getContext('2d');x.fillStyle='#faf7ee';x.fillRect(0,0,128,128);
 // Subtle wax fibres. Deterministic, no grain shimmer or full-screen post-process.
 for(let i=0;i<650;i++){const a=(i*47)%128,b=(i*79)%128;x.fillStyle=i%2?'rgba(93,85,71,.055)':'rgba(255,255,255,.6)';x.fillRect(a,b,2,1);}
 const t=new T.CanvasTexture(c);t.wrapS=t.wrapT=T.RepeatWrapping;t.repeat.set(2,8);t.colorSpace=T.SRGBColorSpace;return t;
}
export function createSurferRig(profile={}){
 const root=new T.Group();root.name='surfer-articulated';root.userData.dynamic=true;
 const hull=new T.Group(),body=new T.Group();root.add(hull,body);
 const resources=[],materials=[],details=[];let previous=null,lastTime=NaN,lastRevision=NaN,quality='alto';
 const material=(color,roughness=.7,extra={})=>{const m=new T.MeshStandardMaterial({color,roughness,metalness:0,...extra});materials.push(m);return m;};
 const skin=material(profile.skin||'#ab795b',.66),top=material(profile.top||'#193c49',.88),seam=material('#5c9395',.82),shorts=material(profile.bottom||'#c76342',.84),hair=material(profile.hair||'#302c28',.93),sole=material(profile.skin||'#ab795b',.78);
 const ivory=material(profile.board||'#ede9d9',.31),rail=material('#d3663c',.42),carbon=material('#18353b',.71),wax=panelTexture();if(wax){ivory.map=wax;resources.push(wax);}
 const geo=g=>{resources.push(g);return g;};
 const ellipsoid=geo(new T.SphereGeometry(1,12,8));
 function piece(g,m,parent=body){const o=new T.Mesh(g,m);o.castShadow=true;o.receiveShadow=true;parent.add(o);return o;}
 function ell(m,sx,sy,sz,parent=body){const o=piece(ellipsoid,m,parent);o.scale.set(sx,sy,sz);return o;}
 const board=piece(geo(createSurfboardGeometry()),ivory,hull);board.name='shortboard-volume';
 const stripGeo=geo(new T.BoxGeometry(.022,.006,2.30)),stringer=piece(stripGeo,rail,hull);stringer.position.set(0,.077,-.045);
 const pad=ell(carbon,.183,.012,.29,hull);pad.position.set(0,.075,-.69);
 for(let j=0;j<7;j++){const grip=piece(geo(new T.BoxGeometry(.30,.012,.007)),rail,hull);grip.position.set(0,.085,-.88+j*.064);details.push(grip);}
 const finShape=new T.Shape();finShape.moveTo(-.12,0);finShape.quadraticCurveTo(.12,-.02,.16,-.23);finShape.quadraticCurveTo(-.04,-.18,-.12,0);
 const fg=geo(new T.ExtrudeGeometry(finShape,{depth:.018,bevelEnabled:true,bevelThickness:.004,bevelSize:.004,bevelSegments:1,steps:1,curveSegments:6}));fg.rotateY(Math.PI/2);
 for(const [x,z]of[[0,-1.05],[-.17,-.79],[.17,-.79]]){const fin=piece(fg,carbon,hull);fin.position.set(x,-.01,z);}
 const torso=piece(geo(surface([[0,.125,.095],[.07,.148,.105],[.20,.17,.112],[.37,.218,.13],[.45,.234,.122],[.51,.19,.095],[.55,.07,.065]],20)),top);
 const pelvis=piece(geo(surface([[-.10,.14,.104],[0,.173,.12],[.10,.155,.113],[.16,.137,.10]],16)),shorts);
 const collar=ell(seam,.087,.024,.075);const neck=ell(skin,.065,.092,.066);
 const headGroup=new T.Group();body.add(headGroup);
 const head=piece(geo(surface([[-.16,.045,.05,.008],[-.12,.085,.065,.018],[-.05,.106,.092,.014],[.04,.11,.101],[.12,.089,.085,-.008],[.17,.023,.026,-.013]],20)),skin,headGroup);
 const hairCap=piece(geo(surface([[.045,.112,.096,-.015],[.11,.10,.089,-.012],[.16,.075,.067,-.018],[.19,.008,.01,-.02]],20)),hair,headGroup);
 const nose=ell(skin,.018,.032,.027,headGroup);nose.position.set(0,-.01,.105);details.push(nose);
 for(const side of[-1,1]){const ear=ell(skin,.024,.044,.027,headGroup);ear.position.set(side*.109,-.015,0);details.push(ear);const eye=ell(carbon,.012,.006,.004,headGroup);eye.position.set(side*.038,.02,.098);details.push(eye);}
 const longHair=profile.gender==='woman';if(longHair){const knot=ell(hair,.07,.075,.08,headGroup);knot.position.set(0,.12,-.10);}
 const limbGeo=geo(surface([[0,.64,.70],[.08,.91,.93],[.38,1,1],[.74,.87,.86],[1,.64,.68]],12));
 const limb=(m,r)=>{const o=piece(limbGeo,m);o.userData.radius=r;return o;};
 const leg=[],arm=[];
 for(const side of[-1,1]){
  const thigh=limb(skin,.079),calf=limb(skin,.059),knee=ell(skin,.063,.067,.065),short=limb(shorts,.097);
  const foot=piece(geo(surface([[0,.035,.068,.07],[.025,.047,.124,.05],[.06,.044,.108,.04],[.09,.027,.046,-.006]],12)),sole);const ankle=ell(skin,.042,.055,.046);
  const shoulder=ell(top,.061,.065,.065),upper=limb(skin,.050),fore=limb(skin,.041),elbow=ell(skin,.041,.044,.043),sleeve=limb(top,.062),hand=ell(skin,.042,.025,.085),thumb=ell(skin,.020,.022,.042);details.push(thumb);
  leg.push({side,thigh,calf,knee,short,foot,ankle});arm.push({side,shoulder,upper,fore,elbow,sleeve,hand,thumb});
 }
 // Flexible safety leash follows the rear ankle. Geometry updated in place, one draw call.
 const leashPoints=new Float32Array(19*3),leashGeo=geo(new T.BufferGeometry());leashGeo.setAttribute('position',new T.BufferAttribute(leashPoints,3));
 const leashMat=new T.LineBasicMaterial({color:'#344649'});materials.push(leashMat);const leash=new T.Line(leashGeo,leashMat);body.add(leash);details.push(leash);
 function place(o,p){o.position.fromArray(p);}
 function segment(o,a,b,fraction=1){V.fromArray(b).sub(W.fromArray(a));const d=V.length()*fraction;o.position.fromArray(a);o.quaternion.setFromUnitVectors(Y,V.normalize());o.scale.set(o.userData.radius,d,o.userData.radius);}
 // CPU-batched articulated meshes: one draw per material, rather than 50 per rider.
 // The low-poly source parts remain authoritative; only their small vertex buffers are transformed.
 const sourceRoot=new T.Group();sourceRoot.visible=false;root.remove(hull,body);sourceRoot.add(hull,body);root.add(sourceRoot);
 const materialParts=new Map();sourceRoot.traverse(o=>{if(o.isMesh){if(!materialParts.has(o.material))materialParts.set(o.material,[]);materialParts.get(o.material).push(o);}});
 const batches=[];const inverse=new T.Matrix4(),local=new T.Matrix4(),normalMatrix=new T.Matrix3();
 for(const [mat,parts]of materialParts){
  const positions=[],normals=[],uvs=[],indices=[],entries=[];let offset=0;
  for(const part of parts){const g=part.geometry,p=g.attributes.position,n=g.attributes.normal,uv=g.attributes.uv;entries.push({part,offset,count:p.count});for(let i=0;i<p.count;i++){positions.push(p.getX(i),p.getY(i),p.getZ(i));normals.push(n.getX(i),n.getY(i),n.getZ(i));uvs.push(uv?uv.getX(i):0,uv?uv.getY(i):0);}const ix=g.index?g.index.array:Array.from({length:p.count},(_,i)=>i);for(const i of ix)indices.push(offset+i);offset+=p.count;}
  const g=geo(new T.BufferGeometry());g.setAttribute('position',new T.Float32BufferAttribute(positions,3).setUsage(T.DynamicDrawUsage));g.setAttribute('normal',new T.Float32BufferAttribute(normals,3).setUsage(T.DynamicDrawUsage));g.setAttribute('uv',new T.Float32BufferAttribute(uvs,2));g.setIndex(indices);const output=piece(g,mat,root);output.frustumCulled=false;batches.push({g,entries});
 }
 // Leash shares the body frame but stays one cheap line, not part of the solid mesh batches.
 body.remove(leash);const leashFrame=new T.Group();leashFrame.add(leash);root.add(leashFrame);
 function bake(){sourceRoot.updateMatrixWorld(true);inverse.copy(root.matrixWorld).invert();for(const {g,entries}of batches){const out=g.attributes.position.array,no=g.attributes.normal.array;for(const {part,offset,count}of entries){let shown=part.visible,parent=part.parent;while(parent&&parent!==sourceRoot){shown=shown&&parent.visible;parent=parent.parent;}local.multiplyMatrices(inverse,part.matrixWorld);normalMatrix.getNormalMatrix(local);const m=local.elements,n=normalMatrix.elements,p=part.geometry.attributes.position.array,nor=part.geometry.attributes.normal.array;for(let i=0;i<count;i++){const j=i*3,k=(offset+i)*3,x=p[j],y=p[j+1],z=p[j+2];out[k]=shown?m[0]*x+m[4]*y+m[8]*z+m[12]:0;out[k+1]=shown?m[1]*x+m[5]*y+m[9]*z+m[13]:0;out[k+2]=shown?m[2]*x+m[6]*y+m[10]*z+m[14]:0;const nx=nor[j],ny=nor[j+1],nz=nor[j+2];no[k]=n[0]*nx+n[3]*ny+n[6]*nz;no[k+1]=n[1]*nx+n[4]*ny+n[7]*nz;no[k+2]=n[2]*nx+n[5]*ny+n[8]*nz;}}g.attributes.position.needsUpdate=true;g.attributes.normal.needsUpdate=true;}leashFrame.rotation.copy(body.rotation);}
 let current;
 function update(s){
  const target=sampleSurferPose(s),dt=Number.isFinite(lastTime)?Math.max(0,Math.min(.1,s.time-lastTime)):0;
  const reset=!previous||s.motionRevision!==lastRevision||s.time<lastTime;
  // Taking off has authored contact phases. In those phases no global lag separates hands/feet from deck.
  current=reset||target.phase.startsWith('pop-')?target:blendSurferPose(previous,target,1-Math.exp(-dt*20));previous=current;lastTime=s.time;lastRevision=s.motionRevision;
  root.position.set(s.x,s.y+(['ride','wipeout'].includes(s.mode)&&Number.isFinite(s.boardSeat)?s.boardSeat:['walk','landed','bike','skate'].includes(s.mode)?0:.10),s.z);root.rotation.y=s.yaw;root.scale.setScalar((profile.height||1.79)/1.79);
  hull.visible=current.boardVisible;hull.position.fromArray(current.boardPosition);hull.rotation.fromArray([...current.boardRotation,'XYZ']);
  const onBoard=['paddle','ride','paddle_out','paddle_home','lineup','takeoff'].includes(s.mode);
  body.rotation.set(onBoard?(s.pitch||0):0,0,onBoard?(s.roll||0):0);
  place(pelvis,current.pelvis);pelvis.rotation.set(0,current.pelvisYaw??current.bodyYaw,0);
  // Anatomical up-axis follows the spine, including prone and pop. Ring model retains adult proportions.
  V.fromArray(current.chest).sub(W.fromArray(current.pelvis));torso.position.fromArray(current.pelvis);torso.quaternion.setFromUnitVectors(Y,V.clone().normalize());Q.setFromAxisAngle(Y,current.bodyYaw);torso.quaternion.multiply(Q);torso.scale.set(1,Math.max(.40,V.length())/.45,1);
  const collarPos=current.pelvis.map((n,i)=>n+(current.chest[i]-n)*1.13),headBase=current.head.map((n,i)=>n+(i===1?-.13:0));
  place(collar,collarPos);collar.quaternion.copy(torso.quaternion);neck.position.fromArray(collarPos).lerp(W.fromArray(headBase),.5);V.fromArray(headBase).sub(W.fromArray(collarPos));neck.quaternion.setFromUnitVectors(Y,V.clone().normalize());neck.scale.set(.061,Math.max(.04,V.length()*.5+.018),.064);
  headGroup.position.fromArray(current.head);headGroup.rotation.set(s.mode==='paddle'?-.10:0,current.headYaw,0);
  for(const l of leg){const k=l.side<0?'left':'right',hip=current[k+'Hip'],kneePos=current[k+'Knee'],footPos=current[k+'Foot'];segment(l.thigh,hip,kneePos);segment(l.calf,kneePos,footPos);segment(l.short,hip,kneePos,.55);place(l.knee,kneePos);place(l.ankle,footPos);place(l.foot,footPos);l.foot.rotation.set(onBoard&&s.mode!=='ride'?Math.PI*.45:0,current.footYaw[l.side<0?0:1],0);}
  for(const a of arm){const k=a.side<0?'left':'right',sh=current[k+'Shoulder'],el=current[k+'Elbow'],hand=current[k+'Hand'];place(a.shoulder,sh);segment(a.upper,sh,el);segment(a.fore,el,hand);segment(a.sleeve,sh,el,.48);place(a.elbow,el);place(a.hand,hand);a.hand.rotation.set(0,s.mode==='ride'?a.side*.7:0,0);place(a.thumb,[hand[0]-a.side*.040,hand[1]-.008,hand[2]+.027]);}
  const tail=[0,.09,-1.08],ankle=current.rightFoot;
  for(let i=0;i<19;i++){const t=i/18;leashPoints[i*3]=tail[0]+(ankle[0]-tail[0])*t+Math.sin(t*Math.PI)*.19;leashPoints[i*3+1]=tail[1]+(ankle[1]-tail[1])*t+Math.sin(t*Math.PI)*.09;leashPoints[i*3+2]=tail[2]+(ankle[2]-tail[2])*t;}
  leash.visible=quality==='alto'&&(s.mode==='ride'||s.mode==='paddle');leashGeo.attributes.position.needsUpdate=true;leashGeo.computeBoundingSphere();
  root.updateMatrixWorld(true);bake();
  root.userData.animation={phase:current.phase,mode:s.mode,boardVisible:hull.visible,bodyVisible:body.visible,popDuration:.82};
 }
 let lastFinish=null;
 return{root,update,setFinish(f){if(lastFinish===f)return;lastFinish=f;ivory.color.set(f?.deck||profile.board||'#ede9d9');rail.color.set(f?.stripe||'#d3663c');},setQuality(q){quality=q;details.forEach(o=>o.visible=q!=='leve');},getPose(){return current?structuredClone(current):null;},getStats(){let triangles=0,vertices=0;for(const b of batches){triangles+=(b.g.index?.count||0)/3;vertices+=b.g.attributes.position.count;}return{boardDeck:ivory.color.getHexString(),boardStripe:rail.color.getHexString(),draws:batches.length+(leash.visible?1:0),triangles,vertices,phase:current?.phase,quality};},dispose(){root.removeFromParent();resources.forEach(r=>r.dispose());materials.forEach(m=>m.dispose());}};
}

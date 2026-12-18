import * as T from 'three/webgpu';
/** Renderer is separated so the pure model/tests have no Three.js dependency.
 * Contact shading/rims visualize bounded shallow imprints; the large island mesh is not remeshed.
 */
export function createMobilityVisuals(scene, terrainHeight) {
  const root = new T.Group(); root.userData.dynamic = true; root.name = 'land-mobility'; scene.add(root);
  const material = (color, roughness = .7) => new T.MeshStandardMaterial({ color, roughness });
  const tire = material('#293135', .95), metal = material('#b7c1bc', .35), dark = material('#2c484a'), red = material('#c16043'), wood = material('#d4b17a'), deckMat = material('#34696f');
  function mesh(parent, geo, mat, x = 0, y = 0, z = 0) {
    const o = new T.Mesh(geo, mat); o.position.set(x, y, z); o.castShadow = true; parent.add(o); return o;
  }
  function tube(parent, a, b, radius, mat) {
    const av = new T.Vector3(...a), bv = new T.Vector3(...b), delta = bv.clone().sub(av);
    const o = mesh(parent, new T.CylinderGeometry(radius, radius, delta.length(), 7), mat);
    o.position.copy(av).add(bv).multiplyScalar(.5); o.quaternion.setFromUnitVectors(new T.Vector3(0, 1, 0), delta.normalize()); return o;
  }
  const bike = new T.Group(); root.add(bike); bike.name = 'bike';
  const wheels = [];
  for (const z of [-.61, .61]) {
    const wheel = new T.Group(); wheel.position.set(0, .35, z); bike.add(wheel); wheels.push(wheel);
    const ring = mesh(wheel, new T.TorusGeometry(.31, .04, 7, 24), tire); ring.rotation.y = Math.PI / 2;
    const rim = mesh(wheel, new T.TorusGeometry(.265, .014, 5, 20), metal); rim.rotation.y = Math.PI / 2;
    for (let i = 0; i < 6; i++) { const a = i * Math.PI / 3; tube(wheel, [0, 0, 0], [0, Math.sin(a) * .265, Math.cos(a) * .265], .006, metal); }
  }
  const pts = [[0, .35, -.61], [0, .36, -.07], [0, .90, -.26], [0, .96, .36], [0, .35, .61]];
  for (const [a, b] of [[0,1],[1,2],[2,0],[2,3],[3,1],[3,4]]) tube(bike, pts[a], pts[b], .035, red);
  tube(bike, [0,.9,-.26], [0,1.02,-.29], .03, metal);
  mesh(bike, new T.BoxGeometry(.25,.07,.30), dark, 0,1.04,-.30);
  tube(bike,[0,.96,.36],[0,1.15,.37],.028,metal); tube(bike,[-.31,1.15,.37],[.31,1.15,.37],.028,dark);
  const pedals = new T.Group(); pedals.position.set(0,.36,-.07); bike.add(pedals);
  tube(pedals,[-.16,0,0],[.16,0,0],.025,metal);
  for (const side of [-1,1]) { tube(pedals,[side*.16,0,0],[side*.16,side*.15,0],.02,metal); mesh(pedals,new T.BoxGeometry(.14,.045,.11),dark,side*.20,side*.15,0); }
  const skate = new T.Group(); skate.name = 'skate'; root.add(skate);
  mesh(skate,new T.BoxGeometry(.24,.045,.79),wood,0,.135,0);
  mesh(skate,new T.BoxGeometry(.23,.008,.76),deckMat,0,.163,0);
  for (const z of [-.34,.34]) { const tip=mesh(skate,new T.BoxGeometry(.24,.035,.17),wood,0,.158,z);tip.rotation.x=z>0?-.17:.17; }
  const skateWheels=[];
  for (const z of [-.24,.24]) {
    tube(skate,[-.14,.065,z],[.14,.065,z],.018,metal);
    for(const x of [-.145,.145]) { const w=mesh(skate,new T.CylinderGeometry(.055,.055,.04,10),wood,x,.06,z);w.rotation.z=Math.PI/2;skateWheels.push(w); }
  }
  const markMat = new T.MeshBasicMaterial({ color: '#675a43', transparent:true, opacity:.30, depthWrite:false, polygonOffset:true, polygonOffsetFactor:-1 });
  const rimMat = new T.MeshStandardMaterial({ color:'#d4bd8c', roughness:1, transparent:true,opacity:.55,depthWrite:false });
  const printGeo = new T.CircleGeometry(1,12); printGeo.rotateX(-Math.PI/2);
  const rimGeo = new T.TorusGeometry(1,.09,4,12); rimGeo.rotateX(-Math.PI/2);
  const marks = new T.InstancedMesh(printGeo,markMat,256), rims = new T.InstancedMesh(rimGeo,rimMat,256);
  const grains = new T.InstancedMesh(new T.BoxGeometry(1,1,1),material('#cdb17c'),96);
  for (const obj of [marks,rims,grains]) { obj.frustumCulled=false; obj.instanceMatrix.setUsage(T.DynamicDrawUsage); root.add(obj); }
  marks.renderOrder=2; rims.renderOrder=2;
  const dummy=new T.Object3D(), up=new T.Vector3(0,1,0), normal=new T.Vector3(), q=new T.Quaternion();
  let low=false;
  function update(m, actor, trails) {
    for (const [id,g] of [['bike',bike],['skate',skate]]) {
      const v=m.vehicles[id], active=m.active===id;
      const ground=active?actor.y:terrainHeight(v.x,v.z);
      g.position.set(v.x,ground-(active?m.sink:0),v.z); g.rotation.set(active?actor.pitch:0,v.yaw||0,active?m.lean:0);
    }
    if(m.active==='bike'){for(const w of wheels)w.rotation.x=m.wheelRotation;wheels[1].rotation.y=m.steerAngle;pedals.rotation.x=m.pedalAngle;}
    if(m.active==='skate')for(const w of skateWheels)w.rotation.x=m.wheelRotation;
    let n=0;
    if(trails) for (const stamp of trails.marks) {
      if(!stamp.active || (low&&n>=96)) continue;
      normal.set(-stamp.gx,1,-stamp.gz).normalize();q.setFromUnitVectors(up,normal);
      dummy.quaternion.copy(q);dummy.rotateY(stamp.yaw);
      dummy.position.set(stamp.x,stamp.y+.012,stamp.z);
      const fade=Math.sqrt(stamp.opacity); dummy.scale.set(stamp.width*.5*fade,1,stamp.length*.5*fade);dummy.updateMatrix();marks.setMatrixAt(n,dummy.matrix);
      dummy.position.y+=.005+stamp.depression*.18;
      dummy.scale.set(stamp.width*.56*fade,.035,stamp.length*.56*fade);dummy.updateMatrix();rims.setMatrixAt(n,dummy.matrix);n++;
    }
    marks.count=n;rims.count=n;marks.instanceMatrix.needsUpdate=true;rims.instanceMatrix.needsUpdate=true;
    n=0;if(trails&&!low) for(const p of trails.particles) if(p.active){dummy.rotation.set(0,0,0);dummy.position.set(p.x,p.y,p.z);dummy.scale.setScalar(p.size);dummy.updateMatrix();grains.setMatrixAt(n++,dummy.matrix);}
    grains.count=n;grains.instanceMatrix.needsUpdate=true;
  }
  // Hide uninitialized instance matrices before the first world tick.
  marks.count=0;rims.count=0;grains.count=0;
  function dispose() {
    const geometries=new Set(), materials=new Set();root.traverse(o=>{if(o.geometry)geometries.add(o.geometry);if(o.material)materials.add(o.material);});
    geometries.forEach(g=>g.dispose());materials.forEach(m=>m.dispose());root.removeFromParent();
  }
  return { root, update, setQuality: profile=>{low=profile==='leve';}, dispose,
    stats:()=>({marks:marks.count,rims:rims.count,particles:grains.count,maxMarks:256,maxParticles:96}) };
}

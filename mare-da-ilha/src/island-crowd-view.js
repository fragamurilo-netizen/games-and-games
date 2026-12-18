import * as T from 'three/webgpu';
import { getCrowdPoses, ISLAND_PEOPLE } from './island-crowd.js';

// Four instanced draw batches for all six people, not one draw call per limb.
// Uses the scene's existing lighting; it owns no lights, renderer or animation loop.
export function createIslandCrowdView(crowd) {
  const root = new T.Group(); root.name = 'island-crowd'; root.userData.dynamic = true;
  const resources = [], material = new T.MeshStandardMaterial({ roughness: .84, metalness: 0 });
  function batch(geometry, count) {
    resources.push(geometry);
    const mesh = new T.InstancedMesh(geometry, material, count); mesh.instanceMatrix.setUsage(T.DynamicDrawUsage);
    mesh.castShadow = true; mesh.receiveShadow = true; mesh.frustumCulled = false; root.add(mesh); return mesh;
  }
  const bodies = batch(new T.CapsuleGeometry(.5, 1, 3, 8), 6 * 6);
  const heads = batch(new T.SphereGeometry(1, 10, 7), 6 * 3);
  const boardGeo = new T.CapsuleGeometry(.42, 2, 4, 10); boardGeo.rotateX(Math.PI / 2); boardGeo.scale(1, .18, 1);
  const boards = batch(boardGeo, 3);
  const details = batch(new T.BoxGeometry(1, 1, 1), 9);
  const frame = new T.Object3D(), body = new T.Object3D(), part = new T.Object3D(), result = new T.Matrix4(), color = new T.Color();
  function put(mesh, index, parent, x, y, z, sx, sy, sz, rx = 0, ry = 0, rz = 0) {
    part.position.set(x, y, z); part.rotation.set(rx, ry, rz); part.scale.set(sx, sy, sz); part.updateMatrix();
    result.multiplyMatrices(parent, part.matrix); mesh.setMatrixAt(index, result);
  }
  for (let i = 0; i < 6; i++) {
    const p = ISLAND_PEOPLE[i];
    [p.top, p.bottom, p.skin, p.skin, p.skin, p.skin].forEach((c, j) => bodies.setColorAt(i * 6 + j, color.set(c)));
    [p.skin, p.hair, p.hair].forEach((c, j) => heads.setColorAt(i * 3 + j, color.set(c)));
    if (i < 3) boards.setColorAt(i, color.set(p.board));
    if (i < 3) details.setColorAt(i, color.set(p.top));
    details.setColorAt(3 + i, color.set(i === 5 ? '#6a5846' : p.bottom));
  }
  const base = new T.Matrix4();
  function update(s = crowd) {
    for (const p of getCrowdPoses(s)) {
      const i = ISLAND_PEOPLE.findIndex(a => a.id === p.id), scale = p.profile.height / 1.72;
      const paddle = p.onWater && p.mode !== 'ride' && p.mode !== 'wipeout';
      const wipeout = p.mode === 'wipeout', walking = !p.onWater && p.speed > .12;
      const gait = Math.sin(p.phase) * Math.min(p.speed / 3.5, .55);
      const paddling = Math.sin(p.phase * 1.25) * Math.min(p.speed / 2.8, 1);
      frame.position.set(p.x, p.y + .10, p.z); frame.rotation.set(0, p.yaw, 0); frame.scale.setScalar(scale); frame.updateMatrix();
      body.position.set(0, paddle ? .27 : wipeout ? -.05 : .03, paddle ? .25 : 0);
      body.rotation.set(paddle ? Math.PI / 2 : wipeout ? Math.PI / 2 + Math.sin(p.time * 2) * .14 : p.pitch * .4, p.mode === 'ride' ? .38 : 0, wipeout ? .4 : p.roll * .7);
      body.scale.setScalar(1); body.updateMatrix(); base.multiplyMatrices(frame.matrix, body.matrix);
      put(bodies, i * 6, base, 0, 1.03, 0, .50, .38, .31);
      put(bodies, i * 6 + 1, base, 0, .66, 0, .46, .17, .33);
      for (const [j, side] of [[0, -1], [1, 1]]) {
        const legAngle = walking ? gait * side : p.mode === 'ride' ? side * .23 : 0;
        const armAngle = paddle ? paddling * side * 1.1 : walking ? -gait * side : p.mode === 'ride' ? -.3 : p.mode === 'activity' ? Math.sin(p.time * 2.2 + i) * .26 - .3 : 0;
        put(bodies, i * 6 + 2 + j, base, side * .15, .30, 0, .145, .29, .16, legAngle);
        put(bodies, i * 6 + 4 + j, base, side * .34, 1.00, 0, .13, .29, .13, armAngle, 0, p.mode === 'ride' ? side * -.78 : paddle ? side * .14 : side * -.09);
      }
      put(heads, i * 3, base, 0, 1.60, .015, .22, .255, .22);
      put(heads, i * 3 + 1, base, 0, 1.74, -.035, .225, .13, .22);
      const longHair = p.profile.gender === 'woman';
      put(heads, i * 3 + 2, base, longHair ? .03 : 0, longHair ? 1.58 : 1.80, longHair ? -.22 : -.03, longHair ? .11 : .14, longHair ? .21 : .04, longHair ? .12 : .13);
      if (p.board) {
        put(boards, i, frame.matrix, p.onWater ? (wipeout ? .95 : 0) : .67, p.onWater ? .02 : .85, 0, 1, 1, 1, p.onWater ? p.pitch : .10, 0, p.onWater ? p.roll : Math.PI / 2);
        put(details, i, frame.matrix, p.onWater ? (wipeout ? .95 : 0) : .67, p.onWater ? .105 : .85, 0, .09, .025, 2.5, p.onWater ? p.pitch : .10, 0, p.onWater ? p.roll : Math.PI / 2);
      }
      // Modest cap brim (Davi) / jogging wristband; no text, portraits or hidden animations.
      put(details, 3 + i, base, i === 5 ? 0 : .38, i === 5 ? 1.77 : .84, i === 5 ? .17 : 0, i === 5 ? .36 : .15, .035, i === 5 ? .26 : .14);
    }
    for (const mesh of [bodies, heads, boards, details]) mesh.instanceMatrix.needsUpdate = true;
  }
  update();
  return { root, update, dispose() { root.removeFromParent(); resources.forEach(g => g.dispose()); material.dispose(); } };
}

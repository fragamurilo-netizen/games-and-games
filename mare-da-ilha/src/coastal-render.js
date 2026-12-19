import {
  BackSide, BufferAttribute, CircleGeometry, Color, DynamicDrawUsage, InstancedMesh,
  Mesh, MeshBasicNodeMaterial, MeshStandardNodeMaterial, Object3D, SphereGeometry, Vector3
} from 'three/webgpu';
import {
  attribute, cameraPosition, clamp, color, cos, dot, exp, float, fwidth, materialColor, mx_noise_float,
  max, mix, normalWorld, normalize, positionLocal, positionWorld, pow, reflect,
  sin, smoothstep, uniform, uv, vec2, vec3
} from 'three/tsl';
import { bathymetryAt, sampleWave, waveAt } from './world.js';
import { coastalFoam, createWake, shoreWetness, stepWake } from './coastal-hydro.js';

const deepColor='#032f46', shelfColor='#075d70', lagoonColor='#218e83', sandColor='#bfb88b';
const foamDay='#fafff3', foamNight='#536e82';
const cw=(value)=>new Color(value);
const nominalY=new Vector3(0,1,0);
export function makeCoastalMaterials() {
  const t=uniform(0), sun=uniform(new Vector3(-.4,.7,-.4).normalize()), daylight=uniform(1);
  const zenith=uniform(cw('#79b9dc')), haze=uniform(cw('#c0dcdb'));
  const cloud=uniform(cw('#e8eddf'));
  const surface=color(deepColor),shelf=color(shelfColor),lagoon=color(lagoonColor),ground=color(sandColor);
  // Original optical treatment: irregular capillary glints, not broad parallel bands.
  // The shared gameplay normal still defines the entire swell silhouette.
  const fnormal=(low=false)=>{
    const p=positionWorld.xz;
    const drift=vec2(t.mul(.23),t.mul(-.16));
    const turbulence=mx_noise_float(vec3(p.mul(1.37).add(drift),.7));
    const a=p.dot(vec2(8.2,3.7)).add(t.mul(1.18)).add(turbulence.mul(6.2));
    const b=p.dot(vec2(-5.9,10.6)).sub(t.mul(.92)).sub(turbulence.mul(4.8));
    const filterA=smoothstep(.30,1.55,fwidth(a)).oneMinus(),filterB=smoothstep(.30,1.55,fwidth(b)).oneMinus();
    const detail=low?float(0):mx_noise_float(vec3(p.mul(3.13).sub(drift),2.9)).mul(.027);
    const waveA=cos(a).mul(.036).mul(filterA),waveB=sin(b).mul(.028).mul(filterB);
    return normalize(normalWorld.add(vec3(waveA.add(detail),0,waveB.sub(detail.mul(.61)))));
  };
  const foamBreakup=(low)=>{
    // Lacing is animated in a shoreline-ward flow, while coverage/decay remain
    // the exact foam envelope sampled from the common wave model on the CPU.
    const p=positionWorld.xz.add(vec2(t.mul(-.06),t.mul(-.38)));
    const broad=mx_noise_float(vec3(p.mul(.86),.83));
    if(low)return smoothstep(-.25,.45,broad);
    const detail=mx_noise_float(vec3(p.mul(3.7).add(vec2(7.3,-3.1)),1.7));
    const filter=smoothstep(.12,.85,fwidth(p.x).add(fwidth(p.y))).oneMinus();
    return smoothstep(-.27,.44,broad.mul(.76).add(detail.mul(.33).mul(filter)));
  };
  function seaMaterial({low=false,distant=false}={}) {
    const mat=new MeshBasicNodeMaterial({transparent:!distant,depthWrite:distant,depthTest:true,toneMapped:true});
    const data=distant?null:attribute('waterData','vec4');
    const d=distant?float(13):data.x;
    const foam=distant?float(0):data.y;
    const shape=fnormal(low||distant);
    const V=normalize(cameraPosition.sub(positionWorld));
    const c=clamp(dot(shape,V),.02,1);
    const R=reflect(V.negate(),shape);
    // Water F0 ~0.02. A dark face and thin lit crest read as volume rather than
    // an opaque cyan plane; this is an approximation, not ray-marched refraction.
    const fresnel=pow(c.oneMinus(),5).mul(.98).add(.02);
    const refl=mix(haze,zenith,pow(clamp(R.y,.0,1.0),.55));
    const distance=d.div(c.mul(.72).add(.28));
    const attenuation=exp(distance.mul(-.27));
    const absorption=mix(shelf,surface,smoothstep(2.3,11.2,d));
    const inshore=mix(ground,lagoon,smoothstep(.14,1.82,d));
    const base=mix(absorption,inshore,attenuation.mul(.75));
    const facing=clamp(dot(normalWorld,sun),0,1);
    const crest=distant?float(0):smoothstep(.08,.79,positionWorld.y.div(max(data.z,.25))).mul(smoothstep(.35,1.1,d));
    const backlight=pow(clamp(dot(V,sun.negate()),0,1),2.0);
    const scatter=crest.mul(backlight.mul(.71).add(.13)).mul(daylight).mul(.28);
    const glint=pow(max(dot(R,sun),0),low?68:112).mul(daylight).mul(.72);
    const sparkle=pow(max(dot(R,sun),0),low?18:30).mul(daylight).mul(.072);
    const breakup=distant?float(0):foamBreakup(low);
    const coverage=smoothstep(.075,.85,foam).mul(smoothstep(.06,.71,breakup).mul(.87).add(.09)).mul(smoothstep(.001,.075,d));
    // Foam is light-diffusing and more opaque than water, not emissive white paint.
    const white=mix(color(foamNight),color(foamDay),daylight).mul(facing.mul(.17).add(.80));
    const lit=base.mul(daylight.mul(.63).add(.25)).mul(facing.mul(.20).add(.82)).add(color('#35c3a6').mul(scatter));
    const r=mix(lit,refl,fresnel.mul(.94)).add(color('#ffe1ad').mul(glint.add(sparkle)));
    mat.colorNode=mix(r,white,coverage.mul(.91));
    if(!distant){
      // Actual rasterized seabed is visible through the alpha layer. No extra
      // depth/reflection passes or render targets; night brightness follows daylight.
      mat.opacityNode=clamp(attenuation.oneMinus().mul(.95).add(fresnel.mul(.86)).add(coverage.mul(.92)),.0,.995).mul(smoothstep(.001,.065,d));
    }
    mat.name=distant?'Mar aberto · TSL':low?'Água costeira leve · TSL':'Água costeira · TSL';
    return mat;
  }
  // Terrain's author-provided vertex colors still multiply the Node material base.
  const seabed=new MeshStandardNodeMaterial({vertexColors:true,roughness:1});
  const wet=attribute('shoreFilm','float');
  const bedCoord=positionWorld.xz;
  const paint=mx_noise_float(vec3(bedCoord.mul(.64),1.3)).mul(.10).add(1);
  const grain=mx_noise_float(vec3(bedCoord.mul(3.8),3.4)).mul(.052).mul(smoothstep(.08,.44,fwidth(bedCoord.x).add(fwidth(bedCoord.y))).oneMinus());
  const soilDetail=paint.add(grain);
  const refractedLight=sin(bedCoord.dot(vec2(3.5,1.73)).add(t.mul(1.68)).add(sin(bedCoord.y.mul(.93)).mul(1.2)));
  const ref2=cos(bedCoord.dot(vec2(-2.1,3.8)).sub(t.mul(1.04)).add(sin(bedCoord.x.mul(.54))));
  const caustic=pow(clamp(refractedLight.mul(ref2),0,1),6).mul(.19).mul(daylight);
  const submerged=positionWorld.y; // common world coordinates, independent of tiles
  const reefBand=smoothstep(-5.8,-.65,submerged).mul(smoothstep(-.90,-.08,submerged).oneMinus());
  seabed.colorNode=materialColor.rgb.mul(soilDetail).mul(wet.mul(-.29).add(1)).add(color('#effad7').mul(caustic.mul(reefBand)));
  seabed.roughnessNode=mix(float(.94),float(.44),wet);
  const skyMaterial=new MeshBasicNodeMaterial({side:BackSide,depthWrite:false,fog:false,toneMapped:true});
  const ray=normalize(positionLocal);
  const skyBlend=pow(clamp(ray.y,.0,1.0),.46);
  const smoothSun=pow(max(dot(ray,sun),0),23).mul(daylight).mul(.15);
  // Noise lives on a unit sphere: no repeated vertical streaks at the horizon.
  // Two bounded cloud scales, no textures, no volumetric/cloud render pass.
  const wind=vec3(t.mul(.0013),0,t.mul(.0007));
  const broadCloud=mx_noise_float(ray.mul(6.5).add(wind));
  const fineCloud=mx_noise_float(ray.mul(19.3).add(wind.mul(1.4)));
  const cloudField=broadCloud.mul(.80).add(fineCloud.mul(.20));
  const clouds=smoothstep(.06,.33,cloudField).mul(smoothstep(.025,.18,ray.y)).mul(.72);
  const cloudShade=cloud.mul(smoothstep(-.18,.36,broadCloud).mul(.16).add(.81));
  skyMaterial.colorNode=mix(mix(haze,zenith,skyBlend).add(color('#ffd4a3').mul(smoothSun)),cloudShade,clouds);
  const sky=new Mesh(new SphereGeometry(2050,36,20),skyMaterial);
  sky.frustumCulled=false;sky.renderOrder=-100;sky.userData.dynamic=true;
  const palette={
    daySky:cw('#79b9dc'),nightSky:cw('#11253f'),dayHaze:cw('#c0dcdb'),nightHaze:cw('#23394c'),
    dayCloud:cw('#e8eddf'),nightCloud:cw('#41526c'),sunset:cw('#e8b48e')
  };
  function setLight(time,light,sunPos,twilight=0){
    t.value=time;daylight.value=light;sun.value.copy(sunPos).normalize();
    zenith.value.copy(palette.nightSky).lerp(palette.daySky,light);
    haze.value.copy(palette.nightHaze).lerp(palette.dayHaze,light).lerp(palette.sunset,twilight*.72);
    cloud.value.copy(palette.nightCloud).lerp(palette.dayCloud,light);
  }
  return {seaMaterial,seabed,sky,horizon:haze.value,setLight,setClock:time=>{t.value=time;}};
}

export function prepareWaterGrid(geometry) {
  const positions=geometry.attributes.position, normals=geometry.attributes.normal, data=new Float32Array(positions.count*4), bed=[];
  positions.setUsage(DynamicDrawUsage);normals.setUsage(DynamicDrawUsage);
  const attrs=new BufferAttribute(data,4).setUsage(DynamicDrawUsage);geometry.setAttribute('waterData',attrs);
  for(let i=0;i<positions.count;i++){
    const x=positions.getX(i),z=positions.getZ(i);bed.push({x,z,...bathymetryAt(x,z)});
  }
  const wave={};
  function update(time){
    for(let i=0;i<bed.length;i++){
      const p=bed[i], w=sampleWave(wave,p.x,p.z,time,p);
      positions.setY(i,w.height);normals.setXYZ(i,w.nx,w.ny,w.nz);
      data[i*4]=w.depth;data[i*4+1]=coastalFoam(w);data[i*4+2]=w.energy;data[i*4+3]=w.breaking;
    }
    positions.needsUpdate=true;normals.needsUpdate=true;attrs.needsUpdate=true;
  }
  return{update,count:positions.count};
}

export function makeShoreFilm(meshes) {
  const items=[];
  for(const mesh of meshes){
    mesh.updateWorldMatrix(true,false);
    const p=mesh.geometry.attributes.position,attr=new BufferAttribute(new Float32Array(p.count),1).setUsage(DynamicDrawUsage);
    mesh.geometry.setAttribute('shoreFilm',attr);
    const v=new Vector3(),active=[];
    for(let i=0;i<p.count;i++){
      v.fromBufferAttribute(p,i).applyMatrix4(mesh.matrixWorld);
      if(i<(mesh.userData.surfaceVertexCount||p.count)&&v.y>=-.62&&v.y<=.42)active.push({i,x:v.x,z:v.z,bed:bathymetryAt(v.x,v.z)});
    }
    items.push({attr,active});
  }
  const wave={},reader=(x,z,t,b)=>sampleWave(wave,x,z,t,b);
  let last=-Infinity;
  return{active:items.reduce((n,i)=>n+i.active.length,0),update(s,low){
    if(s.time>=last&&s.time-last<(low?.21:.09))return;
    last=s.time;
    for(const {attr,active} of items){
      for(const p of active)attr.setX(p.i,shoreWetness(p.x,p.z,s.time,p.bed,reader));
      if(active.length)attr.needsUpdate=true;
    }
  }};
}

export function createBoardWake(scene) {
  const wake=createWake(), geo=new CircleGeometry(1,12);geo.rotateX(-Math.PI/2);
  const m=new MeshBasicNodeMaterial({transparent:true,depthWrite:false,fog:true});
  m.colorNode=color('#d4e9e1');
  const u=uv().sub(.5), r=vec2(u.x.mul(1.13),u.y).length();
  const lace=sin(positionWorld.xz.dot(vec2(15.2,8.3))).mul(cos(positionWorld.xz.dot(vec2(-11.7,14.3))));
  m.opacityNode=smoothstep(.13,.48,r).oneMinus().mul(smoothstep(-.9,.32,lace)).mul(.42);
  const stamps=new InstancedMesh(geo,m,wake.points.length);
  stamps.instanceMatrix.setUsage(DynamicDrawUsage);stamps.count=0;stamps.frustumCulled=false;stamps.renderOrder=3;stamps.userData.dynamic=true;scene.add(stamps);
  const dummy=new Object3D(),normal=new Vector3();
  let num=0;
  return{update(s,low){
    stepWake(wake,s,waveAt);let j=0;
    for(const p of wake.points)if(p.active && (!low||j<32)){
      const fade=1-clampScalar((s.time-p.born)/p.life,0,1);
      dummy.position.set(p.x,p.y,p.z);
      dummy.quaternion.setFromUnitVectors(nominalY,normal.set(p.nx,p.ny,p.nz).normalize());
      dummy.rotateY(p.yaw);dummy.scale.set(p.width*(1+(1-fade)*.28)*Math.sqrt(fade),1,p.length*Math.sqrt(fade));dummy.updateMatrix();
      stamps.setMatrixAt(j++,dummy.matrix);
    }
    stamps.count=j;stamps.instanceMatrix.needsUpdate=true;num=j;
  },count:()=>num};
}
const clampScalar=(v,a,b)=>Math.max(a,Math.min(v,b));

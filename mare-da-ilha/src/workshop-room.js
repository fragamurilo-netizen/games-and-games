// Metres in the same world as the restinga. No teleport, alternate map, save slot or sea sampler.
export const ROOM=Object.freeze({left:-49.62,right:-42.38,back:31.72,front:36.48,doorX:-46,doorWidth:1.78,rampEnd:37.12,bench:Object.freeze({x:-44.35,z:33.25})});
export const SHOP_HOURS=Object.freeze({opens:480,closes:1140});
export const openRoom=m=>Number.isFinite(m)&&m>=SHOP_HOURS.opens&&m<SHOP_HOURS.closes;
export function inWorkshopRoom(x,z){return x>ROOM.left+.04&&x<ROOM.right-.04&&z>ROOM.back+.04&&z<ROOM.front;}
export function atSampleTable(s,a,heat=false){return a?.mode==='walk'&&!a.vehicle&&!a.paused&&!s.atHome&&!s.job&&!s.activity&&!heat&&inWorkshopRoom(a.x,a.z)&&Math.hypot(a.x-ROOM.bench.x,a.z-ROOM.bench.z)<1.22;}
export const shopFloorDatum=(height)=>height(ROOM.doorX,ROOM.front)+.065;
export function shopWalkHeight(x,z,height){
 if(x<ROOM.left||x>ROOM.right||z<ROOM.back||z>ROOM.rampEnd)return null;
 if(z<=ROOM.front)return shopFloorDatum(height);
 if(Math.abs(x-ROOM.doorX)>ROOM.doorWidth/2)return null;
 const t=(z-ROOM.front)/(ROOM.rampEnd-ROOM.front);return (1-t)*shopFloorDatum(height)+t*height(x,z);
}
// Outward movement is always allowed. Remain on the safe side of the panel if closing while near it.
export function closedDoorBlocks(fromX,fromZ,x,z,minutes){
 if(openRoom(minutes)||z>=fromZ||Math.abs(x-ROOM.doorX)>ROOM.doorWidth/2+.16)return false;
 return fromZ>=ROOM.front&&z<=ROOM.front+.15&&z>=ROOM.front-.32;
}

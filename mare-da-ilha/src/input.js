import { blankInput } from './simulation.js';
export function createInput(onAction){
 const keys=new Set(), touch=new Set();
 function clear(){keys.clear();touch.clear();document.querySelectorAll('[data-hold]').forEach(b=>b.classList.remove('held'));}
 addEventListener('keydown',e=>{if(['ArrowUp','ArrowDown','ArrowLeft','ArrowRight','Space'].includes(e.code))e.preventDefault();if(['INPUT','TEXTAREA','SELECT'].includes(document.activeElement?.tagName))return;keys.add(e.code);if(!e.repeat){const actions={KeyF:'retry',KeyR:'shore',Escape:'pause',KeyC:'camera',KeyH:'help',KeyV:'mobility'};if(actions[e.code])onAction(actions[e.code]);}});
 addEventListener('keyup',e=>keys.delete(e.code));addEventListener('blur',clear);
 document.querySelectorAll('[data-hold]').forEach(b=>{
   b.addEventListener('pointerdown',e=>{e.preventDefault();b.setPointerCapture(e.pointerId);touch.add(b.dataset.hold);b.classList.add('held');});
   const release=()=>{touch.delete(b.dataset.hold);b.classList.remove('held');};b.addEventListener('pointerup',release);b.addEventListener('pointercancel',release);b.addEventListener('lostpointercapture',release);
 });
 return{clear,read(){const has=(...k)=>k.some(c=>keys.has(c)||touch.has(c));return{...blankInput(),throttle:(has('KeyW','ArrowUp','forward')?1:0)-(has('KeyS','ArrowDown','back')?1:0),steer:(has('KeyA','ArrowLeft','left')?1:0)-(has('KeyD','ArrowRight','right')?1:0),pop:has('Space','pop'),brake:has('ShiftLeft','brake')};}};
}

"""Produção contínua: a cada imagem relê prod/fila.json (lista em ordem de prioridade) e faz o primeiro item que falta e cuja referência já existe."""
import json, sys, time, os, torch
from PIL import Image
from diffusers import Flux2KleinPipeline, Flux2Transformer2DModel, AutoencoderKLFlux2, FlowMatchEulerDiscreteScheduler
torch.set_num_threads(4); R="/opt/m/klein"
tr=Flux2Transformer2DModel.from_pretrained(R+"/transformer",torch_dtype=torch.bfloat16).eval()
if "amx_bf16" not in open("/proc/cpuinfo").read():
    import int8; t0=time.time(); fecha=int8.prepara(tr,"prod/canais.pt"); DT=torch.float32; print("int8",round(time.time()-t0,1),flush=True)
else: DT=torch.bfloat16; fecha=None
vae=AutoencoderKLFlux2.from_pretrained(R+"/vae",torch_dtype=DT).eval().to(memory_format=torch.channels_last)
pipe=Flux2KleinPipeline(scheduler=FlowMatchEulerDiscreteScheduler.from_pretrained(R+"/scheduler"),vae=vae,text_encoder=None,tokenizer=None,transformer=tr,is_distilled=True)
pipe.set_progress_bar_config(disable=True); E=torch.load("prod/emb.pt"); P="prod/img"; os.makedirs(P,exist_ok=True)
feitas=0
while True:
    if feitas==2 and fecha: fecha(); fecha=None; print("medido",flush=True)
    feitas+=1
    if os.path.exists("prod/pare"): break
    alvo=None
    for j in json.load(open("prod/fila.json")):
        if os.path.exists(f"{P}/{j['id']}.png") or any(not os.path.exists(r) for r in j.get("ref",[])): continue
        alvo=j; break
    if alvo is None: print("fim",flush=True); break
    if len(sys.argv)>1 and sys.argv[1]=="prova": alvo=dict(alvo,id="prova")
    j=alvo; t=time.time(); ref=[Image.open(r).convert("RGB") for r in j.get("ref",[])] or None
    im=pipe(image=ref,prompt_embeds=E[j.get("emb",j["id"])].to(DT),height=512,width=512,num_inference_steps=j.get("passos",4),guidance_scale=1.0,generator=torch.Generator().manual_seed(j["semente"])).images[0]
    im.save(f"{P}/{j['id']}.tmp.png"); os.rename(f"{P}/{j['id']}.tmp.png",f"{P}/{j['id']}.png"); print(j["id"],round(time.time()-t,1),time.strftime("%H:%M:%S"),flush=True)

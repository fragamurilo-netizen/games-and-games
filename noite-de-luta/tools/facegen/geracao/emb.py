"""Texto -> embeddings do FLUX.2 klein. Uso: emb.py lista.json saida.pt"""
import json, sys, time, torch
from transformers import AutoTokenizer, AutoModelForCausalLM
from diffusers import Flux2KleinPipeline
torch.set_num_threads(4)
t=time.time()
R="/opt/m/klein"
from transformers import Qwen3ForCausalLM, Qwen2TokenizerFast
tok=Qwen2TokenizerFast.from_pretrained(R+"/tokenizer")
te=Qwen3ForCausalLM.from_pretrained(R+"/text_encoder",dtype=torch.bfloat16).eval()
print("carga",time.time()-t,flush=True)
pipe=Flux2KleinPipeline(scheduler=None,vae=None,text_encoder=te,tokenizer=tok,transformer=None,is_distilled=True)
L=json.load(open(sys.argv[1])); out={}
with torch.inference_mode():
    for j in L:
        t=time.time()
        e,ids=pipe.encode_prompt(j["texto"],device="cpu",max_sequence_length=int(j.get("n",192)))
        out[j["id"]]=e.half() if False else e.clone()
        print(j["id"],tuple(e.shape),round(time.time()-t,1),flush=True)
torch.save(out,sys.argv[2])

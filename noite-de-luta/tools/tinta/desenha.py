"""desenha.py LISTA.json PASTA [ids] [lado=640] [passos=4] : desenho de tatuagem com modelo aberto (FLUX.2 klein 4B, Apache 2.0), na CPU.
Primeiro o texto de todos, depois a imagem: as duas partes juntas não cabem na memória."""
import gc, json, os, sys, time
os.environ.setdefault('HF_HOME', '/root/work/hf'); os.environ['HF_HUB_OFFLINE'] = '1'
import torch
torch.set_num_threads(int(os.environ.get('FIOS', '4')))
from diffusers import Flux2KleinPipeline
BASE = 'black-forest-labs/FLUX.2-klein-4B'
op = dict(a.split('=') for a in sys.argv[3:] if '=' in a); so = [a for a in sys.argv[3:] if '=' not in a]
lado, passos = int(op.get('lado', 640)), int(op.get('passos', 4)); pasta = sys.argv[2]; os.makedirs(pasta, exist_ok=True)
lista = json.load(open(sys.argv[1]))
if so: lista = [j for j in lista if j['id'] in so[0].split(',')]
fila = [j for j in lista if not os.path.exists(f"{pasta}/{j['id']}.png")]
t = time.time(); tx = os.path.join(pasta, 'texto.pt'); texto = torch.load(tx) if os.path.exists(tx) else {}
falta = [j for j in fila if j['p'] not in texto]
if falta:
    p = Flux2KleinPipeline.from_pretrained(BASE, transformer=None, vae=None, torch_dtype=torch.bfloat16)
    with torch.inference_mode():
        for j in falta:
            e, _ = p.encode_prompt(prompt=j['p'], num_images_per_prompt=1, max_sequence_length=128)
            texto[j['p']] = e.clone()
    torch.save(texto, tx); del p; gc.collect(); print('texto %d em %.0f s' % (len(falta), time.time() - t), flush=True)
p = Flux2KleinPipeline.from_pretrained(BASE, text_encoder=None, tokenizer=None, torch_dtype=torch.bfloat16); print('modelo %.0f s' % (time.time() - t), flush=True)
p.set_progress_bar_config(disable=True)
for j in fila:
    a = time.time(); w, h = j.get('w', lado), j.get('h', lado)
    with torch.inference_mode():
        im = p(prompt_embeds=texto[j['p']], width=w, height=h, num_inference_steps=passos, guidance_scale=1.0, generator=torch.Generator().manual_seed(j.get('s', 1))).images[0]
    im.convert('RGB').save(f"{pasta}/{j['id']}.png"); print(j['id'], '%.0f s' % (time.time() - a), flush=True)

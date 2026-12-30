"""Gera as listas de `0_rostos_novos.py`, `0_corpos_novos.py` e `20_gente.py` (RealVisXL V5 Lightning).

Uso: gerar.py lista.json pasta [ids] | gerar.py lista.json pasta parte=3/16 [ate=segundos] [molde=0.9] [menos=prontas.txt]
"""
import gc
import json
import os
import random
import sys
import time
import torch
from diffusers import AutoencoderKL, DPMSolverMultistepScheduler, StableDiffusionXLImg2ImgPipeline, StableDiffusionXLPipeline
from PIL import Image, ImageDraw, ImageFilter


def vulto(j):
    """Mancha borrada de cabeça e ombros no enquadramento da foto oficial. Só segura o tamanho e o lugar da pessoa:
    com 90% de ruído por cima, rosto, cabelo e porte continuam a sair do texto e da semente."""
    n, fem = 1024, j["fem"]
    im = Image.new("RGB", (n, n), (52, 52, 55))
    d = ImageDraw.Draw(im)
    t = min(.80, max(.24, j["tom"])) * 205
    pele = tuple(int(min(235, t * k)) for k in (1.24, .91, .76))
    sombra = tuple(int(c * .55) for c in pele)
    r = random.Random(j["seed"])
    # Cada um com o seu crânio e os seus ombros: a mancha igual para todos deixaria as silhuetas parecidas.
    rosto, alto, cai, meio = r.uniform(.94, 1.06), r.uniform(-16, 16), r.uniform(-26, 26), r.uniform(-8, 8)
    larga = (1.0 + max(-.05, min(.12, (j["kg"] - 77) / 350)) if not fem else .93) * r.uniform(.96, 1.05)
    # Peso pesado: pescoço grosso e cara cheia. Só o texto não basta, o modelo gosta de gente magra.
    cheio = max(0.0, min(1.0, (j["kg"] - 90) / 30)) if not fem else max(0.0, min(.6, (j["kg"] - 62) / 25))
    larga *= 1 + .10 * cheio
    rosto *= 1 + .09 * cheio
    x = lambda v: 512 + meio + (v - 512) * larga
    f = lambda v: 512 + meio + (v - 512) * rosto
    d.polygon([(x(395), 640), (x(629), 640), (x(650), 775 + cai / 2), (x(860), 850 + cai), (x(990), 905 + cai), (1024, 1024), (0, 1024), (x(34), 905 + cai), (x(164), 850 + cai),
               (x(374), 775 + cai / 2)], fill=sombra)
    d.polygon([(x(330), 860 + cai), (x(694), 860 + cai), (x(960), 930 + cai), (1000, 1024), (24, 1024), (x(64), 930 + cai)], fill=pele)
    if fem:
        d.rectangle([250, 930, 330, 1024], fill=(24, 24, 26))
        d.rectangle([694, 930, 774, 1024], fill=(24, 24, 26))
    fio = {"blonde": (150, 118, 76), "ginger red": (120, 62, 34), "gray": (120, 120, 120)}.get(j["cor"], (34, 27, 24))
    if j["corte"] != "careca":
        d.ellipse([f(318), 78 - alto, f(706), 560], fill=fio)
    d.ellipse([f(336), (100 if j["corte"] == "careca" else 175) - alto, f(688), 735 + alto], fill=pele)
    if cheio:
        d.ellipse([f(352 - 26 * cheio), 470, f(672 + 26 * cheio), 750 + alto + 14 * cheio], fill=pele)
    d.ellipse([f(314), 370, f(346), 480], fill=sombra)
    d.ellipse([f(678), 370, f(710), 480], fill=sombra)
    for e in (423, 601):
        d.ellipse([meio + e - 38, 372, meio + e + 38, 402], fill=sombra)
    d.ellipse([meio + 452, 590, meio + 572, 622], fill=tuple(int(c * k) for c, k in zip(pele, (.80, .62, .60))))
    return im.filter(ImageFilter.GaussianBlur(9))


def main():
    """Texto primeiro, imagem depois: as duas partes juntas não cabem em 16 GB."""
    torch.set_num_threads(4)
    # Sem bf16 no processador a conta sai por emulação, muito mais lenta que a cheia.
    marcas = open("/proc/cpuinfo").read()
    B, BASE = (torch.bfloat16 if "avx512_bf16" in marcas or "amx_bf16" in marcas else torch.float32), "SG161222/RealVisXL_V5.0_Lightning"
    os.makedirs(sys.argv[2], exist_ok=True)
    op = dict(a.split("=") for a in sys.argv[3:] if "=" in a)
    so = sys.argv[3].split(",") if len(sys.argv) > 3 and "=" not in sys.argv[3] else None
    lista = json.load(open(sys.argv[1]))
    if "menos" in op:
        # Quem já saiu numa rodada anterior, em qualquer máquina.
        prontas = set(open(op["menos"]).read().split())
        lista = [j for j in lista if j["id"] not in prontas]
    if "parte" in op:
        k, n = map(int, op["parte"].split("/"))
        lista = lista[k::n]
    feita = lambda i: any(os.path.exists(f"{sys.argv[2]}/{i}.{x}") for x in ("png", "jpg"))
    fila = [j for j in lista if not feita(j["id"]) and (not so or j["id"] in so)]
    comeco = time.time()
    p = StableDiffusionXLPipeline.from_pretrained(BASE, variant="fp16", unet=None, vae=None, torch_dtype=B, add_watermarker=False)
    texto = {}
    with torch.inference_mode():
        for j in fila:
            texto[j["id"]] = p.encode_prompt(j["p"], negative_prompt=j.get("n"), do_classifier_free_guidance=j.get("g", 1.0) > 1)
    del p
    gc.collect()
    vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=B)
    extra = {"text_encoder": None, "text_encoder_2": None, "tokenizer": None, "tokenizer_2": None}
    molde = "molde" in op
    p = (StableDiffusionXLImg2ImgPipeline if molde else StableDiffusionXLPipeline).from_pretrained(
        BASE, variant="fp16", vae=vae, torch_dtype=B, add_watermarker=False, **extra)
    # O último passo em Euler limpa o ruído que sobrava e dava cara de pintura. Com nove passos a pele sai de foto.
    p.scheduler = DPMSolverMultistepScheduler.from_config(p.scheduler.config, algorithm_type="sde-dpmsolver++", use_karras_sigmas=True,
                                                               euler_at_final=True)
    for m in (p.unet, p.vae):
        m.to(memory_format=torch.channels_last)
    if B == torch.float32:
        p.vae.enable_tiling()
    p.set_progress_bar_config(disable=True)
    print("fila", len(fila), B, flush=True)
    for j in fila:
        t = time.time()
        if "ate" in op and t - comeco > float(op["ate"]):
            print("parou no tempo", flush=True)
            break
        a, na, b, nb = texto.pop(j["id"])
        quadro = {"image": vulto(j), "strength": float(op["molde"])} if molde else {"width": j["w"], "height": j["h"]}
        p(prompt_embeds=a, negative_prompt_embeds=na, pooled_prompt_embeds=b, negative_pooled_prompt_embeds=nb, **quadro,
          num_inference_steps=j["s"], guidance_scale=j.get("g", 1.0), generator=torch.Generator().manual_seed(j["seed"])
          ).images[0].save(f"{sys.argv[2]}/{j['id']}.png")
        print(j["id"], round(time.time() - t, 1), flush=True)


main()

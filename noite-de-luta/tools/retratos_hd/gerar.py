"""Gera as listas de `0_rostos_novos.py` e `0_corpos_novos.py` (RealVisXL V5 Lightning).

Uso: gerar.py lista.json pasta [ids]
"""
import gc
import json
import os
import sys
import time
import torch
from diffusers import AutoencoderKL, DPMSolverMultistepScheduler, StableDiffusionXLPipeline


def main():
    """Texto primeiro, imagem depois: as duas partes juntas não cabem em 16 GB."""
    torch.set_num_threads(4)
    B, BASE = torch.bfloat16, "SG161222/RealVisXL_V5.0_Lightning"
    os.makedirs(sys.argv[2], exist_ok=True)
    so = sys.argv[3].split(",") if len(sys.argv) > 3 else None
    fila = [j for j in json.load(open(sys.argv[1])) if not os.path.exists(f"{sys.argv[2]}/{j['id']}.png") and (not so or j["id"] in so)]
    p = StableDiffusionXLPipeline.from_pretrained(BASE, variant="fp16", unet=None, vae=None, torch_dtype=B, add_watermarker=False)
    texto = {}
    with torch.inference_mode():
        for j in fila:
            texto[j["id"]] = p.encode_prompt(j["p"], negative_prompt=j.get("n"), do_classifier_free_guidance=j.get("g", 1.0) > 1)
    del p
    gc.collect()
    vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=B)
    extra = {"text_encoder": None, "text_encoder_2": None, "tokenizer": None, "tokenizer_2": None}
    p = StableDiffusionXLPipeline.from_pretrained(
        BASE, variant="fp16", vae=vae, torch_dtype=B, add_watermarker=False, **extra)
    p.scheduler = DPMSolverMultistepScheduler.from_config(p.scheduler.config, algorithm_type="sde-dpmsolver++", use_karras_sigmas=True)
    for m in (p.unet, p.vae):
        m.to(memory_format=torch.channels_last)
    p.set_progress_bar_config(disable=True)
    print("fila", len(fila), flush=True)
    for j in fila:
        t = time.time()
        a, na, b, nb = texto.pop(j["id"])
        p(prompt_embeds=a, negative_prompt_embeds=na, pooled_prompt_embeds=b, negative_pooled_prompt_embeds=nb, width=j["w"], height=j["h"],
          num_inference_steps=j["s"], guidance_scale=j.get("g", 1.0), generator=torch.Generator().manual_seed(j["seed"])
          ).images[0].save(f"{sys.argv[2]}/{j['id']}.png")
        print(j["id"], round(time.time() - t, 1), flush=True)


main()

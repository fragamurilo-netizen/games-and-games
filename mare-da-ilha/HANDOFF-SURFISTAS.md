# Swellborn: passagem dos surfistas

Complementa o [HANDOFF.md](HANDOFF.md), que cobre o resto do jogo. Atualizado em 22/12/2026.

**Parta da branch `claude/project-thread-su2wkk`.** Os modelos novos já estão integrados nela. A
`claude/project-thread-xb502h`, onde foram feitos, não precisa mais ser juntada depois desta passagem.

## O que o dono pediu

Surfistas mais próximos de pessoas reais, feitos no Blender e com o Tripo. Foi lido como aparência humana
realista (proporção, pele, rosto, cabelo). O repositório é público: nada de foto de atleta nem logo.

## Estado

| Parte | Estado |
|---|---|
| Cinco cabelos feitos no Blender, com vento e água | feito |
| Cabeça e lycra subdivididas, sem quinas | feito |
| Olhos, boca, barba e sobrancelha revistos | feito |
| 28 atletas com cabelo escolhido e retrato em `assets/telas/rosto_<id>.jpg` | feito (27 com cabelo; o Slater é careca) |
| Modelos do Tripo | **não começou**: falta a chave da conta do dono |
| Rostos femininos diferentes entre si | feito na 0.12.1: fichas mais distantes e traço feminino em `FEMININO`, `mh_body.gd` |
| Topo do cabelo loiro preso (parece fita vista de frente) | falta |
| Custo numa placa de vídeo de verdade | falta medir |

## Como funciona

- O corpo é a malha MakeHuman deformada pelos números de cada ficha em `data/surfistas.json`, montada em
  `scripts/actors/body/mh_body.gd`. Não há um arquivo de modelo por atleta.
- **Cabelo:** `tools/humanos/cabelo_blender.py` penteia `surf_curto`, `surf_medio`, `surf_rabo`,
  `surf_tranca` e `surf_longo`, desenha a textura no Blender e grava em `cartoes.json` e `cartao_surf.png`.
  O campo `cartao` da ficha escolhe o penteado. `FIOS`, em `mh_body.gd`, diz quanto cada um se segura no vento.
- **Malha lisa:** `tools/humanos/rosto_fino.py` grava a receita da subdivisão em `rosto_fino` e
  `justa_fina`; `_cabeca_fina()` e `_casca_fina()` aplicam na montagem.
- **Expressão neutra:** pálpebra, mandíbula, canto da boca e sobrancelha são ajustados em `_repose()`.
- **Não mude** a ordem dos 60 ossos (`bones.gd`) nem a pose de descanso: animação, queda e mergulho dependem disso.

## Refazer e conferir

```bash
pip install bpy scipy numpy                       # bpy 5.3.1 foi o usado
cd mare-da-ilha
python tools/humanos/cabelo_blender.py            # --so=surf_rabo, --sem-textura, --blend=PASTA
python tools/humanos/fisica_cabelo.py             # SEMPRE depois do anterior: dados do vento
python tools/humanos/rosto_fino.py                # só se a malha base mudar
godot --headless --import --path .
godot --path . --resolution 512x512 -- --tool=foto_elenco --ids=medina,moore --modo=rosto --out=/tmp/e
#   --cartao=surf_longo prova um cabelo em qualquer atleta; --ang=100 vira a câmera; --perto=1 aproxima
godot --path . --resolution 960x540 -- --tool=foto_surfista --id=gilmore --estado=surf --cam=frente --out=/tmp/s
```

Depois de mudar rosto ou cabelo, refaça os retratos com o `foto_elenco` acima e copie para `assets/telas/`.

## O que falta, em ordem

1. **Rostos femininos.** Feito na 0.12.1. Para provar mais diferença antes de gravar: `foto_elenco --ganho=1.5`.
2. **Topo do cabelo preso.** Em `surf_rabo()`, as fitas nascem de pé na testa e a borda aparece. Deite a raiz
   e use mais fitas, mais finas, perto da linha do cabelo.
3. **Tripo.** O ambiente de nuvem "Default" já libera `api.tripo3d.ai` e `platform.tripo3d.ai`.
   - O dono salva a chave em Network secrets do ambiente: host `api.tripo3d.ai`, cabeçalho `Authorization`,
     valor `Bearer ` e a chave. Nunca no repositório nem na conversa.
   - Teste: `curl https://api.tripo3d.ai/v2/openapi/user/balance`. Sem chave responde 401, código 1002.
   - Foi combinado começar por um homem e uma mulher e mostrar ao dono o resultado e os créditos gastos.
   - Ideia ainda não testada: ajustar a malha base à cabeça do Tripo no Blender (Shrinkwrap) e gravar a
     diferença como um alvo novo em `alvos.bin`/`alvos.json`. Assim ossos, cabelo e roupa continuam servindo.
4. **Desempenho.** Montar um corpo levava cerca de 0,4 s e passou a cerca de 1 s, medido por software e
   com outros processos rodando. Os cabelos têm de 7,6 mil a 16,5 mil vértices e não têm versão leve para longe.

## Pequenos defeitos conhecidos

- A risca do `surf_medio` mostra uma mancha do couro perto do redemoinho.
- Os cílios de baixo aparecem como pontinhos em foto muito próxima.
- A barba curta fica lisa, como pintura, vista de longe.

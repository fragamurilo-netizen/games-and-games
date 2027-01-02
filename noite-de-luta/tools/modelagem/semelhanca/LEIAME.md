# Semelhança dos atletas reais

Mede o rosto de cada atleta na foto oficial e grava só números em `data/world/semelhanca3d.bin`. Nenhuma foto entra no repositório nem no
pacote. Os roteiros leem e gravam numa pasta de trabalho fora do projeto (`/root/work` nos caminhos): troque pela sua.

Ordem de uma medida completa:

1. Fotos oficiais recortadas em 512 x 512, uma por atleta, em `std/<atleta>.png`.
2. `medir.py`: os 478 pontos do rosto. `lote.py` roda todos em paralelo.
3. `luz3.py` e `pele3.py`: separam a luz do estúdio da cor da pele.
4. `barba_t.py`, `pelo.py`, `cores.py`, `iris.py`, `cabelo.py`, `pescoco.py`: barba, cabelo, cores, olhos e pescoço.
5. `classes.py`: primeiro palpite de corte e barba. `rotulos.json` traz o resultado conferido foto por foto nos 1.001 atletas.
6. `empacota.py SAIDA`: junta tudo no arquivo do jogo. Depois suba `HumanPortrait.VERSION` e refaça `tools/assar_elenco.gd`.

Para conferir o boneco contra a foto, `tools/semelhanca_sheet.gd` desenha as pranchas e:

| Roteiro | O que mede |
| --- | --- |
| `nota.py` | reconhecimento do rosto, do boneco contra a foto |
| `tom_face.py` | cor da bochecha, da testa e do queixo |
| `sujeira.py` | contraste da pele lisa por tamanho de mancha: perto de 1 é a foto, acima é pele suja |
| `desvio_todos.py` | distância dos pontos do rosto |
| `calibra_mede.py`, `calibra_passo.py` | traço fino que falta ou sobra no mapa do rosto |
| `tons_fit3.py` | como a luz da arena devolve cada tom (`SEEN_*` em `human_dress.gd`); refaça quando a luz ou a pele mudarem |
| `corpo_real.gd`, `corpo_resumo.py` | altura, envergadura, peso e medidas do corpo contra a ficha |

Medida de 2027-01-02, 16 atletas conhecidos na luz da jaula: o próprio atleta vem em primeiro lugar em 94% de frente, 69% de três quartos e
38% de perfil. A cor média da pele fica entre 7 e 16 pontos (em 255) abaixo da foto.

## Retrato 2D (`retrato2d/`)

O retrato 2D do atleta real também é fechado contra a foto, e só números entram no jogo (`scan_rostos.json` e `feicoes2d.bin`):

1. `casa.py`: compara o cabelo e a barba da foto com os do banco, na mesma medida do rosto, e escolhe o mais parecido.
2. `grava.py`: escreve a linha de cada atleta em `data/world/scan_rostos.json` (corte, barba, cores, olhos, sombra de máquina).
3. `lote.sh SAIDA 512 --nu`: desenha os retratos de todos sem o mapa de traços. `tom.py SAIDA EXPOENTE [cabelo]` mede a diferença de cor
   da pele, do cabelo e da barba contra a foto e corrige `cor.json`; volte ao passo 2 até parar de mudar.
4. `razao.py SAIDA` e `mapa.py SAIDA_molde.npz`: gravam em `data/world/feicoes2d.bin` o quanto cada ponto do rosto é mais claro ou mais escuro
   na foto que no retrato (sobrancelha, olheira, ruga, sombra da bochecha), em 80 x 96, comprimido em 122 componentes.

`folha.py` monta a prancha de conferência e `bandeiras.py` junta as bandeiras de flag-icons em `data/world/bandeiras.bin`. Se
`studio_portrait.gd` ou `rosto.gdshader` mudarem a cor do retrato, refaça os passos 3 e 4.

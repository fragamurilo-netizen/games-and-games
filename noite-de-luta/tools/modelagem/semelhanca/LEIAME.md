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

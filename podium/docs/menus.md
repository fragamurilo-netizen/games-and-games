# Menus, placar e marca

## A marca

Três raias de atletismo formam o P e terminam em degraus: ouro, prata e bronze. No nome, o símbolo é a primeira letra.
Tudo é vetor em `data/marca.json`, gerado por `tools/content/gerar_marca.py` (símbolo, nome, `icon.svg` e os ícones dos
49 esportes), e desenhado no tamanho em que aparece. As placas das arenas saem de `tools/content/gerar_placas.py`.

- **Cores** (`scripts/ui/brand.gd`): tinta `#101418`, giz `#F1F4F5`, ouro, prata e bronze. Vermelho avisa, verde é a hora certa.
  Cada grupo de esportes tem a cor do lugar onde é disputado (`Brand.PLACES`).
- **Forma:** placa com três cantos vivos e um redondo, a curva do símbolo.
- **Letra:** Archivo em seis cortes, de `cartaz` (larga, títulos) a `numero` (estreita, algarismos de largura igual).
- **Escolha:** o item escolhido, ou o que é do jogador, vira placa clara com letra escura.

## Onde fica

| Arquivo | O que faz |
| --- | --- |
| `scripts/core/game.gd` | Estados e navegação. Não desenha telas |
| `scripts/ui/telas_inicio.gd` | Abertura, menu, opções, controles, créditos |
| `scripts/ui/telas_jogos.gd` | Países, dia, quadro, resultado, cerimônia, carreira |
| `scripts/ui/telas_partida.gd` | Montagem da partida no jogo livre: equipes, formação, atletas e ajustes |
| `scripts/ui/telas_provas.gd` | Prova livre, carregamento, apresentação, pausa |
| `scripts/ui/ui.gd` | Peças das telas: título, linha, botão, abas, rolagem, passagem |
| `scripts/ui/studio.gd` | Cenário 3D dos menus e os atletas. `Game._studio` escolhe quem aparece e a câmera |
| `scripts/core/hud.gd` | Peças do placar. As provas continuam chamando as mesmas funções |

Regras do placar: `h.glide(chave, valor)` faz um valor deslizar, `h.changed(chave, texto)` acende quando muda, `h.al` é a
opacidade do que vem a seguir. Uma `slab` larga em `Hud.CORAL` sai escura com um fio vermelho.

Opções novas: comandos na tela, classificação na prova, fundo das placas e menus sem movimento.

## Controle

- Tudo se faz sem teclado: abertura (A ou Menu), listas (ombros pulam uma tela), troca de botões, pausa, provas, pular replay.
- Trocar uma tecla do teclado com o controle na mão não prende mais: qualquer botão cancela.
- A alavanca precisa voltar um pouco antes de contar outro toque, então tremor não anda duas casas no menu nem repete passada.
- O botão que fecha a pausa só volta a valer na prova depois de solto: não dispara chute nem flecha sem querer.
- Com um controle já ligado ao abrir, os textos saem com os botões dele. Ligar um segundo controle não tira o de quem joga.
- Mira do tiro ao prato na alavanca 35% mais rápida; as três provas de pontaria foram medidas com a alavanca.
- `play_test --pad`: o robô manda eventos de alavanca, gatilho e botão, e o jogo os lê como os de uma pessoa. Em 25/12/2026
  as 152 provas terminaram assim (semente 1), 137 delas com a mesma colocação de quando o robô joga direto.

## Conferir

```bash
bash tools/run.sh --foto menu_shot --telas=menu,lista:judo_m            # com o estúdio 3D
bash tools/run.sh --foto menu_shot --sem3d --op=texto:1.3               # todas, rápido, com a interface a 130%
bash tools/run.sh --foto play_test --ev=100m,judo_m --fotos=8 --sem3d --stub   # só o placar
bash tools/run.sh pad_test; bash tools/run.sh flow_test --dias=1
```

## Falta

- Ver numa placa de vídeo de verdade: aqui só há desenho por software.
- Uma pessoa jogando com controle físico: até aqui, só eventos simulados. A vibração também só se confere na mão.

# Imagem avançada da luta no PC (4.35.0)

A luta 3D sempre rodou no renderizador do celular (GL Compatibility), também no PC. A partir da
4.35.0 a exportação do PC abre no **Forward+** (Vulkan ou Direct3D 12) e a luta ganha o que o GL não
desenha. No celular, no tablet e nas ferramentas nada muda: a imagem do GL sai ponto a ponto igual
à de antes (conferido com `tools/arena_fotos.gd`, diferença máxima 0).

## O que muda para quem joga no PC

| Item | Antes (GL) | Agora (Forward+) |
| --- | --- | --- |
| Luz principal | um "sol" largo com uma sombra só | 3 refletores (Alto) ou 4 (Ultra) na treliça, cada um com a própria sombra; elas se cruzam em estrela debaixo dos lutadores |
| Borda da sombra | mesma largura em tudo | penumbra que nasce fina no pé e abre com a distância |
| Contato | manchas desenhadas na lona | oclusão de tela em axila, virilha, queixo, pé e nos dois corpos colados |
| Pele | luz só na superfície | a luz entra e sai ao lado (espalhamento), a borda da sombra fica quente |
| Luz que volta | não havia | a lona clara devolve luz para pernas e calção (Alto e Ultra) |
| Serrilhado | MSAA | MSAA mais SMAA (Alto e Ultra) e correção de faixas no degradê |
| Plateia e arquibancada | quase preta fora da jaula | recebe a luz que espalha da jaula e aparece |

Os níveis Desempenho e Equilibrado no PC ficam sem refletores; mantêm o "sol", a
oclusão de contato (Equilibrado) e o brilho.

## Como liga e como volta

- `project.godot`: `renderer/rendering_method.cage_pc="forward_plus"`. O recurso `cage_pc` só existe
  na exportação do PC (`export_presets.cfg`), então Android, iOS, editor e ferramentas seguem no GL.
- Placa sem Vulkan nem Direct3D 12: a própria engine cai para o GL, e `ArenaRender.advanced()`
  devolve falso. Nada da imagem avançada roda.
- **Opções → Computador → Imagem da luta no computador**: "Avançada" ou "Compatível". A escolha fica
  em `user://janela.cfg` (`tela/imagem_compativel`) e vale na abertura seguinte: `boot.gd` reabre o
  jogo com `--rendering-method gl_compatibility` antes de carregar qualquer coisa.
- Para testar pelo código: `godot --rendering-method forward_plus -- --pc`.

## Onde está no código

- `scripts/ui/fight2d/arena_render.gd` (`ArenaRender`): tudo o que é só do Forward+. Ganhos de luz,
  refletores, sombras, oclusão, pele. `fight_view_3d.gd` só chama.
- `scripts/ui/fight2d/cor_saida.gdshaderinc`: os shaders da luta escrevem a cor em sRGB (convenção do
  GL, que converte sozinho). No Forward+ a macro `COR_SAIDA` converte no fim do `fragment()`.
- Todos os `uniform vec3/vec4` dos shaders da luta levam `source_color, color_conversion_disabled`.
  Sem isso o Forward+ converte para linear cada `Color` que o código passa, e a pele escurece.
- `human_skin.gdshader`: `SSS_STRENGTH` só no Forward+.

## Armadilhas medidas (não repetir)

1. No GL, luz com sombra é somada em sRGB depois do tom e clareia mais do que a soma física. Por
   isso o Forward+ tem ganhos próprios (`KEY`, `RIM`, `FILL`, `AMBIENT`).
2. O ambiente pelo céu pintado enche a lona de luz no Forward+ e não obedece à energia. Aqui o
   ambiente é uma cor (`AMBIENT_SOURCE_COLOR`).
3. Variável local com o nome de um uniform não compila no Forward+.
4. A cena é montada antes de entrar na árvore: `look_at_from_position` deixa a luz na origem. Os
   refletores recebem a `transform` direto.
5. Treliça, telões e vigas ficam entre a lâmpada e a jaula. Os refletores só aceitam sombra de
   gente (`shadow_caster_mask = 2`).
6. O desvio pela normal do refletor é multiplicado pelo tamanho do ponto do mapa de sombra: com
   1,0 a sombra nascia a meio corpo do chão. Ficou em 0,12 (e 0,03 de desvio).
7. Seis refletores iguais e longe apagam as sombras (cada uma tira um sexto da luz) e achatam o
   corpo. Ficaram três ou quatro, mais perto do centro, com o do lado do painel mais forte.
8. A névoa em volume ficou de fora. Com espalhamento para a frente, a câmera baixa olhando na
   direção de um refletor recebia um véu azulado sobre a imagem inteira, mesmo com densidade de
   0,0002 por U; e ela só chega ao regime depois de alguns quadros, então foto e vídeo não batiam.
   Para voltar com ela, medir sempre num vídeo, não numa foto.
9. O espalhamento da pele borra também a textura: força acima de 0,2 apaga poros e tatuagens.
10. As marcas pintadas na lona são `Label3D` com luz (brilho padrão do material). Refletor com
    reflexo forte do lado oposto à câmera cobre as marcas de branco em plano baixo. Os refletores
    ficam com `light_specular` 0,2. O reflexo do suor vem de luzes que só iluminam gente: as de
    preenchimento (`FILL_SHINE`) e uma luz só de reflexo na direção do painel (`SHINE`, energia
    baixa e reflexo alto). Subir o reflexo do próprio painel lavava as marcas pelo outro lado.
11. A soma de luz de verdade passa inteira pelo AgX e sai mais chapada do que no GL. O ambiente
    do Forward+ leva contraste 1,12; acima de 1,2 a plateia e a grade fecham no preto.

## O que não foi medido

Tudo foi renderizado por software na nuvem (lavapipe), sem placa de vídeo. Não há medida de quadros
por segundo no PC, nem teste na exportação do Windows. O que conferir no PC do jogo: se a luta abre
na imagem avançada, quadros por segundo no Ultra em 1080p e 1440p, e a volta para "Compatível".

As outras cenas 3D (retratos, encarada, cartaz, estúdio) usam luz sem sombra e passam pelo mesmo
caminho de cor; foram fotografadas no Forward+ para conferir que não mudaram de tom.

## E no celular (4.37.0)

O GL Compatibility não tem oclusão de tela, espalhamento na pele nem refletor com sombra própria.
O que coube foi a sombra na lona: as projeções em cápsula de `canvas_shadows.gd` valem em todos os
níveis desde a 4.37.0 (sombra do corpo no Desempenho, sombras cruzadas no Equilibrado), com chave
em Opções. Detalhes e custo medido: rodada 266 do [HANDOFF.md](HANDOFF.md).

# Imagem da luta 3D no PC e no celular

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

## E no celular (4.39.0)

O GL Compatibility não tem oclusão de tela, espalhamento na pele nem refletor com sombra própria.
O que coube foi a sombra na lona: as projeções em cápsula de `canvas_shadows.gd` valem em todos os
níveis desde a 4.39.0 (sombra do corpo no Desempenho, sombras cruzadas no Equilibrado), com chave
em Opções. Detalhes e custo medido: rodada 268 do [HANDOFF.md](HANDOFF.md).

## Rodada da 4.63.0: o que entrou e onde está

| Parte | Arquivos | Como funciona |
| --- | --- | --- |
| Rosto no lugar do retrato | `human_portrait.gd` | tira a luz da foto, mede o queixo, acha a câmera do retrato e casa a malha com os 468 pontos. `VERSION` 20: mudou o que o pacote guarda, sobe o número e assa o elenco de novo (`tools/assar_elenco_runner.gd`) |
| Pele | `human_skin.gdshader` | poro e ruga finos, rubor, suor que escorre, inchaço, corte, hematoma falho, gelo, cotonete e vaselina do corner (`care_cold`, `care_gel`, `care_press`) |
| Cabelo, barba e sobrancelha | `human_strands.gd/.gdshader`, `human_hair.gdshader`, `hair_motion.gd`, `human_locks.gd` | fio por fio, com duas massas em seis pontos da cabeça (gravidade, golpe e suor) |
| Suor no ar | `sweat_burst.gdshader`, `arena_effects_3d.gd` | uma malha só na placa de vídeo para cada golpe; gota riscada pela velocidade, névoa e poeira da lona |
| Sangue | `blood_drop.gdshader`, `arena_effects_3d.gd` | gotas de 3 a 9 mm; a tinta do celular e a do PC são separadas porque só o PC converte a cor |
| Torcida em 3D | `crowd_people.gd/.gdshader`, `data/corpo3d/plateia.bin` e `pc/arena/plateia.*` | `FightQuality.CROWD_BODIES` diz quantas filas em volta da jaula são gente 3D; atrás delas continuam as figuras planas. Assada com `tools/corpo3d/assar_plateia.gd` e `montar_plateia.py` |
| Projetores e luz de cena | `cue_lights.gd`, `show_lights.gd` | `view.cues.tunnel/backstage/follow/focus/celebrate/belt/busy`: a cena pede, a luz vai atrás |
| Ajuste ao vivo | `graphics_options.gd`, `view_tuning.gd` | cada item de imagem troca com a luta aberta. `FightView3D.retune()` devolve `true` quando a vista precisa ser montada de novo |
| Som | `audio_manager.gd`, `sfx.gd`, `tools/audio/` | tomadas sorteadas sem repetir, respiração, pé na lona e `Sfx.daze(k)`, a arena abafada de quem ficou tonto |
| Material só do PC | `pc/`, `pc_assets.gd` | `PcAssets.take(caminho, reserva)`. Nunca `preload("res://pc/...")`: a pasta não vai no APK, no AAB nem no iOS |

## Armadilhas da 4.63.0 (não repetir)

1. **Texturas por material: no máximo 12.** Muito celular aceita 16 no total e a própria engine usa 4. Passou disso, o
   material inteiro some ou fica preto. A pele usa exatamente 12. `tools/texture_units_test.gd` conta, e
   `tools/unidades_gl.c` simula um aparelho de 16 unidades. Pelo mesmo motivo, nada de `AreaLight3D` no celular.
2. **Espalhamento da pele (SSS) ligado junto com MSAA e com um material que lê a tela** apaga todo o reflexo especular da
   cena no Forward+ da 4.7.2. O SSS da engine saiu; o calor da borda da sombra é calculado no `light()` da pele.
3. No GL, `PROJECTION_MATRIX[1][1]` é **negativo**. Quem mede tamanho na tela pelo shader usa o valor absoluto (macro `LENTE`).
4. No GL da 4.7.2, `ARRAY_CUSTOM_RGBA8_UNORM` chega ao shader só com o primeiro canal. Use `ARRAY_CUSTOM_RGBA_FLOAT`.
5. No GL, a luz **com** sombra é somada depois do tom e a luz sem sombra antes. Desligar a sombra escurecia a luta: o
   painel leva o ganho `BARE` (2,7) quando as sombras estão desligadas.
6. Um `varying` escrito no `vertex()` não pode ser escrito no `fragment()`, e `return` dentro de `light()` não compila.
   Uniform ou variável nova não pode ter o nome de nenhuma variável local, nem das que vêm nos `gdshaderinc`.
7. `screen_space_aa` só existe no Forward+. No celular, "Suave" é um FXAA próprio dentro de `broadcast_grade.gdshader`.
8. O projeto roda com `low_processor_mode`. Ferramenta que fotografa uma cena parada trava em `frame_post_draw` se não
   fizer `OS.low_processor_usage_mode = false`.
9. Figura plana de costas mostrava o rosto. Atrás da câmera ela vira vulto escuro (`away_from` em `stands_3d` e `bowl_3d`).
10. Luz da torcida 3D: `lift` 3,1 em `crowd_people.gdshader` iguala as figuras planas de trás. Mudou uma, confira a outra.

## Segunda metade da 4.63.0

- **Dano** (`face_harm.gdshaderinc`, `fight_wounds.gd`, `arena_effects_3d.gd`): tudo sai de `r.harm`. Cada corte tem lugar, ângulo
  e comprimento do golpe que o abriu; o filete vem de quatro mapas assados (sobrancelha, maçã, nariz e boca) torcidos até o lugar
  dele; cada olho incha e fecha sozinho. Folha de conferência: `tools/sangue_sheet.gd` (`FIGHTS` são golpes de verdade).
- **Corpo feminino e ring girls** (`ring_cast.gd`): medidas de 353 mulheres da base pública ANSUR II, 19 pessoas no elenco.
- **Cabelo comprido** (`hair_fall.gd`, `mechas.png`, `HumanLocks._own`): cabelo medido na própria cabeça está na escala do corpo,
  por isso `_own` guarda `height_k`.
- **Opções gráficas** (`graphics_options.gd`, `device_power.gd`): 33 itens. O A56 (Exynos 1580) abre no Equilibrado.
- **Sombra na lona** (`canvas_3d.gdshader`, `cast`): a transmissão tem dezenas de refletores em volta, e a sombra do corpo inteiro
  quase some. Ela vale 46%, e quem prende o pé no chão é a mancha curta (`SOLES` em `canvas_shadows.gd`), também no árbitro.
- **PC**: a pele seca devolve menos lâmpada branca e ganha um ponto de cor; tinta preta e branca da lona e cabelo preto têm conta
  própria, porque lá os refletores se somam em luz linear.
- **Conta do processador**: o editor mente para mais. Meça no modelo de versão final: exporte uma cópia do projeto com uma cena
  que roda a luta sem desenhar. Nesta nuvem, no Equilibrado, a mediana ficou em 5,5 ms por quadro e o p95 em 7,7. O nível
  Desempenho não alivia o processador, só a placa de vídeo. No Equilibrado o árbitro parado é refeito em quadros alternados.
- **Placa de vídeo**: a lente (`arena_lens`) só existe do Alto para cima; no Equilibrado são perto de 190 chamadas de desenho.

## Como conferir sem aparelho

- Celular: `xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/...`.
- PC: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-method forward_plus --script res://tools/...`.
  Cada execução usa perto de 5 GB de memória: uma de cada vez.
- `tools/bancada_viva.sh` mantém a luta aberta e troca shader em segundos. O arquivo `.gdshaderinc` que mudou também precisa
  ser mandado, senão a tela continua com o antigo.
- Provas: `torcida_viva_probe`, `luz_palco_probe`, `ajustes_imagem_probe`, `texture_units_test`, `skin_light_probe`,
  `groom_3d_probe`, `liquid_probe`, `official_spray_probe`, `som_luta_probe`, `fight_quality_test`.
- Nada disso foi medido em celular de verdade nem em um PC com placa de vídeo, e ninguém ouviu os sons novos numa caixa.

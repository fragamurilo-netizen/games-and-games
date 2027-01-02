# A Oficina: edição de atletas, competições, transmissão e imagem (4.63)

Leia antes de mexer em qualquer editor, no criador de personagem ou na entrada de mods. Os pacotes em si estão em [MODS.md](MODS.md).

Pedido do dono (1/1/2027): "Ampliar muito edição dos atletas, calções, competições, transmissão, filtros, cameras, rostos, movimentação, golpes, edição e importação de mods". Depois: "nao é itch é mod.io", "ser bem facil dos jogadores editar nome, foto...", "slider mais amplo para edição de corpo e rosto no criador de personagem".

## Como funciona

Cada tipo de criação é uma ficha: uma lista de campos (`DesignSpec`) e um dicionário só com o que mudou. Da ficha saem a tela, a validação, o código para compartilhar, a parte que se aproveita de outra criação e o que entra num pacote.

| Tipo | Ficha | Onde vale |
|---|---|---|
| Filtro, câmera, transmissão | `image_filter.gd`, `camera_kit.gd`, `tv_package.gd` | No jogo inteiro. `TvSkin.now()` diz as cores e as letras no ar |
| Calção, golpes, movimentação, noite | `shorts_design.gd`, `strikes_design.gd`, `moves_design.gd`, `night_design.gd` | Num atleta |
| Rosto, corpo, tatuagens | `face_design.gd`, `body_design.gd`, `ink_design.gd` | Num atleta, pelo criador (`creator_screen.gd`) |
| Logo | `logo_design.gd` | Academia, organização do presidente, liga ou pacote: formato, símbolo, montagem, letras, faixa, bordas e camadas |
| Competição | `league_sheet.gd` | Numa liga: marca, cinturão, palco, regras e transmissão |

Campo novo: uma linha em `fields()`, com valor inicial que não muda nada. A tela aparece sozinha.

## Regras

- Quem não edita nada tem o mesmo mundo de antes. Confira com `tools/world_fingerprint.gd`.
- O corpo, o rosto e o jeito de lutar seguem o nome **original** (`Fighter.root_name()`, `RealPhotos.slug_of`, `MirrorWorld.source`). Trocar o nome não troca o atleta.
- Para copiar um atleta use `Workshop.double_of(f)`. `Fighter.from_dict(f.to_dict())` perde partes da ficha.
- `look0` guarda o atleta como nasceu. "Voltar ao original" e "tinha tatuagem antes" saem dele inteiro.
- Medida travada (`an_*`) é escolha do jogador e dispensa o tipo físico do atleta. Quem exporta um corpo leva `dna` e `treino`, não medidas resolvidas.
- Prévia de corpo tem de passar por `AthleteAnatomy.apply_physique` e `Sculpt.press`, como a luta.
- Texto de editor passa por `DesignSpec.word`, com a chave `oficina|palavra` nos idiomas: "Placar" aqui é o relógio, não a papeleta.
- Peça na pele: `InkTouch.place` espelha `Body3D.paint_ink`, `InkSkin.anchor` e o `ink_uv` da malha. Mudou um, mude os outros.

## Logos

- `LogoArt` desenha, `LogoDesign` guarda a ficha e as ideias, `LogoSymbols` reúne os símbolos. Quem mostra um logo passa por `GymLogo.texture`, `LogoArt.of_team` ou `LeagueSheet.crest`; ninguém desenha por conta própria.
- `Team.logo_art` só existe quando o jogador montou um. Vazio, vale o logo de sempre (`GymLogo`), e save antigo abre igual.
- Na liga a ficha fica no campo `logo` (`DesignSpec.made`, uma criação dentro de outra). No pacote, a linha guarda a imagem e o `desenho`, para abrir de novo no editor.
- Há três níveis de detalhe (`LogoArt.level`): abaixo de 52 px fica só o símbolo; abaixo de 88 px somem a segunda linha e o nome que não caberia.
- A lona e o metal do cinturão usam a versão branca (`mono`), com o desenho na transparência.
- Símbolo ou formato novo: conferir em `tools/logo_folha.gd` (folhas grandes, pequenas e brancas), inclusive em 24 px.

## Mods

`ModGate.look(caminhos)` lê pacote, pasta, fotos soltas, planilha, código ou criação e diz o que há ali, sem instalar. `ModArrival` mostra a prévia. Só dados e imagens entram; nada do pacote é executado.

A lista do mod.io usa a chave **de leitura** em `data/mods/modio.json`, que o dono autorizou no jogo e no repositório. Ela não publica nem apaga nada. Enquanto o mod.io não aprova a página do jogo, a lista funciona e o arquivo responde 404.

## Provas

```bash
for p in reguas criador tinta oficina_atleta pacote_tv athlete_edit competicao mod_gate modio; do bash tools/ci_run.sh $p res://tools/${p}_test.gd; done
xvfb-run -a -s "-screen 0 390x844x24" godot --fixed-fps 60 --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=oficina_telas_runner --out=/tmp/of --cena=criador   # ver as cenas no arquivo; --lingua=en|es, --pc
```

## Limites

- Nada foi testado num celular de verdade.
- No 3D com luz de estúdio o rosto sai um pouco mais claro que o pescoço, e a barba 104 desce como uma tira sobre o pescoço.
- Nos retratos realistas, cortes femininos soltos ainda aparecem presos em alguns rostos.

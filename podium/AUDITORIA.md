# Podium: auditoria e divisão do trabalho

> **Junção de 25/12/2026.** As cinco frentes estão juntas na branch `claude/podium-1.1-juncao`, que saiu da integração
> (`claude/project-thread-u9rf15`, commit `4bf719c4`). O que entrou, os testes e o que falta estão no começo do
> [HANDOFF.md](HANDOFF.md). A tabela abaixo é o retrato de antes da 1.1; a coluna "Depois" diz como ficou.

25/12/2026, sobre a versão 1.0 (152 provas). Branch de partida e de integração: `claude/project-thread-u9rf15`, pasta `podium/`.
A pasta se chamava `podio/`; quem tem trabalho antigo faz `git merge` normalmente, o git segue a troca.

## Estado de cada parte

| Parte | Situação | Por quê | Depois da 1.1 |
| --- | --- | --- | --- |
| Regras, provas, IA, campanha, controles | Pronto | 152 provas terminam sozinhas, campanha inteira conferida. Não reabrir | Igual, mais o controle conferido nas 152 provas |
| Materiais de cenário (`build.gd`, `prop`, `floor`) | Aceitável | Metal, aspereza, normal e desgaste já existem. Falta detalhe de perto e variação | Terra, rocha e casca de foto; cores de tinta possíveis |
| Arenas e estádios | Aceitável | Geometria rica (1 a 3,5 milhões de triângulos). Entorno e lado da câmera mais pobres | Entorno e árvores mais ricos; carros instanciados |
| Água, areia, grama | Aceitável | Água com ondas de verdade, areia com pegadas, grama em lâminas | Igual |
| Luz | Em aprimoramento | Sol, preenchimento e contraluz por direcionais; sem iluminação global, sem reflexo local, sem névoa volumétrica | Céu calculado, reflexo do próprio lugar, AgX, névoa de refletor na Ultra. Sem iluminação global em tempo real |
| Público | Em aprimoramento | Bom de longe, simples a menos de 12 m | Rosto, dobras e roupas de perto |
| Corpo dos atletas | Em aprimoramento | MakeHuman com 24 traços de rosto. Falta músculo que se deforma, relevo fino e boca por dentro | Anatomia esculpida, músculo que incha |
| Pele, olhos, cabelo | Em aprimoramento | Já há espalhamento de luz na pele e íris com relevo. Texturas de até 1024 a 2048; cabelo em cartões | Poros, suor, 14 penteados em fios com física, barba em fios |
| Rosto em movimento | Em aprimoramento | `emote`, piscada e olhar existem; faltam formas de boca, testa e olhos independentes | 16 canais, 13 emoções ligadas às provas |
| Animação | Em aprimoramento | Clipes do CMU, pé travado, IK próprio, camadas. Sem busca de movimento, sem queda com física | Busca de movimento em 7.540 quadros, inércia, queda com física |
| Câmera | Em aprimoramento | `TvCam` com tripé, lente longa e foco. Sem replay e sem câmera lenta | Abertura, replays com câmera lenta, plano do vencedor |
| Som | Precisa ser substituído | 14 vozes sem posição, sem canais de mixagem, sem reverberação; sons sintetizados | Seis canais, som com lugar, cinco salas, músicas e locutor |
| Menus e placar | Precisa ser substituído | Tudo desenhado à mão em `game.gd` e `hud.gd`; funciona, mas o visual é simples | Refeitos, com marca própria e estúdio 3D |
| Desempenho | Em aprimoramento | Nunca medido em placa de vídeo real. A cena já é montada em segundo plano; falta aquecer o primeiro desenho | Carregamento em segundo plano. **Placa de vídeo real ainda não medida** |

## Quem mexe em quê

| Frente | Dona de | Arquivos novos em |
| --- | --- | --- |
| Gráficos e cenários | `scripts/venue/*`, `assets/texturas`, shaders de cenário, `agua/` | `scripts/venue/` |
| Personagens | `athlete/athlete_body.gd`, `garment.gd`, `cloth.gd`, `mh_base.gd`, `horse.gd`, `core/person.gd`, `extras.gd`, `kits.gd`, `cast.gd`, `assets/humanos`, shaders `athlete*`, `eye`, `hair`, `pelo`, `shoe` | `scripts/athlete/` |
| Animação e física | `athlete/athlete.gd`, `bones.gd`, `clips.gd`, `moves.gd`, `plays.gd`, `pose.gd`, `strokes.gd`, `climber.gd`, `core/mover.gd`, `assets/animacoes`, gestos dentro de `scripts/sports/` | `scripts/anim/` |
| Menus e identidade | `core/game.gd` (telas), `core/hud.gd`, `assets/ui`, `assets/fonts`, `icon.svg` | `scripts/ui/` |
| Câmeras e som | `core/tv_cam.gd`, `core/sfx.gd`, `assets/sons`, `Game._pod_cam` | `scripts/cine/`, `scripts/som/` |
| Integração e desempenho | `core/gfx.gd`, `core/save.gd`, `core/db.gd`, `project.godot`, `export_presets.cfg`, `tools/ci.sh`, `HANDOFF.md`, `AUDITORIA.md` | `tools/` |

### Pontos de maior conflito

- **`core/sport.gd`**: todos passam por ele. Só ganchos de poucas linhas que chamam um arquivo seu.
- **`core/game.gd`**: é da frente de menus. Câmeras só mexe em `_pod_cam` e `_ceremony`; os outros não editam.
- **`scripts/sports/*.gd`**: gesto é da animação; os outros só trocam a linha de que precisam.
- **`Stage.sky` e `venue/lights.gd`**: só gráficos. A névoa e o foco da câmera pedem por lá.
- **Rosto**: personagens criam as formas do rosto e publicam os nomes; animação decide quando usar cada uma.
- **`project.godot` e `HANDOFF.md`**: peça a mudança à integração. Cada frente escreve o seu relato em `podium/docs/<frente>.md`.
- Opção nova: a chave entra em `Save.d["opcoes"]` numa linha própria, no fim.

## Qualidade gráfica

`Gfx.level` vai de 0 a 4 (Baixa, Média, Alta, Ultra, Cinematográfica). Use `if Gfx.at(Gfx.ULTRA):` ou `Gfx.pick([a, b, c, d, e])`.
`Stage.quality` segue existindo de 0 a 2. Todo efeito caro novo nasce ligado a um nível, e Baixa continua leve.
`Gfx` já cuida de escala, suavização de bordas, tamanho da sombra e resolução automática.

| Nível | Meta | Para |
| --- | --- | --- |
| Baixa | 60 quadros em 1080p | vídeo integrado |
| Média | 60 em 1080p | placas de entrada |
| Alta | 60 em 1080p | placas intermediárias |
| Ultra | 60 em 1440p | placas fortes |
| Cinematográfica | 30 em 1440p | fotos, replays, placas de topo |

As metas ainda não foram conferidas: a nuvem não tem placa de vídeo.

## O que a engine faz e não faz (Godot 4.7.2, conferido nela)

- **Tem:** iluminação global em tempo real (SDFGI e VoxelGI), luz de área, sonda de reflexo, reflexo de tela, névoa volumétrica,
  espalhamento de luz na pele, decalques, AgX, TAA, FSR 1 e 2, efeitos próprios por `CompositorEffect`, IK (`TwoBoneIK3D`,
  `FABRIK3D`), ossos com mola, corpo físico por ossos, som posicional, canais, reverberação e música em camadas.
- **Tem, mas não serve aqui:** `LightmapGI` precisa ser calculado no editor, e os cenários são montados por código.
  O traçado de raios existe só como função de baixo nível, sem material, sem luz e sem filtro de ruído: seria escrever um renderizador.
- **Não tem:** busca de movimento, desfoque de movimento, reflexo plano, carregamento de textura aos poucos, geometria
  virtual, cabelo em fios, DLSS. Os três primeiros dá para construir; os outros, não de forma razoável.
- **Cuidados:** SDFGI vale para o que não se move. TAA borra o que se mexe só no shader (público, grama, água). Várias SpotLight com sombra
  no ginásio falharam no Vulkan por software. Godot roda o jogo em um núcleo principal: 22 atletas já custam 1,8 ms por quadro.

## Montagem em segundo plano

A arena e os atletas são montados em outra linha, **fora da árvore**, por `core/mount.gd`; antes a tela parava de 1 a 7 s.
Dentro de `_setup` e de tudo em `scripts/venue/`, `global_transform`, `global_position`, `look_at` e `get_tree()` não valem.
Use `Mount.world(no)` e `Basis.looking_at`. Quem precisa da árvore faz isso em `_ready` ou no primeiro quadro.
`Mount.progress` vai de 0 a 1 para a tela de carregamento. `tools/run.sh load_cost --ids=100m,solo` mede cada etapa.

## Maior ganho visual, na ordem

1. Luz: iluminação global e reflexo local em ginásios, exposição e cor por ambiente.
2. Rosto e pele nos planos fechados, que é onde o jogo mais denuncia que é simples.
3. Menus, placar e marca: é a primeira impressão.
4. Replays, câmera lenta e som com espaço.
5. Trocas de movimento sem emenda e reação ao contato.

## Entregar para a integração

1. Trabalhe na sua branch, em commits pequenos, com o jogo sempre abrindo. Traga a branch de integração com `git merge` a cada etapa.
2. Antes de avisar: `bash tools/chk.sh`, `bash tools/provas.sh "ids tocados" "1 2"` e fotos antes e depois.
3. Avise a conversa de integração com o commit. Ela junta, roda as 152 provas e devolve se algo quebrar.
4. Não abra pull request para a `main` nem mude a versão: sai tudo pela integração.
5. Recurso externo só com licença que permita uso e redistribuição, registrada em `CREDITOS.md`. Nada de marca ou pessoa real.

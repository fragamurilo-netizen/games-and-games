# HANDOFF · Cidades Vivas

Prompt para o próximo agente. Leia tudo antes de começar. Responda à Marcia sempre em
português do Brasil.

## Contexto

- Repositório `fragamurilo-netizen/games-and-games`, jogo em `cidades-vivas/` (Godot 4.7.2,
  GDScript, Jolt). GDD em `docs/gdd/` (README = índice; `PROGRESSO.md` = checklist por marco).
- Cadeia de PRs (nenhuma mergeada): #157 (base jogável) ← #158 ← #159 (GDD) ← **#161**
  (branch `claude/project-thread-3cxhgm`, trabalho deste thread). Não faça merge sem a Marcia pedir.
- Antes de entregar, rode: `tools/ci_run.sh` com `check`, `sim_test --horas=24`, `play_test`,
  `physics_test` (veja `.github/workflows/verificar-cidades-vivas.yml`). Fotos: `xvfb-run`
  com `mesa-vulkan-drivers` (`tools/ragdoll_shots.gd`, `tools/interact_shots.gd`).
- **Regra fixa:** sempre que entregar algo, marque no `docs/gdd/PROGRESSO.md` e republique a
  página do GDD (artifact `9327f8f9-e134-46f4-a708-89126b4fdc3e`; fonte em `index.html` +
  `index.json` + `gdd/*.md`, marked via cdn.jsdelivr).
- Entregar exe Windows: export preset "Windows" (embed_pck), zip, partes de 20 MB, copiar
  para `C:\Users\fraga\Downloads\CidadesVivas-teste\vN\` (última entregue: v3; próxima v4). Página do GDD: última versão 1797425496-b230.

## Regras que não mudam (ActionGate, cap. 7.5)

- Crianças (≤12) intocáveis. Adolescentes (13–17) podem brigar, mas só desmaiam (nunca morrem,
  nunca são mutilados); arma, fogo, explosão, veículo e arremesso não os atingem.
- Romance, sedução, nudez, intimidade e lugares adultos: só adultos. Romance juvenil inocente
  só entre NPCs adolescentes, diferença máx. 2 anos, nunca com adulto nem com o jogador.
- Arte original sempre (nada copiado de outros jogos).

## 1. Física (feito: #161 e #176)

Feito na #176 (branch `claude/project-thread-jdv0r3`, empilhada sobre a #161): levantar do
ragdoll de costas/de bruços (`HumanAnimator` poses `levantar_*`), carro devagar empurra gente
(`NpcBody.car_nudge`), pneus com deriva e suspensão por roda (`Vehicle._tires`,
`_suspension`), quebráveis (`scripts/world/breakable.gd`: vitrines do térreo, `painel_vidro`,
`cerca_madeira`, hidrante que esguicha), piso (`Terrain.surface_at/ground`: areia, terra,
lama; `relevo.lama` no JSON da cidade), lataria (`scripts/vehicles/body_damage.gd`) e o
`check` conferindo colisão de cada andar. Fotos: `getup_shots`, `break_shots`, `dent_shots`.

Ideias que ficaram de fora: cerca de madeira ainda não foi colocada no mapa (só existe como
objeto); água mexendo no andar/dirigir está na frente da água; som de vidro e batida.

## 2. Retratos de diálogo (feito na #176, faltam as artes)

Caixa de fala pronta (`scripts/ui/dialogue_box.gd`, `hud.dialogue.show_line(id, fala,
expressao)`), elenco em `data/personagens.json`, GDD 20.2 e `docs/ESTILO.md` "Retratos" com a
proposta (busto semi-realista pintado). Foi feita uma pergunta à dona sobre o estilo; se ela
escolher outro, mudar só o texto do 20.2 e do ESTILO. Falta gerar os PNGs em
`assets/retratos/<id>_<expressao>.png` e ligar a caixa às conversas das missões.

## 3. Elenco e catálogo "Maré Alta"

Feito: anexos no GDD (#161), caps. 11 e 30 unificados (#176, tabela de mudanças no 11.8).
Falta:
1. Republicar a página do GDD (artifact `9327f8f9-…`): a sessão da #176 não tinha acesso a
   esse artifact. Arquivos mudados: `gdd/11-elenco.md`, `gdd/20-interacao.md`,
   `gdd/30-historia-mare-alta.md`, `gdd/PROGRESSO.md`.
2. Gerar o exe v4 e copiar para `C:\Users\fraga\Downloads\CidadesVivas-teste\v4\` (precisa
   do computador da dona). Controles novos: E pega/larga e avança a fala, clique arremessa,
   soco empurra objetos e quebra vidro.

<!-- As tarefas de mapa e de água acrescentam as seções delas abaixo. -->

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

## 1. Física (feito na #161 e no PR do branch `claude/project-thread-qdan8c`)

Feito na #161: Jolt, `PhysProp`, carro empurra objetos e toma dano por velocidade, balanço da
carroceria, esbarrão faz cambalear, ragdoll básico, soco empurra objetos, pegar/largar/arremessar.

Feito no branch `claude/project-thread-qdan8c` (PR empilhado sobre a #161), com testes em
`tools/physics_test.gd` (passando) e `tools/check.gd` (passando):
1. Ragdoll volta para a animação sem pular (`Ragdoll.capture_pose`, `HumanAnimator.set_pose_from`)
   e a pessoa levanta animada de costas (senta, ajoelha, fica de pé) ou de bruços (flexão, de
   quatro, ajoelha). `Ragdoll.face_up()` estava invertido e foi corrigido.
2. Carro devagar (abaixo de ~11 km/h) empurra adulto, que cambaleia e cai acima de ~6 km/h
   (ação `empurrao_carro`, crime "agressao" se cair); criança e adolescente saem da frente.
3. `scripts/vehicles/chassis.gd`: suspensão por raio em cada roda (mola e amortecedor na
   carroceria) e pneus com curva que satura (derrapa no limite, freio de mão solta a traseira);
   tração e freio limitados pelo atrito do chão.
4. `scripts/world/breakable.gd`: vitrines (Plan.VITRINE vira vidro sólido e quebrável), cercas
   de restinga na praia (novo objeto `cerca_madeira`, 70 segmentos em `porto_aurora.json`) e
   hidrantes na calçada (a cada ~70 m) que esguicham. Carro, tiro, soco, pé de cabra e objeto
   arremessado quebram. Crime novo "dano" (Bus.broken -> GameRoot).
5. Chão em `Terrain.surface_at` / `Terrain.ground_at` (pavimento, terra, rocha, areia, areia
   molhada, lama; física em `data/config.json`, "chao"): andar a pé e dirigir mais lentos, roda
   patina, carro afunda, poeira. A água ficou com a frente da água (PR #163, Ocean).
6. `scripts/vehicles/body_damage.gd`: lataria amassa no ponto da batida (vértices da malha) e
   peças soltam por região (para-choque com placa, retrovisor, farol, lanterna).
7. Colisão em tudo: janelas agora têm colisão; o `check` percorre cada andar de cada prédio
   (piso em todo cômodo, parede/janela/vitrine/muro/grade bloqueando).
Pedidos da dona também feitos: só pega o que tem `"pegavel": true` em `objects.json`; encostar
não empurra, empurrar é andar contra o objeto por 0,35 s (`scripts/actors/foot_contact.gd`,
mais lento quanto mais pesado, sem tombar, vagas de sentar vão junto); parado perto de um apoio
o jogador debruça (parapeito/balcão), encosta na parede ou olha a beirada.

Falta:
- Rodar e conferir as fotos: `tools/physics_shots.gd` (não chegou a rodar até o fim; use
  `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run ...` se não houver mesa-vulkan).
  Ajustar as poses novas (levantar, debruçado, encostado, beirada, empurrar) olhando as fotos.
- NPCs também debruçarem/encostarem quando esperam; NPC andando mais devagar na areia.
- Vitrine quebrada não acende à noite (fica fora de `glass_meshes`).
- Resolver conflitos com a PR #163 (água) em `player.gd`, `npc_body.gd` e `vehicle.gd` no merge.
- Rodar `sim_test --horas=24` e `play_test` (não rodaram neste thread por falta de tempo).

## 2. Retratos de diálogo (cap. 20.2 + docs/ESTILO.md)

**Decidido pela dona:** busto semi-realista pintado (a primeira opção abaixo). Os retratos
passaram para outra frente; este item fica registrado só para ela.

A Marcia quer: ao falar com personagens da história, aparece **retrato + fala**. Ela perguntou
**qual estilo gráfico usar para gerar os retratos** e ainda não recebeu resposta. Proposta a
enviar e registrar no GDD:
- Busto semi-realista pintado, vista 3/4, luz quente, fundo da cidade desfocado.
- Expressões por personagem: neutra, feliz, brava, triste (mínimo).
- Moldura na paleta da UI (coral, teal, painel escuro); 512×512 PNG; nome do arquivo
  `retratos/<id_personagem>_<expressao>.png`.
Tarefas: escrever subseção "Retrato e caixa de fala" no cap. 20.2 (`docs/gdd/20-interacao.md`)
e a seção de retratos em `docs/ESTILO.md`; depois implementar a caixa de fala (UI) que lê o
retrato pelo id do personagem com fallback para silhueta. Moradores comuns sem retrato.

## 3. Elenco e catálogo "Maré Alta"

Feito: os anexos da Marcia viraram `docs/gdd/historia/mare-alta-elenco.md` (do .docx) e
`docs/gdd/historia/mare-alta-campanha.md` (do .html); notas no topo dos caps. 11 e 30
apontam para eles (o material ampliado prevalece); README atualizado.
Falta:
1. (Feito) Arquivos no `index.json` da página do GDD, grupo "História", e página republicada.
2. Unificar caps. 11 e 30 com o material ampliado (nomes, idades, papéis; resolver conflitos
   a favor do material da Marcia, conferindo as regras de idade acima).
3. Atualizar o corpo da PR #161 (ragdoll, pegar/arremessar, soco em objetos, novos objetos
   soltos, docs Maré Alta).
4. Gerar o exe v4 e avisar a Marcia dos controles novos: E pega/larga (só objetos pegáveis),
   clique arremessa, andar contra um objeto empurra, parado perto de parapeito/parede apoia.
   Itens 2, 3 e 4 desta seção ainda não foram feitos (os créditos acabaram).

<!-- As tarefas de mapa e de água acrescentam as seções delas abaixo. -->

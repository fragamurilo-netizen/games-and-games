# AGENTS.md — Cidades Vivas

Mundo aberto isométrico em Godot 4.7.2 (Forward+, PC), ambientado em 2026, com cinco cidades
feitas uma por vez. Jogo +18: crime, violência e vida adulta dos moradores. Sexo só entre adultos, mostrado
com realismo mas sem ser explícito, e nunca violência sexual; crianças e adolescentes ficam fora de todo conteúdo sexual.
Crianças (até 12) não podem ser atacadas; adolescentes (13 a 17) brigam mas nunca morrem e só
namoram entre eles, de forma inocente (`docs/gdd/04`, `07` e `42`). Design completo em `docs/gdd/`. Leia também o `AGENTS.md` da raiz.

## Regras

- Tom adulto e sério, nunca galhofa: nomes de gente, lugar, empresa e marca soam reais e
  críveis, sem trocadilho nem piada (ver `docs/gdd/README.md`, "Tom").
- Português do Brasil em respostas, commits, PRs, textos do jogo e comentários. Identificadores
  do código em inglês.
- Conteúdo mora em `data/` (JSON). Código não tem nome de prédio, móvel, emprego ou fala.
  Para criar conteúdo novo, veja `docs/CONTEUDO.md`.
- Visual 100% próprio: nada de modelo, textura, logo, nome ou mapa copiado de outro jogo.
  Malhas são procedurais (MeshBatch) e os materiais saem dos shaders de `assets/shaders/`.
  Assets externos só CC0 e anotados em `docs/ESTILO.md`.
- O dono quer gráfico detalhado (nível The Sims 1 / The Precinct / Project Zomboid), nunca
  "low-poly". Quinas arredondadas, normais suaves, padrões nos materiais, contorno leve.
- Sem medo de tamanho: o jogo pode passar de 50 GB e a máquina-alvo é o PC do dono. Não corte
  detalhe para economizar disco; dados pesados gerados ficam fora do git
  (`docs/gdd/README.md`, "Tamanho e máquina-alvo").
- Nada de `.godot/`, `*.import` nem `build/` no git.

## Rodar

```bash
bash tools/setup_godot.sh                       # instala o Godot e importa
godot --path .                                  # joga
godot --headless --path . -- --tool=check       # o mesmo teste do CI
godot --headless --path . -- --tool=sim_test --horas=24   # um dia da cidade, sem tela
```

Ferramentas ficam em `tools/` e rodam com `-- --tool=NOME` (o `main.gd` carrega
`res://tools/NOME.gd` com os autoloads prontos). Fotos precisam de tela (xvfb + Vulkan):

```bash
xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan \
  --resolution 1600x900 -- --tool=play_test --out=/tmp/jogo
```

`preview_building` (`--id=padaria --fotos=fora,dentro,noite`), `preview_city`, `preview_people`,
`preview_vehicles`, `preview_traffic` e `play_test` salvam PNGs para conferir o visual.

## Armadilhas do GDScript aqui

- Classe nova com `class_name` só aparece depois de `godot --headless --path . --import`.
- `:=` não infere tipo de `Dictionary[...]`, `.call()` ou de nó tipado como `Node`
  (`game.rng`, `game.sim`): escreva o tipo.
- Números de JSON chegam como `float`: `1 in [1.0]` é falso. Compare com `int(x) == y`.
- Frente dos personagens e veículos é +Z; esquerda é +X. Trânsito é mão direita.
- `(dic[k] as PackedInt32Array).append(x)` não grava: o `as` devolve uma cópia. Guarde `Array`
  comum dentro de `Dictionary`/`Array`, ou leia, altere e grave de volta.

## Mapa do código

Veja `docs/ARQUITETURA.md`. Plano das próximas cidades: `docs/ROADMAP.md`.

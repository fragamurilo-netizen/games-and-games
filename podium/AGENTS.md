# Podium: convenções

Jogo de olimpíadas para PC (Windows), Godot 4.7.2, Forward+. Para saber o que já está pronto, o que falta
e como continuar, leia o [HANDOFF.md](HANDOFF.md).

- Português do Brasil em tudo que o jogador lê, nos comentários, commits e PRs. Nomes no código em inglês.
- Marca fictícia "Jogos Mundiais 2028". O repositório é público: nada de anéis, logotipos, mascotes, patrocinadores ou
  fotos de atletas reais. Nomes são realistas, sorteados por país.
- Estilo: rumo ao fotorrealismo (pedido do dono em 26/12/2026). A referência é uma transmissão de TV: luz, lente, cor e
  movimento de câmera de verdade, corpos e quadras nas medidas oficiais (`tools/quadras_test.gd`, `tools/antropo.gd`).
- Não vão para o git: `.godot/`, `*.import`, `*.uid`, `build/`, executáveis, chaves e senhas.
- Não mexa nos outros jogos do repositório.
- Todo esporte precisa funcionar com teclado, controle e robô de teste (`_bot`), e terminar sozinho.
- Antes de cada commit rode `bash tools/chk.sh` e jogue as provas alteradas com `bash tools/provas.sh "ids" "1 2 3"`.
- Coisa visual se confere em foto (`bash tools/fotos.sh`), não só no código.

Cuidados com GDScript aqui: evite `:=` quando o valor vem de dicionário ou array sem tipo; `const` de dicionário é somente
leitura (use `.duplicate()`); `append` num PackedArray convertido com `as` altera uma cópia.

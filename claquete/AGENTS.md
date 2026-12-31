# AGENTS.md: Filmdom

O jogo se chama **Filmdom** desde a 1.4 (antes, Claquete). A pasta `claquete/` e o nome do fluxo no GitHub continuam os mesmos.

Simulador do mundo do cinema para PC e Android (Godot 4.7.2), em português do Brasil, inglês e espanhol. Assinado por Game Overdrive Studios. O que foi pedido, o que está pronto e o que
falta: `docs/HANDOFF.md`. Design: `docs/GDD.md`.

## Comandos

`bash tools/dev.sh` lista tudo. Os principais:

- `importar`: rode depois de criar arquivo com `class_name`. `checar`: compila todos os scripts.
- `testar`: dados, scripts, regras e telas, igual ao GitHub. `testar rapido` pula as telas.
- `balanco [anos] [partidas]`: economia com o robô jogando em vários anos e países. Rode depois de mexer em número.
- `dados`: refaz `data/mundo`. `coletar`: busca de novo na Wikidata.
- `fotos`: imagem de cada tela em `build/telas`. `arte <folha>`: folhas do motor 2D. `windows`: gera o executável.

## Onde fica o quê

- `data/*.json`: regras e textos (gêneros, imprevistos, países, prêmios, capas, títulos, olheiros), editados à mão.
- `data/mundo/*.json`: **gerado**. Edite `data/fonte/` (`atores.txt`, `diretores.txt`, `rostos.txt`, `medidas_corpo.txt`,
  `ajustes.json`) e rode `dados`.
- `scripts/banco.gd`: conteúdo fixo. `scripts/sim/`: regras puras, sem tela; `mundo.gd` é o estado e o relógio semanal.
- `scripts/arte/`: motor 2D em SVG. `scripts/cenas/`: isométrico. `scripts/ui/`: peças e uma `tela_*.gd` por lugar.
- `scripts/principal.gd`: abre os lugares (`LUGARES`), guarda o estado de cada um (`estado(lugar)`) e o caminho de volta.
- `scripts/ferramentas/`: testes, robô, folhas de arte e fotos das telas.

## Receitas

- **Lugar novo**: `scripts/ui/tela_x.gd` estendendo `Tela` (`monta()`, `topo()`, `muda(chave, valor)`), linha em `LUGARES`,
  prédio em `scripts/cenas/lote.gd` e uma foto em `tools/fotos.sh`.
- **Imprevisto novo**: objeto em `data/eventos.json`. `custo` é fração do orçamento.
- **Campo novo no estado**: inclua em `Mundo._campos()` para ser salvo e leia com `get()` nas partidas antigas.
- **Sorteio que não pode mexer na partida**: use um dado à parte, como `Concorrentes._a_parte` ou `Sorteio._a_parte`.
- **Objeto pintado numa tela** (mesa, livro, passaporte, prédio): desenhe a peça em `tools/telao/mesa.js`, rode `node tools/telao/gera.js nome` e escreva por cima com `Pecas.pintado(nome, área, conteúdo)`. A peça sai em branco: texto e números são sempre do jogo.
- **Rosto**: `arte/feicoes.gd` e `relevo.gd` esculpem, `madeixas.gd` faz o cabelo, `barbas.gd` a barba, `identidade.gd` dá osso, detalhe e pose a cada pessoa. Gente real descrita só recebe o que está escrito em `data/fonte/rostos.txt`; o cabeçalho do arquivo explica os códigos.
- **Corpo e roupa**: `arte/molde.gd` guarda volume, material e dobra; `membros.gd` desenha braços, mãos, pernas e calçados. Confira com `arte provador`, `arte fantoche` e `arte boneco_zoom`.
- **Ação nova de ator em cena**: tipo em `Interpretacao.pose`. Confira o movimento com `--tool=cena --o=atores --tipos=x --tempos=4`. **Luz do isométrico**: `arte/solar.gd`; toda peça nova de `iso.gd` precisa dizer a qual face pertence.
- **Teste novo**: `scripts/ferramentas/teste_x.gd` com `static func rodar(t)`, função `_x()` e nome na lista em `ferramentas.gd`, e na linha dos grupos em `tools/ci.sh`.
- **Texto novo na tela**: escreva em português e acrescente inglês e espanhol em `data/idiomas/`; texto desenhado com `draw_string` passa por `Fala.t`.
- **Marca do jogo**: `node tools/marca/logo.js` refaz logo, ícone e abertura em `assets/marca`. **Trailer do jogo**: `bash tools/promo.sh saída.mp4 [cena]`; com `LINGUA=en`, o trailer em inglês (`promo_en.gd` e `trilha_en.py`).
- **Lata ou objetivo da campanha**: edite `tools/campanha_texto.py` e rode `python3 tools/campanha_texto.py`. Predicado novo entra em `Campanha._vale`; o robô de `teste_campanha.gd` precisa saber cumprir. Personagem de campanha é sempre inventado. Meça com `--tool=campanha --lata=id`.
- **Quadro de cinejornal**: vinheta `q_nome` em `tools/telao/campanha.js`, pintura em `assets/vida/q_nome.cena` e `{arte, txt, quem}` na lista de quadros.
- **Regra da casa nova**: linha em `Regras.AJUSTES` (e em `PADRAO`), leitura com `Regras.v` ou `Regras.f` no ponto da simulação, e teste em `teste_campanha._regras`.
- **Composição de capa nova**: função em `scripts/arte/capa.gd` e peso em `data/capas.json`.

## Regras

- Dinheiro em milhões de dólares **da época** (`Banco.indice(ano)`). Sorteio só por `Mundo.rng`: a mesma semente dá a
  mesma partida.
- Peça de divulgação (trailer do jogo, fotos): só gente, casa e prêmio inventados.
- Gente real: nada de crime, doença, vício, romance, morte, fala ou má conduta inventados. Só maiores de 18 anos. Nenhuma
  fotografia no jogo: todo mundo é desenhado pelo motor 2D.
- Mirins e adolescentes são sempre inventados. Romance, escândalo, assédio, favores e temas +18 só a partir dos 18 anos:
  passe por `Mirins` e rode o grupo `mirins` ao criar sistema que mexa com pessoas.
- Casas rivais e chefes são inventados e só falam de filmes da partida. Filme real mostra números, nunca crítica inventada.
- Letra colorida sobre painel passa por `Ui.sobre_painel`, que acerta a leitura no claro e no escuro. Sobre papel, use a tinta escura.
- Este projeto guarda a edição pessoal, com nomes reais. A edição da loja (Android) é montada numa cópia por `tools/loja/edicao_loja.sh` e nunca leva nome real de pessoa. Não exporte o projeto direto para a loja.
- Telas de jogo, não painel: papel, película, cortiça, letreiro. Amarelo só no comando principal.
- Não versione `.godot/`, `*.import` nem `build/`.

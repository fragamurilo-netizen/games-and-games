# Painel de Jogos

App local (Windows) para o dono acompanhar entregas, linha do tempo, comparações, imagens e vídeos
dos jogos. Go só com a biblioteca padrão e `golang.org/x/image`; a tela é HTML, CSS e JS puros em
`web/`, embutidos no programa. Tudo em português do Brasil.

- Testar: `go vet ./... && go test ./...`. Gerar para Windows: `./construir.sh` (sai em `dist/`).
- Rodar em outra pasta de dados: `PAINEL_DIR=/tmp/x go run . servir`, em http://127.0.0.1:47821.
- `banco.go` guarda tudo em `dados/painel.json`. Vários programas gravam ao mesmo tempo: altere só por
  `mudar()` e nunca edite o arquivo à mão.
- `github.go` lê PRs, `pastas.go` lê Downloads e Entrada, `mcp.go` atende o ChatGPT e o Claude,
  `conectar.go` mexe nas configurações deles, `servidor.go` atende a tela.
- `central.go` cuida da pasta única de projetos (`painel-cli central <pasta>`): cópias em `repos/`, uma worktree
  por tarefa em `trabalho/`. Nunca desfaça nem apague trabalho dali. Projeto com `local` não ganha cópia.
- A descrição das ferramentas em `mcp.go` entra no contexto da IA em toda conversa. Mantenha curta.
- Os dados e as mídias do dono não entram neste repositório, que é público.

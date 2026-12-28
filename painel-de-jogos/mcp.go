package main

import (
	"bufio"
	"encoding/json"
	"io"
	"os"
	"path/filepath"
	"time"
)

// Servidor MCP por entrada e saída padrão. São só três ferramentas, com textos
// curtos, porque a descrição delas entra no contexto da IA em toda conversa.

const ferramentas = `[{"name":"registrar_entrega","description":"Registra no Painel de Jogos do usuário uma versão ou entrega de um jogo. Chame 1 vez, ao terminar a entrega. Cria o jogo se for novo; repetir a versão completa a existente.","inputSchema":{"type":"object","properties":{"jogo":{"type":"string"},"versao":{"type":"string"},"titulo":{"type":"string","description":"até 80 letras"},"itens":{"type":"array","items":{"type":"string"},"description":"até 6 mudanças curtas"},"midias":{"type":"array","items":{"type":"string"},"description":"caminhos locais de imagens e vídeos"},"antes":{"type":"string","description":"imagem ou vídeo de antes"},"depois":{"type":"string"},"pasta":{"type":"string","description":"pasta local do projeto"},"status":{"enum":["entregue","andamento"]}},"required":["jogo","titulo"]}},{"name":"preparar_trabalho","description":"Antes de mexer no código de um jogo ou projeto do usuário: busca a versão mais nova e devolve uma pasta só para a sua tarefa.","inputSchema":{"type":"object","properties":{"projeto":{"type":"string"},"assunto":{"type":"string","description":"2 a 4 palavras"}},"required":["projeto","assunto"]}},{"name":"resumo_jogos","description":"Versão atual e últimas entregas dos jogos e projetos do usuário, com qual IA fez.","annotations":{"readOnlyHint":true},"inputSchema":{"type":"object","properties":{"jogo":{"type":"string"},"limite":{"type":"integer"}}}}]`

// Chega também ao Claude Desktop, que não lê AGENTS.md nem CLAUDE.md.
const instrucoesMCP = "Versões e entregas de todos os jogos e projetos do usuário, compartilhadas entre Codex e Claude. Para falar do estado de um projeto, use resumo_jogos em vez da memória."

// emDia lê o GitHub e as pastas antes de responder a uma IA, para valer também com
// o painel fechado. No máximo a cada 5 minutos, e sem prender a resposta.
func (l *Loja) emDia() {
	marca := filepath.Join(l.raiz, "dados", "lido-pela-ia")
	if st, err := os.Stat(marca); err == nil && time.Since(st.ModTime()) < 5*time.Minute {
		return
	}
	os.WriteFile(marca, nil, 0o644)
	fim := make(chan struct{})
	go func() {
		defer close(fim)
		l.lerLocais()
		l.sincronizar()
		central := ""
		l.ler(func(b *Banco) { central = b.Central })
		if central != "" && existe(central) {
			l.escreverIndice(central)
		}
	}()
	select {
	case <-fim:
	case <-time.After(20 * time.Second):
	}
}

type recado struct {
	ID     json.RawMessage `json:"id"`
	Method string          `json:"method"`
	Params json.RawMessage `json:"params"`
}

func (l *Loja) mcp(entrada io.Reader, saida io.Writer, fonte string) error {
	s := bufio.NewScanner(entrada)
	s.Buffer(make([]byte, 1<<16), 16<<20)
	responder := func(id json.RawMessage, campo string, valor any) {
		d, _ := json.Marshal(map[string]any{"jsonrpc": "2.0", "id": id, campo: valor})
		saida.Write(append(d, '\n'))
	}
	for s.Scan() {
		if len(s.Bytes()) == 0 {
			continue
		}
		var r recado
		if json.Unmarshal(s.Bytes(), &r) != nil {
			responder(json.RawMessage("null"), "error", map[string]any{"code": -32700, "message": "JSON inválido"})
			continue
		}
		if len(r.ID) == 0 {
			continue // aviso, não espera resposta
		}
		switch r.Method {
		case "initialize":
			var p struct {
				ProtocolVersion string `json:"protocolVersion"`
			}
			json.Unmarshal(r.Params, &p)
			if p.ProtocolVersion == "" {
				p.ProtocolVersion = "2025-06-18"
			}
			responder(r.ID, "result", map[string]any{"protocolVersion": p.ProtocolVersion, "capabilities": map[string]any{"tools": map[string]any{}},
				"instructions": instrucoesMCP,
				"serverInfo":   map[string]any{"name": "painel-jogos", "version": versaoPainel}})
		case "ping":
			responder(r.ID, "result", map[string]any{})
		case "tools/list":
			responder(r.ID, "result", map[string]any{"tools": json.RawMessage(ferramentas)})
		case "tools/call":
			var p struct {
				Name      string          `json:"name"`
				Arguments json.RawMessage `json:"arguments"`
			}
			json.Unmarshal(r.Params, &p)
			if len(p.Arguments) == 0 {
				p.Arguments = json.RawMessage("{}")
			}
			var texto string
			var err error
			switch p.Name {
			case "registrar_entrega":
				var ped Pedido
				if err = json.Unmarshal(p.Arguments, &ped); err == nil {
					ped.Fonte = fonte
					_, texto, err = l.registrar(ped)
				}
			case "preparar_trabalho":
				var q struct{ Projeto, Assunto string }
				if err = json.Unmarshal(p.Arguments, &q); err == nil {
					l.emDia()
					texto, err = l.prepararTrabalho(q.Projeto, q.Assunto, fonte)
				}
			case "resumo_jogos":
				var q struct {
					Jogo   string `json:"jogo"`
					Limite int    `json:"limite"`
				}
				if err = json.Unmarshal(p.Arguments, &q); err == nil {
					l.emDia()
					texto, err = l.resumo(q.Jogo, q.Limite)
				}
			default:
				responder(r.ID, "error", map[string]any{"code": -32602, "message": "ferramenta desconhecida"})
				continue
			}
			if err != nil {
				texto = "erro: " + err.Error()
			}
			responder(r.ID, "result", map[string]any{"content": []any{map[string]any{"type": "text", "text": texto}}, "isError": err != nil})
		default:
			responder(r.ID, "error", map[string]any{"code": -32601, "message": "método desconhecido"})
		}
	}
	return s.Err()
}

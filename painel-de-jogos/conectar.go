package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"runtime"
	"strings"
	"time"
)

// Liga o painel ao ChatGPT (Codex), ao Claude Code e ao Claude Desktop, mexendo
// só no trecho "painel-jogos" de cada configuração e guardando cópia antes.

const nomeMCP = "painel-jogos"

const inicioAviso, fimAviso = "<!-- painel-de-jogos -->", "<!-- /painel-de-jogos -->"

func (l *Loja) aviso() string {
	onde := ""
	l.ler(func(b *Banco) {
		if b.Central != "" {
			onde = " A lista de todos os projetos, com versão, pasta e última entrega, fica em " + filepath.Join(b.Central, "PROJETOS.md") + "."
		}
	})
	return inicioAviso + `
Painel de Jogos: antes de mexer no código de um jogo ou projeto do usuário neste computador, chame preparar_trabalho e trabalhe na pasta que ela devolver; ela sempre parte da versão mais nova. Ao entregar uma versão de um jogo do usuário neste computador, chame a ferramenta registrar_entrega (painel-jogos) uma única vez, com itens curtos, a pasta do projeto e os caminhos das imagens e vídeos que você já gerou. Não crie mídia nem releia arquivos só para o painel. Para lembrar o estado de um jogo, use resumo_jogos antes de abrir documentos; ela mostra também o que a outra IA entregou.` + onde + "\n" + fimAviso
}

type Ligacao struct {
	Nome   string `json:"nome"`
	Ligado bool   `json:"ligado"`
	Existe bool   `json:"existe"`
	Erro   string `json:"erro,omitempty"`
}

func existe(p string) bool { _, err := os.Stat(p); return err == nil }

func gravarComCopia(p string, novo []byte) error {
	velho, err := os.ReadFile(p)
	if err == nil {
		if bytes.Equal(velho, novo) {
			return nil
		}
		if err := os.WriteFile(p+".antes-do-painel-"+time.Now().Format("20060102-150405"), velho, 0o600); err != nil {
			return err
		}
	} else if !os.IsNotExist(err) {
		return err
	}
	if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
		return err
	}
	tmp := p + ".painel-novo"
	if err := os.WriteFile(tmp, novo, 0o600); err != nil {
		return err
	}
	return trocar(tmp, p)
}

func pastaCodex() string {
	if d := os.Getenv("CODEX_HOME"); d != "" {
		return d
	}
	casa, _ := os.UserHomeDir()
	return filepath.Join(casa, ".codex")
}

// pastasClaude lista as pastas claude_<código>, que o Windows grava ora com
// maiúscula, ora com minúscula.
func pastasClaude(raiz string) (r []string) {
	itens, _ := os.ReadDir(raiz)
	for _, i := range itens {
		if strings.HasPrefix(strings.ToLower(i.Name()), "claude_") {
			r = append(r, filepath.Join(raiz, i.Name()))
		}
	}
	return r
}

func configsClaudeDesktop() (r []string) {
	const nome = "claude_desktop_config.json"
	roaming, _ := os.UserConfigDir()
	pastas := []string{filepath.Join(roaming, "Claude")}
	if runtime.GOOS == "windows" {
		local := os.Getenv("LOCALAPPDATA")
		for _, p := range pastasClaude(filepath.Join(local, "Packages")) {
			pastas = append(pastas, filepath.Join(p, "LocalCache", "Roaming", "Claude"))
		}
		pastas = append(pastas, pastasClaude(filepath.Join(local, "Claude-Data"))...)
	}
	for _, p := range pastas {
		if existe(p) {
			r = append(r, filepath.Join(p, nome))
		}
	}
	return r
}

var reTabela = regexp.MustCompile(`(?m)^\s*\[`)

// semTabela tira do TOML a tabela do painel, deixando o resto igual.
func semTabela(toml string) string {
	cab := "[mcp_servers." + nomeMCP + "]"
	i := strings.Index(toml, cab)
	if i < 0 {
		return toml
	}
	resto := toml[i+len(cab):]
	fim := len(resto)
	if m := reTabela.FindStringIndex(resto); m != nil {
		fim = m[0]
	}
	return strings.TrimRight(toml[:i], "\r\n ") + "\n" + strings.TrimLeft(resto[fim:], "\r\n")
}

func semAviso(s string) string {
	i, f := strings.Index(s, inicioAviso), strings.Index(s, fimAviso)
	if i < 0 || f < i {
		return s
	}
	return strings.TrimSpace(strings.TrimRight(s[:i], "\r\n ")+"\n\n"+strings.TrimLeft(s[f+len(fimAviso):], "\r\n ")) + "\n"
}

func mudarAviso(p, aviso string, ligar bool) error {
	d, err := os.ReadFile(p)
	if err != nil && !os.IsNotExist(err) {
		return err
	}
	if !ligar && len(d) == 0 {
		return nil
	}
	s := semAviso(string(d))
	if ligar {
		s = strings.TrimLeft(strings.TrimRight(s, "\r\n ")+"\n\n"+aviso+"\n", "\n")
	}
	return gravarComCopia(p, []byte(s))
}

func mudarJSON(p, exe string, ligar bool) error {
	d, err := os.ReadFile(p)
	if err != nil && !os.IsNotExist(err) {
		return err
	}
	raiz := map[string]json.RawMessage{}
	if t := bytes.TrimSpace(bytes.TrimPrefix(d, []byte("\xef\xbb\xbf"))); len(t) > 0 {
		if err := json.Unmarshal(t, &raiz); err != nil {
			return fmt.Errorf("%s não é um JSON válido; não mexi nele", filepath.Base(p))
		}
	}
	serv := map[string]json.RawMessage{}
	if v, ok := raiz["mcpServers"]; ok {
		if err := json.Unmarshal(v, &serv); err != nil {
			return fmt.Errorf("mcpServers em formato inesperado; não mexi")
		}
	}
	if ligar {
		c, _ := json.Marshal(map[string]any{"command": exe, "args": []string{"mcp", "claude"}})
		if atual, ok := serv[nomeMCP]; ok {
			var x, y bytes.Buffer
			json.Compact(&x, atual)
			json.Compact(&y, c)
			if x.String() == y.String() {
				return nil
			}
		}
		serv[nomeMCP] = c
	} else {
		if _, ok := serv[nomeMCP]; !ok {
			return nil
		}
		delete(serv, nomeMCP)
	}
	raiz["mcpServers"], _ = json.Marshal(serv)
	novo, err := json.MarshalIndent(raiz, "", "  ")
	if err != nil {
		return err
	}
	return gravarComCopia(p, append(novo, '\n'))
}

func (l *Loja) exeDeComando() string {
	if runtime.GOOS == "windows" {
		return filepath.Join(l.raiz, "painel-cli.exe")
	}
	return filepath.Join(l.raiz, "painel-cli")
}

func (l *Loja) conectar(ligar bool) []Ligacao {
	casa, _ := os.UserHomeDir()
	exe := l.exeDeComando()
	aviso := l.aviso()
	erros := map[string]string{}
	anotar := func(nome string, err error) {
		if err != nil {
			erros[nome] = err.Error()
		}
	}

	codex := filepath.Join(pastaCodex(), "config.toml")
	if d, err := os.ReadFile(codex); err == nil || os.IsNotExist(err) && ligar {
		s := semTabela(string(d))
		if ligar {
			s = strings.TrimLeft(strings.TrimRight(s, "\r\n ")+"\n\n[mcp_servers."+nomeMCP+"]\ncommand = '"+exe+"'\nargs = [\"mcp\", \"chatgpt\"]\nstartup_timeout_sec = 30\ntool_timeout_sec = 900\n", "\n")
		}
		anotar("ChatGPT", gravarComCopia(codex, []byte(s)))
		anotar("ChatGPT", mudarAviso(filepath.Join(pastaCodex(), "AGENTS.md"), aviso, ligar))
	} else if !os.IsNotExist(err) {
		anotar("ChatGPT", err)
	}

	if existe(filepath.Join(casa, ".claude.json")) || existe(filepath.Join(casa, ".claude")) {
		anotar("Claude Code", mudarJSON(filepath.Join(casa, ".claude.json"), exe, ligar))
		anotar("Claude Code", mudarAviso(filepath.Join(casa, ".claude", "CLAUDE.md"), aviso, ligar))
	}
	for _, p := range configsClaudeDesktop() {
		anotar("Claude Desktop", mudarJSON(p, exe, ligar))
	}
	r := l.ligacoes()
	for i := range r {
		r[i].Erro = erros[r[i].Nome]
	}
	return r
}

func (l *Loja) ligacoes() []Ligacao {
	casa, _ := os.UserHomeDir()
	tem := func(p, trecho string) bool {
		d, err := os.ReadFile(p)
		return err == nil && strings.Contains(string(d), trecho)
	}
	r := []Ligacao{
		{Nome: "ChatGPT", Existe: existe(pastaCodex()), Ligado: tem(filepath.Join(pastaCodex(), "config.toml"), "[mcp_servers."+nomeMCP+"]")},
		{Nome: "Claude Code", Existe: existe(filepath.Join(casa, ".claude.json")) || existe(filepath.Join(casa, ".claude")), Ligado: tem(filepath.Join(casa, ".claude.json"), `"`+nomeMCP+`"`)},
	}
	// Só conta como ligado se todas as configurações achadas tiverem o painel,
	// porque não dá para saber qual delas o aplicativo lê.
	d := Ligacao{Nome: "Claude Desktop"}
	for _, p := range configsClaudeDesktop() {
		ligado := tem(p, `"`+nomeMCP+`"`)
		d.Ligado = ligado && (d.Ligado || !d.Existe)
		d.Existe = true
	}
	return append(r, d)
}

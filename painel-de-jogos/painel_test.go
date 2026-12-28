package main

import (
	"archive/zip"
	"bytes"
	"encoding/json"
	"image"
	"image/png"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"
)

func lojaDeTeste(t *testing.T) *Loja {
	t.Helper()
	l, err := abrirLoja(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	l.mudar(func(b *Banco) error {
		b.criarJogo("Podium").Apelidos = []string{"Pódio"}
		b.criarJogo("CagePulse MMA").Apelidos = []string{"CagePulse", "Noite de Luta"}
		b.criarJogo("Work Day")
		return nil
	})
	return l
}

func foto(t *testing.T, p string) string {
	t.Helper()
	var b bytes.Buffer
	png.Encode(&b, image.NewRGBA(image.Rect(0, 0, 40, 20)))
	os.MkdirAll(filepath.Dir(p), 0o755)
	if err := os.WriteFile(p, b.Bytes(), 0o644); err != nil {
		t.Fatal(err)
	}
	velho := time.Now().Add(-time.Minute)
	os.Chtimes(p, velho, velho)
	return p
}

func TestVersaoENome(t *testing.T) {
	for s, quer := range map[string]string{"Podium-1.8.1-windows": "1.8.1", "CagePulse 3.92.0: menus": "3.92.0", "4.503 jogadores": "", "sem versão": "", "de 2.5, e fim": "2.5", "Vigiados 0.15": "0.15"} {
		if v := acharVersao(s); v != quer {
			t.Errorf("%q: %q", s, v)
		}
	}
	lojaDeTeste(t).ler(func(b *Banco) {
		for s, quer := range map[string]string{"WorkDay-Windows.zip": "work-day", "Podio-0.3.0": "podium", "CagePulse-4.0.11-teste.apk": "cagepulse-mma", "Episódio 3": "", "Noite de Luta 1.2": "cagepulse-mma"} {
			id := ""
			if j := b.acharJogo(s); j != nil {
				id = j.ID
			}
			if id != quer {
				t.Errorf("%q: %q", s, id)
			}
		}
		v, titulo := b.separarTitulo("Mais Uma Rodada 2.0.82 (c138): APK e instalador novos")
		if v != "2.0.82" || titulo != "APK e instalador novos" {
			t.Error(v, titulo)
		}
	})
}

func TestRegistrarCompletaEComparaSemRepetir(t *testing.T) {
	l := lojaDeTeste(t)
	d := t.TempDir()
	a, b2 := foto(t, filepath.Join(d, "x.png")), foto(t, filepath.Join(d, "y.png"))
	if _, _, err := l.registrar(Pedido{Jogo: "podium", Versao: "1.9.0", Titulo: "Natação", Itens: []string{"um"}, Antes: a, Depois: b2, Fonte: "chatgpt"}); err != nil {
		t.Fatal(err)
	}
	if _, _, err := l.registrar(Pedido{Jogo: "Pódio", Versao: "1.9.0", Titulo: "Natação e remo", Itens: []string{"Um", "dois"}}); err != nil {
		t.Fatal(err)
	}
	if _, _, err := l.registrar(Pedido{Jogo: "Podium", Versao: "2.0.0", Titulo: "x", Midias: []string{"/nao/existe.png"}}); err == nil {
		t.Error("devia recusar arquivo que não existe")
	}
	l.ler(func(b *Banco) {
		if len(b.Entregas) != 1 || len(b.Entregas[0].Itens) != 2 || len(b.Midias) != 2 || len(b.Comparacoes) != 1 {
			t.Errorf("%d entregas, %d mídias, %d comparações", len(b.Entregas), len(b.Midias), len(b.Comparacoes))
		}
	})
	if _, txt, err := l.registrar(Pedido{Jogo: "Jogo Novo", Titulo: "Começo"}); err != nil || !strings.Contains(txt, "jogo novo") {
		t.Error(txt, err)
	}
}

func TestPRCompletaOQueAIARegistrou(t *testing.T) {
	l := lojaDeTeste(t)
	l.registrar(Pedido{Jogo: "Podium", Versao: "1.9.0", Titulo: "Título da IA", Fonte: "claude"})
	agora := time.Now()
	l.mudar(func(b *Banco) error {
		r := &Repo{Nome: "a/b"}
		p := pr{Number: 7, Title: "Podium 1.9.0: outro título", State: "closed", MergedAt: &agora, HTMLURL: "https://github.com/a/b/pull/7", Body: "## O que mudou\n- **Um:** isto\n- dois\n## Verificação\n- não entra"}
		b.receberPR(r, p)
		b.receberPR(r, p)
		if len(b.Entregas) != 1 || b.Entregas[0].Titulo != "Título da IA" || b.Entregas[0].Link == "" || len(b.Entregas[0].Itens) != 2 {
			t.Errorf("%+v", b.Entregas[0])
		}
		b.receberPR(r, pr{Number: 8, Title: "Estrela Nova 0.1.0: primeira versão", State: "open", CreatedAt: agora})
		b.receberPR(r, pr{Number: 9, Title: "Painel de Jogos 1.0.1: ajustes", State: "open", CreatedAt: agora})
		if b.jogo("painel-de-jogos") != nil {
			t.Error("o painel virou jogo")
		}
		if b.jogo("estrela-nova") == nil {
			t.Error("não criou o jogo pelo título")
		}
		return nil
	})
}

func TestPastasEEntrada(t *testing.T) {
	l := lojaDeTeste(t)
	d := t.TempDir()
	velho := time.Now().Add(-time.Minute)
	exe := filepath.Join(d, "Podium-1.9.0-windows", "Podium.exe")
	os.MkdirAll(filepath.Dir(exe), 0o755)
	os.WriteFile(exe, []byte("x"), 0o755)
	os.Chtimes(filepath.Dir(exe), velho, velho)
	os.WriteFile(filepath.Join(d, "Curriculo.zip"), nil, 0o644)
	chaves := filepath.Join(d, "podium-signing.zip")
	os.WriteFile(chaves, nil, 0o644)
	os.Chtimes(chaves, velho, velho)
	z, _ := os.Create(filepath.Join(d, "Podium-1.9.0-Capturas.zip"))
	w := zip.NewWriter(z)
	for _, n := range []string{"a/luta_antes.png", "a/luta_depois.png", "leia.txt"} {
		f, _ := w.Create(n)
		png.Encode(f, image.NewRGBA(image.Rect(0, 0, 4, 4)))
	}
	w.Close()
	z.Close()
	os.Chtimes(z.Name(), velho, velho)
	// Um zip de jogo solto na Entrada não pode ser aberto nem apagado.
	jogoZip := filepath.Join(l.raiz, "Entrada", "Podium", "Podium-1.9.0-windows.zip")
	os.MkdirAll(filepath.Dir(jogoZip), 0o755)
	os.WriteFile(jogoZip, []byte("x"), 0o644)
	os.Chtimes(jogoZip, velho, velho)
	solto := foto(t, filepath.Join(l.raiz, "Entrada", "Ideia Nova", "tela.png"))
	l.mudar(func(b *Banco) error { b.Pastas = []string{d}; return nil })
	p := &Pacotes{}
	for i := 0; i < 2; i++ {
		if err := l.vasculhar(p); err != nil {
			t.Fatal(err)
		}
	}
	if x := p.todos(); len(x) != 1 || !x[0].Jogavel || x[0].exe != exe {
		t.Errorf("%+v", x)
	}
	if !existe(jogoZip) || existe(solto) {
		t.Error("a Entrada apagou o que não devia ou deixou o que já guardou")
	}
	l.ler(func(b *Banco) {
		if len(b.Entregas) != 1 || len(b.Midias) != 3 || len(b.Comparacoes) != 1 || b.jogo("ideia-nova") == nil {
			t.Errorf("%d entregas, %d mídias, %d comparações", len(b.Entregas), len(b.Midias), len(b.Comparacoes))
		}
	})
}

func TestVariosGravandoJuntos(t *testing.T) {
	l := lojaDeTeste(t)
	var w sync.WaitGroup
	for i := 0; i < 12; i++ {
		w.Add(1)
		go func() {
			defer w.Done()
			outra, _ := abrirLoja(l.raiz) // como se fosse outro programa
			if _, _, err := outra.registrar(Pedido{Jogo: "Podium", Titulo: "x"}); err != nil {
				t.Error(err)
			}
		}()
	}
	w.Wait()
	l.ler(func(b *Banco) {
		if len(b.Entregas) != 12 {
			t.Error(len(b.Entregas))
		}
	})
}

func TestMCP(t *testing.T) {
	l := lojaDeTeste(t)
	entrada := `{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}
{"jsonrpc":"2.0","method":"notifications/initialized"}
{"jsonrpc":"2.0","id":2,"method":"tools/list"}
{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"registrar_entrega","arguments":{"jogo":"Podium","versao":"1.9.0","titulo":"Remo"}}}
{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"resumo_jogos"}}
`
	var s bytes.Buffer
	if err := l.mcp(strings.NewReader(entrada), &s, "chatgpt"); err != nil {
		t.Fatal(err)
	}
	linhas := strings.Split(strings.TrimSpace(s.String()), "\n")
	if len(linhas) != 4 || !strings.Contains(linhas[2], "ok podium 1.9.0") || !strings.Contains(linhas[3], "Podium 1.9.0") {
		t.Error(s.String())
	}
	for _, x := range linhas {
		if !json.Valid([]byte(x)) {
			t.Error("inválido", x)
		}
	}
}

func TestConectarPreservaConfiguracoes(t *testing.T) {
	casa := t.TempDir()
	// No Windows as pastas vêm destas variáveis: sem elas o teste mexeria nas
	// configurações de verdade de quem roda.
	for _, v := range []string{"HOME", "USERPROFILE"} {
		t.Setenv(v, casa)
	}
	t.Setenv("APPDATA", filepath.Join(casa, "cfg"))
	t.Setenv("LOCALAPPDATA", filepath.Join(casa, "local"))
	t.Setenv("CODEX_HOME", "")
	t.Setenv("XDG_CONFIG_HOME", filepath.Join(casa, "cfg"))
	os.MkdirAll(filepath.Join(casa, "cfg", "Claude"), 0o755)
	os.MkdirAll(filepath.Join(casa, ".codex"), 0o755)
	toml := "model = \"x\"\n\n[mcp_servers.outro]\ncommand = \"y\"\n\n[features]\na = true\n"
	os.WriteFile(filepath.Join(casa, ".codex", "config.toml"), []byte(toml), 0o600)
	os.WriteFile(filepath.Join(casa, ".codex", "AGENTS.md"), []byte("Minhas regras.\n"), 0o600)
	os.WriteFile(filepath.Join(casa, ".claude.json"), []byte(`{"numero":12345678901234567890,"mcpServers":{"a":{"command":"b"}}}`), 0o600)
	ler := func(p ...string) string {
		d, _ := os.ReadFile(filepath.Join(append([]string{casa}, p...)...))
		return string(d)
	}
	l := lojaDeTeste(t)
	for i := 0; i < 2; i++ {
		for _, x := range l.conectar(true) {
			if !x.Ligado || x.Erro != "" {
				t.Errorf("%+v", x)
			}
		}
	}
	if s := ler(".codex", "config.toml"); strings.Count(s, "[mcp_servers.painel-jogos]") != 1 || !strings.HasPrefix(s, strings.TrimSpace(toml)) {
		t.Error(s)
	}
	if s := ler(".claude.json"); !strings.Contains(s, "12345678901234567890") || !strings.Contains(s, `"a"`) {
		t.Error(s)
	}
	if s := ler(".codex", "AGENTS.md"); strings.Count(s, inicioAviso) != 1 || !strings.HasPrefix(s, "Minhas regras.") {
		t.Error(s)
	}
	l.conectar(false)
	if s := ler(".codex", "config.toml"); strings.TrimSpace(s) != strings.TrimSpace(toml) {
		t.Errorf("%q", s)
	}
	if s := ler(".codex", "AGENTS.md"); s != "Minhas regras.\n" {
		t.Errorf("%q", s)
	}
}

func TestServidorRecusaOutrosSites(t *testing.T) {
	s := &Servidor{l: lojaDeTeste(t), p: &Pacotes{}, porta: porta, sair: make(chan struct{})}
	h := s.rotas()
	pedir := func(metodo, host, origem, marca string) int {
		r := httptest.NewRequest(metodo, "/api/estado", strings.NewReader("{}"))
		if metodo == "POST" {
			r = httptest.NewRequest(metodo, "/api/abrir", strings.NewReader(`{"id":"x"}`))
		}
		r.Host = host
		r.Header.Set("Origin", origem)
		r.Header.Set("X-Painel", marca)
		w := httptest.NewRecorder()
		h.ServeHTTP(w, r)
		return w.Code
	}
	bom := "127.0.0.1:47821"
	if c := pedir("GET", bom, "", ""); c != http.StatusOK {
		t.Error(c)
	}
	if c := pedir("GET", "site.com", "", ""); c != 403 {
		t.Error(c)
	}
	if c := pedir("POST", bom, "https://site.com", "1"); c != 403 {
		t.Error(c)
	}
	if c := pedir("POST", bom, "http://"+bom, ""); c != 403 {
		t.Error(c)
	}
	if c := pedir("POST", bom, "http://"+bom, "1"); c != 400 {
		t.Error(c) // aceito, mas a versão "x" não existe
	}
}

func TestCentralPartaDaVersaoMaisNova(t *testing.T) {
	l := lojaDeTeste(t)
	d := t.TempDir()
	rodar := func(pasta string, a ...string) string {
		s, err := git(time.Minute, pasta, append([]string{"-c", "user.name=t", "-c", "user.email=t@t"}, a...)...)
		if err != nil {
			t.Fatal(a, err, s)
		}
		return s
	}
	origem, central := filepath.Join(d, "origem"), filepath.Join(d, "central")
	os.MkdirAll(filepath.Join(origem, "podium"), 0o755)
	os.WriteFile(filepath.Join(origem, "podium", "v.txt"), []byte("1"), 0o644)
	rodar(origem, "init", "-q", "-b", "main")
	rodar(origem, "add", ".")
	rodar(origem, "commit", "-qm", "um")
	rodar(origem, "checkout", "-qb", "codex/novo")
	os.WriteFile(filepath.Join(origem, "podium", "v.txt"), []byte("2"), 0o644)
	rodar(origem, "commit", "-qam", "dois")
	rodar(origem, "checkout", "-q", "main")
	repo := filepath.Join(central, "repos", "b")
	os.MkdirAll(filepath.Join(central, "trabalho"), 0o755)
	rodar(d, "clone", "-q", origem, repo)
	l.mudar(func(b *Banco) error {
		b.Central, b.Repos = central, []*Repo{{Nome: "a/b"}}
		j := b.jogo("podium")
		j.Repo, j.Sub = "a/b", "podium"
		b.Entregas = append(b.Entregas,
			&Entrega{ID: "1", Jogo: j.ID, PR: "a/b#1", Versao: "1.0", Status: "entregue", Data: time.Now()},
			&Entrega{ID: "2", Jogo: j.ID, PR: "a/b#2", Versao: "1.1", Status: "andamento", Ramo: "codex/novo", Data: time.Now()},
			&Entrega{ID: "3", Jogo: j.ID, PR: "a/b#3", Versao: "2.0", Status: "andamento", Ramo: "x", Rascunho: true, Data: time.Now()})
		return nil
	})
	abrir := func() string {
		s, err := l.prepararTrabalho("Podium", "Física da bola", "chatgpt")
		if err != nil {
			t.Fatal(err)
		}
		_, p, _ := strings.Cut(s, "pasta: ")
		p, _, _ = strings.Cut(p, "\n")
		if !strings.Contains(s, "PR #2") || !strings.Contains(s, "#3 x") || !strings.Contains(s, "codex/podium-fisica-da-bola-") {
			t.Error(s)
		}
		return p
	}
	a, b := abrir(), abrir()
	// O que uma IA deixou sem enviar aparece para a outra.
	os.WriteFile(filepath.Join(a, "nota.txt"), nil, 0o644)
	s, _ := l.prepararTrabalho("Podium", "outra", "claude")
	if _, r, ok := strings.Cut(s, "não enviado"); !ok || !strings.Contains(r, "codex/podium-") || strings.Count(r, "\n- ") != 1 || !strings.Contains(s, "(Codex) [em andamento]") {
		t.Error(s)
	}
	if v, _ := os.ReadFile(filepath.Join(a, "v.txt")); a == b || string(v) != "2" {
		t.Errorf("%s %s %q", a, b, v)
	}
	// A cópia de consulta avança com o GitHub, mas não quando alguém mexeu nela.
	consulta := filepath.Join(repo, "podium", "v.txt")
	os.WriteFile(filepath.Join(origem, "podium", "v.txt"), []byte("3"), 0o644)
	rodar(origem, "commit", "-qam", "três")
	if err := l.atualizarCentral(false, func(string) {}); err != nil {
		t.Fatal(err)
	}
	if v, _ := os.ReadFile(consulta); string(v) != "3" {
		t.Errorf("%q", v)
	}
	os.WriteFile(consulta, []byte("meu"), 0o644)
	os.WriteFile(filepath.Join(origem, "podium", "v.txt"), []byte("4"), 0o644)
	rodar(origem, "commit", "-qam", "quatro")
	l.atualizarCentral(false, func(string) {})
	if v, _ := os.ReadFile(consulta); string(v) != "meu" {
		t.Errorf("perdeu trabalho: %q", v)
	}
}

func TestProjetoLocalViraEntregaENaoGanhaCopia(t *testing.T) {
	l := lojaDeTeste(t)
	d := t.TempDir()
	for _, a := range [][]string{{"init", "-q"}, {"commit", "-q", "--allow-empty", "-m", "chuva nova"}, {"commit", "-q", "--allow-empty", "-m", "poças"}} {
		if s, err := git(time.Minute, d, append([]string{"-c", "user.name=t", "-c", "user.email=t@t"}, a...)...); err != nil {
			t.Fatal(s, err)
		}
	}
	os.WriteFile(filepath.Join(d, "novo.txt"), nil, 0o644)
	site := t.TempDir()
	os.WriteFile(filepath.Join(site, "Work Day-10.95.0.zip"), nil, 0o644)
	os.WriteFile(filepath.Join(site, "outro-99.1.0.zip"), nil, 0o644)
	l.mudar(func(b *Banco) error { b.jogo("podium").Local, b.jogo("work-day").Local = d, site; return nil })
	for i := 0; i < 2; i++ {
		if err := l.vasculhar(&Pacotes{}); err != nil {
			t.Fatal(err)
		}
	}
	l.ler(func(b *Banco) {
		if len(b.Entregas) != 2 || b.versaoAtual("work-day") != "10.95.0" {
			t.Errorf("%d entregas, versão %q", len(b.Entregas), b.versaoAtual("work-day"))
		}
	})
	s, err := l.prepararTrabalho("Podium", "x", "claude")
	if err != nil || !strings.Contains(s, "pasta: "+d) || !strings.Contains(s, "sem commit") {
		t.Error(s, err)
	}
}

func TestPastasClaudeComQualquerCaixa(t *testing.T) {
	d := t.TempDir()
	for _, n := range []string{"claude_abc", "Claude_def", "outro"} {
		os.Mkdir(filepath.Join(d, n), 0o755)
	}
	if r := pastasClaude(d); len(r) != 2 {
		t.Error(r)
	}
}

func TestLinhaPrincipalPrefereMainAdiantada(t *testing.T) {
	d := t.TempDir()
	origem, copia := filepath.Join(d, "o"), filepath.Join(d, "c")
	os.Mkdir(origem, 0o755)
	rodar := func(p string, a ...string) string {
		s, err := git(time.Minute, p, append([]string{"-c", "user.name=t", "-c", "user.email=t@t"}, a...)...)
		if err != nil {
			t.Fatal(a, s, err)
		}
		return s
	}
	rodar(origem, "init", "-q", "-b", "base-1.0")
	rodar(origem, "commit", "-q", "--allow-empty", "-m", "um")
	rodar(origem, "checkout", "-qb", "main")
	rodar(origem, "commit", "-q", "--allow-empty", "-m", "dois")
	rodar(origem, "commit", "-q", "--allow-empty", "-m", "três")
	rodar(origem, "checkout", "-q", "base-1.0")
	rodar(origem, "commit", "-q", "--allow-empty", "-m", "só na base")
	rodar(d, "clone", "-q", origem, copia)
	if err := avancar(copia); err != nil {
		t.Fatal(err)
	}
	if r, s := rodar(copia, "branch", "--show-current"), rodar(copia, "log", "-1", "--format=%s"); r != "main" || s != "três" {
		t.Error(r, s)
	}
}

func TestTrocarProgramaComVelhoPreso(t *testing.T) {
	d := t.TempDir()
	novo, alvo := filepath.Join(d, "novo"), filepath.Join(d, "p.exe")
	os.WriteFile(novo, []byte("2"), 0o644)
	os.WriteFile(alvo, []byte("1"), 0o644)
	// Uma pasta com conteúdo faz o papel do programa velho que não dá para apagar.
	os.MkdirAll(filepath.Join(alvo+".antigo", "x"), 0o755)
	if err := trocarPrograma(novo, alvo); err != nil {
		t.Fatal(err)
	}
	if v, _ := os.ReadFile(alvo); string(v) != "2" {
		t.Errorf("%q", v)
	}
}

func TestPainelAntigoNaoApagaEnderecos(t *testing.T) {
	l := lojaDeTeste(t)
	d := t.TempDir()
	l.mudar(func(b *Banco) error {
		b.Central = d
		b.jogo("podium").Repo = "a/b"
		b.jogo("podium").ligarPasta(d)
		return nil
	})
	// O painel antigo regrava o arquivo sem os campos que não conhece.
	os.WriteFile(l.arquivo(), []byte(`{"jogos":[{"id":"podium","nome":"Podium","cor":"#000000"}]}`), 0o644)
	n, _ := abrirLoja(l.raiz)
	n.mudar(func(b *Banco) error { b.jogo("podium").Desc = "x"; return nil })
	d2, _ := os.ReadFile(l.arquivo())
	if s := string(d2); !strings.Contains(s, `"a/b"`) || !strings.Contains(s, "copias") || !strings.Contains(s, "central") {
		t.Error(s)
	}
	// Apagar de propósito continua valendo.
	n.mudar(func(b *Banco) error { b.jogo("podium").Repo = ""; return nil })
	l.ler(func(b *Banco) {
		if b.jogo("podium").Repo != "" {
			t.Error("voltou sozinho")
		}
	})
}

func TestEntregaLigaPasta(t *testing.T) {
	l := lojaDeTeste(t)
	d := t.TempDir()
	for i, nome := range []string{"Podium", "Podium", "Jogo Futuro"} {
		if i == 1 {
			l.mudar(func(b *Banco) error { b.jogo("podium").Repo = "a/b"; b.jogo("podium").Local = ""; return nil })
		}
		_, s, err := l.registrar(Pedido{Jogo: nome, Versao: "27/12 21h46 · T1", Titulo: "x", Pasta: d})
		if err != nil || !strings.Contains(s, "versão ignorada") {
			t.Fatal(s, err)
		}
	}
	l.ler(func(b *Banco) {
		p, f := b.jogo("podium"), b.jogo("jogo-futuro")
		if len(p.Copias) != 1 || p.Local != "" || f.Local != d || f.Copias != nil {
			t.Errorf("%+v %+v", p, f)
		}
	})
	if s := textoCopias([]string{d}); !strings.Contains(s, "sem histórico") {
		t.Error(s)
	}
}

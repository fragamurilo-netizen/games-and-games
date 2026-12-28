package main

import (
	"compress/gzip"
	"embed"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"io/fs"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"sync/atomic"
	"time"
)

//go:embed web
var web embed.FS

type Servidor struct {
	l      *Loja
	p      *Pacotes
	porta  int
	telas  atomic.Int32
	ultima atomic.Int64 // quando a última tela fechou
	rodada atomic.Int64 // muda quando a lista de pacotes é refeita
	lendo  atomic.Bool
	copias atomic.Value // map[string]string: pasta e situação dela
	sair   chan struct{}
}

func responder(w http.ResponseWriter, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	json.NewEncoder(w).Encode(v)
}

func falhar(w http.ResponseWriter, err error) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(400)
	json.NewEncoder(w).Encode(map[string]string{"erro": err.Error()})
}

// protegido só aceita a própria tela: nenhum site aberto no navegador consegue
// ler os dados nem mandar abrir programas.
func (s *Servidor) protegido(h http.Handler) http.Handler {
	hosts := map[string]bool{fmt.Sprintf("127.0.0.1:%d", s.porta): true, fmt.Sprintf("localhost:%d", s.porta): true}
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if !hosts[r.Host] {
			http.Error(w, "endereço não aceito", 403)
			return
		}
		if o := r.Header.Get("Origin"); o != "" && !hosts[strings.TrimPrefix(o, "http://")] {
			http.Error(w, "origem não aceita", 403)
			return
		}
		if r.Method != "GET" && r.Method != "HEAD" && r.Header.Get("X-Painel") != "1" {
			http.Error(w, "pedido não aceito", 403)
			return
		}
		w.Header().Set("X-Content-Type-Options", "nosniff")
		w.Header().Set("X-Frame-Options", "DENY")
		w.Header().Set("Content-Security-Policy", "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' blob: data:; media-src 'self' blob:; frame-ancestors 'none'")
		h.ServeHTTP(w, r)
	})
}

func (s *Servidor) rotas() http.Handler {
	m := http.NewServeMux()
	sub, _ := fs.Sub(web, "web")
	arquivos := http.FileServer(http.FS(sub))
	m.HandleFunc("GET /", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-cache")
		arquivos.ServeHTTP(w, r)
	})
	m.HandleFunc("GET /api/oi", func(w http.ResponseWriter, r *http.Request) {
		responder(w, map[string]any{"painel": versaoPainel, "raiz": s.l.raiz})
	})
	m.HandleFunc("GET /api/estado", s.estado)
	m.HandleFunc("GET /api/eventos", s.eventos)
	m.HandleFunc("GET /midia/{id}", s.arquivo)
	m.HandleFunc("GET /mini/{id}", s.mini)
	m.HandleFunc("POST /api/enviar", s.enviar)

	acao := func(nome string, f func(corpo []byte) (any, error)) {
		m.HandleFunc("POST /api/"+nome, func(w http.ResponseWriter, r *http.Request) {
			corpo, err := io.ReadAll(io.LimitReader(r.Body, 4<<20))
			if err != nil {
				falhar(w, err)
				return
			}
			v, err := f(corpo)
			if err != nil {
				falhar(w, err)
				return
			}
			if v == nil {
				v = map[string]bool{"ok": true}
			}
			responder(w, v)
		})
	}
	acao("registrar", s.registrarNaTela)
	acao("entrega", s.editarEntrega)
	acao("jogo", s.editarJogo)
	acao("juntar", s.juntar)
	acao("midia", s.editarMidia)
	acao("comparar", s.comparar)
	acao("apagar", s.apagar)
	acao("ajustes", s.ajustes)
	acao("abrir", s.abrir)
	acao("sincronizar", func([]byte) (any, error) {
		go s.atualizar()
		return nil, nil
	})
	acao("conectar", func(c []byte) (any, error) {
		var p struct {
			Ligar bool `json:"ligar"`
		}
		if err := json.Unmarshal(c, &p); err != nil {
			return nil, err
		}
		return s.l.conectar(p.Ligar), nil
	})
	acao("sair", func([]byte) (any, error) {
		time.AfterFunc(200*time.Millisecond, func() { close(s.sair) })
		return nil, nil
	})
	return s.protegido(m)
}

func (s *Servidor) marca() string {
	return fmt.Sprintf("%s-%d-%t", s.l.carimbo(), s.rodada.Load(), s.lendo.Load())
}

func (s *Servidor) estado(w http.ResponseWriter, r *http.Request) {
	etag := `"` + s.marca() + `"`
	w.Header().Set("ETag", etag)
	w.Header().Set("Cache-Control", "no-cache")
	if r.Header.Get("If-None-Match") == etag {
		w.WriteHeader(304)
		return
	}
	var corpo []byte
	err := s.l.ler(func(b *Banco) {
		corpo, _ = json.Marshal(map[string]any{"jogos": b.Jogos, "entregas": b.Entregas, "midias": b.Midias, "comparacoes": b.Comparacoes,
			"repos": b.Repos, "pastas": b.Pastas, "central": b.Central, "pacotes": s.p.todos(), "lendo": s.lendo.Load(), "copias": s.copias.Load(), "versao": versaoPainel, "raiz": s.l.raiz, "ligacoes": s.l.ligacoes()})
	})
	if err != nil {
		falhar(w, err)
		return
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	if strings.Contains(r.Header.Get("Accept-Encoding"), "gzip") {
		w.Header().Set("Content-Encoding", "gzip")
		g, _ := gzip.NewWriterLevel(w, gzip.BestSpeed)
		g.Write(corpo)
		g.Close()
		return
	}
	w.Write(corpo)
}

// eventos avisa a tela quando algo muda, inclusive o que uma IA gravou por fora.
func (s *Servidor) eventos(w http.ResponseWriter, r *http.Request) {
	f, ok := w.(http.Flusher)
	if !ok {
		http.Error(w, "sem suporte", 500)
		return
	}
	s.telas.Add(1)
	defer func() {
		s.telas.Add(-1)
		s.ultima.Store(time.Now().UnixNano())
	}()
	w.Header().Set("Content-Type", "text/event-stream")
	w.Header().Set("Cache-Control", "no-cache")
	velha := ""
	t := time.NewTicker(700 * time.Millisecond)
	defer t.Stop()
	for n := 0; ; n++ {
		if nova := s.marca(); nova != velha {
			velha = nova
			fmt.Fprint(w, "data: mudou\n\n")
			f.Flush()
		} else if n%30 == 29 {
			fmt.Fprint(w, ": vivo\n\n")
			f.Flush()
		}
		select {
		case <-r.Context().Done():
			return
		case <-s.sair:
			return
		case <-t.C:
		}
	}
}

func (s *Servidor) ficha(id string) (Midia, bool) {
	var m Midia
	achou := false
	s.l.ler(func(b *Banco) {
		if x := b.midia(id); x != nil {
			m, achou = *x, true
		}
	})
	return m, achou
}

func (s *Servidor) arquivo(w http.ResponseWriter, r *http.Request) {
	m, ok := s.ficha(r.PathValue("id"))
	if !ok || !filepath.IsLocal(filepath.FromSlash(m.Arquivo)) {
		http.NotFound(w, r)
		return
	}
	w.Header().Set("Cache-Control", "private, max-age=31536000, immutable")
	http.ServeFile(w, r, filepath.Join(s.l.raiz, filepath.FromSlash(m.Arquivo)))
}

func (s *Servidor) mini(w http.ResponseWriter, r *http.Request) {
	m, ok := s.ficha(r.PathValue("id"))
	if !ok || m.Tipo != "imagem" {
		http.NotFound(w, r)
		return
	}
	p, err := s.l.miniatura(m)
	if err != nil {
		s.arquivo(w, r) // formato que não dá para reduzir: vai o original
		return
	}
	w.Header().Set("Cache-Control", "private, max-age=31536000, immutable")
	http.ServeFile(w, r, p)
}

// enviar recebe arquivos arrastados para a tela.
func (s *Servidor) enviar(w http.ResponseWriter, r *http.Request) {
	leitor, err := r.MultipartReader()
	if err != nil {
		falhar(w, err)
		return
	}
	jogo, entrega := r.URL.Query().Get("jogo"), r.URL.Query().Get("entrega")
	ok := false
	s.l.ler(func(b *Banco) {
		if e := b.entrega(entrega); e != nil {
			jogo = e.Jogo
		} else {
			entrega = ""
		}
		ok = b.jogo(jogo) != nil
	})
	if !ok {
		falhar(w, errors.New("escolha o jogo antes de enviar"))
		return
	}
	var lote []*Midia
	desfazer := func(err error) {
		for _, m := range lote {
			s.l.apagarArquivos(*m)
		}
		falhar(w, err)
	}
	for {
		parte, err := leitor.NextPart()
		if err == io.EOF {
			break
		}
		if err != nil {
			desfazer(err)
			return
		}
		if parte.FileName() == "" {
			continue
		}
		m, err := s.l.guardar(jogo, parte.FileName(), parte, time.Now())
		if err != nil {
			desfazer(err)
			return
		}
		m.Entrega = entrega
		lote = append(lote, m)
	}
	pares := 0
	if err := s.l.mudar(func(b *Banco) error {
		b.Midias = append(b.Midias, lote...)
		pares = parear(b, lote)
		return nil
	}); err != nil {
		desfazer(err)
		return
	}
	responder(w, map[string]any{"midias": lote, "pares": pares})
}

func (s *Servidor) registrarNaTela(c []byte) (any, error) {
	var p Pedido
	if err := json.Unmarshal(c, &p); err != nil {
		return nil, err
	}
	p.Midias, p.Antes, p.Depois, p.Fonte = nil, "", "", "app"
	id, texto, err := s.l.registrar(p)
	if err != nil {
		return nil, err
	}
	return map[string]string{"id": id, "texto": texto}, nil
}

func (s *Servidor) editarEntrega(c []byte) (any, error) {
	var p struct {
		ID, Jogo, Versao, Titulo, Status, Data string
		Itens                                  []string
	}
	if err := json.Unmarshal(c, &p); err != nil {
		return nil, err
	}
	return nil, s.l.mudar(func(b *Banco) error {
		e := b.entrega(p.ID)
		if e == nil || b.jogo(p.Jogo) == nil {
			return errors.New("entrega ou jogo não encontrado")
		}
		if strings.TrimSpace(p.Titulo) == "" {
			return errors.New("escreva um título")
		}
		if p.Data != "" {
			d, err := lerData(p.Data)
			if err != nil {
				return err
			}
			e.Data = d
		}
		if e.Jogo != p.Jogo {
			for _, m := range b.Midias {
				if m.Entrega == e.ID {
					m.Jogo = p.Jogo
				}
			}
		}
		e.Jogo, e.Versao, e.Titulo, e.Itens, e.Editada = p.Jogo, strings.TrimSpace(p.Versao), strings.TrimSpace(p.Titulo), limparItens(p.Itens), true
		if p.Status == "entregue" || p.Status == "andamento" {
			e.Status = p.Status
		}
		return nil
	})
}

var reCor = regexp.MustCompile(`^#[0-9a-fA-F]{6}$`)

func (s *Servidor) editarJogo(c []byte) (any, error) {
	var p Jogo
	if err := json.Unmarshal(c, &p); err != nil {
		return nil, err
	}
	if p.Nome = strings.TrimSpace(p.Nome); p.Nome == "" {
		return nil, errors.New("escreva o nome do jogo")
	}
	id := p.ID
	err := s.l.mudar(func(b *Banco) error {
		if x := b.jogoExato(p.Nome); x != nil && x.ID != p.ID {
			return fmt.Errorf("já existe um jogo com o nome ou apelido %q", p.Nome)
		}
		j := b.jogo(p.ID)
		if p.ID == "" {
			j = b.criarJogo(p.Nome)
			id = j.ID
		}
		if j == nil {
			return errors.New("jogo não encontrado")
		}
		j.Nome, j.Desc, j.Arquivado, j.Apelidos = p.Nome, strings.TrimSpace(p.Desc), p.Arquivado, limparItens(p.Apelidos)
		if l := strings.TrimSpace(p.Local); l != "" && l != j.Local && !existe(l) {
			return fmt.Errorf("pasta não encontrada: %s", l)
		}
		j.Local, j.Repo, j.Sub = strings.TrimSpace(p.Local), strings.Trim(strings.TrimPrefix(strings.TrimSpace(p.Repo), "https://github.com/"), "/"), strings.TrimSpace(p.Sub)
		novas := limparItens(p.Copias)
		for _, c := range novas {
			if !existe(c) && !slices.Contains(j.Copias, c) {
				return fmt.Errorf("pasta não encontrada: %s", c)
			}
		}
		j.Copias = nil
		for _, c := range novas {
			j.ligarPasta(c)
		}
		if j.Repo != "" && !reRepo.MatchString(j.Repo) {
			return errors.New("o repositório deve ser dono/nome")
		}
		if reCor.MatchString(p.Cor) {
			j.Cor = strings.ToLower(p.Cor)
		}
		if p.Capa == "" || b.midia(p.Capa) != nil {
			j.Capa = p.Capa
		}
		return nil
	})
	return map[string]string{"id": id}, err
}

// juntar passa tudo de um jogo para outro e guarda o nome antigo como apelido.
func (s *Servidor) juntar(c []byte) (any, error) {
	var p struct{ De, Para string }
	if err := json.Unmarshal(c, &p); err != nil {
		return nil, err
	}
	return nil, s.l.mudar(func(b *Banco) error {
		de, para := b.jogo(p.De), b.jogo(p.Para)
		if de == nil || para == nil || de == para {
			return errors.New("escolha dois jogos diferentes")
		}
		for _, e := range b.Entregas {
			if e.Jogo == de.ID {
				e.Jogo = para.ID
			}
		}
		for _, m := range b.Midias {
			if m.Jogo == de.ID {
				m.Jogo = para.ID
			}
		}
		for _, x := range b.Comparacoes {
			if x.Jogo == de.ID {
				x.Jogo = para.ID
			}
		}
		for _, r := range b.Repos {
			if r.JogoPadrao == de.ID {
				r.JogoPadrao = para.ID
			}
		}
		para.Apelidos = append(append(para.Apelidos, de.Nome), de.Apelidos...)
		if para.Repo == "" && para.Local == "" {
			para.Repo, para.Sub, para.Local = de.Repo, de.Sub, de.Local
		} else if de.Local != "" {
			para.ligarPasta(de.Local)
		}
		for _, c := range de.Copias {
			para.ligarPasta(c)
		}
		if para.Capa == "" {
			para.Capa = de.Capa
		}
		b.Jogos = tirar(b.Jogos, func(j *Jogo) bool { return j == de })
		return nil
	})
}

func tirar[T any](l []T, fora func(T) bool) []T {
	r := l[:0]
	for _, x := range l {
		if !fora(x) {
			r = append(r, x)
		}
	}
	return r
}

func (s *Servidor) editarMidia(c []byte) (any, error) {
	var p struct{ ID, Titulo string }
	if err := json.Unmarshal(c, &p); err != nil {
		return nil, err
	}
	return nil, s.l.mudar(func(b *Banco) error {
		m := b.midia(p.ID)
		if m == nil || strings.TrimSpace(p.Titulo) == "" {
			return errors.New("escreva um título")
		}
		m.Titulo = strings.TrimSpace(p.Titulo)
		return nil
	})
}

func (s *Servidor) comparar(c []byte) (any, error) {
	var p struct{ Antes, Depois, Titulo string }
	if err := json.Unmarshal(c, &p); err != nil {
		return nil, err
	}
	id := ""
	err := s.l.mudar(func(b *Banco) error {
		a, d := b.midia(p.Antes), b.midia(p.Depois)
		if a == nil || d == nil || a == d {
			return errors.New("escolha duas imagens ou dois vídeos")
		}
		if a.Tipo != d.Tipo {
			return errors.New("compare imagem com imagem ou vídeo com vídeo")
		}
		t := strings.TrimSpace(p.Titulo)
		if t == "" {
			t = d.Titulo
		}
		x := b.comparar(a, d, t)
		x.Data = time.Now()
		id = x.ID
		return nil
	})
	return map[string]string{"id": id}, err
}

func (s *Servidor) apagar(c []byte) (any, error) {
	var p struct{ Tipo, ID string }
	if err := json.Unmarshal(c, &p); err != nil {
		return nil, err
	}
	var fora []Midia
	err := s.l.mudar(func(b *Banco) error {
		switch p.Tipo {
		case "entrega":
			e := b.entrega(p.ID)
			if e == nil {
				return errors.New("entrega não encontrada")
			}
			// Fica marcada, e não some do arquivo, para o GitHub e a pasta não trazerem de volta.
			e.Oculta, e.Editada = true, true
		case "comparacao":
			b.Comparacoes = tirar(b.Comparacoes, func(x *Comparacao) bool { return x.ID == p.ID })
		case "midia":
			m := b.midia(p.ID)
			if m == nil {
				return errors.New("arquivo não encontrado")
			}
			fora = append(fora, *m)
			b.Midias = tirar(b.Midias, func(x *Midia) bool { return x == m })
			b.Comparacoes = tirar(b.Comparacoes, func(x *Comparacao) bool { return x.Antes == p.ID || x.Depois == p.ID })
			for _, j := range b.Jogos {
				if j.Capa == p.ID {
					j.Capa = ""
				}
			}
		case "jogo":
			j := b.jogo(p.ID)
			if j == nil {
				return errors.New("jogo não encontrado")
			}
			for _, e := range b.Entregas {
				if e.Jogo == p.ID && !e.Oculta {
					return errors.New("este jogo tem entregas; arquive ou junte com outro jogo")
				}
			}
			for _, m := range b.Midias {
				if m.Jogo == p.ID {
					return errors.New("este jogo tem imagens; arquive ou junte com outro jogo")
				}
			}
			b.Jogos = tirar(b.Jogos, func(x *Jogo) bool { return x == j })
		default:
			return errors.New("não sei apagar isso")
		}
		return nil
	})
	if err == nil {
		for _, m := range fora {
			s.l.apagarArquivos(m)
		}
	}
	return nil, err
}

var reRepo = regexp.MustCompile(`^[\w.-]+/[\w.-]+$`)

func (s *Servidor) ajustes(c []byte) (any, error) {
	var p struct {
		Pastas []string `json:"pastas"`
		Repos  []Repo   `json:"repos"`
	}
	if err := json.Unmarshal(c, &p); err != nil {
		return nil, err
	}
	err := s.l.mudar(func(b *Banco) error {
		var pastas []string
		for _, x := range limparItens(p.Pastas) {
			if st, err := os.Stat(x); err != nil || !st.IsDir() {
				return fmt.Errorf("pasta não encontrada: %s", x)
			}
			pastas = append(pastas, x)
		}
		var repos []*Repo
		for _, r := range p.Repos {
			nome := strings.Trim(strings.TrimPrefix(strings.TrimSpace(r.Nome), "https://github.com/"), "/")
			if nome == "" {
				continue
			}
			if !reRepo.MatchString(nome) {
				return fmt.Errorf("repositório %q deve ser dono/nome", r.Nome)
			}
			novo := &Repo{Nome: nome}
			for _, v := range b.Repos {
				if v.Nome == nome {
					novo = v
				}
			}
			novo.JogoPadrao = r.JogoPadrao
			repos = append(repos, novo)
		}
		b.Pastas, b.Repos = pastas, repos
		return nil
	})
	if err == nil {
		go s.atualizar()
	}
	return nil, err
}

func (s *Servidor) abrir(c []byte) (any, error) {
	var p struct{ ID, Modo, Pasta string }
	if err := json.Unmarshal(c, &p); err != nil {
		return nil, err
	}
	if p.Modo == "entrada" {
		return nil, abrirPasta(filepath.Join(s.l.raiz, "Entrada"))
	}
	if p.Modo == "copia" {
		ok := false
		s.l.ler(func(b *Banco) {
			if j := b.jogo(p.ID); j != nil {
				ok = slices.Contains(j.Copias, p.Pasta)
			}
		})
		if !ok || !existe(p.Pasta) {
			return nil, errors.New("pasta não encontrada")
		}
		return nil, abrirPasta(p.Pasta)
	}
	if p.Modo == "codigo" {
		dir := ""
		s.l.ler(func(b *Banco) {
			dir = b.Central
			if j := b.jogo(p.ID); j != nil && j.Local != "" {
				dir = j.Local
			} else if j != nil && dir != "" {
				if x := b.base(j); x.Repo != "" {
					dir = filepath.Join(dir, "repos", nomeRepo(x.Repo), filepath.FromSlash(x.Sub))
				}
			}
		})
		for dir != "" && !existe(dir) && filepath.Dir(dir) != dir {
			dir = filepath.Dir(dir) // a pasta pode existir só no PR aberto
		}
		if dir == "" {
			return nil, errors.New("a central ainda não foi criada")
		}
		return nil, abrirPasta(dir)
	}
	x, ok := s.p.achar(p.ID)
	if !ok || !existe(x.caminho) {
		return nil, errors.New("essa versão não está mais na pasta")
	}
	if p.Modo == "jogar" {
		if x.exe == "" {
			return nil, errors.New("essa versão não abre direto; extraia ou instale antes")
		}
		return nil, iniciarJogo(x.exe)
	}
	return nil, abrirPasta(x.caminho)
}

func (s *Servidor) atualizar() {
	if !s.lendo.CompareAndSwap(false, true) {
		return
	}
	defer func() {
		s.lendo.Store(false)
		s.rodada.Add(1)
	}()
	if err := s.l.vasculhar(s.p); err != nil {
		fmt.Fprintln(os.Stderr, "pastas:", err)
	}
	s.rodada.Add(1)
	var pastas []string
	s.l.ler(func(b *Banco) {
		for _, j := range b.Jogos {
			if !j.Arquivado {
				pastas = append(pastas, j.Copias...)
			}
		}
	})
	s.copias.Store(situacoes(pastas))
	s.rodada.Add(1)
	s.l.sincronizar()
	if err := s.l.atualizarCentral(false, func(string) {}); err != nil {
		fmt.Fprintln(os.Stderr, "central:", err)
	}
}

func servir(l *Loja, porta int, ficar bool) error {
	esc, err := net.Listen("tcp", fmt.Sprintf("127.0.0.1:%d", porta))
	if err != nil {
		return err
	}
	s := &Servidor{l: l, p: &Pacotes{}, porta: porta, sair: make(chan struct{})}
	s.ultima.Store(time.Now().UnixNano())
	h := &http.Server{Handler: s.rotas(), ReadHeaderTimeout: 10 * time.Second}
	go func() {
		s.atualizar()
		pastas, rede, vida := time.NewTicker(25*time.Second), time.NewTicker(10*time.Minute), time.NewTicker(10*time.Second)
		for {
			select {
			case <-pastas.C:
				if s.telas.Load() > 0 && !s.lendo.Load() {
					antes := fmt.Sprint(s.p.todos())
					l.vasculhar(s.p)
					if fmt.Sprint(s.p.todos()) != antes {
						s.rodada.Add(1)
					}
				}
			case <-rede.C:
				if s.telas.Load() > 0 {
					s.atualizar()
				}
			case <-vida.C:
				// Sem nenhuma tela aberta há dois minutos, o programa fecha sozinho.
				if !ficar && s.telas.Load() == 0 && time.Since(time.Unix(0, s.ultima.Load())) > 2*time.Minute {
					h.Close()
					return
				}
			case <-s.sair:
				h.Close()
				return
			}
		}
	}()
	if err := h.Serve(esc); !errors.Is(err, http.ErrServerClosed) {
		return err
	}
	return nil
}

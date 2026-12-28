package main

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"path"
	"regexp"
	"strings"
	"sync"
	"time"
)

// O GitHub é lido direto pela API, sem IA: cada PR vira uma entrega.

type pr struct {
	Number    int        `json:"number"`
	Title     string     `json:"title"`
	Body      string     `json:"body"`
	State     string     `json:"state"`
	HTMLURL   string     `json:"html_url"`
	CreatedAt time.Time  `json:"created_at"`
	UpdatedAt time.Time  `json:"updated_at"`
	MergedAt  *time.Time `json:"merged_at"`
	Draft     bool       `json:"draft"`
	Head      struct {
		Ref string `json:"ref"`
	} `json:"head"`
}

type arquivoPR struct {
	Filename    string `json:"filename"`
	Status      string `json:"status"`
	ContentsURL string `json:"contents_url"`
}

var cliente = &http.Client{Timeout: 60 * time.Second}

var chave struct {
	sync.Mutex
	valor string
	ate   time.Time
}

// chaveGitHub usa o login que já existe no computador (gh ou git). A chave fica
// só na memória e só vai para api.github.com.
func chaveGitHub() string {
	chave.Lock()
	defer chave.Unlock()
	if time.Now().Before(chave.ate) {
		return chave.valor
	}
	chave.valor, chave.ate = "", time.Now().Add(30*time.Minute)
	if t := os.Getenv("GH_TOKEN"); t != "" {
		chave.valor = t
		return t
	}
	rodar := func(entrada, nome string, args ...string) string {
		ctx, fim := context.WithTimeout(context.Background(), 8*time.Second)
		defer fim()
		c := exec.CommandContext(ctx, nome, args...)
		c.Env = append(os.Environ(), "GIT_TERMINAL_PROMPT=0", "GCM_INTERACTIVE=never")
		c.Stdin = strings.NewReader(entrada)
		semJanela(c)
		s, err := c.Output()
		if err != nil {
			return ""
		}
		return string(s)
	}
	if t := strings.TrimSpace(rodar("", "gh", "auth", "token", "--hostname", "github.com")); t != "" {
		chave.valor = t
		return t
	}
	for _, linha := range strings.Split(rodar("protocol=https\nhost=github.com\n\n", "git", "credential", "fill"), "\n") {
		if v, ok := strings.CutPrefix(strings.TrimSpace(linha), "password="); ok {
			chave.valor = v
		}
	}
	return chave.valor
}

func pedir(endereco, aceita, etag string, comChave bool) (*http.Response, error) {
	u, err := url.Parse(endereco)
	if err != nil || u.Scheme != "https" || u.Host != "api.github.com" {
		return nil, fmt.Errorf("endereço inesperado: %s", endereco)
	}
	r, _ := http.NewRequest("GET", endereco, nil)
	r.Header.Set("Accept", aceita)
	r.Header.Set("User-Agent", "painel-de-jogos")
	if etag != "" {
		r.Header.Set("If-None-Match", etag)
	}
	if comChave {
		if c := chaveGitHub(); c != "" {
			r.Header.Set("Authorization", "Bearer "+c)
		}
	}
	return cliente.Do(r)
}

const aceitaJSON = "application/vnd.github+json"

type falhaGitHub struct {
	codigo int
	texto  string
}

func (f falhaGitHub) Error() string { return f.texto }

func pedirJSON(endereco, etag string, comChave bool, destino any) (string, bool, error) {
	r, err := pedir(endereco, aceitaJSON, etag, comChave)
	if err != nil {
		return "", false, fmt.Errorf("sem conexão com o GitHub")
	}
	defer r.Body.Close()
	switch r.StatusCode {
	case 200:
		return r.Header.Get("ETag"), true, json.NewDecoder(io.LimitReader(r.Body, 64<<20)).Decode(destino)
	case 304:
		return etag, false, nil
	case 401, 404:
		return "", false, falhaGitHub{r.StatusCode, "repositório privado: entre no GitHub neste computador com o comando gh auth login"}
	case 403, 429:
		return "", false, falhaGitHub{r.StatusCode, "o GitHub pediu para esperar; tento de novo mais tarde"}
	}
	return "", false, falhaGitHub{r.StatusCode, fmt.Sprintf("o GitHub respondeu com o código %d", r.StatusCode)}
}

const porPagina = 50

// formatoRepo aumenta quando a leitura dos PRs passa a guardar algo novo.
const formatoRepo = 2

func (l *Loja) sincronizarRepo(cfg Repo) error {
	if cfg.Formato < formatoRepo {
		cfg.Ate, cfg.ETag = time.Time{}, "" // relê tudo uma vez para pegar os campos novos
	}
	primeira := cfg.Ate.IsZero()
	var novos []pr
	etagNova, mudou := "", false
	comChave := cfg.Privado
	for pagina := 1; pagina <= 20; pagina++ {
		var lista []pr
		ender := fmt.Sprintf("https://api.github.com/repos/%s/pulls?state=all&sort=updated&direction=desc&per_page=%d&page=%d", cfg.Nome, porPagina, pagina)
		etag := ""
		if pagina == 1 {
			etag = cfg.ETag
		}
		e, veio, err := pedirJSON(ender, etag, comChave, &lista)
		if f, ok := err.(falhaGitHub); ok && !comChave && (f.codigo == 404 || f.codigo == 403) {
			comChave = true
			e, veio, err = pedirJSON(ender, etag, comChave, &lista)
		}
		if err != nil {
			return err
		}
		if pagina == 1 {
			etagNova, mudou = e, veio
			if !veio {
				break
			}
		}
		acabou := len(lista) < porPagina
		for _, p := range lista {
			if !p.UpdatedAt.After(cfg.Ate) {
				acabou = true
				break
			}
			novos = append(novos, p)
		}
		if acabou {
			break
		}
	}

	var semImagem []string // entregas novas sem mídia, para buscar as imagens do PR
	err := l.mudar(func(b *Banco) error {
		var r *Repo
		for _, x := range b.Repos {
			if x.Nome == cfg.Nome {
				r = x
			}
		}
		if r == nil {
			return semMudanca
		}
		// Sem novidade, só grava de vez em quando a hora da leitura.
		if !mudou && r.Erro == "" && time.Since(r.Lido) < 6*time.Hour {
			return semMudanca
		}
		r.Lido, r.Erro, r.Privado = time.Now(), "", comChave
		if !mudou {
			return nil
		}
		r.ETag, r.Formato = etagNova, formatoRepo
		for i := len(novos) - 1; i >= 0; i-- {
			p := novos[i]
			if p.UpdatedAt.After(r.Ate) {
				r.Ate = p.UpdatedAt
			}
			if id := b.receberPR(r, p); id != "" && !primeira {
				semImagem = append(semImagem, fmt.Sprintf("%s#%d", id, p.Number))
			}
		}
		return nil
	})
	if err != nil {
		return err
	}
	if len(semImagem) > 6 {
		semImagem = semImagem[len(semImagem)-6:]
	}
	for _, s := range semImagem {
		id, numero, _ := strings.Cut(s, "#")
		l.imagensDoPR(cfg.Nome, numero, id, comChave)
	}
	return nil
}

func (b *Banco) receberPR(r *Repo, p pr) string {
	ref := fmt.Sprintf("%s#%d", r.Nome, p.Number)
	var e *Entrega
	for _, x := range b.Entregas {
		if x.PR == ref {
			e = x
		}
	}
	if p.State == "closed" && p.MergedAt == nil {
		if e != nil && !e.Editada {
			e.Oculta = true
		}
		return ""
	}
	versao, titulo := b.separarTitulo(p.Title)
	if e == nil && strings.HasPrefix(p.Title, "Painel de Jogos") {
		return "" // o próprio painel não é um jogo
	}
	if e == nil {
		j := b.acharJogo(p.Title)
		if j == nil && r.JogoPadrao != "" {
			j = b.jogo(r.JogoPadrao)
		}
		if j == nil && versao != "" {
			// "Jogo Novo 0.1.0: ..." cria o jogo sozinho.
			if nome := nomeAntesDaVersao(p.Title, versao); nome != "" {
				j = b.criarJogo(nome)
			}
		}
		if j == nil {
			if j = b.jogo("outros"); j == nil {
				j = b.criarJogo("Outros")
			}
		}
		// A IA pode ter registrado a mesma versão antes; o PR só completa.
		if x := b.daVersao(j.ID, versao); x != nil && x.PR == "" {
			e = x
			if e.Fonte == "pasta" {
				e.Titulo, e.Fonte = titulo, "github"
			}
		} else {
			e = &Entrega{ID: novoID(), Jogo: j.ID, Fonte: "github"}
			b.Entregas = append(b.Entregas, e)
		}
		e.PR, e.Link = ref, p.HTMLURL
	}
	if !e.Editada {
		e.Versao, e.Titulo, e.Itens = versao, titulo, itensDoTexto(p.Body)
		e.Oculta = false
	} else if len(e.Itens) == 0 {
		e.Itens = itensDoTexto(p.Body)
	}
	e.Ramo, e.Rascunho = p.Head.Ref, p.Draft
	e.Status, e.Data = "andamento", p.CreatedAt
	if p.MergedAt != nil {
		e.Status, e.Data = "entregue", *p.MergedAt
	}
	for _, m := range b.Midias {
		if m.Entrega == e.ID {
			return ""
		}
	}
	return e.ID
}

var reCodigo = regexp.MustCompile(`(?i)\s*\((?:version)?code? ?\d+\)|\s*\(c\d+\)`)

// separarTitulo tira o nome do jogo e a versão da frente do título do PR.
func (b *Banco) separarTitulo(t string) (versao, titulo string) {
	titulo = strings.TrimSpace(t)
	versao = acharVersao(titulo)
	if versao != "" {
		i := strings.Index(titulo, versao)
		if i > 45 {
			return "", titulo // número no meio da frase, não é a versão da entrega
		}
		if resto := strings.TrimLeft(reCodigo.ReplaceAllString(titulo[i+len(versao):], ""), " :—–-·•|,"); len(resto) > 12 && !strings.HasPrefix(resto, "a ") {
			titulo = resto
		}
	} else if i := strings.Index(titulo, ":"); i > 0 && i < 40 && b.acharJogo(titulo[:i]) != nil && strings.TrimSpace(titulo[i+1:]) != "" {
		titulo = strings.TrimSpace(titulo[i+1:])
	}
	r := []rune(titulo)
	return versao, strings.ToUpper(string(r[:1])) + string(r[1:])
}

func nomeAntesDaVersao(t, versao string) string {
	n := strings.TrimRight(strings.TrimSpace(t[:strings.Index(t, versao)]), " v:—–-")
	if w := strings.Fields(n); len(w) == 0 || len(w) > 4 || strings.Contains(n, ":") {
		return ""
	}
	return n
}

var (
	reComentario = regexp.MustCompile(`(?s)<!--.*?-->`)
	reLinkMD     = regexp.MustCompile(`!?\[([^\]]*)\]\([^)]*\)`)
	reItem       = regexp.MustCompile(`^(?:[-*+]|\d+\.)\s+(?:\[[ xX]\]\s*)?(.+)$`)
	reFora       = regexp.MustCompile(`(?i)(verifica|check|test|falta|arquivo|como (test|jog|rod)|limit|pend|valida|confer|how)`)
)

func itensDoTexto(corpo string) []string {
	corpo = reComentario.ReplaceAllString(strings.ReplaceAll(corpo, "\r", ""), "")
	var itens, paragrafos []string
	pular := false
	for _, bruta := range strings.Split(corpo, "\n") {
		linha := strings.TrimSpace(bruta)
		switch {
		case strings.HasPrefix(linha, "#"):
			pular = reFora.MatchString(linha)
			continue
		case strings.HasPrefix(linha, "**") && strings.HasSuffix(strings.TrimSuffix(linha, ":"), "**"):
			pular = reFora.MatchString(linha)
			continue
		case linha == "", pular, strings.HasPrefix(linha, "_Requested"), strings.HasPrefix(linha, "---"), strings.HasPrefix(linha, "|"),
			strings.HasPrefix(linha, "```"), strings.Contains(linha, "Generated"), strings.HasPrefix(linha, "http"), strings.HasPrefix(linha, "Co-Authored"):
			continue
		}
		if m := reItem.FindStringSubmatch(linha); m != nil {
			if !strings.HasPrefix(bruta, "    ") && len(itens) < 6 {
				itens = append(itens, encurtar(m[1], 170))
			}
		} else if len(paragrafos) < 1 {
			paragrafos = append(paragrafos, encurtar(linha, 260))
		}
	}
	if len(itens) > 0 {
		return itens
	}
	return paragrafos
}

var reCaminho = regexp.MustCompile(`\s*\([^()]*\.(?:gd|py|json|md|tsv|csv|yml|sh|ps1|gdshader)\b[^()]*\)`)

func encurtar(s string, n int) string {
	s = reCaminho.ReplaceAllString(s, "")
	s = reLinkMD.ReplaceAllString(s, "$1")
	s = strings.TrimSpace(strings.NewReplacer("*", "", "`", "").Replace(s))
	r := []rune(s)
	if len(r) <= n {
		return s
	}
	c := string(r[:n])
	if i := strings.LastIndexAny(c, " "); i > n/2 {
		c = c[:i]
	}
	return strings.TrimRight(c, " ,;:.") + "…"
}

var reMostra = regexp.MustCompile(`(?i)(antes|depois|before|after|captura|imagens/|docs/|preview|previa|screenshot|foto|print)`)

// imagensDoPR baixa até 8 imagens ou vídeos de demonstração que vieram no PR.
func (l *Loja) imagensDoPR(repo, numero, entrega string, comChave bool) {
	var lista []arquivoPR
	if _, _, err := pedirJSON("https://api.github.com/repos/"+repo+"/pulls/"+numero+"/files?per_page=100", "", comChave, &lista); err != nil {
		return
	}
	var jogo string
	l.ler(func(b *Banco) {
		if e := b.entrega(entrega); e != nil {
			jogo = e.Jogo
		}
	})
	if jogo == "" {
		return
	}
	var lote []*Midia
	for _, a := range lista {
		if a.Status == "removed" || tipoDe(a.Filename) == "" || !reMostra.MatchString(a.Filename) || strings.Contains(a.Filename, "/assets/") {
			continue
		}
		r, err := pedir(a.ContentsURL, "application/vnd.github.raw+json", "", comChave)
		if err != nil {
			continue
		}
		if r.StatusCode == 200 {
			if m, err := l.guardar(jogo, path.Base(a.Filename), io.LimitReader(r.Body, 100<<20), time.Now()); err == nil {
				m.Entrega = entrega
				lote = append(lote, m)
			}
		}
		r.Body.Close()
		if len(lote) == 8 {
			break
		}
	}
	if len(lote) > 0 {
		l.mudar(func(b *Banco) error {
			b.Midias = append(b.Midias, lote...)
			parear(b, lote)
			return nil
		})
	}
}

var umaVez sync.Mutex

// sincronizar lê todos os repositórios. Falha de um não impede os outros.
func (l *Loja) sincronizar() {
	umaVez.Lock()
	defer umaVez.Unlock()
	var repos []Repo
	l.ler(func(b *Banco) {
		for _, r := range b.Repos {
			repos = append(repos, *r)
		}
	})
	for _, r := range repos {
		if err := l.sincronizarRepo(r); err != nil {
			l.mudar(func(b *Banco) error {
				for _, x := range b.Repos {
					if x.Nome == r.Nome && x.Erro != err.Error() {
						x.Erro = err.Error()
						return nil
					}
				}
				return semMudanca
			})
		}
	}
}

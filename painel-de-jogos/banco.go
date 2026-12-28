package main

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

// Tudo o que o painel guarda fica em dados/painel.json. O app aberto, o
// comando painel-cli e as conexões do Claude e do ChatGPT gravam no mesmo
// arquivo, sempre por mudar(), que usa uma trava em disco.

type Jogo struct {
	ID        string   `json:"id"`
	Nome      string   `json:"nome"`
	Cor       string   `json:"cor"`
	Desc      string   `json:"desc,omitempty"`
	Capa      string   `json:"capa,omitempty"`
	Apelidos  []string `json:"apelidos,omitempty"`
	Arquivado bool     `json:"arquivado,omitempty"`
	Repo      string   `json:"repo,omitempty"`   // dono/nome; vazio usa o do último PR
	Sub       string   `json:"sub,omitempty"`    // pasta do projeto dentro do repositório
	Local     string   `json:"local,omitempty"`  // projeto que vive neste computador, fora do GitHub
	Copias    []string `json:"copias,omitempty"` // pastas que o dono já tem de um projeto do GitHub
}

type Entrega struct {
	ID       string    `json:"id"`
	Jogo     string    `json:"jogo"`
	Versao   string    `json:"versao,omitempty"`
	Titulo   string    `json:"titulo"`
	Itens    []string  `json:"itens,omitempty"`
	Data     time.Time `json:"data"`
	Status   string    `json:"status"` // entregue ou andamento
	Fonte    string    `json:"fonte"`  // github, pasta, app, claude, chatgpt
	PR       string    `json:"pr,omitempty"`
	Link     string    `json:"link,omitempty"`
	Ramo     string    `json:"ramo,omitempty"`
	Rascunho bool      `json:"rascunho,omitempty"`
	NoPC     bool      `json:"no_pc,omitempty"` // a versão já foi vista numa pasta vigiada
	Oculta   bool      `json:"oculta,omitempty"`
	Editada  bool      `json:"editada,omitempty"`
}

type Midia struct {
	ID       string    `json:"id"`
	Jogo     string    `json:"jogo"`
	Entrega  string    `json:"entrega,omitempty"`
	Arquivo  string    `json:"arquivo"`
	Tipo     string    `json:"tipo"` // imagem ou video
	Titulo   string    `json:"titulo"`
	Data     time.Time `json:"data"`
	L        int       `json:"l,omitempty"`
	A        int       `json:"a,omitempty"`
	Composta bool      `json:"composta,omitempty"` // antes e depois no mesmo arquivo
}

type Comparacao struct {
	ID     string    `json:"id"`
	Jogo   string    `json:"jogo"`
	Titulo string    `json:"titulo"`
	Antes  string    `json:"antes"`
	Depois string    `json:"depois"`
	Data   time.Time `json:"data"`
}

type Repo struct {
	Nome       string    `json:"nome"`
	JogoPadrao string    `json:"jogo_padrao,omitempty"`
	Privado    bool      `json:"privado,omitempty"`
	ETag       string    `json:"etag,omitempty"`
	Ate        time.Time `json:"ate,omitzero"`  // última atualização já lida
	Lido       time.Time `json:"lido,omitzero"` // última consulta que deu certo
	Formato    int       `json:"formato,omitempty"`
	Erro       string    `json:"erro,omitempty"` // última falha, em texto para a tela
}

type Banco struct {
	Jogos       []*Jogo         `json:"jogos"`
	Entregas    []*Entrega      `json:"entregas"`
	Midias      []*Midia        `json:"midias"`
	Comparacoes []*Comparacao   `json:"comparacoes"`
	Repos       []*Repo         `json:"repos"`
	Pastas      []string        `json:"pastas"`
	Central     string          `json:"central,omitempty"`
	Formato     int             `json:"formato,omitempty"`
	Importados  map[string]bool `json:"importados,omitempty"`
}

type Loja struct {
	raiz  string
	mu    sync.Mutex
	b     *Banco
	carim string
}

func abrirLoja(raiz string) (*Loja, error) {
	for _, d := range []string{"dados/miniaturas", "dados/copias", "midia", "Entrada"} {
		if err := os.MkdirAll(filepath.Join(raiz, filepath.FromSlash(d)), 0o755); err != nil {
			return nil, err
		}
	}
	return &Loja{raiz: raiz}, nil
}

func (l *Loja) arquivo() string { return filepath.Join(l.raiz, "dados", "painel.json") }

func (l *Loja) carimbo() string {
	st, err := os.Stat(l.arquivo())
	if err != nil {
		return "vazio"
	}
	return fmt.Sprintf("%d-%d", st.ModTime().UnixNano(), st.Size())
}

func (l *Loja) carregar() error {
	c := l.carimbo()
	if l.b != nil && c == l.carim {
		return nil
	}
	b := &Banco{}
	dados, err := os.ReadFile(l.arquivo())
	for i := 0; err != nil && !errors.Is(err, os.ErrNotExist) && i < 40; i++ {
		time.Sleep(15 * time.Millisecond)
		dados, err = os.ReadFile(l.arquivo())
	}
	if err == nil {
		if err := json.Unmarshal(dados, b); err != nil {
			return fmt.Errorf("dados/painel.json está com erro (%w); há cópias em dados/copias", err)
		}
	} else if !errors.Is(err, os.ErrNotExist) {
		return err
	}
	if b.Importados == nil {
		b.Importados = map[string]bool{}
	}
	l.reporEnderecos(b)
	l.b, l.carim = b, c
	return nil
}

// Enderecos guarda à parte onde está cada projeto. Uma IA aberta há dias pode usar
// um painel antigo, que apaga do painel.json os campos que não conhece.
type Enderecos struct {
	Central string
	Jogos   map[string]Endereco
}

type Endereco struct {
	Repo, Sub, Local string
	Copias           []string
}

const formatoBanco = 1

func (l *Loja) arquivoEnderecos() string { return filepath.Join(l.raiz, "dados", "enderecos.json") }

// reporEnderecos só age quando falta o formato, sinal de que um painel antigo gravou.
func (l *Loja) reporEnderecos(b *Banco) {
	if b.Formato >= formatoBanco {
		return
	}
	b.Formato = formatoBanco
	d, err := os.ReadFile(l.arquivoEnderecos())
	var e Enderecos
	if err != nil || json.Unmarshal(d, &e) != nil {
		return
	}
	if b.Central == "" {
		b.Central = e.Central
	}
	for _, j := range b.Jogos {
		x := e.Jogos[j.ID]
		if j.Repo == "" && j.Sub == "" && j.Local == "" {
			j.Repo, j.Sub, j.Local = x.Repo, x.Sub, x.Local
		}
		if len(j.Copias) == 0 {
			j.Copias = x.Copias
		}
	}
}

func (l *Loja) guardarEnderecos() error {
	e := Enderecos{Central: l.b.Central, Jogos: map[string]Endereco{}}
	for _, j := range l.b.Jogos {
		if j.Repo != "" || j.Sub != "" || j.Local != "" || len(j.Copias) > 0 {
			e.Jogos[j.ID] = Endereco{j.Repo, j.Sub, j.Local, j.Copias}
		}
	}
	d, err := json.MarshalIndent(e, "", " ")
	if err != nil {
		return err
	}
	p := l.arquivoEnderecos()
	if velho, _ := os.ReadFile(p); string(velho) == string(d) {
		return nil
	}
	if err := os.WriteFile(p+".novo", d, 0o644); err != nil {
		return err
	}
	return trocar(p+".novo", p)
}

// ler entrega o banco atual para f, que não pode guardar nem alterar nada dele.
func (l *Loja) ler(f func(*Banco)) error {
	l.mu.Lock()
	defer l.mu.Unlock()
	if err := l.carregar(); err != nil {
		return err
	}
	f(l.b)
	return nil
}

var semMudanca = errors.New("sem mudança")

// mudar aplica f e grava. Se f devolver erro, nada é gravado.
func (l *Loja) mudar(f func(*Banco) error) error {
	l.mu.Lock()
	defer l.mu.Unlock()
	soltar, err := l.travar()
	if err != nil {
		return err
	}
	defer soltar()
	if err := l.carregar(); err != nil {
		return err
	}
	if err := f(l.b); err != nil {
		l.b = nil
		if errors.Is(err, semMudanca) {
			return nil
		}
		return err
	}
	if err := l.guardarEnderecos(); err != nil {
		l.b = nil
		return err
	}
	l.copiaDoDia()
	dados, err := json.MarshalIndent(l.b, "", " ")
	if err != nil {
		return err
	}
	tmp := l.arquivo() + ".novo"
	if err := os.WriteFile(tmp, dados, 0o644); err != nil {
		return err
	}
	if err := trocar(tmp, l.arquivo()); err != nil {
		l.b = nil
		return err
	}
	l.carim = l.carimbo()
	return nil
}

func trocar(de, para string) (err error) {
	for i := 0; i < 60; i++ {
		if err = os.Rename(de, para); err == nil {
			return nil
		}
		time.Sleep(20 * time.Millisecond)
	}
	return err
}

func (l *Loja) travar() (func(), error) {
	trava := filepath.Join(l.raiz, "dados", "trava")
	limite := time.Now().Add(15 * time.Second)
	for {
		f, err := os.OpenFile(trava, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0o644)
		if err == nil {
			f.Close()
			return func() { os.Remove(trava) }, nil
		}
		if st, e := os.Stat(trava); e == nil && time.Since(st.ModTime()) > 10*time.Second {
			os.Remove(trava) // sobrou de um programa que fechou no meio
			continue
		}
		if time.Now().After(limite) {
			return nil, fmt.Errorf("não consegui gravar: %w", err)
		}
		time.Sleep(15 * time.Millisecond)
	}
}

func (l *Loja) copiaDoDia() {
	pasta := filepath.Join(l.raiz, "dados", "copias")
	alvo := filepath.Join(pasta, "painel-"+time.Now().Format("2006-01-02")+".json")
	if _, err := os.Stat(alvo); err == nil {
		return
	}
	dados, err := os.ReadFile(l.arquivo())
	if err != nil {
		return
	}
	os.WriteFile(alvo, dados, 0o644)
	velhas, _ := filepath.Glob(filepath.Join(pasta, "painel-*.json"))
	sort.Strings(velhas)
	for len(velhas) > 14 {
		os.Remove(velhas[0])
		velhas = velhas[1:]
	}
}

func novoID() string {
	b := make([]byte, 5)
	rand.Read(b)
	return hex.EncodeToString(b)
}

// ---- nomes e versões ----

var tiraAcento = strings.NewReplacer("á", "a", "à", "a", "â", "a", "ã", "a", "ä", "a", "é", "e", "ê", "e", "è", "e",
	"í", "i", "î", "i", "ó", "o", "ô", "o", "õ", "o", "ö", "o", "ú", "u", "ü", "u", "û", "u", "ç", "c", "ñ", "n")

func palavras(s string) []string {
	return strings.FieldsFunc(tiraAcento.Replace(strings.ToLower(s)), func(r rune) bool {
		return !(r >= 'a' && r <= 'z' || r >= '0' && r <= '9')
	})
}

func apelido(s string) string { return strings.Join(palavras(s), "-") }

func (b *Banco) jogo(id string) *Jogo {
	for _, j := range b.Jogos {
		if j.ID == id {
			return j
		}
	}
	return nil
}

func (b *Banco) entrega(id string) *Entrega {
	for _, e := range b.Entregas {
		if e.ID == id {
			return e
		}
	}
	return nil
}

func (b *Banco) midia(id string) *Midia {
	for _, m := range b.Midias {
		if m.ID == id {
			return m
		}
	}
	return nil
}

// acharJogo procura o nome ou um apelido de jogo dentro de um texto ou nome de
// arquivo. Ganha o que aparece primeiro; no empate, o nome mais comprido.
func (b *Banco) acharJogo(texto string) *Jogo {
	ps := palavras(texto)
	var melhor *Jogo
	pos, tam := len(ps), 0
	for _, j := range b.Jogos {
		for _, nome := range append([]string{j.Nome, j.ID}, j.Apelidos...) {
			alvo := strings.Join(palavras(nome), "")
			if alvo == "" {
				continue
			}
			for i := 0; i < len(ps) && i <= pos; i++ {
				junto := ""
				for k := i; k < len(ps) && len(junto) < len(alvo); k++ {
					junto += ps[k]
				}
				if junto == alvo && (i < pos || len(alvo) > tam) {
					melhor, pos, tam = j, i, len(alvo)
				}
			}
		}
	}
	return melhor
}

// jogoExato serve para quando alguém diz o nome do jogo, e não um texto solto.
func (b *Banco) jogoExato(nome string) *Jogo {
	alvo := strings.Join(palavras(nome), "")
	if alvo == "" {
		return nil
	}
	for _, j := range b.Jogos {
		for _, n := range append([]string{j.Nome, j.ID}, j.Apelidos...) {
			if strings.Join(palavras(n), "") == alvo {
				return j
			}
		}
	}
	return nil
}

var paleta = []string{"#c8372d", "#2f6fde", "#1f9e6e", "#d98e04", "#8a4fd3", "#0f9bb5", "#d6478f", "#6c8a1f", "#b5622b", "#4b5fa8"}

func (b *Banco) criarJogo(nome string) *Jogo {
	base := apelido(nome)
	if base == "" {
		base = "jogo"
	}
	id := base
	for i := 2; b.jogo(id) != nil; i++ {
		id = base + "-" + strconv.Itoa(i)
	}
	uso := map[string]int{}
	for _, j := range b.Jogos {
		uso[strings.ToLower(j.Cor)]++
	}
	cor := paleta[0]
	for _, c := range paleta {
		if uso[c] < uso[cor] {
			cor = c
		}
	}
	j := &Jogo{ID: id, Nome: strings.TrimSpace(nome), Cor: cor}
	b.Jogos = append(b.Jogos, j)
	return j
}

var reVersao = regexp.MustCompile(`(?:^|[^\d.,])(\d{1,2}\.\d{1,2}(?:\.\d{1,3})?)(?:$|[^\d.,]|[.,](?:$|\D))`)

func acharVersao(s string) string {
	if m := reVersao.FindStringSubmatch(s); m != nil {
		return m[1]
	}
	return ""
}

func compararVersao(a, b string) int {
	x, y := strings.Split(a, "."), strings.Split(b, ".")
	for i := 0; i < 4; i++ {
		var n, m int
		if i < len(x) {
			n, _ = strconv.Atoi(x[i])
		}
		if i < len(y) {
			m, _ = strconv.Atoi(y[i])
		}
		if n != m {
			return n - m
		}
	}
	return 0
}

// daVersao acha a entrega de uma versão, para completar em vez de repetir.
func (b *Banco) daVersao(jogo, versao string) *Entrega {
	if versao == "" {
		return nil
	}
	var achada *Entrega
	for _, e := range b.Entregas {
		if e.Jogo == jogo && e.Versao != "" && compararVersao(e.Versao, versao) == 0 && (achada == nil || e.Data.After(achada.Data)) {
			achada = e
		}
	}
	return achada
}

package main

import (
	"archive/zip"
	"crypto/sha1"
	"encoding/hex"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"sync"
	"time"
)

// Pacote é uma versão do jogo achada nas pastas vigiadas (Downloads, por exemplo).
type Pacote struct {
	ID      string    `json:"id"`
	Jogo    string    `json:"jogo"`
	Versao  string    `json:"versao,omitempty"`
	Nome    string    `json:"nome"`
	Tipo    string    `json:"tipo"` // pasta, exe, zip ou apk
	Tam     int64     `json:"tam,omitempty"`
	Data    time.Time `json:"data"`
	Jogavel bool      `json:"jogavel"`
	caminho string
	exe     string
}

type Pacotes struct {
	mu    sync.Mutex
	lista []Pacote
}

func (p *Pacotes) todos() []Pacote {
	p.mu.Lock()
	defer p.mu.Unlock()
	return append([]Pacote{}, p.lista...)
}

func (p *Pacotes) achar(id string) (Pacote, bool) {
	for _, x := range p.todos() {
		if x.ID == id {
			return x, true
		}
	}
	return Pacote{}, false
}

// Chaves de assinatura não são versões do jogo e não devem aparecer na tela.
var reChave = regexp.MustCompile(`(?i)(signing|keystore|assinatura|chave)`)

var reCapturas = regexp.MustCompile(`(?i)(captura|fotos|imagens|prints|screenshots)`)

func idDoCaminho(c string) string {
	h := sha1.Sum([]byte(c))
	return hex.EncodeToString(h[:6])
}

func acharExe(pasta string, fundo int) string {
	itens, err := os.ReadDir(pasta)
	if err != nil {
		return ""
	}
	melhor, tam := "", int64(0)
	for _, i := range itens {
		nome := strings.ToLower(i.Name())
		if i.IsDir() || !strings.HasSuffix(nome, ".exe") || strings.Contains(nome, "unins") || strings.Contains(nome, "crash") || strings.Contains(nome, "console") {
			continue
		}
		if st, err := i.Info(); err == nil && st.Size() > tam {
			melhor, tam = filepath.Join(pasta, i.Name()), st.Size()
		}
	}
	if melhor != "" || fundo == 0 {
		return melhor
	}
	for _, i := range itens {
		if i.IsDir() {
			if e := acharExe(filepath.Join(pasta, i.Name()), fundo-1); e != "" {
				return e
			}
		}
	}
	return ""
}

// vasculhar olha as pastas vigiadas e a pasta Entrada. Não usa internet nem IA.
func (l *Loja) vasculhar(p *Pacotes) error {
	var foto Banco
	if err := l.ler(func(b *Banco) {
		for _, j := range b.Jogos {
			c := *j
			foto.Jogos = append(foto.Jogos, &c)
		}
		foto.Pastas = append(foto.Pastas, b.Pastas...)
		foto.Importados = map[string]bool{}
		for k := range b.Importados {
			foto.Importados[k] = true
		}
	}); err != nil {
		return err
	}
	var achados []Pacote
	type soltos struct{ jogo, versao, caminho, marca string }
	var midias []soltos
	for _, pasta := range foto.Pastas {
		itens, _ := os.ReadDir(pasta)
		for _, i := range itens {
			j := foto.acharJogo(i.Name())
			if j == nil || reChave.MatchString(i.Name()) {
				continue
			}
			st, err := i.Info()
			if err != nil || time.Since(st.ModTime()) < 3*time.Second {
				continue // ainda pode estar sendo copiado
			}
			cam := filepath.Join(pasta, i.Name())
			ext := strings.ToLower(filepath.Ext(i.Name()))
			marca := fmt.Sprintf("%s|%d", cam, st.Size())
			versao := acharVersao(strings.TrimSuffix(i.Name(), filepath.Ext(i.Name())) + " ")
			if i.IsDir() {
				versao = acharVersao(i.Name())
			}
			if tipoDe(i.Name()) != "" || ext == ".zip" && reCapturas.MatchString(i.Name()) {
				if !foto.Importados[marca] && st.Size() < 300<<20 {
					midias = append(midias, soltos{j.ID, versao, cam, marca})
				}
				continue
			}
			x := Pacote{ID: idDoCaminho(cam), Jogo: j.ID, Versao: versao, Nome: i.Name(), Data: st.ModTime(), caminho: cam, Tam: st.Size()}
			switch {
			case i.IsDir():
				x.Tipo, x.Tam, x.exe = "pasta", 0, acharExe(cam, 2)
				if x.exe == "" {
					continue
				}
			case ext == ".exe":
				x.Tipo, x.exe = "exe", cam
			case ext == ".zip", ext == ".apk":
				x.Tipo = ext[1:]
			default:
				continue
			}
			x.Jogavel = x.exe != ""
			achados = append(achados, x)
		}
	}
	locais, err := l.lerLocais()
	if err != nil {
		return err
	}
	achados = append(achados, locais...)
	sort.SliceStable(achados, func(a, b int) bool { return achados[a].Data.After(achados[b].Data) })
	p.mu.Lock()
	p.lista = achados
	p.mu.Unlock()

	// Versão que apareceu na pasta e ainda não tem entrega registrada.
	if err := l.mudar(func(b *Banco) error {
		mudou := false
		for i := len(achados) - 1; i >= 0; i-- {
			x := achados[i]
			if x.Versao == "" || b.jogo(x.Jogo) == nil {
				continue
			}
			if e := b.daVersao(x.Jogo, x.Versao); e != nil {
				if !e.NoPC {
					e.NoPC, mudou = true, true
				}
				continue
			}
			b.Entregas = append(b.Entregas, &Entrega{ID: novoID(), Jogo: x.Jogo, Versao: x.Versao, Data: x.Data, Status: "entregue", Fonte: "pasta", NoPC: true,
				Titulo: "Versão " + x.Versao + " chegou no computador"})
			mudou = true
		}
		if !mudou {
			return semMudanca
		}
		return nil
	}); err != nil {
		return err
	}

	for _, s := range midias {
		lote := l.importar(s.jogo, s.caminho)
		if err := l.anexar(s.jogo, s.versao, s.marca, lote); err != nil {
			return err
		}
	}
	return l.receberEntrada()
}

// anexar grava as mídias, liga à versão quando ela existe e lembra que o arquivo já entrou.
func (l *Loja) anexar(jogo, versao, marca string, lote []*Midia) error {
	return l.mudar(func(b *Banco) error {
		if marca != "" {
			b.Importados[marca] = true
		}
		e := b.daVersao(jogo, versao)
		for _, m := range lote {
			if e != nil {
				m.Entrega = e.ID
			}
		}
		b.Midias = append(b.Midias, lote...)
		parear(b, lote)
		return nil
	})
}

// importar lê um arquivo de imagem ou vídeo, ou um zip só de capturas.
func (l *Loja) importar(jogo, caminho string) (lote []*Midia) {
	if strings.ToLower(filepath.Ext(caminho)) != ".zip" {
		if m, err := l.guardarArquivo(jogo, caminho); err == nil {
			lote = append(lote, m)
		}
		return lote
	}
	z, err := zip.OpenReader(caminho)
	if err != nil {
		return nil
	}
	defer z.Close()
	for _, f := range z.File {
		if f.FileInfo().IsDir() || tipoDe(f.Name) == "" || f.UncompressedSize64 > 200<<20 || len(lote) == 60 {
			continue
		}
		r, err := f.Open()
		if err != nil {
			continue
		}
		if m, err := l.guardar(jogo, f.Name, io.LimitReader(r, 200<<20), f.Modified); err == nil {
			lote = append(lote, m)
		}
		r.Close()
	}
	return lote
}

// receberEntrada recolhe o que foi solto em Entrada/<jogo>/ e apaga dali depois de guardar.
func (l *Loja) receberEntrada() error {
	raiz := filepath.Join(l.raiz, "Entrada")
	var foto Banco
	l.ler(func(b *Banco) {
		for _, j := range b.Jogos {
			c := *j
			foto.Jogos = append(foto.Jogos, &c)
		}
	})
	for _, j := range foto.Jogos {
		if !j.Arquivado {
			os.MkdirAll(filepath.Join(raiz, nomeDePasta(j.Nome)), 0o755)
		}
	}
	pastas, err := os.ReadDir(raiz)
	if err != nil {
		return nil
	}
	for _, d := range pastas {
		if !d.IsDir() {
			continue
		}
		arquivos, _ := os.ReadDir(filepath.Join(raiz, d.Name()))
		type item struct{ caminho, versao string }
		var prontos []item
		for _, a := range arquivos {
			st, err := a.Info()
			if err != nil || a.IsDir() || time.Since(st.ModTime()) < 3*time.Second {
				continue
			}
			if tipoDe(a.Name()) == "" && !(strings.ToLower(filepath.Ext(a.Name())) == ".zip" && reCapturas.MatchString(a.Name())) {
				continue
			}
			prontos = append(prontos, item{filepath.Join(raiz, d.Name(), a.Name()), acharVersao(strings.TrimSuffix(a.Name(), filepath.Ext(a.Name())) + " ")})
		}
		if len(prontos) == 0 {
			continue
		}
		j := foto.jogoExato(d.Name())
		if j == nil {
			// Pasta com nome novo vira jogo novo.
			if err := l.mudar(func(b *Banco) error {
				c := *b.criarJogo(d.Name())
				j = &c
				return nil
			}); err != nil {
				return err
			}
			foto.Jogos = append(foto.Jogos, j)
		}
		porVersao := map[string][]*Midia{}
		var usados []string
		for _, p := range prontos {
			if lote := l.importar(j.ID, p.caminho); len(lote) > 0 {
				porVersao[p.versao] = append(porVersao[p.versao], lote...)
				usados = append(usados, p.caminho)
			}
		}
		for v, lote := range porVersao {
			if err := l.anexar(j.ID, v, "", lote); err != nil {
				return err
			}
		}
		for _, u := range usados {
			os.Remove(u) // a cópia já está em midia/
		}
	}
	return nil
}

func nomeDePasta(n string) string {
	return strings.TrimRight(strings.Map(func(r rune) rune {
		if strings.ContainsRune(`<>:"/\|?*`, r) || r < 32 {
			return ' '
		}
		return r
	}, n), " .")
}

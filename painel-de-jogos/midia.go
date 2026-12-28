package main

import (
	"fmt"
	"image"
	_ "image/gif"
	"image/jpeg"
	_ "image/png"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"

	"golang.org/x/image/draw"
	_ "golang.org/x/image/webp"
)

var tipos = map[string]string{
	".png": "imagem", ".jpg": "imagem", ".jpeg": "imagem", ".webp": "imagem", ".gif": "imagem",
	".mp4": "video", ".webm": "video", ".mov": "video", ".m4v": "video",
}

func tipoDe(nome string) string { return tipos[strings.ToLower(filepath.Ext(nome))] }

// guardar copia o conteúdo para midia/<jogo>/ e devolve a ficha, ainda fora do banco.
func (l *Loja) guardar(jogo, nome string, r io.Reader, data time.Time) (*Midia, error) {
	tipo := tipoDe(nome)
	if tipo == "" {
		return nil, fmt.Errorf("%s: formato não aceito (use png, jpg, webp, gif, mp4, webm ou mov)", filepath.Base(nome))
	}
	id := novoID()
	rel := "midia/" + jogo + "/" + id + strings.ToLower(filepath.Ext(nome))
	alvo := filepath.Join(l.raiz, filepath.FromSlash(rel))
	if err := os.MkdirAll(filepath.Dir(alvo), 0o755); err != nil {
		return nil, err
	}
	f, err := os.Create(alvo)
	if err != nil {
		return nil, err
	}
	_, err = io.Copy(f, r)
	if e := f.Close(); err == nil {
		err = e
	}
	if err != nil {
		os.Remove(alvo)
		return nil, err
	}
	m := &Midia{ID: id, Jogo: jogo, Arquivo: rel, Tipo: tipo, Titulo: tituloDoArquivo(nome), Data: data}
	temAntes, temDepois := reAntes.MatchString(m.Titulo), reDepois.MatchString(m.Titulo)
	m.Composta = temAntes && temDepois
	if tipo == "imagem" {
		if f, err := os.Open(alvo); err == nil {
			if c, _, err := image.DecodeConfig(f); err == nil {
				m.L, m.A = c.Width, c.Height
			}
			f.Close()
		}
	}
	return m, nil
}

func (l *Loja) guardarArquivo(jogo, caminho string) (*Midia, error) {
	f, err := os.Open(caminho)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	data := time.Now()
	if st, err := f.Stat(); err == nil {
		data = st.ModTime()
	}
	return l.guardar(jogo, caminho, f, data)
}

var (
	reAntes   = regexp.MustCompile(`(?i)\b(antes|before)\b`)
	reDepois  = regexp.MustCompile(`(?i)\b(depois|after)\b`)
	reLado    = regexp.MustCompile(`(?i)\s*\b(antes|before|depois|after)\b\s*`)
	reNumero  = regexp.MustCompile(`^\d{1,2} +`)
	reEspacos = regexp.MustCompile(`\s+`)
)

func tituloDoArquivo(nome string) string {
	s := filepath.Base(filepath.ToSlash(nome))
	s = strings.TrimSuffix(s, filepath.Ext(s))
	s = strings.NewReplacer("_", " ", "-", " ").Replace(s)
	s = strings.TrimSpace(reEspacos.ReplaceAllString(reNumero.ReplaceAllString(s, ""), " "))
	if s == "" {
		return "Imagem"
	}
	r := []rune(s)
	return strings.ToUpper(string(r[0])) + string(r[1:])
}

// parear cria comparações para arquivos do mesmo lote com nomes como
// "luta antes.png" e "luta depois.png".
func parear(b *Banco, lote []*Midia) int {
	chave := func(m *Midia) string {
		return strings.ToLower(strings.TrimSpace(reLado.ReplaceAllString(m.Titulo, " ")))
	}
	n := 0
	for _, a := range lote {
		if a.Composta || !reAntes.MatchString(a.Titulo) {
			continue
		}
		for _, d := range lote {
			if !d.Composta && d.Jogo == a.Jogo && d.Tipo == a.Tipo && reDepois.MatchString(d.Titulo) && chave(a) == chave(d) {
				t := chave(a)
				if t == "" {
					t = "antes e depois"
				}
				b.comparar(a, d, tituloDoArquivo(t))
				n++
				break
			}
		}
	}
	return n
}

func (b *Banco) comparar(a, d *Midia, titulo string) *Comparacao {
	c := &Comparacao{ID: novoID(), Jogo: d.Jogo, Titulo: titulo, Antes: a.ID, Depois: d.ID, Data: d.Data}
	b.Comparacoes = append(b.Comparacoes, c)
	return c
}

const larguraMini = 640

var vagaMini = make(chan struct{}, 3)

// miniatura devolve o caminho da versão pequena, criada na primeira vez.
func (l *Loja) miniatura(m Midia) (string, error) {
	alvo := filepath.Join(l.raiz, "dados", "miniaturas", m.ID+".jpg")
	if _, err := os.Stat(alvo); err == nil {
		return alvo, nil
	}
	vagaMini <- struct{}{}
	defer func() { <-vagaMini }()
	f, err := os.Open(filepath.Join(l.raiz, filepath.FromSlash(m.Arquivo)))
	if err != nil {
		return "", err
	}
	defer f.Close()
	img, _, err := image.Decode(f)
	if err != nil {
		return "", err
	}
	t := img.Bounds()
	lg, al := t.Dx(), t.Dy()
	if lg > larguraMini {
		al = max(1, al*larguraMini/lg)
		lg = larguraMini
	}
	mini := image.NewRGBA(image.Rect(0, 0, lg, al))
	draw.Draw(mini, mini.Bounds(), image.White, image.Point{}, draw.Src)
	draw.ApproxBiLinear.Scale(mini, mini.Bounds(), img, t, draw.Over, nil)
	tmp := alvo + "." + novoID()
	g, err := os.Create(tmp)
	if err != nil {
		return "", err
	}
	err = jpeg.Encode(g, mini, &jpeg.Options{Quality: 82})
	if e := g.Close(); err == nil {
		err = e
	}
	if err != nil {
		os.Remove(tmp)
		return "", err
	}
	return alvo, trocar(tmp, alvo)
}

func (l *Loja) apagarArquivos(m Midia) {
	os.Remove(filepath.Join(l.raiz, filepath.FromSlash(m.Arquivo)))
	os.Remove(filepath.Join(l.raiz, "dados", "miniaturas", m.ID+".jpg"))
}

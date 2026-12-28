package main

import (
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

// Pedido é o que a IA, o comando ou a tela mandam para registrar uma entrega.
type Pedido struct {
	Jogo   string   `json:"jogo"`
	Versao string   `json:"versao"`
	Titulo string   `json:"titulo"`
	Itens  []string `json:"itens"`
	Midias []string `json:"midias"`
	Antes  string   `json:"antes"`
	Depois string   `json:"depois"`
	Status string   `json:"status"`
	Data   string   `json:"data"`
	Pasta  string   `json:"pasta"`
	Fonte  string   `json:"-"`
}

var reVersaoSo = regexp.MustCompile(`^\d+(\.\d+)*[A-Za-z0-9.+-]*$`)

func limparItens(itens []string) (r []string) {
	for _, i := range itens {
		if i = strings.TrimSpace(i); i != "" {
			r = append(r, i)
		}
	}
	return r
}

func juntarItens(a, b []string) []string {
	tem := map[string]bool{}
	for _, i := range a {
		tem[strings.ToLower(i)] = true
	}
	for _, i := range b {
		if !tem[strings.ToLower(i)] {
			a = append(a, i)
			tem[strings.ToLower(i)] = true
		}
	}
	return a
}

func lerData(s string) (time.Time, error) {
	if s == "" {
		return time.Now(), nil
	}
	for _, f := range []string{time.RFC3339, "2006-01-02T15:04", "2006-01-02 15:04", "2006-01-02", "02/01/2006"} {
		if t, err := time.ParseInLocation(f, s, time.Local); err == nil {
			return t, nil
		}
	}
	return time.Time{}, fmt.Errorf("data %q não entendida; use AAAA-MM-DD", s)
}

// registrar grava uma entrega e devolve o id e uma linha curta de resposta.
func (l *Loja) registrar(p Pedido) (string, string, error) {
	p.Jogo, p.Titulo, p.Versao = strings.TrimSpace(p.Jogo), strings.TrimSpace(p.Titulo), strings.TrimPrefix(strings.TrimSpace(p.Versao), "v")
	if p.Jogo == "" || p.Titulo == "" {
		return "", "", fmt.Errorf("faltou o jogo ou o título")
	}
	aviso := ""
	if p.Versao != "" && !reVersaoSo.MatchString(p.Versao) {
		aviso, p.Versao = " (versão ignorada: use só o número, como 1.2.0)", ""
	}
	if p.Pasta = strings.TrimSpace(p.Pasta); p.Pasta != "" {
		if st, err := os.Stat(p.Pasta); err != nil || !st.IsDir() || !filepath.IsAbs(p.Pasta) {
			return "", "", fmt.Errorf("pasta não encontrada: %s", p.Pasta)
		}
	}
	if p.Status == "" {
		p.Status = "entregue"
	}
	if p.Status != "entregue" && p.Status != "andamento" {
		return "", "", fmt.Errorf("status deve ser entregue ou andamento")
	}
	if (p.Antes == "") != (p.Depois == "") {
		return "", "", fmt.Errorf("para comparar, mande antes e depois juntos")
	}
	data, err := lerData(p.Data)
	if err != nil {
		return "", "", err
	}
	// Confere tudo antes de gravar qualquer coisa.
	var arquivos []string
	for _, a := range append(append([]string{}, p.Midias...), p.Antes, p.Depois) {
		if a = strings.TrimSpace(a); a == "" {
			continue
		}
		if st, err := os.Stat(a); err != nil || st.IsDir() {
			return "", "", fmt.Errorf("arquivo não encontrado: %s", a)
		}
		if tipoDe(a) == "" {
			return "", "", fmt.Errorf("formato não aceito: %s", filepath.Base(a))
		}
		arquivos = append(arquivos, a)
	}

	jogoID := ""
	if err := l.mudar(func(b *Banco) error {
		j := b.jogoExato(p.Jogo)
		if j != nil {
			jogoID = j.ID
			return semMudanca
		}
		j = b.criarJogo(p.Jogo)
		jogoID = j.ID
		aviso += " (jogo novo criado: " + j.Nome + ")"
		return nil
	}); err != nil {
		return "", "", err
	}

	var lote []*Midia
	for _, a := range arquivos {
		m, err := l.guardarArquivo(jogoID, a)
		if err != nil {
			for _, m := range lote {
				l.apagarArquivos(*m)
			}
			return "", "", err
		}
		lote = append(lote, m)
	}

	id := ""
	err = l.mudar(func(b *Banco) error {
		if j := b.jogo(jogoID); j != nil && p.Pasta != "" && !dentro(p.Pasta, b.Central) {
			if b.base(j).Repo == "" && j.Local == "" {
				j.Local = p.Pasta
			} else {
				j.ligarPasta(p.Pasta)
			}
		}
		e := b.daVersao(jogoID, p.Versao)
		if e == nil {
			e = &Entrega{ID: novoID(), Jogo: jogoID, Versao: p.Versao, Data: data}
			b.Entregas = append(b.Entregas, e)
		} else {
			aviso += " (completei a entrega que já existia)"
		}
		e.Titulo, e.Status, e.Fonte, e.Editada, e.Oculta = p.Titulo, p.Status, p.Fonte, true, false
		if p.Data != "" {
			e.Data = data
		}
		e.Itens = juntarItens(e.Itens, limparItens(p.Itens))
		id = e.ID
		for _, m := range lote {
			m.Entrega = e.ID
		}
		b.Midias = append(b.Midias, lote...)
		if p.Antes != "" {
			n := len(lote)
			lote[n-2].Composta, lote[n-1].Composta = false, false
			b.comparar(lote[n-2], lote[n-1], p.Titulo)
			parear(b, lote[:n-2])
		} else {
			parear(b, lote)
		}
		return nil
	})
	if err != nil {
		return "", "", err
	}
	v := ""
	if p.Versao != "" {
		v = " " + p.Versao
	}
	return id, "ok " + jogoID + v + aviso, nil
}

// resumo devolve poucas linhas, para a IA gastar pouco ao consultar.
func (l *Loja) resumo(jogo string, limite int) (string, error) {
	if limite <= 0 || limite > 50 {
		limite = 5
	}
	var s strings.Builder
	err := l.ler(func(b *Banco) {
		if jogo == "" {
			for _, j := range b.Jogos {
				if j.Arquivado {
					continue
				}
				u := b.ultimas(j.ID, 1)
				if len(u) == 0 {
					fmt.Fprintf(&s, "%s: sem entregas\n", j.Nome)
					continue
				}
				fmt.Fprintf(&s, "%s %s: %s\n", j.Nome, b.versaoAtual(j.ID), linhaEntrega(u[0]))
			}
			return
		}
		j := b.jogoExato(jogo)
		if j == nil {
			j = b.acharJogo(jogo)
		}
		if j == nil {
			s.WriteString("jogo não encontrado; chame sem jogo para ver a lista")
			return
		}
		fmt.Fprintf(&s, "%s %s\n", j.Nome, b.versaoAtual(j.ID))
		if j.Local != "" {
			fmt.Fprintf(&s, "código: %s (só neste computador)\n", j.Local)
		} else if x := b.base(j); x.Repo != "" && b.Central != "" {
			fmt.Fprintf(&s, "código: %s", filepath.Join(b.Central, "repos", nomeRepo(x.Repo), filepath.FromSlash(x.Sub)))
			if x.Ramo != "" {
				fmt.Fprintf(&s, " (mais novo em %s, PR %s)", x.Ramo, x.PR)
			}
			s.WriteString("\n")
		}
		if len(j.Copias) > 0 {
			s.WriteString("pastas que o usuário já tinha: " + strings.Join(j.Copias, "; ") + "\n")
		}
		for _, e := range b.ultimas(j.ID, limite) {
			s.WriteString(linhaEntrega(e) + "\n")
		}
	})
	return strings.TrimSpace(s.String()), err
}

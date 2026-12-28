package main

import (
	"sort"
	"strings"
)

func (b *Banco) ultimas(jogo string, n int) []*Entrega {
	var r []*Entrega
	for _, e := range b.Entregas {
		if e.Jogo == jogo && !e.Oculta {
			r = append(r, e)
		}
	}
	sort.SliceStable(r, func(i, k int) bool { return r[i].Data.After(r[k].Data) })
	if len(r) > n {
		r = r[:n]
	}
	return r
}

func (b *Banco) versaoAtual(jogo string) string {
	v := ""
	for _, e := range b.Entregas {
		if e.Jogo == jogo && !e.Oculta && (e.Status == "entregue" || e.NoPC) && e.Versao != "" && (v == "" || compararVersao(e.Versao, v) > 0) {
			v = e.Versao
		}
	}
	return v
}

// autor diz qual IA fez a entrega, pelo branch ou por quem registrou.
func (e *Entrega) autor() string {
	quem, _, _ := strings.Cut(e.Ramo, "/")
	if e.Ramo == "" {
		quem = e.Fonte
	}
	switch quem {
	case "claude":
		return "Claude"
	case "codex", "chatgpt":
		return "Codex"
	}
	return ""
}

// linhaEntrega resume uma entrega numa linha, para as IAs lerem.
func linhaEntrega(e *Entrega) string {
	s := e.Data.Local().Format("02/01") + " "
	if e.Versao != "" {
		s += e.Versao + " "
	}
	s += e.Titulo
	if a := e.autor(); a != "" {
		s += " (" + a + ")"
	}
	if e.Status == "andamento" {
		s += " [em andamento]"
	}
	return s
}

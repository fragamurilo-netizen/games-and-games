package main

import "sort"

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

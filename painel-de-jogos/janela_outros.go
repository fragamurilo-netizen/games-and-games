//go:build !windows

package main

import (
	"os/exec"
	"path/filepath"
)

func semJanela(*exec.Cmd)               {}
func abrirJanela(endereco string) error { return exec.Command("xdg-open", endereco).Start() }
func abrirPasta(caminho string) error   { return exec.Command("xdg-open", filepath.Dir(caminho)).Start() }
func criarAtalhos(string) error         { return nil }
func iniciarJogo(exe string) error {
	c := exec.Command(exe)
	c.Dir = filepath.Dir(exe)
	return c.Start()
}

package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"syscall"
)

func semJanela(c *exec.Cmd) { c.SysProcAttr = &syscall.SysProcAttr{HideWindow: true} }

// abrirJanela abre o painel numa janela própria do Edge ou do Chrome, sem abas.
func abrirJanela(endereco string) error {
	for _, v := range []string{"ProgramFiles(x86)", "ProgramFiles", "LOCALAPPDATA"} {
		for _, e := range []string{`Microsoft\Edge\Application\msedge.exe`, `Google\Chrome\Application\chrome.exe`} {
			p := filepath.Join(os.Getenv(v), e)
			if existe(p) {
				return exec.Command(p, "--app="+endereco, "--window-size=1400,900").Start()
			}
		}
	}
	return exec.Command("rundll32", "url.dll,FileProtocolHandler", endereco).Start()
}

func abrirPasta(caminho string) error {
	c := exec.Command("explorer")
	c.SysProcAttr = &syscall.SysProcAttr{CmdLine: `explorer /select,"` + caminho + `"`}
	return c.Start()
}

func iniciarJogo(exe string) error {
	c := exec.Command(exe)
	c.Dir = filepath.Dir(exe)
	return c.Start()
}

// criarAtalhos põe o painel na área de trabalho e no menu Iniciar.
func criarAtalhos(exe string) error {
	script := `$s=New-Object -ComObject WScript.Shell
foreach($p in @([Environment]::GetFolderPath('Desktop'),[Environment]::GetFolderPath('Programs'))){
$a=$s.CreateShortcut((Join-Path $p 'Painel de Jogos.lnk'));$a.TargetPath=$env:PAINEL_EXE;$a.WorkingDirectory=(Split-Path $env:PAINEL_EXE);$a.IconLocation=$env:PAINEL_EXE+',0';$a.Save()}`
	c := exec.Command("powershell", "-NoProfile", "-NonInteractive", "-Command", script)
	c.Env = append(os.Environ(), "PAINEL_EXE="+exe)
	semJanela(c)
	return c.Run()
}

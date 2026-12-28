// Painel de Jogos: app local para acompanhar entregas, imagens, vídeos e
// comparações dos jogos. Um programa só, sem instalar mais nada.
package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

const versaoPainel = "1.3.0"
const porta = 47821

var endereco = fmt.Sprintf("http://127.0.0.1:%d/", porta)

func pastaRaiz() string {
	if r := os.Getenv("PAINEL_DIR"); r != "" {
		if a, err := filepath.Abs(r); err == nil {
			return a
		}
		return r
	}
	exe, err := os.Executable()
	if err != nil {
		return "."
	}
	return filepath.Dir(exe)
}

const ajuda = `Painel de Jogos

  painel-cli add "Jogo" 1.2.0 "Título" --itens "mudança; outra" --midia foto.png --antes a.png --depois b.png
  painel-cli resumo [jogo]
  painel-cli central [pasta]              baixa e atualiza o código de todos os projetos
  painel-cli trabalho "Jogo" "assunto"    pasta nova a partir da versão mais recente
  painel-cli projeto "Nome" --repo dono/nome --sub pasta --pasta C:\\local --copia C:\\clone --apelido x --desc "..."
  painel-cli abrir | atualizar | conectar | desconectar | instalar
  painel-cli mcp <chatgpt|claude>

Use "-" no lugar da versão quando não houver.`

type varios []string

func (v *varios) String() string     { return strings.Join(*v, ", ") }
func (v *varios) Set(s string) error { *v = append(*v, s); return nil }

func main() {
	if err := rodar(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, "erro:", err)
		os.WriteFile(filepath.Join(pastaRaiz(), "erro.txt"), []byte(time.Now().Format(time.RFC3339)+" "+err.Error()+"\n"), 0o644)
		os.Exit(1)
	}
}

func rodar(args []string) error {
	cmd := "abrir"
	if len(args) > 0 {
		cmd, args = args[0], args[1:]
	}
	if cmd == "ajuda" || cmd == "-h" || cmd == "--help" {
		fmt.Println(ajuda)
		return nil
	}
	if cmd == "instalar" {
		return instalar()
	}
	l, err := abrirLoja(pastaRaiz())
	if err != nil {
		return err
	}
	switch cmd {
	case "abrir":
		if vivo() {
			return abrirJanela(endereco)
		}
		time.AfterFunc(150*time.Millisecond, func() { abrirJanela(endereco) })
		return servir(l, porta, false)
	case "servir":
		return servir(l, porta, true)
	case "mcp":
		fonte := "ia"
		if len(args) > 0 {
			fonte = args[0]
		}
		return l.mcp(os.Stdin, os.Stdout, fonte)
	case "central":
		dizer := func(t string) { fmt.Println(t) }
		if len(args) > 0 {
			err = l.criarCentral(args[0], dizer)
		} else {
			central := ""
			l.ler(func(b *Banco) { central = b.Central })
			if central == "" || !existe(central) {
				return errors.New("nenhuma central configurada; use: painel-cli central <pasta>")
			}
			err = l.atualizarCentral(true, dizer)
		}
		if err == nil {
			fmt.Println("central em dia")
		}
		return err
	case "trabalho":
		if len(args) < 2 {
			return errors.New("use: painel-cli trabalho \"Jogo\" \"assunto\"")
		}
		t, err := l.prepararTrabalho(args[0], strings.Join(args[1:], " "), "pc")
		if err == nil {
			fmt.Println(t)
		}
		return err
	case "projeto":
		return projeto(l, args)
	case "add":
		return adicionar(l, args)
	case "resumo":
		t, err := l.resumo(strings.Join(args, " "), 5)
		fmt.Println(t)
		return err
	case "atualizar":
		if err := l.vasculhar(&Pacotes{}); err != nil {
			return err
		}
		l.sincronizar()
		return l.ler(func(b *Banco) {
			for _, r := range b.Repos {
				if r.Erro != "" {
					fmt.Println(r.Nome+":", r.Erro)
				}
			}
			fmt.Printf("ok %d entregas, %d mídias\n", len(b.Entregas), len(b.Midias))
		})
	case "conectar", "desconectar":
		mostrarLigacoes(l.conectar(cmd == "conectar"))
		return nil
	}
	return errors.New("comando desconhecido\n\n" + ajuda)
}

func mostrarLigacoes(r []Ligacao) {
	for _, x := range r {
		t := "não encontrado neste computador"
		if x.Erro != "" {
			t = "erro: " + x.Erro
		} else if x.Ligado {
			t = "ligado"
		} else if x.Existe {
			t = "desligado"
		}
		fmt.Printf("%s: %s\n", x.Nome, t)
	}
}

func adicionar(l *Loja, args []string) error {
	var pos []string
	for len(args) > 0 && (!strings.HasPrefix(args[0], "-") || args[0] == "-") {
		pos, args = append(pos, args[0]), args[1:]
	}
	if len(pos) != 3 {
		return errors.New("use: painel-cli add \"Jogo\" versão \"Título\" [opções]")
	}
	f := flag.NewFlagSet("add", flag.ContinueOnError)
	var itens, midias varios
	p := Pedido{Jogo: pos[0], Versao: strings.TrimPrefix(pos[1], "-"), Titulo: pos[2]}
	f.Var(&itens, "itens", "mudanças separadas por ;")
	f.Var(&midias, "midia", "imagem ou vídeo (pode repetir)")
	f.StringVar(&p.Antes, "antes", "", "imagem de antes")
	f.StringVar(&p.Depois, "depois", "", "imagem de depois")
	f.StringVar(&p.Status, "status", "", "entregue ou andamento")
	f.StringVar(&p.Data, "data", "", "AAAA-MM-DD")
	f.StringVar(&p.Fonte, "fonte", "ia", "quem registrou")
	if err := f.Parse(args); err != nil {
		return err
	}
	for _, i := range itens {
		p.Itens = append(p.Itens, strings.Split(i, ";")...)
	}
	p.Midias = midias
	_, t, err := l.registrar(p)
	if err == nil {
		fmt.Println(t)
	}
	return err
}

func vivo() bool {
	c := http.Client{Timeout: time.Second}
	r, err := c.Get(endereco + "api/oi")
	if err != nil {
		return false
	}
	defer r.Body.Close()
	var v struct{ Painel string }
	return json.NewDecoder(io.LimitReader(r.Body, 1<<16)).Decode(&v) == nil && v.Painel != ""
}

func fecharAberto() {
	if !vivo() {
		return
	}
	r, _ := http.NewRequest("POST", endereco+"api/sair", bytes.NewReader([]byte("{}")))
	r.Header.Set("X-Painel", "1")
	if s, err := http.DefaultClient.Do(r); err == nil {
		s.Body.Close()
	}
	for i := 0; i < 30 && vivo(); i++ {
		time.Sleep(100 * time.Millisecond)
	}
}

// instalar copia o painel para a pasta do usuário, cria os atalhos e liga as
// IAs. Rodar de novo troca só os programas: os dados que já existem ficam.
func instalar() error {
	casa, err := os.UserHomeDir()
	if err != nil {
		return err
	}
	origem, destino := pastaRaiz(), filepath.Join(casa, "Painel de Jogos")
	if d := os.Getenv("PAINEL_DESTINO"); d != "" {
		destino = d
	}
	fecharAberto()
	ext := ""
	if runtime.GOOS == "windows" {
		ext = ".exe"
	}
	if filepath.Clean(origem) != filepath.Clean(destino) {
		if err := os.MkdirAll(destino, 0o755); err != nil {
			return err
		}
		for _, n := range []string{"Painel" + ext, "painel-cli" + ext, "LEIA-ME.txt"} {
			if err := trocarPrograma(filepath.Join(origem, n), filepath.Join(destino, n)); err != nil {
				return fmt.Errorf("%s: %w", n, err)
			}
		}
		if !existe(filepath.Join(destino, "dados", "painel.json")) {
			for _, d := range []string{"midia", "dados"} { // o banco vai por último
				if existe(filepath.Join(origem, d)) {
					if err := copiarPasta(filepath.Join(origem, d), filepath.Join(destino, d)); err != nil {
						return err
					}
				}
			}
			fmt.Println("dados copiados")
		} else {
			fmt.Println("os dados que já existiam foram mantidos")
		}
	}
	l, err := abrirLoja(destino)
	if err != nil {
		return err
	}
	if err := criarAtalhos(filepath.Join(destino, "Painel"+ext)); err != nil {
		fmt.Println("não consegui criar os atalhos:", err)
	}
	mostrarLigacoes(l.conectar(true))
	fmt.Println("instalado em", destino)
	return nil
}

func trocarPrograma(de, para string) error {
	if !existe(de) {
		return nil
	}
	// Uma IA pode estar com o painel-cli aberto. O Windows deixa mudar o nome de
	// um programa em uso, mas não deixa gravar por cima.
	// O nome muda a cada vez porque o velho pode ainda estar aberto.
	for _, padrao := range []string{para + "*.antigo", strings.TrimSuffix(para, ".exe") + "-*.antigo"} {
		antigos, _ := filepath.Glob(padrao)
		for _, a := range antigos {
			os.Remove(a)
		}
	}
	velho := para + "." + novoID() + ".antigo"
	if existe(para) {
		if err := os.Rename(para, velho); err != nil {
			return err
		}
	}
	if err := copiarArquivo(de, para); err != nil {
		os.Remove(para)
		os.Rename(velho, para)
		return err
	}
	os.Remove(velho)
	return nil
}

func copiarArquivo(de, para string) error {
	a, err := os.Open(de)
	if err != nil {
		return err
	}
	defer a.Close()
	b, err := os.OpenFile(para, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0o755)
	if err != nil {
		return err
	}
	_, err = io.Copy(b, a)
	if e := b.Close(); err == nil {
		err = e
	}
	if st, e := a.Stat(); err == nil && e == nil {
		os.Chtimes(para, st.ModTime(), st.ModTime())
	}
	return err
}

func copiarPasta(de, para string) error {
	return filepath.WalkDir(de, func(p string, d os.DirEntry, err error) error {
		if err != nil {
			return err
		}
		rel, err := filepath.Rel(de, p)
		if err != nil {
			return err
		}
		if d.IsDir() {
			return os.MkdirAll(filepath.Join(para, rel), 0o755)
		}
		return copiarArquivo(p, filepath.Join(para, rel))
	})
}

// projeto cria ou ajusta um projeto. Só muda o que foi informado.
func projeto(l *Loja, args []string) error {
	if len(args) == 0 || strings.HasPrefix(args[0], "-") {
		return errors.New("use: painel-cli projeto \"Nome\" [opções]")
	}
	f := flag.NewFlagSet("projeto", flag.ContinueOnError)
	var apelidos, copias varios
	repo, sub := f.String("repo", "", "dono/repositório"), f.String("sub", "", "pasta dentro do repositório")
	pasta, desc := f.String("pasta", "", "pasta de projeto fora do GitHub"), f.String("desc", "", "descrição")
	f.Var(&apelidos, "apelido", "outro nome (pode repetir)")
	f.Var(&copias, "copia", "pasta que você já tem de um projeto do GitHub (pode repetir)")
	if err := f.Parse(args[1:]); err != nil {
		return err
	}
	if *repo != "" && !reRepo.MatchString(*repo) {
		return errors.New("o repositório deve ser dono/nome")
	}
	if *pasta != "" && !existe(*pasta) {
		return fmt.Errorf("pasta não encontrada: %s", *pasta)
	}
	for _, c := range copias {
		if !existe(c) {
			return fmt.Errorf("pasta não encontrada: %s", c)
		}
	}
	return l.mudar(func(b *Banco) error {
		j := b.jogoExato(args[0])
		if j == nil {
			j = b.criarJogo(args[0])
		}
		for _, a := range apelidos {
			if b.jogoExato(a) == nil {
				j.Apelidos = append(j.Apelidos, a)
			}
		}
		for _, c := range copias {
			j.ligarPasta(c)
		}
		if *desc != "" {
			j.Desc = *desc
		}
		if *pasta != "" {
			j.Local = *pasta
		}
		if *sub != "" {
			j.Sub = *sub
		}
		if *repo != "" {
			j.Repo = *repo
			tem := false
			for _, r := range b.Repos {
				tem = tem || r.Nome == *repo
			}
			if !tem {
				b.Repos = append(b.Repos, &Repo{Nome: *repo, JogoPadrao: j.ID})
			}
		}
		fmt.Println("ok", j.ID)
		return nil
	})
}

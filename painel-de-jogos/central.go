package main

import (
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"time"
)

// A central é uma pasta só, no computador do dono, com o código de todos os
// projetos. Serve ao Codex e ao Claude ao mesmo tempo:
//
//	repos/<repositório>   cópia sempre atual; o painel só avança, nunca desfaz
//	trabalho/<tarefa>     uma cópia por tarefa, para uma IA não pisar na outra
//
// Quem mantém tudo em dia é o git, sem IA.

const guiaCentral = `# Central de projetos

Pasta única do dono para trabalhar com o Codex e o Claude. O Painel de Jogos a mantém em dia.

Onde está cada projeto: PROJETOS.md.

1. Comece com a ferramenta ` + "`preparar_trabalho`" + ` (painel-jogos). Ela busca o GitHub, escolhe a versão mais nova
   do projeto, mesmo que esteja num PR aberto, e cria uma pasta só para a sua tarefa em ` + "`trabalho/`" + `.
   Sem a ferramenta: ` + "`painel-cli trabalho \"Podium\" \"assunto\"`" + `.
2. Edite só na pasta que ela devolveu. ` + "`repos/`" + ` é para consulta: não edite nem troque o branch lá.
3. Leia o AGENTS.md do repositório antes de mexer.
4. Ao terminar, faça commit, envie o branch e abra o PR com o título ` + "`Projeto X.Y.Z: o que mudou`" + `.
   É assim que a outra IA enxerga o que você fez. Trabalho sem envio só existe neste computador.
5. Não apague pastas de ` + "`trabalho/`" + ` que não são suas.
`

func git(limite time.Duration, pasta string, args ...string) (string, error) {
	ctx, fim := context.WithTimeout(context.Background(), limite)
	defer fim()
	c := exec.CommandContext(ctx, "git", args...)
	c.Dir = pasta
	c.Env = append(os.Environ(), "GIT_TERMINAL_PROMPT=0", "GCM_INTERACTIVE=never")
	semJanela(c)
	s, err := c.CombinedOutput()
	t := strings.TrimSpace(string(s))
	if err != nil {
		if errors.Is(err, exec.ErrNotFound) {
			return "", errors.New("o git não está instalado neste computador")
		}
		linhas := strings.Split(t, "\n")
		return t, fmt.Errorf("git %s: %s", args[0], encurtar(linhas[len(linhas)-1], 200))
	}
	return t, nil
}

func nomeRepo(repo string) string { return repo[strings.LastIndex(repo, "/")+1:] }

func (l *Loja) travarCentral(central string) (func(), error) {
	t := filepath.Join(central, ".painel-trava")
	limite := time.Now().Add(90 * time.Second)
	for {
		f, err := os.OpenFile(t, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0o644)
		if err == nil {
			f.Close()
			return func() { os.Remove(t) }, nil
		}
		if st, e := os.Stat(t); e == nil && time.Since(st.ModTime()) > time.Hour {
			os.Remove(t)
			continue
		}
		if time.Now().After(limite) {
			return nil, errors.New("a central está sendo atualizada agora; tente de novo em um minuto")
		}
		time.Sleep(200 * time.Millisecond)
	}
}

// criarCentral prepara a pasta e baixa o que faltar.
func (l *Loja) criarCentral(pasta string, dizer func(string)) error {
	pasta, err := filepath.Abs(pasta)
	if err != nil {
		return err
	}
	for _, d := range []string{"repos", "trabalho"} {
		if err := os.MkdirAll(filepath.Join(pasta, d), 0o755); err != nil {
			return err
		}
	}
	for nome, texto := range map[string]string{"AGENTS.md": guiaCentral, "CLAUDE.md": "@AGENTS.md\n"} {
		if p := filepath.Join(pasta, nome); !existe(p) {
			if err := os.WriteFile(p, []byte(texto), 0o644); err != nil {
				return err
			}
		}
	}
	if err := l.mudar(func(b *Banco) error { b.Central = pasta; return nil }); err != nil {
		return err
	}
	return l.atualizarCentral(true, dizer)
}

func (l *Loja) atualizarCentral(baixar bool, dizer func(string)) error {
	central := ""
	var repos []string
	l.ler(func(b *Banco) {
		central = b.Central
		for _, r := range b.Repos {
			repos = append(repos, r.Nome)
		}
	})
	if central == "" || !existe(central) {
		return nil
	}
	soltar, err := l.travarCentral(central)
	if err != nil {
		return err
	}
	defer soltar()
	var falhas []error
	for _, r := range repos {
		dir := filepath.Join(central, "repos", nomeRepo(r))
		if !existe(dir) {
			if !baixar {
				continue
			}
			dizer("baixando " + r)
			// Baixa numa pasta provisória: uma queda no meio não deixa cópia pela metade.
			tmp := dir + ".baixando"
			os.RemoveAll(tmp)
			if _, err := git(3*time.Hour, central, "-c", "core.longpaths=true", "clone", "--filter=blob:none", "-c", "core.longpaths=true", "https://github.com/"+r+".git", tmp); err != nil {
				falhas = append(falhas, fmt.Errorf("%s: %w", r, err))
				continue
			}
			if err := trocar(tmp, dir); err != nil {
				falhas = append(falhas, err)
				continue
			}
			dizer("ok " + r)
			continue
		}
		if err := avancar(dir); err != nil {
			falhas = append(falhas, fmt.Errorf("%s: %w", r, err))
		}
	}
	l.escreverIndice(central)
	return errors.Join(falhas...)
}

// escreverIndice mantém PROJETOS.md: onde está a versão mais nova de cada um.
func (l *Loja) escreverIndice(central string) {
	var s strings.Builder
	s.WriteString("# Projetos\n\nFeito pelo Painel de Jogos; não edite. Para trabalhar, use a ferramenta `preparar_trabalho`.\n\n")
	l.ler(func(b *Banco) {
		for _, j := range b.Jogos {
			if j.Arquivado {
				continue
			}
			x := b.base(j)
			versao := b.versaoAtual(j.ID)
			if x.Ramo != "" && j.Local == "" {
				versao = x.Versao
			}
			onde := "sem código registrado"
			switch {
			case j.Local != "":
				onde = "`" + j.Local + "` (só neste computador)"
			case x.Repo != "":
				onde = "`repos/" + strings.TrimSuffix(nomeRepo(x.Repo)+"/"+x.Sub, "/") + "`"
				if x.Ramo != "" {
					onde += ", versão mais nova no branch `" + x.Ramo + "` (PR " + x.PR + ")"
				}
			}
			fmt.Fprintf(&s, "- **%s** %s: %s\n", j.Nome, versao, onde)
			for _, c := range j.Copias {
				s.WriteString("  - pasta que já existia: `" + c + "`\n")
			}
			if u := b.ultimas(j.ID, 1); len(u) > 0 {
				s.WriteString("  - última: " + linhaEntrega(u[0]) + "\n")
			}
		}
	})
	p := filepath.Join(central, "PROJETOS.md")
	if d, _ := os.ReadFile(p); string(d) != s.String() {
		os.WriteFile(p, []byte(s.String()), 0o644)
	}
}

// linhaPrincipal é o branch padrão do GitHub, a não ser que ele tenha ficado
// para trás: a main vale quando tem mais commits só dela do que ele tem.
func linhaPrincipal(dir string) (string, error) {
	padrao, err := git(time.Minute, dir, "symbolic-ref", "--short", "refs/remotes/origin/HEAD")
	if err != nil {
		return "", err
	}
	if s, err := git(5*time.Minute, dir, "rev-list", "--left-right", "--count", padrao+"...refs/remotes/origin/main"); err == nil {
		var dele, daMain int
		if fmt.Sscan(s, &dele, &daMain); daMain > dele {
			return "origin/main", nil
		}
	}
	return padrao, nil
}

// avancar busca o GitHub e leva a cópia até a versão atual, se ninguém mexeu nela.
func avancar(dir string) error {
	if _, err := git(20*time.Minute, dir, "fetch", "--prune", "origin"); err != nil {
		return err
	}
	principal, err := linhaPrincipal(dir)
	if err != nil {
		return err
	}
	if sujo, err := git(5*time.Minute, dir, "status", "--porcelain", "--untracked-files=no"); err != nil || sujo != "" {
		return err
	}
	ramo := strings.TrimPrefix(principal, "origin/")
	if atual, _ := git(time.Minute, dir, "branch", "--show-current"); atual != ramo {
		// Só sai do branch padrão do GitHub, onde o clone começa, e nunca de um que alguém escolheu.
		if padrao, _ := git(time.Minute, dir, "symbolic-ref", "--short", "refs/remotes/origin/HEAD"); "origin/"+atual != padrao {
			return nil
		}
		if _, err := git(30*time.Minute, dir, "checkout", ramo); err != nil {
			return err
		}
	}
	_, err = git(30*time.Minute, dir, "merge", "--ff-only", principal)
	return err
}

// Base é de onde um trabalho novo deve partir.
type Base struct {
	Repo, Sub, Ramo, Versao string
	PR                      string // preenchido quando a versão mais nova ainda não foi juntada
	Rascunhos               []string
}

// base escolhe a versão mais nova do projeto. PR aberto com versão maior que a
// da linha principal ganha dela. Rascunho só conta se a versão já foi entregue no
// computador; os outros são citados.
func (b *Banco) base(j *Jogo) Base {
	r := Base{Repo: j.Repo, Sub: j.Sub}
	var melhor *Entrega
	for _, e := range b.ultimas(j.ID, 1<<30) {
		repo, numero, ok := strings.Cut(e.PR, "#")
		if !ok {
			continue
		}
		if r.Repo == "" {
			r.Repo = repo
		}
		if repo != r.Repo {
			continue
		}
		if e.Rascunho && e.Status == "andamento" && !e.NoPC {
			if time.Since(e.Data) < 14*24*time.Hour {
				r.Rascunhos = append(r.Rascunhos, "#"+numero+" "+e.Ramo)
			}
			continue
		}
		if e.Versao == "" {
			continue
		}
		if melhor == nil || compararVersao(e.Versao, melhor.Versao) > 0 || compararVersao(e.Versao, melhor.Versao) == 0 && e.Status == "entregue" && melhor.Status != "entregue" {
			melhor = e
		}
	}
	if melhor != nil {
		r.Versao = melhor.Versao
		if melhor.Status == "andamento" && melhor.Ramo != "" {
			r.Ramo = melhor.Ramo
			r.PR = melhor.PR[strings.Index(melhor.PR, "#"):]
		}
	}
	return r
}

// prepararTrabalho busca a versão mais nova e abre uma pasta só para a tarefa.
func (l *Loja) prepararTrabalho(projeto, assunto, fonte string) (string, error) {
	var base Base
	central, nome, id, local, versao, recentes := "", "", "", "", "", ""
	enviados := map[string]bool{}
	var copias []string
	l.ler(func(b *Banco) {
		for _, e := range b.Entregas {
			enviados[e.Ramo] = true
		}
		central = b.Central
		j := b.jogoExato(projeto)
		if j == nil {
			j = b.acharJogo(projeto)
		}
		if j != nil {
			nome, id, base, local, versao = j.Nome, j.ID, b.base(j), j.Local, b.versaoAtual(j.ID)
			copias = append(copias, j.Copias...)
			for _, e := range b.ultimas(j.ID, 3) {
				recentes += "\n- " + linhaEntrega(e)
			}
			if recentes != "" {
				recentes = "\núltimas entregas:" + recentes
			}
		}
	})
	if nome == "" {
		return "", errors.New("projeto não encontrado; veja a lista com resumo_jogos")
	}
	if local != "" {
		r, err := trabalhoLocal(nome, versao, local)
		if err != nil {
			return "", err
		}
		return r + recentes, nil
	}
	if central == "" {
		return "", errors.New("a central ainda não foi criada; rode painel-cli central <pasta>")
	}
	if base.Repo == "" {
		return "", fmt.Errorf("%s ainda não tem repositório no painel", nome)
	}
	repo := filepath.Join(central, "repos", nomeRepo(base.Repo))
	if !existe(repo) {
		return "", fmt.Errorf("%s ainda não foi baixado; rode painel-cli central", base.Repo)
	}
	soltar, err := l.travarCentral(central)
	if err != nil {
		return "", err
	}
	defer soltar()
	aviso := ""
	if err := avancar(repo); err != nil {
		aviso = "\naviso: não consegui buscar o GitHub agora (" + err.Error() + "); usei a última cópia"
	}
	origem := ""
	if base.Ramo != "" {
		if _, err := git(time.Minute, repo, "rev-parse", "--verify", "--quiet", "refs/remotes/origin/"+base.Ramo); err == nil {
			origem = "origin/" + base.Ramo
		}
	}
	if origem == "" {
		base.PR = ""
		if origem, err = linhaPrincipal(repo); err != nil {
			return "", err
		}
	}
	a := []rune(apelido(assunto))
	if len(a) > 30 {
		a = a[:30]
	}
	tarefa := strings.Trim(id+"-"+string(a), "-") + "-" + novoID()[:4]
	if fonte = apelido(fonte); fonte == "" || fonte == "ia" {
		fonte = "pc"
	} else if fonte == "chatgpt" {
		fonte = "codex"
	}
	ramo, pasta := fonte+"/"+tarefa, filepath.Join(central, "trabalho", tarefa)
	outros := naoEnviados(repo, id, enviados)
	if _, err := git(40*time.Minute, repo, "worktree", "add", "--no-track", "-b", ramo, pasta, origem); err != nil {
		return "", err
	}
	alvo := pasta
	if base.Sub != "" && existe(filepath.Join(pasta, filepath.FromSlash(base.Sub))) {
		alvo = filepath.Join(pasta, filepath.FromSlash(base.Sub))
	}
	r := fmt.Sprintf("%s %s\npasta: %s\nbranch: %s (saiu de %s)", nome, base.Versao, alvo, ramo, origem)
	if base.PR != "" {
		r += "\na versão mais nova está no PR " + base.PR + ", ainda aberto; aponte o seu PR para esse branch"
	}
	if len(base.Rascunhos) > 0 {
		r += "\nrascunhos em andamento: " + strings.Join(base.Rascunhos, ", ")
	}
	return r + recentes + outros + textoCopias(copias) + aviso, nil
}

// dentro diz se p fica em pasta.
func dentro(p, pasta string) bool {
	if pasta == "" {
		return false
	}
	r, err := filepath.Rel(pasta, p)
	return err == nil && r != ".." && !strings.HasPrefix(r, ".."+string(filepath.Separator))
}

// ligarPasta acrescenta uma pasta que o dono já tem, sem repetir.
func (j *Jogo) ligarPasta(p string) {
	p = filepath.Clean(p)
	for _, c := range append([]string{j.Local}, j.Copias...) {
		if strings.EqualFold(c, p) {
			return
		}
	}
	j.Copias = append(j.Copias, p)
}

// situacao descreve uma pasta do dono sem mexer nela: branch, commits que o GitHub
// não tem e arquivos mudados.
func situacao(pasta string) string {
	if !existe(pasta) {
		return "pasta não encontrada"
	}
	ramo, err := git(20*time.Second, pasta, "rev-parse", "--abbrev-ref", "HEAD")
	if err != nil {
		return "sem histórico do git"
	}
	r := []string{"branch " + ramo}
	if n, err := git(30*time.Second, pasta, "rev-list", "--count", "HEAD", "--not", "--remotes"); err == nil && n != "0" {
		r = append(r, "commits não enviados: "+n)
	}
	// Sem travas opcionais, para não atrapalhar quem estiver usando a pasta.
	if s, err := git(45*time.Second, pasta, "--no-optional-locks", "status", "--porcelain", "--", "."); err == nil && s != "" {
		r = append(r, fmt.Sprintf("arquivos mudados: %d", strings.Count(s, "\n")+1))
	}
	return strings.Join(r, ", ")
}

func situacoes(pastas []string) map[string]string {
	r := map[string]string{}
	var mu sync.Mutex
	var g sync.WaitGroup
	vez := make(chan struct{}, 3)
	for _, p := range pastas {
		g.Add(1)
		go func() {
			defer g.Done()
			vez <- struct{}{}
			s := situacao(p)
			<-vez
			mu.Lock()
			r[p] = s
			mu.Unlock()
		}()
	}
	g.Wait()
	return r
}

func textoCopias(pastas []string) string {
	if len(pastas) == 0 {
		return ""
	}
	s, r := situacoes(pastas), "\npastas que o usuário já tinha (podem ter trabalho que falta aqui; consulte e não altere sem pedido):"
	for _, p := range pastas {
		r += "\n- " + p + ": " + s[p]
	}
	return r
}

// naoEnviados cita as cópias do mesmo projeto com trabalho que o GitHub ainda não
// tem: é o que uma IA não teria como saber da outra.
func naoEnviados(repo, id string, enviados map[string]bool) string {
	s, err := git(time.Minute, repo, "worktree", "list", "--porcelain")
	if err != nil {
		return ""
	}
	type copia struct {
		pasta, ramo string
		data        time.Time
	}
	var copias []copia
	for _, bloco := range strings.Split(strings.ReplaceAll(s, "\r", ""), "\n\n") {
		var c copia
		for _, linha := range strings.Split(bloco, "\n") {
			if v, ok := strings.CutPrefix(linha, "worktree "); ok {
				c.pasta = filepath.FromSlash(v)
			} else if v, ok := strings.CutPrefix(linha, "branch refs/heads/"); ok {
				c.ramo = v
			}
		}
		_, tarefa, _ := strings.Cut(c.ramo, "/")
		st, err := os.Stat(c.pasta)
		if !strings.HasPrefix(tarefa, id+"-") || err != nil {
			continue
		}
		c.data = st.ModTime()
		copias = append(copias, c)
	}
	sort.Slice(copias, func(i, k int) bool { return copias[i].data.After(copias[k].data) })
	r := ""
	for _, c := range copias[:min(4, len(copias))] {
		novos, _ := git(time.Minute, c.pasta, "rev-list", "--count", "HEAD", "--not", "--remotes")
		sujo, _ := git(time.Minute, c.pasta, "status", "--porcelain")
		// Depois de juntado, o branch some do GitHub, mas o PR dele fica no painel.
		if novos != "0" && novos != "" && !enviados[c.ramo] || sujo != "" {
			r += "\n- " + c.ramo + ": " + c.pasta
		}
	}
	if r != "" {
		r = "\ntrabalho ainda não enviado neste computador (consulte, não edite):" + r
	}
	return r
}

// trabalhoLocal vale para projeto sem GitHub: a versão mais nova é a própria
// pasta, com o que ainda não tem commit, então não se faz outra cópia.
func trabalhoLocal(nome, versao, pasta string) (string, error) {
	if !existe(pasta) {
		return "", fmt.Errorf("a pasta de %s não foi encontrada: %s", nome, pasta)
	}
	r := fmt.Sprintf("%s %s\npasta: %s\neste projeto só existe neste computador", nome, versao, pasta)
	if existe(filepath.Join(pasta, ".git")) {
		r += "\nos arquivos sem commit fazem parte da versão atual: não use reset, clean, stash nem checkout, e só faça commit do que você mudou"
	} else {
		r += ", sem histórico: guarde uma cópia do arquivo antes de mudar"
	}
	var guias []string
	for _, g := range []string{"COMECE_AQUI.md", "AGENTS.md", "HANDOFF.md", "LEIA-ME.md"} {
		if existe(filepath.Join(pasta, g)) {
			guias = append(guias, g)
		}
	}
	if len(guias) > 0 {
		r += "\nantes de mexer, leia e siga: " + strings.Join(guias[:min(2, len(guias))], " e ")
	}
	return r, nil
}

// lerLocais transforma os commits e as versões dos projetos locais em entregas,
// uma por dia de commits. Não usa internet nem IA.
func (l *Loja) lerLocais() ([]Pacote, error) {
	var jogos []Jogo
	l.ler(func(b *Banco) {
		for _, j := range b.Jogos {
			if j.Local != "" {
				jogos = append(jogos, *j)
			}
		}
	})
	var pacotes []Pacote
	for _, j := range jogos {
		if !existe(filepath.Join(j.Local, ".git")) {
			itens, _ := os.ReadDir(j.Local)
			for _, i := range itens {
				ext := strings.ToLower(filepath.Ext(i.Name()))
				if !i.IsDir() && ext != ".zip" {
					continue
				}
				v := acharVersao(strings.TrimSuffix(i.Name(), ".zip") + " ")
				st, err := i.Info()
				if v == "" || (&Banco{Jogos: []*Jogo{&j}}).acharJogo(i.Name()) == nil || err != nil {
					continue
				}
				x := Pacote{ID: idDoCaminho(filepath.Join(j.Local, i.Name())), Jogo: j.ID, Versao: v, Nome: i.Name(), Tipo: "zip", Tam: st.Size(), Data: st.ModTime(), caminho: filepath.Join(j.Local, i.Name())}
				if i.IsDir() {
					x.Tipo, x.Tam = "pasta", 0
				}
				pacotes = append(pacotes, x)
			}
			continue
		}
		s, err := git(2*time.Minute, j.Local, "log", "--no-merges", "--since=120 days ago", "--max-count=4000", "--format=%cI%x09%s")
		if err != nil || s == "" {
			continue
		}
		type dia struct {
			data    time.Time
			titulos []string
			total   int
		}
		var dias []*dia
		for _, linha := range strings.Split(s, "\n") {
			quando, titulo, _ := strings.Cut(linha, "\t")
			t, err := time.Parse(time.RFC3339, quando)
			if err != nil {
				continue
			}
			t = t.Local()
			if n := len(dias); n == 0 || dias[n-1].data.Format("2006-01-02") != t.Format("2006-01-02") {
				dias = append(dias, &dia{data: t})
			}
			d := dias[len(dias)-1]
			d.total++
			if len(d.titulos) < 7 {
				d.titulos = juntarItens(d.titulos, []string{encurtar(titulo, 170)})
			}
		}
		if err := l.mudar(func(b *Banco) error {
			mudou := false
			for _, d := range dias {
				ref := "local:" + j.ID + "#" + d.data.Format("2006-01-02")
				var e *Entrega
				for _, x := range b.Entregas {
					if x.PR == ref {
						e = x
					}
				}
				if e == nil {
					e = &Entrega{ID: novoID(), Jogo: j.ID, PR: ref, Fonte: "local", Status: "entregue"}
					b.Entregas = append(b.Entregas, e)
				} else if e.Editada || e.Data.Equal(d.data) {
					continue
				}
				e.Titulo, e.Itens, e.Data, e.Versao = d.titulos[0], append([]string{}, d.titulos[1:]...), d.data, acharVersao(d.titulos[0])
				if d.total > len(d.titulos) {
					e.Itens = append(e.Itens, fmt.Sprintf("e mais %d mudanças no dia", d.total-len(d.titulos)))
				}
				mudou = true
			}
			if !mudou {
				return semMudanca
			}
			return nil
		}); err != nil {
			return pacotes, err
		}
	}
	return pacotes, nil
}

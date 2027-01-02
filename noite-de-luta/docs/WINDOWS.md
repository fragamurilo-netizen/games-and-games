# CagePulse MMA no Windows 10 e 11

## Jogar a edição Windows x64

Extraia o ZIP completo. Abra **CagePulse.exe** e deixe **CagePulse.pck** na mesma pasta. A prévia é portátil e não tem assinatura digital. Consulte o [guia do jogador](LEIA-ME-PC.txt) para ver os atalhos e o local dos saves.

Use **F1** para consultar os controles e **F11** ou **Alt + Enter** para alternar entre janela e tela cheia. Em **Opções → Computador**, escolha a escala da interface e o limite de quadros. **F2** abre as opções. Na carreira, use **1** a **5** para trocar de área, **I** para abrir a caixa de entrada e **Ctrl + F** para pesquisar. As preferências da janela ficam em `janela.cfg`, junto dos saves do usuário. A janela inicial é de 1280 × 720 quando a área de trabalho comporta esse tamanho.

Nos editores, **Ctrl + F** foca a busca de elencos. Pesquise por nome, sobrenome ou equipe em qualquer ordem e pressione **Enter** para abrir o destaque. No estúdio do atleta, **Q** e **E** trocam de seção e **V** troca a câmera. **Ctrl + Z** alterna entre o original e o rascunho quando o foco está fora de um campo de texto. **Ctrl + S** abre a revisão antes de confirmar as alterações ou salva as anotações da ficha.

## Gerar o ZIP

Com o Godot 4.7.2 e os modelos de exportação correspondentes instalados, execute os comandos na pasta `noite-de-luta`. O script usa somente a biblioteca padrão do Python 3 e grava o ZIP em `build/windows`.

```powershell
godot --headless --import
godot --audio-driver Dummy --path . --script res://tools/assar_elenco.gd -- --pc
python tools/export_windows.py
```

A segunda linha é opcional. Ela abre uma janela e deixa prontas em `data/elenco3d` as imagens 3D dos atletas do topo de cada categoria, para os cartazes da carreira abrirem sem montar os corpos. A seleção da luta rápida usa só as fotos. A edição de PC mostra a luta só em 3D.

Se o editor ficar fora do PATH, indique seu caminho no argumento `--godot`. Pelo editor, o preset **Windows Desktop** também gera os arquivos `.exe` e `.pck`. O recurso `cage_pc` ativa os controles do PC só nessa exportação. Para testar pelo código, use `godot -- --pc`.

## Interface do PC

As telas específicas do PC em `scripts/ui/pc/` usam o roteamento do `UIManager`. O menu, as opções, a criação da carreira, o painel de cada papel, o elenco, os eventos e as mensagens usam layouts de desktop. As demais áreas aproveitam os formulários compartilhados, o tema e a navegação superior do PC. A modalidade portátil usa os mesmos dados das carreiras locais do Godot.

Para testar as duas carreiras e os controles com um perfil de usuário isolado, execute `godot --audio-driver Dummy --script res://tools/pc_test.gd -- --pc`. Acrescente `--out=PASTA` com o caminho de uma pasta existente para gravar as capturas. O teste cria carreiras temporárias e modifica o arquivo de preferências da janela desse perfil.

## Kit de desenvolvimento

O projeto fica na pasta `noite-de-luta` do repositório games-and-games. O assistente de desenvolvimento usa o branch `codex/ndl-197-luz`. Feche o Godot depois de salvar as cenas e use o PowerShell com sua conta comum.

### Primeira vez

Se recebeu o kit de desenvolvimento em ZIP, confira a origem e abra **Propriedades** do ZIP. Marque **Desbloquear** se aparecer essa opção, extraia os arquivos e abra **Iniciar.cmd**. Para receber o código em outro dia, use **Atualizar.cmd**.

### Pelo PowerShell

1. Salve [preparar_windows.ps1](../tools/preparar_windows.ps1). Se já tem um clone, abra o terminal na pasta desse repositório ou em `noite-de-luta`.
2. Confira o conteúdo do arquivo. Se o Windows marcou o download como externo e você confia na origem, abra **Propriedades**, marque **Desbloquear** e aplique. Mantenha a política de segurança do computador.
3. Com o script em Downloads, execute o comando abaixo.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "$HOME\Downloads\preparar_windows.ps1"
```

O assistente procura a cópia local. Para indicar outra pasta, acrescente `-Pasta "D:\Jogos\games-and-games"` ao comando. Sem clone, ele oferece criar um em `$HOME\source\games-and-games`. A nova cópia baixa o projeto e os arquivos de teste, com a maior parte das imagens históricas e dos lançamentos fora da seleção. Use o navegador para autorizar a conta do GitHub quando o Git solicitar.

## Editor e Codex

- Autorize cada instalação que precisar. O assistente usa o [Git para Windows](https://git-scm.com/downloads/win), o [Godot 4.7.2 portátil](https://github.com/godotengine/godot/releases/tag/4.7.2-stable) com conferência SHA-256 e o [Codex pela Microsoft Store](https://developers.openai.com/codex/app/windows/). Se faltar o WinGet, atualize o [Instalador de Aplicativo da Microsoft](https://learn.microsoft.com/windows/package-manager/winget/).
- Se já tem o editor fora do PATH, acrescente `-Godot "D:\Godot\Godot_v4.7.2-stable_win64.exe"`. Na primeira abertura, aguarde a importação e pressione **F5** para jogar.
- Abra o Codex no menu Iniciar (a loja também pode exibi-lo como ChatGPT), faça login e escolha a pasta `noite-de-luta` mostrada pelo assistente. Ela contém `project.godot` e as instruções do jogo em `AGENTS.md`.

## Testar uma luta

Depois de abrir o projeto uma vez, salve as alterações e feche o editor. Use **Previa.cmd** no kit ou em `noite-de-luta\tools`. O atalho usa o código do PC em modo offline. Para uma pasta personalizada, rode `.\tools\preparar_windows.ps1 -Offline -Previa` em `noite-de-luta`. Para selecionar o editor, acrescente `-Godot` e o caminho do executável.

| Tecla | Ação |
| --- | --- |
| **1** a **4** | Escolher câmera |
| **0** | Voltar à câmera automática |
| **Espaço** | Pausar ou retomar |
| **R** | Repetir a sequência |
| **N** | Trocar a dupla |
| **Esc** | Sair |

A prévia encena lances com atletas fictícios sem abrir sua carreira. Para testar uma partida de gestão, use **F5** no editor. Os atalhos usam a política RemoteSigned apenas durante a execução. Se sua organização bloqueia scripts, abra o projeto pelo Godot com uma cópia já sincronizada.

## Retomar no PC

Na pasta `noite-de-luta`, execute `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\preparar_windows.ps1`. A política vale só para esse processo. Use `-SoSincronizar` para receber somente o código ou `-Offline` para abrir a cópia local com as ferramentas já instaladas.

Se faltar o projeto em um clone com pastas selecionadas, inclua a pasta completa com `git sparse-checkout add noite-de-luta` na raiz do repositório. O assistente pede confirmação antes de trocar de branch. Alterações pendentes suspendem a atualização. Se houver commits divergentes, revise o histórico com o Codex.

O GitHub compartilha commits enviados. Antes de mudar de computador, confira `git status`, revise as diferenças e envie pelo Codex os commits que quiser compartilhar. Os saves continuam no computador.

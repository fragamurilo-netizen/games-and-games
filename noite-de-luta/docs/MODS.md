# Pacotes do CagePulse

## Instalar no aparelho

O jogo pessoal abre no mundo real. Em **Opções → Mundo** a escolha vale para o Editor e a criação de carreiras. Cada save conserva a própria seleção. O menu do mundo fictício troca as capas e as identidades das organizações.

Em **Opções → Mods**, escolha **Baixar Mundo Real**. O jogo baixa 18 arquivos, verifica cada arquivo antes de gravar e registra o pacote quando a coleção está completa. Se a conexão cair, toque novamente para retomar pelos arquivos que faltam. A instalação continua ao sair da tela enquanto o jogo estiver aberto.

Para instalar sem internet, escolha **Instalar pacote .cpmod** e abra o arquivo da versão. Em ambos os casos, reabra o jogo depois da instalação. **Desativar pacote** volta a usar os dados incluídos no aplicativo após uma nova abertura. Instalar um pacote preserva a escolha de mundo em Opções.

**Opções → Elenco e fotos → Importar elenco** aceita também o arquivo JSON editável do elenco. A importação local tem prioridade para a próxima carreira. Fotos escolhidas e alterações do Editor são armazenadas separadamente. O pacote não transfere saves, fotos do jogador ou código executável.

## Manutenção

A lista de arquivos, a revisão do repositório e os SHA-256 ficam em `data/mods/mundo_real.json`. Para nova distribuição, publique a revisão dos dados e execute na pasta do jogo com o mesmo conteúdo no disco e no Git.

```sh
python3 tools/world_pack.py cea64c8 /tmp/Mundo-Real.cpmod
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --script res://tools/world_mod_test.gd -- --file=/tmp/Mundo-Real.cpmod
godot --headless --script res://tools/world_mod_test.gd -- --reload
```

Para conferir o download, use outro perfil temporário e substitua o argumento de arquivo por `--fetch`. O jogo verifica o pacote inteiro antes de abrir o ZIP. A extração considera só nomes conhecidos, tamanhos e resumos aprovados na versão. A ativação é atômica e a seleção é revalidada no início do jogo. Se uma revisão estiver incompleta, a versão pessoal continua com a base incluída.

## Distribuição

Esta entrega mantém o conteúdo pessoal no aplicativo. O pacote baixável dessa revisão corresponde aos dados da cópia incluída. Uma edição pública exclusivamente fictícia ainda precisa de empacotamento dos dados fictícios independentes, remoção das marcas e fotos reais do produto, verificação dos direitos e revisão das normas de cada loja. A opção de pacote funciona no próprio jogo. Não há integração com o Steam Workshop nem publicação na Play Store nesta etapa.

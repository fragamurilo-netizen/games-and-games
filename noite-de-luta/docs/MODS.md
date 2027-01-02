# Pacotes do CagePulse

## Instalar no aparelho

O jogo pessoal abre no mundo real. Em **Opções → Mundo** a escolha vale para o Editor e a criação de carreiras. Cada save conserva a própria seleção. O menu do mundo fictício troca as capas e as identidades das organizações.

## A aba Mods

Abra **Mods** no menu inicial, em **Opções → Mods** ou no menu da carreira. São três abas.

* **Comunidade.** Lista com capa, busca e etiquetas do que as pessoas publicaram no mod.io; tocar num deles abre a folha e **Baixar e instalar** põe no jogo (`ModioHub`, `ModioShelf`). A chave do jogo no mod.io só lê e fica em `data/mods/modio.json`. Sem o mod.io, **Baixar tudo** instala o pacote oficial num toque: escudos de doze ligas e apelidos de 80 atletas, tudo criado para o jogo. Se a conexão cair, o mesmo botão continua de onde parou. **Escolher um por um** mostra a lista do catálogo com autor, tamanho e o que já está instalado. **Link ou arquivo** recebe um link (de um `.cagemod`, um `.zip` ou um catálogo; Google Drive, Dropbox e GitHub viram link direto) ou arquivos do aparelho. No PC dá para soltar arquivos ou uma pasta em cima da janela.
* **A prévia.** O que vem de arquivo passa por `ModGate`, que reconhece pacote, `.zip` sem manifesto, pasta, fotos e planilhas soltas, criação da Oficina (arquivo ou código), coleção de atletas e mistura de tudo. `ModArrival` mostra capa, autor, primeiras fotos e uma chave para cada parte (nomes, fotos, aparência, medidas, academias, ligas, criações). Nada entra antes de **Instalar**. Se o mesmo pacote já está em Criar, o novo entra ao lado, com outro id.
* **Instalados.** Liga, desliga, remove e atualiza. Quando dois pacotes mexem no mesmo nome, vale o que está mais acima: **Subir** e **Descer** mudam a ordem, e a ficha do pacote diz quantos nomes ele tem em comum com os outros. **Ver o que muda** mostra antes e depois. A folha do pacote liga e desliga cada parte dele, e **Editar uma cópia** abre no editor um pacote de outra pessoa sem tocar no original.
* **Criar.** Monta um pacote no próprio jogo, sem computador. **Como criar um mod** (`mod_guide_screen.gd`) ensina passo a passo as três partes: no jogo, no computador e como compartilhar. O botão também aparece no editor enquanto o pacote está vazio.

A mudança vale na hora, também para a carreira aberta. Desligar ou remover devolve nomes, cores e visual do jogo. Um atleta que o jogador redesenhou depois fica como ele deixou. Um pacote só leva dados e imagens: nenhum código é executado, e as fotos escolhidas à mão continuam na frente. Os pacotes ficam em `user://mods/pacotes`.

### Montar um pacote no jogo

Em **Criar → Criar pacote**, toque num atleta, academia ou liga e mude o que quiser: nome, apelido, sigla, lema, canal, cores, foto ou escudo. Com uma carreira aberta, **Usar o visual desta carreira** leva rosto, corpo, cabelo, tatuagens e roupa do atleta. Com o pacote ligado, **Editar tudo nele** abre a edição completa do atleta e **Palco, regras e transmissão** a da liga; o que se muda lá fica no pacote.

A aba **Criações** guarda peças da Oficina (calções, rostos, filtros, câmeras, transmissão e as outras) para quem instalar usar onde quiser. **Capa e dados** troca a imagem da lista, cortada em 16 por 9. Soltar fotos, planilhas ou criações na janela põe cada uma no lugar.

**Em lote** resolve muita coisa de uma vez:

* **Colar uma lista**, um por linha: `Alan Peres = Tadeu Montanha (Bigorna)`. Entre parênteses vai o apelido, ou a sigla no caso das ligas.
* **Várias imagens de uma vez**, cada arquivo com o nome de quem aparece.
* **Salvar planilha** e **Abrir planilha**, para preencher no Excel ou no Google.

O que o jogo não reconhece aparece numa lista no fim. **Conferir e mandar** diz o que falta (capa, resumo, imagem pequena, nome repetido) e oferece **Salvar arquivo**, que grava o `.cagemod`, ou **Publicar no mod.io**, que grava um `.zip`, copia o texto da página e abre o jogo no mod.io. O envio é feito pelo jogador, com a conta dele.

### Montar um pacote no computador

Um `.zip` comum serve, sem manifesto: fotos com o nome do atleta (`Alan Peres.jpg`), escudos com o nome da academia ou da liga e, se quiser, planilhas `atletas.csv`, `academias.csv` e `ligas.csv`. **Criar → Salvar planilhas em branco** dá um zip pronto para preencher, com as pastas certas.

### O arquivo por dentro

O `.cagemod` é um ZIP com `manifesto.json` e as imagens citadas nele. As chaves são os nomes do mundo fictício. Veja [mods/oficial](../mods/oficial/manifesto.json). Todo campo dentro de cada linha é opcional, e uma academia ainda pode ser só o nome novo em texto.

```json
{
 "formato": "CagePulse/pacote/1", "id": "meu-pacote", "revisao": 1,
 "nome": "Meu pacote", "autor": "Eu", "licenca": "Uso livre", "resumo": "O que muda.",
 "atletas": {"Nome Do Jogo": {"nome": "Nome Novo", "apelido": "Apelido", "foto": "fotos/a.png"}},
 "academias": {"Academia Do Jogo": {"nome": "Academia Nova", "logo": "academias/a.png", "cor1": "#112233", "cor2": "#ffffff"}},
 "ligas": {"lfa": {"nome": "Liga Nova", "sigla": "LN", "logo": "ligas/ln.png", "cor": "#ff8c39", "painel": "#0b1a33", "lema": "Lema", "canal": "Canal"}}
}
```

Um atleta também aceita `modelo`, com um objeto `CagePulse/atleta/1` de uma pessoa só: o jogo usa o visual dele e ignora a ficha esportiva.

Código: `scripts/core/mod_packs.gd` (instalar, ordem, carreira), `mod_builder.gd` (criar e exportar), `mod_table.gd` (listas, planilhas e nomes de arquivo), telas `mods_screen.gd` e `mod_editor_screen.gd`.

```sh
python3 tools/mod_pack.py mods/oficial   # fecha o pacote e atualiza mods/catalogo.json
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --script res://tools/mod_packs_test.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --script res://tools/mod_builder_test.gd
```

O jogo lê `mods/catalogo.json` pela branch `main`. Ao publicar uma mudança, aumente `revisao`: o tamanho e o SHA-256 do catálogo precisam bater com o arquivo. O pacote oficial leva só material próprio. Nome, foto ou marca de gente e empresas reais exigem autorização de quem tem os direitos.

## Mundo Real (só na versão pessoal)

Em **Opções → Mods → Instalados**, escolha **Baixar Mundo Real**. O jogo baixa 19 arquivos, verifica cada arquivo antes de gravar e registra o pacote quando a coleção está completa. Se a conexão cair, toque novamente para retomar pelos arquivos que faltam. A instalação continua ao sair da tela enquanto o jogo estiver aberto.

Para instalar sem internet, escolha **Instalar Mundo Real do arquivo** e abra o arquivo da versão. Em ambos os casos, reabra o jogo depois da instalação. **Desativar pacote** volta a usar os dados incluídos no aplicativo após uma nova abertura. Instalar um pacote preserva a escolha de mundo em Opções.

**Opções → Elenco e fotos → Importar elenco** aceita também o arquivo JSON editável do elenco. A importação local tem prioridade para a próxima carreira. Fotos escolhidas e alterações do Editor são armazenadas separadamente. O pacote não transfere saves, fotos do jogador ou código executável.

## Coleções de atletas

No menu inicial, abra **Opções → Mods → Instalados → Ver coleção de exemplo**. Confira a autoria, a licença e os nomes antes de tocar em **Instalar coleção**. A Dupla do litoral reúne Lia Duarte e Breno Nobre, dois atletas fictícios. Outras coleções entram por **Importar coleção JSON**.

* Para lutar, entre em **Luta rápida** ou em **Noite de lutas → Editar confronto**. Toque no estilo de um canto, abra a coleção e escolha o atleta. A lista filtra pelo tipo de corpo. A ficha passa pela validação da categoria antes de mudar o cartaz.
* Para aproveitar parte de uma ficha, abra **Meus modelos** no editor. Escolha a coleção e marque os grupos desejados. O botão **Levar ao rascunho** permite revisar tudo antes de aplicar. **Salvar no aparelho** cria uma cópia pessoal.
* Para desativar, reativar ou remover uma coleção, toque no nome dela em **Opções → Mods → Instalados**. Desative primeiro as coleções que dependem dela. A mudança vale na próxima abertura da lista de modelos. As fichas já aplicadas, os cards e os modelos pessoais conservam seus dados.

### Montar uma coleção

Use o [exemplo incluído no jogo](../data/mods/dupla-litoral.json) como base. Exporte os modelos no editor e coloque cada objeto JSON inteiro em `modelos`. Use apenas material próprio ou autorizado. A autoria e a licença são declarações de quem criou o pacote. O jogo exibe essas informações e não certifica a procedência.

| Campo | Regra |
|---|---|
| `formato` | `CagePulse/colecao/1` |
| `id` | Até 40 letras minúsculas de a a z, algarismos, hífen e sublinhado. Mantenha o identificador nas atualizações. |
| `nome`, `autor`, `licenca` | Textos obrigatórios de até 84 caracteres cada. |
| `revisao` | Inteiro de 1 a 999999. Para atualizar, use o mesmo identificador e uma revisão maior. A atualização ativa a nova revisão. |
| `jogo_min`, `jogo_max` | Intervalo inclusivo em três números de 0 a 999 separados por ponto. Um exemplo é `4.0.1` a `4.99.99`. |
| `requer` | Objeto de identificadores e revisões mínimas. Use `{}` para uma coleção independente. `{"dupla-litoral": 1}` exige a coleção de exemplo ativa na revisão 1 ou superior. |
| `modelos` | De 1 a 32 objetos `CagePulse/atleta/1`, com nomes distintos. |

O pacote UTF-8 aceita até 1 MiB. A biblioteca guarda até 24 coleções e 4 MiB de dados normalizados. Um modelo fora das regras, um campo extra no manifesto, uma dependência ausente ou um ciclo impede a instalação inteira. A tela mostra a revisão que será substituída antes da confirmação.

A biblioteca fica em `user://mods/colecoes.json`. A gravação usa arquivo temporário e renomeação. Uma biblioteca ilegível bloqueia novas gravações e mantém os modelos pessoais acessíveis em outra pasta. Para recuperar o conteúdo, preserve uma cópia do arquivo danificado e restaure o último backup íntegro com o jogo fechado.

O modelo transporta controles do retrato, uniforme e ficha esportiva. O importador não executa scripts, baixa dependências ou lê caminhos do manifesto. Organizações, arenas, cinturões, regras externas e imagens em arquivo ficam fora desse formato. O catálogo Mundo Real mantém sua validação própria.

### Verificar as coleções

```sh
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --script res://tools/athlete_collections_test.gd
godot --headless --script res://tools/design_shots.gd -- --runner=athlete_collections_runner
```

## Manutenção do Mundo Real

A lista de arquivos, a revisão do repositório e os SHA-256 ficam em `data/mods/mundo_real.json`. Para nova distribuição, publique a revisão dos dados e execute na pasta do jogo com o mesmo conteúdo no disco e no Git.

```sh
python3 tools/world_pack.py d9eff69 /tmp/Mundo-Real.cpmod
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --script res://tools/world_mod_test.gd -- --file=/tmp/Mundo-Real.cpmod
godot --headless --script res://tools/world_mod_test.gd -- --reload
```

Para conferir o download, use outro perfil temporário e substitua o argumento de arquivo por `--fetch`. O jogo verifica o pacote inteiro antes de abrir o ZIP. A extração considera só nomes conhecidos, tamanhos e resumos aprovados na versão. A ativação é atômica e a seleção é revalidada no início do jogo. Se uma revisão estiver incompleta, a versão pessoal continua com a base incluída.

## Distribuição

Esta entrega mantém o conteúdo pessoal no aplicativo. O pacote baixável dessa revisão corresponde aos dados da cópia incluída. Uma edição pública exclusivamente fictícia ainda precisa de empacotamento dos dados fictícios independentes, remoção das marcas e fotos reais do produto, verificação dos direitos e revisão das normas de cada loja. A opção de pacote funciona no próprio jogo. Não há integração com o Steam Workshop nem publicação na Play Store nesta etapa.

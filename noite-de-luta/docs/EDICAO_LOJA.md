# Edição da loja

A versão da Play Store sai do mesmo código, com atletas, equipes, ligas e eventos fictícios. O mundo real não fica escondido: os nomes, as marcas, as fotos e os rostos escaneados não entram no aplicativo.

```sh
godot --headless --import                 # uma vez, no projeto
bash tools/edicao_loja.sh /tmp/loja       # monta a cópia e confere (cerca de 40 s)
cd /tmp/loja && godot --headless --import # exporte o app a partir desta pasta
```

* `tools/edicao_loja.gd` troca dados, traduções e textos do código com o mesmo dicionário do [mundo fictício](MUNDO_ESPELHO.md), tira os arquivos reais e grava `data/edicao_loja.json`, que o jogo lê em `Edition.store`.
* `tools/edicao_loja_conferir.py` não usa o gerador: procura todos os nomes de origem, marcas e sites na cópia e compara o molde de cada frase (`%s`, `{o|a}`, barras). Qualquer sobra reprova.
* O porte, o tipo de cabelo e de barba, a pele, o calção e o jeito de lutar e de entrar do atleta vão para o personagem, com a chave do nome fictício. Rosto, tatuagem, apelido e bordão não vão ([o que passa](MUNDO_ESPELHO.md)).
* `--com-rostos` mantém os rostos baseados em atletas reais. Fica desligado porque nome trocado não dá direito de usar a aparência de alguém.
* Blocos entre `# edicao_loja: inicio` e `# edicao_loja: fim` são tabelas só do mundo real e viram tabelas vazias.
* O gerador só altera a cópia. A pasta de saída precisa ficar fora do projeto.
* Os elencos prontos da Luta rápida (`data/world/elencos_*.bin`) não são copiados, porque guardam o nome de origem de cada atleta. `tools/edicao_loja_aab.sh` monta os da própria cópia com `tools/elencos.gd -- --gravar` antes de exportar.

## O que muda no jogo

O seletor de mundo, as buscas de foto, cartel e música e o estilo de retrato por IA somem. A rede só é usada na aba **Mods**: `raw.githubusercontent.com` em **Baixar tudo**, e o endereço que o jogador colar. Ver [MODS.md](MODS.md).

## Compra única

O primeiro ano de cada carreira é grátis; a Carreira Completa (`carreira_completa`, não consumível) libera daí em diante. Só cobra o app da loja em versão final. `bash tools/edicao_loja_aab.sh PASTA` liga o plugin de compras na cópia e gera o App Bundle.

## Nomes

`data/world/espelho.json` guarda os nomes e `tools/espelho_elenco.py` o gera. Escolhas à mão ficam em `PRINCIPAIS`. O gerador conserva quem já tem nome e refaz só quem repete 85% ou mais do original. O nome anterior vai para `antigos`, para as carreiras salvas continuarem reconhecidas.

## A versão pessoal continua licenciada

O projeto em si é a versão pessoal: mundo real de fábrica, "UFC", fotos e rostos como sempre, app
`com.noitedeluta.mma`. A edição da loja é uma cópia gerada em outra pasta, com outro id de app, e as duas
instalam lado a lado. Toda troca de nome da loja (inclusive "Octagon" nas traduções) acontece no gerador,
nunca nos arquivos do projeto. A liga VANTA só existe no mundo fictício. `tools/versao_pessoal_test.gd`
confere isso e que as carreiras salvas do mundo real abrem sem nenhuma troca.

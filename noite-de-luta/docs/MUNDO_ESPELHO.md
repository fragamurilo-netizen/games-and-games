# Mundo fictício da carreira

Ao escolher **Mundo fictício**, o jogador começa com a distribuição esportiva do Mundo Real incluído no jogo. A mesma semente usa os mesmos campeões, academias de origem, posições, atributos, cartéis e vínculos entre adversários. O jogador vê equipes, marcas, apelidos e atletas fictícios.

| Identidade da base | Personagem ou organização |
| --- | --- |
| Alex Pereira | Alan “Pedreira” Peres |
| Ilia Topuria | Iuri “El Halcón” Toriba |
| Charles Oliveira | Carlos “Da Luta” Oliva |
| Amanda Nunes | Amélia “A Pantera” Neves |
| Royce Gracie | Roni Garcia |
| American Top Team | Atlantic Elite Team |
| Fighting Nerds | Fight Scholars |
| UFC | VANTA |
| PFL | Summit Combat League |
| ONE Championship | KAI Championship |

Os arquivos importados no editor do Mundo Real, as alterações pessoais desse editor e os históricos baixados ficam fora da criação fictícia. O nome da academia ou da organização criada pelo jogador continua valendo.

Desde a 4.63 o personagem é o mais parecido possível com o atleta que o inspirou, menos no que identifica a pessoa (decisão do dono em 2027-01-02):

| Vem do atleta | É do personagem |
| --- | --- |
| altura, peso, envergadura, medidas do corpo tiradas da foto de corpo inteiro, tipo físico | nome e apelido |
| tipo de cabelo, barba, cor do cabelo e tom da pele | rosto, da galeria e do gerador do jogo |
| cores e corte do calção | tatuagens, sorteadas do catálogo próprio; do atleta fica só quanto da pele é tatuada |
| atributos, estilo, guarda, jeito de andar, golpes, entrada e comemoração | marcas, ligas, eventos e academias |
| cartel, história, posição e vínculos | bordões |

`MirrorWorld.BODY` lista os campos que passam. `VisualIdentity.BORN` guarda a semente do corpo, separada da do rosto. A pessoa do retrato é escolhida primeiro pelo cabelo e pela barba, e os mais conhecidos escolhem antes. `tools/porte_ficticio_probe.gd` grava a ficha de cada um e `tools/porte_ficticio_compara.py` compara os mundos.

## Geração e salvamento

O seletor ativa `MirrorWorld.pending` para a próxima geração. O gerador usa o fluxo de criação esportiva do recorte oficial. Antes de devolver a carreira, `MirrorWorld.finish` troca nomes, escudos de equipe, apelidos, os rostos e as referências já escritas no histórico. Os sorteios visuais têm uma sequência separada. Os confrontos posteriores usam os próprios objetos da carreira. As marcas, cores e séries das organizações ficam em `scripts/systems/mirror_brands.gd`.

O save guarda o nome de cada personagem, a marca `event_counters._mirror` no mundo e o indicador `mirror` no resumo do espaço. `RealWorld.sync` restaura o modo ao abrir um save e retira a personalização ao fechar. Os campos esportivos `_real` e `_pfl8` continuam habilitando a mesma simulação. O modo fictício das versões antigas mantém a geração sorteada e não recebe conversão ao carregar.

Os identificadores originais de ligação permanecem internos para que a busca dos adversários e os registros de luta funcionem. As duas experiências compartilham o aplicativo e os arquivos de dados de origem. A troca de nomes não anonimiza o conteúdo do pacote ou cria uma edição separada para distribuição.

## Atualização do dicionário

O arquivo `data/world/espelho.json` é lido localmente. Inclui 13.568 grafias que remetem a 13.305 nomes de personagens, contando o homônimo tratado à parte. Essas grafias incluem adversários de arquivo, apelidos e variações de transliteração. Não representam 13 mil atletas contratados. Na semente 2027, 2.398 personagens da carreira vêm das fichas da base. Há 371 grafias de academia cadastradas.

O gerador `tools/espelho_elenco.py` contém as escolhas manuais de nomes e variações, incluindo as onze tabelas de classificação no recorte desta versão. Para os demais, ele procura combinações nos bancos de nomes do jogo considerando cultura, gênero, iniciais, comprimento e pares de letras em comum. Há uma verificação de colisões com os nomes de origem e entre entradas. O homônimo da divisão M70 do ONE tem chave própria e usa Marwan Magrabi, separado de Marat Magarov da divisão M61 da PFL.

Uma atualização de atletas ou dos históricos deve incluir a revisão das grafias novas. Execute na pasta do jogo para gerar e conferir a versão embutida.

```sh
python3 tools/espelho_elenco.py
python3 tools/espelho_elenco.py --check
```

## Verificação

As sondas abaixo entram pela função de criação da tela de carreira, conferem as fichas e o arquivo de pesquisa, gravam e reabrem o save em memória com o formato do jogo, alternam para o Mundo Real e simulam uma semana da carreira espelhada. A comparação pressupõe a base instalada sem personalizações locais no Mundo Real.

```sh
godot --headless --script res://tools/mirror_world_test.gd -- --comparar
godot --headless --script res://tools/mirror_world_test.gd -- --empresario --comparar
```

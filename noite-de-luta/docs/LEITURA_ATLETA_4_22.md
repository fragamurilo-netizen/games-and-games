# Pontos fortes, pontos fracos e curiosidades (frente da 4.22)

Pedido do dono em 29/12/2026: "aparecer os prós e contras de TODO atleta, não somente os que vou assinar", depois "prós e contras não e sim pontos fortes e fracos e tal e deixa bem amplo e completo isso e contextual"; "mais frivolities, curiosidades, recordes, informações"; "corrigir bug que retratos ficam com silhueta mesmo com foto baixada no meu save".

Esta frente não muda a versão nem o código do APK. A junção da 4.22 cuida disso.

## Pontos fortes e fracos

- `scripts/systems/athlete_read.gd` (`AthleteRead`) lê e não grava nada. `full` cobre nove áreas: em pé, agarrado, chão, físico, durante a luta, contra quem, cabeça, momento e carreira. `versus` lê um contra o outro. `rival` escolhe o adversário: a luta marcada, o atleta do dono na categoria, o campeão ou o primeiro do ranking. `of_sheet` lê as fichas publicadas fora da carreira.
- A régua é a categoria no mesmo lugar em que ele luta. Quem é de elite se mede com o top 15. O cartel e as médias desmentem um atributo que não combina com eles.
- Todo atleta tem pelo menos dois de cada lado, também contra o adversário.
- De atleta real só entram médias publicadas (a amostra do UFC). Defeito de caráter e nervosismo (`NOT_REAL`) e "Cede sob pressão" ficam só para os fictícios.
- Onde aparece: ficha (Geral, Contra o adversário, Ver todos), consulta de perfis, proposta, desafio, plano de luta e a folha de cada luta marcada no evento. O componente é `scripts/ui/components/athlete_read_kit.gd`.
- Com o celular deitado a leitura abre a ficha, na coluna da esquerda.

## Curiosidades e recordes

- `scripts/systems/trivia.gd` (`Trivia`) tira tudo do que já existe na carreira. `scripts/ui/components/trivia_kit.gd` desenha o cartão da ficha, os recordes da aba Carreira e a aba Curiosidades do Legado.
- `data/world/curiosidades.json` tem 260 fatos da vida de 151 atletas reais, escritos com palavras próprias a partir da Wikipédia em inglês (consulta de 29/12/2026), com a página de cada um em `fonte`. O ano de nascimento (`nasc`) precisa bater com o do elenco, para um homônimo não receber a história de outro.
- Ficam de fora crime, saúde, religião, política e tragédia de família. O mundo espelhado não usa fatos reais.
- Para acrescentar: a chave é `RealPhotos.slug(nome, sobrenome)`, cada fato tem até 150 letras e termina com ponto.

## Silhueta com foto baixada

- Causa: quando a tela fechava antes de a foto abrir, `Portraits._step` guardava a silhueta na chave da foto, e o atleta ficava sem rosto até o jogo fechar. Agora esse pedido é descartado, e a foto que falha na leitura é tentada de novo.
- Também entram: atleta que mudou de nome no editor ou entre versões do elenco, save trazido de outro aparelho sem o retrato particular, arquivo que não é quadrado e as 33 promessas que ficavam fora da fila de download.
- Limite: a causa foi reproduzida em teste, não no save do dono.

## Outros acertos

- A linha do tempo contava reconquista e segundo cinturão como defesa (`bio.gd`).
- Altura com duas casas ("1,60 m").

## Provas

- `leitura_atleta_runner`: todos os atletas de um mundo real e de um fictício.
- `foto_salva_runner`: os caminhos em que a foto virava silhueta.

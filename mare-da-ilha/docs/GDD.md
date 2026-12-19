# Maré da Ilha · desenho da base 0.1

## Promessa
Uma ilha acolhedora onde o mar dá ritmo ao dia. Primeiro, tornar agradável sair da areia, ler uma onda e surfar. Depois, ligar essa experiência aos bairros e personagens. Nome de trabalho, sem vínculo com lugares ou marcas reais.

## Primeiro espaço
A Praia do Farol ocupa a costa sul. As boias marcam o pico, um quiosque de pranchas dá escala humana à areia, o farol orienta e a mata define a silhueta da ilha. O litoral irregular é contínuo e o fundo do mar deriva do mesmo terreno. A ilha existe inteira como paisagem; não se afirma que todos os seus espaços já tenham atividades.

## Ciclo entregue
1. Começar na areia ou usar o atalho ao pico.
2. Remar até o mar e orientar a prancha para a ilha.
3. Remar na chegada da crista e subir na prancha.
4. Fazer curvas controladas para aumentar o placar sem desequilibrar.
5. Encerrar perto da areia ou cair ao exagerar/perder a onda.
6. Ver resultado e recomeçar rapidamente.

Sem combate, economia, personagens escritos, bairros habitados, compras ou missões nesta fase. O placar persistente é o único dado salvo.

## Direção visual
Paisagem costeira estilizada, materiais de aparência fosca, água azul-petróleo/turquesa, areia quente, vegetação em verdes fechados e pequenos acentos terracota. Interface editorial de férias, pouca moldura, tipografia legível e prioridade para a paisagem. Sem fotorealismo prometido e sem arte copiada de outro jogo.

## Regras
Ondulação viajante contínua. Onda visual e altura física partilham parâmetros e relógio. Captura exige água funda, velocidade, orientação à costa e proximidade da crista. A prancha acompanha a velocidade da onda durante a linha; há risco em curvas extremas e perda da onda ao frear demais. A proposta é arcade legível, não CFD nem uma simulação oceânica profissional.

## Extensões previstas
- Substituir o surfista procedural por modelo original articulado, sem mudar a lógica.
- Dados de distritos separados: vila praiana, porto e reserva, sem os preencher com edifícios genéricos apenas para volume.
- Moradores e personagens com objetivos; integração depois que o surf e a praia forem convincentes.
- Interiores carregados apenas quando necessários, com simulação de rotina independente da renderização.
- Novos picos, direção de vento, condições de mar e manobras.

## Critérios de aceite desta base
Build reproduzível; backend informado corretamente; controles visíveis; caminho areia/água sem teleportar automaticamente; captura possível; pontuação e consequência; retry; limites finitos; pausa ao perder foco. Validar visualmente em browser real antes de chamar a apresentação de revisada. Não confundir aprovação de testes de lógica com uma ilha finalizada.

## Evolução 0.2 · primeira orla habitada

Esta fase somou seis pessoas com nome, perfis, papéis e rotas curtas à praia, o Desafio do Farol em bateria individual, uma casa térrea visitável, limpeza da praia, entrega ao farol, bicicleta e skate de empréstimo. Ainda não é a produção de bairros/campanha.

- O pico é parte do mundo. O jogador rema até as boias durante a bateria e as três oportunidades são resultados reais, não eventos temporizados inventados.
- Surfistas ocupam o pico sem tentar atravessar uns aos outros. Os horários de chegada e retorno usam o mesmo relógio visto pelo jogador. O protótipo não grava a microposição do elenco ao fechar o jogo.
- O mar ganha profundidade, corrente, espuma coerente e parte rasa. A forma de onda é a mesma para superfície e controladores; não há tubo com sobreposição física ou vento em uma simulação hidrodinâmica.
- Caminho firme oferece melhor deslocamento; areia seca/úmida e água têm aderência e resistência diferentes. Passos/rodas deixam marcas superficiais em uma quantidade limitada. As dunas são uma forma do terreno, não uma parede de partículas.
- Descanse em casa para chegar à próxima manhã. O progresso de trabalhos e recordes é do navegador e não depende de internet.

## Evolução 0.3 · costa vulcânica e leitura da onda

A Praia do Farol continua sendo o pico de treino. O novo território cresce ao norte, com serra, rochas e vegetação de ilha vulcânica e caminhos para uma enseada. A inspiração no Havaí é paisagística; o mapa, nomes e traçado são originais e não representam uma ilha real. As rotas são exploráveis a pé, sem prometer bairros completos ou trabalho fora da orla antiga.

A aparência do mar permite ler rasos, crista, espuma residual e linha da prancha. A altura desenhada na malha da baía é a mesma usada por quem surfa. O efeito de onda aberta é mais calmo longe da faixa surfável; reflexo do céu, vento e iluminação suavizam a transição. Preserve o salto de qualidade como processo: comparar ângulos reais e testar em hardware físico antes de expandir para outros picos.

## Evolução 0.4 · da casa à Copa

O Beco da Restinga acrescenta uma trilha ligando a casa, a Oficina das Quilhas, o Viveiro da Restinga e o Mirante da Vigia. Cada lugar tem uma função no percurso de vistoria, realizado a pé ou com um veículo até as proximidades dos postos. O jogador precisa interagir com os pontos presencialmente; o pagamento de R$ 110 entra na mesma carteira e não se repete no dia.

Na Copa do Farol, Lia, Igor e Nara entram na água ao lado do jogador. As três pessoas do elenco mantêm suas posições ao passar do comportamento livre para a competição. A fila de prioridade e a posse de uma crista evitam tomar a mesma onda. A nota vem de cada linha real; ela não é tirada de uma tabela. Segue disponível o Desafio individual para treinar.

O próximo critério é aprofundar o que já conecta a ilha: modelos e gestos que diferenciem moradores, diferenças perceptíveis entre manobras, lugares que abram em horários próprios, progressão e mais locais originais. Este corte não fecha a história, a ilha toda nem o tubo físico de uma onda.

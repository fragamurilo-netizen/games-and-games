# Cidades Vivas — Documento de Design (GDD)

Versão 2.0 · dezembro de 2026 · classificação pretendida: **18 anos**

> Cinco cidades brasileiras inventadas, inteiras, cheias de gente que vive de verdade.
> Você pode trabalhar, amar, enriquecer, festejar ou tocar o terror. A cidade lembra de tudo.

Este GDD substitui a visão curta do `ROADMAP.md` e é a referência de design daqui em diante.
Os jogos citados pelo dono servem só como **régua de ambição** (escala, profundidade, detalhe).
Nada de nome, personagem, mapa, missão ou visual copiado: tudo aqui é original.
As obras que inspiram cada parte (jogos, filmes, séries, livros) e as regras de uso estão no cap. 41.

## Capítulos

**Progresso**: o que já foi feito e o que falta, marco a marco, está em
[PROGRESSO.md](PROGRESSO.md) (checklist atualizado a cada entrega).

| # | Arquivo | Assunto |
|---|---|---|
| 0 | este | visão, pilares, réguas de qualidade, números de escala |
| 1 | [01-mundo-e-cidades.md](01-mundo-e-cidades.md) | o mapa, as cinco cidades bairro a bairro, estradas, clima |
| 2 | [02-vida-simulada.md](02-vida-simulada.md) | moradores: mente, corpo, família, gerações, rotina, memória |
| 3 | [03-criacao-e-casa.md](03-criacao-e-casa.md) | criar personagem, roupas, casa, construção e decoração |
| 4 | [04-crime-e-violencia.md](04-crime-e-violencia.md) | combate, dano, armas, polícia, investigação, facções, entrar em tudo |
| 5 | [05-noite-e-desejo.md](05-noite-e-desejo.md) | sedução, festas, a mansão, vida noturna, os sete pecados |
| 6 | [06-jogador-e-economia.md](06-jogador-e-economia.md) | história, carreiras, negócios, dinheiro, progressão, missões |
| 7 | [07-animacao-e-tecnologia.md](07-animacao-e-tecnologia.md) | animações reais, simulação em camadas, streaming, desempenho |
| 8 | [08-producao.md](08-producao.md) | marcos, ordem de construção, métricas de "pronto" |
| 9 | [09-sociedade-e-cultura.md](09-sociedade-e-cultura.md) | sotaques, fé, futebol, música, carnaval, comida, mídia, política, desigualdade |
| 10 | [10-transporte.md](10-transporte.md) | trânsito inteligente, transporte público, veículos do jogador, estradas |
| 11 | [11-elenco.md](11-elenco.md) | personagens da história por cidade e arcos secundários |
| 12 | [12-natureza-e-campo.md](12-natureza-e-campo.md) | biomas, animais, vida no campo, desastres, mar e rios |
| 13 | [13-interface-e-controles.md](13-interface-e-controles.md) | câmera, HUD, controles (teclado e mouse, controle e DualSense completo), salvar, opções, acabamento de primeira |
| 14 | [14-lugares-por-dentro.md](14-lugares-por-dentro.md) | interiores únicos e coerentes com a fachada; catálogo de ~420 tipos |
| 15 | [15-atividades.md](15-atividades.md) | mais de 3.500 atividades: sinuca, surf, esportes, cavalos, fazenda, ofícios, lazer |
| 16 | [16-lutas-e-armas.md](16-lutas-e-armas.md) | estilos de luta, NPCs que reagem e lutam, quem anda armado, ~120 armas (brancas, fogo, motosserra, explosivos), tiroteio |
| 17 | [17-veiculos-e-ruas.md](17-veiculos-e-ruas.md) | veículos com ocupantes reais, 150 modelos, ruas detalhadas |
| 18 | [18-inventario-e-drogas.md](18-inventario-e-drogas.md) | inventário físico, drogas, dependência, tráfico |
| 19 | [19-cidade-acontecendo.md](19-cidade-acontecendo.md) | eventos emergentes e naturais, diretor da cidade, ~10 mil tipos de acontecimento |
| 20 | [20-interacao.md](20-interacao.md) | modelo de interação com pessoas e mundo: conversa, físico, ordens, objetos |
| 21 | [21-lugares-marcantes.md](21-lugares-marcantes.md) | reality show, naturismo, mansões, iates, hotéis, motéis, festas, favela, futebol, aeroportos, praia viva, nado, jet ski; regra "nada de placeholder" |
| 22 | [22-luz-clima-e-agua.md](22-luz-clima-e-agua.md) | dia e noite, iluminação dinâmica, clima por região, mar com ondas que quebram, rios, chuva |
| 23 | [23-altura-densidade-e-detalhe.md](23-altura-densidade-e-detalhe.md) | a cidade em 3D: subsolo, andares, telhados, elevados; favela vertical; densidade por volume; robustez |
| 24 | [24-casa-do-protagonista.md](24-casa-do-protagonista.md) | apartamento 1104 do Mirante da Maré: planta, cômodo por cômodo, interações; casas do elenco |
| 25 | [25-trabalhos.md](25-trabalhos.md) | trabalhos de verdade: contratação, expediente jogável, 41 profissões detalhadas, economia do trabalho |
| 26 | [26-animacoes-para-tudo.md](26-animacoes-para-tudo.md) | catálogo de animações: água, mergulho, trilha, camping, cotidiano, esporte; gente fazendo cada possibilidade |
| 27 | [27-corpo-que-muda.md](27-corpo-que-muda.md) | metabolismo, peso, músculo, academia, cabelo e barba que crescem, aparência que muda; protagonista e NPCs |
| 28 | [28-assistir-e-observar.md](28-assistir-e-observar.md) | ir ao jogo do começo ao fim, partida lance a lance, tudo que se pode assistir, observar e seguir moradores; modo Observador (viver normal) |
| 29 | [29-comprar-e-possuir.md](29-comprar-e-possuir.md) | comprar casas, carros, motos, barcos, aviões, hangares e muito mais; como se compra, papelada, onde guardar |
| 30 | [30-historia-mare-alta.md](30-historia-mare-alta.md) | a história completa: 57 missões, escolhas, 6 finais, amostras de diálogo |
| 30a | [historia/mare-alta-elenco.md](historia/mare-alta-elenco.md) | Maré Alta: elenco ampliado (enviado pela Marcia) |
| 30b | [historia/mare-alta-campanha.md](historia/mare-alta-campanha.md) | Maré Alta: catálogo da campanha (enviado pela Marcia) |
| 31 | [31-celular.md](31-celular.md) | celular funcional: aparelho, 21 aplicativos, interface Aurora OS |
| 32 | [32-regras-de-realismo.md](32-regras-de-realismo.md) | regras de realismo do mundo aberto e os testes que as guardam |
| 33 | [33-simulacao-a-fundo.md](33-simulacao-a-fundo.md) | como cada morador decide, planeja, lembra, gasta e comete crime; economia; um dia na vida de 4 moradores |
| 34 | [34-microdetalhes.md](34-microdetalhes.md) | mais de 600 microdetalhes com causa: rua, casa, comércio, pessoas, praia, morro, campo, noite |
| 35 | [35-saude.md](35-saude.md) | sistema de saúde público e privado, ~60 doenças, medicina jogável, saúde mental, morte |
| 36 | [36-vida-civil.md](36-vida-civil.md) | documentos, cartórios, advogados, processos, divórcio, herança, impostos e dívidas |
| 37 | [37-calendario.md](37-calendario.md) | o ano inteiro mês a mês nas cinco cidades e o que ele muda na simulação |
| 38 | [38-radio-tv-e-musica.md](38-radio-tv-e-musica.md) | 10 rádios, 5 canais de TV, ~400 músicas, trilha sonora |
| 39 | [39-moda-e-estilo.md](39-moda-e-estilo.md) | 15 estilos por grupo, regras de vestir, moda como sistema |
| 40 | [40-clubes-e-esportes.md](40-clubes-e-esportes.md) | mais de 40 modalidades, 19 clubes e academias nas cidades, aulas, campeonatos, ranking, carreira |
| 41 | [41-referencias.md](41-referencias.md) | referências e inspirações: jogos, cinema, séries, livros, música, arquitetura, dados reais; regras de uso |
| 42 | [42-amor-e-traicao.md](42-amor-e-traicao.md) | vida amorosa dos moradores: perfil afetivo, namoro, vida a dois, traição e sua logística, desconfiança, descoberta, separação; o jogador nos dois lados |
| 43 | [43-mente-dos-moradores.md](43-mente-dos-moradores.md) | IA a fundo: crenças e o que cada um sabe, planejar e resolver problemas, conversa, segredo e mentira, manias, aprendizado, a vida em anos, grupos, medo, trânsito, a mente no corpo |
| 44 | [44-ia-avancada.md](44-ia-avancada.md) | IA avançada: emoção em três tempos, moral e dilemas, como cada um vê o protagonista, negociação, donos de negócio, crime planejado por NPCs, cada idade, bichos, rede do bairro, camada de linguagem local opcional, metas de qualidade |
| 45 | [45-casas-que-fazem-sentido.md](45-casas-que-fazem-sentido.md) | casas que fazem sentido: sete camadas (prédio, planta, reformas, instalações, mobília, vida, estado), épocas e regiões, regras de coerência, apartamentos distintos |
| 46 | [46-onibus-e-rodoviarias.md](46-onibus-e-rodoviarias.md) | ônibus com itinerário e horário, pontos, baias, corredores, terminais, quem trabalha, rodoviárias e linhas intermunicipais |
| 47 | [47-mapa-destrutivel.md](47-mapa-destrutivel.md) | mapa destrutível: o que quebra e como, desabamentos, luz, água e gás, feridos e desabrigados, reparo pela cidade, limites |
| 48 | [48-faccoes-e-bandidos.md](48-faccoes-e-bandidos.md) | as três facções (Comando da Maré, Sindicato do Asfalto, Os Barqueiros), mapa de territórios, guerras, bandidos sem facção |
| 49 | [49-pobreza-rua-e-lixo.md](49-pobreza-rua-e-lixo.md) | pobreza no espaço, lixo de verdade, população de rua, catadores, trabalho na rua, cena de uso, ocupações e despejos |

**Dossiês das cidades** (pasta `cidades/`): [Porto Aurora](cidades/porto-aurora.md),
[Nova Paulânia](cidades/nova-paulania.md), [Serra Azul](cidades/serra-azul.md),
[Ribeira do Norte](cidades/ribeira-do-norte.md), [Planalto Central](cidades/planalto-central.md)
e [campo, estradas e vilarejos](cidades/campo-e-estradas.md). Cada um traz história, bairros
a fundo com população, gente, rotina hora a hora, calendário, acontecimentos típicos,
interiores marcantes, personagens locais, sons e cores.

## Visão em uma frase

Um mundo aberto isométrico com **a escala e densidade de um mundo aberto de crime AAA**, a
**vida simulada de um simulador de vida**, o **detalhamento de objetos e corpos de um simulador
de vida moderno**, **violência crua e física** e uma **vida noturna adulta e provocante** — tudo
em cinco cidades brasileiras originais.

## Os nove pilares

1. **Um mapa só, sem fim de mapa.** As cinco cidades ficam num único território contínuo,
   ligadas por rodovias, estradas de terra, zona rural, mata, serra, rio e litoral. Sem tela
   de carregamento entre elas: você sai de Porto Aurora de carro e chega em Nova Paulânia
   passando por pedágio, posto, sítio, vilarejo e canavial.
2. **A cidade vive sem você, e sem figurantes.** Toda pessoa que aparece, em qualquer
   lugar, é um morador de verdade (cap. 21.11). Cada morador tem casa, emprego, família, agenda, humor,
   dinheiro e memória. Ele acorda, pega o ônibus, briga com o chefe, trai, se apaixona,
   envelhece e morre — perto ou longe da câmera.
3. **Tudo tem porta.** Todo prédio do mapa pode ser entrado: casas, lojas, escritórios,
   hospitais, bancos, motéis, presídios. Gaveta abre, geladeira tem comida, cofre tem senha.
4. **Ação tem peso.** Um tiro dói, sangra, aleija e mata. Testemunha liga para a polícia,
   viúva chora no velório, o jornal noticia, o bairro passa a ter medo de você.
5. **Detalhe de perto.** Do poro do rosto ao rótulo do xampu. Câmera isométrica (ou em primeira pessoa) com zoom
   que chega a meio metro do personagem e continua bonita.
6. **Desejo é sistema.** Atração, sedução, ciúme, festas e excessos são mecânicas com regras,
   não enfeite. Conteúdo adulto entre adultos, com consentimento simulado.
7. **Tudo que existe na vida real existe aqui**, de forma natural: posto, conveniência,
   mercado, lotérica, borracharia, cartório, cada um onde a demanda real o colocaria
   (cap. 14.8).
8. **Brasil de verdade (inventado).** Sotaques, comida, música, futebol, feriado, chuva de
   verão, carnaval, ônibus lotado, boteco, culto, baile, condomínio e favela no morro —
   favela feita com respeito e realismo: laje, beco, escadaria, gato de luz, comércio, igreja,
   baile, mototáxi, vizinho que se conhece pelo nome (cap. 1).
   Bairros com cara, gente e regras diferentes: o mesmo crime pesa diferente no condomínio e
   na comunidade.
9. **Liberdade com consequência.** Santo ou monstro, empresário ou bicheiro: o jogo não julga,
   mas a cidade reage e lembra.

## Réguas de qualidade (o que "nível AAA" quer dizer aqui)

| Área | Régua | Como medimos |
|---|---|---|
| Escala | um território contínuo de ~474 km² (5 cidades + campo) | km² com conteúdo, não vazio |
| Colisão | tudo que se vê bate: poste, banca, cerca, carro, gente | nenhum objeto atravessável no `check` |
| NPC ciente | morador reage ao que vê, ao lugar, à hora e a quem você é | cap. 2, "Percepção" |
| Densidade | nenhuma rua sem motivo para parar | ≥ 1 ponto de interesse a cada 40 m de calçada |
| Interiores | 100% dos prédios entráveis, todos únicos e coerentes com a fachada | `check` confere janelas, portas, andares e área |
| População | ~315 mil moradores simulados no total | todos com nome, casa, agenda e memória |
| Vida | moradores passam 7 dias sem repetir o mesmo dia | `sim_test --dias=7` mede variedade |
| Violência | dano por região do corpo, sangramento, ragdoll ativo | 14 regiões de impacto, 6 tipos de ferimento |
| Animação | zero "deslize": pés presos ao chão, mãos no objeto | IK de pé e mão em 100% das interações |
| Atividades | mais de 3.500 atividades e ~120 minijogos | contagem em `activities.json` |
| Detalhe | 1 objeto interagível por 2 m² em interior mobiliado | contagem automática por planta |
| Tamanho | sem teto: o jogo pode passar de 50 GB; nada é cortado para caber | ver "Tamanho e máquina-alvo" |

## Números de escala (metas da versão 1.0)

| Cidade | Área | Moradores | Prédios | Zonas / bairros | Veículos ativos |
|---|---|---|---|---|---|
| Porto Aurora | 34 km² | 48.300 | 8.600 | 6 / 22 | 2.500 |
| Nova Paulânia | 72 km² | 143.700 | 19.500 | 7 / 32 | 9.000 |
| Serra Azul | 30 km² (60% mata) | 14.500 | 3.600 | 4 / 12 | 900 |
| Ribeira do Norte | 36 km² + rio | 37.400 | 7.600 | 5 / 16 | 1.800 + 900 barcos |
| Planalto Central | 42 km² | 59.200 | 10.200 | 4 / 16 | 4.000 |
| Campo, estradas e vilarejos | ~260 km² | 12.000 | 3.000 | 9 vilarejos + 30 povoados | caminhões, ônibus, tratores |
| **Total** | **~474 km²** | **~315 mil** | **~52.500** | **98 bairros** | |

São cidades grandes de verdade, com zonas e dezenas de bairros cada, não um bairro só.
A densidade é menor que a de uma capital real (escala de jogo), mas cada rua tem vida.

Os números saem dos dados (lotes × plantas × moradias), não de sorteio. Ninguém é figurante:
quem anda na calçada tem ficha completa.

## Números oficiais (fonte única)

Quando um capítulo citar uma meta, vale o número desta tabela. Se precisar mudar, muda aqui
primeiro e depois nos capítulos.

| Meta da versão 1.0 | Número | Onde |
|---|---|---|
| Território contínuo | ~474 km² (5 cidades + ~260 km² de campo) | cap. 1 |
| Moradores simulados | ~315 mil, todos com ficha | cap. 2, 7.3 |
| Prédios / bairros | ~52.500 / 98 | dossiês |
| Interiores | 100% dos prédios, ~420 tipos, todos únicos | cap. 14 |
| Profissões | 160 (41 detalhadas com expediente jogável) | cap. 25 |
| Atividades / minijogos | mais de 3.500 / ~120 | cap. 15 |
| Tipos de acontecimento natural | ~10 mil | cap. 19 |
| Clipes de animação | ~2.400 base + variantes | cap. 7.1, 26 |
| Modelos de veículo | 150 | cap. 17 |
| Armas | ~120 + qualquer objeto improvisado | cap. 16 |
| Itens de inventário | ~900 | cap. 18 |
| Objetos de construção e decoração | 1.500 | cap. 3 |
| Crimes | 45 | cap. 4.8 |
| Facções do tráfico / outros grupos do crime | 3 / 4 | cap. 48 |
| População de rua | ~400 adultos, todos com ficha | cap. 49 |
| Doenças | ~60 | cap. 35 |
| Modalidades esportivas | mais de 40, 19 clubes | cap. 40 |
| Rádios / canais de TV / músicas | 10 / 5 / ~400, todas originais | cap. 38 |
| Aplicativos do celular | 21 | cap. 31 |
| Linhas de ônibus | ~88 urbanas + 9 noturnas, 7 intermunicipais e rurais, 5 rodoviárias | cap. 46 |
| História | 57 missões, ~60 h, 6 finais | cap. 30 |
| Microdetalhes com causa | mais de 600 | cap. 34 |
| Tamanho do jogo instalado | sem teto (passar de 50 GB é esperado) | abaixo |
| Máquina-alvo | o PC do dono | abaixo |

## Tamanho e máquina-alvo

Diretriz do dono (16/12/2026): **não ter medo de tamanho.** A ideia é que o jogo passe de
50 GB, e trabalhar só no PC do dono não é problema.

- **Sem teto de disco nem de download.** Nenhuma meta deste GDD é cortada, simplificada ou
  adiada para o jogo ficar menor. Entre "mais detalhe" e "arquivo menor", vence o detalhe.
- **Pré-gerar é permitido e bem-vindo.** Malhas, interiores únicos, navegação, luz e sombra
  assadas, LODs, texturas em alta resolução (4K e acima), animações capturadas, vozes e música
  podem ser gerados uma vez e gravados em disco, em vez de montados na hora, sempre que isso
  trouxer qualidade ou carregamento mais rápido. Compressão só onde não se vê nem se ouve.
- **Máquina-alvo é o PC do dono.** Construir, exportar e testar só nele é aceitável. O jogo
  não precisa caber em PC fraco, notebook, console ou celular; opções gráficas para baixo são
  bem-vindas, mas nunca guiam o design.
- **Configuração da máquina-alvo** (informada pelo dono em 16/12/2026): processador AMD
  Ryzen 7 5700X (8 núcleos, 16 threads), 32 GB de RAM e placa de vídeo NVIDIA RTX 3060.
  Todo o desenvolvimento fica em `D:\CidadesVivas\` (~319 GB livres em 16/12/2026): o código
  (clone do git) em `codigo\`, os builds em `builds\vN\`, os dados pesados gerados em
  `dados-gerados\` e o cache em `cache\`.
  Com 16 threads, a simulação em camadas (cap. 7.3) e o streaming (cap. 7.4) rodam em várias
  threads desde cedo; 32 GB de RAM permitem manter mais células e interiores prontos na
  memória. O limite real na hora de jogar é a memória de vídeo da RTX 3060: o que é carregado
  de cada vez (texturas, malhas, luz) é medido contra ela.
- **O que continua valendo:** o jogo tem de rodar liso na máquina-alvo (cap. 7.3, 60 qps),
  sem tela de carregamento no mundo (cap. 7.4) e sem travar ao andar. Tamanho é livre;
  engasgo, não.
- **Git continua leve.** Dados pesados gerados (cache de células, interiores, luz assada,
  texturas grandes) não vão para o git: são produzidos por ferramenta em `tools/` no próprio PC
  ou baixados de um lugar próprio. No git ficam o código, os JSON e as fontes dos assets.
- **Entrega de testes:** enquanto o executável cabe, segue o zip em partes. Quando passar do
  razoável, o build passa a ser gerado direto no PC do dono (com `.pck` separado do `.exe`).

## Glossário

- **ActionGate**: o ponto único do código que decide cada ação por faixa de idade: criança
  intocável, adolescente em briga sem morte e namoro só entre adolescentes, nada de nudez,
  sedução ou sexo com menores de 18. Tem teste automático no CI (cap. 7.5).
- **Camadas de simulação**: Perto (todo quadro), Bairro (4×/s), Cidade (por evento de agenda) e
  Mundo (1×/h de jogo). O morador muda de camada sem salto (cap. 7.3).
- **Célula**: quadrado de 256 m que entra e sai da memória conforme o jogador anda; prédios
  carregam também por andar (cap. 7).
- **Crença**: o que um morador acha que é verdade, com grau de certeza e fonte. Ele age pelas
  crenças, não pela verdade do jogo (cap. 43.3).
- **Diretor da cidade**: sistema que dosa o ritmo dos acontecimentos naturais, sem criar gente
  do nada (cap. 19).
- **Ficha**: tudo o que um morador é: nome, família, casa, trabalho, agenda, memória, traços.
- **Gerador de interiores**: monta cada interior a partir da semente do prédio, respeitando
  janelas, portas, andares e área da fachada (cap. 14.7).
- **Interior fechado**: o jogador só vê o interior depois de abrir a porta ou a janela; o raio X
  vale apenas dentro do próprio prédio (cap. 1.7).
- **Marco**: etapa da produção com entrega jogável e métrica de pronto (cap. 8).
- **Modo Observador**: viver uma vida comum enquanto o mundo acontece de verdade. Não é câmera
  livre (cap. 28.5).
- **Perfil afetivo**: parte da ficha de cada adulto com orientação, apego, modelo de relação,
  ciúme, valor da fidelidade e discrição; decide como ama, trai e desconfia (cap. 42.1).
- **Sem placeholder**: regra de que toda pessoa vista no mundo é um morador real da simulação,
  nunca figurante criado na hora (cap. 21.11).
- **Zoneamento orgânico**: o gerador de território que distribui bairro rico, pobre, médio,
  comércio, indústria e campo por regras de vizinhança, não por sorteio (cap. 1.9).
- **`check`, `sim_test`, `play_test`**: ferramentas sem tela que o CI e a equipe rodam para
  conferir dados, simulação e jogo (`AGENTS.md`).

## Tom

**Adulto, sério e pé no chão.** O jogo é feito para adultos e se leva a sério: drama, crime,
desejo e desigualdade tratados com peso, no tom de um bom filme ou série brasileira policial,
não de paródia. Humor existe só onde existe na vida (a conversa do bar, a ironia de um
personagem), nunca como galhofa do jogo com o próprio mundo.

- **Nomes sérios e críveis**: pessoas, ruas, empresas, facções, marcas e lugares soam como
  nomes reais do Brasil. Nada de trocadilho, nome engraçadinho, sátira de marca ou piada
  com sexo no nome. Apelidos existem como no Brasil real (Zé, Kaique "Farol"), sem caricatura.
- **Rádio, TV e anúncios** no mesmo tom: programas e propagandas plausíveis, não sátira.
- **Violência e sexo** com consequência e emoção, nunca como piada.

## O que este jogo **não** é

- Não tem modo online nem suporte a mods: é uma experiência para um jogador.

- Não é cópia: nenhum nome, mapa, personagem ou missão de outro jogo.
- **Sexo só entre adultos.** Moradores têm vida sexual; cenas entre adultos são mostradas
  de verdade, com realismo, mas sem ser explícitas (cap. 5). Crianças e adolescentes ficam **totalmente fora**
  de qualquer conteúdo sexual, de nudez ou de vida noturna adulta.
- **Crianças não podem ser atacadas; adolescentes brigam, mas nunca morrem.** Eles existem
  na vida simulada (escola, família, turma, brincadeira) e são protegidos pelo código
  (cap. 4.5). Adolescentes podem namorar só entre eles, de forma inocente (cap. 42.0).
- Não tem violência sexual, nunca, em nenhuma forma.

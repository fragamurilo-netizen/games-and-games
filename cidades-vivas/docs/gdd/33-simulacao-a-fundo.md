# 33. Simulação a fundo

Como a cabeça de cada morador funciona, por dentro. Complementa o cap. 2 (o quê) com o
**como**, no nível de detalhe que um programador precisa para implementar e um designer
precisa para ajustar. O cap. 43 aprofunda a mente: crenças, planejamento, conversa,
segredos, aprendizado e a vida em anos.

## 33.1 As quatro camadas da decisão

Cada morador decide em quatro horizontes, do mais longo ao mais curto:

| Camada | Horizonte | Exemplos | Atualiza |
|---|---|---|---|
| **Projeto de vida** | anos | casar, sair do morro, ficar rico, ser pastor, largar o crime | em eventos grandes (casamento, morte, prisão, demissão) |
| **Metas** | dias a semanas | juntar R$ 2.000 para a moto, reconquistar a ex, passar na prova, vingar o irmão | todo dia ao acordar |
| **Plano do dia** | horas | 6h40 ônibus, 8h–17h trabalho, 18h academia, 20h casa da namorada | ao acordar e quando algo muda |
| **Ação do momento** | minutos | atravessar a rua, comprar pão, responder a mensagem, desviar de um bêbado | contínuo (só na camada "Perto"/"Bairro") |

Cada camada restringe a de baixo: quem tem a meta "juntar dinheiro" escolhe o
restaurante a quilo, não o japonês; quem tem o projeto "sair do crime" recusa o convite
da boca, mesmo precisando.

## 33.2 Como uma ação é escolhida

Para cada ação possível (das ofertas do cap. 20.1), o morador calcula uma **pontuação**:

```
pontuação = urgência das necessidades atendidas
          × gosto pessoal (traços, pecados, cap. 5.6)
          × ajuste ao plano do dia e às metas
          × contexto (lugar, hora, clima, quem está vendo)
          × custo (dinheiro, tempo, esforço, risco, vergonha)⁻¹
          + hábito (bônus para o que ele costuma fazer ali)
          + ruído pequeno (para não ser robô)
```

A melhor ação vence, com uma pitada de sorteio entre as melhores. Os pesos ficam em JSON
(`activities.json`, `traits.json`, `sins.json`) e são ajustáveis sem mexer no código.

## 33.3 O planejador do dia

Ao acordar, o morador monta o dia em blocos:
1. **Fixos**: trabalho, escola, culto, consulta, jogo marcado.
2. **Obrigações**: comprar comida se a geladeira está vazia, pagar a conta que vence,
   buscar o filho.
3. **Vontades**: o que as necessidades e os gostos pedem (praia se faz sol, bar se é
   sexta, academia se é atleta).
4. **Deslocamentos** entre os blocos, com o meio de transporte real (a pé, ônibus, carro,
   moto) e o tempo do trânsito naquela hora.

O plano é **refeito** quando: chove, o ônibus atrasa, um amigo chama, o chefe manda
ficar até mais tarde, alguém morre, o jogador interfere. Na camada "Cidade" (cap. 7.3)
o plano roda sozinho, sem custo de quadro a quadro.

## 33.4 Relações em números

Cada par que se conhece guarda: afeto, confiança, atração, respeito, medo, rancor,
intimidade, dívida (dinheiro e favores) e **histórico** (lista de eventos que os dois
viveram). Regras de evolução:
- **Decaimento**: sem contato, afeto e intimidade caem devagar; rancor cai mais devagar
  ainda; trauma não cai.
- **Assimetria**: o que A sente por B não precisa ser o que B sente por A.
- **Transitividade fraca**: amigo do meu amigo começa com um pouco de confiança; inimigo
  do meu irmão começa com rancor.
- **Limiares** mudam o tipo de relação (colega → amigo → melhor amigo; ficante →
  namorado), sempre com um evento visível (um abraço, um pedido, uma briga).

## 33.5 Memória

- Cada memória: **quem**, **o quê**, **onde**, **quando**, **fonte** (vi, ouvi, li),
  **emoção** e **peso**.
- Peso decai com o tempo; memórias reforçadas (contadas de novo, revividas) ficam.
- **Distorção** a cada repasse: números crescem, detalhes trocam, culpados mudam conforme
  o preconceito e o afeto de quem conta.
- Limite por pessoa (~200 ativas); as fracas viram "resumo" ("já vi esse cara arrumar
  briga") e as fortes ficam para sempre.

## 33.6 Informação viajando pela cidade

- **Fofoca**: em cada conversa há chance de passar uma memória, maior se for escandalosa,
  recente, e se os dois têm intimidade. Velocidade calibrada por bairro (cap. 1.2).
- **Mídia**: o jornal e a TV pegam os eventos mais graves e os espalham para a cidade
  inteira no dia seguinte, com a versão da polícia.
- **Rede social**: quem filmou posta; viraliza conforme o choque e a fama dos envolvidos.
- **Polícia**: a informação que chega à polícia vira prova com qualidade (cap. 4.9).

## 33.7 Economia doméstica e de empresas

- **Cada casa** tem orçamento: salários, bicos, pensão, aposentadoria, Bolsa do governo;
  gastos com aluguel, comida, luz, água, gás, transporte, escola, lazer, dízimo, vícios,
  dívidas. Sobra vira poupança; falta vira corte, empréstimo, atraso, despejo ou crime.
- **Cada empresa** tem caixa, estoque, preço, funcionários, clientes, fornecedores,
  impostos; quebra se perde dinheiro por meses; contrata quando lucra.
- **Preços** se ajustam devagar com oferta e procura e com choques (crise, greve, seca).
- **Dinheiro circula de verdade**: o salário do porteiro vira o pão da padaria, que vira
  o salário do padeiro. O total de dinheiro no mundo é contabilizado (sem dinheiro
  surgindo do nada, exceto governo e banco, com regras).

## 33.8 Decisão de cometer crime

O crime é uma ação como outra, com pontuação própria:
`necessidade (dinheiro, raiva, vício) × oportunidade (alvo fácil, sem testemunha, à noite)
× disposição (traços, pecados, histórico, grupo) ÷ medo (polícia perto, castigo, fé, família)`.
Assim o crime cresce com a crise, com a falta de polícia e com a facção forte, e cai com
emprego, iluminação e comunidade unida, sem nenhum número fixo de "crimes por hora".

## 33.9 Consistência entre camadas

- Toda transição de camada (cap. 7.3) **preserva estado**: posição, ação em curso,
  necessidades, objetos nas mãos.
- Eventos resolvidos na camada "Cidade" (uma briga longe do jogador) produzem o mesmo
  tipo de consequência que na camada "Perto" (ferido no hospital, memória, notícia).
- Teste automático: rodar um bairro inteiro em "Perto" e em "Cidade" por 24 h e comparar
  as estatísticas (devem ficar próximas).

## 33.10 Ajuste e depuração

- **Painel de depuração** (só para desenvolvimento): clicar em qualquer morador mostra
  camadas de decisão, pontuação das ações, plano do dia, relações e memórias.
- **Telemetria da simulação**: gráficos por cidade e bairro de emprego, renda, crime,
  humor médio, nascimentos, mortes, mudanças; alerta quando algo foge do esperado.
- **Sementes reproduzíveis**: o mesmo mundo com a mesma semente gera os mesmos fatos,
  para reproduzir e corrigir erros.

## 33.11 Um dia na vida (quatro moradores, hora a hora)

Exemplos gerados pela simulação, para calibrar se a vida parece real.

**Jaqueline Souza, 34, diarista, Morro do Farol** (mãe solo, 2 filhos, evangélica)
| Hora | O que faz |
|---|---|
| 5h20 | acorda, faz café, prepara o almoço das crianças |
| 6h10 | leva os filhos à escola no pé do morro |
| 6h40 | desce a escadaria, pega o ônibus 12 para a Orla (em pé) |
| 7h30–15h | faxina no 802 do Edifício Princesa do Atlântico; a patroa desconfia de um anel sumido |
| 15h20 | volta de ônibus; fofoca com a vizinha no ponto |
| 16h | busca os filhos, passa no mercadinho (pede fiado) |
| 19h30 | culto na Chama Viva |
| 21h30 | novela, conversa com o filho sobre o menino da boca que anda chamando ele |
| 22h40 | dorme |

**Dr. Fernando Leal, 52, diretor da Santa Casa, Jardim Marapé** (casado, viciado em jogo)
| Hora | O que faz |
|---|---|
| 6h30 | corrida no calçadão |
| 8h–13h | reuniões no hospital; corte de verba; discussão com a enfermeira-chefe |
| 13h | almoço com um fornecedor (propina discreta) |
| 14h–18h | cirurgia, plantão de supervisão |
| 19h | diz à esposa que vai a um congresso; dirige para Serra Azul |
| 21h–3h | cassino do Palácio das Hortênsias; perde R$ 18 mil |
| 3h30 | dorme no hotel; mensagem do agiota da Liga |

**Kauã Pereira, 22, piloto de lancha, Ribeira do Norte** (solteiro, sonha com a capital)
| Hora | O que faz |
|---|---|
| 9h | acorda tarde no flutuante; café com tapioca |
| 11h | leva turistas para ver o encontro das águas |
| 15h | chuva; joga sinuca no cais |
| 18h | buscar "encomenda" para os Barqueiros, sem perguntas |
| 22h | Balsa Lua Cheia; flerta com uma turista de Nova Paulânia |
| 2h | volta de lancha sem luz; quase bate num tronco |

**Seu Abílio Gouveia, 66, dono do bar Âncora, Porto** (viúvo, ex-estivador)
| Hora | O que faz |
|---|---|
| 10h | abre o bar; recebe a cerveja |
| 12h | almoço de PF para os estivadores |
| 15h | cochilo na cadeira atrás do balcão |
| 18h | turno do porto vira, bar lota |
| 23h | briga entre dois caminhoneiros; separa no grito |
| 2h | fecha; conta o caixa; guarda o envelope que o fiscal deixou para o "amigo" |

# IA dos NPCs e conversa procedural

Tudo offline, sem modelo de linguagem: o jogador escreve o que quiser e cada pessoa responde pela
personalidade, pelo humor, pela memória do que você já fez e pela relação com você e com os colegas.
Código em `scripts/ai/`, conteúdo em `data/ia/`. Teste: `godot --headless --path . -- --tool=ia_test --empresa=agencia`.

## Perfis individuais

Pergunte “Como você prefere trabalhar?” a alguém da equipe. Diego, na agência, quer receber o
erro por escrito e pôr o fone depois do almoço. Renata quer reunir as áreas antes de confirmar um
prazo. Cada uma das 72 pessoas do elenco tem objetivo, fala, horário e pedido próprios em
`data/ia/personalidades.json`, por empresa e identificador. A ficha usa `sim.ai.personality(e)`
para ler o título (`title`), a meta (`goal`), a rotina (`routine`), como abordar a pessoa
(`approach`) e a razão da ação atual (`reason`).

- Os nove estilos em `data/ia/estilos.json` definem tendências de atividade e atitudes da chefia
  que fazem diferença. O efeito adicional de cada reação vale uma vez por turno e fica no diário.
- No horário preferido, a pessoa tenta encaixar a atividade nos próximos 80 minutos. A escolha
  depende das necessidades e das vagas. Só recebe o alívio de estresse ao chegar e começar.
- A pessoa pode ir até a chefia para propor um ajuste. “Sim” dá prioridade e estende a janela
  disponível. “Não” reduz a satisfação e mantém a prioridade habitual. Há um intervalo de duas
  horas entre esses pedidos no escritório.
- Quem chega depois da montagem da equipe ganha um estilo pela biografia ou pelos traços e um
  horário próprio. Nos primeiros 170 minutos de presença pode procurar alguém da equipe antiga
  que esteja trabalhando e disponível. O acolhimento concluído diminui o estresse, aumenta a
  motivação e deixa uma lembrança que pode surgir se você perguntar sobre quem ajudou.
  Cada colega pode orientar uma pessoa por dia.

Em `data/funcionarios/` e nos trechos de biografia de `data/geracao.json`, `vida_fixa` registra
informações conhecidas da vida da pessoa, como estado civil e número de filhos. A geração aplica
esses fatos depois dos sorteios para preservar a ordem do elenco. As edições do jogador continuam
tendo prioridade.

Rode `godot --headless --path . -- --tool=individuality_test` na pasta do projeto para testar
os perfis, as duas respostas ao pedido em sala e a integração nas três empresas.

## Conversa livre e compromissos

A janela oferece frases editáveis. Escolher uma só preenche o campo. A pessoa ouve a fala quando
o jogador envia. O diálogo funciona localmente com vocabulário e réplicas de
`data/ia/dialogo_continuo.json`, além das tabelas de intenções e de voz. Uma frase fora do
vocabulário pode levar a um pedido de esclarecimento.

- Pergunte “Como você está?”. Cansaço, hora do dia, fome, confiança, uma bronca recente e
  atrasos mudam a resposta. Quando alguém retribui a pergunta, “Dia difícil” pode levar a uma
  conversa em que o NPC escuta o chefe. Uma recusa encerra o assunto.
- Pergunte sobre um colega e continue com “E por quê?”. A pessoa considera a relação e se
  lembra de acolhimento, apoio ou revisão. Depois de uma decisão da história, “O que você
  achou da reunião?” abre a perspectiva de quem estava lá.
- Diga “Como posso ajudar?” e depois “Vamos revisar agora” ou “Amanhã às 10h15”. O primeiro
  caminho alivia o estresse e acelera o trabalho por 45 minutos. O segundo marca a revisão.
  Quando o NPC pede uma pausa, a autorização aumenta a prioridade dela nos 35 minutos seguintes.
- “Como está a tarefa?” consulta a entrega atual. “Pode entregar amanhã às 11h30” altera o
  prazo dela mantendo o progresso. Perguntar sobre um projeto usa o progresso e o prazo reais.
  “Projetos” e “Projeto 2” continuam sendo atalhos para a lista e a seleção no computador.
- “Prometo um aumento amanhã às 11h” cria um compromisso. Só a concessão de fato do reajuste
  resolve a promessa. Perguntar ou conversar sobre bônus ou aumento não equivale a concedê-los.
- “O que combinamos?” retoma o acordo. A pessoa pode procurar a chefia na hora marcada.
  É possível remarcar uma vez ou cancelar. Após uma hora de atraso, a pessoa registra a
  quebra da promessa. Avisar antes, faltar, cumprir e voltar tarde afetam a relação de
  formas diferentes. A reparação tardia fica disponível por três dias.

A pergunta em aberto expira ao fechar o chat ou mudar de dia. O assunto, os compromissos
e os efeitos na relação acompanham a pessoa entre os dias da mesma partida em
`Employee.mente.dialogo`. O histórico de chat em disco guarda apenas a intenção,
a resposta do personagem e a referência de projeto. Ela não restaura compromissos ativos
quando se inicia outra partida.

Use `godot --headless --path . -- --tool=dialogue_test` para percorrer os caminhos nas três
empresas. `office_chat_test` verifica a janela e o computador. `story_dialogue_test` cobre
a conversa sobre cada decisão do enredo.

## O que cada pessoa sabe sobre o expediente

Em **Ações → Conversar por texto**, pergunte “O que rolou hoje?” ou “Como foi seu dia?”.
Se houve um episódio, dá para seguir com “Quem te contou?”, “Quando foi?”, “O que você achou?”
e “E no seu trabalho?”. “Mais alguma coisa?” busca o episódio anterior. “E ontem?” retoma o dia anterior.

- Uma testemunha visual pode identificar a pessoa envolvida. Quem só ouviu a conversa admite
  que não viu a cena. Uma história contada por um colega preserva a fonte e a incerteza sobre
  o horário. Áreas de privacidade e pessoas fora do escritório ficam de fora.
- Os colegas podem comentar uma novidade pública em uma pausa. O conhecimento passa ao outro
  somente no fim de uma conversa aceita. O colega que ouviu o relato não o retransmite.
  Cada pessoa inicia no máximo um comentário concluído por dia. Conflitos pessoais,
  constrangimentos, saídas e correções individuais ficam fora desses comentários.
- “E a brincadeira?” lembra a atividade da chefia. “O que você achou?” considera a reação
  individual na hora da ação. “E sua entrega?” consulta envio, correção ou aprovação pelos
  computadores. Só entram o projeto e a etapa, sem copiar instruções, anexos ou falas digitadas.
- O cargo, a forma de trabalhar, o estresse e a confiança mudam a resposta. Um pedido de pausa
  ou concentração pode ser aceito ou recusado. A autorização favorece a próxima atividade
  por 35 ou 50 minutos de jogo, respectivamente. A concentração também afeta a produção real.
- Cada pessoa recorda até dez episódios do dia atual e dos três anteriores. A memória é salva
  por empresa junto com os vínculos. Os vocabulários e as falas ficam em
  `data/ia/acontecimentos.json`. Para conferir a integração das três empresas, execute
  `godot --headless --path . -- --tool=awareness_test`.

## Como uma fala vira resposta

1. **IntentParser** (`intencoes.json`): normaliza o texto (sem acento, abreviações de chat) e soma
   termos por intenção. Mede também o tom: grosseria, cortesia, carinho, conteúdo explícito,
   preconceito, grito, pressa. Acha colega citado pelo nome, horário de prazo e assunto pessoal.
   "Cadê o relatório, seu idiota?" vira cobrança com grosseria (cobra e xinga ao mesmo tempo).
2. **NpcMind**: memória de episódios (cada ação do chefe tem valência e força, esmaece com os dias;
   orgulho guarda rancor, empatia perdoa) e a postura de agora: raiva, gratidão, confiança, medo,
   carinho, intimidade, humilhação.
3. **Dialogue** (`respostas.json`): para a intenção (e o tema aberto: entrevista, demissão,
   abordagem...) pontua os atos possíveis com fórmulas e sorteia entre os melhores. O ato traz a
   consequência no jogo (acelera, chora, revida, queixa no RH, pede demissão, caso, tarefa,
   processo...). Quando a intenção corresponde a uma ação do chefe (`acoes_chefe.json`), os efeitos
   e as testemunhas vêm de lá (`OfficeSim.apply_boss_action`) e a reação vem da conversa.
4. **NpcVoice** (`falas_ia.json`): o ato vira fala no jeito da pessoa: registro formal, casual ou
   grosso (idade, cargo, empresa, raiva, medo), tiques de linguagem fixos por pessoa, gramática com
   `#partes#` e campos da vida dela (`{pet}`, `{time}`, `{o_rival}`, `{tarefa}`...), concordância
   com quem fala `(a)` e com o chefe `[o|a]`. Frases que precisam de um campo que a pessoa não tem
   (sem pet, sem filho) não são sorteadas.

Gancho para modelo de linguagem local: `Dialogue.backend` recebe `(prompt, fala_base)` e devolve a
fala reescrita; o prompt sai de `persona_prompt()` com os limites de conteúdo. As regras continuam
decidindo o ato e a consequência, então o jogo fica igual com ou sem modelo.

## Rotina e decisões próprias (NpcAI)

- **Agenda do dia** (`iniciativas.json`, `rotina`): reunião, café, almoxarifado, impressora com
  hora marcada conforme cargo e traços. Vira bônus forte na atividade certa naquela janela.
- **Presença do chefe**: quem está enrolando pode disfarçar quando você chega (larga o celular,
  volta para a mesa e finge trabalho, que rende só 35%), avisar o colega ("disfarça, o chefe tá
  vindo"), ficar nervoso. Com você parado perto por minutos: disciplinado rende mais, ansioso erra,
  orgulhoso se irrita ("vai ficar aí me olhando?").
- **Iniciativas**: a cada meia hora cada pessoa pode decidir vir até você pedir aumento, folga,
  reclamar de colega, entregar tarefa, flertar (só quem tem interesse de verdade), contar fofoca,
  pedir ajuda ou puxar papo; ou ir ao RH sozinha quando a mágoa acumula. Quem vem fala a abertura
  e espera dez minutos. Ignorar um pedido de trabalho pesa. Convites pessoais podem expirar sem punição.
- **Tarefas por conversa**: "preciso que você faça a planilha até as 15h" vira tarefa com prazo,
  tamanho em horas de trabalho e qualidade. A pessoa aceita, reclama, negocia prazo ou recusa;
  depois vem entregar. Atraso aparece no feed.

## Apoio e revisão entre colegas

Uma pessoa que viu o chefe xingar ou humilhar alguém pode procurar esse colega na próxima pausa.
Empatia, amizade, medo, estresse e a lembrança de ajuda recebida influenciam quem toma a iniciativa.
Quem só ouviu a bronca não sabe quem estava envolvido. A intenção dura até 135 minutos de jogo e
pode perder a vez para necessidades urgentes ou um compromisso.

Diante de uma entrega difícil, o funcionário pode pedir uma revisão a alguém mais experiente. A
escolha considera habilidade, confiança, respeito profissional, afinidade e distância. O colega
pode recusar, por exemplo se estiver esgotado. A revisão só rende um ganho de produtividade se a
conversa terminar com a ajuda aceita. O ganho começa em 12% e diminui até zerar em 65 minutos de
jogo. Cada pessoa pode pedir uma revisão por expediente.

O apoio reduz o estresse e melhora o humor de quem o recebeu. Tanto o apoio quanto a revisão ficam
na memória social da empresa. Durante os três dias seguintes, uma pergunta como “O que você acha
da Bruna?” pode trazer esse episódio de volta se a Bruna tiver ajudado a pessoa com quem você fala.

Os pesos e prazos ficam em `data/ia/iniciativas.json` e os diálogos em `data/social_dialogue.json`.
Rode `godot --headless --path . -- --tool=peer_support_test` para verificar a cooperação, as recusas,
as interrupções, as áreas privadas e um expediente espontâneo em cada empresa.

## Vínculos no expediente

Selecione uma pessoa presente e abra **Ações → Vínculos**. Em **Amizade** é possível conversar,
agradecer ou chamar a equipe para almoçar. **Interesse** reúne flerte, convite, namoro e término.
**Limites** permite reconhecer uma recusa, pedir desculpas ou oferecer mediação quando há um
mal-entendido. Quem recebeu uma denúncia pode oferecer apoio sem reunir os envolvidos.

O chefe se aproxima antes de agir. A simulação mantém os participantes no lugar durante as falas.
A opção **Conversar por texto** também faz a aproximação e pausa o relógio ao abrir. A ficha e
o chat compartilham as decisões em `sim.bonds`. As falas e intenções ficam em
`data/ia/vinculos.json`. Experimente “Estou a fim de você”, “Quer sair comigo?” e “Não vou insistir”.

- Um convite pessoal pode partir da equipe. Aceite ou recuse pela ficha ou responda no chat.
  Um encontro aceito é resolvido na mudança de dia se a pessoa ainda quiser. A proposta de
  namoro é uma escolha posterior. Estresse, medo, compromissos e confiança podem mudar a resposta.
- A recusa continua valendo após pedidos de desculpas. Insistir pela ficha exige confirmação
  e gera uma queixa. A reincidência pode abrir um processo. Testemunhas podem oferecer apoio.
- Entre colegas, as escolhas de cada dupla dependem dos sentimentos nas duas direções.
  Ambas as pessoas podem desistir até a conclusão da conversa. Depois de uma recusa, uma
  insistência registrada interrompe o contato daquela dupla. O conteúdo fica em `data/ia/colegas.json`.
- `sim.encounter("boss")` e `sim.encounter(id)` fornecem o par, a orientação, o turno de fala,
  o tempo e a reação à animação e à câmera. O retorno é vazio enquanto a pessoa só está a caminho.

Execute `godot --headless --path . -- --tool=bonds_test` para percorrer a ficha, os diálogos,
as mudanças de dia, os conflitos e os expedientes autônomos nas três empresas.

## Temas de conversa

- **Demissão**: "você está demitido" abre a conversa; a explicação, o consolo, o xingamento ou o
  "mudei de ideia" mudam o fim (sai em paz, sai chorando, procura advogado, susto que fica).
- **Entrevista** (`Interview`): candidato com personalidade própria; pode exagerar a experiência,
  ficar nervoso, se ofender com pergunta indevida (filhos, gravidez, religião) e recusar a proposta.
  As anotações mostram o que você percebeu.
- **Romance** exige interesse mútuo. Um convite para ficar a sós requer um casal disposto a
  continuar e preserva o corte de cena (`private_scene`). A pessoa pode recusar em qualquer etapa.
- **Família** (`familia.json`, papéis `conjuge` e `filho`) e **modo funcionário** (papel
  `chefe_npc`): mesmas regras, outras tabelas. O filho só tem conversa de família.

## Interface com as outras partes

Para a estrutura (vagas, contratação, salas, interação):

- `sim.ai.candidates(n)` devolve fichas de candidatos; `sim.ai.interview(ficha)` devolve uma
  `Interview`: `ask(texto)`, `done`, `result` = `{status: contratado|dispensado|recusou|foi_embora,
  ficha, salario, anotacoes, percebido}` e o sinal `finished`. A ficha serve para
  `Employee.from_data` (falta a mesa). Vaga, folha e entrada do novo funcionário ficam com quem chama.
- Demissão conversada chama `OfficeSim._fire` e emite `sim.ai.fired(id, processo)`.
- `sim.ai.boss_private_moment(persiana_fechada, porta_fechada)`: a gag do chefe sozinho na sala. Só
  calcula se alguém bate, entra ou vê pelo vidro, e a fofoca depois. Nada é mostrado.
- `sim.ai.private_scene(id, lugar)`: a tela deve cortar (fade) e voltar com os dois arrumando a roupa.
- `sim.ai.approached(id, texto, tipo)`: alguém veio falar com você (ícone, som, atalho para o chat).
- Tag de móvel `almoxarifado`: a atividade `buscar_material` passa a valer quando a sala existir.

Para personagens e animação: `e.mente["chefe_perto"]`, `e.mente["vigiado"]` (minutos) e
`e.mente["fingindo_ate"]` servem para olhar para o chefe, postura tensa e digitação nervosa.

## Metas e vida fora do expediente

Abra **Perfil → Planos pessoais** para acompanhar uma meta em etapas. Na conversa,
experimente “Qual é sua meta?” e “Qual o próximo passo?”. Se a pessoa pedir tempo,
“Pode sim” antecipa e aumenta a prioridade da atividade daquele dia. O progresso
só conta depois de trabalhar no local ou concluir uma conversa aceita. A meta
seguinte pode depender de um hobby. Nesse caso, a pausa no escritório ajuda a
descansar, e o avanço depende de reservar a noite.

Cada pessoa pondera cansaço, saudade, compromissos, tempo de deslocamento, afinidade
e interesses. Pode mandar uma mensagem para casa na pausa ou procurar uma amizade
de fora do trabalho. Dois colegas só combinam de sair se ambos quiserem e nenhum
tiver imposto um limite. No dia seguinte, podem retomar a experiência entre si.
O descanso, as horas extras e a companhia da noite anterior afetam a chegada.

“Como foi sua noite?”, “Como vai a família?” e “Com quem você anda?” dependem
de confiança. A ficha revela os detalhes que a pessoa compartilhou. Pergunte
“O que aconteceu aqui?” a quem presenciou um incidente. Vítima e testemunhas
têm lembranças próprias, preservadas de comentários de corredor e dos PCs.

## Convite para jantar

Uma pessoa com quem você tem boa relação pode convidar você para jantar em casa.
O primeiro convite pode chegar na primeira manhã. Confira o aviso do escritório,
a ficha de quem convidou ou o relatório no fim do turno. Na conversa, use
“E o jantar?”, “Aceito o jantar”, “Hoje não vou ao jantar” ou “Cancela o jantar”.
A recusa é livre. Horas extras, afastamento, medo e incidentes podem cancelar
o convite. O jantar é uma visita entre colegas.

No relatório, confirme a visita ou siga para casa. À mesa, comente o prato,
pergunte sobre a vida da pessoa ou fale de trabalho. Alguns anfitriões preferem
deixar as metas para o expediente. A pergunta “E o jantar de ontem?” retoma a
escolha. A reação e a memória da visita são aplicadas uma vez.

Os dados ficam em `data/ia/vida_autonoma.json`, `data/ia/acontecimentos.json` e
`data/ia/jantares.json`. A memória social guarda o progresso, as últimas quatro
noites e a visita mais recente por pessoa e por empresa. Os testes headless
`--tool=personal_life_test` e `--tool=dinner_test` percorrem as três empresas.

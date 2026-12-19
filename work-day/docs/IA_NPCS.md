# IA dos NPCs e conversa procedural

Tudo offline, sem modelo de linguagem: o jogador escreve o que quiser e cada pessoa responde pela
personalidade, pelo humor, pela memória do que você já fez e pela relação com você e com os colegas.
Código em `scripts/ai/`, conteúdo em `data/ia/`. Teste: `godot --headless --path . -- --tool=ia_test --empresa=agencia`.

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
  e espera dez minutos; o chat abre com aquele assunto. Ignorar pesa.
- **Tarefas por conversa**: "preciso que você faça a planilha até as 15h" vira tarefa com prazo,
  tamanho em horas de trabalho e qualidade. A pessoa aceita, reclama, negocia prazo ou recusa;
  depois vem entregar. Atraso aparece no feed.

## Temas de conversa

- **Demissão**: "você está demitido" abre a conversa; a explicação, o consolo, o xingamento ou o
  "mudei de ideia" mudam o fim (sai em paz, sai chorando, procura advogado, susto que fica).
- **Entrevista** (`Interview`): candidato com personalidade própria; pode exagerar a experiência,
  ficar nervoso, se ofender com pergunta indevida (filhos, gravidez, religião) e recusar a proposta.
  As anotações mostram o que você percebeu.
- **Romance**: só com interesse real e sem plateia. Flerte correspondido vira caso; convite para um
  lugar reservado leva a beijo e amasso com **corte de cena** (sinal `private_scene`). Quem passa
  pode flagrar: fofoca, ciúme de quem gostava de um dos dois, queixa no RH. Insistir depois de um
  não, ou falar coisa explícita para quem não quer, é assédio (queixa, processo, multa).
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

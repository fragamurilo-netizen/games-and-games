# Estrutura do Work Day

Como o jogo se organiza por baixo, para as três frentes (estrutura, IA dos NPCs, gráficos)
trabalharem ao mesmo tempo sem pisar uma na outra. Tudo aqui roda sem tela e tem teste:
`godot --headless --path work-day -- --tool=estrutura_test`. Fotos: `--tool=estrutura_shot`.

## O ciclo do dia

1. Escritório: o expediente roda no OfficeSim (como antes).
2. Fim do dia: o relatório fecha e o botão leva para casa (`game.gd: _go_home`).
3. Casa: HomeSim com família, objetos e tarefas. Hoje é uma tela de painel; a casa 3D usa a mesma
   planta (`data/casa.json`) e entra pela frente de gráficos.
4. Dormir termina o dia; de manhã, "Ir para o trabalho" no carro volta ao escritório
   (`_back_to_work`: `sim.next_day()` e `StructureBridge.on_next_day()`).

`Campanha` (autoload, `scripts/core/game_state.gd`) guarda a cena atual, o papel, as necessidades
do jogador (fome, sede, energia, higiene, bexiga, humor, estresse), as opções e o salvamento.

## Papéis: chefe hoje, funcionário depois

`data/papeis.json` + `PlayerRole`. A interface pergunta `Campanha.role.can("contratar")` em vez de
supor que o jogador é o chefe. O papel `funcionario` já existe (trancado), com mesa livre, tarefas
vindas do gestor e ações próprias. Para ligar o modo funcionário falta: um NPC no lugar do chefe
(o "gestor") e as tarefas chegando no computador do jogador.

## Objetos e privacidade

`InteractionSystem` (`scripts/world/interaction_system.gd`) lê `data/interacoes.json` (escritório e
estacionamento) e `data/casa.json` (casa). Cada objeto tem estado (aberta, fechada, trancada) e
verbos com minutos, efeitos nas necessidades, o que quem vê entende (`visto_como`) e o efeito padrão
em quem viu (`testemunha`).

- Sala do chefe: porta (abrir, fechar, trancar), persiana (vidro e fachada), janela, computador
  (abre o PC que já existe), mesa (comer marmita), frigobar, sofá (cochilar) e os momentos a sós.
- Lugares reservados: sala do chefe, arquivo, servidor, o carro e o quarto do casal em casa. Uma
  sala fica reservada quando porta, persiana e janela estão fechadas e não há mais ninguém dentro.
  Porta só fechada (sem trancar) tem chance de alguém abrir e flagrar.
- Porta trancada bloqueia a passagem na grade de caminhada.
- Conteúdo adulto: beijo e amasso consentidos entre adultos e a piada do chefe sozinho acontecem
  só com corte de cena (`SceneCut`), fora de quadro. O banho tem corte de câmera. Nada de nudez ou
  sexo mostrado ou descrito. A opção "Censura com mosaico" (aba Opções) cobre a tela antes do corte.

## RH: contratar, entrevistar, demitir

`HrSystem` (`scripts/sim/hr_system.gd`) com regras em `data/rh.json`.

- Folha: pessoas, total do mês e por dia de expediente.
- Vaga: escolhe o cargo, paga o anúncio, reserva uma mesa livre. Candidatos (gerados pelo mesmo
  StaffGen do elenco, sempre adultos) chegam em 0 a 2 dias e esperam na recepção.
- Entrevista: até três perguntas e um tom. Pergunta inadequada e cantada podem virar queixa e
  baixar a reputação. A entrevista revela habilidade, pretensão e traços.
- Proposta: chance de aceitar pela pretensão, reputação, fama do chefe e impressão. Aceitou, começa
  no dia seguinte numa mesa livre e ganha corpo no escritório.
- Demissão: mostra a estimativa de rescisão (saldo, aviso, férias, 13º, multa do FGTS) e cobra o
  valor do OfficeSim.

## Ganchos para a IA dos NPCs (frente 2)

| Gancho | Onde | O que recebe e devolve |
|---|---|---|
| Conversa da entrevista | `HrSystem.interview_provider` | `(candidato, {perguntas, tom})` -> `{falas, impressao, revelado, queixa}` |
| Conversa da demissão | `HrSystem.dismissal_provider` | `(Employee, justa_causa)` -> `{falas, reacao}` |
| Conversa em casa | `HomeSim.talk_provider` | `(membro, tópico)` -> `{fala, afeto, estresse}` |
| O chefe fez algo com um objeto | sinal `StructureBridge.boss_object_action(result)` | `seen_by {id: seen/heard}`, `visto_como`, `flagrado_por`, `partner` |
| Quem vê o quê | `InteractionSystem.witnesses` | já usa `OfficePerception.gather`; persiana e porta reduzem "seen" para "heard" |
| Contratados e demitidos | sinais `HrSystem.hired(Employee)`, `dismissed(id, custo)` | para fofoca, reação de amigos, clima |

O efeito padrão em quem viu (respeito, medo e uma memória "Viu o chefe ...") já é aplicado; a IA pode
somar reação e fala por cima.

## Ganchos para os gráficos (frente 3)

- `StructureViews` desenha persiana e folha de porta com caixas simples; trocar o desenho não mexe
  na lógica (escuta `state_changed`).
- A forma `caixas` em `data/moveis_extra.json` dá móveis provisórios para a casa (cama, fogão,
  chuveiro, carro, casinha do cachorro, cortador). A frente de gráficos pode criar formas próprias
  em `furniture.gd` e só trocar o campo `forma` da receita.
- A casa 3D: `OfficeBuilder` já desenha qualquer planta no formato de `casa.json`; falta pular o
  hall do elevador e a cidade de prédios para a casa, e pôr a família em corpos.

## Salvamento

`Campanha.save_game()` junta RH, objetos e casa (cada sistema se registra com `Campanha.register`).
Falta o OfficeSim (elenco, relações, projetos, dinheiro) entrar no save para dar para continuar
uma partida inteira; por isso o painel ainda não tem botão de carregar.

## Próximos passos

1. Casa em 3D com a família andando pela rotina.
2. OfficeSim no save e botão de carregar.
3. Andar de apoio (almoxarifado, depósito, refeitório) como parada do elevador, com gente
   trabalhando; hoje o andar da empresa já tem RH, copa e dois banheiros.
4. Modo funcionário: gestor NPC passando tarefas pelo computador.

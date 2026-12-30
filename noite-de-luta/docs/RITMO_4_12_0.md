# CagePulse MMA 4.12.0 — Ritmo de luta e decisões do córner

Godot 4.7.2 · Android 271 · Windows x64 · base 4.11.0 (`83e84334`).

## Uma troca para estudar

Em **CagePulse TV → Técnicas → Combinar**, abra **Exemplos → Contra-ataque**. Os dois primeiros socos encontram a guarda. A resposta começa antes de o braço do atacante terminar de voltar. Escolha 03 e treine a sequência. **Parar no 3º contato** congela o gancho no fígado. Mude a câmera, alterne entre 2D e 3D e teste o mesmo lance com bloqueio. Ao trocar de palco, a sequência recomeça e a pausa volta a ser programada para o contato escolhido.

O editor aceita de dois a cinco golpes do repertório em pé. Toque no nome para escolher família e golpe, no autor para passar a vez ao rival e na defesa para mudar o resultado daquele contato. A barra distingue os contatos de cada golpe. O palco recebe a fila inteira para ligar as poses. Reiniciar descarta as ações ainda na fila. As repetições não somam desgaste nas pernas e no corpo.

Na reprise de uma luta com gravação, abra **Leitura da luta** e escolha um golpe em pé. **Treinar resposta ao golpe** leva cópias das fichas ao estúdio. O ensaio propõe bloquear o golpe escolhido e responder. Edite a resposta com **Combinar**. Voltar preserva a gravação original. É uma alternativa de treino com resultados definidos pelo jogador. O placar oficial continua sendo o da simulação.

## Movimento e roupa

- A passagem da guarda ao jab e a volta do gancho partem da postura anterior. Na saída do chute circular, a flexão depende do bloqueio, do acerto e da altura do alvo. A perna não deve recolher do mesmo jeito ao acertar e ao passar no vazio.
- Na disputa no chão a ponte começa no quadril. Quem está por cima reage com os ombros e redistribui o peso. O fôlego altera a frequência de respiração progressivamente. A cabeça acompanha o tórax com atraso.
- A reprise mantém o instante de contato entre amostras e associa a pose 3D ao quadro que a gerou. O teste compara o tempo de contato com a versão anterior.
- O modelo duplo tem forro e barra independentes. Os cortes ganharam costura, faixa lateral e dobras orientadas pelo movimento. No boxe, o cós identifica o atleta e o tecido tem reflexo de cetim. Entre 34 configurações testadas a malha do calção variou de 3.180 a 11.266 triângulos. Antes eram 21.200. Isso reduz geometria, sem garantir uma taxa de quadros.
- Os ensaios usam atletas do próprio jogo. A roupa é deformada em tempo real a partir da pose e do corte. Ainda aparecem dobras escuras e sobreposições entre os atletas no chão. O visual continua estilizado.

### Medidas da sequência de 14 golpes

Deslocamento máximo entre quadros a 60 Hz, em unidades internas do palco. São medições de trechos específicos, com a mesma sequência em ambas as versões.

| Trecho | 4.11.0 | 4.12.0 |
|---|---:|---:|
| Entrada do jab em 3D | 0,8144 | 0,3326 |
| Retorno do gancho em 2D | 1,4621 | 0,4248 |
| Recolhimento do chute defendido em 2D | 1,7486 | 1,0708 |
| Recolhimento do chute defendido em 3D | 1,4967 | 0,5516 |
| Contatos exatos no histórico de cada palco | 10 de 14 | 14 de 14 |

## Córner

Em **Luta rápida**, **Noite de lutas** e **CagePulse TV**, escolha comandar o córner e defina de qual canto participar. Na carreira de MMA, abra **Roteiro do córner** no plano pré-luta. No boxe profissional, procure o roteiro no plano de intervalo.

Escolha um plano base e até duas condições, em ordem de prioridade. Por exemplo, peça recuperação se o gás baixar a 45% ou menos. Caso contrário, se o rival acertar cinco golpes a mais no round, pressione. Sem condição atendida, volta o plano base. O técnico trabalha com golpes, controle e fôlego do round terminado, sem acesso aos cartões. As escolhas viram instruções do próprio motor. O intervalo ainda permite editar o plano.

O quadro de resultados mostra a instrução de abertura e a diferença de acertos por round. Alterações durante o round também influenciam o resultado. A preferência local é separada entre MMA e boxe. O roteiro só entra em ação após confirmação. O boxe grava as ordens efetivamente usadas para a reprise. Na Noite, o relatório acompanha o resultado salvo.

## Projetos da casa

Na tela inicial da carreira há um projeto opcional por vez. O investimento sai do caixa na contratação. Os resultados são conferidos no fechamento semanal. Na quarta semana é possível manter o prazo de oito semanas, pagar por mais duas ou sair com reembolso parcial. As últimas seis decisões ficam no histórico.

| Cargo | Projeto | Objetivo |
|---|---|---|
| Empresário | Base | Contratar e manter duas promessas com até 23 anos no encerramento |
| Empresário | Preparo | Seis semanas com condição de pelo menos 93 e liberação para lutar |
| Empresário | Vitrine | Vencer uma luta com o atleta dentro do peso |
| Presidente | Revelações | Levar quatro atletas elegíveis da divisão para lutar na liga |
| Presidente | Casa cheia | Dois eventos com a categoria no card principal e pelo menos 70% de ocupação |

O painel mostra o saldo projetado. Ganhar moral ou reputação pode custar dinheiro até em um projeto bem-sucedido. A atividade fica junto ao apoio da carreira. O caminho sem projeto retorna antes de qualquer operação financeira ou sorteio.

## Verificação

Em uma pasta de dados de teste vazia, com Godot 4.7.2 na raiz de `noite-de-luta`, rode as provas abaixo. Use uma pasta separada para cada teste que navega pelas telas. As provas de navegação criam preferências e uma carreira descartável.

```bash
godot --headless --import
godot --headless -s res://tools/check_scripts.gd
godot --headless -s res://tools/standing_flow_probe.gd -- 2d
godot --headless -s res://tools/standing_flow_probe.gd -- 3d
godot --headless -s res://tools/technique_probe.gd
godot --headless -s res://tools/technique_probe.gd -- --spatial
godot --headless -s res://tools/feet_scan.gd
godot --headless -s res://tools/garment_3d_probe.gd
godot --headless -s res://tools/kit_fit_3d_probe.gd
godot --headless -s res://tools/shorts_impact_3d_probe.gd
godot --headless -s res://tools/house_projects_probe.gd
for prova in strike_drill_runner corner_board_runner house_projects_runner
do
  pasta=$(mktemp -d)
  XDG_DATA_HOME="$pasta" godot --fixed-fps 30 --audio-driver Dummy --resolution 1280x800 -s res://tools/design_shots.gd -- --runner="$prova" --out="$pasta"
done
```

- 1.104 scripts sem erro de carregamento. Catálogo a 30 Hz com 188 sequências por palco, 9.297 quadros em 2D e 10.958 em 3D. Na varredura dos pés, zero inversões em 36.516 quadros. As provas de roupa somaram 6.662 verificações.
- A prova do córner cobre os dois lados, regras em conflito, decisão manual, resultado persistido na Noite e repetição das ordens de boxe. O teste de contra-ataque pausou no terceiro impacto em ambos os palcos. As telas foram renderizadas em Linux com Mesa por software, em paisagem e retrato.
- O mundo rodou 52 semanas por cargo e o ensaio de combate executou 1.440 lutas. Os saves 4.1.1 e 4.3.0 abriram e avançaram quatro semanas. A impressão sequencial e paralela permaneceu `b98d3530451348ba` em 616 lutas. As escolhas dos projetos têm efeitos intencionais no mundo e no caixa.
- Em ensaio separado com a semente 2027, passar o mundo por JSON depois de quatro semanas e avançar uma semana produziu um estado aleatório diferente do mundo mantido na memória. O controle sem projeto também reproduziu a diferença. O saldo dos dois permaneceu igual na medição. Isso limita a reprodução exata do futuro após recarregar. Não invalida a reprodução das ações já gravadas.
- Há duas instâncias remanescentes avisadas pelo Godot na saída de testes de interface. A tradução para os demais idiomas continua incompleta. Não houve teste nativo no Windows, celular físico ou controle físico. As gravações com passo fixo permitem observar movimentos e não medem desempenho desses aparelhos.

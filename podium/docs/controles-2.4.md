# Controles e física na versão 2.4

## Como jogar

Em **Ajuda para jogar**, ligue **Ritmo com um botão** para marcar cada batida com a mesma tecla. O padrão é **C** ou **O** no teclado e o botão de ombro direito no controle. A trilha mostra o comando remapeado. Solte e toque outra vez a cada nota. Manter o botão apertado não gera novas passadas.

| Prova | Ação simplificada | O que continua manual |
| --- | --- | --- |
| Velocidade, barreiras e revezamento | Passada | Largada, salto, passagem e chegada |
| Saltos do atletismo, peso, disco e dardo | Aproximação ou giro | Marca, impulsão, encaixe e soltura |
| Natação livre e costas, inclusive no medley | Braçada | Saída, respiração, virada e chegada |
| Caiaque de velocidade | Troca de lado da pá | Frequência e força. As setas ainda permitem remar do lado escolhido para corrigir o rumo |
| Pentatlo moderno | Braçada, corrida de obstáculos e troca de mão nas barras | Muros, trave, rampa, esgrima e tiro |
| Judô | Alternância para escapar de uma imobilização | Direção da defesa de quem imobiliza e técnica de projeção |

O modo vem desligado. Na trilha alternada também é possível repetir a mesma seta ou o outro ombro. Apertar várias entradas juntas conta uma vez. Se duas notas estiverem na janela, prevalece a mais próxima do alvo. As sequências de movimentos distintos, como peito e borboleta, conservam os controles próprios.

## Lutas

No **boxe**, toque o próximo golpe durante a recuperação para combinar até três golpes. Aperte a guarda para desistir do próximo. Use a direção para baixo com o golpe para atingir o corpo. O recuo perde eficácia contra as cordas. O pêndulo evita golpes retos e o mergulho deixa passar os altos, com exceção do uper.

No **taekwondo**, a esquiva continua sendo o recuo. Um toque no fim da recuperação pode preparar a próxima ação. A técnica, o alcance, a entrada já iniciada e o movimento do rival afetam o contato. A base de quem recebe o golpe modula o deslocamento. A pontuação do colete e a saída de área seguem as regras da modalidade.

No **judô** e na **luta livre**, use a força acumulada na pegada para inverter o desequilíbrio. Na ajuda máxima de execução, solte a direção e toque o ataque para explorar o lado mais aberto. Uma direção mantida desde antes do aviso do rival permite bloquear com o botão de defesa. Escolher uma nova direção durante o aviso tenta um contragolpe. O anel muda de nome e de janela. No solo, a luta livre distingue defesa e reversão.

Na **esgrima**, toque curto para fintar, segure para levar o afundo até o fim. A espera pelo fim da ação anterior já conta na leitura da duração do toque. O toque duplo considera o alcance da linha escolhida e a aproximação das duas pontas em uma projeção de até 40 ms.

## Contratos de implementação

- `Ctl.Command` guarda um comando por lutador humano com a direção e a hora da prova. A entrada mais recente substitui a anterior. A janela vale 60, 115 ou 170 ms nos perfis Simulação, Competitivo e Acessível. A ajuda de execução permite níveis intermediários. Trocar de perfil de botões, pausar ou limpar a entrada invalida a espera. O robô não recebe antecipação.
- `Ctl.intent_direction()` aceita a última direção deliberada por 36 a 110 ms nos golpes, ataques de pegada, esgrima, devoluções de raquete e vôlei. Movimento contínuo, menus, guarda e temporização das notas leem a direção atual.
- `Rhythm.one_button()` consulta `ritmo_unico` apenas para humanos. Cada trilha opta explicitamente por `single_allowed`. O caiaque e as ações sem trilha consultam a mesma opção.
- A luta em pé integra a velocidade do par na pegada. O boxe contém ambos os corpos no ringue, inclusive depois da separação no canto. O taekwondo permite ultrapassar a área para o árbitro aplicar a penalidade.
- Corrida de fundo, águas abertas e bicicleta usam resposta lateral própria. Contato com vizinhos e bordas dissipa movimento contra o obstáculo. No esqui alpino e snowboard uma raspada na borda devolve só parte da velocidade lateral de entrada.
- Remo e caiaque integram arrasto cúbico entre dois meios impulsos. No remo, força e energia dependem da fração efetiva da puxada.
- `Bola` e `Voo` compartilham arrasto e efeito Magnus. A perda de giro depende da densidade e da velocidade em relação ao ar. A velocidade interpolada vem da derivada da curva de posição. A rolagem geral integra o atrito constante e viscoso até a parada. O modelo especializado do gramado continua a cuidar da passagem de deslizamento a rolamento.

## Validação local

O comando `bash tools/run.sh controle24_test` executa 79 verificações com entradas sintéticas e cenários numéricos. Cobre teclado, ombro do controle, cancelamento, cadência, barras, remadas a 30/60/120 Hz, alcance, contato, inversão de movimento e trajetórias dos 16 tipos de bola.

| Ferramenta | Resultado no Godot 4.7.2 sem tela |
| --- | --- |
| `controle24_test` | 79 verificações sem falhas |
| `reading_test` | 54 sem falhas |
| `comandos_test` | 17 sem falhas |
| `winter_test` | 295 sem falhas |
| `ball_test` | 399 sem falhas |
| `bola_campo_test` | 287 sem falhas |
| `fisica_test` | Referências de quique, voo e giro aprovadas |

O teste `duelo_test` mediu até 90 segundos por prova, com animação calculada e personagens simplificados. A maior variação da posição do quadril entre quadros foi 0,074 m no boxe masculino, 0,099 m no taekwondo feminino, 0,120 m na espada feminina, 0,209 m no judô masculino e 0,238 m na luta livre masculina. O limite da ferramenta é 0,25 m. A espada foi medida em nova execução após corrigir a tipagem de uma variável. Essas medições avaliam continuidade corporal. Sensação do controle físico, vibração e latência da tela exigem avaliação em jogo.

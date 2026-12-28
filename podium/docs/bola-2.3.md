# Bola, atletas e arbitragem na versão 2.3

## Como a ficha muda o jogo

O módulo `scripts/sports/ball_style.gd` lê o pé preferido em `pe` e usa `mao` nas fichas antigas. Cada campo aceita D ou E. O basquete e o handebol consultam a mão. O perfil acompanha o corpo do atleta que entra em uma substituição. Nenhuma escolha de perfil consome sorteios da partida.

No campo, na areia e no futsal, a bola rola com velocidade própria e perde velocidade de acordo com o piso. O atleta busca o ponto de encontro previsto. Na recepção, uma bola central favorece o pé dominante. Uma bola afastada pode exigir o outro pé. Velocidade de chegada, direção do passe, pressão e controle influenciam o quanto a bola escapa. Com o corpo parado e a bola mansa ao alcance, o atleta pode pará-la de sola.

Na preparação do chute ou passe, a animação considera a velocidade da bola conduzida. A técnica reduz a perda de precisão e potência no pé oposto. A corrida lateral e o giro incompleto prejudicam a precisão. Uma pessoa com perfil explosivo tende a dar toques mais curtos no tempo e passes mais firmes. O olhar acompanha a recepção e alterna entre bola, marcação e companheiros em movimento conforme a visão de jogo.

No basquete e no 3×3, o atributo de drible influencia a saída da finta, a altura da postura sob pressão e o tempo para reavaliar a mão segura. A leitura considera a trajetória do marcador. Com espaço, o jogador pode voltar à mão dominante. O quique em voo conserva o impulso mesmo se a mão muda de lado. A partida desenhada continua usando o acervo de movimentos. O teste sem esqueleto usa uma aproximação do contato e da cadência.

No handebol, o domínio começa pelo lado da mão preferida. A simulação sem desenho também executa o quique. A gravação de arremesso disponível ainda usa a mão direita. O cálculo de precisão e firmeza dos passes incorpora postura e perfil.

## Bola parada e disciplina

- O cobrador do escanteio é selecionado entre jogadores próximos da bandeira. Passe, distância e pé entram na avaliação. No campo, os melhores cabeceadores atacam a área e um jogador dá a opção curta quando há gente suficiente. A quadra e a areia têm alvos próprios.
- No pênalti de campo, os alvos de reposicionamento ficam fora da área e do arco. O juiz verifica as posições antes do apito, com limite de dez segundos para evitar travas. O goleiro volta à linha. Os cortes de TV podem mostrar o cobrador ou o árbitro com o cartão.
- Para decidir uma advertência, o árbitro considera a intensidade do choque, a abordagem por trás e a reincidência. As quatro opções de rigor continuam disponíveis. O segundo amarelo expulsa. Uma troca de jogador limpa as advertências daquele posto.
- Cada vantagem guarda a intensidade do contato. Duas vantagens consecutivas mantêm as duas avaliações disciplinares na parada seguinte. Se saírem vários cartões na mesma parada, o plano de TV mostra apenas o último. A apresentação usa o gesto de braço do árbitro e um cartão reutilizável posicionado na palma.

## Validação local

Godot 4.7.2, modo sem janela. Os testes abaixo foram executados durante a integração. Os ajustes finais no pé da recepção antecipada e dos voleios e na preferência de mão da finta vieram após essa bateria.

| Ferramenta | Resultado observado |
| --- | --- |
| `ballstyle_test` | 36 verificações, zero falhas. Inclui condução sem novo contato, domínio, preferências, quique, distância no pênalti, escanteio, cartões em sequência e visibilidade do objeto. |
| `conducao_test` | 45 verificações, zero falhas. Nos três pisos, zero perdas e zero quadros com a bola dentro do corpo. O medidor ainda detectou mudanças de rumo longe do pé, 9 por minuto no campo e 2 no futsal. |
| `control_contact_test` | Contato em passes e chutes com ambos os pés, pênalti após condução e 20 de 20 toques enquadrados em primeira pessoa, zero falhas. |
| `court_read_test` | 3.496 verificações, zero falhas. |
| `football_flow_test --hz=30` | 200 verificações, zero falhas em saídas, tiros de meta, laterais e escanteios pelos dois lados nos três pisos. |

Para repetir uma ferramenta, use `bash tools/run.sh ballstyle_test` ou substitua o nome pelo da linha desejada. As medições de contato são geométricas.

### Conferência em Vulkan

Use `bash tools/run.sh --foto ballstyle_shot --out=/tmp --q=1` para encenar um choque na área e registrar o plano do árbitro e a liberação da cobrança. Com `--red`, o defensor começa com um amarelo. A ferramenta verifica se o cartão entrou no enquadramento, se foi recolhido e se a área ficou livre ao apito.

A inspeção a 1280 × 720 em uma RTX 3060 revelou dois problemas. O aviso central de cartão cobria o árbitro e duplicava o letreiro. Agora o corte usa um único letreiro, com a infração e a advertência. A rotina de afastamento das faltas também desviava um defensor de volta para a área, mesmo com o destino correto. No pênalti o jogador segue o destino da cobrança, com verificação da posição real.

### Sincronização final de condução

A contagem regressiva podia ultrapassar o pico do gesto entre dois quadros. Agora o instante em que o pé dá o impulso também marca o pico do ajuste do tornozelo. O limite de velocidade da perna continua ativo. O teste `ballstyle_test` passou nas 45 verificações, incluindo preparação, impulso e saída do contato a 30, 60 e 120 Hz.

Para comparar com a versão anterior, use o mesmo teste nas duas revisões.

```bash
bash tools/run.sh conducao_test --ev=fut_m,fut_f,futsal_m,futsal_f,areia_m,areia_f --sd=1 --ver
```

Em cada prova, quatro atletas percorrem retas, viradas, freadas e círculos a 60 Hz. O teste registra cada quadro com mudança de velocidade horizontal superior a 0,9 m/s e mais de 20 cm entre a superfície da bola e os pontos medidos dos pés. As taxas por minuto abaixo são arredondadas pelo próprio teste.

| Versão | Campo M | Campo F | Futsal M | Futsal F | Areia M | Areia F | Total de quadros sinalizados |
|---|---:|---:|---:|---:|---:|---:|---:|
| 2.2.0, revisão `66278269` | 10 | 8 | 2 | 2 | 2 | 0 | 29 |
| 2.3.0 antes do ajuste do instante | 6 | 6 | 3 | 2 | 0 | 4 | 26 |
| 2.3.0 com ajuste | 0 | 2 | 0 | 0 | 0 | 1 | 3 |

O último ensaio passou nas 90 verificações sem perder a bola nem registrar entrada no corpo. Dos três quadros sinalizados, dois vieram de uma virada de 135° e uma volta no campo feminino. O terceiro veio de uma inversão de 180° na areia feminina, onde a referência anterior não tinha sinalizado nenhum. A medição usa pontos do esqueleto e cobre apenas esse percurso. Os resultados não representam uma frequência por partida.

Na ferramenta `bola_shot`, cada lance passa a começar com a bola em posição de saída e sem velocidade residual. A conferência em Vulkan abrangeu oito quadros de cada um dos quatro gestos de corrida, da condução ao chute.

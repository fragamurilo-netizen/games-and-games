# Posturas e apresentações 2.5

## Uso no Almanaque

O seletor percorre `Studio.POSES`. Chame `portrait(index, event)` em cada
quadro da ficha antes de `step`. A troca de pose mantém o mesmo atleta.
Ao sair da ficha o estúdio retoma o comportamento automático. O editor
mantém a posição de prova de roupa e pode tocar a corrida ao ajustar o
movimento.

| Opção | Comportamento |
| --- | --- |
| Modalidade | A prova define a base e a orientação de braços e tronco. |
| Retrato | Apoio assimétrico, ombros soltos e olhar na lente. |
| Braços cruzados | Os antebraços chegam em tempos e alturas diferentes. |
| Concentração | O atleta baixa a cabeça, aproxima as mãos e inspira. |
| Torcida | Um braço saúda a arquibancada e a outra mão vai ao peito. |
| Vitória | Flexão curta, giro de tronco e punho dominante para o alto. |
| Neutra | Os braços relaxam sem mudar o enquadramento da ficha. |

## Como a animação é composta

`scripts/anim/presentation.gd` contém 27 gestos. As 166 provas usam 18
bases técnicas compartilhadas por famílias. No atletismo, por exemplo,
os saltos pedem impulsão, os arremessos usam uma preparação de potência
e a corrida diferencia fundo e velocidade. Canoagem de velocidade e
slalom têm alvos de mãos diferentes. São poses para fotografia e
apresentação. A execução da prova continua no movimento técnico de
cada esporte.

`Athlete` resolve apoio dos pés, quadril, compensação da coluna, clavículas,
cotovelos, mãos e dedos com o mesmo esqueleto usado em jogo. Os alvos
usam proporções do corpo e o lado dominante. A perna de apoio, o tempo
do gesto e a amplitude variam com o perfil. Um braço que segura equipamento
permanece sob controle da prova. A preparação, a transferência do peso
e a extensão do braço têm curvas de tempo próprias. Com movimento reduzido
as poses do Almanaque mantêm o gesto final e o trio do menu fica neutro.

Em retrato, braços cruzados, torcida e vitória, a lente serve de alvo ao
olhar. A cabeça acompanha com atraso e o queixo desce cerca de quatro
graus. A expressão permite uma abertura leve das pálpebras e preserva
as piscadas. O editor não acompanha a lente quando a pessoa gira o modelo.

Na entrada em fila, a passada termina antes do gesto. O traço da ficha
define a saudação e o árbitro permanece neutro. Na vitória, esforço,
modalidade e personalidade influenciam o gesto antes da sequência de
comemoração. No futebol, o placar e o perfil variam o gesto durante a
corrida até a comemoração escolhida. Os companheiros próximos reagem
antes dos distantes. A escolha do editor e a regra do piso do futsal
continuam valendo.

## Verificação

Rode `bash tools/run.sh pose25_test` na raiz do jogo. O teste percorre
o cadastro de provas, verifica a variação de oito perfis e confirma
que as escolhas de gestos não consomem o sorteio global. Exercita as
27 poses e a troca para o editor em uma atleta canhota de 1,54 m e
um atleta destro de 2,01 m a 60 Hz. Verifica também o cruzamento dos
braços, a mão dominante no alto, a orientação da cabeça em relação à
lente e as transições.

| Amostra | Deslocamento lateral máximo do quadril em relação à pose inicial | Variação vertical máxima | Pico de velocidade do punho |
| --- | ---: | ---: | ---: |
| 1,54 m | 4,0 cm | 6,9 cm | 5,14 m/s |
| 2,01 m | 4,7 cm | 8,4 cm | 6,91 m/s |

Em ambas as amostras o deslocamento horizontal e o desnível na base
dos dedos do pé ficaram abaixo de 0,01 mm. As medidas são do esqueleto
em estúdio. A malha, o caimento do tecido e o contato entre braço e
tronco ainda dependem de conferência visual em diferentes biotipos.

Também passaram `stance_test`, `effort_test` e `festa_test`. Este último
acompanhou o encerramento de 100 m, salto em distância feminino,
arremesso de peso, tênis masculino, judô masculino e boxe feminino.

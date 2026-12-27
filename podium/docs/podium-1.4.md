# Podium 1.4.0

## Ler o adversário

Na apresentação, pressione esquerda ou direita. A linha **Técnica** mostra o plano preferido de cada adversário. Use cima e baixo para escolher o seu. Uma revanche conserva os atletas. O perfil tático depende da identidade, da especialidade e do temperamento do atleta. Trocar o uniforme ou a dificuldade não sorteia outro comportamento.

O catálogo usa 33 scripts de competição para 156 provas em 51 esportes. As regras e os comandos continuam específicos de cada modalidade. Nos confrontos, o lado 1 é o adversário atual na chave. Depois de uma classificação ou de uma troca de grupo, o plano acompanha a nova seleção.

| Provas | Consequência na disputa |
|---|---|
| Corridas de pista e revezamentos | A curva de aceleração e a perda de velocidade no final mudam. A calibração respeita a marca prevista do rival. |
| Fundo, ciclismo, águas abertas, triatlo e pentatlo | Arrancadas, gasto de energia e chegada. O pentatlo mantém a distribuição de esforço na natação e na corrida com tiro. |
| Piscina, remo e canoagem de velocidade | Cadência, impulso e desgaste na água. A calibragem de tempo já considera a escolha de cada rival. |
| Vela e slalom | Aumentar a velocidade em linha reta deixa menos margem para uma mudança de direção. |
| BMX de corrida e mountain bike | A relação longa aumenta o limite da pedalada, mas custa na retomada. |
| Campo, quadra e piscina em equipe | A largura de ataque, os apoios, a profundidade das rotas e os deslocamentos ao rebote dependem do esporte. Na reta final o placar pode se sobrepor à preferência da equipe rival. |
| Raquetes e vôlei | O arranque em direção à bola cobra fôlego. Um saque tenso reduz o tempo de defesa e amplia o erro lateral. |
| Boxe, taekwondo, judô, luta e esgrima | Cadência de golpes, custo de combinações, resistência à pegada e assimetria entre avanço e recuo. |
| Beisebol, softbol e críquete | Janela de contato, velocidade de saída e ângulo da rebatida. |
| Arco, tiro esportivo, skeet e golfe | Tempo da puxada, estabilidade da mira, troca entre pratos e dispersão do swing. |
| Ginástica, nado artístico e saltos ornamentais | Amplitude da série ou tempo de fechamento e abertura no ar, conforme o aparelho. |
| Saltos e lançamentos do atletismo | A chamada ou soltura mais agressiva aumenta o risco. Quem queimou sem obter marca válida tenta se garantir. |
| Levantamento de peso e hipismo | Progressão da carga e estabilidade na recepção. No hipismo, a velocidade de aproximação pesa nas faltas. |
| Escalada, skate e BMX livre | Risco de perder a agarra, custo do salto, exposição a quedas e escolha de arriscar depois de uma volta válida. |
| Surfe | A prancha se adapta melhor ou pior à velocidade da seção, medida na onda da bateria entre 6 e 22 metros do pico. |

Em algumas provas de julgamento, precisão e tentativas individuais, o jogo calcula as marcas dos demais competidores sem encenar todas as apresentações. Nesses casos o plano atua sobre o risco, a dispersão ou a escolha da tentativa. O controle do jogador continua separado do perfil gerado.

## Estatísticas

No resultado, Tab ou o atalho indicado para o controle abre a ficha. Cima, baixo, roda do mouse e botões na tela percorrem a lista. Esquerda e direita trocam de partida. A altura útil determina a quantidade de linhas em cada página. O dimensionamento também vale para texto ampliado.

- As lutas registram as ações quando começam e os contatos quando acontecem. Um afundo cancelado a tempo vira uma finta. Golpe contra a guarda e golpe efetivo são eventos diferentes.
- Os dados de vôlei incluem aces, recepção, levantamentos, toques no bloqueio e pontos ganhos em ralis com pelo menos seis contatos. O ataque de segunda conta uma vez.
- A corrida registra o sensor da largada. O pentatlo guarda os pontos das três primeiras etapas e a chegada da última. A ginástica separa dificuldade, execução e penalidades.
- Em provas individuais a ficha mostra o plano final do jogador. Nos confrontos mostra a escolha inicial, antes dos possíveis ajustes na pausa.

## Tempo, contatos e imagem

A cada leitura, o jogo divide o intervalo em passos de até 1/55 s. O primeiro recebe o deslocamento completo da mira e as ações daquele instante. Assim, mover e soltar o gatilho no mesmo quadro já usa a posição atualizada. O robô de testes decide e lê os comandos a cada passo da simulação. A 20, 30 e 60 quadros por segundo são três, dois e um passo de 1/60 s. A margem de 55 Hz evita duplicar o trabalho quando o monitor oscila pouco abaixo de 60 Hz. Não há acúmulo para o quadro seguinte. O limite prévio de 50 ms por quadro do jogo foi mantido. Em máquinas abaixo de 20 quadros por segundo a simulação ainda pode perder tempo em relação ao relógio real.

O braço conserva o plano de dobra do cotovelo perto da extensão. A mão da raquete se aproxima da empunhadura antes do impacto. No domínio de bola, a aproximação do pé usa a pose anterior em relação ao quadril. Os apoios e as batidas marcadas têm tratamento próprio.

No tênis, a câmera avisa a arquibancada da posição final após cada passo. O setor entre a lente e a quadra já fica oculto no primeiro quadro de um corte.

A luz direcional orienta o sol visível. No interior, refletores acompanham a estrutura do teto. A contribuição indireta varia com o piso. Mãos, joelhos, cotovelos e pés projetam contato de acordo com a posição e a distância da câmera. O nível gráfico controla a filtragem anisotrópica, a oclusão ambiente e a luz indireta em espaço de tela no Forward+. A pele, os olhos, os fios de cabelo, a barba e o tecido usam materiais revistos.

### Estabilidade dos pisos

A mesma ferramenta desenhou cada superfície em nove posições com deslocamentos de 1/8 de pixel a 640 × 360, qualidade Alta, Vulkan por software. A métrica é a raiz da média do quadrado da segunda diferença de luminância na sequência. Menor significa menos oscilação neste ensaio. Cada execução verificou 181 condições.

| Recorte | 1.3.0 | 1.4.0 |
|---|---:|---:|
| Campo de futebol | 1,601 | 1,206 |
| Gramado | 8,466 | 6,842 |
| Tênis | 1,971 | 1,626 |
| Basquete | 3,772 | 3,203 |
| Skate | 3,115 | 2,032 |

Os números não medem o desempenho de uma GPU dedicada. Verifique novamente filtros, contraste e movimento em um PC Windows com a resolução e a taxa de atualização do jogador. A comparação de partidas usa a mesma semente e o mesmo instante de simulação. Os rivais podem tomar decisões diferentes.

## Reprodução

Com Godot 4.7.2, a partir de `podium/`, use os comandos abaixo. O teste de movimento usa o esqueleto ativo nos primeiros dez segundos de cada prova. O robô de partidas completas usa a montagem simplificada. A conferência visual precisa de uma execução gráfica com os modelos completos.

```bash
bash tools/chk.sh
bash tools/run.sh frame_step_test
bash tools/run.sh rival_plan_test
bash tools/run.sh limb_path_test
bash tools/run.sh play_test --ev=100m,boxe_m --hz=20 --tv --max=1650
bash tools/run.sh --foto play_test --ev=fut_m --sd=1 --tv --max=1650 --sem3d --numeros=1 --out=/tmp/podium
bash tools/provas.sh "vara_f tenis_m volei_f" "1 2 3"
python3 tools/continuidade.py --out /tmp/podium-mov --seconds 10
```

O limite padrão de `provas.sh` inclui apresentações e câmera lenta. Pode ser alterado em segundos de simulação com `MAX_SEC`. O limite independente de tempo real do processo continua em vigor.

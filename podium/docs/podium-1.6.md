# Podium 1.6.0

O número aparece na abertura e no F3. Esta edição parte de `dbf32d39`, conserva o desenho dos menus e o ícone da 1.5.0 e mantém as 156 provas de 51 esportes. O [histórico da 1.5](podium-1.5.md) descreve as contribuições anteriores.

## O que experimentar

**Futebol, futsal e areia.** Acelere, toque para a frente e mude de direção antes da passada seguinte. A bola conserva o impulso e pode escapar do alcance. No desarme, o defensor se compromete com a direção inicial do bote. Se a bola só raspar no pé, ela pode continuar em jogo. Perto da bandeira, conta a primeira linha atravessada pela bola inteira. O jogador pode pisar fora e ainda salvar o lance.

**Goleiro.** O alcance varia com a altura do atleta e o tempo de reação. O contato usa a interpolação da pose de mergulho no instante em que a bola cruza o plano de defesa. Uma bola baixa pode passar entre as pernas. O goleiro pode encaixar ou espalmar. Depois de um encaixe, mire e use Espaço para rolar ou Q para lançar.

**Basquete e 3×3.** Experimente inverter a direção depois de soltar a bola para o quique. A mão deixa de guiá-la até a subida. O instante da colisão com o piso é calculado dentro do passo de simulação. O alcance no rebote leva em conta a altura individual. A abertura do 3×3 alinha atletas, árbitro e câmera no centro da meia quadra.

**Skate.** O apoio lê quatro pontos da pista. A inclinação, a carga e a aderência limitam a curva. No plano, Shift mantém o manual. Z + Shift inicia o nose manual. Use cima e baixo para equilibrar. A remada troca de pé com a base. A prancha quica na queda e a recuperação continua assistida.

**Transmissão.** Na abertura ao ar livre, o quadro de condições usa o clima da simulação. A cabine e o locutor do estádio têm caminhos de áudio separados. Há 16 novas chamadas e nove respostas de comentarista em português brasileiro. Elas usam gravações curtas e legendas. A pergunta é abreviada na fase de grupos. Pular a sequência dispensa a resposta. O gol interrompe a fila. Na segunda metade do intervalo, quando a câmera troca de time, podem entrar até quatro fundamentos com ocorrência na partida. A opção de movimento reduzido conserva a primeira câmera e o quadro inicial.

**Campo e uniforme.** A câmera baixa ativa blocos de lâminas perto do chão. Arrancadas projetam terra e grama. Na chuva, a passagem do pé pela altura de apoio produz respingos. O contato do peito e da bacia acumula marcas no lado correspondente da camisa e do calção. A troca de rodada limpa o uniforme. O vento da prova afeta tecido, cabelo e pontas do cadarço. O sistema de tecido por computação requer Forward+ e uma placa compatível.

## Como reproduzir

Execute na pasta `podium` com o Godot 4.7.2 e os recursos importados. Os testes de lógica podem rodar sem placa de vídeo.

```sh
bash tools/chk.sh
bash tools/provas.sh "fut_m futsal_m areia_m basq_f b3_f skate_park_f skate_rua_m" "1 2 3"
for t in ball park_moves pitch_contact relva lineup calls interval limb_path; do
  bash tools/run.sh "${t}_test"
done
bash tools/run.sh tranco_test --ev=skate_rua_m,skate_park_f --sd=1 --max=28 --quem=pernas
bash tools/run.sh tranco_test --ev=skate_park_f --sd=1 --max=28 --quem=pernas
```

Para conferir a imagem em Vulkan, gere capturas do mesmo atleta com e sem contato e fotografe a transmissão. O teste do uniforme provoca uma queda controlada e devolve o jogador à posição inicial para comparar o mesmo enquadramento.

```sh
TMO=600 bash tools/run.sh --foto pitch_contact_test --out=/tmp/uniforme
TMO=600 bash tools/run.sh --foto cine_shot --ev=b3_f --sd=5 --q=2 --so=abre --t=0.8,3.15,5.8 --out=/tmp/entrada
TMO=600 bash tools/run.sh --foto interval_test --ev=basq_f --nivel=2 --out=/tmp/pausa
```

O teste de continuidade verifica deslocamentos do quadril e rotações em janelas curtas. Para revisar apoios e contatos pequenos, use a sequência de vídeo e as medidas de articulação. O tempo de simulação sem tela exclui o custo da GPU.

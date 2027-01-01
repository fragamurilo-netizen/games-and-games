# CagePulse 4.59.0 · Golpes de recuo e imagem de transmissão

## No controle

Entre no **modo Jogo**, em uma luta de MMA. Em pé e fora do clinch, indique o recuo, segure **Técnica** e aperte o botão do membro. No celular, mantenha o recuo no direcional esquerdo e deslize de **Técnica** até o membro com o outro dedo. O guia de comandos dentro do jogo mostra as combinações.

Na base destra, use a tabela abaixo. Para recuar no teclado, segure A no canto vermelho ou D no azul. Na base canhota, troque os botões das mãos entre si e os das pernas entre si.

| Golpe | Membro | Teclado | Xbox | PlayStation |
| --- | --- | --- | --- | --- |
| Jab chicote | Mão da frente | Q + U | LB + X | L1 + □ |
| Soco bolo | Mão de trás | Q + I | LB + Y | L1 + △ |
| Chute de contenção | Perna da frente | Q + J | LB + A | L1 + × |
| Chute brasileiro | Perna de trás | Q + K | LB + B | L1 + ○ |

- O **jab chicote** parte de baixo e recolhe rápido. Use para interromper a entrada do rival.
- No **soco bolo**, a mão de trás faz um arco e sobe por dentro da guarda. De longe, o adversário tem tempo para reagir.
- No **chute de contenção**, o atleta apresenta a sola e atinge a coxa. Uma defesa baixa reduz a chance de acerto.
- No **chute brasileiro**, o joelho ameaça o corpo antes do giro até a cabeça. O golpe é forte e deixa uma janela maior de resposta se errar.

## Como funciona

O modo Jogo usa quatro variações das famílias jab, uppercut, chute oblíquo e chute alto. Cada uma tem custo, alcance, potência, precisão, tempo e recuperação próprios. O rival pode escolher essas técnicas conforme a distância e a leitura das defesas. A gravação mantém a família em `k` e identifica a variante em `tecnica`. As fitas antigas continuam usando a animação da família. O repertório do boxe e a escolha automática do simulador de carreira permanecem iguais.

`strike_variation.gd` define a preparação e a volta à guarda em 2D e 3D. A aproximação ao alvo preserva o contato da família, o bloqueio e a esquiva. O teste de oito contatos com dois pares de atletas mediu até 3,95 cm de folga estimada e até 3,11 cm de sobreposição. O ajuste usa volumes aproximados dos corpos.

## Imagem 3D

Com os efeitos de cinema ligados, `arena_grade.gd` gera uma tabela de cor 33³ por processo. O shader interpola as cores depois do mapeamento de tons e antes do placar. A entrada abre sombras, a vista de cima segura a claridade da lona e a reprise ganha contraste. A transição acompanha a inclinação da câmera. No PC, os refletores têm penumbra mais larga e menor interferência da sombra do próprio corpo nos braços e canelas. A pele ganha relevo muscular mais contínuo, variações de cor com o esforço e reflexos de suor.

A lona recebeu trama, desgaste, marcações e recuos para os anúncios. A grade tem elos entrelaçados, suportes e portão. Os cantos ganharam acabamentos próprios. O limite físico continua no lugar usado pela movimentação. A prova de geometria inclui jaulas de 25 e 30 pés com 6, 8, 10 e 24 lados e a alternativa de ringue.

## Verificação no Godot 4.7.2

Na pasta `noite-de-luta`, execute os comandos abaixo. As duas últimas linhas precisam de uma tela. Elas conferem o resultado do shader em 128 amostras de cor.

```sh
godot --headless --path . --import
for prova in tecnicas_jogo gestos_mma acabamento_jaula cor_transmissao posturas
do
  godot --headless --path . --script "res://tools/${prova}_probe.gd" || exit 1
done
godot --path . --rendering-method gl_compatibility --script res://tools/cor_transmissao_probe.gd
godot --path . --rendering-method forward_plus --script res://tools/cor_transmissao_probe.gd
```

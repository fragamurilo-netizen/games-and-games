# Frente 08: Atletismo e ginástica

Parada em 26/12/2026, a pedido do dono, antes de qualquer mudança no jogo. Só a leitura do código e o teste com o robô foram feitos.

## Matriz

Sem notas ainda: faltam as fotos. O robô jogou as 42 provas da frente com as sementes 1 e 2, e 84 de 84 terminaram
(`bash tools/provas.sh "ids" "1 2"`, na base `01c0097`).

## Feito

Nada mudou no jogo.

## Falta

1. Provas que não existem em `data/esportes.json`: 200 m, 400 m, 400 m com barreiras, 4x400 m, 1.500 m, 5.000 m, 10.000 m,
   3.000 m com obstáculos, marcha, decatlo, heptatlo, argolas, cavalo com alças, barras paralelas, individual geral e equipes
   da ginástica, e arco, bola e maças da rítmica. No ciclismo, contrarrelógio, velocidade, perseguição, omnium e madison.
2. Triplo masculino fácil demais: o robô fez 18,56 m e 18,03 m, perto ou acima dos 18,29 m do recorde mundial.
3. O robô termina no fim da fila na estrada (7º, 8º, 9º e 10º) e no 4x100 masculino (5º e 8º). Ver se é do robô ou da prova.
4. Triplo: as três fases usam os mesmos quadros-chave (`_jump_keys`), sem distinguir salto, passada e salto final.

Ponto de partida: a pista já é um oval de 400 m com oito raias (`Venues.track`), `PropsGinastica` já desenha argolas, cavalo e
paralelas, e `pentathlon.gd` é um modelo de prova em etapas que serve ao decatlo e ao heptatlo.

## Não verificado

Imagem, animação e som: nenhuma foto foi avaliada.

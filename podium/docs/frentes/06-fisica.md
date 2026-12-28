# Frente 06: Física

Parada em 26/12/2026 a pedido do dono, para poupar créditos. Retomar só quando for a vez dela.

## Matriz

Não fechada: das 16 provas previstas, só 50 m livre, vôlei de praia e águas abertas foram fotografadas. Nenhuma nota dada.
Achados até aqui, lidos no código ou vistos em foto:

- Golfe: a bola voava sem arrasto nem sustentação, e o vento era um empurrão fixo. Era a pior conta de voo.
- Tênis e mesa: sem arrasto, o efeito é uma gravidade trocada, e o quique vem de constantes por golpe, sem tipo de piso.
- Vôlei, futebol e tacos: arrasto constante, sem a queda brusca na bola rápida.
- Vento separado em cada esporte. Não há temperatura, umidade nem altitude.
- Remo e canoagem usam a água antiga (`water.gdshader`), assim como lagos do golfe e o mar ao fundo da praia.
- Areia do vôlei de praia parece lisa na câmera de TV. A grama não guarda pisada.
- A piscina do 50 m livre já está boa.

## Feito

- `scripts/fisica/ar.gd`, `piso.gd`, `bola.gd`: ar, pisos e bolas numa conta só. Conferir com `fisica_test`, que passa inteiro.
  Parte das referências é estimativa nossa; o cabeçalho do teste diz quais.
- `scripts/fisica/golfe_voo.gd`, ligado em `golf.gd`. **Compila, mas ainda não foi jogado.** Rodar `golfe_voo_test` e
  `provas.sh "golfe golfe_f" "1 2"` antes de integrar.

## Falta

1. Validar o golfe. 2. Ligar `Bola` em tênis, mesa, vôlei, futebol e tacos. 3. Água do remo e da canoagem.
4. Areia, grama e saibro que marcam. 5. Vento, calor, altitude e chuva nas provas ao ar livre. 6. Terminar a auditoria.

## Não verificado

Equilíbrio do golfe com o voo novo, custo das contas durante a partida e qualquer coisa em placa de vídeo real.

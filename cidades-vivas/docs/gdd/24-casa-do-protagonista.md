# 24. A casa do protagonista

O primeiro lugar que o jogador conhece e para onde sempre volta. Precisa ser o interior
mais rico do jogo e servir de vitrine de tudo: geometria, cômodos, objetos e interação.

## 24.1 Onde fica

Apartamento **1104 do Edifício Mirante da Maré**, Orla da Aurora (Porto Aurora). Era do
tio Ciro (cap. 6.2) e passa ao protagonista no começo da história. Prédio dos anos 80 de
14 andares, porteiro 24 h, dois elevadores (social e de serviço), garagem com uma vaga.
Vista de lado para o mar. Classe B, um pouco gasto, com sinais de quem morou ali 20 anos.

No modo Vida Livre, o jogador escolhe a casa inicial pelo passado (cap. 3.1); as regras
de detalhe abaixo valem para qualquer casa inicial.

## 24.2 Planta (≈ 92 m², 1 m por caractere, escala do formato atual)

```
###############WWWW####WWW######
#vvvvvvvvvvvvvv#ssssssssssssssss#   v = varanda (rede, churrasqueira elétrica, plantas)
#vvvvvvvvvvvvvvVsssssssssssssssW#   s = sala de estar e jantar (L)
#vvvvvvvvvvvvvvVsssssssssssssssW#
#######D########ssssssssssssssss#
#qqqqqqqq#bbbb#ssssssssssssssss#
WqqqqqqqqDbbbb#ssss####D########   q = suíte (quarto de casal)
WqqqqqqqqDbbbb#ssss#ccccccccccc#   b = banheiro da suíte
#qqqqqqqq#####Dssss#ccccccccccW#   c = cozinha
#qqqqqqqq#e#hhhh#ss#cccccccccc#
#########D#hhhhD#ssDcccccccccc#    h = banheiro social
#ooooooo#eeeeeee#ss#####D######    e = corredor
WoooooooDeeeeeeeDss#aaaaaaaaa#     o = escritório (o "quarto do tio")
#ooooooo#eeeeeeeesP#aaaaaaaaaW     a = área de serviço
#########rrrrrrr###D#aaaaaaaaa#    r = quarto de hóspedes / despejo
         WrrrrrD###dddd             d = dependência (quartinho de empregada, hoje depósito)
         #rrrrr#  #dddd#
         #######  ######           P = porta de entrada (corredor do 11º andar)
```

A planta final segue o formato de `data/buildings/` e é feita à mão (cap. 14.7), com
paredes de 15 cm, portas de 80 cm, pé-direito de 2,70 m, janelas que batem com a
fachada do prédio e coluna estrutural aparente na sala.

## 24.3 Cômodo por cômodo

| Cômodo | O que tem | Interações principais |
|---|---|---|
| **Entrada** | porta com olho mágico, tranca dupla e corrente; chaveiro na parede; tapete; aparador com correspondência acumulada (contas do tio) | trancar, espiar, ler cartas, deixar chaves e carteira |
| **Sala** | sofá de 3 lugares gasto, poltrona do tio, rack com TV, som antigo com discos, estante com livros e fotos, mesa de jantar de 6 lugares, ventilador de teto, ar-condicionado de janela barulhento | ver TV (canais com programação, cap. 9.6), ouvir disco, ler, receber visita, festa, dormir no sofá, procurar coisas atrás dos livros |
| **Varanda** | rede, cadeiras de praia, churrasqueira elétrica, vasos de plantas (morrendo), varal pequeno, vista do mar | descansar na rede, fumar, churrasco, binóculos, regar, ver o pôr do sol, conversar com o vizinho da varanda ao lado |
| **Cozinha** | geladeira (com comida real que estraga), fogão 4 bocas com botijão, micro-ondas, cafeteira, pia com louça, armários com mantimentos, mesa pequena de 2 lugares, filtro de barro, rádio de pilha | cozinhar receitas por etapas, café, lavar louça, fazer compras pelo celular, comer, botijão que acaba e precisa ser trocado |
| **Área de serviço** | tanque, máquina de lavar, varal de teto, tábua e ferro, vassouras, caixa de ferramentas, quadro de luz | lavar e estender roupa (seca com o tempo), passar, consertar, desligar a luz do apartamento |
| **Suíte** | cama de casal, guarda-roupa de 6 portas com roupas do tio e espaço para as suas, cômoda, espelho, criado-mudo com abajur, cortina blackout, cofre escondido atrás de um painel do guarda-roupa | dormir, trocar de roupa (roupa salva no guarda-roupa), intimidade (cap. 5), descobrir o cofre (história) |
| **Banheiro da suíte** | chuveiro elétrico (esquenta mais ou menos com a chave verão/inverno), box de vidro, vaso, pia com espelho-armário (remédios, escova, barbeador) | tomar banho (higiene, o vidro embaça), escovar dentes, fazer a barba (barba some), se maquiar, se olhar no espelho (ver o próprio estado) |
| **Banheiro social** | igual mais simples, com banheira antiga | banho de banheira, esconder algo na caixa acoplada |
| **Escritório do tio** | escrivaninha, computador velho (senha a descobrir, e-mails do tio), arquivo de aço trancado, mapa de Porto Aurora na parede com marcações, estante com caixas | ler e-mails, investigar, montar o "quadro de investigação" (fotos e linhas), trabalhar em casa |
| **Quarto de hóspedes** | cama de solteiro, caixas da mudança, bicicleta velha, ventilador | hospedar amigo ou parceiro, guardar coisas, transformar em outro cômodo (cap. 3.4) |
| **Dependência** | quartinho e banheirinho, hoje depósito de tralhas do tio | vasculhar (itens da história), reformar, alugar para alguém |

**Detalhe de vida**: fotos do tio pela casa (que o jogador pode tirar ou manter), cheiro
de cigarro velho nas cortinas (efeito leve de humor até lavar), infiltração no teto do
banheiro (goteira na chuva), vizinho de cima que arrasta móveis de madrugada, interfone
que toca com o porteiro avisando visita ou entrega.

## 24.4 Sistemas que a casa ensina

A casa é o tutorial vivo, sem tela de tutorial:
- **Necessidades** (cozinhar, banho, dormir, banheiro).
- **Objetos e estados** (geladeira com comida que estraga, louça que acumula).
- **Inventário físico** (o que fica no aparador, no guarda-roupa, no cofre).
- **Interiores fechados** (abrir porta por porta).
- **Investigação** (escritório e cofre do tio abrem a história).
- **Relações** (porteiro Seu Valdir, vizinha do 1103 dona Marlene, síndico Sr. Otávio).
- **Construção e decoração**: tudo pode ser mudado, pintado, trocado, vendido.

## 24.5 Outras casas de personagens principais

Cada personagem central do elenco (cap. 11) tem casa feita à mão no mesmo nível de
detalhe, contando quem ele é: a casa de laje de Kaique no Morro do Farol (3 andares,
vista, sala de equipamentos, rota de fuga pelo telhado), o apartamento da jornalista
Marina Kato em Nova Paulânia (quadro de investigação, gato, pilhas de jornal), a casa
do delegado Aurélio no Marapé (normal por fora, cofre com dinheiro por dentro), o quarto
de pensão de Tainá (pequeno, livros de enfermagem, foto do irmão).

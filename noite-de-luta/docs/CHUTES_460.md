# CagePulse MMA 4.60.0 · Como chutar e quando responder

## Experimente no modo Jogo

Escolha uma luta de MMA. Comece com um jab e um passo para encontrar a distância. Se o adversário recuar, avance com o frontal. Se ficar na sua frente, experimente o circular no corpo. Se ele levantar a canela para defender o chute baixo, varie a altura no próximo ataque.

A tabela vale em pé, fora do clinch e na base destra. Na base canhota, inverta os botões das pernas. No celular, a direção fica no polegar esquerdo. Para combinar um modificador com a perna, deslize o polegar direito de um botão ao outro.

| Golpe | Direção e membro | Teclado | Xbox | PlayStation |
| --- | --- | --- | --- | --- |
| Frontal | Avançar e perna da frente | Avançar + J | Avançar + A | Avançar + × |
| Circular no corpo | Perna de trás | K | B | ○ |
| Circular na coxa | Baixo e perna de trás | E + K | LT + B | L2 + ○ |
| Chute alto | Técnica e perna de trás | Q + K | LB + B | L1 + ○ |
| Brasileiro | Recuar, Técnica e perna de trás | Recuar + Q + K | Recuar + LB + B | Recuar + L1 + ○ |

A distância pode trocar um chute por uma joelhada na curta. Avançar com Técnica e a perna de trás dá prioridade ao golpe da escola do atleta quando estiver disponível. Uma das opções é o giratório. Consulte o [mapa de comandos](LUTA_JOGO.md) e os [golpes de recuo](GOLPES_459.md).

## O que muda na luta

- **Alcance.** O modo Jogo avalia 52 chutes em oito grupos. A altura do atacante, o apoio, o espaço para estender a perna e a saída lateral do alvo pesam na qualidade. Nos altos, a altura de quem recebe também conta.
- **Tempo.** O frontal volta pela linha de entrada. O circular continua o arco. Ao errar um giro, é preciso frear a perna, recuperar a base e fechar a guarda. Se o adversário errar assim, entre com o direto antes que ele recupere o apoio.
- **Peso.** O antepé gira na lona, o calcanhar acompanha o quadril e o tronco equilibra a perna. A mão contrária protege o rosto. O gesto varia com a escola, a perna usada, o cansaço e a sequência de golpes.
- **Impacto.** A canela procura a coxa no circular baixo. O frontal apresenta a sola e o lateral conduz com o calcanhar. A defesa com a canela, a cobertura, a esquiva e o golpe no vazio têm trajetórias de retorno diferentes. A fita continua determinando o resultado e o instante de contato.

## Como conferir

Rode com Godot 4.7.2 na pasta do jogo.

```sh
godot --headless --path . --script res://tools/chutes_jogo_probe.gd
godot --headless --path . --script res://tools/cadeia_chutes_probe.gd
godot --headless --path . --script res://tools/pivo_chutes_probe.gd
godot --headless --path . --script res://tools/contato_chutes_probe.gd
```

| Prova | Observação local |
| --- | --- |
| Jogo | 11.156 verificações. Em 48 pares de tentativas, o circular no corpo acertou 26 vezes na média distância e 14 na curta. |
| Retorno ao errar | Na situação do teste, o frontal levou 0,949 s, o circular 1,196 s e o giratório 1,583 s. Esses tempos variam com o atleta e a situação. |
| Guarda e tronco | 846 ciclos de 47 chutes sem giro ou salto, três guardas, dois níveis de fadiga e três resultados. |
| Apoio | 16 contatos. O maior giro do pé de apoio entre quadros no giratório caiu de 157,3° para 12,7° a 60 Hz e de 169,3° para 25,3° a 30 Hz. |
| Superfície e joelho | 14 lances com M77 a 60 Hz e os mesmos 14 com F57 a 30 Hz. No oblíquo a folga mínima caiu de 2,1 para 0,8 cm e de 5,5 para 1,9 cm, respectivamente. |

No giratório que acerta o corpo, a prova agora mede a distância até peito e abdômen, excluindo as luvas. Também verifica a direção da sola e a dobra do joelho. Nos dois lances, o joelho passou de 54,6° e 61,9° para 24,4° e 19,5° de flexão. A menor distância do pé ao tronco ficou em 2,1 e 0 cm.

As distâncias são estimativas das superfícies dos modelos em torno do contato. A maior sobreposição observada nesses 28 lances caiu de 6,8 para 4,6 cm. Ainda aparece no circular baixo. Os testes automatizados no Linux não medem a fluidez no celular ou no PC do jogador.

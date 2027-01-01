# Corpos e rostos na 4.57

## Como comparar

Em **A Chamada → Crie seu atleta → Físico**, use as setas para comparar o mesmo atleta. Na edição de um personagem gerado pelo jogo, abra **Corpo → Porte → Físico**. O botão aparece quando a ficha permite combinar proporções. Confirme em **Usar físico** ou saia com **Cancelar** para manter o visual anterior.

Com o modelo 3D ativo, arraste na horizontal ou escolha **Frente**, **Perfil**, **Costas** e **Tronco**. A luz de recorte gira junto com a câmera para destacar a silhueta. A prévia simples em 2D mostra o corpo de frente. O editor, a apresentação e a luta leem a mesma escolha.

| Físico | Onde observar a mudança |
| --- | --- |
| Automático | A distribuição de volume varia de pessoa para pessoa, mesmo dentro da categoria. |
| Longilíneo | Pernas longas, pescoço alto e braços finos. |
| Compacto | Pescoço curto, antebraços e panturrilhas cheios. |
| Ombros largos | Dorsais e deltoides salientes, com a cintura estreita. |
| Pernas fortes | Quadril, coxas e panturrilhas mais volumosos. |
| Tronco espesso | Maior largura e profundidade do abdômen, com menos separação muscular. |
| Definido | Mais relevo em braços e coxas e cintura fina. |

## Ficha e aparência

- A escolha fica em `look.physique`. A ausência da chave equivale a **Automático**. A aparência de um personagem gerado numa carreira antiga pode mudar na primeira abertura. As medidas registradas, os atributos e o sorteio da simulação permanecem intactos.
- `AthleteAnatomy.apply_physique` trabalha no desenho da cena. A semente visual distribui volume e a intensidade de cada traço. Uma edição manual de um eixo tem prioridade. O jogo preserva corpos medidos e conjuntos completos de eixos manuais. O ajuste de comprimento do braço compensa a distância entre os ombros.
- `HumanFrame` e `HumanShape` ajustam os contornos da malha. A pele acompanha a flexão e o esforço, com tendões, vascularização, dobras e reflexos de suor. A câmera distante reduz o cálculo de detalhes finos. `FaceRelief` varia o relevo dos rostos fictícios em torno dos olhos e da boca. A cor das íris acompanha a ficha.
- A comparação com a versão anterior usa a malha do jogo. O volume convertido em massa é uma estimativa interna para controlar deformações. As medidas abaixo servem para comparar silhuetas no jogo.

## Medidas reproduzíveis

A prova `corpos_diversos_probe.gd` mede 68 malhas. Para cada uma das quatro fichas, compara a largura dos ombros e a circunferência da coxa entre **Ombros largos** e **Pernas fortes**, a largura da cintura entre **Tronco espesso** e **Definido** e o comprimento das pernas entre **Longilíneo** e **Compacto**. As diferenças em centímetros são absolutas.

| Ficha | Ombros | Coxa | Cintura | Perna |
| --- | ---: | ---: | ---: | ---: |
| M77 | 5,0 | 6,9 | 5,6 | 7,8 |
| F57 | 5,0 | 5,5 | 4,3 | 6,8 |
| M120 | 6,5 | 6,9 | 5,9 | 7,0 |
| F66 | 4,8 | 6,6 | 4,6 | 6,2 |

Na comparação entre versões em **Automático**, geramos 18 variações da mesma ficha por divisão diretamente em memória, mudando só a semente visual. Na M77 o desvio padrão da circunferência da coxa passou de 0,95 cm na 4.56 para 2,24 cm na 4.57. Na F57 passou de 0,97 para 1,93 cm. A largura da cintura passou de 0,67 para 1,30 cm e de 0,48 para 0,99 cm, respectivamente. A prova automática também faz o percurso de salvar e reabrir a ficha, sujeito ao arredondamento dos atributos do visual.

A prova corporal completou 522 verificações. O desvio médio de massa em relação à referência calibrada foi de 2,20% e o maior foi de 6,28%. A prova facial cobriu 48 atletas, com 998 verificações e nenhum triângulo invertido no molde em repouso.

## Repetir no Godot 4.7.2

Na pasta do jogo, depois da importação, execute os comandos abaixo. Use um diretório de dados vazio para o teste de campanha.

```bash
godot --headless --path . --script res://tools/corpos_diversos_probe.gd
godot --headless --path . --script res://tools/rostos_diversos_probe.gd
godot --headless --path . --script res://tools/direct_stage_probe.gd
XDG_DATA_HOME="$(mktemp -d)" godot --resolution 1366x768 --path . --script res://tools/design_shots.gd -- --runner=campanha_runner --out=/tmp/estudio457 --palco --so-fisico
```

As capturas e o ensaio de rotação usaram renderização por software no Linux. A taxa de quadros em celulares e computadores de jogadores depende de medição nos aparelhos. Em close, alguns penteados ainda têm mechas rígidas. Em certos ângulos do Forward+ a sombra tem borda dura.

# CagePulse MMA 4.0.11 · Golpes e luta agarrada

Godot 4.7.2 com GL Compatibility. A atualização muda como o corpo é montado e como cada lance é mostrado. Mantém as fichas, as camadas de foto, as tatuagens e o formato dos saves.

## O que observar durante a luta

- **Socos.** No jab, direto, gancho e uppercut, a bacia inicia a rotação e o ombro termina o gesto. A outra mão fecha a guarda. Um golpe que passa no vazio demora mais para voltar. Em ataques de teste de 500 ms, o pico do canal da bacia antecedeu o do ombro em 26 a 36 ms.
- **Chutes.** A perna recolhe, estende e volta com trajetórias diferentes conforme o alvo. O pivô do pé de apoio mediu cerca de 35° no frontal de corpo, 101° no baixo e 120° no alto, em dois M77 a 60 Hz. A sonda inclui uma segunda execução a 30 Hz com a base trocada.
- **Clinch.** A perna firma, o quadril transmite a pressão e o adversário reage 96 ms depois no ciclo de disputa. O abraço de cintura aproxima a bacia. Na grade, uma mão impede o giro. Na dupla pegada da nuca, as mãos sobem atrás da cabeça e os cotovelos fecham. A fadiga reduz a força do gesto. A reprise guarda o tipo de pegada, o lado e a pressão.
- **Chão.** Na guarda, a bacia se desloca para o lado de apoio antes que a mão se solte. A outra mão procura o tórax antes do golpe. A posição do joelho usa o comprimento da coxa e a espessura da região da patela. O pé recua para preservar a canela. No controle das costas, a mão ajusta o encaixe conforme o alcance.
- **Contato.** A direção do golpe define onde a superfície cede e para onde desliza. Aos 12 ms, o gancho de teste deu 3,04 mm de compressão central no acerto limpo e 1,12 mm no raspão. São parâmetros do modelo visual. A deformação e o dano visível dependem das opções de movimento e sangue do jogo.

## Proporções e materiais

O cálculo da envergadura reserva espaço para a mão na luva. Sem medida de foto, o quadril fica um pouco mais baixo em relação ao tronco. A correção das larguras atua progressivamente sobre os extremos e respeita os ajustes de cada região. O tórax, a cintura e a profundidade ajudam a conservar a massa. Na guarda, a flexão já não acrescenta tanto volume aos dois ossos do braço. Pesagem e estúdio compartilham a mesma pose de descanso.

As porcentagens abaixo são médias das variações individuais dos 12 adultos fictícios da prancha. A medida é o dobro do raio médio de cada seção da malha de repouso, convertido em centímetros. Não é circunferência nem medida extraída das fotos de referência.

| Região | Mudança média da 4.0.10 para a 4.0.11 |
|---|---:|
| Braço | −5,9% |
| Antebraço | −2,8% |
| Coxa | −6,4% |
| Panturrilha | −9,4% |

A diferença máxima entre a massa estimada e a ficha foi de 1,1% nesses 12 exemplos. Na F61 de 162 cm e 66 kg, a coxa passou de 22,41 para 19,37 cm e a panturrilha de 14,29 para 10,99 cm.

A importação dos relevos preserva os canais de cor nos pontos com alfa zero. O shader lê a máscara de veias no sentido correto e reduz sua visibilidade com a gordura. A cor fixa das pernas é compensada no material, mantendo a textura original. A pele seca reflete menos luz. O suor varia por região. O tecido, as costuras, as bordas do top e o couro das luvas receberam novos detalhes.

## Como conferir

Na pasta do projeto, execute os comandos com Godot 4.7.2. As capturas precisam de uma tela com OpenGL.

```bash
godot --headless --import
for nome in athlete_proportions muscle_light impact_direction punch_chain kick_motion_3d clinch_motion grapple_motion back_control_3d; do
    godot --headless --script "res://tools/${nome}_probe.gd"
done
godot --headless --script res://tools/kick_motion_3d_probe.gd -- --south --30
godot --resolution 1600x900 --script res://tools/morphology_sheet.gd -- /tmp/corpos --color
godot --resolution 840x498 --script res://tools/contact_damage_sheet.gd -- /tmp/impacto --frames
```

O pacote de comparações traz um visualizador local. Descompacte tudo junto e abra `Comparar.html`. A régua revela a versão anterior à esquerda. Nas pranchas empilhadas, a anterior fica em cima. Nos quatro retratos, a altura foi normalizada para comparar as proporções. Nas oito silhuetas, a escala em centímetros é comum. Luz, câmera e fichas se repetem. A pose de descanso mudou.

Na guarda de chão, medimos o ponto mais baixo da malha na região de cada joelho do atleta por cima, antes do deslocamento local do shader. As duplas foram registradas na mesma câmera, quadro e lente.

| Dupla | Quadro a 60 Hz | 4.0.10 em cm | 4.0.11 em cm |
|---|---:|---:|---:|
| M77 | 471 | 11,26 e 8,38 | 1,37 e 1,11 |
| M120 | 460 | 10,86 e 10,58 | 0,06 e 0,18 |
| F57 | 472 | 8,61 e 6,18 | 0,40 e 0,44 |

Os lances de demonstração têm ações programadas. No chute de corpo M77, o instante de contato mudou do quadro 205 para o 206. As duas fotos mostram o quadro 205.

## Limites

O jogo ainda usa animação procedural e cinemática inversa. Algumas transições no clinch ficam rígidas e os apoios no chão variam com a postura. Nas ampliações, a luz frontal ainda achata alguns detalhes do tórax, os pelos são procedurais e a alça do top pode formar uma ponta. Os testes não cobrem todas as combinações de roupa e postura. Falta validar diretamente em Android e Windows.

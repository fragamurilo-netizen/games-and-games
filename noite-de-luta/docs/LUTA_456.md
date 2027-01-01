# CagePulse MMA 4.56.0 • Da primeira troca à comemoração

## Depois da vitória

Na criação da campanha **A Chamada**, abra **Comemoração**. No editor de um atleta, use **Vitória**. A preferência acompanha o lutador. **Automática** leva em conta a personalidade, o desgaste e o desfecho. Um atleta esgotado tende a agradecer ao córner. Quem gosta de fazer espetáculo pode dar um mortal.

Depois de uma luta de MMA, abra **Comemorar** no resultado ou na transmissão e escolha um dos dez gestos. Antes do anúncio, o pedido fica na fila até o árbitro soltar o braço. Depois do anúncio, dá para repetir e escolher outro gesto. A escolha vale só para essa luta. Continua valendo o resultado já gravado, inclusive na campanha.

- **Mortal para trás** tem impulso, recolhimento, abertura, flexão no pouso e grito. A câmera abre antes da impulsão.
- **Subir na grade** envolve virar, correr até o painel, subir um pé de cada vez, apoiar as mãos na barra, saudar o público e descer. Só aparece em arenas com grade.
- **Chamar a torcida** pede uma resposta das arquibancadas com dois movimentos dos braços. **Agradecer ao córner** começa com uma reverência e termina com a mão erguida.

A opção de comemorar fica fora do boxe, de empates, de resultados anulados e da configuração de movimento reduzido. As animações e os lutadores das demonstrações foram criados para o CagePulse.

## Treino no modo Jogo

Use a direção relativa ao adversário. Ao trocar de base, o botão da mão da frente muda. No teclado ou na tela, abra **Comandos da luta** para ver o desenho correspondente.

| Objetivo | Comando | O que observar |
| --- | --- | --- |
| Cortar o golpe largo | Jab quando o rival abre o ombro | O jab precisa chegar limpo, com base e tempo para interromper o ataque. |
| Passar por baixo | R1 e esquerdo para a frente no início do gancho | O peso desce e passa de uma perna à outra. Mergulhar contra um uppercut ou uma joelhada é arriscado. |
| Responder por dentro | Trás e uma mão, ou L2 e a mão de trás | Tente o uppercut ou o direto no corpo na saída do pêndulo. |
| Mudar a altura | Jab na cabeça e direto no corpo | Alterne os alvos e as entradas. O rival aprende as sequências repetidas e perde a leitura com o tempo. |
| Disputar a nuca | No clinch, L2 e direito para cima | Com a pegada conquistada, L1 e perna puxam para a joelhada. |
| Abrir espaço | L2 e direito para baixo | Use o braço por dentro para desfazer a pegada. Uma pancada limpa na costela também solta a nuca. |
| Girar na grade | Ganhe o braço, mantenha o esquerdo para cima ou baixo por cerca de meio segundo e use Dominar ou Soltar | A vantagem depende do apoio, do cansaço e da perna. Sem pressão suficiente o rival pode manter a posição. |
| Atacar de perto | L1 e mão | Use socos curtos por dentro e varie com cotovelos. |
| Castigar uma joelhada | R2 no instante da joelhada no corpo, depois L1 e direito para cima | O bloqueio no tempo abre o calço. L1 e direito para baixo pedem a cinturada. |

No nível **Pro**, use os quartos de volta menor e maior nas transições do analógico direito. No **Painel de ações**, use avançar com esquiva para o pêndulo e procure a resposta na segunda página. Os destaques nos controles acompanham a janela do contragolpe.

## Verificação

O teste de boxe repetiu as mesmas condições com e sem pêndulo. Em 96 pares por golpe, os overhands recebidos caíram de 24 para 6 e os uppercuts subiram de 29 para 52. O jab interrompeu 34 dos 96 ataques. Nos 62 pares com abertura para o direto no corpo, o golpe acertou 38 vezes com a preparação do jab e 31 sem ela.

Em 80 pares de disputas de clinch, firmar o passo lateral aumentou as inversões de 51 para 65 e as saídas de 37 para 55. A disputa de braço reduziu as pegadas de nuca de 41 para 24. São situações preparadas para testar relações entre comandos. As chances variam conforme os atletas e a luta.

As medições de movimento acompanham os ossos e a projeção da câmera. A prova do clinch e do pêndulo cobre 1.091 quadros. Na cintura, o pé mais firme deslizou em média 0,87 cm/s. Na pegada da nuca ainda há uma deriva de 1,41 cm/s.

A prova das comemorações usa uma arena de oito lados em paisagem e outra de seis em retrato. O centro de massa do mortal sobe 68,6 cm em relação à linha entre saída e pouso. A menor margem dos pontos do corpo até a borda ficou acima de 6% nas cenas medidas.

Para repetir com Godot 4.7.2 na pasta do jogo, use um perfil de teste limpo para preservar suas partidas.

```sh
godot --headless --path . --import
for test in boxe_pendulo_probe clinch_jogado_probe peso_clinch_probe victory_probe vitoria_acrobatica_probe wall_grapple_probe
do
  bash tools/ci_run.sh "$test" "res://tools/$test.gd"
done
```

O percurso de interface em `tools/campanha_runner.gd` exige um perfil sem campanha. Ele testa a preferência ao criar o atleta e a escolha do mortal no resultado, depois confere o cartel e a bolsa no retorno.

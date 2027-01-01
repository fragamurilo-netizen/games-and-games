# CagePulse MMA 4.58.0 — Tecidos, luvas e apoios

## Como conferir na luta

1. Abra a roupa do atleta, entre em **Corte** e alterne **Tecido** mantendo a cor, a estampa e o corte. Compare o reflexo longo do cetim com a grade do ripstop. A perfuração a laser termina antes da bainha. No jacquard, os losangos mudam de brilho conforme o ângulo da luz.
2. Compare o corte de compressão com o duplo e a bermuda. Levante a perna para bloquear um chute, entre no clinch e volte à base. A barra solta se desloca sobre a coxa. Uma perna apoiada no chão prende o painel inferior e ainda deixa a outra barra livre.
3. Use uma luta de MMA para comparar um jab bloqueado com um direto limpo. Na reprise, confira qual luva comprime no impacto. Observe o apoio do pé ao defender o chute e acompanhe o pivô ao entrar no gancho.
4. Na vista 3D, escolha qualidade equilibrada ou superior e deixe a redução de movimento desligada para ver a pressão na lona e a flexão da grade. Empurre o rival para o centro de um painel e solte o clinch. A tela volta a oscilar entre os postes. No chão, pés, joelhos, quadril e tronco deixam marcas curtas que desaparecem.

## O que a simulação representa

- Cada coxa tem duas tiras com restrição de comprimento. A velocidade relativa do pano, a pressão na coxa e na lona, o ar na abertura e o suor afetam o deslizamento. As duas pernas transmitem a tensão ao cós. A reprise lê os deslocamentos do próprio quadro.
- O material acompanha o corte. A direção das fibras afeta a luz, com respostas próprias na costura, no elástico, nas estampas e nas áreas úmidas. Em câmera muito próxima, a trama ainda pode se esticar junto a uma costura.
- Na luva de MMA, a carga e o fechamento dos dedos vêm da pose de cada mão. As almofadas cedem mais sobre os dois primeiros nós dos dedos, com expansão discreta nas bordas. A espuma deforma a malha desenhada e preserva o cálculo de dano.
- A lona estima a distribuição do peso pelas articulações finais, após a correção de postura e a separação dos corpos. Até oito áreas de pressão modificam a normal, a cor e a rugosidade. O plano de colisão se mantém nivelado. Cada painel da grade combina contato local e uma oscilação amortecida nos vértices. A carga é reconstruída ao entrar ou retroceder na reprise.
- Ao cair de costas, o primeiro contato do joelho dissipa parte da velocidade de subida do tronco. Quando ambos os pés estão no ar, o amortecimento limita o movimento lateral das pernas sem imobilizar os quadris.
- A roupa usa um modelo de tiras e aproximações de contato. Não há colisão de cada fio ou de cada triângulo do tecido. Os valores em milímetros são os do modelo do jogo.

## Verificação em Godot 4.7.2

Execute no diretório do projeto com um perfil limpo do Godot. A comparação entre versões usa as mesmas opções e sementes.

```sh
godot --headless --path . --import
godot --headless --path . --script res://tools/check_scripts.gd
godot --headless --path . --script res://tools/tecido_dinamico_probe.gd
godot --headless --path . --script res://tools/couro_impacto_probe.gd
godot --headless --path . --script res://tools/pressao_arena_probe.gd
godot --headless --path . --script res://tools/guard_flow_probe.gd
godot --headless --path . --script res://tools/corpos_probe.gd -- --so=golpes --golpe=chute_giratorio:body
godot --headless --path . --script res://tools/corpos_probe.gd -- --so=golpes --golpe=chute_giratorio:body --hz=30
godot --headless --path . --script res://tools/nocaute_queda_probe.gd -- --sementes=8
```

| Ensaio | Resultado local |
| --- | --- |
| Tecidos | 7.062 verificações, 8 cortes, 9 materiais e passos a 30, 60 e 120 Hz |
| Luvas | 785 verificações, 875 pontos por mão, recuo máximo de 4,80 mm e nenhuma inversão de triângulo na amostra |
| Arena | 1.539 verificações, incluindo 6, 8, 10 e 24 painéis, passagem para a reprise, nocaute e redução de movimento |
| Carga estática com dois apoios iguais | Por pé, o relevo calculado foi de 1,99 mm a 57 kg, 2,69 mm a 77 kg e 4,19 mm a 120 kg nas três frequências |
| Guarda 2D e 3D | A 60 Hz, o pico de deslocamento do apoio entre quadros caiu de 0,08663 para 0,01485 U em 2D e de 0,15908 para 0,03202 U em 3D. A unidade U acompanha a altura da cabeça |
| Quedas na grade | 684 quadros, sem atravessar o limite da arena ou o piso na amostra |
| Nocautes | 32 quedas após golpe na cabeça e 10 após golpes no corpo ou na perna. Três quedas de cabeça levaram mais de 1,20 s até tocar a lona, dentro da tolerância do conjunto. Depois do contato, o giro máximo do tronco foi de 31,73° e a subida máxima de 2,50 cm |
| Biomecânica | 14 situações, incluindo clinch, grade, passagem de guarda e confronto entre portes diferentes |

O APK de desenvolvimento usa o identificador `com.noitedeluta.mma.teste449`. Os ensaios locais usam Linux e renderização Mesa por software. A verificação do pacote Windows inclui abrir o PCK em Godot Linux. Ficam pendentes os testes em Android físico e Windows nativo.

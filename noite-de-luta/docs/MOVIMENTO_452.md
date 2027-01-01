# Movimento, impacto e imagem da luta na 4.52

O estudo compara a 4.51.0 (`3a1c166`) e a 4.52.0 em Godot 4.7.2. A pergunta central era como tirar os saltos na guarda sem atrasar o golpe ou deslocar os pés. Para separar os problemas, medimos a guarda sem golpes, depois o contato em poses conhecidas e por fim sequências de luta. As acelerações são diferenças entre posições de ossos da animação, expressas em múltiplos de 9,81 m/s². Servem para localizar mudanças bruscas entre quadros. Não medem força, lesão ou risco para uma pessoa.

## O apoio conduz a guarda

A bacia entre os pés, a altura dos calcanhares e o gesto de medir a distância orientam o ombro da frente. A mão do queixo percorre um arco menor. A coluna e a nuca absorvem a mudança de inclinação em tempos diferentes. A preparação do golpe, a esquiva e a cobertura interrompem a suavização antes do contato. A expansão do peito segue a mesma respiração que move as costelas.

Em `guarda_natural_probe`, um boxeador e um atleta de muay thai da M77 se movimentam por oito segundos a 30 e 60 Hz. Descartamos o primeiro segundo e medimos em relação à bacia, com escala de 21,5 cm por unidade de cabeça. São 1.260 observações de atleta. A tabela mostra a série de 60 Hz. O percentil 95 separa o movimento habitual dos picos curtos.

| Medida em guarda | Boxe 4.51 | Boxe 4.52 | Muay thai 4.51 | Muay thai 4.52 |
|---|---:|---:|---:|---:|
| Cabeça, percentil 95 (g) | 1,78 | 0,91 | 1,45 | 0,66 |
| Cabeça, pico (g) | 18,30 | 6,08 | 10,45 | 2,33 |
| Luvas, percentil 95 (g) | 2,17 | 1,46 | 1,18 | 0,75 |
| Luvas, pico (g) | 25,82 | 14,33 | 9,84 | 2,21 |

Em outra amostra de 4.166 quadros de guarda, o balanço médio do tronco passou de 27,76 para 24,65 graus por segundo, com 1,71 passo por segundo nas duas versões. Em dez golpes a 60 Hz, o pico de aceleração do cotovelo passou de 122,41 para 70,38 g. A mudança aproveita a posição de defesa do quadro anterior quando a canela cruza o antebraço. O encaixe expira se o relógio salta. Ainda há picos curtos no recolhimento.

## Reação ao contato

O palco registra o lado atingido no referencial do atleta. Quando a câmera troca de lado, a mão que reaparece na frente da tela pode mudar, mas a têmpora que precisa de proteção é a mesma. O gancho gira a cabeça, o direto desloca o queixo mais para trás e o chute baixo começa pela base. O cansaço prolonga o retorno da guarda. As pistas antigas continuam aceitas.

A prova direcional compara o sentido do giro com a inércia aos 35 ms e a primeira mão de proteção aos 122 ms. Em 48 combinações de golpe, base e lado, o giro saiu contrário em 24 casos na 4.51 e zero na 4.52. A luva oposta subiu primeiro em 24 e zero, respectivamente. Em 45 ms, a intensidade do reflexo facial ficou em 0,90 no golpe limpo, 0,50 no raspão, 0,20 no toque e zero na esquiva, em escala de zero a um. O maior desvio da integral dos sinais nos primeiros 300 ms a 30, 60 e 90 Hz foi 0,00123 em relação a 120 Hz.

A contração da pálpebra é maior do lado do contato. Na prova isolada de M66 e F57, ela retorna ao valor inicial aos 180 ms. A dobra acompanha a rotação da superfície para parar de refletir luz quando o olho fecha. A mandíbula e a bochecha reagem antes da expiração. Nos retratos muito ampliados ainda se veem as arestas da malha.

## Chute giratório e controle das costas

Na F57, o pé do chute giratório no corpo chegava ao braço quatro quadros depois do instante marcado a 60 Hz. A meia-volta por fora da base agora termina junto com a extensão do calcanhar. Na repetição, o pé encontrou o antebraço no quadro 35, o do impacto. É a defesa que recebe o contato nesse instante. Medimos a menor folga do pé na janela de ±0,035 da fase do golpe. Nas quatro duplas M77, M57, F57 e M120, a maior delas ficou em 1,8 cm a 60 Hz. A 30 Hz, a compensação adicional para giros por dentro reduziu o pior valor de 8,8 para 3,9 cm. A prova agora verifica tanto folga quanto sobreposição.

O teste do controle das costas da 4.51 falhou em 70 verificações. Ao separar as malhas, o joelho se afastava e soltava o gancho. Depois da separação, as duas articulações corrigem o encaixe sem esticar a perna. O maior afastamento entre o gancho de baixo e a canela caiu de 0,785 para 0,501 altura de cabeça. Foram 2.896 quadros, com dez conferências de reprise e zero falhas, mantendo os limites anteriores.

## Câmera e materiais

A luz de recorte fria separa os ombros da grade e a luz principal projeta a sombra do maxilar no pescoço. A lona ganhou trama, faixas de luz e uma marca central proporcional à arena. O fundo tem mais separação entre os setores da torcida. O relevo dos músculos acompanha a pose, o suor e a respiração.

O plano aberto de transmissão em tela larga usa campo de visão de 23,5 graus. O controle direto e a opção de reduzir movimento preservam a câmera anterior. A lente mede a extremidade mais distante dos dois lutadores a partir do eixo de visão, abre o foco no mesmo quadro e reduz a faixa aos poucos quando eles voltam. O histórico é descartado em cortes e reprises. A prova de ótica passou em 149 verificações.

As imagens foram geradas em Linux por software, no modo Alto, em OpenGL e Vulkan Forward+. A resolução da janela foi 960 × 540. A comparação usa a mesma semente e os mesmos instantes por par. Esses ensaios não estimam a taxa de quadros em um celular ou em uma placa de vídeo de PC.

## Como repetir

Na pasta `noite-de-luta`, rode os comandos abaixo. Para medir a referência, execute as provas novas na cópia da 4.51 com os mesmos parâmetros. Os limites novos de guarda e reação reprovam a versão anterior.

```sh
for prova in guarda_natural reacao_direcional reflexo_facial quadril fluidez_3d strike_contact_3d kick_motion_3d arena_optics back_control_3d
do
  godot --headless --path . --script "res://tools/${prova}_probe.gd"
done
godot --headless --path . --script res://tools/strike_contact_3d_probe.gd -- --hz=30 --boxing
godot --headless --path . --script res://tools/corpos_probe.gd -- --so=golpes --golpe=chute_giratorio:body
godot --headless --path . --script res://tools/corpos_probe.gd -- --so=golpes --golpe=chute_giratorio:body --hz=30
godot --headless --path . --script res://tools/nocaute_queda_probe.gd -- --sementes=8
godot --headless --path . --script res://tools/biomecanica_probe.gd -- --secs=55 --lutas=jiu_jitsu:kickboxing:54,judo:karate:48,jiu_jitsu:kickboxing:59,boxe:muay_thai:11,judo:boxe:32:M66:M120,wrestling:boxe:29
godot --audio-driver Dummy --fixed-fps 60 --path . --resolution 960x540 --rendering-method gl_compatibility --script res://tools/luta3d_filme.gd -- --dir=/tmp/filme452 --de=7 --ate=13.2 --semente=18 --cada=2 --qualidade=2 --diario
```

O último comando requer tela. A ferramenta desliga o avanço automático depois que os dois nós entram em cena e confere o relógio a cada leitura. São 60 passos de simulação e 30 fotos por segundo.

Nas 32 quedas, o maior giro após o impacto foi 34,66 graus e a maior subida foi 2,37 cm. Três observações ficaram fora da faixa usual da amostra, dentro da tolerância do teste. A perna percorreu 5,63 e 7,29 unidades nos casos `cara s2` e `desaba s1`. A cabeça chegou à lona em 1,46 s em `apaga s3`.

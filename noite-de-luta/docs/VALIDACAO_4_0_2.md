# CagePulse MMA 4.0.2 • Corpo, resposta e ferimentos

Rodada 217, código 249. O [guia do jogador](CONTROLE.md) explica a troca de vista e os níveis de ferimentos. Os resultados abaixo são de ensaios locais no Godot 4.7.2, com atletas fictícios.

## Aparência e movimento

| Ensaio | Resultado observado |
|---|---|
| 32 atletas de oito divisões masculinas e femininas | A massa estimada na malha ficou a 0,86% da ficha em média. O maior desvio foi de 3,86%. |
| Medidas na pose de montagem | Diferença média de 1,55% no raio do braço e 1,27% na panturrilha. O maior raio relativo de antebraço foi 83,5% do braço. |
| Flexão e rotação | Seis juntas auxiliares receberam pesos da pele. Quatro pesos por vértice, sem transformações inválidas nas três flexões ensaiadas. |
| Apoio | A varredura lateral cobriu 36.614 quadros. A sonda 3D separada verificou os ossos do pé e dos dedos nos seis quadros críticos do jab. |
| Preparação e impacto | 110 verificações. No direto de teste, a recomposição começou em 95 ms após contato e em 125 ms após erro. A posição a 100 ms coincidiu dentro da tolerância a 30, 60 e 90 Hz. |
| Controle direto | 336 verificações de entrada, posições e determinismo, 44 de tática e 1.468 de escolas. A mesma sequência produziu os mesmos lances a 30, 60 e 120 FPS. |

Na revisão do vídeo, a perna de Turner atravessava a lona na entrada de queda e a luva sumia sob o calção de Rossi Alcântara. A correção posiciona o joelho acima da lona, dobra o pé conforme a inclinação da canela e afasta a pegada pela lateral da coxa. O teste de regressão verificou 16 apoios de joelho e 20 posições da luva. O ensaio de membros cobriu 9.122 quadros e o de quedas testou 60 combinações.

Uma medição adicional aplicou os pesos do esqueleto aos vértices das pernas e conferiu a altura em relação ao piso nos 240 quadros da sequência, para os dois atletas. A penetração máxima de Turner durante a tentativa de queda caiu de 0,427 para 0,027 unidade de cena. No quadro 60, passou de 0,427 para 0,016. Ainda há pequenas interseções, principalmente nas pontas dos pés. O pior caso entre os dois atletas nos dez segundos foi de 0,104 unidade depois da correção.

A medição da malha usa as proporções da ficha como referência. O ensaio de movimento reproduz contatos com tempo conhecido. As duas medidas ajudam a detectar regressões. Ainda falta comparar as novas poses com captura física de atletas sob as mesmas condições.

## Ferimentos

A sonda de líquidos cobriu 148 verificações sem janela e 157 com o renderizador ativo. Inclui golpe sem ferimento, erro de alvo, transferência de uma luva marcada, limpeza entre rounds, pouso entre quadros, avanço acelerado e reinício da luta. Uma contusão fechada não cria uma nova fonte de sangue.

A comparação do rosto usa a mesma pose e o mesmo esforço como referência. A contagem representa pixels que mudaram acima do limiar da ferramenta em uma janela de 480 × 600. A coluna de reprise compara com o quadro de dano acumulado.

| Vista | Primeiro impacto | Acúmulo | Reduzido | Desligado | Diferença na reprise |
|---|---:|---:|---:|---:|---:|
| 2D | 7.265 | 19.505 | 11.075 | 0 | 0 |
| 3D | 1.858 | 12.974 | 2.726 | 0 | 0 |

No corpo, o calção escondia quase toda a contusão na coxa. A área de impacto acumulado agora acompanha o músculo na lateral da perna, terminando acima da patela. Para a mesma pose e os mesmos limiares, o teste identificou 1.108 pixels na coxa e 991 na panturrilha em 2D, 624 e 1.241 em 3D. Os dois modos registraram zero diferença com os ferimentos desligados e zero diferença ao recuperar as marcas na reprise.

O ensaio de estúdio usa o mesmo corte no supercílio de dois atletas para inspecionar o material e a limpeza no intervalo. O vídeo usa outro cenário. A semente 5 gera os dois atletas e a semente 1042 determina a luta em controle direto. Um direto no primeiro round abriu o corte no nariz. A câmera registrou a cena no renderizador de compatibilidade, com comandos programados.

## Combate e carreira

As 192 lutas com entradas programadas terminaram sem falhas de integridade. Em 48 partidas por roteiro, o comando variado venceu 29, a estratégia de agarrar venceu 28, o jab repetido venceu duas e a guarda isolada não venceu. Esses roteiros exercitam decisões extremas e não estimam a dificuldade para um jogador humano.

Foram executadas 1.200 lutas automáticas com a semente 7 e outras 1.200 na verificação de incidentes com a semente 11. A primeira amostra manteve 13,9% de KO, 17,2% de TKO, 16,8% de finalização, 51,7% de decisão e 0,3% de empate, com arredondamento por método. A segunda passou nos limites de incidentes. A simulação da carreira avançou 52 semanas como empresário e como presidente. A referência de 26 semanas, com 613 lutas, foi `6485df4094777e06` tanto em série quanto em paralelo.

## Como reproduzir

Use uma pasta de dados de teste e execute na raiz do jogo. As três últimas execuções precisam de uma sessão com vídeo.

```bash
godot --headless --import
godot --headless --script res://tools/check_scripts.gd
godot --headless --script res://tools/anatomy_3d_probe.gd
godot --headless --script res://tools/guard_reaction_probe.gd
godot --headless --script res://tools/liquid_probe.gd
godot --headless --script res://tools/direct_stage_probe.gd
godot --headless --script res://tools/direct_tactics_test.gd
godot --headless --script res://tools/direct_engine_test.gd
godot --headless --script res://tools/direct_play_probe.gd -- --n=48 --seed=19
godot --audio-driver Dummy --resolution 800x800 --script res://tools/skin_sheet.gd -- --out=/tmp/pele
godot --audio-driver Dummy --resolution 480x600 --script res://tools/damage_sheet.gd -- --out=/tmp/rosto
godot --audio-driver Dummy --resolution 480x600 --script res://tools/damage_sheet.gd -- --corpo --out=/tmp/corpo
```

## Distribuição e limites

A prévia inclui Windows x64 sem assinatura, Android de teste com o identificador `com.noitedeluta.mma.controle` e o projeto Xcode sem assinatura. O APK usa as arquiteturas arm64-v8a e armeabi-v7a. As assinaturas v2 e v3 e o alinhamento foram verificados. Os arquivos de dados de Windows e iOS passaram no ensaio local de reabertura de um evento, controle pelo canto azul e alternância entre as vistas no Linux. Para gerar um IPA, escolha a equipe e o perfil de provisionamento no Xcode em um Mac.

As capturas foram renderizadas por software com Mesa llvmpipe via Xvfb. A cadência fixa do vídeo não mede o desempenho em tempo real. Os atletas usam malhas articuladas, animações e materiais procedurais. A pele, o sangue e a resposta a golpes são aproximações visuais. A versão continua em teste, com validação pendente em celulares físicos e Windows nativo. A sonda de interface informou dois objetos alocados ao encerrar.

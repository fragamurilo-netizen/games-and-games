# CagePulse MMA 4.0.9 — proporções, roupa e movimento

## Experimente uma foto

Abra a ficha de um atleta fictício adulto e entre em **Visual → Ajustar corpo por foto**. Use imagens próprias ou autorizadas. Para a primeira tentativa, use a imagem de demonstração `Medicao.png` que acompanha a distribuição.

1. Em **Medir foto no jogo**, escolha um JPG, PNG ou WebP de corpo inteiro. Use uma foto de frente, com luz uniforme, braços afastados, pés separados e fundo liso ou transparente. A leitura direta mede até 11 larguras. Se a silhueta se confundir com o fundo, ajuste as guias manualmente ou use o estúdio.
2. Para incluir as articulações, abra **Captura.html → Escaneamento corporal** em um navegador atual. No pacote de Windows, extraia a pasta inteira e use **Abrir estúdio** dentro do jogo. Selecione de uma a quatro fotos frontais diferentes da mesma pessoa ou use **Testar com atleta fictício**. Confira as linhas sobre cada foto e salve o arquivo de medidas.
3. No jogo, escolha **Importar medidas** e selecione o arquivo `.cps.json`. O exemplo `Corpo.cps.json` permite testar a importação sem tirar fotos.
4. Confira o corpo atual e a proposta em 3D de frente, em três quartos, de perfil ou em 2D. Os centímetros de braço, antebraço, coxa e canela são do modelo. Escolha 25%, 50%, 75% ou 100%. Use **Descartar** para voltar ou **Aplicar** para transferir os ajustes ao editor. Confirme a edição em **Visual**.

O processamento é local. O arquivo CPS1 contém a versão do formato, a quantidade de fotos aceitas e proporções numéricas. Os retratos públicos continuam estáticos. A ferramenta pode estimar até 14 proporções, incluindo a divisão entre braço e antebraço e entre coxa e canela. Preserva altura e envergadura da ficha, peso, atributos e regras do combate.

**Limites.** A captura estima a silhueta e a posição de articulações visíveis. A profundidade do corpo e a musculatura vêm do modelo do jogo. Uma foto frontal não permite recuperar uma malha 3D exata. Roupas largas, perspectiva, braços colados ao corpo e pés cortados comprometem a medida. O estúdio descarta duplicatas e medidas sem consenso. Revise o desenho e reduza a intensidade se o ajuste parecer excessivo.

## Ajuste o calção

Em **Visual → Roupa**, entre em **Corte** no MMA ou **Tecido** no boxe. O **Comprimento do calção** varia de 82% a 112% e a **Folga do tecido** de 65% a 130%. O valor de 100% mantém o molde original, inclusive nos kits antigos. Gire o atleta e confira o resultado em 3D. O cós acompanha o abdome e a barra acompanha a elevação da coxa.

## Veja a luta

No PC, selecione **Opções → Gráficos → Perfil do PC → Qualidade** e uma luta em **3D**. Observe a mudança do contorno dos ombros no jab, o calcanhar de trás no direto e o giro do pé de apoio antes do chute circular. A esquiva redistribui o peso entre quadril, joelho e antepé. O relevo da pele e o volume dos músculos variam com a flexão. As técnicas de vídeo usam o [fluxo de captura de movimento](CAPTURA_4_0_8.md).

O vídeo de demonstração mostra uma sequência programada no palco do jogo a 30 quadros por segundo, seguida de uma reprise a meia velocidade. O atleta do canto vermelho usa 75% do ajuste importado. A gravação quadro a quadro não mede o desempenho em tempo real.

## Verificação da versão

| Ensaio | Resultado local |
| --- | --- |
| Corpo | 305 verificações. Em quatro imagens sintéticas, 8 a 11 larguras na leitura direta e 11 a 14 proporções no estúdio |
| Ajuste à leitura | Em quatro importações o erro relativo médio entre as proporções solicitadas e as do modelo passou de 8,44–14,67% para 0,51–7,66%. Isso mede o ajuste ao arquivo, sem validar a precisão sobre pessoas reais |
| Forma e luz | 32 atletas, 96 verificações de relevo muscular e 88 de pele em movimento |
| Calção | 4.118 verificações em 162 combinações. Mais 20.700 pontos de barra avaliados em movimento |
| Apoio | 4.116 amostras e 52 contatos com as duas bases no MMA e no boxe. Nenhum pé invertido em 36.524 quadros |
| Antes e depois | Nos mesmos 202 quadros do atacante a 60 Hz, de 55% a 125% do tempo até o contato, os casos com ambos os antepés acima de 2,5% da altura de uma cabeça caíram de 26 para zero |
| Golpes | 48 lances de MMA e 48 de boxe a 60 Hz dentro dos limites de contato |
| Carreira | 1.200 lutas, 52 semanas em cada papel e referência de 26 semanas preservada nos modos sequencial e paralelo |
| Distribuição | 35 verificações nos dados de cada exportação carregados pelo Godot 4.7.2 no Linux. APK de teste com assinaturas v2 e v3. Projeto de iOS requer compilação e assinatura em um Mac |

O teste antigo `duel_space_test.gd` ainda acusa 36 diferenças entre coordenadas de quadril e eixo lateral nas projeções 2D e 3D. A comparação independente de 24 pares a 30, 60 e 120 Hz verificou o mesmo plano de ataque e erro máximo de superfície de 0,084 altura de cabeça, dentro do limite de 0,10. O teste antigo permanece inalterado.

Ainda aparecem um vinco no antebraço e facetas na panturrilha em alguns closes. Na flexão extrema, é possível ver a perna pela abertura da barra. Algumas sondas de interface registram objetos retidos ao sair. Desempenho, seletores de arquivo e controles nativos ainda precisam de conferência no Windows e em aparelhos físicos.

## Reprodução no projeto

Execute na pasta do jogo. A primeira montagem do estúdio baixa e confere o MediaPipe Tasks Vision 0.10.21 e o Pose Landmarker Full v1. Para incluir as demonstrações, acrescente `--corpo Medicao.png --exemplo Treino.mp4` com os arquivos da distribuição.

```sh
python3 tools/captura/video/montar.py Captura.html
godot --headless --import
godot --headless --script res://tools/check_scripts.gd
godot --headless --script res://tools/body_capture_probe.gd
godot --headless --script res://tools/limb_shape_probe.gd
godot --headless --script res://tools/kit_fit_3d_probe.gd
godot --headless --script res://tools/kinetic_chain_probe.gd
godot --headless --script res://tools/kinetic_chain_probe.gd -- --south
godot --headless --script res://tools/kinetic_chain_probe.gd -- --boxing
godot --headless --script res://tools/kinetic_chain_probe.gd -- --boxing --south
```

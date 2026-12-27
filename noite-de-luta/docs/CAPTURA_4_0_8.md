# CagePulse MMA 4.0.8 • Passos, contato e captura de movimento

## Experimente primeiro

1. No Windows, extraia a pasta inteira e abra `CagePulse.exe`. Mantenha o arquivo `.pck` ao lado do executável. No Android, a edição de teste usa o pacote separado `com.noitedeluta.mma.controle`.
2. Em **Opções → Captura de movimento → Importar captura**, selecione um arquivo `.cpm.json`. Confira o nome da técnica e confirme. Repita para as demais técnicas. Cada técnica aceita uma captura ativa. A substituição pede confirmação.
3. Em **Luta rápida**, escolha dois atletas fictícios adultos. Alterne **Pesagem**, **Guarda** e **Encarada** para ver o corpo e a postura. Confira a altura e o alcance. As três poses exigem as prévias 3D habilitadas. No PC, escolha o perfil **Qualidade** em **Opções → Gráficos**.
4. Experimente o jab no boxe e o chute lateral no MMA. A captura entra na preparação e no retorno à base. A luta continua decidindo o momento do contato, o alvo, a defesa e o dano. Para comparar, pause as capturas em Opções. A redução de movimento também as suspende.

A instalação é local e vale para as próximas lutas. Ao remover uma captura, o jogo volta à animação original da técnica e preserva o arquivo de origem.

## Referências de movimento

As duas gravações de partidas têm 640 × 360 pixels. No jab, o lutador da esquerda mede a distância enquanto o oponente se afasta com a guarda alta. No chute, o atleta da direita recolhe o joelho e estende a perna para o lado antes de recuperar a base. Ambos terminam fora de alcance. O marco usado para sincronizar os movimentos com o jogo é a extensão máxima visível.

| Arquivo de teste | Origem | Início aproximado | Extensão | Fim | Poses aceitas |
| --- | --- | --- | --- | --- | --- |
| `Jab.cpm.json` | Vídeo 1, mão direita da frente | 12min05,80s | 12min06,05s | 12min06,28s | 15 de 15 |
| `Chute-lateral.cpm.json` | Vídeo 7, perna direita | 3min21,98s | 3min22,37s | 3min22,68s | 22 de 22 |
| `Gancho.cpm.json` | `Treino.mp4`, demonstração do CagePulse | 0,90s | 1,067s | 1,31s | 13 de 13 |

Cada análise usou um recorte com um único lutador. As amostras foram suavizadas sem preencher lacunas nesses três trechos. Os dois primeiros vídeos mostram animações de jogos. A observação de uma câmera permite estimar a orientação dos membros e a cadência. Ela não mede força de impacto, profundidade anatômica ou movimento de um atleta real em estúdio. O pacote de demonstração guarda as direções estimadas, sem imagens, rostos ou áudio das partidas.

## Como medir outro golpe

Abra **Captura.html** em um navegador recente no PC. O arquivo distribuído contém o estimador de pose e um treino fictício. Clique em **Testar gancho de exemplo** para conferir a sobreposição do esqueleto. O processamento funciona localmente.

- Escolha um vídeo próprio ou autorizado de um adulto, de preferência com a câmera fixa, de lado, pés e mãos visíveis.
- Arraste um retângulo ao redor de um atleta. Deixe margem para o braço ou a perna chegar à extensão máxima. Evite cortes e cruzamentos com o oponente.
- Selecione a técnica, a direção para onde ele olha e o lado anatômico que executa o golpe. O lado do atleta independe do lado da tela.
- Marque o início, o instante de contato e o retorno. O trecho deve durar de 0,3 a 3 segundos, com ao menos 0,06 segundo de cada lado do contato.
- Use **Extrair movimento** e **Rever em câmera lenta**. Confira ombro, cotovelo, punho, joelho e tornozelo. Se o detector trocar os lados, refaça o recorte. A visibilidade indicada é a estimativa do detector, sem garantia de precisão anatômica.
- Clique em **Salvar captura** e importe o arquivo no jogo. Para usar no celular, transfira apenas o JSON.

O estúdio reconhece jab, direto, ganchos e uppercuts de frente e de trás, chute frontal, circular e lateral. O formato CPM1 contém a técnica, o lado, a duração, a fração de contato, a quantidade de poses medidas e 12 direções unitárias por amostra. O conversor exige pelo menos 80% das amostras válidas e uma pose válida no contato. O jogo limita cada arquivo a 96 KiB e valida estrutura, durações, quantidades e vetores. Os movimentos ficam em `user://capturas/` fora da carreira.

## Corpo, rosto e uniforme

Em **Visual → Ajustar rosto por foto** ou **Ajustar corpo por foto**, combine até quatro referências próprias de frente e perfil. Posicione as guias e revise o resultado nas vistas do editor. **Revisar retrato salvo no aparelho** usa a foto local daquela ficha. Nas fichas de atletas reais, **Ver retrato salvo** mostra a imagem e o crédito disponíveis. A foto pública permanece estática.

A calibração ajusta proporções do modelo existente, incluindo projeção do nariz e do queixo, ombros, cintura, quadril, pescoço, tórax, coxa e panturrilha. Uma foto só do rosto não fornece as medidas do corpo. Trata-se de ajuste por projeção, sem reconstrução volumétrica ou escaneamento 3D. A definição do abdômen e do ombro varia com o corpo. O material das roupas trata de forma distinta tecido solto, compressão e uniforme de boxe.

## Durante a luta

Ao encurtar a distância, o pé da frente inicia o passo e o outro recompõe a base. Na saída, a ordem se inverte. A aproximação considera as duas envergaduras e o deslocamento lateral. O impacto distingue o golpe limpo, o parcial, o raspão e a aparada. Cabeça, tronco e base respondem em momentos diferentes. Na tomada de costas em 3D, os ganchos acompanham as coxas e a mão que defende acompanha o antebraço. A animação também trata a desistência e a soltura.

## Como conferir no projeto

Use Godot 4.7.2 na pasta do jogo. Para gerar o HTML, Python 3 baixa a biblioteca MediaPipe Tasks Vision 0.10.21 e o modelo Pose Landmarker Full v1 na primeira execução e verifica os hashes dos arquivos. O argumento opcional `--exemplo Treino.mp4` incorpora o treino da distribuição.

```sh
python3 tools/captura/video/montar.py Captura.html
godot --headless --import
godot --headless --script res://tools/video_motion_probe.gd
godot --headless --script res://tools/step_drag_probe.gd
godot --headless --script res://tools/contact_response_probe.gd
godot --headless --script res://tools/strike_contact_3d_probe.gd -- --boxing --hz=30
godot --headless --script res://tools/photo_calibration_probe.gd
godot --headless --script res://tools/lineup_pose_probe.gd
godot --headless --script res://tools/faceoff_pose_probe.gd
godot --headless --script res://tools/back_control_3d_probe.gd
```

Para conferir arquivos externos, acrescente `-- --file=/caminho/Jab.cpm.json --file=/caminho/Chute-lateral.cpm.json --file=/caminho/Gancho.cpm.json` ao comando do teste de vídeo.

| Ensaio local | Observação |
| --- | --- |
| Captura | 160 verificações com os três arquivos, incluindo persistência, espelhamento, contato, pausa e remoção |
| Passada e apoio | 96 passos direcionais sem cruzar os pés. Em 36.524 quadros, nenhum pé invertido |
| Impacto | 1.035 quadros em 2D e 3D a 30, 60 e 120 Hz |
| Solo | 2.896 quadros de controle das costas e 10 reprises |
| Pesagem, guarda e encarada | 28 poses, erro de comprimento abaixo de 0,000001 altura de cabeça |
| Calibração | Nas quatro referências sintéticas, o erro médio das larguras por modelo caiu de 13,1–19,4% para 2,2–6,8% |
| Simulação | 1.200 lutas e duas simulações de 52 semanas. Na referência de 26 semanas com 613 lutas, o modo sequencial e o paralelo mantiveram a mesma impressão |

### Limites dos ensaios

O teste antigo `duel_space_test.gd` continua com 36 divergências reproduzidas também na 4.0.7. Ele compara diretamente as coordenadas de quadril nas duas vistas e espera deslocamento lateral zero no contato. A vista 3D tem distância inicial, alcance e frenagem próprios. Numa verificação independente de 24 pares, o plano de ataque coincidiu e a distância máxima de contato na superfície ficou em 0,082 altura de cabeça, com limite de 0,10. O teste antigo foi mantido.

O ambiente de verificação usa Linux e renderização por software. O ensaio de dados exportados usa o Godot local. A validação de desempenho, entrada e seletores nativos exige os dispositivos de destino. A edição Android usa assinatura de teste. O projeto iOS requer macOS, Xcode e assinatura. Algumas sondas de interface ainda reportam objetos retidos ao encerrar o Godot.

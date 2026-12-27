# Podium 1.2 · avaliação técnica e artística

Base de comparação `372ff67f`. O catálogo contém 156 provas de 51 esportes. Esta avaliação cobre os sistemas compartilhados e uma amostra de partidas. Cada estado vale para o escopo indicado. A direção de arte, o ícone e o desenho dos menus foram preservados.

## Estado por frente

| Frente | Estado | Evidência e critério de aceitação |
| --- | --- | --- |
| Identidade | Pronto | `icon.svg`, `data/marca.json`, abertura, fontes e `scripts/ui/brand.gd` intactos. Manter a leitura de saves antigos e o substantivo “pódio” nas premiações. |
| Interface e controles | Aceitável e integrado | `ctl.gd` separa as curvas de resposta do analógico da navegação. Conferir foco, retorno e limites de texto a 1024 × 576 com escala de 130%, inclusive no placar e nos recordes. |
| Imagem | Aceitável e integrado | Godot 4.7.2, Forward+ e Vulkan. `stage.gd` combina luz em HDR interno, AgX, sombras em cascatas, SSAO, SSIL e reflexos conforme o nível. Conferir pele e tecido branco ao sol, à noite e no ginásio. Avaliar rastros da bola e do cabelo com TAA e FSR 2. Sem indicação de saída HDR, DLSS ou traçado de raios. |
| Personagens | Em aprimoramento | Bases MakeHuman, variação corporal, deformação muscular, dispersão na pele, suor, olhos, fios, barba e tecido simulado. Conferir rosto de perto, silhueta na troca de nível de detalhe e gola do judô sob tração. A boca segue o texto, sem alinhamento fonético ao áudio. |
| Animação e contato | Em aprimoramento | `steps.gd` seleciona movimentos por trajetória e apoios em ações específicas. Captura, cinemática inversa, inércia e quedas físicas coexistem com gestos procedurais. A transferência de peso passou a 30, 60 e 120 Hz. Persistem desvios de contato, quantificados abaixo. |
| Arenas | Em aprimoramento | Arquibancadas por setores com `MultiMesh`, perímetro e mapas de piso. `venue_detail_test` passou em 25.398 verificações de arquibancadas e trilhos. Procurar repetições, sombras desconectadas e degraus flutuantes no plano geral e junto ao chão. |
| Transmissão | Aceitável e integrado | `diretor.gd` antecipa a ação e `tv_cam.gd` ajusta o foco. As 150 verificações de `broadcast_test` passaram, incluindo pressão simulada sobre a resolução e o enquadramento dos três medalhistas nos oito modos de câmera. Conferir cortes e replays lentos. O histórico de poses não garante a reprodução exata de cada dobra ou grão de areia. |
| Áudio | Aceitável e integrado | 28 vozes reutilizáveis, perspectiva do ouvinte, passos por superfície e redução da ambiência durante a fala. Ouvir saque, arquibancada e entrega de medalhas em sequência. A vinheta deve tocar uma vez e a narração permanecer inteligível. |
| Desempenho | Em aprimoramento | `mount.gd` e `cast.gd` distribuem a montagem e reutilizam malhas. Há resolução dinâmica e redução de detalhe por distância. Faltam medições de residência de texturas e eficácia da oclusão em arenas lotadas. |
| QA e integração | Em aprimoramento | Exigir `tools/chk.sh`, `tools/ci.sh`, provas alteradas com sementes 1, 2 e 3 e comparação de capturas com a mesma câmera. Reabrir partidas e verificar o encerramento sem avisos de recursos Vulkan pendentes. |
| Medida de apoio no skate | Aceitável e integrado | `tranco_test` mede a sola em relação à prancha e a remada em relação à pista. Na rua foram 0,183 m/s sobre a prancha (2.556 amostras) e no park, 0,146 m/s (2.884). Houve só 13 e 11 amostras de remada. `park_moves_test` verificou a medição e 33 pousos sem falhas. |
| Validação no PC de destino | Bloqueado por dependência real | Exige Windows x64, placa física e controle conectado para medir tempos, uso de memória dedicada, zona morta e vibração. |

## Movimento medido

`bash tools/run.sh tranco_test --ev=fut_m,basq_m,tenis_m,volei_m,skate_rua_m --max=40 --sd=1` usa um robô, corpo compartilhado e passo de 1/60 s, sem redução de detalhe. Um tranco é um quadro em que a velocidade angular de algum osso monitorado muda mais de 25 rad/s. A introdução é excluída. A amostra de tênis incorpora também a correção de bolas baixas de `c691e18d`.

| Prova masculina | Trancos por atleta/min antes → depois | Maior variação em rad/s antes → depois |
| --- | ---: | ---: |
| Futebol | 18,5 → 14,3 | 78 → 63 |
| Basquete | 19,4 → 18,1 | 158 → 73 |
| Tênis | 76,7 → 42,5 | 148 → 120 |
| Vôlei | 25,1 → 18,7 | 150 → 42 |
| Skate de rua | 13,7 → 13,7 | 34 → 34 |

No futebol, a velocidade média do pé apoiado caiu de 0,124 para 0,075 m/s. No vôlei ficou em 0,192 m/s, ante 0,191. Em outro ensaio, `corpo_test` marcou penetração do braço em 0,36% de 4.667 amostras do vôlei. No tênis, `raquete_test` encontrou 4 de 56 batidas a mais de 17 cm da bola. Em um ensaio maior com as sementes 1, 2 e 3, foram 11 desvios em 163 batidas masculinas e 8 em 166 femininas. Não houve saltos da bacia acima de 25 cm durante a troca de bolas. Revisar os lances de maior desvio em vídeo.

## Orçamento e método de medição

Na base, o tênis a 640 × 360 em Média, com 4 quadros de aquecimento e 18 medidos, registrou 243 chamadas e 1.550.376 primitivas na mediana. A simulação levou 3,91 ms na mediana e o quadro completo levou 3,92 segundos. O P95 do quadro coincidiu com o máximo de 5,80 segundos. O motor informou 385 MiB de memória estática e 368 MiB de vídeo, incluindo 218 MiB de texturas. O Vulkan usou **llvmpipe por software**. Esses números servem para reproduzir a carga de trabalho. Não permitem estimar FPS nem VRAM em uma placa dedicada.

Na 1.2, nas mesmas condições de cena, o motor informou 1.512.464 primitivas e 243 chamadas na mediana, com 368,51 MiB de vídeo e 217,51 MiB de texturas. O quadro levou 1,32 s na mediana e 1,62 s no P95. O pico de memória estática foi de 382,72 MiB. A carga de CPU e o cache de shaders variaram entre as execuções, o que inviabiliza atribuir a diferença de tempo a uma otimização específica. A lista de recursos gráficos pendentes no encerramento passou de oito a zero.

Metas propostas para Windows, sujeitas a validação em três execuções por cenário.

| Saída e nível | Tempo de quadro P95 | Orçamento de vídeo |
| --- | ---: | ---: |
| 720p · Baixa | ≤ 33,33 ms | 3,2 GiB em 4 GiB |
| 1080p · Alta | ≤ 16,67 ms | 4,8 GiB em 6 GiB |
| 1440p · Cinematográfica | ≤ 33,33 ms | 6,4 GiB em 8 GiB |

Executar `godot --resolution 1920x1080 -- --tool=frame_profile --ev=tenis_m --q=2 --start=8 --frames=600 --warm=60` e repetir com futebol e basquete, variando resolução e níveis de 0 a 4. Registrar placa, driver, mediana, P95, máximo, montagem e picos de memória. Conferir estabilização da memória residente do processo após dez trocas de prova. Comparar com resolução automática separadamente.

## Recursos e custo de integração

Os diretórios de humanos, texturas, sons e animações ocupam cerca de 92, 33, 24 e 7 MiB em disco. Consultar [créditos e licenças](../CREDITOS.md) antes de redistribuir. As opções abaixo dispensam pagamento de licença.

| Fonte | Decisão e custo técnico |
| --- | --- |
| [Poly Haven](https://polyhaven.com/license) · CC0 | Madeira e concreto integrados. `pack_surfaces.py` reúne normal, rugosidade e luminosidade em 1K. Cada mapa RGBA8 sem compressão com mipmaps ocupa cerca de 5,33 MiB. |
| [MakeHuman](https://static.makehumancommunity.org/makehuman/faq/can_i_sell_models_created_with_makehuman.html) e [Quaternius](https://quaternius.com/packs/universalanimationlibrary.html) · CC0 para os ativos indicados | Manter as bases compatíveis. Um novo corpo exigiria refazer pesos e ajuste das roupas. Capturas da CMU seguem o aviso próprio nos créditos. |
| [ambientCG](https://docs.ambientcg.com/license/) · CC0 | Alternativa para pisos. Custo baixo após conferir escala física, normal OpenGL e repetição sob luz rasante. |
| [Godot Motion Matching](https://github.com/GuilhermeGSousa/godot-motion-matching) e [Godot Sound Manager](https://github.com/nathanhoad/godot_sound_manager) · MIT | Adiados. O primeiro exigiria validar extensão nativa, retargeting e exportação. O segundo duplicaria o gerenciamento de vozes e exigiria refazer a mixagem. |

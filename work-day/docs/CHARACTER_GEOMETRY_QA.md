# Passo de anatomia, roupa e LOD
Base `1b363e724d8bc8b79a09ce072fac9294856c12b0`. Godot 4.7.2.
## O que mudou
- Relevo de maçãs, mandíbula/masseter, canal nasal e concha da orelha. A forma nova não alimenta os cálculos de ossos, pesos faciais, posição da íris ou pintura. Âncoras de olhar, lábios e pálpebras mantidas.
- Dorso da mão, nós e polpa das falanges menos cilíndricos. Transição gradual na cor da palma. Unhas seguem a linha da falange e saem do LOD mais distante. Não há troca dos ossos, animações ou das silhuetas principais.
- Dobras volumétricas em cintura, mangas e joelhos guiam-se pela folga e pela topologia existente. Peças sociais recebem vinco e acabamento ótico distinto de jeans/moletom. O peitilho usa as posições de repouso; a roupa reaproveita os mapas procedurais existentes, sem imagens externas ou mapas novos. Botões, gola, borda e sobreposição recebem transições explícitas.
- Correção de LOD: a seleção de vértices da roupa agora considera os três níveis. A base remapeava apenas os cantos pertinentes ao LOD cheio e passava -1 onde as faces simplificadas precisavam de um canto fora do conjunto.
## Evidência técnica
- 75 corpos na base/candidato: 22 agência, 20 advocacia, 30 atendimento, três protagonistas (duas variantes). Mesmos nomes, rest transforms, pais e ordem dos 60 ossos. Hashes iguais dos pesos/índices de osso da superfície do corpo. As roupas preservam os pesos da gaiola e usam esses mesmos pesos nos vértices adicionais.
- 22.217 ocorrências de índice de LOD inválido nos 75 modelos-base; 0 no candidato. Sem triângulos adicionais no LOD cheio ou intermediário. O LOD distante tem 240 triângulos a menos por modelo. +6.162 vértices no conjunto (até +149 por modelo), todos para atender às faces de LOD de roupa que antes apontavam para -1.
- 58.258 vértices de rosto e 53.355 dos dedos/unhas se deslocaram mais de 0,05 mm. Medianas condicionais de 0,72 e 0,18 mm. A contagem mede alteração, não qualidade visual. A cavidade das unhas e geometria de roupa exigem inspeção em render.
- Construção serial na nuvem, apenas vetores: base 98,2/127,4 ms (mediana/p95); candidato 106,2/135,7 ms. Não é tempo de quadro nem benchmark de GPU.
- Teste real de Game/editor/salvamento isolado aprovado nas três empresas. Nenhum conteúdo de história, catálogo, UI, câmera ou formato de save mudou.
## Como repetir
Com HOME/XDG descartáveis:
```sh
godot --headless --path work-day --editor --import --quit
godot --headless --path work-day -- --tool=character_geometry_test
godot --headless --path work-day -- --tool=work_day_integration_test --empresa=agencia --qa-save
```
Para a referência, copie apenas o teste de geometria para a base e acrescente `--baseline` (registra índices inválidos existentes sem falhar o controle). `--mesh-report=/diretorio/ja-existente` exporta posições para comparação por região.
## Falta validar em janela
Não foram capturadas imagens Forward+ neste ambiente. Comparar antes/depois os mesmos NPCs: Renata e Diego (agência), Heloísa e Otávio (advocacia), Rosana e Lurdes (atendimento) e as duas variantes do chefe, com a mesma iluminação/câmera. Conferir rosto de perfil, mão apoiada em mesa, braços dobrados, joelho/calça e passagem para LOD distante. Avaliar clipping de roupa junto a gravata/cinto e unhas em mãos em movimento; medir FPS no Windows antes de aprovar arte.

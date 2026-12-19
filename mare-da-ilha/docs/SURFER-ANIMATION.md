# Surfista articulado: corte visual autoral

## Escopo

Substitui apenas o surfista do jogador e a prancha. Não altera física, pontuação, salvamento, inteligência dos NPCs, torneios, água, mapa ou câmera. O controlador visual lê os estados já existentes e não modifica nenhum deles.

- Geometria original e determinística, sem downloads nem assets de terceiros.
- Proporções adultas estilizadas, torso contornado, cabeça com mandíbula, cabelo, orelhas e nariz, braços e pernas separados em articulações.
- Remada alternada; subida com plantio das palmas, recolhimento dos pés e extensão em 0,82 segundo; transferência de peso na curva; queda e flutuação sem apagar o corpo.
- IK de dois segmentos mantém os comprimentos de braços e pernas. Pés permanecem no deck na posição de surf; ambas as mãos permanecem no deck durante a fase de apoio da subida.
- Prancha com perfil longitudinal, rocker de bico, rails arredondados, concavidade inferior discreta, stringer, deck antiderrapante e três quilhas. Leash acompanha o tornozelo traseiro no modo alto.
- Partes articuladas são agrupadas por material em buffers pequenos. Limite de 9 desenhos sólidos, mais 1 linha de leash, 7.740 triângulos e 5.540 vértices. O modo leve suprime detalhes, mas mantém a mesma articulação; não é ainda um LOD geométrico completo.

## Contrato

`createSurferRig(profile = {})` retorna `{ root, update(state), setQuality(name), getPose(), getStats(), dispose() }`. `profile` aceita `skin`, `hair`, `top`, `bottom`, `board`, `height` e `gender`. `sampleSurferPose(state)` é independente do renderizador e testável em Node.

Integração na cena é mínima: importar `createSurferRig`, substituir `createRider()`, repassar `setQuality` e opcionalmente expor `surfer: rider.getStats()`. Remover somente a antiga função `createRider`. O patch não deve substituir `scene.js` inteiro em revisões posteriores, pois a 0.4 acrescenta Beco da Restinga.

## Validação

`npm test`: 89 testes, sendo 81 existentes e 8 novos, sobre c2d6. Na composição isolada da versão 0.4 publicada (51753ce), 103 testes passaram: 95 existentes e 8 novos; os hashes de runtime e dependências foram conferidos contra o manifesto final 0.4. `npm run build`: passa. O aviso de pacote Three.js acima de 500 kB permanece.

`tests/surfer-browser.mjs` percorre a entrada real com teclas: caminhada, remada, subida, surf, curva, queda, retorno e nova caminhada. Executa WebGL2 e WebGPU, alto e leve, em contexto limpo e build compilado. Nenhum setter ou alteração de estado do jogo. Evidência em `artifacts/surfer-gate/results.json` e imagens por perfil. O resultado só está completo quando houver quatro entradas sem erros.

A medição de CPU isolada em Node na nuvem (300 atualizações depois de 60 de aquecimento) levou cerca de 22 ms no total. Isto não é FPS do jogo nem resultado de GPU real ou de celular. Os testes gráficos usam Chromium com SwiftShader; não demonstram desempenho Android.

## Limites e próximo trabalho

Este corte não representa equivalência gráfica com Virtual Surfing nem jogo completo. A câmera atual continua distante; o personagem é deliberadamente estilizado. Há limites visíveis nas junções de malhas, ausência de deformação contínua da pele e dedos simplificados.

1. Migrar os três NPCs surfistas para as mesmas poses usando lotes instanciados, sem multiplicar 9 chamadas por NPC. Preservar perfis, identidades e IA da Copa.
2. Validar contato com guidão, pedais e skate em rotas reais. Há poses compatíveis, mas a rodada atual de QA se concentra no surf.
3. Criar LOD geométrico verdadeiro e comparar tempos de quadro em hardware real, inclusive no aparelho-alvo.
4. Refinar mãos, pés, rosto, transição costa/água e junções de pele; incluir postura regular/goofy sem mudar a física do campeonato.
5. Repetir o trajeto completo na revisão integrada com Beco e Copa, além de testar persistência e ausência de regressões no campeonato.

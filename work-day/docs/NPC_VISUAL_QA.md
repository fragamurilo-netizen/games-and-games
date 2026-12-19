# NPCs: materiais e inspeção no editor

Base: `6624f6a0a4b60313e2683b8cb59e1f22c5e5d988`, Godot 4.7.2.

## Mudanças

- Pele com micro-relevo e cavidades mais discretos, mantendo a cor personalizada; materiais de cabelo liso/cacheado preservam melhor a cor nas cavidades. A córnea e a esclera têm asperezas diferentes.
- Relevo de poros e tecido é filtrado quando fica menor que um pixel. A borda desfiada do cabelo passa a usar coordenadas do próprio cabelo, sem pontilhado fixo à tela. A anisotropia rejeita referenciais de UV degenerados.
- `faixa_peito`, já existente no catálogo de estampas, agora é uma faixa proporcional à altura do personagem, em vez de cair no fallback floral.
- Editor: frente, perfil, costas, retrato, corpo inteiro, pausa do giro, zoom pela roda e redefinição da vista. Enquadramento ajusta-se à altura. A luz de preenchimento mostra o lado sombreado sem depender do brilho de contorno.
- Fechar o editor aguarda e descarta seu trabalho de malha pendente; soltar o mouse fora da prévia encerra o arraste.

## Contratos preservados

Sem alterações em histórias, dados, personalidade, regras das empresas, formato de salvamento, partes da malha, esqueleto, pesos, poses ou animações. As sete abas permanecem. Nenhuma textura nova, superfície, osso ou vértice foi acrescentado. Os materiais continuam compartilhados. Arte procedural derivada do próprio projeto, sem modelos ou imagens de terceiros.

## Testes reproduzíveis

Use diretórios HOME/XDG separados para não ler o save pessoal. A ferramenta não salva nenhum NPC.

```sh
godot --headless --path work-day --editor --import --quit
godot --headless --path work-day -- --tool=npc_visual_test --full
```

A ferramenta cobre 22 funcionários da agência, 20 da advocacia e 30 do atendimento; geometria finita, pesos de skin, 60 ossos, uniforme de altura e prévia nas três empresas. Testa as sete abas, presets de câmera, limites do zoom, soltura fora da prévia, encerramento de build pendente e invariância dos dados durante a inspeção. Para comparar com a base, copie apenas a ferramenta para aquela cópia e use `--baseline --full`; desconsidere `build_ms` na comparação dos relatórios.

Validação realizada na nuvem com Godot 4.7.2: 72 modelos na base e 72 no candidato, zero falhas. Hashes das posições, normais, índices, UVs e pesos coincidiram para os mesmos personagens. Importação e compilação dos dois shaders passaram. Um shader inválido proposital, fora do projeto, confirmou que o compilador headless detecta erros.

## Falta aprovação visual

Headless não produz prova de imagem ou FPS de GPU. O ambiente de teste não ofereceu janela nativa/Vulkan para capturar o renderizador Forward+. Ainda é necessário comparar no mesmo PC e câmera: Renata/Diego (agência), Heloísa/Otávio (advocacia), Rosana/Lurdes (atendimento); roupa/cabelo de perto, movimento lento e distância da câmera do jogo. Usar os comandos `npc_shot`, `editor_shot` e `game_shot` documentados no AGENTS.md. Não considerar esta validação técnica como aprovação visual final.

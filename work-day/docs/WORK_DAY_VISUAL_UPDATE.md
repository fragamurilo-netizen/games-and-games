# Work Day: escritório, NPCs e animações

Base de trabalho: `6624f6a0a4b60313e2683b8cb59e1f22c5e5d988`, branch `claude/work-day-prototipo`. Godot 4.7.2. É uma evolução do protótipo existente, não um jogo refeito.

## O que mudou

- Escritório: materiais de carpete em placas, madeira, tecido e metal; relevo filtrado por distância; difusores das luminárias, monitores cenográficos e pias abertas. Reflexo estático da arquitetura, sem capturar personagens. Sombras e ambiente recalibrados. Não é um espelho dinâmico.
- NPCs: detalhes de pele/cabelo/olhos mais contidos, filtragem dos detalhes pequenos e correção da estampa de faixa. Editor com vistas frontal, lateral, traseira, retrato, corpo inteiro, zoom e pausa do giro. Mantém as sete abas, os modelos e os dados existentes.
- Animações: digitação em rajadas com dedos independentes e pausa de leitura/mouse; celular, conversa e reunião sentados; almoço com a pose de comer; gesto da impressora. A pose agora respeita a atividade e o assento.
- Transições: aproximação exponencial em vez de teleporte acima de 3 m; passos baseados no deslocamento exibido; tempo da animação não é descartado no avanço rápido; sentar só depois de se aproximar e se alinhar à cadeira; antecipação do tronco ao sentar/levantar; pés adaptados ao assento e à estatura. Troca de aparência preserva pose e fase; balões acompanham a altura do corpo.
- Encerramento: os trabalhos de reconstrução pendentes de Worker/editor são aguardados e descartados ao sair, sem deixar tarefa órfã.

Nenhuma história, evento, fórmula econômica, personalidade, regra de empresa, planta de navegação ou formato de save foi alterado. Não foram adicionadas texturas externas ou modelos importados.

## Verificação técnica

Testes automatizados em cópia isolada, com diretórios de usuário descartáveis:

- `animation_regression`: 15 verificações, zero falhas no código integrado. Onze dessas condições falhavam no baseline. O erro máximo vertical do tornozelo em três estaturas e três alturas de assento caiu de 19,27 cm para 0,82 cm. A checagem é matemática, não julgamento visual.
- `work_day_integration_test`: 28 verificações por empresa, nas três empresas (22, 20 e 30 funcionários). Abre o Game real, verifica construção de corpos, 60 ossos por personagem, relógio 1x/20x/pausa, evento e escolha pelo sinal do botão, ficha, editor, sete abas, salvamento por empresa, rebuild e recarga da edição numa nova partida.
- `npc_visual_test --full`: 72 modelos e prévias das três empresas, sem falhas. Geometria, índices, normais, UVs e pesos dos modelos preservados. Ver `NPC_VISUAL_QA.md`.
- Escritórios: portas, vagas, navegação, elenco e quantidade de luzes preservados. A geometria do cenário cresceu aproximadamente 0,9–1,2%, com uma malha e uma sonda de reflexo estática a mais por empresa. Isto não mede FPS de GPU.

## Reproduzir

Importe primeiro uma cópia do projeto. Para os testes de save, use diretórios HOME/XDG_DATA_HOME vazios e descartáveis. O runner recusa uma pasta que já contém `work_day_npcs.json` e remove apenas o save que ele próprio criou.

```sh
godot --headless --path work-day --import
godot --headless --path work-day -- --tool=animation_regression
godot --headless --path work-day -- --tool=npc_visual_test --full
# Em um diretório de usuário isolado, repetir para agencia, advocacia e atendimento:
godot --headless --path work-day -- --tool=work_day_integration_test --empresa=agencia --qa-save
```

Exigir código de saída zero, marcador de conclusão e ausência de `SCRIPT ERROR`/`ERROR` nos logs. Sem `--qa-save`, o teste de integração abre/fecha o editor, mas não grava edições.

## Pendente: aprovação visual

A nuvem executou os testes em modo **headless**, sem janela nativa. O projeto continua configurado como Forward+, mas isso não comprova renderização visual, qualidade artística, desempenho de GPU ou fluidez percebida. Não foram produzidas fotos nem export Windows nesta etapa.

Antes de considerar o visual aprovado, executar no renderizador completo as ferramentas existentes `game_shot`, `npc_shot` e `editor_shot`, nas três empresas, e inspecionar o jogo em movimento: braços/teclado, pés/cadeira, roupas ao sentar, entrada/saída de poses, giro/zoom, luz noturna, reflexos e leitura das telas. Não foi feita revisão manual jogando.

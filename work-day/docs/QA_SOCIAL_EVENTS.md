# QA Work Day: interação social e eventos

- Conversas autônomas usam navegação real, com abertura, resposta, encerramento, recusa e interrupção. Podem retomar assunto lembrado, sem revelar segredos.
- Amizade, confiança e respeito profissional são direcionais e separados. Até 12 memórias por pessoa; estado social local e versionado por empresa, isolado do editor de NPCs. Não é um save de campanha, não há rede nem telemetria.
- 24 eventos existentes preservados e 48 novos, total 72. Sorteio em intervalos da simulação, no máximo um novo modal por dia; processos vencidos têm prioridade. Cues de reação não mudam efeitos ou posse.
- Neste corte combinado, decisões de escritório aguardam o chefe enquanto ele está em outro andar. Conversas autônomas e memória não dependem da câmera nem de sua presença. Sem acrescentar chat, consentimento ou apps de computador.

## Reproduzir no Godot 4.7.2

- `--tool=social_test`: 5 dias por empresa repetidos com seed fixa, sem ação do chefe; valida autonomia, retomada, limites, recarga e isolamento.
- `--tool=event_catalog_test --natural`: 48 eventos em cada empresa e 288 ramos em cenários atingíveis, mais 6 dias por empresa repetidos com RNG global diferente. Alcançável não significa aparecer em uma única partida.
- `--tool=social_visual_regression --empresa=<id>`: 13 checagens/empresa de cues, estados, entrega, xícara e câmera a 20x.

Testes headless em Linux. Não certificam aparência na GPU, FPS nem export/instalação no Windows.

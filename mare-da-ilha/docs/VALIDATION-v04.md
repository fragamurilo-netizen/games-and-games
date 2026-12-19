# Maré da Ilha · validação do corte 0.4

## Escopo

Copa local contra três surfistas da ilha e primeira ligação jogável casa–oficina–viveiro–mirante. A costa e o shader do corte anterior continuam os mesmos. Não é uma campanha ou uma versão final.

- `npm test` cobre a física, o dia e noite, as rotinas, a costa, mobilidade, colisores do Beco, serviços, evolução de saves e regras da Copa.
- `tests/island-day-integration.test.js` percorre fisicamente o mapa com o controlador real e faz uma vistoria completa antes da Copa tardia. Verifica quatro pessoas com notas de ondas reais, pódio e saldo reaberto sem prêmio duplicado. É uma simulação determinística sem renderer.
- `npm run test:district` dirige o jogo real em Chromium pelo teclado e pelos botões. `npm run test:cup` inclui chamada, remada, bateria, pausa, ranking e recarga. Com `TEST_FULL_DAY=1`, inicia por um save de versão 1 com relógio às 18h e percorre também casa, vistoria e retorno ao balcão. `TEST_URL` é o servidor HTTP local; `CHROMIUM_PATH` permite usar o binário instalado.
- Para testar sem script, comece na praia; siga para oeste até a casa, suba à oficina e complete a vistoria. Volte às boias pelo quiosque, inscreva-se e escolha “Entrar na bateria”. Só realce dourado não basta: respeite a prioridade da próxima crista.
- A saída do jogo interrompe uma Copa em andamento. O resultado pago é salvo com a carteira, no mesmo registro, finalizado localmente. Não há servidor, modo online, retomada de uma bateria parcial ou garantia de desempenho em hardware não medido.

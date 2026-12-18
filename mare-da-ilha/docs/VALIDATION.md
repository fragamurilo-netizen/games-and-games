# Validação da base 0.1

Checagem em 18 de dezembro de 2026, no computador de nuvem, sem usar o PC do proprietário.

## Confirmado

- `npm ci` com versões fixadas no lockfile.
- `npm test`: 12 testes de lógica aprovados.
- `npm run build`: compilação aprovada. Bundle principal de aproximadamente 847 kB sem compressão / 232 kB gzip, mais CSS. O aviso do Vite sobre chunk maior que 500 kB é informativo; a maior parte é o motor Three.js/WebGPU.
- Chromium de teste com SwiftShader: WebGL2 realmente inicializado, frames e draw calls registrados.
- Screenshots reais do menu e de uma onda surfada revisados. O surfista, prancha, praia, mar e UI aparecem.
- Suíte real de navegador aprovada em duas passagens: WebGL2 forçado e seleção automática (que usou WebGL2). Ambas completaram caminhada, remada, captura, onda inteira, placar, caldo, retry, pausa, persistência após reload e resize. Zero erros de runtime registrados. Placar das passagens: 876 e 863 pontos.
- Toque móvel emulado: controles visíveis e movimento confirmado com eventos de toque reais no navegador. Um teste adicional confirmou a soltura do botão e desaceleração até parar; espaçamento do direcional corrigido. Layout de 390 × 844 inspecionado. Não substitui teste em aparelho físico.
- Uma falha inicial de enquadramento no atalho foi corrigida e o novo enquadramento foi inspecionado.
- Objetos estáticos agrupados por material, rochas instanciadas, resolução limitada, buffers do mar reutilizados e qualidade leve disponível.

## Limitações / verificação pendente

- Não foi provado WebGPU nativo com GPU física. Suporte da API e fallback estão implementados; WebGL2 não é chamado de WebGPU.
- A primeira passagem em software sofreu timeout; depois da redução de draw calls e ampliação da margem da automação, a suíte completa passou. Isso não constitui prova de desempenho em hardware real. O resultado local está em `artifacts/browser-results.json` (não versionado).
- Não há benchmark de FPS em PC/Android do usuário. SwiftShader não representa o desempenho de uma GPU real.
- Não foi validada recuperação de perda do dispositivo gráfico.
- Personagem, animações e vegetação são protótipos procedurais. Não há casas/interiores, moradores, bairros habitados ou campanha.
- Som é ambiente sintetizado simples, opcional; não é trilha final.

## Reproduzir

Use os comandos no README. Não é necessário serviço externo depois do build. Os testes não dependem de alterar posição/placar através de debug: `window.__MARE__` só fornece leituras quando `?qa=1` está ativo.

# Validação da base 0.1

Checagem em 18 de dezembro de 2026, no computador de nuvem, sem usar o PC do proprietário.

## Confirmado

- `npm ci` com versões fixadas no lockfile.
- `npm test`: 12 testes de lógica aprovados.
- `npm run build`: compilação aprovada. Bundle principal de aproximadamente 847 kB sem compressão / 232 kB gzip, mais CSS. O aviso do Vite sobre chunk maior que 500 kB é informativo; a maior parte é o motor Three.js/WebGPU.
- Chromium de teste com SwiftShader: WebGL2 realmente inicializado, frames e draw calls registrados.
- Screenshots reais do menu e de uma onda surfada revisados. O surfista, prancha, praia, mar e UI aparecem.
- Caminhada da areia à água, remada, atalho ao pico e captura de onda acionados por teclado no navegador, sem editar o estado da simulação.
- Uma falha inicial de enquadramento no atalho foi corrigida e o novo enquadramento foi inspecionado.
- Objetos estáticos agrupados por material, rochas instanciadas, resolução limitada, buffers do mar reutilizados e qualidade leve disponível.

## Limitações / verificação pendente

- Não foi provado WebGPU nativo com GPU física. Suporte da API e fallback estão implementados; WebGL2 não é chamado de WebGPU.
- A suíte de navegador completa inclui chegada, caldo, recorde, pausa, resize, modo automático e toque. O resultado final deve ser consultado em `artifacts/browser-results.json` quando executada com sucesso. Um timeout na primeira passagem em software motivou reduzir draw calls e ampliar a margem de teste; não constitui prova de desempenho em hardware real.
- Não há benchmark de FPS em PC/Android do usuário. SwiftShader não representa o desempenho de uma GPU real.
- Não foi validada recuperação de perda do dispositivo gráfico.
- Personagem, animações e vegetação são protótipos procedurais. Não há casas/interiores, moradores, bairros habitados ou campanha.
- Som é ambiente sintetizado simples, opcional; não é trilha final.

## Reproduzir

Use os comandos no README. Não é necessário serviço externo depois do build. Os testes não dependem de alterar posição/placar através de debug: `window.__MARE__` só fornece leituras quando `?qa=1` está ativo.

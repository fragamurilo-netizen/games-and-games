# Maré da Ilha 0.2 — roteiro e evidência de validação

Este relatório acompanha a evolução experimental da primeira praia. O [relatório 0.1](VALIDATION.md) preserva os resultados anteriores; não comprova esta versão.

## Verificado nesta revisão

- Build de produção aprovado, com Three.js 0.187.0 fixado. Bundle JS de cerca de 905 kB / 255 kB gzip.
- 67 testes automatizados aprovados: 19 de terreno/onda/surf/relógio, 12 do elenco, 15 das atividades e 21 da mobilidade/areia, incluindo os limites dos buffers visuais.
- A trajetória reta funcional foi amostrada em 120 fases iniciais. Há testes separados de aceleração, frenagem, perda da crista, normal da superfície, consistência temporal e captura.
- Render no Chromium de nuvem via SwiftShader: dia 09:15 e noite 20:20 conferidos com screenshots reais, além de surf na superfície e seis personagens no jogo.
- Backend WebGPU real no Chromium com flags de teste: adaptador de software SwiftShader (vendor Google, fallback=true), 21 chamadas de desenho, canvas renderizado e nenhum erro de runtime no smoke. Isso prova a API em software, não uma GPU física, nem desempenho.
- Navegador em WebGL2 forçado e automático (fallback WebGL2): percurso inteiro do teclado (areia, remada, pegar onda, pontuar, cair após curva contínua, voltar), pausa, recorde após recarregar e redimensionamento. Nada disso injeta posição do jogador pela API de QA. Resultados: 289 e 273 pontos, sem erros. Toque real emulado fez andar e parar ao soltar.

- QA separado de bicicleta e skate: montar sem mover instantaneamente, acelerar, fazer curva, frear até zero, descer, retomar a remada, pausa e toque em 390 px. Sem erros.
- Casa: caminhada e entrada pelo botão de interação, descanso de oito segundos e mudança para o dia 2 no navegador.

## Gates

- Build em Node 24, npm e dependências travadas no lockfile.
- Suíte determinística: simulação base, derivadas físicas, frenagem e queda, vários tempos de partida, areia, amanhecer/anoitecer, rotinas, deslocamento, atividades, dinheiro local, bateria e migração básica de save.
- Browser: WebGL2 de compatibilidade, câmera e malha real, teclado/toque, areia → remada → onda → pontuação/caldo → retorno. Verificação separada de entrada/saída da casa, atividade, bairro e veículos, quando concluída.
- Teste em GPU física, desempenho em telefone e validação humana de sensação de surf continuam pendentes. SwiftShader é renderização de software, não benchmark do equipamento do jogador.
- O raio do mundo e a primeira cidade não foram ampliados. A areia usa marcas rebordadas e dissipação superficial; a onda simplifica o oceano em um campo de altura e fluxo. NPCs têm trajetos e prioridades locais, não vida urbana completa.

Capturas/logs locais não são versionados; não acrescentar `dist`, executáveis, gravações, `node_modules` ou dados de jogo ao repositório.

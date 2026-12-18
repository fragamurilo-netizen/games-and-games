# Maré da Ilha

**Base jogável 0.1 de um jogo original de surf em uma ilha.** Three.js r187, WebGPU prioritário e compatibilidade WebGL2. Não é um jogo completo: esta entrega fecha somente o primeiro ciclo praia → remada → onda → retorno.

## Rodar

Requer Node.js 22.12+ (usado no desenvolvimento: 24.24).

```sh
npm ci
npm run dev
```

Abra a URL que o terminal mostrar. Para compilar uma versão distribuível:

```sh
npm test
npm run build
npm run preview
```

`dist/` contém o jogo compilado. Não abra `index.html` via `file://`; use um servidor HTTP. WebGPU exige um contexto seguro: HTTPS ou localhost. Não há servidor de jogo, cadastro, analytics ou API paga. Dependências são incorporadas no build; não há CDN externa em runtime.

### Em um monorepositório

Entre primeiro em `mare-da-ilha/`. Os comandos não alteram nenhum outro jogo. O caminho-base do Vite é relativo, permitindo hospedar esta pasta sob um subdiretório.

## Jogar

- **Explorar a praia:** começa na areia, olhando para o mar.
- **Ir direto ao pico / F:** recomeça entre as boias, já mirando a praia.
- **W / ↑:** andar ou remar; **S / ↓:** reduzir velocidade/recuar.
- **A D / ← →:** virar, relativo à orientação do personagem.
- **Espaço:** subir na prancha. Segure junto de W para capturar a próxima crista quando o aviso ficar dourado.
- **A / D em toques curtos na onda:** curvas suaves pontuam mais; virar demais causa um caldo.
- **Shift:** frear na onda. Frear demais faz perder a onda.
- **R:** areia; **C:** distância da câmera; **Esc:** pausa; **H:** instruções.
- **Toque:** direcional e botão “Subir na onda”.

O placar considera tempo e curvas. Ao chegar na praia ou cair, o resultado é registrado. O retorno automático acontece após 3,5 segundos, e F permite tentar outra onda imediatamente. O recorde fica em `localStorage` deste navegador; nenhuma informação é enviada para fora. Ao perder foco, o jogo pausa e limpa os inputs.

## Renderização honesta

O jogo usa `WebGPURenderer`, não o antigo `WebGLRenderer`. Ele tenta WebGPU primeiro e usa o backend WebGL2 quando necessário. **O rodapé mostra o backend real depois da inicialização**, pois o nome da classe não prova que o navegador está em WebGPU.

- `?renderer=webgl` força o backend WebGL2 para comparar.
- `?qa=1` expõe somente diagnóstico de leitura (`window.__MARE__`). Não permite alterar estado ou teleportar o jogador.
- Se ambos falharem, uma tela informa o erro e oferece a tentativa de compatibilidade.
- “Visual: leve” limita resolução e desliga sombras. Não há meta de FPS garantida sem medir no equipamento alvo.

## Arquitetura

| Arquivo | Responsabilidade |
| --- | --- |
| `src/world.js` | Terreno, litoral, onda compartilhada, marcos e espaços para bairros futuros. |
| `src/simulation.js` | Simulação pura determinística em passo fixo de 1/60 s. Não importa Three.js. |
| `src/scene.js` | Ilha procedural, mar, vegetação, farol, quiosque, surfista e câmera. |
| `src/input.js` | Teclado/toque e limpeza de inputs. |
| `src/audio.js` | Ambiente original sintetizado, opt-in. |
| `src/main.js` | Inicialização, HUD, pausa, ajuda e recorde. |

A altura usada pelo surfista é **a mesma função e o mesmo relógio** usados pela superfície visível. A simulação continua com passo fixo e descarta tempo excessivo após travamentos. O cenário não usa imagens, modelos ou marcas de terceiros. A arte é uma primeira direção estilizada procedural, não uma entrega final de personagens.

## Testes

`npm test` cobre terreno/ondas finitos, determinismo, transição areia/água, critérios da captura, ciclo completo, caldo, recuperação, limites e várias fases iniciais da ondulação.

Teste real de navegador:

```sh
npx playwright install chromium
npm run dev -- --port 4180
# Em outro terminal:
npm run test:browser
```

É possível definir `CHROMIUM_PATH` e `TEST_URL`. `TEST_WEBGPU=1` solicita suporte WebGPU no Chromium de teste; o relatório identifica o backend realmente usado. Os testes exercitam teclado e toque, loop completo, erro de runtime, pausa, persistência e resize. As imagens/relatórios de QA ficam em `artifacts/` e não são versionados.

Consulte [`docs/VALIDATION.md`](docs/VALIDATION.md) para separar o que passou do que ainda precisa de validação.

## Próximas etapas, sem antecipar escopo

1. Ajustar sensação de surf a partir de testes humanos e medir FPS em PCs/telefones.
2. Mais variações de onda e manobras, sem substituir a simulação por animações desconectadas.
3. Fechar a primeira praia, depois desenvolver um bairro com interiores sob demanda.
4. Introduzir personagens principais originais, rotinas e progressão entre mar e ilha.

## Referências técnicas / licenças

- [Three.js WebGPURenderer](https://threejs.org/docs/pages/WebGPURenderer.html): backend prioritário e fallback oficial.
- [Three.js r187](https://github.com/mrdoob/three.js/releases/tag/r187): versão fixada em `package.json` e `package-lock.json`.
- Three.js e Vite: MIT. Playwright: Apache-2.0, usado apenas nos testes.
- Código e arte originais deste projeto, uso reservado ao proprietário do repositório. Nenhuma licença de distribuição pública foi aplicada automaticamente.

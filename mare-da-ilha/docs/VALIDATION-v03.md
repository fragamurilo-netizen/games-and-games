# Validação 0.3 · água e expansão da ilha

Base preservada: `d675109ae87b7f1fb8c6fd58c3769e45cb47c99a`. A distância de interação do hotfix, a economia local e as regras da bateria não mudam.

- Build auditável com Three.js 0.187.0, Vite e Playwright travados no lockfile.
- 81 testes de lógica passam: 69 da base, 7 do território/LOD e 5 de superfície física, espuma, memória de areia e rastro.
- A malha nos dois perfis foi comparada numericamente com a altura/normal da simulação. A distância da baía até o mar aberto tem transição contínua; os efeitos de vento pequenos são ópticos.
- A altura do terreno da orla original foi preservada. A expansão prevê dois caminhos novos, 80 tiles e um limite determinístico de 1.040 props. Os testes isolam inclinação e bloqueios, não provam que cada metro da ilha tem atividades ou interiores.
- A TSL produz a mesma família de efeitos nos backends WebGPU e WebGL2. A diferença de fase nos screenshots pode depender do tempo inicial, do relógio e do desempenho em software.
- Nenhuma textura fotográfica de mar foi usada. Transparência do raso revela o fundo desenhado; absorção, espuma, reflexo do céu, specular e película molhada são modelos visuais aproximados. Sem tubos completos, refração física, CFD ou reflexos de cena inteira.
- SwiftShader comprova a compilação e funcionamento da API em software, não GPU física nem taxa de quadros no equipamento do usuário.

Para repetir: `npm test`, `npm run build`. Sirva a build num endereço local e use `CHROMIUM_PATH=...`, `TEST_URL=...`, `TEST_WEBGPU=1` e, para comparação, `TEST_BEFORE_URL=...` com `npm run test:coast`. Use também `npm run test:browser`, `npm run test:life` e `npm run test:mobility`. Capturas e logs de QA não são versionados.

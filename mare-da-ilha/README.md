# Maré da Ilha

Jogo original de surf em uma ilha, feito em Three.js r187. **Versão de desenvolvimento 0.4:** a Praia do Farol, o Beco da Restinga e uma Copa de surf contra três moradores na mesma onda. A ilha vulcânica fictícia se inspira no Havaí. Ainda não é um jogo completo. O renderer tenta WebGPU e usa WebGL2 quando necessário. O rodapé identifica o backend que realmente abriu.

## Começar

Com Node.js 22.12+ (usamos 24.24), entre em `mare-da-ilha/` no repositório:

```sh
npm ci
npm run dev
```

Abra a URL mostrada pelo Vite. Para compilar: `npm run build` e `npm run preview`. A pasta `dist/` funciona via HTTP, não via `file://`. WebGPU requer localhost ou HTTPS. Nenhum asset externo, login, analytics ou serviço pago é necessário. O projeto usa base de URL relativa para subdiretórios.

## Jogar

| Ação | Teclado |
| --- | --- |
| Caminhar, remar ou impulsionar | W / ↑ |
| Virar | A D / ← → |
| Recuar a pé/na remada, frear na onda ou no veículo | S / ↓ |
| Levantar na onda | Espaço |
| Usar o primeiro objeto próximo | E |
| Montar/descer do veículo próximo | V |
| Ir ao pico ou voltar à areia | F / R |
| Alternar distância da câmera | C |
| Pausar ou ler o guia | Esc / H |

No toque, use o direcional, “Subir na onda” e os botões contextuais. Chegue ao pico entre as boias e vire a prancha para a ilha. Segure W e Espaço para decolar na frente da crista quando o aviso dourado aparecer. A curva leve rende mais pontos. Na face, a prancha acelera; ao frear ou virar demais, você pode perder a onda.

- **Casa da Praia:** fica a oeste, conectada pelo caminho. Entre pela ação na porta, use cama/mesa e saia pela porta. Descansar adianta para a manhã seguinte.
- **Trabalhos no balcão:** siga o objetivo da limpeza da orla ou leve uma encomenda ao farol. O pagamento exige percorrer o trajeto e usar os objetos.
- **Beco da Restinga:** a oeste da casa, siga a trilha firme até a Oficina das Quilhas. Faça uma vistoria no viveiro e no mirante, então volte à oficina e assine o recibo. O serviço rende R$ 110 uma vez por dia.
- **Oficina das Quilhas:** a revisão custa R$ 30, com orçamento antes do pagamento. Após o preparo, o balcão externo entrega o kit mesmo à noite. Para usá-lo, contorne a oficina pela esquerda até a placa **Bancada de cor**. Entre 08h e 19h, escolha Enseada, Goiaba ou Duna: o convés e a faixa da sua prancha mudam de cor e ficam salvos. Cada aplicação consome um kit; não aumenta velocidade nem nota.
- **Salão de shape da oficina:** atravesse a porta da fachada a pé durante o expediente. Na mesa de amostras, teste as cores na prancha exposta sem gastar kit e sem alterar sua prancha. A saída não tranca quem está dentro às 19h. Do lado de fora, o balcão continua independente.
- **Copa do Farol:** inscrição e chamada no quiosque das 8h às 21h do jogo. Você, Lia, Igor e Nara remam até as boias para largar. Há 120 segundos de bateria, até três ondas por pessoa e soma das duas melhores. Uma pessoa por crista: a prioridade gira após a captura. A nota até 10 considera onda, linha, manobras e controle. O pódio paga uma vez por dia quando há saída limpa e soma de pelo menos 4,00.
- **Desafio do Farol:** bateria individual gratuita de 180 segundos, até três ondas, soma das duas melhores. Pico/R ficam desabilitados durante a bateria; reme até o pico. Não há adversários de tabela inventados.
- **Bicicleta e skate:** ficam nos suportes a oeste. Pare próximo para montar e use S/V para frear/descer. O veículo fica onde você desceu; água e obstáculos impedem passagem. Pedalar no caminho é mais fácil que na areia seca.
- **Relógio da praia:** 16 minutos simulados por dia completo, início às 09:15. Sol, céu, névoa e pequenas rotinas de NPCs acompanham a hora.
- **Local:** melhor placar da regra nova (1 recorde por versão do sistema), saldo, serviços e marcas ficam no armazenamento do navegador. Uma bateria interrompida não paga prêmio nem é retomada. Não há sincronização online.

## Além da Praia do Farol

O território fica maior ao norte, sem mover a casa, o quiosque, o farol ou o pico original. A trilha do farol leva à Enseada do Abrigo e outra sobe até a Serra do Vento. O mapa alterna da visão da praia para a visão da ilha durante a caminhada. Além do Beco da Restinga, as regiões ao norte ainda são paisagem e trilhas; não são bairros habitados nem novos picos de competição.

## Implementação e limites

- `world.js` concentra terreno, batimetria, amostra de onda, relógio, caminho e pontos extensíveis. A malha, a prancha e os surfistas usam o mesmo modelo e tempo. Normais e fluxo derivam do perfil. Espuma e transparência aparecem pelo estado da onda e profundidade, sem solver oceânico profissional.
- `simulation.js` é independente de Three.js e usa 60 passos por segundo. Grande travamento não é convertido em um salto de física. Os modos de terra e surf não avançam o relógio duas vezes.
- `coastal-render.js` usa TSL para água, céu e leito. O leito é visível em água rasa por transparência com absorção progressiva; o brilho depende do ângulo e do sol. Não há refração de cena completa, reflexão em tempo real de personagens ou hidrodinâmica física com tubos.
- `coastal-hydro.js` controla espuma de crista/espuma residual, película úmida e rastro local de prancha que se move com a corrente e se dissipa. A baía usa o mesmo campo de altura na imagem e no surf. A água distante é mais calma, com perturbações ópticas de vento.
- `island-expansion*` produz morfologia, materiais originais, trilhas e um orçamento limitado de vegetação/rocha. Terreno em tiles com LOD, sem geração de cidade ou simulação completa fora da baía.
- `scene.js` prepara dois perfis de densidade e luz. “Visual: leve” reduz resolução, vértices da água, marcas e desliga sombras e partículas.
- `island-life*`, `island-crowd*`, `mobility*` e `sand-trails.js` separam progressão, rotinas, veículos e contatos de areia. Trilhas têm vida, depressão/compactação superficial e remoção pela água, sem simulação granular do terreno inteiro.
- O Beco é o primeiro trecho costeiro com uma tarefa, não uma cidade completa. A Copa e o Desafio continuam locais e separados. Não há campanha, editor, competição online nem personagens com narrativas longas.
- Não há promessa de desempenho em PC/telefone específico, mar profissional, fotorealismo ou validação em GPU física. WebGPU foi renderizado com SwiftShader em software. Veja [a validação desta versão](docs/VALIDATION-v04.md) e [os testes anteriores da costa](docs/VALIDATION-v03.md).

## Testar

```sh
npm test
npm run build
npx playwright install chromium
npm run dev -- --port 4180
# Em outro terminal:
npm run test:browser
npm run test:life
npm run test:mobility
npm run test:coast
npm run test:district
npm run test:cup
TEST_FULL_DAY=1 npm run test:cup
```

O navegador de QA suporta `TEST_URL`, `CHROMIUM_PATH`, `TEST_RENDERERS=webgl,auto`, `TEST_ARTIFACT_DIR` e `TEST_WEBGPU=1`. Reporta o backend observado, não o solicitado. `test:coast` aceita `TEST_BEFORE_URL` para comparação com build anterior e `TEST_FORCE_WEBGL=1` para testar o fallback. `?renderer=webgl` força compatibilidade. `?qa=1` habilita leituras de estado, sem setters; `?qa=1&dayPreview=1220` mostra o céu às 20:20 sem carregar ou alterar a progressão da vida local. O teste completo da Copa começa com um save antigo às 18h e, a partir daí, só lê diagnósticos e usa ações da interface. Capturas e logs ficam em `artifacts/`, fora do Git.

## Referências e licenças

- [Three.js WebGPURenderer](https://threejs.org/docs/pages/WebGPURenderer.html) e [Three.js r187](https://github.com/mrdoob/three.js/releases/tag/r187).
- Three.js e Vite: MIT. Playwright: Apache-2.0, apenas para testes.
- Código e arte do projeto são originais, uso reservado ao proprietário do repositório. Nenhuma licença de distribuição pública foi adicionada automaticamente.

# Pedidos do dono para a 4.22, na íntegra

Copiados das mensagens dele de 29/12/2026. O estado de cada um está na [PASSAGEM.md](PASSAGEM.md).

## 13h57 (Brasília)

> * aparecer os prós e contras de TODO atleta, não somente os que vou assinar
> * mais frivolities, curiosidades, recordes, informações
> * melhor subida, descida, sensações, ertc... realsita de acordo com o mundo real
> * corrigir bug que retratos ficam com silhueta mesmo com foto baixada no meu save
> * atletas podem fazer pedidos, queixas, reclamações
> * noticias mais refinadas, mais capricho, mais detalhes
> * Mandei um prompt para a melhoria dos retratos gerados pelo jogo atualmente
> * Quero alcançar um novo padrão de simulação, animação, movimento, qualidade nas lutas. https://www.youtube.com/watch?v=ZEx7yhoy3jQ analise esse video por completo, veja as movimentações, movimentos, como funciona uma luta de mma, nocautes, finalizações etc... E entregue isso no meu jogo

## 17h11

> prós e contras não e sim pontos fortes e fracos e tal e deixa bem amplo e completo isso e contextual

## 19h02

> handoff de tudo e termine pro meu colega continuar

## O prompt dos retratos

PROJETO FACEGEN AAA — RECONSTRUÇÃO DA TECNOLOGIA DE GERAÇÃO DE ROSTOS HUMANOS

Quero transformar o sistema atual de geração de rostos do jogo em uma das tecnologias de criação procedural de personagens humanos mais avançadas possíveis dentro das capacidades da engine e da arquitetura existentes.

OBJETIVO: alcançar um nível visual próximo de personagens humanos de jogos AAA, com rostos extremamente realistas, naturais, variados e individualizados.

Não quero simplesmente aumentar a resolução das texturas ou adicionar alguns controles de personalização. Quero evoluir profundamente a tecnologia responsável pela construção, modelagem, aparência, identidade e animação dos rostos.

### 1. AUDITORIA COMPLETA DO SISTEMA ATUAL

Antes de implementar:

* Investigue como os rostos são atualmente gerados.
* Identifique modelos, geometrias, parâmetros, texturas, materiais, shaders e sistemas de iluminação.
* Descubra quais características são compartilhadas entre personagens.
* Identifique padrões artificiais, limitações anatômicas e repetições.
* Avalie desempenho, memória e possibilidades de otimização.
* Preserve tudo que já funciona.

Não substitua funcionalidades existentes sem necessidade. Evolua a arquitetura com compatibilidade.

### 2. NOVO SISTEMA DE ANATOMIA FACIAL PROCEDURAL

Desenvolva um sistema de geração facial com parâmetros anatômicos independentes e combináveis. Contemple:

* Formato geral do crânio.
* Largura e comprimento da cabeça.
* Testa alta, baixa, larga ou estreita.
* Maçãs do rosto proeminentes ou discretas.
* Mandíbulas largas, estreitas, quadradas ou arredondadas.
* Queixos curtos, longos, projetados ou retraídos.
* Narizes largos, finos, arrebitados, retos, curvos e assimétricos.
* Diferentes formatos de olhos.
* Distância entre os olhos.
* Profundidade ocular.
* Pálpebras superiores e inferiores.
* Sobrancelhas de diferentes formatos e densidades.
* Lábios de diferentes espessuras e formatos.
* Orelhas com formatos e tamanhos variados.

Os parâmetros precisam trabalhar em conjunto para produzir rostos anatomicamente coerentes. Evite o efeito de personagens produzidos pela combinação de sliders aleatórios.

### 3. SISTEMA DE IDENTIDADE FACIAL

Cada personagem deve possuir uma identidade visual própria. Implemente um Face DNA, ou sistema equivalente, contendo:

* Estrutura óssea.
* Proporções faciais.
* Características hereditárias, quando aplicável.
* Distribuição de gordura facial.
* Características da pele.
* Formato dos olhos.
* Características do cabelo.
* Características da barba.
* Assimetria natural.

A geração deve ser determinística por personagem: o mesmo indivíduo precisa manter seu rosto em todas as partidas, cenas, menus e temporadas. Não permita que personagens diferentes pareçam irmãos sem justificativa.

### 4. TECNOLOGIA DE PELE FOTORREALISTA

Desenvolva materiais PBR avançados. Implementar:

* Normal maps de alta qualidade.
* Roughness maps.
* Subsurface scattering ou aproximação compatível com a engine.
* Microdetalhes de poros.
* Variação de tonalidade.
* Oleosidade em regiões específicas.
* Pequenas manchas.
* Sardas.
* Cicatrizes.
* Rugas.
* Linhas de expressão.
* Marcas de acne.
* Olheiras.
* Diferentes condições e texturas de pele.

A pele não pode parecer plástico, borracha, porcelana ou boneco. As características devem variar naturalmente entre personagens.

### 5. OLHOS HUMANOS

Reconstrua o sistema ocular. Adicionar:

* Geometria ocular adequada.
* Íris com padrões e cores variadas.
* Pupilas com comportamento natural.
* Reflexos ambientais.
* Córnea com material próprio.
* Umidade na região dos olhos.
* Cílios individuais ou geometria equivalente.
* Pálpebras com anatomia convincente.
* Sombreamento nas órbitas.

O olhar deve transmitir vida. Eliminar o efeito de olhos artificiais, vazios ou excessivamente brilhantes.

### 6. CABELOS E BARBAS

Criar um sistema de cabelos muito mais avançado. Contemplar:

* Diferentes tipos de fios.
* Densidades capilares.
* Entradas naturais.
* Calvície parcial e total.
* Cabelos crespos, cacheados, ondulados e lisos.
* Cortes curtos, médios e longos.
* Diferentes linhas capilares.
* Fios individuais.
* Variações de cor.
* Cabelos grisalhos.
* Barbas completas, falhadas, curtas e longas.
* Bigodes.
* Costeletas.
* Diferentes densidades de pelos.

Os cabelos precisam acompanhar a geometria da cabeça e apresentar uma distribuição natural, sem aparência de capacete.

### 7. IDADE E ENVELHECIMENTO

A idade deve modificar efetivamente a aparência dos personagens. Criar estágios visuais para:

* Crianças, quando aplicável ao jogo.
* Adolescentes.
* Jovens adultos.
* Adultos.
* Pessoas de meia-idade.
* Idosos.

Alterar progressivamente:

* Elasticidade da pele.
* Rugas.
* Volume facial.
* Flacidez.
* Linha capilar.
* Cabelos grisalhos.
* Região dos olhos.
* Contornos da mandíbula.

O envelhecimento precisa preservar a identidade original do personagem.

### 8. EXPRESSÕES E ANIMAÇÕES FACIAIS

Implementar um sistema robusto de deformação facial. Priorizar blendshapes, morph targets, rig facial ou solução equivalente adequada à engine. Criar controles independentes para:

* Sorriso.
* Tristeza.
* Raiva.
* Surpresa.
* Medo.
* Desconfiança.
* Confusão.
* Dor.
* Cansaço.
* Concentração.
* Expressões sutis.

Adicionar microexpressões, assimetria muscular, movimentos naturais dos olhos e sincronização labial. As expressões precisam modificar a musculatura e a geometria do rosto, não apenas trocar texturas.

### 9. DIVERSIDADE HUMANA REAL

A geração deve produzir indivíduos visualmente distintos. Criar combinações anatômicas, capilares, etárias e de pele amplas, sem depender de um conjunto pequeno de rostos predefinidos. Evitar:

* Rostos excessivamente simétricos.
* Narizes repetidos.
* Mandíbulas padronizadas.
* Olhos idênticos.
* Rostos com a mesma estrutura.
* Aparência genérica de personagem de IA.
* Repetição de penteados e barbas.

A diversidade precisa ser construída com anatomia, não apenas com diferentes cores de pele e cabelo.

### 10. ILUMINAÇÃO E RENDERIZAÇÃO

Melhorar a apresentação dos rostos em todas as condições. Implementar, conforme a engine permitir:

* Iluminação global.
* Ambient occlusion.
* Sombras de contato.
* Reflexos naturais.
* Iluminação de estúdio nos retratos.
* HDR.
* Tone mapping.
* Materiais PBR.
* Iluminação compatível com ambientes internos e externos.

O rosto deve continuar realista em diferentes ângulos, distâncias e condições de iluminação.

### 11. SISTEMA DE GERAÇÃO E PERSONALIZAÇÃO

Criar um gerador avançado com:

* Geração procedural por identidade.
* Semente aleatória reproduzível.
* Personalização anatômica.
* Personalização de cabelo e barba.
* Personalização de idade.
* Personalização de características da pele.
* Presets de referência.
* Salvamento e carregamento de identidade facial.
* Capacidade de editar personagens existentes.

Adicionar também uma função de geração automática de rostos com qualidade controlada.

### 12. DESEMPENHO E ESCALABILIDADE

A tecnologia precisa ser eficiente. Implementar:

* LOD facial.
* Redução adaptativa de geometria.
* Texturas com resolução escalável.
* Cache de rostos gerados.
* Reutilização inteligente de recursos.
* Otimização de shaders.
* Carregamento assíncrono quando adequado.
* Controle de memória.
* Níveis de qualidade configuráveis.

Rostos de alta qualidade nos retratos e personagens próximos da câmera. Simplificação progressiva para personagens distantes. Não comprometer o desempenho geral do jogo.

### 13. TESTES E VALIDAÇÃO VISUAL

Crie uma bateria de testes automatizados e visuais. Gere pelo menos 100 rostos diferentes e avalie:

* Diversidade real.
* Coerência anatômica.
* Qualidade da pele.
* Qualidade dos olhos.
* Qualidade dos cabelos.
* Ausência de deformações.
* Consistência da identidade.
* Qualidade das expressões.
* Desempenho.

Monte uma galeria comparativa com rostos de diferentes idades, anatomias e características. Corrija os problemas identificados antes de considerar a tecnologia concluída.

### DIRETRIZ FINAL

Não entregue apenas um protótipo, uma documentação ou uma lista de melhorias. Implemente efetivamente as melhorias no sistema existente, integrando a nova tecnologia à geração de personagens do jogo.

Trabalhe por etapas, com agentes especializados quando disponíveis:

1. Anatomia e geometria facial.
2. Pele, olhos, cabelos e materiais.
3. Expressões, rigging e animações.
4. Integração, otimização e testes.

Os agentes devem compartilhar uma arquitetura e integrar suas entregas, sem criar sistemas paralelos incompatíveis.

A meta é que dois personagens gerados pelo jogo possam ser confundidos com duas pessoas diferentes fotografadas em um estúdio, e não com variações do mesmo boneco digital.

Priorize qualidade visual real, anatomia humana, naturalidade e diversidade. Não simule qualidade com filtros, pós-processamento exagerado ou texturas artificiais.

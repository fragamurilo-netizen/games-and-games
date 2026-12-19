# Apresentação social, sem efeito na simulação

A pose acompanha o estado do jogo. O personagem olha para seu interlocutor próximo, distingue fala de escuta e muda discretamente gesto/postura. A xícara visível acompanha o estado de preparo, transporte, entrega e consumo: não cria um segundo objeto lógico nem distribui benefícios. Em vista próxima e com paredes abertas/fechadas, a oclusão dos balões segue a vista ativa.

Um evento modal pode ter um `cue` opcional. A atuação usa o papel já vinculado pelo OfficeSim e termina ao fechar o evento. Sem cue, sem ator válido, em deslocamento ou com ator ausente, se mantém a pose normal. Isso não é uma implementação de todos os sistemas sociais: não modifica personalidade, memória, vínculos, agenda, consentimento ou economia.

Quem edita o conteúdo não precisa criar clipes: `actor` usa `a`, `b` ou `chefe`; `toward` opcional usa outro papel válido. As opções de `kind` são `atento`, `apreensivo`, `aliviado`, `discorda`, `surpreso` e `explica`. Só gestos sem contato estão cobertos.

Gate automatizado `--tool=social_visual_regression` executado com as três empresas. Verifica visual ligado ao ator correto e ao relógio, saída do modal, pedido de café e troca de posse a 20x em 1ª/3ª pessoa. Sem avaliação gráfica/manual.

# Work Day: computadores, uso dos banheiros e percepção

## Computadores
- Agenda aceita criar, editar e excluir, com horário da simulação e aviso único.
- Projetos usam ID estável, com seleção mesmo após reordenar prazos. Tarefas podem ficar a fazer, fazendo ou concluídas sem forjar a produção do OfficeSim. Devolutivas do NPC podem ser aceitas, adiadas ou recusadas; ficam no mesmo histórico de trabalho. Projeto que saiu da lista não recebe tarefas ou novos pedidos.
- Caixa de trabalho por ator tem entrada, saída, filtro por interlocutor e leitura pelo destinatário. Chamados têm abertura, atribuição, status e histórico. Bloco de notas fica associado à estação e ocupante. Filtros/autorizações são reavaliados durante a interação.
- O arquivo local é versionado por empresa, separado do editor e da memória social, e não é um save de campanha. Até 90 registros por módulo e 384 KiB. Tarefas de projetos de uma partida não são reatribuídas a novos projetos de outra partida.
- O monitor próximo projeta só estado autorizado do mesmo dono (trabalhando em Projetos, ausente/em outra atividade, bloqueado). Uma legenda 3D reutilizável, três materiais compartilhados, atualização até 4 Hz, zero Viewports por mesa. Sem revelar mensagem/nota/segredo ou fazer acesso externo.

## Banheiro
- Nas duas salas de cada empresa, o menu Locais lista cabines e pias. Chefe reserva uma vaga, anda até ela e escolhe usar. Cabine fecha durante o uso (folha real articulada); ao terminar, o jogador pede para abrir e sair. A reserva só é liberada ao chegar de volta à aproximação; pia tem uso no ponto e pose existente.
- Conflito com NPC ocupado, cancelamento, troca de dia e nova sessão não deixam reserva pendurada. Não há save de campanha nem medidor de higiene/bexiga do chefe neste projeto; não foi criado medidor falso. Funcionários continuam usando o efeito de bexiga e a mesma reserva. Sem feed íntimo; não há câmera acionada nesses ambientes.
- A dobradiça é representação física/visual da ocupação. Não introduz colisor dinâmico na grade de navegação; esbarrões gerais são outro módulo.

## Percepção
- A ação pública existente consulta quem está presente, alcance, orientação e paredes/vidro ou audição abafada. Quem ouviu sem ver não ganha identidade/detalhes. Banheiros e RH são privados. A reação tem prazo e não cancela a tarefa/rota do NPC.
- Apresentação consulta só a reação do próprio NPC em amostras espaçadas. Audição abafada não direciona o olhar para uma posição por trás de uma parede. Não representa um sistema global de visão ou o pacote de colisões.

## Objetos: catálogo e próximos usos reais
- O auditor `--tool=object_affordance_audit` classifica instâncias da planta e indica por sala tags que não viram destino, âncoras sem caminho e decoração/fixo. Objetos pessoais chegam por âncoras próprias de mesa, não são declarados pegáveis pelo auditor.
- Contrato futuro: família + id de instância estável (receita e âncora cadastral), affordances concretas, classe física estático/levável, dimensões/peso colisor se levável, âncora de aproximação/uso, pose ou retorno verificável, dono, reserva atômica e invalidação se removido. Armários e instalações fixos não recebem rigid-body por padrão.
- Progressão: corrigir âncoras sem uso nos objetos que já têm sistema (café, banheiro, RH, mesas); integrar props leves e seguros em pequena seleção com o módulo físico; validar reserva NPC/jogador, remoção do objeto, saída/cancelamento e recarga; ampliar por família só depois.
- Não implementa chat interpessoal aberto, captura privada, consentimento, lote extra de eventos ou todos os objetos pegáveis.

## Regressões
`computer_apps_test` `computer_screen_test` `bathroom_fixture_test` `perception_test` `coffee_test` `service_rooms_test` `elevator_regression` `offsite_social_test`.
Godot 4.7.2 headless em Linux, com diretórios de usuário descartáveis. Sem screenshots, GPU ou export Windows neste corte.

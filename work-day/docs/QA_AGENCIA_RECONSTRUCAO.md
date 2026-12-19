# Work Day · reconstrução da Agência

Este delta foi refeito sobre `77727ca7f8ec329c5ec1e890bc6daa369e93bc04`,
não é restauração byte a byte do consolidado desaparecido. Preserva os 132 eventos,
animação pública, planta, PC, chat e ATALHOS dessa base. Apenas a Agência recebe
o novo fluxo e a persistência. Não inclui casas, estações posteriores, mais eventos,
otimização/detour de multidão, executável ou publicação.

## Cadeia operacional jogável

- Projeto existente, mesmo ID, cliente, prazo, valor e contabilidade. Produção
  autônoma continua pelo relógio, mas um projeto trava no limite da etapa sem
  validação. O próximo projeto pode receber trabalho enquanto uma etapa espera.
- Entrada → criação → revisão na sala de reunião → entrega. O responsável é um NPC
  presente, em jornada, que aceita pelo contexto/traços/necessidades; função
  pertinente tem prioridade com fallback. Um responsável reserva a vaga real,
  percorre células adjacentes da planta, trabalha pelo tempo da tarefa e confirma.
  Recusa, concessão cancelada, reserva alheia ou caminho inválido não assinam etapa.
- O PC autorizado mostra fase e executor reais; a lista de tarefas manuais não
  fabrica progresso. Etapas e pontos derivam do mesmo projeto. Só a quarta
  confirmação com pontos completos registra entrega e receita; permanece a lógica
  original de prazo, descontos e cancelamentos. Efeitos de evento respeitam os
  limites da etapa em aberto. Não há negociação de qualidade/retrabalho nova.

## Checkpoint isolado

O próprio simulador grava a noite fechada e a manhã seguinte em um arquivo v1
**novo**, por empresa e perfil, sem recorrer à pasta das casas nem substituir
os arquivos de editor, social e computador. A recarga restaura IDs, caixa,
jornada, trabalho, etapas, RNG, salário/cargo e desligamentos por identidade.
O ator desligado não recria modelo ou ocupa vaga. Posições, leases, falas,
café e acesso temporário não voltam. Um arquivo primário ilegível não substitui
o backup válido. O relatório, o botão já existente e a barreira do modal são
mantidos; recarregar não reaplica folha ou rescisão nem pula turno. Não salva
snapshot de meio de expediente. Os dados não recuperados da cópia antiga não
são presumidos.

**Integração futura da casa:** manter um único sinal/caminho de continuar o
relatório e um marco de trabalho autoritativo. A casa decide quando chamar
`next_day()`, sem outra recarga de projetos/contratos ou pagamento duplicado.
Não há pró-labore nesta reconstrução. Projetos legados sem a nova estrutura
continuam usando pontos e entrega anteriores, sem reset retroativo.

## Teste

Use Godot 4.8, cópia importada e HOME/XDG separados. Nunca use um perfil real.
Em todos os casos a lista `--empresa=agencia` dispara o Game real:

- `--tool=qa_agency_recovery --phase=mechanics`: posicionamento inicial e
  pontos de limiar instrumentados; prova porta do PC, recusa, ocupação,
  obstrução, liberação, reatribuição e caminho limitado pelo relógio.
- `--phase=natural` em outro perfil: motor autônomo e escolhas do modal; não
  injeta dinheiro, prazo, salário ou produção; prova entrega e convivência.
- `--phase=write`, `--phase=reopen`, `--phase=morning` em três processos no
  mesmo perfil de teste: promoção e demissão pelo HUD, saída voluntária pela
  transição do simulador, gravação repetida sem custo, recarga e dia seguinte.
  A aproximação para a ação é fixture. Após a manhã, clone o perfil para
  `--phase=continue`; a simulação conclui **o mesmo ID** salvo.
- Em clone separado da manhã, corrompa só o JSON primário de QA e rode
  `--phase=backup`. Espera-se abrir a noite pelo fallback, avançar uma vez
  e manter o backup válido ao salvar de novo.

As suítes herdadas de chat/café/câmera e do catálogo II continuam exercitáveis.
Headless testa lógica e sinais, não aparência, FPS ou Windows. Nenhum APK,
imagem, save de QA ou dado de jogador faz parte do delta de fonte.

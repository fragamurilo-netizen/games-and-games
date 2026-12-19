# Computadores: rotina de escritório persistente

Delta sobre o candidato privado `77727ca` + operações + quatro casas. Não é uma entrega completa do Work Day e não muda as plantas, visuais, catálogo de eventos, NPCs ou economia.

## Correções

- A data do computador é ancorada no dia da simulação. Reabrir a mesma campanha não acrescenta um dia à agenda. A âncora opcional `sim_day` é aditiva ao formato v1. Um marco de campanha mais antigo não faz esse calendário oscilar para trás e para frente. Arquivos legados mantêm IDs, títulos, histórico e datas, sem deslocar compromissos já salvos. Não há tentativa de adivinhar e corrigir datas que versões anteriores já salvaram erradas.
- Tarefas, estados, mensagens, leitura, agenda, chamados e notas só confirmam depois da gravação. Falhas de IO restauram o conteúdo, serial de IDs e histórico em memória, sem substituir o último arquivo válido.
- Pedido de atualização e resposta são uma transação. Falha não provoca estresse nem consome cooldown no funcionário.
- Lembretes são marcados como avisados somente com gravação concluída. Falha preserva o aviso e permite nova tentativa no minuto seguinte; o feed não recebe mensagens duplicadas na mesma sessão.
- A interface explica a falha de gravação em vez de mostrar sucesso ou dizer que o usuário perdeu autorização.
- JSON inválido é tratado sem sobrescrever o arquivo. O armazenamento continua por empresa, como na base, não por avatar nem por slot de campanha. Não adiciona acesso a contas ou computadores reais.

## Gate reproduzível

Use HOME e XDG_DATA_HOME descartáveis. Nunca execute os testes de falha sobre um perfil real.

```bash
# Uma importação para checkout novo.
godot --headless --editor --path work-day --import --quit
# Repetir em cada empresa: agencia, advocacia, atendimento.
export HOME=/tmp/workday-pc-qa-agencia XDG_DATA_HOME=/tmp/workday-pc-qa-agencia
mkdir -p "$HOME"
godot --headless --path work-day -- --empresa=agencia --tool=qa_computer_office_flow --phase=write
godot --headless --path work-day -- --empresa=agencia --tool=qa_computer_office_flow --phase=reopen
# Novo perfil descartável para --phase=failure.
# Outro perfil descartável para --tool=qa_computer_store_compat.
```

`qa_computer_office_flow` abre a classe Game real, alcança a mesa pela navegação, abre o computador via sinal do HUD e usa os mesmos controles dos apps. Cobre abertura → atribuição → atendimento → resolução do chamado; tarefa de projeto; mensagem; nota; agenda futura; recarga em outro processo; erros de IO e recuperação. São testes de sinais/UI em headless, não um playtest de mouse nem validação visual em GPU.

`qa_computer_store_compat` testa âncora antiga, migração aditiva, leitura de mensagens com falha de IO, limite de registros sem consumo de ID e arquivo inválido preservado nas três empresas. Todos contam falhas e saem com código diferente de zero.

A base anterior falhou 7 de 17 verificações de recarga, reproduzindo o calendário que avançava. O candidato passou 165 verificações em nove processos (três empresas × escrita, recarga e falhas), além de 39 verificações de compatibilidade, na revisão final com Godot 4.7.2 (também executados em 4.8 antes do último endurecimento da âncora). A suíte herdada `computer_apps_test` também passou nas três empresas. Sem push, APK, build Windows ou alegação de jogo completo.

Uma execução adicional em Godot 4.7.2 com Xvfb e OpenGL Compatibility por software passou 26 verificações (as 25 de falha mais captura). A imagem foi inspecionada: o erro de gravação aparece, o chamado continua aberto e não atribuído, e a estação está sobre o escritório real. Isso não mede qualidade visual Forward+, GPU real, desempenho Windows nem navegação manual por mouse. Os avisos de subsurface scattering pertencem à troca para Compatibility, não a erros de script.

A regressão herdada de progressão pelas quatro casas passou 969 verificações no Godot 4.8: 294 de aquisição, 23 de recarga/noite e 6 de manhã por empresa. São 55 expedientes completos por empresa; as preparações repetitivas nas casas anteriores usam posicionamento de fixture, enquanto o circuito de uso da mansão percorre rotas físicas. Isso preserva o gate anterior, não certifica ausência universal de bugs.

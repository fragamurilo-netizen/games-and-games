# Work Day — expediente coeso e crédito real, candidato wave7

## Origem e alterações

1. Consulta ambígua/negada/condicional de projeto não altera mais o projeto selecionado. Antes, `projeto 2 ou 1` e `não projeto 2` mudavam o ID silenciosamente. A pergunta sobre material do cliente pede qual projeto; `me manda um resumo` utiliza a seleção por ID e a devolutiva datada existente, respeitando recusa e cooldown.
2. Produção por pessoa passa a contar apenas os pontos realmente aplicados ao projeto. Tempo trabalhado é registrado separadamente. Etapa bloqueada ou projeto inexistente não gera crédito fictício, e limite parcial credita só a fração aplicada. Nenhum progresso de projeto ou economia foi multiplicado.
3. Fechamento guarda snapshot por pessoa (minutos, pontos aplicados, saída antecipada/hora extra e estresse antes do descanso). Relatório real tem botão expansível com lista rolável. Esse snapshot persiste com o mesmo marco escritório/casa.

## Ensaio A/B na Game
Mesma agência, semente 601 e manhã byte-idêntica, SHA `24ad05678ac15b46f4bb0e9e58219d42a81c1a93ff95fa5bce4c6a34cd522412`; dois projetos reais, elenco existente. Sem reposicionar atores nem inventar progresso, reservas ou assinaturas de etapas. O harness avança o relógio em passos de 0,1 minuto e usa as janelas/sinais/botões reais. Não é uma sessão humana de 8–12 minutos nem demonstração de FPS.

Chefe sai da própria mesa pela navegação existente, pergunta pelo material, esclarece projeto 1, recebe resumo datado das 09:12 com prazo/progresso/responsável conferidos contra o painel. Ambiguidades e negativas não encaminham nada. Às 14:06, mesmo estado em ambos os caminhos: manter a rotina ou oferecer descanso pela ação existente da ficha à Renata, pessoa com mais estresse disponível naquele momento. Estresse 43,39/100; não rotulamos como sobrecarga clínica ou tarefa transferida.

Renata preferiu continuar trabalhando em ambos. A oferta foi respeitada como decisão própria, não saída forçada. Controle: 461 min e 6,939596 pontos aplicados; oferta de descanso: 471 min e 7,603711 pontos. Projeto terminou com 101,343843 versus 103,653187 pontos. Estresse após a noite: 33,924 versus 9,124. É um exemplo de consequência da decisão e do sistema atual, não evidência de que dar folga sempre aumenta produtividade.

Ambos fecharam pelo relógio, abriram relatório e seguiram pelo botão existente `Ir para casa`, caminharam da rua até TV/banho, aumentaram lazer e higiene. Higiene 100, lazer 68. Recarga em processo novo manteve relatório, necessidades, caixa, projetos e uma única devolutiva; banho/família/cama e saída da casa levaram à manhã seguinte; nova recarga não cobrou nem pagou novamente. Caminhada do chefe: maior passo 0,230001 m. Caminhos automáticos de NPCs/assentos são o comportamento existente, não auditamos ausência total de clipping.

## Evidência
- A/B completo: 38 + 39 checks noturnos; 28 + 28 em recarga/retorno; 8 + 8 nas manhãs reabertas = 149/149.
- Antes/depois focado: 21 checks; base reproduziu 12 falhas (5 crédito, 7 contexto), candidato 21/21.
- Regressões: 39/39 compatibilidade de PCs, 156/156 linguagem RH; `office_chat_test` e `computer_apps_test` passaram nas três empresas.
- Uma execução adicional GL/software passou 39/39; captura 1280×800 inspecionada: seção rolável e botão de casa legíveis, sem cortar o relatório. Render llvmpipe, não GPU física nem benchmark. Avisos herdados de VSync/TAA/SSIL/subsurface fora de Forward+, sem erro de script. Godot 4.7.2 fixo.

## Limites e próximo corte
Não implementa delegação de etapa sobrecarregada nem conhecimento transmitido de um trabalhador para outro por entrega. Conversas autônomas existentes aconteceram (18/23), mas não equivalem a essa funcionalidade. Não inventar transferência por ter texto no chat.
O fluxo atual de casa é relatório → rua/casa; não é ainda uma caminhada contínua por elevador/estacionamento. O elevador não foi revalidado nesta fatia.
Computadores/memória social ainda são arquivos por empresa, não isolados por slot/campanha. Testes usaram perfis sintéticos independentes; não resolvem essa limitação estrutural.
Não houve teste Windows, GPU física, Android, campanha longa nem jogo completo. A próxima fatia pode ligar redistribuição de trabalho à conversa física e informação por personagem, em vez de multiplicar eventos ou chamar isso de pronto.

## Reproduzir
Use Godot 4.7.2. Em perfil HOME/XDG descartável, `-- --tool=qa_cohesive_shift --empresa=agencia --phase=prepare`. Copie todo o perfil para dois destinos. Em cada um, rode `--phase=night --choice=keep` ou `--choice=rest`, depois `--phase=resume` e `--phase=morning`. Não execute ambos em um mesmo perfil. `regression.sh` documenta a continuação. `qa_chat_context` e `qa_applied_production` são testes unitários com fixtures declaradas, distintos do fluxo A/B.

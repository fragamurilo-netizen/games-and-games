# Conversar e agir no Work Day

Na ficha, abra a conversa. A chefia anda até a pessoa quando necessário. A linha sob o nome avisa se há colegas por perto. A conversa pausa o expediente e deixa as expressões e os gestos ativos. Fechar a janela retoma a velocidade anterior. Durante uma visita à sala, também dá para sentar e conversar.

**Tab** troca de assunto. Clique numa sugestão ou use **Alt + número** para preencher o campo. Revise e aperte **Enter**. As setas para cima e para baixo recuperam o que você digitou. **Esc** fecha a janela e descarta confirmações pendentes.

## Experimente no chat

| Comece com | Continue com | O que observar |
| --- | --- | --- |
| Como está sua carga? | Precisa de ajuda? | A ocupação e o estresse afetam a resposta. |
| Quem pode te ajudar? | Pode chamar. | A dupla pode se reunir para revisar o trabalho. Pergunte depois “Conseguiu ajuda?”. |
| Posso te dar um feedback? | Qualidade | A resposta e a concentração mudam. |
| Delegar entrega | Projeto 2, depois Confirmar | Aparece uma tarefa real na estação. Feche a conversa para o relógio andar. |
| Como vai a entrega? | Pedir ajustes | Acompanhe a versão no PC. É possível aprovar ou cancelar uma entrega com confirmação. |
| Atualize o projeto 2 | Qual o prazo? | O pedido vai para a caixa de mensagens. A pessoa pode adiar ou recusar. |
| Me lembre | Amanhã às 10h | Abre um lembrete para retomar a conversa na agenda da chefia. |
| Venha à minha sala | Confirmar | Se a pessoa aceitar, os dois caminham para a sala da direção. |
| Pode sair mais cedo hoje | Confirmar | A pessoa encerra o turno e vai embora. |
| O que achou da pausa? | O boato é falso | Quem ouviu a história do vale pode repassar a correção. |
| O que você achou da reunião? | Por quê? | Os participantes lembram a decisão da história. |
| E o jantar? | Aceito o jantar | Havendo um convite, a visita fica combinada para depois do expediente. |
| Quer sair comigo? | E o nosso encontro? | A pessoa pode recusar. Com a saída combinada, escolha o bistrô no relatório. |
| E o nosso encontro? | Quer namorar comigo? | A lembrança muda conforme sua escolha. O namoro depende do interesse dos dois. |

O jogo usa reconhecimento de intenções em português, roteiros e contexto local. O vocabulário é limitado. Escreva um pedido por vez. Um “sim” só confirma a proposta em andamento. Pedidos de trabalho passam pelas regras da estação e são conferidos novamente quando você responde. A equipe mantém seus limites pessoais, inclusive se você insistir por escrito.

Durante a sessão o histórico exibe as frases do jogador. O arquivo social da empresa conserva até 12 trocas reconhecidas por pessoa com intenção, resposta, horário, consequência e referência do projeto. A frase original digitada fica apenas na memória da sessão. Arquivos antigos sem `player_chats` continuam válidos. O jogo funciona sem rede e sem serviços de IA externos.

## Verificação

Execute cada ferramenta com um perfil de teste vazio, a partir da pasta do projeto no Godot 4.7.2. Por exemplo, `godot --headless -- --tool=chat_panel_test`. No Linux, atribua a cada teste um diretório temporário diferente em `XDG_DATA_HOME`.

- `chat_panel_test`, `office_chat_test` e `conversation_camera_test` cobrem o painel, a câmera, os comandos de teclado e a retomada.
- `chat_context_test`, `dialogue_test` e `story_dialogue_test` verificam contexto, personalidade, histórico, compromissos e decisões.
- `chat_requests_test`, `chat_work_test` e `office_cross_flow_test` exercitam o fluxo de conversa, agenda, entrega, confirmação, cancelamento e recarga.
- `office_breaks_test`, `social_agenda_test` e `date_flow_test` conferem o efeito das escolhas na equipe e fora do trabalho.

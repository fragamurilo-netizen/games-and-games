# Integração: escritório, chat, PC e eventos

Candidato construído sobre `9a96a1429b398371b1c83ad1974a890ee92c9806`. Inclui o computador e seus dados locais por empresa, monitor de proximidade, percepção plausível de ações públicas, uso dos dois banheiros por empresa e chat offline por intenções do jogo. Catálogo: 132 eventos (24 originais, 48 do Volume I e 60 do Volume II). As 72 entradas anteriores são idênticas e mantêm a ordem. Não muda as funções da câmera, do elevador ou do editor. Sem rede, gravação de imagens privadas ou credenciais. O PC e o chat persistem os próprios dados, não a campanha inteira; um projeto que deixou de existir não é reassociado a outro.

## Prova pelo Game

Com Godot 4.7.2 e HOME/XDG descartáveis, importe a pasta do projeto no editor e rode `--headless --path work-day -- --tool=office_cross_flow_test`. O teste entra pelos três cartões, aciona o sinal da ficha, digita no chat, alterna para o PC com E, seleciona um projeto depois de reordenar a lista, usa o mesmo projeto e agenda, vê a resposta na caixa de mensagens e confere recarga por empresa. 54 checagens, zero falhas. As suítes de café, jornada, RH, elevador, paredes, monitor, banheiros, percepção e editor também rodam a partir do entrypoint real. Catálogo verificado por recompile e testes dos dois volumes; os logs de aprovação não revelam nenhum roteiro.

## Limites medidos

Na simulação de cinco dias, seed 777 sem eventos, agência e atendimento reproduzem a referência exata. Na advocacia, foram 226→183 conversas e 63→58 retomadas: ao desativar só o alias da estação dos sócios, voltam exatamente aos valores antigos. Os três sócios agora usam suas mesas, com 20/20 funcionários ativos em todos os dias (antes, só 17 trabalhavam em estação, agora 20). A caminhada máxima de aproximação caiu de 21 para 20 min de jogo, sem tempo parado por falta de progresso nesse corte. Esses resultados descrevem uma seed, não a frequência universal de conversa.

Não entra neste lote o ajuste experimental para alvos sólidos entre atividades. Em A/B de cinco dias, o corte estático reduziu conversas no atendimento (480→454) e retomadas na agência (90→86); permanece isolado. O desvio entre pessoas também não entra. Estes testes headless não certificam gráficos/FPS ou um executável Windows.

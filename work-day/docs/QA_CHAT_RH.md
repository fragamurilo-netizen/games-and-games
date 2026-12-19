# Chat local: encaminhamento funcional ao RH

Delta privado após PC persistente e encaminhamento RH de 19/12, sobre a base 77727ca. Sem mudança de save, planta, personagem, economia ou serviços físicos.

## O que muda

O campo do chat entende pedidos curtos e imediatos como «pode ir ao RH?», «vá ao RH», «procure o RH» e «procure recursos humanos». A intenção chama a mesma ação `mandar_rh` usada pelo botão. Não há IA generativa, execução de texto, conexão de rede ou promessa de entender linguagem irrestrita.

A resposta diferencia encaminhamento comunicado de chefe ainda a caminho. Fechar o chat retoma o relógio e a ação física. A consulta pode falhar por vaga, rota, indisponibilidade ou cooldown: não existe teleporte nem conclusão artificial. «Como está o RH?» e «retomar» consultam atividade/tarefa/registro real do expediente; não disparam outra ordem. Negação, dois pedidos, condicionais reconhecidas e pedidos futuros não executam agora. Conteúdo de terceiros explicitamente reconhecido também pede reformulação. O parser conservador não pretende entender toda citação ou expressão possível.

As áreas privadas continuam bloqueadas para conversa. O atendimento não é interrompido para mostrar um chat dentro da sala de RH. Depois que o funcionário volta à área comum, a resposta informa a conclusão registrada. Memória social guarda a intenção e resposta normalizadas, não o texto bruto digitado. Após reabrir o jogo, a conversa anterior é lembrada, mas não se inventa a execução de uma visita transitória: o jogador vê que não há atendimento confirmado no expediente atual.

## Validação reproduzível

Use perfis HOME/XDG_DATA_HOME descartáveis. Nunca use saves pessoais.

```
Godot_v4.7.2-stable_linux.x86_64 --headless --editor --path candidate --import --quit
# Repetir por agencia, advocacia, atendimento; flow e reopen compartilham um perfil.
Godot_v4.7.2-stable_linux.x86_64 --headless --path candidate -- --tool=qa_chat_rh_flow --empresa=agencia --phase=flow
Godot_v4.7.2-stable_linux.x86_64 --headless --path candidate -- --tool=qa_chat_rh_flow --empresa=agencia --phase=reopen
# occupied usa perfil novo.
Godot_v4.7.2-stable_linux.x86_64 --headless --path candidate -- --tool=qa_chat_rh_flow --empresa=agencia --phase=occupied
Godot_v4.7.2-stable_linux.x86_64 --headless --path candidate -- --tool=qa_chat_rh_language
```

O primeiro gate abre Game real pelo ponto de entrada do aplicativo, emite o sinal real de abrir chat no HUD e submete frases pela LineEdit. O funcionário anda pelo sistema real até RH, conclui e retorna sem resultado injetado. A posição inicial do chefe é uma fixture próxima e é reposicionada ao reabrir a conversa; não se alega caminhada do jogador até ele. A vaga ocupada usa reservas artificiais de QA. O segundo gate cobre 20 frases em cada empresa, além de distância para comunicar, cancelamento e registro antigo. Não depende de `assert` que possa desaparecer em release: contadores retornam código de erro.

## Limites

Headless Linux com sinais reais de UI, não playtest manual, não revisão visual do chat e não teste Windows. Não se alteram filas/sessões de RH para persistir entre expedientes. Nenhum save pessoal (inclusive Luana) foi aberto. Não é o jogo completo, não houve publicação nem push.

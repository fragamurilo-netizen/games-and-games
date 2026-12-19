# Encaminhamento ao RH que não se perde ao voltar à mesa

Delta sobre o candidato privado reconstruído de `77727ca` e o patch de persistência dos computadores. Não há alteração de mapa, versão de save, NPCs, café, elevador ou casas.

## Comportamento

1. Selecione um funcionário presente e use **Encaminhar ao RH**. Se o chefe estiver longe, primeiro vai falar com a pessoa.
2. Sair **antes** de falar cancela o encaminhamento e explica por quê. Depois que a pessoa ouviu, voltar à mesa ou começar outra caminhada não deixa o funcionário parado em conversa: libera o funcionário e despacha o encaminhamento já aceito.
3. O funcionário reserva a vaga de RH mais próxima que esteja livre **e** tenha caminho. Se a vaga mais perto estiver isolada, usa a outra. Se nenhuma estiver disponível, o feed explica se o RH está ocupado, se falta caminho ou se não há atendimento nesse escritório.
4. O feed distingue ida, chegada e conclusão. Durante o trajeto e o atendimento, outra ordem não reinicia a rotina do funcionário. A conclusão exige que ele esteja na vaga que reservou, dentro da sala. Sair do turno antes disso registra interrupção e libera a reserva, não conclusão falsa.
5. A simulação normal volta a decidir a próxima atividade depois do atendimento. Não há fila permanente, agenda de consultas de RH nem save de uma visita em curso entre expedientes.

## Reproduzir

Use somente perfis descartáveis e nunca apontados para dados pessoais. O caso `blocked` altera a grade NAV em memória, `occupied` simula assentos reservados, e `closing` aproxima o relógio do fechamento para induzir o ciclo real. O teste posiciona o chefe no início da interação, mas usa a cena `Game`, a ficha real e seus botões, a movimentação do NPC e a reserva do RH, sem injetar estados de chegada/conclusão. Não é um teste de mouse, não roda em hardware real e não é revisão visual das salas.

```bash
# Uma importação inicial no checkout, em perfil de QA.
godot --headless --editor --path work-day --import --quit
for empresa in agencia advocacia atendimento; do
  for caso in move occupied blocked alternate cancel closing; do
    QA_DIR=$(mktemp -d)
    HOME="$QA_DIR" XDG_DATA_HOME="$QA_DIR" godot --headless --path work-day -- \
      --empresa="$empresa" --tool=qa_rh_request_flow --case="$caso"
  done
done
```

Em Godot 4.7.2, a base anterior falhou em 2 de 9 verificações, perdendo a ordem ao voltar à mesa. Após o patch, os seis casos passaram nas três empresas: 237 verificações, zero falhas. O gate antigo de sala de RH continua separado. Nada foi publicado.

Regressões no candidato final, todas em perfis isolados: computadores (165 pela cena e 39 de compatibilidade); café (39 de estado/visuais na cena e o roteiro herdado de recusa/entrega); elevador (63 verificações); rotas de serviço (três empresas); ida para casa, retomada da noite e retorno pela manhã (48 verificações na agência). Os quatro tiers de casa passaram 969 verificações no checkpoint pai; a regressão deste delta não repetiu a jornada de 55 dias nas três empresas.

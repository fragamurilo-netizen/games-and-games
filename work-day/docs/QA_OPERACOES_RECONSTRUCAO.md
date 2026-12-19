# Operações e checkpoints: reconstrução, não restauração
Base primária: `77727ca7f8ec329c5ec1e890bc6daa369e93bc04`, em seguida o patch privado de Agência (248 arquivos). Este é outro delta, sobre os 248. As animações, plantas, arquivos editoriais e Game da base não mudam neste delta. O candidato contém 132 eventos herdados, não a versão perdida de 274 eventos. Casas e outros trabalhos permanecem separados.

- Agência: etapa v1 existente permanece. Advocacia: protocolo na recepção, análise em posto de quem pode assinar, revisão jurídica em sala de reunião por outra pessoa habilitada. Central: triagem em baia, escalação à supervisão em sala de treinamento e retorno a outra pessoa habilitada em baia. O sistema usa cargos, horário, necessidades, aptidão, vaga livre, presença e caminho calculado para o destino. A equipe pode recusar, perder a vaga ou não estar habilitada. O PC lê o estágio e seu responsável, sem conceder autorização. Pontos, por si sós, não pagam nem liberam uma etapa sem a autorização concreta. Não assina quem ainda está no caminho; queda de acesso cancela e não assina.
- A economia usa o fluxo original de receita, perda por atraso, salários e custos. Não reduzi os custos nem injetei caixa para alcançar as entregas. Persistência separada por empresa e avatar: v1 conserva o nome histórico `work_day_agency_boundary_v1_…`, inclusive para a Agência. O save guarda efeito contratual pelo ID, projetos, caixa, relógio e progresso; retoma turno da manhã ou relatório fechado, não rotas em precisão de quadro. Sobram saves separados do computador, editor, relacionamentos e eventuais casas. A memória de um projeto terminado aparece no relatório, não em um novo histórico contábil cumulativo.
- Um projeto anterior sem assinatura v1 conserva o fluxo por pontos. Um projeto com estágio incompatível, ID duplicado ou de outra empresa invalida o checkpoint e o leitor tenta o backup. O backup íntegro não é substituído pelo arquivo primário quebrado. Não é armazenamento antitrapaça, nem garantia contra edição deliberada dos dados.
- Se os últimos cargos habilitados forem removidos, a etapa não cria assinatura falsa; o PC mostra falta de responsável habilitado. Não adiciona módulo de contratações, CRM integrado com ticket individual, contabilidade jurídica ou renderização. Nenhuma garantia visual/desempenho/GPU/Windows.

## Teste reproduzível Godot
Use uma cópia exclusiva e variáveis HOME e XDG para não importar/gravar nos saves reais. Importe no Godot 4.8 uma vez. Para cada empresa use um perfil de teste separado. Execute:
```bash
export HOME="$(mktemp -d)"
export XDG_DATA_HOME="$HOME"
export XDG_CACHE_HOME="$HOME/cache" XDG_CONFIG_HOME="$HOME/config"
godot --headless --editor --path . --import --quit
# Troque empresa/semente: agencia 601, advocacia 713, atendimento 777.
empresa=advocacia
seed=713
for fase in write reopen morning continue; do
  godot --headless --path . -- --empresa="$empresa" --tool=qa_agency_recovery --phase="$fase" --seed="$seed"
done
```
Cada fase é outro processo, e `continue` conclui o mesmo ID encontrado antes de fechar. Em perfil novo, `mechanics` e `validation` testam papéis e serialização; `natural` prova chegada/encaminhamento/entrega por funcionamento normal sem elevar pontos. `isolation` usa outro `--empresa` e `--other=<empresa gravada>` no mesmo perfil. `backup`: em perfil novo faça `write`, copie o checkpoint do jogo do perfil de teste para `.bak`, corrompa apenas o arquivo primário de teste e rode `--phase=backup`. Os relatórios guardam contagens, sem conteúdo dos eventos.

# Work Day: casa compacta + operações das três empresas

Esta página registra a integração da compacta. A compra da próxima casa, feita depois, está em [QA da térrea](QA_HOME_TERREA_777.md).

Recorte recomposto em uma cópia privada da base 77727ca, com o candidato operacional de 249 arquivos como origem imediata. Não é o pacote perdido de 351 arquivos e não contém as três casas futuras. Sem render gráfico validado, instalação, exportação ou publicação.

## Percurso

No relatório encerrado, **Ir para casa** abre no passeio da frente. Use WASD e pressione E perto do alvo; O alterna o ângulo da câmera. O percurso até banheiro, cama, TV e quintal tem abertura e colisão. As ações mudam necessidades; a conversa depende da hora e da posição em que Lia chegou. Confirme o sono na cama. De manhã, interaja no portão para retornar à entrada da empresa. A câmera e o elevador não ficam presos em um andar anterior.

Reabrir durante a noite coloca a personagem de volta na entrada da casa, preservando a hora, ações, necessidades, vínculos, dinheiro pessoal e registro de pagamento daquele dia. Não promete a coordenada exata do save. Reabrir depois do retorno deixa a empresa na manhã do dia seguinte, sem repetir noite, despesas ou salário pessoal. O valor provisório do dia é renda pessoal, não um débito do caixa empresarial nem economia imobiliária modelada.

## Autoridade do save, escopo e IDs

- O arquivo histórico `work_day_agency_boundary_v1_<empresa>_<avatar>.json` continua separado por empresa e avatar e aceita checkpoints legados sem campos domésticos. Ambos os estados passaram a ser um único documento. Não escreve arquivo separado de casa no jogo. Editor, social e PC conservam os seus arquivos independentes.
- Ao carregar um legado, sorteia-se um novo identificador de campanha, persistido no próximo marco. O estado de casa repete *empresa, avatar e ID de campanha* dentro do envelope; o checkpointer recusa a troca de qualquer um. O ID de projeto continua usando o prefixo da empresa e as etapas/assinaturas originais. Não se deve alterar um ID ao fundir conteúdo: duplicatas, projetos de outra empresa, etapas incompatíveis ou dia residencial de outra noite são rejeitados, não convertidos silenciosamente para projetos legados.
- Identidade atual é um slot por empresa e avatar. Não há novo menu de slots ou fusão de partidas entre avatares. Para um importador futuro, use política explícita de migração por arquivo: nunca fazer merge de dois envelopes de campanhas diferentes só pelo dia, preço ou nome de personagem. Não usar simultaneamente a mesma campanha em dois processos; a assinatura do arquivo detecta alterações externas conhecidas antes de escrever, não constitui coordenação concorrente de processos.
- No fechamento, o checkpoint de operações já protege projetos, caixa, calendário e dados contratuais. Ao entrar em casa, renda e hora iniciais entram no mesmo estado atômico; repetir o botão não paga duas vezes. Só há um consumidor de `next_day_request`. A casa usa a simulação congelada e viewport 3D separado; o retorno registra a nova manhã e a aceitação da saída em uma única gravação. Se gravar falhar, a casa fica disponível para tentar de novo, sem novo avanço se a manhã já estiver preparada na memória. O arquivo confirmado anterior continua retomável.
- Erro de formato ou campanha incompatível tenta o backup válido quando apropriado; se ambos estiverem inválidos, a carreira fica pausada sem sobrescrever. A versão futura não dá downgrade a partir de uma cópia mais antiga. Estamos usando gravação temp + rename + backup de Godot, não sincronização de nuvem, garantia de durabilidade física contra perda repentina de energia ou inspeção antivazamento de PII.
- Sem novas dependências, novos assets binários, migração de NPCs/arquivos de conteúdo ou alteração no caixa corporativo. A simulação do escritório não ganha gameplay residencial novo além do fechamento, bloqueio e retorno.

## Reproduzir

Use somente perfis temporários com processos 4.7.2, nunca dados de jogo usados pelo proprietário. O QA chama o Game real, resolve eventos pelo HUD quando necessário e deixa o relógio da simulação completar o expediente, não injeta caixa nem progresso. As caminhadas são reproduzidas com entradas determinísticas na cápsula nativa; o primeiro E é evento de teclado injetado no Godot. O teste de IO cria um diretório no lugar do destino temporário apenas dentro do perfil descartável.

```bash
export QDIR="$(mktemp -d)"
export XDG_DATA_HOME="$QDIR/data" XDG_CONFIG_HOME="$QDIR/config" XDG_CACHE_HOME="$QDIR/cache"
godot --headless --path . --import
empresa=agencia # também advocacia, atendimento em um novo QDIR
for fase in night resume morning; do
  godot --headless --path . --fixed-fps 60 -- --tool=qa_home_operacoes_777 --empresa="$empresa" --source="$empresa" --phase="$fase"
done
# Verificar acesso à campanha vizinha e a outro avatar no mesmo perfil de QA
godot --headless --path . --fixed-fps 60 -- --tool=qa_home_operacoes_777 --empresa=advocacia --source=agencia --phase=isolation
godot --headless --path . --fixed-fps 60 -- --tool=qa_home_operacoes_777 --empresa=agencia --source=agencia --perfil=f --phase=isolation
```

Procure o marcador `HOME_OPS_777`, com contagem positiva de verificações e zero falhas, e nenhum `SCRIPT ERROR`. O teste antigo de operações `qa_agency_recovery` desativa a casa apenas na sua instância e em perfil sem casa, para isolar a regressão contratual. Seu modo de QA não atua sobre um checkpoint que já tenha uma casa.

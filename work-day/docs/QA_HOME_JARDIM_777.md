# Work Day: casa com Jardim, progressão e retorno

Este é o registro da terceira casa. A quarta planta tem [QA separado](QA_HOME_MANSAO_777.md).

Corte privado reconstruído sobre o candidato de 268 blobs (compacta e térrea já integradas a Work Day 77727ca). Três plantas compráveis ao término deste corte; mansão **indisponível**, sem duplicar o Jardim. Não mudam as duas plantas anteriores, eventos, contratos, mesas ou simulação do escritório.

## Como é a terceira casa

Duas alas que formam L em torno de um jardim útil, com caminhos, pergolado, canteiros e um espelho d'água estático e delimitado. A entrada principal, à direita, abre na faixa social. A cozinha de serviço fica atrás da ilha e o banho tem porta própria no lado leste. A galeria lateral liga os quartos e funciona também como uma segunda passagem para o jardim, separada da porta da sala. O percurso pode fazer ida pela sala e voltar pela galeria, ou o contrário; não depende de atravessar mobília. A família muda de posição por rota física e usa falas do jardim, galeria, cozinha e sala. Os objetos reutilizam as ações consolidadas no jogo, com ancoragem e colisão próprias nessa planta.

Geometria estática do Jardim: 174 malhas, 2.088 triângulos, 42 corpos sólidos. Personagens animados e luzes não entram nessa conta. Não há benchmark de FPS/VRAM, previsão de aparência, screenshot, gravação de tela nem validação em Windows. O espelho d'água é cenografia estática, não simulação física de água.

## Saldo e segurança do checkpoint

Continuamos a usar R$ 4.300 de renda pessoal por expediente encerrado, desde R$ 14.000 iniciais; o caixa empresarial nunca paga a compra pessoal. A compra da térrea permanece no quarto expediente (R$ 28.000), e o Jardim custa R$ 69.000. A sequência testada acumula R$ 67.700 no dia 19 e R$ 72.000 no dia 20, deixando R$ 3.000 pessoais após a compra. A confirmação da corretora grava o novo tier e o débito no mesmo checkpoint da empresa/perfil. Falha de IO deixa a térrea e os R$ 72.000 disponíveis. Confirmar duas vezes, tentar comprar a mansão, repetir o botão do relatório ou recarregar depois da mudança não criam nova dívida, casa ou passagem de dia.

Compacta permanece no envelope v1; térrea, v2; Jardim, v3. Checkpoint anterior à atualização continua legível. Não deixe um aplicativo com limite v2 reabrir o Jardim como se fosse a térrea: o leitor anterior já rejeita versões futuras. O número da versão pertence ao envelope empresa+casa, não muda os campos domésticos existentes. A nova manhã grava após confirmação idempotente; passar o dia 20 para o dia 21 não repete o pró-labore, apartamento, caixa ou a lista de contratos. O ponto de reabertura residencial é a entrada na rua, sem persistir a coordenada exata do avatar. Projetos e caixa são conferidos; PC, editor e social mantêm seus arquivos independentes.

## Reprodução do QA em perfis descartáveis

Abra cada empresa com um `QDIR` novo. Use Godot 4.7.2 e confirme que não há erros de importação. A fase `acquire` acelera a sequência de 20 turnos pela lógica real das empresas, com posicionamento **somente no fixture** para evitar refazer o mesmo deslocamento doméstico toda noite; não injeta dinheiro, produção ou mudança de dia. Banho, TV, sofá, sono, refeição, família, portas, duas rotas de jardim, portão e retorno são testados com cápsula nativa em `reopen`; as validações do checkpoint também reiniciam o processo. A fase `morning` confere a manhã após a transição e a recusa de novo débito.

```bash
export QDIR="$(mktemp -d)"
export XDG_DATA_HOME="$QDIR/data" XDG_CONFIG_HOME="$QDIR/config" XDG_CACHE_HOME="$QDIR/cache"
godot --headless --path . --import
empresa=agencia # repetir com advocacia e atendimento em novos QDIRs
for fase in acquire reopen morning; do
  godot --headless --path . --fixed-fps 60 -- --tool=qa_home_jardim_777 --empresa="$empresa" --phase="$fase"
done
```

Procure `HOME_JARDIM_777` com zero falhas nos nove processos. Os gates da compacta e térrea também continuam disponíveis e devem ser rodados em perfis descartáveis diferentes, não no save do Jardim nem em um perfil do usuário.

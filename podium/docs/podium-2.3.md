# PODIUM 2.3.0 para Windows

Esta versão parte da revisão `66278269` da 2.2.0. Mantém a marca Jogos Mundiais 2028, as 166 provas, 53 esportes e 34 famílias de simulação do projeto em Godot 4.7.2, Forward+ e Vulkan. Os dados salvos continuam em `user://podium.json`.

## Almanaque

No menu principal, escolha **Almanaque**. Esquerda e direita percorrem uma linha. Os botões de ombro saltam dez países. A linha Ficha e o atalho de comparação percorrem perfil, atributos, carreira, marcas e medalhas. Cada página mostra até oito entradas de histórico ou atributos. A última opção abre a preparação da prova livre com a delegação escolhida. A escalação e os atletas pessoais continuam sob o controle do jogador.

O almanaque gera sob demanda a edição de referência de 2028. A consulta não escreve no arquivo de progresso. A partida em outra edição, uma carreira, uma formação alterada ou a substituição por um atleta criado podem mudar o elenco. A reprodução de uma inscrição usa país, identificador da prova e índice no elenco. O mesmo nome pode aparecer em outras provas. O gerador resolve colisões de nome dentro de uma equipe sem alterar os sorteios do restante do elenco.

| Conteúdo do banco | Quantidade |
|---|---:|
| Delegações | 206 |
| Pares de delegação e prova | 34.196 |
| Fichas de inscrição | 89.610 |
| Entradas de carreira | 445.491 |
| Notas de atributos | 753.548 |
| Clubes por delegação | 10.783 |
| Referências de recordes | 9.562 |
| Dessas, nacionais estimadas | 9.440 |

Os personagens, clubes e resultados de carreira são fictícios. A tradição na modalidade, os perfis esportivos e o sorteio de cada pessoa influenciam as fichas. Há 16.297 inscrições com mão e pé de lados diferentes. As proporções são escolhas de simulação. As marcas pessoais anteriores à competição respeitam a referência nacional de catálogo. As fichas distinguem uma estimativa de uma marca com ano registrado. Quebrar uma marca durante o jogo atualiza a consulta local, sem reescrever o passado. O [banco SQLite](banco-de-atletas.md) representa a edição original, sem dados dos arquivos salvos.

## Duelo online

1. Use a mesma versão do jogo nos dois computadores. Em **Duelo online → Criar sala**, escolha a delegação, o esporte, a prova, a duração e a dificuldade. Só **Abrir sala** cria a sessão.
2. Compartilhe o IPv4 alcançável e o código de seis dígitos com a outra pessoa em particular. O endereço mostrado na sala é local. O cliente usa **Entrar com convite**. Há teclado numérico na tela, entrada pelo teclado físico e colagem.
3. Ambos confirmam a presença. O anfitrião sorteia a rodada. Os dois carregam a prova e só depois da confirmação de carregamento começa a apresentação de cinco segundos.
4. Cada participante joga sua própria tentativa, com o mesmo país, sorteio e condições da sala. O painel mostra o progresso do amigo. Nos esportes de confronto, cada jogador enfrenta adversários de IA em sua partida. O resultado compara a marca nas provas com recorde e na neve, ou a colocação nas demais. Na precisão exibida uma marca igual empata. A revanche exige duas novas confirmações.

A conexão é direta por ENet, porta UDP 28728. Pela internet o IPv4 do anfitrião precisa estar acessível para o convidado. NAT, CGNAT e regras de rede podem impedir a entrada. Não há retransmissão por servidor, busca pública de oponentes, classificação oficial ou validação independente do resultado. O convite serve para combinar a sala entre pessoas conhecidas. Os computadores trocam dados de sessão, atualização de progresso e resultado. Não compartilham o estado físico da arena, a posse da bola ou comandos do outro jogador. A latência, as pausas e as ajudas de controle individuais podem gerar diferenças.

As regras temporárias ficam em `Save.session_rules`. Ao encerrar, sair ou perder a conexão, o jogo recupera o clima, o corte do gramado e o regulamento locais. A sala ignora os recordes salvos na preparação da prova. Não grava medalhas ou campanhas. Câmera, acessibilidade, mapeamento de botões e qualidade gráfica são locais.

## O que mudou em cada modalidade

- [Bola e arbitragem](bola-2.3.md) detalha as mudanças específicas para campo, futsal, areia, basquete, 3×3 e handebol. A arbitragem de cartões e a preparação da penalidade dependem da modalidade.
- [Movimento](movimento-2.3.md) explica a camada de recuperação após o esforço e quando ela cede aos gestos técnicos. Os esportes continuam com suas lógicas próprias de contato. As demais modalidades receberam melhorias em sistemas comuns. Ainda há espaço para coreografias e lógica específicas para cada disciplina.
- [Criador](criador-2.3.md) reúne os controles de aparência, movimento, corpo e roupa. As preferências de pé e mão são independentes. Em fichas antigas sem escolha de pé, vale o lado da mão.
- [Gráficos](graficos-2.3.md) registra o tratamento do piso, da grama, das gotas, da arquibancada e das chegadas na pista e na piscina. Ao montar um elenco em paralelo, cada tipo de peça simplifica os índices de sua malha só uma vez. A redução de detalhe visual preserva a frequência da simulação.

## Verificação reproduzível

O conjunto de testes do projeto inclui `atlas_test`, `local_match_test`, `network_duel_test`, `ballstyle_test`, `closet_test`, `visual23_test` e `motion23_test`. O teste de rede abre apenas a interface de retorno local. Para testar dois processos inteiros, abra dois terminais no diretório do jogo com perfis de teste separados. Inicie o primeiro comando e logo em seguida o segundo.

```powershell
& $godot --headless --path . -- --tool=online_game_test --host --port=37810 --ev=100m
& $godot --headless --path . -- --tool=online_game_test --guest --port=37810 --ev=100m
```

As duas saídas devem mostrar o mesmo sorteio, resultado e vencedor. O teste usa robôs e a interface de retorno deste computador. Uma sessão entre duas conexões residenciais continua pendente de verificação.

### Cenários executados durante a integração

- Com as sementes 1, 2 e 3, vinte provas coletivas somaram 60 execuções. As provas de pista e piscina somaram outras 48. A bateria de repetição cobriu seis provas individuais e doze coletivas, com mais 54 execuções. Esses números incluem repetições das mesmas provas.
- Dois processos locais completaram os 100 m, a descida livre feminina e o basquete masculino. O placar da descida mostrou 30,94 s para os dois lados e empate. Duas instâncias do executável de Windows concluíram o basquete com o mesmo placar de rede. O teste de rede também simula resultado sem atleta, desconexão, revanche e espera do PC mais lento.
- O teste de cabelo encontrou 17,7% e 17,6% dos trechos amostrados a mais de 1,5 mm sob a pele no corte topo plano. Restringir a compressão lateral às pontas altas levou as duas medições a 0,0%, sem alterar os limites do teste. A grade do criador foi conferida nos dois modelos.
- A inspeção dos quadros identificou uma câmera dentro da arquibancada depois de uma cesta. A lente agora ocupa o lado interno do aro e limita o recuo lateral de acordo com a altura de TV. O teste visual verifica a cesta e a volta à lateral nas quatro provas de basquete.
- A verificação integral do banco comparou os 34.196 pares com o catálogo, verificou as chaves estrangeiras e a integridade do SQLite. A consulta por nome completo dentro de cada equipe retornou zero repetições.

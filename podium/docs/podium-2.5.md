# Podium 2.5 para Windows

## Comitê dos Jogos Mundiais

No menu principal, escolha **Comitê**. Se ainda não houver campanha, escolha a delegação. A tela usa os mesmos dias, sorteio, resultados e quadro de medalhas de **Os Jogos**. No programa, o botão do guia volta ao Comitê.

Cada dia dá seis horas de comissão técnica. A sessão de uma prova consome parte desse total. A escolha de um dos três participantes da seletiva altera a pessoa inscrita. Nas provas de equipe a escolha determina a base do elenco e o plano vale também para os companheiros gerados. A escalação permite mudar as vagas nos esportes compatíveis. O Comitê não substitui a escalação tática.

| Sessão | Horas | Efeito no motor |
| --- | ---: | --- |
| Rotina habitual | 0 | Mantém a preparação da edição |
| Fundamentos | 2 | Trabalha o par de atributos da especialidade e aumenta levemente o desgaste |
| Intensivo | 3 | Maior ganho no par treinado, com maior desgaste já na primeira fase |
| Recuperação | 1 | Reduz fadiga e o impacto de lesões da ficha |
| Estratégia | 2 | Aumenta confiança e os atributos de antecipação e leitura aplicáveis |

Esses valores são escolhas de equilíbrio do jogo. O painel compara força, confiança e desgaste antes e depois do treino. Confirme antes de mudar a prova. Editar substitui a sessão anterior e devolve suas horas. Uma prova encerrada fica bloqueada. A apresentação da convocação pode ser pulada. Com movimento reduzido o painel confirma diretamente.

O plano permanece em `jogos.comite` dentro do salvamento habitual. O sorteio recebe uma cópia da prova com as instruções da delegação. Os adversários, a partida livre, o online, a carreira e o histórico não leem os planos da campanha. O calendário dos Jogos mantém as provas de verão. A seleção das provas de inverno continua disponível em Prova livre.

## Como o elenco se diferencia

A ficha do Almanaque lê a especialidade dos atributos atuais, inclusive os editados. As 163 combinações em `data/especialidades.json` abrangem as 70 tabelas técnicas do motor. O sorteio considera posição, perfil e corpo antes de reforçar a especialidade. A média ponderada é recentrada para que a diferença entre funções não crie força por si só. O destaque vem do melhor resultado entre competições do histórico, com desempate por importância e ano. Se o atleta não tiver uma final, a ficha usa a marca disponível.

A modelagem preserva variações individuais de estatura, massa e segmentos. As referências incluem [análise da musculatura de velocistas](https://pmc.ncbi.nlm.nih.gov/articles/PMC9671592/), [variação na composição corporal em modalidades de potência e resistência](https://pmc.ncbi.nlm.nih.gov/articles/PMC11034045/) e [perfis físicos de esquiadores alpinos](https://pmc.ncbi.nlm.nih.gov/articles/PMC10218050/). Os coeficientes do jogo são escolhas artísticas. As identidades e conquistas pertencem ao universo dos Jogos.

No **Almanaque**, selecione **Pose** para ver o corpo em posição de prova, retrato, braços cruzados, concentração, torcida, vitória ou postura neutra. A edição mantém o corpo parado para facilitar a comparação. Mais detalhes em [corpos e cabelos](corpos-2.5.md), [poses](poses-2.5.md) e [revisão por modalidade](referencias-2.5.md).

## Comitê

O menu principal abre a preparação da delegação dos Jogos. Para cada prova do dia, compare três opções de convocação e escolha entre rotina habitual, fundamentos, intensivo, recuperação e estratégia. O orçamento diário de seis horas é compartilhado. Para alterar uma convocação, escolha a mesma prova antes de disputá-la e confirme a nova sessão. A rotina habitual libera as horas reservadas.

A sessão atua na condição e nos atributos de quem vai competir. O intensivo reforça dois fundamentos e aumenta o desgaste. A recuperação reduz a fadiga e o impacto de lesões. A estratégia trabalha confiança e leitura da prova. A tela antecipa os efeitos e apresenta o convocado depois da confirmação. A prova leva uma cópia das escolhas para o sorteio, inclusive nas etapas seguintes. A preparação não muda os dados de origem. Os duelos e as provas livres mantêm seus próprios elencos.

## Roupa e apresentação

**Editar elenco e uniforme** oferece nove conjuntos por delegação e esporte. São receitas artísticas aplicadas às 10.918 combinações de país e esporte, com regras específicas para gola, textura, cor, faixa e folga. O acabamento de ombro e calção usa as medidas do molde em repouso. Estampas, números e escudos têm prioridade sobre a trama. Peças protegidas por regras preservam o corte e podem diferir só no ajuste. Os primeiros três índices mantêm o significado dos salvamentos anteriores. O modelo personalizado prevalece.

Na transmissão, a direção escolhe as janelas de câmera lenta, distância e acompanhamento conforme o tipo de prova. A posição intermediária da bola e a pose de quadril acompanham as frações do quadro. Cortes da câmera original e reposições bruscas preservam o salto gravado. A faixa do replay exibe a especialidade quando há um atleta identificado. O controle continua permitindo assistir à câmera original, voltar ao instante do lance e pausar quadro a quadro.

## Correções verificadas em jogo

- No levantamento, a altura do quadril respeita o comprimento das pernas até a queda da barra. O teste confere 85 quadros com animação contínua e 85 com atualização parcial.
- No basquete, a entrega curta usa também a distância vertical. Na primeira semente do lote que começa no polo aquático masculino, a bola subia a quase 100 m. A correção levou o enquadramento de 17.507 para 18.000 dos 18.000 quadros medidos, com o mesmo critério de câmera. O teste de lances inclui entregas entre jogadores alinhados. A bola ao alto aproxima os braços dos pivôs gradualmente.
- A ferramenta de continuidade ativa o robô antes da montagem. Para conferir a bola ao alto completa, use `--tool=continuity_test --ev=basq_m,basq_f,b3_m,b3_f --sd=2 --max=9 --restarts --strict`. A troca de modo depois de montar o quinteto reposicionava três jogadores apenas no ensaio.
- No badminton, o retorno da esquerda baixa dá espaço ao cotovelo depois do contato. No vôlei, a mão livre chega ao bloqueio gradualmente. [Medições e limites](corpos-2.5.md).

## Exportação no Windows

O pacote usa o [Shader Baker do Godot](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html) no perfil Windows, com Vulkan. Para gerar o pacote com a GPU, rode `VIDEO=1 bash tools/exportar.sh`. Em máquina sem GPU, `VIDEO=0` permite uma compilação de teste sem a pré-compilação de shaders. Não distribua o cache local da placa junto com o executável.

O erro 0xc0000374 apareceu no carregamento a frio antes da pré-compilação. O [relato de erro do Godot para Windows](https://github.com/godotengine/godot/issues/125036) descreve sintomas semelhantes. O código do erro por si só não identifica a causa. Os ensaios com uma e duas tarefas apresentaram travamento ou falha de abertura. A distribuição preserva quatro tarefas e inclui os shaders preparados durante a exportação. A GPU ainda pode criar pipelines específicos do driver em tempo de execução.

## Motor e testes

- [Luz, imagem e pisos](render-2.5.md) descreve as opções de renderização e os limites de escala.
- [Natação, areia e neve](superficies-2.5.md) descreve o comportamento das superfícies.
- [Futebol](setores-2.5.md) detalha a movimentação coletiva e as decisões de escalação.
- A bola de campo usa o instante estimado de contato na integração da quicada e percorre a fração de tempo restante com o novo giro. O impacto nas redes tensionadas separa a componente perpendicular da tangencial. Os respingos e detritos reaproveitam o lote de partículas de contato. A troca entre caminhada, trote e corrida usa margens diferentes na aceleração e na frenagem para estabilizar a passada.
- Em telas de 4K, consulte em Opções a saída e a resolução interna. A resolução de saída não informa a densidade de cada textura nem a taxa de quadros. Os controles de reconstrução dependem do renderizador. A verificação de um computador não caracteriza outras placas.
- Para reproduzir a verificação de regras, rode `bash tools/chk.sh`, `bash tools/run.sh comite25_test`, `bash tools/run.sh especialidades25_test` e os testes específicos registrados em `tools/ci.sh`. Para inspecionar a curva do velódromo, rode `bash tools/fotos.sh "keirin 4,7.7,12,20 2"`. Para as telas use `menu_shot --telas=comite,comite:convocacao,atlas:100m_f:0:pose:2,atlas:fut_m:0:editar:8`.

Ficam abertas a direção artística individual de todos os uniformes, a avaliação biomecânica quadro a quadro de cada prova, a revisão de interpenetrações em poses extremas e a comparação em outras GPUs. Os gestos combinam animações existentes, inclusive as da CMU, e movimento procedural. Não foi realizada uma nova sessão de captura.

# Podium: passagem de trabalho

Atualizado em 29/12/2026. Versão **2.6.0**, com **304 provas de 54 esportes** (ver `docs/podium-2.6.md`).

### Podium 2.5

Consulte [elencos, uniformes e replay](docs/podium-2.5.md), [poses e comemorações](docs/poses-2.5.md), [corpos e cabelos](docs/corpos-2.5.md) e [luz e campo](docs/render-2.5.md). O Almanaque exibe o atleta da edição e permite escolher a pose. A especialidade deriva dos atributos atuais. A partida ao vivo continua independente da reprodução.

Consulte [escalação e linhas do futebol](docs/setores-2.5.md), [superfícies](docs/superficies-2.5.md) e [referências por modalidade](docs/referencias-2.5.md). O Comitê guarda as escolhas na campanha dos Jogos. A preparação acompanha a prova e preserva os dados do Almanaque e dos duelos.

Os testes da 2.5 estão no primeiro grupo de `tools/ci.sh`. Use menu_shot --telas=atlas:fut_m:0:pose:1:5,atlas:100m_f:0:pose:2 para verificar o olhar e os braços cruzados.

### Podium 2.4

O [guia da 2.4](docs/podium-2.4.md) descreve o editor do Almanaque, os conjuntos, o hipismo e o som. Consulte também [controles e lutas](docs/controles-2.4.md), [atletas e ginástica](docs/atletas-2.4.md) e [sedes das competições](docs/arenas-2.4.md).

A edição de referência continua em `Escalacao.MUNDO`. O editor salva diferenças de ficha sobre a semente da pessoa em `elencos`. A roupa em `colecoes` é por país e esporte. A sessão de rede ignora as alterações locais. Dados antigos recebem valores padrão. Ao alterar as fichas, rode `roster24_test`, `uniformes_test`, `atlas_test` e `portrait_test`. Confirme a prévia em `menu_shot --telas=atlas:fut_m:0:editar:1` e as sedes em `arena24_test`.

Continuam pendentes a revisão artística individual de cada combinação de país e esporte e a avaliação presencial de latência e vibração com controles físicos. As vozes são da biblioteca da transmissão. Os dois instrumentais novos ficam no rodízio do menu.

### Podium 2.3

Consulte o [relatório da versão](docs/podium-2.3.md), o [criador](docs/criador-2.3.md), a [base de atletas](docs/banco-de-atletas.md), a [arbitragem](docs/bola-2.3.md), o [movimento](docs/movimento-2.3.md) e a [comparação gráfica](docs/graficos-2.3.md).

- O almanaque usa a semente de `Escalacao.MUNDO`. Cada ficha é uma inscrição. O banco SQLite é um produto opcional do exportador, sem dependência no jogo.
- `online_room.gd` e `network_duel.gd` coordenam dois processos ENet. Cada participante joga sua tentativa. A simulação não transmite a posição dos atletas entre os computadores.
- Para repetir a verificação do código de rede, use `network_duel_test` e execute `online_game_test` com os argumentos descritos no relatório. O segundo exige dois processos.

### Podium 2.2

Comece pelo [relatório da versão](docs/podium-2.2.md). Ele reúne a auditoria, as medições de campo e as limitações. As notas da 2.1 abaixo descrevem a base anterior.

- No futebol de campo, `Tatica.start_match` inicia a memória de cada comissão. `Tatica.zera` reinicia só a posse. Para medir o portador e a reação da arquibancada, veja [IA e torcida](docs/ia-e-torcida.md).
- A trajetória continua em `TeamSport`. `FootballBlock` testa o caminho percorrido contra o corpo móvel. A leitura após desvio preserva o tempo de uma defesa já iniciada. A arrancada do receptor considera também o espaço à frente.
- O giro livre e o pé de apoio usam `Mover` e `Apoios`. Há [ensaios de giro, rosto e proporções](docs/movimento-atletas.md). A pose de cada esporte continua no sistema existente.
- Slalom gigante, super-G e descida livre usam o mesmo traçado procedural em `winter_line.gd`. O perfil de neve e as balizas precisam ser atualizados juntos na segunda descida.
- Para repetir a medição de 600 quadros, use [o diagnóstico de imagem](docs/diagnostico-imagem.md). Meça o jogo nativo antes de testar reconstrução. F3 mostra o custo durante a partida.

### Podium 2.1

O [guia da versão](docs/podium-2.1.md) lista o que entrou, as medidas e o que falta.

- `Conducao` é dona da bola no pé: entre os toques ela é um corpo solto (`m.data["leva"]`) e o corpo vai até ela. Não grude a bola no atleta em `_place_ball`.
- `Lugares` guarda quadras e lugares por família de esporte em `Save.d["opcoes"]["quadra"]` e `["local"]`. Quadra nova entra em `QUADRAS`, e `lugares_test` monta todas.
- Opção de partida nova vai para as páginas de `telas_partida.gd`, nunca para a pausa.
- Teste que mede mão ou pé na bola de longe precisa de `Athlete.lod = false`, porque a pose distante é calculada em ritmo menor.

### Podium 2.0

O [guia da versão](docs/podium-2.0.md) lista o que entrou.

- Tamanho de grupos e chaves, saída para o mata-mata, repescagem, fases, cotas e pontuação vêm de `data/regulamentos.json`. Cada edição guarda só o que muda em relação à anterior. No código: `Regulamento.r(modalidade, chave, padrão)`, `torneio(ev)`, `fases(ev)` e `cota(ev)`. Prova nova de confronto precisa de uma linha em `torneios`.
- `Recordes` responde pelos recordes mundial, dos Jogos e nacional. O esporte com restrição de vento sobrescreve `vale_recorde(i)`. Durante a prova, `ev["rm"]` e `ev["rj"]` são as marcas em vigor; `DB.rm` é o catálogo.
- `Cast` solta os corpos depois de montar e guarda poucos entre provas, conforme a memória do computador. `tools/desempenho.gd` mede.

### Podium 1.8.1

O [guia da versão](docs/podium-1.8.1.md) lista o que mudou, os arquivos de cada parte, os comandos de conferência e o que falta medir em placa de vídeo.

- `Reposicao` conduz a bola parada por etapas (buscar, levar, pôr, autorizar, cobrar). `ReposicaoCesta` faz o mesmo no basquete, com `alto()` para a bola ao alto. Esporte novo de bola deve passar por ela em vez de teleportar a bola.
- `MaoNaBola` e `MaoNoArremesso` ajustam a pose depois do movimento, no mesmo quadro. Mexeu na ordem de `_place_ball`: rode `volei_toque_test` e `basquete_etapas_test`.
- `Save.conhece_placa` só troca a qualidade na primeira vez ou quando a placa muda. A escolha feita em Opções fica.
- Na queda, `_settle` só age em quem está acordado (`awake`). Nocaute continua como caiu.

### Podium 1.8.0

O [guia da versão](docs/podium-1.8.md) lista o que mudou em corpos, uniformes, água, bolas, redes, esportes, cenários e transmissão, com os arquivos de cada parte e os comandos de conferência.

- `Rastro` lê a bola gravada no replay e mede o lance. `Corte` escolhe os planos fechados nas paradas. Nenhum dos dois altera a partida.
- `Vantagem.parou` é chamado em toda reposição do futebol: é ali que a vantagem pendente vira falta e o cartão adiado aparece.
- `Entorno.campo` e `Entorno.cidade` recebem o retângulo livre da prova e montam o resto em volta.
- `Reage` guarda os gestos de resposta ao lance. Cada esporte escolhe quando chamar; quem segura equipamento marca `a.held` para o gesto não soltar a peça.
- `Barcos` e `Veleiros` montam os cascos. A mão do remador é calculada a partir do arco do remo (`Moves.remo`), e a pá do caiaque segue as palmas (`lugar_do_remo`). Mudou medida de barco ou de remo: rode `pega_test`.
- `GestoJuiz` tem a pose de cada sinal. `PropsLutas.ref_frase` encadeia vários; o futebol usa os mesmos em `arbitragem.gd`.
- `morro.gdshader` não recebe a névoa da prova (`fog_disabled`) e calcula a própria bruma.
- `Jardim` prende folhas e flores ao mesmo `Build` da peça, pela superfície `Build.verde`.
- Placa de LED: quem anda de `a` para `b` em `Stage.boards` tem a disputa à direita; na ordem contrária, ela acende para a arquibancada e fica preta na transmissão. Tela com texto ao vivo é `PainelLed`; recado nas placas é `placas.mostra`.
- `Molde` guarda as escolhas de uniforme e `Kits.make` chama `forma` antes das medidas e `acaba` depois. `Garment.encosta` traz a peça até a pele de cada corpo: molde novo precisa passar por ele.
- `Percurso` monta as fases de uma prova, `Historico` decide as edições passadas e `VidaAtleta` guarda a carreira. A ficha só lê o que eles dizem.
- A gola, a cava e a barra da roupa e a borda das folhas usam `alpha_to_coverage`: só ficam lisas com MSAA ligado (qualidade Média para cima) ou com TAA.

### Podium 1.7.0

Consulte o [guia da versão](docs/podium-1.7.md) para reproduzir os duelos e as descidas, conferir os perfis de assistência e validar as medidas. A campanha atual conserva os 156 eventos de verão. Os quatro eventos de inverno ficam em Prova livre e Duelo local.

### Podium 1.6.0

O [guia de contato, gramado e transmissão](docs/podium-1.6.md) mostra como reproduzir os testes de bola, skate, uniformes e cabine.

- O toque dá impulso à bola. O goleiro usa a pose de mergulho no instante em que a bola passa pelo plano da defesa. O basquete integra o quique fora da mão.
- A grama de perto usa blocos de instâncias e lê os apoios. Camisa e calção acumulam terra separadamente até a próxima partida.
- O canal Cabine recebe duas vozes. A seleção de comentários depende das estatísticas e do tempo restante na transmissão. A abertura do 3×3 usa o centro da meia quadra.
- O teste de contato do skate mede as rodas e o solo. Para conferir a postura do atleta, rode também o teste de trancos e assista aos saltos.

### Podium 1.5.0

O [guia da versão](docs/podium-1.5.md) registra a relação com a main e as três integrações de trabalho experimental do Claude. A versão aparece na abertura e no F3.

- Tab depois da vinheta compara os fundamentos da prova entre o atleta e o adversário em foco. O cartão é alimentado pelos atributos da própria disputa.
- Nas provas de raquete e luta, confira a leitura de padrões com `reading_test`. Os testes `atributos_test`, `scouting_test`, `fisica_test` e `golfe_voo_test` também fazem parte da verificação automática.
- A superamostragem é opcional e requer Forward+. Para comparar os pisos, rode `surface_stability_test` com e sem `--super`.

### Podium 1.4.0

O [guia de planos, imagem e movimento](docs/podium-1.4.md) explica como comparar duas versões com a mesma câmera e interpretar os limites das medições.

- Durante a apresentação, passe pelas fichas com esquerda e direita. A preferência tática do adversário aparece junto de **Técnica**. As 33 famílias usam a identidade do rival na disputa ou na simulação das outras marcas.
- O jogo chama `Sport.advance` uma vez por quadro. A prova recebe `step` com o tempo subdividido. As etapas do pentatlo herdam o passo do evento principal.
- No resultado, Tab abre as estatísticas. Cima e baixo mudam de página e esquerda e direita percorrem os confrontos. A página de cada rodada conserva a escolha inicial e os dados daquela partida.
- Para reproduzir o novo diagnóstico de entrada e de postura, rode `frame_step_test`, `limb_path_test` e `rival_plan_test`. Imagem, anatomia e desempenho precisam de verificações separadas.

### Podium 1.3.0

O [guia de torneios e validação](docs/podium-1.3.md) cobre 18 provas com grupos opcionais, tempos regulamentares, sets, narração e testes. **Opções → Jogo** contém os dois seletores. A opção inicial mantém as partidas rápidas e a identidade visual atual.

- Futebol, futsal e areia compartilham a leitura do passe, a saída do goleiro e o domínio orientado em `football_read.gd`, `football_restart.gd` e `football_touch.gd`.
- O calendário fica em `scripts/core/tournament.gd`. Os outros placares usam um gerador independente. O painel de grupo reaparece na pausa com Tab.
- Os testes de renderização em Vulkan são separados dos testes de simulação sem tela. Verifique o monitor de tempos de quadro em uma GPU de destino antes de oferecer uma meta como desempenho medido.

### Podium 1.2.1

A [avaliação de continuidade](docs/continuidade-1.2.1.md) cobre a medição do quadril em todas as provas e os alertas de giro que ainda precisam de revisão. Para verificar as mudanças de ação, use `tools/continuidade.py` e os testes de pose e replay. Leia o campo de corte antes de tratar uma mudança de área como deslocamento durante a jogada.

### Podium 1.2

- A [avaliação técnica e artística](docs/avaliacao-1.2.md) registra a base de comparação, as medições de contato, as licenças e as metas de desempenho. Ícone, fontes, paleta e composição dos menus foram preservados.
- Conferir as transferências de peso a 30, 60 e 120 Hz com `weight_transfer_test`. O teste de skate desconta o deslocamento e a rotação do shape. Para rosto e cabelo, usar `face_shot`. Ao trocar de prova, verificar a liberação das malhas de tecido.
- `broadcast_test` cobre enquadramento e resolução adaptativa. `venue_detail_test --completo` verifica os setores das arenas e a câmera sobre trilhos. `frame_profile` mede quadros do jogo com imagem. F3 mostra os tempos durante a partida.
- `pad_test` verifica a navegação com as curvas do analógico. Conferir recordes e provas em 1024 × 576 com fonte a 130%. Na entrega de medalhas, a vinheta deve tocar uma única vez. Em `menu_shot --telas=cerimonia:6`, a câmera deve enquadrar rosto e medalha com nitidez independentemente da câmera da prova.
- `bash tools/exportar.sh` gera o pacote do Windows com créditos e SHA-256. A validação nativa em PC com placa de vídeo e controle físico continua necessária.

### Tênis e skate no nível de um jogo próprio

Branch `claude/project-thread-p3bgws`, a partir de `f910283`. O pedido foi animação, gráfico e fluxo muito melhores nos dois.

| O que | Onde | Como conferir |
| --- | --- | --- |
| **Raquete presa certo na mão** nos quatro esportes. `Gear.to_hand` apagava a pega e a raquete saía pelo antebraço: a bola passava a 70 cm das cordas. Agora é `a.hold(...)`; não use `to_hand` em raquete | `racket.gd` (`_arm`) | `raquete_test` |
| Golpes do tênis de corpo inteiro, com o tempo contado a partir da batida: direita, esquerda de duas mãos, cortadas, voleios, saque e smash. `Golpe.ajusta` leva o corpo e a mão até o ponto da bola | `anim/golpe.gd`, `sports/tenista.gd` | `raquete_test` (bola a 6 a 8 cm do centro das cordas, cabeça a 36 a 50 m/s); `cena_rapida --golpe=direita --t=-0.4,0,0.2` |
| Segurar o botão arma o golpe e soltar na hora bate; a nota (PERFEITO, BOM, CEDO, TARDE), a velocidade e o anel do tempo ficam em cima do jogador | `racket.gd` (`_rally_tenis`, `_serve_tenis`, `_nota`), `sports/placar_tenis.gd` | jogar |
| Estádio fechado, piso num plano só (linhas, desgaste e marcas da bola no shader) e câmera baixa atrás do jogador | `venue/quadra_central.gd`, `quadra_tenis.gdshader`, `letra_piso.gdshader` | foto |
| **Pista de skate por peças exatas**: caixa, rampa, escada, quarter, pirâmide e contorno. A mesma peça dá a altura, a normal e a malha, então o que se vê é o que se pisa. Peças se sobrepõem, vale a mais alta | `venue/pista.gd`, `pista.gdshader`, `skate.gd` (`_street`, `_park`, `_bmx`) | `park_moves_test` |
| Corpo do skate no referencial da tábua, com tempos e medidas das capturas 134_02, 05, 08 e 15 da CMU: remada, pop, giro com o pé chutando a borda, pega, trilho, empinada e pouso. Os pés ficam presos à madeira | `sports/skatista.gd` (`pose`, `tabua`) | `cena_rapida --ev=skate_rua_m --cam=perto --st=ar --anim` |
| Câmera de perseguição baixa, placar que mostra a sequência viva e equilíbrio em volta do corpo | `skate.gd` (`step`), `sports/placar_skate.gd` | foto |
| Soltar o direcional no ar assenta o giro na meia volta mais próxima; quem cai se levanta onde caiu | `skate.gd` (`_air`, `_levanta`) | `QUEDA=1.2` força uma queda |

`tools/cena_rapida.gd` tira fotos em sequência de qualquer prova e pode ficar aberto relendo os scripts (`--fica=/tmp/pedido`).
O `ritmo_test` conta um "teleporte" por saque do tênis: é a raiz do atleta indo para onde o corpo já estava; a bacia não salta
(o `raquete_test` mede). Desde a 1.8 a mesa, o badminton e o squash usam o mesmo corpo do tênis, com golpes próprios em `anim/golpe_leve.gd`
(`raquete_test --ev=mesa_m|badminton_m|squash`: bola a menos de 10 cm do centro da raquete). Falta: no skate, `switch` não tem remada.

### Futebol e basquete no nível de um jogo de cada um

Pedido da dona: melhorar muito os dois, com animação, gráfico e fluxo de jogo dedicado. Branch `claude/project-thread-dtbxpg`,
que parte da `main` em `f9102837`. Os outros esportes não mudam: o que era comum e foi mexido entrou desligado para eles.

| O que | Onde | Como conferir |
| --- | --- | --- |
| Gestos gravados da CMU no lugar da marionete: drible (44 trechos), guarda (18), arremesso, suspensão, lance livre, bandeja, giro e passes de basquete, passe e chute de futebol. A enterrada usa a passada e o salto da bandeja, com os braços desenhados | `tools/content/gerar_jogo.py` grava `quique`, `guarda`, `lances` e `lances_futebol` em `assets/animacoes`; tocam em `scripts/anim/lance.gd` e `steps.gd` | `lance_shot`, `gesto_shot` |
| A bola fica na palma e acompanha a mão no quique | `basket.gd` (`_place_ball`), `Mover` | `jogada_shot`, `drible_dbg` |
| O pé encontra a bola: o trajeto do corpo é ajustado para o contato, a cobrança tem corrida, a condução adianta a bola no tempo da passada e o domínio estica a perna e amortece | `scripts/sports/pe_na_bola.gd` | `bola_shot --j=passe,chute,falta,conducao,dominio` |
| Basquete: ataque armado com corta-luz, cantos ocupados e corte | `tatica_basquete.gd` | `fluxo_test --ev=basq_m`, `court_read_test` |
| Futebol: lateral que passa, área que se enche, enfiada, cruzamento e bola que gira. Posse média de 7 para 9 s, de 2 para 2,6 passes | `tatica.gd` (`_no_ataque`, `_conduz_ataque`), `team.gd` (`_sobe_ataque`) | `fluxo_test --ev=fut_m` |
| Quadra com verniz que reflete, símbolo no centro, plateia na penumbra | `scripts/venue/quadra_basquete.gd`, `floor.gdshader` (`verniz`) | `play_test --ev=basq_m --fotos=8` |
| Estádio: gramado, linhas calculadas por pixel, placas de LED, rede em caixa, e o horário sorteado por torneio (`"hora": "sorteio"`) | `scripts/venue/campo_futebol.gd`, `linha_campo.gdshader` | `play_test --ev=fut_m --fotos=14 --hora=noite` |
| Placares de transmissão, fichas, radar, medidor do arremesso e força do chute | `scripts/ui/placar_tv.gd` | as mesmas fotos |

Medidas (semente 1, 40 s): trancos do basquete de 41 para 21 por minuto e deslize do pé de 0,21 para 0,16 m/s; no futebol o pior
tranco caiu de 106 para 75 rad/s e o deslize de 0,15 para 0,10 m/s, mas a contagem de trancos subiu de 16 para 20 por minuto. Braço dentro do corpo no futebol: de 0,69% para 0,33%.

No 3x3 a jogada armada só valia depois da linha do arco, então o time quase não rodava a bola: agora vale desde a saída do arco e
o ataque armado passou de 37% para cerca de 70% do tempo.

**Falta.** Cabeceio e defesa do goleiro continuam como estavam. Quadros por segundo com placa de
vídeo não foram medidos: aqui só há vídeo por software.

### Rumo ao fotorrealismo: imagem, corpos, aparência, entradas e finais

A décima segunda etapa parte de `9c72df25` (o PR #302 já na `main`), na branch `claude/magical-carson-pkay43`. O dono pediu
para trocar o estilizado pelo **mais perto possível do real** e listou: animação e naturalidade, jogabilidade, gráfico do
jogo e dos atletas, entrada, intervalo e final, transmissão, proporções, aparência por etnia, corpos sem membro atravessado,
mais interações e tempos de jogo equilibrados.

| O que | Onde | Como conferir |
| --- | --- | --- |
| Desfoque de movimento com exposição fixa em segundos (o replay lento sai nítido). Opção em Imagem, da qualidade Alta para cima | `cine/borrao.gd`, `assets/shaders/borrao.glsl`, ligado em `Stage.sky` | `play_test --borrao=0..2` |
| Lente de TV na passagem final: grão, halo quente, aberração leve, verde menos vivo | `broadcast.gdshader` | qualquer foto de `play_test` |
| Refletor do ginásio mira a quadra e a arquibancada fica na penumbra | `salao.gdshaderinc`, global `quadra_luz` (`Lights._rig`) | `play_test --ev=basq_m --fotos=8` |
| Campos, gols, áreas e raias nas medidas oficiais. O futebol estava a 80% com o gol em tamanho real | `TeamSport.CFG`, `Rugby.RULES`, `esportes.json` | `quadras_test` |
| Mão masculina no tamanho real | `MhBase.fit_limbs` | `antropo` |
| Ombros no lugar: a captura vinha com a clavícula 18° a 32° acima do natural com o braço solto, com picos de 55°. Era o que mais deixava o corpo esquisito | `Athlete._ombros` | `ombro_test` |
| O pé em balanço passa acima do chão em vez de patinar: o deslize médio do apoio caiu de 0,6 a 1,6 m/s para 0,15 a 0,4 | `Athlete._plant` (`_passa`) | `corpo_test` |
| Musculatura: 16 ventres do braço, 15 da perna e 12 do tronco desenhados pela anatomia, mais veias. **Em repouso é quase liso** (o dono achou o relevo excessivo): a malha leva 40% do alvo `musculos/*` e o mapa de relevo 18%; o resto só aparece onde `tensa` sobe | `tools/content/gerar_musculos.py`, `musculos.png`, `athlete_skin.gdshader` (`marca`), `MhBase.definition` | `musculo_shot` (foto) |
| Contração por músculo: lugar no osso e lado próprios, encurta, engrossa e anda para a origem; liga em 40 ms e solta em 120. Coxa e panturrilha balançam no impacto (mola de 10 Hz, até 7 mm) | `athlete.gdshaderinc` (`musculo`, `balanca`), `AthleteBody.flex`, `Athlete._limb_motion` | `contracao_shot` (tira em movimento) |
| Camada de acabamento em toda animação: pulso e dedos com peso, cabeça estável na corrida (90 para 34 graus/s no tiro), respiração no peito, braço livre sem salto. 40 µs por atleta | `scripts/anim/acabamento.gd` | `acabamento_test`, `tranco_test` |
| Mão que troca de alvo na jogada parte de onde estava (o alvo pulava 0,5 a 1,1 m em um quadro no basquete): trancos de 74 para 48 por minuto | `Athlete._mao_continua` | `tranco_test --quem=1` lista cada tranco |
| Reações com o corpo todo: peso numa perna, quadril, torção, ponta do pé. Antes só os braços mudavam | `Athlete._emote` | `emote_shot` (foto) |
| Suor como água: gota transparente de 0,3 a 1 mm em bandos, primeiro na testa, têmpora e buço, brilho picotado; rubor leve no rosto todo; poros; olho claro menos saturado | `athlete_skin.gdshader`, `eye.gdshader` | `face_shot --suor=0.95 --esforco=0.8` |
| Braço acima da cabeça: o deltoide se junta e o dorsal abre da costela ao braço. `carga.x/y` vai até 2 (de 1 a 2 é acima do ombro) | `athlete.gdshaderinc` (`alto`), `AthleteBody.flex` | `musculo_shot --emo=bracos` |
| Cabelo fio a fio: cada fio nasce e termina no seu ponto e cobre só parte do pixel (`alpha_to_coverage`, precisa de MSAA: com TAA ou FSR 2 a borda fica dura). Cortes curtos com fitas de 3 a 5 mm | `fios.gdshader`, `barba.gdshader`, `gerar_cabelo.py` | `face_shot` (foto) |
| Cabelo preso sem falha no meio da testa: os fios se abriam para os lados e deixavam 12% (rabo) e 17% (trança) do couro da frente à mostra; agora sobem antes de ir ao elástico (menos de 2%). Coque sem furo | `gerar_cabelo.py` (`preso`, `coque`) | `cabelos_test` |
| Torcida com roupa de rua e olho que vira sombra de longe; cadeira azul no lugar da roxa | `crowd.gdshader` (`roupa`), `Stage._mute` | `play_test --perto=2.6` |
| Braço e mão não atravessam tronco nem coxa. Entra e sai aos poucos, sem tranco | `anim/volume.gd`, `Athlete._desvia` | `corpo_test` (`--sem` compara) |
| Pele, cabelo, corte, barba, olhos e sardas saem juntos, da mesma origem | `core/looks.gd` | `face_shot --paises=...` |
| **Cabeça tática** dos coletivos (futebol, futsal, areia, hóquei, handebol, polo, lacrosse, basquete, 3x3): contra-ataque, armação e ataque; quem tem a bola pesa chute, passe, drible e segurar; a defesa contém antes do bote. O robô usa a mesma cabeça pelos botões. Perfil de cada esporte em `PERFIL` | `scripts/sports/tatica.gd`, `team.gd`, `basket.gd` (`_espaco`) | `fluxo_test` |
| Rúgbi com chute de saída, linhas fundas, ruck de duração variável com dois protegendo e passe antes do contato (antes: 3 passes em 150 s) | `rugby.gd` (`_joga`, `_ruck`) | `fluxo_test --ev=rug_m` |
| Lutas em ondas: estuda, troca, sai. Queda no boxe voltou a ser rara. Esgrima mede distância antes de atacar | `fight.gd` (`_fase`), `fencing.gd` (`prep`, `_volta`) | `ritmo_test` |
| Raquetes: entre pontos o atleta freia, caminha e se posiciona (antes congelava e reaparecia); arrancada 30 para 17 m/s² | `racket.gd` (`_lugares`, `_caminha`) | `ritmo_test` |
| Judô e luta: depois do matte quem caiu se levanta, os dois voltam às marcas e fazem nova pegada | `grapple.gd` (`_separa`, `_volta`), `Athlete.muda_base`, `Athlete.ergue` | `ossos_test --ev=judo_m` |
| **Jogo de pernas**: pé preso ao chão, passo que começa pelo pé do lado para onde se vai, troca de peso e saltito. Corrige a guarda do boxe, que vinha com a mão esquerda e o pé direito à frente | `scripts/anim/pernas.gd`, em lutas, esgrima e raquetes | `tranco_test --quem=pernas` |
| Vôlei: o sacador chega ao fundo, se vira, lança e corre três passos antes de saltar | `volley.gd` (`_serve`, `serve_w`) | `ossos_test --ev=volei_m --fase=saque` |
| Dificuldade medida com dois robôs: o que pensa com a `Tatica` e o ingênuo (`--novato`), que corre para o gol e passa quando aperta. No handebol, lacrosse e esgrima os rivais foram ajustados por essa medida | `team.gd` (`novato`), `tatica.gd` (`fome`) | `play_test --novato`, `fluxo_test` (perdas por lado) |
| Ver movimento sem placa de vídeo: grava os ossos sem tela e desenha bonecos. 6 s por sequência | `tools/ossos_test.gd`, `tools/content/ossos.py` | o cabeçalho dos dois |
| Longe da bola o atleta fica em pé, pede passe, orienta, reclama, enxuga o suor. Gestos a dois: toque de mãos, mão no ombro, ajuda a levantar | `anim/vida.gd`, `anim/interacao.gd`, `Mover.solto` e `Mover.par` | `tranco_test` |
| Entrada: times caminham, formam a fila e a escalação aparece; nas raias, um nome por vez. Duelos têm ficha comparada | `cine/entrada.gd`, `Vinheta._entrada`, `_ficha` | `cine_shot --so=abre --t=3.6,8` |
| Fim: roda abraçada, aperto de mão na rede, reverência no judô, abraço no ringue, rivais que cumprimentam | `cine/festa.gd` | `festa_shot --ev=tenis_m,basq_m --t=1.4,5` |
| Intervalo começa pelos dois melhores lances | `Diretor.melhores` | `interval_test` |
| Cartões ao vivo: autor do gol e velocidade do chute, sequência de pontos, números, saque mais rápido, km/h na pista | `cine/grafismo.gd` (`Sport.arte`) | jogar com a transmissão ligada |
| Futebol e hóquei: desmarque para onde o passe chega, cobertura atrás do bote, ritmo dosado | `TeamSport._desmarque`, `_ritmo` | `DBG=1 provas.sh` |

Gestos novos em `Athlete._emote`: `pede`, `aponta`, `reclama`, `enxuga`. `run.sh --foto` agora usa `--fixed-fps 60`: sem isso o
relógio dos shaders anda um segundo por quadro e o desfoque sai errado.

Medidas de `corpo_test` (corpos com braço ou mão mais de 1,8 cm dentro da pele, 14 s, semente 1): 100 m de 6,5% para 0;
solo de 75% para 0; basquete de 1,55% para 0,24%; futebol de 0,88% para 0,11%. Trancos por minuto iguais aos de antes.

**Tempos.** Partida de 2 a 3 minutos e torneio de até uns 6, na duração Normal. Futebol 155 s, hóquei 138 e rúgbi 122 de bola
rolando, porque o campo cresceu; flag 70; menos espera entre pontos no vôlei; barra e paralelas com seis elementos em vez de
quatro. Mais longas de propósito: pentatlo (9 min) e beisebol (7). A abertura dura de 9 a 13 s e o final de 5 a 7, e os dois podem ser pulados.

`pad_test` já falhava em 10 verificações de menu antes desta etapa (não faz parte do `ci.sh`): o roteiro dele não acompanhou
os menus novos.

**Falta desta etapa:** medir em placa de vídeo real (o desfoque pede vetores de movimento, o que redesenha a torcida);
as pernas ainda se cruzam em até 1,2% dos quadros (antes, até 4%); iluminação global em tempo real continua fora; rosto muito de perto ainda
denuncia o modelo.

### Movimento com bola e equipamentos

- A fase dos braços em curvas, deslocamentos defensivos e freadas vem
  da oposição dos joelhos. A mão ocupada e o alvo técnico têm prioridade.
  Nos saltos livres, o pé de arranque recolhe e a ponta baixa na subida.
  O teste de esforço também confere a soltura dos implementos de campo.
- No futebol, futsal e praia, indique para a frente sem corrida e use
  Shift ou LB para a pedalada. `FootballMotion` ajusta o pé de apoio,
  o contato do passe e o chute de acordo com o lado dominante. No basquete,
  a coleta para o arremesso tem elevação própria. No drible, a velocidade
  e a altura governam a parábola de cada quique.
- No skate, o tornozelo posiciona o pé sobre o shape. No ciclismo,
  `rider_pose.gd` apoia o antepé no centro do pedal e as mãos no guidão.
  `park_moves_test` compara quadros da remada, pousos e os apoios de
  quatro bicicletas. No BMX, os pedais voltam à horizontal em voo.

### Corrida, tecidos e acessórios

A décima primeira etapa parte de `b3f2e268`. Confira as passadas em
`effort_test`, os diálogos em `volley_motion_test` e o editor em
`revanche_test`. Antes de testar o judogi, execute `bash tools/chk.sh`
para importar o compute shader atualizado.

- A troca de velocidade preserva a fase das passadas. A flexão dos
  cotovelos e o deslocamento das clavículas mudam com a velocidade e o
  porte. Os movimentos são ajustados no esqueleto existente.
- O avesso na barra do judogi recebe 222 vértices por modelo. A folga é
  medida na região de apoio sobre a calça. Nos calções, a barra reage ao
  movimento e o tecido seco reflete menos luz. Vale conferir as dobras em
  flexão extrema e a manga com ambas as mãos, pois a colisão é aproximada.
- O contraforte do calçado segue a forma de cada retropé. A fita de puxar
  usa os pesos do calcanhar nas versões de corrida de fundo, treino e
  quadra. As extremidades ganham subdivisão na qualidade Alta. Esmalte
  e piercing ficam na aba Detalhes. A joia é ocultada nas provas de contato.
- A marcha remove areia solta conforme a velocidade, o suor e a água.
  O teste mede a retenção seca e úmida, a posição dos grãos ao se
  desprenderem e a ausência de perda em repouso.
- `Duel.exchange` usa a proximidade dos atletas nas pausas de vôlei,
  esportes de gol e basquete. São duas falas com articulação dos lábios
  e texto, sem gravação. O retorno à partida cancela a réplica. A narração
  legendada tem prioridade. As falas não consomem a sequência aleatória
  da simulação.

Referências de construção e movimento consultadas nesta etapa

- [IJF, fabricação de judogi, março de 2026, pp. 6–9](https://www.ijf.org/ijf/documents/3)
- [ASICS, anatomia de um tênis de corrida](https://www.asics.com/us/en-us/blog/anatomy-of-a-running-shoe/)
- [RunRepeat, corte e medições de um tênis de corrida](https://runrepeat.com/nike-pegasus-41)
- [Movimento escapular](https://pmc.ncbi.nlm.nih.gov/articles/PMC4899390/) e
  [estabilidade do tronco](https://pmc.ncbi.nlm.nih.gov/articles/PMC11929735/)

### Futsal, futebol de areia, vôlei e contato

A décima etapa parte de `3e27be1e`. Em Prova livre, há quatro novas opções
com cinco jogadores por lado. No futsal, faça a croqueta com dois toques de
Shift em até 280 ms. Na praia, teste um lançamento com Q. A areia amortece
o quique e freia a condução. Confira os tempos, a área e a reposição de cada
modalidade em `five_a_side.gd`, `team.gd` e nas regras do menu.

- Em Opções → Jogo, a resposta Progressiva dos analógicos dá mais precisão no
  centro. Linear preserva o perfil anterior e Rápida antecipa a arrancada.
  V ou clique no analógico direito percorre oito vistas. As duas novas são
  Lateral baixa e Panorâmica. `indoor_test` também testa a inversa que o
  controle simulado usa e a prioridade das câmeras de mira.
- Nos dois vôlei, mire com um gesto curto no analógico direito sem largar
  a corrida. No fácil, segure A para receber. Veja em `volley_motion_test`
  a escolha do defensor, o voo, as assistências, o contato e a recuperação.
  A rotação do pé tem limites locais durante a extensão do peixinho.
- `Sand` forma sulcos e cristas nas quedas e nos apoios. O material solto
  escorre para a célula vizinha mais baixa. O hipismo usa os quatro cascos.
  No golfe, cada bunker tem seu próprio mapa sobre a encosta. As trajetórias
  previstas não alteram o relevo. `sand_rope_test` mede também a conservação
  de volume durante o assentamento. As praias distantes são cenográficas.
- `joint_limit_test` cobre os limites dos membros e os contatos de luta.
  A projeção do judogi acompanha cintura, peito e quadril. As mãos puxam
  a manga e a lapela por duas âncoras. `cloth.gd` e `cloth.glsl` trocam
  112 bytes de constantes. Ainda pode haver interseção de dedos nas dobras
  em planos fechados. No boxe, confira guarda e contato com a luva nova.
- Há 15 tatuagens e cinco ajustes de pelos na aba Detalhes, além de novos
  tons de cabelo, barba, sardas, turbantes e cortes de competição. Confira
  os ilhoses, a costura das meias e as unhas em câmera próxima.
- Em Imagem → Estabilidade 3D, o renderizador oferece TAA e FSR 2 conforme
  o dispositivo. Não há DLSS nesta compilação. A faixa instrumental original
  `giro.ogg` acompanha o solo feminino. Os efeitos de compressão no tablado
  e no tatame respondem ao contato das mãos, dos pés e do tronco.

### Reposição, areia e controle do replay

A nona etapa parte de `6abb1721`. Para reproduzir a defesa no futebol,
chame o goleiro com Z. Com a bola nas mãos, indique um colega e aperte
Espaço para rolar ou Q para lançar. A reposição automática sai após cinco
segundos. Na ponta, Q procura um alvo dentro da área. Toque C duas vezes
em até 320 ms com direção para adiantar a bola. Sem a bola, Q cerca o
adversário e C + Q chama um segundo marcador com custo de fôlego.

- `Keeper` decide entre interceptar, encaixar e espalmar conforme o
  alcance, a direção da bola e o piso molhado. Os polos de flexão guiam
  joelhos e cotovelos na reposição. `stance_test` acompanha a separação
  dos joelhos e a velocidade dos punhos em duas alturas de atleta.
- No replay, E pausa, esquerda e direita percorrem a gravação, C pausa
  no lance e Z volta ao começo do plano. V muda a câmera, Q muda o ritmo.
  `Replay` copia os pontos das redes em movimento e das cordas do ringue.
  `replay_control_test` verifica o retorno ao jogo. As partículas, o relevo
  da areia e as simulações locais de cabelo, tecido e cadarço não têm
  histórico por vértice.
- `Sand` recebe a pisada e o pouso. `SandSpray` projeta os grãos.
  `sand_rope_test` testa a areia, a propagação na rede de vôlei e a
  resposta das cordas a 30, 60 e 120 Hz. As figuras em primeiro plano
  têm cadarços com inércia, meias com trama, dentes e unhas individuais.
- Em Opções → Imagem → Perfil de cor, Alta ou superior permite escolher
  o acabamento depois de AgX. A saída é SDR. O céu usa a posição da câmera,
  a água usa profundidade e refração e as placas exibem marcas fictícias
  dos dois lados. Confira a pena da flecha, os encaixes e as empunhaduras
  de perto com a câmera de mira.

### Chuva, contato e equipamento

A oitava etapa parte de `1618b724`. Em Opções → Jogo → Clima em campo, force
o tempo seco, a garoa ou a chuva forte. Em Por partida, o teste `play_test`
usa `--sd=1` para seco, `--sd=2` para garoa e `--sd=6` para chuva forte.

- `FieldWeather` escolhe o tempo independentemente da IA para futebol, hóquei,
  rúgbi, flag e lacrosse. A névoa volumétrica e a amostragem de nuvens por
  camadas entram na chuva a partir de Alta. Os primeiros setores da torcida
  se protegem e aplaudem quando o lance se aproxima. Uma única malha instanciada
  gera as gotas. O modo de movimento reduzido atenua os rastros.
- No futebol, o corte e o clima determinam a resistência ao rolamento e a
  restituição. Garoa acelera a bola no chão, saturação freia. A chuva reduz
  a tração no arranque e prolonga o carrinho. O passe compensa o atrito.
  O cobrador recebe a bola de fora do campo antes do lateral. A altura do
  atacante determina o alcance e o tempo do contato de cabeça.
- Com a bola e sem recuar, C + Shift faz o elástico ou a troca por trás das
  costas. O basquete sincroniza quique, mão e direção de saída. Uma disputa
  pode resultar em troca de olhares ou empurrão, conforme a personalidade e o
  impacto. O empurrão substitui o choque entre os jogadores de pé.
- `HandPose` articula as falanges. O replay compacto guarda as duas mãos em
  oito bytes por atleta por quadro. O antepé acompanha o apoio. Ao rever o
  lance, as gotas na pele seguem o relógio da gravação. A nona etapa também grava a
  umidade do tecido, o suor e a areia do atleta.
- Tecido, calçados, cabelo, barba, olhos e pele reagem à umidade. Preserve o
  alinhamento entre `cloth.gd` e `cloth.glsl` ao alterar os 80 bytes dos
  parâmetros de simulação. A marca fictícia Vora aparece nas bolas e o
  estêncil nas cordas de tênis, squash e badminton. Os sons de esforço
  têm quatro variações em cada registro, com intensidade, posição e pausa.
- `weather_test` verifica clima, passes de 12 m, quique, cabeceios, troca
  de mão e áudio. `anatomy_test` cobre mãos, pés e retorno do replay.
  `surface_test --out=/tmp/textura` também fotografa três raquetes em modo gráfico.

### Movimentos, contato e escolhas na partida

A sétima etapa parte de `fc459efe`. Consulte os comandos em `tools/LEIA-ME-windows.txt`
ou abra o treino da modalidade. O perfil de controle do futebol difere do basquete.

- Futebol, basquete e 3x3 aceitam o pedido de devolução até 310 ms antes da recepção,
  a menos de 5 m da bola. O desvio desfaz o pedido. Mire para redirecionar o passe.
  Em `TeamSport`, a avaliação das opções usa a posição projetada do companheiro.
  O goleiro adiantado favorece a cobertura. Há arremesso de arco alto em `Basket`
  e um cálculo do passe com quique que usa a trajetória do próprio jogo.
- `Grass.MOWING` oferece seis tipos de gramado e uma seleção pela semente da partida.
  No futebol, altura, arrasto e quique mudam juntos. Os demais esportes que usam
  o gramado compartilham as variações visuais. O feltro da bola de tênis tem
  geometria própria para as câmeras próximas. O aro prende 12 painéis com bordas
  compartilhadas. Cada painel afasta os nós do volume da bola.
- `SkateRun` inclui dez movimentos avançados para street e park. O atleta solta
  e recolhe os pés, troca de base após uma meia-volta e amortece a recepção.
  A base do skate é lateral. Com 82 graus de giro no quadril, o pé direito está
  junto ao bico (+Z). Confira os dois joelhos sempre que alterar os polos.
- `Mover` e `Athlete` absorvem o impulso segundo a direção e a altura do contato.
  A recuperação parte da pose da queda. O movimento secundário do tronco e da
  bacia acompanha pele e roupa e leva a compressão da peça em conta.
  É uma aproximação. Ainda pode haver deslizamento e sobreposição em poses extremas.
- O editor tem 38 cortes, 26 cores de base e 12 opções de mechas. Há movimento
  independente de duas mechas, capacete de BMX, quatro conjuntos para skate e BMX,
  lapela de judô, gola de taekwondo e pontas de faixa articuladas.
- A reação da torcida usa a posição do lance e a defasagem por setor no shader.
  Nos planos de dupla, a câmera transfere a atenção para quem responde. A troca
  de olhares e sorrisos na apresentação depende dos perfis e da idade dos dois.
- `play_options_test` verifica devoluções, desvios, quique e gramado.
  `park_moves_test` testa as dez manobras e o 180 em rampa a 30, 60 e 120 Hz.
  `surface_test` mede cinco bolas. Para fotos, rode por exemplo
  `bash tools/run.sh --foto surface_test --out=/tmp/bola`. A mesma sintaxe vale
  para `net_detail_test` e `park_moves_test`.

### Arena, primeira pessoa e perfis individuais

A sexta etapa parte de `8da47ca7`. No jogo, V ou um clique no analógico direito alterna
seis câmeras. A primeira pessoa usa os olhos do atleta ativo. O futebol abre o campo
de visão ao conduzir e simplifica o placar. Cenas dirigidas e miras de precisão conservam
a lente própria. As opções de estabilização e destaque da bola são independentes.

- `TeamSport` calcula a trajetória de condução, escolhe o pé pela posição da bola e
  ajusta o tornozelo na passada. Após a pose, aproxima a representação da bola da
  chuteira em até 17,5 cm. A correção visual preserva a posição usada por regras e IA.
- `Physique.fitness` distribui seis modificadores em torno de 1, com desvio máximo de 4%.
  Alcance, aceleração, potência, agilidade, equilíbrio e resistência variam conforme as
  medidas. As rotinas de movimento e algumas ações específicas leem esses valores.
  Em dez categorias com limite de peso, `Physique.weigh_in` ajusta o volume e a
  estatura durante a geração. O cálculo de massa usa a anatomia resultante. As medidas
  salvas pelo jogador prevalecem e podem ficar fora da categoria. O teste de proporções
  compara os pesos do elenco com os limites do catálogo.
  O editor tem doze abas. Confira Corpo, Detalhes, Expressão e Variações ao testar
  um perfil salvo. Há repertórios de nomes para 66 delegações e variações de rosto,
  gestos e traços dentro de cada delegação.
- `NetRope` usa fios tubulares perto da câmera. Os nós vêm da mesma simulação da
  rede distante. `Perimeter` fecha os fundos dos estádios e acrescenta equipamento
  à beira da quadra e nos parques. `AthleteShot` escolhe o material ou a troca de
  olhares na entrada e acompanha a reação na vitória quando há um plano disponível.
- Pele e tecido reagem à umidade e à flexão. O jogador pode ajustar a folga da roupa
  de 0 a 6 mm. Confira as axilas, a virilha e o cós em poses extremas. Os limites
  da simulação ainda permitem interseções. Para usar os PNGs pessoais da seleção
  consulte `tools/UNIFORMES-WINDOWS.txt`. As estampas distribuídas são fictícias.
- O som da arena combina novos ambientes externos e internos, a explosão da torcida e
  dez avisos de alto-falante em português brasileiro. Os avisos gerados no Sound têm
  transcrição em `data/comentarios.json`. A opção Chamadas da arena controla a locução local.
- A verificação automática inclui `portrait_test`, `effort_test`, `athlete_shot_test`,
  `arena_audio_test`, `net_detail_test` e `control_contact_test`. Para fotos dos dois últimos, use por exemplo
  `bash tools/run.sh --foto control_contact_test --out=/tmp/toque`. Em `play_test`,
  `--cam=4` ativa primeira pessoa e `--cam=5` ativa a vista tática.

### Rivalidade, equipamento e controle

A quinta etapa parte de `de177044`. A Rivalidade em Prova livre compara a classificação da prova
inteira com a do mesmo adversário. É preciso vencer duas vezes na mesma série. Empates deixam
o placar intacto. O rival recebe até 0,045 de força adicional quando está atrás. Ao repetir a rodada
o elenco é preservado e a simulação recebe uma nova semente. `Save.d["series"]` conta séries vencidas
por prova. As outras opções de revanche preservam o sorteio original.

- `Physique` escolhe altura e preparo pelo id da prova e pela modalidade. A aba Detalhes permite
  editar os extensores, os glúteos e dez tatuagens. Ao carregar fichas antigas o editor completa
  só os campos que faltam. A roupa usa marcas fictícias originais e o cabelo responde à aceleração.
  Na qualidade Baixa o cabelo é rígido. Os uniformes usam o programa de computação `cloth.glsl`.
  Reimporte o projeto ao alterar o tamanho dos parâmetros desse programa.
- `Ctl.button` mostra os comandos por esporte nos controles de fábrica e prioriza remapeamentos
  pessoais. Um toque da alavanca direita pede recentralização antes do próximo gesto. As defesas
  de boxe e taekwondo ganham uma janela de resposta no impacto. A lateral de campo e quadra
  recebe treinadores com o kit `tecnico`. Em campo eles ficam depois do time na lista do elenco
  e fora da formação tática. No basquete os árbitros continuam no fim de `ath`.
- Em futebol e basquete, `_cut` usa a direção e a inércia. O lado da saída influencia o desarme.
  A visão do goleiro considera a posição dos defensores. Em raquetes e vôlei os rivais reagem
  às repetições. Skate e BMX livre têm bônus por linha e recepção. BMX de corrida e mountain bike
  simulam vácuo e correção da inclinação no ar. `EventReport` reúne os números dessas provas.
- `RacePace` orienta a disputa de posição, o vácuo na estrada e a reserva para cada trecho do triatlo.
  A natação ajusta a braçada, a marola das raias vizinhas e a impulsão na parede. Use
  `NADO=queima bash tools/run.sh play_test --ev=50livre --tv` para verificar também o aviso sonoro.
  Ao conferir a bicicleta, observe as rodas e a transmissão. No skate, olhe o shape por baixo
  e a fixação dos eixos em `bash tools/run.sh --foto equipment_test --out=/tmp/itens`.
- Verifique `tactics_test`, `court_read_test`, `face_motion_test`, `cabelo_test` e os testes gerais
  de `tools/ci.sh`. Fotos adicionais com `bash tools/run.sh --foto menu_shot --telas=rivalidade:fut_m,editor:6:0:tatuagem`.

### Da abertura à zona mista

A quarta etapa parte de `d369918c`. A entrada alterna entre arena, atleta e adversário. Se alguém
ainda não entrou em cena, a ficha aparece no plano geral. Na reprise, V alterna entre o plano
da direção e a câmera que foi ao ar. Q compara o tempo real e a câmera lenta. A trilha de câmera
em `Replay.original` preserva cortes secos. O jogo oferece a entrevista no resultado com Q. As três
respostas vêm do perfil, da técnica e do resultado. As respostas aparecem em texto com reação facial.

- Futebol, basquete, handebol, rúgbi, hóquei, lacrosse e polo aquático têm intervalo com estatísticas,
  alternância de equipe e ajuste de plano. O robô segue sem esperar. O lançamento de futebol e hóquei
  limita a altura e a velocidade conforme a distância. O teste cobre a bola alta em `hoq_f`, semente 2.
- `Footwear` acompanha o apoio do pé. Confira as travas e a flexão da placa. `Gear` distingue armação,
  encordoamento, grip, penas da peteca e perfis de tacos. Os modelos de perto têm detalhe adicional.
- `tools/ci.sh` acrescenta testes de intervalo, entrevista e equipamento. Para conferir os sete jogos,
  use `bash tools/run.sh interval_test --ev=fut_m,basq_f,hand_m,hoq_f,lax_m,polo_f,rug_m`.

### Editor, transmissão e física

A terceira etapa parte de `09370959`. A escalação continua fictícia. O visual é 3D estilizado.

- **Meus atletas** mantém três vagas por categoria no arquivo de jogo. `AthleteEditor` trabalha em uma
  cópia do atleta e só grava ao salvar. `PlayerLooks` aplica o perfil ativo ao jogador antes de montar
  a prova. País, adversários, força e sorteio continuam a cargo da competição. Os equipamentos do editor
  servem à prévia. O caimento é salvo. Atalhos em `tools/LEIA-ME-windows.txt`.
- `Person` separa o sorteio do retrato do sorteio competitivo. `FineHead`, `HairCards` e os materiais
  usam esse retrato para os traços, a raiz, a ondulação e a barba. `AthleteStory` combina episódios,
  técnica e falas pelo perfil e pela prova. Pode haver trechos em comum entre atletas.
- `Garment`, `Kits` e o material do uniforme usam a mesma folga. `Footwear` monta a sola, o cabedal
  e as travas sobre os ossos do pé. A postura de guarda varia por esporte. A transição de animação
  limita os trancos nos punhos. Confira cotovelos e joelhos em mudanças de direção e em câmera lenta.
- `Keeper` verifica o contato do corpo e das luvas com a bola. No futebol o botão Y antecipa a saída
  do goleiro e R + A toca em profundidade. As colisões com o aro usam subpassos. O local de impacto
  e o movimento da bola alimentam a resposta das redes de gol, cesta e quadra.
- Na câmera de TV, `TvCam.broadcast` acompanha a jogada pela lateral. Ao alterar o enquadramento,
  confira também a direção do controle, a finalização e o radar. O material de pós-processamento
  `broadcast.gdshader` atua antes do placar a partir da qualidade Alta.
- `LiveCommentary` acompanha a prova e escolhe uma frase quando há espaço na locução. Os 101 trechos
  gravados com voz sintética no Sound ficam em `assets/sons/voz/lance_*.ogg`. As chaves de
  `data/comentarios.json` são os nomes dos arquivos sem extensão. Preserve essas gravações ao
  gerar novamente os anúncios da arena com o Kokoro.
- `EventReport` guarda os números por fase em cada confronto. No resultado, abra **Estatísticas**
  com Tab e mude a partida com esquerda e direita. Os indicadores variam conforme a modalidade.
- `tools/ci.sh` inclui as verificações de postura, fichas e bola. `tools/provas.sh` passa `--tv`
  para conferir a locução, os dados de resultado e a presença da bola no campo de visão lateral.
  Para inspecionar o editor, use `bash tools/run.sh --foto menu_shot --telas=editor:4:1,atletas:historia:0`.
  Para a simulação dos penteados, use `bash tools/run.sh cabelo_test`.

### Atletas, uniformes e planos de prova

Esta segunda etapa de `codex/podium-jogabilidade` parte da primeira revisão (`1d5a51e0`).
Todos os atletas são fictícios.

- O elenco novo tem entre 18 e 39 anos. `Person._build` usa um sorteio independente para o porte.
  `AthleteBody._shape` aplica as proporções ao corpo, às juntas e ao molde do uniforme. Os colegas
  compartilham a modalidade do capitão. Cada um tem seu próprio porte, sem alterar a força.
- `FineHead`, `FaceRig` e os materiais de pele, olhos e cabelo cuidam da geometria e das expressões.
  `Portrait` acompanha a cabeça e controla as luzes do retrato. Há oito perfis com rituais, falas escritas
  e reações. A luz principal do retrato projeta sombra a partir da qualidade Alta.
- Os cortes de `Kits.Cut` correspondem às constantes de `athlete_kit.gdshader`. Confira o mapeamento ao
  alterar a lista. A simulação usa o molde do corpo, a folga da peça e os parâmetros do tecido. Os acessórios
  compartilham `athlete_accessories.gdshaderinc`.
- A revisão do movimento trata do braço oposto ao joelho na corrida, da extensão do cotovelo e do joelho,
  do apoio do pé e do domínio da bola. O punho vazio leva em conta a curvatura dos dedos em repouso.
  As mãos ocupadas continuam disponíveis para o bastão ou outro equipamento.
- Na lista da Prova livre, Tab ou View, Create ou menos alterna entre Competição, Treino e Elite.
  O treino reduz o ritmo a no máximo 75% e oferece um guia passo a passo que congela a partida. O mesmo
  atalho abre o guia. Use a pausa se o botão já tiver outra função. O treino não grava recordes.
  A Elite usa a dificuldade máxima e guarda os ouros em `Save.d["elite"]`.
- Na apresentação, cima e baixo ou as setas clicáveis mudam o plano. Esquerda e direita percorrem os atletas.
  `TelasProvas.PLANS` explica a troca. `Sport.game_plan` vale −1, 0 ou 1 e cada modalidade interpreta o valor
  em sua própria simulação. Em 13 grupos de provas, `live_plan` permite ajustes na pausa com esquerda
  e direita. A melhor marca ou colocação por plano dura a série de revanches. Partidas com troca de tática
  continuam contando para o resultado geral e ficam fora da comparação por plano.
- `tools/ci.sh` inclui `revanche_test` e `proportions_test`. Para testar um plano, use
  `bash tools/run.sh play_test --pad --dif=2 --plano=1 --ev=100m,50livre,basq_m --max=600`.
  Repita com `--plano=-1`. Para conferir a interface, use
  `bash tools/run.sh --foto menu_shot --sem3d --telas=plano:100m:1:revanche,tatica:basq_m:1,guia:100m,ouro`.
  As telas de demonstração usam resultados simulados.

O teste local conferiu 4.864 perfis e 304 malhas nas 152 provas. O teste de uniforme gerou 9.504 combinações
dos 36 modelos nos 66 países, com os dois sexos e as versões principal e reserva. A inspeção visual em
Vulkan por software cobriu uma amostra. Ainda vale testar a interseção do tecido em contato, os pés em
mudanças bruscas de direção, o desempenho em GPU dedicada e controles físicos.

Médias por atleta por minuto, com `bash tools/run.sh tranco_test --ev=100m,volei_m,basq_m,fut_m --sd=1 --max=18`
e as sementes 2 e 3. O teste conta variações de velocidade angular acima de 25 rad/s entre quadros.

| Prova masculina | Primeira revisão | Segunda revisão |
| --- | ---: | ---: |
| 100 m | 14,7 | 6,7 |
| Vôlei | 61,2 | 48,4 |
| Basquete | 87,7 | 46,3 |
| Futebol | 55,0 | 29,0 |

As medidas variam entre partidas. A velocidade média de deslizamento dos pés no vôlei ficou em
0,718 m/s nas duas amostras. No basquete passou de 1,416 para 1,300 m/s.

### Primeira revisão de personagens, movimento e controles

- A malha e os materiais compartilhados atendem todo o elenco. A revisão mexe na leitura dos olhos e sobrancelhas,
  na barba por fazer, no rubor, na luz diurna e no relevo de dobras e costuras. O basquete ganhou regata mais ajustada.
- Na passada curta o pé avança no ar. A altura e o deslocamento do pé complementam o contato da captura. A transição
  para as comemorações interpola o braço inteiro e mantém o sentido do giro mesmo ao passar de meia volta.
- `Ctl.feed` guarda toques entre quadros. As ajudas de corrida valem nas arrancadas dos esportes de equipe. Em outras
  ações os ombros ficam livres. A trilha de ritmo mostra adiantamento, atraso e séries de cinco acertos.
- Na Prova livre, R, X no Xbox, quadrado no PlayStation, Y no Nintendo ou o botão na tela repetem o sorteio.
  A tentativa anterior só dura enquanto se repete a prova. Nas corridas curtas a comparação é a cada 10 m,
  ou 25 m no revezamento. A campanha continua sem revanche. Desclassificação e ausência de tempo não viram recordes.
- O teste `revanche_test` entrou no `ci.sh`. Verifica os toques, o remapeamento, a desconexão, a cadência, a comparação
  de parciais e a repetição do sorteio. Não grava na carreira.

Durante a revisão, as 152 provas terminaram com o robô e também com eventos de controle simulado. A rodada de três
sementes em 64 provas terminou 192 vezes. O teste final de compilação conferiu 171 scripts. Foram conferidas imagens
de rostos, corrida, basquete e resultado com Vulkan por software.

Amostra de 18 segundos por prova, semente 1, com `bash tools/run.sh tranco_test --ev=volei_m,basq_m,fut_m,100m --max=18`.
Trancos por atleta por minuto, antes e depois. Os valores variam entre partidas.

| Prova masculina | Base do PR #300 | Revisão |
| --- | ---: | ---: |
| 100 m | 28,7 | 13,7 |
| Vôlei | 93,9 | 60,7 |
| Basquete | 133,2 | 77,3 |
| Futebol | 76,8 | 39,6 |

Ainda há mudanças bruscas nas pernas. Conferir em especial as canelas na troca de apoio, o calção nas bandejas
e a resposta do controle físico. A validação no Windows com placa de vídeo dedicada continua pendente.

### O que entrou na 1.1

Cada frente tem o seu relato em `docs/`: [menus](docs/menus.md), [personagens](docs/personagens.md),
[animação](docs/animacao.md), [câmeras e som](docs/cameras-som.md) e [gráficos](docs/graficos.md).

| Frente | Branch de origem | Na junção |
| --- | --- | --- |
| Menus e marca | `project-thread-aicle0` | já estava na integração |
| Personagens, primeira parte | `project-thread-m0gu2b` | já estava na integração |
| Gráficos e cenários | `project-thread-75uply` (`ea626bd6`) | juntada |
| Animação e física do corpo | `project-thread-4tbq29` (`699802c6`, PR #301) | juntada |
| Câmeras, replays e som | `project-thread-pnjyr8` (`080cfce4`) | juntada |
| Física de cabelo e roupa, músculo, afro, barba | nunca chegou ao GitHub | **refeita** aqui |
| Jogo inteiro no controle | nunca chegou ao GitHub | **refeito** aqui |

As conversas originais de personagens e de menus pararam com trabalho não enviado. Se voltarem, partam do PR #300: a
versão delas de cabelo, roupa e controle mexe nos mesmos arquivos.

Defeitos que só apareceram com tudo junto, já corrigidos:

- **Pentatlo não chegava ao resultado** com os replays ligados: a prova inteira esperava um plano que só as etapas mostram.
  O robô não via, porque sem tela a transmissão fica desligada. `cine_shot --seco` é o teste que pega isso.
- Pose refeita várias vezes por quadro nos lançamentos acumulava erro de conta (`Athlete.repose`).
- Medalha afundava no agasalho, porque o peito esculpido é mais cheio.
- Os volumes do locutor e a opção de replays não tinham lugar nas telas novas.

### Como foi testado

Tudo no código do commit `2dd2af58`, em 25/12/2026, com o robô e sem placa de vídeo:

- `tools/ci.sh`: 170 scripts sem erro e 152 de 152 provas terminadas.
- `flow_test --dias=12`: campanha inteira, 154 provas, do título à cerimônia final, sem aviso nem erro.
- `play_test --pad`: 152 de 152 provas só com eventos de controle (rodada um pouco antes dos últimos acertos, que não mexem
  em controle). `pad_test`: menus, troca de botões, pausa e lista.
- `cine_shot --seco`: uma prova de cada um dos 33 tipos, com replays ligados, mais seis extras. Todas chegam ao resultado.
- Fotos do jogo rodando: menus, 100 m com replay, futebol, natação, basquete e cerimônia.
- Pacote do Windows gerado; o do Linux, feito da mesma forma, abriu e jogou quatro provas e o `pad_test`.

### O que falta

- **Placa de vídeo real, `.exe` num Windows, controle físico e uma pessoa jogando.** Nada disso existe na nuvem.
  Os atletas ficaram bem mais pesados (até 102 mil vértices de perto): comece medindo `fut_m`, que tem 22.
- O ajuste da regata de basquete reduz o cruzamento com o calção. Conferir ao levantar bem o joelho.
- 19 provas mudaram de resultado em relação à 1.0 por causa do corpo novo. Todas terminam; o equilíbrio delas não foi refeito.
- `basq_m`, `b3_m`, `flag_m` e `rug_m` variam sozinhos com a mesma semente quando os corpos são animados.
- As pendências de cada frente estão no fim de cada arquivo de `docs/`.

### O que entrou na 1.0

- **41 provas novas** que completam masculino e feminino. Em `data/esportes.json` cada uma tem `"par"` com o id da prova
  irmã, de onde vem o estilo do ginásio (`Arch.style`). Diferenças reais: barreiras de 100 m (primeira a 13,00 m, intervalo
  de 8,50 m, 0,838 m de altura), solo masculino com cinco diagonais e sem música, K1 1000 m, marcas e recordes próprios.
- **Equilíbrio medido** com o robô em 152 provas e 4 sementes (608 rodadas, nenhuma sem terminar). Reequilibradas depois
  disso: flag, futebol, hóquei, polo, beisebol, boxe, 100 m e 100 m com barreiras femininos, distância e dardo femininos,
  peso feminino, altura, vara, 200 medley feminino, skeet, slalom feminino, BMX corrida, boulder, velocidade masculina,
  adestramento e keirin. Lugares depois dos ajustes, logo abaixo.
- **Dardo feminino**: voava devagar demais para baixar a ponta, caía chapado e era anulado mesmo no ângulo ideal
  (`FieldFly.step`). Em dois de quatro sorteios o robô ficava sem marca.
- **Flag**: na defesa você começa com quem pressiona o lançador; antes o controlado largava o recebedor que devia marcar.
- **Futebol e hóquei**: rivais chutam mais; goleiro de hóquei defende (antes, zero defesas).
- **Beisebol e softbol**: três dos nove rebatedores são canhotos (`Strokes.mirror`). `CANHOTO=1` põe todos, para foto.
- **Menus**: a ajuda escolhe o tamanho da letra para caber na caixa (`Game._help_box`), a lista de provas diz masculino ou
  feminino. `menu_shot --telas=lista:PROVA` fotografa a ajuda de uma prova.
- **Sunga dos saltos** com corte reto: a antiga sumia atrás da coxa no carpado e no grupado.

Lugares do robô depois dos ajustes (sementes em ordem): flag m/f 4 ouros em 10 torneios; futebol m 1 a 4, f 1, 1, 2, 3;
hóquei m 2, 2, 4, f 2, 3, 4; polo m 1, 4, 4, f 1, 1, 4; beisebol 1, 2, 2, 4; boxe m 2, 1, 2, 3, f 2, 3, 1, 2; 100 m com barreiras 3, 1, 5, 1, 2, 4;
100 m f 1, 1, 2, 1; distância f 2, 4, 6, 8; dardo f 2, 1, 5, 1; vara f 2, 2, 1; medley f 3, 2, 3; BMX m 1, 2, 1, f 2, 3, 1;
adestramento 1, 1, 2; velocidade m 3, 2, 2, 2; keirin m 5, 6, 7, 6. Ainda pendem para o ouro: arco, BMX freestyle, park feminino, triplo
masculino e vela. Ainda pendem para o fim: plataforma feminina, sincronizado, cama elástica.

## O pedido do dono

1. Jogo de olimpíadas divertido, com animação realista, nomes realistas, gráfico estilizado mas com proporções reais e
   **todos os esportes atuais** com jogabilidade divertida e realista. Desenvolver até ficar pronto.
2. Gráficos bem melhores e torcida mais realista. Feito.
3. Suporte total a controles. Feito, testado só com controle simulado.
4. Roupas melhores, com física no tecido. Feito.
5. Usar no surfe e na natação a água do jogo de surfe (Swellborn). Natação, saltos, nado artístico e polo feitos.
   Surfe, águas abertas e triatlo feitos.
6. Finalizar o resto dos esportes, opções de câmera, acessibilidade, movimentação melhor e mais realista, provas mais
   divertidas, gráficos melhores, física de bola e de rede, sombras e iluminação, animações, IA dos concorrentes,
   regulamento e formatos oficiais. Em andamento: ver "O que falta".
7. Conferir física, realismo e diversão em **todos** os esportes e melhorar os gráficos. Em andamento.
8. Roupas bem mais realistas, com base na vida real, e areia 3D nos esportes de praia. Feito.
9. Enviar o código e atualizar este arquivo a cada etapa.

## Decisões tomadas

- Nome **Podium** (até a 1.0 era Pódio), pasta `podium/`, Godot 4.7.2 Forward+, PC. Programa de verão de 2028, 36 esportes. Inverno só depois.
- Marca fictícia "Jogos Mundiais 2028", sem marcas olímpicas, porque o repositório é público.

## Como rodar

```bash
cd podium                             # godot 4.7.2 no PATH ou em ~/.local/bin
godot --path .                        # joga
bash tools/chk.sh                     # importa e compila todos os scripts
bash tools/provas.sh "fut_m 100m" "1 2 3"      # o robô joga sem tela; DBG=1 mostra placares
G=3 bash tools/fotos.sh "fut_m 9,16,24"        # fotos nos segundos pedidos e uma grade
bash tools/run.sh flow_test --dias=2  # menu, campanha, provas, resultado, pódio e final, com teclas de verdade
bash tools/exportar.sh                # gera o .zip para Windows
bash tools/run.sh --foto gear_shot --peca=cricket --kit=cricket   # capacete ou chapéu de perto
bash tools/run.sh pad_test            # controles (eventos simulados)
bash tools/run.sh revanche_test       # toques, cadência e repetição de prova livre
bash tools/run.sh --foto menu_shot    # telas do menu
bash tools/run.sh --foto body_shot --kits=futebol,raquete:f   # uniformes
```

Depois de clonar, rode `tools/chk.sh` uma vez: ele cria as classes e importa os arquivos. `Killed` no fim das fotos é normal.
`tools/prova.py` acrescenta provas em `data/esportes.json`.

## Onde fica cada coisa

| Caminho | O que é |
| --- | --- |
| `data/esportes.json` | Todas as provas: script, uniforme, corpo, textos de ajuda e parâmetros `p` |
| `data/paises.json`, `nomes.json` | Países, cores, forças por esporte e nomes |
| `scripts/core/sport.gd` | Base das provas: `_setup`, `_play`, `_tick`, `_hud`, `_bot`, `finish` |
| `scripts/core/duel.gd` | Torneio de confronto: semifinal, final e bronze. Chame `over(venceu, texto)` |
| `scripts/sports/bat_game.gd` | Base dos esportes de taco: voo da bola, defesa que corre, pega, erra e arremessa |
| `scripts/core/mover.gd` | Jogador em campo: anda, encara, salta, faz gesto e clipe |
| `scripts/core/ctl.gd` | Entrada: teclado, controle, vibração, troca de botões e ícones |
| `scripts/core/game.gd`, `hud.gd`, `kits.gd`, `save.gd` | Menus e campanha, placar, uniformes, dados salvos |
| `scripts/athlete/` | Corpo, poses, clipes, roupas (`garment.gd`) e tecido na placa de vídeo (`cloth.gd`) |
| `scripts/venue/` | Estádios, ginásios, piscina, público, bolas e efeitos |
| `scripts/sports/` | Um arquivo por família de esporte |
| `agua/` | Água do Swellborn. Leia `agua/LEIA-ME.md` |

## Estado

<!-- estado -->
**152 provas de 49 esportes.** Todas começam, jogam com o robô e terminam sozinhas: `tools/ci.sh` na versão final passou em
152 de 152 (semente 1, sem tela, em 24/12/2026) e é o que o GitHub executa em `.github/workflows/verificar-podium.yml`.
`pad_test` passou. A campanha inteira (`flow_test --dias=12`, 154 provas do título à cerimônia final, uns 40 minutos) passou;
ela começou antes dos últimos acertos de menu, e `flow_test --dias=1` passou de novo com o código final.

### O que entrou na 0.5

- **Atletas:** rosto com 24 traços, altura e corpo variados, pele com poros, sardas, pintas, barba por fazer e zonas de
  cor; olhos com íris, veias e brilho (`eye.gdshader`); tatuagens, mangas, munhequeiras, fitas, óculos e viseiras por
  pessoa (`scripts/core/extras.gd`). Ficha de cada atleta na apresentação da prova.
- **Cabelo e barba:** barba e laterais em fios (`barba.gdshader`, desde a 1.1). Cabelo em cartões (`hair.gdshader`): os fios vêm da pintura
  de cada penteado, medidos contra a vizinhança; `proc` diz quanto o shader desenha (medido em `AthleteBody._hair_proc`,
  com exceções por penteado em `_hair_mat`).
- **Roupas:** corte novo dos 33 uniformes, trama e dobras foscas, escudo e estampa tom sobre tom (`sub`, `crest` em
  `athlete_kit.gdshader`), calças compridas que acompanham a perna (`garment.gd`).
- **Movimento:** parado com o peso numa perna e braços soltos ao lado do corpo (`Athlete._stand`), 15 reações antes e depois
  das provas (`fidget`, `celebrate`), respiração e expressão do rosto.
- **Câmeras de transmissão** (`scripts/core/tv_cam.gd`): lente longa, fundo desfocado, cortes e chegada de frente.
- **Equipamentos** (`scripts/venue/gear.gd` e scripts das provas): bolas, armas, tacos, raquetes, luvas, capacetes, remo de
  caiaque, tacos de hóquei e lacrosse.
- **Hipismo** (`sports/equestrian.gd`): saltos (13 obstáculos, varas que caem, refugo, tempo concedido), adestramento (onze
  movimentos no ritmo, nota em porcentagem) e cross-country do concurso completo. Só o conjunto do jogador aparece; os
  rivais são simulados.
- **Pentatlo moderno** (`sports/pentathlon.gd`): junta esgrima, natação de 200 m, pista de obstáculos (`obstacle.gd`) e
  corrida com tiro a laser (`laser_run.gd`). Os pontos viram vantagem na largada da corrida. `ETAPA=n` começa na etapa n.
- **Cerimônia do pódio** (`scripts/venue/podium.gd`, `Game._ceremony` e `_pod_cam`): palco, três degraus, painel, mastros,
  flores, voluntários, medalhas com fita e cinco planos de câmera.
- **Menus:** na lista de provas, `{y}` mostra a regra oficial e o que o jogo encurta (`data/regras.json`); Opções > Créditos.
  Licenças em `CREDITOS.md`.
- **Skate:** a queda em velocidade rola com o embalo, o atleta se recompõe e o skate segue sozinho. `QUEDA=3` força uma
  queda aos 3 segundos, para foto.
- **Caiaque cross:** o jogo fechava quando o jogador chegava à final, porque a reação ao resultado chamava atletas que já
  tinham saído da cena com o barco. `Sport.finish` agora confere se o atleta existe; use `index_of(p)`, não `people.find(p)`.
- **Flag football:** no desempate cada posse começa na linha de 10 jardas (antes uma partida empatada podia não acabar).
- **Ferramentas novas:** `tools/ci.sh`, `tools/medidas.gd`, `play_test --perto=3.0`, `body_shot --extras --tat --foco=x,y,dist
  --giro=`, `menu_shot --telas=resultado,cerimonia:SEGUNDOS,regras,creditos`, `face_shot` com `--cabelos` e `--barbas`.

### O que já existia

- Críquete T20 masculino e feminino (`cricket.gd`, sobre `bat_game.gd`): rápidos e efeito com quatro bolas cada, rebatida por
  direção e tempo (rasteira, alta e defesa), bowled, LBW, pegada, run out, wide, no-ball com free hit e super over.
  Encurtado para 1, 2 ou 3 overs por lado, conforme a opção de duração. Em 12 torneios do robô: 5 ouros, 3 pratas, 1 bronze
  e 3 quartos lugares, com 12 a 13 corridas por entrada e 3,5 a 7 minutos por torneio.
- **`core/mover.gd` (compartilhado):** opções novas, desligadas por padrão: `inert` (aceleração, frenagem e limite de
  curva), inclinação do corpo, passo lateral sem escorregar, `grip_v`, `pace`, `slide`.
- **`sports/team.gd`** (futebol, handebol, hóquei, polo, lacrosse; base de basquete, rúgbi e flag): corrida com peso
  (menos no polo), bola tocada à frente e quicada com a mão, faltas, barreira, pênaltis, amarelo e vermelho com
  expulsão, lateral com as mãos, escanteio com área cheia, tabelas.
- **`sports/basket.gd`** (5x5 e 3x3): aro e tabela com colisão real, tempo do arremesso decide curto ou longo, rebote
  com salto, bloqueio de rebote, corta-luz, falta no arremesso e lance livre.
- **`sports/volley.gd`** (quadra e praia): rodízio, saque com efeito ou flutuante, ataque do fundo, cobertura de
  bloqueio, bola de graça, bola que quica depois do ponto.
- **`sports/skate.gd`** (rua, park, BMX): tipo de grind pela direção, barra de equilíbrio, manual ligando combos,
  bônus de switch, truque repetido vale menos, pés presos ao shape.
- **Ferramentas:** `tools/medias.sh "provas" "sementes"` (médias por partida; `DIF=0|2`, `PULA=1` pula o chk) e
  `tools/aro_test.gd`.
- Esportes de time (`team.gd`, `basket.gd`, `rugby.gd`): tempos oficiais encurtados (dicionário `REG`), prorrogação, gol de
  ouro e pênaltis conforme o esporte, marcação individual, colisão entre corpos, bola com arrasto e efeito, trave de verdade
  e rede de pano (`scripts/venue/net_cloth.gd`).
- Surfe (`surf.gd`): onda do Swellborn, tubo, batida, rasgada, cutback e aéreo. Somam as 2 melhores de 4 ondas.
- Skate e BMX freestyle (`skate.gd`), BMX corrida e mountain bike (`dirt.gd`): relevo de verdade em `scripts/venue/terrain.gd`.
- Escalada: velocidade (`climb_speed.gd`), guiada e boulder (`climb.gd`); parede em `climb_wall.gd` e corpo com molas em `climber.gd`.
- Vela (`sail.gd`): bote e windsurf, com vento, rajadas, cambada e barlavento. Mar em `scripts/venue/sea.gd`.
- Canoagem slalom e caiaque cross (`slalom.gd`): corredeira com remansos em `scripts/venue/rapids.gd`, portas que balançam.
- Beisebol e softbol (`baseball.gd`, sobre `bat_game.gd`): arremesso com quatro efeitos, rebatida por mira e tempo, corrida
  de bases, eliminação forçada, corrida anulada na terceira eliminação, erro, mergulho, home run e entrada extra com
  corredor em base. Encurtados: duas entradas e contagem que começa em 1 bola e 1 strike. Campo em `Venues.diamond`.
- Areia 3D (`scripts/venue/sand.gd`): pegadas, marcas da bola e do corpo e grãos no ar, no vôlei de praia e na caixa de salto.
- Uniformes com medidas reais por esporte em `kits.gd`: maiôs, collants com cristais, sungas de competição, leggings, shorts
  e camisas em tamanho real, telas de ventilação e cós de elástico. Coque e trança em `tools/content/gerar_penteados.py`.
- Árvores com folhas e montanhas com névoa em `Stage.trees` e `Stage.hills`.
- Câmera: quatro vistas (TV, próxima, alta, no atleta), na tecla V ou no clique do analógico direito.
- Acessibilidade: filtro para daltonismo, contraste, tamanho do texto, narração por voz, legenda de sons, ritmo do jogo,
  janela de tempo, alternar em vez de segurar, corrida automática, tremor de câmera.
- **Provas de raia aprofundadas (23/12/2026):**
  - Remo e canoagem (`boat_race.gd`): sem trilha de ritmo. Remo: segura {a} na puxada e solta na faixa (tarde enforca
    o remo), a volta define a voga; canoagem: remadas alternadas livres, equilíbrio do caiaque e rumo corrigido
    repetindo o lado. Energia, força total em {x}, vento, rajadas, marola, boia que freia, largada com luz
    (advertência e depois desclassificação). Rivais usam a mesma física (`_phys`) com planos de prova (`_ai`) e a
    força acertada por simulação (`_sim`). `DBG=1` imprime o resumo; `QUEIMA=1|2` faz o robô queimar a largada.
  - Natação (`swim.gd`): ondulação submersa com limite de 15 m, filipina no peito, três ritmos de prova com ácido
    lático, respiração livre no crawl, toque de duas mãos ({l}+{r}) em peito e borboleta, viradas por nado,
    desclassificações, parciais, eliminatória que define as raias da final (`p.series`; o medley é final direta).
    Rivais nadam com `_ai_step`. `NADO=queima|15m|umamao` testa as desclassificações com o robô.
  - Cenário: `scripts/venue/props_raias.gd` (torre de chegada, pontão, torre do alinhador com semáforo, placas de
    distância, lancha do árbitro, garagem, telão flutuante; blocos de partida, placas de toque, bandeirolas, cadeira
    alta, cesto). `Venues.regatta` agora devolve um dicionário.
  - Lugares do robô em três sementes: remo 4, 2, 3; canoagem 5, 3, 4; 50 livre 4, 4, 4; costas 3, 6, 4; peito 1, 3, 2;
    borboleta 4, 3, 4; medley 1, 2, 2. Só o robô jogou: falta uma pessoa conferir a dificuldade.

- **Atletismo de campo** (`field_throw.gd`, `field_jump.gd`, `sports/field_fly.gd`, `venue/props_campo.gd`), em 23/12/2026:
  - Lançamentos: cada prova com a sua técnica (peso: deslize ou giro e toque para firmar os pés; disco: giro controlado ou
    forte, vento e disco aberto ou fechado; martelo: 3 ou 4 voltas no ritmo cima e baixo e soltura pelo ponto da órbita;
    dardo: corrida controlada ou cheia, ponta alta ou baixa, arco de falta). Voo em `FieldFly` (arrasto, sustentação, vento),
    usado também pelos rivais. Faltas reais: anteparo, círculo, gaiola, setor (28,96° no dardo), linha e dardo chapado.
  - Formato de final em `core/field_event.gd` (opção `final_fmt`, desligada para tiro, levantamento e os outros que usam a
    base): 3 tentativas para os 8, mais 3 para os 4 melhores em ordem invertida, rivais em cena e desempate pela segunda
    marca. A mesma base ganhou um menu de escolha (`menu_open`, `menu_step`, `menu_draw`, `menu_pick`).
  - Distância e triplo: marca de corrida ajustável, o pé cai onde a passada cair (o toque adiantado encurta o passo), vento
    que se espera antes de partir, ângulo por tempo de botão em cada fase do triplo e toque de queda.
  - Altura e vara: altura de entrada, saltar ou passar, três falhas seguidas eliminam, desempate por falhas, rivais saltando
    e falhando; vara com três varas e três posições dos postes. Sem salto de desempate.
  - Cenário: gaiola com portões, anteparo, setor com placas e bandeirinhas, estacas de marca, fita do recorde, árbitro com
    bandeiras branca e vermelha, medidor, placar de campo, biruta, bancos com guarda-sol, colchões, postes com régua, caixa
    de encaixe, cavalete de varas. `tools/campo_fis.gd` imprime tabelas do voo.
  - O robô ficou entre 1º e 8º conforme a semente. Cada prova leva de 1,5 a 2,5 minutos (segurar o botão acelera os rivais).

Para criar outro esporte de time, estenda `TeamSport`: `_rules()` define números e formações, e dá para trocar `_venue`,
`_end_line` (o que acontece na linha de fundo), `_shoot`, `_quality` (quando a IA chuta) e `_cams`. Com `DBG=1` cada partida
imprime placar, chutes e posse; sem isso, nada aparece.

**Lutas aprofundadas (23/12/2026, branch `claude/podio-prof-lutas`):** judô, luta livre, taekwondo, espada e boxe.
- `sports/grapple.gd` (judô e luta): o direcional empurra e puxa o rival, que reage com atraso; inverter a força abre a postura
  (disco no HUD) e lado + `a` escolhe o golpe. Bloqueio ou contragolpe no anel, golpe repetido rende menos, passividade,
  saída da área, shido e hansoku-make, yuko/waza-ari/ippon, imobilização (osaekomi) e fuga no judô; na luta, queda (2),
  arremesso (4 ou 5, com risco), rolamento e reversão no solo, dois períodos, relógio de atividade e critérios de desempate.
- `sports/fight.gd`: boxe com golpe ao corpo, guarda alta ou baixa que cansa, recuo, pêndulo e mergulho, combinações, cordas,
  cinco juízes e instrução do corner; taekwondo em melhor de três, giro de 4 e 5, contra-ataque no recuo, gam-jeom, 12 de
  diferença e desempate por critério. O golpe não depende mais do relógio da animação (sem tela, nenhum golpe acertava).
- `sports/fencing.gd`: linha alta, média e baixa no ataque e na parada, finta (toque curto), 15 toques em três períodos e
  minuto extra com prioridade sorteada.
- `venue/props_lutas.gd` (novo): plataforma elevada, entorno (mesa, técnicos, fotógrafos, entrada, placares vivos) e árbitro
  central (`ref_new`, `ref_step`, `ref_sign`), que entra pelo `Duel._extra`.
- Falta: pessoa jogando (só o robô jogou); o robô ainda ganha quase sempre o boxe; chave do torneio, repescagem e os dois
  bronzes; estrangulamento e chave de braço; clinche e canhoto no boxe; revisão de vídeo no taekwondo.

**Microdetalhes de cenário (23/12/2026, branch `claude/podio-prof-micro`):** só cenário, sem mexer em regra nem controle.
- **Grama 3D** (`venue/grass.gd`, `assets/shaders/grama3d.gdshader` e `grama.gdshaderinc`): cascas de lâminas sobre todo piso
  "grama" criado por `Stage.ground`/`Stage.patch` na altura do campo, com vento, faixas de corte (`corte`: 0 faixas, 1 xadrez,
  2 liso), áreas gastas (`gasto`: lista de `Vector4(x, z, raio x, raio z)`), altura (`alt`, em metros; 0 desliga) e máscara
  automática debaixo de qualquer piso mais alto e das arquibancadas (`Grass.cut` para o que não é piso). As linhas de
  `Stage.lines` sobre grama pintam as lâminas. Malha própria de piso: `Stage.grass3d(mi, alt)` (estrada, trilha). Desligada na
  qualidade baixa e sem tela. Golfe: rough 8,5 cm, fairway 1,8 cm, green rente; água do golfe deixou de ser piso "grama".
- **Torcida** (`Stage.crowd`, `crowd.gdshader`): camisas nas cores dos países da prova em blocos (`Stage.nations` lê
  `Sport.people`), gente de pé, ola na festa, bandeiras de mão (`bandeirinha.gdshader`), celulares e flashes em ginásio
  (`torcida_luz.gdshader`), lugares vazios em manchas. Arquibancada: corrimão nas escadas, bocas de acesso (malha própria que
  some a menos de 11 m da câmera), faixas no guarda-corpo, mastros com bandeiras no alto (`mastros`), seguranças de colete,
  voluntários, lixeiras e garrafeiros na frente (`Stage.staff`; `apoio: false` desliga numa arquibancada).
- **Peças de jogo** (`venue/props_jogo.gd`, `venue/hoop_net.gd`): cesta oficial com rede de pano e relógio de posse ligado ao
  jogo (`PropsJogo.hoop`, `hoop_clock`), base de rua no 3x3, acabamento das traves (`goal_trim`), bandeirinha de canto
  (`corner_flag`), postes em H (`rugby_posts`), postes de vôlei com antenas e cadeira do árbitro (`volley_posts`).
- **Afins:** placas de LED (`placa_led.gdshader`: módulos, emenda, brilho, troca de anúncio), riscos de sola na madeira e no
  piso sintético, bunker com rastelo (`rastelo` no piso "areia"). `tools/micro_shot.gd` fotografa de perto (`--o=grama|cesta|
  traves|torcida`, `--q=0..2` imprime ms por quadro, `--sem` tira a grama).
- Falta: cones e tapetes de entrada, drenos e bordas de piscina, rede de pano nas raquetes, luz de fim de período na tabela,
  regenerar os corpos do público (`tools/gen_crowd.gd`) com mais tipos. Só visto em fotos por software, sem placa de vídeo.
- `flow_test --dias=1` cai no fim do caiaque (`slalom.gd:522` → `sport.gd:254`); já caía antes desta frente.

**Ginástica, fita e nado artístico aprofundados** (`sports/routine.gd`, lógica em `core/gym_perf.gd`, cenário em
`venue/props_ginastica.gd`): o jogador monta a série (um elemento por grupo, três níveis de valor e risco), a nota é
D + E de cinco juízes (caem a maior e a menor) e os rivais jogam a mesma lógica (`GymPerf.ai`); a rival mais forte se
apresenta em cena enquanto o jogador monta. Gesto base: {a} no anel, segurar, soltar no verde; o erro vira passo, mãos
no chão ou queda animada. Solo: diagonais com impulso e linha de fora. Trave: equilíbrio contínuo, queda e volta.
Barras: embalo por chicote, largada e retomada com {b}, troca de barra (2,50 m e 1,70 m), saída. Fita: desenho por
direções em ritmo (nó, fita no chão), lançamento e perda do aparelho. Nado: notas com sincronia do time, acrobacia com
base e volante, entrada pela borda. Ginásio com pódios, os outros aparelhos, bancas D e E, placar físico, área de
espera com as rivais sentadas; piscina com juízes em dois níveis e som subaquático. `rhythm.gd` não mudou e o nado só
usa o desenho dele. Calibrar: `bash tools/run.sh gym_sim`. Foto da rival: `GYM_ESPERA=12` segura o robô na montagem.

**Saltos, trampolim e mesa mais fundos** (`sports/air.gd` reescrito, `venue/props_saltos.gd` novo; branch `claude/podio-prof-saltos`):

- Uma simulação só para jogador, rivais e robô: cada apresentação é um `Act` com um ou dois `Fly` (corpo no ar). O jogador
  manda pelos botões, os rivais por `_ai` (erro conforme a força). Quem salta ao lado da vez do jogador aparece em cena; os
  outros rodam a mesma conta sem imagem (`_ghost`). O robô de teste usa a mesma mão de IA pelo controle.
- Lista antes da prova (`_lb_step`, `_list_hud`): saltos ornamentais com catálogo por grupo, posição A/B/C/D e dificuldade
  calculada (`_dd`), um grupo por rodada; trampolim com série de dez elementos sem repetir; mesa com dois saltos de
  famílias diferentes. `x` troca a posição (saltos) ou sugere outra lista.
- Voo: `a` segurado gira na posição, `x` segurado faz a pirueta (corpo reto), soltar abre, e `a` de novo no fim fecha a
  entrada na água, crava a chegada ou para na lona. A barra GIRO mostra o erro previsto na chegada.
- Plataforma: 5 rodadas somadas (o real tem 6), parada de mãos com equilíbrio no grupo 6, sete juízes com descarte.
  Trampolim 3 m: passada, salto de preparação e `a` no fundo da tábua (a altura vem dos dois). Sincronizado: 4 rodadas, a
  primeira obrigatória (2,0), parceira com tempo próprio, barra de sincronia, 3 + 3 juízes de execução e 5 de sincronia.
- Ginástica de trampolim: eliminatória (uma série) e final das cinco melhores valendo do zero; nota = dificuldade +
  execução (20) + tempo de voo + deslocamento (10); deriva na lona corrigida pelas setas, zona de salto, queda fora da lona,
  altura que depende do empurrão, do erro anterior e da distância do centro.
- Mesa: corrida de 25 m alternando esquerda/direita, reversão, Tsukahara e Yurchenko (rondada com colar de segurança),
  repulsão, cravada, corredor com desconto, cinco juízes de execução e média dos dois saltos (`best`).
- Cenário (`PropsSaltos`): torre com plataformas de 10, 7,5, 5, 3 e 1 m, escadas e corrimãos, trampolins de 3 e 1 m com
  fulcro, borrifadores, bancadas de juízes dos dois lados, chuveiros, banheira, placar físico com as notas; no ginásio,
  mesa de salto, trampolim de impulso, pista com fita métrica, colchões e corredor, paralelas, trave, tablado, observadores
  e bancada elevada de juízes. `tools/saltos_shot.gd` fotografa o cenário de câmeras fixas.
- `FieldEvent` ganhou `cut_on` (falso = rodadas em ordem, sem corte). As outras provas não mudam.
- Falta: pessoa jogando (só o robô jogou); o saltador não nada até a borda depois do salto; rivais fora de cena só no
  letreiro; fulcro regulável, corrida na plataforma e risco de bater na tábua; segunda série na eliminatória do trampolim;
  provas do outro sexo.

**Raquetes aprofundadas (23/12/2026, branch `claude/podio-prof-raquetes`):** tênis, tênis de mesa, badminton e squash.
- `sports/racket.gd` refeito: cada esporte tem a sua física e os seus golpes (tabela `K`), com erro que nasce da pontaria
  (folga sobre a rede e desvio do alvo pela qualidade do golpe), fôlego que pesa na corrida e na precisão, posição de espera
  escolhida com toques de cima/baixo, rivais com estilo e ponto fraco (mostrados no HUD) que usam os mesmos golpes, e formato
  pela opção de duração (`FMT`). `DBG=1` imprime o resumo da partida, `RASTRO2=1` cada golpe, `DUR=0|1|2` testa os formatos.
- Tênis: primeiro e segundo saque (seguro, chapado, slice, kick) com dupla falta e área de saque conferida na diagonal,
  topspin, chapada, slice, deixadinha, lob, voleio e smash na rede, ponto decisivo no 40 iguais, tie-break, juiz de linha que
  erra bola na linha e desafio eletrônico (2 por partida), pegadores que buscam a bola morta.
- Tênis de mesa: topspin, cortada e lateral mudam o que sai da raquete de quem responde; saque de dois quiques com efeito e
  profundidade; flick na bola curta; distância da mesa; embalo e pedido de tempo; melhor de 3 games de 5.
- Badminton: peteca integrada com arrasto, golpes pela altura (clear, smash, drop, lift, drive, rede), finta, saque curto ou
  longo com área conferida, deixar a peteca que vai sair; um game até 9.
- Squash: bola simulada com as quatro paredes, lata, linhas de fora (inclinada nas laterais) e linha de serviço valendo;
  drive, cruzada, kill, drop, lob e boast; T disputado, corpos que não se atravessam, let e stroke; um game até 7.
- `venue/props_raquetes.gd` (novo): entorno de cada quadra e placares físicos vivos. Quadra de squash de vidro com plateia atrás.
- Robô em 3 sementes (antes era ouro em todas): squash 3, 3, 1; mesa 1, 3, 3; badminton 2, 2, 3; tênis m 1, 4, 1; tênis f
  4, 1, 1. Torneios de 3 a 6 minutos. Falta: pessoa jogando; troca de lado; duplas; let de rede; voleio no squash; conferir a
  ajuda na tela (os textos cresceram); o formato longo passa de 10 minutos por torneio.

### Materiais, texturas e acabamento da geometria dos cenários (frente transversal)
- `venue/build.gd`: cada vértice leva uma classe de material (`b.color(...).mat("metal_escovado")`; lista em `Build.MATS`:
  pintura, metal pintado, escovado, cromado, plástico, borracha, madeira, vinil, couro, tecido, lona, concreto, vidro,
  acrílico, LED, polido, carpete, espuma, galvanizado, ferro, tela). Sem `mat()`, `Build.guess` escolhe pela cor e pela
  aspereza. Vidro e acrílico saem numa superfície transparente à parte (`vidro.gdshader`).
- Geometria: `box` já sai com chanfro pequeno de normal suave (`sharp = true` ou `ch = 0` dão canto vivo), `rbox` é a
  caixa de cantos redondos, tubos curvam nas dobras e ganham tampa, cilindros, tornos e esferas ganham segmentos pelo
  raio e por `Stage.quality` (`segs_for`). Perfis prontos: `beam`, `angle`, `sheet`, `bolt`, `rivet`, `foot`, `seam`,
  `piping`. `lathe` aceita perfil em `[raio, y]` ou `Vector2`.
- `prop.gdshader`: mapas triplanares no espaço da peça (camadas de `assets/texturas/mat_*.png`, feitas por
  `tools/content/gerar_texturas.py`: normal, aspereza e cor fina), metálico de verdade, desgaste nas quinas (UV2.x),
  riscos, poeira perto do chão, oclusão pintada (UV2.y), tela de LED em pontos, variação larga para ler de longe.
  `q` (0, 1, 2) segue `Stage.quality`: 0 não lê mapas.
- Pisos (`floor.gdshader`, `FLOORS`, `RELIEF`): taco de ginásio em réguas de 57 mm com veio e verniz, tartan com grânulos
  e faixas gastas, tatame em placas, sintético com emendas, quadra dura (10) e asfalto (11) novos, concreto com manchas,
  terra com riscos. `line.gdshader`: borda da tinta irregular, espessura da demão e falhas (`Stage.lines` passa a
  distância ao eixo em UV).
- Peças refeitas ou marcadas: tudo em `props.gd` e os `props_*.gd` (colchões e protetores de cantos redondos com costura,
  tabela de basquete e quadra de squash com vidro em painéis e ferragens, guarda-sol de copa curva, cadeiras, mesas,
  monitores, câmeras, placares, grades).
- Fotos de perto: `bash tools/run.sh --foto material_shot --o=amostras|moveis|perfis|pisos|aparelhos|campo|cesta`.
- Cuidado: com `cull_disabled` o motor já vira a normal das faces de trás; virar de novo no shader (como o `prop.gdshader`
  ainda faz) escurece a face de trás. No vidro isso dava um véu quadriculado e foi tirado.
- Falta: marcar os materiais nas peças montadas dentro de cada esporte (`scripts/sports/*.gd`, que hoje vão pelo palpite)
  e em `stage.gd`/`venues.gd`; medir o custo numa placa de vídeo de verdade (só foi medido no desenho por software).

### Arquitetura dos ginásios, estádios e entorno (frente transversal)
- `venue/arch.gd` (novo, `Arch`): `Stage.arena` agora monta um ginásio de verdade. Anel de baixo com cantos fechados em
  leque e túnel dos atletas com portal; camarotes e tribuna de imprensa envidraçados entre os anéis; segundo anel em
  balanço com frente de LED contínua; parede de fora com pilares, painéis ripados, cornija iluminada, janelas altas,
  flâmulas, portas de emergência com sinal verde, placares de parede com relógio; dutos redondos com difusores;
  passarelas técnicas, treliças de luz com refletores modelados, cachos de caixas de som; piso de serviço. Três tetos
  (`espacial` com claraboia, `arco` com tímpanos de vidro, `forro` com luminárias e dutos), três portes (0, 1, 2) e três
  plantas (`ret`, `oval`, `aquatico`: arquibancada só nos lados compridos, cabeceiras de vidro e abóbada clara).
  O estilo vem de quem chama (`porte`, `planta`, `teto` no dicionário de `Stage.arena`) ou da prova (`Arch.STYLES`).
- `venue/arch_out.gd` (novo, `ArchOut`): `Stage.bowl` ganhou segundo anel, camarotes, fachada com portões e brises,
  cobertura em balanço com mastros, tirantes e refletores na borda, telão pendurado, faixa de LED nas curvas, túnel e,
  no atletismo, peristilo com pira. `Stage.stand` fecha as pontas com parede em degraus e ganha estrutura tubular atrás;
  as grandes (15 fileiras ou mais e 50 m ou mais: futebol, rúgbi, flag) viram estádio de dois anéis com cobertura.
  Também: torre de iluminação treliçada, telão sobre pórticos (`Venues._scoreboard`), estacionamento com carros, rua com
  postes, bancos de reservas cobertos (`ArchOut.field_lights`, chamado por futebol, rúgbi e flag no lugar dos postes
  antigos), salão do velódromo com nervuras (`Arch.hall`), skyline com seis tipos de prédio.
- `tools/arena_shot.gd`: fotos do ginásio ou estádio vazio de quatro ângulos (`--tipo=arena|estadio|campo|velodromo|
  beisebol|cricket|estrada`, `--porte`, `--planta`, `--teto`).
- Opções novas de `_stand_part`: `piso`, `piso_fundo` (de onde sobem as paredes) e `tunel` ([posição, meia largura]).
- Estádios de campo (futebol, rúgbi, flag): `ArchOut.field_lights(pai, sx, sz, h, fileiras)` com `fileiras` >= 15 fecha os dois
  cantos do fundo em leque (anel de cima, camarotes, fachada e cobertura) e monta esplanada, ruas, estacionamentos e árvores.
  `Stage.stand` aceita `teto: true` (um anel com cobertura leve e fachada; usado nas arquibancadas do beisebol).
- `venue/arch_city.gd` (novo, `ArchCity`): cidade das provas de rua (`Venues.road` com `cidade`). Prédios com térreo de loja,
  portaria ou garagem, janelas com moldura, venezianas, sacadas com grade e floreira, ar-condicionado, cantoneiras, cornija
  com dentículos, calha, telhado de duas águas ou laje equipada, fundos com escada de incêndio e segunda fila de prédios;
  calçada de 4,6 m com banco, lixeira, hidrante, semáforo, abrigo de ônibus, floreira, bicicletário e banca; galhardetes nos
  postes, faixas de pedestres e grades de contenção modeladas (lona de cor na reta final). Malha em pedaços de seis prédios.
- O piso de serviço do ginásio é um anel: o miolo fica livre (na piscina a água está abaixo do piso). O túnel dos atletas
  fica no lado curto oposto à câmera principal (z negativo quando a quadra é mais comprida em Z).
- Custo (triângulos do quadro em `arena_shot`, qualidade alta, antes > depois): ginásio grande 324 mil > 754 mil; estádio de
  atletismo 1,65 > 3,5 milhões; campo de futebol 1,1 > 2,4 milhões; rua de cidade 0,64 > 2,0 milhões (0,8 na qualidade baixa).
  Na qualidade baixa e média o anel de cima recebe menos público (`Arch.thin`). Montar a cena ficou mais lento (atletismo e
  maratona: de uns 3 s para 6 a 7 s no computador de teste, sem placa de vídeo).
- Falta: quarto lado dos estádios de campo (fica atrás da câmera); cantos das arquibancadas soltas de tênis, vôlei de praia e
  afins; entorno do velódromo por fora; conferir tudo com placa de vídeo de verdade (quadros por segundo) e na qualidade baixa.

### Escalada esportiva (velocidade, guiada e boulder)
- Velocidade (`sports/climb_speed.gd`): via padrão de 15 m igual nas duas raias, sequência de mãos e pés no ritmo, saltos
  nos trechos marcados, escorregão e queda, largada com sensor (queimar desclassifica), classificatória de duas subidas e
  chave em duelo com o rival na raia ao lado, placa de chegada com cronômetro.
- Guiada (`sports/climb.gd`, `tipo: guiada`): leitura da via com a câmera subindo a parede, 30 agarras de quatro tipos,
  bifurcações (curta e ruim ou longa que pula um passo; perto e ruim ou longe e boa), costuras feitas pelo jogador (mão
  certa ou cruzada; passar duas agarras da costura encerra), descanso com sacudida, magnésio, "+" por sair para a agarra
  seguinte, 2 minutos de relógio, topo empatado decidido no tempo. Segurador com corda em barriga, queda na corda, e o
  competidor anterior ainda na parede durante a leitura.
- Boulder (`tipo: boulder`): quatro problemas de 1 minuto (placa, teto, coordenação com balanço para segurar, reglete), cada
  um com mais de uma solução, zona baixa 5, zona alta 10, topo 25, 0,1 a menos por tentativa extra; no colchão dá para
  descansar, escovar e passar magnésio com o relógio correndo. Um rival tenta o problema ao lado.
- Parede (`venue/climb_wall.gd`): painéis granulados com bisel, junta, seis parafusos e malha de furos; volumes com aba
  parafusada, quinas arredondadas e furos; seis agarras de resina com relevo de pega e parafuso allen; cantoneira com
  rebites nas quinas e testeira parafusada. `venue/props_escalada.gd`: estrutura de treliça com passarela e escada,
  cobertura com refletores, pilares com sapata, cintas e LED, colchão de vinil em módulos com faixas costuradas e alças,
  costuras, escovas, baldes de magnésio, isolamento, autoassegurador, placas de largada e chegada, praça.
- Foto de perto: `bash tools/run.sh --foto escalada_shot --o=parede|agarras|colchao` (sai em `/tmp/escalada_<o>.jpg`).
- Falta: formato combinado (boulder + guiada numa medalha só), semifinal e final, pés como ação própria, topo do boulder
  com as duas mãos por um instante; a faixa de impulso do boulder é estreita e não foi provada por gente no controle.

### Frente de profundidade: onde parou (23/12/2026, 0.7.0)

- **Prontas (38 provas):** luta, judo_m/f, tkd, espada, boxe_m/f, remo, canoagem, 50livre, 100costas, 100peito,
  100borboleta, 200medley, peso_arr, disco, martelo, dardo, distancia, triplo, altura, vara, solo, trave, paralelas,
  barra, fita, nado_art, sincro10, cama, plataforma, trampolim3, mesa, squash, mesa_m, badminton, tenis_m/f.
- **Juntadas na 0.7.0:** escalada (velocidade, guiada e boulder), pistola, carabina, arco, skeet, peso_m e peso_f.
  Golfe fechado, e 100m, 110mb e 4x100 refeitos (largada com blocos e reação, barreiras, zonas de passagem).
- **Transversais juntadas na 0.7.0:** materiais e chanfro (`build.gd`, `prop.gdshader`), luz e sombra (`venue/lights.gd`),
  areia e grama, e locomoção dos atletas (pé travado, olhar, respiração). Gestos por esporte (chute, saque, golpes,
  tacadas) refeitos em parte: faltam saque, cortada e bloqueio do vôlei, bandeja e enterrada, socos e chutes do boxe
  e do taekwondo, uchi-mata e o-soto-gari, rúgbi, flag, lacrosse e polo.
- **Por fazer:** fundo (`race_pace.gd`), coletivos de `team.gd` (lacrosse, hóquei, handebol,
  polo, futebol), flag e rúgbi, basquete e vôlei, rodas (`dirt.gd`, `skate.gd`), taco (`baseball.gd`, `cricket.gd`),
  slalom, surfe e vela.
- Peças de cenário por família em `scripts/venue/props_*.gd`; a base comum é `scripts/venue/props.gd`.

### Luz e sombra das quadras, areia e grama (frente transversal, branch `claude/podio-prof-luz`)
- Luz (`venue/lights.gd`, novo, criado por `Stage.sky` em toda cena): nos ginásios de `Arch.arena` (as treliças avisam
  por `Lights.mark`), o sol falso virou duas luzes quase a pino, uma de cada treliça, com sombra curta e macia que se
  cruza debaixo do atleta; refletores sem sombra nas treliças (4 ou 2 por treliça) fazem a poça de luz no centro e o
  brilho no verniz; o céu do ginásio (`arena_sky.gdshader`, `ginasio = 1`) ficou escuro com duas fileiras de
  refletores, que é o que o piso reflete; ambiente baixo, de cor, em vez do céu (que achatava tudo). Toda prova ganhou
  sombra de contato: decalques nos pés e sob o corpo de cada atleta de `Sport.ath` (albedo e oclusão/aspereza: o
  verniz perde o reflexo debaixo do pé). Desligada em água, barco, escalada, bicicleta e cavalo. Qualidade 0: uma luz
  a pino só e a mancha do corpo. Ao ar livre: sombra do sol mais definida.
- Sombra de refletor (SpotLight3D) não serve aqui: com mais de uma acesa no ginásio, as sombras sumiam no Vulkan por
  software; por isso as sombras vêm de luzes direcionais. Sonda de reflexo testada e tirada (custava 3 vezes o quadro).
- Areia (`areia3d.gdshader`, `Sand.make`): montinhos, marolas do vento, sulcos do rastelo que somem onde alguém pisou,
  umidade (fundo do sulco, cavado), grãos de quatro tipos com inclinação própria e brilho de quartzo. Caixa de salto
  nivelada, rastelada e úmida, malha de 4 cm; praia com montinhos e passada de rodo. Opções em `o` de `Sand.make`:
  `montes`, `marolas`, `rastelo`, `dir_r`, `umido`. Bunker (piso "areia"): grãos e fundo do sulco úmido.
- Grama (`grama3d.gdshader`, `grama.gdshaderinc`): lâminas achatadas com largura, giro e curva próprios, cor por
  lâmina e algumas secas; faixas de corte com brilho que muda conforme a câmera olha a favor ou contra (`turf_lean`);
  manchas largas de tom para o gramado não ficar liso ao longe.
- Custo (desenho por software, `tools/luz_shot.gd` rodado em seguida antes e depois): ginásio 7,8 > 7,6 s por quadro
  (q2) e 2,0 > 2,0 (q0); quadra ao ar livre 1,9 > 1,6. Fotos em `/mnt/project-files/podio/prof/luz/{antes,depois}`.
- Falta: pisada amassando a grama; contenção da caixa de salto (é do `field_jump.gd`); medir em placa de vídeo.

### Animação dos atletas: pé no chão, peso e olhar (23/12/2026, branch `claude/podio-prof-animacoes`)
- **Pé travado no chão** (`Athlete._plant`): no andar, trote e corrida a base dos dedos fica onde tocou o chão e solta
  com um passinho quando o ciclo a levanta; o quadril desce o que os ciclos gravados deixavam o corpo flutuar. Também
  vale com o corpo levado devagar (< 2,6 m/s) em movimentos de chão da lista `Athlete.PLANT` (guarda, espera, golpes).
  Escorregão medido na planta do pé: 13 a 22% da velocidade antes, 0 a 1% depois (`slide_test --planta`, `--sem`).
  `foot_lock = false` desliga num atleta. O que um esporte pede em `ik["pe_e"|"pe_d"]` tem prioridade.
- **Olhar** (`look`): vai e volta com atraso e não torce o pescoço para trás. O `Mover` olha para `watch`, senão para o
  contato da ação ou para `face` (`gaze = false` desliga); futebol, handebol, hóquei, basquete, vôlei e raquetes olham a bola.
- **Peso e vida:** respiração por cima de toda marionete (`Athlete._breath`, `breathe`); no `Mover`, quadril que se
  prepara antes do salto e cede na aterrissagem conforme a altura (`_dip`), inclinação ao arrancar, frear e fazer curva
  também sem `inert`, passos de ajuste sem patinar, respiração, troca de peso e quique nas posturas de espera, joelhos
  sobre os pés (antes caíam para dentro); espera em pé (`_stand`) de peito aberto e queixo alto.
- Custo (`tools/anim_cost.gd`, sem desenho, CPU desta máquina): 64 para 82 µs por atleta e quadro (22 atletas: +0,4 ms).
- Ferramentas: `tools/tira.sh PROVA SEGUNDO [semente] [câmera]` (quadros seguidos de uma prova, `PERTO=3`),
  `loco_shot.gd` (andar e correr de verdade pelo chão; `--sem`, `--para`, `--clip=`), `stance_shot.gd`, `anim_cost.gd`.
- Falta: IK do pé no relevo (só trava x e z; a altura é a do movimento), giro do quadril na troca de direção, queda
  com física, clipes novos do CMU para gestos (tênis, vôlei, defesa lateral) e uma caminhada menos cansada.

### Golfe fechado e provas de pista refeitas (23/12/2026, branch `claude/podio-prof-pista`)
- **Golfe** (`sports/golf.gd`): terminado o que a 0.7.0 deixou em andamento. Relevo, pisos que mudam a tacada (tee,
  pista, mato, areia, colar, green), tipos cheia, punch, flop, chip e, novo, putt de fora do green (colar ou pista a menos
  de 30 m), draw e fade em {l}{r}, leitura de queda, mapa com rota e onde a bola cai e para ({y}; `GOLFE_MAPA=1` abre no
  robô, para foto), grupo de três em cena, 3, 4 ou 6 buracos pela duração. Grama menos saturada e pista com faixas de
  corte. Prova renomeada para "Jogo por tacadas" (`esportes.json` e a linha do golfe em `regras.json`).
- **Pista** (`sports/race_track.gd`, cenário em `venue/props_pista.gd`, novo): 100 m e 110 m correm no prolongamento
  da reta (antes largavam dentro da curva). Largada: ajuste dos blocos (agrupado, médio, alongado), às suas marcas,
  prontos, tiro, reação no sensor (abaixo de 0,100 s é queima), cartão amarelo na primeira queima e vermelho na
  segunda (no real a primeira já desclassifica; dito na ajuda), rivais com reação e perfil próprios que também queimam.
  Corrida: tronco baixo até {up} erguer (faixa 20 a 32 m; 6 a 10,5 m nas barreiras), velocidade máxima, manutenção com
  cansaço, vento no anemômetro e no tempo, peito a 1 m da linha, foto-finish com milésimos quando empata no centésimo.
  Barreiras: pisadas previstas no HUD, {up}{down} alongam ou encurtam a passada, {a} ataca na pisada seguinte (segurar =
  passagem alta), 3 passadas mantêm a perna certa, barreira batida cai, duas batidas fortes seguidas derrubam.
  Revezamento: zonas de 30 m escalonadas e pintadas, marca de saída (curta, média, longa), receptora que sai na marca,
  {a} por baixo, {x} por cima, bastão no chão ({a} apanha), desclassificação fora da zona; a primeira perna larga nos
  blocos. `QUEIMA=n` faz o robô queimar as n primeiras largadas.
- Cenário: blocos com trilho dentado, pedais, sensor e cabo; barreiras com base em L, contrapeso e travessa listrada;
  juiz de partida (atleta com uniforme de árbitro, gestos de `PropsLutas`) no pedestal com pistola; quadro de tempo
  vivo, duas câmeras de foto-finish, juízes da chegada numa arquibancadinha, anemômetro com o vento, trilho e carrinho
  de câmera que acompanha a corrida, fiscais de barreira e de zona com bandeira, cubos de raia, cestos e fitas de marca.
- Robô (sementes 1, 2, 3): 100 m 1, 1, 3; 110 m 2, 8, 1; 4x100 3, 7, 2; golfe 2, 2, 2. Antes: 100 m 1, 1, 2; 110 m 2, 2, 3;
  4x100 1, 1, 1. As 111 provas passaram na semente 1, `pad_test` e `flow_test --dias=1` também. Só o robô jogou.
- Câmera de TV da reta com lente mais curta (`cam.tele = 2.4` em `_play`): com 3,0 o ponto fixo caía na torcida.
- Falta: eliminatórias e semifinal; receptora olhando para trás e troca de mão; gramado do estádio ainda vazio de
  aparelhos de campo; fotos-finish em imagem de linha (hoje é câmera na linha e milésimos); golfe com playoff de
  desempate e mais rivais em cena.

### Gestos de cada esporte (23/12/2026, branch `claude/podio-prof-gestos`)
- **Pé de apoio preso no chão durante a ação** (`Mover._pins`): o pé que a trilha de quadros-chave põe no chão fica
  onde pousou no mundo mesmo com o corpo andando; solta quando a trilha o levanta ou o corpo passa 0,5 m dele.
  `"livre": true` num quadro desliga (mergulho do goleiro). Vale para toda ação de `Mover.act`.
- **Futebol, handebol, hóquei** (`Plays.KICK`, `PASS_IN`, `HAND_SHOT`, `HAND_PASS`, `Plays.dive`, `team._stick_body`):
  chute com apoio ao lado da bola, perna que arma e acompanha alta; passe com a parte de dentro do pé; goleiro que
  dá o passo de impulsão, voa esticado de lado e cai sobre o lado; arremesso em suspensão com joelho alto e bola
  atrás da cabeça; passe de ombro; ombros e tronco que giram na tacada do hóquei (camadas da coluna).
- **Basquete**: arremesso em suspensão e lance livre por quadros-chave (`Basket.JUMPER`, `FREE_THROW`; os clipes
  antigos terminavam parados de braços soltos) e rebote com braços que sobem do balanço (`Plays.REBOUND`).
- **Vôlei**: levantamento com joelhos (o resto já era razoável; ver "Falta").
- **Raquetes**: saque do tênis próprio (`Strokes.SERVE`: lado para a rede, toss, troféu, raquete atrás das costas,
  batida no alto e perna de trás que sobe); direita em base semiaberta com giro de ombros e terminação por cima do
  ombro; esquerda com o pé direito cruzando. Valem para tênis, badminton, squash e mesa (mesma trilha).
- **Lutas**: quem toma golpe não baixa mais a guarda (o clipe antigo voltava à pose em pé): a cabeça estala para trás
  e de lado no rosto, o tronco dobra no corpo, e volta em 0,3 s (`fight.gd`, estado "dor"). Judô: seoi-nage com
  joelhos dobrados até o fim e tai-otoshi com trilha própria (perna estendida na frente das canelas).
- O instante do contato e a duração de cada ação não mudaram: as 111 provas (semente 1) terminam com os mesmos
  lugares de antes; `pad_test` e `flow_test --dias=1` passaram.
- Custo (`tools/gesto_cost.gd`, CPU desta máquina, sem desenho): durante o gesto, 80 a 87 µs por atleta e quadro
  contra 15 a 17 µs do clipe antigo (é o mesmo custo da postura parada, que já era marionete); fora do gesto, igual.
- Boxe: o tronco gira para o lado do braço que bate (camadas da coluna, `fight.gd`, estado "golpe").
- Ferramentas: `tools/gesto_shot.gd` (gestos isolados em grade, como o esporte os dispara; `--g=chute,passe,...`)
  e `tools/gesto_cost.gd` (custo). Fotos em `/mnt/project-files/podio/prof/gestos/{antes,depois}`.
- Falta: socos e chutes das lutas continuam os clipes do CMU (bons, mas sem pé de trás girando de propósito);
  cortada, saque e bloqueio do vôlei sem retoque; enterrada e bandeja sem retoque; badminton e mesa usam a mesma
  trilha do tênis (falta saque baixo de backhand do badminton e o saque da mesa); hóquei só gira o tronco
  (pernas seguem a postura); rúgbi e flag não foram tocados.

### Basquete e vôlei aprofundados (23/12/2026, branch `claude/podio-prof-quadra`)
- **Basquete** (`sports/basket.gd`): {l}+direção chama jogada (pick and roll, isolamento, corte pelo fundo, abrir para o
  três; os rivais chamam as mesmas em `_run_play` e passam para o rolador, o cortador ou o arremessador livre); defesa
  individual ou zona 2-3 ({l} na defesa; rival escolhe por quarto), ajuda quando o marcador é batido, troca no corta-luz
  ({y} numa janela de 0,75 s, senão o marcador fica preso). Arremesso pior correndo (`bal`) ou contestado
  (`_contested`), melhor de primeira; rebote de ataque volta o relógio a 14 (12 no 3x3); falta no roubo (mais por trás),
  faltas coletivas e bônus de 2 lances (5ª no 5x5, 7ª no 3x3). 3x3: check no topo do arco depois de bola morta,
  prorrogação até 2 pontos. `team.gd` ganhou só a opção `sprint_l`.
- **Vôlei** (`sports/volley.gd`, agora `class_name Volley`): rodízio de seis posições (`SEQ`, `_front`, `_home`,
  `_def`; líbero sempre no fundo, quem está na rede bloqueia, oposto e ponteiro do fundo atacam de trás da linha de 3 m,
  levantador do fundo não ataca de segunda); passe A/B/C define o cardápio do levantador (ponta, meio rápido, saída,
  pipe, china em {y}, bola alta em {x}); bloqueio simples na bola rápida, duplo ou triplo na alta. Praia: vento por
  partida (`wind`, `_drift`, peso por golpe em `fl.wk`), troca de lado a cada 7 pontos (o vento vira; a câmera fica),
  sinal de bloqueio nas costas ({l}: paralela, diagonal, finta e recua) com o parceiro defendendo o outro lado.
- **Gestos:** bandeja de dois tempos, enterrada de duas mãos e de uma pendurando no aro (`Basket.LAY/DUNK/DUNK1`);
  ataque e saque em suspensão, bloqueio, manchete e sinal (`Volley.SPIKE/BLOCK/DIG/SIGNAL`). `plays.gd` não mudou.
- **Cenário** (`venue/props_quadra.gd`, novo): banco com reservas, toalhas e garrafas, carrinho de bolas, juiz de linha
  com bandeira, quadrado de aquecimento, bandeira que tremula com o vento, cerca de lona. Basquete: mesa, bancos,
  placar e telão vivos, fotógrafos, três árbitros (dois no 3x3) que acompanham e sinalizam. Vôlei: segundo árbitro,
  juízes de linha, zona de ataque e 3 m tracejada, mesa, bancos; praia com cerca, bandeiras, guarda-sóis, rastelos.
- Falta: pessoa jogando (só o robô); formato em sets; substituições, tempos e desafio de vídeo; dois toques e
  invasão; violações do basquete (passos, 3 s, 8 s) e falta de ataque; a ajuda ficou longa (conferir na tela).

## O que falta, na ordem

<!-- falta -->
A frente "Aprofundar todos os esportes do Pódio" cuida dos itens 1 a 4 (regras, controles, modos, IA, equilíbrio e cenários).

1. **Uma pessoa jogar.** Tudo foi medido com o robô. O que mais precisa de mão humana: dificuldade, clareza da ajuda e
   ritmo das provas longas (pentatlo passa de 8 minutos, beisebol de 7, basquete de 6).
2. **Aprofundar** as provas que ainda estão no primeiro formato: fundo (`race_pace.gd`), times de `team.gd`, flag, rúgbi,
   rodas (`dirt.gd`, `skate.gd`), taco, slalom, surfe e vela. Skate: o robô raramente cai. BMX sem equilíbrio nem manual.
   Provas oficiais que faltam: as outras distâncias e categorias de peso, duplas, equipes, revezamentos de natação,
   velocidade e omnium no ciclismo de pista, contrarrelógio, ginástica por aparelho restante e fita por equipes.
3. Cenários: geometria e textura de arenas, torcida, cestas, grama e mobília.
4. Hipismo e pentatlo: os rivais são simulados em números (não aparecem na pista, a não ser um na pista de obstáculos e
   todos na corrida com tiro a laser); som de cascos; saltos do concurso completo no estádio.
5. Rosto de muito perto, mãos e barra das roupas (sem espessura) ainda são o ponto mais fraco dos atletas.
6. Vídeo do jogo e teste num PC com Windows, placa de vídeo e controle de verdade.
7. O exe sai com `bash tools/exportar.sh` e não vai para o git. Precisa de `version.txt` e `windows_release_x86_64.exe`, do
   `Godot_v4.7.2-stable_export_templates.tpz` (GitHub do Godot), em `~/.local/share/godot/export_templates/4.7.2.stable/`.

## Não verificado

- As faixas "real" do `fluxo_test` são estimativas de quem escreveu a ferramenta, não dados oficiais. As partidas são curtas, então
  algumas (posse no handebol, por exemplo) nunca vão bater com as de um jogo inteiro.
- Da 0.5: tudo foi visto só em foto, com vídeo por software. A queda nova do skate foi vista numa sequência forçada;
  a cerimônia, em cinco instantes; hipismo e pentatlo, em tiras de fotos e com o robô. Ninguém jogou essas provas à mão.
- Pessoa jogando, controle de verdade, desempenho em placa de vídeo real (até aqui só por software).
- Visual depois das mudanças: futebol, handebol, críquete, rúgbi, flag, vôlei de praia, park e BMX foram vistos só em uma foto
  cada, sem erro aparente. Hóquei, polo, lacrosse e 3x3 foram vistos em uma foto cada na 1.0. Barreira, cartões, escanteio, lateral, enterrada e
  rebote também não.
- Nenhuma partida foi conferida especificamente com expulsão.
- Críquete jogado por uma pessoa: só o robô jogou.
- Beisebol e softbol jogados por uma pessoa: só o robô jogou, e as fotos cobrem rebatida, arremesso e defesa, não o home run
  nem a escorregada na base.
- Os cristais dos collants depois do último acerto de posição não foram fotografados de novo.
- O `.exe` no Windows. O pacote 1.0.0 exportado para Linux, com o mesmo conteúdo, jogou três provas sem erro; o Wine daqui não abre nem o
  executável oficial do Godot, então o do Windows só pode ser testado num PC.

## PR #290

Existe um PR antigo, o #290 ("Pódio 1.0.0", branch `claude/project-thread-ddmyl1`), que partiu da 0.2.0 e entra em conflito
com a `main`. Esta 1.0 substitui aquela: dele só vieram os dados de masculino e feminino. O dono precisa fechá-lo.

## Origem dos materiais

- Movimentos: CMU Motion Capture Database (uso livre) e Universal Animation Library do Quaternius (CC0).
  Ver `tools/content/gerar_clipes.py`.
- Corpos, cabelos e roupas de base: MakeHuman (CC0). Ver `assets/humanos/makehuman/LEIAME.md`.
- Bandeiras: flag-icons (MIT). Fonte: Barlow (OFL). Sons, texturas e placas: gerados em `tools/content/`.
- Água: copiada de `mare-da-ilha/pacote-agua`, branch `claude/project-thread-0ego41`.

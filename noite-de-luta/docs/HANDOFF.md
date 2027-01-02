# CagePulse MMA — nota de passagem

**Vai continuar o trabalho agora? Comece pela [PASSAGEM.md](PASSAGEM.md):** estado da 4.23, pendências e próximo passo.

## Rodada 293 de 02/01/2027 — CagePulse MMA 4.63.0 (versionCode 328) — O salto para o nível de console

Doze frentes juntas na `claude/project-thread-v58a7x` (PR #388). Base na 4.62.0. Cada frente tem o seu guia:

| Frente | Guia |
| --- | --- |
| Imagem, sangue, luz, torcida, som, opções gráficas | [IMAGEM_PC.md](IMAGEM_PC.md), [AUDIO.md](AUDIO.md) |
| Animação, golpes, chão, clinch, pés e quadril | [ANIMACAO_463.md](ANIMACAO_463.md) |
| Jogabilidade e motor | [JOGABILIDADE_463.md](JOGABILIDADE_463.md) |
| Como os lutadores de verdade se comportam, semana da luta, memória do mundo | [COMPORTAMENTO_REAL.md](COMPORTAMENTO_REAL.md), [CONTENDER_SERIES.md](CONTENDER_SERIES.md) |
| Transmissão, entrada, árbitro e cabine | [TRANSMISSAO.md](TRANSMISSAO.md), [CENAS_DE_TV.md](CENAS_DE_TV.md) |
| Interface e menus | [INTERFACE_CARTAZ.md](INTERFACE_CARTAZ.md) |
| Modo atleta e academia 3D | [MODO_ATLETA.md](MODO_ATLETA.md) |
| Edição e mods | [MODS.md](MODS.md) |
| Cinturões 3D | [CINTUROES.md](CINTUROES.md) |
| Lutas históricas, Reinado e Grand Prix | [MODOS_DE_JOGO.md](MODOS_DE_JOGO.md) |
| Carreira de boxe | [CARREIRA_BOXE.md](CARREIRA_BOXE.md) |

- Dirigente, locutor e entrevistador vestem paletó de pano: molde do moletom em `shirt_3d.gd`, desenho `piece == 3` em `shirt.gdshader`. As moças da placa usam `glam` em `human_skin.gdshader`.
- Moças da placa pelas cinco fotos do dono: o sorriso com dentes vem de `look.mood` em `tv_card_3d.gd` e a testa relaxada de `mood` em `human_3d.gd`; cabelo em `ring_cast.gd` (`corte`, com `alto` para a risca arrumada de `hair_fall.gd`); top em V e malha fosca em `promo` de `human_cloth.gdshader`. Sem o fio solto na sobrancelha (`human_strands.gd`).
- Nomes de gente por país, povo, década e sexo: `docs/NOMES.md`. Mudou o sorteio, então as provas que sorteiam atleta viram outro corpo.
- `tools/cenas_filme.gd` espera a leitura dos retratos antes de filmar.
- O material pesado do PC mora em `pc/` e não vai no APK nem no AAB.
- Nada foi testado em celular de verdade nem em um PC com placa de vídeo. O aparelho do dono é um Galaxy A56.
- O sangue ficou realista. O questionário de classificação da Play Store precisa ser respondido de novo marcando sangue realista antes de mandar esta versão. A faixa de 16 anos no Brasil comporta isso.
- O retrato lido ainda não entra numa luta que começa antes de ele ficar pronto: nela o corpo segue a ficha (`FightStage2D.setup`), e o cabelo pode mudar na luta seguinte. As telas de antes da luta já pedem a leitura.
- Elencos prontos em `data/world/elencos_*.bin`: mudou o gerador ou o elenco, rode `tools/elencos.gd -- --gravar`. Os corpos do PC (`data/elenco3d`, fora do git) saem de `tools/assar_elenco.gd`.

### Seleção de lutador mais rápida

Branch `claude/project-thread-p09umv`. A versão e o código do APK não subiram.

- **Só a foto.** A pedido do Eduardo (02/01/2027), o cartaz da seleção usa só a foto dos atletas, no celular e no PC: `MatchPoster.table(solo, true)`. Vale também no Fliperama, no Torneio e no Reinado, que usam a mesma tela. Nenhum corpo 3D é montado ali. Os cartazes da carreira, do boxe e do Duelo de estilos continuam com o corpo.
- **Troca.** A foto da lista entra na hora (`Portrait.draft`) e a grande toma o lugar dela assim que fica pronta. Com a escolha parada por 0,3 s, `select_screen._settle` prepara as fotos dos vizinhos e a leitura do rosto que a luta 3D usa. Sem essa leitura, a luta começa com o rosto da ficha.
- **Conserto.** `corpo.gdshader` ignorava a opacidade: nos cartazes com corpo, quem saiu ficava na tela com o nome de quem entrou.
- **Lista.** Três rostos são preparados ao mesmo tempo (`_list_slot` em `portraits.gd`) e a conta de `portrait_traits.gd` caiu de 127 para 19 ms. Os próximos da lista e os pesos vizinhos saem aos poucos, e o menu já deixa prontos os da última mesa (`select_screen.foresee`).
- **Medição**: `tools/selecao_tempo_runner.gd` (`--pc`, `--fotos --out=PASTA`). No servidor, sem placa de vídeo, com tela de celular: a foto do próximo atleta troca em 5 a 8 ms; rostos ao abrir, de 10,9 s para 1,8 a 2,9 s; ao passar para o peso de cima, de 8,2 para 0,1 s.
- **Medindo no servidor.** Um quadro de 1,2 a 1,5 s aparece em geral uma vez por medição. A pilha mostra o tempo dentro da LLVM, que é o desenho por software (llvmpipe) gerando código para um shader. Com placa de vídeo esse passo não existe; falta confirmar num aparelho de verdade.
- Nada foi testado em celular de verdade nem em um PC com placa de vídeo.

### A cabeça do rival

Sobre a `claude/project-thread-v58a7x`. A versão e o código do APK não subiram. [Como funciona e como medir](CABECA_DO_RIVAL.md).

- O rival da luta jogada guarda a luta inteira: como quem joga responde, por onde começa, em que compasso e o que tenta no
  chão. Antes esquecia tudo a cada clinch, queda e round.
- Explora o vício de cada um, arma iscas, larga o que não rende e aperta no fim de round parelho. Variar desfaz a leitura.
- O canto avisa quando você foi lido, e o próximo rival da carreira estuda a fita (`vida.fita`).
- Luta simulada e assistida não mudaram. Prova: `rival_mente_probe`.
- Para repetir as provas do CI fora dele, use `CAGEPULSE_ATLETAS=referencia`. Sem ela, várias provas de corpo e passo falham à toa.


### Replay e melhores momentos na pausa

Branch `claude/project-thread-ddyjrl`, sobre a `claude/project-thread-v58a7x`. A versão e o código do APK não subiram. [Comandos e como funciona](REPLAY_PAUSA.md).

- Duas linhas novas na pausa do MMA, do boxe e do treino. O replay tem velocidade, quadro a quadro, nove câmeras e câmera livre; os melhores momentos passam sozinhos.
- Quem grava é `FightTape`, no `_record` do palco. Campo novo no quadro de gravação precisa ser dado simples, nunca objeto.
- Corrigido: pular a entrada na vista geral da arena deixava a grade na frente da câmera a luta inteira.
- Duas provas novas na automação: `replay-pausa` e `replay-pausa-boxe`.
- Nada foi testado em celular de verdade nem em um PC com placa de vídeo.

### Modo atleta (frente 9)

- Carreira de atleta refeita por dentro: academia 3D, sparring jogado, campeonato amador, família, empresário, patrocínio costurado no corpo, promoção da luta, Contender Series, viradas e despedida. [Guia](MODO_ATLETA.md).
- A aba Propostas virou **Celular**. `athlete_screen.gd` saiu.
- O relatório de `fight_training.gd` diz quem venceu o round (`winner`), e `sparring_screen.gd` esconde "Mais um round" quando a carreira pede um round só (`one`).
- Uns 4 mil textos novos em inglês e espanhol, sem revisão de falante nativo.

### Interface e menus em cartaz e fita (frente 8)

Branch `claude/project-thread-81073x`. A versão e o código do APK não subiram. [As peças e as regras](INTERFACE_CARTAZ.md).

- Todas as telas fora da luta foram redesenhadas: menu, Assistir, opções, pausa, empresário, presidente, modos, boxe rápido, notícias. Os fundos feitos por IA saíram; entraram fotos da arena e da academia do próprio jogo.
- Opções gráficas: 33 ajustes, iguais na pausa e no menu. O que cada um faz na imagem está em `scripts/core/graphics_options.gd`.
- A primeira luta rápida abre em 0,25 s (eram 20 s). Do LUTAR ao sino, 3,4 s; da revanche ao sino, 1,4 s. Medido no servidor, pela prova `gongo`.
- `Promotions.org_key` dá a marca certa às noites do KSW, Oktagon, ACA e RIZIN.
- `ExhibitionRoster.settle()` espera a leitura dos elencos quando o jogo fecha; antes ele caía se fosse fechado logo depois de abrir.
- `assets/brand/ufc/{noite,ouro,vermelho,versus,cinturao,cinturao_ombro}.png` são do dono. Nenhuma tela usa mais, e ficaram guardados.
- Nada foi testado em celular de verdade, em tablet nem em um PC com placa de vídeo. Inglês e espanhol não foram conferidos tela a tela.

### Carreiras de boxe: boxeador e empresário

Frente 12 da 4.63, sobre a `claude/project-thread-v58a7x`. A versão e o código do APK não subiram. [Como funciona](CARREIRA_BOXE.md).

- Boxe → Carreira abre a porta com Boxeador e Empresário. A carreira antiga virou Carreira rápida e o arquivo dela não muda.
- Mundo próprio de umas 850 pessoas em 21 categorias (`scripts/systems/boxing_life/`), arquivos novos `boxe_boxeador.cpb` e `boxe_empresario.cpb`.
- 142 histórias e todos os textos em português, inglês e espanhol.
- Duas provas novas na automação: `boxe-carreiras` e `boxe-carreira-jogada`.
- Nada foi testado em celular de verdade nem em um PC com placa de vídeo.

### Lutas históricas, Reinado e Grand Prix numa noite só

Base na 4.62.0 (`f81bdc78`). A versão e o código do APK não subiram: quem junta as frentes da 4.63 faz isso. [Como funciona cada modo](MODOS_DE_JOGO.md) e [o estudo que pediu os modos](ESTUDO_JOGOS_MMA.md).

- Lutas históricas: 386 noites com dia, arena, cartel e atletas da época, três objetivos de cada lado, início no round decisivo e comparação com o que aconteceu.
- Reinado: defesa de cinturão sem limite, com desafiante e data escolhidos, corpo que só o tempo cura e parada quando o jogador quiser.
- Grand Prix numa noite só: o dano vai de uma luta para a outra, e um reserva entra no lugar de quem não consegue voltar.
- `historia_real.json`: método e round das lutas de cinturão de 2026 conferidos com as carreiras, e cartel da Amanda Nunes por método. A impressão de 26 semanas é a mesma.
- O menu ganhou duas entradas por `ModeCards`. A frente dos menus pode desenhar do jeito dela.
- Nada foi testado em celular de verdade nem em um PC com placa de vídeo.

### Saída do canto andando

Base na 4.62.0, na mesma branch das Lutas históricas. Pedido do dono com foto: no começo do round o atleta vinha com o tronco para a frente e os dois pés atrás do quadril.

- Do sinal até o alcance do outro cada um anda com passada gravada e pé pisado (`corner_walk_3d.gd`). [Como funciona](LUTA_3D.md#do-canto-até-o-outro).
- A volta em torno do outro, o passeio da dupla e os passos de medir distância esperam os dois chegarem (`FightStage2D._arrived`).
- `andar_probe -- --modo=canto` mede oito atletas, de 52 a 120 kg, com limite para cada um. A 4.62.0 reprova nos oito. A prova entrou na automação.
- Na entrada de queda o calcanhar sobe aos poucos desde que o joelho está a um palmo da lona (`Clinch3D._kneel_down`). Antes ele só subia com o joelho já pousado, e a separação dos corpos podia pousar o joelho no mesmo quadro.
- `andar_probe`, nos modos com direcional, e `direct_stage_probe` agora esperam a saída do canto antes de passar comandos ao motor, como a tela da luta já fazia. Os limites não mudaram.
- Nada foi testado em celular de verdade nem em um PC com placa de vídeo.

## Em aberto — Luta rápida, Competição, Noite e Arcade

[Como funciona cada modo](MODOS_DE_JOGO.md). Entra depois da 4.23.0 e junto dos controles novos. A versão ainda não subiu.

## Rodada 292 de 01/01/2027 — CagePulse MMA 4.62.0 (versionCode 326) — Lutas realistas

Base na 4.61.1 (PR #384, contido aqui). [Prompt para quem seguir](PROXIMO_PASSO_463.md), com o pedido do dono e o que falta.

- Movimento em pé: no passo de luta o pé pousa à frente do corpo, a bacia fica entre os pés e ninguém afunda ao andar. `andar_probe` mede passada, joelho, pé e bacia.
- Golpes: o dano se acumula antes de derrubar, a sequência repetida perde força e cansa, e o estalo toca só no golpe cheio (`abuso_jogo_probe`, `dano_ritmo_probe`). `toque_probe` mede na luta se o golpe que conta encosta. O corpo deixa de valer como abaixado assim que a esquiva termina.
- Corpo: suor que encharca, boca aberta sem fôlego, íris inteira sob a sobrancelha, rosto fora da sombra. Cabelo sem falhas, linha da testa medida, barba fechada na mandíbula e pele escura sem manchas nos atletas reais. `Portraits.VERSION` subiu a 121.
- Início e fim: os dois saem do canto, o resultado sai no meio do octógono com o árbitro no chão, e a comemoração é sempre a do lutador.
- Chão: entre os golpes, quem apanha se fecha em casulo (`_shell` e `_cower` em `mat_3d.gd`) e quem bate olha para onde bate.
- Luta rápida: o campo Apresentação escolhe Completa, Só no octógono ou Direto ao sino. O placar ficou maior e com placa escura.
- Windows: só 3D (`AppSettings.only_3d()`), com as câmeras Transmissão, Perto e Alta (tecla V). A imagem 3D de cada atleta da seleção fica guardada em `user://elenco3d` e abre em cerca de 30 ms na segunda vez. Os vizinhos da roda são preparados antes. `tools/assar_elenco.gd` prepara `data/elenco3d` para ir no pacote, antes de `tools/export_windows.py`. O pacote ainda não foi gerado com ela.
- Passada calibrada em dados limpos nas quatro direções (`andar_probe`) e na guarda (`pernas_tremor_probe`, 2,58 passos por segundo). Quem vai chutar solta a base em dois tempos, para o pé de apoio não escorregar. Corpos que ainda se atravessam na queda separam mais depressa (`HASTE` em `solid_bodies_3d.gd`), menos com a pegada nas costas.
- O corte de caminho usa a velocidade do comando (`ACROSS`), e a dupla anda na tela a 80% dela (`DRAWN`), menos durante a esquiva. O chicote contorna as costelas na volta (`ShinContact.whip`), a canela bloqueada encosta no antebraço, e o cotovelo muito torcido no chão se solta mais depressa. `WORN` ficou em 1,50 para o portão de dez anos.
- Provas: rode cada uma com `XDG_DATA_HOME` vazio. As preferências salvas por uma captura mudam o resultado de várias. `biomecanica` usa `FightEngine.flat_chin` para medir as mesmas lutas de antes do dano novo, e 59 s em vez de 55 s por causa da saída do canto. `reel_probe` distingue dois lances de clinch no mesmo instante pela força. Nenhum limite mudou.
- Nada foi testado em celular de verdade nem em um PC com placa de vídeo.

## Rodada 291 de 01/01/2027 — CagePulse MMA 4.61.1 (versionCode 325) — Mão no fim do soco

- Quando um soco acabava e o próximo golpe começava, a mão que voltava passava da guarda e retornava (até 0,53 U em um quadro). `limb_flow_3d.gd` não herda mais a velocidade do golpe e entrega o membro aos poucos quando um golpe começa. `impact_sequence_probe` mostrou o defeito e voltou a 0,09 U, o valor da 4.60.0.

## Rodada 290 de 01/01/2027 — CagePulse MMA 4.61.0 (versionCode 324) — Imagem, movimento e encostos

Base em `849a395`, a 4.60.0. Pedido do dono: a imagem, as animações e a movimentação tinham ficado um pouco piores depois da 4.48.0. A comparação foi feita com a mesma luta, semente e câmera nas duas versões.

- Imagem: saíram a névoa azul, o contorno branco nos corpos e o desfoque do fundo que apagava a arena. A luz principal voltou a modelar o rosto e o tronco (`FILL`, `KEY`, `RIM`, `AMBIENT` e `HOUSE` em `fight_view_3d.gd`), a pele seca brilha menos e a suada mais. `Portraits.VERSION` subiu a 120.
- Movimento: `limb_flow_3d.gd` é o último passo do braço que não está batendo, em pé, e também da perna no clinch e no chão. Nenhuma mão ou cotovelo acelera além de um teto. A guarda balança como na 4.48.0 com cerca de um terço a menos de tremor. O tronco no clinch ganha e perde velocidade aos poucos (`HEAVE` em `apart_3d.gd`). Durante a queda esses dois limites ficam desligados, porque o membro freado entrava no corpo do outro.
- Golpe e nocaute: a cabeça responde mais ao golpe limpo e forte. Quem apaga solta o pescoço, a cabeça cai até a lona e ninguém fica equilibrado de lado sobre um ombro.
- Encostos: os corpos no chão separam mais depressa (`solid_bodies_3d.gd`), o gancho de cima no mata-leão volta a encostar na coxa (`_hold_hooks`) e a fita não corrige de novo o cotovelo que já foi ao ar (`_straight` com `taped`). `corpos_probe` (kimura e quedas) e `back_control_3d_probe`, que falhavam na 4.60.0, passam sem mudança de limite.
- A simulação não mudou: a impressão de 26 semanas é a mesma.

## Rodada 289 de 01/01/2027 — CagePulse MMA 4.60.0 (versionCode 323) — Chutes

- [Comandos e resultados](CHUTES_460.md). O modo Jogo mede alcance, apoio, ângulo e tempo para recuperar a base nos 52 chutes. A simulação de 26 semanas manteve a impressão de referência.
- A perna usa trajetórias de preparação e retorno diferentes no circular, no frontal e no lateral. O antepé acompanha o giro e as mãos protegem o rosto e equilibram a rotação. A escápula acompanha o alcance sem alongar o braço. Ao sair após a parada do árbitro, o vencedor conserva o sentido da separação.
- Entraram quatro provas na automação. No giratório, medir a distância ao tronco evita confundir um toque na luva com o impacto do calcanhar no corpo. O maior giro do apoio em um quadro a 60 Hz caiu de 157,3° para 12,7° no giratório. A sobreposição máxima nos 28 lances de contato ainda chega a 4,6 cm no chute baixo.
- O CI da 4.59 apontou sobreposição ao entrar no controle lateral antes da kimura. Nas duas versões o caso M77 passou localmente com 6,2 cm. Conferir a execução remota sem mudar o limite de 10 cm.

## Rodada 288 de 01/01/2027 — CagePulse MMA 4.59.0 (versionCode 322) — Golpes, octógono e cor

- [Comandos e provas](GOLPES_459.md). Recuo + Técnica + membro no modo Jogo de MMA aciona jab chicote, soco bolo, chute de contenção e chute brasileiro. O rival também usa as variações. A fita registra o campo opcional `tecnica` para as trajetórias em 2D e 3D. A impressão de 26 semanas da simulação continuou igual.
- A imagem 3D ganhou uma tabela de cor 33³, transição entre entrada, câmera alta e reprise e ajustes de luz, suor e relevo muscular. `Portraits.VERSION` subiu a 119. Lona, postes, ferragens e elos acompanham os diferentes tamanhos de jaula.
- No controle lateral, mudou a direção do cotovelo de quem está por baixo, mantendo a pegada. O excesso de rotação na troca 2 → 3 caiu de 1,47 para 0,41 rad. O teste de especiais sem janela agora evita gerar retratos durante a inspeção das chaves.
- A automação ganhou provas dos comandos, das trajetórias, do acabamento da arena e da cor. Os testes locais de 29 posturas e 31 casos de contato M77 passaram. A sobreposição de 11,2 cm na entrada da lateral vista no CI da 4.58 não se repetiu localmente com nenhuma das duas versões. Conferir de novo na automação.

## Rodada 287 de 01/01/2027 — CagePulse MMA 4.58.0 (versionCode 321) — Tecidos, luvas e apoios

- [Materiais e provas](TECIDOS_458.md). As barras reagem ao ar, à coxa e à lona. O cós distribui a tensão entre as pernas. A trama, o pesponto e o brilho úmido variam por material. `Portraits.VERSION` subiu a 118.
- A espuma da luva de MMA comprime separadamente em cada mão. A grade flexiona entre os postes e a lona mostra o peso nas áreas de apoio. Os efeitos de contato usam as poses finais e respeitam a redução de movimento.
- A guarda recupera o apoio na descida do bloqueio. O clinch conserva as marcas na lona ao girar a dupla. A joelhada curta em 2D e o giro do quadril no chute ao corpo em 3D acompanham o alcance.
- Nas quedas de costas, o joelho absorve parte do impacto e as pernas soltas perdem velocidade. A prova de nocaute passou com 32 casos de cabeça e 10 de corpo e perna.
- A automação ganhou provas de tecido, luvas, pressão da arena e transição de guarda em 2D e 3D.

## Rodada 286 de 01/01/2027 — CagePulse MMA 4.57.0 (versionCode 320) — Corpos e rostos

- [Físicos e medidas](FISICOS_457.md). A criação em A Chamada e a seção Corpo do editor ganharam seis físicos e o modo Automático. O estúdio deixa girar o atleta, observar o tronco, trocar de opção e cancelar. A escolha acompanha o save em `look.physique`.
- A distribuição de massa varia com a semente visual. Corpos medidos e ajustes manuais têm prioridade. A pele responde ao esforço, os rostos fictícios têm planos distintos e a luz acompanha a câmera. `Portraits.VERSION` subiu a 117.
- A luva contorna a coxa na defesa de queda. Na aterrissagem, a correção do calcanhar preserva o joelho de apoio e o comprimento dos ossos. A prova da grade cobre as quedas dos dois lados em 684 quadros.
- A automação ganhou provas de variedade corporal e de relevo do rosto. A campanha verifica o cancelamento, a confirmação e a conservação do físico depois da luta. O ensaio curto com `--so-fisico` mede a visibilidade da confirmação e exercita o giro da prévia 3D.

## Rodada 285 de 01/01/2027 — CagePulse MMA 4.56.0 (versionCode 319) — Pêndulo, clinch e comemorações

- [Comandos e provas](LUTA_456.md). No controle direto, o jab pode cortar o ataque, o pêndulo favorece a resposta por dentro e o rival reconhece séries repetidas. No clinch entram a disputa da nuca, a esgrima de braço, o giro apoiado, a joelhada com puxada e o calço no tempo do bloqueio.
- Ombro e guarda acompanham o golpe. A disputa de cintura tem passos alternados, correção dos apoios na descida e sombras entre os antebraços, o rosto e o couro das luvas.
- A criação em A Chamada e o editor permitem escolher a assinatura. O resultado e o cinema deixam rever as dez comemorações. Os índices antigos de `look.victory` continuam válidos. O pedido da noite só existe no palco. A entrevista espera o fim do gesto.
- A automação ganhou `boxe_pendulo_probe`, `clinch_jogado_probe`, `peso_clinch_probe` e `vitoria_acrobatica_probe`. Os testes de campanha também verificam a preferência e a entrega única do resultado.

## Rodada 284 de 01/01/2027 — CagePulse MMA 4.55.0 (versionCode 318) — A Chamada

Base em `0e30796`, a 4.54.0. O [guia da campanha](CAMPANHA_455.md) descreve as escolhas, a retomada e as provas.

- Campanha aparece no menu de celular e PC. Há oito capítulos, dois finais, seis cenários 3D e cenas com respostas na coletiva ou na balança.
- O atleta carrega o treino, o desgaste e o cartel. A escolha de proposta controla a semana, a arena, a bolsa e o confronto. O circuito regional e a seletiva têm produção menor.
- A entrada espera o sino para passar o controle ao jogador. O resultado atualiza a campanha antes da reprise, em arquivo separado das carreiras e com cópia recuperável.
- A fila de retratos invalida a imagem mesmo quando o menu já fechou. A automação inclui provas do motor e da tela da campanha com perfis isolados.

## Rodada 283 de 01/01/2027 — CagePulse MMA 4.54.0 (versionCode 317) — Entrada, câmera, árbitro e luz

Base em `7a03df6`, a 4.53.0. O [guia da transmissão](TRANSMISSAO_454.md) descreve os perfis, as capturas e as medições antes e depois.

- A caminhada ganhou gestos próprios, sombra, esquiva e desaceleração na base do atleta. Os planos do corredor passam pela equipe e revelam a escada. A ficha sai antes da encarada e a câmera abre para o toque de luvas. A vitória considera a mão erguida.
- O árbitro alterna o olhar, articula a boca e sinaliza a interrupção depois de separar os atletas. A corrida respeita o limite também em profundidade. A apresentadora acompanha a passada com os ombros.
- O novo refletor segue os participantes das cenas. Em Alto e Ultra com cinema, o facho leva em conta a profundidade da cena em OpenGL e Vulkan. A iluminação de combate volta ao pular a cerimônia.
- A verificação automática inclui presença na entrada, direção de cenas, arbitragem e luz de palco. A medição de pixels exige tela. A simulação e o formato dos saves permanecem iguais.

## Rodada 282 de 01/01/2027 — CagePulse MMA 4.53.0 (versionCode 316) — Comandos, contato e resposta no chão

Base em `5ded902`, a 4.52.0. O [guia de jogabilidade](JOGABILIDADE_453.md) traz comandos, condições e resultados pareados. A reforma vale no controle direto. O formato das carreiras permanece igual.

- A guarda registra um toque entre dois passos do motor. Um novo aperto cancela a pancada que ainda espera. Aparo, esquiva e sequência treinada admitem pedir a próxima mão durante o retorno. A pista verde ou dourada respeita a base do atleta, o alcance, o comando e a opção de dicas.
- Cotovelo, joelho, gancho e uppercut dependem da distância entre os corpos. A extensão, a saída lateral, a velocidade de aproximação e o desgaste da guarda determinam quanto do golpe entra. No ensaio com dois atletas de 178 cm, os acertos desses golpes a 1,06 m passaram de 86 para zero em 256 tentativas. A 60 cm ficaram em 108.
- O rival guarda por alguns segundos as defesas mostradas e as famílias de golpes que já saíram. Muda o alvo e a saída conforme a leitura, a escola e o apoio. Variar a linha ou esperar quebra a repetição.
- Defender o martelo de quem levantou o tronco abre uma tentativa de saída. A pressão, a grade e o fôlego afetam a ponte. Na troca de chave o arco percorre a distância entre as pegadas. Quatro novas provas na integração cobrem os comandos, o contato, o rival e o chão. Nos ensaios, 58 dos 58 diretos pedidos após o aparo saíram e as raspagens após 90 defesas passaram de 30 para 46.

## Rodada 281 de 01/01/2027 — CagePulse MMA 4.52.0 (versionCode 315) — Guarda, impacto e luz da arena

Base em `3a1c166`, a 4.51.0. Mantidos o motor de resultados e o formato das carreiras. O [estudo do movimento](MOVIMENTO_452.md) reúne as amostras, os limites e os comandos de reprodução.

- A carga dos pés orienta o ombro da frente. Coluna, nuca e luvas amortecem as trocas de postura. Peito e costelas seguem a mesma inspiração.
- A têmpora atingida determina o giro e a primeira luva de proteção. Mandíbula, pálpebras, bochechas e expiração distinguem toque, raspão, bloqueio e golpe limpo. A reprise conserva o lado.
- A defesa do chute no corpo recupera o cotovelo do quadro anterior. A meia-volta acompanha o calcanhar no giratório. No controle das costas, a separação das malhas preserva o encaixe das pernas.
- A transmissão em tela larga usa uma lente mais longa. O foco acompanha cabeça, luvas e pés. Luz da treliça, trama da lona, tribunas, cabelo e suor receberam ajustes. A ferramenta de filmagem confere o relógio após cada quadro.

## Rodada 280 de 01/01/2027 — CagePulse MMA 4.51.0 (versionCode 314) — Corpos, materiais e apresentação

Base em `4350611`, a 4.50.0. Sem mudança de formato dos saves. O [estudo dos atletas](ATLETAS_451.md) traz os enquadramentos, a comparação e os comandos para repetir as provas.

- **Corpo.** O peitoral agora encontra o esterno e o braço sem dobrar a malha sobre ela mesma na amostra. Em 16 atletas de oito categorias, repouso, guarda e extensão, 731 dobras acima de 90° caíram para zero. O perfil do atleta controla também a transição do pescoço ao ombro, o dorso, o tríceps e o contorno da perna.
- **Pele.** A sombra debaixo da escápula se desfaz ao levar o braço à frente. A textura de pigmento, a rugosidade, o brilho do suor, a luz nas orelhas e as linhas do abdome acompanham a pose. Em close, o olho reflete a luz através da abertura da pálpebra. A expressão do retrato cede ao gesto de luta. A trança acompanha o plano das costas.
- **Equipamento.** Os tecidos têm tramas e reflexos distintos. As luvas variam o acabamento entre couro, reforço, velcro, gaze e fita. A prova isolada de material manteve a contagem de chamadas de desenho e de primitivas em dez quadros M77 e dez F57.
- **Cenas.** Na seleção, a guarda libera os olhos e a cor de cada canto fica no contorno. Na apresentação, a lente longa se aproxima quando o locutor chama o atleta. A placa com o cartel entra e sai junto com o nome. No PC avançado, a lente preserva o atleta em foco e reduz a luz das arquibancadas.
- **Movimento.** Corrigidas as falhas de `striking_arc_probe` e `quadril_probe` da 4.50. A trajetória de volta do reto solta a luva antes da guarda, e a inércia adicional da passada fica na vertical. Mantidos os limites de contato, fluidez e postura.
- **Limites.** Na sequência de 32 quedas, a rotação máxima após o primeiro apoio foi de 37,65° e o rebote de 2,53 cm. Em desaba 1 a cabeça tocou a lona em 1,40 s e a perna se afastou 5,05 U. A amostra passou com essa exceção. Validado em Linux com renderização por software. Os testes em hardware Android e Windows seguem em aberto. O APK para testes atualiza a instalação separada da 4.50.

## Rodada 279 de 01/01/2027 — CagePulse MMA 4.50.0 (versionCode 313) — Movimento, arena e edição de PC

A 4.48.0 já está na main em `b7c009f`. A 4.49.0 está preservada em `ff83f0a`. Mudanças desta rodada sobre a 4.49.0, sem alterar o formato dos saves ou a simulação de carreira.

- **PC.** Modo em foco ocupa a faixa vermelha. O direcional, as setas e o mouse trocam o cartaz e a ação. Enter ou A abre a seleção. Em Luta rápida, Y abre Boxe × Wrestling com a dupla M77 montada. X abre a demonstração. Q e E ou os botões de ombro percorrem as capas. A escolha de carreira, o cabeçalho e as opções usam a mesma sinalização. A foto da seleção usa a malha do atleta em guarda, com resolução extra até o limite do perfil máximo. Ao confirmar, o atleta vira para o rival. A tarja de luta com teclado ou controle mostra os dois fôlegos, a reserva de explosão, o tempo e o round. A câmera em pé reserva a base do quadro para ela. O toque conserva o relógio no canto.
- **Passos.** O palco deixava a lona e os quadris somarem parte do mesmo giro. Agora o corpo muda de sentido antes de a câmera completar o movimento. A prova `passos_palco_probe` compara os dois cantos a 30 e 60 Hz. O erro quadrático médio de orientação do eixo entre os quadris caiu de 27,63–28,44° para 0,66–1,11°. O pico de aceleração angular da lona a 60 Hz foi de 99 para 4,96–5,40 rad/s². A saída nos primeiros 200 ms encurtou de 0,49–0,54 para 0,33–0,42 U. Os 1.980 registros de distância do motor coincidiram. A guarda baixa cobre as costelas e a esquiva guarda a direção escolhida. A reprise interpola os novos sinais quando eles existem.
- **Fluidez.** Em `fluidez_3d_probe`, dez golpes por frequência, os tempos de contato passaram a 30 e 60 Hz. A 60 Hz a aceleração dos punhos em guarda, relativa ao tronco, caiu de 0,778 para 0,407 g na média e de 41,75 para 12,15 g no pico. O percentil 90 no recolhimento passou de 11,65 para 8,80 g. A velocidade máxima da mão passou de 8,86 para 8,22 m/s. O pico isolado de aceleração da bacia subiu de 11,38 para 12,25 g. A 30 Hz o percentil 90 da guarda caiu de 1,57 para 0,94 g. Para comparar a base com as sondas desta rodada, use `-- --medir` em fluidez e `-- --referencia` em passos.
- **Clinch.** A CI do commit anterior revelou que o antebraço atravessava o braço rival ao subir para o colar na grade. A mão agora descreve um arco entre os mesmos apoios. Em `corpos_probe -- --so=clinch --golpe=grade`, o pior ponto do M77 passou de 6,54 para 4,9 cm. F57, M57 e M120 também passaram, com máximo de 5,8 cm nas quatro duplas e teto inalterado de 6,5 cm. Em uma verificação adicional dos quadros de 155 a 209 do M77, incluindo os ímpares que a sonda regular pula, o pico foi de 6,11 cm no quadro 187.
- **Quedas.** Durante o desenvolvimento a freada duplicada do pé interrompia a queda do M120 desaba 3. A versão final aplica a freada fina só na malha. O ombro toca a 0,78 s e a cabeça a 0,80 s. Nos 32 casos medidos pelo protocolo da rodada 278, os máximos foram de 34,74° e 2,49 cm, contra 33,31° e 2,39 cm na 4.49.0. As duas séries passaram sem alterar os limites. Ainda há um caso fora da faixa comum, desaba 1 com afastamento da perna de 6,27 U.
- **Imagem.** A arquibancada recebe luz por setor. A pele, a lona e o cetim respondem de forma distinta aos refletores. No PC avançado a luz da galeria e o contraste por profundidade separam a dupla do público. Isolando os gráficos com o mesmo golpe e câmera da 4.49.0, o perfil Desempenho manteve 97 chamadas de desenho, o Equilibrado passou de 143 a 144 e o Alto em Forward+ de 205 a 206. Captura no Godot 4.7.2 em Linux com llvmpipe. Os números não medem FPS de placa dedicada ou de aparelho Android.
- **Testes.** `godot --headless --path . --script res://tools/fluidez_3d_probe.gd` e `godot --headless --path . --script res://tools/passos_palco_probe.gd`. Para a tela, use dados isolados e `godot --path . --resolution 1280x720 --script res://tools/console_pc_probe.gd -- --pc --out=/tmp/telas`. A sonda percorreu seis modos em uma instalação limpa, trocou capas, confirmou o canto vermelho e recuperou o foco ao voltar, em 36 verificações. `pc_test.gd` passou também. O Godot ainda emite avisos de objetos pendentes na saída de testes da interface. O controle foi simulado por eventos.
- **Distribuição.** A versão de teste Android mantém o identificador separado usado na 4.49.0 e chave de depuração local. As exportações públicas dependem da assinatura oficial. Não foram feitas publicação ou instalação em aparelho físico.

## Rodada 278 de 01/01/2027 — CagePulse MMA 4.49.0 (versionCode 312) — Combate em 3D

Base na main em `b7c009f`, com os 45 commits da 4.48.0 do PR #381. Sem troca de formato de save.

- **Nocaute.** O primeiro apoio do ombro freia a rotação e o rebote. A bacia pode terminar de descer. A estabilização da malha respeita o repouso do corpo solto.
- **Medição nova.** Rode `tools/nocaute_queda_probe.gd -- --sementes=8` a 60 Hz. Costas, cara, desaba e apaga, sementes de 0 a 7. A partir do primeiro ombro abaixo de 0,42 U ou nuca abaixo de 0,46 U (ajustados à estatura), até antes de 2,9 s, mede a maior diferença angular em três eixos entre o peito exibido e sua orientação no contato. A subida é a maior elevação do ponto médio bacia–nuca sobre o seu mínimo anterior, a 21,5 cm/U. O médico pode virar o corpo depois do intervalo. Depois de fixar a semente global e impedir um passo automático antes do aquecimento, em 32 quedas com a mesma sonda os máximos passaram de 93,22° e 7,53 cm para 33,31° e 2,39 cm. Na base, use a sonda deste PR. Descarte a primeira coleta com o passo de duração variável. O teste usado na sessão interrompida não foi encontrado. Seus números não são diretamente comparáveis. A verificação exige contato em todos os casos, giro abaixo de 60° e subida abaixo de 9 cm, além dos limites anteriores.
- **Contato.** Depois de separar as duas malhas, uma última solução de cotovelo ou joelho respeita o alcance do membro no contato. A pegada na entrada de queda acompanha o quadril. A fita guarda as correções finais para a reprise.
- **Atletas.** O volume de dorsal, trapézio e coxa acompanha a postura. A correção de massa preserva as medidas editadas e o comprimento dos ossos. Olhos e pálpebras acompanham o adversário de perto. Pele, luvas e tecido respondem ao suor de modos distintos. A sonda `body_profiles_probe` passou em 248 verificações.
- **Câmera.** A lente do modo Jogo abre nas arrancadas e sobe no clinch sem trocar os cantos. O enquadramento e as sombras usam a última correção da malha. Cabeça, luvas e joelhos têm contato difuso com a lona. A versão PC atenua a mancha onde já há oclusão.
- **Gancho ao corpo.** A trajetória encontra as costelas antes de atravessar o peito. No ensaio F57 em `corpos_probe`, a maior interpenetração caiu de 5,8 para 3,5 cm. Os quatro biotipos passaram no lance com o limite anterior.
- **Controle.** `direct_footwork` mantém posição dos dois atletas, velocidade, direção, espaço e distância aos painéis. O ângulo da saída pode tirar o alvo da reta. O corte lateral pode fechar a saída. A base, a massa e o cansaço mudam o arranque, o dano e a recuperação. O direcional e a defesa funcionam ao mesmo tempo, com arraste da guarda ao ataque. Há três tamanhos e três alturas de toque.
- **Disputa de posição.** Braço por dentro, pressão da testa e apoio das pernas afetam o clinch. Postura, regras de cotovelo e espaço de quadril afetam os golpes e saídas no solo. Em 128 pares, o apoio na grade permitiu levantar 29 vezes contra 16 sem ele. Na pegada cabeça e braço, a maior extensão relativa caiu de 92,6% para 86,1%. A distância média das quatro palmas à pele aumentou de 0,99 para 1,10 cm.
- **Acesso.** Luta rápida → Mais → Boxe × Wrestling · 77 kg. A dupla fictícia usa o gerador do jogo e medidas de exibição. Veja [os comandos](LUTA_JOGO.md). A prova `angulos_luta_probe` usa os atributos sorteados da dupla, sem as medidas especiais da exibição.
- **Troca na grade.** Ao passar da defesa no clinch para o ataque de uma perna, a ficha passa a ser orientada pelo outro atleta. A troca do eixo agora preserva os lados e solta a pressão do painel antigo. No quadro 286 do ensaio a 12 fps, a menor altura entre pontas dos pés e joelhos de quem entra passou de 1,34 U para 0,00 U. A sonda de cabeça e braço também verifica a troca de eixo.
- **Chutes.** A saída do pé que chuta depende da fase do golpe e da altura da sola. Numa amostra de 14 chutes M77, os pés em contato acima de 0,25 m/s passaram de 34/575 para 5/559. O giratório não teve amostras válidas. A sonda de chutes passou nos 12 contatos a 30 Hz e a 60 Hz.
- **Comandos e vídeo.** `angulos_luta_probe` passou em 716 verificações, com aceite visível no primeiro quadro e evento do golpe após 1 quadro a 30 Hz ou 2 a 60 Hz. Para reproduzir o direto a 60 Hz, execute `godot --fixed-fps 60 --resolution 480x270 --audio-driver Dummy --path . --script res://tools/angulos_luta_filme.gd -- --dir=/tmp/direto --detalhe`. O motor decide aos 233 ms do roteiro e a maior aproximação vem aos 417 ms no golpe limpo e aos 433 ms na guarda. O som e a vibração são comandados pela apresentação do contato. Esses tempos não medem latência física de toque, tela ou som.
- **Verificação.** Sem falha nas provas de contato MMA e boxe a 30 e 60 Hz, palco 2D/3D, modo Jogo, Luta rápida, defesa, chaves, reprises, varredura dos pés e 414 combinações de competição. Em 26 semanas, 617 lutas e impressão `5bd44af1a12b0669`, igual à referência. Também passaram 52 semanas nos dois papéis e 1.200 lutas simuladas. Os portões de dez anos excederam o tempo reservado localmente. Observe os trabalhos da Action. Houve avisos de objetos pendentes no encerramento de ferramentas com interface.
- **Desabamento.** Quando o primeiro joelho apoia antes de a bacia ganhar velocidade, o tronco começa a se inclinar com a perda de sustentação. Na semente 2, a cabeça toca a lona em 1,18 s, antes eram 1,33 s. Também passaram os 15 testes de leitura de saves antigos.
- **Limites.** A bateria de 32 nocautes passou com três exceções à faixa comum. A cabeça demorou a chegar à lona em costas 5 e uma perna se afastou demais em cara 2 e desaba 1. A série isolada de oito desabamentos (`--estilos=desaba --sementes=8`) passou com essa última exceção de 6,76 U. Não houve alteração da tolerância. Validar em celular físico e em PC com GPU dedicada. O pacote de teste Android usa outro identificador para não substituir o aplicativo instalado. Não publicar com a chave de depuração.

## Rodada 277 de 01/01/2027 — CagePulse MMA 4.48.0 (versionCode 311) — Pés, octógono e nocaute como na vida real

Pedidos do dono: "melhore de forma substancial o movimento de pés, resolva de uma vez por todas a questão dos pés e da movimentação em octogono" e "Animação e nocautes mais realistas veja como são na vida real". Como funciona e armadilhas: [COMBATE_REALISTA.md](COMBATE_REALISTA.md).

- **Octógono:** a dupla anda em círculo e troca de lado; a câmera, o árbitro, o sangue na lona e a reprise acompanham. Encostada na grade, ela fica de frente para o painel.
- **Pés:** base mais curta, passo mais largo e mais raro, pé de trás que volta para baixo do corpo, peso sobre os apoios. O pé não troca de lado nem de lugar num quadro só, inclusive em quem se levanta.
- **Nocaute:** quem apaga perde a força das duas pernas no golpe e cai em cerca de um segundo, de costas, de cara, desabando ou duro, às vezes com o braço de esgrima. Golpe no fígado e na perna derrubam de outro jeito, com ele consciente.
- **Depois da queda:** quem venceu bate na cabeça onde ela parou, e o árbitro fica atrás dos corpos.
- **Provas novas na verificação:** `nocaute-queda`, `nocaute-corpo` e `roda-octogono`.
- **Não mudou a simulação:** resultado de luta e save são os mesmos.
- **Não testado:** celular de verdade.

## Rodada 276 de 31/12/2026 — CagePulse MMA 4.47.0 (versionCode 310) — O combate refeito: corpo, impacto, chão, nocaute e entrada

Pedido do dono: "A questão da luta, do realismo, da simulação e da jogabilidade tem que dar um salto geracional". Estado, medidas e armadilhas: [COMBATE_REALISTA.md](COMBATE_REALISTA.md); o pedido inteiro: [COMBATE_REALISTA_PEDIDO.md](COMBATE_REALISTA_PEDIDO.md).

- **Corpo:** pés presos na lona, limite de ombro, cotovelo, pescoço, cintura e bacia, peso sobre os apoios e base por escola.
- **Clinch e chão em volume:** sete pegadas, seis posturas novas e oito variações que o motor conhece (borboleta, joelho na barriga, norte-sul, tartaruga...). Um corpo não atravessa o outro.
- **Impacto e personalidade:** suor e sangue que voam no golpe forte, reação por região, toque de luvas (ou não), médico, comemoração por atleta.
- **Nocaute disputado:** quem derruba decide se vai bater mais; quem caiu pode se defender e voltar. O árbitro empurra e encerra com o X das mãos.
- **Transmissão:** cortes, reprise e melhores momentos novos, ring girl, árbitro e roupa de luta refeitos.
- **Entrada:** aquecimento, escada, equipe viva e ida ao centro sem patinar; o árbitro anda sem cruzar as pernas.
- **Ferramentas:** raio-X da luta (`-- --raio-x`) e o trabalho `corpo-na-luta` na verificação.
- **Mudou a simulação:** `tests/mundo_26sem.txt` foi refeito de propósito.
- **Não testado:** celular de verdade. O clinch ficou mais pesado para o processador.

## Rodada 275 de 31/12/2026 — CagePulse MMA 4.46.0 (versionCode 309) — Transmissão com narrador, comentarista e tela de confronto

Pedidos do dono: "melhore muito a transmissao" e "Introduçoes oficiais tbm + isso aqui com fotos de vdd e tal, 3d ou retratos" (com imagens do UFC Undisputed 3). Como funciona, regras e limites: [TRANSMISSAO.md](TRANSMISSAO.md).

- **Cabine** (`broadcast_booth.gd`): narrador e comentarista com voz em português, inglês e espanhol, 133 situações de fala e 730 sobrenomes. Seguem o que o palco mostra, da entrada ao resultado. Opção de desligar, só voz ou voz e legenda, e volume próprio.
- **Tela de confronto** (`versus_card.gd`): os dois atletas da cabeça ao peito, em 3D, foto ou retrato, com medidas, cinturão e VS. No lugar da ficha técnica antiga, em todas as ligas e no boxe.
- **Placas** (`booth_graphics.gd`): apresentação oficial com cartel, altura, peso e cidade; últimas lutas na chegada; knockdown e queda; placar da cabine no intervalo.
- **Boxe:** a faixa da luta dizia "rounds de 5 minutos"; agora diz 3.
- **Loja:** os sobrenomes reais gravados ficam fora (`edicao_loja.gd`).
- **Medido:** voz em 34% a 39% do tempo de luta, silêncio mais longo de 12 a 20 s nas lutas da prova `cabine`.
- **Não testado:** ninguém ouviu as vozes; sem celular e sem APK. O jogo fica 13 MB maior.

## Rodada 274 de 31/12/2026 — CagePulse MMA 4.45.0 (versionCode 308) — Mods: criar no próprio jogo, instalar de tudo e organizar

Pedido do dono: "torne o sistema de mods e customizaçao bem mais completo e facil pros jogadores" (a transmissão, da mesma mensagem, é outra frente). Uso e formato: [MODS.md](MODS.md), "A aba Mods".

- **Criar** (`mod_editor_screen.gd`, `mod_builder.gd`): pacote montado no jogo, com nome, apelido, foto, visual, escudo, cores, lema e canal; lista colada, planilha e imagens em lote; exporta `.cagemod`. Atalho na ficha do atleta.
- **Tutorial** (`mod_guide_screen.gd`): "Como criar um mod", pedido do dono, com exemplos nas três abas. Mudou o editor, mude o passo.
- **Instalar** (`mod_packs.gd`, `mod_table.gd`): catálogo um por um, `.zip` comum sem manifesto, soltar o arquivo na janela do PC.
- **Organizar:** ordem, nomes em comum, prévia, atualizar, ligar e desligar todos.
- **Formato:** segue `CagePulse/pacote/1`, com campos novos opcionais. Pacote antigo continua abrindo. Versões do jogo anteriores a esta não leem academia com escudo ou cor.
- **Save:** `lore.mods.cores` guarda as cores de antes; `vida.mod_look` guarda o visual de antes e uma marca. Se o visual mudou depois, o jogo entende que foi o jogador e não mexe. Campo que o jogo passar a pôr sozinho em `look` precisa entrar na exceção de `ModPacks._look_mark`, senão o atleta fica preso no visual do pacote.
- **Provas:** `mod_builder_test.gd` (nova, nas duas edições), `mod_packs_test.gd` e `mods_shots_runner.gd`, que agora monta um pacote pelos botões.
- **Não testado:** celular de verdade, APK, seletor de arquivos do Android e link do mod.io (a página ainda está em análise).

## Rodada 273 de 31/12/2026 — CagePulse MMA 4.44.0 (versionCode 307) — Biografia, linha do tempo nova e perfil reorganizado

Pedido do dono: "Melhorar organização dos perfis dos lutadores + melhorar linha do tempo das carreiras de cada atleta + criar seção biografia que conta toda a carreira do atleta, lutas marcantes, momentos especiais, momentos que acharam que seria um grande, decepções e por aí vai. MUITO completo de verdade." Detalhe, regras e como conferir: [BIOGRAFIA.md](BIOGRAFIA.md).

- **Biografia** (aba nova, todos os atletas): capítulos da origem a hoje, lutas marcantes, momentos, promessa com veredito, decepções, voltas por cima, rivais, vida, legado e curiosidades, com índice. Sai do que aconteceu na carreira; nada é sorteado nem gravado no save.
- **Linha do tempo** (aba nova): faixa com uma barra por luta, filtros e um bloco por ano. Substitui o cartão "A história até aqui" (`Bio.timeline` saiu; use `CareerTimeline.items`).
- **Perfil:** Ficha em blocos (Momento, O lutador, Fora do octógono), Lutas (chave `carreira`) e Números (chave `tecnicas`). Aposentado não mostra mais o cartão de mercado vazio. Os cartões que já existiam foram mudados de lugar, não cortados.
- **Conferência:** 1.487 biografias do mundo fictício (carreira de 182 semanas) e 3.368 do Mundo real (130 semanas), sem falha; `biografia_runner` nos dois. Provas novas na Action: `biografia`, `biografia-real` e `biografia-tela`.
- **Não testado:** celular de verdade e APK.

## Rodada 272 de 31/12/2026 — CagePulse MMA 4.43.0 (versionCode 306) — Pernas sem tremedeira na guarda

Pedido do dono, depois de ver os vídeos dos estilos: "Movimento mais natural, pernas mais naturais. sem tremedeiras". Detalhe em [LUTA_3D.md](LUTA_3D.md), "Passo da guarda", e em [ESTILO_PROPRIO.md](ESTILO_PROPRIO.md), "Limites".

- **Causa medida.** `tools/pernas_tremor_probe.gd` (nova) conta passos, tempo do pé no ar, vai e volta de joelho e tornozelo e pé apoiado que escorrega. Na guarda cada atleta dava de 2,7 a 3,9 passinhos por segundo, com o pé um décimo de segundo no ar. Saía igual com `CAGEPULSE_SEM_FIRMAR=1` e sem a guarda própria: vinha do gatilho do passo em `Footwork._shuffle`, e o ritmo da guarda de alguns atletas (até 1,35) piorava.
- **Passo** (`footwork_3d.gd`): o pé só sai com 0,20 a 0,24 perna fora da base (era 0,152 a 0,106), o voo dura de 0,26 a 0,36 s (era 0,146 a 0,253), o pé assenta 0,14 s antes de outro sair e pousa até meia perna à frente de quem anda. O desenho do passo (altura, calcanhar) é o da 4.31.
- **Ritmo da guarda** (`OwnStyle.pace`): de 0,72 a 1,35 para 0,86 a 1,14.
- **Medidas** em quatro lutas (três pares do elenco e um gerado): passos por segundo de 2,7 a 3,9 para 1,7 a 2,5; pé no ar de 0,10 a 0,14 s para 0,18 a 0,22 s; passos de até 7 quadros de 36% a 76% para 5% a 30%; pé apoiado escorregando de 8% a 12% para 6% a 8% dos quadros.
- Prova nova na Action: `pernas-tremor` (`--teto=2.6`).
- **Prova do uppercut** (`striking_arc_probe`, "Subida do uppercut 3D"): media a mão contra a cabeça num único começo de cena e passava na main por 0,003 (0,423 para um mínimo de 0,42). O corpo sobe junto com o golpe, então a medida depende do passo em que o atleta está: em sete começos a main ia de 0,27 a 0,50 e reprovaria em cinco. Agora a prova pede que a mão suba 0,34 na cena (vai de 0,36 a 0,60, antes e depois) e 0,20 contra a cabeça.
- **Ficou:** os passinhos da finta e do balanço (pernas no desenho do palco) e um vai e volta de 1 a 2 cm no joelho, de 0,5 a 1,1 vez por segundo. `--tremidas` mostra onde: seis em cada dez com um pé no ar, quase sempre na perna de apoio; o resto logo depois do pouso ou parado. A origem não foi achada. Ninguém jogou; sem teste em aparelho.
## Rodada 271 de 31/12/2026 — CagePulse MMA 4.42.0 (versionCode 305) — Reprise do nocaute sem braço esticado nem cotovelo dentro da lona

Quinta leva da frente da luta 3D, sobre a 4.41.0 (noite de boxe). Detalhe: [LUTA_3D.md](LUTA_3D.md), seção "A reprise confere a fita".

- **Reprise do nocaute** (`steady_3d.gd`, `Steady.play`). A correção gravada na fita é uma diferença sobre a pose da luta; na reprise a pose de quem cai sai diferente e a soma esticava o antebraço até o dobro e afundava o cotovelo 13 cm na lona. Agora o resultado é conferido (tamanho dos oito ossos de braços e pernas, juntas acima da lona, `PLAY_SLACK` e `PLAY_SUNK`); fora da faixa, a fita do quadro é descartada e vale o `Steady.settle` sem estado. Na luta medida (semente 11, boxe contra muay thai): osso esticado na reprise de 302 para 23 quadros, ponto dentro da lona de 106 para 2.
- **Cotovelada do clinch** (`steady_3d.gd`). A folga `REACH` do membro que bate vale só para o soco. Antebraço 17% mais comprido no clinch: de 7 quadros para 0 na mesma luta.
- **Não mudou:** o pé torcido de quem cai (372 quadros na reprise, vem da pose solta do tombo), os saltos de cotovelo e joelho na troca de pegada do clinch, a joelhada em pé a 10 cm do alvo.
- **Vale para:** celular e PC, versão pessoal e da loja. **Não testado:** celular, APK, Forward+ do PC.

## Rodada 270 de 31/12/2026 — CagePulse MMA 4.41.0 (versionCode 304) — Noite de boxe, chegada ao ringue, quatro cinturões e torneio

Pedido do dono: "melhorar muito [...] entradas no ring, apresentação, e também deixar o modo box extremamente mais completo", estudando antes de implementar, para a versão pessoal e a da loja. Primeira leva da frente do boxe e das entradas, sobre a 4.40.0 (a luta, os estilos e as sombras do celular entraram antes). Como funciona: [NOITE_DE_BOXE.md](NOITE_DE_BOXE.md).

- **Estudo.** No boxe a luta abria direto no round 1 (`_stage.walkout = false`) e o palco era descartado no fim: sem entrada, sem anúncio do vencedor, sem cinturão e sem entrevista. O locutor dizia "3 rounds" em qualquer luta e a placa do corredor mostrava o rótulo de MMA. No MMA e no boxe a entrada cortava no fim do corredor: ninguém subia no ringue nem entrava no octógono.
- **Chegada** (`ring_entry.gd`, `ring_entry_3d.gd`): escada, passagem entre as cordas abertas pelo auxiliar (ou pelo portão), centro, saudação e canto, com quatro planos de câmera. Vale para boxe e MMA na vista 3D. Cada atleta ganha cerca de 15 s de entrada, em passo de gente; o botão de pular continua valendo.
- **Noite de boxe** (`boxing_fight_screen.gd`, `fight_stage_2d.boxing_card`): entrada, locutor com os rounds e o título certos, e no fim o anúncio, o cinturão e a entrevista antes da tela de resultado.
- **Entrevista** (`cage_interview.gd`): perguntas do boxe, respostas próprias de defesa de cinturão, número de rounds por extenso até doze e fala acima da placa do nome.
- **Provas novas na verificação:** `chegada_probe.gd` (sem salto, sem correria, pés no piso, canto certo) e `boxe_cerimonia_runner.gd` (entrada, pular, anúncio, cartões e entrevista na tela de verdade). `boxing_kit_3d_probe.gd` exige as luvas também na entrada.
- **Ferramentas:** `chegada_sheet.gd`, `noite_filme.gd`, `boxe_noite_runner.gd`. `walkout_sheet.gd` e `scan_tv_shots_runner.gd` passam a usar a fatia `seg_s`.
- **Cinturões por entidade** (`boxing_world.gd`): `BODIES` (UGR, LAB, FCB, APB, todas inventadas), `belts[d]` (dono de cada um) e `belt_runs[d]`. O 0 é sempre do campeão mundial (`crowns[d]`, topo do ranking): a regra antiga do título não mudou. `quote()` põe em `row.belts` tudo o que os dois têm e leva a luta à distância máxima; `_update()` entrega os cinturões do perdedor (`row.took`), sobe o novo campeão de entidade para logo abaixo do campeão mundial e aplica o prazo (`STRIP_AFTER = 4` lutas sem enfrentar `belt_challenger(d, k)` para quem tem mais de um; `row.stripped`). Sem o prazo, os quatro cinturões acabavam para sempre na mão do campeão mundial em todas as categorias (medido na prova). Para o jogador: [BOXE.md](BOXE.md), "Cinturões, unificação e campeão indiscutível".
- **Arquivo do boxe.** Chaves novas e opcionais: `belts`, `belt_runs` e, nas lutas, `belts`, `took`, `stripped`, `held`, `unify`. Carreira antiga abre e recebe `_belt_start()` sobre o ranking do momento, sem consumir o sorteio do mundo. `_belts_valid` recusa dono de outra categoria e cinturão 0 fora do campeão.
- **Telas do boxe** (`boxing_screen.gd`): `title_name`, `belt_pills`, `_belt_strip` (faixa dos quatro cinturões, prazo de cada entidade, aviso de cinturão retirado), `stage_name` com "Unificação" e "Cinturão LAB", botão "Unificar". Na luta (`boxing_fight_screen.gd`), `_belt_caption` chama o campeão indiscutível, unificado ou da entidade, os dois sobem como campeões e o ringue veste noite de título. A entrevista tem perguntas de unificação e de campeão indiscutível.
- **Exibição:** "Valendo cinturão" e o **Torneio** mata-mata de 4 ou 8 (`cup`, `_cup_*`, guardado em `user://boxe_torneio.json` enquanto o circuito for o mesmo). A tela da luta devolve o resultado da exibição por `done`.
- **Mais provas na verificação:** `boxing_belts_probe.gd` (70 noites no circuito mundial: troca só em luta ou por prazo, unificação, retirada, arquivo, carreira antiga) e `boxe_cinturoes_runner.gd` (ranking, carreira, proposta de unificação, luta até o locutor chamar o campeão unificado, prazo das entidades, torneio inteiro).
- **Não testado:** celular, APK, Forward+ do PC. A vista 2D não mudou. **Não entrou:** jogar o boxe no controle (pede um controle direto próprio para o `boxing_match.gd`; perguntar ao dono), mudar de categoria e exibição entre categorias diferentes.
## Rodada 269 de 31/12/2026 — CagePulse MMA 4.40.0 (versionCode 303) — Vencedor que vira em meio segundo e cotovelada do clinch sem chicote

Quarta leva da frente da luta 3D, sobre a 4.37.0. A 4.38.0 (estilos) e a 4.39.0 (sombras na lona no celular) entraram antes. Detalhe: [LUTA_3D.md](LUTA_3D.md), seção "A meia-volta de quem vence" e "O que ficou" da seção "A pose fica inteira".

- **Meia-volta do vencedor** (`steady_3d.gd`). No nocaute em pé o palco vira o vencedor de frente para trás num quadro, e o corpo 3D girava 178° de uma vez (punhos 82 cm num quadro), ao vivo e nas três tomadas da reprise. Agora a virada dura 0,45 s em torno da bacia, a cabeça acompanha e no quadro da troca nenhum ponto anda mais de 5 cm. Na fita da reprise ela vai como ângulo.
- **Reprise** (`fight_stage_2d.gd`). Entre dois quadros em que o atleta virou, a fita de captura não se mistura: a média das duas poses encolhia os braços em até 29% na câmera lenta. Na luta medida, osso esticado na reprise de 40 para 21 quadros.

- **Causa.** Em `Motion.arm` o punho e o polo do braço da cotovelada só eram levados para a posição do golpe pelo pulso `contact`, que sobe em uns quatro quadros em volta do contato. Com o punho colado no ombro, essa troca rápida fazia o cotovelo andar mais de 30 cm num quadro.
- **Mudança** (`combat_motion.gd`). A dobra usa `maxf(contact, travel)`: entra durante todo o caminho do golpe e sai na volta. No caso medido o pico do cotovelo caiu de 35 para 21 cm por quadro; numa luta de muay thai os saltos no clinch foram de 24 para 18, e noutra de 5 para 3. A cotovelada continua encostando no alvo (`impacto_luta_probe.gd`: mediana de -1 cm, pior décimo a 1 cm).
- **Medido e descartado para o PC.** Dobrar as passadas da separação dos corpos (`Apart.PASSES` 10, `SCAN` 2) não muda o que sobra de um corpo dentro do outro (9 cm na chave de joelho, 8 no kimura): é a pegada do lance. Não entrou.
- **Ficou:** o salto do cotovelo no começo e no fim do golpe do clinch (troca da pegada para o golpe), o braço que segura, que anda 25 cm num quadro quando o lance acaba, e a joelhada em pé a uns 10 cm do alvo.
- **Não testado:** celular de verdade, APK e versão de Windows exportada. Só renderização por software.

## Rodada 268 de 31/12/2026 — CagePulse MMA 4.39.0 (versionCode 302) — Sombras dos lutadores na lona no celular

Segunda leva da frente de gráficos, sobre a 4.38.0 da main. A 4.35.0 dos gráficos só mudou o PC; o pedido "Deixe os gráficos mais próximos da vida real" vale também para o jogo no celular, na versão pessoal e na da loja. Daqui entrou o que cabe no GL Compatibility sem custo que se meça.

- **O que faltava.** No nível Desempenho (aparelho com até 4 núcleos ou pouca memória) não há mapa de sombra, e os lutadores não tinham sombra nenhuma na lona: pareciam flutuar. No Equilibrado (o nível automático dos outros celulares) havia uma sombra só, a do painel.
- **Sombras da lona** (`canvas_shadows.gd`, `setup(full, level)`). As projeções em cápsula que já existiam no Alto passam a valer em todos os níveis: no Desempenho o painel desenha sozinho a sombra do corpo (`_key_gain` 1,8), mais o contato; no Equilibrado as duas lâmpadas laterais da treliça cruzam as sombras com a do mapa; no Alto e no Ultra do GL entra a segunda lâmpada lateral. É uma chamada de desenho por atleta, sem luz nova e sem mapa de sombra novo. No PC com imagem avançada nada muda (lá os refletores fazem a sombra de verdade).
- **Chave em Opções** ("Sombras dos lutadores na lona", `AppSettings.mat_shadows`, `jogo/sombras_lona`), ligada por padrão. Desligada, a imagem é idêntica à de antes (conferido ponto a ponto, 12 tomadas nos níveis Desempenho e Equilibrado). Textos nos seis idiomas.
- **Custo medido na nuvem** (`tools/arena_fps_probe.gd`, 390 × 844, sem placa de vídeo): Desempenho, 2 chamadas de desenho e 86 triângulos a mais; Equilibrado, nenhuma chamada a mais e 108 triângulos. O tempo por quadro não mudou além do ruído entre execuções, em duas medidas de cada (Desempenho: 76,9 para 78,8 ms e 88,7 para 85,6 ms; Equilibrado: 297 para 291 ms e 321 para 318 ms). O número em ms é de renderizador por software e não vale como quadros por segundo de aparelho.
- **O que não coube.** Oclusão de tela, espalhamento na pele e refletores com sombra própria não existem no GL Compatibility. A plateia do celular já tinha a luz da jaula nas primeiras filas (`spill` em `stands_3d.gdshader`); não mexi.
- **Provas.** `check_scripts` sem erro; `luz-da-arena`, `luz-da-luta` e `perfis-graficos` sem falha; fotos de antes e depois nos dois níveis.
- **Não testado:** celular de verdade (quadros por segundo, aquecimento, bateria) e a sombra em movimento num aparelho. Sem APK.


## Rodada 267 de 31/12/2026 — CagePulse MMA 4.38.0 (versionCode 301) — Estilo próprio de cada atleta

Pedido do dono: "Torne cada lutador com estilo de luta único, movimentos próximos e como lutam", para a versão pessoal e a da loja ("os indicadores são os mesmos, só muda no rosto"), estudando antes de implementar. Como funciona, de onde vêm os dados e como mexer: [ESTILO_PROPRIO.md](ESTILO_PROPRIO.md). Entrou depois da luta (4.31.0, rodada 260), da terceira leva da interface (4.34.0, rodada 263) da imagem do PC (4.35.0, rodada 264), do joelho nas quedas (4.36.0, rodada 265) e da cotovelada que encosta (4.37.0, rodada 266); 4.32.0 e 4.33.0 não existem na main.

- **Estudo.** A escola e o estilo de jogo eram da turma. O que era do atleta parava em alvo, ritmo e três golpes por grupo para quem tinha números do UFC, e numa guarda própria para 41 nomes, só no Mundo real. A edição da loja cortava as tabelas por atleta dos scripts.
- **Cartão de estilo** (`scripts/systems/own_style.gd`, `OwnStyle`): jeito em pé (onze), como derruba, o que procura no chão, até quatro armas golpe por golpe, duas combinações próprias e a guarda. Nada é salvo: sai da ficha e acompanha a carreira.
- **Três camadas.** Sorteio fixo do atleta pela escola, atributos e corpo; o que os números e os desfechos do cartel mostram; e 136 fichas escritas à mão em `data/world/estilos_proprios.json`.
- **Motor sem mudança.** `Archetype.profile` soma o cartão ao perfil, `Persona.strike_k` dá o peso de cada golpe e `Rig2D.from_fighter` põe a guarda em `capture_style`. `fight_engine.gd` e os arquivos da frente da luta não foram tocados.
- **Mundo fictício e loja.** A chave é a do atleta de origem e o sorteio usa o nome do personagem. A guarda dos 41 foi copiada para a ficha de dados, que a loja leva. 2.181 de 2.183 personagens do mundo fictício lutam igual ao atleta (os dois que sobram são homônimos); na cópia da loja, 95%.
- **Ficha.** "Como luta" mostra "Em pé", "Na agarrada" e os golpes marcantes de todo atleta.
- **Medidas.** Dois atletas da mesma escola ficaram dois terços mais diferentes na mistura de golpes (20,0 para 33,3, de 0 a 100) e as armas de cada um foram de 3% para 8% a 25% dos golpes. Em 3.600 lutas de cada lado, nocaute e nocaute técnico de 27,2% para 27,6%, finalização de 16,0% para 15,6% e decisão de 55,7% para 55,9%. Marcas de escola: 53 de 54 na semente 7, com a mesma marca em falta de antes (chave de perna do sambo), e 54 de 54 nas sementes 11 e 23. Dez anos de carreira passam nos dois papéis. `tests/mundo_26sem.txt` regravado: a escolha de golpes muda o mundo de propósito.
- Provas novas na Action: `estilo_proprio_probe` e `estilo_proprio_luta_probe`. Filme de dois atletas pelo nome: `tools/estilos_filme.gd`.
- **Provas que mudaram.** A luta agora é outra, e quatro provas dependiam de como as antigas terminavam: `tela_cheia_runner` deixa o momento decisivo com o córner; `striking_arc_probe` mede na guarda da escola; `reality_test` devolve a dupla anunciada quando um técnico lutou na mesma semana; e 35 golpes que entram na página do jogador pela marca do atleta ganharam nome curto em `fight_pilot.gd`. No ringue de boxe vale a guarda da escola (`equip_boxer` limpa `capture_style`): com a guarda própria o uppercut errava o contato a 30 quadros por segundo.
- **Para a frente da luta.** Com o estilo ligado, `defeitos_probe --semente=11` termina em nocaute técnico e a reprise passa do teto em braço esticado, pé virado e ponto na lona. Sai igual com `NDL_SEM_GUARDA_PROPRIA=1`: é da reprise do nocaute, não da guarda.
- **Ninguém jogou.** As fichas à mão são leitura minha das lutas públicas, sem conferência luta a luta. Sem teste em aparelho.


## Rodada 266 de 31/12/2026 — CagePulse MMA 4.37.0 (versionCode 300) — Cotovelada que encosta no alvo

Terceira leva da frente da luta 3D, sobre a 4.36.0. Detalhe: [LUTA_3D.md](LUTA_3D.md), seção "A cotovelada encosta no alvo".

- **Medida.** `tools/impacto_luta_probe.gd` em quatro lutas inteiras (237 golpes em pé que acertaram): soco e chute chegam com a ponta de 0 a 4 cm dentro do alvo e nenhum acerta no ar. A cotovelada na cabeça ficava a 14 cm no pior décimo, com 30% delas a mais de 6 cm do rosto.
- **Causa.** `StrikeContact.prepare` tratava braço, perna e joelho; o cotovelo ficava só com o desenho do palco.
- **Cotovelada** (`strike_contact_3d.gd`, `fight_view_3d.gd`). No golpe que entra limpo o tronco entra junto (`_elbow_step`, `ELBOW_LEAN`) e a ponta do cotovelo termina na superfície do alvo (`elbow`, `ELBOW_TIP`). Depois: pior décimo a 1 cm, nenhuma no ar. Na guarda e no vento segue como era.
- **Ficou:** o salto de 30 a 40 cm num quadro do cotovelo e do joelho nos golpes do clinch (vem da pose do lance) e a joelhada em pé na cabeça e na coxa, a uns 10 cm do alvo.
- **Não testado:** celular de verdade, APK e versão de Windows exportada. Só renderização por software.


## Rodada 265 de 31/12/2026 — CagePulse MMA 4.36.0 (versionCode 299) — Joelho que não dobra ao contrário nas quedas

Segunda leva da frente da luta 3D, sobre a 4.31.0. A 4.35.0 é a imagem avançada do PC, que entrou antes. Detalhe e o que ficou: [LUTA_3D.md](LUTA_3D.md), seção "A pose fica inteira".

- **Joelho é dobradiça na separação dos corpos** (`apart_3d.gd`, `_straight`, `KNEE_OVER`). Empurrada pelo corpo do outro numa queda, a canela passava para a frente da coxa e a perna dobrava ao contrário por alguns quadros. Agora ela estica até a linha da coxa e para. Em quatro lutas inteiras (52 minutos): de 3,3 para 0,5 quadros por minuto. Junto da grade a perna fica como estava (`Fighter3.wall`): esticada, o pé atravessava a tela e `parada_probe.gd` acusava.
- **Ponta do pé na lona** (`steady_3d.gd`). Com o pé quase a prumo, a ponta que ia para baixo da lona era devolvida para baixo. Agora pousa para o lado em que já apontava. Aparecia na meia-guarda parada.
- **Medidor de impacto** (`tools/impacto_luta_probe.gd`). Em lutas inteiras, para cada golpe em pé que acerta: a folga em centímetros entre o que bate e o alvo na pose que foi para a tela, e quanto quem levou andou nos 0,15 s seguintes. Só mede; serve de base para a próxima leva.
- **Ficou:** o pé virado no fim das quedas subiu um pouco no mesmo trecho (de 5,4 para 5,8 quadros por minuto na luta inteira), porque a pose do lance já vem com o pé torcido quando a perna está no ar e presa pelo outro. Cotoveladas rápidas do clinch, impacto dos golpes, finalização e comandos seguem sem mexer.
- **Não testado:** celular de verdade, APK e versão de Windows exportada. Só renderização por software.


## Rodada 264 de 31/12/2026 — CagePulse MMA 4.35.0 (versionCode 298) — Imagem avançada da luta no PC (Forward+)

Pedido do dono: "Deixe os gráficos mais próximos da vida real", estudando antes de implementar, e depois "CagePulse PC aumento substancial gráfico no 3d nível AAA". Sobre a 4.34.0 (a main já tinha a 4.31.0 da luta e a 4.34.0 da interface). Explicação completa, tabela do que muda e armadilhas medidas: [IMAGEM_PC.md](IMAGEM_PC.md).

- **O estudo.** A luta 3D rodava no renderizador do celular (GL Compatibility) também no PC. É ele que impede sombra de refletor, penumbra, oclusão de contato, luz dentro da pele e névoa em volume. O maior salto possível sem refazer a malha dos corpos era abrir a exportação do PC no Forward+ e manter o celular como está.
- **PC no Forward+** (`project.godot`: `renderer/rendering_method.cage_pc="forward_plus"`). Só a exportação do PC tem o recurso `cage_pc`. Android, iOS, editor e ferramentas seguem no GL. Sem Vulkan nem Direct3D 12 a engine cai sozinha para o GL.
- **`ArenaRender`** (`scripts/ui/fight2d/arena_render.gd`). Tudo o que é só do Forward+: 3 refletores na treliça no Alto e 4 no Ultra, cada um com sombra própria e penumbra (as sombras se cruzam em estrela na lona, o do lado do painel é o mais forte); oclusão de tela; luz que volta da lona; espalhamento na pele (`SSS_STRENGTH` em `human_skin.gdshader`); SMAA e correção de faixas; ganhos de luz próprios. `fight_view_3d.gd` só chama (`_adv`, `_pc`, `_g_*`).
- **Shaders da luta nos dois renderizadores.** `cor_saida.gdshaderinc` converte a cor no fim do `fragment()` quando não é o GL; os 144 `uniform vec3/vec4` levam `source_color, color_conversion_disabled`; duas variáveis locais com nome de uniform foram renomeadas em `human_head.gdshaderinc`. **Shader novo da luta: inclua `cor_saida.gdshaderinc`, termine o `fragment()` com `COR_SAIDA` (ou `COR_SAIDA_LUZ` se escreve `EMISSION`) e ponha a dica nos uniforms de cor.**
- **Volta para a imagem antiga.** Opções → Computador → "Imagem da luta no computador": Avançada ou Compatível (`pc_controls.gd`, `user://janela.cfg`). Vale na abertura seguinte: `boot.gd._reopen_plain` reabre o jogo com `--rendering-method gl_compatibility`. Textos nos seis idiomas.
- **Brilho.** Os refletores quase não fazem reflexo (`light_specular` 0,2): as marcas da lona são `Label3D` com luz, e com a câmera baixa os refletores do lado oposto as cobriam de branco. O reflexo do suor vem de luzes que só iluminam gente: as de preenchimento (`FILL_SHINE`) e uma só de reflexo na direção do painel (`SHINE`).
- **Névoa em volume ficou de fora.** Virava véu azulado na câmera baixa e só aparecia depois de alguns quadros (foto e vídeo não batiam). Medir mudança de luz sempre num vídeo (`tools/luta3d_filme.gd`), dos dois lados da jaula.
- **Níveis.** Desempenho e Equilibrado no Forward+ ficam sem refletores (`KEY_PLAIN`, `FILL_PLAIN`), com a sombra do painel em filtro um degrau acima (o mais simples sai pontilhado).
- **Ferramenta.** `tools/arena_fotos.gd` ganhou a tomada `busto` e `--cinema=0`. Para fotografar no Forward+: `--rendering-method forward_plus --rendering-driver vulkan` antes de `--script`.
- **Provas.** GL da main e GL deste ramo, Ultra, tomadas de `arena_fotos` em 1280 × 720: diferença máxima 0 em todas. `check_scripts` sem erro. `perfis-graficos`, `luz-da-luta`, `luz-da-arena` e `pele-3d` sem falha. Forward+ sem erro de shader nos níveis 1, 2 e 3. Menu e pesagem 3D fotografados nos dois renderizadores, sem mudança de tom.
- **Não testado:** placa de vídeo de verdade (tudo foi renderizado por software), quadros por segundo no PC, exportação do Windows e a reabertura em "Compatível" no Windows. Encarada, cartaz 3D e estúdio de fotos não foram fotografados no Forward+ (usam luz sem sombra, o mesmo caminho da pesagem). A malha dos corpos é a mesma.


## Rodada 263 de 31/12/2026 — CagePulse MMA 4.34.0 (versionCode 297) — Medição das telas, resumo em Negócios e botão Replay

Terceira leva da frente de interface, sobre a 4.30.0. Os números 4.31.0 a 4.33.0 são da luta, dos gráficos e dos estilos.

- **Medição** (`tools/todas_telas_runner.gd`). Cada tela aberta passa por `_text_load` (parágrafos com mais de duas linhas) e `_touch_load` (botões com menos de 44 px); saem `texto.txt` e `toque.txt` ao lado das fotos. Números e conclusão em [INTERFACE_TELAS.md](INTERFACE_TELAS.md): 76 das 92 telas medidas sem parágrafo longo, 88 sem botão pequeno.
- **Negócios** (`business_screen._summary`). Cartão no alto com mensalidades, negócios paralelos e o total por semana; antes era preciso somar os cartões.
- **Resultados.** Botão "Replay" com 44 px de altura (tinha 42).
- **Pasta de usuário separada.** O teste `interface-426` passa a rodar com `XDG_DATA_HOME` próprio na verificação, e o cabeçalho do `todas_telas_runner` pede o mesmo: as telas gravam ajustes em `user://settings.cfg`, e as sondas de luta que rodavam depois na mesma pasta liam esses ajustes (aviso da frente da luta).
- **O que a medição mostrou que já existia:** troca de aba com o dedo, aba presa no alto, rolagem guardada. Não refazer.
- **Não testado:** celular de verdade, APK e versão de Windows exportada.


## Rodada 260 de 31/12/2026 — CagePulse MMA 4.31.0 (versionCode 294) — Pose inteira na luta 3D e passo que sai da lona

Pedido do dono: "Corrija bugs de teleportes, pés contrários e quebras de quadril. Melhore o foot planting", estudando antes de implementar, para a versão pessoal e a da loja. Como funciona, medidas e o que ficou: [LUTA_3D.md](LUTA_3D.md), seção "A pose fica inteira".

- **Estudo.** `tools/defeitos_probe.gd` roda lutas inteiras na vista 3D e conta os defeitos que o olho pega. Na 4.25, em 52 minutos de luta, havia por minuto 5,5 saltos de um quadro, 675 quadros de pé virado além do tornozelo (quase tudo no chão), 116 de osso esticado, 5,4 estalos da bacia e 2,4 de cintura quebrada.
- **Passo que firma a pose** (`scripts/ui/fight2d/steady_3d.gd`): roda depois da pose de cada atleta e antes da separação dos corpos. Tira o salto de um quadro, freia o giro da bacia e do peito, limita a torção da cintura, devolve o comprimento dos ossos, corrige joelho ao contrário e pé virado, e não deixa mão, cotovelo, joelho e pé entrarem na lona. Depois dele: 1,9 saltos, 5,4 de pé virado, 0,8 de osso esticado, 0,3 estalos e 0,1 de cintura quebrada por minuto.
- **Reprise.** A correção vai na fita (índice 8), é misturada na câmera lenta e espelhada. Quadro sem fita recebe só o que não depende do quadro anterior. Saiu também um defeito antigo: na reprise espelhada do nocaute, em câmera lenta, as pernas alternavam de lado a cada quadro (`Capture.turned` virava os pés na própria lista guardada).
- **Passo da guarda** (`footwork_3d.gd`, `capture_layer.gd`): o pé sobe de 4 a 9 cm em vez de 2 e o calcanhar sai antes da ponta. O pé apoiado que escorrega caiu de 24% para 14% dos quadros em pé.
- **Ao fechar o jogo.** As tarefas de retrato em outra thread (`human_portrait.gd`, `human_photo.gd`, limpeza do cache em `portraits.gd`) agora são recolhidas em `Portraits._exit_tree`. Era a causa provável do aborto na saída citado na PASSAGEM. Não foi provado com os runners de captura.
- **Sondas.** `quadril_probe.gd` mede o joelho da guarda na perna apoiada. `luta3d_filme.gd` atravessa o fim do round. `CAGEPULSE_SEM_FIRMAR=1` desliga o passo.
- **Ficou:** joelho ao contrário por alguns quadros nas quedas (vem do `apart_3d.gd`) e cotovelo rápido demais nas cotoveladas do clinch. Impacto dos golpes, andamento das lutas, clinch, finalização e os comandos não mudaram nesta versão.
- Provas: as 26 sondas de luta da verificação, `defeitos_probe.gd`, `pes_probe.gd`, `check_scripts`. Vale igual para celular e PC. **Sem teste em aparelho**: só computador, com vídeo por software.

## Rodada 259 de 31/12/2026 — CagePulse MMA 4.30.0 (versionCode 293) — Passe tela a tela: metas, proposta, recusa que confirma e listas em grade no PC

Segunda leva da frente de interface, sobre a 4.26.0. Os números 4.27.0 a 4.29.0 são das frentes da luta, dos gráficos e dos estilos; se esta entrar antes delas, quem vier depois refaz só as linhas de versão. O inventário das 93 telas, com o que mudou em cada versão e o que falta, está em [INTERFACE_TELAS.md](INTERFACE_TELAS.md).

- **Temporada** (`SeasonKit._goal_card`, `GoalRing`). Cada meta tinha quatro linhas de texto sob o título. Agora o anel mostra o andamento (vira o visto quando fecha), o "2 de 4" vem em número grande, o prêmio em selos e a explicação em uma linha que abre no toque. A noite de gala usa o mesmo cartão. O cartão curto do Início não mudou.
- **Proposta de luta** (`offer_screen.gd`). A bolsa ficava três cartões abaixo do confronto. Bolsa, bônus de vitória e chance pelas apostas vêm em números grandes logo sob os nomes; lugar no card, rounds, camp, fuso e fama viraram selos no lugar de três frases. O cartão "Bolsa" ficou só com a parte da academia e o prazo. Na carreira de atleta, `athlete_screen._offers` ganhou os mesmos três números.
- **Recusar pede confirmação.** Na tela da proposta e nos botões "Recusar" e "Recusar todas" da caixa de entrada (`InboxKit.buttons`). Um toque errado tirava a luta da mesa sem volta. Em Caminhos de luta também ("Recusar todas"); o `booking_scope_ui_runner` dá o segundo toque.
- **Contrato de TV** (`tv_screen._current`). O que a TV paga por Fight Night e por evento numerado e as semanas que restam em números grandes; pay-per-view, bônus de audiência e meta em selos.
- **Listas em grade na tela larga** (`UIKit.list_box`). Devolve um `VBoxContainer` no celular e um `GridContainer` de duas colunas quando `UILayout.columns_for` deixa. Mercado e Elencos usam; no PC o Mercado mostrava três nomes por vez. `progressive_roster.gd` já sabia encher grade.
- **Espera dos elencos** nos modos de exibição com a barra de tempo (`busy(..., "elencos")`, 6 s na primeira vez).
- **Telas que quebravam sem parâmetro.** `challenge`, `offer_set` e `venue` liam `params["..."]` direto; abertas sem o alvo davam erro de script e tela vazia. Agora caem no aviso que já existia.
- **Traduções** dos textos novos nos seis idiomas (`data/i18n/*.json`), inclusive "+%d de reputação", "+%d de apoio", "+%d de prestígio" e "+%d de confiança", que antes apareciam em português dentro da frase traduzida.
- **Fotos de todas as telas** (`tools/todas_telas_runner.gd`): menu, empresário, presidente e atleta; `--telas=` fotografa só as escolhidas e `--pc` roda no modo computador.
- **Provas.** `check_scripts` 1273 sem erro; `toques`, `menus-navegacao`, `interface-426`, `mesmo-rosto` e `offer_preview_runner` sem falha; fotos de antes e depois no celular e no PC.
- **Não testado:** celular de verdade, APK e versão de Windows exportada. Tablet só pelo mesmo caminho de largura do PC.

## Rodada 255 de 31/12/2026 — CagePulse MMA 4.26.0 (versionCode 289) — Entrada sem imagem parada, esperas com aviso e Opções em abas

Pedido do dono: "Melhore a entrada no jogo pra não parecer que travou", "Otimize carregamento do jogo e corrija bugs" e "Melhore de forma substancial UI/UX/Interface/Design e qualidade de vida de TODO o jogo", estudando antes de implementar, para a versão pessoal e a da loja. Sobre a 4.25.0 (PR #361). Esta frente não mexe em `scripts/ui/fight2d/`, em `fight_screen.gd` nem no `audio_manager.gd`.

- **O que travava.** Os autoloads puxam 326 scripts (7,5 MB) e a engine compilava tudo antes do primeiro quadro: 8 s com os dados exportados e 11 s rodando do código, só com a imagem de abertura (servidor de 4 núcleos, sem placa de vídeo). Parecia travado porque estava parado.
- **Entrada** (`override.cfg`, `scripts/boot/boot.gd`, `scenes/boot.tscn`). O `override.cfg` faz os cinco autoloads nascerem com `autoload_stub.gd` (vazio), põe o autoload `Boot` por último e troca a cena de entrada pela vazia. O `Boot` aponta os autoloads para os scripts de verdade nas configurações em memória (o compilador passa a enxergar os tipos certos), mostra a abertura com uma barra andando, compila tudo numa thread, troca o script de cada nó (`remove_child`, `set_script`, `request_ready`, `add_child`) e chama `main.tscn`. A abertura aparece em 0,6 s; o menu chega no mesmo tempo de antes. Ferramentas (`--script`), cena avulsa, sem tela e `--write-movie` trocam os scripts na hora, no `_init` do `Boot`, e ficam como sempre foram. **O editor não lê `override.cfg`**: nele nada muda. Sem o arquivo, o jogo abre do jeito antigo. O arquivo agora vai no pacote exportado (saiu do `exclude_filter`).
- **Medir.** `godot --path . -- --sonda-entrada` (com tela) imprime os marcos (`BootClock`). `-- --roteiro=NOME` roda `tools/NOME.gd` dentro do jogo de verdade; `tools/esperas_roteiro.gd` passa por criar carreira, abrir carreira e entrar na luta.
- **Esperas** (`UIManager`). Entrar numa luta 3D mostra a cortina "Preparando o octógono" antes de a tela travar na montagem (`HEAVY_SCREENS`, `_open_later`, `_veil`); ela sai depois do primeiro quadro da luta. Toque num modo com as telas ainda compilando abre "Carregando" em vez de travar. `busy(texto, dica, chave)` ganha uma barra pelo tempo da última vez no aparelho (`user://esperas.cfg`). Criar carreira diz a etapa (`WorldGenerator.stage`, `STAGES`); o cenário passou a criar o mundo numa thread. Abrir carreira lê, descomprime e interpreta o arquivo em outra thread (`GameManager.load_save_async`).
- **Onde o tempo de criar carreira vai** (32 s aqui, 3.026 atletas; não foi otimizado): `RealWorld.apply` 10,2 s, `Career.open_houses` 7,6 s, `portrait_cast.opening` 7,0 s, `RealWorld.activate` com as categorias 3,2 s. É o próximo alvo de quem for acelerar.
- **Correções.** Voltar não sai mais de uma luta de carreira do jogador em andamento (`UIManager._live_fight`; dava para refazer a luta com outro plano, e o aviso que existia nunca aparecia). Falha ao salvar avisa (`GameManager.save_failed`). Mods só relê a carreira com o mundo parado e volta ao Início. A importação em lote do Editor não morre quando a folha é fechada. O aviso respeita a opção Vibração. O "Continuar" só aponta para um espaço depois de a carreira abrir. `confirm()` aceita `danger` e reconhece o texto traduzido.
- **Interface.** Opções em cinco abas (Geral, Tela, Luta, Som, Dados) no lugar de um rolo com quinze seções; o PC usa `flat = true` e segue com as páginas dele. Saíram os dois controles de dicas, mortos desde a 1.2.0. Mercado com ordem (indicados, nível, idade, vitórias) e "Mostrar mais" depois de 80. Fechar turma e abrir loja confirmam. Toque num botão travado mostra o `tooltip_text` num aviso (`main._explain_disabled`). Chips com 60 de altura (`UITokens.H_CHIP_MIN`).
- **Licença do áudio.** A linha do FluidR3_GM em Créditos e o texto em Licenças vieram do ramo `claude/cagepulse-audio-licenca`.
- Provas: `interface_426_runner` (nova, na Action), `tap_count_runner`, `menus_navegacao_runner`, `slots_test`, `scenario_test`, `check_scripts`, `world_sim`.
- **Não testado:** celular de verdade, APK montado e Windows exportado. A entrada foi medida com os dados exportados soltos numa pasta, que é o caminho que o Android usa para ler o `override.cfg`. A cortina da luta foi vista só com o desenho por software, onde o primeiro quadro leva 25 s.
- **Ficou de fora:** tamanho da interface no celular, desfazer ao recusar proposta, busca por nome no Mercado e no Elenco, e o dreno das tarefas de `HumanPortrait` e `HumanPhoto` em `Portraits._exit_tree` (provável causa do aborto ao fechar; os arquivos são da frente da luta).

## Rodada 254 de 31/12/2026 — CagePulse MMA 4.25.0 (versionCode 288) — Trilha nova e som da luta com instrumentos gravados

Pedido do dono: "crie músicas melhores também, e melhore também o sistema de som das lutas, de impacto, de torcida e muito mais", para a versão pessoal e a da loja, estudando antes de implementar. Como funciona, como gerar e o que falta: [AUDIO.md](AUDIO.md). Origem e licença de cada arquivo: [assets/audio/FONTES.md](../assets/audio/FONTES.md).

- **Estudo.** O áudio da 4.24 era todo síntese e nunca tinha sido ouvido. A música tinha de 37% a 66% da energia abaixo de 120 Hz (o celular não toca), o tema de 55 s cobria todos os menus e a torcida eram dois laços de 32 s.
- **Instrumentos gravados.** O banco FluidR3_GM (Frank Wen, licença MIT, pacote `fluid-soundfont-gm`) é tocado pelo FluidSynth em `tools/audio/sf.py`. O banco não entra no jogo. O aviso da licença está em `assets/audio/LICENCA_FLUIDR3.txt` e entra no pacote (`assets/audio/*.txt` no filtro de exportação).
- **Música** (`tools/audio/gera_trilha.py`, `trilha.py`): dez faixas compostas aqui, 8,5 minutos ao todo (eram 3,6). `tema` com 89 s, `noite` com 70 s, duas faixas novas de gestão (`gestao`, `academia`), a entrada e as cinco entradas por gênero com os mesmos BPM do `Walkout`, e as vinhetas `win`, `lose`, `title` e `achievement`.
- **Menus.** `AudioManager.screen_changed` reveza `tema`, `gestao` e `academia` nas telas de gestão (duas voltas cada) e não recomeça a faixa na troca de tela.
- **Golpes** (`tools/audio/gera_luta.py`): a base sintetizada ganha palma, baqueta, aro, bumbo, surdo e tom gravados, cauda mais longa e grave que aparece no celular. De 4 a 6 tomadas por golpe. `impacto_grave` entra por cima do golpe cheio.
- **Torcida.** Três laços de 48 s (calma, viva, quente), aplauso gravado, vozes de coro por baixo das sintetizadas, mais tomadas em cada reação. A arquibancada tem vida própria: gente solta dos dois lados, palmas em coro, suspense na sequência e fotógrafos no nocaute.
- **O palco não mudou.** `FightStage2D` chama os mesmos nomes de som. Nada da frente da luta nem dos menus foi editado.
- Provas: `som_luta_probe` (com `_stand_checks`), `combate_vozes_probe`, `entrance_music_test`, `arena_probe`, `check_scripts`.
- **Ninguém ouviu.** Só medidas. Sem teste em aparelho. O áudio foi de 8,1 para 18 MB.

## Rodada 253 de 30/12/2026 — CagePulse MMA 4.24.0 (versionCode 287) — Compra única na edição da loja

Decisão do Murilo: grátis para baixar, com uma compra única. Junta também a arena, os controles, os modos, os corpos, o rosto e o dinheiro da luta que entraram na main depois da 4.23.0.

- **Regra** (`scripts/core/full_career.gd`): 52 semanas grátis em cada carreira. Depois, a semana não vira sem a Carreira Completa. Luta rápida, Competição, Noite, Arcade, Boxe e Mods ficam grátis. A versão pessoal nunca cobra.
- **Google Play** (`scripts/autoload/store.gd`): produto `carreira_completa`, não consumível. O plugin em `addons/` é o mesmo do Mais Uma Rodada e só é ligado por `tools/edicao_loja_aab.sh`.
- **Idiomas:** as telas da compra estão nos seis idiomas. O resto do catálogo parou no tempo: `tools/i18n_check.py` ainda acha perto de 10 mil textos sem tradução em cada um.
- Provas: `full_career_probe.gd` e `compra_shots_runner.gd`. A compra de verdade só dá para testar no app instalado pela Google Play.

## Rodada 252 de 30/12/2026 — CagePulse MMA 4.23.0 (versionCode 286) — Luta em 3D refeita, momentos decisivos e Combate enxuto

Base `dd472af8` da 4.22.1. Pedidos do dono: levar os gráficos e a modelagem ao nível de duas imagens do UFC Undisputed 3, "os corpos n PARECEM pessoas reais", e "capriche mais no impacto dos golpes, postura, quebra ali de quadril mais realista, dano e sangue imensamente mais realista, cabelos e barbas muito melhores". Detalhes em [CORPO_ESTUDIO.md](CORPO_ESTUDIO.md).

- **Corpo.** A malha CC0 do jogo carrega a anatomia das bases humanas do Blender Studio (CC0), homem e mulher, com proporção, massa e cor de pele medidas em gente de verdade.
- **Cabelo, barba e rosto.** Saem da foto do retrato: linha da testa, franja, altura, largura, sobrancelha, barba e cor do fio. Comprido entra preso.
- **Dano e sangue.** Mapas assados na forma do rosto e do tronco (`tools/corpo3d/sangue`). O estado da luta diz só quanto cada filete já andou, e a reprise refaz o mesmo desenho. O lado ferido é do atleta (`BodyWear.sides`).
- **Golpes.** Impacto com peso, postura curvada, quadril que gira antes do ombro, clinch que anda, golpe perto do tempo real.
- **Arena.** Poste acolchoado, imprensa em volta, lona cinza, luz de cima. A arena nova e a transmissão entram na versão seguinte (PR #346).
- **Tela da luta.** Em pé, só o octógono, o placar e os quatro gritos. Até três momentos decisivos por luta em todos os modos, no boxe inclusive.
- **Combate.** Até quatro matérias por semana, só com fato novo, sobre equipe, rivais, quem o jogador segue e cinturão. Três vozes fixas.
- **Marca.** Logo novo, sem as iniciais (PR #345).
- Sem teste em aparelho Android físico.

## Rodada 251 de 30/12/2026 — CagePulse MMA 4.22.1 (versionCode 285) — Direto no corpo com o braço esticado

O CI da 4.22.0 reprovou o direto no corpo: cotovelo em 115 graus, com mínimo de 118. O defeito já existia na 4.21.2. Com 36 golpes por versão, a mediana era 112 graus lá e 113 na 4.22.0. A prova usava só 6 golpes e passava ou caía por sorte.

- `FightStage2D._hit_gap`: `direto_corpo` para na mesma distância do `direto_plexo` (`HIT_GAP["maos"] + 0.72`; antes era sem o acréscimo). A mediana foi a 135 graus em 36 golpes, e o punho continua encostando no corpo.
- `distancia_soco_probe` mede 12 golpes por caso, o dobro.
- Conferido em imagem com `fight_strip.gd --case=golpes9 --contatos --3d`. As 40 provas de golpe, contato e corpo passaram.

## Rodada 250 de 30/12/2026 — CagePulse MMA 4.22.0 (versionCode 284) — Rostos de foto, lutas de transmissão, carreiras vivas e pontos fortes

Base `9a74c49a` da 4.21.2. Quatro frentes juntas no PR #341.

- **Rostos** ([como funciona](ROSTOS_4_22_0.md)): cada atleta gerado usa a foto inteira de uma pessoa fictícia, só dele, escolhida por origem, país, tom, corte, barba, idade e peso. 1.554 pessoas no banco. Quando a origem fica sem ninguém livre, o jogo cria uma pessoa nova com a cabeça de uma e os traços do centro do rosto de outra. `Portraits.VERSION` 116.
- **Lutas** ([o que mudou](LUTAS_4_22_0.md)): parada, comemoração, clinch na grade, cortes de câmera e guarda no padrão da transmissão. O quadril não dá mais um pulo em passada larga (`Capture._eased`). O placar de golpes não dispara mais (128 a 2 virou impossível, `placar_golpes_probe`).
- **Carreiras e notícias** ([regras e números](FASES_CARREIRA.md)): fases com causa e fim, sensações, pedidos dos atletas e notícias refeitas.
- **Pontos fortes e fracos, curiosidades e fotos salvas** ([detalhes](LEITURA_ATLETA_4_22.md)): em toda ficha, com a leitura contra o adversário.
- Fechar a ficha ou o editor antes de o boneco 3D ler o retrato podia derrubar o jogo: `HumanPortrait.ensure` recebia uma função solta de uma tela já apagada. Agora recebe método (`_portrait_read`).
- Editor de atleta: a medida ou o atributo escolhido voltava branco sobre branco no papel escuro. A letra segue o contrário da chapa.
- A fase da carreira aparece uma vez só na ficha. `round_tv_runner` compara o lance pelo número.
- `tests/mundo_26sem.txt` regravado: as fases e o placar mudam o mundo de propósito.
- Sem teste em aparelho Android físico.

## Rodada 249 de 28/12/2026 — CagePulse MMA 4.21.2 (versionCode 283) — Arte dos cartazes leve

Pedido do dono, com a 4.21.1 instalada: "opçao rapida de deixar sem a arte pq ta deixando o jogo lento, talvez deixe a arte, mas use o retrato de foto ou o 3d pode ser?"

- `AppSettings.poster_art`: `leve` (padrão, foto ou retrato), `3d` (boneco posado) e `sem`. Troca no botão **Arte** da página do evento ou em Opções → Gráficos.
- Abrir a página do evento travava 9,5 s no PC com o boneco 3D e 1,3 s com a foto (`tools/arte_leve_runner.gd`).
- O fundo da noite é pintado uma vez e guardado (`NightArt._bake`). Antes o shader refazia a conta a cada quadro, inclusive no Início.
- Sem medição em celular.

## Rodada 248 de 28/12/2026 — CagePulse MMA 4.21.1 (versionCode 282) — Rostos dos saves antigos e fechamento da 4.21

Base `af211ab7` da 4.21.0.

- Atleta sem `studio_cast` no save volta a usar a conta de rosto de antes da 4.20 (`StudioPortrait.casting`, `old`). A mudança de etnias podia trocar a cara dele. `Portraits.VERSION` 115.
- Sul da Ásia aceita rosto mediterrâneo como segunda opção, porque o banco só tem quatro mulheres da região.
- Encarada: o painel dobra nas pontas, e o fim do cenário não aparece mais por cima do ombro.
- Provas de uniforme e de elenco de rostos atualizadas para o que a 4.18 e a 4.20 mudaram de propósito. `tests/mundo_26sem.txt` regravado: origens dos países e `_call_elite` mudam o mundo.

## Rodada 247 de 28/12/2026 — CagePulse MMA 4.21.0 (versionCode 281) — Cartazes 3D, encarada filmada, estatísticas e scouting

[O que mudou](CARTAZES_ENCARADA_4_21_0.md). Base `bc9ee4c8` da 4.20.0. **Em andamento: veja o que falta na [PASSAGEM.md](PASSAGEM.md).**

- Cartaz próprio de cada noite com os bonecos 3D posados (`scripts/ui/night_art/`), em nove composições.
- Encarada filmada em 3D (`scripts/ui/faceoff/`).
- Estatísticas com recortes, mapa e projeção. Scouting com dossiê e mapa de alvos.
- Fechados: gancho a 30 quadros, alcance do reto, quadril da guarda e o portão de dez anos do empresário.

## Rodada 246 de 28/12/2026 — CagePulse MMA 4.20.0 (versionCode 280) — Elencos das ligas, aviso do assistente e arte de lenda

[Pedidos, o que mudou, testes e limites](ELENCOS_LENDAS_4_20_0.md). Base `170db14c` da 4.19.0.

- Tela Elencos (`OrgRostersScreen`, `OrgWatch`): principais, promessas, livres e elenco inteiro de cada organização.
- Aviso semanal do assistente quando alguém de outra organização pode assinar.
- Cartaz, placa e selo de lenda (`LegendArt`, `LegendStatus`). Aviso de recusa mais curto e que sai com um toque.
- Retratos: 117 países ganharam origem própria de rosto e nome (`Portraits.VERSION` 114).
- A ficha de lenda estourava a memória no APK de código 279 (`LegendArt._fitted`). Corrigido no 280.
- Luta: a luva que erra não atravessa mais o rosto na volta (`_clear_miss`), o soco no corpo dobra o joelho (`BUCKLE_BODY`) e a costela cede antes da bacia.
- Reprovam, como antes: `arcos` (alcance do reto), `contato-3d-30` (um gancho), `rebolado` e o portão de dez anos do empresário (3,1 pontos para um limite de 3,0).

## Rodada 245 de 28/12/2026 — CagePulse MMA 4.19.0 (versionCode 278) — Replay fiel, golpes no alvo e corpo medido na fonte

[Defeitos corrigidos, medidas, testes e limites](CONTATO_CORPO_4_19_0.md). Base `6dbf4cdb` da 4.18.0.

- O replay 3D repete o joelho da guarda, que a 4.18 deixava fora da fita. Fita antiga continua abrindo.
- Chutes de quem é bem mais baixo chegam à cabeça e às costelas. Uppercut 2D sobe de baixo e a canela defende mais alta.
- `HumanFit.ADULT` refeita com os dados públicos da ANSUR II. Antebraço e ombro mais perto da tabela.
- Barba ruiva cheia, testa sem faixa de sombra em pele escura e Weili Zhang de cabelo liso (`HumanPortrait.VERSION` 3).
- A Casa da Luta não cancela mais a temporada por falta de técnico livre no prazo.
- Bateria local no Windows: rode com `--headless` e `APPDATA` descartável. A importação altera centenas de `.import`, que ficam fora do commit.

## Rodada 244 de 28/12/2026 — CagePulse MMA 4.18.0 (versionCode 277) — Corpo na medida de cada peso e luta em pé mais natural

[O que mudou, medidas, fontes, testes e limites](MOVIMENTO_4_18_0.md). Base `387b649f` da 4.17.0.

- Cabeça e pescoço maiores, ombros, braços e pernas presos à faixa real de cada altura e peso (`HumanFit.ADULT`).
- Tatuagem colorida no 3D, relevo muscular mais visível e nove atletas acertados por foto de corpo.
- Base mais longa, ritmo e balanço do tronco, e soco reto que chega quase esticado.
- Sondas novas: `corpo_real_probe` e `distancia_soco_probe`. `contorno-membros` segue reprovando, como antes.
- O APK que instala por cima do jogo do dono precisa do certificado `353de71e…`. A chave não está no repositório nem nos segredos.

## Rodada 243 de 28/12/2026 — CagePulse MMA 4.17.0 (versionCode 276) — Rosto, corpo e estilo de cada atleta

[O que mudou, medidas, testes e limites](CORPO_ESTILO_4_17_0.md). Base `cd862c16` da 4.16.0.

- Barba, têmpora, linha do cabelo e cabelo raspado mais perto da foto. A leitura guardada no aparelho se refaz (`HumanPortrait.VERSION` 2).
- Pernas e tronco usam o alcance de perna oficial do UFC. Ombro mais alto e base mais fechada em pé.
- `RealStyle` traz entrada, ritual, encarada, comemoração e voz de 37 atletas, com papakha e tymaq na caminhada.
- `contorno-membros` segue reprovando, como antes. Sem teste em aparelho físico.

## Rodada 242 de 28/12/2026 — CagePulse MMA 4.16.0 (versionCode 275) — Cabeça 3D feita a partir do retrato

[Onde conferir, funcionamento, testes e limites](ROSTOS_4_16_0.md). Base `9428f98e` da 4.15.0.

- A foto baixada do atleta real, ou o retrato realista do gerado, dá ao boneco 3D a pele, a barba, o cabelo, a cor dos olhos, a expressão de repouso e a largura do pescoço. `human_portrait.gd` lê em segundo plano e guarda em `user://escaneados`.
- Cabelo comprido refeito em `HumanLocks._curtain`: risca, franja, queda, volume e cor da foto. Mullet sai só da nuca, e a foto não troca o corte dele.
- Ficha 3D, editor, pesagem e encarada se refazem quando a leitura termina. A luta usa a que estiver pronta. Atleta editado pelo jogador não muda.
- Proporções do corpo corrigidas na régua comum (`AthleteAnatomy.BARE`, `HumanFit._tall`): menos volume, membros e quadril mais finos nos reais, antebraço mais curto.
- Sem teste em aparelho Android físico. O estado para continuar está em [HANDOFF_ROSTO_CORPO_3D.md](HANDOFF_ROSTO_CORPO_3D.md).

## Rodada 241 de 28/12/2026 — CagePulse MMA 4.15.0 (versionCode 274) — Retratos de estúdio e cartéis de circuito

[Medidas, regras, testes e limites](RETRATOS_4_15_0.md). Base `b1a639c7` da 4.14.0.

- Retratos gerados com corte, pose, luz frontal e fundo medidos nas fotos oficiais do UFC. Pescoço, queixo e trapézio refeitos com a mesma luz na cabeça e no corpo. Cache 113.
- Atletas gerados fora do UFC, sem contrato e promessas têm número de lutas compatível com a idade e o caminho. `circuit_records.gd` acerta uma vez os saves antigos, só com lutas anteriores às registradas.
- **A Casa da Luta** tenta abrir em todo o mês de fevereiro e aceita prospecto com até quatro semanas de descanso. Duas falhas de `reality_test` na segunda temporada seguem abertas, como na 4.14.0.
- `cartel_circuito_test` entrou na Action e a impressão de 26 semanas foi atualizada. Sem teste em aparelho Android físico.

## Rodada 240 de 28/12/2026 — CagePulse MMA 4.14.0 (versionCode 273) — Pescoço, contato e dano progressivo

[Como conferir, testes e limites](ANATOMIA_4_14_0.md). Base `27aedbb1` da 4.13.0.

- Pesagem e encarada partem da posição dos olhos em relação ao peito de cada atleta. O pescoço ganhou contorno, compensação no giro e relevo em função da pose. A ficha recebeu nova transição sob a mandíbula e cache 112.
- A ativação por membro acompanha a solução de movimento. A segunda camada da compressão muscular retorna com atraso. A exposição do olho ferido acompanha o edema, com pálpebras independentes.
- O sangue passa ao tronco pelo contato no clinch e no chão. Os apoios transferem parte das manchas úmidas da lona. O efeito respeita a reprise e os filtros de lesões.
- Testes de pescoço, musculatura, pálpebras, gotas e catálogo 2D e 3D sem falhas. Regras e saves preservados. Capturas em Linux, sem aparelho Android ou Windows físico.

## Rodada 239 de 28/12/2026 — CagePulse MMA 4.13.0 (versionCode 272) — Esquiva, transmissão e perfil Máximo

[Controles, referências, testes e limites](TRANSMISSAO_4_13_0.md). Base `637c14d1` da 4.12.0.

- **Luta rápida** aceita esquiva com recuo e pivô, finta de nível e respostas com janela de tempo. A IA do controle direto aprende as saídas repetidas. O resultado das 616 lutas da referência permaneceu igual.
- **Opções → Gráficos → Máximo** fixa Ultra no PC e no celular. Alto e Ultra compartilham os detalhes de corpo, cabelo, barba, lente e sombras. Retratos de encarada a 1536 e pesagem a 2048 de altura no Ultra.
- Entrada com vapor, passada e gesto sincronizados. A apresentadora gira a placa no intervalo. Nova lona em 2D e 3D, portão e postes em 3D. O juiz segue o contato e a névoa do suor é reproduzível.
- A captura em área de luta de 1920 × 1080 usou palco de 3840 × 2160 no Linux. Os ensaios não medem a taxa de quadros no aparelho. Persistem os avisos de duas instâncias ao encerrar a interface.

## Rodada 238 de 28/12/2026 — CagePulse MMA 4.12.0 (versionCode 271) — Ritmo, uniformes e córner

[Como jogar, medidas, testes e limites](RITMO_4_12_0.md). Base `83e84334` da 4.11.0.

- Guarda, jab, gancho, chute circular, respiração e ponte de quadril revistos. O histórico passou de 10 para 14 contatos exatos em 14, em ambos os palcos. Corrigida a defasagem de quadro da reprise 3D. Calção duplo com forro independente, acabamentos e cós de boxe individual.
- **CagePulse TV → Técnicas → Combinar** aceita até cinco golpes com defesa e troca de atacante. A leitura da reprise abre o treino de resposta com cópias dos atletas. A prancheta oferece plano base e duas condições em MMA e boxe profissional.
- **Projetos da casa** no início da carreira de empresário ou presidente. Acompanhamento de oito semanas com investimento, revisão na quarta, prorrogação e histórico. A preferência do córner é local e os projetos usam o apoio já persistido na carreira.
- O catálogo de 188 demonstrações passou nos dois palcos. A impressão sequencial e paralela ficou igual à referência. Há ressalvas sobre dobras e sobreposição no solo, duas instâncias ao encerrar a interface e divergência do estado aleatório depois de passar o mundo por JSON, também observada sem projeto. Sem teste em aparelho físico.

## Rodada 237 de 28/12/2026 — CagePulse MMA 4.11.0 (versionCode 270) — Luz, guarda e reação

[Comparações, referências e testes](LUZ_4_11_0.md). Base `bdc09ac1` da 4.10.0. Em **CagePulse TV → Técnicas**, compare os dois palcos e a volta da guarda após um direto no corpo. O resultado simulado e a carreira não mudaram.

- Sombras articuladas na lona acompanham os apoios, com luz lateral e penumbra por altura. No PC em Alto ou Ultra com Cinema, a exposição curta acompanha a mão ou o pé e sai ao pausar. A lente também usa a profundidade no entorno dos atletas.
- A pele recebe oclusão das dobras do modelo individual. Foram revistos olhos, cílios, suor, cabelo, tecido e lona. Houve ajustes na inclinação da guarda, na mão que protege a mandíbula e na distribuição da reação ao golpe no corpo.
- O catálogo percorreu 188 sequências por palco. A varredura cobriu 36.524 quadros sem pés invertidos. Os três testes novos exercitam ótica da arena, sombras laterais e reação no tronco. Permanecem limites de realismo em pegadas, pelos e contatos no solo.

## Rodada 236 de 28/12/2026 — CagePulse MMA 4.10.0 (versionCode 269) — Técnicas, trote e contato

[Uso, cobertura e testes](TECNICAS_4_10_0.md). Base `076b8193` da 4.9.0. No menu principal, abra **CagePulse TV**, escolha a dupla e entre em **Técnicas**. O treino usa um mundo separado e as mesmas rotinas visuais da luta. Não houve migração do save nem alteração do resultado do motor.

- A biblioteca inclui 188 demonstrações, com os 137 golpes em pé do catálogo, controles de lado e velocidade, bloqueio, pausa no contato, câmeras e troca de palco.
- O percurso do trote sincroniza câmera, equipe e passos nas entradas agitado, festa e esquiva. A iniciativa, a fadiga e a escola modulam a leitura da guarda. Ajustados tempos articulares, apoio no início dos chutes, pegadas, projeções e raspagens.
- O cache de retratos passou para 111. Revistos olhos, orelhas, mandíbula, pescoço e luz. Ajustadas a forma do braço e do tronco e a resposta da pele e do suor em 3D.
- Os testes percorrem as 188 demonstrações em cada palco. A varredura de pés cobriu 36.524 quadros. A impressão de 26 semanas continua em `b98d3530451348ba` em ambas as execuções. Consulte o documento para o alcance das medições e os limites visuais.

## Rodada 235 de 28/12/2026 — CagePulse MMA 4.9.0 (versionCode 268) — Mundo, Radar e TV das ligas

[Uso, limites e testes](MUNDO_4_9_0.md). Base `34e374b3` da 4.8.0. Abra **Início → Mundo**, visite uma organização, selecione **Radar** e marque um alvo. No menu principal, **CagePulse TV** oferece três exibições para assistir ou jogar.

- **Mundo.** A rota de `Promotions.series_route` une diretório, página da liga, card e pacote visual da TV. O índice inclui as séries geradas pelo calendário. Mantivemos as fichas das casas e a chave da temporada. O Balanço compara períodos, abre as lutas por desfecho e leva ao replay salvo.
- **Carreira.** `competition_watch.gd` guarda avisos e alvos em `w.site.radar` e reúne as chamadas, os resultados e as oportunidades a cada semana. O Radar usa a observação com custo e prazo, a negociação e as condições de escalação da carreira.
- **Transmissão.** Sete famílias gráficas, emissoras e dados por liga em 2D e 3D. Os destaques durante o round contam apenas ações observadas. Os replays de arquivo ocultam parciais incompletas.
- **Verificação.** 1.083 scripts, 2.862 combinações da TV, 52 semanas nos dois papéis, 1.200 lutas, dois saves antigos e a impressão de referência preservada. O replay 3D abriu nos dois pacotes no Linux. Faltam testes nativos, traduções secundárias e investigar avisos de objetos pendentes ao fechar os testes gráficos.

## Rodada 234 de 28/12/2026 — CagePulse MMA 4.8.0 (versionCode 267) — Combate e retratos de imprensa

[Uso, limites e reprodução dos testes](COMBATE_4_8_0.md). Base `f20b6ef9` da 4.7.0. Para conferir, abra **Início → Combate**. A busca em Fotos aceita nomes sem acentos. A primeira semana já traz entrevistas e treinos simulados.

- **Redação.** O arquivo mantém 12 edições. As novas seções usam os dados da carreira e as falas dadas pelo jogador. Nas 13 edições do ensaio foram 133 matérias, 26 entrevistas e 20 análises.
- **Lances.** O Raio X liga a foto ao recorte e à ação citada. Vídeos permite pausar, avançar por foto, rever em câmera lenta, salvar um cartaz e abrir a gravação na TV. O treino isolado aparece identificado.
- **Retratos.** O cache v110 diferencia a imagem da ficha, a encarada, a coletiva e a capa. O estúdio atualiza a luz, o relevo facial, as expressões, o contorno do queixo e a passagem para o pescoço. A galeria oferece seis cenários.
- **Verificação.** Passaram 1.071 scripts, 1.200 lutas, 52 semanas em cada papel, saves 4.1.1 e 4.3.0, 90 verificações de controle e 36.524 quadros de pés. A impressão sequencial e paralela ficou em `b98d3530451348ba`. Android e Windows tiveram os recursos testados no Godot para Linux. Faltam testes em dispositivos físicos.

## Rodada 233 de 28/12/2026 — CagePulse MMA 4.7.0 (versionCode 266) — Distância e contato

[Referências, medições e reprodução](OCTOGONO_4_7_0.md). Base `8b801c71` da 4.6.0. Em **Noite de lutas → Demonstração · Lessa × Brook**, observe no primeiro round a medição da mão, a esquiva do jab, o chute brasileiro na guarda, a entrada no clinch e a queda. Os dois modos recebem a mesma fita.

- **Leitura por estilo.** Em Noite de lutas e nas carreiras com ajustes, a aptidão de cada atleta, a distância e a resposta recente do rival pesam na escolha da ação. A medição não pontua. O motor registra a finta de alcance e o recuo que de fato abriu distância. Há 288 pares de lutas, com 48 por escola, em `octagon_style_probe.gd`. A carreira clássica preserva sua sequência de resultados.
- **Trocação.** A passada varia com a envergadura. A mão traseira volta ao queixo e o pivô acompanha a perna em vez de puxar o tórax na volta do chute brasileiro. `range_hand_probe.gd` confere a mão dianteira e a reprise. `angle_contact_probe.gd` mede a luva, a canela e a planta nos deslocamentos laterais e testa a inclinação na esquiva e no bloqueio.
- **Grade e chão.** O controle depende da posição real junto à cerca. A inversão alivia a pressão, a levantada livre abre distância e a ponte altera as chances de passagem. O joelho, a palma e a nuca acompanham a descida. `wall_grapple_probe.gd` cobre quatro formatos de arena.
- **Corpo.** A torção mantém mais volume na cintura e o ombro acompanha a projeção do braço. O 2D trata a forma do cotovelo e o apoio na ponta do pé. No 3D a luz responde à compressão e à distância dos painéis, com simplificações no perfil Desempenho.
- **Verificação.** Passaram 1.062 scripts, 1.200 lutas, as duas temporadas de 52 semanas, as 26 semanas em paralelo e em sequência, dois saves antigos e 36.524 quadros de pés. Os recursos dos dois pacotes abriram a luta e a reprise no Linux com GL Compatibility. O controle passou em 90 verificações diretas e nas rotas dos pacotes. Faltam medições em aparelhos reais.
- **Pendências.** O teste de dez anos passou no presidente. No empresário repetiu a falha anterior do nível do top 5, de 82,9 para 79,3. A pressão junto à grade pode durar demais. As recuperações têm durações diferentes entre as vistas. Ainda há pequenas sobreposições na volta de chutes e o aviso de dois objetos ao fechar a cena.

## Rodada 232 de 28/12/2026 — CagePulse MMA 4.6.0 (versionCode 265) — Queixo, guarda e queda

[Comparações, medições e reprodução](NATURAL_4_6_0.md). Base `4e302e5a` da 4.5.0. Em **Noite de lutas**, veja a frenagem, o primeiro ataque a partir da guarda, o pivô dos chutes e a descida até a lona.

- **Retratos Realistas.** O arco de cada lado da mandíbula controla a sombra sob o queixo. O pescoço acompanha a constituição do atleta até o trapézio. Cache 109. As 24 poses preservaram a identidade e as 768 miniaturas passaram na prova de opacidade interna.
- **Movimento.** Bacia e ombros acompanham o apoio em tempos distintos. A emenda da guarda lateral usa a última pose desenhada. No 3D, o pé que sustenta o chute fica no pivô e a passagem para o solo parte da pegada em pé. A reprise inclui o balanço e os apoios. Os 32 contatos amostrados conservaram o instante anterior na respectiva vista e taxa.
- **Câmeras e materiais.** A lateral mantém os pés no plano aberto, acompanha a queda e ilumina os membros pelo lado correto. No 3D, a oclusão afeta pele e uniforme, a sombra dos segmentos acompanha a altura de cada extremidade e as tranças acompanham a curva da cabeça.
- **Verificação.** Os dois pacotes exportados reproduziram a luta de 312 eventos por decisão e abriram a leitura da reprise. Testes em Linux com GL Compatibility por software. Persiste um aviso de dois objetos pendentes ao sair, sobreposições em algumas trocas de guarda e recortes de alças no retrato. Pendente a medição em aparelhos físicos e a questão de equilíbrio de dez anos do empresário registrada na 4.5.0.

## Rodada 231 de 28/12/2026 — CagePulse MMA 4.5.0 (versionCode 264) — A noite da luta

[Guia, ensaios e desempenho](NOITE_4_5_0.md). Base `a8bf52b4`. Em **Noite de lutas → 3D → Demonstração · Lessa × Brook**, usar transmissão em 1× com efeitos sonoros. A demonstração mantém os personagens e a semente 412 da 4.4.0.

- **Entrada e locução.** Portal com faíscas instanciadas, piso iluminado, bandeira segura na palma, cartela comum ao 2D e 3D. Os apresentadores fictícios do jogo usam dez chamadas originais em inglês, com movimento da mandíbula, microfone e papeleta. Os nomes aparecem por escrito. `Pular` durante a apresentação e LB na transmissão levam ao primeiro lance, preservando a fila.
- **Leitura e plano.** `defense_read.gd` reage a padrões recentes de bloqueio, esquiva e defesa de canela nos modos com ajustes. `tape_patterns.gd` permite saltar até a defesa de origem na reprise. Antes da luta, `target_study.gd` mostra onde o adversário recebeu golpes e deixa aplicar um alvo ao primeiro round. A impressão do mundo tradicional ficou em `b98d3530451348ba` nos dois modos de processamento.
- **Movimento.** Bacia, ombro e apoio trabalham em fases diferentes. Retorno da guarda por região e fadiga, alcance em profundidade, braços e joelhos na queda, reação de quem está por baixo. O teste de transmissão passou a 1× e 0,25×, com seis contatos e 887 apoios.
- **Dano.** Edema, cortes, impressão da luva, trajetórias de sangue, transferência e secagem na lona usam o estado de dano da luta. No ensaio fixo a reprise coincidiu com o acúmulo nas duas vistas. O controle de lesões continua disponível.
- **Pacotes.** A mesma luta de 312 eventos terminou por decisão nos dados extraídos do Android e no PCK do Windows, com reprise 3D e leitura. Verificação em Linux por software. Ainda faltam aparelhos físicos e medição com GPU. Os saves 4.1.1 e 4.3.0 avançaram quatro semanas. A compilação de 1.056 scripts passou.
- **Pendências.** O teste de dez anos passou no presidente e repetiu a falha da 4.4.0 no empresário, somente no nível médio do top 5. Caiu de 82,87 para 79,30, acima da tolerância de três pontos. Os limites permanecem iguais. Os registros de encerramento de algumas cenas ainda apontam objetos residuais.

## Rodada 230 de 28/12/2026 — CagePulse MMA 4.4.0 (versionCode 263) — Octógono e controle

[Guia de controle, ensaios e medições](OCTOGONO_4_4_0.md). Base `e5866019`, com a 4.3.0 e a correção da alta antes da pesagem. Na tela inicial do PC, **Lessa × Brook** abre o confronto da semente 412. No celular fica em **Noite de lutas → Demonstração**.

- **Motor.** `weapon_reads.gd` e `fight_engine.gd` registram o alvo provável do golpe seguinte, o custo de defender, a disputa de braço e o desgaste de pegada. O primeiro ajuste da finalização precisa de tempo. Os eventos de chão registram quem está por cima e a posição. As gravações antigas continuam aceitas. Resultado idêntico com e sem transmissão em 120 pares. Impressão de 26 semanas `b98d3530451348ba` em série e em paralelo.
- **Modelos e luta.** O PC em Alto e Ultra refina a superfície dos atletas de MMA, com luz e foco por profundidade. No celular permanece a malha anterior. O circular muda de abertura com estilo e fadiga. A guarda usa a leitura registrada. Manter o apoio ao trocar de câmera evita inverter os pés. Os retratos de estúdio têm cache 108 e recuperação facial por estágio.
- **Interface.** Menu e confronto rápido em duas colunas no PC. `controller_nav.gd` coordena navegação e foco. O comando de luta continua em `FightPad`. Opções mostra o controle conectado. A reprise aceita quatro câmeras mesmo em pausa. A troca não consome tempo do lance nem altera o sorteio.
- **Carreira.** `career_archive.gd` agrupa os históricos longos. NDL2 identifica o arquivo interno agrupado. Opções exporta NDL1 com os históricos nas fichas. Usar `GameManager.decode` na leitura de arquivo e `GameWorld.from_dict` para hidratar a carreira. A amostra da 4.3.0 fica em `tests/saves`. O teste de estresse reproduz registros para conferir integridade, sem alterar uma carreira de jogador.
- **Validação.** Dados exportados do APK e do pacote Windows rodados no Linux. Retratos, controle simulado, 2D, 3D e reprise exercitados em GL Compatibility por software. Falta medir em Android e Windows nativos e conferir um controle físico, inclusive a vibração. O primeiro ensaio de estilos passou em 53 de 54 critérios. A repetição de wrestling com 600 lutas passou nos três.
- **Equilíbrio.** Em dez anos pela semente 2027, o JSON cresceu 661 KB por ano no empresário e 735 KB no presidente. O presidente passou. O empresário reprovou apenas no top 5, de 82,87 para 79,30, limite de três pontos. A curva alternativa de evolução técnica também falhou nesse quesito e ficou fora dos pacotes. Nenhuma régua foi alterada.

## Rodada 229 de 27/12/2026 — CagePulse MMA 4.3.0 (versionCode 262) — Corpo, rosto e guarda

[Comparação com a 4.2.0, medições e comandos](ATLETAS_4_3_0.md). Base `0586ec02`. Em **Noite de lutas → 3D → Demonstração · Lessa × Brook** a semente continua 412.

- **Corpo.** `athlete_build.gd` e `human_shape.gd` redistribuem volume entre membros e tronco conforme o porte e o perfil. Foram retirados o aumento fixo de braços e trapézio e a definição mínima. Ajustes explícitos da ficha têm precedência. A variação da pele sobre a roupa tem limites na cintura e no top.
- **Retratos.** `assets/portrait/studio/revelacao.gdshaderinc` participa da iluminação da face e do busto. O cache passa a 107. Mantidos os dados de rosto, as tatuagens, o formato da carreira e o histórico da 4.2.0.
- **Luta.** O atleta distribui o peso no estúdio. Na arena, a guarda fecha mais perto do rosto e a passada freia nos socos curtos. Luz de contato nos níveis altos com oito volumes no perfil móvel e 16 no PC. O foco da grade segue a dupla. Revistos tecido, luvas, olhos, cabelo e barba.
- **Verificação.** A sonda de anatomia mediu 32 atletas. A de proporções fez 204 verificações em 12 fichas. A carreira da 4.1.1 avançou quatro semanas. A impressão do mundo ficou em `b48e8742b4a324af`. Falta medir em Android físico e conferir o executável no Windows.

## Rodada 228 de 27/12/2026 — CagePulse MMA 4.2.0 (versionCode 261) — Da proposta à reprise

[Guia de simulação, demonstração, comandos e limites](SIMULACAO_4_2_0.md). Base 4.1.1 com o trabalho das versões 4.0.11 e 4.1.0. Abra **Noite de lutas → Demonstração · Lessa × Brook** para repetir a semente 412.

- **Motor e tática.** Alcance projetado, apoio, defesa, memória de reações, leitura das opções e evidências do intervalo em `FightEngine`, `fight_trace.gd` e `FightStudy`. Os 300 pares de `tools/corner_pairs.gd` mudam uma instrução por vez.
- **Apresentação.** Ajustes do esqueleto 2D, movimento pareado, clinch, apoios e câmera 3D. A sonda `tools/broadcast_contact_probe.gd` verifica os dois ritmos. `athlete_identity_sheet` fotografa 24 fichas em retrato, 2D, 3D e pesagem.
- **Carreira.** Prévia de propostas, reserva e adiamento no reality, perfis de cotoveladas no evento. A conferência médica da semana protege quem continua em tratamento. A sonda de reservas fica em `tools/clearance_booking.gd`. `bout_recording.gd` registra aparência histórica, kit e decisões. A limpeza limita as fitas longas, sem descartar os cartões do histórico restante. Saves antigos usam a reprise curta.
- **Referência esportiva.** O novo cálculo de alcance, as decisões e a liberação de atletas mudaram os lances. Em 26 semanas, 615 lutas e impressão `b48e8742b4a324af` nos modos sequencial e paralelo.

## Rodada 227 de 27/12/2026 — CagePulse MMA 4.1.1 (versionCode 260) — Realismo da luta 3D e dos retratos

[Guia do que mudou, como conferir e limites](REALISMO_4_1_0.md). Godot 4.7.2 em GL Compatibility. Só imagem e pose: saves e referência de 26 semanas iguais.

- **Corpo e pele.** Relevo muscular redesenhado por `tools/corpo3d/desenhar_musculos.py`, emenda das costas tratada por `costurar_perfis.py`, proporções em `athlete_build.gd`, suor e contraluz em `human_skin.gdshader`.
- **Luz.** `KEY`, `FILL`, `RIM`, `AMBIENT` e `HOUSE` em `fight_view_3d.gd`. A prancha `tools/realismo_sheet.gd` fotografa a luta pela transmissão e de perto.
- **Pose.** Guarda mais baixa e tronco à frente em `capture_layer.gd` (`HUNCH`, `STAND`, `SETTLE_*`, `TUCK`). Na 4.1.0 (259) a inclinação valia também no golpe e o direto chegava com o braço dobrado; a 4.1.1 endireita os dois atletas enquanto o golpe corre.
- **Retratos.** `Portraits.VERSION` 105, com luz lateral e poros em `rosto.gdshader` e `corpo.gdshader`.
- **Pendências.** Conferir em celular Android. `strike_motion_probe`, `quadril_probe`, `impact_sequence_probe`, `range_response_probe` e `strike_chain_probe` já falhavam na 4.0.11, nas mesmas verificações.

## Rodada 226 de 27/12/2026 — CagePulse MMA 4.0.11 (versionCode 258) — Proporções, golpes e luta agarrada

[Guia de movimentos, medições e limites](PROPORCOES_4_0_11.md). Godot 4.7.2 em GL Compatibility.

- `athlete_anatomy.gd`, `athlete_build.gd` e `human_3d.gd` ajustam o espaço da luva, a relação tronco e pernas e a espessura dos membros. Pesagem e estúdio compartilham a solução de apoio.
- `human_skin.gdshader` lê o alfa das veias sem inversão. Os dois relevos exigem reimportação com a correção de borda transparente desativada. Os materiais do uniforme e das luvas também mudaram.
- `combat_motion.gd`, `kick_layer_3d.gd` e `hit_inertia.gd` diferenciam rotação, pivô, recuperação e impacto. Em `fight_stage_2d.gd` e `close_contact_3d.gd` a pegada orienta as mãos e a pressão na reprise. Em `mat_3d.gd`, rever os apoios dos joelhos, a troca de mão na guarda e a distância do antebraço no controle das costas.
- A Action inclui cinco novas sondas. Os dois saves antigos e a referência de 26 semanas passaram. Validar o desempenho no celular, observar a saída dos chutes e a transição de pegadas nas diferentes envergaduras.

## Rodada 225 de 27/12/2026 — CagePulse MMA 4.0.10 (versionCode 257) — Corpo e marcas da luta

[Guia de corpos, sequências de teste e desempenho](CORPOS_4_0_10.md). Godot 4.7.2 em GL Compatibility.

- A montagem 3D combina seis perfis em `athlete_build.gd` e três relevos por sexo. `HumanFit` separa estatura e escala de câmera. A ficha e os ajustes de foto continuam sendo a fonte das medidas.
- `tissue_response.gd`, `drape_motion.gd` e os materiais da roupa e do cabelo tratam a resposta ao contato e o movimento de barras e mechas.
- `FightStage2D`, `BodyWear` e `arena_effects_3d.gd` registram a interceptação pelo tronco, a transferência, a secagem e os respingos na lona. A reprise e os filtros usam esses registros.
- A Action ganhou três sondas e novos casos na sonda de líquidos. Os saves e a referência de 26 semanas foram preservados. Conferir no Android físico, revisar o apoio dos joelhos no chão, o cós e as raízes em close antes de dar por concluída a revisão visual.

## Rodada 224 de 27/12/2026 — CagePulse MMA 4.0.9 (versionCode 256) — Medidas corporais, movimento e uniformes

[Guia de escaneamento, ajustes e verificações](ESCANEAMENTO_4_0_9.md). Godot 4.7.2 em compatibilidade. A referência de 26 semanas permanece igual.

- **Corpo por foto.** Em `photo_reference_screen.gd`, a leitura direta usa `silhouette_sections.gd`. O estúdio local em `tools/captura/video/corpo.js` cruza a máscara corporal e as articulações de até quatro fotos. `body_capture.gd` valida CPS1 e ajusta as proporções do modelo antes da confirmação. As fotos ficam fora do arquivo de medidas.
- **Anatomia.** `human_shape.gd`, `human_3d.gd` e `human_skin.gdshader` tratam relevo e contração dos braços, ombros e pernas. `combat_motion.gd` e `kick_layer_3d.gd` corrigem a passada, a flexão e o pivô do apoio.
- **Roupa.** `wardrobe.gd` guarda comprimento e folga dos calções. `human_dress.gd` e `human_cloth.gdshader` ajustam cós e barras à pose no MMA e no boxe.
- **Verificação.** Cinco execuções novas na Action. O guia detalha a divergência anterior do teste de projeção, as medições de superfície e os limites das fotos. Conferir em aparelhos físicos e no Windows.

## Rodada 223 de 27/12/2026 — CagePulse MMA 4.0.8 (versionCode 255) — Captura, passada e contato

[Guia de movimento, proporções e testes](CAPTURA_4_0_8.md). Godot 4.7.2 em compatibilidade. A biblioteca local de golpes fica fora da carreira. A referência de 26 semanas permanece igual.

- **Vídeo.** O conversor em `tools/captura/video` gera CPM1 por estimativa local de pose. `video_motion.gd` valida a biblioteca e a aplica a atletas fictícios adultos em `fight_stage_2d.gd` e `capture_layer.gd`. Os arquivos externos de demonstração ficam fora do repositório.
- **Distância e impacto.** `duel_space.gd`, `rig2d.gd`, `gait_3d.gd` e `footwork_3d.gd` coordenam o passo. A resposta ao impacto separa contato limpo, parcial, raspão e aparada. `strike_contact_3d.gd` resolve também a espessura das luvas no boxe.
- **Prévia e chão.** `lineup_portrait.gd` e `faceoff_pose_3d.gd` usam o modelo de luta. `mat_3d.gd` e `mat_fins.gd` tratam o controle das costas e a saída da finalização.
- **Fotos.** `photo_source.gd` verifica a ficha e o crédito local. `photo_calibration.gd` ajusta os parâmetros usados no corpo e no rosto. Retratos públicos continuam estáticos.
- **Verificação.** A Action recebeu nove execuções. O guia registra a divergência do teste antigo de coordenadas do palco, separada dos testes de superfície. Conferir custo das prévias, uso de memória e seleção de arquivos nos aparelhos físicos.

## Rodada 222 de 27/12/2026 — CagePulse MMA 4.0.7 (versionCode 254) — Luta 3D e iluminação da arena

[Guia de gráficos e verificação](ARENA_4_0_7.md). Godot 4.7.2 em compatibilidade. O formato de carreira e os resultados de referência de 26 semanas continuam iguais.

- **Alcance.** Em `strike_contact_3d.gd` e `fight_view_3d.gd`, a transição da guarda conserva os segmentos do braço e protege a face. Em `kick_layer_3d.gd`, o chute frontal alto coordena quadril, joelho e antepé na chegada.
- **Pele e roupa.** `human_3d.gd` envia a flexão dos cotovelos e joelhos ao material de pele. O suor e o tecido respondem à iluminação. Os uniformes incluem o cetim do boxe e as luvas de arbitragem.
- **Lona.** `canvas_shadows.gd` projeta a pose final em uma MultiMesh por atleta. O perfil controla quantas fontes contribuem. O quadro de reprise reaproveita as juntas da pose gravada. A sombra de sola permanece independente.
- **Transmissão.** `fight_view_3d.gd` ajusta os vínculos entre câmera e quadris, a grua, a malha da grade e o vinil dos cantos. `arena_board_3d.gd` usa o placar da luta. `arena_bowl.gd` e os materiais cuidam de galerias, LEDs, foco da torcida e lona. `broadcast_grade.gdshader` trata o contorno da cena antes do placar.
- **Regressão.** A Action roda `arena_depth_probe`, `muscle_light_probe`, `fight_light_probe --ultra` e `strike_contact_3d_probe` a 30 e 60 Hz. Para ler de volta as matrizes da MultiMesh, rodar também `arena_depth_probe.gd` com vídeo. O driver vazio só permite verificar a entrada da projeção. Conferir sobreposição no cós em torções extremas, os objetos retidos ao sair e o custo das sombras em aparelhos físicos.

## Rodada 221 de 27/12/2026 — CagePulse MMA 4.0.6 (versionCode 253) — Modelagem e uniforme dos atletas

[Guia do editor e ensaios da 4.0.6](VISUAL_4_0_6.md) e [carreira de boxe](BOXE.md). Godot 4.7.2 em compatibilidade. Foram preservados os formatos dos arquivos de MMA e boxe e a referência de 26 semanas.

- **Modelagem.** Em `look_screen.gd`, as abas Corpo e Rosto abrem `sculpt_pad.gd`. São 12 regiões com dois ajustes por gesto. O editor edita uma cópia e agrupa a confirmação no histórico. `athlete_studio_3d.gd` projeta guias da cabeça e do corpo. `fit_preview_3d.gd` cuida da órbita e das três luzes.
- **Anatomia.** `human_shape.gd` distribui o volume no corpo, inclusive nos membros. `human_fit.gd` ajusta o relevo do rosto usado no estúdio e no combate. Os materiais de cabeça, pele, olhos, cabelo e tecido acompanham as mudanças.
- **Roupa.** `wardrobe.gd` e `roster_look.gd` reconhecem recorte, vivo, identificação e cores de luvas e botas. Os três conjuntos do atleta aceitam kits antigos. `body_view.gd`, `rig2d.gd`, `fight_stage_2d.gd` e `fight_view_3d.gd` consomem essas escolhas. `boxing_kit_3d.gd` equipa o atleta de boxe no estúdio e no ringue.
- **Boxe.** `boxing_screen.gd` passa ao editor uma cópia e o mundo do boxe. Depois da escolha do atleta, as medidas de competição ficam protegidas. Uma luta marcada bloqueia novas edições. O uniforme do histórico é o da data da luta.
- **Verificação.** A Action ganhou `physique_3d_probe`, `face_identity_3d_probe`, `boxing_kit_3d_probe` e `identity_3d_runner`. A captura com vídeo habilitado espera a camada do rosto em 2D. No ambiente local passaram 34 verificações por resolução e 21 por pacote exportado. Conferir em aparelhos o tempo de montagem do retrato, os cruzamentos de peças em poses extremas e as sombras sob os peitorais. Algumas sondas ainda registram objetos retidos ao sair.

## Rodada 220 de 27/12/2026 — CagePulse MMA 4.0.5 (versionCode 252) — Boxe profissional

[Guia do boxe](BOXE.md) e [ensaios da 4.0.5](VALIDACAO_4_0_5.md). Godot 4.7.2 em compatibilidade. O save de MMA e a referência de 26 semanas permanecem iguais.

- **Circuito.** `boxing_world.gd` mantém os oito índices originais e amplia o elenco por opção para 21 divisões, 294 atletas. `boxing_record.gd` calcula o peso por peso, registra os reinados encerrados e lê os totais das últimas lutas. O rating usa a precisão do arquivo também em memória.
- **Academia.** `boxing_gym.gd` administra as quatro vagas, as luvas, a delegação, a carga, os compromissos e o caixa. `boxing_camp.gd`, `boxing_weeks.gd` e `boxing_weight_graph.gd` ligam a agenda semanal à projeção de pesagem e à ficha do ringue. A tela de gestão fica em `boxing_screen.gd`.
- **Ringue.** `boxing_match.gd` preserva as lutas sem a marca `pro`. `boxing_ring.gd` trata as entradas, o cerco, as saídas, o reconhecimento de padrões, a potência, as reações, a arbitragem e os perfis de julgamento. `boxing_fight_screen.gd` refaz apenas o que ainda pode mudar, preservando a fila exibida. A hora da chamada viaja no plano. `boxing_report.gd` separa a análise do intervalo da súmula oficial.
- **Testes.** A Action cobre camp, agenda, academia, motor e telas novas. A opção local `--temporada` do `boxing_ring_probe` acompanha a persistência por 30 noites. Em `ui_manager.gd`, o diálogo com dois botões cria diretamente a caixa horizontal. Ainda há avisos de encerramento de interface. Repetir os testes de desempenho e toque em aparelhos físicos.

## Rodada 219 de 27/12/2026 — CagePulse MMA 4.0.4 (versionCode 251) — Da trocação à luta no chão

[Como lutar](CONTROLE.md) e [Ensaios da 4.0.4](VALIDACAO_4_0_4.md). Godot 4.7.2 em compatibilidade. A carreira mantém o formato e a referência das 26 semanas.

- **Trocação.** Em `direct_striking.gd`, o contato alimenta as combinações da escola. A distância contínua, o apoio, o cansaço e as defesas limitam a próxima ação. `fight_pilot.gd` registra a defesa de canela e o aparo no tempo da simulação. `fight_engine.gd` resolve a distância, a defesa e a potência do chute abafado. No painel, o azul indica a série disponível e o verde indica a brecha. Checar usa G, LB + RT ou o botão de toque.
- **Clinch e solo.** `direct_grapple.gd` governa esgrima, postura, amarração, pressão e ponte. A vantagem é disputada pelos dois lados e se encerra após o uso, a mudança de posição ou o limite de tempo. O adversário lê o apoio que já apareceu e pode responder antes da próxima ação. O motor distingue o atleta que tentou a esgrima daquele que controla o clinch.
- **Animação.** `combat_motion.gd`, `fight_stage_2d.gd`, `fight_view_3d.gd`, `strike_contact_3d.gd` e `kick_layer_3d.gd` diferenciam arco, rotação, apoio e retorno. `close_contact_3d.gd`, `mat_3d.gd` e `mat_motion_2d.gd` cuidam das pegadas e do contato dos dois atletas na lona. O tempo restante da defesa de canela segue na reprise.
- **Galeria.** Em `menu_screen.gd`, a dupla fictícia recebe uniformes apenas quando há bonecos ativos. O teste `interface_regression_runner.gd` percorre as duas capas do PC e do celular, verifica as identidades e a opção de recortes. A verificação antiga esperava a ausência de setas no celular e uma propriedade da capa anterior no PC.
- **Verificação.** Entraram na Action as sondas `direct_striking_probe`, `direct_grapple_probe`, `striking_arc_probe` e `grapple_motion_probe`. Continuar acompanhando o contato em ângulos extremos, o aviso de objetos no encerramento da interface e o desempenho em aparelho físico.

## Rodada 218 de 27/12/2026 — CagePulse MMA 4.0.3 (versionCode 250) — Guarda, apoio e revanche

Consulte [Como lutar](CONTROLE.md) e [Verificações da 4.0.3](VALIDACAO_4_0_3.md). Versão de teste com Godot 4.7.2, renderizador de compatibilidade e os mesmos espaços de carreira.

- **Menu.** O PC usa a mesma capa adaptável do toque em `menu_screen.gd`. A arte estática de `front_page.gd` e a origem das pranchas estão em `assets/ui/menu/FONTES.md`. O primeiro botão leva à exibição ou abre a última carreira. O cartaz usa `bout_portrait.gd` e o esqueleto de pesagem para as fichas fictícias elegíveis. Cada câmera gera uma imagem e libera seus recursos. A opção de desempenho do celular mantém o cartaz leve.
- **Combate.** A IA de controle direto em `direct_rival.gd` lê as defesas já executadas e escolhe a resposta conforme a escola, a grade e o fôlego. `fight_pilot.gd` mede a oportunidade após uma esquiva ou finta e `fight_pad.gd` destaca os golpes elegíveis. A exibição em `quick_fight_screen.gd` ganhou quatro duelos de estilos. `fight_screen.gd` soma um ponto por vitória e recria o mundo avulso da revanche. O placar fica no parâmetro da tela, fora dos arquivos de noite e carreira.
- **Mãos, pés e luz.** `human_3d.gd` calcula uma rotação para cada falange e orienta o antepé sob carga. A luva tem dorso, reforços, tira e costura. `close_contact_3d.gd` trata pegada e pivô. Nos níveis alto e ultra do PC, `fight_view_3d.gd` passa 16 volumes da pose final a `human_skin.gdshader` para sombrear a pele junto às outras superfícies. O desenho de `rig2d.gd` ganhou articulação, dedos, apoio, luvas e sombreamento local.
- **Regressão.** A Action ganhou `hand_foot_2d_probe`, `hands_feet_3d_probe` e `direct_openings_probe`. O fluxo de Luta rápida cobre a troca de estilos, a TV, a revanche com ficha editada e o retorno ao cartaz. Acompanhar as pequenas interseções com a lona, o custo da criação do cartaz e os avisos ao fechar as sondas de interface.

## Rodada 217 de 26/12/2026 — CagePulse MMA 4.0.2 (versionCode 249) — Corpo, resposta e ferimentos

A linha 4.0 segue em teste. Consulte [Como jogar](CONTROLE.md) e [Ensaios da 4.0.2](VALIDACAO_4_0_2.md).

- **Corpo e imagem.** O estúdio e o octógono compartilham os volumes de `human_shape.gd`, o novo ajuste do antebraço em `human_fit.gd` e as seis juntas de apoio de `human_3d.gd`. O material da pele, dos olhos e dos fios acompanha a expressão e a umidade. A câmera do controle direto desce na aproximação e volta a abrir para as quedas. O 2D ganhou transições do deltoide, tríceps, coxa e panturrilha e luz regional em `rig2d.gd` e `stage_fx.gd`.
- **Movimento.** A guarda conserva a memória do alvo durante a série. O movimento de volta depende do contato. A reação recebe o impulso no tempo do lance, incluindo na reprise. A correção do pé traseiro no jab ocorre em `fight_view_3d.gd`, depois de aplicar a captura. Na entrada de queda, o joelho, o antepé e a pegada ao redor da coxa usam os apoios de `close_contact_3d.gd`. No controle direto, `fight_pilot.gd` escolhe a saída pela posição da grade, pela repetição e pelo desgaste. Um golpe forte pode interromper o preparo da resposta.
- **Marcas.** `skin_flow.gdshaderinc` segue o arco do rosto. A vazão ativa e a película antiga usam trajetos diferentes. `body_wear.gd` integra o volume até peito e calção. A queda, o arrasto e o instante de pouso das gotas são comuns aos dois palcos. `stain_3d.gdshader` muda a absorção e o brilho com a idade de cada mancha. O intervalo limpa a pele e conserva a marca do tecido. Uma nova dupla no mesmo palco começa sem os destaques e as manchas da luta anterior.
- **Validação.** Entram na Action as sondas de anatomia 3D, preparação defensiva, partículas e material de pele. As sondas de controle cobrem o pivô no jab e as escolhas do rival. A referência de 26 semanas continua `6485df4094777e06`. O formato de save permanece igual.

## Rodada 216 de 26/12/2026 — CagePulse MMA 4.0.1 (versionCode 248) — Noite de lutas, grappling e escala de elenco

A linha 4.0 segue em teste. Consulte [Como jogar](CONTROLE.md), [Coleções de atletas](MODS.md) e [Ensaios e limites da 4.0.1](VALIDACAO_4_0_1.md).

- **Noite de lutas.** O menu do PC e do celular abre um card de 3, 5 ou 7 lutas. `fight_night.gd` compartilha motor e apuração com Luta rápida. O jogador pode comparar, editar, lutar, assistir, simular e ver a reprise. A semente pertence ao confronto. O arquivo local `user://noite_de_lutas.sav` guarda só os dados da exibição. Uma noite concluída fica em `user://noites` quando outra é criada. A leitura evita a migração de ligas da carreira, que completava o card com 124 atletas extras.
- **Combate.** As páginas de ações alternam com F, LT ou Mais. A Escola seleciona até oito golpes adicionais do atleta. T ou R3 aciona o sprawl. Por cima, o Peso impede a saída no instante certo. Por baixo, Espaço ajuda a resistir à passagem. Os ajustes custam fôlego e expõem a cabeça ou as chaves. A IA lê repetição. Os dois palcos mostram os apoios, o quadril e a pressão. `live_commentary.gd` acompanha os eventos já exibidos e reage com comentários escritos e torcida.
- **Carreira e gestão.** O Treino do atleta permite estudar a abertura. A escolha usa o histórico disponível e acompanha o camp até o primeiro round. Mudar o rival invalida a abertura. A aba Divisões em Buscar talentos compara períodos de 13 semanas e estima os compromissos financeiros.
- **Editor e escala.** O Estúdio 3D gera PNGs de rosto, perfil e card. Coleções de modelos têm versão, licença declarada e dependências. A busca de rostos usa vetores para descartar distâncias sem mudar o mínimo. O estúdio reaproveita os custos das peças ao sortear a mesma pessoa. O ensaio gerou 50 mil fichas no mesmo mundo, sem avançar semanas. O estudo de temporadas usa a população normal.
- **Plataformas e testes.** Opções tem perfis gráficos separados. O preset iOS gera o projeto Xcode com a variável de compilação `CAGE_TEAM_ID`. O Godot compilou 945 scripts. As amostras incluíram 2.400 confrontos automáticos, 192 de controle e 13 saves antigos. Os dois papéis completaram dez anos. O primeiro ensaio excedeu a razão de tempo permitida com outras tarefas em execução. A repetição passou nos mesmos limites. Em 26 semanas o mundo manteve a impressão de referência em série e paralelo.
- **Limites.** Testes locais no Linux, sem aparelho físico, Windows nativo, Xcode no Mac ou controle físico. Há avisos de objetos ao fechar algumas sondas. Falta validação de desempenho, realismo e licenças para publicação comercial. A versão não atingiu todos os critérios de lançamento.

## Rodada 215 de 26/12/2026 — CagePulse MMA 4.0.0 (versionCode 247) — Luta rápida, controle direto e modelos de atleta

O menu abre uma exibição sem carreira. No plano de luta, **Lutar** permite entrar com o atleta da equipe. A transmissão também oferece a escolha do canto. Consulte o [guia de comandos](CONTROLE.md) e os [ensaios de equilíbrio](VALIDACAO_4_0.md).

- **Motor.** `FightEngine.direct_step` avança a luta em passos de 1/30 s. `FightPilot` organiza os comandos e a decisão adversária. A resolução de golpes, quedas, dano, arbitragem e estatísticas continua no motor da carreira. A simulação de semanas usa os intervalos entre ações, sem carregar o palco. A passagem de espectador para jogador termina a troca em andamento antes de liberar os controles.
- **Luta em pé e no chão.** Alcance, deslocamento lateral, base, guarda, esquiva e fintas afetam o contato. A IA prepara a ação, leva em conta o relógio, a leitura do córner e o desgaste. Há disputa da grade, saída das cordas, golpes de perto, quedas, controle, passagem, raspagem, ponte, reposição e finalização em etapas. A pegada se recompõe após a tentativa. Uma defesa de queda abre espaço para contra-atacar.
- **Palco e controles.** `FightPad` recebe toque simultâneo, mouse, teclado e gamepad. A pausa permite trocar de lado ou devolver a luta à IA. A câmera acompanha a circulação e sobe na luta de solo. Guarda, intenção de golpe, mudança de base e tempo dos ajustes chegam às duas vistas. A TV preserva a base manual e a câmera da exibição. Faltas com interrupção suspendem o relógio até o reinício.
- **Editor.** O cartaz usa o mesmo editor da carreira, sem gravar contratos ou alterar o mundo. A prévia 3D permite girar e aproximar o atleta. `AthletePreset` valida arquivos JSON e separa aparência, medidas, estilo, atributos e perfil. A biblioteca fica em `user://modelos_atletas`, independente dos espaços de carreira.
- **Persistência.** A carreira registra um resultado e um pagamento, inclusive quando o jogador troca de canto. A lista de estatísticas de `Fighter` aceita mais três valores opcionais para acertos na cabeça, corpo e pernas. Foi acrescentado o save de teste da 3.99.0. A exibição usa um mundo temporário para o combate e a reprise.
- **Verificação.** 926 scripts sem erro, 316 verificações de motor, 24 táticas, 34 de gamepad e 27 de modelos. Passaram os testes de apresentação 2D/3D, alternância de câmera, controle com dois dedos, pausa, exibição, carreira, compatibilidade, contagem de toques e transmissão. A varredura de pés passou em 36.614 quadros. A mesma carreira de 26 semanas manteve a impressão digital em série e em paralelo. Os dois papéis passaram nas simulações de 52 semanas e no teste de dez anos. O primeiro ensaio de década ultrapassou o limite de tempo com a máquina carregada. A repetição passou com os mesmos limites.
- **Limites.** A movimentação usa distância, pressão e posição lateral sobre o sistema de poses existente. Não há simulação física integral de articulações nem nova biblioteca de captura de movimento. As amostras de comandos automáticos ainda favorecem agarrar. As capturas foram feitas no Linux com renderização por software. Faltam medições de FPS no hardware de referência, testes em Android, Windows e gamepad físicos e teste do seletor nativo de arquivos. Alguns testes com interface avisam sobre objetos que ficaram alocados ao encerrar o Godot.

## Rodada 214 de 26/12/2026 — CagePulse MMA 3.99.0 (versionCode 246) — Fighter Stats e luta 3D com fintas, clinch colado e direção de câmera

Pedido do dono: melhorar o fluxo, as animações, o comportamento dos atletas, o gráfico e as câmeras de transmissão, e criar uma tela de Fighter Stats com os números de cada lutador. Feita sobre a 3.98.0 (Rodada 213). Guia em "Gestos entre os golpes" e "Câmeras da luta" no [LUTA_3D.md](LUTA_3D.md).

- **O que estava errado.** Entre um golpe e outro os dois só balançavam na guarda, e a finta que o motor marcava não aparecia no 3D, porque a captura cobre os braços. No clinch a dupla andava para a grade na mesma velocidade e ficava uns 4 s agarrada a um braço de distância. Na pegada de cintura defendida os braços dos dois ficavam esticados no ar. Todas as câmeras da luta em pé pareciam a mesma, e o giro lento acabava atrás de um dos atletas. Cabelo comprido escuro ficava grisalho no contraluz.
- **Comportamento.** `guard_play.gd` (novo): jab que não sai, mão tateando, direto ameaçado, troca de nível, cabeça fora da linha e ombro, com peso por escola. A finta do motor aparece e o outro reage um instante depois. Não pontua, não cansa e não toca no motor.
- **Fluxo.** `_close_in` fecha a distância do clinch no meio segundo da entrada (de 5,6 para 2,9 U). `_lock_stuffed` prende as mãos dos dois na pegada de cintura que não derruba. A guarda do wrestler subiu um pouco e continua mais baixa que a dos outros estilos.
- **Câmeras.** Seis planos de verdade (`LIVE`): aberto, lateral, fechado, ombro, grua e pegada. Cada corte muda o ângulo, foge do árbitro e procura os rostos; só se corta quando a troca acaba. O round abre na grua. No clinch demorado a lente fecha nos troncos. Na queda a câmera corre junto, sem cortar ninguém na borda.
- **Gráfico.** Acabamento de transmissão (nitidez, contraste, sombra fria e luz quente), torcida fora de foco na lente longa, mais acesa perto da jaula e com flashes no nocaute, suor sem mancha recortada, cabelo sem grisalho.
- **Fighter Stats.** Menu, ficha do atleta e ficha comparativa da luta levam à tela. Lista da categoria em 14 medidas, na liga ou no mundo; página de cada lutador com hexágono, posição na categoria, alvos, métodos e luta a luta; frente a frente entre dois. `scripts/systems/fighter_stats.gd` só lê `CareerStats`: não sorteia e não muda o save além do que a ficha já guardava.
- **Ensaios.** `fighter_stats_runner` (novo, no CI) confere contas, navegação e textos dentro da tela. `luta3d_filme.gd --diario` escreve o lance, o plano e a distância.
- **Motor da luta.** Sem mudança: resultado, golpes e estatísticas são os mesmos.
- **Verificação.** `check_scripts` e as provas de luta, câmera, luz, reprise, menus e toques passaram. Fighter Stats conferido em imagem no celular em pé e deitado e no tablet, claro e escuro.
- **Limites.** Os números de antes do jogo seguem as regras de `CareerStats`. Lutas do histórico real mostram resultado, round e método, sem golpes. Sem teste em aparelho Android físico.

## Rodada 213 de 23/12/2026 — CagePulse MMA 3.98.0 (versionCode 245) — Luta 3D: corpos com pele de verdade, músculo desenhado, calção amassado e joelho que cede

O pedido original desta frente pedia para "melhorar imensamente o gráfico do 3d, os corpos"; até a 3.97.0 a malha e a pele tinham sido só conferidas. Esta rodada cuida dos corpos. Feita sobre a 3.97.0 (Rodada 212, PR 295). Guia em "Pele, músculo e pano" no [LUTA_3D.md](LUTA_3D.md).

- **O que estava errado.** A cor de pele da ficha vem de retrato de estúdio, mais viva que pele de verdade; sob a luz quente da jaula ela virava laranja, e na sombra só sobrava vermelho (medido num quadro da luta: 115, 46, 9). Quem tinha pele clara e pouca definição na ficha aparecia liso como manequim, porque o relevo dos músculos entrava fraco. A pele tinha uma cor só e um brilho só, o que dá cara de plástico. O calção era um balão sem vinco, com a costura riscada em preto no pano claro. A barba escura era um bloco preto, e de longe a borda dela e a do cabelo chuviscavam. O joelho de quem levava a pancada forte quase não cedia (2 a 3 cm).
- **Pele.** `human_skin.gdshader` puxa a cor para o tom medido em pele (o azul fica perto de um terço do vermelho) e o vermelho avança menos para a sombra. A lona clara devolve luz fria para cima, no queixo, no braço e na coxa, só para as luzes direcionais. Joelho e cotovelo são mais escuros e foscos; com o suor e o cansaço o rosto, o pescoço, os ombros e o alto do peito ficam mais vermelhos; o brilho varia em manchas, com testa, nariz, ombro e peito mais oleosos. O mesmo quadro da luta ficou em 99, 46, 18 na sombra e 143, 94, 65 no ombro iluminado (antes 155, 92, 54).
- **Músculo.** O relevo dos músculos entra mais forte, e o sulco entre eles fecha mais em quem é definido, com sombra na dobra virada para baixo (peitoral, costela, gomo do abdome). A veia do antebraço e do bíceps tem volume. `HumanDress.skin` dá a todo lutador um piso de definição (`lerpf(0.34, 1.0, corte)`): profissional chega seco à balança. Quem tem gordura alta na ficha continua liso, e a equipe (árbitro, ring girl) não muda. As medidas do corpo seguem as da ficha (`HumanFit`), sem mudança.
- **Calção.** `human_cloth.gdshader` ganhou `creases`: vincos em diagonal da virilha para a costura de fora e o franzido do elástico no cós. Entram na cor, ponto a ponto, e só de leve no relevo, porque como relevo forte quebravam em blocos. A costura no pano claro virou um fio de sombra. Sunga e vale-tudo, que são justos, quase não amassam.
- **Cabelo, barba e olho.** De longe a borda do cabelo e da barba é uma linha limpa que recua camada a camada. Na barba e no cabelo escuros alguns fios pegam luz e aparecem um a um. O branco do olho ficou um pouco mais claro e a sombra da pálpebra menos pesada.
- **Joelho.** `FightView3D.BUCKLE`: o tranco do golpe desce a bacia com o tronco e a perna cede por baixo, com o pé no lugar. Vale nos três eixos, então gancho e chute alto também dobram. Medido: jab 3 cm, direto 8, gancho 6, uppercut 12, chute alto 6, golpes no corpo 11 (antes 2 a 3 em todos). Sai do `HitInertia`, que já vai para a fita: a reprise repete igual.
- **Ensaios.** `tranco_probe` cobra também o joelho (piso por golpe e teto no jab). `luta3d_filme.gd` ganhou `--cam=busto`, `--cam=inteiro` e `--div=`.
- **Motor da luta.** Sem mudança.
- **Verificação.** `check_scripts` e 32 provas passaram: luz da pele, ferimentos, luz da luta, calções, tecido, luvas, juntas, medidas do corpo e do rosto em 3D, proporção do rosto, tranco, contato, emenda, reprise, alcance, colisão, impacto, reação, quedas, respostas, quadris, entradas, arena, octógono, vitória, rebolado. Conferidos em imagem, na luz da luta: pele escura, parda e clara, mulheres, pesados, rosto de perto e a folha de corpos.
- **Limites.** A malha é a mesma (MakeHuman com as medidas da ficha): mãos, pés e proporções não mudaram, e a mão aberta da guarda continua com os dedos meio em garra. O árbitro de pele muito clara ainda parece pálido sob o refletor. Os retratos do elenco não foram tocados. Sem teste em aparelho Android físico.

## Rodada 212 de 23/12/2026 — CagePulse MMA 3.97.0 (versionCode 244) — Luta 3D: tranco que leva o corpo, cambaleio de quem sentiu e sangue que aparece

Segunda parte do pedido do dono por mais um salto na luta 3D ("dano, sangue, impacto de golpes, animações", "movimentação também, reações"). Feita sobre a 3.96.0 (Rodada 211, PR 294). Guia em "Tranco, cambaleio e sangue" no [LUTA_3D.md](LUTA_3D.md).

- **O que estava errado.** No golpe limpo a cabeça de quem apanhava girava no lugar: o tronco só rodava o peito, sem sair de cima do quadril. Medido com `tranco_probe`, a cabeça viajava uns 12 cm no direto, no gancho e no uppercut, quase o mesmo que no jab. Quem o motor marcava como balançado (`rock`) seguia na guarda normal no 3D, porque as pernas e o tronco vêm da captura e o cambaleio do desenho de lado não chegava lá. O sangue no calção azul saía roxo, e gota e mancha no tamanho real sumiam na distância da transmissão.
- **Tranco.** `FightView3D.ROCK` faz o tranco do tronco inclinar o corpo inteiro em torno do quadril: para trás no golpe na cabeça, dobrando sobre o golpe no corpo. `HitInertia` passou a mandar mais tranco para trás no direto e no uppercut e um pouco mais de dobra no golpe no corpo. Viagem da cabeça em cm, antes e depois: jab 11 e 13, direto 13 e 22, gancho 12 e 18, uppercut 12 e 28, chute alto 16 e 20, direto no corpo 14 e 28, chute no corpo 16 e 31. O giro da cabeça ficou igual (35 graus no direto, 71 no chute alto).
- **Cambaleio.** `Capture.sample` recebe `hurt` (do `rock` do motor) e `_stagger` pende o tronco, deixa a cabeça cair e baixa as mãos; `_reel_seat` afunda a bacia e a faz passear sobre os pés. Entra em décimos e sai devagar. A careta da pancada (`felt`) baixa as mãos por um instante. No desenho de lado, quem está balançado afunda um pouco mais.
- **Sangue.** No calção o sangue tira primeiro o azul e o verde do pano: sai marrom-avermelhado, não roxo. Gotas no ar 55% maiores e mais vivas, manchas na lona 28% maiores, vermelho vivo e brilhante quando frescas, escurecendo em meio minuto. Cada respingo solta mais gotas (de 3 a 16 para 4 a 21) e a lona guarda 96 marcas (antes 72). Sangue fresco na pele um pouco mais claro. Suor do golpe 40% maior.
- **Câmera.** A tremida do impacto na vista 3D subiu um terço.
- **Reprise.** Tranco, cambaleio e pés vão para `Capture.tape`; as provas de igualdade da reprise passaram.
- **Ensaios.** `tools/tranco_probe.gd` (novo, no CI como "tranco") dá oito golpes limpos e cobra giro e viagem da cabeça e resposta do tronco. `fight_strip.gd --case=abalado` (novo) mostra quem ficou balançado.
- **Motor da luta.** Sem mudança: quem bate, quanto machuca e quem fica balançado continuam decididos pelo motor.
- **Verificação.** `check_scripts` e 27 provas da luta passaram (tranco, contato, emenda, reprise, alcance, luvas, colisão, impacto, reação, juntas, quedas, respostas, quadris, entradas, tecido, calções, ferimentos, luz, arena, octógono, vitória, rebolado).
- **Limites.** O joelho que cede na pancada forte continua pequeno (2 a 3 cm no direto): a altura do quadril da captura não segue o `crouch` da reação. O recuo de quem apanha na lona ficou como era (9 cm no direto). Sem teste em aparelho Android físico.

## Rodada 211 de 23/12/2026 — CagePulse MMA 3.96.0 (versionCode 243) — Luta 3D: jaula acesa, plateia na penumbra e árbitro que olha a luta

Pedido do dono depois da 3.94.0: "Tá melhorando, dar mais um salto em questão de realismo, gráfico, dano, sangue, impacto de golpes, animações", e em seguida "Movimentação também, reações, juiz, gráfico do octógono, iluminação". Esta rodada cuida da luz, do octógono e do juiz. Feita sobre a 3.95.0 (Rodada 210, PR 292). Guia em "Luz da luta e árbitro" no [LUTA_3D.md](LUTA_3D.md).

- **O que estava errado.** A plateia recebia a mesma luz da jaula e disputava o olhar com a luta. Os dois refletores de preenchimento, sem sombra, tinham quase a força do principal e achatavam o corpo. O árbitro ficava de perfil para a dupla, olhando a grade, com os dois antebraços estendidos para a frente a luta inteira; quando baixava as mãos, elas se cruzavam na frente do corpo. Com o painel da grade escondido do lado da câmera, quem encostava nela parecia apoiado no ar. A faixa de fora da lona escurecia a ponto de parecer outro piso.
- **Luz.** Plateia e camarotes a 64% durante a luta (`HOUSE`); refletor principal mais forte (`KEY`), contraluz mais forte (`RIM`), preenchimento mais fraco (`FILL`) e ambiente um pouco menor. A entrada dos atletas segue como era.
- **Imagem.** `broadcast_grade.gdshader` escurece de leve os cantos da cena, sem tocar no placar.
- **Octógono.** O rodapé acolchoado com a faixa da liga fica visível do lado da câmera, e foi um palmo para fora, para o pé de quem encosta não atravessar. A queda de luz da lona até a grade ficou suave.
- **Árbitro.** Na vista 3D ele gira para olhar o meio da dupla e fica mais longe (de 1,85 m para 2,5 m em pé; 1,8 m no clinch; 1,5 m no chão), mais perto da linha do meio. Mãos soltas na altura do cinto, cada uma do seu lado, e sobem quando a dupla encurta. Sinal de round, contagem, separação, revista, mão do vencedor e nocaute continuam como eram.
- **Reprise.** O árbitro usa as mesmas regras ao vivo e na reprise (`ref_free`, `ref_hands_apart`).
- **Motor da luta.** Sem mudança.
- **Verificação.** `check_scripts` e 25 provas passaram: luz, arena, octógono, entradas, vitória, placares, margens do celular, luz da pele, sedes, ferimentos, rebolado e as da luta (contato, emenda, reprise, alcance, colisão, impacto, reação, quedas, respostas, quadris). Conferidos em imagem: luta em pé, clinch na grade, chão, apresentação, revista, knockdown, nocaute, anúncio com cinturão e entrevista.
- **Limites.** Dano, sangue, impacto e reações ficam para a próxima rodada desta frente. O pé de quem é prensado na grade ainda passa um pouco da linha da grade. Sem teste em aparelho Android físico.

## Rodada 210 de 23/12/2026 — CagePulse MMA 3.95.0 (versionCode 242) — Luta 3D: sem sapateado na guarda

Segunda parte do pedido do dono a partir da 3.93.0 (gráficos, corpos, simulação e animações "sem o corpo ficar mexendo o quadril rebolando"). Feita sobre a 3.94.0 (Rodada 209, PR 291).

- **O que estava errado.** Cada atleta em pé dava de 3,2 a 4,2 passos por segundo, um em cada quatro com menos de 8 cm, sem sair do lugar. O ponto da lona que a luta conduz anda a uns 0,15 m/s e pediria bem menos. Os passinhos vêm de quem foi gravado, que quicava sozinho num treino de boxe, e a gravação ainda era acelerada em até 55% para acompanhar a luta.
- **Pé que fica.** `Footwork._tap` olha onde o passo gravado vai pousar. Se for a menos de `TAP` (0,27 perna, uns 23 cm) de onde o pé já está, ele não sai da lona. O passo de verdade continua saindo pela gravação, e quando o corpo se afasta do pé o passo por conta própria (`CATCH`) entra como antes.
- **Base.** Com a base fechada para o lado (`NARROW`), o passo que abre sai por menor que seja: segurar o pé não devolve a pisada em linha da 3.93.0.
- **Ritmo.** O trecho gravado acelera no máximo 20% para acompanhar a luta (antes 55%).
- **Números.** Nas duas lutas de 40 s do `footwork_3d_probe`: passos por segundo de 3,2, 3,3, 3,7 e 4,2 para 2,2, 2,3, 2,8 e 2,9; passo mediano de 15 para 22 cm; passos com menos de 8 cm de 27% para 12%; tempo com os dois pés parados na guarda de 50% para 56%. Largura da base de 0,31 para 0,42 perna. O giro da bacia ficou em 24 graus por segundo.
- **Ensaios.** `quadril_probe.gd` passou a contar os passos por segundo e cobra o teto (`MAX_STEPS`).
- **Gráficos e corpos, conferidos.** Corpos em pose de descanso em quatro tons de pele (`human_sheet --pele=`), calção, pele e costas em 1440 por 960, um trecho de 72 s quadro a quadro e a mesma cena nos perfis de imagem 0, 1 e 3. Malha, pele, tecido e luz estão no nível das rodadas 201 a 208, e nada apareceu quebrado; o que destoava era pose e passo. No celular o perfil Automático escolhe Equilibrado (ou Desempenho com até 4 núcleos); Alto e Ultra ficam em Ajustes.
- **Motor da luta.** Sem mudança. `incident_probe --n=40 --check` na régua do UFCStats.
- **Verificação.** As 21 provas da luta que a captura alcança e `check_scripts` passaram.
- **Limites.** A luta de chão e quem quica por estilo (caratê) seguem com mais passos que os demais. A cadência varia um pouco de uma execução para outra na dupla wrestling contra caratê. Sem teste em aparelho Android físico.

## Rodada 209 de 23/12/2026 — CagePulse MMA 3.94.0 (versionCode 241) — Luta 3D: bacia quieta na guarda, sem rebolado

Pedido do dono, partindo da 3.93.0: "melhorar imensamente o gráfico do 3d, os corpos, realismo da simulação e animações reais de vdd, sem o corpo ficar mexendo o quadril rebolando". Esta rodada é a primeira parte e cuida do quadril. Guia em "Como a bacia fica quieta" no [LUTA_3D.md](LUTA_3D.md).

- **O que estava errado.** Medido na luta de verdade do motor, com os dois em pé e ninguém batendo: a bacia girava 91 graus por segundo em média (tombo 24, empino 25), o peito 78 e o tronco balançava 60. As pernas e a bacia vêm de treinos de boxe gravados, com gente quicando sozinha: nos ciclos de guarda a bacia vai de 28 a 41 graus para cada lado, e a busca de passos troca de trecho umas três vezes por segundo. Cada troca sacudia a bacia de novo.
- **Bacia assentada.** `Capture._settle` separa a postura (devagar) do gesto (depressa) e deixa passar só parte do gesto fora do golpe: giro e tombo (`SETTLE_TURN`), lugar sobre os pés (`SETTLE_SLIDE`) e sobe-e-desce (`SETTLE_BOB`). No golpe a bacia gravada volta inteira em poucos centésimos, porque ali o quadril é o motor. Guarda solta (caratê, taekwondo) fica com mais quique que a plantada.
- **Peito e prumo.** `Capture._quiet` faz o mesmo com o peito, o prumo e a cabeça do ciclo de guarda (`SETTLE_CHEST`). As mãos seguem inteiras. O balanço do tronco que vinha da passada também diminuiu fora do golpe.
- **Guarda mais alta.** A perna da guarda estica mais (`STAND`) e o joelho cede menos; quem afunda de propósito continua chegando pelo `crouch` do lance.
- **Base mais aberta.** Quem foi gravado pisava quase em linha, um pé na frente do outro, e de frente as pernas se cruzavam como em passarela. `Footwork.WIDE` abre os pés gravados para o lado (de 0,31 para 0,40 perna de largura, em média) e a busca de passos desconta essa largura.
- **Entrada.** As passadas "largo" e "lento" foram gravadas com o dobro do giro de bacia de uma caminhada comum; `Gait.SWAY` tira parte dele.
- **Números depois.** Bacia 27 graus por segundo (tombo 5, empino 6), peito 28, tronco 24, quadril sobre os pés de 0,88 para 0,27 U/s, joelho da guarda de 47 para 42 graus. O golpe continua com o giro inteiro.
- **Reprise.** O que sai de `_settle` já ia para `Capture.tape` com os pés e a pose: a reprise repete o mesmo quadro.
- **Ensaios.** `tools/quadril_probe.gd` (novo, no CI como "rebolado") cobra giro, tombo, empino, balanço e postura da guarda parada em três lutas. `tools/luta3d_filme.gd` (novo) filma a luta do motor quadro a quadro, de transmissão, de lado na altura do quadril ou por trás de um atleta. `human_sheet.gd --pele=` confere a luz em tons de pele diferentes.
- **Motor da luta.** `incident_probe --n=40 --check` segue na régua do UFCStats (3,97 golpes por minuto contra 3,93; alvos 61/25/14 contra 63/21/16). Nada do motor mudou nesta rodada.
- **Verificação.** `check_scripts` 905 scripts, 0 erros. As 21 provas da luta que a captura alcança passaram (contato, emenda, reprise, apoio, alcance, luvas, colisão, impacto, reação, juntas, quedas, respostas, quadris, entradas, tecido, calções, passos).
- **Limites.** Gráficos, corpos e o resto do pedido ficam para as próximas rodadas desta frente. Sem teste em aparelho Android físico.

## Rodada 208 de 22/12/2026 — CagePulse MMA 3.93.0 (versionCode 240) — Luta 3D: chão, quedas e finalizações em volume

Pedido do dono depois do vídeo da 3.87.0: "Ainda se movimentam de forma esquisita". A 3.91.0 cuidou de quem está em pé; esta cuida da queda até a levantada. Feita sobre a 3.92.0 (Rodada 207, PR 288).

- **O que estava errado.** O chão vinha do desenho de lado: um plano só, com quem está no cem quilos deitado ao comprido em cima do outro, quase parado entre um lance e outro (mãos a 0,36 U/s, quadril a 0,17). A queda durava menos que uma queda de verdade e a câmera já cortava para cima no meio dela. Quem levantava era esticado de deitado para em pé.
- **Posições.** `mat_positions.gd` tem 18 posturas (guarda, meia, cem quilos, montada e costas) com os dois corpos nos três eixos e cada mão e pé com onde pegar no corpo do outro. `mat_3d.gd` resolve o encaixe pelas medidas de cada atleta, troca de postura e de pegada, respira, empurra e cede com o cansaço. Mãos agora a 1,0 U/s, quadril a 0,37 e joelhos a 0,8 entre os lances.
- **Golpes no chão.** Soco, martelo, cotovelada e joelhada armam, descem com o tronco e chegam na cabeça ou na costela. O freio (`Mat.brake`) impede mão, pé, dobra e tronco de trocar de lugar num quadro.
- **Finalizações.** `mat_fins.gd` tem 20 encaixes, com entrada nas que passam por outro lugar (chave de braço, triângulo, omoplata, chave de calcanhar), aperto por etapa, reação de quem está preso, batida e apagão. As chaves de perna de quem está por baixo são a mesma ficha girada. A câmera desce para a beira da lona quando encaixa ("aperto" em `SHOTS`).
- **Câmera do chão.** Em cada corte, `_open_side` escolhe o rumo que mostra os dois rostos sem corpo nem árbitro na frente; antes o ângulo era fixo e muitas vezes filmava as costas. O segundo replay fecha na pegada e o árbitro acompanha a 1,45 m, sem a mão por cima da dupla.
- **Fim por finalização.** A pegada fica até o árbitro separar. Quem finalizou de costas senta e sobe com o movimento gravado, para o lado em que já estava; quem foi finalizado fica onde a pegada soltou.
- **Quedas e levantada.** `FALL_S` 1,75 s, câmera de lado até a lona, e `rise_3d.gd` com a levantada gravada da CMU (senta, apoia a mão, recolhe o pé, sobe).
- **Ensaios.** `tools/mat_sheet.gd` mostra cada postura, golpe, passagem e finalização por três câmeras. `fight_strip.gd --case=fins` aceita `:fim` e `:apaga`.
- **Limites.** As posições e as finalizações são desenhadas, não gravadas: não achamos captura livre de luta agarrada. Sem teste em aparelho Android físico.

## Rodada 207 de 22/12/2026 — CagePulse MMA 3.92.0 (versionCode 239) — Menus: navegação e filtros

Pedido do dono: "gosto bastante dos menus. Quero melhorar ainda mais eles, UI, UX e interfaces". O visual que ele aprovou fica; a rodada mexe em como se anda pelos menus. Feita sobre a 3.91.0 (Rodada 206, PR 285, que traz a 3.90.0 do PR 284).

- **O que atrapalhava.** Três desenhos de aba para a mesma coisa; no escuro, toda opção marcada em vermelho cheio, igual ao botão principal; cinco fileiras de filtro antes do ranking e seis antes da lista do Mercado; abas da ficha a mais de uma tela do alto; edição espalhada em seis botões; aviso em cima do título e do voltar; data do topo cortada.
- **Abas e filtros.** Regras em "Abas, filtros e ajustes" no AGENTS.md. `BaseScreen.sections` (abas presas, arrasto lateral), `UIKit.segment` em trilha única, `PickSheet` (folha de opções), `UIKit.setting`. A marca desliza da opção antiga para a nova (`TabStreak`), só depois de um toque e respeitando "Menos animação".
- **Arrasto lateral.** `TouchScroll` chama `BaseScreen.swipe` quando não há faixa rolável sob o dedo nem janela aberta. Nos Rankings troca de categoria.
- **Rankings.** Uma linha com a categoria, setas para a vizinha e folha com liga, sexo, pesos, peso por peso, BMF e Elenco UFC; outra com TV, Lista, Cards, Radar e "?". Deitado, as duas dividem a linha. A tela larga segue com tudo à vista.
- **Mercado.** Dois atalhos lado a lado, o estágio e dois filtros em folha (categoria e país).
- **Ficha do atleta.** Cartaz, uma linha de ações (Editar, Seguir, 3 poses) e as abas. Editar abre uma folha com atleta, atributos, visual, foto e recorte. As médias e a última luta ficam só na aba Ficha. A barra de cima usa o nome curto.
- **Nova carreira.** Ajustes em linha (nome à esquerda, opções à direita), sem títulos soltos nem parágrafos.
- **Topo e avisos.** Apoio curto que encolhe antes de cortar, saldo que abre o extrato (`UIManager.open_cash`) e avisos acima do rodapé.
- **Outros.** Cartaz do Início sem cortar a data no tablet e deitado; atalho ímpar ocupa a linha inteira; presidente (Dana White ou Eu mesmo) no pé do Panorama; manchetes das notícias num tamanho só; "Mudar o plano" virou botão.
- **Ensaios.** `menus_navegacao_runner.gd` (novo, no CI) arrasta, prende a aba, abre as folhas e confere avisos e textos do topo. Os ensaios de ranking, destaques e ficha passam pela folha (`_pick`).
- **Limites.** Sem teste em aparelho Android físico: a força do arrasto lateral só se sente no celular.

## Rodada 206 de 22/12/2026 — CagePulse MMA 3.91.0 (versionCode 238) — Luta 3D: movimento gravado nas pernas e nos chutes

Pedido do dono depois de ver o vídeo da 3.87.0: "Ainda se movimentam de forma esquisita". Traz a 3.90.0 (Rodada 205, PR 284) e a 3.89.0. Guia da vista 3D em [LUTA_3D.md](LUTA_3D.md).

- **O que estava estranho.** Medido ponto a ponto contra a gravação de boxeadores (`tools/captura/comparar.py`): as pernas eram desenhadas, o quadril saltava de um quadro para o outro na troca de lance, o pé de apoio escorregava no golpe e o chute virava dentro do adversário.
- **Passos.** `footwork_3d.gd` procura a cada passo, em sete treinos de boxe da Carnegie Mellon (`passada.bin`, 786 KB), o instante em que a pessoa gravada andava como a luta pede e tinha os pés onde os do atleta estão. Pé carregado não sai do lugar. Antes de bater, quem está longe entra andando, em vez de deslizar (`step_in`).
- **Chutes.** Circular, frontal e lateral vêm de um carateca gravado (`kick_layer_3d.gd`): o joelho sobe, o quadril vira sobre a bola do pé de apoio, a canela chega esticada e a perna volta para a guarda, mais depressa quando já há outro golpe engatilhado. A luta continua dona do instante, do alvo e do resultado. Chutes sem gravação (`OWN_KICKS`: chicote, machado, giratório, voador e outros) seguem desenhados.
- **Emenda.** Quadril, tronco, mãos e pernas continuam com a velocidade que tinham quando um lance vira outro (`Capture.join`, `_swing_round`). Golpe girado dá a volta inteira em vez de trocar de lado num quadro. Saltos de um quadro em duas lutas de 40 s: de 131 para 53, e os que sobraram são quase todos de impacto.
- **Contato.** Soco que erra não atravessa a cabeça, a canela encosta por ângulo sem segurar a perna reta, e o pescoço não estica.
- **Nocaute e knockdown.** O corpo de quem apaga cai solto também no 3D (`loose_body_3d.gd`), guiado pela queda da transmissão, e a câmera enquadra o corpo que se vê (`_bbox`). A reprise repete a mesma queda.
- **Sangue no rosto.** Saiu a máscara vermelha. Cada corte solta filetes que descem pelo lado do nariz, da boca e da mandíbula (`rill` em `human_skin.gdshader`), e o sangue fino escurece a pele em vez de cobrir.
- **Testa.** Junto do cabelo a pele medida acaba e trazia pontas de fio da foto; a cor da testa continua até a raiz.
- **Ensaios.** `footwork_3d_probe.gd` (novo, fora do CI) grava os pontos da luta e monta tiras; `--golpes=` troca os golpes para ver um chute raro. `exchange_motion_probe`, `strike_chain_probe` e `range_response_probe` medem o 3D pelo ponto que a malha usa: a bola do pé de apoio, e até 13 amostras de atraso do 3D para o 2D, porque a passada gravada tem peso.
- **Verificação.** Os 45 ensaios da luta passaram no código junto com a 3.90.0 (contato, apoio, emenda, reprise, quedas, tecido, câmera, alcance); os 8 de câmera e queda foram repetidos depois do último ajuste. Reprise do 3D com diferença zero. Pé de apoio de quem bate desliza no máximo 0,034 U; a canela fica em média a 0,010 U do alvo no ensaio curto. As telas de carreira e de mundo ficam para o CI.
- **Limites.** Quedas, clinch, chão e levantadas do 3D ainda não têm captura. Sem teste em aparelho Android físico.

## Rodada 205 de 22/12/2026 — CagePulse MMA 3.90.0 (versionCode 237) — Luta 2D: corpo solto no nocaute, clinch e quedas

Pedido do dono: "melhorar ainda mais o 2d, movimentação, animação, golpes, quedas, clinch, ragdoll em nocautes realista". Feita sobre a 3.89.0 (Rodada 204).

- **Nocaute.** `ragdoll.gd` entra no lugar de `fall_dynamics.gd`: doze massas com osso de comprimento fixo, limite em cada junta, tônus que apaga aos poucos, atrito na lona e no alambrado. De cara, os joelhos dobram e o tronco passa por cima; desligado, cai duro; na grade, escorrega até sentar; de peito na grade, ajoelha e tomba para trás. A mesma semente dá a mesma queda na reprise e em qualquer taxa de quadros. A câmera acompanha pelo tamanho que o corpo vai ocupar (`span`).
- **Clinch.** Braços dobrados e mãos nas costas, na nuca e na cintura, disputa por dentro e cabeça baixa de quem está perdendo a pegada.
- **Quedas.** Duas pernas, uma perna, suplex, levantamento, quadril e arremessos num arco só, sem corte. O defensor segura a nuca ou as costas de quem entrou, apoia a mão na lona e a cabeça chicoteia na chegada.
- **Movimentação e golpes.** `guard_capture.gd` leva para o 2D o balanço da guarda e o quadril do soco das gravações da Carnegie Mellon que o 3D já usava. No 3D fica desligado, porque lá a captura chega pelo `capture_layer.gd`.
- **Apoio e alcance.** No chute alto o pé de apoio era arrastado até 0,43 U depois do contato; agora pousa contando com a entrada e não sai do lugar. O golpe que vem de longe demora um pouco mais, em vez de a mão disparar; a conta é pela distância do motor (`dist`), para o 2D e o 3D ficarem no mesmo instante do lance (`range_response_probe`).
- **Ensaios.** `ragdoll_probe` agora cobra que o joelho chegue antes do tronco em quem desaba e acompanha por mais tempo quem bate de peito na grade. `sole_contact_probe` mede o chute alto em mais seis instantes. `fight_strip` ganhou o caso `pegadas` e `--tds=`.
- **Verificação.** Os 40 ensaios da luta (movimento, física, juntas, apoio, luvas, tecido, luz, arena, reprise, boxe) e as telas do CI (tela cheia 2D e 3D, intervalo, interrupção, corner, boxe, canais, prévia), `fight_soak` com 60 lutas e `check_scripts`: 0 falhas. Custo por quadro igual ao da 3.89.0.
- **Limites.** `duel_space_test` (fora do CI) já falhava na 3.89.0, em equivalência 2D/3D, e continua igual. Sem teste em aparelho Android físico.

## Rodada 204 de 22/12/2026 — CagePulse MMA 3.89.0 (versionCode 236) — Retratos mais naturais, cabeça na proporção

Pedido do dono: "Dá para deixar os retratos mais naturais, cabeças mais proporcionais e melhores". Feita sobre a 3.86.0 (Rodada 203) e junta com a 3.88.0 (tela cheia) e a 3.87.0 (luta 3D).

- **O que estava errado.** O contorno do rosto já batia com as fotos. O pescoço saía uns 20% fino e o trapézio baixo, e por isso a cabeça parecia grande. Medido em 411 fotos oficiais de homens e 149 de mulheres.
- **Proporção.** `BodyBank._proportion` usa o perfil de cada corpo (`perfil`, meia largura a cada 0,02 cabeça, medido em `8_empacota_corpos.py`): leva os ombros à distância real pelo peso, sobe o corpo até o trapézio ficar na altura certa (`rise`) e engrossa o pescoço (`neck`), que ainda responde ao genoma. Corpo sem pescoço na foto desce e recebe a pele do colo espelhada. Ensaio e cinturão seguem a mesma conta (`studio_pose.gd`).
- **Luz e cor.** `develop()` em `rosto.gdshader` e `corpo.gdshader` revela a pele com o brilho, o contraste e a cor medidos nas fotos. Olho claro menos aceso, branco do olho na sombra da pálpebra, cabelo e barba escuros de volta ao preto neutro, loiro mais areia.
- **Boca.** `FaceBank._seal` encosta os lábios: nenhum doador tem dentes, e lábio fino com sorriso abria uma fresta esticada.
- **Corte.** `cabeleira.vazio` (em `rostos.json`) diz quanto do lado da cabeça ficou sem fio na foto do doador. O sorteio foge desses cortes fora do moicano e o couro recebe fio curto. 56 atletas reais que usavam um deles trocaram de corte, conferidos na foto (`CORTES` em `11_scan.py`).
- **Banco.** Saiu o corpo `w_compacta_1`, com o pescoço torto. As pessoas de rosto mantêm o número. `Portraits.VERSION` **104**. Nada do save muda.
- **Verificação.** `check_scripts` 890 scripts, 0 erros. `portrait_likeness_test` 14.894 conferências, `portrait_cast_probe` 10.652, `studio_pose_runner` 1.440, `look_studio_runner` 15.665, `studio_identity_probe` 2.943, `face_proportion_probe` 8.800 homens e 8.800 mulheres, `body_catalog_runner`, `studio_portrait_runner`, `headshots_runner`, `generated_cast_runner`, `portrait_standard_test`, `ink_studio_probe`, `portrait_detail_probe`, `skin_light_probe`, `real_photos_test`, `photo_lock_probe`, `real_photo_gallery_test` e `audience_probe`: 0 falhas. Save antigo abre e anda quatro semanas. 24 retratos novos em 6,1 s no servidor.
- **Limites.** Aspinall, Holloway e Procházka seguem genéricos, e 248 atletas reais não têm medida. Sem teste em aparelho Android físico.

## Rodada 203 de 22/12/2026 — CagePulse MMA 3.86.0 (versionCode 233) — Retratos realistas medidos nos lutadores de verdade

- **O que mudou para quem joga.** O retrato **Realista** ganhou pele, íris, fios e orelhas em definição de foto, sem emenda entre olhos, nariz e boca. Os corpos deixam de sair do mesmo molde musculoso: há gente magra, comum, comprida, atarracada, forte, com barriga, pesada e veterana, homem e mulher, e o porte segue peso, altura, massa muscular e gordura da ficha. Ensaio de estúdio (Meio corpo, Rosto e Cinturão) usa o mesmo corpo do retrato.
- **Rosto como malha.** `FaceBank` guarda pessoas de referência já alinhadas na mesma cabeça média de 702 pontos (`data/retratos/molde.bin`). Contorno, olhos, nariz e boca podem vir de quatro pessoas: a luz larga e o tom se misturam, o detalhe fino vem inteiro de cada uma (`rosto.gdshader`). As medidas do genoma movem a malha por 57 campos (`StudioPortrait._measures`), em vez de deformar a foto por zonas. Cabelo e barba são camadas à parte: qualquer rosto aceita qualquer corte, e trocar o corte não troca mais os olhos.
- **Lutadores reais.** `PortraitLikeness` + `data/world/scan_rostos.json`: são 1.937 dos 2.185 atletas reais do elenco medidos em foto (57 medidas do rosto, as quatro pessoas do banco mais parecidas, corte, barba, cores de pele, cabelo e pelo). O corte veio da foto para 1.626 deles. Só vale o corte medido enquanto a ficha de fábrica (`hs`, `bd`) não mudar: mexeu no elenco, rode `tools/retratos_elenco.gd` e `tools/retratos_hd/11_scan.py`. Acertos à mão ficam em `MAO` (`scan_ajuste.py`). A semelhança é de traço, corte, barba e cor: não é a foto da pessoa, e quem tem traço muito próprio (Aspinall, Holloway, Jiří Procházka) ainda sai mais genérico. Só números entram no jogo. As fotos usadas como referência ficaram fora do repositório, do save e do APK. No modo Realista, atleta real sem foto salva passa a mostrar esse retrato em vez da silhueta preta (decisão antiga do dono, trocada aqui para atender ao pedido "tipo scans"). No modo 2D, e para quem não tem medida, a silhueta continua. Quem mexe no rosto do atleta no editor recebe o rosto do editor. Corte e barba trocados na carreira valem por cima.
- **Corpo de verdade.** `BodyBank` escolhe entre os corpos de `data/retratos/corpos.json` por IMC, músculo, gordura e tom, com preferência fixa por pessoa e espelho. A régua é a altura da cabeça a partir do queixo, igual no rosto e no corpo. `corpo.gdshader` ajusta a largura do pescoço, leva a pele ao tom do atleta e tinge o uniforme com as cores da ficha. Tatuagens seguem as juntas de cada corpo.
- **Ensaio.** `studio_pose.gd` foi reescrito: prepara corpo e tatuagens em `WorkerThreadPool`, guarda os três últimos e desenha a cabeça de `Portraits` por cima. Aberto em tela cheia ou exportado em PNG pede a cabeça em 1024 px (`Portraits.SIZES[3]`). O caminho 2D não mudou. Saíram `studio_ink.gd`, `composite.gdshader`, `studio_pose.gdshader` e as pranchas antigas (44 MB de PNG).
- **Saves.** Nada do save muda. `studio_cast` antigo, de seis e de sete bits, continua válido e aponta para a mesma pessoa. Os novos usam nove bits por região. `Portraits.VERSION` vai para **103** (102 é da 3.83.0) e os retratos são refeitos no aparelho aos poucos. A foto salva no aparelho continua valendo mais que o retrato medido.
- **Pescoço e pele.** A foto do corpo termina logo acima do queixo; `corpo.gdshader` continua a pele para cima e afina até sumir atrás do maxilar (`jaw`, medido na malha; topo medido em `8_empacota_corpos.py`). `rosto.gdshader` devolve o matiz do atleta às manchas largas de luz colorida do doador.
- **Banco.** Como refazer ou aumentar: `tools/retratos_hd/LEIAME.md`. Origem e licenças: `assets/portrait/studio/FONTES.md`. `data/retratos/*.bin` entrou no `include_filter` da exportação: sem isso o APK sai sem rosto.
- **Verificação.** `check_scripts` 893 scripts, 0 erros. `portrait_likeness_test` 14.894 conferências, `portrait_cast_probe` 10.652, `studio_pose_runner` 1.440, `look_studio_runner` 15.665, `studio_identity_probe` 2.943, `face_proportion_probe` 8.800 homens e 8.800 mulheres, além de `portrait_standard_test`, `ink_studio_probe`, `portrait_detail_probe`, `skin_light_probe`, `studio_identity_runner`, `generated_cast_runner`, `headshots_runner`, `body_catalog_runner`, `real_photos_test`, `photo_lock_probe` e `real_photo_gallery_test`: 0 falhas. Saves da 1.91, 2.1 e 3.48 abrem e andam 4 semanas. No servidor, montar um retrato caiu de 803 para 461 ms na thread e 24 retratos com o disco vazio levam 7,4 s (eram 6,9 s). O GitHub roda a verificação completa. Não foi testado em aparelho Android físico.

## Rodada 202 de 22/12/2026 — CagePulse MMA 3.88.0 (versionCode 235) — Luta em tela cheia, com pouco HUD

Pedido do dono: "poder assistir as lutas 2d e 3d maiores, sem tanto hud tbm". Feita sobre a 3.87.0 (luta 3D), que já traz a 3.80.0 e a 3.82.1, mais a 3.82.2 da main. A primeira montagem saiu como 3.85.0/232, antes dos consertos do 3D. Os retratos novos (3.86.0/233) são de outra frente e não estão aqui.

- **O problema medido.** Com o celular deitado (1333 × 600), o palco ficava em 666 × 322: um quarto da tela. Placar largo, abas, números e botões dividiam o resto.
- **Tela cheia** (`FightTheater`, `scripts/ui/components/fight_theater.gd`). Botão no rodapé da luta, no boxe e nos replays da CagePulse TV. A imagem ocupa tudo, por baixo do recorte da câmera também. Em aparelho de mão o botão deita a tela (`screen_set_orientation`) e virar o aparelho na mão faz o mesmo. A escolha do botão fica salva (`AppSettings.fight_theater`).
- **Pouco HUD.** `FightStage2D.set_theater` troca o placar largo, a marca d'água, as abas de estatística e as legendas do round por um placar pequeno no alto (nomes, fôlego, relógio e round), que também desliga. Sem o placar de baixo a câmera 2D e a 3D não reservam o rodapé e a dupla fica maior. Apresentação, intervalo e resultado seguem com as placas da transmissão.
- **Comandos.** Um toque mostra pausar, velocidade, 2D/3D, placar, pular e painéis. Somem em 3,2 s. Quem comanda um atleta vê ali os gritos do corner. A janela que o corner enxerga e a toalha ficam sempre à vista.
- **Intervalo e fim.** Quem só assiste segue na tela cheia e o próximo round começa sozinho (`NEXT_S`). Quem comanda volta aos painéis para montar o plano. Nocaute e finalização mostram a comemoração com o botão Ver resultado. Decisão abre as papeletas. Voltar sai primeiro da tela cheia.
- **PC.** O Modo TV (tecla T) usa a mesma camada e guarda a escolha.
- **Conferir:** `tools/tela_cheia_runner.gd` (nova, também no CI, `--view=2d` e `--view=octagon3d`, `--atleta`). A `boxing_runner` cobre o boxe.
- **Limites.** Sem teste em aparelho Android físico: a rotação pelo botão só pode ser vista nele. No servidor, a tela cheia foi conferida girando a janela. Regras, resultados e saves não mudam.

## Rodada 201 de 22/12/2026 — CagePulse MMA 3.87.0 (versionCode 234) — Luta 3D: arena em tamanho real, captura de movimento e entradas novas

Pedido do dono: luta 3D "muito mais próximo de UFC Undisputed 3", com arenas em tamanho real do UFC, entradas e movimentação realistas, mais dano e sangue, estilos, rostos, cabelos, barbas e tatuagens reais. Inclui a 3.80.0 (Rodada 198) e a 3.82.1 (Rodada 200). Guia da vista 3D em [LUTA_3D.md](LUTA_3D.md).

- **Arena em tamanho real.** `ArenaBowl` (`arena_bowl.gd`): octógono de 30 pés (25 no Apex), plataforma, piso com cadeiras, arquibancada em volta, camarotes, anel de LED, treliça e teto. Apex, ginásio, estádio e ringue de boxe têm medidas próprias. 1 metro são 4,66 U.
- **Movimento capturado.** Guarda, socos e passada de entrada saem da captura da Universidade Carnegie Mellon (`capture_layer.gd`, `gait_3d.gd`, `data/corpo3d/captura.bin`, assada por `tools/captura/`). A base de destro e canhoto foi corrigida e a dupla guarda a distância real de luta.
- **Contato e emenda.** O soco gravado sai da guarda já com o caminho corrigido até o alvo (`StrikeContact.punch`), o corpo entra junto quando o braço não alcança (`lunge`), o pé da frente pousa com a mão (`Rig2D.stride_out`) e a outra mão volta ao queixo. A bacia fica no meio da base. Na troca de lance a pose parte de onde estava e cede em décimos (`Capture.join`).
- **Reprise.** `FightStage2D.capture_tape` grava a pose da captura e o tranco do golpe de cada quadro. A câmera lenta e os melhores momentos repetem exatamente o que foi ao ar, também do outro lado do octógono.
- **Jeito de cada um.** `OWN` em `capture_layer.gd` dá guarda própria a 33 atletas conhecidos (Topuria, Pereira, Holloway, McGregor, Jones, Makhachev...).
- **Entradas.** Túnel, corredor no piso com barricada e plateia dos dois lados, cinco planos de câmera, técnico, assistente e segurança, camisa preta com sobrenome e bandeira (`walk_set_3d.gd`, `walkout.gd`). Árbitro a dois metros da dupla.
- **Dano e sangue.** Corte e filetes maiores, segundo filete, máscara de sangue e olho que fecha pelo inchaço (`human_skin.gdshader`, `arena_effects_3d.gd`).
- **Rosto.** `HumanScan._even` tira da pele a sombra larga da luz da foto, a luz de frente ficou mais forte e `HumanDress.hair_tone` devolve o cabelo e a barba escuros a quase preto. Quem usava camisa aparecia com a boca branca e os olhos fundos: a dobra da roupa puxava a cabeça e agora para na gola.
- **Tatuagem.** Motivo `polinesio` (`InkArt._polynesian`) no peito e nos braços do Holloway, no 2D e no 3D. `Portraits.VERSION` 102.
- **Créditos** com MakeHuman, Toigo, MediaPipe, CMU e Deezer. O Deezer não libera uso comercial dos trechos: resolver antes de publicar em loja.
- **Peso.** 100 chamadas de desenho e 202 mil primitivas por quadro na qualidade 0; 153 e 584 mil na 2 (caso `vitrine`, 844 × 390). O tempo por quadro só vale num aparelho de verdade.
- **Conferir:** `tools/fight_strip.gd -- --3d --case=vitrine` (também `maos`, `pernas`, `castigo`), `--cam=` para câmera livre (900 ou 901 seguem o rosto), `--sede=` e `--boxe`; entradas em `tools/walkout_sheet.gd`.
- **Limites.** Chutes, quedas e levantadas ainda são animação própria, sem captura. O elenco fora da lista de 33 usa a guarda da escola dele. Sem teste em aparelho Android físico.

## Rodada 201 de 22/12/2026 — CagePulse MMA 3.82.2 (versionCode 232) — FightHub nas fontes de fotos

Pedido do dono: "Pode por as fontes, uso pessoal". O FightHub entra como fonte de fotos para uso pessoal dele.

- **Fonte.** `RealPhotoGallery.fighthub` lê a ficha `https://fighthub-app.com/en/fighters/<slug>/`, confere o nome no título e pega o PNG do retrato em `/wp-content/uploads/AAAA/MM/<slug>[-N].png`. Miniatura com sufixo `-LxA` volta para o arquivo inteiro. O cartão de compartilhar (`fighthub-og`) não entra.
- **Ordem.** Na fila do lote vem depois do Sherdog. Na galeria entra no grupo Arquivo. Peso 0.9 no `FaceScan.SOURCE_WEIGHT`.
- **Termos do site.** Os termos proíbem copiar a base "in bulk or by automated means". O dono decidiu usar assim mesmo, para uso pessoal. As fotos seguem só em `user://` no aparelho.
- **Teste.** `real_photo_gallery_test` cobre o retrato da ficha, outro atleta e o cartão de compartilhar. Não deu para abrir o site daqui, então o formato real da página foi conferido só pela leitura de 18/12.
- **APK que não instala por cima.** Sem os segredos `NDL_KEYSTORE_BASE64`, `NDL_KEYSTORE_PASSWORD` e `NDL_KEY_ALIAS`, cada APK do workflow sai com uma chave de debug nova, e o Android recusa instalar por cima ("app não instalado"). Até o dono cadastrar os segredos, é preciso exportar a carreira, desinstalar e instalar.

## Rodada 200 de 22/12/2026 — CagePulse MMA 3.82.1 (versionCode 231) — Rosto e corpo dos atletas medidos nas fotos

Pedido do dono: "temos que MELHORAR MUITO MAIS os atletas, quero que pareçam de vdd com os lutadores tipo scans" e "o corpo tbm tem que ser com base na vida real". Feita sobre a 3.79.0 e entregue como 3.82.0 / 229. A 3.82.1 / 231 é a mesma rodada junta com a 3.80.0 (Rodada 198, abaixo); o código 230 está reservado para a frente 3D. Só entram no jogo números e escolhas medidos nas fotos. As fotos ficaram fora do repositório, do save e do APK.

- **Molde do rosto.** `FaceMould` (`scripts/generation/face_mould.gd`) desloca a malha do retrato por atleta, numa grade de 19 × 22 pontos. `data/world/moldes_rosto.bin` tem 1.805 atletas, medidos em 478 pontos da foto contra o retrato do jogo (`tools/modelagem/molde.py`). Em 323 conferidos, o erro médio caiu de 0,058 para 0,023 da distância entre as pupilas. O `.bin` precisa estar no `include_filter` da exportação.
- **Tons.** Chaves novas no visual, lidas por `RosterLook`: `tm` (força da sobrancelha, claridade e vermelho do lábio), `pm` (cabelo e barba), `ps` (pele), `ey` (cor dos olhos) e `ex` (expressão). Medidas em 929 fotos oficiais por `tools/modelagem/rosto_medidas.py`, em passadas: desenha, mede, soma o que falta.
- **Corte de cabelo.** 1.741 atletas trocaram para o corte cuja silhueta melhor cobre a da foto, entre os 448 (`tools/modelagem/cortes.py`).
- **Luz.** `assets/anatomy/studio_light.json` guarda a diferença média de luz entre a foto oficial e o desenho, por sexo. `FaceShade._studio_light` soma isso à malha (`tools/modelagem/luz_estudio.py`).
- **Corpo.** `mc` leva dez larguras (ombro, peito, cintura, quadril, braços e pernas) de 768 atletas a `AthleteAnatomy.measured`, e daí ao corpo da ficha e ao boneco 2D. As curvas de base foram refeitas com 1.317 fotos de corpo inteiro (`tools/modelagem/corpo_medidas.py`).
- **Defeitos de desenho corrigidos.** Barba larga demais no lado do rosto, pinta e monocelha sorteadas em quem foi medido, azul na têmpora, mancha sob o nariz, respingo no degradê, pontos brancos no contorno e lábio cinza.
- **Braço no chão.** Com a mão quase embaixo do ombro, o cotovelo saltava de um lado para o outro em um quadro (102° na `limb_probe`). Agora desliza rente à lona (`Rig2D.joints`), e o maior giro da prova fica em 78°.
- **Quem tem visual feito à mão na ficha** (Alex Pereira, Charles, Islam, Topuria e outros) recebe molde e tons enquanto o jogador não editar o rosto (`fab`). O cabelo do Alex Pereira passou ao da foto atual.
- **Para acertar um atleta:** `tools/modelagem/acertos_atletas.txt` (`slug {chaves}`) ou `notas_atletas.txt`, e rodar `python3 tools/modelagem/atletas_reais.py`.
- **Limites.** O retrato continua desenhado, não é um scan literal. Cerca de 290 atletas não têm foto legível e seguem pela origem. Cabelo comprido solto ainda sai penteado para trás. As tatuagens usam motivos do catálogo. Sem teste em aparelho Android físico. `Portraits.VERSION` 101.

## Rodada 198 de 22/12/2026 — CagePulse MMA 3.80.0 (versionCode 227) — Luta mais fiel e córner que decide

Feita sobre a 3.60.0 com o número 3.63.0 (depois 3.75.0) e renumerada ao juntar a 3.79.0, que traz a luta 2D com física, as organizações completas, os atletas e o 3D novo.

- **Fôlego.** Na 3.60, 56% dos atletas chegavam vazios ao fim do segundo round e o volume de golpes caía 30% até o terceiro. No UFC ele sobe. `TANK_IDLE`, `TANK_WORK` e `TANK_REST` substituem o gasto e o descanso antigos, `ROUND_PACE` e `ROUND_AIM` dão o estudo do primeiro round e a cabeça como alvo nos seguintes. `HIT_FORCE`, `MAT_FORCE`, `ROUND_DANGER`, `SHOT_VOLUME`, `LINK_VOLUME` e `SUB_VOLUME` foram recalibrados juntos: mudar um pede rodar `incident_probe` de novo.
- **Alvo da calibragem.** UFCStats, últimos 420 eventos (5.058 lutas). `tools/incident_probe.gd` imprime o jogo ao lado do UFC: golpes por minuto, alvos, quedas, controle, fins por round, faltas e lesões. Aceita `--n`, `--seed`, `--parte=k/m` (para rodar em paralelo) e `--check`.
- **Faltas e lesões.** `FightIncidents` (`scripts/systems/fight_incidents.gd`), com sorteio próprio derivado da semente da luta. Dedo no olho, golpe baixo, grade, nuca, golpe ilegal e choque de cabeças, com advertência, ponto, desclassificação, luta sem resultado ou decisão técnica pelas Regras Unificadas. Mão, pé, joelho, costela, nariz e ombro pesam nos atributos até o fim da luta e viram a lesão do atleta depois dela (`Health`). Em torneio a papeleta sempre decide.
- **Resultado.** Sem resultado é `method` "SR". Desclassificação e decisão técnica continuam "DEC", com `detail` próprio e o round e o tempo da parada: use `Bout.full_time` para saber se a luta foi até o gongo. `result.fouls` traz [round, segundo, lado, tipo, pontos] e `result.hurts` as lesões por lado.
- **Intervalo.** `FightCorner` (`scripts/systems/fight_corner.gd`): cinco cuidados, tempo para dois. A comissão técnica define quanto cada um rende. Vale para os dois lados e para lutas simuladas. Na tela, `corner_minute.gd` traz os dois mais urgentes marcados.
- **Durante o round.** O atleta pode não ouvir o grito (balançado, no calor da briga, excesso de ordens, sem gás, contrariado) e a narração diz por quê. O córner vê aberturas no rival, uma vez por tipo e round. A toalha da equipe do jogador só é jogada por ele; a moral depende de quanto o atleta já tinha apanhado.
- **Palco.** Os lances `falta` e `lesao` são novos. A falta que para o relógio traz o árbitro para o meio; a advertência corre com a luta. Nada mais mudou no desenho.
- **Zebra.** A forma do dia passou de 6,0 para 7,6 de desvio: com o fôlego novo o favorito ganhava mais do que as cotações diziam. `odds_calib_probe --weeks=0` fecha a no máximo 9 pontos da cotação em todas as faixas.
- **Nível e perigo.** `CLASS_HIT` e `CLASS_SUB` reduzem o dano e o encaixe entre atletas de elite e aumentam embaixo. Sem isso o mundo que amadurece perdia as decisões ano a ano (51% no ano 1, 40% no ano 8) e o `decade_gate` reprovava.
- **Córner em faixas.** A qualidade do córner da CPU sai da reputação da equipe, que muda a cada resultado. Exata, ela obrigava a refazer metade das lutas da semana (`Career.fight_inputs`). `FightCorner.quality` arredonda de dez em dez.
- **Save.** `finalize` grava da mesa só `id` e `name`: os critérios dos juízes eram um décimo das lutas guardadas e o save do presidente passava do limite de 900 KB por ano.
- **Corpo e perna que cedem.** `_folds`, `_leg_gives` e `_give_way`: um golpe limpo no fígado dobra o atleta e a perna castigada cede. É o beat `kd` com `z` "body" ou "legs" (sem `z` é na cabeça) e `next_guard` vazio quando quem bateu manda levantar. O árbitro para se ele não volta a se defender. Substituem os antigos sorteios por dano acumulado.
- **Corte.** O córner estanca cada ponto do rosto (`flows`); antes o total baixava e voltava no segundo seguinte. O choque de cabeças marca o lugar da pancada.
- **Avisos.** Lesão e advertência sem parada (`_runs_on`) são só legenda no palco 2D, não viram lance.
- **Lesão leve.** Mão machucada e joelho torcido (`mao_leve`, `joelho_leve`) saram em semanas e não deixam sequela. Só a lesão séria tira atributo.
- **Melhores momentos.** `FightReel.pack` guarda duas casas decimais; o encaixe do corpo no chão e a física do impacto (`FINE`) continuam com três.
- **Verificação.** `check_scripts` 875 scripts, 0 erros. `incident_probe` (1.440 lutas, semente 21): KO/TKO 31,7%, finalização 16,5%, decisão 51,2%; 4,01 golpes por minuto e atleta (UFC 3,93), quedas 2,43 de 5,95 por luta (2,04 de 5,63), fins em três rounds 47/34/19 (51/33/16), knockdown 0,42 por luta (0,44), dedo no olho em 7,6% (7,5%). Ficam acima do UFC as tentativas de finalização (0,82 contra 0,59) e os golpes no corpo (25% contra 21%). `round_tv_runner` procura sozinho a luta que serve de exemplo. `fight_consistency` já falhava na main. Sem teste em aparelho Android físico.

## Rodada 197 de 22/12/2026 — CagePulse MMA 3.79.0 (versionCode 226) — Luta 2D com física de impacto, dano e sangue

Pedido do dono: "Melhore AINDA mais as lutas, gráficos, etc... a meta é algo proximo do UFC Undisputed 3, estude profundamente", com golpes, dano, sangue, física e animações. Esta rodada é só a luta 2D, feita sobre a 3.73.0 e junta com a 3.76.0 (Rodada 192, abaixo). A 3D (3.78.0) e o motor (3.75.0) seguem em frentes próprias. O que não está na lista abaixo não mudou: regras, resultados, saves e retratos são os mesmos.

- **Reação física.** `HitReaction` soma à pose um corpo de molas por atleta. O golpe chega primeiro na parte atingida e passa para as outras com atraso: cabeça, coluna, tronco, guarda e pernas. Golpe em sequência acumula, bloqueio empurra a guarda e a pele do rosto se desloca no contato. Fica fora da vista 3D, do replay (que repete a pose gravada) e de "reduzir movimento".
- **Passada do soco.** O quadril de quem batia descia até 1,2 U porque os pés ficavam parados. Agora o pé da frente avança e o de trás vem junto (`Rig2D.lunge`, `step_feet`).
- **Queda pelo lugar do golpe.** O "kd" aceita `z` "body" (dobra e vai ao joelho com a mão nas costelas) e "leg"/"legs" (a perna cede). Sem `z` é o knockdown na cabeça de antes. O motor ainda não manda esse campo, a frente da simulação vai mandar. O nocaute sai do corpo como o golpe deixou (`_keep_yield`), sem voltar à guarda antes de cair.
- **Dano.** `BodyWear` guarda vergões por zona, lado e força. Aparecem vermelhos e escurecem com o tempo.
- **Sangue.** Desce do rosto para pescoço, peito e calção, respinga em quem bate e fica na luva. O córner limpa a pele entre os rounds, o calção continua manchado. A lona guarda até 72 manchas numa malha só.
- **Imagem.** Pele menos plástica, contraluz menor, plateia mais escura e sem cor. Rastro do golpe com a cor do membro e zoom de impacto proporcional à força.
- **Desempenho.** No servidor, sem placa de vídeo, a troca de golpes ficou entre 69,6 e 81,6 ms por quadro contra 69,7 e 77,8 ms na 3.73.0 (qualidade 0 e 2), com 7% menos chamadas de desenho. Uma medição por caso.
- **Conferir:** `tools/hit_reaction_probe.gd` (nova, também no CI) e `tools/fight_strip.gd` com `--case=castigo`, `kd_corpo` ou `kd_perna` e `--sangue=0..1`.
- **Verificação.** Passaram localmente as 39 provas da luta, a nova e as de transmissão, replay, intervalo, interrupção, boxe e sala de combate. A `impact_probe` lê agora a quantidade de gotas e o limite de manchas do próprio jogo, porque os dois aumentaram. Sem teste em aparelho Android físico. `Portraits.VERSION` 93.

## Rodada 192 de 22/12/2026 — CagePulse MMA 3.76.0 (versionCode 223) — Organizações completas, entrada e saída do UFC, crescimento e queda

- **Organizações.** `Houses` (`scripts/systems/houses.gd`) dá às casas do Mundo real fora do UFC contrato por número de lutas (`Fighter.vida.casa`), elenco com alvo por categoria, ranking próprio, cinturão linear e interino, reinados, histórico, mercado e calendário. ONE e PFL continuam em `Leagues` e ganham linhagem e movimentações. As regras por casa ficam em `data/world/casas.json`: nível 1 (KSW, OKTAGON, ACA, RIZIN) só libera no fim do contrato, nível 2 é vitrine com saída para o UFC, nível 3 é casa pequena sem exclusividade. O estado mora em `w.leagues.houses`. Fora do Mundo real nada muda (`Houses.active`).
- **Campeões de verdade.** `data/world/cinturoes_ligas.json` guarda a linhagem conferida em dezembro de 2026 e `tools/cinturoes_ligas.py aplicar` passa campeões e interinos para `elenco_regional.json`. No primeiro dia, quem é de uma casa começa nela: ONE e PFL não contratam atletas das outras na abertura.
- **Cinturão vago.** Os três primeiros da fila esperam a disputa, uma luta da ponta já marcada pode passar a valer o cinturão e, sem dois nomes prontos, a casa contrata alguém embalado da região (`_with_outsider`). Campeão sem defender por muito tempo perde o posto (`STRIP`) e campeão machucado abre interino.
- **UFC.** O campeão de vitrine é chamado por sorteio a cada defesa (`PIPE`). O Contender Series contrata perto do ritmo real. Renovação e dispensa olham sequência, idade, interrupções e ranking. Quem sai vai para uma casa de verdade, e a origem e o destino aparecem em Movimentações.
- **Carreira.** `Development`: crescimento por idade (`GROWTH`), força e velocidade caem mais depois dos 35 e mais cedo nos pesos leves, técnica cai por último. Aposentadoria mais rara para quem tem contrato.
- **Telas.** `house_book.gd` monta campeões, ranking, linhagem, atletas e chegadas e saídas na página de cada organização, com as cores do site dela. Cinturões mostra os campeões das outras organizações.
- **Números.** Quatro anos no Mundo real, semente 2027 (`organizacoes_probe`): 129 entradas e 136 saídas do UFC por ano, com 37 a 47 aposentadorias; KSW, ACA, OKTAGON e RIZIN com o elenco cheio e, nas grandes, 27 a 31 dos 32 cinturões ocupados. Nas vitrines ficam ocupados 50 a 68 de 123, porque o UFC leva o campeão; antes desses ajustes eram 37. Vitórias no UFC por idade, na média dos quatro anos: até 24 anos 59%, 25 a 27 64%, 28 a 30 58%, 31 a 33 51%, 34 a 36 43%, 37 ou mais 34% (UFC real: 58, 55, 52, 48, 43 e 38). Portões de dez anos passaram nos dois papéis.
- **Saves.** Carreira do Mundo real em andamento abre as casas na primeira semana: quem já está numa delas recebe contrato e o campeão continental assina com a casa do cinturão. Os 12 saves de `tests/saves` abrem.
- **Ferramentas.** `tools/organizacoes_probe.gd -- --anos=N` imprime o livro de cada casa, as entradas e saídas e as vitórias por idade. `tools/casas_test.gd` entrou no CI. Referência de 26 semanas regravada, porque a curva de idade muda o mundo de propósito.
- Sem teste em aparelho Android físico.

## Rodada 191 de 21/12/2026 — CagePulse MMA 3.73.0 (versionCode 220) — Atletas fiéis nas três vistas e a luta 3D nova

Pedido do dono: juntar a 3.70.0 com os atletas "ainda mais fiéis, com rostos, corpos, calções reais", refletidos no corpo da ficha, no boneco 2D e no 3D, com altura, peso, envergadura, cabelo e barba. "Desenvolva tecnologia pra isso". Inclui a 3.70.0 (Rodada 188, abaixo) e a frente da luta 3D nova (`claude/project-thread-gkazk2`): corpo humano em malha única, arena, torcida, entradas e música.

- **Medida em vez de tradução.** `HumanFit` resolve as formas da malha 3D até ela bater com o atleta. No corpo, peso (volume da malha vezes a densidade pela gordura) e larguras de `AthleteAnatomy.measure`. No rosto, as proporções do `PhotoModel`, lidas na malha pelos mesmos marcos do `FacePoints` (`MARKS`, gerados por `tools/rosto3d_marcos.gd`).
- **Resultado.** Peso: erro médio de 0,9% em 60 atletas (pior 8,7%, nos muito pesados). Rosto: de 1,49 para 0,41 desvio-padrão em 24 atletas. Conferir com `tools/corpo_medidas_probe.gd` e `tools/rosto_medidas_probe.gd`. A primeira mede a malha em repouso e lê a altura uns 5 cm a menos; a pose de luta usa o esqueleto da ficha.
- **Cabelo.** `HairShape.like_portrait` leva o volume e o tipo de fio do retrato ao 2D e ao 3D. `HumanLocks` desenha rabo, coque, tranças, puffs, dreads e cabelo solto no 3D. Linha da testa, entradas e coroa rala seguem o rosto. Máquina zero é só sombra na pele.
- **Rosto.** Boca, barba e bigode 3D estavam 1,5 cm acima do lugar. A sobrancelha usa a altura medida.
- **Calções.** Fora das 30 peças de coleção (`"colecao": 1` em `indumentaria_ufc.json`), a estampa sai tom sobre tom (`Wardrobe.tonal`). `KitLabel` põe sobrenome e bandeira na coxa em todas as vistas. O vale-tudo encurtou e a barra 3D sai de `Wardrobe.BLOCKS`. Uma estampa escolhida pelo jogador continua valendo.
- **Provas adaptadas à luta 3D nova:** `exchange_motion`, `impact_sequence`, `strike_chain`, `drape_motion`, `fight_light` e `fight_quality` liam peças do corpo antigo (luva solta, coque, torcida em duas malhas). Leem agora os ossos e os materiais do corpo novo, com os mesmos limites. A sombra dos punhos na pele deixou de existir no 3D.
- **Limites.** Nenhuma foto nova foi consultada: a rede do ambiente bloqueia os sites. A posição do nome e da bandeira segue uma descrição, sem foto. Tatuagens no 3D são menos nítidas que no 2D. Sem teste em aparelho Android físico. `Portraits.VERSION` 93.

## Rodada 188 de 21/12/2026 — CagePulse MMA 3.70.0 (versionCode 217) — Atletas iguais à vida real

Pedido do dono: "modelar/caprichar em todos os atletas do jogo para parecer mais os atletas na vida real, em todos os aspectos, no 2d/3d" e "Corpos muito mais variados e realistas tbm, no atual é tudo maromba e parece IA". Começou na 3.60.0 e foi junto com a 3.67.0 (luta 2D e dados dos atletas). Os comentários do código citam 3.64, o número reservado no começo. 3.68, 3.69, 3.71 e 3.72 estão reservados às frentes paralelas do mesmo dia.

- **Camada nova `data/world/atletas_reais.json`.** Aparência de 1.852 atletas conferida na foto: corte, altura do cabelo, barba, cor, músculo, gordura, pelos no peito, proporções (ombro, cintura, pescoço, tronco) e tatuagens por lugar do corpo. Sai de `tools/modelagem/atletas_reais.py`, que lê `notas_atletas.txt` (uma linha por atleta, fácil de corrigir), `origens.txt`, `mulheres.txt`, `silhueta_atletas.json` e `altura_cabelo.json`. Só números e escolhas do editor entram no jogo. As fotos de referência ficaram fora do repositório, do save e do APK.
- **Ordem das camadas:** ficha do elenco, depois `modelos_foto.json` ou `retratos_reais.json`, depois `atletas_reais.json`, depois a medição no celular e por cima a edição do jogador. Os oito revisados com o dono (`REVISADOS`) não mudam.
- **Origem e pele.** Os 1.365 atletas regionais e parte do UFC não tinham "etnia" e o rosto saía de um sorteio do país. `RealPhotos.seen_origin` corrige na criação do mundo e `RealPhotos.migrate` nas carreiras antigas. Quem foi editado pelo jogador fica como está. A luz de estúdio clareava a pele escura (Derrick Lewis saía pardo): tom visto a olho em `origens.txt` (`~tom`) e piso por origem.
- **Rosto.** O `PhotoModel` escolhia formato, olhos, nariz, boca, sobrancelha e queixo junto com os eixos, mas a gravação descartava as escolhas (`PhotoModel.PARTS`). Em 25 atletas o erro médio das proporções era 29,3 sem medida, 10,0 sem as partes e 5,6 com elas. `modelos_foto.json` passou de 704 para 1.766 atletas e 1.755 foram medidos de novo.
- **Grisalho.** `gris` substitui o sorteio pela idade. Os fios brancos voltam a aparecer depois dos 40, com a carreira. Cabelo pintado não deixa mais a barba branca.
- **Corpo.** `ms` e `bf` da ficha valem no boneco 2D, no 3D e no corpo da ficha (`fis` = 1 quando vieram da foto). `FighterGenerator.physique` abre a faixa também para os atletas inventados.
- **Tatuagens.** Zona `belly`, desenhos altos no tronco (`InkStudio.TALL`), fechamentos de braço e peito (`mural`, `muralc`), retrato, santa e faixa.
- **Conferir:** `tools/atletas_reais_sheet.gd` põe lado a lado foto (pasta externa), retrato, boneco 2D, corpo da ficha e 3D. `tools/fisico_probe.gd` mede a distribuição dos corpos.
- **Limites.** Cerca de 290 atletas do elenco não têm foto pública legível e seguem com o rosto da origem deles. As tatuagens usam os motivos do catálogo no lugar e no tamanho certos, sem copiar o desenho. Cachos compridos ainda saem presos ou curtos no desenho. Sem teste em aparelho Android físico.

## Rodada 185 de 21/12/2026 — CagePulse MMA 3.67.0 (versionCode 214) — Os dados de todos os atletas reais

- **Históricos.** `data/world/carreiras.json` traz a carreira inteira de 2.133 atletas reais (38.123 lutas), do UFC e das outras ligas, com data, adversário, golpe, round, tempo e evento. `RealBouts.career` abre só a lista pedida. As lutas reais passaram de 43% para 97% dos cartéis (UFC de 41% para 99%, ACA de 8% para 91%). `fit_record`: no UFC vale o cartel publicado no site quando ele cobre a lista inteira. Em 42 atletas a lista passa do site (estreante com o cartel só do UFC, luta recente fora da ficha) e vale a soma das lutas. `ufc_start_probe` confere as duas situações. Nas outras ligas vale a lista. Os 10.097 elos entre atletas do elenco contam a mesma noite nos dois lados.
- **Nível.** `tools/carreiras_forca.py` mede cada um pela força de quem enfrentou, com todas as ligas na mesma régua. Prevê cerca de 63% das lutas do UFC de 2025 e 2026 usando só o que veio antes. No UFC a escada de níveis por categoria é a mesma e muda quem está em cada degrau.
- **Atributos, artes e traços.** `RealRefino` aplica `data/world/atletas_refino.json` em `RealWorld._put`: 18 atributos com prova própria, arte de formação, segunda arte, dois traços, potencial e base. Sem arte definida eram 64% e são 15%. Com segunda arte eram 25% e são 61%. O par de traços mais comum saiu de quase metade do elenco para 6%.
- **Prioridade.** O que está escrito à mão no elenco vence. Num elenco importado, só recebe a ficha quem continua igual ao do jogo na parte esportiva. `Evidence`, `_tune_form` e `_align` seguem valendo para quem não tem ficha.
- **Academias.** A equipe do perfil do Sherdog entra em `academias_reais.json` para quem não tinha fonte (819 academias, 1.563 bases). Não entram academias novas de um atleta só.
- **Mundo fictício.** `MirrorWorld.rival` dá sempre o mesmo nome de personagem aos adversários que só aparecem nas carreiras. `mirror_world_test` cobre isso.
- **Saves.** Carreira aberta mantém nível, atributos e traços. O histórico de antes do jogo passa a mostrar as lutas de verdade.
- **Integração.** Inclui a 3.62.0 (luta 2D, Rodada 179).
- Dados, contas e como refazer em [ATLETAS_REFINO.md](ATLETAS_REFINO.md). Sem teste em aparelho Android físico.

## Rodada 179 de 21/12/2026 — CagePulse MMA 3.62.0 (versionCode 209) — Luta 2D com corpo, luz e arena de transmissão

- **Corpo.** `assets/anatomy/sculpt.png` guarda o relevo dos músculos em toda a volta do corpo e o `Rig2D` grava em UV.y o quanto cada peça girou (`_turn_code`), então peito, costas, dorsal, coxa e panturrilha acompanham o giro. O shader ACTORS de `StageFX` ilumina esse relevo com refletor principal, teto e dois contraluzes, com sulcos, suor em ilhas e brilho seco ou molhado. A exposição devolve a pele ao tom cadastrado do atleta. Contorno mais fino e sem o halo claro do recorte. O mapa sai de `tools/bake_sculpt.py`.
- **Calção e equipe.** O tecido recebe a mesma luz, como cilindro com pregas. O rosto do árbitro ganhou luz de frente.
- **Arena.** `scripts/ui/fight2d/stands.gd` desenha a plateia com pessoas de `assets/arena/plateia.png` (oito pessoas em quatro poses, `tools/bake_crowd.py`), em mais fileiras, até o alto do ginásio. A torcida levanta nos aplausos e os celulares piscam. Vinheta mais leve, dobradiças menores no portão e filetes da lona sem serrilhado.
- **Luz dos lutadores no celular.** `mat_grade_2d.gdshader` media a posição pela tela inteira, enquanto os eixos dos atletas vêm em fração do palco. No celular, com o palco menor que a tela, o reforço de luz e nitidez caía fora dos corpos. Agora usa o retângulo do palco (`stage_aspect`) e alcança os dois. A plateia deixou de ser desfocada duas vezes e escurecida.
- **Clinch.** Empurrar na grade agora é feito em passos, com deslocamento limitado, sem o joelho raspando na lona. Vale também para os golpes no clinch e a separação.
- **Outras telas.** A ficha (`FighterStage`) e o editor de visual usam a mesma pele quando a luz de cinema está ligada.
- **Integração.** Feita sobre a 3.60.0, com o número reservado entre as frentes de 21/12. Quem juntar por último renumera. Não mexe em rosto, cabelo, tatuagem, retratos (`Portraits.VERSION`), simulação nem save.
- **Verificação.** 37 provas de movimento, contato, apoio, colisão, quedas, quadris, tecido, luz, arena e telas passaram. No mesmo teste de 180 quadros, em renderização por software, o quadro caiu de 93,7 para 87,2 ms no perfil Equilibrado e de 92,6 para 78,7 ms no Ultra, com 22% menos primitivas. Comparação lado a lado com a 3.60.0 em troca, clinch, chão e nocaute. Sem teste em aparelho Android físico.

## Rodada 178 de 21/12/2026 — CagePulse MMA 3.60.0 (versionCode 207) — Transmissão e ranking mundial

- **Rankings → Mundial.** `Rankings.worldwide` reúne profissionais ativos pelo peso ou peso por peso, separado por sexo. Soma mérito recente, sequência, atividade e títulos ao rating. Na lista geral desconta a mediana de cada peso. A classificação da liga e a fila do cinturão permanecem independentes.
- **História.** Até dois destaques por ano em `site.classics`, selecionados por desempenho, importância e desfecho. Inclui as Lutas do Ano disponíveis nos prêmios antigos. As eras usam os reinados do save, as trocas de titulares e as defesas. O perfil mostra a turma de entrada no Hall da Fama e abre Legado.
- **UFC.** A seleção automática e o relatório consideram sequência, inatividade, idade, nível de oposição, cartel, interrupções e retornos. A seletiva diferencia um nocaute rápido de uma decisão dividida. A presidência pode antecipar uma aposta elegível.
- **Arena.** A câmera 3D acompanha as posições animadas das cabeças, luvas e apoios. Nova escala, panorâmica, luz, sombra e contraste no 2D e 3D. Pivô de apoio corrigido sem mudar os limites do teste de golpes.
- **Retratos e edição.** Cache v92, ajuste de luz, enquadramento e redução de reflexos nos ombros. Abrir Gemini salva o PNG via MediaStore no Android 10+ ou solicita o local de gravação. O anexo continua manual. Geral e potencial têm controles próprios de 1, 5 e 10 pontos na ficha e no editor.
- **Verificação.** Comparação de 58 quadros 2D e 3D no Linux, teste de 240 pontos de câmera, 36.450 quadros de apoio, 71 verificações do editor e referência de 26 semanas. `spotlight_runner` verifica o ranking, perfil e histórico em 320×720 e 390×844. O Godot registra avisos de recursos ao encerrar a interface. Sem aparelho Android físico para validar a galeria e a troca de aplicativo.

## Rodada 177 de 21/12/2026 — CagePulse MMA 3.59.0 (versionCode 206) — Carreiras, cinturões e montagem de cards

- **Cinturões e perfil.** A linhagem da categoria mostra os últimos campeões e abre o histórico completo. A ficha separa as passagens como campeão e interino em cada divisão. `History.reign_duration` conta os dias a partir das semanas guardadas, até hoje para o campeão atual. Omite a duração sem data de término e mostra menos de uma semana para um reinado recém-iniciado.
- **Cards e busca.** A lupa abre a pesquisa mundial com filtros. O botão na capa abre o último save ou o catálogo inicial. Fotos levam à ficha nos cards, no confronto e no resultado. `MatchIdeas` aplica a preferência antes de cortar as sugestões. Equilíbrio pede chances entre 35% e 65%, Inéditas verifica o histórico e Sem lutar procura pelo menos 26 semanas de espera. O promotor pode procurar por nome em cada corner, ver a ocupação e filtrar por fase, ranking, idade, país da sede ou atletas seguidos. Penalidade para revanches sem justificativa e disparidade técnica em confronto de novato com veterano. Permanecem as verificações de elegibilidade da oferta.
- **Carreiras.** `Development`, `GenReal` e `Matchmaker` consideram experiência, atividade, derrotas e desgaste para treino, declínio, cartel gerado e intervalo de recuperação. `FormWatch` usa até sete amostras de geral em `vida.ovr26` e limita os perfis no Combate a dois por quatro semanas. Saves anteriores começam a medir ao avançar. Edição manual reinicia a referência. Destaques do mundo compara ligas, divisões, jovens, altas e quedas. O editor e a ficha ajustam geral e atributos em passos de 1, 5 ou 10, com revisão.
- **Arte.** Quatro capas novas em `campeoes.png`, mantendo as personalizadas. Em Foto, Retrato com Gemini salva PNG de um retrato disponível, inclusive procedural, copia o prompt e abre o site. O jogador anexa a imagem e escolhe o resultado na galeria. Não exporta silhueta nem envia dados automaticamente.
- **Verificação.** Referência da simulação de 26 semanas atualizada após a mudança intencional de ritmo e progressão. Portões de dez anos passaram nos dois papéis, sem ajuste nas réguas. Sonda de 12 semanas como presidente nesta máquina ficou em 1.045 ms por semana na 3.58 e 1.031 ms na 3.59, com outras tarefas simultâneas. `tools/spotlight_runner.gd` cobre fotos, exportação de PNG, filtros, editor, perfis e duração com telas de 320×720 e 390×844. Conferência de interface em Linux, sem aparelho Android físico ou upload ao Gemini.

## Rodada 176 de 21/12/2026 — CagePulse MMA 3.58.0 (versionCode 205) — Mercado UFC, rivalidades e noite de luta

**Mercado UFC** na presidência. Assinar já consulta os mesmos impedimentos da proposta. Podem voltar inclui ex-atletas identificados pelo histórico do UFC anterior à carreira e lendas que aceitam conversar. De saída? sinaliza proposta rival, despedida, sequência negativa sem proteção ou contrato no fim. O alerta não garante dispensa. Saíram mostra o último desligamento registrado por atleta. Promessas reais usa o catálogo do jogo e a estrela agrupa os atletas em Seguindo. O painel lê os contratos da carreira. Não acompanha transferências em tempo real.

**Rankings → categoria → Radar**. Sem lutar ordena o tempo desde a última luta conhecida em qualquer categoria. Só disponíveis exclui quem não pode ser escalado. Merecem chance exige disponibilidade, vitória recente e sequência ou vitória sobre ranqueado. Oponentes, interrupções, atividade e o título interino influenciam a ordem. As recomendações são sugestões de confronto.

**Cinturões**. O painel da presidência avisa o risco a partir de 53 semanas de inatividade sem luta marcada. A perda por inatividade continua depois de 60 semanas. A linhagem e a última vacância em `event_counters._vacated` guardam nome, semana e causa quando disponíveis. Carreiras antigas sem registro exibem a ausência da informação.

**Rivalidades → Séries** mostra o confronto direto e a próxima etapa. Duas vitórias sem derrota indicam nêmesis e três ou mais indicam freguesia. O arquivo real é conciliado por par e data, inclusive quando o mesmo evento tem nomes diferentes. Empates são separados e lutas anuladas ficam fora do placar.

**Simular** exibe os dois retratos, bandeiras, progresso do card e resultado no painel da noite. Fotos no card, nas listas do mercado, no Radar e nas séries consulta só os atletas selecionados após confirmação e preserva os retratos locais. Atletas reais sem foto continuam em silhueta. No menu há três capas ilustradas adicionais.

`tools/market_visual_runner.gd` usa uma carreira descartável para verificar filtros, propostas, carência, atletas seguidos, séries, vacância sem linhagem e retratos. Rodar com `XDG_DATA_HOME=$(mktemp -d /tmp/cage-test.XXXXXX)` e `godot --resolution 390x844 --script res://tools/design_shots.gd -- --runner=market_visual_runner --out=DIR`. As verificações gráficas usam renderização por software e ainda emitem avisos de recursos ao encerrar. Sem teste em Android físico.

## Rodada 175 de 21/12/2026 — CagePulse MMA 3.57.0 (versionCode 204) — Radar das divisões e arte de arena

**Rankings → categoria de peso → Radar** e **Organização → Divisões → categoria → Radar da divisão**. Em alta, Em baixa e Mais hype mostram até cinco profissionais ativos por lista. O filtro permite consultar o elenco da liga, o mundo todo ou quem está fora da liga. Sem divisão ativa na liga, a busca cobre o mundo. Tocar na linha abre a ficha. A escolha da visualização do elenco é preservada.

`scripts/systems/division_radar.gd` lê as cinco últimas lutas válidas em 104 semanas. Sem resultado e lutas em outros pesos identificados ficam de fora. Registros antigos sem peso usam a categoria atual. São necessárias pelo menos duas vitórias ou derrotas consecutivas e uma luta nas últimas 52 semanas para entrar nas séries. O placar individual de hype combina a curva de fama de bilheteria com fase e cinturão. Não altera fama, ranking, save nem simulação. A lista anterior ao jogo usa o arquivo sem calcular os cartéis dos adversários. `tools/division_radar_probe.gd` testa filtros, sequências, desempate esportivo, estrela em má fase e leitura sem consumo de sorteios.

`ArenaArt` usa nove cenários em três pranchas para menus, equipes, organização, talentos, atletas, confrontos e resultados. Campeões recebem a luz dourada do cinturão, ranqueados do top 15 a grade vermelha, outros profissionais a arena azul, amadores a academia e aposentados o túnel. As capas escolhidas pelo jogador e as silhuetas de atletas reais sem foto continuam disponíveis. `tools/visual_career_runner.gd` percorre o Radar, alterna liga e gênero, valida o tamanho da pontuação e registra as telas.

## Rodada 174 de 21/12/2026 — CagePulse MMA 3.56.0 (versionCode 203) — Histórico, noite de luta e presidência

Na Ficha, a última luta fica logo depois da forma e da condição, antes dos botões de edição. **Histórico completo** abre a Carreira com a lista expandida e a rolagem no início das lutas. A lista também é a primeira seção para quem escolhe a aba Carreira. A contraluz separa as silhuetas do fundo. A chamada do evento quebra linha ao lado da marca.

Os Fight Nights usam os sobrenomes da principal e os numerados conservam a edição. O número do reencontro desconsidera lutas sem resultado. A cidade identifica o Fight Night antes da definição da principal. `RealOrgs.title_of` mantém o nome interno para contadores e buscas. `Career.resolve` grava a chamada no campo opcional `bill` do histórico dos dois atletas, inclusive nas preliminares. O formato compacto já guarda campos extras. Em saves anteriores, `history_title` reconstrói a chamada quando ainda há luta e evento correspondentes e preserva o texto original se faltarem dados.

Na noite da organização, **Simular próxima**, **Antes da principal** e **Até o fim** ficam no card. A luta recém-concluída aparece uma vez, com resultado, método, cartões quando aplicáveis e mudanças de ranking. Detalhes abre as consequências e os números por round quando disponíveis. É possível parar entre lutas. A noite fica aberta para escolher e pagar os bônus.

No mundo real, quem comanda o UFC começa como Dana White e pode escolher **Eu mesmo** na criação ou em Organização. A escolha fica em `support.dana`. A transmissão e o resultado oficial identificam Bruce Buffer nos numerados e Joe Martinez nos Fight Nights. Nos numerados dos EUA, Joe Rogan aparece nos créditos de comentários e na análise estatística. São créditos de texto na simulação, sem imitação de voz ou imagem.

Na disputa de cinturão, inclusive interino, colegas podem negociar se houver mérito. Entram campeão, interino, primeiro colocado, segundo ou terceiro com pelo menos duas vitórias seguidas e atletas do top 15 com prioridade conquistada. Valem as demais regras da categoria, parentesco, descanso e revanche. A chance de recusa aumenta em especial com menos de oito semanas de preparo. Um adversário marcado deixa de servir de parceiro de treino. Lutas comuns, eliminatórias e preenchimento automático de vagas comuns mantêm a restrição.

O calendário reserva mais uma noite regional em cada semana ímpar. A turnê do mundo real evita repetir a organização na mesma semana. As semanas já criadas de um save permanecem intactas. Essa mudança altera a sequência simulada. A referência de 26 semanas passou de 626 para 629 lutas.

Os temas claro e escuro usam Oswald em títulos e controles, Anton em destaques e Barlow nos textos. A licença da nova fonte está em `assets/fonts/OFL-Oswald.txt`. O gerador dos temas é `tools/build_theme_runner.gd`.

Verificação em Godot 4.7.2 com capturas em 320 × 720, 390 × 844 e 1280 × 720. `visual_career_runner.gd` verifica contraste, acentos, navegação, troca de presidente, resultado no card e acesso ao histórico. A opção `--night` exige um diretório temporário vazio, conforme o exemplo no script. `night_sim_probe.gd` cobre interrupção, retomada, parada antes da principal e bônus. `circuito_349_test.gd` cobre nomes, datas, escala da transmissão e critérios de disputa. A impressão digital sequencial e a paralela coincidem. Saves de presidente 3.48 e empresário 2.1 avançaram quatro semanas e foram regravados sem falhas. Algumas sondas gráficas avisam sobre ObjectDB e CanvasItem ao sair. Sem teste em aparelho Android físico.

## Rodada 173 de 20/12/2026 — CagePulse MMA 3.55.0 (versionCode 202) — Carreira mais visual

Na presidência, o Início e a caixa de entrada mostram o dia, a cidade, as vagas preenchidas no card e o prazo para mudar a sede. As ações de completar e montar o card continuam na mensagem. O nome e a descrição completos ficam disponíveis para o leitor de tela. O Início dá acesso ao Mercado UFC e às Lendas nas carreiras habilitadas. Na tela do evento, Horários abre a programação e o fuso da transmissão.

Organização destaca prestígio, caixa, custos, reserva e contrato de TV. Os botões de ajuda explicam as regras. O placar do reality inclui os técnicos. As fichas de avaliação e as listas de atletas destacam bandeiras, cartel e resultados recentes. A proposta de retorno mostra a data de estreia, as luvas, a bolsa por luta e o saldo projetado antes da assinatura.

`scripts/ui/components/fight_metrics.gd` reúne os indicadores, a data e a barra de vagas. `nation_flag.gd` compartilha a prancha de bandeiras dos rankings. A contraluz em `BrandBackdrop` preserva as silhuetas pretas de atletas reais sem foto. As mudanças em `athlete_market_read.gd` são de texto. As regras de contratação, a simulação e o formato dos saves permanecem iguais.

Teste local com Godot 4.7.2 e perfil descartável. `tools/visual_career_runner.gd` cobre o Início, o atalho de Lendas, a ajuda de prestígio, a agenda, o mercado e o cancelamento da proposta. Conferência em 320 × 720, 390 × 844 e 1280 × 720, nos temas claro e escuro. O Godot ainda avisa sobre instâncias ObjectDB ao encerrar os testes. Sem teste em aparelho físico.

## Rodada 172 de 20/12/2026 — CagePulse MMA 3.54.0 (versionCode 201) — Conversas com lendas

Na presidência do UFC, Buscar talentos → Mercado UFC → Lendas reúne os nomes disponíveis para conversar. O filtro de peso também encontra quem já conquistou o cinturão da categoria imediatamente acima. A ficha mostra a ação antes de Editar atleta ou explica o impedimento. A conversa oferece despedida ou duas lutas, permite rever a proposta e mostra a data da estreia, a bolsa mínima, o bônus e o saldo projetado. Quem está de volta mantém a foto ou a silhueta.

As condições de `scripts/systems/legend_return.gd` são regras da simulação. Há uma janela de 12 semanas a 5 anos da aposentadoria, até 43 anos nos meio-pesados e pesados e 41 nas demais categorias. Desgaste, inatividade e sequência recente pesam na aceitação e no prazo de preparação. Aposentadorias definitivas e memoriais ficam de fora. Só a confirmação valida de novo e altera a carreira. O cartel fica intacto e a assinatura não dá cinturão nem reserva vaga no ranking.

`promo` guarda a duração original, o piso da bolsa e a última quantidade de lutas avisada. A caixa de entrada aponta para a ficha quando reabre a janela de marcação. Na última luta o atleta para de novo, salvo proteção por título ou disputa prometida, ou possibilidade de renovação após duas vitórias até os 40 anos. O acordo não requer mudança no formato do save.

Verificação com `tools/legend_return_probe.gd` e `tools/legend_return_runner.gd` (Godot 4.7.2, diretório de dados descartável e argumento `--assinar` para a confirmação). Fluxo visual em 390 × 844 e 1280 × 720. Portões de dez anos aprovados nos dois papéis. O Godot avisa sobre instâncias ObjectDB ao fechar os testes gráficos. Sem teste em celular físico.

## Rodada 171 de 20/12/2026 — CagePulse MMA 3.53.0 (versionCode 200) — Rankings de TV e saídas do UFC

No UFC, a aba TV de Rankings usa a publicação da carreira. Na categoria, o campeão e os quinze primeiros ficam ao lado do destaque da rodada. A melhor entrada tem preferência, seguida pela maior subida e pelo campeão. A consulta completa permanece em Lista e Cards. No peso por peso, o líder ocupa uma faixa própria e as duas colunas seguintes mostram o restante da lista mensal. A pontuação continua em Ver pontos. O modo de escolha de adversário preserva a lista antiga.

O quadro está em `scripts/ui/components/ufc_rank_board.gd`. Usa Anton nos pesos, Sternbach no título do peso por peso, chevrons desenhados, marca d’água de octógono e bandeiras 3:2 de 218 nações em `assets/ui/ranking/bandeiras.png` (country-flag-icons 1.6.20, licença MIT na mesma pasta, 16 colunas de 104 × 72 com margem de 4 px). Atletas gerados usam a pose de braços baixos do estúdio. Na busca individual, quando a própria ficha do UFC fornece uma foto em pé transparente além do rosto, o jogo guarda o recorte longo em `.pose.webp` no aparelho. Mantém os retratos já salvos e as silhuetas pretas para atletas reais sem foto. Sem fotos de atletas no repositório.

Em `Promotions` a revisão do contrato na organização de topo distingue dispensa antecipada e não renovação. Examina até quatro resultados dos últimos dois anos na passagem atual. Considera força da oposição, decisões divididas, substituições tardias, falhas na balança, derrotas contundentes, ranking e histórico de cinturão. A fase recente aparece em Fim de contrato. Os prazos das novas propostas são de duas, quatro ou seis lutas. Os pesos são critérios de simulação. A revisão usa a semente da carreira, o atleta e a semana, sem consumir o sorteio das lutas. A alteração afeta a trajetória do mundo, inclusive na carreira de empresário. A referência de 26 semanas passou a d64170cb48bd9cf2, com 626 lutas em execução sequencial e paralela. Não há migração de save.

Testes locais no Godot 4.7.2 para Linux. Conferidos scripts, contratos, talentos, fotos locais, ranking por categoria e peso por peso, eventos e simulações de dez anos como empresário e presidente. O servidor do UFC devolveu HTTP 403 no ambiente. A gravação, leitura e remoção da pose foram testadas com imagens locais. Os testes gráficos podem avisar sobre instâncias ObjectDB ao encerrar. Sem teste em celular físico.

## Rodada 170 de 20/12/2026 — CagePulse MMA 3.52.0 (versionCode 199) — Silhueta, recorte e luz da ficha

Atletas reais sem foto usam uma silhueta preta compartilhada pela ficha, listas, diretório e cartazes nos dois estilos. O caminho do arquivo permanece observado para a primeira foto aparecer sem reabrir a tela. Uma falha de leitura na fila de fotos também devolve a silhueta. A identificação inclui lendas reais e separa homônimos de outras ligas do mundo espelho. O ensaio de três poses fica indisponível para atletas reais sem foto. A mudança é de apresentação dos retratos e preserva a simulação, os bonecos de luta e o save.

A ficha passou a usar o busto com zoom e a placa sobre o ombro dos campeões. O botão “3 poses” saiu do cartaz e fica junto a “Editar atleta”. Os gerados nos modos Realista e 2D usam a luz frontal de estúdio de `assets/portrait/luz_estudio.gdshaderinc` e escalas próprias para alinhar olhos e queixo. A referência é a proporção do retrato no cartaz enviado pelo dono. Fotos salvas mantêm o recorte pessoal. Cache de retrato v91. A calibração do scanner não usa o modo de estúdio alterado nesta rodada.

Testes locais no Godot 4.7.2 para Linux. Conferidos os scripts, o padrão de recorte, as fotos reais, o ensaio sem vídeo e a ficha a 390 × 844 com exportação de PNG. A galeria `headshots_runner` compara os dois estilos e confere a silhueta, a chegada da primeira foto, a falha de leitura e a exclusão. O teste gráfico da ficha emite aviso de instâncias ObjectDB ao encerrar. Sem teste em celular físico.

## Rodada 169 de 20/12/2026 — CagePulse MMA 3.51.0 (versionCode 198) — Corpos do estúdio Realista

O pedido foi ampliar a variedade dos corpos mantendo o estilo das quatro pranchas anteriores. Entraram quatro pranchas transparentes novas em `assets/portrait/poses/`, cada uma com versões masculina e feminina, sem e com cinturão. Há uma guarda mais larga, uma base esguia de braços baixos, uma de braços cruzados com mais volume abdominal e outra de camisa de compressão. O shader separa as poses junto ao cotovelo e protege a camisa da aplicação de tatuagens no tronco.

Em `studio_pose.gd`, a semente visual seleciona um dos 1.296 perfis de ombros, cintura, comprimento do tronco e braços, cada medida com seis níveis. As proporções são relativas ao porte já definido pelo atleta. A seleção da prancha considera o peso e só carrega a textura escolhida. O corpo realista de atletas existentes pode mudar ao atualizar. Preservados o desenho 2D, o arquivo de carreira, as fotos pessoais e a simulação.

O gerador `tools/body_catalog_runner.gd` confere as medidas e exporta uma série de 1.296 WebP com índice CSV, com porte e pigmentação variáveis ou fixos. Instruções em `assets/portrait/poses/FONTES.md`. Os catálogos ficam fora do jogo.

Verificação local com Godot 4.7.2 no Linux. 815 scripts sem erro. O teste do estúdio passou nas 1.228 verificações sem vídeo e nas 1.489 com OpenGL. O processo gráfico avisou sobre seis instâncias ObjectDB ao encerrar. Conferidas as galerias e a separação das poses na segunda base de braços cruzados. Sem teste em celular físico.

## Rodada 168 de 20/12/2026 — CagePulse MMA 3.50.0 (versionCode 197) — Corpo no mesmo estilo do rosto e virada de semana sem fechar

Pedido do dono (19/12, 22:55): juntar a 3.49 na main (já feito no PR #247), otimizar, corrigir bugs e fechamentos, melhorar a experiência e mandar o APK; retratos com "o corpo 2D com a cabeça 2D e o realista com o corpo realista, simples, mas muito mais corpos, com máximo de realismo". Branch `claude/project-thread-t6odfj`, sobre a main 71a6f41.

- **Rosto e corpo no mesmo estilo** (`StudioPose`): até a 3.49 o modo 2D punha a cabeça desenhada sobre o corpo fotográfico das pranchas (`poses/*.png`) no meio corpo e no cinturão. Agora, quando a cabeça é desenhada (`_values.drawn`: preferência 2D, ou visual personalizado no Realista), as três poses usam o corpo inteiro desenhado do jogo (`BodyView`, o mesmo da pesagem) recortado no peito, no calção ou na coxa (`DRAWN_CROP`), com o cinturão afivelado na cintura (`BodyView.belt`). Cada atleta tem o próprio corpo (altura, peso, músculo, gordura, trapézio, tatuagens e uniforme da ficha), então o 2D deixou de repetir quatro troncos. A cabeça é montada em outra thread (`live = false`); o PNG (`_capture_drawn`) monta na hora. No Realista com cabeça do estúdio nada mudou: rosto e tronco fotográficos.
- **Corpos realistas**: continuam as quatro pranchas de `assets/portrait/poses/` (com espelho, oito bases por sexo e pose). Mais corpos fotográficos pedem pranchas novas geradas por imagem, no mesmo enquadramento e na mesma pose das atuais; esta sessão não tem gerador de imagens. O shader tem máscaras à mão por prancha (luvas, cinturão, braços cruzados), então prancha nova com pose nova precisa de máscara nova; variação de uma pose que já existe pode reaproveitar as máscaras daquela prancha.
- **Fechamento ao virar a semana** (`Career._run_week_fights`): o CI da 3.49 registrou sinal 11 nas lutas simultâneas. A máquina do GDScript grava o tipo e a função de cada conta sem tipo na primeira vez que ela roda; outra thread pode ler o tipo já gravado com a função ainda vazia. As primeiras 60 lutas de cada sessão (`WARM_FIGHTS`) correm uma depois da outra na thread da semana e esquentam o motor; depois volta o paralelo. O resultado é o mesmo (impressão digital igual nos dois jeitos).
- **Ferramentas**: `monkey_runner` ganhou `--papel=atleta` (carreira individual) e `--2d`, e mostra a memória a cada 250 toques; `tools/leak_runner.gd` (novo) repete o mesmo passeio e mostra memória, objetos e nós órfãos por volta (`--orfaos` lista os órfãos).
- **Medido aqui** (Linux, sem tela): macaco sem erro de script no presidente (3.080 toques), empresário (2.303) e atleta (1.035). Em voltas repetidas a memória fica parada (641 MB no presidente do Mundo real, 1 VBoxContainer vazio órfão por volta, ainda sem dono). O maior consumo fixo segue sendo a compilação dos 813 scripts: o pico passa de 600 MB ao abrir (os quatro maiores, `fight_stage_2d`, `rig2d`, `portrait_view` e `face_gen`, somam 2,1 MB de código) e assenta em ~350 MB de heap; o mundo real do presidente ocupa ~140 MB e os dados em JSON lidos ~50 MB (o `scout.json` sozinho vira 40 MB quando o Scout ou o arquivo de lutas abre). Não mexi nisso nesta rodada.
- **Memória do 2D**: `NFICHAS=40 ESTILO=2d` no `memoria_fichas_runner` (opção nova). O corpo desenhado na ficha monta a cabeça grande no cache de comandos do `PortraitView` (cerca de 1 MB por camada contra 0,5 MB das miniaturas): 40 fichas diferentes chegam a 804 MB estáticos contra 680 MB na 3.49, até o teto de camadas (240 no PC, 60 no celular); em troca as texturas de retrato caem de 224 para 162 MB, porque o 2D não pede mais a foto de estúdio. A mesma ficha aberta 12 vezes não cresce.
- Não testado em aparelho Android.

## Rodada 167 de 19 e 20/12/2026 — CagePulse MMA 3.49.0 (versionCode 196)

- **PC e celular.** A edição [Windows x64](WINDOWS.md) tem menu próprio, mouse, atalhos, escala da interface, janela e limite de quadros. A edição de celular mantém a navegação por toque. As [capas](../assets/ui/menu/FONTES.md) usam fotografias reais com filtros e oferecem substituição local.
- **Transmissão.** Luta, replay e noite do presidente compartilham as poses, a distância e o resultado. `DuelSpace` e `CombatMotion` tratam a movimentação. `FightView3D` monta a arena, a equipe da transmissão, a câmera e os efeitos. A opção de lesões controla as marcas. `FightQuality` separa os orçamentos de resolução de PC e celular. Só o perfil automático adapta a resolução à cadência. Alto e Ultra aumentam os detalhes quando o equipamento comporta.
- **Atletas e editor.** A prévia tem quatro ângulos ou enquadramentos e ajuste de medidas pela frente e pelo perfil. As referências do usuário ficam no aparelho. Os retratos procedurais dos personagens combinam 126 bases de estúdio em 14 pranchas. A cabeça ocupa cerca de 44% da altura da foto quadrada. O porte, as clavículas, os braços e o pescoço variam com a anatomia da ficha. A luz lateral, as tatuagens e o recorte do top acompanham o novo enquadramento. O editor distingue a ficha ativa do histórico e avisa ao sair com mudanças pendentes.
- **Compatibilidade.** A verificação do save 1.87 de empresário registrou um sinal 11 na recuperação de contato durante o avanço paralelo. A leitura e mais três avanços locais de quatro semanas passaram. A rotina passou a usar operações tipadas para diminuir o risco na primeira execução concorrente. A causa nativa ainda não foi confirmada.
- **Carreira.** O Assistente e a ficha cruzam agenda, saúde, preparação, rivais, metas e contrato. Os [eventos e rankings](EVENTOS_349.md) acompanham a carreira. Ao criar um jogo, veja as [organizações e cinturões](ELENCOS_349.md) e o [mundo fictício espelhado](MUNDO_ESPELHO.md). O [arquivo de lutas](ARQUIVO_MMA.md) tem histórico navegável e atletas para seguir. As fontes podem divergir e há cartéis parciais.
- **Opções e visual.** [Interface](INTERFACE.md) registra as referências e a conferência no PC e no celular. Em Retratos o jogador escolhe Realista ou 2D tocando no exemplo ou no botão. Fotos locais permanecem no aparelho. A galeria mostra rosto, meio corpo e pose com cinturão, com exportação de PNG. O [estúdio](../assets/portrait/studio/FONTES.md) conserva a identidade entre enquadramentos. O cache 90 corrige a mistura de rosto 2D e tronco realista na ficha sem foto de atletas do elenco real. A opção 2D simplifica o relevo da pele nas três poses. A foto salva continua prioritária na ficha em Realista. Cabelos, barba, tronco e postura receberam ajustes em desenho, pesagem e perfil.
- **Papel de atleta.** A [carreira individual](MODO_ATLETA.md) tem escolha de lutador, adversários acompanhados, negociação de bolsas, agenda de seis semanas, patrocínio, aulas e preparação. A [carreira de boxe](BOXE.md) mantém seu próprio arquivo.
- **Mundo.** A seleção de mundo vale para o Editor e novas carreiras. Consulte as [academias](ACADEMIAS.md) e os [pacotes](MODS.md). A edição pessoal inclui ambos os mundos. O pacote de dados pode ser instalado pelo jogo ou de um arquivo local. Licenças comerciais e distribuição em lojas continuam pendentes.
- **Luta.** As [arenas](ARENAS.md) são compartilhadas pelas duas transmissões, com arquitetura e porte por sede. A reação do público acompanha a repetição. Nas carreiras expandidas, o motor reconhece ataques insistentes, risco de queda e cansaço em sequências. O modo clássico conservou a referência de 26 semanas. Compare 1.200 pares com `godot --headless --script res://tools/fight_adjustments_probe.gd -- --n=1200`.
- **Movimento.** O pé de apoio, a rotação do quadril e o retorno da mão livre acompanham socos e chutes. A guarda se ajusta quando o rival insiste no mesmo alvo e relaxa quando ele dá espaço. O movimento da mão da frente depende do alcance e das bases. As seis esquivas protegem o queixo em ambas as câmeras. As roupas e mechas recebem a aceleração de cada troca e voltam ao repouso. As entradas, apresentação, placas entre os rounds, córner, anúncio e entrega do cinturão são conferidos com `tools/ceremony_runner.gd`. Os nomes nos créditos são separados dos personagens originais em cena.
- **Marcas e expressão.** O rosto 3D acompanha o rival com os olhos. As pálpebras reagem ao impacto e a boca ao esforço. Suor, cortes e contusões evoluem nas duas vistas. Compare o replay, o estado original e as opções de lesão com `tools/damage_sheet.gd`. O argumento `--corpo` inclui peito, costela e perna.
- **Identidade.** A [geração de MMA](GERACAO_MMA.md) liga as medidas, a composição corporal e a formação ao repertório. A ficha, o perfil de luta, a pesagem e o estúdio compartilham desenhos de tatuagem e padrões de uniforme. `tools/generated_cast_runner.gd` coloca os quatro visuais lado a lado. Em `tools/ci_transmission.sh` há testes sem vídeo de contato, plateia, animações, identidade e interface.
- **Fisionomias.** A reserva por carreira distingue os recortes de contorno, olhos, nariz e boca dos estreantes. O mesmo atleta mantém a combinação nas três poses e ao envelhecer. Em `tools/portrait_cast_probe.gd -- --mundos`, 2.580 fichas do espelho receberam combinações distintas. Há um ensaio gráfico de anatomia em `tools/studio_identity_runner.gd`.
- **[Uniformes do UFC](INDUMENTARIA_UFC.md).** Os 685 ativos têm conjuntos. Em 452 a cor segue a foto, em 30 uma coleção própria e nos demais uma alternativa. Há 28 cortes identificados e 657 adaptados. A tabela integra o pacote Mundo Real. Rode `tools/ufc_fightwear_probe.gd` para validar o elenco ou use `tools/design_shots.gd -- --runner=fightwear_sheet_runner --out=/tmp/uniformes` com vídeo para ver 24 peças.
- **Saves e testes.** A versão preserva carreiras em curso e compacta o histórico com os dados de mérito. Há uma amostra de 26 semanas de 3.48.0 em `tests/saves`. Empresário e presidente passaram a simulação de dez anos. Compare as três transmissões com `tools/design_shots.gd -- --runner=octagon_live_runner`. Para verificar a importação de capas, use `tools/cover_library_test.gd` com pasta de dados vazia. Testes gráficos locais em Linux com Xvfb e Mesa, Windows via Wine. Android sem ensaio em celular físico.

## Rodada 166 de 19/12/2026 — CagePulse MMA 3.48.0 (versionCode 194) — Editor do Mundo Real refeito, livro de recordes e histórico pela internet

Pedidos do dono (19/12, Eduardo): melhorar o Editor do Mundo Real ("editor do jogo mesmo", no jeito do PES e do criador de elencos do NBA 2K, para celular), aba de recordes na carreira com base na vida real e mutável no save, os ~2 mil atletas corretos dentro da carreira, refinar quem não tem histórico, botão que busca na internet (ESPN e outros sites) e edição de atletas mais fácil na carreira. Branch `claude/cagepulse-recordes-editor`, sobre a main 7b54f14 (QA195).

- **Livro de recordes** (`RecordBook`, `data/world/recordes_ufc.json`): 9 recordes do livro oficial do UFC (statleaders.ufc.com, "Last Update 12/13/2026") e 3 da Wikipedia (defesas seguidas, nocaute e finalização mais rápidos; defesas e finalização marcadas "a conferir" porque a tabela não tem data). Valor = base do livro (ou lutas de verdade no UFC de quem não está na lista, sem passar do último) + lutas no UFC dentro do jogo (`history` com `tier` 2). Bônus e defesas seguidas ficam em `GameWorld.records` ("recs" no save; `career.gd` marca `defense` no histórico). `RecordBook.after_week` dá a notícia de quebra, ampliação e empate. Legado › Recordes usa o livro no Mundo real (filtro Na ativa, quebras da carreira); mundo inventado segue com `Legacy.records`. Save antigo abre sem o livro e ganha na primeira noite do UFC. Teste: `tools/recordes_test.gd`.
- **Elenco regional inteiro** na carreira (`RealWorld.REGIONAL_EXTRA` 999): de 1.368 para 1.810 dos 1.856 vínculos do editor (`tools/elenco_real_probe.gd`). Mundo real com ~2.225 atletas; carreira nova leva ~18 s aqui. Saves já começados não ganham os novos nomes.
- **Editor do Mundo Real** (`world_editor_screen.gd`): início com busca, ferramentas e organizações em ladrilhos; elenco de cada organização no criador de elenco; ficha com abas Resumo, Atributos, Lutas e Editar. O mundo do editor (`WorldEditorBase`, semente 2026) é uma carreira nova montada numa thread, só na memória, solta ao começar ou abrir carreira. A edição usa o Editor de carreira em modo `base` (perfil, estilo, atributos, aparência) e grava em `user://editor_mundo_real_v1.json` (campo `edit` e `look`, só campos esportivos e de identidade, sem dinheiro); `WorldEditorIndex.apply_edits` aplica em toda carreira nova do Mundo real (`WorldGenerator.generate`). `career_fighter` agora acha PFL, ONE e regionais (antes só UFC e arquivo). Teste: `tools/editor_mundo_real_test.gd`.
- **Criador de elenco** (`RosterCreator`): atleta em destaque (retrato, nota geral em anel, medidas, estilo, pontos fortes, Ver ficha/Edição rápida) e tabela `DataTable` que ordena (KG, idade, geral destacada, letras por grupo ou por atributo). No editor e no Editor de carreira (aba Atletas).
- **Carreira**: "Editar atleta" vem primeiro e em destaque na ficha; a revisão do Editor de carreira tem "Usar também nas carreiras novas do Mundo real".
- **Histórico pela internet** (`FightHistoryWeb`, `history_fetch_job.gd`): ESPN (página de histórico, `__espnfitt__`, mesmo formato do `tools/lutas_ligas.py`), Sherdog (tabela "Fight History - Pro") e Wikipedia (tabela {{MMA record}}), nessa ordem. Confere com o cartel (recusa homônimo e lista parcial de outro país), grava em `user://lutas_internet.json`, `RealBouts.league_item` lê junto e `refine` aplica na carreira aberta (lutas, cartel, repertório; medidas e apelido só onde faltam). Botões: Lutas › "Buscar na internet" e Editor › "Refinar pela internet" (todos sem histórico, um a um, com Parar). As leituras foram testadas com amostras em `tests/web/` (`tools/historico_web_test.gd`); esta sessão não alcança ESPN, Sherdog nem Wikipedia, então o formato real das páginas não foi conferido aqui.
- Livro de recordes também sem carreira (tela `records`, pelo editor).
- Verificado aqui: check_scripts 687 sem erro; recordes_test, editor_mundo_real_test, historico_web_test, real_world_test (8 semanas), world_sim presidente 26 semanas, world_fingerprint igual (`6158a242c1f8adfa`) e monkey_runner (1.553 toques) sem erro. Capturas antes e depois em `/mnt/project-files/cagepulse-3.48/` (`tools/recordes_shots_runner.gd`). Não testado em aparelho Android.

## Rodada 165 de 19/12/2026 — CagePulse MMA 3.47.0 (versionCode 193) — Luta 2D com profundidade e movimentação

Pedido do dono (19/12): "deixar o 2d atual mais tridimensional e arrumar definitivamente a animação de movimentação dos lutadores"; depois "adiciona tbm a questão do Poatan no jogo tá no meio-pesado e na vida real tá no pesado". Mesma branch da 3.45/3.46. O motor da luta não mudou (só o palco).

- **Diagnóstico** (`tools/gait_probe.gd`, novo, no CI como "passos"): lutas do motor em pé no palco, 4 confrontos × sementes. Na 3.46 a dupla quase não saía do meio (centro andando 0,11 U/s, o motor deixa `space` perto de 0), o passo de medir distância mal tirava o pé do lugar e o quadril passava por cima dos dois pés parados até 0,42 U antes de um pé sair. Pé plantado não escorregava (0,02%).
- **Passeio pelo octógono** (`FightStage2D._advance_roam`, `_roam`): trechos de 1,6 a 3,6 s; quem pressiona (`mover`) leva o outro alguns passos para trás, às vezes o outro devolve ou a dupla volta ao meio; no limite (`ARENA - 7,2`) sai pela lateral. Sem sorteio do palco (`_hash01`). Some quando o motor já está perto da grade (`space` 0,3–0,7). Centro: 0,11 → 0,44 U/s.
- **Passos**: amplitude do `_footwork_offset` ×1,55; com a base andando o pé sai a 0,2 U (`Rig2D.walk_ahead`, só na movimentação livre); o passo fica congelado quando o lance começa (`_fw_hold`). Passos/s 3,0 → 3,9.
- **Chute alto**: a passada do apoio termina sob a bacia de onde ela está (`_step_into_kick`) e o chute de troca mede pela base da guarda, não pelo pé no meio do ajuste. Sem isso o `strike_motion_probe` reprovava 4 chutes altos (até 1,28 U do rosto).
- **Profundidade**: base com largura no eixo da câmera (`Rig2D.STANCE_Z` 0,46: pé de perto mais perto da lente); poça de sombra das luzes do teto entre os apoios (`_shadow`); contorno em volta do outro 1,3× mais largo (`_track_space`, `inset` até 0,75).
- **Árbitro**: só troca de lado quando a grade tira o espaço dele (antes a cada 2,4 U do centro, atravessando os dois).
- **Alex Pereira**: o painel de abertura (`ufc_rankings.json`, `categorias`) ainda o listava em 4º no M93 e o `_opening_categories` põe cada um na categoria do painel. Saiu do M93 e entrou em 3º no M120 (acima de Pavlovich, que ele venceu em 12/12; Rakic saiu do 15º do M120 e Bukauskas entrou no 15º do M93, como no painel do `meta`). Vale para carreiras novas; saves antigos mantêm o que já estava.
- Vídeo antes e depois: `/mnt/project-files/noite-de-luta/imagens/3.47.0/luta-antes-depois.mp4`.
- Verificado aqui: `check_scripts`, `feet_scan`, `footwork`, `movement`, `style_motion`, `sole_contact`, `collision`, `pelvis`, `strike_motion`, `strike_reach`, `limb`, `impact`, `fight_study`, `fight_response`, `octagon`, `grooming`, `cloth_motion`, `ragdoll`, `muscle`, `fight_soak --n=60` e `gait_probe` sem falha. Não testado em celular.

## Rodada 164 de 19/12/2026 — CagePulse MMA 3.46.0 (versionCode 192) — Fotos mais rápidas, em segundo plano, Google e sem fundo

Pedido do dono (19/12): download de retratos bem mais rápido, mais fontes, buscar com um clique no Google, já remover o fundo, e baixar em segundo plano ("se abre outra janela ele não baixa"). Mesma branch da 3.45.0.

- **Fila em threads** (`RealPhotoFetcher`): 6 threads próprias com a consulta síncrona (`real_photo_request.gd`, `sync`, `_bytes_sync` com HTTPClient, mesmos limites e redirecionamentos revalidados). Antes eram 4 HTTPRequest presos ao laço do Godot: com o app em segundo plano o laço para e a fila parava. O tratamento da foto (rosto, padrão, fundo, gravação) saiu da thread principal. `RealPhotos._changed` volta para a principal por `call_deferred`; `changed_since` e `_versions` passam pela `_img_lock`; `RealPhotos.warm_for_threads` carrega as tabelas preguiçosas antes das threads. A fila tenta antes os endereços diretos já conhecidos de todas as fontes (`_plan`, `direct`) e só depois abre páginas.
- **Rosto 3x mais rápido**: `PortraitStandard.measure` procura primeiro só janelas grandes (`FaceFinder.find(probe, 0.2)`, depois 0.1). Foto de 512 px: 1,8 s → 0,6 s aqui.
- **Fontes novas**: Wikidata (P18 do item com descrição de lutador, entra na busca "wiki" quando o verbete em inglês traz menos de 2 fotos) e "Web" (Bing Imagens com filtro de retrato, `Catalog.bing`; só resultado com o sobrenome no título ou na página e, na fila, só com rosto de frente achado; fica por último e fora da modelagem). `Catalog.allowed_web`: https, sem porta e sem endereço da rede local.
- **Google com um toque** (Fotos online): "Buscar no Google" abre o Google Imagens com o nome; o jogador segura a foto e copia o endereço; ao voltar ao jogo a foto copiada abre sozinha (`NOTIFICATION_APPLICATION_FOCUS_IN`), ou por "Colar link da foto". Aceita link direto, `imgres?imgurl=` e miniatura em base64 (`Catalog.clip_url`).
- **Fundo removido** (`BackgroundCut`, novo): GrabCut simplificado numa cópia de 128 px a partir do rosto (histogramas de cor de pessoa e fundo, régua de busto, 4 rodadas, só a mancha do rosto, buracos fechados, borda esfumada). Desiste se a área não parecer pessoa ou cortar o rosto. Entra no `PortraitStandard._apply` (download) e no recorte à mão da galeria. Opções › Mundo real › "Tirar o fundo das fotos" (`AppSettings.photo_cutout`, ligado). Fotos já salvas não mudam: baixe de novo para recortar.
- Testes novos: `tools/photo_sources_test.gd` (no CI, "fontes-fotos": busca da web, Wikidata, endereços proibidos, link do Google e recorte numa figura desenhada). Sem internet aqui: a fila foi conferida sem rede (cancelar para em ~0,2 s, sair com a fila rodando encerra as threads), mas as fontes novas e a velocidade real não foram medidas online.

## Rodada 163 de 19/12/2026 — CagePulse MMA 3.45.0 (versionCode 191) — Fechamentos no celular, memória e voltar

Pedido do dono (19/12): otimizar, corrigir bugs e fechamentos e melhorar a experiência, e mandar o APK. Branch `claude/project-thread-ntgl42`, sobre a main com a 3.44.0 e o QA194 (PR #240).

- **Fechamento achado e corrigido**: `RealPhotos.image_at` roda nas até três threads do `Portraits` e mexia sem trava nos caches estáticos `_shown`, `_shown_order`, `_master` e `_master_order` (e gravava o mesmo arquivo de foto ao mesmo tempo); a thread principal ainda limpava esses caches a cada foto baixada (`_changed`). Só acontece com fotos reais no aparelho, por isso nenhum teste via. Agora tudo passa por `_img_lock`. `tools/photo_lock_probe.gd` (no CI, passo "trava-fotos") reproduz: sem a trava caiu com signal 11 em 2 de 3 execuções; com a trava, 4 de 4 limpas.
- **Virada da semana em outra thread** (`GameManager.advance_week_async`, só fora do headless): as telas continuavam rodando `_process`, timers e tweens e liam o mundo enquanto a outra thread mexia nele (lista que monta aos poucos, academia animada, palcos). `UIManager.hold_screens` desliga o processamento do `SafeArea` (telas e barras) durante a conta; o aviso fica no `ModalHost` e continua girando. O voltar do Android também é ignorado nesse meio tempo (`handle_back`), porque trocava de tela no meio da conta.
- **Memória**: cada camada do cache de comandos do `PortraitView` pesa ~0,5 MB (`tools/memoria_fichas_runner.gd`: 80 fichas = 399 camadas = 186 MB). Celular 240 → 60 camadas (`main.gd`, `MOBILE_PORTRAIT_LAYERS`), PC 720 → 240 (`CMD_CACHE_MAX`). Texturas de retrato no celular 80 → 48 MB (`Portraits.budget`). O aviso de pouca memória do sistema também solta as fotos decodificadas (`RealPhotos.trim_images`). A mesma ficha aberta 12 vezes não cresce (sem vazamento); o que cresce por ficha nova são esses caches, agora com teto menor.
- Medido aqui (Linux, sem tela): os scripts compilados ocupam ~300 MB e o aquecimento das telas passa de ~690 MB no pico; é o maior consumo fixo do jogo e não mexi. Uma carreira do Mundo real tem 1.783 atletas, save de 7 MB e a semana leva ~1,2 s (metade nas lutas).
- **Voltar no menu principal** fechava o jogo na hora (parecia queda). Agora o primeiro voltar mostra "Volte de novo para sair do jogo." e só o segundo, em até 2 s, sai.
- Ferramentas novas: `tools/monkey_runner.gd` (toca em todos os botões das cinco áreas e em até 25 de cada tela aberta; `--papel=empresario`) e `tools/memoria_fichas_runner.gd`. Rodadas: presidente 2.944 toques e empresário 2.513, nenhum SCRIPT ERROR.
- Testes: check_scripts 670 sem erro, world_sim 52 semanas nos dois papéis, real_world_test, real_photos_test, real_photo_gallery_test, portrait_standard_test, tap_count_runner (12 toques, 0 falhas) e world_fingerprint igual à referência (`6158a242c1f8adfa`). Não testado em aparelho Android: a causa do fechamento no celular do dono é provável, não confirmada.

## Rodada 162 de 18/12/2026 — CagePulse MMA 3.44.0 (versionCode 190) — Noite branca, setas de ranking e menus mais limpos

- Pedido do dono (18/12): a noite do presidente ("night") saiu de `UIManager.DARK_SCREENS` e segue a Aparência (branca no modo claro).
- Sem clique para "consequências" e "luta acompanhada": `Cycle.featured` não mostra o confronto acompanhado antes da luta; depois da luta mostra o resultado e `Cycle.impact_rows` (quem subiu ou caiu no ranking, "#X → #Y" e a seta) e o próximo na fila do cinturão. A noite, o card do evento e a tela de evento trocaram o botão "Ver consequências" pelo mesmo bloco. O toque na linha ainda abre a folha completa.
- Setas de ranking: `AthleteKit.bout_shift` e `bout_move_tag` (triângulo verde com quanto subiu, vermelho com quanto caiu, "=", "Campeão", "Defendeu o cinturão", "Perdeu o cinturão"). Usa a posição antes da luta (`ra`/`rb`) e a de depois (`ra2`/`rb2`, ou o ranking ao vivo enquanto a semana não fecha), na lista inteira, não só no top 15. Aparece em `OrgKit.bout_row` com resultado.
- Selo "Hoje": `UIKit.live_tag` (bloco vermelho chapado, canto reto, letra branca condensada) no cartaz da noite e nos Inícios, no lugar da pílula tingida.
- Ficha: o octógono "GERAL" e as barras em segmentos coloridos saíram. `_ratings` mostra o número geral grande com o traço vermelho curto e três linhas (Em pé, Agarrada, Físico) com valor e barra fina de 4 px. `OvrBadge` ficou sem uso.
- Espaço em branco no "Como luta" (não reproduzido aqui, em 390 e 1080x2340): a causa provável é o `UIKit.fit_width` encolher a tela de novo e de novo quando o que está largo não é texto, cortando as etiquetas e quebrando o botão "Todos os atributos" em uma letra por linha. Agora para depois de três cortes que não diminuem a largura e o botão quebrado ocupa a largura da coluna.
- Menus (pedido do dono: refinados, bonitos e no padrão do ufc.com, sem cara de IA): cartões retos com filete de 1 px e sem sombra (o chanfro da 3.35 saiu de Card, CardHighlight, InkBand, faixa preta, data, cinturões e InkButton escuro); destaque é o filete vermelho de 3 px em cima, não a régua grossa à esquerda; título de seção com filete fino e traço vermelho curto embaixo (a marca inclinada saiu, também nos Cinturões); ícones das linhas soltos na cor do texto, sem ladrilho cinza; pendências da caixa de entrada em cartão liso; "Simular" de cada luta da noite em preto, o vermelho fica só no botão do rodapé. Tema regerado (`tools/build_theme.gd`).
- Capturas: `tools/todos_menus_runner.gd` (17 telas do presidente do UFC no Mundo real) e `tools/telas_ajustes_runner.gd` (noite, Início, fichas).
- O jogo fechar sozinho no celular do dono: causa não achada. Nenhum SCRIPT ERROR nas capturas nem no world_sim de 52 semanas do presidente.
- Testes: check_scripts 646 sem erro, world_sim presidente 52 semanas sem erro. Não testado em aparelho Android.

## Rodada 161 de 18/12/2026 — CagePulse MMA 3.43.0 (versionCode 189) — Mundo real completo nas ligas, aposentados de 2023 a 2026 e o elenco do UFC mais limpo

- Elenco UFC: o fundo atrás do campeão deixou as três faixas pretas em degrau. `UfcRosterScreen._stage_plate` desenha a placa recortada à direita com degradês suaves (esquerda, topo, base e borda direita) e um brilho quente atrás do lutador; os degradês ficam em cache (`_fade`).
- Elenco UFC: as últimas lutas viraram quadradinhos com letra branca (`AthleteKit.result_square`): V verde, D vermelho e E cinza, a mais recente à direita. O "?" explica.
- Fotos: "Baixar fotos" (Ajustes, galeria e retrato) abre `PhotoProgress`, uma janela com barra, "N de M · X salvas" e os botões Parar e Seguir jogando; no fim mostra quantas chegaram e quantas faltaram. Baixar uma foto só segue com o aviso de sempre.
- Elenco regional (`elenco_regional.json`): +168 atletas com cartel até 17/12/2026 em 21 casas que estavam sem elenco (EFC, Eternal, Hex, RCC, Fight Nights, FEN, Superior, Caged Steel, Clan Wars, We Love MMA, FightStar, WWFC, Fury FC, Tuff-N-Uff, Cage Titans, UWC Mexico, Unified, Shooto Brasil, Thunder Fight, Future FC e SFT) e reforço em CFFC, Lux, Levels e DEEP. Campeões marcados quando a fonte confirma. Montado por fora (Sherdog, Wikipedia, sites das ligas, imprensa) e conferido contra o elenco atual: nenhum nome repetido.
- Ficaram sem elenco novo: Road FC e Alash Pride (cota de pesquisa acabou), Full Metal Dojo (sem eventos de MMA desde dez/2024). Fracas por falta de dado: Clan Wars (quase tudo amador), WWFC (parada desde mar/2025), Superior (sem evento em 2026).
- UFC: voltaram 17 dos 20 estreantes de dezembro, agora com a foto oficial em `fotos_ufc.json` (rosto provisório até o estudo). Douglas Lapa, Preston LaGrange e Tom Pagliarulo seguem fora: o site do UFC recusou a página deles.
- Medidas dos estreantes: altura e envergadura de 8 deles saem do perfil oficial no site do UFC e entram em `tools/medidas_reais.tsv`. Os outros 9 não têm medida publicada lá, então ficam sem altura e a simulação estima. `medidas_reais.py` aceita ficha vazia e o `real_world_test` cobra 750 alturas publicadas em vez de todas.
- Aposentadorias passam a sair de `tools/historia_real/aposentadorias.json`, aplicado por `tools/historia_build.py --real` (antes estavam só no JSON gerado e se perderiam ao regerar). Entram 40 aposentados de 2023 a 2026 como lendas do arquivo (Fedor, Poirier, Chiesa, Swanson, Barboza, Erosa, Angela Lee, Kanna Asakura e outros), com cartel, porta aberta ou definitiva e motivo. Cartel de quem voltou em 2026 atualizado: McGregor 22-7, Garbrandt 15-8, dos Anjos 32-18, Junior dos Santos 23-11, Ngannou 19-3, Nate Diaz 21-14, Benson Henderson 30-13, Ronda Rousey 13-2.
- As 40 lendas novas ainda não têm estudo de retrato: levam `sem_estudo` e ficam com o rosto gerado, como os regionais (`real_photos_test` aceita).
- FightHub não entrou nas fontes de foto: os termos proíbem copiar a base "by automated means" e não dizem de quem são as fotos. Só com autorização deles.
- Testes: check_scripts 643 sem erro, world_fingerprint igual, real_photos_test, portrait_standard_test, real_photo_gallery_test, historico_real_probe e reality_test sem falha. Não testado em aparelho Android.

## Rodada 160 de 18/12/2026 — CagePulse MMA 3.42.0 (versionCode 188) — Eventos com cartaz de luta, caixa de entrada e Início mais enxutos

- Fase 1 do `docs/PLANO_REDESENHO.md`, item Eventos. Cada evento da lista virou um cartaz no estilo ufc.com.br: `NightHero.strip` põe os dois lutadores da luta principal recortados nas cores do canto, nome do evento, "SOBRENOME vs SOBRENOME" e os cartéis; sem luta principal mostra "Sem luta principal" em laranja.
- `OrgKit.event_card` agora é um `UIKit.ink_link` sem margem, com borda dourada à esquerda nos numerados. Embaixo do cartaz: cinturão em jogo, cidade e quando, "N/M lutas" (laranja se falta luta), barra de hype, etiqueta de hype e previsão de lucro (verde ou vermelha) ou lucro fechado.
- A chave "Matchmaker completa as vagas" ganhou o "?" de ajuda no lugar do texto explicativo.
- Caixa de entrada: `InboxKit.card` mostra o texto em até três linhas, o corpo inteiro abre a ação principal e os botões ficam compactos à direita (principal em `InkButton`, os outros em `GhostButton`). As pendências se dividem em "Desta semana" e "Esperando há mais tempo" quando há das duas.
- Início da organização: "Para resolver" sobe para logo depois do guia, com as três mais urgentes. Divisões, Elenco UFC, Circuito mundial e CagePulse TV viraram ladrilhos 2×2 (`UIKit.shortcut_tile` e `shortcut_grid`). Nos Rankings, o atalho do Elenco UFC virou linha de menu no lugar da barra cinza. `UIKit.icon_tile` calcula o chanfro pelo lado menor, para não quebrar o polígono quando o ladrilho estica.
- Tempo de montar: eventos 32 ms, caixa de entrada 32 ms, Início 48 ms no save UFC (meta 80 ms). check_scripts sem erro. Não testado em aparelho Android.

## Rodada 159 de 18/12/2026 — CagePulse MMA 3.41.0 (versionCode 187) — Regulamentos reais

- `data/world/competicoes_reais.json` revisado com sites oficiais, comissões atléticas, Sherdog, Tapology, Wikipedia e imprensa (revisão de 18/12/2026). Cada organização tem número do próximo evento, cidade, sede, ano de fundação, canal, rounds, pesagem e regras da casa conferidos. Fontes ficam no campo `fontes` de cada uma.
- `rounds` aceita três números: luta comum, disputa de cinturão e luta principal sem cinturão (UFC 3/5/5). `RealOrgs.rounds_for` e `Promotions.fit_rounds` ajustam os rounds da luta marcada no Mundo real; RIZIN e Road FC fazem título em 3 rounds.
- `decisao_obrigatoria` (DEEP) faz cada juiz apontar um vencedor em qualquer luta; `sem_empate` vale para disputa de título (Road FC, RIZIN e outros). O desempate do juiz usa impacto, depois volume e quedas, depois controle. Só vale no Mundo real: o mundo fictício não muda (impressão de 26 semanas igual à de referência).
- `{n3}` no nome do evento põe o número com três dígitos (ROAD FC 080, LUX 065). A tela de regras mostra luta principal em 5 rounds, chute e pisão sem joelhada quando é o caso, cartão amarelo e decisão obrigatória.
- Quatro casas paradas saíram das vagas nacionais e entraram em `organizacoes › historicas` (mundo_real.json): TKO MMA (Canadá), Eagle FC (Rússia), Contenders (Inglaterra) e Imortal FC (Brasil). Ficam com a ficha, `historica: true` e o último evento, aparecem em "Promoções históricas" no diretório e não montam noite nova. No lugar delas entram Unified MMA, Fight Nights, FightStar e SFT. As cores dessas quatro são aproximadas: os sites não abriram na apuração.
- Cartão amarelo, chute de futebol e pisão seguem só como texto: o motor não simula falta. Não testado em aparelho Android.

## Rodada 158 de 18/12/2026 — CagePulse MMA 3.40.0 (versionCode 186) — Simulação instantânea mais realista, matchmaker por momento e ranking por luta

- Métodos calibrados contra o UFC 2016–2025 (UFCStats, por categoria), com a sonda nova `tools/sim_realism_probe.gd -- --n=300 --seed=11` (métodos, quedas e finalizações por luta, round das finalizações, tipo de decisão, rounds 10-8). Total em 3 rounds: 28% nocaute, 18% finalização, 53% decisão (UFC 29/18/53). Finalizações por round 51/30/19 (UFC 51/33/16); em 5 rounds 38/24/16/11/11 (UFC 35/30/18/10/7). Antes o round 2 tinha mais finalizações que o 1.
- Juízes: cada juiz vê o round com ruído próprio (semente da luta, `_judge_view`), o 10-10 só sai em round de fato igual e o 10-8 pede domínio e perigo. Decisões: unânime 82%, dividida 16%, majoritária 1%, empate 1% (UFC 80/17/2/1). Antes: 94% unânimes, 0,6% divididas e 5% empates; rounds 10-8 caíram de 28% para 4%.
- Perigo por round (`ROUND_DANGER`): o primeiro round derruba e prende mais. `KO_TUNE` ajusta o nocaute de M93 e das femininas só no motor (o `ko` de `mma.json` também mexe na criação de lutadores, por isso não foi tocado).
- Volume de quedas e de finalizações perto do real (`SHOT_VOLUME`, `SUB_VOLUME`, escala pela massa da dupla): antes o motor tentava cerca do dobro. Quem é especialista (`_shot_bias` pela queda, `_sub_bias` pela finalização) segura o volume; quem não sabe tenta menos. Taekwondo com giros 4.0 em `styles.json` para manter a marca.
- Ficha da luta: "Números da luta" troca entre a luta inteira e cada round (`FightHud.totals_panel`, dados em `b.result["rstats"]`, gravados só nas lutas em destaque por `Career.compact_rounds`, em inteiros e sem os zeros para não pesar no save).
- Matchmaker: `Matchmaker.form_cost` aproxima lutadores no mesmo momento (sequência de vitórias contra sequência de vitórias, quem vem de derrotas contra quem vem de derrotas) e evita jogar estreante contra veterano rodado. Vale para o card da CPU (`_fill_one`) e para as ofertas (`_cands`).
- Ranking por luta, para as setas das telas: ao virar a semana, `Rankings.stamp_event` grava em cada luta a posição depois (`ra2`/`rb2`, ao lado de `ra`/`rb` de antes). `Rankings.bout_move(w, b, fid)` devolve `{before, after, move, kind, text}` (kind: sobe, cai, igual, entra, sai, campeao, perdeu_cinturao, defendeu, fora; text: "▲3", "▼2", "=", "NOVO", "SAIU", "C", "NR") e `Rankings.event_moves(w, ev)` a lista do evento. Save antigo sem `ra2` usa o ranking atual.
- Verificação: `check_scripts` 628 scripts, 0 erros; `style_dna_probe` 54 de 54 (sementes 7 e 8); `plan_read_probe` lê tudo 64%, técnico médio 53%; `odds_calib_probe` dentro das faixas; `fight_soak` KO+TKO 31%; `decade_gate` passou (10 anos, empresário e presidente); impressão digital nova (`6158a242c1f8adfa`), igual em `--sequencial` e `--paralelo`. Não testado em aparelho Android.
## Rodada 157 de 18/12/2026 — CagePulse MMA 3.39.0 (versionCode 185) — Mundo real maior, históricos até 17/12 e recorte único das fotos

- Recorte das fotos reais num padrão só, calibrado no retrato do Carlos Ulberg que o Murilo enquadrou à mão: rosto com 50% da altura do quadro, alto do rosto a 17,5%, olhos a 37% e queixo a 72% (`PortraitStandard`, versão 2). Vale para foto baixada da organização, da galeria e do aparelho; o enquadramento manual continua por cima. `tools/portrait_standard_test.gd` (no CI) e `tools/retrato_padrao_lote.gd` (aplica em lote nas fotos do aparelho). `Portraits.VERSION` 78.
- Elenco regional (`data/world/elenco_regional.json`, consulta 18/12): mais 144 atletas reais de LFA, Cage Warriors, BRAVE CF, UAE Warriors, Ares, Jungle Fight, Road FC, Lux, Levels, Alash Pride, CFFC e DEEP, e reforços em Oktagon e RIZIN, com 28 campeões marcados. `tools/elenco_regional.py` passou a manter as casas montadas à mão.
- Vagas do regional: 20 por categoria (eram 12) e divididas por casa em rodízio, para KSW, ACA e Oktagon não tomarem tudo. Numa geração de teste entraram LFA 31, Cage Warriors 30, BRAVE 24, UAE Warriors 19, Ares 11 e Jungle 9 (antes só os campeões). O mundo fictício não muda (`world_fingerprint` igual).
- Promessas (`promessas.json`): mais 27, de Road to UFC, Black Combat, Pancrase, FNC, PFL África e MENA e outras portas para o UFC. A marca `promessa` vale também para quem vem do regional.
- Lutas até 17/12: UFC 335 (`lutas_ufc.json`) e eventos de PFL, ONE, KSW, Oktagon e ACA (`lutas_ligas.json`). RIZIN não teve evento entre 15/11 e 17/12; os cartéis da RIZIN vêm das listas de 15/12.
- UFC: 69 perfis e 12 estilos refinados com as estatísticas do ufcstats (golpes por minuto, quedas, finalizações, defesa).
- Aposentados: 93 lendas de `historia_real.json` ganharam a data de saída (`aposentou`) ou `definitiva` (36). `Vida.real_retirement` marca: quem saiu de vez nunca volta; quem saiu há pouco pode voltar (`volta_real`) e combina de 1 a 3 lutas. Cumpridas as lutas, fica de vez se ganhou a maioria e tem até 39 anos; senão se aposenta de novo (`Vida._after_return`). Burns, Covington e Marina Rodriguez ficaram com a data de saída no `mundo_real.json`.
- O nome da casa real nas telas vem de `competicoes_reais.json` (`RealOrgs.name_of_roster`), sem lista fixa em `CompetitionArt`.
- Ficou para a próxima rodada: os 20 estreantes do UFC de dezembro (falta a foto oficial e o estudo do rosto; os dados estão separados), as casas não pesquisadas (EFC, Eternal, Hex, RCC, FMD, FEN, Superior, Caged Steel, Clan Wars, We Love MMA, WWFC, Fury FC, Tuff-N-Uff, Cage Titans, Shooto Brasil, Thunder, Future FC, UWC; DEEP, Road FC, Lux e CFFC só com poucos nomes), as fichas de 40 aposentados recentes e as fontes novas de foto (FightHub). Lendas que voltaram em 2026 (McGregor, Garbrandt, dos Anjos e outros) têm o cartel antigo.
- Verificação: `check_scripts` 634 scripts, 0 erros; `real_world_test`, `real_photos_test`, `real_photo_gallery_test`, `portrait_standard_test`, `historico_real_probe`, `reality_test`, `ufc_start_probe`, `cinturoes_probe`, `geracao_probe`, `athlete_generation_probe` e `competition_tv_probe` sem falhas. Não testado em aparelho Android.

## Rodada 156 de 18/12/2026 — CagePulse MMA 3.38.0 (versionCode 184) — Departamento de olheiros

- Aba nova **Olheiros** em Buscar talentos (a aba padrão continua "Em alta"): cabeçalho do departamento (olheiro, estrelas, quantos em campo, regiões e pedidos), dicas, lutadores em destaque, indicações, pedidos de busca, rede de contatos e alvos seguidos. Em paisagem larga a mesa vira duas colunas. Componente `scripts/ui/components/scout_desk_kit.gd`.
- Rede por região (`ScoutNetwork`): 6 regiões com cobertura que sobe com o tempo onde o olheiro trabalha; a casa da equipe começa forte e há vagas de foco pagas por mês (custo cobrado no `Scouting.month`). A cobertura deixa o estudo mais rápido e barato na região e decide quem aparece nas indicações do mês. Cobertura baixa demora mais e custa mais.
- Pedidos de busca: o jogador pede divisão, perfil (Promessa, Pronto ou Qualquer) e região; o pedido tem prazo e preço pela cobertura e entrega 3 nomes como indicação (4 com olheiro de qualidade 70 ou mais). Um pedido aberto por vez, dois para o presidente ou com olheiro de qualidade 70 ou mais.
- Relatório do olheiro (`ScoutReport`) logo abaixo do nome na avaliação do atleta: nota A a E com veredito (Contratar já, Vale contratar, Acompanhar, Não agora, Descartar), confiança, estrelas de hoje e teto, onde entraria no elenco, ponto forte e fraco, cabeça, riscos, região e, para o presidente, estreia sugerida. Para o presidente a régua é o 10º percentil do elenco da divisão, com cortes próprios. A nota aparece também nas listas do radar.
- Destaques e dicas (`ScoutTips`): quem venceu nas últimas 6 semanas, com o motivo (nocaute no 1º round, venceu um favorito, sequência, invicto). As dicas são assinadas pelo assistente quando há um, senão pelo olheiro ou pelo departamento: quem fechar agora, quem mandar observar, onde pôr foco, que pedido abrir e quem largar. O que o assistente "enxerga" depende do atributo de olho dele.
- Saves: tudo em `w.scouting` (finds, rede, foco, pedidos, pedido_seq) com padrões, saves antigos abrem sem mudança. O scouting novo não usa `w.rng`; `Scouting.month` agora delega para `ScoutNetwork.month`.
- Arquivos centrais tocados: `scripts/systems/scouting.gd` (região no prazo e no preço, vagas, mês), `scripts/models/game_world.gd` (só comentário), `scripts/ui/screens/talent_screen.gd` (aba, filtro Indicações, nota nas linhas, relatório no topo). `screen_warmup.gd` regenerado.
- Verificação: `check_scripts` 638 scripts, 0 erros; `scout_network_test` 86 verificações, 0 falhas (`-- --dist` mostra a distribuição das notas); `scout_desk_runner` (novo, via `design_shots.gd`) 16 verificações e 9 prints; `talent_runner` 197 verificações, 0 falhas; `world_sim` 52 semanas nos três papéis sem erro; `real_world_test` ok; `release_compat_probe` 2.1.0 sem falhas; impressão do mundo igual à referência. Não testado em aparelho Android.

## Rodada 155 de 18/12/2026 — CagePulse MMA 3.37.0 (versionCode 183) — Cartaz da noite no padrão do ufc.com.br

- Primeira parte do redesenho tela por tela (`docs/PLANO_REDESENHO.md`, Fase 0 e começo da Fase 1). O plano ganhou a seção 2b, com o site do UFC (ufc.com.br) como referência principal, e o item 22: cada liga segue o site dela, sem logo real.
- `NightHero` (novo): palco da noite como a página de evento do site, com os dois recortes grandes, os sobrenomes empilhados em letra enorme, "vs", data no formato 03.04.27 e cidade, e o traço vermelho no pé. `NightHero.make` é a peça do Início do presidente (noite desta semana e próxima noite) e `NightHero.stage` é o palco sozinho.
- Página do evento do UFC (`EventPoster`, ramo UFC): o palco é o `NightHero.stage`; embaixo, num chão escuro liso, vêm a luta principal (dourada quando vale cinturão), data e arena, horários, canal e a contagem. Saíram a fileira de recortes antiga, a arte do cinturão e o fundo texturizado atrás do texto. As outras ligas não mudaram.
- Kit (`UIKit`): marca inclinada no título de seção, ícone em plaquinha quadrada nas linhas de menu (`icon_tile`), botão "?" que abre uma folha de ajuda (`help`), `date_dots`, `red_tick`, valores curtos de `kv` em `Value` e números das plaquinhas encolhendo para caber (`fit_font`).
- Tema: `Stat` 40, variação nova `Value` 27, cartão escuro com filete claro em cima. `tools/build_theme.gd` regenerou `main_theme.tres` e `dark_theme.tres`.
- Cartão de luta do UFC (`RosterKit.bout_card`): luta encerrada ganha a linha do site com Round, Tempo e Método (`AthleteKit.rtm` e `FightKit.method_line`); a faixa de baixo fica só com os países.
- `UIKit.help` chama o UIManager pelo nó (`/root/UIManager`), porque o `UIKit` também compila nas ferramentas sem autoloads (o `fight_soak` do CI quebrava).
- `tools/page_shots_runner.gd` fotografa também a página da próxima noite (`org_event`) na carreira de presidente e a última noite do UFC encerrada (`event_done`).
- Montagem (`screens_perf`, escuro): Início 41 ms, Rankings 39 ms, Resultados 45 ms, Ficha 67 ms. `check_scripts` 632 scripts, 0 erros.
- Nada muda regra de luta, ranking ou save. Não testado em aparelho Android.

## Rodada 154 de 18/12/2026 — CagePulse MMA 3.36.0 (versionCode 182) — Mais rápido e menus com cara de jogo

- Virar a semana no Mundo real como presidente do UFC: média de 1.133 para 848 ms e pior semana de 3.315 para 1.131 ms (12 semanas, servidor sem GPU). O cinturão BMF montava o passado inteiro dos 1.600 atletas na primeira semana só para achar a linhagem; agora só olha quem tem vitória BMF no arquivo de lutas de verdade (`Bmf._won_real_bmf`). A linhagem saiu igual, campo a campo. `Development.week` calcula a idade uma vez por lutador.
- Telas que abrem montando só o que aparece primeiro (`UIKit.fill_rows` ou montagem no quadro seguinte): Início de 82 para 35 ms, Cinturões de 82 para 20 ms e Títulos de 74 para 28 ms para montar (`tools/screens_perf.gd`). Recordes do legado também vão por partes.
- Tema: cartões com canto cortado (`corner_detail = 1`, `UITokens.CUT_*`), filtros em plaquinhas cinza com a escolhida preta, data do evento com faixa vermelha em cima, remetente da caixa de entrada em caixa alta. `tools/build_theme.gd` refeito.
- Ficha: nota geral num octógono de metal (ouro a partir de 85, prata a partir de 75, bronze abaixo; `OvrBadge`), barras de atributo em 10 segmentos, forma e histórico em quadradinhos chapados com V, D ou E (`AthleteKit.result_square`).
- Depois do evento, o boletim de resultados e a coluna Mov. do ranking mostram a setinha de quanto o lutador subiu ou caiu (`AthleteKit.rank_move`, lê `Rankings.move`). O top 15 é painel e mexe pouco, então a setinha aparece só em quem mudou de verdade.
- Diretório de organizações: as promoções nacionais viraram a mesma lista das ligas (escudo, país, ano e sede).
- Fundos novos, gerados por `tools/fundos.py` (sem marca nenhuma): `assets/ui/fundo_jaula.png` (grade do alambrado, luz de cima e brilho vermelho no canto) vai por cima de toda faixa preta de `UIKit.ink_card`, e `assets/ui/fundo_arena.png` (holofote no meio) faz o palco do cinturão em Cinturões. `UIKit.backdrop` desenha a camada respeitando o canto cortado.
- Resultados: cada lutador do boletim virou linha de lista (foto, nome, país · ranking · cartel, setinha e quadradinho), sem caixa de botão em volta.
- Ferramentas novas: `tools/ufc_save_dump.gd` (cria a carreira de presidente do UFC no Mundo real, mede a semana com `--prof` e grava o save para o `screens_perf`) e `tools/leagues_shots_runner.gd` (fotos do diretório, do circuito e da ficha de quem é de outra liga).
- Visual escuro de jogo virou o padrão (`AppSettings.appearance = "escuro"`). Quem já tinha save passa para o escuro uma vez (chave `jogo/visual_336`); depois a escolha em Configurações vale. `--claro` na linha de comando força o claro nas fotos de comparação. Botões escuros viraram placas grafite com filete vermelho embaixo; segmento escolhido fica vermelho.
- Cinturão no ombro: a foto vertical do cinturão desce do ombro com a placa no peito (`ChampBelt._draw_photo`). As faixas de título usam só a placa recortada (`UfcArt.plate`), porque a alça clara sumia no fundo escuro.
- `ChampionBand` (novo): palco do campeão com recorte do lutador sobre a arena dourada, nome grande, bandeira, cartel, defesas e forma. Usado no topo do Ranking e em cada categoria de Cinturões.
- Cinturões refeito: cabeçalho por categoria, faixa do campeão ou cinturão vago no palco, e um cartão com interino, cinturões continentais e as 4 últimas da linhagem (botão para ver todas no histórico).
- Resultados: CagePulse TV virou linha de menu; cada luta é um confronto com os dois corners (retrato, quadradinho V/D, setinha do ranking, nome grande) e o método no meio (KO/TKO, FIN., DEC.); luta de título em faixa preta. O perdedor fica apagado.
- Ficha: "Editar lutador" foi para um botão Editar ao lado das ações; a Carreira mostra o cartel em números grandes.
- Combate: luta de um lutador só mostra o recorte dele no palco vermelho. Tutorial do Início ganha a explicação do passo.
- Montagem com o escuro (`screens_perf`): Início 55 ms, Cinturões 30 ms, Resultados 74 ms, Ranking 53 ms. O escuro custa um pouco mais por causa dos fundos.
- Nada muda regra de luta, ranking ou save. Não testado em aparelho Android.

## Rodada 153 de 18/12/2026 — CagePulse MMA 3.35.0 (versionCode 181) — Retratos desenhados no quadro e na luz das fotos oficiais

- Quem não tem foto no aparelho sai no mesmo quadro das fotos oficiais (o padrão do Makhachev da 3.34.1), em qualquer tamanho: alto do crânio a cerca de 9% do quadro, olhos a 41%, queixo a 74%, cabeça do crânio ao queixo em 65,5% do lado (59% com coque ou black power). Antes a cabeça era 12 a 15% menor e encolhia mais nos retratos grandes para mostrar peito. Constantes `STUDIO_HEAD`, `STUDIO_CHIN_Y` e as versões `_TALL` em `PortraitView._place`. `PortraitView.head_metrics()` devolve essas medidas para as sondas.
- Pose e luz de estúdio para todo lutador desenhado, não só o elenco licenciado do UFC: as telas de PFL, ONE e das outras ligas ganham o mesmo recorte e a mesma luz (`Portraits.spec_of` marca `studio` sempre).
- Luz: na pose de estúdio o painel principal fica quase de frente e pouco acima (`FaceShade.studio_key(soft, true)`), então a sombra do nariz é curta e os dois lados do rosto recebem luz parecida. Sombra do queixo no pescoço mais funda, órbita e linha dos cílios de cima mais escuras, rubor das maçãs pela metade.
- Revelação (`photo_grade.gdshader`, `studio`): pele com mais cor e calor nos meios-tons, contraste 0,34 e saturação cheia, pele clara sem estourar, queda para as têmporas e para o peito. Fundo dos quadros no grafite liso das fotos (`Portrait`, `SHADER_TILE`).
- No recorte (cabeçalho da ficha, cartazes), o retrato de estúdio entra inteiro como a foto, sem o zoom extra. `Portraits.VERSION` 77.
- Ferramenta nova: `tools/retratos_gerados_runner.gd` (via `design_shots.gd`) monta os retratos gerados nos tamanhos da lista, do cartão e do recorte; `--ref=DIR` põe fotos recortadas na primeira fileira e `--medidas` imprime o quadro de cada retrato.
- Verificação: `check_scripts` 627 scripts, 0 erros; `skin_light_probe` 0 falhas; `face_proportion_probe` 8.800 rostos, 0 falhas; `grooming_probe` 0 falhas; `ufc_roster_runner` 1.488 verificações; `athlete_files_runner` 4.935 verificações, 0 falhas. Não testado em aparelho Android. O que ainda separa o desenho da foto é a geometria do rosto (`FaceGen`): olhos estreitos e bochechas cheias em parte dos rostos.

## Rodada 152 de 17/12/2026 — CagePulse MMA 3.34.3 (versionCode 180) — Navegação, resultados e galeria

- A central de resultados lista a semana inteira num boletim por luta: os dois corners, luta principal, categoria, rounds, revanche e peso combinado, com round, tempo, método e os cartões dos juízes. Empate e luta anulada não marcam vencedor. O replay da CagePulse TV fica no próprio boletim. A lista monta primeiro o que cabe na tela.
- Folha e menu flutuante prendem o foco no que está na frente e devolvem o foco ao controle de origem ao fechar. No celular o teclado não abre sozinho num campo de texto.
- Na galeria, foto vazia ou indisponível avisa e não abre o recorte. O enquadramento usa o quadro da foto.
- Organização, histórico, ficha da luta, placar de depois da luta e replay passam a usar o cabeçalho e as cores da casa. A barra de chance do confronto lê os dois percentuais. Nada disso muda regra de luta, ranking ou save. `Portraits.VERSION` segue o da 3.34.2. Não testado em aparelho Android.

## Rodada 151 de 17/12/2026 — CagePulse MMA 3.34.2 (versionCode 179) — Artes do dono e confronto sem VS duplicado

- Fundos em `assets/brand/ufc/`: octógono dourado no perfil de campeão, octógono vermelho nos cards de campeões do Início, grade escura com feixes no cartaz da noite, cinturão horizontal no Reinado atual e na tela de Cinturões, cinturão no ombro do retrato de campeão. Os PNG grandes foram reduzidos antes de entrar no jogo.
- O confronto lutador x lutador (Sugestões do Matchmaker e os outros cartazes do mesmo tipo) usa o banner vermelho e azul com o selo VS da arte. O texto "VS" desenhado por código saiu desse cartaz. Os dois retratos ficam no centro dos octógonos, a 25% e a 75% da largura.
- A foto normalizada fica em memória (o quadrado inteiro e até 48 tamanhos). Outro tamanho só redimensiona; não relê o PNG nem passa de novo pelo detector de rosto. As artes do dono são decodificadas uma vez, no quadro seguinte à abertura.
- Na largada, a fila oficial não perde quem está há mais de um ano e meio sem lutar. Essa conta passa a valer só das semanas do jogo em diante.

## Rodada 150 de 17/12/2026 — CagePulse MMA 3.34.1 (versionCode 178) — Retrato no padrão do Makhachev

- Foto salva com o atleta pequeno ou deslocado (como a da Mackenzie Dern no perfil) é ampliada e recentrada ao abrir: cabeça no alto, no centro, ombros no quadro, no mesmo lugar do busto do Islam Makhachev. Vale em todas as telas que usam a foto. O recorte feito à mão não é desfeito.
- No perfil do lutador e na ficha do UFC, **Recortar** / **Ajustar recorte** deixa arrastar e dar zoom, salvar no aparelho, ou voltar ao recorte automático.
- O painel do campeão deixa de ser um retângulo chapado: bronze escuro, luz dourada em cima e filete. O frente a frente azul e vermelho ganha luz em cada canto e um vão escuro no meio.

## Rodada 149 de 17/12/2026 — CagePulse MMA 3.34.0 (versionCode 177) — Menus de transmissão, elenco alinhado e luta sem boneco

- Menus no calendário e na tabela do ufc.com.br, chapados, sem degradê nem ladrilho de ícone. Cabeçalho de seção com a barra vermelha `#D20A0A`. Lista de noites com o dia na cor da casa, mês, ano, nome em caixa alta, logo da organização e a luta principal em "VS" vermelho, com o cartel e os dois retratos (foto oficial quando existe no aparelho, busto desenhado quando não existe). O boneco 2D não entra nessa lista. No cartaz grande, o boneco só aparece se os dois estão sem foto e a opção de bonecos está ligada. Rankings em lista têm a faixa Pos · Atleta · Mov. A posição vira chapa (campeão no dourado). A notícia do Início usa manchete e resumo.
- Lista de noites: o cartão não monta mais os dois bustos. Em 24 linhas, a montagem caiu de 12,6 ms para 4,3 ms (2,9×), antes de desenhar o retrato.
- Luta: do segundo round em diante quem tem pouco cardio solta menos golpes (até 22% no quinto). Na sonda, cardio 18 soltou 26,8 golpes no terceiro round e cardio 96 soltou 43,4. Sem gás, o grappler procura a queda (12,3 tentativas) e o strikador deixa de mergulhar (0,3). Corte já grave e sangrando pode parar no meio do round; o sorteio só roda nesse caso. Trocação contra agarrada aproxima a luta; dois da mesma família se afastam um pouco.
- Opções → Sem bonecos 2D, gravado em `user://settings.cfg`. Menus mostram retrato ou foto e a luta corre só em texto, sem montar o palco. Desligado, o 2D de hoje continua.
- Foto oficial no aparelho entra na ficha, nas listas e nos cards mesmo com o desenho marcado. O desenho só aparece quando não há foto.
- Gráficos, sem geometria nova por quadro: trama da lona gerada uma vez, luz dos refletores mais quente, filete na arquibancada. Retrato grande com luz de testa (`Portraits.VERSION` 76). Miniatura abaixo de 50 px continua sem esse passe.
- Elenco: 35 cartéis do UFC com a consulta de 15/12/2026 ficaram mais novos (ninguém encolhe; Makhachev segue 29-1). Seis promessas que ainda não estão na lista principal entram numa vaga livre (Romious, Bunes, Barlow, Frunza, Rongzhu e Sumudaerji). Wikłacz e Ruchała já estavam no elenco, com acento, e não foram duplicados. Na montagem, "mma" genérico com amostra longa vira a escola que os números mostram. Atributos sobem na arma do cartel (nocaute, finalização, decisão) e a soma da escola fica à frente do outro lado; atributo escrito no arquivo não mexe. Quem não tem traço escrito ganha um par que combina com o cartel e com a escola. Traço escrito (Adesanya showman) e o traço da ESPN ficam. Lutador gerado da carreira fictícia continua no sorteio de sempre.
- Contratação de atleta real: finalização e sequência de quatro vitórias pesam na nota, sem mudar o mundo fictício. O relatório de observação diz o degrau rumo ao UFC. A busca de foto tenta a ficha em inglês do ufc.com quando a brasileira não responde. TheSportsDB entra por último, só com ficha de luta. Foto com fundo passa pelo detector de rosto.
- Conferido no Godot 4.7.2: 618 scripts, mundo real (2 semanas, 1188 atletas reais com cartel fechado e traços que combinam) e a sonda de ritmo da lista. A impressão de 26 semanas desta árvore, medida antes do alinhamento de atributos do mundo real, é `38030e34a1f6489c` (618 lutas), igual em sequência e em paralelo. Não testado em aparelho Android.

## Rodada 148 de 17/12/2026 — CagePulse MMA 3.33.0 (versionCode 176) — Simulação da noite e retratos gerados

- Na Noite de luta da presidência, **Simular** oferece a próxima luta, a sequência até antes da principal ou o card até o fim. Permite interromper entre lutas. Exibe andamento, resultados, método, cartões e consequências. É possível voltar a assistir e escolher bônus. A simulação continua usando `Career.simulate`. Teste com perfil isolado em `tools/night_sim_probe.tscn`.
- As proporções de olhos, nariz, boca e mandíbula dos retratos gerados acompanham a largura do rosto. O relevo das órbitas, do zigoma e da bochecha orienta a sombra e o reflexo. Medidas obtidas de fotos permanecem fora desse ajuste.
- O shader de revelação usa uma máscara de cor e luminosidade para variar a textura da pele. O padrão depende da semente do atleta e perde intensidade nas miniaturas.
- Na pose frontal do UFC, a luz marca testa, maçãs do rosto e nariz, com sombra nas órbitas e preenchimento frio nas laterais. O cache guarda o resultado (`Portraits.VERSION` 75). O material da ficha só compensa a redução da imagem.
- Fotos importadas, referências do scanner e catálogos sem especificação de atleta continuam fora do filtro. Não há serviço externo nem alteração no save.
- Verificação no Godot 4.7.2 com scripts e captura da cena `tools/contract_talk_probe.tscn` em 1050 × 350 com `-- --out=/tmp/retratos.png`. Conferir a aparência em Android físico.

## Rodada 147 de 17/12/2026 — CagePulse MMA 3.32.0 (versionCode 175) — Retratos, contratos e conversas de categoria

- **Ficha**. Atletas gerados aceitam foto do aparelho com recorte, alternância e remoção. A chave em `vida.portrait_key` acompanha a carreira e resiste a renomeações. A imagem continua local, fora do arquivo do save. Nos desenhos do elenco UFC, luz de estúdio e recorte com mais espaço para cabeça e ombros. `Portraits.VERSION` 70.
- **Mercado**. Prazo de revisão, lutas restantes e impedimentos na ficha. Seguir o atleta ativa avisos na caixa de entrada sobre proximidade do fim, renovação, saída e abertura de proposta. O histórico fica em `scouting.contract_watch`.
- **Conversar sobre categoria e título**. A resposta leva em conta corte de peso, saúde, contrato e agenda. A pena feminina pode negociar a descida ao galo antes de tentar contrato com o UFC. Após duas defesas, o campeão pode propor uma superluta pelo título de cima e manter o de origem. Uma troca definitiva continua liberando o cinturão.
- **Verificação**. Godot 4.7.2, 615 scripts sem erro, 52 semanas no UFC e `godot --headless res://tools/contract_talk_probe.tscn`. Em sessão gráfica, acrescente `-- --out=/tmp/retratos.png` para conferir os retratos. Falta validar o seletor de imagens e o recorte por toque em Android físico.

## Rodada 146 de 17/12/2026 — CagePulse MMA 3.31.0 (versionCode 174) — Ranking do painel, cinturões por categoria, BMF, superluta, troca de peso com motivo e radar de prospectos

- Pedido do Murilo (17/12): ranking que sobe e desce como na vida real; monitorar melhor os prospectos para o UFC; deixar claro o cinturão ("Volkanovski informa que é campeão mas no histórico perdeu a luta, pq era outra categoria"); subida e descida de peso realista, inclusive para disputar a categoria de cima, e o porquê; cinturão BMF. Branch `claude/project-thread-kkcx2x`, sobre a 3.29.0 (`codex/ndl-197-luz`, PR 160). A 3.30.0/173 (PR 175, escanear todos) ficou de fora: ainda esperava o ok do dono. `Portraits.VERSION` segue 69.
- Dados: `tools/lutas_ufc.py` regravou `data/world/lutas_ufc.json` (mesmos 645 atletas, 5.541 lutas) com o tipo do cinturão no campo 8 (0 nenhum, 1 cinturão, 2 interino, 3 BMF, 4 final de torneio TUF/Road to UFC, que antes contava como cinturão) e a categoria no campo 10 (pelo texto do UFCStats; vazio no peso combinado). O BMF não está no UFCStats: as cinco lutas vão à mão em `BMF` (Masvidal x Diaz 2019, Gaethje x Poirier 2023, Holloway x Gaethje 2024, Holloway x Poirier 2025, Oliveira x Holloway 2026). `RealBouts.entry` grava `title`, `interim`, `bmf`, `final` e `div`; a luta do jogo grava `div` e `bmf` (`Career.resolve`).
- Cinturões na ficha (`BeltBook`): a linha do histórico diz "Cinturão peso-leve", "Cinturão interino peso-pena", "Cinturão BMF" ou "Final do TUF"; a aba Carreira troca "Cinturões: 1 (6 defesas)" por uma linha por cinturão ("Campeão peso-pena, desde 2025, 2 defesas" / "Disputou o cinturão peso-leve, 2023, 2 derrotas"), com as defesas do reinado de agora contadas pelas lutas.
- Ranking (`Rankings.rebuild` e `Rankings.shifted`): o top 15 é persistente e só mexe por resultado, como o painel. Vencer quem está acima leva ao lugar dele (vindo de mais de 5 posições abaixo, até 5 abaixo do lugar dele; dividida, um abaixo) e o derrotado cai para baixo do vencedor; vencer quem está abaixo sobe 0 a 2; perder para quem está acima custa 0 a 2 (para o top 3 por decisão, nada); defesa de cinturão tira 0 ou 1 do desafiante; o campeão que perde vira o nº 1. Parado mais de 52 semanas escorrega uma posição a cada 8; mais de 78 sem luta marcada sai do top 15. Vaga aberta vai para o melhor de fora pela conta antiga (rating e sequência), que segue ordenando do 16º para baixo. `OfferRead.rank_after` usa a mesma regra. Medido em `tools/ranking_probe.gd` (52 semanas do Mundo real): antes, quem vencia quem estava abaixo às vezes caía 84 posições e quem perdia para quem estava abaixo às vezes subia; agora vencer abaixo dá +0 a +2 e perder para quem está acima dá mediana -2; sem lutar, 3,7% das semanas-atleta mudam de posição (antes 7,3%).
- Troca de categoria (`WeightPlan.change`, `Development._maybe_change_division`): quem muda com nome entra direto no ranking da nova (`vida.rank_in`: ex-campeão 4º, top 5 8º, 6º a 10º 13º; o resto perde 60 de rating e recomeça fora do top 15). Motivos novos: companheiro de equipe campeão, duas derrotas para o mesmo campeão, idade com corte de 11% ou mais. Cada troca fica em `vida.cats` [semana, de, para, motivo]; a ficha lista as trocas e as visitas da carreira real (uma ou duas lutas em outra categoria e a volta: "2023: subiu para lutar nos pesos-leves pelo cinturão de cima, sem largar a categoria (duas vezes)") em `WeightPlan.moves_lines`.
- Superluta de campeões (`Superfight`): campeão com 2 defesas, 3 vitórias seguidas, até 35 anos e corte de até 6% na de cima desafia o campeão de cima pelo cinturão de lá, sem largar o dele (luta na categoria de cima, `Bout.division`). Ganhou: campeão duplo (`vida.duplo`); em 20 semanas sobe de vez (corte de 9% ou mais na de baixo, ou 33 anos) ou devolve o de cima. `Rankings.apply_result` não zera as defesas da categoria dele. Nunca com lutador do jogador. Em 104 semanas: 2 superlutas (Makhachev nos médios, Natália Silva nos galos).
- BMF (`Bmf`, `GameWorld.bmf`, `Bout.bmf`): linhagem real no Mundo real (Oliveira dono desde a UFC 326). A liga marca a defesa a cada 26 semanas contra o top 15 mais popular e finalizador da categoria do dono; título vago junta dois dos leves ou meio-médios. Não mexe no ranking nem no cinturão. O presidente do UFC pode pôr o BMF em jogo na oferta da luta (`Bmf.reason`). Aba "BMF" no ranking masculino, com dono, próxima luta e linhagem; etiqueta no topo da ficha.
- Radar de prospectos (`UfcPath`): aba **Rumo ao UFC** em Buscar talentos (Todos, Prontos, Perto, Longe, Minha equipe, Seguindo, por categoria), com o degrau de cada um, o que falta ("1 vitória como profissional", "voltar a vencer", "cartel positivo", "duas vitórias fora desde a saída") e o caminho (contrato direto quando abrir vaga, Contender Series, cinturão do circuito), e quanto subiu ou caiu no radar desde o começo do mês. Cartão "Rumo ao UFC" na ficha de quem está fora. Quem o jogador segue ou é da equipe e fica pronto vira notícia. A nota é a mesma da contratação (`Promotions.prospect_score`, saída de `_candidate`).
- Conferido: compilar (587 scripts), `world_sim` 52 semanas nas duas carreiras, `real_world_test` 8 semanas, save 2.1.0, `tools/cinturoes_probe.gd` (104 semanas) e capturas `tools/cinturoes_shots_runner.gd`. Os dois probes entraram no CI (Mundo real).
- Limites: as lutas da ESPN (PFL, ONE, regionais) não têm categoria nem tipo de cinturão; superluta só na categoria vizinha de cima; textos novos sem tradução.

## Rodada 144 de 16/12/2026 — CagePulse MMA 3.29.0 (versionCode 172) — Corpo pela foto e o escaneado na transmissão da luta 2D

- Pedido do Murilo (16/12, depois da 3.28.0): "tem como o corpo ser tbm? e tem como tentarmos fazer algo no 2d?". Branch `claude/project-thread-whcbj8`, sobre a 3.28.0 (PR 160). `Portraits.VERSION` segue 69 (o retrato não mudou).
- Corpo escaneado (`BodyScan`, `scripts/generation/body_scan.gd`): a foto de corpo inteiro sem fundo (ESPN, UFC, PFL) vira um atlas 512 × 320 no espaço das peças do `BodyView`: tronco (x de borda a borda, v da clavícula ao cós), braços (do alto do deltoide ao punho) e pernas (0,3 cabeça acima da virilha até logo abaixo do tornozelo). `look.scanb` = "chave~corpo:hora:peças" (bits: tronco 1, braço direito 2, esquerdo 4, perna direita 8, esquerda 16; "_d" é o lado direito do atleta, à esquerda da tela). Arquivo em `user://escaneados/`, nunca no save nem no APK.
- Leitura da silhueta (`BodyScan.analyze`, sobre `InkScan.ink_map`): ombros pela linha mais larga, clavícula, cós (meio sem pele em 3 linhas), braço solto pelo trecho estreito fora do tronco (encostado segue o contorno de fora com a largura de onde estava solto; punho onde a luva começa), pernas pelos dois trechos mais largos abaixo do cós (mão ao lado da coxa fica de fora), virilha e tornozelo pelo trecho mais estreito. Peça vale com 80% de pele (pernas 70%, contando da barra do calção para baixo). Tronco só com os dois braços para baixo e no máximo 12% de coisa na frente (luva na guarda, cinturão no ombro, braço cruzado tiram o tronco e ele fica desenhado). Acima de onde o braço desgruda do tronco, a foto não entra (a axila e o lado do peito entravam no braço do Islam).
- Detalhe, não cor: cada pixel é guardado em relação à pele média da própria peça (0,5 = igual, sem a tinta). O shader do `BodyView` multiplica pela cor de baixo (`paint × foto × 2`): o tom e a luz larga são os do corpo desenhado (mesmo tom do rosto, do pescoço e das peças que seguem desenhadas, sem emenda); da foto ficam músculo, pelo, veia, cicatriz e tatuagem com a cor dela. A luz larga da foto (raio 0,9 cabeça) sai inteira, a média (0,35) pela metade; sombra funda encolhe (expoente 0,85) e a tinta ganha contraste (1,35). Com o tronco escaneado o peito não desenha pelo nem tatuagem do catálogo; braço e perna escaneados também não (as peças do catálogo seguem no boneco da luta).
- Tela: o botão **Escanear atleta pelas fotos** tenta cada foto de corpo inteiro e fica a que mostrou mais peças (`count_parts`, tronco vale 2); o resumo mostra "corpo da foto" e, embaixo dos rostos, o corpo Antes / Escaneado. Prévia `chave~previa~corpo`; Aplicar grava `chave~corpo`; Cancelar e Desfazer apagam. `scanb` entra em `PhotoModel.applicable_keys` e `HAND_MADE_KEYS`; visual feito à mão com só o corpo escaneado também recebe (`RealPhotos.portrait_look`).
- Luta 2D: o boneco é de perfil e vetorial, então a pele escaneada (de frente) não vai nele. O que entrou: o retrato escaneado na transmissão de todas as ligas. A ficha técnica das outras ligas (`CompetitionTV.tape`) ganhou os dois recortes em cima do cartão (`tape_slots`), como a do UFC já tinha; a faixa da caminhada de cada um (UFC `UfcTv.name_super` e as outras `CompetitionTV.lower`) mostra o recorte em pé na ponta da faixa (`super_slot`, `lower_slot`). Os recortes são os mesmos `FightKit.cutout` (`_make_tape_pics`), com o rosto e o cabelo escaneados quando há.
- Conferido: 14 atletas com a foto local (`tools/body_scan_probe.gd`: Pereira, Khamzat inteiros; Pantoja, Gaethje, Prochazka, Merab com tronco; Topuria, Usman, Adesanya, Islam, Aspinall, Valentina, Charles só com o que a pose deixa; Amanda e Holloway nada, com cinturão ou guarda) e 12 com a internet (`tools/scan_online_probe.gd`, agora com o corpo: Patricio Pitbull, Movsar Evloev e Pereira inteiros; Topuria pernas; Nemkov e Usman Nurmagomedov com o cinturão na frente ficam sem; Johnny Eblen, Christian Lee e Phil De Fries sem foto de corpo baixada). Transmissão: `tools/scan_tv_shots_runner.gd` (escaneia dois atletas com fotos locais e tira caminhada e ficha no UFC e na PFL). Escaneamento do corpo: 0,3 a 0,6 s por foto no servidor.
- Limites: a foto é de frente, então o corpo de perfil e o boneco da luta não usam a textura; perna atrás de calção comprido só aparece da barra para baixo; foto de corpo cortada na cintura (a do UFC.com de alguns) não dá corpo; tatuagem nas costas não é lida.

## Rodada 143 de 16/12/2026 — CagePulse MMA 3.28.0 (versionCode 171) — Cabelo tirado da própria foto

- Pedido do Murilo (16/12, ao liberar o PR 156): "Ok pode merger, mas ainda precisamos adicionar os cabelos das fotos no jogo". Branch `claude/project-thread-whcbj8`, sobre a 3.27.0 (PR 156, juntado em `codex/ndl-197-luz`). `Portraits.VERSION` 69.
- O escaneamento recorta o cabelo da mesma foto que deu a pele (`FaceScan.build_hair`) e o retrato desenha esse recorte no lugar do penteado do catálogo (`PortraitView._scan_hair`, `look.scanh` = "chave~cabelo:hora", arquivo em `user://escaneados/`, nunca no save nem no APK). A barba continua desenhada.
- Recorte: `PhotoLayers.hair_field` dá a chance de cabelo na grade das camadas (a mesma rede da 3.25) e as cores medianas de cabelo, fundo e pele. A foto vai para uma janela maior do espaço do rosto (u -2,1 a 2,1, v -2,1 a 2,3, 288 × 384, grade de placa fina 29 × 35, `FaceScan.warp_grid(..., win)`). Alfa = suavização 0,3–0,7 da chance; a cor afina a borda quando o cabelo se separa do fundo ou da pele; dentro do rosto, da sobrancelha para baixo, fica a pele. Só fica o cabelo ligado ao alto da cabeça (o cinturão do Islam virava um tufo no ombro). Exposição: metade do ganho que leva a pele da foto ao tom do jogo. `fix_alpha_edges` tira a franja preta.
- Quando não troca: menos de 3% da janela com cabelo (careca, raspado, rente em pele escura: Khamzat, Usman, Adesanya, Pantoja, Gaethje) ou menos de 10% do alto do crânio do jogo coberto (`SCALP_V` -1,0 a -0,8, `MIN_SCALP`): cabelo preso, loiro claro ou só um tufo solto. Aí fica o penteado desenhado (Valentina ficava careca com um coque flutuando; Charles, loiro oxigenado rente, segue com o desenhado). Medido: Amanda 0,20, Islam 0,64, Aspinall 0,88, Pereira, Prochazka e Merab 1,0.
- Desenho: malha 24 × 30 sobre a janela. Abaixo da mandíbula (v 0,7 a 1,05) o recorte vai para trás da cabeça (`_layer_back`, cabelo comprido nos ombros), o resto vai na frente (`_layer_front`). Vale no retrato e no corpo inteiro; o boneco da luta 2D segue vetorial (usa estilo e cor do cabelo, não a textura).
- Penteado ou cor escolhidos no editor (`look0.portrait_keys` com `hs`, `hc`, `hair_taper` ou `hair_tint`) tiram o cabelo da foto (`RealPhotos._photo_hair_rule`); aplicar um novo escaneamento devolve a vez à foto (`RealPhotos.forget_hair_choice`). Visual feito à mão também recebe o cabelo da foto (`HAND_MADE_KEYS` ganhou `scanh`).
- Tela: o resumo mostra "cabelo da foto"; a prévia usa `chave~previa~cabelo`; Cancelar e Desfazer apagam o arquivo.
- Conferido em 20 atletas: 16 offline (`tools/face_scan_probe.gd`, coluna Cabelo da foto) e 4 com a internet (`tools/scan_online_probe.gd`: Johnny Eblen, Christian Lee, Phil De Fries, Prochazka). Escaneamento com cabelo: 5 a 17 s no servidor (no celular, mais).
- Limites: cabelo loiro muito claro ou preso rente não sai da foto (fica o desenhado); o recorte é de frente, então o retrato virado mostra o mesmo cabelo projetado; o boneco da luta não usa a textura.

## Rodada 142 de 15/12/2026 — CagePulse MMA 3.27.0 (versionCode 170) — Escanear atleta pelas fotos (rosto, formato, tatuagens), fotos de todas as ligas e ficha da internet

- Pedidos do Murilo: "evoluir a tecnologia de rosto/corpo/tatuagem/cabelo/barba... como o PhotoFit do FIFA, o FaceScan do NBA, o Scan do WWE, só que superior... buscando as fotos na internet e fazendo tudo sozinho... tudo no celular, eu aperto um botão, ele busca as fotos e modela rosto, cabelo, barba, corpo do atleta e entrega um visual semi-fotorealista extremamente parecido (precisamos expandir a capacidade dos rostos)"; depois do primeiro resultado "melhorou bastante, só tem que deixar mais natural"; "Possibilitar tbm buscar retratos de todos os lugares reais do jogo, não só UFC"; "Botão para achar infos do lutador na internet tbm". Branch `claude/project-thread-whcbj8`, sobre a 3.26.0 (PR 155). `Portraits.VERSION` 68.
- Fotos online → **Escanear atleta pelas fotos** (era "Modelar boneco pelas fotos"): busca em todas as fontes, mede cada foto no aparelho e mostra Antes / Escaneado. Aplicar grava o modelo (`user://modelos_foto.json`) e a pele (`user://escaneados/<chave>.webp`, nunca no save nem no APK); **Desfazer escaneamento** apaga os dois.
- Rosto escaneado (`FaceScan`, `scripts/generation/face_scan.gd`): renderiza o retrato do próprio jogo em pose neutra (careca, sem barba, de frente) num SubViewport, acha os 60 pontos nele (`FaceFinder` + `FacePoints`) e leva a melhor foto para o espaço do rosto do jogo (u, v) por placa fina (pesos: contorno 0,25, queixo 0,6). A luz da foto é trocada pela do jogo (razão borrada retrato/foto, σ 2,6, com limites), o tom médio fica igual ao do rosto do jogo (o corpo e o pescoço são dele), a máscara para antes do contorno e, perto da borda e na testa, só entra pele (mecha solta, franja, faixa fora). Com barba cheia a boca e o queixo da foto saem e ficam os do jogo, que a barba cobre (sorriso e lábio vazavam vermelhos no Khamzat). Textura 256 × 320; `PortraitView._scan_skin` desenha uma malha 20 × 25 depois dos traços e antes da barba e do cabelo, seguindo a projeção da cabeça. `look.scan` = "chave:hora".
- Formato direto da foto (`look.geo`, `FaceScan.fit_geo`): os pontos alinhados por semelhança dão altura dos olhos, largura entre eles e do olho, altura e largura do nariz, altura e largura da boca, queixo e a largura do rosto em 6 alturas (pares do contorno). Duas passadas, só fica a que diminui a diferença; barba reduz a confiança em queixo e mandíbula; sorriso conta metade na largura da boca e do nariz. Diferença média dos pontos (8 atletas online): 0,046 → 0,032 (Khamzat, de barba, não muda).
- Escolha da foto para a pele (`FaceScan.photo_score`): peso da fonte (UFC, ESPN, retrato salvo 1,0; PFL e ONE 0,95; Sherdog 0,45; Wiki 0,4; arquivo × 0,6), tamanho e frente. Fica fora (só formato, cabelo, barba e corpo) a foto com pupilas a menos de 44 px, virada mais de 0,22 ou ampliada de uma menor (`blockiness` > 1,75: degraus repetidos de 2 a 8 px; as fotos do Sherdog dão 2,1 a 2,4, as da ESPN e do UFC 1,0 a 1,5). O Mamed Khalidov só tem a foto pixelada do Sherdog e ficou sem pele escaneada.
- Corte e barba saem só da foto que deu a pele (`PhotoModel.combine(..., lead)`); sem ela, as fotos do Sherdog, da Wiki e de arquivo valem 0,3 para o cabelo (costumam ser antigas). Khamzat ganhava cabelo do retrato do UFC.com (de outra época); agora segue careca como no retrato da ESPN que deu a pele.
- Visual feito à mão (`RealPhotos.hand_made`: de fábrica ou do editor, como Islam, Topuria, Pereira, Charles): o escaneamento só traz pele, formato e as tatuagens que faltam (`PhotoModel.for_fighter`, `HAND_MADE_KEYS`); `base_look` desses atletas é o visual deles. Atletas sem estudo à mão (ONE, PFL, KSW, Oktagon, ACA, RIZIN) recebem o modelo do aparelho por cima do sorteado (`portrait_look`).
- Tatuagens pela foto de corpo inteiro (`InkScan`, `scripts/generation/ink_scan.gd`): a ESPN tem a pose sem fundo (`ESPN_STANCE`, mesma ficha do retrato). A silhueta dá ombros, peitorais, esterno, costelas, antebraços e panturrilhas (sem pescoço: cai no queixo, na barba e no cabelo preso). O mapa de tinta (`ink_map`, 400 linhas): pele é o tom do tronco (croma a menos de 0,05), a área é a pele com fechamento e buracos preenchidos, tinta é o escuro (< 0,85 da pele) fora do tom DENTRO da área. Sombra de músculo não muda o tom; cinturão, bermuda e camiseta encostam no fundo. Precisa de 14% de tinta no tronco, e cada região de 12% de tinta e 35% de área; o desenho vem do catálogo pelo estudo de `ink_reference.gd`. Calibrado em 20 atletas conferidos: os 7 sem tatuagem (Islam, Khamzat, Merab, Prochazka, Usman, Valentina, Zhang) ficam sem; 12 dos 13 tatuados ganham peças (Amanda Nunes, de top e com cinturões na frente, não). `InkScan.merged`: a tinta achada entra só onde o visual não tem peça (peito inteiro não cobre peitoral escolhido e vice-versa).
- Fotos de todos os lugares reais do jogo: `RealPhotos.wanted()` (com diretório) traz o elenco do ONE, KSW, Oktagon, ACA e RIZIN (`elenco_regional.json`) e quem tem carreira em `lutas_ligas.json`; para eles (`from_other_league`) o buscador vai em ESPN, Sherdog, ONE e Wiki. A busca da ESPN sem imagem monta o retrato pelo número da ficha (`/id/N`).
- **Buscar dados do lutador** (`FighterInfo`, `info` em `real_photo_request.gd`, `espn_info` em `real_photo_gallery.gd`): busca a ficha na ESPN (`apis/common/v3/sports/mma/athletes/ID`) e mostra apelido, altura, envergadura, nascimento (a ESPN escreve dia/mês/ano), base, cartel, equipe, país e categoria, marcando o que muda. **Aplicar na ficha** grava só apelido, altura (140–225 cm), envergadura (140–235), nascimento (1955–2010) e base; cartel, equipe e país são informativos. **Abrir a ficha na ESPN** abre o navegador.
- Sondas: `tools/scan_online_probe.gd` (internet de verdade, mesmo caminho da tela; folha Foto | Retrato antes | Escaneado | Corpo antes | Escaneado | Foto de corpo), `tools/face_scan_probe.gd` (fotos locais em pasta/<slug>/), `tools/ink_scan_probe.gd` (regiões e tinta de cada foto *stance*). Tempo no contêiner: 13 a 28 s por atleta com a busca.
- Verificação: `check_scripts` 578 scripts, 0 erros; `real_photos_test` e `real_photo_gallery_test` (novos casos: corpo inteiro e retrato pelo número da ESPN, ficha do lutador, escolha da foto, foto ampliada, soma das tatuagens); `real_photo_gallery_runner`, `athlete_files_runner`, `face_proportion_probe` (com e sem `--fem`), `grooming_probe`, `atelier_probe`, `competition_tv_probe`, `fight_soak --n=60`, `real_world_test --semanas=8`, `historico_real_probe`, `ufc_start_probe`, `ufc_roster_runner`, `world_sim --weeks=52` nos dois papéis, os 11 saves de `tests/saves`, `scenario_test` e `slots_test`, todos sem falha. Online (`scan_online_probe`, 11 atletas: Islam, Topuria, Pereira, Charles, Holloway, Khamzat, Amanda, Johnny Eblen da PFL, Christian Lee do ONE, Phil De Fries e Mamed Khalidov do KSW): 11 escaneados, 0 falhas. Imagens em `imagens/3.27.0/` nos arquivos do projeto; APK `CagePulse-3.27.0.apk` assinado com a chave de teste (9315de2c), instala por cima da 3.26.0.
- Em aberto: não testado em aparelho (o escaneamento renderiza 3 retratos e mede até 20 fotos; no celular deve passar de 30 s); a pele é de frente só (perfil e 3/4 do retrato giram a textura junto); o desenho da tatuagem é do catálogo do jogo, não o da foto; pescoço, costas e coxa não são lidos; quem não tem retrato nítido (Mamed) fica só com o formato; cor dos olhos e a pele dependem da luz da foto.

## Rodada 141 de 15/12/2026 — CagePulse MMA 3.26.0 (versionCode 169) — Jeito do ufc.com.br, criar lutador estilo Undisputed 3 e arte das competições no perfil

- Pedidos do Murilo: "Vamos aliar estilo grafico do jogo com o site do UFC https://www.ufc.com.br, junto com as fontes, jeito de se expressar no combate também, mantendo a vibe!" e, depois, "Create and edit a fighter like UFC 3 Undisputed + fundo dos perfis com arte de verdade das competições + tela de perfil melhorada" (com a tela CREATE A FIGHTER do UFC Undisputed 3 de referência). Branch `claude/project-thread-caiqsp`, sobre a 3.25.1 (PR 152, que já traz a 3.25.0 do PR 154 e a 3.24.0 do PR 151). A frente do scan pelas fotos fica com 3.27.0/170 ou acima.
- Letra: o site usa a UFC Sans (proprietária, não vai no jogo). A interface passou para a Barlow (OFL, Jeremy Tribby; dez arquivos estáticos em `assets/fonts/`, licença `OFL-Barlow.txt`, origem e SHA256 em `SOURCE-Barlow.txt`), a parente livre mais perto: `Fonts.ui(peso, largura)` recebe a escala da Saira e escolhe o arquivo (largura < 80 condensada, < 96 semicondensada, senão larga; peso < 600 Medium, < 850 SemiBold, senão Bold, 900 condensada ExtraBold). Reservas: a Saira do mesmo peso (setas e símbolos que a Barlow não tem), depois Noto cirílico e chinês. `BrandLogo.font` chama `Fonts.ui`; `BrandLogo.saira` / `Fonts.saira` ficam para a marca ("CAGEPULSE", siglas e letras das ligas em `RealOrgs.font`, `OrgLook.title_font`, `OrgBadge`, reserva do UFC em `OrgMarks`). Os temas foram refeitos (`tools/build_theme.gd`): título condensado SemiBold (a "Condensed Medium" do site), texto Barlow Medium, e o título de duas linhas aperta 10% (era 24% com a caixa alta da Saira). Créditos e licenças citam a Barlow.
- Cores do site no tema claro: fundo `#F3F3F3`, vermelho `#D20A0A` (5,6:1 com branco), cinza de apoio `#585B63`.
- Luta: o placar ficou chapado (preto liso, corner só no filete da ponta; saiu o brilho de cor de cada lado) e o relógio, quadrado com o filete vermelho. Resultado no jeito da página de evento do UFC: foto do vencedor com a etiqueta vermelha "VITÓRIA" (`FightKit.win_tag`), em cima "PESO-LEVE · LUTA" (ou o resultado da sua equipe), o nome, "VS" o outro e Round, Tempo e Método lado a lado (`FightKit.result_trio`, `method_line`: "KO/TKO (socos)", "Finalização (mata-leão)", "Decisão unânime"). O cartão "Última luta" da carreira (`RosterKit.last_fight_card`) ganhou a mesma linha.
- Jeito de escrever: confronto é "vs" em todo o jogo (66 textos, "%s × %s" → "%s vs %s"; as traduções foram copiadas para as chaves novas, as antigas ficaram), como no site ("OLIVEIRA VS LOPES"). No site Combate, a notícia vem com manchete condensada em caixa alta e o resumo embaixo (`DashKit.headline_split`: o que vem antes dos dois-pontos vira título; frase curta vira só título).
- Criar e editar lutador (`career_editor_screen.gd`): a ficha abre no menu do lutador (aba `hub`, a primeira, "Menu" nas abas das seções). Em cima, o lutador de corpo inteiro à direita e à esquerda a faixa vermelha "CRIAR LUTADOR"/"EDITAR LUTADOR", categoria, nome, apelido, sobrenome grande, bandeira e cidade e a nota geral num quadro vermelho (`AthletePreview._draw_hub`). Embaixo, as seções em faixas inclinadas com o valor de agora (`SlantButton`): Informações básicas, Aparência física, Rosto, Cabelo e barba, Tatuagens e cicatrizes (abre o Visual direto na tinta: `look` aceita `area`), Calção e roupa, Estilo de luta, Atributos, Contrato e valores (só quando há), Concluir. Rodapé: barra vermelha Aceitar (revisar e salvar), Aleatório (sorteia rosto, cabelo, barba e corpo pelo estúdio do Visual, `LookStudio.proposals` com intensidade forte; nada grava antes de Aceitar), Desfazer e Sair. No menu a tela fica toda escura. `career_editor_shots_runner` confere o menu, o Aleatório e o Desfazer.
- Arte das competições no topo da ficha (`CompetitionArt`, troca `Ringside.backdrop` no `fighter_screen`): a competição do atleta (contrato do UFC, liga com contrato, a liga de verdade das regionais por `vida.liga_real`, a luta marcada ou a última) dá o painel escuro da casa, um campo chapado na cor de destaque atrás do lutador, o palco de frente em linhas (octógono; decágono da PFL; hexágono; ringue do RIZIN; jaula redonda do ONE), o logo oficial grande em marca-d'água, o logo pequeno no canto e o filete da casa embaixo. Campeão: linhas e filete dourados. Sem degradê, brilho nem cone de luz.
- Testes que a 3.24.0 tinha quebrado e esta conserta: `real_photos_test` confere à parte o elenco regional sem estudo de retrato; `ufc_start_probe` aceita regional sem ficha do UFC fora do UFC; `RealWorld._regional` dá vaga nova a todo atleta do ONE (os circuitos não perdem atletas na largada; antes faltavam vagas "M57").
- Capturas: `design_shots_runner` ganhou `15b_resultado_placa`; `perfil_runner` aceita `--abas=ficha --paginas=1`.
- Em aberto: a UFC Sans de verdade não pode ir no jogo; as manchetes antigas do Combate guardadas no save seguem com "×"; sete caracteres chineses já usados nas traduções faltam no recorte da Noto SC (o Android completa com a fonte do sistema); a arte das ligas fictícias usa as cores e a forma da marca (sem logo oficial). Não testado em aparelho.

## Rodada 140 de 15/12/2026 — CagePulse MMA 3.25.1 (versionCode 168) — Matchmaking pesa o caixa da liga

- A Action do PR 148 (3.20.0, rodada 134) reprovou depois da junção em `tools/scenario_test.gd`: no cenário "A liga quase falida" (caixa de US$ 1,2 mi) a liga quebrava na segunda semana. O "Completar" da carreira nova escolhia as lutas pela nota de casamento sem olhar a bolsa: o card da primeira semana saiu com US$ 3,46 mi de bolsa fixa contra 1,63 mi na 3.16.0, com o mesmo hype (as preliminares quase não somam no hype da noite).
- `Org.auto_fill` agora desconta `_cost_pen`: 10 × (bolsa fixa da tabela + metade da de vitória, dos dois) dividido pelo que a liga pode pagar por luta (um sexto do caixa, no mínimo US$ 60 mil). Liga rica quase não sente; liga apertada casa quem cabe no bolso. As Ideias de luta da tela não mudam (o presidente vê a bolsa na oferta).
- Saiu como 3.22.1/165 (PR 152) e foi renumerada para 3.25.1/168 ao juntar a 3.25.0 (PR 154), que já tinha usado o 165 e a rodada 137 ficou sem uso. Verificação: `check_scripts` 568 scripts, 0 erros; `scenario_test` 0 falhas; nesta correção, antes da junção: `world_sim` presidente, `slots_test`, `plan_test`, `swap_test`, `rival_test`, `real_world_test`, `ufc_start_probe`, `ufc_card_probe`, `ufc_contract_probe`, `tv_specials_probe`, `victory_probe`, impressão de 26 semanas igual, os três saves do presidente e o portão de dez anos do presidente, todos sem falha. `matchmaking_probe`: hype médio por luta 32,7 (igual), categorias por card 10,3.

## Rodada 139 de 15/12/2026 — CagePulse MMA 3.25.0 (versionCode 167) — Cabelo, barba, pele e ajuste fino pelas fotos

- Pedido do Murilo depois da 3.16.0: "Alcançar um NOVO nivel de qualidade na modelagem para ser muito mais próximo + tem que trazer o cabelo junto", "Rosto MUITO mais fiel", "até o corpo, tatuagens, TUDO". Saiu da 3.16.0 (`49a3485`), branch `claude/project-thread-jyeodj`, e juntou a 3.21.0 (`e3a63bb`, PRs 148 e 149) e a 3.24.0 do perfil (`a29d300`, PR 151, que já traz a 3.22.0 do PR 150). A 3.23.0/165 e a rodada 137 ficaram sem uso: o perfil fechou antes, então esta entra como 3.25.0/167. `Portraits.VERSION` 67.
- Camadas da foto (`PhotoLayers`, `scripts/generation/photo_layers.gd`): a foto é reduzida para 16 px entre as pupilas e lida numa grade presa aos olhos (49 × 57 pontos, de −3 a +3 na horizontal e de −3,5 a +3,5 na vertical, em distâncias entre as pupilas). Cada ponto vira 14 números e uma rede 14 → 32 → 5 (`data/modelagem/camadas.json`) diz se é fundo, cabelo, pele do corpo, pele do rosto ou roupa. Treino em `tools/modelagem/treinar_camadas.py` com o segmentador do MediaPipe como professor: 2,74 milhões de pontos de 3.089 imagens (fotos do elenco e retratos do jogo), 95,0% de acerto na validação. A mesma conta em Python (`tools/modelagem/grade.py`) bate com a do jogo (diferença máxima de 0,01 no mapa), cerca de 130 ms por foto no contêiner.
- Da grade saem o mapa do cabelo (12 × 9 casas), a barba (7 × 5), as cores (cabelo, barba, pele, em Lab), o couro aparente e o contraste com a pele. A foto em que o "cabelo" aparece longe da cabeça e só de um lado (fundo escuro confundido) não conta para o cabelo.
- Tabela do jogo (`data/modelagem/cabelos.json`, `tools/modelagem/tabela_cabelos.py`): os 448 cortes, 276 barbas, 22 cores e 25 tons de pele renderizados e medidos com a mesma grade, mais a reta de luz foto → jogo (14 atletas com tom conferido) e o viés de cabelo (53 atletas) e de barba (38) das fotos.
- Regras (`PhotoLayers.pick`, `PhotoModel.hair_from`): o corte muda só quando o nível muda (careca, raspado, curto, volume, longo; comprido no homem pede mais cabelo nos lados do pescoço) e escolhe entre cortes que a foto de frente separa (preso para trás só para elas). Cabelo claro que contrasta pouco não vira careca. A barba muda pela quantidade (mais barba com 0,12 de diferença, menos com 0,2; a sombra do pescoço só conta com barba cheia; sem bigode sozinho nem cavanhaques desenhados). Cor do cabelo e pele só quando as fotos concordam (claridade com diferença menor que 15 e 8) e a diferença é grande; a pele fica dentro da faixa da origem do atleta com 0,8 de folga (a luz da foto erra 2,3 tons na mediana).
- Ajuste fino do rosto: `fxf` no visual, 18 fatores (largura e altura do rosto, maxilar, maçã, têmporas, olhos, nariz, boca, lábios, sobrancelhas, queixo, testa) aplicados no fim de `FaceGen.features_finish`, entre 0,86 e 1,16. O quanto cada fator mexe nas 22 proporções foi medido renderizando 444 retratos (`tools/modelagem/jacobiano_fx.py`, bloco `fx` de `calibracao.json`); `PhotoModel.solve_fine` resolve por mínimos quadrados com prior depois dos eixos `an_*`. Menos encolhimento das medidas para a média (ganho entre 0,75 e 1,1).
- Elenco regravado (`data/world/modelos_foto.json`, 704 atletas, 1.241 fotos): `fxf` em todos, corte em 539, barba em 387, cor do cabelo em 408, pele em 474. Onde o estudo à mão já define o campo, a foto só vale por cima (lista `forca`, `RealPhotos.baked_forced`) quando discorda com folga: 22 cortes e 3 barbas, como o Khamzat (careca com a barba longa). Os oito revisados à mão (`REVIEWED` em `photo_model_bake.gd`) mantêm cabelo e barba do estudo, e os dez com visual editado de fábrica (`ed`, como Alex Pereira e Charles Oliveira) continuam com o visual deles.
- Boneco: a sonda `photo_model_probe.gd` mostrava o boneco "depois" sem o modelo porque `Fighter.from_dict(f.to_dict())` dividia o dicionário `vida` com o original e o `erase("real")` da cópia tirava o lutador do Mundo real. No jogo o boneco já recebia o cabelo novo; a sonda agora copia fundo (`duplicate(true)`). `--antes=gravado` compara com o que o jogo trazia gravado.
- Capturas: `imagens/3.25.0/fotos-cabelo-barba-1.png` e `-2.png` nos arquivos do projeto (foto com os pontos, retrato e boneco na 3.16 e agora, 11 atletas).
- Em aberto: corpo e tatuagens pela foto não entraram (a grade vai só até o queixo; tatuagem continua pela tela "Tatuagem desta foto"); a cor do cabelo e a pele dependem muito da luz da foto; Amanda Nunes e outras com o cabelo preso em trança ainda saem de cabelo solto; o ajuste fino muda o rosto de 4% (mediana) a 8% (90% dos atletas). Não testado em aparelho.

## Rodada 138 de 15/12/2026 — CagePulse MMA 3.24.0 (versionCode 166) — Perfil de jogo de luta, elenco regional real, carreiras de verdade das outras ligas e páginas das ligas

- Pedido do Murilo: "perfil dos atletas menos vibe coded e mais jogo de luta msm. tipo EA Sports UFC e UFC Undisputed 3 ou seja menos textos e mais visual e mais organizado e menos info de editor (que é interna e nao deveria aparecer) ou das infos oficiais, já que é integrado no jogo + aumentar o numero de lutadores reais + [...] temos que ter telas personalizadas e com artes para cada liga... mas sem coisas desnecessarias". Depois, pela outra frente: "Para os caras do One e outras ligas, coloque o historico e refine os atributos, estilos, personalidade, etc... pendentes." Saiu da 3.16.0 (PR 147, `49a3485a`) na branch `claude/project-thread-caiqsp` e juntou a 3.21.0 (PR 149) e a 3.22.0 (PR 150, `dd14f184`). A 3.23.0/165 (rodada 137) ficou combinada com a frente dos retratos (cabelo pela foto); quem entrar depois junta a outra antes do PR. Código menor depois de um maior não atualiza no Android.
- Perfil (`fighter_screen.gd`): no topo, nota geral (`_ratings`, quadrado na cor do nível) e as três notas Em pé / Agarrada / Físico com barra, os três números por método (`AthleteKit.counters`) e a forma recente em quadros (`_form`, a mesma sequência de `AthleteKit.recent_results` usada no ranking). O cartel sem "(V-D-E)". "Como luta": arquétipo, cinco notas (três verdes, duas vermelhas), ponto fraco, arte de base e **Golpes marcantes** (`_signature_strikes`: `RealRep` ou o golpe da casa). Físico em grade (altura, envergadura, peso, base, corte, forma física). Saíram: "Retrato e estatísticas / Ficha publicada", o bloco "Estilo e histórico real" com a ficha pública, medidas "estimadas", o parágrafo do arquétipo, a linha de filmagem, as três barras de grupo, "No UFC:" com números do UFCStats, "Melhor em" (repetia as notas), o golpe da casa repetido na noite de luta, entrada/ritual/voz, descrições do dom e do temperamento, "Como chegou: já era do elenco", "Cartel do jogo…", "Histórico da simulação…", notas explicativas de habilidades e da evolução ("Nível geral pela idade", "A parte apagada…", "Só para quem você segue").
- Carreira: o bloco "No UFC" com UFCStats e "Últimas no UFC" saiu (`AthleteKit.archive` apagado, era o único uso; tirado também de `profile_shots_runner`). As lutas ficam em uma linha cada (`AthleteKit.rtm_line`: "R2 · 2:00 · Finalização (triângulo)"), sem "contra"; `rtm_hist` apagado. Treino: foco do camp e foco do treino mostram a explicação só na opção escolhida (`UIKit.option_grid(..., help_on_pick)`); "Na noite da luta" sem "neste ritmo".
- Mais lutadores reais: `data/world/elenco_regional.json` (722 atletas de ONE 67, KSW 121, Oktagon 233, ACA 216, RIZIN 85; nome, apelido, país, cartel de MMA, nascimento e altura quando a lista traz, campeões marcados), gerado por `tools/elenco_regional.py` a partir das listas "List of current … fighters" da Wikipedia em inglês (texto cru), sem quem já está no `mundo_real.json` ou na história real. O ONE usa os mesmos nomes de categoria do UFC (peso hidratado uma faixa acima). Ordem: campeões, ONE, melhor cartel.
- `RealWorld._regional` (só no elenco do jogo, depois da PFL): cada linha toma o lugar de um gerado livre da categoria (fora da fila do UFC e da equipe do jogador), de preferência do mesmo país, mantendo id, nível e rating; acabadas as vagas, até `REGIONAL_EXTRA` (12) atletas a mais por categoria, com a meta de reposição `_pool_` subindo junto. Marca `vida.liga_real` (e `liga_real_c` para campeão). Os do ONE assinam com a liga asiática (`zen`) no nível da PFL (78 − 1,6 × posição) e o campeão de verdade fica com o cinturão (`f.league.c`, lido em `Leagues.ensure`). Ficam fora de `RealWorld.count()` e do arquivo editável. Na carreira de teste entram 381 (38 no ONE); o mundo passa de 1.580 para 1.676 lutadores. Criar a carreira custa ~2 s a mais no PC (`FighterGenerator.make` → `VisualIdentity.assign` é o grosso); com 30 vagas a mais por categoria eram ~5 s e +22% por semana, por isso 12.
- Carreira de verdade das outras ligas: `tools/lutas_ligas.py baixar CACHE` busca cada atleta da PFL (linhas com `pfl` no `mundo_real.json`) e do elenco regional na busca da ESPN (`site.web.api.espn.com/apis/common/v3/search`) e guarda a página de histórico (`espn.com/mma/fighter/history/_/id/ID`, JSON `window['__espnfitt__']`); `montar CACHE` grava `data/world/lutas_ligas.json`: chave "Nome|Sobrenome" → id da ESPN, nascimento, altura, envergadura, equipe, apelido, país e as lutas no formato de `lutas_ufc.json` (o adversário ligado pela chave só quando a mesma luta está nos dois lados, conferido pelo id da ESPN). A ESPN marca empate e sem resultado com "D"; o texto separa (sem texto = sem resultado). Recusa a lista que passa do cartel do elenco (homônimo ou cartel velho) e a lista parcial de outro país. Resultado: 340 de 796 atletas, 5.133 lutas, 8 recusados (Khadis Ibragimov, Ibragim Magomedov, Machi Fukuda...). O cache cru fica fora do repositório.
- No jogo (`RealBouts`): `raw` usa o UFCStats e, sem ele, a carreira da ESPN pela chave `vida.ligas`; `opponent` indexa as duas chaves; `tier_of` põe UFC na liga (2), PFL/Bellator/ONE/RIZIN/KSW/Oktagon/ACA/Cage Warriors/LFA e outras grandes no circuito (1), o resto regional; `complete` diz se a lista cobre a carreira; `fit_record` acerta o cartel (lista inteira: o cartel dela; parcial: cada tipo com ao menos as de verdade e o resto na proporção sorteada); `migrate` dá a carreira aos saves antigos do Mundo real sem mexer em atributos. `PastFights` não mudou: as de verdade entram como as do UFC e o que falta é sorteado antes da estreia.
- Refino pelo cartel (`RealWorld._with_league`, `_temper`, `RealRep.apply` com `_rep`): a linha escrita sempre prevalece; a ESPN completa nascimento, altura, envergadura e apelido; a equipe vira academia de verdade quando bate com uma do jogo (sem caixa, acento, "Team"/"MMA"/"FC"), e as equipes da ESPN com dois ou mais atletas do elenco viram academias novas (`_league_gyms`, reputação a partir de 62: Ankos MMA, Lakay MMA, SBG Ireland, Tiger Muay Thai, Japan Top Team...). Pontos fortes (`perfil`): potência pelos nocautes, finalização, chutes e clinch pelas armas dos nocautes, por cima pelo ground and pound, por baixo pelas finalizações de guarda, cardio pelas vitórias em cinco rounds, defesa de finalização e defesa fracas pelas derrotas. Repertório: finalizações (`s`), golpes marcantes pelas armas dos nocautes (`gol`), golpe da casa, estilo de jogo (finalizador, nocauteador, pressão no chão) e coração/queixo em percentis dentro deste elenco (`_grit`). Traço: frio (três cinturões ou campeão com dois), matador, showman, guerreiro (30 lutas), cauteloso ou estrategista, no lugar de um sorteado sem formar par que não combina. Os regionais com carreira entram antes dos sem carreira na disputa por vaga (`_regional`). Quem tem a lista inteira chega com a última luta na data de verdade (no máximo um ano parado).
- Páginas das ligas (`competition_screen.gd`): a ficha em `competicoes_reais.json` ganhou `elenco` (KSW, Oktagon, ACA, RIZIN, ONE); sem noite no calendário a página mostra **Elenco** (campeões de verdade e depois o nível) e a aba de atletas abre com ele. Saíram a linha "Fonte: …" das regras, "Eventos numerados…" da estrutura (UFC, Cage Warriors, RIZIN) e a estrutura mostra no máximo três linhas.
- Capturas: `design_shots.gd -- --runner=perfil_runner --out=DIR "--nomes=Alex Pereira,Islam Makhachev"` (carreira do Mundo real, cada aba do perfil rolada em páginas).
- Verificação (sobre a 3.22.0): `check_scripts` 569 scripts, 0 erros; `real_world_test --semanas=8` (381 regionais, 67 no ONE, três campeões do ONE com o cinturão; 339 carreiras da ESPN no mundo, 131 inteiras, 636 lutas ligadas dos dois lados, cada histórico com uma luta por luta do cartel); `world_sim --weeks=52` nos dois papéis; os 11 saves de `tests/saves`; impressão do mundo fictício igual (`6f8c8e064914be0f semanas=26 lutas=616`); `fight_soak --n=60` (KO 18,2%, TKO 8,9%, finalização 15,8%, decisão 54,4%); `competition_tv_probe` 414 combinações em 7 formatos; `athlete_files_runner` 4.935 verificações; rival, espaços, troca e cards do UFC. APK assinado com a chave de teste (9315de2c).
- Em aberto: 456 dos 796 atletas não estão na ESPN (sem carreira, o cartel segue sorteado); a ESPN cobre só parte dos eventos regionais (lista parcial: o resto é sorteado antes); a equipe de quem treina sozinho numa academia pequena fica numa inventada; o rosto dos regionais é sorteado pelo país (Roberto Satoshi Souza saiu com rosto africano; a foto e "Modelar boneco pelas fotos" corrigem um a um); os regionais lutam nas promoções do país da vaga, não necessariamente na liga de origem (um inglês do Oktagon pode lutar na ACA); 341 linhas do arquivo não cabem; a ficha do ONE de `perfis_ligas.json` segue só no diretório. Não testado em aparelho.

## Rodada 136 de 15/12/2026 — CagePulse MMA 3.22.0 (versionCode 164) — Postura na luta e melhores momentos

- Pedido do Murilo: "refinar melhores momento e velocidade dos melhores moimentos" e "refinar movimentaçao dos atletas tbm, estão curvados andando igual caranguejo". Saiu da 3.16.0 (`49a3485`) e juntou a 3.20.0 (PR 148) e a 3.21.0 (PR 149, históricos, `e3a63bb`), branch `claude/project-thread-cbowjz`. As versões 3.17.0 a 3.19.0 seguem reservadas para as frentes em andamento; esta entra como 3.22.0/164. Não muda o desenho do retrato.
- Postura (`Rig2D.GUARDS`): a guarda de MMA, boxe, kickboxing, dutch, karatê, wrestling, greco, sambo e jiu-jitsu ficou mais alta e com o tronco mais em pé (MMA: agachamento 0,18 → 0,11, tronco 12° → 8°; wrestling 0,44/34° → 0,25/19°; jiu-jitsu 0,34/31° → 0,21/17°), quadris das pernas um pouco mais fechados e joelhos só destravados. A troca de nível (`_stance_raw`, `low`) afunda menos (tronco 4,5 → 3,0 e agachamento 0,075 → 0,045 por unidade).
- Causa do "caranguejo": em `Rig2D.joints`, com os pés plantados, o quadril descia até a perna alcançar a lona no pé de trás, mas o pé de trás apoia na ponta (o `heel` do apoio). A conta agora desconta a ponta do pé de quem está atrás do quadril (`toes`). Antes o quadril descia cerca de um décimo da perna e o joelho da frente fechava a ~120°.
- Na movimentação (`FightStage2D._upright`, só nos atos `""`, `move`, `pausa` e `estudo`): agachamento, tronco e joelhos acima da guarda + uma folga (`UPRIGHT_BAND`) são comprimidos. Quem está machucado (balançado, corpo ou perna castigados) mantém mais a curvatura.
- Medida (`tools/_tmp/stance_probe.gd`, removida; atletas de MMA misto): quadril 0,82–0,85 → 0,93–0,94 do comprimento da perna; afastamento dos pés 0,69–0,71 → 0,58–0,61 da perna; tronco 24–27° → 14–17°; joelho da frente 115–122° → 138–144°; joelho de trás 135° → 152°. Wrestler: tronco 23°, quadril 0,90.
- Cotoveladas no rosto (`FightStage2D._rise_to_elbow`): com o rival mais ereto, a última correção de `_fit_strike` baixava `y`, os pés se replantavam e a bacia descia quase uma coxa depois da mira (cotovelada subindo chegava a 1,12 U da cabeça, recuo a 1,01). Agora busca por bisseção a menor elevação em que o úmero, mirado do ombro final, alcança o contato (limite do salto 0,34), menos na cotovelada com passo, que mantém o apoio. Pior distância de cabeça no `strike_motion_probe`: 0,87 na 3.16 → 0,92 (chutes altos; as cotoveladas ficam abaixo de 0,80).
- Melhores momentos ao vivo (`fight_stage_2d.gd`, `REEL_MIN/LEAD/TAIL/SPEED`): o intervalo só repete um lance que valha (pontuação ≥ 1,2: golpe na cabeça com 30% de dano; knockdown vale 10), com 1,0 s antes e 0,85 s depois a 0,78× (antes 1,4/1,3 s a 0,42×), e a câmera lenta funda fica perto do contato (rampa de `_play_replay`). O bloco antes da decisão usa a mesma janela e só os rounds com lance forte; o destaque final ficou mais curto ([−0,45, +0,6] a 0,4×). Conta pela rampa: intervalo 8,6 → 3,6 s; antes da decisão, três rounds e o destaque 32 → 16 s, sem as transições.
- CagePulse TV (`replay_screen.gd`): botão de velocidade 1× → 2× → 0,5× (antes 1×/0,5× sobre 0,82×, o mais lento da luta). 1× é o ritmo real. `FightReel.climax(clip)` dá o peso do lance que fecha o recorte; se ≥ 3,4 (knockdown, nocaute, finalização encaixada, golpe que balança), esse último lance passa a 0,5× e volta ao ritmo quando o palco para. A sequência automática pula recortes fracos (< 1,6) quando a luta tem algum forte; "próximo lance" e "Rever" ainda mostram todos. O recorte descarta lances mais de 8 s antes do principal (fica com pelo menos dois) e a pausa entre recortes caiu de 0,85 para 0,45 s.
- Capturas: `/mnt/project-files/noite-de-luta/imagens/3.22.0/postura-antes-depois.jpg` (arena `--circuito`, MMA × MMA, três quadros antes e depois).
- Verificação: `check_scripts` 564 scripts, 0 erros; as 14 sondas de movimento do laço da CI (`style_motion`, `movement`, `strike_path`, `sole_contact`, `footwork`, `feet_scan`, `collision`, `pelvis`, `strike_motion`, `strike_reach`, `limb`, `impact`, `fight_study`, `fight_response`) sem falha; `reel_probe` (60 confrontos, 168 recortes), `reel_shots_runner --quick --tv-test`, `round_tv_runner` com e sem `--stoppage`, `tv_specials_probe` e `matchmaking_probe --seeds=1 --weeks=4` sem falha. O motor da luta não mudou (só o palco e a TV), então o mundo fictício anda igual. APK assinado com a chave de teste (9315de2c).
- Em aberto: o clinch continua como na avaliação da 3.11.0 (cotovelo por cima da cabeça, plum com uma mão, perna de trás quase em espacate na grade, troncos sobrepostos); a elevação das cotoveladas ainda passa pelo degrau de `grounded()` em `y = 0,12`, então o corpo sobe e desce em poucos quadros, como já fazia; capoeira e sumô não mudaram. Não testado em aparelho.

## Rodada 135 de 15/12/2026 — CagePulse MMA 3.21.0 (versionCode 163) — Históricos reais, trânsito entre ligas e peso-pena feminino

- Pedido do Murilo: "refinar os históricos, tem varios lutadores com histórico errado ou que lutou recentemente em competiçoes que eles lutaram há muito tempo atras... um exemplo é o deiveson figuredo", "tornar mundo mais vivo e fiel a realidade em relação a quem sai das competiçoes, entra ou vai pra outras... peso pena feminino bugado". Saiu da 3.16.0 (`49a3485`), branch `claude/project-thread-hatl0f`, e juntou a 3.20.0 (PR 148).
- Causa do Deiveson: `PastFights` só punha na liga as seis lutas de cinturão da história; as outras lutas reais viravam lutas inventadas em circuitos regionais, e as de "depois da liga" iam até a última luta sorteada (Jungle Fight em novembro de 2026). Agora `RealBouts` (`scripts/generation/real_bouts.gd`) lê `data/world/lutas_ufc.json` (`tools/lutas_ufc.py`, 645 atletas, 5.541 lutas) e `PastFights._build` usa as lutas reais; o resto do cartel fica antes da estreia no UFC. Lutas fora depois do UFC só para quem saiu há mais de um ano. `LeaguePast._division` pula quem tem arquivo. `RealWorld._put` acerta `last_fight_week` pela última luta real de quem segue no UFC.
- Trânsito: Contender Series semanal de agosto ao começo de outubro no elenco completo (`Promotions.dwcs_week`; antes, noites quinzenais em agosto e setembro, 9 contratos por ano); com contrato e luta no ano, a aposentadoria mensal cai para 55% e aos 42+ fica em 7% ao mês (antes 60%). `tools/transito_probe.gd` mostra o saldo por ano.
- Peso-pena feminino: no Mundo real o UFC não tem a categoria, mas o ranking mostrava "Cinturão vago", a disputa de título e "0 fora do UFC". Agora mostra "Sem cinturão no UFC" e a contagem certa; `Development._maybe_change_division` deixa quem vence descer para o galo.
- Testes: `historico_real_probe` (645 atletas, 0 falhas, 3.242 lutas com os dois lados batendo), compilar, mundo real, carreiras/contratos/eventos UFC, perfis reais, os 11 saves de `tests/saves`, mundo 52 semanas nas duas carreiras e `world_fingerprint` (mundo fictício sem mudança). Capturas: `tools/historico_shots_runner.gd`.

## Rodada 134 de 15/12/2026 — CagePulse MMA 3.20.0 (versionCode 162) — Matchmaking do presidente

- Pedido do Murilo: "Melhorar match making no modo promoter". Saiu da 3.16.0 (`49a3485`, ponta de `codex/ndl-197-luz`), branch `claude/project-thread-26sl19`. As versões 3.17.0 a 3.19.0 (códigos 159 a 161) ficaram para as frentes em andamento (retratos, perfil, atletas e animações); esta entra como 3.20.0/162. Não muda o desenho do retrato.
- Antes: `Org.suggestions` só olhava a distância no ranking e `Org.auto_fill` ("Completar", o card delegado e o atalho "Deixar com o matchmaker") sorteava a categoria e o lutador. A tela de marcar luta abria numa lista crua da categoria.
- `MatchIdeas` (`scripts/systems/match_ideas.gd`): nota de casamento por dupla (`rate`) = hype da dupla (`Hype.pair` com cinturão possível e o país da noite) + quão parelha é (chance pelo Elo, `odds`) + o que vale (cinturão, eliminatória entre dois do top 5, vaga no top 5, entrada no top 15) + história (rivalidade, revanche apertada, trocador × grappler por `game`, duelo da casa, prospecto × veterano, dois embalados, invencibilidade, a volta de quem ficou parado) + quem precisa de luta (parado há mais de 16 semanas) − desnível no ranking − favorito claro demais. Devolve etiquetas com tipo (cinturão, história, esporte, alerta). Nada sorteia: abrir a tela não muda o mundo.
- `MatchIdeas.board`: as lutas que o público quer numa noite, sem repetir lutador, no máximo duas por categoria na primeira passada e uma disputa de cinturão por noite (duas no numerado), descontando as já marcadas. Conta rápida (`quick`) separa as candidatas e só as ~40 melhores recebem a nota inteira (170 → 35 ms por quadro no contêiner).
- `Org.auto_fill` usa o quadro e escolhe a melhor luta descontando 9 pontos por luta já na mesma categoria; sem cinturão e, no calendário do UFC, só com a distância que o UFC aceita. `Org.suggestions` ordena pela nota; para o campeão soma a fila do cinturão (`Rankings.claim`) de todos os ranqueados.
- Tela Marcar luta (`book_screen.gd`): abre em **Ideias de luta** (cartões com os dois frente a frente, categoria, hype, ranking, "Parelha / Leve favorito / Favorito claro", barra vermelho × azul com a chance de cada um, até três etiquetas e o aceite das equipes; filtro por categoria). **Por categoria** é o caminho antigo, com o momento de cada atleta em etiqueta (`MatchIdeas.moment`: vitórias seguidas, parado há N semanas, derrotas seguidas, tem rival, invicto) e adversários pela nota, com a etiqueta que diferencia a luta. A oferta ganhou a barra de chances e as etiquetas. Peças em `scripts/ui/match_kit.gd` (`MatchKit`).
- Sonda nova `tools/matchmaking_probe.gd -- [--seeds=3] [--weeks=10]` (só usa Hype, Org e Elo, roda igual em versão antiga). Três sementes, 15 cards completados pelo "Completar": hype médio por luta 27,2 → 32,7; melhor luta do card 39,1 → 42,5; chance do favorito 57% → 54%; distância no ranking 2,4 → 2,1; lutas fora da regra de distância do UFC 5% → 1%; categorias por card 7,1 → 10,3; 26 → 35 ms por card.
- Capturas: `design_shots.gd -- --runner=matchmaking_shots_runner --out=DIR` (ideias, uma categoria, oferta, por categoria, adversários, card completado).
- Verificação: `check_scripts` 564 scripts, 0 erros; `world_sim --weeks=52 --role=presidente`; saves `1.38.0-presidente` e `1.55.0-presidente`; impressão de 26 semanas `6f8c8e064914be0f` (616 lutas), igual (o empresário não passa pelo matchmaker do presidente); portão de dez anos do presidente (ver PR); `president_shots_runner` sem erro.
- Em aberto: os textos novos (etiquetas, "Ideias de luta", "Por categoria") não estão nos catálogos de tradução, como metade do jogo hoje; o assistente do presidente (`assistant_desk`) usa `Org.suggestions` e herda a nota, sem tela própria; nada de luta de troca de categoria (superluta) nas ideias. Não testado em aparelho.

## Rodada 133 de 15/12/2026 — CagePulse MMA 3.16.0 (versionCode 158) — Rosto e boneco modelados pelas fotos

- Pedido do Murilo: usar o retrato para melhorar o rosto do lutador, buscar na internet várias fotos de rosto, corpo e tatuagem e modelar o boneco "o mais próximo possível". Buscar também em UFC, PFL, ONE e outros sites; ele permite usar fotos que não são livres, só para modelar. Saiu da 3.11.0 (`03351e6`), branch `claude/project-thread-jyeodj`, e juntou a 3.14.0 (PR 145) e a 3.15.0 (PR 146). As versões 3.12.0/154 e 3.13.0/155 não foram usadas. `Portraits.VERSION` 66.
- O boneco da luta, o corpo inteiro e o vestiário usam o mesmo rosto do retrato no Mundo real (`RealPhotos.model_look`: cabeça do retrato, corpo e tipo físico da ficha). Na 3.14.0, 732 dos 742 atletas reais tinham no boneco outra cara que a do retrato. Fictícios não mudam.
- Tudo no aparelho, sem serviço externo: `FaceFinder` (`scripts/generation/face_finder.gd`) roda a cascata Haar frontal do OpenCV (`data/modelagem/rosto_haar.json`, licença em `LICENCA_haarcascade.txt`) numa cópia de 256 px, cerca de 1,5 s por foto no contêiner. `FacePoints` acha 60 pontos com um regressor em árvores (Kazemi e Sullivan) treinado em `tools/modelagem/treinar_pontos.py` sobre 13.224 rostos do LFW com o MediaPipe como professor (`data/modelagem/pontos.bin`, 3,1 MB): erro médio 0,042 da distância entre os olhos na validação, 90% abaixo de 0,069. `PhotoModel` tira 22 proporções, giro, inclinação, qualidade e cores (pele, cabelo, barba, lábio, íris).
- Calibração (`tools/modelagem/calibrar.py` → `data/modelagem/calibracao.json`): regressão das proporções medidas em 1.800 retratos renderizados pelo jogo (`render_retratos.gd`) contra os traços do `FaceGen`, mais a distribuição real de 1.500 rostos do LFW. O solver leva cada proporção da foto para a escala dos retratos do jogo (z-score com ruído da medida) e acha os 16 eixos `an_*` por Gauss-Newton com prior; depois testa partes discretas (formato do rosto, olhos, nariz, boca, sobrancelha, queixo) quando não vêm do estudo à mão. Cabelo, barba, pele e olhos só entram quando o visual ainda não tem esses campos.
- Camadas: ficha < `data/world/modelos_foto.json` (704 atletas medidos em 1.242 fotos da ESPN e do Sherdog, `tools/modelagem/medir_fotos.py` + `tools/photo_model_bake.gd --medidas=…`, só completa) < `retratos_reais.json` (estudo à mão) < `user://modelos_foto.json` (botão no aparelho) < edição do jogador. A foto nunca vai para o save nem para o git.
- Fotos online (`photo_gallery_screen.gd`): seis fontes (UFC, PFL, ONE, ESPN, Sherdog e Wiki com as categorias do Commons) em `RealPhotoGallery`/`RealPhotoRequest`. **Modelar boneco pelas fotos** junta a foto local e até 18 imagens das fontes, mede em segundo plano (`WorkerThreadPool`), mostra antes e depois do retrato com as miniaturas usadas e grava no aparelho; **Desfazer modelo das fotos** volta. Fotos de corpo inteiro passam pelo estudo de corpo. **Tatuagem desta foto** abre a imagem no editor de tatuagem (`ink_reference_screen.gd` aceita `image` e `base_ink`) e grava a tatuagem no modelo do aparelho. Google Imagens e EA Sports UFC ficaram de fora: o Google não tem busca de imagens aberta e a EA só tem arte do próprio jogo.
- Retrato de referência (`photo_reference.gd`): com os pontos achados, as 11 guias se posicionam sozinhas e a nota da foto considera a qualidade dos pontos ("Pontos achados no rosto").
- Ferramentas: `tools/photo_model_probe.gd -- --fotos=PASTA --out=folha.png` (foto com os pontos, retrato 3.14, retrato pelas fotos, boneco 3.14, boneco 3.16), `tools/modelo_compare_sheet.gd`, `tools/modelagem/` (coleta, medida, treino, calibração, passo a passo em `data/modelagem/LEIAME.md`). Mudou o desenho do retrato? Refaça a calibração e o `modelos_foto.json`.
- Rede do contêiner da nuvem: ufc.com dá 403 e o Wikimedia quase sempre 429; ESPN e Sherdog respondem. No aparelho a busca usa as mesmas fontes do jogo.
- Verificação: `check_scripts` 560 scripts, 0 erros; importação sem erro; `real_photos_test`, `real_photo_gallery_test` (seis fontes), galeria-tela, `athlete_files_runner` (4.935 verificações), `competition_tv_probe` (414 combinações em 7 formatos), `real_world_test --semanas=8`, `face_proportion_probe` e `--fem` (8.800 rostos cada), `look_studio_runner` (15.653), `atelier_probe`, `ink_studio_probe`, `fight_soak --n=60` (KO 18,2%, TKO 8,9%, finalização 15,8%, decisão 54,4%, empate 2,6%), `world_sim --weeks=52` nos dois papéis e os 11 saves de `tests/saves`, todos sem falha. Impressão de 26 semanas `6f8c8e064914be0f` (616 lutas), igual à da 3.15.0: o mundo fictício não muda. APK assinado com a chave de teste (9315de2c).
- Em aberto: o efeito é visível mas contido, porque vários eixos chegam ao limite (o retrato real é mais comprido e de nariz maior que a média do gerador); o cabelo e a barba do estudo à mão não mudam pela foto (o Khamzat segue com cabelo); tatuagem do corpo só pela tela de tatuagem, sem achar sozinha na foto. Não testado em aparelho.

## Rodada 132 de 15/12/2026 — CagePulse MMA 3.15.0 (versionCode 157) — Competições reais e menus sem ornamento

- Pedido do Murilo: menus menos "vibe-coded", menus de cada competição a partir do site dela, lutas com o grafismo, a personalidade e o regulamento das competições de verdade, e a estrutura real de todas. Saiu da 3.11.0 (`03351e6`), branch `claude/project-thread-caiqsp`, e juntou a 3.14.0 (PR 145). Numeração: a frente de fotos (3.12.0/154, `claude/project-thread-jyeodj`) vai para 3.16.0/158 se entrar depois. As rodadas 129 e 130 ficaram reservadas e não foram usadas.
- `data/world/competicoes_reais.json` (gerado por um script fora do repositório, os dados são o que vale): 41 organizações do Mundo real com site, sede, cores do site (fundo, barra, tinta, destaque, painel), letra (peso, largura e inclinação da Saira mais parecida), menu na ordem do site, capa do evento (cartaz, cartão ou faixa), família de placar de TV, canal, patrocinador, formato do nome do evento ("CW {n}: {cidade}", "XTB KSW {n}", "RIZIN.{n}"), próximo número, cidades das noites de 2025/2026 com peso, regulamento (palco, cotoveladas, joelhada e tiro de meta no chão, julgamento por round ou pela luta, pesagem, rounds, VAR, ponto por peso, cartão amarelo, sem empate) e estrutura em frases. Fontes: sites oficiais (pesquisa no Chrome do Murilo), Wikipedia "2025 in Cage Warriors/LFA/Brave CF" e Sherdog. O UFC entra só para menu e estrutura; a identidade 1:1 dele continua em `UfcTv`.
- `assets/brand/real/`: 24 logos oficiais com variantes `_branco` (silhueta; Jungle e Hex pela luminância, para não virar borrão) e `_claro`. Origem e autorização em `FONTES.md`. Só aparecem no Mundo real.
- `RealOrgs` (`scripts/systems/real_orgs.gd`) é a porta única: `of(ident)` devolve a ficha (vazio fora do Mundo real ou para org/rival/reality/lgc), `dress` põe as cores do site na identidade, `look` monta o kit de marca (canal e lema sempre da ficha, para não vazar nome inventado), `font`, `logo/logo_on/canvas_logo/icon`, `event_title/hashtag/title_of`, `number_of`, `pick_city` (sorteio próprio, o do mundo anda igual), `apply_rules/rule_lines/stage_name`. Ganchos: `Promotions.identity/ident_of_name/circuit_ident/_league_ident/profile/series_mark/rules/rules_lines`, `OrgLook.of/title_font/mark`, `OrgBadge`, `RealWorld.activate` (cidade, ano e número das promoções nacionais), `Calendar.start_num` e `_continental` (número e cidade reais dos circuitos).
- Regras na luta: `Promotions.rules` aplica o regulamento da casa (ringue na RIZIN, sem cotoveladas no Superior Challenge, julgamento pela luta na RIZIN e no ONE, pesagem no dia na KSW). Na KSW quem perde o peso começa com um ponto a menos: `Career.engine_for` manda `missed` e `FightEngine._score_round` tira o ponto no primeiro cartão. `FightStage2D` usa gaiola circular quando a regra pede.
- Correção: noite continental agora é do circuito pelo nome (`Promotions.circuit_of_event`), não pelo país. Antes, as noites do circuito da Oceania em Sydney (Austrália é AFC no mapa) saíam com a marca, as regras e o cinturão do circuito asiático. Vale também para o mundo fictício: a impressão de 26 semanas mudou por isso (ver Verificação).
- Página de cada competição no Mundo real (`competition_screen.gd`, seção "Página no estilo do site"): barra com o logo, menu do site com as abas que o jogo sabe mostrar (Eventos, Campeões, Atletas, Regras, Sobre), capa do próximo evento no formato da casa (cartaz com os dois lutadores, cartão com contagem, faixa com hashtag), lista de próximos e resultados, regras em seis blocos mais "Diferenças das regras unificadas", e Sobre com ficha, estrutura e o promotor. Sem noite no calendário, mostra quem manda na casa.
- Na luta: `CompetitionTV` ganhou a família `FINE` (barra fina da Cage Warriors) e lê a família da ficha; logo oficial na lona, na grade e no canto da TV (`_brand/_brand_w/_brand_tv/_brand_mat`, sem passar por `OrgMarks.logo`, que faria o palco achar que é UFC); placas da grade e da lona com o patrocinador e o site da casa (`_ads`, sem o símbolo inventado), a lona com o site e o replay com o canal.
- Menus sem ornamento (AGENTS.md atualizado): saíram os cortes "///" do botão principal (`Ringside.corner_marks` apagado), da barra de cima, da aba ativa, do título de seção e da faixa preta (`UIKit.ink_card`). `Ringside.poster` (frente a frente, banner da equipe) e `Ringside.backdrop` (busto do perfil, rankings, talentos, elenco UFC) ficaram chapados, sem listras, trama ou anéis. As capas de evento das páginas reais não têm brilho, trama nem degradê.
- Capturas: `design_shots.gd -- --runner=competicoes_reais_runner --out=DIR [--only=paginas|tv]` (carreira do Mundo real, diretório, páginas de 12 competições e placares de seis noites). `tools/competition_tv_probe.gd` cobre 7 famílias.
- Verificação: `check_scripts` 553 scripts, 0 erros; `competition_tv_probe` 7 famílias sem falha; `real_world_test --semanas=8`; `world_sim --weeks=52` nos dois papéis; os 11 saves de `tests/saves`; `fight_soak --n=60` (KO 18,2%, TKO 8,9%, finalização 15,8%, decisão 54,4%, empate 2,6%); `rival_test`, `slots_test`, `swap_test`, `ufc_card_probe`. Impressão de 26 semanas `6f8c8e064914be0f` (616 lutas), igual em série e em paralelo. Com `circuit_of_event` desligado volta a `8078b456f761eb1a`: a única mudança no mundo fictício é a correção do circuito.
- Em aberto: 17 organizações sem logo oficial (Shooto, Future, Imortal, Fury, Contenders, Caged Steel, FEN, Eagle, RCC, Ares, FMD, TKO, Alash, WWFC, Levels, Cage Titans, Road FC) usam a marca desenhada nas cores do site; patrocinadores só em texto; decágono da PFL, hexágono da Hex e a gaiola da KSW desenhados como octógono; formato 10 + 5 minutos da RIZIN e o novo formato 2026 da PFL só no texto; sem pisão na animação; Eternal (Austrália) continua no circuito da Oceania com sede no país do circuito asiático, então as cidades reais dela não entraram. Não testado em aparelho.

## Rodada 131 de 15/12/2026 — CagePulse MMA 3.14.0 (versionCode 156) — Repertório individual dos atletas reais

- Pedido do Murilo: refinar estilo, atributos, movimentação e golpes dos 742 atletas do Mundo real. Saiu da 3.11.0 (PR 144, `03351e6`), branch `claude/project-thread-hatl0f`. Numeração combinada com as frentes paralelas (3.12.0/154 fotos, 3.13.0/155 competições): quem integrar por último refaz o número.
- `tools/repertorio_real.py PASTA_CSV [--write]` lê os CSVs do UFCStats (mesma revisão de `ufc_sample.py`) e gera `data/world/repertorio_real.json` para 645 atletas: alvo (cabeça, corpo, perna), posição (distância, clinch, chão), golpes por minuto, marcas do repertório pelos percentis do elenco, armas dos nocautes e finalizações das vitórias, estilo de jogo quando os números são claros (292 atletas) e movimento do palco. Com `--write`, o elenco ganhou 189 `perfil` pelos números, 29 escritos à mão (PFL e quem não tem amostra), 22 trocas de `estilo` "mma" quando o sinal era forte (13 wrestling, 6 bjj, 2 kickboxing, 1 muay thai) e `golpes` marcantes de 128 atletas (`GOLPES` e `SEM_AMOSTRA` no script). O que já estava escrito não muda.
- `RealRep` (`scripts/generation/real_rep.gd`) guarda o repertório em `vida.rep` na criação do Mundo real (`RealWorld._put`) e nos saves antigos (`GameWorld.from_dict` → `RealRep.migrate`). O motor só lê no `setup`: `Archetype.of` usa o estilo de jogo real, `Archetype.profile` soma marcas, multiplica golpes de escola, golpes marcantes e finalizações, e põe `zone` (peso por alvo) e `pace` (cadência) no perfil; `FightEngine._strike_table` e `_rate` aplicam. Lutador fictício não tem `rep`, então a impressão do mundo segue `8078b456f761eb1a`.
- Coração e queixo deixam de ser sorteio para quem tem quatro lutas ou mais no UFC (`RealRep._grit`): coração pelos triunfos tardios, depois de knockdown e em cinco rounds; queixo pelos nocautes e knockdowns sofridos (Merab passou de coração 50 para perto do topo). Só em carreira nova; saves antigos recebem o repertório sem mexer em atributos.
- No palco, `Rig2D._manner_of` mistura cadência, quique, pêndulo e inclinação do tronco (`lean`) de `RealRep.motion` só para quem tem números. A pressão fica no plano do motor: mexer em `manner.press` muda o espaçamento e reprova `tools/sole_contact_probe.gd`. A ficha (Como luta → Todos os atributos) mostra os golpes marcantes, a linha "No UFC" e as finalizações do repertório pessoal.
- `tools/repertorio_probe.gd` coloca os 368 atletas com seis lutas ou mais no motor (10 lutas cada) e mede a correlação de postos com o UFCStats. Na 3.11.0 a média era 0,29 (ritmo 0,22, corpo 0,02, perna 0,21); agora fica perto de 0,52 (ritmo 0,53, cabeça 0,63, corpo 0,49, perna 0,49, quedas 0,64, finalizações 0,47, controle 0,47, knockdowns 0,34). Capturas da ficha: `design_shots.gd -- --runner=repertorio_shots_runner`.
- Em aberto: knockdowns ainda dependem mais da potência do que da marca `power`; as médias do jogo (corpo 31%, quedas 6,7 por 15 min) são do motor e não foram recalibradas; os 74 da PFL só têm repertório pelo estilo, perfil e golpes escritos. Não testado em aparelho.

## Rodada 128 de 15/12/2026 — CagePulse MMA 3.11.0 (versionCode 153) — Atletas e identidade das ligas

- Em Elenco UFC → Perfis reais, procure por nome, categoria, país ou equipe. O filtro Visual reúne Rose Namajunas, Valentina Shevchenko, Alex Pereira, Charles Oliveira, Ilia Topuria, Islam Makhachev, Alexa Grasso e Natália Silva. A aba Visual coloca foto local, retrato, corpo e guarda lado a lado. Cada atleta tem semente, proporções, cabelo e traços revisados a partir das referências enviadas. O estúdio inclui seis novos desenhos editáveis, entre eles o T coroado, as asas com pinheiros e o rosário. Cache de retratos 65.
- Foto oficial busca também a pose de busto quando a página oferece as duas imagens. Baixar fotos só busca retratos pendentes. A ficha histórica mantém a fonte e a data de consulta. São 980 links de retrato no catálogo (846 UFC com convidados e lendas, 74 PFL e 60 ONE). Há 17 lendas sem fonte confirmada. As imagens são opcionais e não são distribuídas no APK.
- Na base de 15/12, 683 fichas UFC, 74 PFL e 60 ONE. UFCStats até 12/12, 5.692 participações com dados por round para 673 atletas. A aba Golpes separa alvo e posição, e Grappling mostra tentativas, defesa e controle. Dois cartéis UFC divergentes ficam fora das fichas publicadas. O ONE mostra apenas MMA na liga, com a categoria da última luta consultada. É um catálogo, sem criar inscrições na carreira. A PFL separa o total profissional do cartel na liga e omite dois totais locais inconsistentes.
- A geração oficial lê os métodos de vitória quando a soma bate com o cartel, as datas e os vínculos com UFCStats. Os novos perfis do elenco entram na abertura de uma carreira padrão. O editor, os arquivos importados e o histórico de saves continuam independentes. Coleta reproduzível com os extratores em tools/ufc_estatisticas.py, tools/estatisticas_ligas.py e tools/real_photo_catalog.py, usando os insumos descritos em cada script.
- A PFL destaca chave, fases e prêmio nas sedes e no evento. O ONE mostra campeões, desafiantes e recinto. Sedes, cartazes e grafismos de transmissão têm variações por competição. CompetitionTV compartilha seis famílias visuais fora do UFC entre o palco 2D e a câmera 3D. O teste de placares cobre 288 variações e athlete_files_runner confere fontes, filtros, estatísticas, preservação dos registros e telas dos oito atletas.

## Rodada 127 de 15/12/2026 — CagePulse MMA 3.10.0 (versionCode 152) — Mercado do UFC e olheiros

- Em Mercado ou nas seções, abra Buscar talentos. No Elenco UFC da carreira, Mercado do UFC leva à mesma tela com a categoria selecionada. O Mundo real com elenco ampliado tem candidatos, fim de contrato, ex-UFC, elenco e até 160 movimentações com o motivo de cada decisão. A presidência pode contratar para quatro lutas ou dispensar quem está disponível. As ofertas para os atletas da academia continuam passando pelo empresário.
- Em `Promotions`, a forma recente considera a força dos adversários, resultados apertados, substituições, pesagem e tempo de contrato. Para voltar após uma saída, o atleta precisa passar 26 semanas fora e vencer duas vezes ou ganhar uma luta e ter cinturão regional. O Contender Series pode terminar a noite sem oferecer contrato a todos os vencedores. São critérios da simulação. No ensaio de 52 semanas de 2027, o UFC passou de 647 para 612 contratos, com 93 estreantes, 2 retornos, 172 renovações e 130 saídas.
- Em `Scouting`, as duas vagas de observação são compartilhadas entre estudos individuais e viagens. A viagem custa de US$ 250 a US$ 1.850, conforme a distância. O relatório considera as lutas realizadas e as surpresas do card. Um cancelamento devolve o valor uma vez. Buscar por país não confunde o nome do país com uma escola de luta. O filtro Estilo consulta as duas bases.
- `circuit_names.json` traz nomes para Cuba, República Dominicana, Porto Rico, Belarus, Canadá, Índia e Taiwan. A geração combina idade de estreia, formação, cartel amador e profissional. A escola escolhida no editor influencia o cartel e os atributos. O Mundo real mantém os 647 contratos iniciais e reforça a oferta de profissionais regionais. O resultado de 26 semanas mudou para `8078b456f761eb1a` com 619 lutas.
- Os retratos usam a versão 64 do cache, com ajustes nos olhos, mandíbula, linha do cabelo, iluminação e barba. No palco 2D, `FabricDynamics` acompanha a cabeça e o quadril, com resposta diferente por penteado, tecido e umidade. `FallDynamics` leva em conta o apoio dos pés, impulso, atrito e grade. A transição para o nocaute preserva a pose do impacto. No overhand a curta distância, o quadril abre espaço para o arco da luva e retorna com o recolhimento do braço. A prova de alcance cobre 274 contatos. A transmissão testa em separado o intervalo após o gongo e a luta encerrada aos 42 s, que segue direto ao resultado.
- No Mundo real, PFL e ONE receberam desenhos vetoriais próprios com base nas referências enviadas, cinturões, cartazes, placar e arenas. Para o ONE o jogo escolhe ringue em Bangcoc e Tóquio e grade circular nas demais sedes identificadas. A presença da grade afeta o combate. As demais regras da liga e as identidades fictícias foram preservadas.
- Para conferir, use `tools/ufc_contract_probe.gd`, `tools/athlete_generation_probe.gd`, `tools/cloth_motion_probe.gd`, `tools/arena_probe.gd`, `tools/ragdoll_probe.gd` e `tools/design_shots.gd -- --runner=talent_runner`. O último percorre os dois papéis, testa a volta do save durante uma viagem, o reembolso e o filtro de brasileiros sem equipe.

## Rodada 126 de 15/12/2026 — CagePulse MMA 3.9.0 (versionCode 151) — Elenco do UFC

- O menu inicial, as seções, o UFC e os rankings dão acesso a Elenco UFC. Em `ufc_roster_screen.gd`, as abas de ativos, top 15, campeões, peso por peso, agenda e inativos usam o retrato esportivo local de 15/12. Há busca por nome, apelido, país e equipe, filtros de categoria, ordenação e ficha com forma recente e próxima luta. Em uma carreira, a lista também permite consultar a situação de cada contrato e abrir o perfil do jogo.
- `ufc_directory.gd` separa o recorte público da simulação. Foram conferidas 683 fichas, com 662 ativos, 18 inativos e três aposentados. Dos ativos, 15 estão só na consulta. Os rankings da imprensa e do Meta têm datas próprias. Preservam empates e atletas em mais de uma divisão. A ficha avisa sobre a divergência no cartel de Guskov. Fontes do [elenco](https://www.ufc.com.br/athletes), dos [rankings](https://www.ufc.com.br/rankings) e dos [cards](https://www.ufc.com.br/events). A consulta funciona offline e não se atualiza sozinha.
- As carreiras novas do Mundo real padrão começam com 647 contratos no UFC em 11 divisões nos dois cargos. Ajustes no gerador, rankings, cinturões, elegibilidade e montagem de cards. A divisão feminina até 66 kg continua disponível fora do UFC. As mudanças de elenco inicial preservam carreiras em andamento e bases personalizadas.
- `calendar.gd` traz as nove primeiras datas e sedes de 2027, conferidas com o [Sherdog](https://www.sherdog.com/organizations/Ultimate-Fighting-Championship-UFC-2/recent-events/1). A agenda de consulta reúne 47 lutas em seis eventos até 20/02, com disputa de título e interino. `ufc_card.gd` liga a tela do evento ao card divulgado. O jogo continua negociando suas próprias lutas.
- Para atualizar as fichas, liste as páginas com `python3 tools/ufc_ativos.py --listar`, salve os HTML em PASTA e rode `python3 tools/ufc_ativos.py PASTA --consulta 2026-12-15 --gravar`. Para os rankings use `python3 tools/ufc_rankings.py /tmp/br.html --consulta 2026-12-15 --ingles /tmp/en.html` com as duas páginas locais. Ajuste as datas para a coleta.
- Testes adicionados à integração em `tools/ufc_start_probe.gd`, `tools/ufc_card_probe.gd` e `tools/ufc_roster_runner.gd` (via `design_shots.gd -- --runner=ufc_roster_runner`). Validados os dois cargos, retomada, simulação de dez anos e telas em retrato e paisagem. Falta validar em aparelho Android.

## Rodada 125 de 15/12/2026 — CagePulse MMA 3.8.0 (versionCode 150) — Circuitos e cinturões

- Empresário → Circuito mundial → Agenciar procura até quatro vagas reais de três a nove semanas à frente. A casa considera público local, ranking, equilíbrio e rivalidade. A proposta combina garantia e bônus. Recusa bloqueia aquela dupla por seis semanas. A tela confere disponibilidade e valores novamente ao enviar e só então consome o sorteio.
- Presidente → Organização → Divisões abre eliminatórias, defesas, unificações e títulos vagos ou interinos. O vencedor elegível de uma eliminatória tem 20 semanas de preferência. A organização protege a vaga ao completar o card. Cumprir ou retirar a preferência afeta o apoio dos sócios. O registro opcional fica em `w.support.eliminators`.
- Agenda e Resultados abrem as noites do mundo por circuito. Títulos acompanha os campeões, a fila e as chaves da temporada. Na liga asiática, a ordem de seleção para uma disputa combina rating e até três resultados da própria casa nas últimas 52 semanas. Não há sorteio ao navegar.
- Boxe → Carreira tem eliminatória, defesa obrigatória, propostas com garantia, bônus ou TV e camps de 5, 8 ou 12 semanas. A cronologia guarda até 128 resultados por categoria, separada dos clipes. No intervalo, o córner lê as ações do round e pode ajustar guarda, ritmo e cuidado. Amarrações repetidas podem render advertência e desconto. Partidas antigas do arquivo .cpb mantêm a lógica de replay anterior.
- A profundidade e os apoios na freada, na saída da grade e no giro agora variam com a carga. Os calções acompanham o movimento da perna e têm detalhes por distância de câmera. Cordas e grade reagem ao lado pressionado. A identidade de luz, lona e LED muda por competição e por tipo de luta de boxe.
- Verificações específicas em `tools/org_divisions_probe.gd`, `tools/design_shots.gd -- --runner=circuit_runner`, `boxing_world_probe.gd`, `boxing_match_probe.gd`, `movement_probe.gd` e `fabric_dynamics_probe.gd`. Para capturar exemplos, rode o circuito com janela e acrescente `--out=DIR` depois de `--runner=circuit_runner`.

## Rodada 124 de 15/12/2026 — CagePulse MMA 3.7.0 (versionCode 149) — Contato e danos

- Em `fight_stage_2d.gd`, a extensão de socos e cotoveladas considera a superfície do alvo e o tamanho da luva. Alternar as mãos, repetir o jab e voltar de uma defesa têm tempos diferentes. Chutes e joelhadas ao corpo acompanham a altura do tronco, inclusive no clinch. A pressão na panturrilha segue a canela.
- A cabeça reage à trajetória e ao ponto de contato. A qualidade e a energia transferida mudam a resposta do corpo. Em `fight_engine.gd`, os raspões perdem força, a defesa absorve carga e o dano no tronco afeta o fôlego. O ajuste altera resultados futuros no MMA. Atualizada a referência de 26 semanas em `tests/mundo_26sem.txt`.
- `fight_damage.gd` e `boxing_match.gd` distinguem supercílio, maçã do rosto, nariz e lábio. No boxe, a simulação continua usando os mesmos sorteios para reproduzir as lutas salvas. O placar acompanha o lance exibido. O mapa mostra o que já ocorreu, inclusive ao retomar do intervalo ou abrir uma reprise. A curva de sangramento respeita rounds de dois, três ou cinco minutos e a opção de exibição de sangue.
- Em `rig2d.gd`, contusões, inchaço, cortes e filetes se distribuem pela pele conforme a região. Nova luz nos músculos e nos calções. O palco e `stage_fx.gd` ajustam reflexos na lona, sombras de apoio, cordas, grade e área externa do ringue.
- Sondas ampliadas em `tools/` para contato, mapa de danos, braços e pernas, além da retomada do boxe. Em 140 encaixes de mão e cotovelo, três defesas ainda ultrapassaram o desvio geométrico de 0,10 unidade do modelo. Verificação visual com OpenGL por software. Falta validar em aparelho Android.

## Rodada 123 de 15/12/2026 — CagePulse MMA 3.6.0 (versionCode 148) — Boxe, golpes e expressões

- No menu inicial, Boxe abre um circuito próprio com 112 atletas fictícios em seis divisões masculinas e duas femininas. Há carreira com qualquer atleta, treinos, propostas, recuperação, bolsas, rankings e cinturões. Cada noite movimenta as oito divisões. Em Exibição, escolha os dois cantos e a distância sem alterar o cartel.
- Em `boxing_match.gd`, o relógio, os socos, as defesas, a separação do clinch, o desgaste e a contagem alimentam a transmissão e três cartões independentes. A luta é simulada. Dê instruções ao seu canto antes de cada round ou simule o restante. Ampliar abre a visão horizontal com placar. A CagePulse TV dentro do boxe guarda as dez lutas mais recentes da carreira e as 16 lutas paralelas da noite mais recente. A reprise usa os dados da pesagem, a semente e as instruções originais.
- `boxing_world.gd` grava uma carreira em `user://boxe.cpb` com verificação de integridade e cópia anterior. A marcação e os rounds concluídos permitem retomar do último intervalo. A engrenagem do Boxe oferece exportação e importação .cpb. Os três espaços de MMA mantêm o formato da 3.5.0.
- Em FightStage2D, Rig2D e StyleMotion, o jab volta direto à guarda. Diretos, ganchos, esquivas e passos usam o apoio das pernas e a rotação do tronco. Nos chutes do MMA, mudam a preparação, o giro do pé de apoio e a recuperação conforme a técnica. O boxe usa luvas fechadas, botas, ringue com quatro cordas e contagem do árbitro.
- Os retratos ajustam abertura dos olhos, pálpebras, sobrancelhas, nariz, maçãs e lábios. Na luta, o contorno do rosto de perfil usa referências anatômicas HM08 para o nariz, a boca e o queixo. Cache de retratos v63. Desenho procedural em 2D.
- Sondas novas em `boxing_match_probe.gd`, `boxing_world_probe.gd` e `boxing_runner.gd`. Verificação visual no Godot 4.7.2 com OpenGL por software. A interface nova foi escrita em português. Faltam traduções e teste em aparelho Android.

## Rodada 122 de 15/12/2026 — CagePulse MMA 3.5.0 (versionCode 147) — Rostos, cabelos e corpos

- Cada retrato combina formas jovens e maduras do MakeHuman HM08 (CC0). O atlas tem 12 campos simétricos de profundidade, registrados pelos olhos, base do nariz, boca e queixo. A semente de cada atleta mantém a mistura estável entre poses. FaceShade usa duas escalas para a sombra das órbitas e dos sulcos e para o espalhamento na pele. O filtro da foto distingue a textura fina do contraste das mechas. O cache v62 é refeito sob demanda. Para reconstruir só o atlas facial, rode `python3 tools/bake_anatomy.py /tmp/makehuman-cache --face-only`.
- No retrato, os reflexos do olho respeitam a pálpebra. Cílios, sobrancelhas, narinas, orelhas, contorno dos lábios e dentes foram redesenhados. Na luta, o perfil incorpora a curva da mandíbula, a compressão das pálpebras e a abertura da boca. A incidência da luz nas mechas segue a direção dos fios nas duas vistas. Ondas curtas, tranças, pontas soltas, barba e bigode usam as escolhas atuais do editor.
- O busto conecta clavículas e pescoço à postura. No corpo inteiro, a malha dos calções conduz a estampa sobre as dobras. Na luta, os músculos acompanham o movimento e a inserção escolhida no editor. A gravidade orienta o suor. A leitura do relevo anatômico passou de cinco amostras para uma por fragmento.
- Verificações ampliadas em skin_light_probe, portrait_detail_probe, profile_geometry_probe, muscle_probe e hair_motion_probe. O formato de carreira é o da 3.4.0. As comparações usam atletas fictícios em Godot 4.7.2 com OpenGL por software. O desenho continua procedural em 2D. O desempenho em aparelho Android ainda precisa de medição.

## Rodada 121 de 15/12/2026 — CagePulse MMA 3.4.0 (versionCode 146) — Retratos, corpo e Estúdio

- Em Visual → Estúdio, experimente três propostas de conjunto ou selecione apenas uma região. Sutil, Média e Forte regulam a intensidade. Proteja os traços que deseja manter no conjunto. Compare com Antes, escolha Usar e salve em Aplicar. Dá para desfazer uma proposta inteira. A cópia de trabalho e os sorteios locais preservam atributos, peso da categoria e sequência da carreira.
- A ficha e o perfil da luta usam a mesma largura e projeção da maxila, largura do mento e inclinação das maçãs do rosto. O desenho dos olhos acompanha a expressão. Lábios e nariz ganham relevo próprio. FaceShade separa o reflexo da pele e do suor pela rugosidade e espalha a luz difusa. A textura da bochecha acompanha a expressão. O cache de retratos passa a v61 e é refeito conforme o uso.
- Os penteados e as barbas mantêm os identificadores dos elencos existentes. A implantação, as entradas, a direção dos fios e a densidade variam com o atleta. A barba acompanha o contorno da mandíbula. Em BodyView e no busto, composição física e altura influenciam ombros, cintura, braços e pernas. O tecido acompanha o apoio do corpo.
- Na luta, a luz do tronco, da nuca e dos membros acompanha o movimento. O volume muscular muda com a postura e a contração, mantendo os pontos de contato do esqueleto. O perfil reage ao esforço, à dor e ao sorriso. Continua sendo arte procedural 2D. A validação de imagem usa atletas fictícios no Godot 4.7.2 com OpenGL em software. Falta medir o custo em aparelho Android.
- A verificação inclui look_studio_runner, skin_light_probe e profile_geometry_probe. As sondas de retrato e de musculatura também passaram a verificar as novas relações de expressão e proporção. A carreira conserva o formato dos dados da 3.3.0.

## Rodada 120 de 15/12/2026 — CagePulse MMA 3.3.0 (versionCode 145) — Criar atleta, pesquisar MMA e buscar fotos

- Em Opções → Editor de carreira, Criar atleta monta uma prévia com país, idade, divisão, nível, fase e modalidade. Rostos, corpos, tatuagens e atributos continuam editáveis antes da confirmação. Salvar inclui um atleta livre no mercado. O rascunho usa gerador e identificador isolados, sem substituir uma pessoa da carreira ou simular resultados para o passado da liga.
- Pesquisar MMA cruza o elenco em uso com 4.630 fichas esportivas de data/world/scout.json. São 2.572 com estatísticas de rounds e 1.783 com dados para sugestões no recorte de 12/12/2026. Não somar fichas como pessoas únicas. O arquivo é independente da amostra da geração inicial. Para reproduzir, use python3 tools/scout_catalog.py PASTA_CSV com os cinco CSVs de UFCStats espelhados em https://github.com/Greco1899/scrape_ufc_stats/tree/32a944381ee622963a979cc40fa6a9c12d401f4e. A lista do histórico pode ser menor que o cartel total. A amostra descarta lutas sem estatísticas válidas e vínculos ambíguos.
- Busque por nome, apelido, link ou identificador. Buscar online e Atualizar consultam o UFCStats por HTTPS. Quando o site exige JavaScript, a segunda fonte é o espelho público, com cache de duas horas e cerca de 11 MB na primeira consulta completa. Conexão opcional. Nunca gravar as estatísticas externas como resultados da simulação. A confiança e as notas são estimativas do jogo. A proposta de estilo passa pela revisão no editor. Guarda, passada, finta e esquiva consideram a combinação das artes em 31 modalidades.
- Opções → Mundo real → Buscar fotos online, ficha de atleta e Pesquisa de MMA abrem a galeria de fotos estáticas. Pesquise por nome ou pelo elenco importado. Consulte UFC, PFL, ONE ou Wikimedia, confira a identidade e recorte o retrato. O lote prioriza os retratos faltantes. As fontes podem mudar, bloquear a conexão ou não ter a pessoa. Só há arquivos de imagem no aparelho.
- Em Visual, o ajuste por fotos enviadas pelo jogador aceita até quatro referências locais por sessão para rosto ou corpo. Até 14 eixos faciais e 12 corporais, guias e avisos de divergência, sugestões de cabelo, barba, formato e cores. Em Corpo → Tatuagens, recorte uma região e compare os candidatos do catálogo. Revise manualmente luz, sombras, posição e tamanho antes de aplicar. O gerador ilustrado e as animações não usam as imagens públicas baixadas.
- Sondas novas de consulta com respostas locais, galeria, leitura de estilo, movimento, tatuagens e criação rodam na verificação de PR. Para testar a rede no Godot use tools/record_fetcher_probe.gd com -- --online. A busca de fotos por HTTP foi verificada em Godot Linux com duas fichas. Testes de desenho e de animação usam atletas fictícios. Falta medir desempenho e acesso à galeria em aparelho Android.

## Rodada 119 de 15/12/2026 — CagePulse MMA 3.2.0 (versionCode 144) — Áudio da arena, repercussão dos golpes e vitória

- A luta tem 69 sons originais sintetizados de novo em tools/gera_sons_mma.py. Impactos, defesas, passos, respiração e público respondem ao contexto. A mixagem segue câmera, distância, lado e tamanho do local. A posição do som fica fora dos dados da carreira.
- São 137 técnicas, incluindo 12 novas. Entram o gancho gazela, o chute interno na panturrilha, a joelhada com puxada e a cotovelada no corpo. O motor escolhe por distância, contexto e estilo. O novo repertório altera o curso de lutas futuras. Referência de 26 semanas atualizada com 625 lutas. A tela da grade cede ao contato e volta à posição de repouso também na reprodução.
- Na luta ao vivo, a CagePulse TV recorta até três lances do round ao gongo, inclusive antes da decisão. O som acompanha o contato. Dá para pausar e pular. A reprise usa as poses registradas e não sorteia um novo resultado. A apresentação respeita a opção de reduzir movimento.
- Em Visual → Apresentação → Vitória, mantenha a escolha automática por atleta ou fixe um dos sete gestos. Subir na grade, ajoelhar, apontar para o céu, saltar, rugir, bater no peito ou ouvir a torcida. O ringue adapta o apoio. A escolha viaja no visual do elenco.
- No Visual, abra Rosto → Forma ou Corpo → Porte e escolha Ajustar por foto. O atalho Foto da ficha real também abre a ferramenta. Use uma imagem frontal do aparelho, gire se preciso, arraste as guias e compare. São oito proporções faciais e sete do corpo, com influência entre 25% e 100%. As três amostras de cor são opcionais. Aplicar cria uma única ação de desfazer. Altura, peso, alcance e atributos ficam iguais. Se a ficha exibia uma foto, aplicar o rosto ativa o desenho e mantém a foto disponível.
- A referência usa JPG, PNG ou WebP de até 32 MB. A foto com transparência ou fundo uniforme ganha um contorno sugerido. Fundos complexos usam guias manuais. A linha dos olhos usa contraste e pode se confundir com as sobrancelhas. Revise todos os pontos, sobretudo com perspectiva, cabelo alto ou braços junto ao corpo. A ferramenta local guarda só os ajustes aceitos. O uso de fotos baixadas para exibição estática continua separado. A tela de comparação mostra os três eixos com maior diferença, em cinza e ouro.
- Portraits.VERSION 60. Pálpebras, córnea, direção do olhar, luz e inchaço acompanham a expressão. Mechas seguem a risca, a curva dos cachos e os pontos de amarração. Barbas e bigodes ganham transições na bochecha e na mandíbula. No octógono, volume, luz, suor, trama e músculos acompanham o esforço. O passo carrega o peso antes do ataque. A guarda recolhe, uma mão segura o clinch na troca de pegada e no chão os braços alternam o apoio.
- O porte de novos atletas fictícios considera categoria, perfil físico, cartel e formação técnica. A cronologia inclui a fase amadora e destaca uma vitória internacional quando há registro compatível. O sistema preserva as fichas esportivas e os sorteios da carreira. Os pesos visuais são escolhas artísticas.
- No Início, abra Temporada. Empresários comparam três mensalidades com projeção de quatro semanas pelo saldo fixo, sem lutas ou juros. Presidentes comparam cinco faixas de ingresso dos eventos elegíveis. Cada cenário mostra o prazo e o próximo passo para a medalha. Na CagePulse TV, Especiais ganhou chave com reprises, caminho do campeão, palpites sem efeito no resultado e um atendimento extra de até 15 pontos de condição por edição.
- As sondas round_tv_runner e victory_probe cobrem a transmissão e o pós-luta. As sondas photo_reference_probe, photo_reference_shots_runner e modes_shots_runner verificam a referência e a prévia das decisões. Cenários, geração, olhos, cabelo, poses e especiais têm testes ampliados. As capturas usam atletas fictícios. O seletor do Android e o desempenho em aparelho físico ainda precisam de validação.

## Rodada 118 de 14/12/2026 — CagePulse MMA 3.1.0 (versionCode 143) — CagePulse TV e especiais

- A CagePulse TV abre pelo Início, pelo Menu em A liga e pelos links em Combate, Resultados, eventos e perfis. A capa reúne destaques, próximos eventos e a opção de continuar do início do lance. O canal por atleta leva ao evento, às outras lutas e, quando existem, à matéria e às reações. O fim do replay mostra os números da luta. Minha lista e o ponto de retomada ficam no aparelho, separados por carreira. Lutas antigas sem ações gravadas mantêm o resultado.
- Em Especiais, o Grand Prix de oito convidados tem quartas, semifinais e final. A condição cai com a fadiga e os impactos. Em caso de empate avança quem causou mais dano e, se o dano for igual, o primeiro da chave. Em Defesas de título, o campeão enfrenta até sete desafiantes. O empate mantém a posse sem contar uma vitória. Dá para trocar os atletas, escolher o plano de um córner, assistir ou simular. São Paulo usa grade e regras unificadas. Tóquio usa ringue, joelhadas no chão e julgamento da luta inteira.
- Um replay da carreira pode propor uma revanche nas quartas entre dois atletas fictícios ativos da mesma categoria, quando o especial anterior já terminou. A TV mantém no aparelho a edição atual e até três edições anteriores por espaço. Os especiais usam cópias dos atletas fictícios, sorteio próprio e o mesmo FightEngine, com gravações por lance. O cartel, a economia e os sorteios da carreira ficam intactos. O backup .ndl não inclui as preferências da TV nem as exibições locais.
- O editor de carreira ganhou cards de atleta, vista de guarda, corpo e encarada, radar por grupo e ajuste fino de atributos. Aparência, porte e ficha ficam no mesmo rascunho até a revisão e a confirmação. O editor Visual aberto pelo perfil continua disponível.
- Portraits.VERSION 59. Os retratos ilustrados ganharam luz nos olhos, pálpebras que acompanham a expressão e o edema, novas sombras de mandíbula, mechas, raízes e textura. Rig2D ajusta o perfil do rosto e a iluminação entre pescoço, ombro, peitoral e braço. A malha da pose de guarda passou de 30.878 a 30.506 vértices no ensaio de um atleta.
- Na queda, o contato, a perda de apoio e a direção do movimento influenciam o pouso. O evento de knockdown registra se o atleta se levanta ou recebe o adversário na guarda ou na lateral. Gravações anteriores continuam aceitas. A entrada inclui mais gestos, equipe e revista. O árbitro segura o pulso e aguarda a decisão. A comemoração tem cinco saudações e uma variação para a conquista do cinturão.
- As sondas tv_specials_probe, specials_shots_runner e reel_shots_runner verificam chaveamento, retomada, revanche, canais e isolamento. O fluxo verificar-noite-de-luta distribui os testes de carreira e transmissão em paralelo. Para rever as telas no Godot, use `godot --path . --resolution 600x1066 --script res://tools/design_shots.gd -- --runner=specials_shots_runner --out=CAMINHO`. Também há capturas com os runners reel_shots_runner e career_editor_shots_runner. A validação visual usou Godot 4.7.2 em Linux. Faltam medições no Android físico.

## Rodada 117 de 14/12/2026 — CagePulse MMA 3.0.0 (versionCode 142) — Câmera e presença no octógono

- Salto direto da 2.7.0. A [leitura dos vídeos](LEITURA_VIDEO.md) registra as sequências estudadas, as decisões de animação e os testes. A câmera usa quatro distâncias e alturas. A projeção da lona, da grade, da sombra e dos atletas segue a mesma lente. Os planos do replay têm foco próprio. Movimento reduzido conserva a câmera estável.
- FightStage2D distingue o atleta que corta o caminho de quem sai da pressão. A projeção da guarda acompanha o giro, a sola recebe o peso na volta do frontal e a transição ao joelho leva 170 ms. O cotovelo entra pela borda do alvo. As novas sondas são `broadcast_probe` e `sole_contact_probe`.
- Rig2D e StageFX reduzem os contornos, mudam a iluminação conforme a curvatura e projetam a sombra do braço no tronco. Suor, tecido e contração acompanham a pose. O cabelo ganhou fios e volume no palco e nos retratos. As barbas seguem o maxilar. A malha custa mais CPU no ensaio local, com aumento de 8,3% dos vértices de um corpo sem cabeça. Convém medir em Android antes de elevar a qualidade de novo.
- A região do hematoma influencia a leitura da defesa. A panturrilha machucada limita a movimentação. Uma sequência na guarda reduz temporariamente o rendimento das mãos. O apoio ajuda a absorver um contato parcial. Veja `regional_impact_probe`. As opções de dano continuam controlando as marcas visíveis.
- Portraits.VERSION 58. Se um fictício tem lesão de rosto datada e ativa, o retrato mostra a recuperação em três fases até a quarta semana. A lateral é estável por ocorrência, pois a ficha não registra o lado. Fotos reais não recebem essas marcas. O áudio usa 96 amostras sintetizadas com camadas para contato, apoio, defesa e distância da grade. Redesenhados os oito emblemas e revistas as marcas das promoções.
- A geração cobre 89 países e combina escolas com seis circuitos. Na sonda de nomes, 7.120 fichas sem repetição do nome completo normalizado e 19,65% de intercâmbio. As alterações intencionais na geração e no motor mudaram a impressão de 26 semanas para `dfa700f7a3f1916a`, 622 lutas. O formato de carreira continua o mesmo.
- [Desenvolver no Windows](WINDOWS.md) explica a sincronização com o GitHub e os atalhos da prévia de luta. A prévia é exclusiva do projeto de desenvolvimento e não usa os saves. O script foi ensaiado no PowerShell em Linux com Git local e chamadas de instalação simuladas. A validação da luta foi feita no Godot 4.7.2 em Linux. Falta validar no Windows nativo e em um celular Android real.

## Rodada 116 de 14/12/2026 — CagePulse MMA 2.7.0 (versionCode 141) — Atletas e contato

- A [referência de MMA](REFERENCIA_MMA.md) reúne 2.577 lutas e 6.325 rounds de 2021 a 2025. A [geração](GERACAO_MMA.md) usa o recorte das doze divisões para altura, envergadura, idade e porte dos novos atletas. As carreiras salvas conservam as medidas. F66 tem só 19 pares de medidas e usa uma estimativa suavizada.
- Os [estilos](ESTILOS_MMA.md) reagem à pressão, às entradas de queda, à série de bloqueios e ao desgaste. Os perfis mudaram a sequência de sorteios e a simulação. A referência de 26 semanas passou a 39debd9d8002d703 em 618 lutas. Os dois papéis passaram no portão local de dez anos. Os nocautes nas categorias masculinas de 77, 84 e 93 kg merecem nova medição.
- Na luta, o pé que conduz a passada depende da direção. A sola plantada segura o pivô, e a carga volta no pouso. A esquiva separa a trajetória da luva do rosto inclusive na volta do uppercut. A posição do quadril compensa a transferência de peso na joelhada. A reação ao impacto desconta a velocidade do alvo e distingue força vertical, recuo e desvio.
- FabricDynamics simula a barra de cada perna e a tensão do top. A malha responde ao movimento das coxas e à aterrissagem. O replay usa o estado gravado. O palco também atualiza as mechas conforme movimento, suor e contato com a lona. Os retratos ganharam detalhes de raiz, franja, barba, pálpebra e mandíbula. Portraits.VERSION passa a 57.
- A verificação automática ganhou as sondas geracao, style_match, strike_path, movement, fabric_dynamics, hair_motion e portrait_detail. O teste de impacto também compara o mesmo golpe durante a passada e com os dois pés apoiados. Não houve troca do formato de save.

## Rodada 115 de 14/12/2026 — CagePulse MMA 2.6.0 (versionCode 140) — Movimentos, octógono e uniformes

- A luta separa a trajetória do ombro e da coxa da flexão de cotovelos e joelhos. O limite vale na pegada, na troca de lado e no replay. A sola descola aos poucos na queda. O pivô do chute, o alcance da cotovelada e a passagem de guarda ganharam correções de contato. A pressão da sola segue a passada e a altura da bacia na queda, independentemente do ajuste de alcance do punho.
- FallDynamics resolve quedas e knockdowns em 2D a cada 10 ms. Posição, inércia, direção, apoio e impulso determinam como o corpo bate na lona ou na grade. Lesões de perna e costela mantêm gestos conscientes de proteção. O motor de resultados permanece o mesmo.
- A câmera acompanha o passo lateral e projeta os painéis de aço, a porta, as colunas e as almofadas do octógono. O arame cede na altura das costas. A luz da lona chega à pele e a torcida reage com defasagem entre as fileiras. O modo com movimento reduzido preserva a câmera estável.
- Ombros, braços e pernas mudam com a contração. O perfil do tórax e a sustentação do top foram revistos na luta e na ficha. Íris, pálpebras, nariz e boca acompanham a expressão. O mapa de ferimentos usa inchaço local, suor e escorrimento por região. Portraits.VERSION passa a 56.
- O ateliê mostra 8 cortes, 9 tecidos, 20 estampas e 14 conjuntos. O corpo e a luta compartilham as escolhas. As combinações automáticas podem mudar. Painel de carreira, seções, academia e presidência têm atalhos e menos texto repetido.
- A malha da grade tem geometria reaproveitável. Anéis da lona usam um lote por faixa e reflexos do corpo usam quatro vértices no atlas. Para medir a mesma cena use tools/fight_strip.gd com --case=arena --medir e --fixed-fps 30 antes de --. Para gravar no ritmo da luta, acrescente --normal.
- Regressões em tools/limb_probe.gd, ragdoll_probe.gd, octagon_probe.gd e damage_probe.gd. Esta última verifica os dois casos de prevalência do ferimento pelo fluxo. O teste antigo pressupunha que o corte mais recente prevalecia.

## Rodada 114 de 14/12/2026 — CagePulse MMA 2.5.0 (versionCode 139) — Apoio dos pés, editor de carreira e gestão da equipe

- Rig2D desenha o pé descalço com o calcanhar menor, tornozelo contínuo, arco, dedos e apoio do antepé. Ao cair de joelhos, o peito do pé acompanha a lona. A sombra separa o apoio da frente e o do calcanhar. Mãos, antebraços, musculatura, boca e pálpebras respondem à pose. As verificações incluem deslocamento dos dois lados e apoio de joelhos. As capturas de referência usam atletas fictícios.
- FightEngine e FightStage2D usam o equilíbrio, a base e a distância no contato e na reação. O ritmo da queda depende do golpe, do cansaço e da grade. Nas finalizações há resistência, três batidas na desistência e soltura, sem simular batidas na interrupção técnica. O aviso de resultado deixa a queda visível. Marcas de sangue e desgaste acompanham a lona quando a câmera se move. O octógono ganhou portão e cintas. A sonda de impacto agora percorre o movimento do soco antes de verificar o contato.
- A verificação de contato encontrou desvios em chute_pergunta_frente, chute_panturrilha_troca e joelhada_voadora. Uma perna livre não deve ser puxada para a lona no chute baixo. O pivô do chute alto usa a distância até a canela e o salto ajusta a altura ao alvo. As duas sondas passaram localmente em 336 e 250 contatos, sem alterar tolerâncias.
- Walkout e Signature combinam seis entradas novas com o perfil de quem luta. Há 13 entradas de atletas. O editor oferece 448 cabelos, 276 barbas e 14 expressões. Portraits usa a versão 55 do cache. InkStudio permite espelhar o desenho e escolher entre 69 tatuagens. LogoStudio oferece 36 símbolos e 12 molduras para cada tipo de marca, na criação e na carreira.
- Opções → Editor de carreira funciona nos dois papéis. A confirmação mostra as alterações de ficha, estilos, 18 atributos, bolsas, vínculos, equipe, organização e valores. A edição preserva agenda, histórico e identificadores. Novos nomes usam conjuntos regionais, partículas de sobrenomes e ordem familiar conforme a cultura. O código de 26 semanas mudou com as alterações de geração e simulação. Com a semente 2027 foram 621 lutas e impressão b342143dd3428aa7.
- O assistente indica ações na tela inicial e nas duas carreiras. Academia → Casa → Sala leva às aulas coletivas e à comissão. GymClasses considera carga e recuperação. O presidente pode delegar trabalho da programação. CashPlan e CashBoard projetam oito semanas, distinguindo previsões de dinheiro já recebido. A academia negocia adiantamento e renovação de patrocínio. A liga compara direitos de TV e escolhe licenciamento ou risco de estoque na loja da arena.
- As duas simulações locais de dez anos passaram sem mudança dos critérios. A verificação automática inclui ringside_probe, career_editor_probe, cash_plan_probe, staff_week_probe e logo_studio_probe. O palco permanece em 2D. Verificar o toque e o desempenho no Android físico após instalar o APK.

## Rodada 113 de 14/12/2026 — CagePulse MMA 2.4.0 (versionCode 138) — Vida na academia, imprensa e pesagem

- Academia → Casa abre o salão. Toque no piso ou numa das quatro áreas para caminhar, acompanhar o treino, conversar e trabalhar com a equipe. GymSession controla o acesso, a cobrança de convidado e até dois rounds simulados de 45 segundos por semana por atleta. Plano, carga, diferença de nível e interrupções influenciam evolução, desgaste e recuperação. Sparring fica fora do cartel.
- No Combate, o anúncio, a coletiva, a balança e a súmula alimentam as matérias, as redes e as reações. A voz do atleta depende de seu perfil. A assessoria tem uma campanha por semana e quatro semanas entre campanhas do mesmo atleta. As crises têm respostas próprias. O texto sobre os cartões usa os votos registrados.
- A balança registra a primeira leitura e a volta à comissão quando permitida. Um excesso isolado transfere 20% da bolsa de presença, dois excessos não geram duas multas. A regra de disputa de cinturão vale também no modo empresário. ScaleDesk tem 12 dirigentes fictícios. Em grandes lutas o empresário escolhe o tom na encarada, o presidente dá o microfone a um dos atletas. A preferência do dirigente, a personalidade, o peso e o resultado podem afetar a repercussão, a moral, as rivalidades e a negociação seguinte.
- No teste do presidente, a primeira execução terminou com saldo de −US$ 20,2 milhões no décimo ano. A bilheteria, as compras e os direitos agora seguem a procura antes do primeiro resultado. As bolsas continuam fechadas pela atuação real. Com reserva inferior a oito semanas, a direção adia até 45% da parcela variável da estrutura, mantendo os custos fixos. Dividendos anuais preservam seis semanas de orçamento. A sonda verifica vendas na retomada, fechamento único, dividendos e estrutura. Mantivemos os critérios de aprovação e a estratégia do presidente simulado. O acordo de sede remunera o evento realizado conforme o interesse, o público e o mercado. O incentivo diminui a cada retorno e zera com três visitas nos seis meses anteriores. A tela Sede e ingressos e o fechamento mostram os valores separadamente da bilheteria.
- O relógio Normal espera a apresentação. A preparação pode começar antes do contato, enquanto narração e dados ficam no tempo da luta. O motor considera massa, fadiga, fôlego, frenagem e apoio na mudança de direção. A lesão por região do rosto afeta a aparência, com sangue e inchaço que evoluem durante a luta.
- Novo contorno da pelve e da coxa, calção arredondado, apoio do tornozelo, arco e dedos. Retratos mais frontais e ajustes anatômicos para homens e mulheres, com câmera manual preservada. O editor busca por nome e código entre 416 cortes e 260 barbas. São 22 cores e novos controles de luzes, degradê, contorno e grisalho.
- Tinta com 57 desenhos, quatro acabamentos e 19 posições anatômicas. O mesmo traço é projetado sobre o corpo em movimento. Roupa tem 6 conjuntos prontos, 3 espaços por atleta, 23 cores e 12 estampas com traço e cor próprios. Os novos campos de visual, balança, academia e mídia são opcionais nos dicionários existentes. Não houve mudança de formato de arquivo.
- Testamos 900 combinações de posição e desenho, 1.008 poses, 2.016 pés, 3.168 rostos, 54 estilos e 1.200 lutas. A referência de 26 semanas foi atualizada pelo novo motor e pelas regras de pesagem. As 613 lutas coincidiram em sequência e em paralelo. Carreiras dos dois papéis da 2.3.0 avançaram oito semanas e foram regravadas. As capturas usam o Godot no Linux com atletas fictícios. Falta testar em um aparelho Android físico.

## Rodada 112 de 14/12/2026 — CagePulse MMA 2.3.0 (versionCode 137) — Apoio, contato e reação dos corpos

- O FightEngine calcula o impulso com a massa efetiva, o apoio e a direção da colisão. Distingue golpes limpos, amortecidos, de raspão, bloqueios e esquivas. O desequilíbrio se dissipa e pesa nas disputas seguintes. O palco lê os valores opcionais de cada lance e ainda aceita gravações antigas.
- As luvas fecham, agarram e cedem ao contato. A cinemática usa o comprimento até a espuma, acompanha a superfície da cabeça e permite o recuo do quadril na cotovelada curta. Os chutes na panturrilha acompanham a inclinação da canela do adversário. A pele reage no local do impacto e as gotas de suor têm direção, profundidade, gravidade e arrasto.
- Rig2D e BodyView ganharam mãos e pés articulados e novos contornos musculares. Na luta, o esforço altera o volume dos braços, tronco e pernas. A passada considera a velocidade e a carga na perna. O calcanhar gira em torno do antepé. A reprise preserva o apoio e a abertura das mãos também na câmera espelhada. Cache visual 53.
- As sondas cobrem 100 poses, 20.796 apoios, 148 socos no rosto, 250 contatos com o catálogo completo nos dois lados e 336 situações de ataque e defesa. Corrigimos a região de comparação dos dois chutes derivados de chute_panturrilha na sonda de alcance. Com a luva sem deformação como régua comum, 23 dos 148 socos cruzavam o centro do rosto na 2.2.0 e nenhum cruzou na 2.3.0.
- Nas 24 lutas pareadas, a simulação ao vivo e a automática deram os mesmos resultados. Na amostra de 1.800 lutas com semente 7, KO e TKO somaram 31,6% nas categorias masculinas e 11,4% nas femininas. Os 54 estilos passaram. O mundo de 26 semanas produziu 608 lutas, com a mesma impressão nas duas formas de execução. Falta conferir o desempenho e o toque em Android físico.

## Rodada 111 de 14/12/2026 — CagePulse MMA 2.2.0 (versionCode 136) — Medidas, contato e movimento

- O elenco inicial do Mundo real tem 742 atletas com altura publicada, 739 com envergadura e 740 com peso de ficha compatível. O editor aceita décimos de kg, pesados mais leves e braços até 15 cm abaixo da altura. O peso da ficha é uma referência para a carreira. O início de um mundo novo carrega as medidas da base. Carreiras em andamento preservam os atletas do save.
- A pesagem distingue o limite acordado, o peso efetivo e a massa estimada na luta. A ficha de transmissão e a reprise usam os dados guardados, com um traço se a balança não constar do arquivo. Na liga com hidratação as categorias do jogo seguem os tetos em libras da ONE. As janelas de recuperação, o impacto no desempenho e as regras de tolerância dos eventos genéricos são aproximações do jogo.
- O alcance disponível orienta a entrada e a seleção de golpes. A massa na noite da luta influencia a troca, as quedas e o controle na grade e no chão. Há 28 variações novas, 125 entradas na tabela de golpes, além das quedas e finalizações. O clinch considera a pegada. As restrições de cotoveladas valem também para respostas e sequências. Joelhada na cabeça de quem está no chão depende do regulamento.
- O corpo usa composição e estatura para dar volume aos segmentos. Revisamos punhos, mãos, pés, pele, olhos, suor e sombras. O catálogo soma 368 cabelos e 235 barbas. A roupa reage à aceleração de cada perna, ao contato com as coxas e à lona, com três cortes e seis tecidos.
- Novas sondas em tools verificam a pesagem, golpes e calções. Conferimos 336 contatos em duas bases, dois sexos e diferentes biotipos, incluindo 19 cm de diferença de altura. A sonda de regras contou 701 contatos no chão. A amostra de 3.000 lutas teve 17,8% de KO, 9,7% de TKO, 18,7% de finalização, 51,3% de decisão e 2,6% de empate.
- A simulação de 26 semanas mudou intencionalmente. O resultado sequencial e o paralelo foram c3b1654663ca1131 com 626 lutas. Incluímos a carreira de teste da 2.1.0 para conferir leitura e avanço de quatro semanas. Os novos campos em Bout.weigh são opcionais.

As referências para as regras incluem [ABC](https://www.abcboxing.com/wp-content/uploads/2026/08/Unified-Rules-of-MMA-8.2026.pdf), [ONE](https://www.onefc.com/martial-arts/) e [PFL World Tournament 2025](https://pflmma.com/news/pfl-announces-2025-world-tournament). Fontes individuais das medidas em tools/medidas_reais.tsv.

## Rodada 110 de 14/12/2026 — CagePulse MMA 2.1.0 (versionCode 135) — Da academia ao cinturão

- Em Academia, a aba Treino permite escolher atleta, profissional, habilidade e carga para quatro sessões individuais. O número de horários depende do tatame. A aba Comissão oferece cursos de quatro, seis e oito semanas, com salário e ganhos previstos. Coaching controla pausas por contusão, camp externo e luta, registra o ganho real, respeita o teto e devolve as sessões não usadas. Estado no registro de cada profissional. Testes em coaching_probe e coaching_shots_runner.
- O cartaz inicial alterna quatro duplas fictícias. Walkout e UfcTv marcam os passos pela música e mostram o canto e a equipe. Ringue e octógono têm enquadramentos próprios. A equipe de placa muda a cada round. Na decisão, o árbitro acompanha os pulsos e o dirigente traz o cinturão. FightScreen consulta também o título continental, o campeão da temporada e o cinturão da liga rival.
- FaceGen, PortraitView e Rig2D receberam ajustes na mandíbula, no nariz e nos olhos, além de expressão e respiração em perfil. O catálogo chega a 344 cabelos, 223 barbas, 48 biotipos e 49 motivos de tatuagem. InkStudio permite girar, pigmentar e envelhecer a tinta. Wardrobe define seis tecidos com massa, folga, amortecimento e atrito. Cache de retratos 51.
- FightEngine e FightStage2D têm 20 novas variações de golpes. A fadiga dos braços limita rajadas no clinch. No chão, levantar o tronco aumenta o impacto e o espaço para recuperar a guarda. Os destaques guardam pressão, pegada, postura e defesa. Replays antigos continuam com os valores padrão. Testes em arena_probe, impact_probe, feet_scan e reel_probe.
- O Mundo real mantém 742 atletas. Foram revisados 161 estilos principais e 38 vínculos de academia. Há 250 segundas artes editáveis no JSON e 196 complementos estimados por amostra de lutas. O torneio da PFL em carreiras novas segue o formato de 2025, com oito categorias e US$ 500 mil por título. Temporadas de saves antigos mantêm seu regulamento. ONE tem disputas de título em cinco rounds. Consulte docs/MUNDO_REAL.md.
- Testes locais no Godot 4.7.2 com 425 scripts, 8.800 rostos, 32.352 quadros de pés, 24.912 apoios, 54 critérios de estilo e 2.400 lutas na simulação de equilíbrio. O ajuste do repertório e da disputa de posições mudou intencionalmente a referência de 26 semanas para 3950f95c7a458285, com 621 lutas e resultado igual nos dois modos de execução. Android físico ainda por conferir.

## Rodada 109 de 14/12/2026 — CagePulse MMA 2.0.0 (versionCode 134) — Ritmo, elenco e melhores momentos
- O relógio Normal avança um segundo de luta por segundo de tela e continua andando entre os eventos da narração. Os outros ritmos continuam a 14 e 40. Em fight_timing_probe, a fila chegou ao fim nos 12 casos, incluindo os rounds completos. O último movimento pode acabar depois do relógio.
- Em FightStage2D, um atleta mostra a mão ou muda o nível e o outro reage com atraso. Eles têm espaço para dar meio passo longe da grade. O cotovelo volta para proteger o rosto. O operador acompanha a velocidade comum, sustenta o plano aberto no chute e espera a saída da troca para mudar de eixo. Os pingos carregam profundidade e orientação da câmera na origem. impact_probe compara o pouso com a posição da mancha depois do giro.
- Os 84 sons foram sintetizados de novo. O ataque termina mais cedo, o atrito é separado do impacto e a torcida abre espaço na mistura de áudio. A sonda som_luta_probe exercita 13 lances.
- Luz cruzada na lona e textura de músculo, brilho e tecido em assets/anatomy/fight_skin.png, gerada por tools/bake_fight_skin.gd. No Rig2D, o corte e o material do calção alteram a resposta à carga e o cabelo cede na aproximação das cabeças e ombros no clinch. A biblioteca de 312 penteados e 205 barbas preserva os índices. O rosto ganhou mais variação de idade, relevo e cor, com alterações no nariz, nas pálpebras, lábios e pescoço. Portraits.VERSION passou a 50.
- Novas carreiras no Mundo real têm 742 atletas, incluindo 74 da PFL. O arquivo histórico soma 182 nomes exclusivos. Existem 907 caminhos oficiais para fotos estáticas opcionais em Opções → Mundo real → Baixar fotos. Os dados, estimativas e limites estão em MUNDO_REAL.md. Nove retratos foram ajustados com o segundo vídeo enviado pelo usuário. A ampliação preserva as carreiras que já estão em curso.
- A central de melhores momentos inclui Eventos e Marcantes. Uma noite pode ser vista na ordem do card, com pausa e navegação entre as lutas. Também dá para reproduzir uma página de resultados. A fila usa os IDs dos combates, sem cópia dos trechos no save. A tarja diz REPLAY ao rever lutas arquivadas. A sonda reel_probe conferiu 60 confrontos em três modos e 155 trechos. A captura de interface exercitou uma noite de 11 lutas.

## Rodada 108 de 14/12/2026 — CagePulse MMA 1.99.1 (versionCode 133) — Câmera e detalhes da arena
- A câmera varia a altura do plano entre grade, vista aberta e chão, acompanha a área do impacto e mantém os pés acima do placar. A opção de reduzir movimento fixa a altura. Os melhores momentos de nocaute tocam uma única vez por reprodução.
- O sangue pode pingar de um corte aberto enquanto o atleta se move. A gota mantém o deslocamento lateral, cai por gravidade e deposita uma mancha na lona. O teste impact_probe.gd acompanha a queda e a aterrissagem a 30, 60 e 120 Hz.
- O retrato e o perfil receberam ajustes de pálpebras, mandíbula, olhos e relevo da pele. As tranças agora usam a cor do cabelo da raiz à ponta. Revisamos a barba, o acabamento da cauda e a separação das mechas. O cache dos retratos passou para 49.
- A tinta das tatuagens ganha sombreados irregulares e segue o contorno dos músculos. O teste ink_studio_probe.gd verifica 37 motivos, 19 posições, 568 combinações e 66 físicos.
- As roupas dos atletas e da equipe receberam trama, costuras e dobras. O árbitro muda a postura conforme a distância, o promotor transfere o peso e acena na entrega e a assistente de round flexiona os cotovelos ao caminhar.

## Rodada 107 de 14/12/2026 — CagePulse MMA 1.99.0 (versionCode 132) — Ritmo, som e melhores momentos
- Novo nome, monograma CP, ícone adaptável, abertura, menu e créditos. O identificador Android continua com.noitedeluta.mma para preservar a compatibilidade do pacote. Pasta do projeto, arquivos de exportação, identificadores de saves e fluxo de APK preservam o nome técnico antigo.
- Agora o padrão de instalação é Normal, com 2,5 segundos no relógio por segundo de tela e animações a 0,82. Antes eram 6 e 1,0, e o padrão era Rápida. As preferências salvas continuam valendo. O atraso da fila tem compensação limitada no Normal. O recuo de jab, direto, gancho e overhand respeita a distância ao rosto. A câmera acompanha o centro dos quadris, deixa espaço na direção do deslocamento e abre para quedas e chutes. O ritmo e a pressão dos dois influenciam a passada.
- Refizemos os sons de luta com síntese própria. Há 73 arquivos substituídos e 11 novos. A grade responde à pressão, a defesa tem timbre próprio e o impacto depende da região e da qualidade do contato. Gerador em tools/gera_sons_mma.py, sonda em tools/som_luta_probe.gd.
- Em Menu → Melhores momentos, há um trecho por round com até seis ações e mais duelos da mesma noite. Também em resultados, evento e carreira do atleta. FightReel grava as ações para o palco reproduzir com os visuais atuais. Funciona para a CPU e o jogador, só nas lutas feitas desta versão em diante. Os trechos seguem a retenção dos duelos no calendário. Nenhum resultado antigo é simulado de novo. Save de compatibilidade da 1.98 e teste tools/reel_probe.gd.
- Os 312 penteados e 205 opções de barba usam as receitas atualizadas de mechas e contorno no retrato e no perfil, sem renumerar o editor. Portraits.VERSION 48. Anatomia, curvas de membros, barra dos calções e roupa de luta acompanham melhor o corpo. Suor por esforço e descanso, microgotas presas à pele, sangue fresco e marcas secas separados no replay. Sondas em impact_probe, grooming_probe e face_proportion_probe.
- Mundo real, 668 ativos de 11 categorias e 72 históricos, 723 endereços de retrato estático validados pelas fichas oficiais. Ver docs/MUNDO_REAL.md. O vídeo de melhores momentos do UFC 335 enviado pelo dono orientou ajustes de cabelo, barba e porte para Hill, Dyer, Phillips, Ewing, Pereira, Pavlovich, Oliveira e Lopes. Não há fotos ou quadros de terceiros no repositório. Ainda falta testar em Android físico.
- Em cada entrega, acompanhar as mudanças com exemplos visuais no próprio motor e, quando houver mudança de som, comparações de áudio.

## Rodada 106 de 14/12/2026 — Noite de Luta 1.98.0 (versionCode 131) — Contato, movimento e marcas da luta
- A guarda alta recebe o golpe nas mãos e a defesa das costelas fecha o cotovelo. O braço da frente absorve mais carga. Na saída de um soco defendido, a luva recua até poder voltar à guarda sem atravessar o rosto. No clinch, a pressão começa em quem empurra e chega depois ao outro quadril, com menos espaço na grade.
- A trança ganhou um terceiro elo, com atraso da ponta e separação das mechas durante o giro. Na lona os gomos deslizam ao encostar. A fenda e os vincos de cada perna do calção reagem à rotação e ao deslocamento conforme o corte e o tecido. A sombra acompanha a barra. A pose gravada inclui esses movimentos.
- O filete de cada corte progride sobre a pele, com direção influenciada pela gravidade e pela posição da cabeça. As gotas seguem trajetórias diferentes conforme o tamanho e a direção do impacto. A mancha acompanha a perspectiva da lona e perde brilho. Os filtros de sangue continuam disponíveis. O replay conserva o avanço individual dos filetes. Sem mudanças no motor da luta ou no formato das carreiras.
- Subimos a câmera para mostrar a lona e a primeira fila. Revimos contornos e luz em ombros, costas, pescoço, olhos e maçãs do rosto. Os testes em tools/impact_probe.gd e tools/grooming_probe.gd cobrem jab dos dois lados, recolhimento da luva, replay, filtros, tranças e resposta de peças justas e soltas a 30, 60 e 120 Hz.
- Nas entregas, mostrar exemplos visuais comparáveis, de preferência o mesmo lance antes e depois. Nesta rodada foram usados atletas fictícios e cenas no Godot 4.7.2. Falta medir num celular Android.

## Rodada 105 de 14/12/2026 — Noite de Luta 1.97.0 (versionCode 130) — Luz de arena e retratos
- A lona tem luz mais neutra no centro, sombra nas bordas e uma trama que acompanha o giro e o zoom da câmera. O palco passa a perspectiva ao shader de foco em `StageFX`, que reaproveita uma textura de 128 × 128 com mipmaps e semente própria. A grade perde contraste, os postes ganham costuras e uma fileira de refletores separa a torcida da luta. O efeito de cor aproveita as amostras do brilho para suavizar diagonais antes do placar.
- Nos lutadores, a luz acompanha o volume dos braços e do tronco com menos quebras entre os triângulos. As luvas mostram as divisões dos dedos, a costura e o fecho. As dobras do calção têm reflexos que se movem com a barra. No editor e na ficha, os olhos conservam o contraste, a direção da luz acompanha o giro do rosto uma vez só e os riscos raspados seguem o cabelo. Ajustamos também pescoço, ombros, barba e textura da pele. `Portraits.VERSION` subiu para 47 para renovar o cache.
- No Godot 4.7.2, passaram os 414 scripts, as sondas de arena, cabelo e tatuagens, os 144 pares com e sem transmissão e os 29.402 quadros dos pés. Uma carreira exportada da 1.96.0 reabriu no editor com físico e intensidade preservados. Conferimos octógono e ringue com atletas fictícios. Em `tools/fight_reel.gd`, use `--ring` para testar as cordas e `--simples` para desligar os efeitos de cinema. Falta medir num aparelho Android.

## Rodada 104 de 13/12/2026 — Noite de Luta 1.96.0 (versionCode 129) — Mais visuais e respostas durante a luta

- Em Visual há 30 cabelos (282–311) e 20 barbas (185–204) a mais, inclusive mechas, tranças em leque, riscos e grisalhos. Os índices antigos continuam válidos. FaceGen, HairShape, retrato e boneco compartilham os novos detalhes. Portraits.VERSION passou a 46.
- Em Corpo → Porte, 12 modelos novos também entram na geração do elenco. São 33 no editor, com filtros e intensidade de 50%, 75% ou 100%. O desenho usa os eixos já salvos e preserva altura, peso, envergadura e atributos. O editor reconhece o porte após o arredondamento do save. A sonda de estúdio passa os 33 modelos nas três intensidades pelo formato da carreira e confere também a edição manual.
- FightEngine permite interromper uma série após defesa limpa, diferencia saídas do clinch junto à grade e leva em conta o espaço conquistado ao disputar a guarda ou tentar levantar. Trocar de posição encerra a vantagem. FightStage2D mostra a resposta ainda na recuperação do golpe, o giro e as disputas no chão. As parciais leem intercepts, turns e rides como zero nas lutas antigas.
- A alteração das decisões muda a sequência de resultados. Regravamos a referência do mundo de 26 semanas no modo sequencial e confirmamos no paralelo (615 lutas). Em 144 pares com e sem transmissão, resultados e danos coincidiram. No Godot 4.7.2, passaram os dois portões locais de dez anos, 1.200 lutas de amostra, as sondas de estudo e visual e os 29.402 quadros da varredura dos pés. Falta medir num aparelho Android.

## Rodada 103 de 13/12/2026 — Noite de Luta 1.95.0 (versionCode 128) — Cabelo, barba e movimento

- Em Visual, os filtros Novos em Cabelo e Novas em Barba mostram 24 cortes e 16 barbas. São 282 e 185 opções ao todo, incluindo raspado e sem barba. Os índices anteriores continuam iguais. Escolhas explícitas permanecem e o sorteio de visuais pode incluir opções novas.
- O retrato desenhado ganhou enquadramento pelo volume do cabelo, mechas orientadas, tranças de até seis linhas, acabamento de pele e luz dos olhos. O cache de retratos passou à versão 45. As fotos externas do Mundo real ficam intactas.
- O perfil do lutador usa comprimento e formato da barba, bigode, riscas e fileiras de trança. As coordenadas de textura cobrem as pontas da barba e os cabelos longos. A arena 3D usa o balanço calculado pelo mesmo ator.
- A pose grava nove componentes de movimento secundário, incluindo topo do cabelo, barba e resposta vertical da roupa. A reação visual usa apoio dos pés, material do calção, impacto na grade, na lona e nos golpes. O suor e o sangue têm resistência do ar. A posição da mancha vem da trajetória da gota. O protetor bucal quica e perde velocidade.
- Mudanças restritas à apresentação e à geração do visual. Sem campos de save ou mudanças no cálculo do vencedor. Os textos novos estão em português.
- No Linux, passaram a compilação de 414 scripts, a arena e o exame dos pés em 27.774 quadros. A nova sonda `tools/grooming_probe.gd` integra a verificação de PR e testa o catálogo, a leitura dos índices, o replay, o repouso e os efeitos a 30, 60 e 120 Hz. As pranchas `portrait_hd_sheet.gd` e `face_close_sheet.gd` aceitam `--looks=263:173,271:182`. Falta medir o desempenho em aparelho Android.

## Rodada 102 de 13/12/2026 — Noite de Luta 1.94.0 (versionCode 127) — Escolas, leitura do corner e corrida pelo título

- As 31 escolas em `data/world/styles.json` ganharam respostas de longa, média e curta distância. O `FightEngine` usa a base principal e a secundária, respeita restrições de cotoveladas e leva em conta o desgaste das pernas. Também pode responder a uma sequência no vazio com clinch ou queda. Repetir a mesma entrada facilita a defesa e encadear as ações reduz essa leitura. A ameaça de queda deixa uma abertura breve na guarda. A ficha em Técnicas, Em pé, mostra as preferências de cada escola.
- `FightStudy.tape` lê até quatro lutas com estatísticas das últimas 104 semanas. Exige quatro minutos e dois registros para apontar um padrão, exceto em confronto direto, quando uma luta pode bastar. `FightTells.coach_plan` considera a qualidade do técnico, o estudo no camp e a revanche. O plano entra em `Career.fight_inputs` antes de simular em paralelo.
- Cada corner estima o placar pelos fatos do round e pode errar. A leitura orienta a urgência e as mudanças de estratégia. `FightStudy.review` é a mesma para o botão opcional no intervalo e para a IA. A aba Placar mantém a estimativa independente da transmissão. Quando o regulamento avalia a luta inteira, o jogo registra um voto por juiz em `ballots` no lugar das notas por round. Os resultados de saves anteriores ficam como foram registrados.
- O gráfico Ritmo da luta separa os golpes significativos acertados em blocos de 30 segundos e mostra o tempo em pé, no clinch e no chão. `timeline` é opcional e aparece em lutas narradas, da equipe, principais e de cinturão. `Bout.STAT_KEYS` passou de 18 para 21 campos, com finalizações encaixadas, contragolpes certos e quedas encadeadas. Os formatos com 13, 16 e 18 campos permanecem válidos. Um save da 1.93.0 foi incluído em `tests/saves/`.
- `Rankings.title_queue` considera os resultados na categoria nas últimas 78 semanas, a posição do rival na data da luta, a inatividade e o interino. A tela da disputa exibe os motivos e preserva o ranking publicado. A fila orienta propostas da liga, cinturões vagos e sugestões no modo presidente. `Venue.following` leva a torcida conquistada com vitórias na cidade para a escolha de adversários e a previsão de ingressos por até 104 semanas.
- No modo presidente, a lista de duplas de A Casa da Luta confere de novo os técnicos e a quantidade de prospectos disponíveis. Ao vencer o prazo, entra a primeira dupla que ainda pode assumir. Se todas saíram, a produção consulta as categorias de novo antes de cancelar. Abrir a tela não altera a ordem original. Na liga rival, o teste de fechamento cobre o retorno de todos os profissionais ativos ao ranking e o caso do ex-campeão que se aposenta no meio da temporada.
- A nova sonda `tools/fight_study_probe.gd` compara 62 pares de lutas rápidas e acompanhadas, os tempos e acertos, a leitura dos técnicos, as duas formas de julgamento, o histórico, as estatísticas, a fila e a memória local. Ela faz parte da verificação do PR. No Godot 4.7.2 passaram as 54 marcas dos estilos e as carreiras de dez anos nos dois papéis. Na amostra de 1.200 lutas, 27,9% terminaram por KO/TKO e 20% por finalização. A nova referência de 26 semanas coincide nos dois modos de execução, com 624 lutas. São parâmetros de jogo, sem calibração oficial por organização.
- Capturas e aplicação do ajuste de intervalo verificadas no Linux em orientação vertical. Falta testar em um aparelho Android.

## Rodada 101 de 13/12/2026 — Noite de Luta 1.93.0 (versionCode 126) — Retratos do Mundo real

- Os 241 atletas do elenco e as 72 pessoas adicionais da história têm interpretações desenhadas em `data/world/retratos_reais.json`. O jogo aplica os traços pelo nome na ficha e nos retratos estáticos, inclusive em carreiras antigas. As lendas têm ajustes de cabelo e grisalho. O modo fictício e a animação da luta seguem como antes.
- `RealPhotos.portrait_look` monta uma cópia só para o retrato. O editor conserva os traços não editados, registra as escolhas em `look0.portrait_keys` e remove essa lista ao restaurar o original. Um visual importado pelo editor tem prioridade. A semente da carreira e o formato dos saves continuam os mesmos. A versão do cache de retratos passa a 44.
- Na carreira livre, escolher Mundo real e Baixar fotos inicia uma fila opcional no aparelho. Em Opções → Mundo real dá para acompanhar, parar ou pedir as que faltam. Em Foto na ficha dá para escolher uma imagem da galeria, arrastar, ampliar, salvar ou voltar ao desenho. A escolha na galeria prevalece sobre pedidos já em andamento e o retrato aberto se atualiza quando a imagem fica pronta.
- `data/world/fotos_ufc.json` contém só caminhos relativos. As fichas e os cabeçalhos HTTP dos 296 endereços (241 do elenco e 55 históricos) foram conferidos em 13/12/2026. A disponibilidade depende dos sites. Sem endereço direto o jogo tenta a ficha e a Wikipédia com filtro de licença livre, confere o nome e mantém o desenho se não obtiver foto. Nenhuma imagem de terceiros acompanha o APK. As imagens guardadas em `user://fotos_reais` valem entre carreiras e ficam fora da exportação da carreira.
- Ao criar um mundo, Holly Holm passa a ter uma só ficha no elenco e na história. O vínculo usa nome, país e ano de nascimento. Saves anteriores preservam os IDs existentes.
- Verificados no Godot 4.7.2 os 313 perfis, os endereços exclusivos, a preferência da galeria, a troca de textura, as edições, o recorte, as carreiras de Mundo real por oito semanas, 52 semanas de simulação e 1.200 lutas. Capturas no Linux e início da fila nos dois papéis com resposta local simulada. Falta validar a galeria nativa e a rede no aparelho Android.

## Rodada 100 de 13/12/2026 — Noite de Luta 1.92.0 (versionCode 125) — A temporada e a disputa por espaço

- O camp, a pesagem e os dois modos de carreira usam a mesma previsão de viagem em `FightJourney`. O último treino define a origem. Há fusos padrão por cidade ou país, sem horário de verão, e altitude para as sedes cadastradas. A semana extra de hospedagem reduz os efeitos e só é cobrada na última semana do camp. A reserva aparece na agenda e no custo previsto. Uma mudança de sede pode dispensar a viagem. Falta de caixa cancela o benefício e substitutos de última hora não podem reservar.
- A IA leva a equipe e a bolsa em conta ao decidir chegar cedo. Os minutos efetivamente disputados nas últimas 26 semanas, o intervalo entre lutas e as derrotas por interrupção pesam no descanso. Quem volta depois de 34 semanas recupera o ritmo no primeiro round. A altitude cobra mais fôlego em sequências longas. A ficha de carreira, os cards, a proposta e o plano de luta mostram essas condições.
- A negociação leva em conta a viagem longa com pouco aviso. O retorno de um nome conhecido aumenta o interesse, duas organizações na mesma cidade disputam público e o casamento de lutas considera o nível comprovado e a sequência de vitórias. Uma decisão dividida movimenta menos a avaliação Elo.
- Em pé, o motor resolve o corte da saída e o pivô com movimentação, leitura, estilo, guarda, pernas e esforço. O ângulo influencia sobretudo o contragolpe. Em Números → Mapa, o rastro é uma estimativa dos últimos lances exibidos. O corner e a análise da luta usam pressão e saídas. Só resultados novos gravam essas duas estatísticas. As listas antigas de 13 e 16 campos continuam válidas.
- No 2D, a trajetória move quadril, joelhos e pés. A projeção em profundidade aproxima os planos antes do contato. A câmera gira com amortecimento, a grade e a lona acompanham a perspectiva e o replay conserva o ângulo. O material reaproveita as articulações desenhadas para projetar a sombra da guarda no tronco e recebe luz refletida da lona. O 3D compartilha o movimento e reaproveita o esqueleto na câmera. Movimento reduzido desliga o giro.
- Em `fight_context_probe` há testes de viagem, caixa, calendário, retorno, pivô e gravação. `fight_live_runner --painel --girar` registra o mapa. `fight_strip --case=arena --estilos --circuito` encena trocas de eixo reproduzíveis. O save da 1.91.0 veio do commit f243ca1 e passou pela migração. A referência de 26 semanas mudou para 5d77645a4e7465f8 com 604 lutas, idêntica em série e em paralelo.
- Os dez anos com semente 2027 passaram nos dois modos. A média do top 5 foi de 83,3 a 82,6 no empresário e de 82,7 a 83,5 no presidente. Nas 1.200 lutas houve 19,3% de KO, 10,2% de TKO e 19,1% de finalizações. Os 144 pares com e sem narração bateram. A amostra de 60 lutas por estilo atingiu 53 de 54 referências. Na repetição isolada de 600 lutas o sanda atingiu as duas, sem ajustar o motor à amostra pequena.

## Rodada 99 de 13/12/2026 — Noite de Luta 1.91.0 (versionCode 124) — Estilos, corpos e iluminação

- O repertório sobe de 67 para 77 golpes. Entram o jab em recuo, o direto com passada, o gancho longo, o cruzado no corpo, o overhand de frente, o lateral com passada, o circular com a perna da frente, o chute baixo de saída, a joelhada diagonal e a cotovelada de volta. Cada técnica tem alcance, contato e quadros de preparação e retorno no palco. Cada uma das 31 escolas ganhou uma combinação e uma pose de saída. A massa e o esforço recente mudam o tempo de recompor a base.
- O perfil de estilo prepara as etapas, alvos e distâncias de cada combinação antes das lutas. A memória das defesas reduz a vantagem de repetir uma sequência previsível. Dano nas pernas e esforço afetam o uso de chutes. A pegada cansa na grade, no chão e em tentativas de finalização. Há recuperação em pé e no intervalo. A aba Números lê as reservas do último lance exibido. O técnico pode apontar o desgaste e a sequência que o adversário aprendeu a ler.
- Em Corpo e Porte, nove novas silhuetas elevam o total a 21. A geração dos atletas mistura as proporções de forma estável, respeita a edição por eixo e conserva altura, peso e envergadura. Os modelos também aparecem em `tools/physique_sheet.gd`, páginas 4 a 6. `Portraits.VERSION` passou a 43. Não houve mudança no formato dos saves.
- Na luta 2D, o brilho da pele varia com o suor de cada atleta. A luz de recorte separa os ombros do fundo e a sombra entre os corpos aumenta quando se aproximam. Foco e cor dispensam os mipmaps da tela. A cópia inteira continua necessária no renderizador de compatibilidade. A grade reaproveita a projeção dos arames, a torcida desenha braços visíveis em lote e as curvas de golpe ficam em cache por escola, alvo e lado da guarda.
- No primeiro teste de empresário a média do top 5 caiu de 82,9 para 79,6 em dez anos. A safra mensal agora admite estreantes com nível base de 37 a 60, antes de 37 a 57, conservando o bônus de experiência amadora e sem alterar atletas já existentes. As réguas do teste continuam iguais.
- `tools/fight_strip.gd` aceita `--case=arena --estilos` para a demonstração roteirizada, `--case=golpes12 --contatos --max=10` para os dez contatos e `--case=arena --evolucao --marcas --org=ufc --medir` para medir 180 quadros após 30 de aquecimento. Para a medição, usar Godot com janela, `--disable-vsync --fixed-fps 30`, tamanho da janela e palco de 936 × 624, sem gravar filme. O APK e os vídeos ficam fora do repositório.
- A sonda de estilos agora classifica socos, chutes, joelhadas e cotoveladas pelo catálogo do motor. Antes ela classificava técnicas ausentes das listas antigas como chutes. Passaram as 54 marcas de estilo, 144 pares de lutas com e sem narração, 42 combinações de físico e a verificação de 1.000 identidades. Em 1.200 lutas com semente 7 houve 18,8% de KO, 9,2% de TKO, 21,2% de finalizações, 49,4% de decisões e 1,4% de empates. As carreiras de empresário e presidente completaram 52 semanas. A impressão de 26 semanas foi `94e7fb5425f882b2` com 612 lutas nos dois modos de execução.
- Os dois testes de dez anos com semente 2027 passaram. No modo empresário o top 5 foi de 83,1 a 83,4 e no presidente ficou em 83,0. A varredura de 27.774 quadros não encontrou pé invertido. Os 154 contatos ficaram na tolerância e os 410 scripts compilaram. A aba Números foi conferida em retrato e paisagem.
- Na sequência de teste com renderização por software (Mesa llvmpipe), as chamadas de desenho caíram de 303,6 para 196,5 por quadro e o tempo médio de 150,6 para 118,8 ms. Uma amostra por versão, sem medição em aparelho Android físico.

## Rodada 98 de 13/12/2026 — Noite de Luta 1.90.0 (versionCode 123) — Arbitragem, comissão e público

- Em `Rig2D`, cada função tem figurino, proporções e acessórios próprios. As mãos articulam os dedos, as mangas e dobras seguem os braços e o tronco. O árbitro usa luvas, rádio e ponto de ouvido. Ele acompanha a ação com a cabeça e evita atravessar a dupla a cada mudança de lado no centro da lona. O médico tem uniforme verde, óculos e identificação. A entrada distingue os auxiliares da segurança.
- Para a equipe do jogador, o técnico principal usa os dados de rosto, idade e origem da contratação na caminhada e no intervalo. Os retratos da comissão nos menus diferenciam as funções pelo figurino. O cargo vai na chave visual do retrato e `Portraits.VERSION` passa a 42. O formato dos saves permanece igual.
- No intervalo o treinador espera a tabela sair antes da primeira orientação. O médico examina a cabeça e o queixo sem a tabela da transmissão sobre o atendimento. O painel de números da tela de intervalo continua disponível. O locutor leva o cartão de leitura, e ele e o repórter apontam o microfone para quem fala. Na entrevista a legenda fica acima da identificação, deixando os rostos livres.
- Quando há entrega de cinturão, um dirigente fictício com rosto estável por organização entra com a faixa, ajusta as mãos à cintura do vencedor e recua antes da entrevista. O anúncio continua vindo de `FightScreen`. As rotinas visuais usam sorteios próprios.
- `stands.gd` monta uma malha por fileira na arena e na caminhada. As pessoas variam em aparência e roupa. Os braços aplaudem e se levantam, os celulares acendem e as fileiras acompanham a câmera em velocidades diferentes. O porte do evento define a lotação. Reduzir movimento desliga as oscilações e os flashes.
- `tools/arena_cast_sheet.gd` mostra a equipe de perfil ou, com `--fichas`, os retratos do menu. `tools/fight_strip.gd` ganhou os casos `corner`, `exame` e `cerimonia --decision=0 --announce=cinturao`. A captura em filme aceita `--from` em quadros de simulação a 60 Hz e encerra o áudio antes de sair. O vídeo de demonstração usa sequências roteirizadas no Godot. O APK e o vídeo ficam fora do Git.
- O teste `tools/arena_probe.gd` cobre as duas posições do vencedor, presença do promotor conforme o título, alcance das mãos na entrega, identidade visual da arbitragem, fileiras do APEX e reutilização das malhas. Passaram a compilação de 410 scripts, a varredura de pés em 26.140 quadros, os 134 contatos e o mapa de danos. Em 1.200 lutas com semente 7, a distribuição permaneceu igual à da 1.89. As carreiras de empresário e presidente completaram 52 semanas. A simulação paralela de 26 semanas reproduziu a referência `53eb39e721a8bf62` com 610 lutas. Sem teste em aparelho Android físico.

## Rodada 97 de 13/12/2026 — Noite de Luta 1.89.0 (versionCode 122) — Apoio, impacto e placar ao vivo

- O repertório passou de 59 para 67 golpes. Jab de encontro, direto sobre o jab, gancho em pá, chute baixo de troca, lateral alto, chute chicote, joelhada longa e cotovelada em avanço ganharam preparação, contato e retorno à guarda. Cada um herda a preferência de sua escola pela técnica de origem. O gancho em pá também entra no clinch.
- No motor, a diferença de massa, a condição do apoio, o avanço do adversário e os contragolpes alteram a força transmitida. O peso natural aproxima a massa na noite da luta. A apresentação usa a velocidade dos quadris, a distância entre os pés e a inércia dos corpos para devolver parte do impacto pelo membro que bateu. As molas das articulações usam solução analítica por quadro. A grade absorve recuo e o deslizamento no nocaute termina por atrito ou por falta de espaço. A decisão do motor independe da animação.
- Na arena em 2D, o relevo da pele recebe luz de duas direções conforme a posição no octógono. O brilho do suor acompanha o volume em movimento. Antebraços e braços projetam sombras, e a aproximação de joelhos e cotovelos escurece o ponto de apoio.
- A tela da luta mostra valores de fôlego e dano e destaca os dez segundos finais. As abas Lances, Números e Placar ficam disponíveis durante o round. Em Números, a silhueta de cada lado mostra onde aquele atleta acertou. O mapa de danos continua mostrando onde sofreu lesões. Os desenhos compartilham `BodyMap`. A aba Placar calcula uma projeção por atleta apenas com os lances mostrados, sem revelar os cartões oficiais.
- `tools/arena_probe.gd` verifica o amortecimento em 24, 30, 60 e 120 Hz, o limite da grade, o atrito e os tempos de contato das oito técnicas. `tools/damage_probe.gd` confere também a projeção e a separação dos alvos. A sonda de alcance registrou 134 contatos (dois lados a 60 e 30 Hz), média 0,306 U e máximo 0,745 U, dentro do limite de 0,78 U. A varredura de pés passou em 26.140 quadros. Anatomia, arena, danos, fila e contexto passaram.
- Em 1.200 lutas com semente 7 houve 21,8% de KO, 8,3% de TKO, 20,4% de finalizações, 47,6% de decisões e 1,8% de empates. Os 144 pares narrados e silenciosos coincidiram. A amostra curta de estilos acertou 53 de 54 marcas (sanda com poucas capturas de chute). Com 240 lutas para o sanda, passou nas duas marcas. A impressão de 26 semanas mudou com o motor e foi idêntica na execução sequencial e na paralela (`53eb39e721a8bf62`, 610 lutas).
- Compilação de 408 scripts sem erros. Aquecimento regenerado para 186 classes e 41 telas. As carreiras de empresário e presidente passaram em 52 semanas e nos dois portões de dez anos com semente 2027, sem alterar as faixas. Para reproduzir a captura da luta em carreira, use `tools/design_shots.gd -- --runner=fight_live_runner --painel --girar` em perfil de teste. A demonstração roteirizada usa `tools/fight_strip.gd -- --case=arena --org=ufc --evolucao --marcas --filme` com 30 fps. O vídeo e o APK ficam fora do Git. Sem teste em aparelho Android físico.

## Rodada 96 de 13/12/2026 — Noite de Luta 1.88.0 (versionCode 121) — Ritmo de luta e transmissão

- `FightEngine` acumula o efeito de contatos próximos e o esforço de aparar sequências. Esses efeitos diminuem conforme o tempo de luta. A distância para a grade influencia o acerto. O inchaço se desenvolve depois do golpe. A avaliação do round inclui a qualidade dos contatos e os abalos causados.
- Em **Números**, precisão é a razão entre acertos e tentativas. Acertos limpos e de raspão são os extremos da escala de qualidade. Um abalo é um contato acima do limiar de impacto na cabeça. Os três contadores opcionais ficam no fim de `Bout.STAT_KEYS`. Resultados antigos mantêm os 13 campos originais e ocultam os contadores ausentes.
- Supercílio, maçã do rosto, nariz e lábio têm fluxos independentes, com redução no intervalo. O palco recebe o local do contato e guarda os fluxos por quadro de replay. Na queda das gotas, o desenho e a posição da marca usam a mesma trajetória. A intensidade de ferimentos continua ajustável em Opções. Esses valores são índices do jogo.
- `Rig2D` desenha a sombra da guarda, reflexos de suor e halos de contusão. As respostas a golpes retos, em arco, ascendentes e no chão variam com a direção e o apoio. A câmera corta de um canto ao outro e acompanha a saída para a encarada.
- A entrada de 6,6 s por atleta termina com os dois pés apoiados. Os gestos variam com a personalidade. A iluminação segue a batida. A seleção por gênero usa a faixa de entrada anterior e cinco arranjos instrumentais originais. Para regenerá-los, execute `python3 tools/musica_entrada.py` e reimporte no Godot.
- A abertura mostra as escolas e o espaço da carreira. A busca espera 140 ms após a última letra. `ProgressiveRoster` adianta as linhas próximas da área visível e mantém as anteriores ao tocar em Mostrar mais. O cartaz em repouso atualiza até 30 vezes por segundo e pausa fora da tela. O relógio da luta é independente.
- As sondas com 1.200 lutas e semente 7 deram 19,9% de KO, 9,4% de TKO, 19,6% de finalizações, 49,2% de decisões e 1,8% de empates. Os 144 pares com e sem narração coincidiram e as 54 verificações de estilo passaram. A impressão de 26 semanas é `c95b7c7ab6413def` em série e em paralelo. A carreira de teste da 1.87 com 1.337 atletas e 841 lutas avançou quatro semanas na 1.88.
- `tools/damage_probe.gd` confere os fluxos, o efeito dos intervalos, o replay e a gravação. `tools/arena_probe.gd` cobre trilhas e último apoio. `tools/design_shots.gd -- --runner=navigation_shots_runner --completo` testa a navegação. Em `tools/fight_strip.gd`, use `--case=arena --org=ufc --entrada --marcas` para a cena de teste com atletas fictícios. Para gravar com áudio, inclua `--filme` e passe `--write-movie /tmp/arena.avi --fixed-fps 30` ao Godot com uma janela do tamanho da cena.
- Os testes de dez anos com a semente 2027 passaram nos dois papéis. As sondas de contato e apoio registraram 118 contatos no alcance esperado e 24.964 quadros sem pés invertidos. No Xvfb com renderização por software, em 780 × 1688, um núcleo e a mesma carreira da 1.55, a montagem inicial de Rankings em lista caiu de 453,9 para 87,6 ms e de 1.436 para 309 nós. Incluindo dois quadros, caiu de 723,5 para 473,9 ms. Uma medição por versão. O desempenho no aparelho ainda precisa de teste.

## Rodada 95 de 12/12/2026 — Noite de Luta 1.87.0 (versionCode 120) — Arena 2,5D, disputa de posição e uniformes

- `FightStage2D` projeta o deslocamento lateral de cada atleta em perspectiva. A passada e a rotação dos ombros alteram a profundidade. A aproximação devolve os dois à distância de contato. `Rig2D` projeta os raios das seções do braço e da perna pela profundidade das articulações, com sombra de dois focos na lona. O material de `StageFX` resolve a luz por pixel a partir da inclinação do relevo, da orientação de cada membro e do suor. O editor e a ficha usam a mesma luz do palco no perfil. `BodyView` usa reflexo amplo e luz rebatida no corpo frontal.
- `Rig2D.secondary` integra duas molas acopladas para o cabelo e duas por perna para a barra. Os canais acompanham o replay, inclusive a troca de lado. Tranças e mechas soltas têm limite de comprimento e de altura na lona. O impulso do golpe e o apoio dos pés mudam a velocidade da queda. O repique considera a inércia do lutador e perde energia a cada contato. A apresentação continua usando malhas articuladas em 2,5D, com física aproximada para cabelo, tecido e quedas. Ainda podem ocorrer sobreposições em poses muito fechadas.
- `FightEngine` e o palco passaram de 49 para 59 golpes. Entraram jab no plexo, direto recuando, gancho nas costelas, uppercut no corpo, cruzado no pivô, chutes diagonal, curto e de escora, joelhada curta e cotovelada horizontal. Há preparação, contato, retorno e narração. A vantagem no clinch muda com a pegada, o fôlego e a grade. No chão, o controle precisa se estabilizar depois de uma passagem. Abrir a postura para golpear facilita a saída de baixo. Os lances levam a vantagem para o desenho da disputa de braços, da ponte e da base de quem está por cima. O texto da base passou para `Fighter.stance_name` para a sonda de técnicas funcionar fora da interface.
- Em **Visual → Roupa**, o calção combina seis estampas, três tecidos, três cortes e as cores da equipe, do país ou do jogador. O botão Sortear dessa aba troca o calção. A entrada aceita camiseta, moletom ou capuz. A IA escolhe pelo estilo e pela identidade do atleta, sem consumir o sorteio da carreira. O titular veste preto e ouro, branco e ouro ou o conjunto próprio. O desafiante usa a reserva quando há conflito. O uniforme habitual volta após a perda do título. As chaves opcionais `sh_print`, `sh_fabric`, `sh_walk` e `sh_title` viajam no visual do elenco e no save. `ChampBelt` e `BeltArt` desenham chanfros iluminados, rebites, pedras e placas laterais.
- A impressão das 26 semanas é `f4294cf4b614f56c` (622 lutas) em série e em paralelo. Em 1.200 lutas com semente 7, KO 17,9%, TKO 9,7%, finalização 21,2%, decisão 49,4% e empate 1,8%. As 54 marcas das escolas passaram após classificar os novos socos, joelhada e cotovelada na sonda. Passaram os 144 pares de simulação, a fila da transmissão, as carreiras de 52 semanas e as de dez anos nos dois papéis (semente 2027). O teste de empresário ultrapassou o limite de tempo ao disputar CPU com a captura de imagens e passou ao repetir com CPU separada. As réguas foram mantidas.
- `tools/arena_probe.gd` testa os dois corners, uniforme na entrada e na luta, intercâmbio de elenco, save, oscilação e repouso a 30 e 60 Hz, espelho e nocaute. A amostra gerou 35 combinações automáticas em 56 atletas. Conferidos 118 contatos, 20 identidades na sonda de anatomia e 24.964 quadros sem pés invertidos. Para reproduzir as imagens fictícias, use `tools/fight_strip.gd -- --case=arena --org=ufc` e `tools/design_shots.gd -- --runner=profile_shots_runner --out=DIR --roupa`. O utilitário de captura ainda pode avisar sobre ObjectDB ao sair. Validação gráfica no computador com Godot 4.7.2, pendente em aparelho Android.

## Rodada 94 de 12/12/2026 — Noite de Luta 1.86.0 (versionCode 119) — Posturas, técnicas e histórico do UFC

- As 14 técnicas de `FightSkills` combinam três dos 18 fundamentos treináveis. A aba Técnicas da ficha mostra os pesos, a diferença para os demais do top 15 da categoria e uma marca na barra. O motor recalcula na ação com a forma do dia, o plano e o desgaste. Jab, sequência, contragolpe, primeira entrada, queda em cadeia, controle por cima, tentativa de levantar e escape de finalização usam combinações diferentes. A diferença para o fundamento principal fica entre −8 e +8. Nos atletas gerados, quatro pontos fortes ou fracos distintos passam parte do efeito a um fundamento relacionado.
- `Rig2D` ajusta a guarda pela proporção dos braços e pelo perfil técnico. `FighterStage` planta os pés, move a mão da frente, transfere peso e baixa o centro de gravidade. O cartaz grande usa uma encarada mais ereta. A ficha enquadra pés e punhos. A pose da pesagem varia com a base e o físico. A lista do ranking mostra até cinco resultados, do mais antigo para o mais novo. A ficha comparativa ganhou quatro técnicas.
- Novas carreiras com o elenco incluído usam o recorte do UFCStats encerrado em 05/12/2026. Há 239 vínculos entre os 241 nomes, 234 alturas, 234 envergaduras e 236 bases, das quais 28 alternadas. Os dois sem vínculo único ficam sem estatísticas atribuídas. Os totais de 3.153 participações em lutas (cada lado conta uma vez) e até cinco resultados recentes de cada um estão em `data/world/ufc_sample.json`. Na aba Carreira, o arquivo do UFC fica separado do histórico reconstruído. O total da carreira substitui a parcela estimada pela observada, sem duplicar lutas. Quando o cartel é menor que a amostra, a contribuição é proporcional ao tamanho dele.
- Para reproduzir, baixe os quatro CSVs de [Greco1899/scrape_ufc_stats](https://github.com/Greco1899/scrape_ufc_stats/tree/9622cb8390d6ea4c33bce1b8a04139c9b72f220d) usados em `tools/ufc_sample.py` e rode `python3 tools/ufc_sample.py DIRETORIO` na pasta do jogo. A ferramenta confere nomes, grafias alternativas e categoria nos homônimos. As estatísticas vêm apenas de lutas identificadas com as duas linhas por round. É um recorte offline. Cartéis, academias, rankings, métodos sem registro, avaliações e lutas anteriores da simulação seguem sujeitos a estimativas.
- O arquivo de elenco aceita `mes`, `alterna` e `atributos` (objeto com as chaves de `Fighter.ATTRS` e números de 1 a 100). As notas explícitas prevalecem sobre a calibração. Remova `ufcstats` ao trocar a identidade de uma linha. Os saves usam o dicionário `vida` já existente. Novas técnicas e poses valem em carreiras em andamento. O jogo preserva as notas e o histórico dos saves antigos e respeita o elenco próprio importado.
- As sondas de dez anos passaram nos dois papéis com a semente 2027. A impressão de 26 semanas foi atualizada para `f8921fc0fbddb501` (625 lutas, igual em série e em paralelo). Em 1.200 lutas com semente 7, KO 21,2%, TKO 9,0%, finalização 16,2%, decisão 52,0%, empate 1,7%. Passaram também 54 marcas de escola, 144 pares idênticos, as duas carreiras de 52 semanas, `real_world_test`, `fight_context_probe`, 98 contatos e 24.964 quadros de pés. Use `tools/design_shots.gd -- --runner=profile_shots_runner --out=DIR` para reproduzir as capturas fictícias. O parâmetro `--arquivo` acrescenta uma amostra sintética para testar o componente do UFC. Testes em Godot no computador. O utilitário de capturas ainda pode registrar instâncias ObjectDB ao encerrar. Falta conferir em aparelho Android.

## Rodada 93 de 12/12/2026 — Noite de Luta 1.85.0 (versionCode 118) — Corpos e tatuagens

- Em **Visual → Corpo → Porte** há doze modelos, oito novos. Aplicar um modelo redefine os eixos do conjunto em uma única ação que pode ser desfeita. Os controles de composição continuam independentes. Trocar o modelo preserva massa, altura, envergadura e atributos. As medidas físicas ainda ficam em Medidas.
- Onze controles locais em `VisualIdentity.DETAILS` ampliam o desenho de peitorais, dorsais, cintura, ombros, bíceps, tríceps, quadríceps, posteriores de coxa, altura da panturrilha, definição e veias. Eles usam a semente visual sem consumir o sorteio da carreira. O controle de pelos do peito usa `look.chest_hair`. A ficha, os retratos desenhados e a luta consultam `AthleteAnatomy`. No palco, a contração do braço e da coxa segue a flexão. O enquadramento das fotos grandes abre espaço para os ombros. O cache de retratos passou à versão 41.
- Em **Visual → Corpo → Tatuagens**, escolha a região e o lado do atleta. O catálogo tem 37 motivos, incluindo dez novos, três tamanhos e seis opções de tinta contando a original. São 19 posições contando os lados. O top esportivo cobre quatro delas. As posições largas recebem o subconjunto adequado ao formato. A grade reproduz o traçado da luta. A opção Automático devolve a região ao gerador, Remover limpa só a região e Substituir todas aplica um conjunto. Sortear age na região ou no porte quando a aba Corpo está aberta.
- `InkStudio` valida as escolhas por região em `look.ink`. Uma manga ocupa a região do braço e o antebraço pode receber outra peça. `RigInk.for_face` compõe o desenho dos três modos com a semente visual, inclusive em elencos importados. Algumas identidades geradas com tatuagens também ganham um motivo na coxa, nas costelas ou na panturrilha. A escolha explícita de conjunto sem tinta limpa também o pescoço. A estrutura de gravação de carreira continua a mesma e as fotos da galeria não são alteradas.
- `tools/ink_studio_probe.gd` verifica a geometria de 568 combinações de região e motivo e a ida e volta pelo elenco de 24 físicos. A sonda de anatomia passou em 20 atletas, o teste de contato em 98 acertos e o dos pés em 24.964 quadros. O mundo manteve a referência de 621 lutas em 26 semanas. Foram rodados os dois papéis por 52 semanas e 1.200 lutas de amostra.
- Para comparar as três representações use `tools/physique_sheet.gd` a 1800x900 com `--page=0` a `--page=3`, com ou sem `--fem`. Para conferir o movimento use `tools/fight_strip.gd -- --case=impacto --tatuagens`. A captura do editor em `tools/design_shots.gd -- --runner=identity_editor_runner --corpo` também confere desfazer, remover, salvar e restaurar. A revisão visual foi feita no Linux, sem teste em celular físico. Texto novo só em português.

## Rodada 92 de 12/12/2026 — Noite de Luta 1.84.0 (versionCode 117) — Impacto e controle

- O repertório passou de 33 para 49 golpes e de 85 para 118 combinações nas 31 bases. O jab em avanço, o cruzado na saída, o chute crescente e a joelhada curva têm preparação, contato e retorno próprios. A escola muda os pesos e as sequências. A regra sem cotoveladas vale também para as novas técnicas.
- A margem do acerto, a base de apoio, a distância e a pegada afetam a transferência de força. O palco guarda a fração de tempo que passaria do contato para o próximo quadro. O ajuste do quadril respeita os comprimentos do atleta e reserva flexão para o uppercut e os ganchos. No chão, cada efeito parte da luva, do cotovelo ou do joelho. A reação, o áudio, o suor e a duração da pausa acompanham o impacto.
- O clinch conserva o dono da pegada. A disputa de braços pode inverter o controle na grade. O palco distingue nuca, cintura, braço e grade. Para levantar de baixo da montada, das costas ou da lateral, o atleta antes precisa recuperar espaço. Ainda pode voltar a ficar em pé quando o adversário abre mão da posição ou o árbitro separa a dupla.
- Nas 17 finalizações, o encaixe dá lugar a duas ou três etapas com gasto de fôlego, chance de defesa e risco de desistência em cada ajuste. A inversão após uma defesa entra nas estatísticas e na animação. A batida só aparece quando o resultado manda.
- As marcas vetoriais ganharam contraste, relevo e novas molduras. Nas versões pequenas das promoções, a inscrição secundária dá lugar à sigla. A liga rival e o reality usam o mesmo emblema no menu e na transmissão. O UFC usa os arquivos já presentes no projeto quando a opção está ligada. APEX e T-Mobile Arena distinguem as Fight Nights dos eventos numerados em Las Vegas. As sedes de outras cidades são associações do calendário simulado.
- A transmissão mostra o local no começo do round, diferencia a plateia do APEX e alterna precisão, golpes certos/tentados e dados de luta agarrada. O placar registra o golpe no contato e inclui lances pulados. Os novos campos ficam nos lances. As carreiras mantêm o formato de save.
- Para verificar o contato, rode `tools/strike_reach_probe.gd` nos dois lados do palco a 30 e 60 Hz. A sonda mede a distância da ponta à região do golpe em 98 acertos em pé com dois pares de teste. Não cobre toda combinação de altura, postura e movimento. O caso `tools/fight_strip.gd -- --case=impacto --org=ufc --frames=/tmp/quadros --every=2 --max=670` gera uma sequência encenada com atletas fictícios a 30 quadros por segundo.
- A distribuição de métodos foi calibrada sem mexer nas faixas de aprovação. A primeira década de presidente ficou abaixo de 42% de decisões no ano 9. Reduzimos o risco inicial de desistência e o multiplicador dos acertos limpos. Na amostra final de 1.200 lutas (semente 7), saíram 20,8% KO, 8,8% TKO, 20,7% finalizações, 48,0% decisões e 1,8% empates.
- Verificação no Godot 4.7.2 com 398 scripts compilados. As duas décadas passaram com a semente 2027. A simulação sequencial e a paralela produziram a mesma referência em 26 semanas e 621 lutas. Passaram também os 144 pares com e sem replay, 54 critérios de estilo, o ritmo da fila, a sonda contextual e os 24.964 quadros dos pés. Nos 98 contatos, distância média de 0,290 U e máxima de 0,686 U dentro da tolerância de 0,78 U. A captura usa o renderizador de compatibilidade no Linux. Ainda falta testar no aparelho Android e traduzir os textos novos para os outros idiomas.
- O teste visual foi no Godot em Linux. Falta conferir a instalação, a fluidez e a vibração num Android físico. Textos novos em português.

## Rodada 91 de 12/12/2026 — Noite de Luta 1.83.0 (versionCode 116) — Anatomia em movimento

- A ficha e a luta usam os mesmos cinco graus de definição muscular. Na ficha, o atleta distribui o peso entre as pernas e flexiona os cotovelos. A malha do tórax inclui a linha central do abdômen e o relevo do quadril. Luvas, top e calção ganham recortes e costuras. Cada grade de tecido vai inteira para a placa de vídeo.
- Em `Rig2D`, o ombro acompanha a elevação e a extensão do braço. As duas bordas dos cotovelos e joelhos seguem curvas próprias. A panturrilha contrai ao levantar o calcanhar e a sombra de contato passa para a ponta do pé. A respiração nas apresentações movimenta as costelas, o tronco e a guarda.
- O jogo calcula o relevo de braços, pernas e escápula uma vez por execução e reutiliza o atlas. A iluminação acompanha o giro do membro mesmo com o efeito de cinema desligado. Com cinema ligado, `StageFX` limita o brilho nas peles claras e ilumina as bordas na sombra.
- No plano pela grade, a malha em primeiro plano perde contraste sobre a cabeça, as mãos e o tronco de cada atleta. O rastro do movimento desaparece nas bordas. Teste do clinch com `fight_reel.gd -- --seed=26 --from=17 --stand --org=ufc`.
- `AthleteAnatomy.measure` preserva a envergadura de quem tem ombros estreitos e braços longos. Proteção para cadastros extremos entre 85% e 120% da estatura. O ajuste é visual e não altera os atributos, o sorteio da carreira ou o formato do save.
- `tools/anatomy_probe.gd` verifica 20 identidades e espelha a flexão de braços e pernas em seis ângulos. A checagem do quadril considera o comprimento individual do tronco. Também foram verificados `feet_scan` (21.500 quadros, zero pés invertidos), `fight_timing_probe`, `damage_probe`, `fight_context_probe`, `fight_consistency` (144 pares iguais) e `check_scripts` (397 scripts).

## Rodada 90 de 12/12/2026 — Noite de Luta 1.82.0 (versionCode 115) — Cartazes, cinturão e mapa de danos

- A abertura, o vestiário, as encaradas e as fichas usam a grade do octógono, faixas diagonais e as cores dos corners ou da equipe. A página do campeão recebe o dourado do cinturão. O desenho em `Ringside` acompanha o tamanho do painel. O menu inicial passou a indicar os dois mundos disponíveis.
- Em Rankings, **Disputa pelo cinturão** mostra campeão, interino, disputa marcada, calendário e sequência dos primeiros colocados. A ficha mostra as datas de descanso, suspensão, lesão e antidoping e a primeira semana que a marcação permite, de acordo com `Matchmaker.free_from`. A equipe do jogador treina leve durante a suspensão. `Camp` pausa o sparring, o custo e o bônus enquanto houver lesão ou suspensão e também verifica a condição do parceiro da academia. As escolhas ficam guardadas.
- Toque em **Danos +** no placar para pausar e abrir o mapa. Ele também aparece no intervalo, no resultado, na carreira do atleta e nos detalhes do evento. A barra considera cabeça, tronco e pernas. `FightDamage` converte a simulação para índices de 0 a 100. Cada round registra o dano acumulado até o gongo ou a interrupção, o inchaço, os locais de corte, o fluxo nesse momento e o pico em cada bloco de 30 segundos. O intervalo trata o fluxo e o inchaço antes do próximo round. Os índices são medidas do jogo.
- `Bout.result.damage` contém uma lista por round, com um vetor por corner. A ordem fica em `FightDamage`. O campo `medical` registra as semanas de suspensão aplicadas no pós-luta. Para limitar o tamanho da carreira, o jogo grava nas lutas narradas, da equipe, nas principais, nas disputas de título e nos cards da liga do presidente. Saves anteriores abrem normalmente, sem inventar dados para resultados antigos.
- O palco 2D e o replay distinguem os cortes de supercílio, maçã do rosto, nariz e lábio e os chutes na coxa ou na panturrilha. O sangue parte do corte, as marcas da lona escurecem com o tempo e o gelo reduz o inchaço. A opção de ferimentos continua com três níveis.
- Verificação adicional com `tools/damage_probe.gd` e `tools/fight_consistency.gd`. O primeiro cobre corte, reabertura, replay, gravação e sparring. O segundo compara também os dados de cada round e os picos da série nos 144 pares. A ferramenta `fight_reel.gd` atualiza o relógio da transmissão ao gravar.

## Rodada 89 de 12/12/2026 — Noite de Luta 1.81.0 (versionCode 114) — Combate, editor e Mundo real

Integra as duas frentes a pedido do dono do jogo. A 1.80.0 do Mundo real (`d52a7c4`, #126) traz 241 atletas, histórico, ligas e fotos locais. O trabalho de animação e personalização (`b8f6a22`, #128) traz o motor, as reações, a iluminação e as poses do retrato. As rodadas 86 e 87 ocorreram nos dois branches. Os registros abaixo identificam cada frente.

- Na ficha do atleta, o menu **Foto** alterna entre a foto guardada e o retrato desenhado sem excluir a imagem. O editor de rosto oferece a mesma escolha quando existe foto. A pose só muda o desenho. A escolha fica na carreira e os arquivos de foto continuam no aparelho.
- O elenco mantém os campos descritivos da 1.80.0. Na criação de carreira, primeiro entram os dados da ficha e depois os controles do editor. Assim o perfil não apaga roupa, traços, corpo ou pose já escolhidos. A exportação continua sem fotos nem caminhos locais. Cache de retratos 40.
- Com o motor novo, o nível médio do top 5 caiu de 83,9 para 79,9 no teste de dez anos de empresário. A nova safra passa a chegar com nível base de 37 a 57 e dois pontos por ano acima dos 20, até 14 de bônus pela experiência amadora. A referência de 26 semanas passou para `3a9e32fd335d9fbb` (616 lutas). A Action mostra o relatório dos dois papéis mesmo se o primeiro reprovar. Os limites do teste permanecem os mesmos.

## Rodada 88 de 12/12/2026 — Noite de Luta 1.80.0 (versionCode 113): fotos de verdade no Mundo real

**Pedido da dona** (12/12): "Tem que ficar realmente parecido", "Puxe todas as fotos de todos os lutadores", "pega no site do ufc". Mesmo branch e PR 126. Só no Mundo real; o mundo fictício não muda. O site do UFC e a Wikipédia são bloqueados no ambiente de desenvolvimento, então **as fotos são baixadas no celular**, nunca entram no git. Não testado em celular de verdade (nem o download).

**O que mudou**
- `RealPhotos` (`scripts/generation/real_photos.gd`): fotos em `user://fotos_reais/<slug>.png` (o slug é o do endereço do site do UFC: "jiri-prochazka"), valem pelo nome e passam de uma carreira para outra. Recorte (`crop`): PNG recortado de corpo inteiro (o do site do UFC) acha a cabeça pelo alto da figura e corta cabeça e ombros; foto com fundo vira quadrado do alto, com o pé e os lados esmaecidos. Achar a foto: `parse_ufc` (foto `athlete_bio_full_body` da página do atleta, senão a imagem do topo, senão `og:image`) e `parse_wiki` (API da Wikipédia, só imagem de licença livre).
- `RealPhotoFetcher` (`scripts/generation/real_photo_fetcher.gd`): baixa no aparelho, 4 de cada vez, pendurado na raiz (continua se trocar de tela). Site do UFC primeiro (`www.ufc.com/athlete/<slug>`), Wikipédia se não achar. Lista: elenco do `mundo_real.json` e as lendas da `historia_real.json` (`RealPhotos.wanted`; a entrada do elenco pode ter `"ufc": "<slug>"` quando o endereço do site for diferente do nome).
- Retrato: `Portraits.spec_of` põe `photo` (caminho e `RealPhotos.rev`) para lutador real com foto; a thread dos retratos lê a foto em vez de desenhar (não grava no cache de retratos). Vale para lista, ranking, ficha, cartazes. **O boneco da luta 2D e o corpo inteiro continuam desenhados.**
- Telas: Opções › Mundo real › "Baixar fotos do UFC" (andamento na linha, tocar de novo para) e "Apagar as fotos". Ficha do lutador real: botão "Foto" (baixar só a dele, escolher na galeria, voltar ao desenho).
- `export_presets.cfg`: `permissions/internet=true` (primeira vez que o jogo usa a rede).

**Verificação**: `check_scripts` 0 erros; `tools/real_photos_test.gd` (novo, na Action): nome no endereço, foto achada em páginas e respostas de amostra, recorte de corpo inteiro e de foto comum, leitura de JPG e PNG, retrato trocando com a foto e lutador inventado sem foto. Capturas: `tools/real_photos_shots_runner.gd -- --fotos=DIR` (DIR com `corpo.png` e `foto.jpg` de teste). Impressão do mundo igual.

## Rodada 87 de 12/12/2026 — Noite de Luta 1.79.0 (versionCode 112): rostos do Mundo real mais parecidos com os de verdade

**Pedido da dona** (12/12, 11:20 de Brasília, com um retrato do jogo anexado): "Preciso que voce consiga deixar eles mais parecidos de vdd". Mesmo branch e PR 126. Só no Mundo real; impressão do mundo fictício igual. Não testado em celular de verdade.

**O que mudou**
- **Rosto da ficha** (`mundo_real.json › rosto`, lido em `RealWorld._profile`): formato do rosto, forma dos olhos, nariz, boca, sobrancelha, queixo e expressão pelos nomes do `FaceGen` (`look` fs, es, ns, mt, bw, cn, ex), mais um ajuste fino `{traço: fator}` (`look.fx`, aplicado em `FaceGen.features_finish` antes do `_proportion_guard`: queixo, maçãs, largura do rosto, nariz, lábios, olhos). 51 dos mais conhecidos têm o rosto descrito em `tools/mundo_real_perfis.py` (`R(...)`).
- **Cor natural**: todo lutador real tem cor de cabelo da ficha (ou a natural da origem) e grisalho fixo (`visual.grisalho`, `look.gr`, padrão 0). Acabaram a barba branca e o cabelo loiro sorteados (Usman, Edwards, Volkanovski, Yan...). Homem sem barba na ficha fica sem barba.
- Folha de conferência: `tools/real_faces_sheet.gd` (retratos grandes lado a lado, `--nomes=`).

**Verificação**: `check_scripts` 387 scripts, 0 erros; `real_world_test` tudo certo (Pereira com o rosto da ficha, Usman sem barba branca); impressão do mundo igual.

## Rodada 86 de 12/12/2026 — Noite de Luta 1.78.0 (versionCode 111): Mundo real com a história de verdade do UFC, as outras organizações, rosto e corpo de cada lutador e 241 nomes

**Pedidos da dona** (12/12): "Deixar a historia de todo o universo igual vida real, tanto ufc quanto outras competiçoes" e "Isso no modo licenciado ok"; depois, "Ajustar de maneira realista o rosto e corpo de todos os lutadores reais e criar um catalogo muito mais ampliado de lutadores reais, com personalidade, atributos e historia realistas e condinzentes com a vida real". Branch `claude/project-thread-q3w7oh` (PR 126), sobre a 1.77.0. Só no Mundo real: a impressão do mundo fictício (`f31668f744d68d51`) não mudou. Não testado em celular de verdade.

**O que mudou para quem joga (só no Mundo real)**
- **A história do UFC de verdade** (`data/world/historia_real.json`, gerado por `python3 tools/historia_build.py --real` a partir de `tools/historia_real/`): 116 lendas (de Royce Gracie a Joshua Van), os torneios de uma noite de 1993 a 1997, a linhagem de cada cinturão desde a criação da categoria até dezembro de 2026 (386 lutas, 144 reinados, com vagas, interinos promovidos e empates), as eras (SEG, Zuffa, o TUF, Fox, WME, a Ilha da Luta, TKO e a Casa Branca), lutas marcantes fora da linhagem e o Hall da Fama do UFC (Royce e Ken Shamrock em 2003 até Cormier em 2022). A numeração das noites segue a real (`History.REAL_CURVE`) e cada luta cai no mês dela.
- **Como entra**: `RealWorld.activate` liga o `History.doc()` real; no `WorldGenerator.generate` a lenda que ainda luta é o lutador do elenco com o mesmo nome (`RealWorld.apply` guarda em `w.lore.ids` e tira do cartel as lutas que a história põe na liga). `History._division` no mundo real vai até hoje sem corte e sem anos inventados (`_real_tail`): o último dono é o campeão do elenco, o reinado dele fica aberto e as defesas daqui para a frente contam. `LeaguePast` não inventa lutas de quem é lenda; lutador real nasce sem cinturão de enfeite. Interino que virou linear: evento `promo` da linhagem, reinado com `desde`.
- **Outras organizações**: as ligas rivais viram a PFL e o ONE Championship (`RealWorld.league_name`, nome em `mundo_real.json › organizacoes.ligas`); o circuito da Ásia passou a ser o Brave CF; a aba Outras ligas do Combate mostra Pride, WEC, Strikeforce, Bellator, PFL e ONE com anos, frase e campeões que marcaram (`historia_real.json › outras`, `CombateScreen._real_orgs`).
- **Rosto, corpo e jeito de cada lutador** (`RealWorld._profile`): etnia e terra (rosto, cabelo e barba da cultura), cabelo, cor, barba, tom de pele, olhos, tatuagens, músculo e gordura, orelha de lutador, altura, envergadura, cidade natal, os dois traços de personalidade e os pontos fortes e fracos (`perfil`: "queda++ por_cima+ por_baixo-", sobre o nível do lugar). Rostos continuam desenhados pelo jogo, não são retratos.
- **Catálogo de 177 para 241 lutadores** (20 a 24 por categoria) e história de vida escrita para os principais (`bio`; `Bio.lines` usa a do arquivo antes da da lenda). A fonte dos perfis e dos nomes novos é `tools/mundo_real_perfis.py`, que junta tudo no `mundo_real.json` (o JSON continua editável e importável).
- Elenco de dezembro de 2026: Pereira nos pesados, Rakić e Whittaker de volta às categorias deles, Natália Silva campeã dos moscas, Amanda Nunes de volta, cartéis depois das lutas de 2026.

**Verificação**: `check_scripts` 386 scripts, 0 erros. `real_world_test` com checagens novas (Coleman primeiro campeão dos pesados, reinado de Gane aberto com uma defesa, linhagem até o campeão de hoje nas 11 categorias, Anderson Silva com 10 defesas, Makhachev lenda e lutador do elenco com dois cinturões, Royce no Hall, PFL e ONE, cabelo, barba e etnia do arquivo válidos, biografia escrita) e a carreira fictícia seguinte voltando à história inventada. Capturas em `tools/real_world_shots_runner.gd` (fichas, as quatro abas da História, Outras ligas).

**Ficou para depois**: métodos de algumas lutas de 2026 que a fonte não dava (ficaram como decisão, com nota); prêmios anuais reais; pena feminina; lutas de quem não é lenda abaixo do topo são as geradas.

## Combate e visual · Rodada 87 de 12/12/2026 — Noite de Luta 1.79.0 (versionCode 112) — Ritmo de luta, animação e retratos

Base 1.78.0 (`b5e9189`, PR #127). O branch `codex/ndl-179-combate` inclui também a 1.77.0 do mundo real (#126).

- **Luta**. O esforço de uma sequência reduz o ritmo e a precisão por alguns segundos. Golpes de raspão têm impacto menor que acertos limpos. O cardio e a posição afetam a recuperação. A guarda aprende o alvo recente, o que favorece variar a linha. Recuar exige espaço. A saída do chão agora usa quem está por cima após a raspagem e leva em conta a grade e o repertório dos dois. Ringues não oferecem apoio na grade ao levantar.
- **Palco 2D**. Cada atleta respira no próprio ritmo e baixa a guarda com o cansaço. Golpes bloqueados voltam antes, golpes no vazio demoram mais. Cabeça, tronco e apoio cedem em tempos diferentes. A luz preserva tons de pele e a sombra acompanha o corpo no chão. O painel registra o chute na perna na coluna certa. O replay guarda a respiração e só estende a janela nos nocautes.
- **Visual → Rosto → Forma**. Direção do rosto, inclinação da cabeça e posição do queixo controlam a pose na foto. Os campos opcionais `visual.portrait_turn`, `visual.portrait_roll` e `visual.portrait_pitch` aceitam valores de −1 a 1 no elenco. Sem edição, a pose vem da semente visual. A luz e o olhar acompanham a rotação. O sorriso move também maçãs e pálpebras. Retratos gerados, cache 39. A pose não altera os atributos nem a cabeça no palco.
- **Calibração**. Em 250 lutas de meio-médios com semente 7, o tempo no chão passou de 42,9% para 32,1% e as tentativas de golpe em pé e no clinch subiram de 3,4 para 5,0 por atleta por minuto. A amostra ainda tem mais chão e menos volume que as faixas de referência de `fight_pace_probe`. Em 1.200 lutas de 12 categorias, 29,1% acabaram por KO ou TKO, 18,6% por finalização e 51,1% por decisão. A simulação rápida e a assistida coincidiram nos 144 pares da sonda. A nova referência de 26 semanas é `201b74136e8aa369` em sequência e em paralelo.
- **Verificação**. Os 387 scripts compilaram. O teste de mil identidades conferiu também a persistência da pose no save e na troca de elenco. As sondas de contexto e tempo passaram. O teste de animação percorreu 21.500 quadros sem pés virados para trás após a correção do apoio na transição do intervalo. Conferência visual no Godot 4.7.2 em Linux, sem teste em aparelho Android físico.

## Combate e visual · Rodada 86 de 12/12/2026 — Noite de Luta 1.78.0 (versionCode 111) — Retratos, corpo e editor de visual

Base 1.77.0 do Mundo real (afdd9c9, PR #126). Branch `codex/ndl-178-visual`. Os personagens continuam com rostos originais gerados pelo jogo e editáveis. Nenhum retrato ou imagem de atleta foi incorporado. Ainda sem teste em celular físico.

- **Ficha → Visual** abre o rosto. Geral, Retrato, Perfil, Corpo e Guarda alternam o enquadramento. A prévia fica ao lado dos ajustes na tela deitada larga. Desfazer guarda até 32 ações e Original recupera também as medidas. Os quatro modelos de porte alteram proporções sem mudar o peso ou os atributos.
- **Rosto e corpo** ganham controles de olhos, sobrancelhas, nariz, orelhas, cicatrizes, sardas, cor da barba, pescoço, caixa torácica, ombros, antebraços e panturrilhas. `VisualIdentity.DETAILS` complementa o genoma v1 por semente, sem gravar dados nos saves antigos. `AthleteAnatomy.measure` compensa o comprimento do tronco nas pernas. `FaceShade`, `PortraitView`, `BodyView` e `Rig2D` usam os traços comuns. Perfil com contorno curvo, pálpebras e boca alinhadas à cabeça. Cache `Portraits.VERSION` 38.
- **Configurações → Mundo real → Exportar elenco** inclui os visuais editados na carreira real aberta. Importar vale para as próximas carreiras. A correspondência usa nome e sobrenome únicos no arquivo. `RosterLook` aceita um objeto `visual` parcial, por exemplo `{"an_brow": 0.4, "marks": 2, "an_calves": -0.25}`. Eixos `an_*` vão de −1 a 1. Um objeto com `semente` substitui as escolhas automáticas e preserva o sorteio do desenho separado da semente de simulação. As medidas editadas vão em `altura`, `envergadura` e `peso_habitual`.
- **Verificação local com Godot 4.7.2** incluiu os 387 scripts, mil identidades, 21.500 quadros sem pés invertidos, 100 lutas por divisão, 52 semanas nos dois papéis, impressão digital da carreira, transferência entre carreiras em `real_world_test`, capturas de luta e o editor com gravação em disco. Ao encerrar, o capturador do editor por vezes avisa sobre instâncias RefCounted. As verificações de persistência passam.

## Rodada 85 de 11/12/2026 — Noite de Luta 1.77.0 (versionCode 110): Mundo real, com os lutadores, as academias e as organizações de verdade

**Pedido da dona** (11/12, 15:48 de Brasília): "Quero criar uma opção para todo o mundo ser real e licenciado. com lutadores da vida real." e, logo depois, "É uma versão PESSOAL minha". Branch `claude/project-thread-q3w7oh`, sobre a `main` 1.76.0/109. Não testado em celular de verdade.

**O que mudou para quem joga**
- **Carreira nova: Mundo fictício ou Mundo real** (`new_career_screen.gd`, `RealWorld.pending`). Vale para empresário, presidente de organização nova e presidente do UFC. Cenários continuam fictícios.
- **Mundo real** (`scripts/generation/real_world.gd`, `RealWorld.apply`, chamado no `WorldGenerator.generate` antes das famílias e dos rankings): 176 lutadores do UFC (campeão e top 15 de 8 categorias masculinas e 3 femininas; a pena feminina segue inventada) tomam o lugar dos gerados na mesma posição do ranking. Ficam o nível, o rating e a fama do lugar; vêm do arquivo nome, apelido, país, idade, estilo de base (atributos refeitos por ele), cartel e academia. `_order` acerta o rating para a fila do ranking sair na ordem do arquivo, e o primeiro de cada lista é o campeão. Rosto continua gerado (nada de retrato de gente real); dá para mexer no Visual.
- **Academias reais**: 26 (American Top Team, City Kickboxing, Eagles MMA, Fighting Nerds, Chute Boxe Diego Lima, MMA Factory...). Cada uma toma o nome de uma equipe inventada do mesmo país (sempre sobra uma inventada no país) ou entra como equipe nova. Lutador real sem academia no arquivo vai para uma inventada, nunca para uma real que não é a dele.
- **Organizações reais**: circuitos continentais (Cage Warriors, Jungle Fight, LFA, EFC, ONE Championship, Eternal MMA, com sigla no emblema: `RealWorld.circuit_logo`) e promoções nacionais (KSW, Oktagon, ACA, RIZIN, Road FC, Fury FC, PFL...). `RealWorld.activate` troca os nomes em `DataDB.mma()` (continental, national_promos e promo_marks) e devolve os inventados; `RealWorld.sync` roda no `GameManager.start_career` e no `load_save`. RIZIN e DEEP usam regras de ringue (`Promotions.REGIONAL`).
- **As lendas inventadas que ainda lutavam** (`History.add_active`) ficam aposentadas no mundo real. A história da liga de antes do jogo (linhagem desde 1993, Hall, prêmios) continua a inventada.
- **Sem irmão inventado para lutador real** (`Vida.seed_families` e `_older_for` pulam `RealWorld.is_real_fighter`, marca `vida.real`).
- **Elenco editável** (Configurações › Mundo real): Exportar elenco (JSON), Importar elenco (`user://mundo_real.json`, conferido por `RealWorld.check_file`) e Voltar ao elenco do jogo. Vale para as próximas carreiras de mundo real.
- Arquivo: `data/world/mundo_real.json` (formato no `_doc` dele). Ranking de base: UFC de setembro de 2026 (Wikipedia) e o peso-mosca de 5/12/2026 (ufcalendar). Cartéis, anos de nascimento e estilos são aproximados, feitos de memória: conferir e corrigir no arquivo.

**Verificação**: `check_scripts` 385 scripts, 0 erros. `tools/real_world_test.gd` (novo, na Action): os 176 no mundo, campeões e top 6 de cada categoria reais, academias, cartel, circuitos reais, sem irmãos, save e volta, 8 a 26 semanas, presidente do UFC e a carreira fictícia seguinte voltando aos nomes inventados. Impressão do mundo `f31668f744d68d51` igual à referência (o mundo fictício não mudou). Capturas: `tools/real_world_shots_runner.gd`.

**Ficou para depois**: história real (linhagem dos cinturões, Hall da Fama); pena feminina; mais lutadores abaixo do top 15; país de quem a lista não tem no jogo (Joshua Van e Joselyne Edwards como EUA, Chimaev e Albazi como Suécia).

## Rodada 84 de 11/12/2026 — Noite de Luta 1.76.0 (versionCode 109): rosto de perfil, careta e força no golpe, o jeito da ficha na luta, veias, antebraço na ficha e retratos pequenos mais humanos, junto com a 1.75.0

**Pedido do dono** (10/12, 15:39 de Brasília, na lista de dez itens): "Melhores tatuagens, corpos, rostos e cabelos na luta 2d", "melhores animações, contatos e clinch", "Rostos dos retratos mais próximos de humanos" e "Mais personalidade e “unicabilidade” de cada lutador". Retomada combinada às 00:51 ("seguimos 00h51"). Branch `claude/project-thread-cbowjz`, sobre a `main` 1.74.0/107, **juntada com a 1.75.0/108 da rodada 83** (PR 124, branch `3es5zs`, `421f0043`), sem conflito. Por isso esta é 1.76.0/109 e `Portraits.VERSION` 37 (a 1.75.0 já usava 36).

**O que mudou para quem joga**
- **Rosto de perfil na luta 2D** (`Rig2D._prep_eye`, `_head_body`): o olho virou cunha de perfil (canto de trás fechado, frente redonda da córnea, íris estreita encostada nela), com a abertura, a inclinação, a pálpebra pesada, a dobra (ou pálpebra lisa) e o olho fundo de cada um vindos do `FaceGen` (`eye_h`, `eye_tilt`, `lid`, `hooded`, `monolid`, `deep`, `bulge`). Antes era o oval de frente para todos. A narina deixou de ser um ponto (lia como pinta): asa do nariz em arco atrás da ponta (`_ala`, largura pelo `nose_w`), sombra da narina e brilho da ponta. Lábios presos no contorno (`_hp[9..11]`), o de cima na sombra e o de baixo com luz, com espessura de `lip_u`/`lip_l`, nos dois sexos; a bola rosa que saía da boca delas acabou.
- **Contato no rosto** (`Rig2D.wince`, `effort`; palco em `_impact`, `_life` e `_animate`): quem leva o golpe fecha o olho espremido, a sobrancelha desce e a boca abre no protetor (no corpo e na perna um pouco menos); quem bate semicerra o olho mirando até o contato; no clinch os dois fazem força, mais quem está preso na nuca. Entram no replay (`_frame`, índices 11 e 12).
- **O jeito da ficha na luta** (`Rig2D._manner_of` lê `Signature.habit`, o "Na encarada" da ficha): "Encara sem piscar" não pisca; "Sorri quando apanha" fecha o olho e abre um sorriso de canto (`smirk`); "Fala com o adversário o tempo todo" mexe a boca de tempos em tempos (`talk`); "Provoca de mãos baixas" baixa a mão; "Toca as luvas" toca as luvas; "Entra dançando" mexe os ombros; "Pula sem parar" quica mais; "Bate as luvas e aponta para o adversário" ganhou o hábito `aponta`. `smirk` e `talk` também entram no replay (índices 13 e 14).
- **Veias** (`Rig2D.veins`, `_arm_veins`): quem é seco e forte (a mesma definição de `physique_row`) tem a veia do antebraço serpenteando do cotovelo ao punho, com um galho, e a do bíceps nos mais secos; traço escuro com filete de luz, mais fraco em pele escura. Lutadora não tem. Sorteio próprio `hash([semente, "veias"])`.
- **Antebraço na ficha de corpo inteiro** (`BodyView._ink_pieces` usa `RigInk.pieces`, `_arm_ink` com o punho): a peça do antebraço da luta aparece também na ficha, no desenho estreito da luta (`RigInk.ASP_2D`), esfumando antes da luva. As costas continuam só na luta.
- **Retratos pequenos mais humanos** (`PortraitView._eyes`, `_eyes_finish`, `_nose`, `_nose_finish`): na lista e na ficha (64 e 112) o branco do olho acendia como dois pontos e a narina virava furo. O branco agora fica na sombra da pálpebra e da órbita (`small_k`), o reflexo pontual é mais fraco abaixo de 200 px e a narina pequena é mais leve. O retrato grande (220) não muda.

**Verificação**: `check_scripts` 383 scripts, 0 erros; aquecimento gerado de novo (174 classes, 41 telas, sem mudança). Pés: 21.500 quadros, 0 ruins. 720 lutas: KO 22,4%, TKO 8,5%, finalização 18,2%, decisão 50,3% (iguais à 1.74.0: o motor não mudou). Mundos de 52 semanas nas duas carreiras, os seis saves antigos, espaços, cenários, plano, troca, rival, rivalidades, reality e toques passam; impressão `f31668f744d68d51` igual à referência (619 lutas), paralelo igual ao sequencial. Década nas duas carreiras passa com os mesmos números (empresário caixa US$ 2,98 mi; presidente top 5 83,4, caixa US$ 92,2 mi). Folhas: rostos de perto (neutro, careta, força, sorriso, machucado), `fight_strip` troca, clinch, dano e melhor (replay) sem erro, `fight_body_sheet`, `body_sheet --tt=3` (antebraço na ficha) e retratos em 64, 112 e 220.

**APK**: `/mnt/project-files/noite-de-luta/NoiteDeLuta-1.76.0.apk`, assinado com a chave de teste estável (certificado 9315de2c…), SHA-256 516a29b6449a86d2d8a9d23de2c3090bee5602603ddd9e4c0eb1332d750f45fe. Workflow por versão renomeado para `apk-noite-de-luta-1.76.0.yml`.

**Ficou para depois**: o clinch e as animações em si (só ganharam rosto e força nesta rodada); o rosto da ficha de corpo inteiro (`BodyView`) não tem as expressões; veias na ficha de corpo inteiro. Não testado em celular de verdade.

## Rodada 83 de 11/12/2026 — Noite de Luta 1.75.0 (versionCode 108): retratos sem troca e no padrão das fotos do UFC, corpos por categoria e ficha reorganizada

**Pedido do dono** (10/12): retratos melhores e sem a troca de um retrato com zoom e borrado por outro mais distante; o jogo não pode travar quando os retratos carregam; ficha do lutador mais organizada; corpos, busto e retrato com base em atletas reais do UFC de todas as categorias, homens e mulheres, com sombra, posição e luz das fotos oficiais. Branch `claude/project-thread-3es5zs`, sobre a `main` 1.74.0/107. Não testado em celular de verdade.

**O que mudou para quem joga**
- **Sem troca de retrato** (`Portraits`, `VERSION` 36): acabou o retrato provisório (outro tamanho ou versão antiga) e o enquadramento diferente abaixo de 96 px; todo tamanho usa o mesmo enquadramento (`PortraitView.FRAME_FIGHTER`, cabeça normalizada: topo da cabeça ao queixo ~52% da altura, queixo a 66%). Arquivos agora em `v36/` dentro da pasta de retratos; as pastas e arquivos de versões antigas são apagados.
- **Sem travada**: o retrato é montado inteiro na thread (`_build`), os comandos de desenho viram malhas em lote (`PortraitBake`, mesmo resultado pixel a pixel, repetição na thread principal de 38 para 7 ms); a fila espera 10 quadros depois de trocar de tela e pula quadros lentos. Medido aqui (disco frio, Início): pior quadro de 270 para 47 ms, 9 quadros acima de 50 ms para 0.
- **Luz e busto do UFC** (`face_shade.gd`, `portrait_view.gd`): luz de cima e de frente mais forte, menos ambiente, sombra do queixo no pescoço, ombros largos saindo pelos cantos e trapézio em pirâmide nos homens pesados. O cinturão só aparece com o retrato e pode ir no outro ombro (`belt_right`).
- **Corpos por categoria** (`AthleteAnatomy` BASES e FEMALE_BASES, largura dos ombros; `BodyView` braços): pesos leves mais secos e estreitos, pesados mais largos, medidas próximas de altura, envergadura e circunferências de atletas reais. Vale também para a luta 2D (`Rig2D`), um pouco mais esguia.
- **Ficha**: topo com retrato grande à direita dentro do quadro; ordem nova (Como luta, Físico, saúde só se houver algo, moral, plano, potencial, rivais, Quem é, Noite de luta). Cartões novos "Como luta" (estilo, grupos, melhor e pior, ponto fraco, arte de base; "Todos os atributos" abre o resto) e "Físico" (corpo, altura, envergadura, peso fora de luta, corte de peso, base, condição). Saiu a linha de status repetida. 6 dobras viraram 5.

**Ferramentas**: `tools/perfil_shots_runner.gd` (lista, troca e ficha com medidas), `tools/retrato_sizes_runner.gd` (o mesmo rosto em 52/72/112/160 px e recorte de 300).

**Verificação**: `check_scripts` 385 scripts, 0 erros; aquecimento gerado de novo (174 classes, 41 telas); toques, mundo de 52 semanas, os seis saves antigos, pés e 60 lutas passam.

**Ficou para depois**: rostos mais humanos; antebraço na ficha de corpo inteiro.

## Rodada 82 de 10/12/2026 — Noite de Luta 1.74.0 (versionCode 107): cabelos e tatuagens de verdade na luta 2D

**Pedido do dono** (10/12, 15:39 de Brasília, na lista de dez itens): "Melhores tatuagens, corpos, rostos e cabelos na luta 2d". Às 20:40 ele pediu para subir o que estivesse pronto e mandar o APK ("Pode subir e parar por aqui. manda o apk dai e seguimos 00h51"). Branch `claude/project-thread-cbowjz`, sobre a 1.73.0/106 (rodada 81). Nesta rodada entram os cabelos e as tatuagens; rostos e corpos da luta 2D ficam para a próxima. Não testado em celular de verdade.

**O que mudou para quem joga** (lutadores na luta 2D, walkout, apresentação, entrevista e o `FighterStage`)
- **Corte do cabelo** (`HairShape._cut_of` lê o degradê, a lateral, a máquina, a risca e o flat top do `PortraitView.STYLE_P`): o raspado e a máquina deixaram de ser a mesma touca dura com borda reta. A lateral virou barba por fazer de cabelo (`_prep_stubble`, densidade por tipo de degradê em `_stub_density`: baixo, alto, lateral raspada, burst e navalhado), a touca ganhou transparência por vértice que some no degradê (`_cap_alpha`) e a linha da testa ficou macia no cabelo cheio. Máquina e raspado não têm mais touca. Flat top sai quadrado; a risca raspada é uma linha nítida de pele e a risca comum, uma linha suave.
- **Barba** com borda macia na bochecha e no pescoço (`_soften_beard`), em vez do recorte reto.
- **Cabelo comprido preso**, como se luta (`Rig2D.tie_of`, sorteio próprio pela semente do rosto): lutadoras com cabelo longo vão de duas tranças boxeadoras (55%), uma trança (25%), coque baixo (12%) ou rabo baixo (8%); lutadores de cabelo longo, coque no alto (50%), rabo (30%) ou coque baixo (20%). As tranças (`_prep_braids`, `_draw_braid`) têm gomos alternados, elástico e ponta, e balançam com o resto do cabelo. Antes o cabelo longo virava um chanel.
- **Tatuagens** (`RigInk`, arquivo novo `scripts/ui/fight2d/rig_ink.gd`): a figura da luta desenha as mesmas peças do retrato e da ficha (`InkArt`), inteiras, com traço de pressão, preenchimento e sombreado, e a tinta multiplica a pele com o mesmo relevo da textura do corpo. Lugares: manga (braço de cima), ombro, antebraço, peitoral, esterno, peito de lado a lado, clavícula, pescoço e, só na luta, as costas. O tronco é tratado como cilindro: a peça encolhe na curva e some na borda; de costas para a câmera aparece a peça das costas. As lutadoras não mostram peito nem esterno (o top cobre). Com a camiseta da caminhada só aparecem antebraço e pescoço. Antes o peito refazia o desenho do `InkArt` a cada quadro e mostrava só o contorno, as costelas tinham riscos inventados e a manga fechada era o braço inteiro pintado de uma cor.
- **Peças novas que só a luta mostra** (`RigInk.pieces`, sorteio `hash([semente, "tinta da luta", quantidade])`, nada de `w.rng`): quem fecha a manga leva o antebraço (metade das vezes no mesmo padrão, às vezes os dois braços); quem tem ombro e peito tem 30 a 38% de chance de um antebraço; homens com tinta têm 8%, 32% ou 55% (quantidade 1, 2, 3) de uma peça nas costas. A ficha de corpo inteiro (`BodyView`) ainda não mostra o antebraço.

**Como a tatuagem é desenhada**: `RigInk.prepare` centraliza o desenho (meia altura 1) e calcula o que não muda com a escala; `RigInk.bake` monta a fita no formato da malha do `Rig2D` para a escala da tela (borda suave de 1 px; traço fino vira "tenda" e afina na transparência), estima os vértices antes e espaça os pontos até caber em 2.200 por peça. A primeira fita de cada peça sai no primeiro quadro; quando a escala muda (corte de câmera, zoom) cada figura assa de novo no máximo uma peça por quadro e as outras seguem esticadas até a vez delas. O desenho nunca sai espelhado (a escrita se lê dos dois lados). Medido aqui: de 0,05 a 3,4 ms por peça (asas e águia, de perto, são as mais caras).

**Verificação**: `check_scripts` 380 scripts, 0 erros; aquecimento das telas gerado de novo (173 classes, 41 telas). Pista A: pés 21.500 quadros, 0 ruins; 720 lutas sem erro, com os mesmos números da 1.73.0 (KO 22,4%, TKO 8,5%, finalização 18,2%, decisão 50,3%). Pista B: os dois mundos de 52 semanas, os seis saves antigos, espaços, cenários, plano, troca, rival, rivalidades, reality e contagem de toques passam; impressão do mundo igual à referência (`f31668f744d68d51`, 619 lutas) e paralelo igual ao sequencial. Dez anos: passa nos dois papéis com os mesmos números (empresário: top 5 em 81,8, caixa US$ 2,98 mi; presidente: top 5 em 83,4, caixa US$ 92,2 mi). A mudança é só de desenho. Folhas de cabelo (cortes, tranças e coques) e de tatuagem (doze lutadores olhando para os dois lados, lutadoras e peito aberto) e tiras da luta (`fight_strip.gd --case=troca` e `clinch`) sem erro de script.

**APK**: `NoiteDeLuta-1.74.0.apk` na pasta de arquivos do projeto (`noite-de-luta/`), chave estável (certificado SHA-256 `9315de2c…`), SHA-256 do arquivo `fba7430c…1c83`. Próxima versão: 1.75.0 com código 108 ou mais (conferir a `main` e a pasta antes).

**Ficou para depois**: rostos e corpos da luta 2D (olho de perfil, narina, lábios); antebraço na ficha de corpo inteiro; animações, contatos e clinch; rostos dos retratos mais humanos (subir `Portraits.VERSION` para 36); mais personalidade.

## Rodada 81 de 10/12/2026 — Noite de Luta 1.73.0 (versionCode 106): walkout, apresentação no canto, entrevista no octógono e retratos de volta na ficha

**Pedido do dono** (10/12, 15:39 de Brasília, numa lista de dez itens): "Colocar os retratos de volta no perfil dos lutadores", "Deixar mais rápido e mais leve a aparição dos retratos", "Entrevista pós luta", "Walkout", "Apresentação melhor de cada lutador" e "Mais personalidade e “unicabilidade” de cada lutador". Branch `claude/project-thread-cbowjz`, feita sobre a 1.71.0/103 e juntada com a 1.72.0/105 da navegação (branch `g4cc2b`, rodada 80, `ff956f58`), sem choque. Os itens de arte da luta 2D (tatuagens, corpos, rostos e cabelos; animações, contatos e clinch) e os rostos mais humanos nos retratos ficam para a próxima. Não testado em celular de verdade.

**O que mudou para quem joga**
- **Retrato de volta no topo da ficha** (`fighter_screen._header_body`, recorte de `FightKit.cutout`); o corpo inteiro continua no cartão Físico.
- **Retratos mais rápidos** (`Portraits`): até 4 threads montando (núcleos menos 2); o nó só nasce quando o arquivo não está no disco; o mesmo rosto em outro tamanho aparece na hora no lugar da silhueta; depois de uma atualização que muda o desenho, o arquivo da versão anterior aparece na hora enquanto o novo é montado; quem está em silhueta vem antes na fila; o retrato surge num esmaecer curto (`portrait.gd`). Sonda: `tools/portrait_perf_runner.gd`.
- **A noite de cada lutador** (`Signature.night`, seção "Noite da luta" de `signature.gd`): música de entrada (título, artista e gênero pela terra), jeito de entrar (bandeira, festa, concentrado, agitado, intimidador, oração, capuz), gesto no canto, jeito no microfone (provocador, humilde, seco, emotivo, religioso, brincalhão) e a frase de sempre. Sai do id, da personalidade, da terra, da fé e da escola, num sorteio próprio por lutador (nada de `w.rng`), e é sempre o mesmo. A ficha ganhou o bloco **Noite de luta** com tudo isso (`fighter_screen._night_card`).
- **Walkout** (`Walkout`, `scripts/ui/fight2d/walkout.gd`): antes do locutor, cada um atravessa a arena do túnel até o octógono (azul primeiro), com a música dele, camiseta ou moletom da equipe (roupa `walk` do `Rig2D`: `walk_top` 1 camiseta, 2 moletom, 3 capuz na cabeça), a comitiva (técnico, ajudante com a bandeira, segurança), o painel de LED da grade com o sobrenome, flashes de celular, a fala do narrador e a torcida (explode para quem luta em casa, vaia o falastrão). O passo é medido para o pé não escorregar. Só na vista 2D, com transmissão (`production >= 1`), em velocidade normal e nas lutas que importam (cinturão, card principal ou luta da sua equipe; regra em `fight_screen`). "Pular" passa por cima.
- **Apresentação no canto**: o locutor chama cada um em duas falas (o canto, a cidade e o país, a equipe; depois o apelido e o nome) e o lutador faz o gesto dele (`FightStage2D._ritual_pose`: sinal da cruz, dedo para o céu, ajoelha e toca a lona, reverência, wai kru, tapa no rosto, grito, pulos com joelho no peito). O árbitro sai do quadro depois da revista. `INTRO_S` foi de 8,4 para 11,2 s.
- **Entrevista no octógono** (`CageInterview`, `scripts/ui/fight2d/cage_interview.gd`): em `_ann` 7,2 s, o repórter da casa (nome e rosto fixos por organização, sorteio próprio) vem do fundo com o microfone; quem perdeu volta para o canto e o árbitro sai. A pergunta segue o jeito da vitória (nocaute, nocaute técnico, finalização, decisão, decisão dividida, interrupção médica, menos de 75 s, estreia, cinturão novo, defesa, interino); a resposta segue o jeito de falar (o provocador chama o campeão ou o de cima no ranking), depois "o que vem agora" e a frase dele com o punho no alto. A fala escolhida no cartão "Entrevista no octógono" (`PressKit.talk_card(..., on_pick)`, `FightStage2D.interview_say`) sai da boca do lutador da casa; se ele perdeu e escolheu falar, o repórter vai até o canto dele. Placa: `UfcTv.interview` no UFC e `TvGfx.interview` nas outras casas. Só exibição: nada muda no mundo.

**Onde mora**: `Signature` (dados da noite), `Walkout` (caminhada e cenário do corredor), `CageInterview` (entrevista), `FightStage2D` (`_walk_on`, `_intro_calls`, `_call_line`, `_ritual_pose`, `_iv`, `_iv_cam`, `interview_say`), `Rig2D` (roupa `walk`, capuz), `TvGfx.interview`. Capturas: `tools/walkout_shots_runner.gd` (`--a/--n/--every` quadros desde o começo da caminhada; `--rito=a,b` troca os gestos de vermelho e azul; `--fim=SEG` pula a luta e fotografa a partir de SEG segundos do anúncio, com `--fala=1` escolhendo a primeira fala do cartão; `--ficha=1` fotografa o bloco Noite de luta).

**Verificação**: `check_scripts` 379 scripts, 0 erros; aquecimento das telas gerado de novo (172 classes, 41 telas). Pista A: pés 21.500 quadros, 0 ruins; 720 lutas sem erro (KO 22,4%, TKO 8,5%, finalização 18,2%, decisão 50,3%). Pista B: os dois mundos de 52 semanas, os seis saves antigos, espaços, cenários, plano, troca, rival, rivalidades, reality e contagem de toques passam; impressão do mundo igual à referência (`f31668f744d68d51`, 619 lutas) e paralelo igual ao sequencial. Dez anos: passa nos dois papéis com os mesmos números da 1.68.0 (empresário: top 5 em 81,8, caixa US$ 2,98 mi; presidente: top 5 em 83,4, caixa US$ 92,2 mi). Capturas com `tools/walkout_shots_runner.gd`: os oito gestos do canto, a caminhada, a entrevista (decisão com a fala escolhida pelo jogador, nocaute, perdedor que escolheu falar) e o bloco Noite de luta da ficha.

**APK**: `NoiteDeLuta-1.73.0.apk` na pasta de arquivos do projeto (`noite-de-luta/`), chave estável (certificado SHA-256 `9315de2c…`), SHA-256 do arquivo `75d62a44…a40e`. Próxima versão: 1.74.0 com código 107 ou mais (conferir a `main` e a pasta antes).

**Ficou para depois**: tatuagens, corpos, rostos e cabelos da luta 2D; animações, contatos e clinch; rostos dos retratos mais humanos (subir `Portraits.VERSION` junto). O repórter é sempre homem; a entrevista só existe na vista 2D.

## Rodada 80 de 10/12/2026 — Noite de Luta 1.72.0 (versionCode 105): Menu com busca de atletas e navegação de site

**Pedido do dono** (10/12, numa lista maior): "Frente nova só para melhorar ainda mais UI, UX, navegabilidade e design do site do UFC". Thread "Aprimorar interface e navegação do jogo", branch `claude/project-thread-g4cc2b`, feita sobre a 1.71.0/103 (cbowjz bf73a14). Numeração combinada com a thread de menus e rivalidades (ela fica com 1.71.x e os códigos 103 e 104). Não testado em celular de verdade.

**O que mudou para quem joga**
- **Menu no cabeçalho** (três tracinhos no canto direito do `TopBar`, sinal `menu_pressed`, `set_menu`): aparece em toda tela de menu com a barra de baixo. Abre a tela nova `secoes` (`sections_screen.gd`), como o menu do site: a busca no topo, "Vistos por último" e todas as seções em grupos (A liga: Combate, Resultados, Cinturões, Rivalidades, Legado, História, Organizações do mundo; Sua academia ou Organização: Caixa de entrada com o número de pendências, Mundo, Temporada, Negócios, Assistente ou Transmissão; Jogo: Opções e Créditos). Antes as Opções ficavam no pé da Academia e Combate, Legado e História só pelo fim do Início, dentro do Mundo. No tablet e deitado, os grupos vão em duas colunas.
- **Busca de atletas**: o mundo inteiro, ativos e aposentados, por nome, sobrenome, apelido, equipe ou país; sem acento e sem diferença de maiúscula ("zuk" acha Žukauskas), cada palavra tem de começar uma palavra do atleta. Ordena por onde bateu (nome vale mais que equipe ou país), ativo antes de aposentado, ranqueado antes, depois o nível; até 30. O índice é montado na primeira letra e refeito quando a semana muda.
- **Vistos por último**: `UIManager.recent_fighters` guarda os 12 últimos atletas abertos (toda `push("fighter")`) nesta sessão; o Menu mostra 5.
- **Barra de baixo nas páginas de leitura**: Combate, Temporada, Resultados, Legado, História e Organizações (competição) deixaram de esconder a barra de abas (`show_nav`); as telas de fluxo (proposta, plano, luta, caixa de entrada, opções) continuam sem.
- **Cabeçalho mais folgado**: nos menus, o caixa vai só com o número (sem a moeda), ícones de 56 px e espaço de 6 entre as peças, para o título e o subtítulo ("Semana de 5 jul 2027") não cortarem com reticências.

**Verificação**: `check_scripts` 375 scripts, 0 erros; `tap_count_runner` 12 toques em 6 caminhos, 0 falhas. Capturas: `tools/nav_shots_runner.gd` (Menu, busca por sobrenome, por país, sem resultado, e as páginas de leitura com a barra) em 780x1688, 1688x780 e 1600x1000 com `--tablet`, nos dois papéis.

**Ficou para depois**: os avisos (passo concluído, semana nova) ainda passam por cima da barra do topo; os "vistos por último" não são guardados no save.

## Rodada 79 de 10/12/2026 — Noite de Luta 1.71.0 (versionCode 103): a interface da 1.70.0 junto com os menus rápidos e as rivalidades da 1.68.0

**Pedido do dono** (10/12, 15:37 de Brasília): "Se atualize das mudanças que colega fez" e "Ja tem a 1.70.0". A 1.70.0/102 (PR 120, branch `waz28h`, rodadas 75 a 78 abaixo: interface mais perto do site, modo claro e escuro, ficha de corpo inteiro, roupas vestidas, tatuagens e pés) foi feita sobre a `main` 1.67.0 e não tinha a 1.68.0/99 da `main` (PR 119, rodada 75 da `cbowjz`: menus mais rápidos e rivalidades). As duas foram juntadas na branch `cbowjz` como **1.71.0/103**. Choque só nos números de versão e neste diário. Atenção aos nomes repetidos: a 1.68.0 da `waz28h` (código 99, só APK de teste) não é a 1.68.0 da `main`. Não testado em celular de verdade.

**Verificação** (commit `bf73a14b`): `check_scripts` 373 scripts, 0 erros; o aquecimento das telas gerado de novo saiu igual (170 classes, 40 telas). Pista A: pés 21.500 quadros, 0 ruins; 60 lutas. Pista B: os dois mundos de 52 semanas, os seis saves antigos, espaços, cenários, plano, troca, rival, rivalidades, reality e contagem de toques passam; impressão do mundo igual à referência (`f31668f744d68d51`, 619 lutas) e paralelo igual ao sequencial. Dez anos: passa nos dois papéis com os mesmos números da 1.68.0 (empresário: top 5 em 81,8, caixa US$ 2,98 mi; presidente: top 5 em 83,4, caixa US$ 92,2 mi). A junção só mexeu em desenho e telas, então os resultados do mundo não mudam.

**APK**: `NoiteDeLuta-1.71.0.apk` na pasta de arquivos do projeto (`noite-de-luta/`), chave estável (certificado SHA-256 `9315de2c…`), SHA-256 do arquivo `5179e226…971b`. Próxima versão desta frente: 1.71.x com código 104; a frente "Aprimorar interface e navegação do jogo" (branch `g4cc2b`) fica com 1.72.0/105.

## Rodada 78 de 10/12/2026 — Noite de Luta 1.70.0 (versionCode 102): tatuagens de verdade e pés no boneco de corpo inteiro

**Pedido do dono** (10/12, com dois recortes da 1.69.0: o tronco de um pesado tatuado e os pés de vários bonecos): "Corrigir essas tatuagens e pés". No recorte, a manga do braço era um quadrado quadriculado colado no ombro, as asas do peito pareciam uma costura e os pés pareciam cascos. Mesmo branch e PR 120. Não testado em celular de verdade.

**O que mudou para quem joga** (boneco de frente da ficha, do Físico e do editor de visual)
- **Tatuagens inteiras** (`BodyView._ink_pieces`, `_torso_ink`, `_arm_ink`, `_neck_ink`, `_ink_draw`, `_ink_ribbon`; sai o `_tattoos`): o boneco de frente usava só o contorno das peças (`InkArt.outlines`, feito para o boneco da luta), sem preenchimento e num retângulo reto. Agora desenha as mesmas peças do retrato, com preenchimento, traço com pressão, tinta que escurece a pele (multiplica, como no retrato) e o desbotado da idade. Cada peça é dobrada no corpo: a manga e o ombro dão a volta no braço (somem na beira de trás, acompanham a largura do braço e param no ombro e acima do cotovelo), o peito e o esterno curvam no tronco, a clavícula vai inclinada e o pescoço contorna o pescoço. A tatuagem é desenhada antes das luvas, do calção e da cabeça.
- **Asas do peito** (`InkArt._wings`, também no retrato e no boneco da luta): eram a borda e penas de traço fino penduradas nela. Agora cada asa sobe do esterno até o ombro com três camadas de penas preenchidas (longas na ponta, médias por toda a asa e as curtas em escama junto à borda), com contorno e haste; onde as penas se cobrem a tinta escurece. Como o retrato mudou, o `Portraits.VERSION` foi para 35 (os retratos guardados são montados de novo).
- **Pés** (`BodyView._foot` e `_toe`, refeitos): eram uma pilha de bolinhas (tornozelo, peito do pé, antepé e dedos) que lia como casco. Agora é uma peça só do tornozelo até a base dos dedos, abrindo para baixo e um pouco virada para fora, com a luz de cima no peito do pé e as beiradas escuras, e os cinco dedos curtos na frente (em escorço), encostados, o dedão maior do lado de dentro e os outros diminuindo para fora, com sulcos e unhas; embaixo, a sombra no chão.
- **Faixa clara no tornozelo**: as últimas fileiras do quadro da perna na textura de detalhe saíram claras no cozimento e viravam uma faixa clara cortada reto logo acima do pé; `_limb_mesh` não lê mais essas fileiras na perna (`v` até 0,94).
- `tools/body_sheet.gd` ganhou `--tt=N` (tatuagem em todos, como `look.tt`) e `--seed=N` (outros lutadores).

**Verificação**: `check_scripts` 370 scripts, 0 erros; contagem de toques 12 em 6 caminhos, 0 falhas (sai sozinha em 21 s); espaços, plano e troca de papel passam; folhas de corpo (eles M57 a M120 com e sem tatuagem em todos, elas F52 a F66), folha de tatuagens do retrato (`tools/ink_sheet.gd`) e capturas da ficha (claro e escuro) e do editor de visual sem erro de script. Antes e depois em `imagens/1.70.0/` (tatuagens de perto, pés e corpo inteiro).

**Falha intermitente vista na verificação automática** (não é deste branch): na 1.69.0 (`b0cc255`), o teste de compatibilidade do save `1.55.0-presidente-26sem` caiu uma vez com sinal 11 dentro de `FightEngine._strike`, nas lutas da semana corridas em paralelo (`Career._run_week_fights`, `WorkerThreadPool`). Rodando o mesmo teste 8 vezes aqui (4 núcleos, lutas em paralelo ligadas), passou todas. O motor da luta e as lutas em paralelo vêm da `main` (desde a 1.39.0) e não mudaram aqui. Se voltar a aparecer, o primeiro suspeito é algo compartilhado entre motores sendo escrito durante a luta.

**Como continuar.** Próxima versão com `version/code` 103 ou mais e `Portraits.VERSION` 36 se o retrato mudar.

## Rodada 77 de 10/12/2026 — Noite de Luta 1.69.0 (versionCode 101): o calção e as luvas vestem o corpo, junto com a main 1.67.0

**Pedido do dono** (10/12, sobre a ficha da 1.68.0, com o recorte do calção e das luvas): "pode arrumar as roupas em cima e não no corpo?". Entendido como: o calção e as luvas pareciam colados por cima do corpo, e deviam parecer vestidos. Mesmo branch e PR 120; a versão subiu para dar para saber qual APK está no celular. Não testado em celular de verdade.

**Junção com a main.** Enquanto este branch fazia a interface (rodadas 75 e 76), a `main` recebeu o PR 121 com outra 1.67.0/98 (lutas, retratos 1.64.0 e casamento de lutas mais rápido, rodada 74). O PR 120 ficou em conflito e a verificação automática parou de rodar nele; a `main` foi juntada aqui. Conflito só nos números de versão e neste diário; o resto entrou sozinho. Fica o `Portraits.VERSION` 34 da `main` (este branch não mudou o desenho do retrato) e a impressão do mundo da `main` (`1559f53b0494c9c3`; a interface não mexe na simulação). A 1.68.1 (código 100) chegou a sair como artefato do branch, sem a `main`: a junção é a **1.69.0/101**, acima de tudo o que já saiu.

**O que mudou para quem joga** (boneco de frente da ficha, do Físico e do editor de visual; o boneco da luta não mudou)
- **Calção deles** (`BodyView._shorts`, refeito): era um retângulo mais largo que a cintura e mais estreito que a coxa, com a pele aparecendo dos lados da barra. Agora o cós acompanha a cintura e dá a volta no corpo (pontas um pouco mais altas, luz de cilindro), o pano desce pelo quadril, cobre a coxa inteira até a barra com folga que cresce para baixo, a barra desce um pouco no meio da perna e sobe na fenda de fora, e a barra deixa uma sombra na coxa. O painel lateral (`kit_stripe`) ficou mais estreito, com costura. A barra em T do cós virou o cordão: dois ilhoses, o nó e as duas pontas caindo por cima do pano.
- **Shorts delas** (`_shorts_fem`): o alto da coxa começa reto e a quina aparecia do lado dos shorts, na altura do quadril; agora o pano vai abrindo até cobrir o alto da coxa (o mesmo vale para o calção deles).
- **Ordem**: o calção é desenhado antes dos braços, então as mãos ficam na frente do pano, ao lado da coxa (antes o calção era desenhado depois e cobria a beira da mão onde os dois se encontravam).
- **Luvas** (`_glove(wr, wrist, U, sx)`, refeita): a barra branca reta, mais larga que a luva, virou o punho da luva saindo do antebraço e a tira do velcro dando a volta nele, com as beiradas escurecendo e a sombra no couro; embaixo, o acolchoado, o polegar na frente e a ponta dos dedos.
- **Jogo travando ao fechar** (achado pela verificação automática do PR na 1.68.0: a contagem de toques terminava e ficava presa até o tempo acabar): fechar logo depois de abrir uma ficha, com a cabeça do boneco ainda sendo montada em outra thread, deixava a tarefa do `WorkerThreadPool` sem encerrar e a saída travava. Agora `BodyView.drain` e `PortraitView.drain_async` encerram essas tarefas em `Portraits._exit_tree`.

**Verificação**: `check_scripts` 369 scripts, 0 erros; contagem de toques 12 em 6 caminhos, 0 falhas, saindo sozinha em 25 s (antes ficava presa); espaços, plano e troca de papel passam; folhas de corpo (`tools/body_sheet.gd`, eles M57 a M120 e elas F52 a F66) e capturas da ficha (claro e escuro, campeão com o cinturão), do Físico e do editor de visual sem erro de script. Antes e depois em `imagens/1.68.1/` (feitos antes da junção). Fora a junção, nada além do boneco de frente e da saída do jogo mudou.

**Como continuar.** Próxima versão com `version/code` 102 ou mais; `Portraits.VERSION` continua 34 (o boneco de frente não fica guardado; suba para 35 se o retrato mudar).

## Rodada 76 de 10/12/2026 — Noite de Luta 1.68.0 (versionCode 99, só APK de teste do branch): modo claro e escuro mais perto do site, retrato de corpo inteiro e menos cara de IA

**Pedido do dono** (10/12, no mesmo fio da 1.67.0): "Melhor o modo claro e modo escuro e deixe mais proximo do site ainda, melhore UI, UX e interface, capriche mais no retrato e na posição do retrato para ficar mais proximo do site" e "Evitar sinais de IA tbm!!!". Mesmo branch (`claude/project-thread-waz28h`) e PR 120 da 1.67.0, que saiu só como APK de teste (artefato da Action); a versão subiu para dar para saber qual APK está no celular. Do site veio só o jeito (página de atleta com a foto de corpo inteiro à direita, ranking com o campeão em destaque, card de evento com os dois frente a frente). Não testado em celular de verdade.

**O que mudou para quem joga**
- **Ficha do atleta com o corpo inteiro à direita**, como a foto da página de atleta do site: o lutador de frente (`FightKit.body`, o boneco da pesagem, com o rosto vetorial nítido) do alto da cabeça até o calção, cortado pela beira da faixa preta. À esquerda, de cima para baixo: posição e categoria, peso por peso, apelido entre aspas, primeiro nome, sobrenome em letra de cartaz (encolhe antes de cortar), cartel, cidade e idade, equipe. Campeão leva o cinturão na cintura (`BodyView.belt`, desenhado com as peças de `ChampBelt`; logo do UFC no modo licenciado, emblema da casa no resto). "CAMPEÃO" fica no dourado do cinturão (`ChampBelt.GOLD`), o apelido em cinza e "Seguir" e "Visual" em branco: o vermelho fica para o botão do rodapé.
- **Campeão do ranking**: busto maior preso no canto de baixo à direita, nome em duas linhas (primeiro nome e sobrenome, como na ficha; nome comprido não vira três linhas) e o texto para antes do retrato. Antes "Martial Arts" era cortado embaixo e o cinturão cobria o nome da equipe.
- **Última luta** (aba Carreira) numa faixa preta inteira tocável: os dois bustos grandes frente a frente (188 px), VITÓRIA no pé de quem venceu, "SOBRENOME VS SOBRENOME", resultado, evento e data; o toque abre a ficha do adversário. No card de luta do evento, bustos e nomes maiores (o nome encolhe antes de cortar).
- **Modo escuro dos menus** (Aparência: escuro ou automático): fundo preto chapado (o clarão de arena e os cantos vermelho e azul ficaram só nas telas de noite), barra de cima preta com um filete grafite embaixo, barra de abas preta, cinzas neutros (sem puxar para o marrom), cartões chapados, botão de ação em chapa branca com letra preta (antes era vermelho e repetia o botão do rodapé), segmento escolhido e chaves sem o creme. Luta, gala, menu inicial e noite do presidente continuam como estavam.
- **Menos cara de IA**: sem o facho de luz embaixo da aba ativa (fica a barra vermelha), sem o halo atrás dos bustos dos cards (fundo cinza liso, como as fotos de atleta do site), sem os cones de refletor atrás dos bonecos na Equipe e no Físico, sem o quadradinho cinza atrás dos ícones das linhas de menu, sem o esmaecido no pé das listas (a lista corta seco na beira, como no site) e sem o degradê vermelho do cartaz do evento (virou uma faixa chapada e inclinada da cor da casa). Avisos iguais nos dois modos.
- Cartaz do evento no modo claro: "Coletiva na quinta · Pesagem na sexta" saía escuro sobre o preto; agora é branco.

**Onde mora**: `UIManager.is_night` (meta `night` só nas `DARK_SCREENS`) separa tela de noite de menu escuro; `main.apply_chrome` mostra o fundo de arena só na noite, pinta de preto as bordas do sistema nos menus dos dois modos e só esmaece o pé da lista na noite; `TopBar.night`; `UIKit.ink_card` (faixa `#111` no claro e `#000` no escuro, régua vermelha de 6 px em cima; `UIKit.ink_bg` é a cor da faixa em montagem, para o contorno do texto que passa sobre a figura) e `UIKit.ink_link` (faixa inteira tocável); `FighterStage.cone` (cone e poça de luz, desligados nos menus); tema em `tools/build_theme_runner.gd` (`InkButton` branco no escuro, Card, CardFlat e CardHighlight chapados, `IconTile` sem fundo, Toast único).

**Verificação**
- `check_scripts`: 369 scripts, 0 erros.
- Espaços, cenários, plano, troca de papel, liga rival e reality: passam. Contagem de toques: 12 toques em 6 caminhos, 0 falhas. (O teste dos espaços falha se rodar junto com a contagem de toques: os dois gravam no mesmo `user://`. Sozinho, passa.)
- `world_sim --weeks=52` como empresário e como presidente: sem erro. Impressão do mundo igual à referência (`009a0cc95440b71e`). `fight_soak --n=60`: KO 22,4%, TKO 8,5%, finalização 18,2%, decisão 50,3% (igual à 1.67.0: nada do jogo mudou fora da tela).
- `i18n_check`: nenhum texto novo sem tradução.
- Capturas sem erro de script, nos modos claro e escuro (`--escuro`): páginas em pé (390x844), deitado (1688x780) e tablet (1600x1000 com `--tablet`), eventos, campeão e última luta (`v124_shots_runner`). Antes e depois em `imagens/1.68.0/` (os da 1.67.0 ficam em `imagens/1.67.0/`).

**Ficou para depois**: na ficha, o braço do boneco passa por trás de um sobrenome muito comprido (o contorno da cor da faixa mantém a leitura); deitado e no tablet o boneco fica com o mesmo tamanho do celular em pé, numa faixa mais larga. A ilustração da academia (`GymView`) segue com os tons quentes de antes, de propósito (é desenho de cena, não interface).

**Como continuar.** Próxima versão com `version/code` 100 ou mais; `Portraits.VERSION` continua 32 (o retrato não mudou: a ficha reaproveita o boneco da pesagem, que não fica guardado).

## Rodada 75 de 10/12/2026 — Noite de Luta 1.67.0 do branch `waz28h` (versionCode 98, só APK de teste): interface mais perto do site do UFC

**Pedido do dono** (10/12): "Better ui, ux, usability e interface mais proxima do site do UFC https://www.ufc.com.br/" e, depois, "Usar no max". Branch `claude/project-thread-waz28h`, sobre a `main` 9eb60df (PR 98, 1.66.0/97). (Em paralelo a `main` fez outra 1.67.0/98, a rodada 74; as duas se juntaram na 1.69.0/101, rodada 77.) Do site veio só o jeito: cabeçalho preto, contraste alto, títulos comprimidos em maiúsculas, vermelho só no que importa, página de atleta e ranking com o campeão em destaque. Nada de logo, foto, letra ou arte copiada. Não testado em celular de verdade.

**O que mudou para quem joga**
- **Topo e barra de abas pretos** nos menus claros (`TopBar._paint`, `BottomNav.set_vertical` e `_draw`), como o cabeçalho do site. A barra usa o tema escuro, mas o título e o saldo ficam com a letra comprimida dos menus (com a do tema escuro, "HIROTO NISHIMURA" cortava). Cores para texto sobre o preto em `UIColors` (`ON_INK_MUTED`, `INK_LINE`, `INK_ACCENT`, `INK_GAIN`, `INK_LOSS`); a bolinha do envelope tem contorno da cor da barra (`CountBadge.ring`). As faixas do recorte da câmera e da barra do sistema também ficam pretas (`main._insets`), e a sombra sob o topo é escura. A aba ativa ganha o facho de luz e a barra vermelha também nos menus claros; deitado, o trilho de abas da esquerda é preto. As telas de noite (luta, gala, menu, noite do presidente) continuam como estavam.
- **Vermelho só para a ação principal da tela.** Botão de ação dentro de cartão virou preto (`InkButton`, no tema; letra branca, altura 72): pendências do Início e da caixa de entrada (`InboxKit.card_style`), "Primeiros passos", "Decidir" da semana, negócios da academia, "Aceitar" de cada caminho de luta, "Negócios", "Contratar" do assistente, "Escolher os técnicos", "Assinar com a TV", cerimônia e convite da temporada. O rodapé (Avançar semana, Ir para a luta, Desafiar alguém, Aceitar a proposta, Entrar no octógono) segue vermelho. Antes o Início chegava a ter três botões vermelhos na mesma dobra. No tema escuro o `InkButton` sai vermelho.
- **Ficha do atleta** com o topo numa faixa preta, como as páginas de atleta: apelido entre aspas, sobrenome que encolhe a letra antes de cortar ("QUINTERO R..." agora sai inteiro), linha "Campeão · Meio-médio · #6 peso por peso" inteira e retrato um pouco mais à direita (o cinturão cobre menos o nome da equipe).
- **Rankings**: o campeão da categoria numa faixa preta, com "CAMPEÃO · PESO-LEVE", o nome grande, cartel, defesas, equipe e o retrato à direita (`RankingsScreen._champ_body`); o toque abre a ficha como antes.
- **Nomes que cabem** (`UIKit.fit_font`, que encolhe a letra até um mínimo antes das reticências): cartaz frente a frente (Combate, luta da semana: "VASCONCELO..." agora sai "VASCONCELOS LEITE"), "Noite de luta" e "Próxima luta" do Início, plano de luta.
- **Cartaz dentro da faixa preta** (Combate, Início): os campos dos dois cantos escurecem para o preto da faixa. Antes escureciam para o cinza claro dos menus, porque a cor era lida na hora de desenhar, quando a paleta já tinha voltado. Mesmo conserto no topo da ficha.
- **Luta ao vivo**: os botões de grito do córner ficaram maiores (66 px e letra 20; eram 56 e 17), melhores para o polegar.
- Aviso (toast) em cinza `#232323`, para não sumir no topo preto.

**Ferramentas**: `page_shots_runner` e `menus_shots_runner` esperam os avisos saírem antes de gravar (eles cobriam o topo), e o `page_shots_runner` espera 0,8 s para o VS do cartaz e os cartões assentarem.

**Verificação**
- `check_scripts`: 369 scripts, 0 erros.
- Espaços, cenários, plano, troca de papel, liga rival e reality: passam. Contagem de toques: 12 toques em 6 caminhos, 0 falhas (os textos dos botões não mudaram).
- `world_sim --weeks=52` como empresário e como presidente: sem erro. Saves da 1.23.1, 1.38.0 e 1.55.0 nos dois papéis: abrem e seguem (falhas 0).
- Impressão do mundo igual à referência (`009a0cc95440b71e`). `fight_soak --n=60`: 720 lutas, KO 22,4%, TKO 8,5%, finalização 18,2%, decisão 50,3% (igual à 1.66.0).
- `i18n_check`: nenhum texto novo sem tradução (o rótulo do campeão reaproveita "Campeão").
- Capturas sem erro de script: páginas em pé (390x844), deitado (1688x780) e tablet (1600x1000 com `--tablet`), menus, eventos e ranking (`v124_shots_runner`) e luta ao vivo (`fight_live_runner`). Antes e depois em `imagens/1.67.0/`.

**Ficou para depois**: título muito comprido no topo ainda corta com reticências depois de encolher até 24 px; na ficha, o cinturão do campeão ainda encosta no fim de um nome de equipe comprido (o texto passa por cima, com contorno). Nas capturas em 390 px alguns fios de 1 px (os divisores dos números da ficha) somem porque a tela lógica tem 600 de largura; no celular eles aparecem.

**Como continuar.** Próxima versão com `version/code` 99 ou mais; `Portraits.VERSION` continua 32 (suba para 33 se o retrato mudar). A regra de cor dos menus está em `AGENTS.md` (Identidade visual).
## Rodada 75 (branch `cbowjz`) de 10/12/2026 — Noite de Luta 1.68.0 (versionCode 99, a da `main`): menus mais rápidos e rivalidades mais fundas

**Pedido do dono** (10/12, 10:45 de Brasília): "Otimizar o jogo, menus meio lentos ainda, deixar mais rapido e aprofundar a questão de rivalidades". Depois: "Pode agilizar, juntar e mandar o apk". Feito sobre a `main` 1.66.0/97 (merge 9eb60df4 do PR 98), branch `claude/project-thread-cbowjz`, e entregue primeiro como APK 1.67.0/98. Enquanto isso a `7sabq1` levou outra 1.67.0/98 para a `main` (PR 121, rodada 74 abaixo); esta frente foi juntada por cima dela e renumerada **1.68.0/99** (PR 119). Não testado em celular de verdade.

**Menus.** O que deixava os menus lentos era a primeira visita a cada tela: compilar o script dela. Na Godot 4.7, cada script que cita uma classe global (UIKit, FightKit, Matchmaker...) relê o código dela ao compilar, se nenhum outro script em compilação a estiver segurando; as 39 telas, uma a uma, reliam os mesmos kits dezenas de vezes (~6 a 7 s no servidor em segundo plano, com a primeira visita ao Início em ~1,35 s e a Cinturões em ~2,8 s enquanto isso corria).
- `scripts/ui/screen_warmup.gd` (gerado por `tools/gen_screen_warmup.py`; rode de novo depois de criar tela ou `class_name`) declara um membro de cada uma das 170 classes globais do jogo e faz `preload` das telas, as mais usadas primeiro. Tudo compila de uma vez em ~2,7 s no servidor.
- `UIManager._warm_step` pede o aquecimento depois do primeiro quadro (o menu abre sem esperar). Enquanto ele compila, qualquer outra compilação na linha principal travaria até ele acabar; por isso Continuar e nova carreira fazem `await UIManager.screens_ready()` antes do Início, com o aviso girando, em vez de congelar a tela.
- Depois disso toda tela abre na primeira visita no mesmo tempo das outras: Início ~45 ms, Cinturões 317 para 118 ms (a contagem de reinados deixou de chamar `History.reigns`, que calculava as defesas nas 13 categorias). `screens_perf` nos saves de dois anos: todas as telas montam em até ~130 ms (empresário) e ~112 ms (presidente).
- Medido e deixado: salvar e virar a semana já rodam em outra thread no jogo; o tempo dos quadros no llvmpipe (retratos fotografados) não é número de celular.

**Rivalidades.**
- História de cada rivalidade: cada empurrão vira capítulo (`Rivalry.chapter`, chave `log` na entrada, os 8 mais recentes; o mesmo assunto na mesma quinzena não repete). Lutas entram como "Fulano venceu Sicrano por nocaute (uppercut), 2º round no UFC 378". O arquivo (`rivals_past`) guarda os 5 últimos capítulos.
- Tela nova `rivalidade` (`rivalry_screen.gd`): sem parâmetros, a lista das rivalidades acesas (todas ou só da equipe/organização) e as que marcaram época; com {a, b}, a página: encarada, termômetro, desde quando e por quê, frente a frente luta a luta, a próxima luta marcada e a história. Entradas: atalho "Rivalidades" no mundo do empresário, linha no Cinturões, e os rivais da ficha (vivos e encerrados) abrem a página.
- O jogador mexe: empresário com atleta na rivalidade pode botar lenha (`Rivalry.stoke`: +12, fama, post nas redes, o outro às vezes responde), baixar o tom (`cool`: -14, pode acabar em paz) ou desafiar; presidente com os dois na organização lança o vídeo da rivalidade antes da luta marcada (US$ 40 mil, +10) ou casa a luta na próxima noite. Um movimento a cada 4 semanas por rivalidade (`act`).
- Na luta: a pesagem guarda o calor (`grudge`, 0 a 1, a partir de 20) e o motor tira sangue-frio e põe ousadia (esquentado sente mais, cauteloso e frio menos); com calor 38+ o primeiro round abre sem toque de luvas.
- Rivalidade vira luta: com uma rivalidade com nome a 0,06 por grau no casamento, o mundo inteiro fazia ~2 lutas de rivais com nome por ano. Agora `Rivalry.pull` (0,2 por grau a partir de 20) e `Matchmaker._hot_pair`, que casa primeiro os dois lados de uma rivalidade 34+ que estejam prontos na mesma fila.
- Fim em abraço: rivalidade 30+ que não tem dois esquentados pode acabar em respeito depois da luta (mais chance depois de nocaute ou luta apertada, e com humilde), com notícia e fim "respeito" no arquivo.

**Verificação** (passos da Action `verificar-noite-de-luta`, rodados aqui):
- `check_scripts`: 373 scripts, 0 erros (já com a 1.67.0 da `main`). `rivalry_test` (novo, também na Action): 22 de 22.
- `feet_scan`: 21.552 quadros, 0 ruins. `fight_soak --n=60`: 720 lutas sem erro.
- `world_sim --weeks=52` nos dois papéis, saves da 1.23.1, 1.38.0 e 1.55.0 nos dois papéis, espaços, cenários, plano, troca de papel, liga rival, reality e contagem de toques: passam.
- `decade_gate` (semente 2027), depois de juntar a `main` 1.67.0: passa nos dois papéis. Empresário top 5 81,8; presidente top 5 83,4 e caixa US$ 92,2 mi no ano 10.
- Impressão do mundo regravada sobre a `main` 1.67.0: `f31668f744d68d51` (26 semanas, 619 lutas; muda porque rivalidade agora casa luta e entra no motor). Lutas em paralelo dão o mesmo mundo.
- Em um ano simulado a partir de um save de dois anos: ~14 lutas de rivais com calor 20+ (eram ~2 com nome), 183 capítulos escritos.
- APK com a chave de teste de sempre (SHA-256 começa com 9315de2c), 1.68.0 e código 99 conferidos no manifesto: `/mnt/project-files/noite-de-luta/NoiteDeLuta-1.68.0.apk` (o `NoiteDeLuta-1.67.0.apk` da pasta é a entrega anterior desta frente, sem as lutas e retratos da outra 1.67.0). Workflow do APK: `.github/workflows/apk-noite-de-luta-1.68.0.yml`.
## Rodada 74 de 10/12/2026 — Noite de Luta 1.67.0 (versionCode 98): o que ainda faltava das frentes, junto na main

**Pedido da dona** (10/12): "Depois que terminar tudo, juntar tudo e otimizar, corrigir bugs e gerar APK" e "Pronto, é isso. terminar tudo otimize, corrija bugs e gere o apk". O coordenador listou as frentes prontas: lutas (PR 110, branch `lu0b78`), retratos (PR 118, branch `lhakn5`, 1.64.0), mundo realista (PR 115, branch `7jlxz0`) e o commit dc240548 da `s0jsu3` (casamento de lutas mais rápido). Branch `claude/project-thread-7sabq1`, PR para a `main`. Enquanto esta junção corria, a `cbowjz` subiu a 1.66.0/97 na `main` (PR 98, rodada 73, com APK); esta rodada entra por cima dela como **1.67.0/98**. Não testado em celular de verdade.

**O que entrou por cima da 1.66.0:**
- **Lutas (resto do PR 110, `lu0b78` até a922a381)**: nocaute com peso de cada jeito de cair (`_fall_begin`, `_fall_script`, `_topple`; rodada 67, "Continuação na branch lu0b78"), árbitro novo (calça social, camisa com gola, luvas de látex, `REF_KNEEL`, `_ref_kneel`), socos por escola (`_moves_for`: boxe, holandês, quem vem do agarre), clinch sem cabeça sumindo no peito, `tools/referee_sheet.gd` e as imagens de `imagens/1.56.0/`.
- **Retratos 1.64.0 (PR 118, `lhakn5` até 1a2681b3)**: rostos mais humanos e variados (rodada 71 de retratos). `_variety` e `_proportion_guard` entram no `FaceGen.features_finish` (a divisão base/final da otimização da 1.66.0 ficou). `Portraits.VERSION` 34 (acima de 33 da `lhakn5` e 32 da `main`): os retratos guardados no celular são refeitos.
- **Casamento de lutas da `s0jsu3` (dc240548 e 4c5fdc4b), só a parte de desempenho**: cada noite olha só quem chega pronto (`view` em `Matchmaker.book_cpu`; `_fill_one` tira o casado também da fila da semana, `master`) e o sorteio do intervalo de camp fica guardado por lutador (`_gap_roll`, `_gap_cache`).

**Decisões:**
- A queda do nocaute e o árbitro da `lu0b78` **substituem** os da 1.57.0 (`_ko_fall`, `_fall_impact`, `_fall_bounce`, `_ref_stop`, `_fall_i`... saíram). A 1.66.0 tinha deixado essa versão de fora porque as duas juntas brigavam; aqui a junção foi feita com a 1.57.0 como base (`git merge-file` com 18de3ab0), então só uma fica. O **knockdown** continua o da 1.60.0 (`KD_HIT`, som no instante da batida). Os casos repetidos `ko_costas`/`ko_desaba` do `fight_strip` saíram. Conferido quadro a quadro: `ko_apaga` sai igual ao da `lu0b78` (a chamada "NOCAUTE!" fica embaixo, como a 1.60.0 pôs) e o caso `ko` (knockdown e replay) sai igual ao da `main`.
- **Equilíbrio do mundo: fica o da `main`** (PR 115 + `lv0` 1,6 da 1.66.0). Os ajustes paralelos da `s0jsu3` para o portão de dez anos **não** entraram, porque corrigiam o mesmo problema por outro caminho e os dois juntos corrigiriam duas vezes: camp por nível (7–13 regional, 9–15 continental, 12–18 UFC; a `main` usa 11–17 fora do UFC e nada no UFC), aposentadoria (quem tem potencial sobrando não larga; dois nocautes depois dos 30 param mais cedo), estreia mais jovem (`randfn(20.5, 2.0)`), liga rival que testa o mercado com mais força (`Leagues._renewal`) e livres em boa fase achando academia (`Signing`). Estão em `git show dc240548 4c5fdc4b` se alguém quiser testar depois.

**Otimização medida** (`perf_probe --weeks=26`, empresário, servidor de 4 núcleos): casar lutas da CPU 51,4 → 42,1 ms por semana (-18%), com as mesmas lutas na média (impressão do mundo 630 → 627 lutas em 26 semanas). Onde ainda pesa: treino e idade ~120 ms (`Development._train` ~70 µs por atleta; `AttrModel.innate_cap` e `gene` montam uma string por chamada, ~11 ms) e o motor das lutas ~117 ms.

**Verificação** (passos da Action `verificar-noite-de-luta`, rodados aqui):
- `check_scripts`: 370 scripts, 0 erros.
- `fight_soak --n=60`: 720 lutas sem erro (KO 22,4%, TKO 8,5%, finalização 18,2%, decisão 50,3%; o motor não mudou). `fight_consistency` sem diferença.
- `feet_scan`: 21.500 quadros, 0 ruins (com a queda nova e o clinch novo).
- `world_sim --weeks=52` como empresário e como presidente: sem erro. Saves da 1.23.1, 1.38.0 e 1.55.0, nos dois papéis: abrem e seguem.
- Espaços de carreira, cenários, plano, troca de papel, liga rival e reality: passam. Contagem de toques: 12 toques em 6 caminhos, 0 falhas.
- Impressão do mundo regravada: `1559f53b0494c9c3` (26 semanas, 619 lutas; era 632 na 1.66.0: o casamento que só olha quem chega pronto muda o sorteio). Lutas em paralelo dão o mesmo mundo.
- `decade_gate` na semente da CI (2027): passa nos dois papéis. Empresário: top 5 83,3 → 82,2, livres 68 → 118, caixa US$ 3,35 mi, reputação 100. Presidente: top 5 83,4 → 81,7, caixa US$ 72 mi.
- `decade_gate` na semente 7 (fora da CI): o empresário passa (top 5 83,4 → 81,0); o presidente reprova por meio ponto no top 5 (83,5 → 80,0, régua de 3,0), com o caixa agora positivo (US$ 82,8 mi; na 1.66.0 fechava em -US$ 3,5 mi). Antes da `lv0` 1,6 da 1.66.0 os dois papéis reprovavam nessa semente.
- Faixas olhadas: `ko_apaga`, `ko_cara`, `ko2`, `ko` (com knockdown e replay), comparadas com a `lu0b78` e com a `main` antes da junção.

**Falta (para quem continuar):**
1. Testar num celular de verdade: as quedas de nocaute novas, o árbitro, os retratos 1.64.0 (primeira abertura refaz todos) e os sons (ninguém ouviu ainda).
2. Portão de dez anos na semente 7 (fora da CI): ver o resultado acima; a semente 2027 da CI passa.
3. Os "Falta" das rodadas 67 (lutas), 71 (retratos) e 73 continuam valendo.
4. PR 94 (1.39.0) e PR 108 continuam abertos; o conteúdo deles já está na `main`.

**Como continuar:** partir da `main`. Próxima versão 1.68.0/99 ou mais; `Portraits.VERSION` 35 se o retrato mudar. Mudou o mundo? Rode `decade_gate` nos dois papéis e regrave a impressão (`world_fingerprint.gd -- --write`). APK: a Action `apk-noite-de-luta.yml` publica o Release `noite-de-luta-v<versão>` quando o `project.godot` muda na `main`.

## Rodada 73 de 10/12/2026 — Noite de Luta 1.66.0 (versionCode 97): a junção final, otimizada e revisada

**Pedido do dono** (10/12): "Dps que terminar tudo, otimizar o.jogo e corrigir bugs" (antes: "Dps que terminar tudo, apk definitivo"). O coordenador pediu juntar as frentes feitas sobre a 1.59.0, fazer por último o passe de otimização e de bugs e sair um APK só. Branch `claude/project-thread-cbowjz`, PR 98 para a `main`. Começou numerada 1.64.0/95; a transmissão do UFC (1.65.0/96, rodada 72) foi feita por cima desta branch e já tinha APK na pasta do projeto, então a junção final saiu como **1.66.0/97**. Não testado em celular de verdade.

**O que entrou** (por cima da `main` 1.63.0/94, merge 5cafd710 do PR 117, que já traz a 1.59.0, os estilos 1.61.0, as competições 1.62.0 e a frente da `fnjukf` com a liga rival que não fica sem noite, 18b9f4ae):
- Mundo fora do octógono 1.56.0/87 (rodada 65, PR 115, branch `7jlxz0` até 68d3feee), com o commit da `s0jsu3` 43719d3e (só código: `Leagues._settle`, @ sem acento, `tap_count_runner`, `v156_shots_runner`).
- "A Casa da Luta", o reality do presidente (`scripts/systems/reality.gd`, chave `rs` no save), da `nzy34c` (986c2574 e a6438e9c). Ficou exclusivo com as ligas: quem tem contrato com a VFL/Zenith não entra na casa, e quem está na casa não assina com liga nem com a rival (`Reality.busy` em `Leagues` e `Rival`, `Leagues.signed` em `Reality`).
- Da `lu0b78`, só o que a 1.61.0 não tinha: jeito feminino (`rig2d._manner_of`; base mais estreita e mãos mais altas em `_stance_raw`; balanço em `fight_stage_2d._life`), árbitro agachado no chão no ground and pound e na finalização (`_animate_ref`), árbitro ao lado no clinch e folga entre cabeça e pescoço no clinch (`Rig2D.joints_for`, laço em `_base`).
- Transmissão do UFC 1.65.0/96 (rodada 72, branch `hh0ogd` 4c6726b9), feita em cima desta branch (fast-forward).

**O que ficou de fora, e por quê:**
- `lhakn5` 16b38779 (retoque da luz dos retratos, feito antes da 1.58): por cima da 1.58 dava faixas e rostos meio acesos. Remendo e comparação em `/mnt/project-files/noite-de-luta/remendos/`; a 1.63.0 já aproveitou o que servia (`Portraits.VERSION` 32).
- `lu0b78` 87b66f7a (uma segunda versão do nocaute e do árbitro) e os socos por escola dela: a 1.57.0 e a 1.61.0 já fazem isso, e as duas juntas brigavam.

**Otimização** (resultados idênticos; servidor de 4 núcleos com llvmpipe, não é número de celular):
- **Carreira nova: 8,0 s para 3,9 s** (empresário, semente 7) e 8,6 s para 4,2 s (presidente). 80% do tempo ia em `VisualIdentity.assign`, que sorteia até oito genomas por lutador e montava o rosto inteiro em cada um (`FaceGen.features`, ~0,5 ms). Agora `features` = `features_base` (tudo que não lê `look.dna`, uma vez por lutador) + `features_finish` (genoma, morfologia e pontas, por tentativa), e a busca do vizinho mais perto (`_nearest_sq`) para a conta de cada vizinho assim que passa do menor já achado. O hash de todos os `look` das duas carreiras de teste e de 200 rostos ficou igual.
- **Save aberto sem o engasgo**: o primeiro lutador novo depois de abrir um save remontava o índice visual, um rosto por lutador do mundo (1.490 num save de dois anos, ~1 s no meio da semana; no celular, vários). `_build_index` faz os rostos em paralelo com quatro núcleos ou mais (mesma ordem de entrada no índice, conferido igual): ~0,5 s.
- **Casamento de lutas da CPU** (`Matchmaker.book_cpu`): `locality` era refeita para todos os lutadores da camada a cada luta casada; agora fica guardada por noite (`_loc`). 77,7 para 45,9 ms por chamada num save de dois anos, com as mesmas lutas.
- Medido e deixado como está: virada de semana ~465 ms na média de dois anos (a 1.59.0 media 511 ms; motor das lutas, já em paralelo, treino e casamento são os maiores); save de dois anos com 4,5 MB e escrita em segundo plano; quadro da luta 43 ms com ~200 chamadas de desenho no llvmpipe (era 54,6 ms na 1.59.0).

**Bugs corrigidos:**
- `fight_stage_2d` passou a puxar `org_look`/`org_badge`/`ui_kit`, que chamavam os autoloads `GameManager`/`UIManager` pelo nome; rodando como ferramenta (`--script`, como o `fight_strip`), isso dava SCRIPT ERROR na compilação. `scripts/core/autoloads.gd` (`Autoloads.world()`, `Autoloads.dark_theme()`) busca na árvore.
- Reality e ligas disputavam o mesmo lutador (ver acima).
- **Elite que enfraquecia em carreira longa.** Com o mundo 1.56.0 junto da geração da 1.63.0, o top 5 perdia 3,6 pontos em dez anos e sobravam profissionais sem equipe: o `decade_gate` do empresário reprovou na CI (e, com outro ajuste, o do presidente por 0,1). Quem aparece mais velho volta a chegar mais pronto (`Development.month`, `lv0`: 1,6 por ano acima dos 20; era 1,0 na 1.56.0 e 1,4 antes dela). Com isso os dez anos passam nos dois papéis na semente da CI: empresário top 5 83,7 para 81,2, livres 99 para 112; presidente 83,5 para 82,4, caixa US$ 61,2 mi.

**Varredura das telas:** os roteiros de captura (`design_shots.gd -- --runner=...`) passaram por todas as telas com `DISPLAY` virtual atrás de erro de script. 34 roteiros rodaram sem erro de script no jogo (assistente, atletas, marcas, negócios, Combate, desenho, eventos, luta ao vivo, academia, editor de identidade, Início, visual, menus, momentos, mundo, origem, plano, presidente, coletiva, reality, ritmo, rival, fluxo de save, cenários, temporada, espaços e outros). Uma rodada inicial acusou `UfcTv` não declarado: era o cache de classes antes do `--import` depois de juntar a 1.65.0, não erro do jogo. Não rodaram nesta passada: troca de papel, transmissão, `ui_shots_runner` e os das versões (`v122` a `v164`). `org_sheet_runner`, `promo_sheet_runner`, `past_probe_runner` e `page_shots_runner` não são roteiros de tela desse jeito (folhas soltas, sonda, ou pedem um save de entrada) e não contam.

**Ainda aberto:** o caixa do presidente depende da semente. Com o piloto passivo do `decade_gate`, a semente 7 fecha o ano 10 em -US$ 3,5 mi (na 1.59.0 também ficava negativa); o `economy_probe` com jogador ativo, na mesma semente, fecha em US$ 43,8 mi, e os sócios intervêm quando o caixa afunda. A semente da CI (2027) passa.

**Verificação** (passos da Action `verificar-noite-de-luta`, rodados aqui):
- `check_scripts`: 369 scripts, 0 erros.
- `feet_scan`: 21.552 quadros, 0 ruins. `fight_soak --n=60`: 720 lutas sem erro (KO 22,4%, TKO 8,5%, finalização 18,2%, decisão 50,3%).
- `world_sim --weeks=52` como empresário e como presidente: sem erro. Saves da 1.23.1, 1.38.0 e 1.55.0, nos dois papéis: abrem e seguem.
- Espaços de carreira, cenários, plano, troca de papel, liga rival e reality: passam. Contagem de toques: 12 toques em 6 caminhos, 0 falhas.
- `decade_gate` (semente 2027): passa nos dois papéis (números acima).
- Impressão do mundo regravada: `009a0cc95440b71e` (26 semanas, 632 lutas; a 1.56.0 já tinha baixado de ~745 para ~633 por causa do intervalo de camp fora do UFC, de propósito). Lutas em paralelo dão o mesmo mundo.
- APK com a chave de teste de sempre (SHA-256 começa com 9315de2c), 1.66.0 e código 97 conferidos no manifesto: `/mnt/project-files/noite-de-luta/NoiteDeLuta-1.66.0.apk`. Instala por cima da 1.59.0 a 1.65.0 sem perder a carreira.
- Workflow do APK desta branch: `.github/workflows/apk-noite-de-luta-1.66.0.yml`. Os antigos da `cbowjz` (1.32.0, 1.33.0, 1.36.0, 1.43.0, 1.47.0) falham de propósito porque procuram a própria versão.

**Como continuar.** Próxima versão com `version/code` 98 ou mais (acima do maior APK em `/mnt/project-files/noite-de-luta`) e `Portraits.VERSION` 33 ou mais se o retrato mudar. Partir da `cbowjz` enquanto o PR 98 não entrar na `main`; depois, da `main`. Depois de juntar uma branch com `class_name` novo, rodar `godot --headless --path . --import` antes das ferramentas (sem isso o cache de classes não conhece a classe e a luta 2D não compila nas ferramentas).

## Rodada 72 de 10/12/2026 — Noite de Luta 1.65.0 (versionCode 96): transmissão do UFC na estrutura da TV de verdade

**Pedido do dono** (10/12): "Para o UFC a identidade visual já estava boa, melhore e reproduza 1:1 como é na vida real, incluindo a transmissão". Branch `claude/project-thread-hh0ogd`, feita sobre a `cbowjz` 1.64.0/95 (ff7a1986, já com a 1.63.0, o mundo fora do octógono e as otimizações), por isso 1.65.0/96. Só a estrutura e o jeito da TV de verdade: nada de arte, letra ou gráfico copiado da transmissão real; tudo desenhado, com a marca do UFC que o jogo já tinha. Outras ligas continuam com o pacote da 1.62.0 (`TvGfx`, `OrgLook`). Não testado em celular de verdade.

**Pacote de TV do UFC** (`UfcTv`, `scripts/ui/fight2d/ufc_tv.gd`, só quando `_ufc()`):
- Relógio da luta (`clock`, em `_draw_ufc_clock`): canto de baixo à esquerda, bloco preto com a marca, os dois nomes empilhados (vermelho em cima) com a cor do canto, bandeira e ranking ("C" dourado), "ROUND N" com os riscos dos rounds e o tempo grande, vermelho nos últimos 10 s. Aba de cima com a categoria ("DISPUTA DE CINTURÃO · PESO-LEVE" em dourado, `_ufc_tab`). Aos 2:30 e a 1:00 abre ao lado a aba de números (golpes significativos, depois quedas) por `STAB_S` = 6 s (`_stab`, disparado em `set_clock`).
- Placa de nome (`name_super`): entra da esquerda, aba na cor do canto ("CANTO AZUL · CAMINHADA · “APELIDO”"), ranking, nome grande, marca, e a linha de baixo com bandeira, cartel (V-D-E), país e estilo (`_super_line`). Locutor também.
- Ficha técnica de tela cheia (`tale`, `_tale_data`): nomes com bandeira e ranking, retratos recortados dos dois nos lados (`_tick_tape_pics`, `FightKit.cutout` carregado na hora para as ferramentas sem autoload compilarem o palco), linhas cartel, idade, altura, peso (o limite da categoria, `_weigh_in`), envergadura, base e equipe (some quando nenhum tem).
- Faixa da luta com painel reto e a letra da transmissão (não a do logo).
- Números do round no intervalo (`round_stats`, `_ufc_rows`): agora com os números do motor, que o lance `fim_round` passou a levar em `rs` (golpes significativos certos/tentados, precisão, cabeça/corpo/pernas, quedas certas/tentadas, tempo de controle, tentativas de finalização, knockdowns); quem lidera fica com a cor do canto. Sem `rs`, usa o que o palco contou.
- Cartões oficiais (`scorecards`), resultado oficial (`result`: aba "VENCEDOR" vermelha ou dourada com "E AINDA CAMPEÃO", ranking, bandeira, método, round e tempo) e, depois, a placa "ENTREVISTA NO OCTÓGONO" (`interview`, a partir de 7 s do anúncio).

**Ordem da vida real na apresentação** (toda liga): o canto azul caminha, é revistado e anunciado primeiro; o vermelho (favorito, campeão) por último (`_slot`, `_intro_who`).

**Rodapé de LED** (`_led_deck`, no lugar das placas do painel do fundo, só UFC): na caminhada acende na cor do canto com o nome de quem entra; na encarada, vermelho com a marca; no round, preto com a marca e um pulso vermelho quando o ginásio levanta; no intervalo, "ROUND N"; no fim, a cor e o nome de quem venceu.

**Outros**: `FlagView.paint_on(ci, nat, r)` desenha a bandeira em qualquer CanvasItem (o palco empresta um `FlagView` escondido, `_flagp`). Capturas: `tools/v164_ufc_tv_shots_runner.gd` (palco 600x640), imagens em `imagens/1.65.0/`.

**Falta**: as placas de LED dos painéis de lado (só o do fundo é de LED); "leg reach" não existe no jogo; textos novos só em português.

## Rodada 71 de 10/12/2026 — Noite de Luta 1.64.0 (versionCode 95): retratos mais humanos e mais variados, sem cara de máscara nem de palhaço, e bustos

> Branch `claude/project-thread-lhakn5`. Começou por cima da 1.53.0 (rodada 62) e foi juntada com a
> `main` 1.63.0 (5cafd710, rodada 70): esta rodada vale por cima da 70. `Portraits.VERSION` 33.

**Pedido da dona** (Marcia, 10/12): "melhorarmos muito os retratos. Temos que, com a mesma tecnologia,
conseguir ampliar muito a variação, o realismo e a aparência deles se mantendo humanos e com etnias
próximas à realidade. Sem adicionar rostos por cima e sim APRIMORANDO ao máximo a tecnologia atual.
Também melhorar os bustos." Depois: "Siga, mas deixe handoff pronto" e "Tirar a cara de máscara e de
palhaço também... você mesmo tem que olhar e dizer ok, temos variação e parecem humanos".

**Decisões**
- Nada de foto ou rosto pronto por cima: tudo continua procedural (`PortraitView` desenha, `FaceShade`
  faz a luz por relevo, `FaceGen.features` sorteia os traços).
- Rosto de quem já existe muda de desenho (como em toda rodada de retrato), mas cada traço novo sai de
  sorteio próprio (`hash([semente, "..."])`) para não embaralhar os antigos. Save não muda (os traços
  são derivados da semente, da etnia, da idade e do `look`), e a impressão do mundo também não.
- **Junção com a 1.63.0.** A rodada 70 trouxe do commit 16b38779 desta branch só o que não dependia da
  luz nova, porque "inteiro por cima da 1.58.0 dava faixas no rosto e metade clara, metade escura". Essa
  metade escura era a cunha que esta frente achou e consertou depois (perfil da cabeça e luz de lado, ver
  abaixo); nas folhas lado a lado a 1.63.0 ainda mostra meia cara escura e a 1.64.0 não. Na junção
  ficaram a luz e o relevo desta frente (`_round_dome`, luz de frente, `FaceShade.lit`, borda e poros na
  cor iluminada), o relevo de nariz e boca da 1.63.0 com o arco do cupido e o lábio de baixo desta frente
  por cima, e inteiros da 1.63.0: `_nose_finish`/`_mouth_finish`, sobrancelha com corpo,
  `_population_tails`, `_neck_jaw` e os motivos novos de tatuagem. Valores que as duas frentes mudaram
  ficaram com a 1.63.0 (poros de baixo, rubor somado, esclera, orelha, pescoço), menos o que a luz nova
  exige.
- Limites de rosto de gente (`FaceGen._proportion_guard`) são macios (`_soft_range`): perto das pontas o
  valor é comprimido em vez de cortado. O corte seco empilhava um em cada oito rostos no mesmo olho.

**Luz e pele** (`face_shade.gd`, `portrait_view.gd`)
- `FaceShade` 2,5x mais rápido (416 → 167 ms no retrato grande), com o mesmo desenho: malha de vértices
  compartilhados (`_shared_mesh`), a luz calculada uma vez por ponto da grade.
- **Meia cara escura em cunha** (achada com `FaceShade.debug = 1`): o perfil da cabeça virava cada linha
  a partir da largura dela e, no queixo, as curvas de mesma altura desciam em V; com a luz de lado a
  bochecha do lado da sombra apagava numa cunha do nariz até a mandíbula. Agora a altura sai da
  distância até o contorno (`_round_dome`) e a luz principal é mais de frente (−0,2; −0,5; 0,84), base
  0,3, principal 0,9, enrolamento 0,3, queda lateral 0,25.
- **Rosto de prato** (cara de máscara): com a faixa de borda estreita (0,6) o meio do rosto ficava claro
  e chapado até a borda e trocava de uma vez para a orelha e o pescoço. Agora a cabeça vira desde as
  maçãs (`DOME_R` 1,1) e a distância é alisada mais (`DOME_BLUR` 0,2, que apaga o vinco no meio da
  testa e do queixo).
- Borda do rosto refeita depois da luz, na cor iluminada, e a luz de fora do contorno copia a de dentro
  (era um fio claro em volta do rosto). Poros e granulado por cima da luz na cor iluminada (clareavam as
  sombras em pontinhos) e mais leves nas duas camadas (pele de couro de perto).
- Olhos esculpidos no relevo (`_eye_relief`, com a abertura real do olho em `_eye_up_u`/`_eye_lo_u`):
  órbita, pálpebra estufada, vinco da dobra, pálpebra encapuzada e única, epicanto, olheira. Nariz com
  ponta como volume próprio e vinco da asa; boca com arco do cupido, tubérculo, lábio de baixo que afina
  para os cantos e colunas do filtro.
- **Cara de palhaço**: nariz e boca sem contorno a traço quando a luz por relevo está ligada (narina sem
  contorno, asa larga e leve, lábio de baixo que some na pele antes da borda); lábio, acne, rubor,
  esclera, cílios e sobrancelha mais leves (boa parte já tinha entrado na 1.63.0). Sobrancelha de ruivo e
  acaju acobreada: a conta da cor puxava o azul até metade do vermelho e a sobrancelha ruiva saía rosa.

**Traços e variação** (`face_gen.gd`)
- **Mais variação dentro de cada população** (`_variety`, sorteio `hash([semente, "variedade-156"])`):
  sobrancelha (grossura, distância, arco, inclinação, comprimento, densidade), olho fundo, arco da testa,
  inclinação e altura do olho, testa, arco do cupido e orelha variam como entre pessoas da mesma origem;
  olho, nariz, boca, maçã e mandíbula só um pouco além do genoma visual. 18% têm traços mais marcados.
- **Filtro**: o lábio de cima não sobe mais por cima da base do nariz (o filtro chegava a −0,03 da altura
  do rosto em quase todas as populações; agora o mínimo é 0,085, uns 9 mm).
- **Lábios**: desenho e luz usam os mesmos limites (`lip_heights`); nas populações de lábio cheio o teto
  sobe e encosta macio (antes metade dos rostos africanos tinha o mesmo lábio, o do teto).
- **Boca de fenda**: a meia largura da boca passava da pupila em um quarto dos rostos e chegava a 1,4 vez
  a distância da pupila ao meio. Agora fica até perto de 1,0 (mediana 0,87; 0,80 nos nórdicos e 0,93 nos
  africanos).
- Lutador de 18 a 20 anos com menos bochecha (0,04, era 0,1: rosto redondo de criança).

**Bustos**: tatuagem de asas e de letreiro gótico no peito mais raras (em fileira liam como centopeia e
código de barras); o resto do busto (ombro de atleta, pescoço dentro da mandíbula) é o da 1.63.0, agora
com a luz nova no rosto.

**Revisão olhando** (pedido da dona): folhas por população de homens, mulheres, bustos, retrato grande
de perto e miniaturas, lado a lado com a 1.63.0 nas mesmas sementes (`imagens/1.64.0/`). Temos variação
(formato de rosto, pele, cabelo, barba, olhos, nariz, boca e sobrancelha mudam dentro de cada
população) e os rostos leem como gente: sem meia cara escura, sem rosto de prato colado e sem boca de
fenda. Continua um retrato desenhado em 3D, não foto.

**Verificação**
- `check_scripts`: 356 scripts, 0 erros.
- `world_sim --weeks=52` como empresário e como presidente: sem erro. `fight_soak --n=100 --seed=7`:
  1.200 lutas sem erro (KO 20,2%, TKO 7,5%, finalização 19,3%, decisão 51,5%).
- Impressão do mundo igual à referência (`bc59171bd9e9f331`): retrato não mexe na simulação.
- `identity_probe`: 1.000 identidades únicas, 0 falhas. As 11 medidas que o jogo usa para separar rostos
  (`VisualIdentity.signature`) ficaram 5% mais perto na média (vizinho mais próximo 0,064 contra 0,067;
  mínimo 0,045 contra 0,051), quase tudo pela boca de fenda que saiu. Nas 28 medidas que o desenho usa,
  17 variam mais que na 1.63.0 (sobrancelha até +37%, olho fundo +22%, orelha +9%).
- Não testado em celular de verdade.

**Como continuar**
- Folha por população (antes/depois):
  `xvfb-run -a -s "-screen 0 3000x3000x24" godot --path . --resolution 2800x2800 --script res://tools/portrait_eth_sheet.gd -- --out=/tmp/eth.png`
  (`--eth=7,8` só algumas, `--fem`, `--bust`, `--n=6`, `--cell=180`, `--logical=64` miniatura, `--raw`
  sem a revelação de foto). Rostos grandes de perto: `tools/portrait_hd_sheet.gd`.
- `FaceShade.debug = 1` desenha só a luz em cinza (bom para ver o relevo).
- Pontos fracos que ficaram: olhos ainda parecem colados (falta a sombra da pálpebra de cima no globo),
  orelha chapada, dreads e tranças como fitas retas, algumas barbas pontilhadas, o retrato grande custa
  ~830 ms sem cache (`_beard_mesh` ~150 ms).

## Rodada 71 de 10/12/2026 — Noite de Luta 1.63.0 (versionCode 94; começou como 1.60.0/91): melhores momentos, knockdown com peso, danos, tatuagens, retratos, corpos e geração, com a 1.61.0 e a 1.62.0 juntas

**Número e junção.** Esta frente reservou 1.60.0/91, mas a 1.61.0/92 (estilos de luta, branch `igqenv`, PR 114) e a 1.62.0/93 (competições e transmissão, branch `hh0ogd`, PR 116) chegaram antes à pasta do projeto. Como o Android não instala código menor por cima de maior, e para o dono não ter três APKs que se excluem, a entrega saiu como **1.63.0/94** com as três juntas: `fnjukf` = 1.59.0 (`cbowjz` e241ca2b) + esta frente + `igqenv` 4bb7800 + `hh0ogd` 91a6215. O código juntou sozinho (as três threads tinham combinado quem mexia em quê no `fight_stage_2d.gd` e no `rig2d.gd`); conflito só em versão, HANDOFF e `tests/mundo_26sem.txt` (regravado: `bc59171bd9e9f331`). O mundo fora do octógono (1.56.0, branch `s0jsu3`) continua de fora.

**Pedido do dono** (10/12, thread "Melhorar bastante o Noite de Luta"): "Ampliar e melhorar ainda mais simulação, animações, luta 2d, bonecos 2d, golpes, contato, realismo das lutas, octógono, movimentação, replays, melhores momentos · Melhor ainda mais os retratos. corrigir cabelos, melhorar o realismo deles, rostos, variações, etnias. cabelos novos, barbas, melhores bustos, mais variações · Melhorar também o desenho do corpo e variar mais entre cada personagem · Melhores tatuagens · Melhores danos, sangue e realismo · Otimizar e corrigir bugs · Melhor geração de lutadores · Melhorar UI e UX". Depois: "Capriche muito mais ok?" e "Corpos de mulheres mais bonitos (alguma apenas, vai na linha dos corpos pq na vida real tem algumas que são muito bonitas, então acontece)". Branch `claude/project-thread-fnjukf`, por cima da 1.59.0 (`cbowjz` e241ca2b, rodada 68).

**Luta 2D** (`scripts/ui/fight2d/fight_stage_2d.gd`)
- **Melhores momentos antes da decisão.** O melhor lance de cada round fica guardado (`_keep_best`, na virada do round e na decisão) e, quando a luta vai para os juízes, passa um pacote com até três (`_play_reel`): cada um em câmera lenta, com o rótulo "MELHORES MOMENTOS · ROUND N", e o maior deles de novo do outro lado do octógono. Não passa na velocidade rápida, com movimento reduzido nem com a transmissão desligada.
- **Knockdown com peso** (`KD_HIT`, caso "kd" de `_overlay` e de `_animate`): o corpo cai acelerando, bate na lona, quica e os braços soltam; o som da queda sai no instante da batida.
- **Chamada fora dos lutadores** (`_draw_caption`): a chamada grande ("KNOCKDOWN!", "ENCAIXOU!") entra embaixo, na lona, some e volta pequena no alto; no meio da tela ela tapava o lance.
- **Fala do técnico que se lê**: a frase comprida do intervalo quebra em até três linhas (`_wrap_caption`) em letra branca; antes encolhia até caber numa linha (9 pontos no celular) na cor da casa.
- **Câmera** (`_camera`): acompanha quem caiu perto da grade (antes o caído ficava cortado na borda).

**Danos** (`scripts/ui/fight2d/rig2d.gd`): vergões espalhados no tronco e marca de canela nas costelas conforme o dano no corpo; três vergões na coxa e roxo perto do joelho com o chute baixo; lábio partido e inchado, galo na testa e marca na outra maçã com o rosto machucado. Pelo no peito no boneco (`body_hair`, pelo gene da barba; só homens).

**Tatuagens** (`scripts/generation/ink_art.gd`): seis desenhos novos (adaga, âncora, cobra, sol, geométrica, teia), com peso por região do corpo em `MOTIF_W`. Folha: `tools/ink_motifs_sheet.gd`.

**Retratos** (`portrait_view.gd`, `face_shade.gd`, `face_gen.gd`, `photo_grade.gdshader`; `Portraits.VERSION` 32)
- Nariz e boca ganham uma passada depois da luz (`_nose_finish`, `_mouth_finish`): narinas, asa, dorso, ponta, tom e linha dos lábios. Antes a luz esculpida lavava o desenho e sobrava um rosto liso.
- Sobrancelha com corpo (mais grossa nos homens, cor que acompanha a pele, loiro que não some), olho um pouco maior, esclera menos branca em pele escura.
- Rosto de adulto: limites de proporção em `_population_tails` (olho pequeno demais, queixo curto, sobrancelhas afastadas), mandíbula e bochecha menos cheias.
- **Fim da cabeça-coluna**: o pescoço dos homens agora cabe dentro da mandíbula desenhada (`_neck_jaw`, teto de `_neck_cap` em 1,06) e a parte de baixo do rosto não passa das maçãs (`_hw`). Antes o pescoço chegava a 16% mais largo que a mandíbula.
- Busto com ombro de atleta e peitoral, franja lateral mais larga, faixa de cabelo fina.
- **Do commit 16b38779 da branch `lhakn5`** ("sem cara de máscara e de palhaço", que ficou fora da 1.59.0 porque inteiro por cima da 1.58.0 dava faixas no rosto e metade clara, metade escura), entrou o que não depende da luz nova dele: a revelação de foto sem o fio claro em volta do rosto e dos ombros (`photo_grade.gdshader`, média pesada pelo alfa e realce só da textura fina), pescoço mais baixo que o rosto e sombra do queixo mais macia, orelha mais baixa junto da cabeça, marcas de pele no tom da pele, branco do olho e cílios mais discretos, dobra da pálpebra mais leve, sobrancelha menos preta e lábio dos homens menos rosado (0,3 na base e 0,14 na passada depois da luz). Ficaram de fora as mudanças do `face_shade.gd` (cabeça mais redonda na luz, `FaceShade.lit`, borda do rosto refeita na cor iluminada, poros na cor iluminada) e o ajuste de tom do rosto que depende delas. `Portraits.VERSION` 32.

**Corpos**: algumas lutadoras nascem esculturais (`_apply_glam`, sorteio próprio `hash([seed, "escultural"])`: 13%, ou 34% com beleza alta; cintura, quadril e busto dentro da linha do projeto, atleta adulta de top e short). O editor de visual continua mandando.

**Geração** (`fighter_generator.gd`, `trajetoria.gd`)
- **Bug**: o invicto que ganhava uma derrota no começo da carreira ficava com a série maior que as vitórias ("15-1 com 16 seguidas"). A série agora começa depois dessa derrota.
- **Prodígio só com talento**: o peso do caminho "prodígio" segue o nível e o teto (antes saía veterano de 32 anos e cartel 4-8 como prodígio). Save antigo sem caminho continua com o mesmo texto (`by_talent` falso em `Trajetoria.of`).
- **Mais apelidos**, como no UFC: 78% no top 15 (era 61%), 64% do 16º ao 50º (era 38%), 51% no resto (era 28%). A cultura continua pesando (`nick_rate`).
- Isso muda o mundo gerado: `tests/mundo_26sem.txt` regravado (com a 1.61.0 junto: `bc59171bd9e9f331`).

**Achado para o passe final de otimização e correção** (não consertado aqui): o caixa do presidente no `decade_gate` depende muito da semente. Nesta versão a semente 2027 fecha o ano 10 com -US$ 20,9 milhões (portão reprova) e a semente 7 passa (US$ 4,3 milhões). Na 1.59.0, sem nenhuma mudança minha, é o contrário: a 2027 passa (US$ 66,6 milhões) e a semente 7 fica negativa no ano 8 (-US$ 12,4 milhões). O presidente da sonda só marca as lutas de cinturão e só cobre a liga rival com caixa de sobra, então o problema é do equilíbrio (receita da organização contra a liga rival quando ela passa de 55 de prestígio e leva as estrelas), não da sonda nem da geração. O portão do empresário passa (US$ 4,6 milhões, reputação 100).

**Verificação** (passos da Action `verificar-noite-de-luta`, rodados aqui com as três frentes juntas)
- `check_scripts`: 356 scripts, 0 erros.
- `fight_soak --n=60`: 720 lutas sem erro (KO 22,4%, TKO 8,5%, finalização 18,2%, decisão 50,3%).
- `feet_scan`: 21.552 quadros, 0 ruins. `fight_consistency`: 144 pares idênticos.
- `world_sim --weeks=52` como empresário e como presidente: sem erro.
- Saves da 1.23.1 e da 1.38.0, nos dois papéis: abrem.
- Espaços de carreira, cenários e plano: passam.
- **Troca de papel** (`swap_test`): passava em cada branch sozinha e falhou na junção porque, neste mundo, um dos três livres de maior nível que o teste contrata tem 36 anos e se aposentou nas dez semanas do teste (`RoleSwap.formed` só segue quem está na ativa). A conta do teste agora deixa o aposentado de fora; o jogo não mudou. Passa.
- **Liga rival** (`rival_test`): falhava na junção (3 noites da rival com lutas em 26 semanas; o teste pede 4, e só cabem 4 noites nessa janela). Causa no jogo, em `Rival.book`: com elenco pequeno, a primeira noite levava todo mundo que podia lutar (7 lutas com 16 contratados) e a noite do mês seguinte fechava sem luta nenhuma, porque todos estavam descansando. Agora cada noite leva um quarto do elenco em lutas (no mínimo três, até o card cheio). As quatro noites têm lutas e o teste passa (27 de 27).
- Impressão do mundo: igual à referência nova (`bc59171bd9e9f331`).
- `gen_probe` (antes da junção): top 15 com 31,8 anos, 21 lutas, 80% de vitórias; alturas, envergaduras e métodos por categoria como na 1.59.0.
- `decade_gate` com tudo junto: empresário passa. Presidente (semente 2027, a da Action): antes da correção da liga rival reprovava por 0,1 ponto na queda do nível do top 5 (83,8 para 80,7; a régua é 3) com caixa de US$ 60 milhões; depois dela passa (top 5 em 82,9, caixa de US$ 19,8 milhões, a rival com 59 de prestígio levou 7 e a liga segurou 14). Com a semente 7 o presidente continua fechando no vermelho (-US$ 18 milhões), como já acontecia na 1.59.0: a rival que faz noite todo mês cresce mais, e o caixa do presidente contra ela segue sendo o ponto a equilibrar no passe final.
- Jogo de verdade (`design_shots`, 23 telas, uma luta até o fim): sem erro de script. As ferramentas que carregam o `FightStage2D` sem os autoloads (`fight_strip`) mostram "Nonexistent function 'title_font'" dos gráficos de TV da 1.62.0; é do carregamento da ferramenta, não do jogo.
- Quadro da luta (`broadcast_perf_runner`, 390x844, llvmpipe, antes da junção): 52,7 ms e 187 chamadas de desenho, igual à 1.59.0 (54,6 ms, 193).
- Montagem do retrato (220 lógicos, llvmpipe): 830 ms, contra 772 ms antes das passadas de nariz e boca; fica no cache em disco.
- APK com a chave de teste de sempre (SHA-256 começa com 9315de2c), 1.63.0 e código 94 conferidos no manifesto: `/mnt/project-files/noite-de-luta/NoiteDeLuta-1.63.0.apk`. Imagens em `imagens/1.63.0/`.
- Não testado em celular de verdade.

**Como continuar.** Partir desta branch (`fnjukf`), que é a mais completa. Próxima versão com `version/code` 95 ou mais e `Portraits.VERSION` 33 ou mais se o retrato mudar. Pontos fracos que ficaram nos retratos: dreads e tranças ainda saem como fitas retas, a pele tem textura de couro de perto, algumas barbas ficam pontilhadas, e alguns rostos jovens ainda são redondos demais. O botão para rever os melhores momentos na tela de resultado não foi feito (o anúncio do vencedor é da thread das competições). Texto novo só em português ("MELHORES MOMENTOS").

## Rodada 70 de 10/12/2026 — Noite de Luta 1.62.0 (versionCode 93): identidade de cada competição, transmissão de toda liga e o que faltava do UFC

**Pedido do dono** (10/12): "Identidade visual mais caprichada para todas competições e mais capricho nas competições fora o UFC... adicione mais coisas que o.ufc tem e ainda não colocamos também!" e "E tornar o fight day experiente e toda a transmissão do UFC ainda mais parecido com a vida real". Branch `claude/project-thread-hh0ogd`, feita sobre a `cbowjz` 1.59.0 (e241ca2b). 1.60.0/91 é da frente "Melhorar bastante o Noite de Luta" (branch fnjukf) e a 1.61.0/92 já estava na pasta do projeto, de outra frente; ao juntar, numerar acima de 93. Não mexe em motor, `rig2d`, câmera, cortes, `_draw_caption`, knockdown, sangue nem nos melhores momentos (combinado com a fnjukf). Não testado em celular de verdade.

**Pacote de identidade de cada competição** (`OrgLook`, `scripts/ui/brand/org_look.gd`). Para toda organização: destaque, painel escuro dos gráficos de TV (tingido com a cor da casa), filete, corte das placas (`inclinada`, `reta`, `chanfro`, `ponta`), textura de fundo (`riscos`, `grade`, `raios`, `colmeia`, `ondas`, `estrelas`, `losangos`, `listras`, `pontos`, desenhadas em `draw_pattern`), letra dos títulos (`title_font`), canal que transmite (Imperium TV, Condor Play, Frontier+, Lotus Live, Savanna Sports, Cross TV, Contender Live, LGC TV; promoções: "<sigla> TV") e cinturão (couro, metal, pedra e formato da placa do meio). Circuitos, Contender, topo e liga rival têm ficha escrita à mão em `CURATED`; as promoções e séries saem da marca delas (`PromoMarks`: forma da marca vira corte, símbolo vira textura). `OrgLook.mark(look, px, mono)` dá a marca de qualquer casa como textura. `OrgLook.top(w)` é o pacote do topo (UFC, LGC ou a liga do presidente). As ligas VFL e Zenith da frente do mundo fora do octógono entram como "reg" e pegam o pacote pela ficha delas em `promo_marks`.

**Transmissão de toda liga** (`FightStage2D`): antes só o UFC licenciado tinha placar, ficha técnica e placas da casa; as promoções regionais escreviam a sigla na lona. Agora (`_look`, `_brand`, `_brand_w`, `_tv_mark()`): placar de baixo, marca d'água, placas de apresentação, ficha técnica e placa do round da ring girl com a marca e as cores da casa em toda noite; a marca da promoção pintada no meio da lona, na faixa escura, na lona da frente, no painel do meio da saia e no topo dos postes.

**Gráficos de TV novos** (`TvGfx`, `scripts/ui/fight2d/tv_graphics.gd`, chamados em `_draw_plates`):
- Faixa da luta na apresentação (`bumper`, `bout_info`, entre as placas e a ficha técnica): evento, lugar no card, categoria, "DISPUTA DE CINTURÃO", rounds e canal.
- Números do round no intervalo (`round_stats`, depois da ring girl, `STATS_S` = 4,6 s; as placas de canto vêm depois): golpes significativos, precisão, cabeça/corpo/pernas, quedas e knockdowns com barras na cor de cada canto. `_stat` agora conta também tentativas (`a`), knockdowns (`kd`) e alvos (`h`, `c`, `p`) pelos lances.
- Cartões dos juízes na decisão (`scorecards`, um juiz por vez antes do anúncio) e resultado oficial (`result`: vencedor, como acabou, round e tempo, e "NOVO CAMPEÃO"). A tela da luta preenche `result_info` em `_announce`.

**Cartaz da noite** (`EventPoster`): destaque, letra e textura da casa, marca grande apagada no fundo para toda liga, filete de baixo na cor da casa, "Ao vivo: <canal>", contagem regressiva em blocos ("FALTAM 1 SEMANA 5 DIAS", "É AMANHÃ", "É HOJE") e o cinturão desenhado (`BeltArt`) nas lutas que valem cinturão.

**Cinturões desenhados** (`BeltArt`, `scripts/ui/brand/belt_art.gd`): couro com costura, placas laterais com pedra, placa do meio no formato da casa com a marca gravada. Tela de cinturões: o cinturão do topo em cada categoria (prata apagada quando vago) e o de cada circuito ao lado do campeão continental.

**Página de cada competição** (tela nova `competicao`, `scripts/ui/screens/competition_screen.gd`). Sem parâmetro é o diretório "Organizações do mundo" (topo, Contender, circuitos e as promoções agrupadas por continente, com a marca de cada uma); com `series` (o nome sem número) mostra a faixa da casa (`OrgHero`: marca, textura, lema, desde e sede), ficha (palco, regras, pesagem, pontuação, transmissão, noites no calendário), cinturão e campeões, "Quem manda na casa" (mais vitórias ali, contando as lutas de antes do jogo dos lutadores do país ou do continente), "Daqui para o UFC" (quem passou por ali e está no elenco de cima), próximas e últimas noites. Entradas: botão "Página da organização" na noite e "Organizações do mundo" na tela de cinturões. `Promotions.profile_of(w, ident)` dá a ficha sem precisar de uma noite.

**Do site do UFC que faltava**: golpes certos por alvo na página do atleta (`CareerStats.targets`, chaves novas `zh`, `zb`, `zl` em `f.stats`, somadas em `on_bout`; o que é de antes do jogo é repartido pelo jeito de lutar, sem sorteio; `AthleteKit.TargetFigure` pinta o boneco), contagem regressiva no cartaz, cartões dos juízes e resultado oficial na tela da transmissão.

**Ferramentas**: `tools/v161_tv_shots_runner.gd` (transmissão de seis casas, `--only=ufc,imp,lotus,amazonia,tenka,curitiba`, palco 600x640) e `tools/v161_shots_runner.gd` (cartazes, cinturões, diretório, páginas e golpes por alvo). Imagens em `imagens/1.62.0/`.

**Falta**: cordas do ringue na cor da casa; textos novos só em português; a página das ligas VFL e Zenith depois que a frente do mundo fora do octógono entrar.

## Rodada 69 de 10/12/2026 — Noite de Luta 1.61.0 (versionCode 92): estilos de luta, golpes e movimentação de cada escola

**Pedido do dono** (10/12): "Abrir uma frente apenas para aperfeiçoar movimentações, movimentos, golpes, estilos de luta, reprodução dos estilos. golpes de cada estilo, como luta e se comporta cada estilo" e depois "Melhorar, ampliar e caprichar". Branch `claude/project-thread-igqenv`, a partir da 1.59.0 (cbowjz e241ca2). A 1.60.0/91 é da frente "Melhorar bastante o Noite de Luta" (branch fnjukf), que mexe em câmera, sangue, replay e retratos; a divisão combinada foi: esta frente fica com `styles.json`/`styles.gd`, a escolha de golpes e o comportamento por estilo no `fight_engine.gd`, as guardas do `rig2d.gd` e, no `fight_stage_2d.gd`, só golpes, guarda, estudo e deslocamento.

**Como medir**: `tools/style_dna_probe.gd` (novo). Cada arte de base luta N vezes contra lutadores do mundo e a sonda mostra a mistura de golpes, o alvo, o tempo em pé/clinch/chão, quedas e finalizações por 15 minutos, golpes dentro de combinações da escola, contragolpes, giros e como vence; `DNA` lista as marcas que cada arte tem de mostrar (o boxeador quase não chuta, o taekwondista luta com as pernas, o wrestler derruba, o jiu-jiteiro finaliza). Antes: 46 de 54 marcas. Depois: 53 ou 54 de 54 (a do caratê oscila com a semente). O que estava errado: caratê, taekwondo e capoeira tinham jab e direto como golpes mais usados; o kenpo não soltava backfist; a capoeira quase não girava (4% dos golpes, agora perto de 20%).

**Motor** (`fight_engine.gd`):
- **Combinações de academia** (`styles.json › bases › combos`, lidas por `Styles.profile`, a segunda arte entra com metade do peso): `_school_combo` escolhe (mais para quem tem QI de luta e plano de combinações), `_exchange` solta os golpes na ordem (`golpe@body` manda no corpo), o último golpe ganha abertura (a combinação existe para ele entrar) e `_school_after` emenda o que a escola emenda: `shot` (o wrestler troca de nível depois do jab ou do overhand), `clinch` (greco, judô, sumô, laamb amarram). Quem caça um adversário balançado não faz sequência de academia. O lance leva `ci` (posição na combinação) e `sc` (é da escola).
- **Defesas que contam**: a defesa da escola agora é decidida com e sem animação. Canela que apara (`check`: muay thai, holandês, kyokushin) machuca a perna de quem chutou; a esquiva do boxeador (`slip`) abre o contragolpe de gancho ou direto; quem entra e sai (`blitz`) leva menos contragolpe e é mais difícil de derrubar de longe.
- **Teep de parada** (`_teep_stop`, marca nova `teep`): quem tem o chute frontal da escola para a entrada de quem pressiona.
- **Pressão**: holandês, kyokushin, wrestler e greco cortam o octógono mesmo sem plano agressivo.
- **Três golpes novos**: `chute_gancho` (ura mawashi/huryeo chagi/gancho da capoeira), `cotovelada_descendente` (sok tong) e `palmada` (tsuppari do sumô, empurra o outro para a grade). Entraram em `STRIKES`, `POOL`, nomes, narração, `Signature`, `Persona.FLASHY` e no palco (`STRIKE`, `MOVES`, `CONTACT`, `KICKS`, `LEG_FREE`).
- Repertório: caratê, taekwondo e capoeira chutam e giram mais, o holandês bate mais com as mãos, o tailandês chuta mais.
- Equilíbrio conferido: `fight_soak` com KO+TKO em 31,7% e 32,2% (antes 34,2% e 32,3% nas mesmas sementes), `plan_read_probe` no mesmo desenho, portão de dez anos passou nos dois papéis. `tests/mundo_26sem.txt` regravado (o resultado das lutas mudou de propósito); sequencial e paralelo iguais.

**Palco 2D**:
- **Estudo por escola** (`_study`): havia dois ramos `"estudo"` no mesmo `match` e o segundo nunca rodava. Agora cada escola tem a sua movimentação entre os ataques: o karateca entra e sai num pulo, o taekwondista levanta a perna da frente, o boxeador mergulha, finta de ombro e faz pivô, o tailandês levanta o joelho e mede com a mão longa, o holandês anda para dentro, o capoeirista desce na ginga, o lutador de agarre troca de nível, o judoca procura a pegada.
- **Técnica da escola no golpe** (`_school_touch`, só no que não bate, para o contato não sair do lugar): reto do boxeador com a cabeça fora da linha, chute tailandês com o braço do chute descendo e a outra mão cobrindo, teep com o tronco deitado, sumotori empurrando com o corpo, overhand mergulhado de quem vem do agarre.
- **Combinação emendada**: golpe com `ci > 0` dura menos e sai da pose do anterior.
- **Guardas** (`Rig2D.GUARDS`): wrestling mais baixo e de mãos baixas, greco em pé de cotovelos fechados, judô ereto com a mão da frente na gola, sambo com a mão de trás no queixo, sumô bem baixo. `tools/guard_sheet.gd` (novo) desenha as 16 lado a lado.
- `fight_strip.gd` ganhou os casos `estudo`, `combo`, `chutes` e `golpes6`.

**Não feito / próximos passos**: os bonecos ainda ficam perto demais na hora do chute (`HIT_GAP`, da frente da câmera); rasteira como queda própria da capoeira e do caratê; o perfil do lutador não mostra as combinações da casa; texto novo só em português. Nada foi testado num celular de verdade.

## Rodada 68 de 10/12/2026 — Noite de Luta 1.59.0 (versionCode 90): o APK com tudo junto

**Pedido do dono** (10/12): "Manda o apk com tudo ali já". O coordenador pediu um APK só, por cima da 1.55.0 (PR 109), com os sons da 1.57.0 (PR 112) e os retratos da 1.58.0 (PR 113), e o mundo fora do octógono (1.56.0/87, rodada 65) só se estivesse pronto. Branch `claude/project-thread-cbowjz`, PR 98 para a `main` (o único PR desta versão; ele contém e substitui os PRs 109, 112 e 113, que ficaram abertos). Não testado em celular de verdade, e ninguém ouviu os sons da 1.57.0.

**O que entrou** (cabeças das branches no momento da junção):
- 1.55.0/86, branch `claude/project-thread-7sabq1` (24dd0fc6): todas as frentes até a 1.54.0 mais a 1.39.0 (base segura, três espaços de carreira, cenários, troca de papel, liga rival do presidente). Rodada 64.
- 1.57.0/88, branch `claude/project-thread-7ch5up` (18de3ab0): sons de MMA, torcida, música original, queda do nocaute com peso e árbitro que se ajoelha. Rodada 67.
- 1.58.0/89, branch `claude/project-thread-5zv32w` (f2f652e3): retratos com luz esculpida, olhos de verdade, populações mais fiéis e bustos. `Portraits.VERSION` 30. Rodada 66.

**O que ficou de fora:** o mundo fora do octógono (branch `claude/project-thread-s0jsu3`, 2e6e6d49, rodada 65: ligas rivais, dinheiro do atleta, redes sociais, polêmicas). A rodada 65 ainda diz "em andamento" e lista passos que faltam (gen_probe e decade_gate de novo, regravar `tests/mundo_26sem.txt`, save da 1.55.0, contagem de toques, comissão do patrocínio), e a branch não tem execução de CI. Quando ela terminar, juntar a `cbowjz` (ou a `main`, se o PR 98 já tiver entrado) nela e numerar acima de 90.

**Consertos da junção:**
- A 1.57.0 tinha subido o `docs/HANDOFF.md` com marcas de conflito (`<<<<<<<`, `=======`, `>>>>>>>`) no topo. Aqui o arquivo foi refeito na ordem: rodada 68, 67, 66, 64 e as antigas, sem marcas. As rodadas 64 a 1 são as mesmas das duas branches (comparadas linha a linha).
- `project.godot` e `export_presets.cfg`: 1.59.0, código 90.
- Workflow do APK desta branch: `.github/workflows/apk-noite-de-luta-1.59.0.yml` (sai com chave de debug; o APK do dono é o da pasta do projeto, com a chave de teste de sempre). Os workflows antigos da `cbowjz` (1.32.0, 1.33.0, 1.36.0, 1.43.0, 1.47.0) falham de propósito em cada push porque procuram a própria versão.

**Verificação** (passos da Action `verificar-noite-de-luta`, rodados aqui; o `decade_gate` fica com a CI, porque a junção não mexe em mundo, mercado, evolução nem motor):
- `check_scripts`: 348 scripts, 0 erros.
- `feet_scan`: 21.552 quadros, 0 ruins.
- `fight_soak --n=60`: 720 lutas sem erro (KO 19,6%, TKO 11,9%, finalização 18,6%, decisão 48,3%).
- `world_sim --weeks=52` como empresário e como presidente: sem erro.
- Saves da 1.23.1 e da 1.38.0, nos dois papéis: abrem.
- Espaços de carreira, cenários, plano, troca de papel e liga rival: passam.
- Contagem de toques: 12 toques em 6 caminhos, 0 falhas.
- Impressão do mundo (26 semanas, semente 2027): igual à referência (`43b61764ecc0c0dd`), e as lutas em paralelo dão o mesmo mundo.
- APK com a chave de teste de sempre (SHA-256 começa com 9315de2c), 1.59.0 e código 90 conferidos no manifesto: `/mnt/project-files/noite-de-luta/NoiteDeLuta-1.59.0.apk`.

**Como continuar.** Próxima versão com `version/code` 91 ou mais (acima do maior APK em `/mnt/project-files/noite-de-luta`) e `Portraits.VERSION` 31 ou mais se o retrato mudar. Partir da `cbowjz` enquanto o PR 98 não entrar na `main`; depois, da `main`.

## Rodada 67 de 10/12/2026 — Noite de Luta 1.57.0 (versionCode 88; começou como 1.56.0/87 na branch lu0b78): sons de luta de verdade, música de jogo de MMA, nocaute e árbitro, estilos e sexo

**Pedido da dona** (thread "Deixar as lutas mais realistas", continuação da frente do PR 108): "Melhorar ainda mais as lutas, animações, os pés, jogo no chão, clinch, ground and pound, socos, chutes, contato, sons"; "Musicas e toques mais próximos de um jogo de MMA"; "Melhorar as quedas de nocautes"; "Corpos mais realistas na luta"; "Animações mais realistas e próximas de cada estilo e sexo do lutador"; depois "Sons de luta precisam ser muito semelhantes a uma luta de verdade de MMA, ok? e dps que tudo terminar, otimizar e corrigir bugs"; "Melhorar o grafico do arbitro tbm e nocaute tem que ser mais realista tbm"; "Siga, mas deixe handoff pronto". Branch `claude/project-thread-lu0b78`, começou sobre o PR 108 (1.52.0, branch `claude/project-thread-izdnr3`) e já tem a `main` 1.55.0/86 (PR 109) juntada; PR 110 para a `main`. Número 1.56.0/87. APK: a Action `apk-noite-de-luta.yml` da `main` (à mão neste branch para um APK de teste; o workflow por versão que esta frente tinha saiu, a `main` não usa mais). Não mexe em retratos, `HairShape`, `FaceGen`, `portrait_view`, `face_shade` nem `scripts/ui/brand` (outra frente cuida de retratos e bustos). Não testado em celular de verdade, e **ninguém ouviu os sons e as músicas**: foram ajustados pelo espectro, pela duração e pela sonoridade (LUFS).

### Feito até aqui

**Sons da luta** (`tools/gera_sons_mma.py`, base de síntese em `tools/som_base.py`; saída em `assets/audio/luta/`). Tudo por conta, sem amostra de terceiros. Cada golpe é estalo de contato + tapa (luva ou canela na pele) + "corpo" de 250 a 900 Hz (o que soa carne, não bumbo) + "tum" saturado (para aparecer no alto-falante do celular) + estalo de osso quando cabe; o espectro de cada família é acertado por `match_bands` (fração de energia em <250 / 250-1k / 1k-4k / >4k Hz). Variações (o jogo sorteia sem repetir a última e muda a altura ±5%): `golpe_jab_1..5`, `golpe_forte_1..5` (direto, cruzado, gancho, overhand, uppercut ou dano > 0,55), `golpe_corpo_1..4`, `chute_perna_1..5` (o "PÁ" mais alto), `chute_corpo_1..4`, `chute_cabeca_1..3`, `joelhada_1..3`, `cotovelada_1..3`, `gnp_1..4` (soco por cima com a lona respondendo), `defesa_luva_1..4`, `defesa_canela_1..3`, `vento_1..3` (golpe grande que erra), `sopro_m_1..6` e `sopro_f_1..6` ("tss", "shh", "hff", "hup" de quem bate; a lutadora tem o fio de voz mais agudo), `queda_lona_1..3`, `queda_arremesso_1..2`, `queda_ko_1..2` (corpo mole: costas, cabeça que quica, braços), `grade_1..3` (tela de arame chacoalhando), `passo_1..4`, `bate` (três batidas de quem desiste), `sino_round` (3 batidas), `sino_fim` (4), `batida_10s` (madeira dos 10 segundos).

**Torcida** (mesmo script, `--so=torcida`, ~90 s para gerar): vozes com formantes (cada pessoa com altura, vogais e ritmo próprios), ruído de fundo com cara de fala, assobios e palmas, tudo num salão de 2 s de reverberação. Laços de 32 s sem emenda: `torcida_calma` e `torcida_viva`. Reações: `torcida_uuuh_1..3`, `torcida_grito_1..2`, `torcida_explode` (nocaute), `aplauso`, `vaia`.

**Interface** (`--so=ui`, em `assets/audio/efeitos/`): `click` (toque de luva), `tab`/`back` (chicote de ar + toque), `toggle_on/off` (madeira), `notify`, `notify_good`, `notify_bad` (sino pequeno do ringue), `sign` (caneta, carimbo e sino), `gongo` (abertura do app, uma batida do sino do round). Saíram `applause.ogg` e `boo.ogg` (sem licença registrada; o nome antigo agora toca `aplauso`/`vaia` por `AudioManager.ALIASES`) e os sons de luta antigos (`soco`, `soco_forte`, `chute`, `bloqueio`, `queda`). `tools/gera_sons.py` grava só `week`, `score`, `cash`, `mail` e `sheet`.

**Música** (`tools/gera_musica.py`, saída em `assets/audio/musica/`, OGG): `tema` (140 BPM, mi menor, trap pesado com guitarra distorcida de Karplus-Strong, 808, metais graves; introdução de 4 compassos e laço do compasso 5 ao fim), `noite` (150 BPM, ré menor, rock de arena com galope) e `entrada` (120 BPM, taikos e metais, toca na apresentação da luta). Vinhetas novas no lugar das antigas sem licença: `win`, `lose`, `title`, `achievement` (em `efeitos/`). O laço de cada faixa volta em `AudioManager.LOOP_AT`; a emenda foi medida (salto no ponto de volta bem abaixo do salto normal entre amostras da própria música).

**AudioManager** (`scripts/autoload/audio_manager.gd`, reescrito). Barramentos `SFX`, `Torcida` e `Musica` (os dois primeiros seguem o volume de efeitos), limitador no Master. `play(nome, db, pitch_var)` sorteia a variação (`nome_1`, `nome_2`... em `luta/` ou `efeitos/`). Torcida: `crowd_start(tamanho)`, `crowd(nível 0-1)` (sobe depressa, desce devagar; a calma fica por baixo e a viva entra com a empolgação), `react("uuuh"|"grito"|"explode"|"aplauso"|"vaia")`, `crowd_stop()`. Música: `music(faixa)` com cruzamento; `screen_changed` (chamado pelo `UIManager` em toda troca de tela) põe `tema` nos menus, `noite` em `gala`/`night`/`event`/`org_event` e nada na luta (lá é a torcida). `Sfx` ganhou os atalhos (`crowd_start`, `crowd`, `react`, `music`, `apply_volumes`). **Opções**: "Música" (liga/desliga) e "Volume da música" (`AppSettings.music`, `music_volume`, padrão ligado e 60; arquivo `user://settings.cfg`, seção audio, com valor padrão para quem já tinha o arquivo).

**Ligação na luta** (`FightStage2D`): `_sound(nome, db, canal, intervalo, variação)` com limite por canal (`_snd_ch`: o sopro não apaga o golpe), fila do que toca depois (`_sound_later`, `_snd_q`), sorteio próprio do som (`_snd_rng`, nunca o `_rng` do palco). `_hit_sound` escolhe o som pelo golpe, alvo e dano e chama o "uuuh" da torcida no golpe grande; `_breath_sound` solta o sopro na extensão do golpe (75%/85% dos golpes, mais alto cansado); bloqueio toca luva ou canela (canela só no chute checado); erro de golpe grande toca o vento; queda na lona e arremesso (+ grade se estiver encostado); grade quando o golpe forte entra na grade; knockdown: grito da torcida e o corpo na lona 0,42 s depois; nocaute: explosão e o corpo na lona; finalização: explosão e as batidas; sino de 3 batidas no começo do round e de 4 no fim (com aplauso); locutor: grito da torcida no "É NOITE DE LUTA!" e aplauso em cada nome; música `entrada` na apresentação, que some no sino do round 1 (e no "Pular"). Passos: `Rig2D.steps_landed` conta os passos que pousam; o palco toca um arrasto baixinho em parte deles. Torcida segue `_hype` (`_tick_sound`). **Tela da luta** (`fight_screen.gd`): liga a torcida pelo porte da noite (`FightStage2D.production_for`: 0,55 / 0,9 / 1,12), batida de madeira aos 10 s de cada round (`_clap_done`), e na vista em texto (palco escondido) toca ela mesma o sino, o grito do knockdown e a explosão do fim.

### Continuação nesta rodada (branch `claude/project-thread-7ch5up`, sobre a 1.55.0 da 7sabq1)

- **Juntado na 1.55.0** (PR 109): o único conflito foi o número da versão. Número final 1.57.0/88, combinado com o coordenador (mundo fora do octógono = 1.56.0/87, retratos = 1.58.0/89). Workflow renomeado para `.github/workflows/apk-noite-de-luta-1.57.0.yml`. `Sfx.play("coins")` (tela de negócios) nunca teve arquivo: agora é alias de `cash` em `AudioManager.ALIASES`.
- **Queda do nocaute com peso** (`FightStage2D._ko_fall`, `_fall_impact`, `_fall_bounce`): no lance "fim" de KO/TKO (menos o em pé coberto, `_ko_kind` 4) quem caiu sai da mola e segue uma queda por tempo: joelhos cedem e a guarda cai (`buckle`), o tronco tomba com giro acelerado (u²), bate, o corpo repica, a cabeça quica duas vezes e os braços soltos chegam por último. O apagão duro (3) cai como árvore e trava o braço de perto no ar (esgrima) já na queda; de cara (1) dobra antes; desaba (2) senta no 0,36 s e deita depois; costela/perna (5, 6) só desce. O corpo gira sobre os pés (`_feet_x`, `_fall_ax`, 60% de compensação: o quadril vai para trás em vez de os pés escorregarem para a frente) e fica deitado onde caiu (`_fall_x` vai para a pose do chão em `_celebrate`). O som `queda_ko` sai no instante do impacto (`_end_t >= _fall_impact()`), não mais por tempo fixo, com um tremor pequeno da câmera.
- **Árbitro parando a luta** (`FightStage2D._ref_stop`): antes ele entrava com os braços balançando 35° a 14 Hz (parecia voar). Agora entra com passo e tronco à frente, fica entre os dois com a mão de perto no peito de quem venceu, e aos 0,95 s de `_end_t` vira para quem caiu e ajoelha ao lado do peito dele (posição pelas juntas de verdade de quem caiu, não pelo `px`), a mão em cima dele. No TKO em pé, abraça quem não responde. Depois do replay o anúncio continua como antes.
- **Conferência**: `tools/fight_strip.gd` ganhou `--case=ko_costas` e `--case=ko_desaba`; `walk` (apaga), `ko2` (de cara com golpes depois), `tkope` e os dois novos olhados quadro a quadro. `check_scripts` 346/0. Motor não mudou (`fight_consistency`/`fight_soak` não precisam rodar).

### Falta (nesta ordem)
1. Ouvir os sons e as músicas num celular de verdade (ninguém ouviu ainda).
2. Corpos mais realistas e animações por estilo e sexo (hoje há guarda e "vida" por escola em `_life`, nada por sexo).
3. Clinch (no `fight_reel --seed=3` ainda há cabeças enfiadas), chão, ground and pound, socos, chutes e pés.
4. Knockdown: o corpo ainda cai pela mola (`"kd"`, `queda_ko` a 0,42 s fixo); dá para usar `_ko_fall` com volta.
5. A câmera não segue quem caiu longe: perto da grade o corpo deitado pode sair do quadro.

### Continuação na branch lu0b78 (1.56.0, entrou na `main` com a 1.66.0)

> Na 1.66.0 esta continuação **substituiu** a queda do nocaute e o árbitro da 1.57.0 descritos acima (`_ko_fall`, `_fall_impact`, `_fall_bounce`, `_ref_stop`, `_fall_i`... saíram). O knockdown ficou o da 1.60.0 (`KD_HIT`, rodada 69), com o som no instante da batida.

**Nocaute com peso** (`FightStage2D`: `_fall_begin`, `_fall_script`, `_fall_pose`, `_fall_drive`, `_falling`, `_topple`, `_topple_time`, `FALL_DRIVEN`, `FALL_LEGS`; `Rig2D.pivot_x`). Antes o corpo ia da pose em pé à deitada pela mola (`_celebrate`), sem peso, escorregando, e o som caía num tempo fixo. Agora cada jeito de cair (`_ko_kind`) é um roteiro de fases com a pose de chegada, quanto dura, como acelera (`"s"` suave, `"in"` caindo com a gravidade, `"g"` tombando como uma tábua: a integração de θ'' = k·sen θ em `_topple`, com k = 3g/2L dividido pela altura do lutador) e o ponto que fica parado na lona (`"pes"`, `"joelhos"`, `"quadril"`): o corpo gira em volta dele, e `_fall_begin` acha, fase a fase, onde ele está (o deslocamento vai na chave `x` da pose; `px` congela onde ele tomou o golpe e o empurrão do golpe zera). Cada fase pode terminar numa batida (`imp`): som (`queda_ko`, `queda_lona` ou `grade`), tremida, quique do corpo (`y` que amortece) e o tranco (`_jolt`) nas juntas soltas. Rotação, tronco, sentar e deslocamento vão direto (sem mola); cabeça e braços seguem pelas molas, mais moles (`_spring(..., limp)`); as pernas soltam na última batida. Os jeitos: **3 apagou duro** (trava com o braço da frente subindo, a resposta tônica, e cai inteiro para trás em volta dos pés; o braço fica no ar e desaba depois, como já era), **0 de costas** (joelhos cedem, cai sentado, o tronco bate logo depois), **1 de cara** (joelhos na lona, tomba para a frente sem pôr as mãos; quem venceu dá espaço, `away` 6,4), **2 desabou** (senta direto com a cabeça no peito, um instante, deita com os joelhos para cima), **5 fígado** (demora, curva com a mão na costela, ajoelha), **6 perna** (dobra a da frente e senta), e o novo **7 contra a grade**: se deitado para trás a cabeça passaria da grade, ele escorrega sentado pela tela (som da grade e a grade balançando). Em pé coberto (4) e nocaute no chão não usam roteiro. As pernas das poses deitadas ficaram retas na lona (antes ficavam uns 15 graus no ar). A câmera lenta ao vivo caiu de 1 s para 0,35 s (o lento fica para o replay) e o plano do nocaute abre até 0,74 para caber o corpo deitado. Golpes depois do apagão (`_follow`) esperam o corpo bater: quem venceu fica parado enquanto o outro cai e só então desce (`_pounce_at`, que também empurra `_follow_end`, `_pounce_pose` e `_tick_follow`). Knockdown (`_overlay`, "kd"): cai acelerando e o som sai quando o corpo bate (`_act["landed"]`), não mais 0,42 s depois por relógio.

**Árbitro.** Desenho (`Rig2D`): calça social em vez de legging (`PANTS2D`, pano reto que esconde joelho e panturrilha, barra larga sobre o sapato, vinco da frente, dobras atrás do joelho que aprofundam com ele dobrado), camisa com gola de polo, vista curta com dois botões, distintivo prateado da comissão com a faixa vermelha, dobras do pano preso na calça, cinto preto com fivela, barra da manga; luvas de látex com punho enrolado, palma, dedos juntos, polegar e o brilho da borracha (antes um oval só). Locutor e técnicos ganham a mesma calça e mão com polegar. Nocaute (`_animate_ref`): entra acenando o fim com os braços cruzando no alto, para no peito de quem caiu, do lado de quem venceu, e ajoelha (`REF_KNEEL`: joelho de trás na lona, a mão de lá em quem caiu e o braço de cá esticado para quem venceu, mão aberta); ajoelhado ele não planta o pé (`ref.plant` falso). TKO em pé: entra entre os dois e abraça quem perdeu, de frente para ele. Finalização: chega abaixado com as mãos em quem venceu. Ele corre no máximo 7,5 U/s (antes o lerp atravessava a lona num salto). Folha nova: `tools/referee_sheet.gd`.

**Estilo e sexo.** Golpes por escola (`FightStage2D._moves_for`): boxe gira mais o tronco nos ganchos e uppercuts, empurra menos o quadril, queixo mais baixo e base mais agachada; muay thai/dutch passa mais o quadril, tronco mais à frente; quem vem da luta agarrada (`GRAPPLER_FAMS`) soca com o braço mais aberto e o quadril indo junto, cabeça mais alta e menos giro (o soco "largo" de wrestler). Lutadora (`Rig2D._stance_raw`, `_manner_of`, `FightStage2D._life`): base um pouco mais estreita, mãos mais altas, ritmo mais rápido, mais quique e balanço, e um balanço de quadril e cabeça na vida em guarda; peso pesado anda mais devagar (`tempo` − 0,1·`heavy`). Árbitro no chão (`_animate_ref`): bem abaixado (crouch 0,9, tronco 50, cabeça olhando a dupla) e, no ground and pound, na finalização e no aperto, com as mãos prontas para entrar.

**Clinch.** A cabeça baixa (quem está preso no clinch tailandês, quem empurra na grade) entrava no pescoço de quem segurava e sumia atrás do peito dele. Agora o afastamento do clinch (`gap` em `_targets`) cresce o que precisa para o centro da cabeça baixa ficar meia cabeça à frente do pescoço do outro (medido pelas juntas da pose com `Rig2D.joints_for`, novo; `pivot_x` usa ele). No clinch o árbitro fica a `half + 3,2` U do meio (antes 3 U do meio, colado nas costas de um deles). Ainda há um caso feio que não mexi: quando a luta muda de lado, o árbitro atravessa por trás dos dois para chegar ao lado do centro (ele não tem profundidade).

**Ferramentas**: `fight_strip.gd` ganhou os casos `ko_costas`, `ko_cara`, `ko_desaba`, `ko_apaga`, `ko_corpo`, `ko_perna`, `ko_em_pe` (`_ko_case`); `tools/referee_sheet.gd` (folha do árbitro: guarda, aceno, ajoelhado, abraço, no chão e mãos nos joelhos; `xvfb-run -a godot --path . --script res://tools/referee_sheet.gd -- --out=/tmp/ref.png`).

**Imagens** (`imagens/1.56.0/`): `01`/`02` nocaute de cada jeito de cair, `03` nocaute e árbitro antes/depois, `04` roupa do árbitro antes/depois, `05` árbitro no chão, `06` socos por escola, `07` clinch antes (em cima) e depois (embaixo).

**Verificado** (depois de juntar a `main` 1.55.0, os passos da Action "Verificar Noite de Luta"): `check_scripts` 347 scripts, 0 erros; `fight_soak --n=60` KO 19,6%, TKO 11,9%, FIN 18,6%, DEC 48,3% (igual à 1.55.0: o motor não mudou); `world_sim --weeks=52` como empresário e presidente, saves da 1.23.1 e da 1.38.0, espaços, cenários, plano, troca de papel e liga rival sem erro; `feet_scan` 21.500 quadros, 0 ruins (também depois do clinch novo); impressão do mundo igual à referência (43b61764ecc0c0dd). Antes da junção: `fight_consistency` 144 pares idênticos; `fight_soak --n=100 --seed=7` igual à 1.52.0. Faixas olhadas: todos os `ko_*`, `ko2` (golpes depois do apagão), clinch (homem e mulher, antes e depois), `gnp`, `sangue`, socos de boxe contra wrestling, `fight_reel --seed=3`. **Não testado em celular de verdade e ninguém ouviu os sons.**

### Falta (para quem continuar)
1. Polir ground and pound, chutes e pés; o árbitro dar a volta (ou ficar onde está) em vez de atravessar os dois quando a luta muda de lado.
2. Ouvir os sons e as músicas num celular e acertar os dB (`_hit_sound`, `_breath_sound`, `AudioManager`); se algum golpe soar "bumbo", baixar o `tum` em `gera_sons_mma.py`.

### Como gerar e conferir o som
```
pip install scipy matplotlib             # numpy já vem; o OGG sai pelo ffmpeg (libvorbis)
python3 tools/gera_sons_mma.py [--so=luta|torcida|ui]   # imprime duração, pico, LUFS, centro e as 4 faixas de energia
python3 tools/gera_musica.py [--so=tema|noite|entrada|vinhetas]
godot --headless --path . --import       # gera os .import dos arquivos novos
```

## Rodada 66 de 10/12/2026 — Noite de Luta 1.58.0 (versionCode 89): retratos com luz esculpida, olhos de verdade, populações mais fiéis e bustos com anatomia

**Pedido da dona** (Marcia, 10/12): "melhorarmos muito os retratos. Temos que, com a mesma tecnologia,
conseguir ampliar muito a variação, o realismo e a aparência deles se mantendo humanos e com etnias
próximas à realidade. Sem adicionar rostos por cima e sim APRIMORANDO ao máximo a tecnologia atual.
Também melhorar os bustos." Depois: "Siga, mas deixe handoff pronto". Começado no branch
`claude/project-thread-lhakn5` sobre a 1.53.0 e terminado no `claude/project-thread-5zv32w`, sobre a
1.55.0 (PR 109): os dois commits da frente entraram por cherry-pick (conflito só neste diário).
Número dado pelo coordenador: 1.58.0/89 (1.56.0/87 é o mundo fora do octógono, rodada 65; 1.57.0/88
os sons, rodada 67). `Portraits.VERSION` 30. Só retrato: `face_shade`, `portrait_view`, `face_gen`.

**Decisões**
- Nada de foto ou rosto pronto por cima: tudo continua procedural (`PortraitView` desenha, `FaceShade`
  faz a luz por relevo, `FaceGen.features` sorteia os traços). Save não muda (os traços saem da
  semente, da etnia, da idade e do `look`); os retratos de quem já existe mudam de desenho.

**Feito**
- `FaceShade` 2,5x mais rápido (416 → 167 ms no retrato grande): malha de vértices compartilhados
  (`_shared_mesh`), a luz calculada uma vez por ponto da grade.
- Olhos esculpidos no relevo (`FaceShade._eye_relief`, com a abertura real do olho que o
  `PortraitView._eyes` guarda): órbita funda embaixo do arco, pálpebra estufada sobre o globo até a
  dobra, vinco da dobra, pálpebra encapuzada, pálpebra única, epicanto, borda de baixo e olheira.
- Luz final: principal mais alta e mais de lado (`KEY` −0,4/−0,6/0,7, `WRAP` 0,26, `CAST` 0,68,
  `AMB` 0,27, `FACE_RELIEF` 1,3), só nos homens: nas mulheres a luz alta endurecia o rosto, então
  elas ficam com a luz de antes (`KEY_FEM`, wrap 0,32, sombra 0,62, relevo 1,05). Os ganchos de teste
  `FaceShade.tune`/`tv()` saíram.
- Relevo do nariz (ponta redonda dos domos, columela, vinco em volta da asa), da boca (crista da
  borda do lábio de cima com o arco do cupido, degrau embaixo do lábio de baixo) e almofada do queixo.
- Menos traço desenhado com a luz por malha: lado do nariz, vinco da asa, ponta e contorno do lábio
  mais leves; sobrancelha de perto com o miolo mais leve e 1,5x mais fios por cima.
- Pele: fundo de sangue em todo mundo (nariz, maçãs e queixo mais quentes, menos na pele escura) e
  brilho da pele quebrado pelos poros (ruído no especular).
- Populações: `FaceGen._population_tails` no fim do `features`. Os sorteios em cadeia jogavam ~10%
  dos narizes no piso (0,22, cara de bebê) e o filtro de 0,17 a 0,36. Agora os extremos são puxados
  de leve (tanh) para a mediana de cada etnia (`ETH_NOSE_MED`, `ETH_PHIL_MED`): nariz de ±25% para
  ±12%, filtro de ±33% para ±15%; o meio não muda. Sonda: `tools/face_proportion_probe.gd`.
- Bustos: o brilho claro de contorno nos ombros caiu de 0,72 para 0,34; esternocleidomastoide mais
  marcado (0,095 → 0,14) com a garganta funda entre os dois; vinco do trapézio no pescoço; bola do
  deltoide com luz em cima e sombra embaixo; clavículas mais marcadas.
- Ferramenta `tools/portrait_eth_sheet.gd` (uma fileira por população, 22 etnias).

**Verificação.** `check_scripts` 348 scripts, 0 erros; `fight_soak` 60 lutas; `world_sim` 52 semanas como
empresário e como presidente; `identity_probe`; `world_fingerprint`; os dois saves da 1.23.1 abrem,
avançam e regravam. Folhas antes/depois (1.55.0 × 1.58.0) por população, homens e mulheres, em
`imagens/1.58.0/` dos arquivos do projeto. APK `NoiteDeLuta-1.58.0.apk` (código 89) assinado com a chave
de teste estável (SHA-256 9315de2c...), instala por cima da 1.55.0. Nada testado em celular de verdade.

**Falta (para o colega)**
1. Variação dentro de cada população: hoje vem dos eixos de `_individuality`; faltam traços médios
   próprios por população nas etnias 0 a 12 (as tabelas `ETH_*` novas só valem da 13 em diante).
2. Bustos: peitoral e serrátil nos pesos leves e secos; pescoço das mulheres.
3. `_beard_mesh` ainda custa ~150 ms no retrato grande.
4. Teste em celular de verdade (retrato pequeno das listas com a luz nova).

**Como continuar**
- Folha por população: `xvfb-run -a -s "-screen 0 3000x3000x24" godot --path . --resolution 2800x2800 --script res://tools/portrait_eth_sheet.gd -- --out=/tmp/eth.png`
  (`--eth=7,8`, `--fem`, `--bust`, `--n=6`, `--cell=180`, `--raw`, `--time`).
- Rostos grandes: `tools/portrait_hd_sheet.gd`. `FaceShade.debug = 1` desenha só a luz em cinza.

## Rodada 65 de 10/12/2026 — Noite de Luta 1.56.0 (versionCode 87): o mundo de fora do octógono (ligas rivais, dinheiro, redes, polêmicas e um mundo que envelhece como o de verdade)

**Pedido da dona** (Marcia): "Deixar andamento do mundo, outras competições, noticias, imersão, ai, geração de lutadores mais próxima da realidade e realista", depois "Dinheiro tem que ser parte mais importante do jogo também, assim como redes sociais dos atletas, polemicas", "veja outras coisas que são cruciais e importantes no mundo do MMA e ainda não estão no jogo e coloque de maneira integrada e natural" e "Siga, mas deixe handoff pronto". Feito sobre a 1.55.0 (PR 109, branch `claude/project-thread-7sabq1`), no branch `claude/project-thread-s0jsu3`. Não mexe na luta 2D, no motor, nos retratos nem nas marcas (só usa `OrgBadge`/`PromoMarks` com duas fichas novas em `mma.json › promo_marks`). Texto novo só em português. Não testado em celular de verdade.

**Como estava (medido com `gen_probe --weeks=260`, semente 2027).** Em cinco anos o mundo andava torto: idade do top 15 caía de 32,0 para 30,4 (real 32,3), a "estreia" estimada caía de 23 para 19-21 (lutava-se mais de quatro vezes por ano fora do UFC), o Brasil ia de 11,8% para 27,9% dos profissionais (a cena local da academia do jogador entrava no mundo todo) e ninguém se aposentava antes dos 34 (p10 34). Não existia nada fora do UFC além dos circuitos e das promoções de cada país, nem dinheiro do atleta, nem redes.

**Ligas rivais** (`scripts/systems/leagues.gd`, `Leagues`; estado em `w.leagues`, chave `lgs`; contrato em `Fighter.league`, chave `lg`; luta marcada pela liga com `Bout.lg`, chave `lg`).
- **VFL — Vanguard Fighting League** (Nova York, desde 2018, regras unificadas): temporada em seis categorias (`ORGS.vfl.divs`: pena, leve, meio-médio, meio-pesado, pesado e peso-galo feminino), oito por categoria; quartas nas semanas do ano 14/16/18, semis em 30/32/34 e a noite das finais na 46 (`VFL_QF`, `VFL_SF`, `VFL_F`, `woy`), cinco rounds na final e **US$ 1 milhão** para cada campeão da temporada (`Fortuna.prize`, a academia leva a comissão). Quem não pode lutar dá lugar a um reserva do elenco (`_reserve`). A chave fica em `season` (`q` classificados, `qf`/`sf`/`f` = [{a, b, bt (luta), w (vencedor)}], `ch`).
- **Zenith Championship** (Singapura, desde 2011, regras asiáticas: ringue, hidratação, juízes olham a luta inteira): uma noite a cada quatro semanas (`ZEN_EVERY`, fora do recesso), dez categorias, cinturão com defesa a cada 20 semanas ou mais (`ZEN_TITLE_GAP`, `last_t`), paga melhor quem tem fama (`offer_pay`).
- Elenco (`ensure` na primeira semana de qualquer save, `_fill` todo mês): quem o UFC dispensou, agentes livres, promessas que preferem dinheiro garantido e, na Zenith, a Ásia e as estrelas; quem está perto da porta do UFC às vezes espera. Contrato de 3 a 5 lutas com bolsa fixa (`pay`), renovação (`_renewal`: a CPU renova quem ganha, o craque às vezes "testa o mercado"), fim vira agente livre (`let_go`) e o UFC pode chamar no mês seguinte (`Promotions.month`). Quem assina com o UFC deixa a liga (`Promotions.sign_up` chama `Leagues.let_go`).
- Quem tem contrato só luta na liga: `Matchmaker.book_cpu`, `_cands`, `user_offers`, `face_reason` ("X tem contrato com a VFL"), `Promotions.month`, `dwcs_eligible`, `_cont_pair` e `Org.eligible` pulam. `Calendar.open_events` não devolve noite de liga. As noites são camada 1 com `FightEvent.kind` "vfl"/"zen"; `Promotions.identity/profile/rules_key/org_key` sabem delas (marca pela ficha "VFL"/"Zenith" em `promo_marks`).
- **Assédio** (`_poach`, mensal): lutador do jogador com nível 60+ recebe proposta (decisão "liga", remetente a liga): assinar, recusar ou, se for do UFC, **usar a proposta para pedir aumento** (o UFC cobre conforme ranking e fama: `promo.k` sobe). No presidente, a liga tenta levar uma estrela do topo e a decisão é pagar a luva ou deixar ir (`fid` -1, alvo em `a.t`; `DecisionSheet` mostra o rosto pelo `a.t`).

**Dinheiro** (`scripts/systems/fortuna.gd`, `Fortuna`; `Fighter.earn`, chave `earn` = {c carreira, y {ano: ganho}, cash, big}).
- Toda bolsa paga (`Career._pay`) entra no bolso do atleta (fora a comissão); `KEEP` 0,7 vira patrimônio; custo de vida mensal pela fama (`month`). Save antigo ganha uma estimativa pelo cartel na primeira consulta (`ensure`, sem sorteio do mundo).
- **Pontos de pay-per-view** (`ppv_bonus`): campeão (ou fama 80+) na luta principal de noite numerada do UFC leva de US$ 0,50 a 2 por compra acima de 200 mil (`ppv_buys` sai do apelo do card); fica em `b.result["ppv_<id>"]` e entra na comissão do empresário.
- **Bolsas divulgadas** (`disclose`, chamada em `Noticiario.week`): toda noite do UFC vira notícia "dinheiro" com a maior bolsa, a folha e quem saiu com menos. **Mais bem pagos** do ano na virada (`year_end`) e na lista do Combate (`Combate.lists`).
- Pesa na IA: quem está rico (US$ 2,5 mi) para mais cedo, quem está quebrado segue lutando (`Development.month`) e assina mais fácil com liga rival (`Leagues._wants`).

**Redes sociais** (`scripts/systems/social.gd`, `Social`; `Fighter.social`, chave `soc` = {m multiplicador, sp patrocínio, atrito}; feed em `w.site["feed"]`).
- Seguidores pela fama (`10^(2,4 + fama×0,04)`) vezes o jeito (falastrão, showman, baladeiro, humilde) e o país, vezes `m` (sobe com nocaute bonito, vídeo viral e polêmica; volta 6% ao mês). Estrela de fama 100 fica entre 2 e 6 milhões; a mediana dos profissionais perto de 7 mil.
- **Feed** (`week`, até 12 posts por semana): vitória (pelo método), derrota (o falastrão que perdeu na decisão reclama dos juízes), semana de luta (provocação quando há rivalidade), treino, família e publi. A provocação do `Rivalry._callouts` vira post e o provocado pode responder (`callout`), o que esquenta a rivalidade e puxa a luta no matchmaker.
- **Publis** (`publi`): 0,35 centavo por seguidor por semana a partir de 20 mil seguidores, vezes a imagem; entra no ganho do atleta todo mês. (Ainda não entra na comissão do empresário: ver Falta.)
- **Polêmicas** (`controversy`, chamada por `Vida._controversy`): post ofensivo, briga no hotel (multa, rivalidade +20), apostas em lutas (multa e suspensão de 16 a 30 semanas), ataque à bolsa da organização, balada na semana da luta, entrevista infeliz; mexem em imagem, fama, seguidores, bolso e o patrocinador rompe quando a imagem afunda (`sp`). Na equipe do jogador viram **crise** (decisão "crise", remetente "Assessoria de imprensa"): pedir desculpas, defender o atleta ou ficar em silêncio; nas apostas, aceitar a suspensão ou recorrer (advogado de US$ 20 mil, 55% de cair pela metade).

**Andamento do mundo e IA.**
- Aposentadoria (`Development.month`): quem não está no top 15 larga mais cedo com cartel negativo, derrotas seguidas e nível baixo depois dos 28; 4+ nocautes sofridos pesam; o top 15 que ainda ganha fica mais (metade da chance por idade). Quem está rico só pensa em parar depois dos 33 e fora do top 5 (+0,006 ao mês).
- Safra (`Development.month`): idade perto da estreia real (média 21,8, 18 a 29), e quem aparece depois dos 20 chega 1,4 ponto de nível mais pronto por ano (sem isso a elite empobrecia em dez anos); a cena local (só `LOCAL_SHARE` 0,4 dos que ficam no mercado) da academia do jogador só entra entre os amadores que ficam no mercado, marcados com `vida.cena`, e quem passa dos 23 sem contrato larga (15% ao mês; `Signing.cpu_signings` não leva esses para as rivais).
- **Intervalo de camp** (`Matchmaker.camp_gap`): fora do UFC as academias deixam de 11 a 17 semanas entre lutas; no UFC vale só o calendário da organização (com intervalo lá também, o top 5 perdia nível nas lutas que deixavam de acontecer e o portão de dez anos reprovava). Antes só o descanso médico separava as lutas. `Signing.FREE_PRO_SHARE` caiu para 0,12 e conta como ativo quem lutou nas últimas 78 semanas (com o camp, os livres lutam menos e passavam da régua).
- **Troca de academia** (`Signing.cpu_moves`, mensal): quem chega ao top 20 numa academia pequena vai para um grande centro; quem perde três seguidas troca de ares. Notícia "mercado".

**Telas.** Combate ganhou as abas **Redes** (o feed por semana, com rosto, @, seguidores e curtidas) e **Outras ligas** (marca, ficha, próxima noite, campeões e a temporada da VFL por categoria), e as listas "Mais bem pagos de <ano>" e "Mais seguidos nas redes". Ficha do atleta: cartão **Redes e dinheiro** (seguidores, publis, quanto ganhou, maior contrato, quebrado/feito na vida, os dois últimos posts) e, para quem é de liga rival, o cartão da liga no lugar do cartão do UFC (`CareerKit.league_card`). Notícias novas: "liga" (Outras ligas) e "dinheiro" (Dinheiro), fora do Início quando não são importantes.

**Ferramenta nova**: `tools/mundo_probe.gd -- [--weeks=104] [--seed=2027] [--role=presidente] [--feed=12]` mostra as ligas (elenco, ex-UFC, campeões, noites, histórico, temporada), os mais bem pagos com lutas no ano e publis, quebrados e ricos, os mais seguidos, o feed, a idade das aposentadorias e as trocas de academia.

**Continuação (mesmo dia, thread "Criar o mundo fora do octógono", branch `claude/project-thread-7jlxz0`).** Juntou os commits que a 1.55.0 ganhou depois (troca de papel e liga rival do presidente, `RoleSwap` e `Rival`) e a main com o PR 109. Conflitos resolvidos com as duas coisas: `w.leagues` e `w.swap`/`w.rival` no save, `Fortuna.year_end` e `RoleSwap`/`Rival.year_end` na virada, `org_key`/`identity`/`profile` sabem de "vfl"/"zen" e de "rival", e a ficha mostra o cartão da liga (VFL/Zenith) ou o da rival do presidente.
- Convivência: a VFL/Zenith não contrata quem está na rival do presidente (`Leagues._wants`) e a rival não contrata quem tem contrato de liga (`Rival._sign_outsiders`); com uma oferta da rival em aberto (`w.rival.raid`), a VFL/Zenith não faz proposta ao presidente na mesma hora. Campeão da liga do jogador que assina com a VFL/Zenith deixa o cinturão vago (`Leagues.join`, como `Rival._leave`), e a luta marcada numa noite do presidente cai por `Org.cancel`. A rival do presidente não se chama mais "Liga Vanguarda" (confundia com a Vanguard da VFL): virou "Liga Titã", sede Miami.
- **Publis na comissão** (`Career.publi_commission`): a parte do empresário nas publis dos atletas entra no caixa toda semana ("Comissão nas publis dos atletas"), no `weekly_net` e no painel de Finanças da academia.
- **Ex-campeão de liga rival chega ao UFC com festa** (`Leagues.former_champ`, em `Promotions.sign_up`): manchete importante, post de comemoração e seguidores +25%.
- **Provocação nas redes vira decisão** (`Social.callout`): quando alguém com nome (fama 30+ ou ranqueado) provoca um atleta do jogador (empresário), chega uma decisão "crise" com `a.kind` "farpa": responder à altura (rivalidade +10, seguidores), pedir a luta (rivalidade +22, que puxa a luta nas propostas pelo `Rivalry.heat` do matchmaker) ou deixar passar (imagem +2).
- O feed não repete a mesma frase em dois atletas na mesma semana (`Social._recent`, só texto).
- Capturas: `tools/mundo_shots_runner.gd` (`design_shots.gd -- --runner=mundo_shots_runner --out=DIR`), telas 80 a 85 em `/mnt/project-files/noite-de-luta/imagens/1.56.0/`.

- Juntou também o commit que a sessão original pôs depois na `s0jsu3` (43719d3e: mata-mata da VFL que não trava com luta caída, `Leagues._settle`; @ sem acento em mais línguas; `tools/v156_shots_runner.gd`). Os saves da 1.55.0 ficaram os desta branch.
- Elite: quem está no top 5 e não vem perdendo tem 0,3 da chance de aposentar por idade (o resto do top 15, 0,5). Foi o que deu folga ao nível do top 5 no portão.
- Correções achadas na contagem de toques: `Matchmaker.accept_offer` recusava a proposta de quem tinha lesão leve (até 2 semanas), que o próprio `bookable` deixa receber proposta (o lote de caminhos ficava sem poder aceitar). `Leagues.join` agora também tira as propostas em que o atleta que assinou é o adversário.

**Verificação.** `check_scripts` 352, 0 erros. `decade_gate` passou nos dois papéis (empresário: top 5 81,9 contra ~84 no ano 1, livres 109, decisão 44%, nocaute 40%; presidente: top 5 82,1, nocaute 39%, livres 115); a mesma regulagem com a safra a 1,2 ponto por ano também passou. A 1.55.0 pura, medida igual, terminava com top 5 81,6 e 1.600 lutas por ano; a 1.56.0 fica em ~1.250 a 1.300. `gen_probe --weeks=260`: top 15 com 30,0 anos (1.55.0: 30,4; real 32,3), Brasil 19,8% dos profissionais numa carreira brasileira (era 27,9%), estreia estimada ~22. Impressão digital regravada (`076b6474b4177cfa`). Saves 1.23.1, 1.38.0 e 1.55.0 abrem sem falha; `rival_test`, `swap_test`, `slots_test`, `scenario_test`, `plan_test` sem falha. `tap_count_runner`: 12 toques em 6 caminhos, 0 falhas. APK `NoiteDeLuta-1.56.0.apk` (code 87) assinado com a chave de teste (SHA-256 9315de2c), nos arquivos do projeto. Não testado em celular de verdade.

**Falta (para quem continuar).**
1. O top 15 ainda envelhece pouco (30 anos contra 32 real) e o Brasil fica em 16 a 19% numa carreira brasileira: o que segura isso é o crescimento rápido dos jovens (`Development`, `age_k`), fora desta frente.
2. O portão de dez anos fica perto da régua no nível do top 5 e no nocaute (a semente 2027 é caótica: qualquer mudança no sorteio mexe 1 a 2 pontos). Mudou o mundo? Rode os dois papéis antes de abrir PR.
3. Ideias que cabem depois: superluta de dinheiro (BMF), ranking próprio das ligas rivais.

## Rodada 64 de 10/12/2026 — Noite de Luta 1.55.0 (versionCode 86): tudo junto na main

**Objetivo** (pedido do dono): "Junte todos e continue o pr 108", "é para juntar tudo na main" e "Siga, mas deixe handoff pronto". Uma versão só com as frentes que estavam abertas, verificada e juntada na `main` pelo PR 109 (branch `claude/project-thread-7sabq1`). A continuação da luta 2D (o "Falta" da rodada 63) foi para outra frente, que parte desta main: lutas, animações, pés, chão, clinch, ground and pound, golpes, contato, sons, músicas e toques de MMA, quedas de nocaute, corpos e animações por estilo e sexo.

**Feito.** Juntadas: 1.52.0 (luta 2D: octógono, contato, chão vivo, replay, pés, sprawl e clinch; PR 108, que já trazia a 1.51.0 do PR 105 e, dentro dela, 1.44.0 a 1.50.0, PRs 98 a 104), 1.53.0 (retratos, PR 107), 1.54.0 (logos e emblemas, PR 106) e 1.39.0 (base segura, ritmo, leitura do adversário, caminhos de luta, plano de carreira, cenários, três carreiras, momentos para mostrar, troca de papel no fim de jogo e liga rival do presidente; PR 94, até o commit f376f72c de 01:54 UTC). O que a frente da 1.39.0 subir depois disso entra num PR novo contra a main. Fechando os PRs 94 e 105 a 108 com esta junção, os PRs 98 a 104 também ficam dentro da main.

**Decisões nos conflitos.**
- `FightEngine`: a 1.39.0 trouxe a leitura do adversário (`FightTells`, `tell_mods`, `_reread`), os caches (`_base` no `_at`, `_trait` no `_tr`, `_strike_table` com a parte fixa do peso de cada golpe) e o `if narrate:` antes de cada `_beat`; a linha 1.44–1.52 trouxe a IA da luta. Ficou a tabela da 1.39.0, e o que muda no lance entra no laço do `_pick_strike`: a caça ao balançado (`hunt`, marcas `SK_POWER` e `SK_MEASURE` na tabela) e a leitura do golpe repetido (`seen`, `wits`). Olho fechado no intervalo, urgência na intenção de queda (`TD_INTENT`/`TD_DIST` × `_urgency`), corrente da finalização (`chain`) e cena do fim (`_finish(..., scene)`) continuam, todos com o `_beat` só quando narra (nenhum sorteio dentro do `if narrate`; `fight_consistency` 144 pares idênticos).
- `Camp.ensure`: o foco do camp novo começa no da comissão (`auto_focus`, 1.39.0); lugar, sparring, parceiro e polimento vêm do camp anterior (1.50.0).
- Nova carreira: "Carreira livre / Cenário" (1.39.0) em cima e, no presidente, "Comandar o UFC" (1.50.0). O UFC também respeita o espaço de save escolhido (`GameManager.use_slot`).
- `Portraits`: pasta de cache fora do `user://` no Android (1.39.0) e `VERSION` 29 (acima do 28 da 1.53.0 e do 24 da 1.39.0).
- `export_presets.cfg`: 1.55.0/86 com o backup e a retenção de dados ligados da 1.39.0.

**Correções achadas na junção.**
- *Proposta no Ramadã* (a contagem de toques falhou em "Escolher um caminho de luta"): o lote de propostas oferecia noite no Ramadã para quem guarda o jejum (`Vida.blocked`) e o Aceitar respondia "não está disponível". `_offer_set`, `_make_offer`, a proposta de cinturão e o desafio aceito pulam essas semanas (`Matchmaker`).
- *Portão de dez anos* (a Action `dez-anos` reprovou): no presidente, os profissionais sem equipe iam de 108 (ano 2) a 164 (limite 162): a fatia das rivais (`CPU_SHARE`) é presa aos ativos, e os profissionais crescem com os anos. Novo `Signing.FREE_PRO_SHARE` (0,14): acima disso, as rivais contratam os melhores livres que lutaram no último ano (30% do excesso por mês, até 25). Com isso o empresário passou a reprovar no top 5 (83,8 para 80,7, limite 3 pontos): a 1.44.0 deixou a elite inicial mais velha (top 15 com 32 anos), e o sorteio de talento da 1.39.0, que valia para profissionais de até 24 anos, pegava pouca gente. Agora vale até 26 (`FighterGenerator.make`). Resultado, semente 2027: empresário top 5 de 83,8 para 81,6, livres de 93 para 137; presidente top 5 de 83,9 para 81,9, livres de 91 (ano 2: ~108) para 141. Semente 7 no empresário também passa (82,9 para 82,7).
- `tests/mundo_26sem.txt` regravado (43b61764ecc0c0dd, 747 lutas): o mundo inicial mudou com o talento até 26 anos.

**Verificação.** `check_scripts` 338, 0 erros; `fight_soak --n=60` (720 lutas: KO 19,6%, TKO 11,9%, finalização 18,6%, decisão 48,3%); `world_sim --weeks=52` como empresário e presidente sem erro; `feet_scan` 21.552 quadros, 0 ruins; `fight_consistency` 144 pares idênticos; saves da 1.23.1 (empresário e presidente) abrem; `slots_test`, `scenario_test`, `plan_test`, `swap_test` e `rival_test` sem falha; saves da 1.38.0 abrem; contagem de toques 12 em 6 caminhos, 0 falhas; impressão do mundo igual em sequência e em paralelo; `decade_gate --years=10` passou nos dois papéis (semente 2027) e no empresário com a semente 7. Não testado em celular de verdade.

**Falta (para quem continuar).**
1. Luta 2D: o "Falta" da rodada 63 (pés em movimento e com `--fem`, mão na nuca no clinch com a cabeça do outro baixa, imagens antes/depois, vinheta do replay com a marca do UFC e das séries regionais) é da frente nova de lutas.
2. O top 5 ainda cai uns 2 pontos em dez anos e afunda no meio da década (80 a 81 nos anos 4 a 7) antes de voltar: a elite inicial envelhece junta. Se o portão voltar a reprovar por pouco, olhar o ritmo de evolução dos 22 a 26 anos (`Development`) antes de mexer no sorteio de talento.
3. O caixa do empresário passa de US$ 2 milhões e o do presidente de US$ 150 milhões no ano 10 (sem desafio de dinheiro no fim de jogo, como a rodada 55 já dizia).
4. Testar num celular de verdade: o APK sai da Action `apk-noite-de-luta.yml` quando a versão muda na main (Release `noite-de-luta-v1.55.0`).

**Como continuar.** Partir da `main` (1.55.0/86). Próxima versão: 1.56.0 com `version/code` 87 ou mais (acima do maior já entregue) e `Portraits.VERSION` acima de 29 se o retrato mudar. Antes de abrir o PR, rodar os passos da Action `verificar-noite-de-luta` (lista no topo do arquivo dela) e, se mexer em mundo, mercado, evolução ou motor, o `decade_gate` nos dois papéis (uns 7 minutos cada). Mudou o resultado do mundo de propósito? `world_fingerprint.gd -- --write`.

## Rodada 63 de 10/12/2026 — continuação da 1.52.0 (mesmo PR 108, branch `claude/project-thread-izdnr3`): pés de verdade, sprawl e clinch sem corpos fundidos

**Pedido do dono** (com 3 capturas do vídeo DEPOIS da 1.52.0): "pé muito mais mais realista e corrigir isso do clinch". Nas capturas: (1) e (2) uma queda que não entra, perto da grade: quem entrou e quem defendeu esticam os dois braços retos para a frente no ar, sem pegar em nada, e os corpos se atravessam; (3) clinch com a cabeça e o tronco de um enfiados no outro. Os pés pareciam sapatilhas/blocos. Depois pediu: "deixe handoff pro colega conseguir continuar". Versão continua 1.52.0/83 (o CI do branch gera o APK de novo a cada push, `.github/workflows/apk-noite-de-luta-1.52.0.yml`). Motor não mudou (`fight_consistency` não precisa rodar de novo). Não testado em celular de verdade.

**Queda que não entra** (`FightStage2D._takedown` → `_sprawl` e `_throw_stuffed`, tabelas `SPRAWL_A`, `SPRAWL_D`, `SPRAWL_FENCE_A`, `SPRAWL_FENCE_D`, `THROW_FAIL_A`, `THROW_FAIL_D`). Antes, para double/single que falhava, o código só misturava ângulos fixos (`na_s` 70-100 com o cotovelo quase reto) e os braços apontavam para a frente com o tronco deitado: o "super-homem" das capturas. Agora: quem entra faz a entrada do double (joelho da frente na lona), as mãos fecham no quadril/coxas do outro por IK (`_ik`, alvo `hip`) e ele acaba de joelhos, de cabeça baixa; quem defende joga as pernas para trás (sprawl), o peito por cima das costas, o braço de cá abraçando a cintura (`belly`) e o outro nas costas (`back`). Com as costas na grade (`fence`: `st.cage` e `_cage_side` do lado de quem defende) não há sprawl: ele fica em pé com o quadril na tela, uma mão na nuca e o braço por cima, e quem entrou segue empurrando com as mãos atrás dos joelhos. Camadas de desenho pelo `_hold_draw` ([d,1],[a,1],[d,3],[a,3]): os corpos e por cima o braço de cá de cada um. Arremesso que falha: pegada de nuca e cotovelo, giro curto, o outro senta o quadril para trás e empurra; o giro se desfaz. O calço (`reap`) já tinha cena própria e não mudou.

**Clinch** (`FightStage2D._base`, bloco `pos == "clinch"`). Antes: `gap` 2,05 com os dois inclinados 30 graus, então os ombros passavam um do outro e as cabeças se sobrepunham inteiras. Agora `gap` 3,05 (clinch tailandês 2,85), tronco 22 graus: quadris afastados e peitos encostados, um "A" visto de lado. As cabeças ficam desencontradas: uma baixa (testa no peito/queixo do outro, tronco mais deitado) e a outra alta olhando por cima do ombro; no meio do octógono elas trocam de lugar devagar (`low`, `sin(_time * 0.32)`), na grade quem empurra fica com a cabeça baixa. Joelhada e cotovelada no clinch continuam chegando (conferido em `fight_strip --case=clinch` e `--case=grade`).

**Pés** (`Rig2D._leg`, `FOOT_TAB`, `FOOT_ARCH`, `FOOT_T`, `_cut_shin`, `_foot_detail`, `_foot_at`, `_arch_k`). Três coisas faziam o "pé de bloco": (a) a canela descia como um tubo até a sola e o fim dela ficava como um retângulo por cima do pé; agora `_cut_shin` corta a tira da perna logo abaixo do osso do tornozelo e esmaece a pele nos últimos 0,14 do pé (o alfa da fileira passa a valer também no caminho com textura de pele, `tint.a = _cl[i].a` em `_emit`); (b) o pé tinha um sombreado liso próprio, de outro material; agora usa a mesma textura de pele da perna na altura do tornozelo (`_emit(side + "p", dim, 0, 1, 0, 5.0)`, fileiras com `t = FOOT_T` e a normal virada para a sola, porque na textura o lado claro é o de trás); (c) perfil novo: calcanhar redondo e mais baixo (vinco do tendão de Aquiles), arco, bola do pé, vinco por baixo dos dedos e a ponta grossa do dedão. Detalhes em `_foot_detail`: o pé de cá mostra o lado de fora (osso do tornozelo baixo, dedos menores em degrau com o vão escuro e a junta clara), o de lá o lado de dentro (arco levantado com sombra, dedão inteiro com a unha); sola na sombra (na pele escura só a beirada mais clara no calcanhar e na bola do pé), luz larga no peito do pé (saiu a faixa clara que parecia tira de sandália). Calçado do árbitro e tênis da ring girl continuam no caminho antigo.

**Ferramentas**: `tools/feet_closeup.gd` (pés de perto, `--sel=N --u=380`, recorte a parte de baixo); `fight_body_sheet.gd --feet`; caso novo `fight_strip --case=sprawl` (double e single que falham no meio, clinch na grade, double que falha na grade dos dois lados e arremesso que falha).

**Verificação até aqui.** `check_scripts` 297, 0 erros; `feet_scan` 21.552 quadros, 0 ruins; faixas `fight_strip --case=sprawl|clinch|grade` e `feet_closeup` olhadas. Não testado em celular de verdade.

**Falta (para quem continuar)**:
1. Conferir os pés no tamanho do jogo e em movimento (`fight_reel.gd --seed=3`, o mesmo do vídeo DEPOIS), também com `--fem`, e o pé de trás na ponta (`bent`, calcanhar no ar: em `feet_closeup --sel=2` o recorte ficou ruim de ver). Ajustar se o pé de lá (arco) parecer flutuar.
2. Clinch: quando a cabeça do outro está baixa, a mão na nuca (`_holds`, `nape` com dx 0,1) às vezes passa reta por cima da cabeça dele; testar dx -0,05.
3. Fazer as imagens antes/depois (sprawl, clinch, pés) e um vídeo curto com `fight_reel` para o dono, em `imagens/1.52.0/` (PNG quantizado, como as outras) e em `/mnt/project-files/luta-1.52/`.
4. **Prometido ao dono**: imagens da vinheta do replay com a marca da organização, inclusive o UFC (`fight_strip --case=ko --org=ufc`, e uma organização com selo desenhado). A vinheta (`_draw_wipe`) usa `OrgMarks.aspect(_mark_w)` com `_mark_w` vindo de `OrgMarks.logo(ident, true)` e `OrgEmblems.draw(_ci, _org_key, mid, _U * 0.75, _org, _org2, Color.WHITE)`. Resposta da thread de logos (PR 106): essas assinaturas não mudam (`OrgMarks.logo`, `OrgMarks.aspect`, `OrgMarks.draw_centered(ci, tex, center, h, tint)`, `OrgEmblems.draw(ci, key, c, r, c1, c2, mono)`; o emblema ocupa 2,4r x 2r). Mas `OrgEmblems.draw` só desenha as chaves de `OrgEmblems.KEYS` (os seis circuitos, dwcs e lgc): para série regional (`"reg"`) use `OrgEmblems.series_texture(ident, px)` (a ficha da marca vem em `ident["mark"]`) e para a liga do presidente (`"org"`) `OrgEmblems.mark_texture(sigla, frame, c1, c2, px, true)`, desenhando a textura num retângulo 1,2:1. Hoje, nesses dois casos, a vinheta cai no texto do logo; vale trocar quando o PR 106 entrar.
5. Depois do push o CI gera o APK de novo; o PR 108 fica aberto até o dono juntar (base `claude/project-thread-43none`, PR 105).

## Rodada 62 de 10/12/2026 — Noite de Luta 1.52.0 (versionCode 83): octógono em perspectiva, contato que aparece, chão vivo e replay de TV

**Pedido do dono**: "Melhorar bastante as lutas, animações, contato dos golpes, variedade, uso e realismo dos golpes, andamento das lutas, replay e o gráfico do octogono e dos bonecos 2d" e depois "Tudo que eu pedi deve melhorar muito o que já tem no jogo". Feito sobre a 1.51.0 (PR 105, branch `claude/project-thread-43none`). Número 1.52.0/83 dado pelo coordenador (os retratos ficaram com a 1.53.0 e os logos com a 1.54.0). Não mexe em retrato, `HairShape`, `FaceGen` nem em `scripts/ui/brand` (só chama `OrgMarks`/`OrgEmblems`). Não testado em celular de verdade.

**Octógono** (`FightStage2D`, `_draw_arena` e vizinhos). O fundo plano virou um octógono em perspectiva de verdade: câmera a `CAM_D` 34 U do plano dos lutadores, olho a `EYE_H` 6,4 U, `_proj(x, y, z)` (z = 0 é a linha da luta). Lona com degradê, faixas branca/da organização/escura em volta, marcas, poça de luz, a marca licenciada ou o selo (`_draw_mat_seal`, achatado pela perspectiva), cantos vermelho e azul e os logos de frente (`_canvas_front_logos`). Grade do fundo em painéis com tela de diamante (duas passadas, para não sumir no desfoque), saia com anúncios (`_skirt_ads`), faixa da organização e trilho de cima; postes acolchoados com a ponta vermelha ou azul no canto de cada um (`_draw_post`). Ringue continua com `_draw_ring_back`. Torcida e desfoque (DOF) seguem a altura nova da grade; névoa mais leve e luz quente no pé da grade.

**Andamento** (`FightEngine`; `fight_consistency` continua com 144 pares idênticos). Medido com a ferramenta nova `tools/fight_pace_probe.gd`: o chão caiu de ~60% para 36% do tempo (em pé 52%, clinch 12%). `POOL` com mais jab (o golpe mais usado: 22% dos golpes), chute baixo e na panturrilha (pernas 15%), gancho só de meia e curta distância; `FOLLOW` com jab-jab e direto-chute baixo; jab no corpo. No chão: `p_top` 0,6→0,56, `_get_up` 0,22→0,33, árbitro levanta antes (`_watch_ground` 35+18 → 30+14 s) e a **embaralhada** (fim de `_tick_ground`): a cada trecho a posição pode se perder e os dois voltam em pé (mais na guarda e na meia, perto da grade e com o de baixo inteiro; menos contra quem cavalga). Para a divisão de resultados não fugir do MMA real: apagão um pouco mais raro (`_head_hit`, 0,45→0,38) e pegada da finalização um pouco mais fácil (`_sub_attempt`, 0,17→0,23). `fight_soak --n=100 --seed=7`: KO 21,9%, TKO 10,6%, finalização 17,4%, decisão 47,8%, empate 2,2% (mulheres com mais decisão: 49 a 65%).

**Distância** (`_base`, `_tick_engage`, `_footwork_offset`, `GAP`/`HIT_GAP`). Solto, os dois medem a distância de longe (`GAP` 6,5/5,5/4,1) com passos para a frente e para trás, cada um no seu tempo (`_footwork_offset`, mais solto no caratê e no taekwondo, quase parado no sumô). Quando vem golpe (ou finta), `_eng` sobe e quem ataca entra até a distância daquele golpe (`_hit_gap`: mãos 4,05, direto e cruzado de trás +0,42, chute 4,75, chute baixo 4,35, cotovelo e joelho 3,05; soco no corpo um pouco mais longe); depois os dois saem. `tools/contact_probe.gd` mede quanto o braço ou a perna está esticado no contato (o direto chegava dobrado, a 83%; agora 92%).

**Contato dos golpes** (`_impact`, `_draw_hit`, `_draw_block`). No ponto onde a luva, a canela, o joelho ou o cotovelo chegou: clarão curto, raios para o lado da força, anel de pressão e névoa de suor, tudo crescendo com o estrago (jab é um estalo, bomba é um clarão). Cabeça estala com raios finos; corpo é pancada surda (anel achatado, ondas na pele); canela na coxa estala de cima a baixo. Golpe que para na guarda ou na canela solta uma faísca fria no braço ou na perna de quem defendeu (e o chute bloqueado trava um instante, `_hitstop` 0,04). Soco na linha da cintura troca de nível (`_moves_for` com `z`: joelhos dobram, ombro desce); quem apanha no corpo dobra jogando o quadril para trás, sem afundar a cabeça no peito do outro. Tudo some com "Reduzir movimento".

**Bonecos e animação**. Guarda de MMA, boxe, kickboxing e holandês mais em pé, com a base na largura dos ombros (`Rig2D.GUARDS`). Chão vivo (`_ground_work`): a cada 1,5 a 2,6 s cada um faz uma coisa do jogo de chão (por cima: postura com a mão armada, pressão com a cabeça no peito, troca de quadril, briga de pulso; por baixo: enquadra, foge com o quadril, sobe a guarda, tira a cabeça da linha), mais lento quando cansa. Clinch vivo (`_life`): briga pelo underhook e cabeça empurrando. A finta não escreve mais FINTA/BOA LEITURA na tela.

**Replay** (`_start_replay`, `_play_replay`, `_apply_frame`, `_draw_wipe`). Cada tomada é [de, até, velocidade, instante do golpe, ângulo invertido]. A câmera lenta fica entre dois quadros gravados (poses, pés e efeitos interpolados): não sai mais aos pulos. Rampa: perto do golpe que derrubou (`_last_hit_at`, `_ko_hit_at`) a velocidade afunda até um terço e volta. No nocaute a segunda tomada é vista **do outro lado do octógono** (espelhada em volta do meio da dupla, com `Rig2D.swap_sides`: o braço de perto fica longe), legenda "REPLAY · DO OUTRO LADO, EM CÂMERA LENTA"; só no palco 2D (no 3D a câmera já muda). Vinheta de TV (`_wipe`, `WIPE_S` 0,55 s): faixa inclinada na cor da organização com a marca da noite cobre o corte para o replay, a troca de tomada e a volta ao vivo; o quadro espera embaixo dela (`replay["hold"]`/`"pend"`) e o corte sai quando ela cobre a tela.

**Ferramentas novas**: `tools/fight_reel.gd` (trecho de uma luta de verdade do motor no palco 2D, quadro a quadro, para virar vídeo com ffmpeg), `tools/fight_pace_probe.gd` (tempo em pé/clinch/chão, golpes por minuto, alvo e mistura dos golpes) e `tools/contact_probe.gd` (braço/perna esticados no contato). `fight_strip.gd` ganhou os casos `corpo` (socos na cintura) e `estalo` (do jab fraco à bomba).

**Verificação.** `check_scripts` 296, 0 erros; `feet_scan` 0 pés para trás; `fight_consistency` 144 pares idênticos; `fight_soak --n=100 --seed=7` (números acima); `world_sim --weeks=52` como empresário e presidente sem erro; `fight_timing_probe` 0 falhas. Imagens em `imagens/1.52.0/`. Não testado em celular de verdade.

**Falta**: o chão ainda passa um pouco do MMA de verdade (36% contra uns 20-25%); o boneco não mostra o outro lado do corpo no replay espelhado (tatuagem e cicatriz ficam do mesmo lado); reação ao golpe ainda é a mesma para todo mundo da mesma escola.
## Rodada 62 de 10/12/2026 — Noite de Luta 1.53.0 (versionCode 84): retratos mais reais (cabelo, barba, textura, variedade, proporções do rosto, pele e corpo)

**Pedido do dono**: "Melhorar MUITO os retratos com melhores cabelos, barbas, mais variedade, texturas melhores e maior fotorealismo" e "Tudo que eu pedi deve melhorar muito o que já tem no jogo". Feito sobre a 1.51.0 (rodada 61, PR 105, branch `claude/project-thread-43none`); número 1.53.0/84 dado pelo coordenador (1.52.0 é a luta, 1.54.0 os logos). Só retrato: `portrait_view`, `face_shade`, `face_gen` (cor) e as texturas de `assets/portrait`. Não mexe em luta, `Rig2D` nem `HairShape`. `Portraits.VERSION` 28.

**Texturas** (`tools/portrait_textures/gen.py`, novo). Todas as texturas de `assets/portrait` agora saem de um gerador de fios em numpy (fio a fio, com curvatura, onda, hélice, afinamento e sobreposição), em vez dos ruídos de antes: liso, ondulado, cacheado, crespo, máquina (`hair_buzz`), frizz (`hair_fuzz`), afro, comprido, cachos de mola, três tipos de barba (curta, comprida, crespa) em duas variações, barba por fazer e poros. Duas novas: `hair_sheen` e `hair_sheen_coil` (faixa de brilho de fio). Formato LA de sempre (cinza = tom com média 0,5, alfa = cobertura).

**Barba** (`_beard_dens`, `_beard_mesh`, `_beard_px`, `_beard_strands`):
- Linha da bochecha só sobe para a costeleta perto da orelha (a barba cheia subia até os olhos, como balaclava) e a densidade cresce da maçã até a mandíbula, como barba de verdade.
- Bigode cheio até a borda de cima, com o sulco do filtro no meio (antes ficava uma faixa clara em cima).
- Fora do contorno: distância com cantos redondos e um queixo redondo de piso (`_chin_round_out`), também abaixo de queixos finos, onde o `_th` dizia "dentro". Isso tirou o bloco quadrado de barba pendurado sob o queixo e a meia-lua clara embaixo dele. Barba no pescoço em "U" macio da largura do pescoço; barba comprida em U/V da mandíbula à ponta.
- Fios: mais fios e mais finos, fios soltos passando da silhueta, barba escura com fios claros de luz, grisalho sal e pimenta (fios brancos e naturais misturados, não um cinza chapado), e a borda de fora escurece um pouco embaixo (sombra de volume).
- Véu da barba por cima da luz (`_layer_front`) por vértice: forte só fora do rosto.

**Cabelo** (`_cap_alpha`, `_hairline_wisps`, `_front_piece`):
- Degradês de verdade: `_fade_k` dá o perfil de cada tipo (`fd` 1 a 5 e `sp` 4) e `_fade_follicles` desenha os pontinhos de raiz na parte raspada.
- `_hair_sheen`: faixa de brilho de fio que acompanha a cabeça (mais forte em cabelo escuro e com gel; no grisalho clareia em branco).
- Entradas e linha do cabelo com rampa mais longa nas têmporas; fios da linha refeitos (subindo do couro, franja caindo, crespo em pontinhos).
- Topete sem o degrau ("prateleira") onde a mecha dobrava sobre a calota; franja em três fileiras de tufos.
- Crespo e cacheado bagunçado (`sp` 5) se desfazem em frizz, não em espinhos; cacheado longo com cachos só dentro do cabelo (antes argolas claras soltas pelo pescoço).
- Grisalho nas têmporas puxa para #CFCCC6.

**Pele e luz** (`_skin_flat`, `FaceShade`): tom menos rosado, luz de cima que mantém o matiz da pele (antes desbotava para cinza), barba escura com luz mais neutra.

**Variedade** (`FaceGen.features` e `_regional`): sorteio próprio (`hash([semente, 1530])`, não mexe nos outros sorteios) dá a cada pessoa um tom contínuo de cabelo (mais claro ou escuro, mais quente ou frio) e de barba; castanhos claros às vezes têm barba arruivada. Não vale para cabelo tingido.

**Rosto e corpo** (segundo pedido: "melhorar o corpinho e a formação dos rostos", "olhos mais realistas, nariz, boca, maxilar, testa", "tamanho do olho, nariz e boca mais harmônico e próximo de humanos", "de homens e mulheres", "cores de pele mais realistas"). Medido contra medidas antropométricas de adultos (Farkas), em meias larguras das maçãs:
- Proporção do rosto (`PortraitView.face_aspect`, também no `BodyView`): da pupila ao queixo dava 1,33 nos homens e 1,48 nelas (real: ~1,64 e ~1,57); agora largura × altura [0,94; 1,05] neles e [0,98; 1,02] nelas. O gerador não muda (luta, identidades e saves iguais); o pescoço guarda a largura de antes.
- Olho (`_EW`): meia largura × 0,94 (homens) e × 0,92 (mulheres), centro × 1,06 neles; a altura acompanha. Nariz: base em 1,22 × a distância do olho (era 0,31 do caminho pupila→queixo, real ~0,4), asas `_NW = nose_w × 1,23 + 0,025` (era ~0,15, real ~0,25), dorso × 1,12. Boca × 1,1. Lábio com espessura entre ~5 e 10 mm em cima e ~8 e 14 mm embaixo, também na luz (`FaceShade._ul/_ll`), e curva do lábio de baixo limitada (saía um "V" rosa até o queixo).
- Contorno (`_hw`): da maçã ao ângulo da mandíbula numa curva que afina aos poucos (o smoothstep fechava no meio da bochecha: rosto de lâmpada), mandíbulas extremas puxadas para a média sem trocar a ordem, queixo um pouco mais largo.
- Olhos: linha dos cílios que afina no canto de dentro e franja de cílios finos nos homens (eram duas linhas pretas grossas, cara de delineador), mais fina nelas sem maquiagem forte, cantos do branco rosados, reflexo menor com halo.
- Nariz: narina em gota deitada com fundo escuro, asa com luz em cima da dobra, sem o anel escuro embaixo da ponta. Boca: cor mais quente (era lilás), borda de cima macia.
- Pele (`FaceGen.SKIN_COLORS`): paleta menos alaranjada nos médios e menos saturada nos escuros; cada pessoa ganha matiz e saturação próprios (sorteio `hash([semente, "tom-153"])`).
- Corpo: pescoço sem a borda clara de vidro, esternocleidomastoide mais visível, deltoide e peitoral com mais volume nos secos.

**Ferramenta**: `tools/portrait_hd_sheet.gd` monta retratos como o cache maior (220 lógicos em 512 com a revelação de foto), por país (`--nations`) ou por corte e barba (`--looks=hs:bd`), com `--fem`, `--age`, `--eth`, `--logical` (miniaturas) e `--raw`.

**Verificação.** `check_scripts` 294, 0 erros; `identity_probe` 1000 únicas, falhas 0; `world_sim` 52 semanas; `fight_soak --n=100 --seed=7` (KO 19,9%, TKO 8,0%, finalização 22,8%, decisão 48,1%). Comparações antes/depois em `imagens/1.53.0/` (lutadores, barbas, crespos, grisalhos, mulheres, rosto de perto de homem e de mulher, pele escura), miniaturas em 64 e corpo inteiro (`body_sheet`) conferidos. Não testado em celular de verdade.

**Falta**: barba cheia preta ainda fica meio chapada sob luz forte; o boneco da luta 2D continua com o cabelo do jeito dele (só as medidas batem, 1.48.0).
## Rodada 62 de 09/12/2026 — Noite de Luta 1.54.0 (versionCode 85): logos refeitos, emblema novo do jogo, marcas de todas as organizações do mundo e UFC mais realista

**Pedido do dono**: "Melhorar logos das academias, fazer um novo logo pro jogo e melhorar outras organizações e campeonatos do jogo para ter um alto nivel de detalhe também" e "Tudo que eu pedi deve melhorar muito o que já tem no jogo". Feito sobre a 1.51.0 (PR 105). Número 1.54.0/85 dado pelo coordenador (1.52.0 é a da luta, 1.53.0 a dos retratos). Não mexe em `fight_stage_2d`, `rig2d`, `portrait*` nem `face_*`.

**Academias** (`GymLogo` + `GymLogoArt`, arquivo novo `scripts/ui/brand/gym_logo_art.gd`). Os 16 símbolos foram redesenhados em curvas (antes eram polígonos retos): lobo com tufos e testa franzida, leão com juba em chamas, águia de perfil com bico de gancho, naja com o capuz e as presas, touro com argola, urso, tubarão de boca aberta, escorpião, onça com rosetas, luva de MMA com dedos e velcro, elmo grego com crista, kabuto com kuwagata, coroa com pérolas, raio com faíscas, montanha com sol e pinheiros, fênix. Cada um com base, meio-tom, sombra, sombra funda, luz, olho com pupila e brilho e pelo/pena em traço (camada `[tom, caminho, largura]`). Por cima: sombra no chão, contorno grosso, filete claro por dentro do contorno e brilho de vidro preso à silhueta. **Quatro símbolos novos** no fim da lista (o save guarda o índice): dragão, buldogue, espadas cruzadas com escudo e tigre (com listras); `ICON_WORDS` manda "Tigre", "Dragão", "Bulldog", "Gladius/Cimitarra" para eles. Paleta nova com `mid`, `deep`, `white` e `gold`; bicho preto vira grafite para a luz aparecer. **Molduras**: todas com aro de metal com filete de luz, raios de luz no campo, rebites (hexágono, octógono, brasão), costura no selo, aro serrilhado na mascote, alambrado em losango no octógono, estrelas no chefe do brasão; **moldura nova "Asas"** (escudo redondo com asas de metal e faixa). `tools/logo_sheet.gd` mostra os 20 × 7.

**Emblema do jogo** (`GameEmblem`, `scripts/ui/brand/game_emblem.gd`): o octógono com os cantos vermelho e azul acolchoados e costurados, aro de aço com oito parafusos, a lona de noite com estrelas, fachos de luz, alambrado e a luz dos dois cantos, a lua dourada com crateras e luz na borda e, na frente, o punho com a luva vermelha (o mesmo desenho do símbolo das academias). `tools/gera_emblema.gd` grava `emblema.png`, `abertura.png`, `icone.png`, `icone_192.png` e os três do ícone adaptável (o de uma cor tem folga transparente em volta do punho). `tools/gera_marca.py` agora só faz o facho e as peças da loja, lendo o `emblema.png` pronto. O nome "NOITE DE LUTA" continua escrito ao vivo pela `BrandLogo`.

**Organizações e campeonatos** (`OrgEmblems`, reescrito). Primeiro saíram em estilo de brasão ilustrado; o dono pediu "emblemas das organizações mais próximos de como são emblemas na vida real", então viraram **marcas de liga de verdade**: sigla forte, cores chapadas, filete de contorno, cortes inclinados e um símbolo simples, sem mascote nem brilho. As letras são desenhadas dentro do próprio SVG com o contorno da Saira (`_glyph` lê `TextServer.font_get_glyph_contours`, `_contour_d` converte as curvas quadráticas, `_letters` encaixa a sigla numa caixa com peso, largura, inclinação e espaço), então a textura sai completa em qualquer lugar (crachá, cartaz, palco, placa do cinturão, versão de uma cor). A assinatura de `draw` não mudou (o palco, o cartaz e o crachá não mudaram de código).
- Imperium "IFC": escudo azul com filete dourado, coroa chapada, filete com losango.
- Condor "CFC": condor geométrico de asas abertas (primárias, faixa branca, gola) sobre a placa inclinada verde com filete amarelo.
- Frontier "FFC": placa inclinada azul com filete branco, estrela vermelha saindo pelo canto, risco vermelho.
- Savanna "SFC": sol de raios e a acácia atrás da placa de cantos cortados.
- Lotus "LFC": círculo carmim, lótus em pétalas chapadas, letras finas e espaçadas.
- Southern Cross "SXFC": a sigla no meio das estrelas do Cruzeiro do Sul, com a onda.
- Contender Series: placa preta de cantos cortados, estrela, "CONTENDER / SERIES".
- **Novo: Liga Global de Combate** "LGC" (o topo com "Nome real do UFC" desligado): octógono preto com filete vermelho e o meridiano.
- `mono` guarda o desenho pela claridade (lona e marca d'água).

**Marca de liga** (`OrgEmblems.mark_svg`/`mark_texture`): a sigla numa forma (octógono, escudo, faixa, círculo, losango, hexágono) com um detalhe (estrela, lua, arco, sol, riscos, grade).
- **Séries regionais** (`OrgBadge`, chave `reg`; `series_texture`): a forma vem de `ident.shape`, o detalhe do nome (`SERIES_ACCENT`: Fight Night → lua, Arena → arco, Cage → grade, Noite de Gala → estrela...).
- **Organização inventada do presidente** (o pendente da 1.50): `GymLogo.ORG_STYLES` (`liga_octogono`, `liga_escudo`, `liga_faixa`, `liga_circulo`) e `styles_for(t)`; com `Team.kind == "organizacao"` o `logo_style` escolhe entre elas (save antigo cai numa pelo resto da divisão). A criação e o editor de logo mostram as marcas de liga e escondem os símbolos de academia para o presidente. `TeamBadge._draw_league` desenha a marca com a sigla da organização.

**Cinturões**: fora do UFC licenciado, o campeão leva gravada na placa do cinturão a marca da LGC ou da liga do presidente (`OrgEmblems.belt_logo`, em `FightKit.portrait`); na tela de cinturões, cada cinturão continental tem o emblema do circuito ao lado (`Promotions.circuit_ident`).

**Promoções do mundo** (pedido seguinte: "E as organizações do mundo do jogo"). As 39 promoções nacionais (Amazônia Fight, Arena Nordeste de Lutas, Kingdom Cage, Bars FC, Tenka Fighting, Jaula Azteca...) ganharam marca própria no mesmo estilo de liga real, em `PromoMarks` (arquivo novo `scripts/ui/brand/promo_marks.gd`). A ficha de cada uma fica em `mma.json › promo_marks` (`s` sigla ou palavra, `sub`, `f` forma, `m` símbolo, `c1`/`c2`/`c3`, `ink`, `mc`). Formas: placa inclinada com o símbolo por cima, escudo, selo redondo com o nome e "cidade · fundação" escritos em volta (`_ring_text`, glifo a glifo no arco), octógono, hexágono, losango e palavra solta com contorno escuro. 43 símbolos chapados numa caixa 100 × 100 (`_motif`), cada um ligado ao nome: folhas (Amazônia), chapéu de cangaceiro (Nordeste), prédios (Paulista), cuia (Pampa), coroa (Kingdom), colmeia (Northern, Manchester), trevo (Celtic), asa de hussardo (Wojowników), garras (Bars), montanhas (Kavkaz), bigorna (Ural), catedral (Köln), sol com pincelada (Tenka), muralha, pagode, pirâmide asteca, bússola, pinheiros, eucalipto, shanyrak (Steppe), carneiro do velo (Colchis), sabres (Kozak), sol inca, delta, machados, falcão, tigre, boleadeira e outros. As séries de nome genérico ("Curitiba Fight Night", "Arena Recife", "Desafio Lima", "Porto Combat", "Cage Series Tampa", "Noite de Gala Lisboa") pegam forma e símbolo do pedaço fixo do nome (`Promotions.SERIES_LOOK`: lua, coliseu, cinturão, raio, grade, louros) e a cor sorteada pelo nome. `Promotions.series_mark` monta a ficha; `identity` leva `mark` e as cores da marca (o palco e o cartaz pegam as cores). `OrgEmblems.series_texture` desenha pela `PromoMarks`. Na ficha do lutador, cada luta do histórico mostra a marca da organização antes do nome do evento (`Promotions.ident_of_name`, que reconhece UFC/LGC, liga do presidente, Contender, circuitos e séries). `tools/promo_sheet.gd` (+ runner, `--dark`) mostra as 45.

**UFC mais realista** (pedido no chat do projeto: "Deixar UFC mais realista"; leitura escolhida: o que aparece do UFC na tela). O calendário, as categorias, os bônus, o Contender e os 5 rounds já seguiam o UFC; faltavam:
- **Peso por peso**: `Rankings.p4p(w, sexo)` (15 melhores entre campeões e top 5 de cada categoria, só quem tem contrato com o elenco montado; rating público + cinturão + defesas + títulos; cache por semana). Aba "Peso por peso" antes das categorias nos Rankings, como no site do UFC, e "#3 peso por peso" na linha de ranking da ficha do atleta (`Rankings.p4p_rank`).
- **Casa da noite**: `Promotions.venue` põe "UFC APEX" nas Fight Nights de Las Vegas e "Madison Square Garden" na data fixa de Nova York, no cartaz e no subtítulo da noite.

**Ferramentas**: `tools/org_sheet.gd` (+ `org_sheet_runner.gd`, carregado depois do primeiro quadro por causa dos autoloads) mostra os emblemas, a versão de uma cor, séries regionais e as marcas de liga; `tools/promo_sheet.gd` as marcas das promoções; `tools/v154_shots_runner.gd` e `v154b_shots_runner.gd` (noites regionais, histórico da ficha, peso por peso, UFC APEX) gravam as telas. A `OrgEmblems` carrega a `BrandLogo` na hora (`load`) para as sondas sem tela (`world_sim`) não puxarem o `UIKit`.

**Verificação.** `check_scripts` 302, 0 erros; `world_sim` 26 semanas como empresário e como presidente e 8 como UFC sem erro (e de novo 26 como empresário e 12 como presidente depois das promoções e do peso por peso); `fight_soak --n=100 --seed=7` sem erro (KO 19,9%, TKO 8,0%, finalização 22,8%, decisão 48,1%); capturas `v154_shots_runner` e `v154b_shots_runner` em 390x844. Imagens em `imagens/1.54.0/` (05 são as marcas das promoções, 06 as telas novas). Não testado em celular de verdade.

**Falta**: o palco da luta ainda desenha as séries regionais com forma e sigla (o crachá, os cartazes e o histórico já usam a marca); testar o custo de rasterizar SVG nos celulares simples (há cache por tamanho); outras casas reais do UFC (só UFC APEX e Madison Square Garden têm nome).

## Rodada 61 de 09/12/2026 — Noite de Luta 1.51.0 (versionCode 82): APK definitivo com tudo junto

**Pedido do dono**: "Mande o apk definitivo do Noite de Luta". Junta numa versão só as três frentes feitas sobre a 1.47.0 (PR 98): 1.48.0 cabelos, barbas e texturas (PR 103), 1.49.0 luta mais viva (PR 104) e 1.50.0 logos, academia, camp e presidente do UFC (PR 102). Os três branches não se tocavam no código; só versão e HANDOFF entraram em conflito. `Portraits.VERSION` 27 (o da 1.48.0). As três rodadas 60 abaixo descrevem cada parte. Não testado em celular de verdade.

## Rodada 60 de 09/12/2026 — Noite de Luta 1.50.0 (versionCode 81): logos desenhados, academia maior, camp de verdade e o presidente do UFC

**Pedido da dona**: "Better camp, better gym system, more improvements to the gym, option to play as ufc in promoter mode, better gym names and logos (really better logos)". Parte da 1.47.0 (PR 98); 1.48.0 (cabelos) e 1.49.0 (luta 2D) são de outras frentes, por isso 1.50.0/81. Não mexe em `fight_engine`, `fight_stage_2d`, `rig2d`, `face_gen`, `portrait_view` nem `face_shade`.

**Logos** (`scripts/ui/brand/gym_logo.gd`, classe `GymLogo`). 16 símbolos desenhados em camadas com contorno grosso, sombra e luz, como logo de equipe de esporte (lobo, leão, águia, cobra, touro, urso, tubarão, escorpião, onça, luva, elmo, samurai, coroa, raio, montanha, fênix), em 6 molduras (selo redondo com o nome em arco, brasão com faixa, mascote com faixa, hexágono, octógono com a grade, monograma). O desenho é um SVG montado no código e rasterizado pelo Godot (`Image.load_svg_from_string`), com cache por cor/símbolo/moldura/tamanho; as letras (nome em arco, na faixa, sigla) o `TeamBadge` escreve por cima com a Saira. Abaixo de 30 px fica a moldura com a sigla; até 72 px, moldura e símbolo. O símbolo sai do nome (`GymLogo.ICON_WORDS`: "Matilha" vira lobo, "Steel City" vira luva) ou da escolha (`Team.logo_icon`); a moldura de `Team.logo_style` (save `logo: [ícone, moldura]`; save antigo usa o formato do escudo). A criação da carreira troca "Formato/Desenho" por "Moldura/Símbolo"; a Academia ganhou "Refazer o logo" (`gym_logo_screen.gd`, a primeira mudança de graça, depois US$ 5 mil) e o logo aparece pendurado na fachada da maquete. O UFC do presidente usa a marca oficial branca no quadrado vermelho (reduzida à mão: as mipmaps da importação viravam um retângulo branco em tamanho pequeno). Folhas: `tools/logo_sheet.gd` (headless) e `tools/badge_sheet.gd` (xvfb).

**Nomes**: `mma.json › real_gym_words` e `IdentityGen.looks_real` barram nomes que lembram equipes reais (tiraram-se Kings, Alpha, Sokol, Vityaz das listas). Moldes e palavras novas no Brasil, EUA e Inglaterra, puxadas para bichos e coisas que viram símbolo.

**Academia** (`Facilities`). Três partes novas: Sala de vídeo (camp de estudo do adversário rende +12% por nível, `video_k`), Nutrição (corte de peso mais leve e recuperação) e Estúdio de mídia (patrocínios da casa e dos atletas +8% por nível, `media_k`, e mais procura de alunos). Total 24 (`MAX_TOTAL`), portes redistribuídos. **Especialidade da casa** (`Team.spec`, `Facilities.SPECS`): MMA completo, trocação, wrestling, jiu-jítsu ou preparo físico mexem no rendimento do treino por área (`spec_k` dentro de `train_k`) e na procura de alunos; a primeira escolha é de graça, trocar custa US$ 15 mil e rende metade por 4 semanas (`facilities["_spec_left"]`). Mensalidade do atleta ajustada à escala nova.

**Camp** (`Camp`). Cinco campos de fora com nome inventado e forte próprio (`PLACES`): Desert Peak Performance (Las Vegas, técnicos 86), Serra Alta Camp (altitude, fôlego), Baan Sila Muay Thai (chute e clinch), Kaspiy Wrestling (quedas) e Casa do Tatame (jiu-jítsu). O que cada um ensina entra na noite pelo tempo passado lá (`c["at"]`). Save antigo com "fora" vira o centro de Las Vegas. Parceiro da casa (`c["partner"]`, de graça, +5% a +18% de forma quando luta parecido com o adversário, pequeno risco de lesão dele). Fases (base, específico, polimento) com barra na tela e polimento automático nas duas últimas semanas (`c["taper"]`, guarda e devolve a intensidade). Diário do camp (`c["log"]`). O técnico indica o campo pelo foco e pelo adversário (`suggest_place`), e o assistente usa a mesma indicação.

**Presidente do UFC** (`Team.is_ufc`, `GameWorld.plays_ufc`). Na criação do presidente: "Comandar o UFC" ou "Criar uma organização". O UFC começa em Las Vegas, arena UFC APEX, prestígio 82 e caixa de US$ 25, 50 ou 100 mi (`Org.UFC_FUNDS`); as noites seguem a numeração de verdade (UFC 340, UFC Fight Night 262), a linhagem não é renomeada e a identidade da noite é a do UFC (`Promotions.org_key` devolve "ufc"). Com "Nome real do UFC" desligado nas Opções volta a ser uma liga comum. `world_sim -- --role=ufc` roda esse modo (52 semanas: caixa de US$ 68 mi, prestígio 83,9).

**Verificação.** `check_scripts` 292, 0 erros; `world_sim` 52 semanas como empresário, presidente e UFC; `fight_soak --n=100 --seed=7` (KO 18,8%, TKO 8,8%, finalização 21,8%, decisão 49,4%); capturas `v150_shots_runner` em 390x844. Imagens em `imagens/1.50.0/`. Não testado em celular de verdade.

**Falta**: as molduras do logo para a organização inventada do presidente (ela ainda usa o escudo novo de academia); emblemas de outras organizações continuam os da 1.25.
## Rodada 60 de 09/12/2026 — Noite de Luta 1.48.0 (versionCode 79): cabelos, barbas e texturas mais reais

**Pedido do dono**: "Melhore cabelos, texturas, mais cabelos usados na vida real, barbas e correção de cabelos pouco usados ou feios". Feito sobre a 1.47.0 (rodada 59, PR 98, branch `claude/project-thread-cbowjz`); número 1.48.0/79 dado pelo coordenador (a luta 2D ficou com a 1.49.0 e academias/empresário com a 1.50.0). Leitura escolhida: consertar os cortes feios e tirar do sorteio os raros ou pouco reais, sem apagar nenhum (continuam no editor de visual; os índices não mudam, para não quebrar saves). `Portraits.VERSION` 27.

**Retrato** (`PortraitView`):
- Têmporas do cabelo curto (`_build_cap` e `_cap_alpha`): o canto da testa fica mais para dentro e mais alto quando o lado é curto (`sb` < 0,2), e a borda ali se esfuma (`temple`). Antes o cabelo curto descia reto pela têmpora como um capacete.
- Topete e pompadour (`_front_piece`, quiff/pomp): pico com forma de mecha (gaussiana + seno), cor pelo brilho, borda esfumada em volta toda, textura (`_detail` "hair_str" e `_fiber_surface`) e mais fios. O triângulo claro sumiu.
- Black power (`_back_hair` "afro" e `_build_cap` com `round_top`): a massa de trás usa a mesma conta do topo e do lado da calota, então fica redonda e não mais em forma de balde; `_hair_col` corta o brilho da borda além de |x| 1,18 (era a nuvem cinza em volta).
- Twists e locs no alto (`"twists"`, `"locs_top"`): 64 tubos finos, de trás para frente, caindo para a testa e os lados (antes pareciam pernas de aranha). Franja de cachos (`"curl_fringe"`): 9 a 18 cachos de mola pendurados (`_loc_tube`) sobre uma sombra (era uma fila de bolinhas).
- Cabelo liso e ondulado: mechas (`_hair_clumps`, sorteio próprio pela semente do cabelo + 4409): 18 a 56 mechas que seguem o penteado, cada uma com o meio mais claro e um vinco escuro. Antes parecia pintado.
- Bigode (`_beard_dens`, parte `mu`): termina perto do canto da boca (largura 1,07 × boca), afina só perto das pontas (`side_k`) e as pontas são arredondadas. As quedas nos cantos ficaram estreitas e só abaixo da borda de baixo (antes saía um bloco quadrado de cada lado).

**Cortes novos** (`FaceGen.HAIR_STYLES` 250 a 257, com `STYLE_P` e `STYLE_TEX_W`): low taper com franja texturizada, cachos no alto com low taper, crespo curto com low taper e contorno, curto para a frente com entradas (mais em quem tem 30 anos ou mais), médio para trás com taper, ondulado médio de lado com taper, crop texturizado com mid fade, máquina 2 com low taper.

**Sorteio**: `RARE_STYLE_MULT` derruba cortes pouco usados na vida real (tigela 0,15, franja reta, high top, dois puffs e outros) e `COMMON_STYLE_MULT` sobe crop e franja texturizada (1,2 a 1,3), os dois em `_style_realism()`. Em `_beard_realism`, ferradura, fu manchu, guidão, círculo e mais 5 barbas de pouco uso ficam ×0,4. `groom_probe`: 199 tipos de corte em uso e os novos aparecendo (máquina 2 com low taper 0,8%).

**Luta 2D** (`HairShape._from_portrait`): o volume do cabelo do boneco agora sai das medidas do retrato (`STYLE_P`: topo, lado, degradê, franja, topete, cacho), e o degradê corta o lado por tipo (degradê/undercut ×0,28, taper/laterais curtas ×0,55). O boneco ainda desenha o cabelo do jeito dele; só as medidas batem.

**Ferramenta**: `tools/hair_catalog.gd -- --out=... [--from=0 --to=60 | --list=1,4,17] [--beards] [--eth=1] [--cols=10] [--size=200] [--fem] [--age=27] [--seed=N]` desenha os cortes (ou barbas) com o nome embaixo; serve para achar os feios.

**Verificação.** `check_scripts` (289, 0 erros), `world_sim --weeks=52` sem erro, `fight_soak --n=100` sem erro, `identity_probe` (1000 únicos, falhas=0). Imagens antes/depois em `imagens/1.48.0/`. Não testado em celular de verdade.

**Falta**: o boneco da luta 2D usar o mesmo desenho de cabelo do retrato (hoje só as medidas); testar num celular de verdade.
## Rodada 60 de 09/12/2026 — Noite de Luta 1.49.0 (versionCode 80): luta mais viva (IA, finalizações, nocautes, sangue e replay)

**Pedido da dona**: "Melhor muito as animações, o contato, clinch, dano, sangue, movimentação, simulação, AI, chão, submissões, finalizações, nocautes e replay FOCAR EM". Feito sobre a 1.47.0 (PR 98, branch `claude/project-thread-cbowjz`). Número 1.49.0/80 dado pelo coordenador (1.48.0 é a de cabelos e barbas, 1.50.0 a das academias).

**Motor (`FightEngine`)**, sem mudar o resultado com ou sem animação (`fight_consistency`: 144 pares idênticos):
- **IA dentro da luta.** `_killer(i)` (faro de nocaute: ousadia do `Persona.profile`, coração, mão pesada, traços "matador"/"cauteloso") acelera o ritmo (`_rate`) e puxa golpes de força (`_pick_strike`) quando o outro está balançado. `_savvy(i)` (QI e sangue-frio): o balançado amarra no clinch ou entra na perna para ganhar tempo (`_tick_standing`, lance `clinch` com `survive`) e limpa a cabeça segurando (`_tick_clinch`); quem caça empurra para longe para soltar as mãos (lance `solta` com `hunt`). `_urgency(i)`: no último round quem está atrás nos cartões se arrisca mais, e todo mundo solta as mãos nos 15 s finais (também nas quedas). Sem fôlego, quem sabe segurar procura o clinch (`_wanted_distance`).
- **Leitura.** `s[i].seen` conta quantas vezes cada um viu cada golpe do outro; o mesmo golpe repetido perde até 5 pontos de precisão (pesado pelo QI de quem defende) e quem tem QI troca a arma que o outro já leu.
- **Olho fechando.** `s[i].swell` cresce com gancho, cruzado, cotovelo, joelhada e uppercut (`SWELLERS`); acima de 0,8 o golpe na cabeça entra mais fácil; no intervalo o cutman baixa 18% e o médico pode parar (`interrupção médica (olho fechado)`, uns 0,4% das lutas). O palco incha o olho (`bruise`).
- **Finalizações.** `_sub_attempt` ganhou `depth`: defendida (ou escapada), a finalização pode virar outra (`SUB_CHAIN` + `_chain_sub`: chave de braço → triângulo → omoplata, guilhotina → d'arce → anaconda, calcanhar ↔ joelho...), até duas emendas, mais para quem tem jogo de guarda, costas ou perna. Encaixada, vem a briga em etapas: 1 a 3 lances `aperta` {sub, n, of} antes do fim. O resultado continua num sorteio só (`p_tap`); quem não bate (coração alto, ousado, pouco frio, `_sub_end`) apaga no estrangulamento (`CHOKES`: "finalização técnica (…)", 5% das finalizações) ou tem a articulação estourada ("finalização (…, lesão)", 1,5%). `Health.after_fight`: apagou → suspensão de 4 a 6 semanas; lesão → joelho (chave de perna) ou ombro, certa.
- **Nocautes com cena.** `_finish` aceita a cena do fim; `_ko_scene` manda no lance `fim` como cai (`ko`: apaga, cara, desaba, costas), quantos golpes ainda entram antes de o árbitro chegar (`follow`, 0 a 3, pelo árbitro e pelo faro) e se quem venceu sai andando (`walk`, choque ≥ 1,9). Nocaute técnico em pé (`em_pe`), no chão (`chao`), no corpo (`corpo`) e na perna (`perna`).
- Lances novos e dados novos: `aperta`; `fim` {ko, follow, walk, shock, sub, how}; `clinch` {survive}; `solta` {hunt}; `medico` {eye}; `fin` {chain}; todo lance leva `rock` e `swell` dos dois.

**Palco (`FightStage2D`)**:
- **Nocaute**: quem venceu cai ajoelhado sobre a cabeça de quem apagou e bate em martelo (`_pounce_pose`, `_tick_follow`: impacto, tranco, sangue, som) até o árbitro chegar; o lance dura o que os golpes pedem. Nocaute limpo: vira as costas e sai andando. Novos jeitos de terminar (`_ko_kind` 4 em pé coberto com o árbitro, 5 ajoelhado segurando a costela, 6 sentado segurando a perna).
- **Finalização**: `aperta` continua a cena encaixada, mais apertada a cada etapa, com briga de mãos de quem defende e legenda "AINDA RESISTE!"; "EMENDOU!" na emenda. Apagou: não bate, amolece na pegada e depois fica deitado, voltando a si devagar ("APAGOU! FINALIZAÇÃO TÉCNICA!"). Lesão: bate tarde e fica sentado segurando o braço.
- **Balançado** (`rock` do motor): joelhos que cedem de um lado e do outro, cabeça pendendo, mãos caindo, passos trôpegos para trás; quem caça encurta a distância e vem inclinado. Legenda "AMARROU PARA SE RECUPERAR".
- **Clinch**: briga de mãos (`_holds`): a cada dois segundos e pouco o braço de trás solta e entra em outro lugar (por baixo do braço, na nuca, antebraço no peito), e o corpo troca o peso junto (`_base`).
- **Sangue**: quem sangra em pé pinga do queixo (fx `drip`, mancha onde cai); no chão empoça embaixo da cabeça (`_pool`, poça escura com brilho); quem bate por cima e quem encosta no clinch suja o peito (`Rig2D.smear`, desenhado no `_torso`) e as luvas.
- **Replay**: a gravação guarda 7 s com relógio próprio (`_rec_clock`, `_frame`, `_apply_frame`, `_start_replay` com tomadas [de, até, velocidade]). O replay começa no golpe certo (`_ko_at`) e agora também passa a finalização. No intervalo, o melhor momento do round (knockdown ou golpe enorme, `_highlight`) passa uma vez em câmera lenta ("REPLAY · MELHOR MOMENTO DO ROUND") e o palco volta ao vivo do ponto onde estava; corta sozinho se o round seguinte chegar.
- Casos novos no `tools/fight_strip.gd`: `ko2`, `walk`, `tkope`, `balancado`, `apaga`, `lesao`, `sangue`, `melhor`. `tools/fight_soak.gd` lista como as lutas acabaram.

**Verificação.** `check_scripts` 0 erros; `fight_consistency` 144 pares idênticos; `feet_scan` 20.474 quadros, 0 ruins; `fight_soak --n=400`: KO 19,6% TKO 8,1% FIN 21,9% DEC 48,8% (antes 19,0 / 9,1 / 21,2 / 49,0). Imagens em `imagens/1.49.0/`. Não testado em celular de verdade.

**Falta**: o 3D não tem os golpes depois do apagão (lê as poses do 2D, então mostra o que o 2D mostra); o replay do melhor momento só no 2D; testar o custo dos 7 s de gravação em celular simples.

## Rodada 59 de 09/12/2026 — Noite de Luta 1.47.0 (versionCode 78): APK definitivo com corpos, cabelos, técnico e locutor

**Pedidos do dono**: "Melhorar ainda mais os corpos da luta 2d, melhor textura, cabelos mais proximos dos reais, sombra, modelagem (ta boa, da para melhorar), dos homens e das mulheres. Tem que criar o treinador e tbm tipo o Bruce Buffer para a transmissão" e, depois, "Dps que terminar tudo, apk definitivo". Esta versão parte da 1.46.0 da interface (PR 101, que já junta os PRs 96, 98, 99 e 100) e é o APK definitivo, com um PR só para a main.

**Locutor** (`FightStage2D`, `ANN_NAME` "Dario Valença", `ANN_SEED`): fictício, com nome, rosto e bordão próprios (nunca o de um locutor real). Continua saindo de `Rig2D.referee(_rng)` para não mudar a sequência do sorteio do palco, e `_dress_announcer` troca rosto (grisalho de gel, fio liso, bigode), terno (`outfit` "suit": paletó até o punho, punho branco, camisa em V, gravata-borboleta, lenço na cor do evento) e o microfone na mão de lá. Na abertura, com produção ≥ 1, o ato "round" ganha `LOC_S` 3,6 s antes de andar: câmera nele (`_loc_cam`), placa "LOCUTOR OFICIAL", "Senhoras e senhores... chegou a hora!" (ou "esta luta vale o cinturão!") e o grito "É NOITE DE LUTAAA!" com giro e braço para cima. Na apresentação, `_intro_calls` dá "No canto vermelho/azul... “Apelido”... NOME!" e ele aponta para quem chama.

**Técnicos** (`_dress_coach`): o treinador da equipe (`Vida.head_coach`), rosto sorteado pelo nome (o mesmo toda luta), da mesma origem do lutador, polo nas cores da equipe (`outfit` "polo", gola e botões). No intervalo, a cada troca de canto, `_coach_say` dá uma fala pelo round (corte, fôlego, quedas sofridas, quem bateu mais). Legenda comprida não estoura mais a tela no pulo de entrada (`_draw_caption` limita o `pop`).

**Cabelo** (`Rig2D._prep_hair_detail` e `_hair_detail`, uma vez por lutador, sorteio próprio pela semente do rosto): o contorno de fora do volume (`_hair_outer`) guia tudo. Crespo e cacheado (`texture` ≥ 2): tufos por baixo do volume que quebram a silhueta (miúdos no cabelo curto) e cachinhos por dentro. Liso e ondulado: mechas em camadas paralelas ao contorno, pontas soltas na franja e na nuca e brilho difuso no alto (manchas em fila; um traço lia como tiara). Linha do cabelo esfumada na nuca, em volta da orelha e na testa (`_hair_edge`). Cabelo solto pelas costas ganhou fios que balançam com a mecha (`_hang_flow`). Raspado (topo e lado < 0,06) fica sem mechas.

**Sombras e modelagem**: sombra da mandíbula no pescoço (`_neck`), da barra do calção na coxa (`_leg`, altura da barra por corte), e o pé ganhou sola na sombra, arco, calcanhar com luz, três divisas de dedo com luz em cada um, a unha do dedão e, na pele escura, a sola mais clara; o pé não fica mais mais claro que a canela (a emenda lia como sapatilha). Tudo no `Rig2D`, então o cartaz, o menu, a ficha e o vestiário (`FighterStage`) também pegam (conferido pela thread da interface no commit dc5cf053). Uma sombra do braço da guarda no tronco foi tentada e tirada: de perfil ela caía fora do corpo.

**Ferramenta**: `tools/fight_body_sheet.gd -- --out=... [--n=6] [--seed=N] [--fem] [--head]` desenha lutadores da luta 2D grandes, lado a lado (o `tools/body_sheet.gd` continua sendo o da pesagem).

**Verificação.** `check_scripts` (288, 0 erros), `feet_scan` (20738 quadros, 0 ruins), `world_sim --weeks=26` sem erro, faixas `fight_strip --case=intro|intervalo|parado` e as folhas de perto. Imagens em `imagens/1.47.0/`. Não testado em celular de verdade.

**Falta**: testar num celular de verdade; sombra de um corpo no outro no clinche; cabelo do retrato e do boneco ainda são desenhos separados.

## Rodada 58 de 09/12/2026 — Noite de Luta 1.46.0 (versionCode 77): página de atleta, rankings com movimento, resultados como nos sites, muito mais falas, e tudo junto

**Pedido do dono** (depois da 1.38.0): "pode subir e analisar como podemos deixar ainda mais proximo do site e refinado e mais falas ok? muito mais" e "Tudo adaptado a celular e se virar a tela a tablet ok?". O PR 96 foi mesclado na main (be988cbd). Esta versão junta também a 1.45.0 dos retratos (tatuagens, cortes e barbas, PR 100), que já traz a 1.43.0 (ring girls, com os retratos da 1.39.0, PR 98) e a 1.44.0 (gerador de lutadores, PR 99), para o dono ter tudo num APK só.

**Comparação com o site** (só referência de estilo, nada de marca ou arte dele): a página de atleta tem os três números grandes, o cartel "V-D-E", precisão com barra e contas, médias por minuto em quadros e vitórias por método; o ranking numera em coluna e mostra "Subiu N / Desceu N / NR"; a página do evento traz bandeira, etiqueta de vitória e round · tempo · método.

**Página do lutador** (`AthleteKit`, `scripts/ui/athlete_kit.gd`): `counters` no topo da ficha (nocaute, finalização, vitórias no 1º round, contadas no histórico e em `PastFights`), `stats_card` na Carreira no lugar dos "Números da carreira" (precisão de golpes e de quedas com barra, dez quadros com a média da categoria embaixo e verde/vermelho quando passa de 10%, vitórias por método em barras), `result_tag` e `rtm`/`rtm_hist` nas lutas do histórico. A Carreira agora usa `columnize` como a Ficha (duas colunas no tablet e no celular deitado).

**Rankings**: `GameWorld.rank_prev` guarda o top 20 de cada categoria na primeira reconstrução de cada semana (`rank_week`, save `rprev`/`rweek`, padrão vazio); `Rankings.move` dá a diferença (`MOVE_NEW` para quem entrou no top 15; ex-campeão volta sem "Novo"). A lista mostra a posição grande à esquerda (`FightKit.fighter_row(..., lead)`) e o movimento à direita. `tools/rank_move_probe.gd -- --weeks=8` conta quem subiu, desceu e entrou.

**Resultados** (`OrgKit.bout_row`, usado nos resultados e na noite): bandeira ao lado do nome, etiqueta VITÓRIA no vencedor, faixa round · tempo · método e os cartões dos juízes.

**Falas** (`Press`): as listas de contexto agora se somam (todas as que valem entram no sorteio) em vez de uma só por prioridade. Novos contextos: revanche (venceu ou perdeu a anterior), adversário em sequência de vitórias, jovem, luta principal, campeão, luta em casa. O adversário ganhou falas pelo momento dele (`OPP_STREAK`, `OPP_AFTER_LOSS`, `OPP_HOME`, `OPP_VET`, `OPP_YOUNG`, `OPP_MAIN`), as manchetes da coletiva variam (`NEWS_*`) e a entrevista no octógono sorteia entre 4 e 8 falas por escolha (`TALK_*`). `{o|a}` concorda com o gênero de quem fala (`Press._say`). Em 4 temporadas de `press_probe`: 335 respostas e entrevistas diferentes e 60 falas de adversário, nenhuma com marca sobrando. Texto novo só em português, como o dono pediu.

**Verificação.** `check_scripts`, `world_sim` 52 semanas, `press_probe --years=4`, `rank_move_probe`; capturas `page_shots_runner` (agora com `--tablet` e `--pages=N`) em 780x1688, 720x1280, 1688x780 (celular deitado), 1600x1000 e 1000x1600 com `--tablet`, no claro e com `--escuro`.

## Rodada 57 de 09/12/2026 — Noite de Luta 1.45.0 (versionCode 76): tatuagens de estúdio, cortes e barbas do UFC

**Pedido do dono.** "Melhorar MUITO o 2d também ok? E cabelos e barbas novos e mais usados com base nos lutadores do UFC de vdd" e "Mais tatuagens e tatuagens mais realistas também". Feito sobre a 1.43.0 (rodada 55) e a 1.44.0 (rodada 56), com a main 1.38.0; `Portraits.VERSION` 26.

- **Tatuagens** (`scripts/generation/ink_art.gd`, classe `InkArt`): 20 desenhos de estúdio em coordenadas próprias (rosa, leão, caveira, asas, águia, letras góticas, escrita cursiva com pressão na pena, tribal polinésio, mandala, relógio, bússola, andorinha, estrela náutica, cruz com raios, ondas japonesas, arame farpado, coração em chamas, coroa, ramo, números romanos, terço). `InkArt.pieces(seed, quantidade, pescoço, mulher, idade, polinésio)` espalha as peças por ombro, manga fechada, peitoral, peito de lado a lado, esterno, clavícula e pescoço sem sobrepor. No retrato (`PortraitView._ink_piece`) a tinta multiplica a pele já iluminada (`_bare_col`), espalha um pouco embaixo da pele, desbota e azula com a idade, segue a curva do tronco e do deltoide e some fora do corpo; traços com largura variável em faixa de triângulos (`_ink_ribbon`). A figura da luta (`Rig2D`) e o corpo inteiro (`BodyView`) desenham o mesmo desenho em traço (`InkArt.outlines`). `look.tt` continua sendo a quantidade (0 a 3, editor de visual); não força mais a tatuagem do pescoço. Quem não tem `tt` ganha uma chance a mais por origem (`FaceGen.tattoo_amount`, sorteio à parte; Cáucaso, Ásia Central e mundo árabe quase não tatuam). `FaceGen` põe `ink_seed` no rosto.
- **Cortes e barbas:** 5 cortes novos (245 a 249: militar, topete curto, franja curta, ondulado para trás e crespo com contorno, todos com degradê navalhado) e 4 barbas (165 a 168: cheia aparada com bigode cheio, curta com degradê alto, bigodão com barba de uma semana, longa do Cáucaso sem bigode). Cabeça raspada por escolha num sorteio à parte (`raspa`); mais barba de verdade (troca de rosto limpo para barba a partir de capacidade 0,45, chance 0,62) e cavanhaque e bigode sozinhos mais raros. Tabelas de `mma.json › grooming` com careca e os cortes novos; Daguestão e Chechênia com a barba longa sem bigode. Sonda `tools/groom_probe.gd` (2000 homens): máquina e militar 23%, curto com degradê 41%, careca 7%, longo 2,5%; barba por fazer 38%, barba de verdade 24%, rosto limpo 18%.
- **Luz:** pele clara não estoura mais no rosto (`FaceShade`: brilho limitado pela claridade da pele, rosto ×0,95) e o pescoço e o tronco ficaram um pouco mais claros, para o rosto não parecer uma máscara.
- Ferramentas: `tools/ink_sheet.gd` (lutadores tatuados com a revelação de foto), `tools/ink_motifs_sheet.gd` (catálogo dos desenhos), `tools/groom_probe.gd`.

Sondas: `check_scripts` 0 erros, `identity_probe` falhas=0, `world_sim` 6 semanas sem erro. Texto novo só em português (nomes de corte e barba).

## Rodada 56 de 09/12/2026 — Noite de Luta 1.44.0 (versionCode 75): lutadores gerados como na vida real

**Pedido do dono.** "Improve VERY MUCH the fighter gen system ok? para ficar mais em linha com a vida real". Feito sobre a main 1.38.0 (que já tem a 1.36.0: caminhos até o MMA, traços, apelidos; e os atributos de nascença da 1.31.0). Número 1.44.0/75 dado pelo coordenador (1.40 a 1.43.1 estão com outras threads).

**Medido contra dados reais** (`GenReal`, `scripts/generation/gen_real.gd`; fontes: AgentMMA 2016-2026 para altura, envergadura e como acabam as lutas por categoria; idade do top 15 por categoria; índice de países da ESPN 2026). Sonda nova `tools/gen_probe.gd -- [--seed=] [--weeks=] [--list=N]` compara o mundo gerado com esses números por faixa do ranking e por categoria.

- **Idade** (`GenReal.age_for`): pelo nível e pela categoria, com cauda para cima. Top 15 com 32 anos em média (antes 30,3; real 32,3), mais velhos no pesado, mais novos no mosca; o meio da tabela com 30.
- **Corpo** (`GenReal.body`): altura média por categoria do UFC atual, com o jeito do país (holandês e croata mais altos, mexicano, peruano, filipino e japonês mais baixos), teto de altura por categoria (nada de 1,96 m no meio-médio). Envergadura passa a altura em +3 (mosca) a +6 cm (médio e pesado) nos homens e quase empata nelas (antes +2 em todo mundo); origem africana com braço mais longo, leste da Ásia mais curto. Peso de fora da balança ligado à altura (o alto da categoria corta mais); o pesado anda de 100 a 120 kg pela altura. `AttrModel.body_mods` mede a envergadura contra a média da categoria e `FighterGenerator.HEIGHT` aponta para `GenReal.HEIGHT` (só vale na geração; save antigo não muda).
- **País pela categoria** (`mma.json › nations › sz`, `GenReal.size_mult`, `pick_nation(..., wt)`): o mexicano, o japonês, o chinês, o tailandês e o filipino aparecem mais nas leves; o croata, o holandês, o sérvio, o camaronês, o nigeriano e o neozelandês nas pesadas; o russo sobe um pouco. Elite revisada pela ESPN 2026: Brasil, Inglaterra, França, Nova Zelândia e Rússia sobem.
- **Cartel luta a luta** (`GenReal.career`, chamado por `_make_record`): estreia na idade do caminho (prodígio 19, academia 22, universitário 23,6, seleção 24, estádio 24,5, tardio 26,5), começo contra gente mais fraca (o cartel "inflado" dos circuitos), subida até o auge (`peak_age`) e queda do veterano, que vira degrau. Ritmo de 3,4 lutas por ano no começo e 2,3 depois, elas um pouco menos, pausas de lesão. Quem perde muito some dos cartazes. Nível alto pede estrada (mínimo de lutas). Sequência atual sai da ordem das lutas. Métodos pela categoria (nocaute no pesado, decisão no mosca e nelas) e pelo jeito de cada um medido contra o próprio nível: antes o top 15 finalizava 79% das vitórias e a base 20% (invertido); agora 56% e 63%. Vitórias: top 15 80%, meio 67%, base 53% (antes 81/64/49 com cartel sem forma). Invicto com 10+ vitórias no topo é raro.
- **Cartel amador** (`_amateur_record`): quem veio de seleção, faculdade ou estádio quase não fez MMA amador. `Trajetoria.assign` agora roda antes do cartel (o caminho diz a estreia); usa o mesmo sorteio à parte de antes.

**Verificação.** `check_scripts` 280, 0 erros; `world_sim` 52 semanas; `gen_probe` em 3 sementes e com 156 semanas; `attr_probe`; `first_fight_probe` (4,4 semanas). Mundo novo muda (outro sorteio); save antigo abre igual (nenhum campo novo).

## Rodada 55 de 09/12/2026 — Noite de Luta 1.43.0 (versionCode 71): ring girls no intervalo

**Pedido do dono.** "Faça as ring girls tbm, com corpos esculturais e bonitas de vdd". Mesma linha das lutadoras: mulheres adultas, bonitas e atléticas, de top e shortinho com a marca do evento, sem nudez. Parte da main 1.38.0 (que já tem a 1.36.0) com os retratos 1.39.0 (PR 97) juntados; 1.40 a 1.42 são de outras frentes.

**Boneco** (`Rig2D.ring_girl(rng)`, `outfit = "ring"`). Rosto do `FaceGen` de mulher de 22 a 30 anos com maquiagem de evento (`mk` 2 ou 3), curvas sorteadas altas (`bu`, `hp`) e cintura fina (`ws`), músculo e gordura de quem treina; altura 165 a 176 cm e esqueleto do `AthleteAnatomy.measure`. Cabelo longo solto (liso, ondulado ou cacheado conforme o fio) que desce pelas costas (`hair_len`, novo, em raios da cabeça). Roupa: top curto com alça fina e barra clara, shortinho de cintura baixa (`_shorts_leg` com corte próprio), o losango da marca no peito e no quadril, tênis branco com faixa na cor da casa, mãos de fora. Definição muscular mais leve (`_def`) e sem o bíceps inchado do braço dobrado. `head_last`: a cabeça vai por cima do braço de cá (de braços erguidos o rosto não some atrás do braço).

**Palco** (`fight_stage_2d.gd`). Criada no `setup` com sorteio próprio (`hash([fa.id, fb.id, "ring_girl"])`), sem mexer no `_rng` do palco; `_tint_girl` veste a cor da casa (`_org`, detalhe claro ou escuro). No intervalo (`_bt` de 0,8 em diante, nunca com o médico) ela entra por um lado (alterna a cada round), anda a 4,6 U/s, freia, para no meio um segundo (peito aberto para o público, quadril para o lado) e sai pelo outro lado. Passada de quem anda: `Rig2D.step_k` (1 = base de luta, inalterado; ela usa 2,3). A placa (`_draw_girl`) vai por cima das mãos: faixa na cor da casa com a sigla, "ROUND" e o número do próximo round (`_girl_n`, do lance `fim_round`). Câmera (`_girl_cam`) fica nela por `GIRL_T` = 5,2 s, de corpo inteiro (o palco do canto encolhe para metade da altura, então só nesse plano o zoom pode abrir até 0,7); depois corta para os cantos como antes, com as placas atrasadas do mesmo tempo.

**Verificação.** `check_scripts` 279, 0 erros; `feet_scan` e `world_sim` (abaixo); `fight_strip --case=intervalo` em 780x430 (o tamanho do palco do canto) e `tools/ring_girl_sheet.gd`.

**Falta.** Pedido seguinte do dono (1.43.1, código 72): corpos da luta 2D melhores (textura, sombra, modelagem, cabelos mais reais) para homens e mulheres, um técnico de verdade e um locutor de transmissão fictício (nome, visual e bordão próprios, nada de pessoa real).

## Rodada 55 de 09/12/2026 — Noite de Luta 1.39.0 (versionCode 67): base segura (save protegido, verificação automática, APK com chave fixa) ritmo (por que ganhou ou perdeu, rotina com padrão, resumo do Adiantar), leitura do adversário, caminhos de luta, Início de uma dobra, contagem de toques, três carreiras, gancho no fim da sessão, cenários com objetivo, semana três vezes mais rápida, portão de dez anos, plano de carreira do lutador, momentos para mostrar, troca de papel no fim de jogo e liga rival

**Pedido do dono.** "Estude como podemos melhorar substancialmente o jogo"; depois do estudo (doc "Noite de Luta: estudo de melhorias substanciais"), "Pode por em andamento todos". Esta é a primeira etapa do roteiro do estudo: a base que protege a carreira do jogador e as versões seguintes. Branch `claude/project-thread-nzy34c`, sobre a 1.32.0.

**Save** (`scripts/autoload/game_manager.gd`).
- Formato novo `user://carreira.sav`: linha 1 é o resumo em JSON (o menu lê só ela, como antes), linha 2 é `NDL1 <tamanho>` e o resto é o JSON do mundo compactado em zstd (`encode`, `decode`, estáticos). Um save de 26 semanas cai de 3,2 MB para 0,67 MB; o de 5 anos fica em 1,4 MB. O `carreira.json` das versões anteriores abre normalmente (`decode` reconhece os dois) e é apagado na primeira gravação nova; a cópia de segurança de outra versão vira `carreira_anterior.sav` (ou `.json`, se veio de um save antigo).
- Gravação em segundo plano (`_write_async`): na thread principal ficam só o `to_dict` e a cópia funda (cerca de 260 ms num save de 5 anos, antes eram 675 ms com o texto e a escrita); o JSON, a compactação e a escrita no disco vão para o `WorkerThreadPool`. Toda gravação espera a anterior (`_wait_task`) e o jogo espera a gravação antes de fechar, pausar ou perder o foco (`flush`). Escrita num `.tmp` e troca do arquivo, como antes.
- Exportar e importar carreira (Configurações): durante a carreira, "Exportar carreira"; no menu, "Exportar carreira" e "Importar carreira". Usa o seletor de arquivos do sistema (`DisplayServer.file_dialog_show`; no Android devolve um `content://` que o `FileAccess` lê); sem ele, grava e procura em Documentos/NoiteDeLuta. Importar transforma a carreira do aparelho em cópia de segurança antes de trocar.
- Android: `package/retain_data_on_uninstall=true` (o sistema oferece manter os dados ao desinstalar) e `user_data_backup/allow=true` (o backup do Google leva o `user://`). Para caber no limite de 25 MB do backup, os retratos saíram do `user://`: no Android ficam em `OS.get_cache_dir()/retratos` (`Portraits.DIR`, a pasta velha é apagada uma vez).

**Painel de medição** (`scripts/ui/components/perf_panel.gd`, classe `PerfPanel`; Configurações › Tela › "Painel de medição", `AppSettings.perf_panel`). Mostra no alto da tela quadros por segundo, memória, a última tela aberta e quanto ela levou (`BaseScreen.on_show` mede o `refresh`), o tempo da última semana, do save (parte na thread principal + parte em segundo plano), o tamanho do save e o tempo de abrir a carreira. Um toque copia um relatório com versão, aparelho, CPU, GPU e tela para colar numa conversa.

**Verificação automática** (`.github/workflows/verificar-noite-de-luta.yml`, em cada PR e push na `main` que mexa no jogo, cerca de 5 minutos): `check_scripts`, `fight_soak` (60 por categoria), `world_sim` 52 semanas nos dois papéis, `feet_scan`, os saves de `tests/saves/` e a impressão digital do mundo (só aviso), mais o resumo das traduções. `tools/ci_run.sh` falha quando aparece `SCRIPT ERROR` ou `ERROR:` no meio da saída (o Godot sai com código 0 nesses casos).
- `tests/saves/`: saves de 26 semanas da 1.23.1 (empresário e presidente), no formato do aparelho, em `.gz`. `tools/release_compat_probe.gd` agora lê qualquer formato (aparelho antigo, `.sav`, JSON puro, `.gz`), confere que nada muda ao abrir, passa pelo formato novo e avança 4 semanas.
- `tools/world_fingerprint.gd`: 26 semanas com a semente 2027 resumidas num código (`tests/mundo_26sem.txt`). Muda quando a simulação muda; se foi de propósito, `--write`.

**APK** (`.github/workflows/apk-noite-de-luta.yml`). Uma Action só para todas as versões: quando a versão muda na `main`, gera o APK e publica a Release `noite-de-luta-v<versão>` no GitHub. Com os segredos `NDL_KEYSTORE_BASE64`, `NDL_KEYSTORE_PASSWORD` e `NDL_KEY_ALIAS`, exporta em release com a chave fixa (instala por cima, a carreira fica); sem eles, chave de debug e Release marcada como prévia. Uma chave nova ficou nos arquivos do projeto, em `noite-de-luta-chave/` (fora do git, com um LEIA.md); se a chave estável da 1.32.0 ainda existir, ela pode ir nos segredos no lugar desta.

**Ritmo** (segunda etapa do roteiro, na mesma versão).
- **Por que ganhou ou perdeu** (`scripts/systems/fight_reading.gd`, classe `FightReading`). Até três frases que ligam o plano de luta ao que aconteceu: "Levar ao chão funcionou: 4 de 6 quedas", "O ritmo alto esvaziou o tanque no 3º round", "A pressão abriu a guarda: foi ao chão 2 vezes", mais trocação, controle no chão e knockdowns. Lê o plano final, os números e o fôlego do motor, sem sorteio. `Career.resolve` guarda as frases em `Bout.result["why"]` (só nas lutas da equipe do jogador, `[texto, tom]`), e o resultado da luta mostra o cartão "Por que ganhou" / "Por que perdeu" logo abaixo do placar. Na derrota vem primeiro o que faltou; na vitória, o que deu certo (`tools/fight_reading_probe.gd`: 81% das lutas abrem com uma frase no tom do resultado, 7% ficam sem frase e sem cartão).
- **Rotina com resposta padrão** (`Inbox.ROUTINE`). O camp e o "lutador livre para lutar" viram aviso, não pendência: o camp começa no padrão (foco que a comissão escolheria, `Camp.auto_focus`, em casa, sem sparring) e o aviso diz isso; o lutador livre espera as propostas. Quem quiser mexe na aba Treino.
- **Adiantar até a próxima luta** (`Inbox.interrupts`, `DashKit.needs_player`). No empresário, a pendência nova só para o Adiantar se tiver prazo ou peso (luta, decisão, contrato que acabou, lutador muito infeliz, proposta de cinturão, proposta ou patrocínio no fim do prazo). Proposta comum, lutador parado e lembretes esperam a parada. O presidente não mudou.
- **Resumo do período** (`scripts/ui/components/period_sheet.gd`, classe `PeriodSheet`). Duas semanas ou mais de Adiantar terminam numa folha com as lutas da equipe (com uma frase do porquê), quem subiu ou caiu no ranking, as lesões novas e o caixa do período. Sem nada disso, a folha não abre.
- `tools/rhythm_probe.gd` (empresário ativo, 104 semanas, até seis lutadores): pendências novas por semana caíram de 3,0 para 2,0. O Adiantar para em 86% das semanas (era 98%), quase sempre por luta da casa (45), temporada (16) ou algo no fim do prazo (25). O que sobra é proposta: 106 em dois anos, assunto da próxima etapa (propostas com dilema).
- `tools/ritmo_shots_runner.gd` grava a caixa, a folha do Adiantar e o cartão do porquê.

**Leitura do adversário** (primeira parte da etapa de decisões; `scripts/systems/fight_tells.gd`, classe `FightTells`). Antes, aceitar o plano do técnico já ficava perto do melhor possível. Agora cada lutador tem até três tendências tiradas dos atributos dele, comparados à média dele mesmo (`of`): o ponto fraco bem abaixo da média ("Cansa no fim da luta", "Defende mal a queda", "Queixo duvidoso", "Sofre no clinch"...) e a arma bem acima ("Mão pesada", "Derruba bem"...). Até o lutador mais completo tem a tendência mais marcada dele.
- O plano que responde a uma tendência (`answered`: ritmo alto contra quem cansa, levar ao chão contra quem defende mal a queda, postura cautelosa ou distância longa contra a mão pesada...) ganha um pouco no atributo da resposta (`gain`) e +4 em todos os atributos menos o queixo (`general`), somados em `FightEngine._at` por `tell_mods`. O motor recalcula a cada round e a cada troca de plano.
- O plano do técnico (`coach_plan`, usado em `Career.engine_for` para os dois córneres e como padrão na noite da luta) responde a cada tendência com chance pela qualidade do técnico (`staff_quality("striking")`; a das equipes da CPU vem da reputação). Sem sorteio: a mesma luta tem sempre a mesma sugestão.
- Noite da luta (`fight_plan_screen.gd`): cartão "Leitura de <adversário>" com as tendências que o jogador enxerga (`known`: uma sempre, duas com olheiro de 25+, três com 55+) e a dica de cada uma; fica verde a que o plano atual já explora. "Plano do técnico" volta ao `coach_plan`.
- O porquê do resultado ganhou "<tendência>: o plano explorou isso." e "<tendência>: o outro córner explorou isso.".
- Calibragem (`tools/plan_read_probe.gd`, 200 pares do mesmo nível, 6 sementes): plano sugerido 47,5%, técnico fraco 50%, médio 52%, bom 56%, quem responde a tudo 64%, plano oposto 30% (alvo do estudo: 65% e 53%). `world_sim` 52 semanas: KO e TKO 31%, finalização 16%, decisão 52% (antes 27%, 17% e 54%). A impressão digital do mundo mudou de propósito (`tests/mundo_26sem.txt`).

**Caminhos de luta** (segunda parte da etapa de decisões; `scripts/systems/offer_read.gd`, classe `OfferRead`, e `Matchmaker._offer_set`). As propostas comuns chegavam uma a uma, com adversário sorteado, e a única pergunta era aceitar ou não. Agora chegam em lote: até três caminhos com adversários diferentes, cada um numa noite, e aceitar um recusa os outros.
- **Degrau acima**: o adversário com a chance mais perto de 36% (entre 22% e 50%), na noite mais distante (camp inteiro) e às vezes numa camada acima; bolsa 15% maior. **Luta segura**: a maior chance (50% ou mais), na noite mais próxima da camada do lutador; bolsa 10% menor. **Luta grande**: a de mais hype entre as que sobraram, de preferência na noite maior; com 4 semanas ou menos até a luta, mais 15% pelo aviso curto. Com um caminho só, sai a proposta comum de antes. A estreia pela equipe, o cinturão, o Contender Series e o cinturão continental continuam como eram.
- Cada caminho mostra a chance pelas apostas (`Combate.odds`), onde o lutador fica no ranking se vencer e se perder (`OfferRead.rank_after`: a conta do `Rankings.apply_result` por decisão, com o adversário no lugar novo dele e a fila do UFC na frente), a bolsa e o tempo de camp.
- Caixa de entrada: um lote vira uma pendência só ("3 caminhos para Ferrari", `offer:s<lote>`), com "Recusar todas" e "Comparar". A tela nova `offer_set_screen.gd` põe os caminhos um embaixo do outro (em colunas na tela larga); "Negociar" abre a proposta inteira, com a contraproposta de sempre (`Negotiation`), e o rodapé tem "Pedir outro adversário" (o desafio pelo ranking). A proposta (`offer_screen.gd`) ganhou o cartão "Em jogo" com a chance e o ranking, também nas de cinturão. Agenda do Início e ficha do lutador abrem o lote.
- `tools/offer_paths_probe.gd` (2 anos, 3 sementes, um caminho por sorteio): 2,9 caminhos por lote. Chance prevista × vencida: degrau 36% × 41%, segura 68% × 60%, grande 41% × 52%. Se vencer, o degrau sobe 3,8 posições e a segura 2,8; se perder, o degrau cai 3,6 e a segura 4,9. O ranking previsto erra 1,9 posição em média (o resto da fila também luta até lá). `tools/odds_calib_probe.gd` confere a chance das apostas contra o motor: bate em todas as faixas.
- `rhythm_probe` (104 semanas): o Adiantar para em 81% das semanas (era 86%); proposta no fim do prazo caiu de 15 paradas para 3, e as semanas com luta da casa subiram para 51.
- A impressão digital do mundo mudou de novo, de propósito (os lotes usam o sorteio do mundo).

**Início de uma dobra** (última parte da etapa de decisões; `hub_screen.gd`, `hub_world_screen.gd` nova, `InboxKit.decide_block`). O Início do empresário ocupava 3,6 telas de rolagem num começo de carreira; agora cabe numa (0,8 de dobra em semana comum, `tools/inicio_shots_runner.gd`).
- Em cima, a próxima ação: a noite de luta (com a coletiva) ou a próxima luta. Depois "Para resolver" com as pendências mais urgentes em cartões curtos com os botões da decisão (Aceitar, Recusar, Comparar...): resolver não precisa sair do Início. São duas sem luta em cima e uma com luta; a pendência "Noite de luta" some dali quando a noite já está em cima. Depois três números (caixa, fixo por semana, melhor ranking) e a linha "Mundo".
- **Mundo** (tela nova, `hub_world`): os atalhos (Cinturões, Resultados, Legado, História), o assistente, o cartão da academia com o gráfico do caixa, a faixa da equipe, a temporada com as metas, a agenda, os prêmios, quem você segue, o Combate e as notícias. Tudo como estava, só mudou de lugar. O presidente não mudou (`org_hub_screen.gd`).
- Na semana de luta a coletiva deixa o Início com 1,7 dobra; compactar a coletiva fica para a frente visual.

**Contagem de toques** (`tools/tap_count_runner.gd`, roda sem tela). Percorre a interface de verdade, procurando cada botão pelo texto como o jogador veria, e conta toques e telas de seis caminhos: fechar a semana (1 toque), aceitar uma proposta no Início (1; antes eram 2, abrindo a proposta), escolher um caminho de luta (2), simular a luta da semana (2), plano de luta e simular (3) e abrir o treino de um lutador (3). Cada caminho tem um teto (`LIMITS`); passar dele, ou um botão sumir, reprova. Entrou na Action de verificação, com o resumo na página da execução. `tools/ci_run.sh` deixou de reprovar o aviso "resources still in use at exit" (vazamento no fechamento do Godot quando a interface abre).

**Três carreiras** (primeira parte da 2.0; `GameManager.slot`, `menu_screen.gd`). Antes havia um save só, e começar como presidente apagava a academia. Agora são três espaços: o 1 é o `carreira.sav` de sempre (o das versões antigas, do backup e da exportação), o 2 e o 3 são `carreira_2.sav` e `carreira_3.sav`, cada um com a sua cópia de segurança. O resumo do save ganhou o papel (`role`).
- Menu: "Continuar" abre o último jogado (`AppSettings.last_slot`); com duas ou mais carreiras aparece "Carreiras (2 de 3)", uma folha com os três espaços (tocar abre a carreira; espaço livre começa uma nova ali). "Nova carreira" vai direto para o primeiro espaço livre, sem apagar nada; com os três ocupados, a folha pergunta qual trocar e confirma.
- Opções: apagar, exportar e voltar à cópia valem para a carreira aberta por último; importar põe a carreira do arquivo num espaço livre (só troca se os três estiverem ocupados).
- `tools/slots_test.gd` (entrou na Action): grava uma carreira em cada espaço, confere os resumos, abre o 2 e apaga o 3 sem mexer nos outros. `tools/slots_shots_runner.gd` grava o menu e as folhas.

**Gancho no fim da sessão** (`scripts/ui/components/session_hook.gd`, classe `SessionHook`). Sair da carreira (voltar do Android no Início, "Sair para o menu" nas Opções, "Salvar e sair" na Academia) abre uma folha "Até a próxima" com a próxima luta da casa (ou o próximo evento da organização), a manchete que o Combate deve dar na semana que vem (`Combate.teaser`, a prévia da luta mais esperada das duas semanas seguintes) e quantas decisões esperam. No voltar do Início, sem luta pendente, o outro botão é "Mais uma semana", que fecha a semana dali.

**Cenários com objetivo** (`scripts/systems/scenarios.gd`, classe `Scenarios`; `GameWorld.scenario`, salvo em "scn"). A Nova carreira ganhou "Carreira livre" e "Cenário". São três inícios prontos, cada um com meta, prazo e medalha. A medalha vale para o aparelho (`user://medalhas.cfg`, com a melhor marca em semanas) e aparece no cartão da escolha.
- **Academia no vermelho** (empresário, 3 anos). Recife, tatame grande, um professor, dois lutadores medianos e US$ 40 mil de dívida. A meta é US$ 150 mil em caixa. Se o banco socorrer, o cenário acaba.
- **A promessa de 19 anos** (empresário, 5 anos). Um amador de nível 58 com potencial 92 e US$ 100 mil. A meta é levar ele ao top 15 do UFC (`PROMESSA_TOP`; o nome muda com a opção do UFC, `Scenarios.goal`).
- **A liga quase falida** (presidente, 4 anos). US$ 1,2 milhão em caixa e prestígio 25. A meta é prestígio 60 sem o caixa ficar negativo.

`Scenarios.week` confere a meta na virada de cada semana (`Career.advance_week`). O Início mostra quanto falta na linha do Mundo. O Mundo (e o Início do presidente) tem o cartão do cenário. Quando termina, cumprido ou não, aparece um aviso uma vez (`DashKit.scenario_end`), e a carreira continua depois.

Calibração com `tools/scenario_probe.gd`, o jogador ativo da sonda da temporada, que escolhe a luta segura enquanto o atleta cresce:
- academia: cumpriu nas três sementes, em 100, 114 e 127 semanas. Com dívida de US$ 70 mil e reputação 6 ninguém saía do vermelho;
- liga: cumpriu nas duas sementes medidas, em 175 e 201 semanas. O caixa da liga nunca chegou perto de zero, porque uma noite rende milhões;
- promessa: cumpriu numa das três sementes (191 semanas); nas outras duas terminou em 19º e 39º. Ser campeão (a primeira ideia) não saiu em nenhuma, e o top 10 também não, porque a fila do elenco do UFC segura o ranking (item 5 do Falta).

`tools/scenario_test.gd` (na verificação) confere o começo de cada cenário, 4 semanas, a volta pelo save e as três saídas.

**Semana três vezes mais rápida** (etapa "semana a 150 ms" da 2.0). Com `tools/perf_probe.gd` (52 semanas, máquina de 4 núcleos da nuvem), a virada de semana caiu de 952 ms em média (pior 1.976 ms) para 311 ms (pior 578 ms) no empresário, e de 907 ms para 290 ms (pior 483 ms) no presidente. Os 150 ms não saíram: o que sobra é treino (90 ms), o motor das lutas (87 ms) e casar lutas (30 ms). O `perf_probe` agora mostra a semana por parte (`Career.prof_on`, `_lap`; desligado, cada marca custa só um teste).
- **Motor** (`FightEngine`): de 10,2 para perto de 5 ms por luta simulada. A tabela de golpes sai uma vez por escolha (`_strike_table`, pesos em `PackedFloat64Array` e `RngUtil.weighted_index`), os atributos com traço e base ficam guardados por round (`_base`, `_trait`, `_sk`) e a narração só é montada quando alguém vai ler (`narrate`).
- **Lutas da semana em paralelo** (`Career._run_week_fights`, `parallel_fights`, ligado com 4 núcleos ou mais). As lutas que ninguém assiste correm juntas no `WorkerThreadPool`, cada uma com o sorteio próprio de sempre. O que a luta muda no mundo (cartel, ranking, lesões, notícias) entra depois, na ordem de sempre. Antes de usar um resultado, `fight_inputs` confere se a pesagem, a coletiva e os planos dos técnicos ainda são os mesmos de quando a luta correu; se mudaram, a luta corre de novo na hora (7 a 10 lutas em 52 semanas). Com e sem paralelo, o mundo sai igual: a Action roda a impressão digital nos dois jeitos e reprova se der diferente.
- **Pesagem na véspera** (muda o resultado de propósito). A pesagem de todas as lutas da semana sai antes da primeira luta. Antes, ela saía na hora de cada luta, e o camp de quem lutava mais tarde mudava com o resultado do colega de equipe que lutou antes na mesma noite (30% das lutas mudavam no meio da semana, o que também impedia correr as lutas juntas).
- **Treino**: os tetos de cada atributo saem uma vez por lutador (`Development.skill_caps`, guardado no lutador) e o valor de nascença também (`AttrModel.gene`). Atributo que já está no teto, ou lutador acima do potencial, não sorteia mais o ganho da semana (era um quarto dos atributos do mundo). Isso também muda o sorteio do mundo.
- **Outros**: `Fighter.level()` sem montar listas e o Combate lendo a série de vitórias de `Fighter.streak` em vez de remontar o cartel de cada lutador (eram perto de 700 ms numa edição).
- A impressão digital do mundo mudou de propósito (pesagem na véspera e treino no teto): `f0134abced9456ae`, 741 lutas.

**Portão de dez anos** (última etapa da 2.0; `tools/decade_gate.gd`). O mundo anda dez anos sozinho, com o jogador ativo da sonda da temporada, e uma linha por ano mostra o tempo da semana, a população (ativos, profissionais, livres, aposentados guardados), a fama (média, p90, estrelas com 80 ou mais), o nível (profissionais, top 5 das categorias, campeões e a idade deles), como as lutas terminam, o tamanho do save e o caixa. No fim, as réguas (`_check`): população a 20% do ano 1, livres até 1,5 vez o ano 2, fama média até 1,25 vez o ano 2, estrelas até o dobro mais 5, campeões e top 5 a 5 e 3 pontos do ano 1, nocaute de 22% a 40%, finalização de 9% a 24%, decisão de 42% a 64%, semana até 1,6 vez o ano 1, save até 900 KB a mais por ano e caixa positivo. Passou do limite, sai com código 1. Entrou na Action como um trabalho à parte (`dez-anos`, os dois papéis ao mesmo tempo, perto de 6 minutos), com a tabela no resumo da execução.
- **Primeira rodada (antes das correções)**: reprovou nos dois papéis. Os profissionais sem equipe foram de 105 para 228 (empresário) e 266 (presidente). A causa: as academias rivais perdiam um quarto do elenco em quatro anos (817 lutadores no mundo novo, 559 no ano 4), porque contrato vencido e lutador infeliz saíam mais do que a contratação mensal repunha. Com menos gente nas academias, menos amadores estreavam, os profissionais caíam de 872 para 700 e os amadores sem equipe se acumulavam (130 para 205). A fama não inflou (37,5 no ano 1, 37,8 no ano 10) e os métodos ficaram nas faixas.
- **Reposição das rivais** (`Signing.cpu_signings`): além dos dez melhores do mercado (60% cada, como antes), quando as rivais seguram menos de 80% dos lutadores em atividade (`CPU_SHARE`, a fatia do mundo novo) elas contratam profissionais livres que lutaram no último ano, do melhor para baixo (30% da falta por mês, até 25). E o amador sem equipe com 23 anos ou mais vai para uma academia da terra com 8% de chance por mês (`AMATEUR_GYM_AGE`, `AMATEUR_GYM_CHANCE`); os mais novos ficam no mercado para o jogador. O elenco das rivais fica perto de 780 e os livres param perto de 130 a 160.
- **Talento na safra nova** (`FighterGenerator.make`). Com os livres certos, sobrou o top 5 das categorias perdendo 4 a 5 pontos em dez anos (84 para 79 a 80), com os campeões estáveis. O desenvolvimento não era o problema (quem tem potencial 85 a 90 chega a 83 a 85 de nível aos 27 a 29 anos); faltava gente: só 3,5% da safra nascia com potencial 85 ou mais, contra 8% a 13% das idades do mundo inicial. Agora um em cada dez amadores ganha de 22 a 34 pontos de potencial (eram 4%, com 20 a 32), o que leva a 7,4% com 85 ou mais, e o sorteio de talento vale também para os profissionais de até 24 anos (no mundo inicial, a primeira leva que chega à elite).
- **Resultado** (semente 2027, dez anos): empresário com 987 ativos no ano 1 e no ano 10, livres de 85 para 150, fama média de 36,5 para 33,7, top 5 de 84,0 para 82,6, campeões em 88, nocaute 28% a 34%, save de 4,0 para 10,4 MB em JSON, semana de 344 para 365 ms. Presidente com top 5 de 84,5 para 84,1 e livres de 100 para 164. Semente 7 no empresário: passou também (top 5 de 84 para 83,8).
- O que o portão ainda não cobre: o caixa do empresário ativo chega a US$ 7,9 milhões no ano 10, com reputação 100 desde o ano 6, e o do presidente a US$ 100 milhões. O fim de jogo continua sem desafio de dinheiro; é assunto da troca de papel e da liga rival.
- Cenários depois da mudança (`scenario_probe`): a promessa cumpriu em duas de três sementes (248 e 256 semanas; a outra terminou em 41º), contra uma de três antes; a academia no vermelho cumpriu em 89 semanas na semente 0 (eram 100).
- A impressão digital do mundo mudou de novo, de propósito (`ba1a881790514a46`, 747 lutas). Depois da mudança: `check_scripts` 302 scripts sem erro, `scenario_test`, `slots_test`, contagem de toques, `feet_scan`, `fight_soak`, `world_sim` 52 semanas nos dois papéis e os saves da 1.23.1 sem falha; impressão digital igual com e sem lutas em paralelo.
- `tools/feet_scan.gd` carrega o palco na hora (`load`): pelo nome da classe, o palco era compilado antes dos autoloads (o palco puxa o `UIKit`, que usa o `UIManager`) e o Godot acusava erro de script desde a junção com a 1.38.0, o que reprovava a Action.

**Plano de carreira do lutador** (primeira parte do "depois da 2.0"; `scripts/systems/career_plan.gd`, classe `CareerPlan`; `Fighter.plan`, "plan" no save). Cada lutador da equipe do jogador pode ter uma meta de doze meses, combinada na ficha (cartão "Plano de carreira", folha `PlanSheet`).
- **Metas por situação** (`options`, da mais segura para a mais ousada, até três): amador, estrear e vencer ou vencer duas; fora do UFC, vencer duas, subir dez posições no ranking, ganhar o cinturão do circuito (até o 20º da fila de fora, `outside_pos`) e chegar ao UFC (até o 6º da fila de fora, ou com o cinturão do circuito); no UFC, top 15, top 5 e disputar o cinturão conforme o lugar; campeão, vencer duas ou defender duas vezes.
- **O que ele quer** (`wish`): o ousado (falastrão, matador, mercenário, showman, encrenqueiro, guerreiro) quer a mais alta; o cauteloso, o humilde e o nervoso, a mais segura; os outros, a do meio (com duas opções, o novo ou de potencial alto vai na mais alta). Combinar a que ele quer dá +5 de moral; uma mais segura, -2 ("Queria um plano mais ousado"); uma mais ousada, +1.
- **O que o plano mexe**: na moral, "Plano de carreira em dia" (+3) ou "atrasado" (-4, quando passou da metade do prazo e o progresso ficou mais de um quarto atrás do tempo); cumprir rende +12 de moral, um pouco de fama, notícia e 12 pontos a mais na chance de renovar por um ano (`renew_mod`); deixar vencer custa 7 de moral (10 para o ousado), notícia e 8 pontos a menos na renovação por seis meses. Quem sai da equipe perde o plano.
- **Fio condutor nas propostas**: a leitura da proposta (`OfferRead.rows`) ganha a linha "Plano de carreira" quando a luta conta ("Vencer cumpre o plano", "Vencer sobe na fila do UFC", "Vale o cinturão do circuito"...), na proposta e na comparação dos caminhos.
- **Caixa de entrada**: lutador sem plano (ou com o último terminado) gera o aviso "Combine um plano de carreira com ..." uma vez, como rotina (não para o Adiantar).
- **Calibração** (`tools/plan_probe.gd`, jogador ativo da sonda da temporada, 4 anos, a meta que o lutador quer): vencer duas saiu em 60% e 75% (sementes 2027 e 7), subir dez posições em 44% e 50%, estrear em quase todas. Chegar ao UFC sem limite de fila não saiu em nenhuma de 31 tentativas, por isso só entra perto da vaga. Com a meta mais segura sempre: estrear 86%, vencer duas 48%. A sonda não escolhe as lutas pelo plano; quem joga com o plano na cabeça deve cumprir mais.
- `tools/plan_test.gd` (na Action): metas por situação, combinar, atrasar, cumprir, vencer, renovação, save, selo nas propostas, convite na caixa e saída da equipe. `tools/plan_shots_runner.gd` grava o cartão sem plano, a folha, o plano em dia e a proposta com a linha do plano. Texto novo só em português (pedido do dono desde a 1.34.0).

**Momentos para mostrar** (segunda parte do "depois da 2.0"; `scripts/ui/components/moment.gd`, classe `Moment`). Três telas ganham um botão que transforma o momento numa imagem de 1080x1350 (formato de post), no tema escuro da noite, com faixa vermelha em cima e "NOITE DE LUTA" e o nome da equipe no rodapé:
- **Cartaz da luta** ("Salvar o cartaz", na noite da luta, `fight_plan_screen`): cidade e data, o selo do cinturão quando vale, o nome do evento, categoria e rounds e os dois frente a frente de corpo inteiro, com nome, cartel e bandeira.
- **Vitória** ("Salvar imagem", no resultado da luta, `fight_screen`, só quando o lutador da casa vence): o retrato, o nome grande, como acabou, contra quem e em que evento, e o cartel. Em luta de cinturão o título vira "Novo campeão"/"Nova campeã" ou "Defendeu o cinturão" (pelo ranking de antes da luta, guardado no resultado), e "Cinturão interino" no interino.
- **Capa do Combate** ("Salvar a capa", na primeira página do jornal, `combate_screen`): o logotipo e a edição, a manchete com o encontro ou o rosto, a linha fina e as duas chamadas seguintes.
- **Como sai**: a imagem é montada fora da tela (`SubViewport`) na largura da tela do jogo (600 x 750, ampliada 1,8 vez), espera os retratos e grava PNG. Se o miolo não couber (nome comprido, manchete de três linhas), o cartaz cresce na mesma proporção e tudo sai um pouco menor. O jogador escolhe onde guardar pelo seletor do sistema (no Android, o seletor de arquivos do sistema, que o Godot usa desde a 4.6); sem seletor, vai para Imagens/NoiteDeLuta. Nome do arquivo: `noite-de-luta-<momento>-<data>.png`.
- `tools/moment_shots_runner.gd` grava a noite com o botão e as quatro imagens (cartaz, vitória, defesa de cinturão, capa). Texto novo só em português.

**Troca de papel no fim de jogo** (terceira parte do "depois da 2.0"; `scripts/systems/role_swap.gd`, classe `RoleSwap`; `GameWorld.swap`, "swap" no save). Liga os dois papéis: o empresário bem-sucedido recebe o convite para presidir o UFC no mesmo mundo.
- **Quem recebe** (`eligible`, sem sorteio): empresário fora de cenário em andamento, com quatro temporadas fechadas, reputação da academia em 75 e pelo menos um cinturão do UFC conquistado pela academia (`Season.life` "years" e "belts"). Na Temporada, o cartão "Presidir o UFC" mostra os três passos e quanto falta (`steps`).
- **O convite** chega na virada do ano (`RoleSwap.year_end`, chamado depois de `Season.year_end`), vale oito semanas e aparece na caixa de entrada depois da cerimônia ("Convite para presidir o UFC", ação "swap"). A folha (`SwapSheet`) diz o que vai junto, o que fica e que não dá para voltar. Recusar fecha o convite até o ano seguinte; depois de três recusas ele não volta.
- **Aceitar** (`accept`): a academia passa para a CPU com o elenco, o caixa, a estrutura e a equipe técnica; os planos de carreira, as propostas e as decisões da academia saem. Nasce a organização do jogador com o nome e a sigla da organização de topo (`Promotions.top_name`/`top_short`), sede em Las Vegas, as cores da academia, prestígio 55 e US$ 12 milhões de caixa, como a carreira nova de presidente. A numeração das noites continua a do UFC (`event_counters["_heir"]`, lido por `Calendar.start_num`, e os contadores `ORG_PPV`/`ORG_FN` a partir dos do UFC): depois do UFC 345 vem o UFC 346. Os cards das próximas três semanas saem fechados, o contrato de TV começa, as metas do ano e o termômetro viram de presidente (os anos fechados ficam), o guia do presidente começa e até 24 lutadores formados pela academia (elenco e ex-atletas) passam a ser seguidos. A interface recomeça no Início do presidente (`UIManager.restart_career`, as abas mudam).
- **Saves da 1.38.0** em `tests/saves/` (empresário e presidente, 26 semanas, gerados na `main` com `save_dump`): abrem, avançam e regravam nesta versão, que mudou as chaves do save (`plan` no lutador, `swap` no mundo).
- `tools/swap_test.gd` (na Action): quem recebe, recusar, aceitar, a volta pelo save e 26 semanas de presidente depois da posse (`--semanas=104` para dois anos: 46 noites com lutas, sem erro). `tools/swap_shots_runner.gd` grava o cartão da Temporada, o convite no Início, a folha e o Início e a Organização depois do toque em "Assumir a presidência". Texto novo só em português.

**Liga rival** (quarta parte do "depois da 2.0", item 4 do `docs/PRESIDENTE.md`; `scripts/systems/rival.gd`, classe `Rival`; `GameWorld.rival`, "rv" no save; no lutador, `promo["rv"]`, `promo["rvn"]` e `promo["rvo"]`). Só no papel de presidente.
- **Nasce** na primeira virada de ano da presidência (`Rival.year_end`), com US$ 25 milhões de investidores e prestígio 30 (Liga Coliseu; depois Arena Suprema e Liga Vanguarda). Todo ano, com prestígio 40 ou mais, os investidores põem mais US$ 8 milhões. Sem dinheiro, ela fecha e todo mundo volta; dois anos depois pode nascer outra.
- **Elenco**: todo mês contrata até três dos primeiros de fora da liga do jogador (até 33 anos), por um ano, até ter 28. Quem assina sai do ranking (`Rankings.rebuild`) e das noites de todo mundo (`Matchmaker.book_cpu`), luta só nas noites dela (uma por mês, `Rival.make_event` e `Rival.book`, nove lutas, bolsa que cresce com a fama) e volta quando o contrato acaba (às vezes renova).
- **Ofertas às estrelas** (o coração): todo mês, com chance de 25% mais o prestígio dela dividido por 400, ela oferece luvas a uma estrela da liga (fama 50 ou mais, ou o campeão; o mercenário é o alvo preferido, o leal o último; quem tem disputa de cinturão marcada fica de fora). Vira pendência ("A Coliseu quer levar ...", folha `RivalSheet`) com duas semanas de prazo. **Cobrir** paga as luvas e sobe a bolsa dele 15%; **oferecer metade** paga a metade e segura com 50% de chance (mais para o leal e o campeão, menos para o mercenário); **deixar ir** (ou não responder) leva ele por um ano e meio: a luta marcada cai, o cinturão fica vago (a linhagem guarda o motivo), a confiança dos sócios cai 2 (3 pelo campeão) e a rival ganha prestígio.
- **O que pesa na liga do jogador**: o prestígio dela vai atrás da fama das estrelas que ela tem e come até 10% do pay-per-view e do patrocínio (`Rival.market_k` em `Org.projection`). O cartão "Liga rival" na Organização mostra prestígio, caixa, elenco, estrelas levadas e seguradas, o quanto ela come e quem saiu da liga, com a data da volta; a ficha de quem foi mostra o contrato.
- **Calibração** (`decade_gate` presidente, semente 2027, o presidente da sonda cobre as estrelas grandes quando o caixa aguenta, oferece metade pelas outras): em dez anos ela levou 20 estrelas e a liga segurou 22; o prestígio dela ficou entre 52 e 71, o caixa entre US$ 8 e 34 milhões, e a organização fechou com US$ 93 milhões (portão passou). A primeira versão, com receita maior e prestígio sem freio, chegou a 90 de prestígio e US$ 275 milhões e deixou a organização no vermelho.
- `tools/rival_test.gd` (na Action): nascimento, contratações, cobrir, deixar ir o campeão, prazo vencido, save, as noites dela, fechar e a próxima rival. `tools/rival_shots_runner.gd` grava a oferta no Início, a folha, o cartão da Organização, a ficha de quem foi e uma noite da rival. O `decade_gate` agora mostra a rival em cada ano do presidente. Texto novo só em português.

**Reality** (quinta e última parte do "depois da 2.0"; `scripts/systems/reality.gd`, classe `Reality`, "A Casa da Luta"; `GameWorld.reality`, "rs" no save; no lutador, `promo["rs"]` = na casa, `promo["rc"]` = técnico, `promo["rsw"]` = venceu a temporada). Só no papel de presidente.
- **Uma temporada por ano.** Em fevereiro chega a pendência "A Casa da Luta N: escolha os técnicos" (folha `RealitySheet`): até três duplas, cada uma o campeão (ou o primeiro) de uma categoria contra o melhor nome entre os três seguintes, com a rivalidade que já existe e quantos prospectos há na fila. Sem escolha em três semanas, vai a primeira dupla.
- **A casa**: os 16 (ou 8) prospectos de mais potencial da categoria, profissionais de fora da liga, até 28 anos e até 4 derrotas; quem tinha luta marcada num evento regional ou continental sai do card. Dois times, chave de 16 em que a primeira rodada é sempre um de cada time. A produção custa US$ 1,5 milhão; cada episódio (duas lutas de verdade no motor, um evento "Casa da Luta · ep. N" com a marca "Reality") rende US$ 500 mil da TV quando há contrato. A rivalidade dos técnicos esquenta 20.
- **Ninguém da casa luta fora dela** (`Reality.busy`, checado em `Matchmaker.can_fight_on`, `bookable` e `book_cpu`, em `Org.book_reason` e `auto_fill`, e nas ofertas e contratações da rival). Quem cai na chave volta a poder lutar na hora. Luta de episódio que cai (lesão no camp) é decidida pelo mais inteiro.
- **A final** vai para a primeira noite da liga daqui a três semanas ou mais, no mesmo card dos técnicos (luta principal, valendo o cinturão quando um deles é o campeão e o outro pode disputar, bolsa 1,5 vez a da tabela). Quem vence ganha fama 12, a marca na ficha e lugar na liga (entra no ranking perto do 25º); a organização ganha 1,5 de prestígio e a confiança dos sócios sobe 2.
- **Calibração** (`decade_gate` presidente, semente 2027): 8 temporadas em 10 anos (num ano faltou categoria com prospectos e técnicos livres) e 7 dos 8 campeões lutando na liga no fim. O portão passou; a organização fechou com US$ 130 milhões. A liga rival seguiu outro caminho nessa rodada (fechou no ano 4, voltou no ano 7, levou 4 estrelas e a liga segurou 16), porque o mundo sorteia diferente com o reality. O empresário não muda (US$ 7,9 milhões no ano 10, como antes).
- Telas: o cartão "A Casa da Luta" na Organização (escolha, placar dos times, rodada, quem segue, próximo episódio, a final e os campeões das temporadas passadas, cada um levando à ficha), o cartão na ficha de quem está na casa e o "Na casa do reality" na situação do lutador.
- `tools/reality_test.gd` (na Action): abre em fevereiro, a pendência, a casa e os times, os técnicos fora da liga, a volta pelo save no meio da temporada, a chave em 10 semanas e 7 episódios, ninguém da casa marcado fora dela, a final na noite da liga com os técnicos, o campeão no ranking, uma temporada por ano e a escolha automática. `tools/reality_shots_runner.gd` grava a pendência no Início, a folha das duplas, o cartão com a casa no ar, um episódio, a ficha de quem está na casa e o cartão com a final marcada. O `decade_gate` do presidente mostra as temporadas e quantos campeões estão na liga. Texto novo só em português.

**Texto novo** nos seis idiomas (19 chaves da base segura, 33 do ritmo, 27 da leitura do adversário, 35 dos caminhos de luta, 1 do Início, 10 das três carreiras, 11 do gancho e 33 dos cenários). O chinês usa só caracteres do recorte da fonte ("画面速度" no lugar de quadros por segundo). Os textos do painel não traduzem (números de medição; `i18n_ignore.txt`).

**Verificação.** `check_scripts` 296 scripts, 0 erros; `scenario_test` 27 de 27; capturas do `scenario_shots_runner` olhadas (escolha, Início e Mundo da promessa, aviso da medalha, Mundo da academia, Início da liga); `world_sim` 52 semanas nos dois papéis; `feet_scan` 20.618 quadros, 0 pés para trás; `fight_soak` 720 lutas; os dois saves da 1.23.1 abrem, avançam e regravam sem falha; `save_flow_test` com tela (save adiado, pausa, Adiantar, Continuar); capturas do `ritmo_shots_runner` olhadas (com a caixa, a comparação dos caminhos e a proposta); `assistant_probe` 2 anos fecha propostas dos lotes. Nada testado em celular de verdade, nem a Action do APK com os segredos (só depois de juntar).

**Junção com a main (1.38.0).** O PR 94 nasceu como 1.33.0, mas a `main` andou até a 1.38.0 (clinch e golpes novos, interface no estilo de site de liga, golpes por estilo e personalidade, modo claro e escuro). Ao juntar, a versão virou 1.39.0 (versionCode 67), porque os PRs abertos das outras frentes estão de 1.44.0 (75) para cima. Os conflitos foram resolvidos assim: as traduções como dicionário (as chaves dos dois lados), `AppSettings` com `last_slot` e `appearance`, o plano de luta com a leitura do adversário e o texto do botão da `main` ("Mudar o plano e ver a pesagem"), o `AGENTS.md` com as notas dos dois lados. A impressão digital do mundo mudou com o motor novo da `main` e foi regravada (`0eb21f568075a62e`, 745 lutas). Depois da junção: `check_scripts` 301 scripts sem erro, `scenario_test`, `slots_test` e a contagem de toques sem falha, `world_sim` 52 semanas nos dois papéis sem erro, e capturas do Início, do Mundo, da semana de luta, do "Até a próxima" e dos cenários no tema claro e no escuro. No tema novo, o Início ocupa 1,1 tela (0,8 antes da junção).

**Falta.**
1. O dono pôr os três segredos (passo a passo em `noite-de-luta-chave/LEIA.md` nos arquivos do projeto). A primeira instalação com a chave fixa pede desinstalar uma vez: exportar a carreira antes e importar depois.
2. Medir no celular com o painel (semana, save, telas) e decidir as próximas otimizações com esses números. Para chegar aos 150 ms na nuvem, o que sobra é estrutural: treinar as equipes da CPU a cada duas semanas (com o dobro do ganho, a lesão de treino e a moral na mesma conta) ou um motor resumido para as lutas regionais que ninguém assiste. As duas mudam o equilíbrio e pedem o portão dos dez anos antes.
3. O roteiro do estudo ("depois da 2.0") está todo feito. No reality, falta assistir a um episódio (hoje ele roda como os eventos de fora: dá para abrir a noite, mas não há cena da casa nem escolha de quem luta com quem) e o presidente escolher a ordem das lutas. Na liga rival, falta o presidente ir atrás de quem está lá (hoje só espera o contrato acabar) e um cinturão próprio dela. Na troca de papel, o caminho de volta (presidente que vira empresário) não existe, e a opção "Nome real do UFC" não renomeia a organização depois da posse (o nome fica o da hora da troca). Nos momentos para mostrar, falta o botão de compartilhar direto (o Godot não tem a folha de compartilhar do Android sem plugin; hoje o jogador guarda e manda da galeria) e testar o seletor de arquivos num celular de verdade. No plano de carreira, falta a meta de trocar de categoria (o jogador ainda não tem como mandar o lutador mudar de categoria) e o assistente combinar planos sozinho. A primeira luta mais cedo já entrou na 1.32.0. Nos cenários, a liga quase falida não corre risco de caixa de verdade. Para isso, o custo da noite teria que vir antes da receita.
4. A leitura do adversário ainda não aparece no intervalo da luta (o editor de plano do intervalo não mostra as tendências) nem na ficha do adversário.
5. Caminhos de luta: o ranking anda pouco dentro do elenco do UFC (a fila de quem tem contrato vem na frente), então ali os três caminhos às vezes mostram o mesmo lugar se vencer. Vencer quem está bem acima não toma o lugar dele (o rating é tipo Elo); mexer nisso muda o equilíbrio do ranking todo.
6. A chance dos caminhos é a das apostas, um número só; o estudo pedia uma faixa que estreita com olheiro melhor. Fica para quando a chance do olheiro puder sair de algo além das apostas (o motor confirma que elas acertam, `odds_calib_probe`).
## Rodada 54 de 09/12/2026 — Noite de Luta 1.38.0 (versionCode 66): modo claro e escuro e a coletiva caprichada

**Pedido do dono** (depois da 1.35.0; feito sobre a 1.36.0 da rodada 52, que já junta a 1.34.0 e a 1.35.0): "Modo claro e escuro, com bom contraste ok?" e, com um print das respostas da coletiva, "Caprichar mais nestes textos também!". (O pedido de retratos da mesma mensagem foi para a frente dos retratos.)

**Aparência** (Opções › Tela): Claro, Escuro ou Do celular (`AppSettings.appearance`, `AppSettings.dark_ui()`, `--escuro` na linha de comando para as ferramentas). No escuro, `UIManager._instance` marca toda tela como de noite; `UIManager.restyle()` remonta todas as pilhas e volta às Opções. `main.apply_chrome` põe o tema escuro na raiz e também no `ModalHost` e no `ToastBox`, que ficam num CanvasLayer e não herdam o tema (antes disso, janelas abertas na luta saíam no tema claro). Interruptores têm par claro e escuro (`UIKit.install_switches`).

**Contraste.** Todas as cores de texto passam de 4,5:1 sobre o fundo e os cartões nos dois modos (medido com a fórmula do WCAG): no claro `L_DIM` #5C5C5C, `L_RED` #C40A0A, `L_GREEN` #0E6B30, `L_LOSS` #A3101A, `L_BLUE` #1A55AD, `L_ORANGE` #934A00 e a escala de `attr_color`; no escuro `D_DIM` #A39C93, `D_RED` #FF6B72 e o destaque `D_ACCENT` #FF5A5A para texto. Chapas com letra branca (botão principal, chip escolhido, quadrados do Combate, ícones da coletiva) usam `L_RED` nos dois modos.

**Coletiva** (`Press.presser_options`). Cada postura tem uma lista geral e listas por contexto (adversário esquentado, campeão, luta em casa, veterano, vindo de derrota, de luta agarrada ou de trocação, o seu lutador esquentado); a luta sorteia uma frase fixa pelo hash, preferindo o contexto 7 em 10 vezes (`_line`). As falas do adversário ganharam mais variações. As opções viraram cartões com ícone (escudo, raio, luva), o nome em caixa alta, a frase grande e os efeitos antes da escolha (`fx`, em chips verdes e vermelhos). 30 falas novas nos seis idiomas; o russo evita concordância de caso em volta do nome, o chinês só usa caracteres do recorte.

**Verificação.** `check_scripts` 278, 0 erros; capturas `page_shots_runner` e `menus_shots_runner` com `--escuro` e sem, em 780x1688 e 720x1280.

## Rodada 53 de 09/12/2026 — Noite de Luta 1.39.0 (versionCode 67): retratos com cara de foto oficial de atleta

**Pedido do dono.** "deixar os retratos mais proximo dos lutadores ali do UFC em questão de estética, iluminação, sombra e textura... Melhorar muito os cabelos e barbas também! e os rostos também!". Parte da 1.36.0 (PR 95, que já tem a interface da 1.35.0); 1.37.0 e 1.38.0 são de outras frentes. Cache 25.
- **Revelação de foto:** `assets/portrait/photo_grade.gdshader` (lê a tela, `blend_disabled`, mantém o alfa): microcontraste nos meios-tons, curva em S, meios-tons um pouco dessaturados, sombra levemente fria, grão fino. Entra no SubViewport do cache (`Portraits.photo_grade(px)`, raio 0,6% do lado, menos forte nas miniaturas). As folhas de `tools/face_sheet.gd` aplicam a mesma revelação (`FS_RAW=1` mostra o desenho cru). O `BodyView` (corpo inteiro) não passa por ela.
- **Luz de estúdio:** no rosto (`FaceShade`) a luz principal vem da frente e de cima (prato de beleza), o rosto cai para os lados e as duas barras de recorte ficam bem mais fortes; brilho de suor maior nos pontos altos. Recortes quase brancos (`RIM_RED`/`RIM_BLUE`, antes vermelho e azul de cartaz) e mais fortes no tronco, que também cai para os lados. Fundo de palco quase preto e neutro, com halo cinza atrás da cabeça.
- **Pelos:** fios da barba mais numerosos e finos, cada um sumindo na ponta (`_r_polyline_colors`), e o lado da luz mais claro; pelos da sobrancelha também afinam na ponta. Textura de afro, puff e franja de fuzz mais fraca no cabelo escuro (virava purpurina cinza com o recorte). Esternocleidomastoide largo e macio (eram duas linhas claras no pescoço).
Sondas: `check_scripts` 0 erros, `identity_probe` falhas=0, `world_sim` 6 semanas sem erro; o caminho real do cache (Portraits.want) testado com fundo transparente.

## Rodada 52 de 09/12/2026 — Noite de Luta 1.36.0 (versionCode 64): golpes reais por estilo, personalidade, trajetórias, histórias e apelidos, com a interface da 1.35.0

**Pedido do dono.** "Better names and better system that create new fighters + better stories + more realistic fighters and 2d", "Mais golpes que existem na vida real e nao tem no jogo também", "Bem mais golpes reais", "Tem que refletir o MMA de verdade", "E os golpes de acordo com o estilo marcial do lutador né e bem mais apelidos" e "Better personality system too". No meio do trabalho: "Pode deixar só no portugues" (o texto novo desta versão não tem tradução nos seis catálogos). Esta versão é a 1.34.0 desta frente somada à 1.35.0 da frente de interface (PR 96, rodada 51), num APK só; temas refeitos com `tools/build_theme.gd` depois da junção.

**Golpes** (engine e palco, como pede a lista do AGENTS). Novos: `chute_pergunta` (chute brasileiro, arma no corpo e vira na cabeça), `chute_interno` (chute por dentro da coxa), `chute_meia_lua` (meia-lua de compasso, mãos quase na lona), `chute_voador` (giratório saltando), `cotovelada_ascendente` (sobe por dentro da guarda no clinch) e `joelhada_coxa` (joelhadas na coxa no clinch). Os dois giratórios estão em `SPINNING`/`Styles.SPIN`; chute brasileiro e de troca podem ser agarrados (`CATCHABLE`). Cada golpe sai mais de quem treina a arte certa (`data/world/styles.json`, multiplicadores por base: capoeira 4× a meia-lua, taekwondo 3× o chute voador e o brasileiro, caratê 2,6× o brasileiro, muay thai e lethwei a cotovelada subindo e a joelhada na coxa, kickboxing holandês o chute por dentro, boxe o cruzado). Também viram golpe marca registrada (`Signature.STRIKE_SIGS`), só para quem vem da escola. Ground and pound (`_gnp`): soco, martelo, cotovelada (onde a regra deixa) e joelhada no corpo na lateral e nos cem quilos, sorteados pelo sorteio da luta, com narração própria; o palco desenha cada um (`b["gk"]`).

**Personalidade** (`Persona`). Sete traços novos: estrategista (+3 de QI na luta), matador (+2,5 de potência, -2 de defesa, vai na cabeça, nocaute rende mais fama, aceita mais luta), cauteloso (+3 de defesa, -1,5 de potência, plano no contra-ataque, quase não tenta golpe bonito, aceita menos luta de última hora), rato de academia (treina 10% melhor, chega com mais fôlego, se machuca 35% mais no treino), baladeiro (treina pior, sofre na balança, a torcida gosta mais), leal (renova mais fácil, reclama metade da divisão da bolsa) e líder (a equipe inteira treina 4% melhor, conta feita uma vez por semana). O plano do corner (`FightPlan._school` → `Persona.plan`) e a escolha de golpes (`Persona.strike_k`) seguem o temperamento; o showman tenta 1,8× mais golpes bonitos (`Persona.FLASHY`). Novos pares que não combinam em `CLASH`, novas mudanças anuais em `evolve` (baladeiro que sossega, matador que apagou demais e fica cauteloso, veterano que vira líder). A ficha mostra até três frases do jeito dele (`Persona.temper_lines`, só o que foge do comum) no cartão da história. `tools/persona_probe.gd`: em 52 semanas, o matador vence 35% por nocaute e o estrategista 60% por decisão.

**Trajetória até o MMA** (`Trajetoria`, `Fighter.path` = "tipo:prestígio", salvo como `tj`). Seleção nacional (com Olimpíada para as artes olímpicas), wrestling universitário americano, estádio de muay thai e kickboxing (Tailândia com dezenas de lutas), faixa-preta de competição, prodígio, quem chegou tarde vindo de outro esporte (futebol no Brasil, futebol americano nos EUA, rúgbi na Oceania, beisebol no Caribe, críquete na Índia...) e quem veio da rua. Sorteada na geração com o sorteio do próprio lutador (não mexe no `w.rng`); mexe no perfil (o wrestler de seleção derruba e troca mal, quem veio do futebol tem corpo e menos técnica) e devolve o nível de antes. Save antigo sem caminho deduz um só para o texto.

**Histórias** (`Bio.lines`, `data/world/bio.json`). Frases do caminho (`paths`, por prestígio), 10 trabalhos, 4 motivações, motivações de novato e de veterano (`drive_young`, `drive_vet`), 8 manias, viradas na vida (`turn`) e família (`family`). Os 19 países que não tinham cidade (Cazaquistão, Uzbequistão, Tailândia, Cuba, Filipinas, Índia...) ganharam lista em `homes[país]["*"]` (só para o lutador, não mexe em equipes nem eventos).

**Apelidos** (`Apelido`, `data/world/mma.json › nick_ctx`). 538 apelidos novos nas listas, e apelidos de verdade: diminutivo do nome (Dudu, Zé, Chuy, Pancho, Lupita, Bia), aumentativo de grandão (Marcão, Paulão, "Big Mike"), gentílico da cidade (Baiano, Mineiro, Gaúcho, Manezinho, El Tapatío, La Chilanga) e o apelido que a torcida dá depois de vitórias pelo jeito de vencer (`Apelido.after_win`: Mão Pesada, Estrangulador, Canela de Aço, El Tractor, Iron Chin...), com notícia. Antes só ganhava apelido quem já nascia profissional. Brasileiros e hispânicos recebem menos apelido em inglês; a cultura rioplatense agora usa a lista em espanhol (estava em português). Tirei Alemão, Japa e Galego da lista sorteada (apelido de aparência sorteado para qualquer um).

**Verificação.** `check_scripts` 278 scripts, 0 erros (antes e depois da junção); `world_sim` 52 semanas como empresário e como presidente, antes e depois da junção; `feet_scan` 20.738 quadros, 0 pés para trás; `fight_soak` 4.800 lutas (KO 17,9%, TKO 9,4%, finalização 20,8%, decisão 50%); `grind_probe` 104 semanas (disciplinados +0,31 de teto); `persona_probe` 52 semanas (63 apelidos dados pela torcida; 43% dos profissionais com apelido no começo). `tools/name_sample.gd -- --n=40 --bio [--nation=BRA]` mostra nomes, apelidos e histórias. Imagens em `imagens/1.36.0/`. Nada testado em celular de verdade.

**Falta.** Pedido seguinte do dono: "Faça as ring girls tbm, com corpos esculturais e bonitas de vdd" (no intervalo dos rounds da luta 2D, mulheres adultas e atléticas de top e short com a marca do evento, segurando a placa do round, sem nudez). O texto novo da 1.34.0 está só em português, por pedido dele.

## Rodada 51 de 09/12/2026 — Noite de Luta 1.35.0 (versionCode 63): interface no estilo de um site de liga grande e o dia de luta

**Pedido do dono.** "Melhorar e remodelar a UI para ficar mais proxima disso https://www.ufc.com.br/, incluindo o Combate", com: menos cara de IA e mais de empresa (EA, Sports Interactive), hierarquia clara, navegação intuitiva, pouco atrito entre ações, retorno forte a cada decisão e tela pequena usável. Depois: "É para ficar MUITO mais proxima daquilo" e "Better presentation and fight day experience too". Feito a partir da 1.33.0 (PR 95) em paralelo com a 1.34.0 da frente 2.0; por isso 1.35.0, código 63. Só o site como referência de estilo: nenhum logo, marca ou arte de lá.

**Paleta e tema** (`scripts/ui/ui_colors.gd`, `tools/build_theme_runner.gd`). Menus claros: fundo `L_BG` cinza bem claro, cartões brancos com sombra curta, tinta quase preta, vermelho de ação `L_RED` (`ACCENT` e `GOLD` apontam para ele no claro; `ON_ACCENT`/`ON_GOLD` brancos), verdes e laranjas mais escuros para ler no branco (`attr_color` também). `UIColors.set_dark(bool)` troca a paleta inteira; no escuro o destaque também é vermelho (`D_ACCENT`), o amarelo ficou só em cinturões e arte. O gerador do tema faz dois arquivos: `main_theme.tres` (claro, o do projeto) e `dark_theme.tres`. Botões retos: principal vermelho chapado que afunda ao apertar, secundário com contorno preto, chip escolhido preto, aba ativa com régua vermelha. `CardHighlight` no claro é papel branco com régua vermelha grossa à esquerda; variação nova `InkBand` (faixa preta). Títulos em Saira peso 820, largura 72.

**Telas de noite no escuro** (`UIManager.DARK_SCREENS` = luta, gala, menu, noite do presidente). `_instance` troca a paleta antes de montar a tela e põe o tema escuro nela; `_apply_chrome` troca de volta para a tela que aparece. `main.gd` acende o fundo da noite e escurece a barra de cima só nelas; a cápsula do caixa acompanha (`TopBar.set_state`).

**Faixa preta no meio da tela clara** (`UIKit.ink_card(build)`): monta o conteúdo com a paleta e o tema escuros e devolve a faixa preta com filete vermelho em cima. Usada na luta da noite e na próxima luta do Início, na capa do Combate e na página da noite antes da luta.

**Combate** (`combate_screen.gd`). Cabeçalho preto com o nome em branco e régua vermelha; manchete em faixa preta com rosto ou encontro, tipo em vermelho e título grande em maiúsculas; as outras matérias numa lista preta numerada (número branco em quadrado vermelho, tipo em cinza, título em maiúsculas, fio vermelho entre elas); peso por peso com número grande, categoria em vermelho, nome em maiúsculas e o rosto grande à direita.

**Retorno das decisões** (`UIManager.toast`). Faixa preta com régua e ícone na cor do resultado (visto verde = feito, cruz vermelha = não deu, "i" = neutro), entra descendo com um tranco curto e, no celular, vibra de leve (18 ms bom, 40 ms ruim; desliga com "reduzir movimento"). `_ink` deixa o texto dos avisos branco no claro. Cabeçalho de seção com fio cinza fino e a marca vermelha; barra de baixo branca com a régua vermelha na aba ativa (sem o facho no claro); interruptores vermelhos.

**Dia de luta.** Página da noite (`fight_plan_screen.gd`): faixa preta com "Hoje · cidade", o nome da noite grande, categoria e rounds e os dois frente a frente; embaixo o "Plano de jogo" (leitura do técnico e o plano) e o botão "Entrar no octógono". Resultado (`fight_screen._show_result`): placa com a régua na cor do corner de quem venceu, o rosto, "Vitória da sua equipe" / "Derrota" / "Vencedor", o nome grande e como acabou; para a sua equipe, os três números lado a lado (para a academia, cartel, ranking).

**Texto novo** nos seis idiomas: "Entrar no octógono", "Mudar o plano e ver a pesagem", "Hoje · %s", "Plano de jogo", "Vitória da sua equipe", "Vencedor" (caracteres do chinês já no recorte).

**Verificação.** `check_scripts` 274 scripts, 0 erros; `world_sim` 52 semanas como empresário e como presidente; capturas `ui_shots_runner` (empresário e `--part=luta`), `page_shots_runner` (agora com o Combate), `events_shots_runner`, `menus_shots_runner` em 780x1688 e 720x1280 (360 dp de largura), olhadas uma a uma. Imagens em `imagens/1.35.0/` dos arquivos do projeto, com antes e depois. APK assinado com a chave estável (SHA-256 9315de2c...). Nada testado em celular de verdade.

**Falta.** Telas menos usadas foram vistas só nas capturas das ferramentas (assistente, negócios, visual, história); alguma cor fixa pensada para o escuro pode ter sobrado nelas. A 1.34.0 da frente 2.0 precisa ser juntada com esta antes do próximo APK consolidado (conflitos esperados só em versão, este diário e nos JSON de tradução).

## Rodada 50 de 09/12/2026 — Noite de Luta 1.33.0 (versionCode 61): clinch de verdade, golpes pesados, golpes novos, nocaute e treino duro

**Pedido do dono.** "Clinch, arqueada e eles se segurando ainda é muito irrealista no 2D, melhore isso e adicione mais golpes, da para melhorar muito o chão também. soco e chute fraco ainda. e melhorar nocautes + hard work sometimes pay off too, not only talent. make it realistic + eventually generational fighters, but i think hthis happen already right?"

**Luta 2D** (`scripts/ui/fight2d/fight_stage_2d.gd`).
- **Clinch**: os dois se inclinam um no outro (tronco 30°, quadril recuado, cabeças encostadas) a uma distância de 2,05 U; no clinch tailandês (`_plum`) quem segura fica alto e quem é segurado dobra (tronco 40°, cabeça baixa) com as mãos no braço e na cintura de quem segura; lutadores de luta agarrada ficam mais baixos (pegada de cintura).
- **Golpe pesado**: a reação (`_react`) cresce com o dano (`pw` de 0,7 a 1,9): cabeça que vira de lado nos ganchos, chutes altos e cotoveladas; corpo que dobra no golpe na linha da cintura; perna que cede no chute baixo. Pausa de impacto maior no golpe forte e também no médio; tranco da câmera (`_kick_v`) e soco de tela acima de 0,35 de dano.
- **Golpes novos** (engine e palco): `gancho_tras` (cruzado de direita), `chute_troca` (switch kick no fígado) e `chute_frontal_rosto` (raro, exige técnica como os giratórios). Entraram em `FightEngine.STRIKES`, `POOL`, `FOLLOW`, `STRIKE_NAMES`, narração, `Signature.NAMES` (não em `STRIKE_SIGS`, para não mudar a marca registrada de quem já existe), e no palco em `STRIKE`, `MOVES`, `CONTACT`, `KICKS`, `LEG_FREE`. Caso `golpes4` em `tools/fight_strip.gd`.
- **Chão**: o ground and pound varia por lance (`_gnp`, variante pelo hash do instante): soco, cotovelada curta (cotovelo sobe e desce) e martelo.
- **Nocaute**: o "braço travado no ar" (resposta de esgrima) agora é um braço só e dura de 1,3 a 2,6 s; depois ele desaba mole. Cruzado de direita derruba de cara; chute de troca e frontal no rosto, de costas.

**Treino duro também rende** (`Development._grind`, chamado no fim de `_train`). Quem tem menos de 31 anos, está a 3 pontos do próprio teto e é disciplinado (`Persona.profile(f).discipline`) às vezes passa dele: +0,5 a +1,2 de potencial (máx. 96), com chance que cresce com a disciplina, a carga de treino, o técnico, a juventude e o camp. O preguiçoso (disciplina < 0,3) que já chegou ao teto às vezes perde 0,5. Sorteio próprio (`hash(id, semana)`), não mexe no `w.rng`. Notícia para os atletas do jogador. Sonda nova `tools/grind_probe.gd`: em 2 anos, disciplinados +0,29 de teto em média (36 de 160 subiram), médios +0,06, preguiçosos 0. Os fora de série já existiam (amadores com 4% de chance de +20 a +32 de potencial, `fighter_generator.gd`); a sonda conta 32 com teto 90 ou mais.

**Verificação.** `check_scripts` 273 scripts, 0 erros; `world_sim` 52 semanas como empresário e como presidente; `feet_scan` 20.738 quadros, 0 pés para trás; `fight_soak` 4.800 lutas (KO 19%, TKO 10%, finalização 21,5%, decisão 47,9%); `grind_probe` 104 semanas. Tiras olhadas: clinch, troca, golpes novos, chão, nocaute. Imagens em `imagens/1.33.0/`. Nada testado em celular de verdade.

**Falta.** Pedido seguinte do dono (para a 1.34.0): "Better names and better system that create new fighters + better stories + more realistic fighters and 2d" e "Mais golpes que existem na vida real e nao tem no jogo também".

## Rodada 49 de 09/12/2026 — Noite de Luta 1.32.0 (versionCode 60): versão unificada, luta 2D de transmissão e primeira luta mais cedo

**Pedido do dono.** "Resolve tudo e siga o handoff do colega + melhorar os menus + melhorar muito luta 2d"; "E lutas ainda começam muito para serem agendadas no inicio do jogo"; sobre a rodada 44 do corpo: "Aqui tem que evoluir DE VERDADE, TIPO MUITO, e a Luta 2d também MUITO MAIS REALISTA, animações, gráficos, texturas, movimentos, sombras, iluminação"; "cortes de camera tbm... socos e chutes que encaixam melhor, jogo de chão mais realista, luta na grade mais realista, danos mais realistas, texturas melhores"; "Quando está no UFC, abertura e transmissão igual o UFC"; "Dps que terminar tudo quero o apk novo consolidado".

**O que esta versão junta** (branch `claude/project-thread-cbowjz`, um PR só para a main): a 1.28.0 (PR 87) com o corpo em andamento, o salto visual da 1.24.1 (PR 85: tema com placas em degradê, botão amarelo com lábio, títulos com marca amarela, arena nova), o mundo mais vivo 1.29.0 (PR 91), os atributos realistas 1.31.0 (PR 92) e os retratos 1.28.1 a 1.28.5 (PR 90). Conflitos resolvidos: versão, este diário, chaves novas dos dois lados nos JSON de tradução, `_swoop` (ficou a versão dos retratos, a da 1.24.1 também refazia a franja) e `Portraits.VERSION` 24 (acima do 23 de quem instalou a 1.28.5). As rodadas 44 a 48 abaixo são das outras frentes, na ordem em que entraram. **Regra para as frentes paralelas:** versionCode sempre acima do maior já entregue ao dono.

**Luta 2D em camadas** (`scripts/ui/fight2d/fight_stage_2d.gd`, `stage_fx.gd` novo, classe `StageFX`). Filhos internos do palco, nesta ordem: fundo (torcida, grade de trás, lona) numa `PaintLayer`; `BackBufferCopy`; foco raso na torcida (`StageFX.DOF`: `y_feet`, `y_base`, `y_top`, até 2,6 níveis de mip); atores numa `PaintLayer` com `StageFX.ACTORS` (luz de cima que cai com a altura, `falloff` menor no chão; brilho de suor que sobe com os rounds; relevo de anatomia `relief`); `BackBufferCopy`; cor de cinema (`StageFX.GRADE`: bloom em três mips, sombra fria e luz quente, curva em S, vinheta em volta do `focus`, grão). O `_draw` do próprio palco ficou só com o placar e as legendas; `_ci` aponta para a camada da vez. O atlas do Rig2D é reconhecido no shader por `TEXTURE_PIXEL_SIZE.x == 1/896`. Opções › Tela › "Luz e câmera de cinema na luta" (`AppSettings.cinema`, padrão ligado) volta ao desenho simples em celular fraco.
- **Diretor de TV** (`_director`, `_plan`, `_cut`): planos aberto, médio, fechado e pela grade (`_draw_cage_cam`, câmera atrás da tela); só corta entre lances; duração por hash do lance (`_act_n`), sem gastar sorteio; câmera de mão leve (`_handheld`).
- **UFC** (`_ufc()`): placas no estilo da casa (`_plate`), ficha técnica na encarada (`_tape`, `_draw_tape`, chave "FICHA TÉCNICA"), encarada mais lenta, legendas pretas e vermelhas (`_draw_caption`).
- **Golpes que encaixam**: o contato sai da luva ou da canela de verdade (`_strike_tip`), trava curta também no golpe médio, faísca no ponto do impacto.
- **Danos** (`rig2d.gd`): rosto vermelho, inchaço sobre o olho, nariz sangrando, sangue escorrendo até o queixo e o peito; corte no tronco em dois fios escuros finos (antes era uma faixa vermelha larga).
- **Grade**: quem é prensado empurra a grade, que cede (`_fence_bulge`) e balança depois (`_fence_wob`, `_fence_t`); caso "grade" em `tools/fight_strip.gd`.
- **Chão vivo** (`_ground_base`): por cima e por baixo respiram e acertam a base o tempo todo (tronco, cabeça, joelhos).

**Corpo** (rodada 44, itens 1 a 4). `scripts/ui/components/body_view.gd` multiplica o tronco de frente, o braço e a perna por `assets/anatomy/detail.png` (relevo fino do body.png do MakeHuman, 128 = neutro, `tools/bake_detail.py`), na fileira do físico (`_drow`: sexo e definição pela musculatura e gordura). Shorts e tronco delas corrigidos (cós na malha, trapézio em rampa), calça que veste a perna nova (`_clothes` com `leg_shapes`). `tools/body_sheet.gd --outfits=1,2,3,4,5,6` mostra o mesmo lutador com cada roupa. **Boneco da luta e dos menus** (item 5, parte): o mesmo relevo em `assets/anatomy/detail_rig.png` (as seis colunas do body.png que o Rig2D usa, contido, sem o recorte do ombro) pelo shader dos atores; sulco escurece, alto do músculo clareia sem estourar pele clara. `FighterStage` (menus, cartaz, ficha) usa o mesmo shader com a luz de cima (`lift` 1, sem suor).

**Primeira luta mais cedo** (`scripts/systems/matchmaker.gd`, `signing.gd`). A CPU enchia os cards de 2 a 8 semanas à frente toda semana, então a única vaga das propostas do jogador era a semana 9: toda luta da equipe saía nove semanas depois da proposta (e a primeira de quem acabava de assinar, perto de três meses depois). Agora cada noite guarda uma vaga até duas semanas antes, ou enquanto houver proposta do jogador para ela (`house_slots`; presidente não guarda). Quem assina já recebe a proposta da primeira luta (`first_offer`, na noite mais próxima que tenha adversário) e, até lutar pela equipe (`first_for_team`), a proposta da semana não depende do sorteio. Sonda nova `tools/first_fight_probe.gd`: primeira luta de quem assina caiu de 11,7 para 4,3 semanas em média; 4,7 lutas por atleta no primeiro ano; o mundo segue com mediana de 10 semanas entre lutas (`career_probe`).

**Verificação.** `check_scripts` 273 scripts, 0 erros; `world_sim` 52 semanas como empresário e como presidente; `feet_scan` 20.618 quadros, 0 pés para trás; `fight_soak` 400 lutas; `first_fight_probe` e `career_probe` 52 semanas; tiras da luta (troca, chão, clinch, grade, dano, intro do UFC) e capturas dos menus olhadas. Imagens em `imagens/1.32.0/`. Nada testado em celular de verdade.

**APK.** Assinado com a chave de teste estável do dono (fora do git). Quem instalou um APK das Actions (chave de debug nova a cada execução) precisa desinstalar uma vez; daqui em diante as versões assinadas com a chave estável instalam por cima.

**Falta.**
1. Teste em celular de verdade, principalmente o custo das camadas e da cor de cinema em aparelho simples (a opção desliga).
2. Formas do boneco da luta (`_leg`, `_arm`, `_torso`, tabelas de `_profile` do `rig2d.gd`) com o mesmo cuidado do corpo da pesagem; nesta versão ele ganhou só o relevo, a luz e os danos.
3. Texto novo do mundo vivo (rodada 44 da outra frente) só em português.
4. Menus: entrou o tema da 1.24.1 e os bonecos com luz e relevo; o resto das telas não mudou nesta rodada.

## Rodada 44 de 09/12/2026 — Noite de Luta 1.29.0 (versionCode 54): mundo mais vivo e parecido com a vida real

**Pedido.** "Uma frente nova só para deixar o mundo mais vivo e mais semelhante a como é na vida real de vdd", e depois: "melhorar bastante o noticiário", "as relações entre os lutadores [...] tipo os caucasos msm tem [...] ou a Fighting Nerds", "melhorar os logos de academias, deixar elas mais realistas" e "o universo fora do UFC tem que ser mais realista tbm". Feito em cima da 1.28.0 (PR #87). Equipes e pessoas reais só serviram de modelo: tudo no jogo é fictício.

**Vida fora do octógono** (`scripts/systems/vida.gd`, `Fighter.vida`, salvo em "vida"). Todo mês, cada profissional tem uns 5% de chance (7% para quem tem nome) de um acontecimento, sorteado pelo jeito e pela fase de cada um: casamento, filho, faixa preta (jiu-jitsu, judô, caratê ou taekwondo, +1 em dois atributos da arte), luto, delegacia (briga, que pode virar suspensão, ou trânsito), polêmica nas redes (imagem cai, fama sobe, pode acender rivalidade), vídeo viral, projeto social, infecção de pele pega no tatame (`Health.INJURIES["infeccao"]`), um mês treinando fora para fechar o buraco do jogo (Tailândia, Holanda, Daguestão, Rio...), patrocínio grande (a comissão entra no caixa do empresário), luta de boxe (só para quem tem muita fama: some cinco meses, a luta acontece 12 semanas depois e paga bolsa), greve por bolsa (campeão ou top 5 que é mercenário fica 10 a 20 semanas parado), academia própria e formatura. Na equipe do jogador, filho e luto na semana da luta, delegacia (advogado de 15 mil corta a suspensão pela metade), proposta de boxe e a volta de um aposentado viram decisões com prazo (`Decisions`, tipo "vida", remetente "Assessoria"). Sorteio próprio (semente + semana + lutador).

**Depois da carreira.** Quem para segue um rumo (`Vida.on_retire`): técnico (entra no mercado de staff da academia, com o nome e o rosto dele, `s["ex"]`), comentarista (dá palpite nas prévias do Combate, a bancada reveza entre os quatro mais conhecidos), dono de academia ou negócios. Entre 40 e 170 semanas depois, quem tem nome e até 41 anos pode voltar (uns três por cada dois anos de mundo).

**Laços.** Irmãos: 2,5% do mundo novo e 5% da safra mensal nascem irmãos (mesmo sexo, país e origem) de alguém que já luta, com sobrenome, cidade e equipe dele; irmãos não se enfrentam (`Matchmaker.face_reason`). Quem é do Daguestão ou da Chechênia não aceita lutar com alguém da mesma terra, fora de disputa de cinturão (`Vida.CLAN`). Treinador principal de cada equipe (`Vida.head_coach`: nome fixo por equipe; na do jogador, o técnico contratado). Depois de cada luta (`Vida.after_fight`), o companheiro de equipe da mesma categoria quer cobrar a derrota (rivalidade), o cinturão novo levanta a moral da academia inteira e a derrota de um irmão pesa no outro. Ficha: cartão "Laços" com o logo da equipe, o treinador, irmãos, companheiros e conterrâneos (cada nome abre a ficha). A história do lutador traz a vida fora do octógono (`Bio.timeline`).

**Calendário de verdade** (`Calendar._lgc`, `Vida.FIXED`, `Vida.holiday`, `Vida.ufc_city`). Sem UFC entre 21 de dezembro e 3 de janeiro. Datas fixas numeradas: Semana Internacional da Luta em Las Vegas (julho), Noche na Cidade do México (setembro), Abu Dhabi (fim de outubro) e Nova York (começo de novembro). Quase metade das Fight Nights em Las Vegas. Ramadã (`Vida.in_ramadan`, começa em 8 fev 2027 e anda um ano lunar): quem é muçulmano praticante (pela cultura do nome) não luta nessas semanas (`Matchmaker.can_fight_on`), e o Combate avisa quando começa.

**Fora do UFC** (`mma.json › national_promos`, `Calendar._regional`, `Promotions.profile`). Os eventos regionais saem de promoções de cada país, fictícias, numeradas há anos e quase sempre na sede: Amazônia Fight (Manaus), Arena Nordeste de Lutas, Paulista Combat League, Proving Grounds FC (Houston), Kingdom Cage (Londres), Arena Wojowników (Varsóvia), Kavkaz League (Makhachkala), Tenka Fighting e Shinsei Ring (Japão, em ringue), Jaula Azteca e outras, 40 ao todo em 28 países. A tela do evento mostra "Desde 2003 · Manaus".

**Noticiário** (`scripts/systems/noticiario.gd`, roda no começo da edição do Combate). Notícias novas: o resumo de cada noite do UFC (principal e quem mais venceu no card, quantas acabaram antes do gongo), "Pelo mundo" (a noite do circuito continental e a promessa invicta da semana nas promoções de cada país), "Luta marcada" (cinturão, luta principal e dois do top 10, até cinco por semana), "Ranking" (novo desafiante número 1, quem entrou no top 5) e "Fora da luta" (quem saiu de uma luta do UFC que importa, em `Career.cancel_bout`). Matérias novas: "A noite" (o pay-per-view luta por luta), "Coluna" (a cada quatro semanas, quem merece a próxima chance contra o campeão) e "Vida" (a volta, a luta de boxe, a greve, a delegacia). Prévias com a data especial e o palpite do comentarista; resultados com quem estava no córner (irmão, treinador, companheiro). No Início só entra do noticiário o que é grande; o resto fica no Combate.

**Logos das academias** (`TeamBadge`). Símbolo pelo nome da equipe (coroa, asas, garras, raio, montanha) ou, sem pista, louros, estrela, luva ou octógono; logo grande com o símbolo em cima e a sigla numa faixa; selo redondo de 72 px para cima com o nome em arco em cima e a cidade embaixo; fio de acabamento na segunda cor, como patch bordado. `tools/badge_sheet.gd` desenha as equipes de um mundo.

**Ferramentas.** `tools/vida_probe.gd` (acontecimentos por tipo, rumos, voltas, cidades do UFC, Ramadã, técnicos ex-lutadores, matérias), `tools/badge_sheet.gd`, `tools/v129_shots_runner.gd`. Action `apk-noite-de-luta-1.29.0.yml`.

**Verificação.** 266 scripts sem erro. `vida_probe` 104 semanas como empresário: ~800 profissionais, 242 casamentos, 233 filhos, 77 faixas pretas, 6 lutas de boxe, 4 greves, 3 voltas, 50 noites do UFC (13 em Las Vegas), 9 semanas de Ramadã com 49 lutadores jejuando. `world_sim` 52 semanas como presidente com o save recarregado. Save da 1.28.0 (semana 12) abriu e andou 16 semanas.

**Pendente.** Texto novo só em português (como pedido para as versões do UFC). Teste em celular de verdade. APK com a chave de debug: desinstalar a versão anterior antes.

## Rodada 45 de 09/12/2026 — Noite de Luta 1.31.0 (versionCode 56): atributos realistas

**Pedido do dono.** "Deixar sistema de atributos dos lutadores mais realista e condizente com a vida real". Feito em cima da 1.28.0 (branch `claude/project-thread-r04llf`, a partir do PR 87, já com a rodada 44 do corpo em andamento). Número 1.31.0 para não colidir com a 1.29.0 (mundo vivo, PR 91) e a 1.30.0 (luta 2D), que correm em paralelo; quem integrar escolhe o número final.

**O que estava irreal** (medido com a sonda nova `tools/attr_probe.gd`):
- Queixo e coração saíam do nível. A safra nova nasce amadora (nível 36 a 56) e queixo não se treina, então em três anos de jogo os profissionais de 18 a 22 anos tinham queixo médio 42 (os veteranos, 58): a nova geração inteira com queixo de vidro.
- Velocidade, força e QI cresciam no treino no mesmo ritmo da técnica (+6,5 de velocidade e +8 de QI por ano dos 18 aos 21).
- Envergadura, altura e peso natural não mexiam em atributo nenhum (correlação 0,0).
- Mulheres com potência quase igual à dos homens do mesmo peso.
- O ajuste fino do nível empurrava todos os atributos juntos: só 4 de 200 lutadores de nível 75+ tinham algum ponto fraco abaixo de 45.

**Novo `AttrModel`** (`scripts/systems/attr_model.gd`):
- `gene(f, k)`: queixo, coração, velocidade e potência de nascença, fixos pelo lutador (rng próprio, não gasta o do mundo). No sorteio (`roll_innate`) o nível pesa 0% no queixo, 15% no coração, 45% na velocidade e 50% na potência; o ajuste fino do nível em `FighterGenerator._make_attrs` mexe nesses só nessa proporção. Mulheres −4 de potência.
- `body_mods(f)`: envergadura acima da altura ajuda mãos, movimentação e defesa; o alto da categoria chuta e faz clinch melhor e é mais fácil de derrubar; quem anda acima do limite é mais forte, bate um pouco mais e cansa um pouco mais.
- `TRAIN_K` e `train_k(k, idade)` em `Development._train`: técnica 1,05; cardio 1,3; força 0,8 (metade depois dos 27); velocidade 0,3 (0,12 depois dos 26); potência 0,4; QI 0,35. `innate_cap` limita velocidade e potência perto do que ele nasceu com.
- `after_fight` (chamado em `Career` depois de `Health.after_fight`): QI vem das lutas (mais nas primeiras 8, mais contra gente melhor e em luta longa); derrota ensina 45% das vezes (finalizado → defesa de finalização; derrubado 3+ vezes → defesa de queda; nocauteado → defesa em pé; controlado 4+ min → jogo por baixo); quem caiu ou quase apagou e venceu ganha coração. Causa nova `luta` ("Lição da luta") no histórico de evolução, nos seis idiomas.
- `idle_week`: lesionado perde fôlego aos poucos (volta rápido no treino).
- O ganho de QI "de experiência" aleatório do `_age` caiu pela metade (agora vem das lutas).
- Save antigo: `GameWorld.attr_v` (chave `attr_v`); abaixo de `AttrModel.VERSION`, `migrate` dá queixo e coração de nascença a quem tem até 12 lutas (menos o dano e os nocautes que já levou). Ninguém perde ponto.

**Depois** (sonda, semente 2027): 3 anos de mundo com queixo de 61 em todas as idades; velocidade cresce +1,8/ano nos novinhos e cai a partir dos 28; nível dos jovens sobe no mesmo ritmo de antes (+5,3/ano aos 18-21); potência delas 48 a 54 contra 55 a 67 deles; 22 de 200 da elite com um ponto fraco abaixo de 45. `fight_soak` 300 lutas por categoria: nocaute de 22% (mosca) a 48% (pesado) nos homens e 13% a 18% nas mulheres, perto do UFC real.

**Verificação.** `check_scripts` 263 scripts, 0 erros; `world_sim` 52 semanas como empresário e como presidente, com save recarregado; migração testada com save sem `attr_v`. Nada de rig ou palco mudou (sem `feet_scan`). Nada testado em celular de verdade.

## Rodada 44 de 09/12/2026 — corpo da pesagem (em andamento, sem versão nova)

**Pedido da dona** (com a imagem do corpo de frente da pesagem): "Conseguimos caprichar e melhorar o corpo e a textura e a morfologia desses bonecos? Em todos pesos e feminino e masculino?" A dona pediu para parar no meio e deixar a passagem pronta. Nada disto tem número de versão nem APK: o commit leva `[skip ci]` para a Action da 1.28.0 não gerar um APK com o trabalho pela metade. A 1.28.0 (rodada 43) continua sendo a versão entregue.

**Feito, só em `scripts/ui/components/body_view.gd`** (o retrato e o rig não mudaram; `Portraits.VERSION` fica igual).
- `_limb` virou casca de `_limb_mesh(eixo, fora, dentro, ...)`: o membro tem contorno de fora e de dentro próprios, em linhas [y, meia largura]. Com `shaped` o contorno já traz os músculos (sem o inchaço genérico das bordas) e a malha é mais fina (48×12).
- **Pernas** (`_leg_rows`): coxa com vasto lateral alto por fora e vasto medial em gota por dentro logo acima do joelho, joelho ósseo (cresce pouco com a coxa e mais com a gordura), panturrilha lateral mais alta que a medial, tornozelo que abre nos maléolos. Relevo novo em `_limb_relief` (tile 5, usa `_tk`, a altura do joelho na malha): sulco do sartório, patela e tendão, tibial, gastrocnêmios, maléolos. Nos homens a coxa ficou 8 a 14% mais grossa (`thigh *= 1.08+0.06*mus`) e a base um pouco mais fechada (`stance_x` 0,37 da envergadura de ombro, era 0,40). Pesado e gordo têm perna mais lisa (`drop`).
- **Braços** (`_arm_rows`): agora desenhados depois do tronco (de frente o braço fica na frente do dorsal). Deltoide redondo que começa na linha do trapézio e afina na inserção, bíceps por dentro, braquial por fora, braquiorradial e flexores no antebraço. Relevo do tile 4 usa `_te` (altura do cotovelo). `_arm_shadow` escurece o tronco junto da borda de dentro do braço (axila e dorsal).
- **Tronco masculino**: o trapézio desce em rampa do pescoço até o acrômio (`acr`), no lugar da "ombreira" quadrada; o pescoço desce um pouco mais (`ys+0,08U`). O feminino ainda usa as linhas antigas.
- **Pele**: `_skin_light` ganhou brilho largo e fraco nos volumes virados para o refletor e luz de recorte no lado da sombra; `_skin_tone` deixa joelho e cotovelo mais rosados, canela e antebraço de fora um pouco mais escuros e o lado de dentro dos membros mais claro.
- **Shorts das lutadoras** (`_shorts_fem`): uma peça só, que segue o maior entre o quadril e a coxa e abre na virilha pela borda de dentro da coxa (antes era um bloco de quadril com dois canos por baixo). Barra sobe um pouco do lado de fora. Recebe as formas das pernas (`leg_shapes`), não mais `leg_cl`/`leg_wd`.
- `tools/body_sheet.gd` aceita `--divs=M61,M77` para escolher categorias.

**Imagens** em `imagens/corpo-em-andamento/` (antes e depois, homens M61/M77/M93/M120 e mulheres F52/F57/F61/F66, Brasil). Para refazer:
`xvfb-run -a -s "-screen 0 1600x1000x24" godot --path . --resolution 1500x900 --script res://tools/body_sheet.gd -- --out=/tmp/corpos.png --h=820 --nations=BRA --divs=M61,M77,M93,M120` (com `--fem --divs=F52,F57,F61,F66` para elas). O sorteio é fixo, então antes e depois mostram as mesmas pessoas.

**Falta, na ordem.**
1. Shorts das lutadoras: o cós ficou um retângulo mais largo que o quadril no alto (ver `mulheres_depois.png`); fazer o cós seguir a mesma borda da malha. Conferir os três comprimentos de `kit_cut`.
2. Tronco feminino: trapézio em rampa até o acrômio como no masculino (as linhas `rows` do `if fem`) e conferir o alto do deltoide com as alças do top.
3. Roupas por cima (`_clothes`, `Wardrobe.outfit` 1 a 6: camiseta, agasalho, calça): o braço agora vem depois do tronco e a camiseta é desenhada por cima de tudo; conferir na tela de visual se a manga e o tronco da roupa ainda cobrem o braço novo direito. Calça (modos 5 e 6) ainda usa `leg_cl`/`leg_wd` antigos.
4. Retoques vistos na última folha: sombra do joelho um pouco manchada em quem tem pouca gordura (M61); braço do pesado (M120) meio inchado; revisar todas as categorias (`--divs` vazio) e outras nações (pele clara e bem escura).
5. Mesmo cuidado no boneco da luta 2D (`scripts/ui/fight2d/rig2d.gd`: `_leg`, `_arm`, `_torso`, tabelas de `_profile`). Ainda não começou.
6. Fechar como 1.29.0 (versionCode 54): `project.godot`, `export_presets.cfg`, renomear a Action para `apk-noite-de-luta-1.29.0.yml`, rodada nova neste diário, `check_scripts`, `world_sim` 52 semanas, `feet_scan` (e `fight_soak` se mexer no rig), push sem `[skip ci]` e o link do APK no PR 87. Não há texto novo na tela até aqui (nada de i18n).

**Verificação até aqui.** Só `check_scripts` (261 scripts, 0 erros) e as folhas de corpo. Nada testado em celular de verdade.

## Rodada 48 de 09/12/2026 — Noite de Luta 1.28.5 (versionCode 58): corpo, cabelos e barbas bugados, mais olhos, narizes e bocas

**Pedido do dono.** "ja melhore o desenho do corpinho ali dos retratos e capriche mais nos cabelos e barbas bugados" e "adicione mais narizes, olhos e bocas tbm". Cache 23.
- **Traços:** 14 olhos, 14 narizes e 14 bocas novos (`EYE_SHAPES` 46+, `NOSE_TYPES` 48+, `MOUTH_TYPES` 42+, perfis em `ANATOMY_EYES4/NOSES4/MOUTHS4`), com sorteio próprio (`_anatomy_type4`, 25%): quem não cai num tipo novo fica igual. A pálpebra única reta só sai no leste e no centro da Ásia. Nomes traduzidos nas 6 línguas.
- **Barba:** a luz do rosto (`FaceShade._draw`) usa o tom do pelo onde há barba (`PortraitView._beard_cover`); a massa nunca fica bem mais clara que o pelo (acabou a máscara marrom-clara na pele escura); barba por fazer de borda macia e véu mais leve; barba curta cheia mais densa; poros da segunda passada só fora da barba. Bigode afina para os lados, pontas arredondadas, cantos que somem (não mais retângulo).
- **Cabelo:** dreads e tranças viraram tubos com volume e gomos que caem em curva até os ombros (`_loc_tube`; antes bastões retos cortados no queixo); twists também. Fios dos topetes curvos e no tom local (antes retas cinza). Reflexos com `_hl` (no cabelo escuro clareiam menos: sem riscos e argolas cinza). Textura em cor clara entra mais fraca (`_detail`: o loiro virava papel laminado), recorte frio menor no cabelo, franja de fuzz a 0,6. Topete descolorido com transição mais longa. Mulheres: grisalho bem menor (pintam).
- **Corpo:** trapézio em S no corpo de lutador (`_torso_side`), clavículas que acompanham o tronco com a cavidade em cima, placa de anatomia a 0,45 (as dobras dela riscavam o peito).
Sondas: `check_scripts` 0 erros, `identity_probe` falhas=0, `world_sim` 10 semanas sem erro.

## Rodada 47 de 09/12/2026 — Noite de Luta 1.28.4 (versionCode 57): sem cabeçudos nem cabeças miúdas, mais textura

**Pedido do dono.** "Melhorar ainda mais, melhor textura no cabelo pele e barba, melhor rostos e ainda tem cabeçudos ou mini cabeças" (com prints de lutadoras dos EUA e do Brasil). Cache 22. Tamanho da cabeça no quadro varia bem menos (`head_k` 0,96 a 1,03, antes 0,88 a 1,08: os dois extremos lado a lado é que davam "cabeçudo" e "cabeça miúda"); nelas ×0,985 em vez de ×0,96. Delas: pescoço de atleta (`neck_w` +0,06, 0,6 a 0,7; `_neck_cap` 1,0) e ombro no mínimo `s*0,44` (`_body_setup`): a cabeça não fica grande em cima de pescoço fino e ombro estreito. Textura: poros e granulado mais fortes (`ka*1,2`) e uma segunda passada de poros por cima da luz (`FaceShade.paint` alisava as partes claras), fio de cabelo mais visível (`_fiber_surface` 0,34, detalhe da calota 0,3, mechas longas 0,32/0,4), barba com mais fio (0,42 e detalhes 0,5). Tranças nelas com peso menor (240/241/242/244): saíam demais. Sondas: `check_scripts` 0 erros, `identity_probe` falhas=0, `world_sim` 10 semanas sem erro.

## Rodada 46 de 09/12/2026 — Noite de Luta 1.28.3 (versionCode 56): rosto menos de desenho

**Pedido do dono.** "Conseguimos melhorar os rostos tbm?". Só luz e desenho (`face_shade.gd`, `portrait_view.gd`), cache 21. Órbita mais funda (`_relief`, 0,26 + 0,08·fundura; mais leve nelas) e arco da sobrancelha um pouco mais alto: o olho não boia mais na pele lisa. Flanco do nariz mais gradual (expoente 1,9, largura ×1,12) e sombra projetada mais fraca (`cast_k` 0,62): o lado do nariz não vira mais dobra de papel. A luz de recorte some embaixo da mandíbula, a borda da sombra e o contorno do rosto pesam menos ali: acabou o contorno claro de adesivo. Olho um pouco mais aberto (`upper_open` até 1,07 do raio da íris), poros um pouco mais visíveis. Sobrancelha delas: sem o reforço dos homens, segunda passada leve (0,2) e `brow_bold` até 0,15.

## Rodada 45 de 09/12/2026 — Noite de Luta 1.28.2 (versionCode 55): menos "cabeçudo", mais variedade

**Pedido do dono.** "Ainda parecem uns cabeçudos e variam pouco... estamos no caminho certo e faltou as mulheres tbm". Cabeça menor no quadro (`HEAD_SCALE` 0,88 → 0,8, centro um pouco mais baixo) e de tamanho próprio por pessoa (`head_k`, menor nos pesados; `BodyView` usa o mesmo fator). Em `_morphology`, sorteios novos no fim (o que existia não muda): comprimento e largura do nariz, largura da boca, lábios, tamanho e distância dos olhos, altura da boca, sobrancelha e orelha. Delas: rosto 3,5% mais estreito, olho 8% mais aberto, cabeça 4% menor, queixo um pouco mais longo, menos bochecha e sobrancelha mais cheia. Sobrancelha: o `FaceShade` clareava o pelo escuro até um cinza de lápis; depois da luz entra uma segunda passada leve (`_brow_k` 0,5, sorteio próprio `face_seed + 7177`) que devolve a cor. Limites para o `identity_probe` (largura ≥ 0,662, nariz longe da boca). Cache de retratos 20.

## Rodada 44 de 09/12/2026 — Noite de Luta 1.28.1 (versionCode 54): retratos 2D caprichados

**Pedido do dono.** "Abrir uma frente só para os retratos 2d. Estão bons, mas podemos caprichar bem mais neles, com mais cabelos, barbas, rostos mais realistas, mais variados". Só desenho e catálogo (`portrait_view.gd`, `face_shade.gd`, `face_gen.gd`, `hair_shape.gd`); cache de retratos versão 19.

**Rosto.** Queixo mais largo nos dois sexos (`_hw`: mínimo 0,58 da mandíbula nos homens, 0,5 nelas) e o oval das lutadoras com expoente perto de 2 (com 1,74 fechava em "V"). A borda escura do `FaceShade` perde força embaixo do queixo e a sombra do queixo no pescoço (`_jaw_shadow`) ficou mais forte e mais longa: o queixo não parece mais contornado a lápis. Sulco da bochecha mais leve nelas. Cílios delas: franja de muitos fios curtos (antes, poucos e longos, pareciam patas de aranha). Pele escura com pelo natural claro ganha sobrancelha e barba escuras.

**Barba.** O recorte da boca segue o formato dos lábios (em cima o bigode cobre o terço de cima do lábio); a elipse larga de antes deixava um anel de pele clara em volta da boca. Lábio dos homens mais perto do tom da pele, lábio de baixo menos claro. Borda de cima da barba na bochecha irregular e mais macia.

**Cabelo.** Brilho da careca macio (eram duas elipses chapadas, um adesivo oval). Franja de lado (`_swoop`) sem a placa brilhante: brilho numa faixa estreita, borda de baixo que se desfaz e pontas em tufos. Mechas da frente (`locks`) sem contorno escuro, sem a quina na altura do queixo e com pontas desfiadas.

**Catálogo.** Penteados 240 a 244: duas tranças boxeadoras, trança única no meio, nagô grosso para trás, duas tranças com degradê, trança no meio com coque (peça `dutch` com `bn` tranças e `_braid`, que desenha gomos de três mechas). Entram no sorteio delas (`FEM_STYLE_W`) e raramente neles. Barbas 158 a 162: cheia com bigode grosso, curta com bochecha baixa, média com contorno arredondado, cavanhaque largo com bigode, cheia aparada rente. Nomes nos seis idiomas. `tools/look_catalog_sheet.gd -- --hs=240,241 --bd=158 [--fem]` desenha estilos escolhidos; `tools/portrait_pick.gd` desenha grandes os lutadores escolhidos de uma folha por país.

**Traços de origem** (pedido: "os chechenos e daguestaneses tem uma aparencia especifica... asiaticos tem que parecer asiaticos... e melhorar textura"; depois "Tem que fazer a barba dos caucasos"). `FaceGen._regional`, pela cultura do lutador (`look.cu`), sorteio próprio `regiao`, respeita `hc` e `ey` do editor. Daguestão e Chechênia (`dag`, `chech`, `cauc`, `az`): cabelo preto ou castanho bem escuro, barba e sobrancelha da mesma cor (ruivo puxado raro), olho escuro em ~88%, sobrancelha mais grossa, reta e escura (`brow_bold`), nariz mais alto e comprido (40% aquilino), arco da testa mais forte. Barbas novas 163 "Cheia do Cáucaso sem bigode" e 164 "com bigode aparado": cheia, densa, buço raspado, mosca cheia; `grooming` de `dag` e `chech` passa a sortear quase sempre uma delas. Orelha de couve-flor mais comum por lá (`_marks`, mínimo 0,4). Japão, Coreia e China: cabelo preto quase sempre (castanho tingido em 8% dos jovens), sobrancelha reta, mais pálpebra lisa e prega do canto, nariz mais baixo, maçãs mais largas. Máquina em cabelo escuro cobre mais o couro (`_cap_alpha`; antes a cabeça raspada de cabelo preto saía castanha). Rubor do meio do rosto e das bochechas mais contido nos homens (parecia blush).

**Verificação.** 263 scripts sem erro; `identity_probe` 1000 identidades únicas, 0 falhas; `world_sim` 52 semanas. `tools/face_sheet.gd` com `FS_DEBUG=1` imprime cultura, penteado, cor e barba de cada lutador da folha. APK assinado com a chave de teste dos arquivos do projeto (`chave-teste/`), gerado no contêiner (apksigner do uber-apk-signer num SDK mínimo).

**Pendente.** Teste em celular de verdade. Cabelo loiro preso bem rente ainda mostra fios escuros na calota.
## Rodada 43 de 09/12/2026 — Noite de Luta 1.28.0 (versionCode 53): versão final com as três frentes

**Pedido da dona.** "Sim quero a versão final": uma versão só com tudo da segunda leva do UFC. Este branch (`claude/project-thread-1l6sbs`, PR #87) recebeu, por merge, a 1.26.0 (lutas 2D, estilos reais e estilo de jogo, PR #89) e a 1.27.0 (rostos e lutadores, PR #88), as duas feitas em cima da 1.24.0. As rodadas 40 a 42 abaixo dizem o que cada uma fez.

**Integração.** Conflito só em versão (`project.godot`, `export_presets.cfg`) e neste diário; `rig2d.gd`, `fight_stage_2d.gd`, `fighter_screen.gd`, `development.gd`, `fight_strip.gd` e `mma.json` juntaram sozinhos (cada frente mexeu em partes diferentes). Número final 1.28.0 com versionCode 53 (a 1.27.0 já usava o 52). A Action do APK é `apk-noite-de-luta-1.28.0.yml`, no lugar da 1.25.0; as da 1.26.0 e 1.27.0 rodam só nos branches delas.

**Texto novo** das três frentes nos seis idiomas (mais 70 chaves: estilos de jogo, escolas novas, golpes novos e narração). O chinês usa só caracteres que já estão no recorte da fonte (onde faltava, outra palavra). "Re" é código de quadro, não texto (`i18n_ignore.txt`).

**Verificação.** 261 scripts sem erro; `world_sim` 52 semanas como empresário e como presidente, com o save recarregado; `feet_scan` 20.534 quadros sem pé para trás; `fight_soak` 1.200 lutas por categoria (ver PR).

**Pendente.** Teste em celular de verdade. Os retratos de quem já existe no save mudam (rosto, cabelo e barba novos da 1.27.0). APK com a chave de debug: desinstalar a versão anterior antes.

## Rodada 42 de 09/12/2026 — Noite de Luta 1.27.0 (versionCode 52): rostos e lutadores mais variados e realistas

**Pedido da dona.** Muito mais variação de rostos, cabelos, barbas e etnias, mais realismo e sombra melhor no retrato e no boneco 2D, mulheres mais realistas e lutadores gerados mais variados. Feito em cima da 1.24.0 (PR #87). A 1.25 e a frente das lutas estão em outros branches; quem juntar por último sobe para o próximo número livre. Nenhum rosto de lutador real foi usado.

**Morfologia** (`FaceGen._morphology`, sorteio próprio `morfologia-127`, roda depois de `VisualIdentity.apply`). A largura do rosto saía quase toda colada no piso de 0,69 da altura (todo mundo comprido e estreito). Agora sai de uma média por origem (`ETH_FACE_RATIO`: Ásia Central, leste da Ásia, Andes e Pacífico mais largos; Nilo, Sahel e Mediterrâneo mais longos), mais larga nos pesados e em quem tem rosto cheio, faixa 0,66 a 0,98. Mandíbula, altura do ângulo, queixo, maçãs, testa e têmporas com mais espalhamento, um em cada cinco com traços bem marcados. Mandíbula de quina nos homens (`jaw_box`, usado em `PortraitView._hw`). Pescoço de lutador pela categoria (`neck_w` de 0,72 no leve a 0,89 no pesado); `PortraitView._neck_cap` deixa o pescoço chegar perto da mandíbula nos pesados. `identity_probe` com a faixa nova.

**Luz e pele** (`FaceShade`, `PortraitView._skin_flat`). Luz principal mais de lado (`LIGHT` -0,74/-0,46/0,5), menos "enrolada" (`WRAP` 0,32) e rosto menos chapado na frente (`PROFILE` 1,75): o lado da sombra, o nariz e as órbitas ganham volume de foto. Base mais baixa, oclusão mais funda. Pele com manchas de tom em duas escalas (mais com a idade), zonas de cor (testa amarelada, meio do rosto avermelhado, olheira fria, boca mais escura na pele negra) e poros mais visíveis. Cache dos retratos na versão 17.

**Lutadoras.** Queixo arredondado (o oval era uma elipse que fechava em "V"; expoente 2,25+ em `_hw`, `jaw_v` 0,56 a 0,66, `chin_sq` perto de 1,5), olhos um pouco maiores, lábios mais cheios e com cor natural, maquiagem leve mais comum (`mk` 4/4/1,2/0,2). Novos cortes na tabela `FEM_STYLE_W`: crop, undercut, franja lateral e texturizada, wolf cut, cortina, coque com undercut, cacheado com franja, locs e dreads presos.

**Cabelo e barba dos homens.** A tabela `grooming` "*" (`mma.json`) mandava 40% de todo mundo para máquina e raspado; agora 25% e com degradês, topetes e crops; Rússia, Ucrânia, Japão, Coreia, China, Filipinas e Magreb também menos forçados (Ásia com two block, franja vírgula e franja reta). `PLAIN_SHORT` inclui degradê baixo, raspado rente e máquina 1; mais chance de trocar por penteado com volume (0,55) e de barba de verdade (0,45). Num grupo de 600 lutadores: 153 cortes diferentes (eram 138) e a família máquina/raspado caiu de ~38% para ~20%.

**Boneco 2D** (`Rig2D._prep_head_shapes`, `_head`). Perfil de cada um: testa reta ou inclinada, nariz aquilino, arrebitado, largo e achatado ou de ponta grande, queixo para frente ou recuado, mandíbula de quina, lábio de cima cheio. Sobrancelha com a espessura e a cor do retrato. Cabelo solto e rabo de cavalo com a textura de fios e contorno arredondado (`_smooth_loop`), no lugar do bloco chapado; rabo de cavalo novo, preso no alto da nuca e afinando. Tranças mais finas e em maior número, com curva e brilho.

**Verificação.** 253 scripts sem erro; `world_sim` 52 semanas; `fight_soak` 1.200 lutas; `feet_scan` 20.534 quadros sem pé para trás; `identity_probe` 1.000 identidades únicas, 0 falhas; `anatomy_probe` 0 falhas. Antes e depois em `imagens/1.27.0/` (`face_sheet --nations=BRA,USA,RUS,NGA,JPN,MEX --seed=300`, `face_close_sheet`).

**Pendente.** Teste em celular de verdade. Os retratos de quem já existe no save mudam (rosto, cabelo e barba novos). O APK sai da Action `apk-noite-de-luta-1.27.0.yml` (chave de debug: desinstalar a versão anterior antes).

## Rodada 41 de 09/12/2026 — Noite de Luta 1.26.0 (versionCode 50): lutas 2D, estilos reais e estilo de jogo

**Pedido da dona.** "Melhore as animações e as lutas 2D, além dos bonecos", "mais estilos de luta com base na vida real" e "melhorar o sistema de atributos". Feito em cima da 1.24.0 (PR 87), só nos arquivos da luta, dos estilos e dos atributos; rostos, lutadores gerados, UFC e telas ficaram com as outras frentes. A 1.25.0 é de outra frente: esta é a 1.26.0 (versionCode 50).

**Golpe com passo** (`FightStage2D._contact`, `STEP_FREE`, `Rig2D.slide_max`). O alcance que faltava era todo empurrado no quadril sobre os pés cravados, e o soco virava um afundo com o joelho de trás quase na lona. Agora só 0,32 U vai no quadril; o resto vira passo (o corpo entra e o pé de trás desliza atrás, como no boxe). No soco o pé de trás desliza a até 0,3 U de onde a base pede (1,2 nos chutes). Chute baixo bate no meio da coxa (antes no joelho) e o tronco deita menos.

**Golpes de escola novos** (motor e palco): chute lateral (yoko geri, yop chagi, chassé), chute machado (kakato otoshi, naeryo chagi) e cotovelada giratória (sok klap). Quadros próprios em `MOVES`, contato, narração, golpe da casa (só para quem vem da escola que ensina) e regra sem cotoveladas (`FightEngine.ELBOWS`). Caso `golpes3` na `fight_strip` e na `feet_scan`.

**Oito escolas reais novas** (`styles.json`, `Rig2D._guard_for`): lethwei (Tailândia; guarda thai), kudo (Japão e Rússia; kyokushin), kenpo americano (EUA; caratê), shootfighting (Japão e Holanda; sambo), shuai jiao (China e Taiwan; judô), kushti/pehlwani (Índia e Irã; wrestling), bökh (Mongólia, que antes caía no padrão; greco) e sumô (Japão e Mongólia; guarda nova `sumo`, baixa e de frente, com o tsuppari no ritmo). Taekwondo, kyokushin, caratê, savate, sanda, kickboxing, capoeira e muay thai passaram a usar os golpes novos.

**Estilo de jogo** (`scripts/systems/archetype.gd`). Doze perfis que saem dos atributos e das marcas da escola (nada salvo, acompanha a evolução): pressão e volume, contra-atacador, nocauteador, chutador de distância, sprawl and brawl, wrestle-boxer, clinch e grade, pressão no chão, controle por cima, caçador de finalização, brigador e completo. `Fighter.style_label()` passou a ser o estilo de jogo. O motor soma marcas ao repertório (`Archetype.profile`): `volume` (mais golpes por lance, cansa menos, bate um pouco mais fraco), `power` (dano maior), `sprawl` (defesa de queda); o plano sugerido puxa para o jeito dele (`Archetype.plan`, no fim de `FightPlan._school`). Ficha: o cartão "Estilo de luta" abre com o estilo de jogo, "Melhor em" (três atributos) e "Ponto fraco". Distribuição num mundo gerado (`tools/archetype_probe.gd`): finalizador 19%, pressão no chão 14%, chutador 13%, contra-atacador 12%, controle 10%, clinch 8%, nocauteador 7%, pressão 6%, sprawl 5%, brigador, wrestle-boxer e completo 2% cada.

**Atributos por idade** (`Development._age`, `AGE_DROP`). Velocidade e movimentação começam a cair dois anos antes do fim do auge; fôlego, força e queixo no fim do auge; potência dois anos depois. O QI de luta sobe devagar entre 25 e 37 anos para quem tem seis lutas ou mais.

**Verificação.** 255 scripts sem erro. `fight_soak` 600 lutas por categoria, antes e depois, quase igual (M57: KO/TKO 22,8% → 24,7%, finalização 24,3% → 23,8%, decisão 50% → 50,3%; o melhor vence 80% → 81%). `feet_scan` 20.534 quadros, zero pés para trás. `world_sim` 52 semanas sem erro. Capturas em `/mnt/project-files/v1.26/`.

**Pendente.** Textos novos só em português. Teste em celular de verdade. O APK sai da Action `apk-noite-de-luta-1.26.0.yml` (chave de debug: desinstalar a versão anterior antes). Juntar com a 1.25.0 quando as duas forem aprovadas (conflito esperado só em versão e neste diário).

## Rodada 40 de 09/12/2026 — Noite de Luta 1.25.0 (versionCode 49): UFC na TV, cinturão oficial, circuitos, calções e menus

**Pedido da dona** (segunda leva da licença do UFC, com três imagens: o placar da transmissão, o cinturão oficial e a tela com "UFC 343 / UFC / UFC 343" repetido). Esta rodada cuida do placar, do cinturão, da repetição, dos outros torneios, do recrutamento na terra da academia, dos calções e de menus e perfis. Rostos, etnias, lutadoras e variedade dos gerados ficaram com outra frente de trabalho, e lutas 2D, estilos e atributos com outra.

**Placar do UFC** (`FightStage2D._draw_scorebug`, `set_scorebug`, `set_clock`). Faixa de baixo como na TV: canto vermelho e azul encostados no miolo, chip "C" dourado do campeão ou o número do ranking, sobrenome em caixa alta; no miolo o logo branco, o relógio do round, o chip "R2" e os riscos dos rounds. Disputa de cinturão ganha a placa de baixo ("CINTURÃO PESO-MÉDIO DO UFC"), luta principal também. Some na apresentação, no replay e depois do fim. `FightScreen` monta os dados e atualiza o relógio a cada quadro.

**Cinturão** (`ChampBelt` reescrito; `Rig2D._belt`). Desenho do cinturão oficial: placa central octogonal larga com anel cromado dentado, anel dourado, miolo preto com o logo gravado em dourado, pedras e bandeirinhas em volta e a faixa dourada no meio; placa lateral redonda e tira de couro com costura dourada e ponta em flecha. `ChampBelt.draw_plate` é estático (a ferramenta `belt_sheet.gd` desenha de perto). No anúncio do vencedor, o boneco leva a placa octogonal cromada e dourada na cintura. Sem a opção do UFC real, a placa leva estrela e gema no lugar do logo.

**Sem "UFC" repetido** (`OrgMarks.short_event_name`). Onde o logo oficial já aparece (cartaz, faixa da luta, última luta da ficha), o nome da noite perde o "UFC " da frente ("343", "Fight Night 263"); o cartaz não repete "Fight Night" na etiqueta; o bloco do card se chama "Card da noite".

**Circuitos com cara própria** (`OrgEmblems`, novo). Emblemas desenhados: Imperium FC (escudo azul com louros, coluna e coroa dourados), Condor FC (losango verde com o condor de asas abertas e gola branca), Frontier FC (estrela de xerife com montanhas e listras), Savanna FC (hexágono com sol e acácia), Lotus FC (flor de lótus dourada no carmim), Southern Cross FC (as cinco estrelas sobre o mar) e Contender Series (estrela entre louros). Cada casa tem a sua letra (variações da Saira). Aparecem no selo (`OrgBadge`), no cartaz (destaque na segunda cor da casa e o emblema apagado ao fundo), na lona, nas placas da grade, no acolchoado e no placar, que nas noites dos circuitos sai na cor da casa (cinturão continental na placa de baixo).

**Circuitos mais inteligentes** (`Calendar._continental`, `Calendar._regional`, `Matchmaker.locality`, `mma.json › circuits.casa/card`). O continental monta a noite nos mercados grandes da região (peso do país no MMA) e metade das vezes a mais na sede (Londres, São Paulo, Houston, Joanesburgo, Singapura, Sydney); de vez em quando no país da academia do jogador. Cards de tamanhos diferentes (9 no Imperium e no Lotus, 7 no Savanna e no Southern Cross). Um dos três regionais da semana cai, metade das vezes, no país da academia. O matchmaker prefere quem é da casa: no regional, quem é do país do evento ou treina lá (e, menos, da região); no continental, quem é da região. Sonda `circuits_probe.gd` (30 semanas, Brasil): continental com lutadores da região de 32% para 65%; regional com gente do país de 8% para 16% e da região de 26% para 42%; cards 97% a 99% cheios.

**Conterrâneos no mercado** (`Development.seed_local_scene`, `LOCAL_SHARE`, `LOCAL_START`). Na carreira nova, os amadores sem equipe são completados até uns 32% serem do país da academia; depois, 40% da safra mensal nasce lá. Sonda `market_probe.gd`: academia no Brasil começa com 48 brasileiros entre 148 amadores (eram 19); em Portugal, 32 portugueses (era nenhum).

**Calções personalizados** (`Wardrobe`, aba Roupa do Visual, botão "Calção" no Físico da ficha). Desenho (liso, faixa lateral, cós, faixa e cós, bandeira do país), corte (médio, curto, compressão), cor e detalhe numa paleta de 15 cores, com "Da equipe" como padrão. "Bandeira" pega a cor forte e a de mais contraste da bandeira (`Wardrobe.flag_colors`). Chaves novas no `look`: `sh_c`, `sh_t`, `sh_d` (−1 ou ausente = automático). A cor da roupa de apresentação deixou de pintar o calção; save antigo com `kit_color` mantém o calção como estava até alguém escolher. `BodyView` desenha o cós na cor do detalhe.

**Menus e perfis, menos texto.** Início: Cinturões, Resultados, Legado e História viraram uma fileira de atalhos logo abaixo do que pede decisão (antes era uma lista no fim da página); Assistente foi para o menu da Academia. Ficha: atributos e o boneco (físico, de frente e na guarda) vêm primeiro; depois potencial, moral, saúde; a história mostra duas frases e "Mais". Moral com a seta de tendência na etiqueta, frase de efeito só quando pesa. Cortados: dica de cada aba do mercado, "aceitaria: ..." nas linhas do mercado (verde já diz), "A tendência aparece com as semanas", "Ninguém saiu da academia ainda" (a seção some), "Uma obra por vez", efeito das partes da academia no nível zero (vira dica ao tocar), descrição da personalidade de cada pessoa do staff (dica ao tocar). Reputação da academia em uma linha.

**Texto novo** nos seis idiomas (26 chaves); o chinês usa só caracteres que já estão no recorte da fonte. As palavras das marcas ficam sem tradução (`tools/i18n_ignore.txt`).

**Verificação.** 259 scripts sem erro; `world_sim` de 52 semanas (empresário e presidente) com save recarregado; `fight_soak` e `feet_scan` (ver PR). Ferramentas novas: `v125_shots_runner` (mercado, calção, Início, Equipe, Academia, ficha, cartaz do circuito), `org_sheet.gd` (emblemas), `belt_sheet.gd`, `market_probe.gd`, `circuits_probe.gd`; `fight_strip -- --org=CONMEBOL` mostra a lona e o placar de um circuito.

**Pendente.** Teste em celular de verdade. O APK sai da Action `apk-noite-de-luta-1.25.0.yml` (substitui a da 1.24.0, que nunca foi para a `main`; chave de debug: desinstalar a versão anterior antes).

## Rodada 39b de 08/12/2026 — salto visual (feito como 1.24.1 no PR #85, em paralelo; entrou na 1.29.0)

**Origem.** Pedido do dono: "dar um pulo na qualidade visual do jogo como um todo". Feito em cima da 1.23.1 (main depois do PR #84), em paralelo com a 1.24.0 (versionCode 48) da outra frente; pela regra de quem junta por último, esta é a 1.24.1. Só aparência: nenhuma regra, texto ou formato de save mudou. O APK sai da Action `apk-noite-de-luta-1.24.1.yml`.

**Tema** (`tools/build_theme_runner.gd`, refeito em `assets/theme/main_theme.tres`). Cartões (`Card`, `CardFlat`) viraram placas com degradê de cima para baixo e um filete de luz de 2 px na borda de cima (`plate()`, StyleBoxTexture em 9 partes), em vez da cor chapada. `CardHighlight` com fundo mais quente e um brilho dourado fraco em volta. Botão amarelo (`PrimaryButton`) com lábio escuro embaixo (5 px) que some quando apertado, e o texto desce junto; botões comuns e fantasmas com o mesmo filete de luz em cima. Continua sem canto arredondado.

**Títulos de seção** (`UIKit.section_header`). Linha de 3 px embaixo do título, com os primeiros 64 px em amarelo, como marca de cartaz.

**Placar da luta** (`fight_screen.gd`). Cada canto do placar ganha um degradê da cor do lado (vermelho e azul) que some até o meio; o relógio fica numa caixa preta com filete amarelo em cima e canto cortado. O palco vai de ponta a ponta da tela (sem margem lateral).

**Palco maior** (`FightStage2D.stage_height`). Em celular alto o palco cresce até 53% da altura, deixando sempre 640 px para o resto (lance a lance e botões); no 16:9 fica como era.

**Arena** (`FightStage2D._bake_arena`, `_draw_arena`, `_draw`). Torcida na penumbra, mais escura e azulada no fundo, com um filete da luz dos refletores no alto da cabeça e dos ombros. Fachos com um miolo mais forte e uma faixa de fumaça acesa logo acima da grade. Lona com degradê mais marcado, faixa escura na borda do fundo e poça de luz em seis anéis que somem aos poucos. Vinheta nas quatro bordas (antes só nas laterais).

**Recorte de luz nos lutadores** (`Rig2D.rim_light`, `Rig2D._rim_pass`). A passada de contorno é desenhada de novo, deslocada para cima e numa cor clara, por baixo do corpo: sobra um filete de luz na cabeça, nos ombros e nos braços, que some da cintura para baixo (nas pernas ele aparecia através das peças com transparência). Só com os dois em pé (`FightStage2D.RIM_LIGHT`; no chão fica desligado, porque o filete cruzaria um corpo por cima do outro). `Rig2D._ensure_idx` cresce os índices da fita para as duas passadas.

**Cabelo dos retratos** (`PortraitView._swoop`, cache `Portraits.VERSION` 15). A franja de lado parecia uma folha brilhante: um bloco liso com reflexo forte. Agora tem luz de calota (mais clara no alto, sem faixa branca), raiz, topo e ponta com borda macia, afina até a ponta, textura de fios (`_fiber_surface`), mechas soltas na borda de baixo e na ponta e 40 fios finos, com uma sombra leve na testa. `tools/hair_sheet.gd` desenha um penteado (e uma barba) em várias peles para conferir.

**Fundo dos retratos** (`Portrait`, `SHADER_TILE`). Luz de estúdio: foco claro atrás da cabeça, que escurece nas bordas e embaixo, e um chanfro na borda do quadro (claro em cima, escuro embaixo).

**Detalhes.** Barra de baixo com um cone de luz amarela saindo da aba ativa (`BottomNav`); refletor dos bonecos do menu e da equipe um pouco mais forte (`FighterStage._spot`).

**Antes e depois** em `imagens/1.24.1/`: luta, início e menu, equipe e perfil, decisão e legado, resultado e ficha, franja.

**Verificação.** 248 scripts sem erro; `feet_scan` com 20.534 quadros e nenhum ruim; `fight_strip` e `hair_sheet` conferidos a olho; capturas de `design_shots` (padrão, `ui_shots_runner`, `--part=luta`, `v123_shots_runner`) antes e depois. `broadcast_perf_runner` neste computador (llvmpipe, desenho por software): quadro médio de 16,0 ms para 17,9 ms e chamadas de desenho de 105 para 127, quase tudo das camadas transparentes novas da arena e do palco maior; o recorte de luz custa cerca de 85 µs por lutador por quadro. Isso não mede celular.

**Pendente.** Teste em celular de verdade (nunca foi feito), principalmente o desempenho da luta em aparelho fraco. Comparar os retratos com fotos de referência. Para instalar o APK é preciso desinstalar a versão anterior (chave de debug da Action).

## Rodada 39 de 09/12/2026 — Noite de Luta 1.24.0 (versionCode 48): identidade do UFC e mundo mais realista

**Pedido da dona.** "Identidade visual licenciada para o UFC e mundo mais realista." Ela informou que assinou a licença e mandou o logo oficial (PNG), a fonte (Sternbach Bold Italic) e referências das páginas oficiais: campeões com o cinturão no ombro, retratos em busto de estúdio, lista de lutadores em cards, card da noite com os dois bustos, "C"/"#3", VS, país e cotação, e a etiqueta VITÓRIA. Nenhuma foto ou rosto de lutador real entrou no jogo: as fotos serviram só de referência de enquadramento e luz.

**Marca oficial** (`assets/brand/ufc/`, `assets/fonts/ufc/`, `OrgMarks`). O logo enviado foi recortado em vermelho e branco com transparência. `OrgMarks.logo(ident)` só devolve o logo com a opção "Nome real do UFC" ligada (desligada, volta a Liga Global de Combate com o emblema desenhado). Onde aparece: `OrgBadge` (troca a sigla desenhada), lona do octógono (octógono pintado e o logo grande deitado na perspectiva), acolchoado de cima da grade, uma em cada três placas de patrocínio, marca d'água no canto da transmissão (`FightStage2D._draw_bug`), cartaz do evento, faixa do placar e card "Última luta". `FightStage2D.apply_identity` separa a identidade do evento (as ferramentas chamam direto; `fight_strip.gd -- --org=ufc`). A fonte Sternbach é só para títulos grandes do UFC (nome do evento no cartaz, VS); nomes de lutador usam a Saira pesada e estreita (`RosterKit.name_font`), que se lê em tamanho pequeno. Ver `assets/fonts/ufc/LEIAME.txt`.

**Cartaz da noite** (`EventPoster`, telas de evento do empresário e do presidente). Fundo preto com a cor da casa subindo, faixas inclinadas e canto de octógono; logo, tipo de noite (Pay-per-view, Fight Night, Contender Series), nome do evento, os dois da luta principal recortados frente a frente, cinturão em jogo, data e sede.

**Mundo mais realista** (`Broadcast`). Grade da transmissão em hora local por confederação da sede: card principal às 22h nas Américas, 21h na Europa, África e Oriente Médio, 11h no leste da Ásia e 12h na Oceania (horário nobre americano); numerados têm preliminares iniciais. A hora entra no cartaz e no cabeçalho de cada bloco do card ("Luta principal · 22h", "Preliminares · 20h"). Semana da luta no cartaz (coletiva na quinta, pesagem conforme a regra da casa). Cotação no estilo das casas de aposta (-150/+125) a partir de `Combate.odds`, com a margem da casa (`RosterKit.american_odds`).

**Card da noite no estilo oficial** (`RosterKit.bout_card`, usado por `EventKit.card_blocks`). Os dois bustos nas pontas, "C" dourado do campeão ou "#n" do ranking, primeiro nome e sobrenome, VS, e a faixa de baixo com bandeira, país e a cotação (ou o método e o round quando já foi). Quem venceu ganha a etiqueta VITÓRIA; quem perdeu fica apagado.

**Lutadores em card** (`RosterKit.fighter_card`, `RosterKit.grid`). Chave "Lista | Cards" no Ranking e na Equipe, guardada nas opções (`AppSettings.roster_view`). Card com busto recortado, apelido entre aspas, nome, categoria e cartel "(V-D-E)"; duas colunas no celular, três ou quatro no tablet.

**Cinturão no ombro** (`ChampBelt`, `Portrait.belt`). Todo retrato de campeão com 48 px ou mais (`FightKit.portrait` e `cutout`) ganha o cinturão: tira de couro com costura dourada na diagonal do peito, placa lateral no ombro e a placa central de metal com miolo preto e o ponto vermelho (dourado sem a licença). Fica num nó filho, fora do material do retrato.

**Retratos.** `Portrait.zoom` (só no recorte) corta mais perto, com cabeça e ombros maiores, e pede o tamanho guardado maior para não borrar. Acabamento de foto no shader do retrato (curva em S, um pouco mais de cor e a luz de estúdio caindo no peito). `FaceShade`: luz principal mais forte e base mais baixa, vincos mais fundos, sombra projetada mais marcada, luzes de recorte nas maçãs e na mandíbula e brilho de pele mais visível. Cache de retratos na versão 15.

**Última luta** (`RosterKit.last_fight_card`) no topo das lutas da ficha: os dois bustos, VITÓRIA embaixo de quem venceu, "SOBRENOME VS SOBRENOME", como acabou, evento e data. **Placar da luta**: faixa de cima com o logo, o evento e a luta (cinturão em dourado) e a etiqueta AO VIVO.

**Verificação.** 253 scripts sem erro. `v124_shots_runner` grava cartaz, card, resultados, ranking em cards e em lista, ficha do campeão e a última luta; `fight_strip -- --org=ufc` mostra o octógono com a marca.

**Pendente.** Textos novos só em português. Teste em celular de verdade. O APK sai da Action `apk-noite-de-luta-1.24.0.yml` (chave de debug: desinstalar a versão anterior antes).

## Rodada 38 de 08/12/2026 — Noite de Luta 1.23.1 (versionCode 47): lutas e estilos marciais

**Integração.** Este trabalho saiu como 1.22.1 (PR #83, feito em cima da 1.22.0, com o mesmo versionCode 46 da 1.23.0). Foi juntado à 1.23.0 sem conflito de código (só versão e este diário) e publicado como 1.23.1, versionCode 47. O APK sai da Action `apk-noite-de-luta-1.23.1.yml`.

**Origem.** Pedido do dono: "melhorar ainda mais a animação, simulação das lutas, gráfico dos lutadores e cada estilo marcial do jogo". Feito em cima da 1.22.0, só nos arquivos da luta (motor, palco 2D, boneco e estilos); retratos, nomes, torneios e o resto ficaram com a outra frente.

**Guardas de cada escola** (`Rig2D.GUARDS`, `Rig2D.guard_of`, `Rig2D.family`). 14 guardas, cada uma com base de luta de verdade (pés na largura dos ombros, um à frente do outro) e o peito aberto ou de lado (`tw`): MMA, boxe (de perfil, queixo no ombro), muay thai (alto, quadrado, guarda longa), kickboxing (novo: kickboxing, sanda e savate), holandês, kyokushin (novo: de frente, mãos nas têmporas), caratê (de lado, base longa, mão da frente esticada), taekwondo (mãos baixas), capoeira, wrestling, greco-romana (nova: greco e laamb, mãos abertas para o underhook), judô (judô e kurash), sambo (novo: sambo e sambo de combate) e jiu-jitsu (corcunda, mãos como moldura). Quem é formado no MMA herda metade da postura da segunda arte (`mma_wrestler`, `mma_thai`...). Antes, o kickboxing usava a guarda do muay thai, o kyokushin a do caratê e greco e sambo a do judô; a base "kick_holandes" do mapa não existia. Ritmo próprio para as guardas novas em `FightStage2D._life` e defesa própria em `_defense` (kyokushin aguenta no braço, kick sai de lado, quem vem da luta agarrada fecha o corpo no chute).

**Árbitro.** Fica três passos além de quem está mais perto dele (antes ficava colado nas costas de um dos lutadores em quase todo quadro), braços soltos e prontos.

**Combinações** (`FightEngine.FOLLOW`). O motor escolhe o golpe seguinte de uma combinação pelo anterior, como se ensina na academia: jab-direto, direto-gancho, gancho-chute baixo (holandês), uppercut-gancho, joelhada-cotovelada no clinch. O repertório da escola continua pesando; o que não está na tabela sai com peso 0,3.

**Simulação por estilo.** Por cima com plano de bater, quem está nas costas ou montado tenta a finalização (o mata-leão do wrestler de controle): as vitórias por finalização do wrestling foram de 5% para 15%. Muay thai defende melhor a queda (`def_queda` 3 → 7, potência 5 → 6) e passou de 39% para 43% de aproveitamento; jiu-jitsu ganhou queda 3, por cima 7, `def_queda` -1 e a guarda raspa mais (`_sweep` + 0,06 × traço `guard`): de 40% para 44%. Geral (`fight_soak` 3.600 lutas): KO 19%, TKO 9%, finalização 20%, decisão 50%, empate 2%.

**Pernas tortas** (o dono mandou recortes do caratê e do taekwondo). Duas causas: os pés só podiam ficar a 1,35 U do quadril (`_foot_fk` e o alcance da perna em `joints`), então nas bases largas os pés eram puxados para perto e os joelhos arqueavam; e a perna de trás, mais curta que a da frente na pose, era esticada até a lona pelo IK. Agora o limite é `Rig2D.FOOT_SPAN` (1,85 U, base de uns 3,5 cabeças) e `Rig2D._level_rear` acerta o joelho de trás de cada guarda para o pé chegar à lona com o calcanhar um pouco levantado.

**Calço por fora** (`TD_REAP_A/D`, tipo `reap` em `TD_KIND`). O "trip" era desenhado como projeção de judô (de costas para o outro). Agora é o o-soto: de frente, mão no peito e na nuca, a perna passa por fora e varre; quem leva cai de costas com a perna varrida subindo. O calço que não entra também tem desenho (a perna passa, o outro tira a perna). Caso `calco` na `fight_strip` e na `feet_scan`.

**Lutadoras na luta.** Nunca têm barba no boneco (a mudança de visual em `Development` sorteava barba para lutadora também; avisado à frente dos retratos). Braço mais fino (`Body3D.arm_scale` × 0,83), costas e dorsal mais finas, quadril e glúteo mais cheios (`Body3D.torso_row`), ombro mais estreito (`chest_k` × 0,95), panturrilha menos saltada e definição muscular mais leve. `tools/fem_fight_sheet.gd` desenha quatro lutadoras grandes (`--close` só do peito para cima).

**Rosto na luta.** A cabeça não usa mais o quadro dela em `body.png`: a metade de baixo dele traz mandíbula, pescoço e o fundo riscado do modelo, que no rosto viravam sombra cinza (nas lutadoras, cara de barba; nos homens, rosto sujo e mais escuro que o pescoço). `Rig2D._head_shade` gera em `_shading()` uma luz de elipsoide com luz de cima e da frente que embrulha, órbita funda, sobrancelha, maçã com luz e, nos homens, bochecha mais seca; as fileiras ímpares (lutadoras) são mais suaves. Saiu a sombra recortada da mandíbula (`JAW_SHADE`); a sombra embaixo da maçã é difusa para todos; a asa do nariz é curta (era um bigode fino); a boca dos homens desce um pouco no canto, com o lábio de baixo pegando luz; a barba por fazer tem cinco camadas mais leves. Nas lutadoras também saiu a sombra da lateral raspada, e a de cabelo comprido tem orelha desenhada por baixo do cabelo (`_ear`). `tools/face_close_sheet.gd` desenha oito rostos grandes (`--fem` para lutadoras).

**Borda macia.** O Compatibility não tem MSAA no 2D; cada contorno de membro e do tronco ganhou uma faixa fina que vai do tom do contorno ao transparente (`Rig2D._feather`), o que tira o serrilhado das pernas e braços na diagonal.

**Ferramentas.** `tools/guards_sheet.gd` desenha as 14 guardas lado a lado (`--fem` para lutadoras). `.github/workflows/apk-noite-de-luta-1.23.1.yml` gera o APK.

**Verificação.** 242 scripts sem erro; `feet_scan` 19.684 quadros, zero pés para trás; `fight_consistency` 144 pares idênticos; `world_sim` 52 semanas.

**Clinch de quem vem da luta agarrada.** Wrestling, greco e sambo entram no clinch com duplo underhook (as duas mãos trancadas nas costas do outro), base mais baixa e a cabeça no peito dele; os outros seguem com nuca e costas, e o muay thai com o plum.

**Pendente.** Empates ainda em 2% (no UFC real, perto de 1%). Teste em celular de verdade.

## Rodada 37 de 06/12/2026 — Noite de Luta 1.23.0 (versionCode 46)

**Pedido do dono.** Liga mais realista e com mais personalidade (UFC continua o principal), nomes melhores, retratos e corpos muito melhores, pacote visual por torneio com o logo do UFC, Combate com mais cenários, campeões antigos de cada categoria, assistente mais esperto e um histórico feito à mão antes do início do jogo, caprichado nas duas carreiras. Só em português por enquanto: os textos novos não foram para os outros idiomas.

**História antes do jogo** (`data/world/historia.json`, `history.gd`, `history_screen.gd`). Gerada por `tools/historia_build.py` a partir de `tools/historia/` (lendas, linhagem, extras; não edite o JSON à mão). Fundada em 1993 por Marty Kessler, comprada em 2000 pelos irmãos Castellano, presidida por Walter Brandt desde 2001. Oito eras, 86 lendas com biografia, a linhagem completa dos 12 cinturões, os torneios de 1993 a 1996, 292 lutas marcantes, prêmios e Hall da Fama. `History.build` põe a linha do tempo em `w.league_past` (linhas `[semana, vencedor, perdedor, tipo, título, nomeA, nomeB, ref]`) e as lendas ainda em atividade entram no elenco com cartel coerente. A tela História mostra campeões por categoria, eras, lendas e lutas, e o que o jogo escreve entra na mesma linha do tempo. `History.briefing`/`post_briefing` mandam a carta de boas-vindas na caixa de entrada: no modo presidente, "Carta do presidente que sai" (Walter Brandt) e "A liga que você recebe"; no empresário, "A história até aqui" (Combate) e "Promessas sem equipe" (olheiro, abre o mercado). Ação `history` no `InboxKit`.

**Competições** (`mma.json`, `promotions.gd`, `matchmaker.gd`, `OrgBadge`). Circuitos continentais com nome e cara (Imperium FC, Condor FC, Frontier FC, Savanna FC, Lotus FC, Southern Cross FC), cada um com fundação, sede, lema e fator de bolsa. `Promotions.PROFILE`/`profile_line` para UFC, LGC e Contender Series, mostrados na tela do evento. Marca do UFC desenhada (`_draw_wordmark`). Bolsa do UFC na escala real (`UFC_PURSE`: 300 mil do campeão a 28 mil, 12 mil de estreia); o circuito multiplica o degrau 1. `economy_probe` presidente: cerca de 5,4 milhões por noite, academia segue solvente em 12 anos.

**Nomes** (`name_generator.gd`, `fight_names.json`, `names.json`). Sobrenome feminino pela regra de cada língua (russo, búlgaro, polonês, tcheco, lituano, grego, islandês). Mais nomes e sobrenomes femininos; saíram sobrenomes de figuras reais conhecidas.

**Combate e personalidades** (`combate.gd`, `combate_screen.gd`). Matérias novas de memória (revanche de luta antiga), rivalidade (placar entre os dois) e invencibilidade, com frases por traço (encrenqueiro e showman incluídos) e fofocas novas. Encarada nas matérias de rivalidade e memória. `fighter_generator._make_record` não gera mais 39-0: aproveitamento limitado e invicto com mais de 15 vitórias quase sempre leva uma derrota.

**Assistente** (`assistant.gd`, `assistant_screen.gd`). `offer_verdict` explica cada proposta aceita ou recusada (cinturão, lesão, camp curto, promessa jovem, sequência de derrotas, subida no ranking, rival, diferença de ranking, tempo parado) e o diário traz o motivo. `advice` dá até quatro recomendações para as áreas não delegadas, no cartão "Recomendações" que leva direto à tela.

**Retratos** (`portrait_view.gd`, `face_shade.gd`, `face_gen.gd`, cache versão 14). Olhos abertos de verdade (pálpebra de cima define a íris), sombra da pálpebra, cílios, sobrancelhas mais cheias, nariz marcado, rosto sem dobras. Lutadoras sem barba e corpo feminino refeito na pesagem. Mais barbas de verdade e mais cabelo com volume (sorteios à parte por fase, sem mudar o resto do rosto); barba mais cheia e escura, sem véu bege na barba rala e sem bloco sob o queixo; risco do cabelo, franja e coroa sem defeitos; queixo masculino menos em "V". Comparação em `/tmp` com `tools/face_sheet.gd -- --size=320 --cols=5 --eth=1,4,7,3,8 --seed=5100`.

**Verificação.** 244 scripts compilam sem erro. `v123_shots_runner` (com `--orgs`) grava História, caixa de entrada, eventos e assistente. `economy_probe` presidente e academia com a bolsa nova. `career_probe` de 20 semanas sem erro.

**Pendente.** Teste em celular de verdade (nunca foi feito). Textos novos só em português. O APK sai da Action `apk-noite-de-luta-1.23.yml` com chave de debug nova: para instalar é preciso desinstalar a versão anterior.

## Rodada 36 de 06/12/2026 — Noite de Luta 1.22.0 (versionCode 45)

**Origem.** O dono jogava a 1.21.1 (APK de 03/12, versionCode 44), mas o código das versões 1.17 a 1.21 não chegou ao git: o branch do Codex só tinha a 1.16.0. A 1.22.0 refaz aqueles sistemas em cima da 1.16.0, de forma mais ampla, e soma os pedidos novos do dono. O APK da 1.21.1 serviu de referência (textos traduzidos e a fonte chinesa recortada, extraída do próprio APK). Save da 1.21.1 não é garantido: o formato daquela versão não está no repositório.

**Saúde e descanso** (`health.gd`, `decisions.gd`, `DecisionSheet`). Lesão por parte do corpo, com tratamento à escolha (cirurgia, conservador ou infiltração), sequela que tira atributo, recaída e protocolo de concussão. O descanso depois da luta sai do que a luta cobrou (tempo de luta, dano, cinco rounds, idade, estrutura): vitória rápida volta em cerca de quatro semanas, guerra em até quatro meses. Aviso na caixa de entrada e na ficha quando o lutador já pode marcar a próxima luta (`FightKit.status_text`). Painel de decisões com prazo: sem resposta, vale a opção padrão.

**Peso e dieta** (`weight_plan.gd`). Corte de peso por categoria, dieta relaxada, controlada ou rígida, troca de categoria pedida pelo jogador ou sugerida pela comissão, mal-estar no corte. Regras de pesagem de cada organização (véspera, mesmo dia, teste de hidratação).

**Antidoping** (`doping.gd`). Teste depois da luta e teste surpresa no UFC; suplemento contaminado, diurético e anabolizante, com pena, colaboração, advogado e audiência. Resultado anulado devolve o cinturão. Programa antidoping da academia (custo semanal, menos risco). Anabolizante rescinde o contrato com o UFC.

**Comissão técnica** (`crew.gd`, `staff_market.gd`). Cada membro tem personalidade (agregador, exigente, vaidoso, paizão, metódico, inovador, pavio curto), o clima da academia pesa no treino e na moral, brigas viram decisão e academias rivais tentam levar quem é bom. Novas funções: técnico de boxe, de muay thai e psicólogo do esporte.

**Ex-atletas e rivalidades** (`alumni.gd`, `rivalry.gd`). Quem sai da academia fica na lista "Ex-atletas" (por que saiu, quando e onde está hoje) e cada lutador guarda as passagens por equipes. Rivalidades novas (ex-companheiros, lesão na última luta, comemoração provocativa) e as encerradas ficam guardadas na ficha.

**Prêmios** (`legacy.gd`). 14 prêmios por ano (lutador, lutadora, revelação, retorno, evolução, favorito da torcida, luta, nocaute, finalização, atuação, zebra, rivalidade, evento e academia) e o destaque de cada categoria.

**Lutadores únicos** (`persona.gd`, `repute.gd`, `signature.gd`). Personalidade muda com a carreira (derrotas, idade, cinturão). Reputação com o público (ídolo a vilão) e no meio da luta, que mexe no patrocínio e no hype. Golpe da casa (o motor usa mais e narra), jeito na encarada e comemoração.

**Cinturões e UFC** (`promotions.gd`, `matchmaker.gd`, `rankings.gd`, `calendar.gd`). Campeão e interino só lutam valendo o cinturão. A organização de topo do modo carreira é o UFC (licença pedida pelo dono, ver AGENTS.md), com elenco por contrato de quatro lutas: só quem tem contrato luta no UFC e só contra o elenco. Entrada como na vida real: campeão continental, Contender Series (agosto e setembro), vitória em alta no ranking ou substituto de última hora. Três derrotas seguidas cortam (quatro para ex-campeão). Cinturões continentais nos circuitos. Eventos numerados ("UFC 341") a cada quatro semanas e "UFC Fight Night" nas outras.

**Identidade de cada torneio** (`Promotions.identity`, `OrgBadge`, `fight_stage_2d.gd`). Cores, emblema e regras de cada organização (regras unificadas, asiáticas, de ringue, sem cotoveladas). O motor respeita as regras (cotovelada, joelhada no chão, juízes pela luta inteira) e o palco mostra ringue com cordas onde a luta é em ringue.

**Telas** (`career_kit.gd`). Ficha: saúde, reputação, contrato com o UFC, golpe da casa. Carreira: notas das lutas em barras (`ScoreBars`), diário dos atributos, rivalidades encerradas, passagens por equipes. Treino: peso e dieta. Academia: clima da comissão e programa antidoping. Equipe: ex-atletas. Ranking dividido entre elenco do UFC e quem está fora; cinturões continentais na tela de cinturões; opção "Nome real do UFC".

**Verificação.** 241 scripts compilam sem erro. `career_probe.gd` com 60 semanas: nenhum campeão em luta sem cinturão, descanso mediano de 10 semanas, 9 a 15 casos de antidoping por ano, cerca de 270 lutadores no elenco do UFC, Contender Series e cinturões continentais acontecendo. `v122_shots_runner` grava as telas novas. Textos novos nos seis idiomas (o dono pediu foco no português; o que já estava escrito ficou); a fonte chinesa passou a ser o recorte da 1.21.1, que já tem todos os caracteres usados.

**Pendente.** Teste em celular de verdade (nunca foi feito). O APK sai da Action `apk-noite-de-luta-1.22.yml` com chave de debug nova: para instalar é preciso desinstalar a versão anterior (o save do aparelho se perde).

## Rodada 35 de 03/12/2026 — rascunho da 1.15.0 (versionCode 37)

**Direção vigente.** Retorno à V2 por pedido do dono. Os experimentos V3 3D e vetorial foram retirados da implementação ativa. 2.0/2.1/2.2 permanecem registros dos ensaios internos V2; a numeração pública solicitada é 1.15.0. `docs/V3_AUDITORIA.md` registra que a proposta foi suspensa.

**Anatomia antes dos detalhes.** `AthleteAnatomy` define os marcos em 7–7,5 cabeças: pescoço curto, ombros de 2–2,5 cabeças no masculino, virilha na metade da altura, cintura, quadris, joelhos, tornozelos e comprimento físico de pé de uma cabeça. A envergadura desconta ombros e mãos antes de distribuir braço e antebraço. Altura escala o esqueleto inteiro. Pesagem e `Rig2D` compartilham as medidas; o rig não aplica o fator de alcance duas vezes. Quatro bases masculinas e quatro femininas (esguia, atlética, compacta e robusta) combinam volumes de tórax, cintura, quadril, braços, coxas, panturrilhas e pescoço. A massa transversal depende de peso/altura e composição; os eixos individuais existentes continuam atuando. A base frontal abre os pés e afasta os braços. As superfícies da pesagem usam normais locais e transições curvas; a pele de cotovelos/joelhos do combate deixa de dobrar como um leque. A velocidade da interpolação permanece contínua entre poses.

**Retrato e equipamento.** Cabelo denso mantém cobertura sólida, com transparência localizada em entradas, fades e pontas; mechas laterais não formam um véu. Contraste de fibras e poros reduzido; a íris conserva diâmetro quando a pálpebra fecha. O crânio preserva largura no alto. A apresentação feminina conserva expressão, assimetria e idade e permite maquiagem opcional. `AthleteInk` fornece motivos compartilhados no retrato e na pesagem com projeção curva. `Wardrobe.fight_kit` compartilha as cores de equipe/indivíduo entre pesagem, retrato e combate; o cache inclui a cor. Shorts padrão até meia coxa, cós, painéis e fenda; cortes manuais continuam no editor. Luvas incluem polegar e dedos. Cache de retratos versão 9.

**Atributos e personalidade.** `Persona.profile` deriva cinco intensidades estáveis dos dados persistidos e dos traços, sem consumir RNG da carreira. Disciplina e receptividade influenciam treino; disciplina, balança; coragem, ofertas; serenidade e experiência, pressão em luta grande. `Development.skill_ceiling` diferencia o potencial por habilidade e reduz ganhos perto do teto, sem rebaixar atributos existentes nem acumular progresso ilimitado. O teto usa a mesma precisão do save. Na geração, a parcela de gordura pela idade passou de 2 pontos percentuais por ano acima de 32 para 0,35, evitando que todo veterano chegue a 60%; os valores já salvos são preservados.

**Verificação.** `anatomy_probe.gd` verifica altura, envergadura, proporções, distribuição de massa nos dois sexos, equipamentos, JSON e RNG. `persona_development_probe.gd` verifica 150 perfis distintos, persistência, diferenças de comportamento e limites de treino. Mil identidades conservaram as medidas no JSON; 19.690 quadros sem pés invertidos; impacto/replay sem falhas; 144 pares narrados/rápidos idênticos. As carreiras avançaram 52 semanas nos dois papéis e o soak completou 1.200 lutas. Um save da 1.14 avançou da semana 10 à 22 e recarregou com 1.239 atletas. Permanecem os dois artigos portugueses já conhecidos no catálogo russo.

**Entrega visual ainda pendente.** A referência isolada e os materiais da etapa anterior estão em `imagens/1.15.0/`, com origem e estágio descritos no README. A comparação com fotografia real de atleta de medidas documentadas não foi concluída: Wikimedia e UFC estão bloqueados pela política de rede do ambiente, e não há foto real adequada anexada. A galeria final de 40 aguarda essa comparação, na ordem solicitada. Esta rodada é um rascunho funcional para revisão, não uma declaração de aceite visual. Teste em celular físico continua pendente.

## Rodada 34 de 03/12/2026 — Noite de Luta 2.2.0 (versionCode 36)

**Identidade anatômica.** `VisualIdentity` guarda um genoma visual versionado em `Fighter.look.dna`, com 28 eixos independentes e restrições entre olhos, nariz, boca, maxila e mandíbula. Nacionalidade não entra nesse sorteio. Os ajustes manuais `an_*` substituem cada eixo; saves sem genoma usam a mesma derivação determinística pela semente. O gerador mantém um índice por mundo, compara assinaturas de 11 medidas e tenta até oito variantes diante de rostos próximos, sem gastar o RNG da carreira. A migração conserva os campos antigos e acrescenta altura e peso à descrição visual. Os limites anteriores comprimiam largura e mandíbula e forçavam a mesma aparência nas lutadoras; agora a geração conserva mais formatos, pálpebras, sinais de idade e variações de aparência.

**Correção da torção facial.** A comparação apontada pelo dono revelou deformação excessiva na projeção de três quartos e sombras que cavavam as bochechas. A rotação passou de 9–19 graus a 1–5 graus, a inclinação ficou abaixo de um grau e o relevo recebe suavização antes do cálculo das normais. O campo craniano contribui com menos força que os volumes registrados nos próprios traços. O cache de retratos passa à versão 8.

**Corpo e movimento.** Ombros, caixa torácica, distribuição abdominal, quadril, musculatura superior/inferior, pescoço, mãos e pés variam separadamente. Comprimentos de tronco e pernas compensam-se para conservar altura; braço e antebraço conservam a envergadura. Essas medidas entram na pesagem, na cinemática direta/inversa, no alcance de golpes e nas malhas do caminho 3D existente. O tronco da pesagem usa uma superfície com 19 colunas e 49 linhas, com relevo e normais locais de peitoral, abdômen e oblíquos. Os pés têm talão, peito e dedos com sombra de apoio. A transformação do perfil é comum a crânio, barba e cabelo, evitando cruzamentos na triangulação. Treino físico e afastamento por lesão alteram a composição corporal gradualmente, sem consumir sorteios da simulação.

**Cabelos e barbas.** O catálogo existente permanece disponível. Densidade, volume e crescimento da barba têm parâmetros próprios. Fibras da calota partem de raízes distribuídas na superfície e seguem um fluxo comum por mecha, com curvatura para lisos, ondulados, cacheados e crespos, cor variável, reflexão pela tangente e pontas que afinam. Cabelos longos acompanham o crânio e têm fibras curvas; a barba usa os contornos da mandíbula, máscaras de falha e densidade individual. A redução de contraste evita o aspecto de fios brancos pintados sobre uma placa escura.

**Editor e roupas.** Novos controles de morfologia, altura, envergadura, peso habitual, cabelo e barba, com as três prévias existentes. O botão Original restaura também as medidas físicas. `Wardrobe` acrescenta sete apresentações (luta, camiseta de treino, regata, manga longa, moletom, agasalho e casual), oito cores e três cortes de shorts. Mangas e calças são malhas separadas, com folga e dobras; agasalho/casual incluem calçados. No combate são usados shorts, top e luvas regulamentares. Os 41 textos novos estão nos seis catálogos e a fonte chinesa foi recortada de novo.

**Validação reproduzível.** `tools/identity_gallery.gd` produz seis páginas com 30 homens e 30 mulheres, dos 18 aos 60 anos, nas 12 divisões existentes. Cada ficha mostra retrato e pesagem. `--catalog` aplica uma seleção explícita de cortes e barbas para inspecionar os estilos menos frequentes. `tools/identity_gallery_html.py` monta a comparação local com a 2.1, filtros e alternância de catálogo. `identity_probe.gd` confere mil assinaturas únicas, o JSON de cada identidade, limites anatômicos, RNG independente, tentativa de duplicata, overrides e medidas do rig. `identity_editor_runner.gd` exercita prévias, salvar e restaurar. A carreira avançou 52 semanas nos dois modos; 1.200 lutas concluídas; 144 pares narrados/rápidos idênticos. O save da 1.14 abriu na semana 10, avançou até 22 e recarregou com 1.236 atletas. A varredura de movimento percorreu 19.690 quadros com zero pés invertidos. Na revisão visual foram corrigidas a torção facial, a triangulação das roupas e a barba do perfil.

**Limites.** A direção continua procedural 2D/2.5D. Cabelos e roupas têm geometria e sombreamento, sem simulação física individual de tecido ou de todos os fios. As capturas e testes rodaram no computador, com renderizador de software; desempenho, instalação e estabilidade em celular físico ainda precisam de teste. A saída forçada do runner de telas ainda informa instâncias ObjectDB, como nas versões anteriores. Os dois artigos portugueses no catálogo russo seguem registrados desde a 1.14.

## Rodada 33 de 03/12/2026 — Noite de Luta 2.1.0 (versionCode 35)

**Identidade dos atletas.** O retrato calcula uma superfície própria para cada rosto. `FaceShade` combina três formas cranianas por constituição, registra o relevo nos olhos, no nariz e na boca do atleta e calcula normais, sombras e oclusão. A semente também determina a rotação e uma pequena inclinação da cabeça. A projeção desloca olhos, orelhas, cabelo, barba e cicatrizes segundo a profundidade de cada região. A pele e as íris recebem as cores da ficha. A pesagem usa a mesma cabeça. O cache de retratos passa à versão 7.

**Corpo e cabelo.** A malha da pesagem acompanha altura, envergadura, largura dos ombros e quadril, musculatura e gordura. O palco usa quatro vistas do tronco, dois segmentos de braço, dois de perna e ombros articulados. Cada constituição tem cinco graus de definição da superfície. Cintura e caixa torácica flexionam separadamente. O peito se expande ao respirar e comprime no impacto. As fibras de cabelo e barba crescem por curvas com direção, comprimento, curvatura e reflexo próprios. O cabelo solto acompanha a aceleração da cabeça.

**Luta e dano.** As poses passam por curvas contínuas e as combinações aproveitam a posição de saída do golpe anterior. O antepé serve de pivô, o braço oposto equilibra o chute e a massa do atleta muda o tempo de reação. Quem raspa ou repõe a guarda atravessa a mudança de posição com o quadril e depois as pernas. O motor informa o dano por região no próprio golpe, inclusive no chão. A gravidade do corte e o sangramento ativo têm valores separados. O córner controla parte do fluxo, e a avaliação médica considera ambos. A repetição guarda ferida, hematomas, luvas e gotas que chegaram à lona.

**Origem da geometria.** As referências de forma são a malha HM08, os alvos de morfologia e os pesos do esqueleto do MakeHuman, disponibilizados em CC0 por Data Collection AB, Joel Palmius e Jonas Hauquier, com morfologias originais de Manuel Bastioni. O comando `python3 tools/bake_anatomy.py /tmp/makehuman-cache` requer NumPy, SciPy e Pillow. Ele gera o campo de profundidade facial, as superfícies corporais e as fibras em `assets/anatomy/`. A iluminação e a projeção do rosto são calculadas para o atleta no jogo. [Revisão dos dados de referência](https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data)

**Verificação.** Godot 4.7.2 compilou 203 scripts. A bateria de equilíbrio simulou 1.200 lutas, e 144 confrontos deram resultados idênticos com e sem narração. Os dois modos de carreira avançaram 52 semanas. Um save da 1.14 avançou da semana 10 à 22 e recarregou com 1.236 atletas. A sonda `tools/impact_probe.gd` confere o pivô, o comprimento dos braços, o corte no contato, o estado da lona e a saída do replay. A varredura de animação percorreu 19.690 quadros e encontrou zero pés invertidos. O APK de debug passou na verificação de assinatura v2 e v3 e contém ARM64 e ARMv7. Os dois artigos no catálogo russo seguem pendentes desde a 1.14. O teste em celular físico continua pendente.

## Rodada 32 de 03/12/2026 — Noite de Luta 2.0.0 (versionCode 34)

- **Arbitragem.** Em guarda e meia-guarda, o juiz pede ação depois de cerca de 27 a 47 segundos sem progresso, conforme o perfil dele. Se a situação persistir mais 18 segundos, separa os dois. Golpe conectado, tentativa de finalização, queda ou mudança de posição reinicia a contagem. O juiz gesticula no palco. Nos cartões, contam primeiro impacto, knockdowns, finalizações encaixadas, avanços e reversões. Iniciativa e controle desempatam rounds próximos. Um 10–8 exige vantagem ampla e ameaça ou dano sustentado.
- **Transmissão.** A cabine tem gerador aleatório próprio. Com os mesmos atletas, planos e semente, a luta rápida e a narrada dão os mesmos cartões, estatísticas e desfecho. O Combate consulta os cartões dos rounds completos para contar quando alguém conseguiu a interrupção depois de ficar atrás dos três juízes.
- **Animação.** O palco reconhece o alvo de perna que o motor envia. O instante de reação e de som acompanha o contato de cada golpe. Um golpe no vazio carrega o tronco adiante, o bloqueio o freia e o cansaço atrasa o retorno. Coxa castigada reduz o balanço do corpo e muda o apoio; costela dolorida fecha o cotovelo. O impacto em 2D aparece na reação e nas gotas de suor.
- **Arte.** Quatro cortes e três barbas acrescentados ao fim dos catálogos. No retrato, as mechas têm fibras curvas e brilho descontínuo, os pelos ganham gradação e a pele combina reflexo difuso com brilho localizado. No palco, cabelo e barba recebem luz por vértice, hematomas têm borda suave e cada pé projeta sombra de contato quando toca a lona. Cache de retratos na versão 5.
- **Verificação no Godot 4.7.2.** 1.200 lutas de equilíbrio, 52 semanas nos dois papéis, 19.690 quadros com zero pés invertidos. A sonda `tools/fight_consistency.gd` compara 144 pares, confere o desempate por controle e encontra 132 avisos e 48 retomadas em pé. Um save da 1.14.0 avançou da semana 10 à 26 e recarregou com 1.244 atletas. Dez textos novos nos seis idiomas. O verificador continua apontando os dois artigos portugueses no catálogo russo registrados na 1.14.
- **Entrega.** APK de debug para ARM64 e ARMv7, assinatura de teste. A instalação, o desempenho e a estabilidade em celular físico ainda precisam de teste.

## Rodada 31 de 03/12/2026: rumo à 2.0, retratos mais realistas (APK 1.14.0)

O dono: "Melhorar retratos". Os rostos pareciam adesivo: volume fraco, contorno marcado, sombra do nariz em degraus, luzes de recorte vermelhas e azuis saturadas, boca e narinas com borda dura e o pescoço claro e chapado embaixo do queixo. Mexeu só no desenho (`portrait_view.gd` e `face_shade.gd`); o rosto de cada lutador continua o mesmo.

- **Volume** (`FaceShade`, retratos de 50 px para cima): os volumes do rosto (nariz, órbitas, maçãs, boca, queixo) pesam mais no relevo (`RELIEF := 1.6`); a sombra projetada é calculada primeiro, suavizada (`_blur`, a grade de ~2,4 px deixava o nariz em degraus) e só então entra na luz; a sombra projetada usa uma luz mais alta que a do volume (`rise` × 1,6), senão o nariz jogava uma faixa escura comprida até a boca; força da sombra projetada `cast_k` 0,72 nos homens; a região da boca (focinho) e o sulco nasolabial ficaram mais leves que os outros volumes (com o relevo forte a boca saía com contorno). O piso da borda caiu (0,44 + 0,08) e o contorno ficou mais fino: o piso alto fazia uma faixa clara por dentro da mandíbula (rosto de máscara).
- **Sombra do queixo no pescoço** (`_jaw_shadow`, só onde o contorno fica sobre o pescoço, para não sujar o fundo).
- **Borda e luzes**: com a luz por malha, a borda chapada do rosto entra com metade da força (`_rim(..., 0.5)`); `RIM_RED` e `RIM_BLUE` em tom de foto (antes pintavam cabelo e pescoço).
- **Narinas, lábios e olhos**: narinas mais claras e achatadas (eram dois pontos pretos); a borda de baixo do lábio inferior se perde na pele e os contornos dos lábios ficaram mais leves; branco do olho mais escuro embaixo da pálpebra de cima e com menos brilho por cima; nos homens a linha da pálpebra de baixo virou só a borda úmida no tom da pele, e o risco do canto de fora ficou mais fraco.
- **Cache**: `Portraits.VERSION` subiu para 4 (os retratos guardados no aparelho são refeitos).
- **Conferido**: folhas de rostos em 72, 160, 240 e 900 px (`tools/face_sheet.gd -- --mix --eth=1,7,4,8`), antes e depois; abaixo de 50 px nada mudou (luz antiga).

**Não feito**: o cabelo (as mechas ainda parecem folha brilhante, código grande e arriscado); nada testado em celular de verdade.

## Rodada 30 de 03/12/2026: rumo à 2.0, o site Combate (APK 1.13.0)

O dono: "criar um site dentro do jogo chamado combate com notícias matérias rankings listas matérias sobre promessas novas aposentadorias e outras coisas.... muitos frivolities e tal". As regras moram em `scripts/systems/combate.gd` (classe `Combate`; save em `GameWorld.site`, chave `"site"`) e a tela é `combate` (`scripts/ui/screens/combate_screen.gd`). Abre por um cartão "COMBATE" com a manchete da semana no Início dos dois papéis (`DashKit.combate_card`, antes das notícias).

- **A edição da semana** (`Combate.week`, chamado no fim de `Career.advance_week`): até 4 matérias, as de maior peso (`s`) entre: *resultado* da luta mais importante da semana (cinturão perdido, defesa, campeão novo, zebra, nocaute, finalização ou decisão, com tempo ou cartões dos juízes, cartel, ranking e a fala do vencedor pelo jeito dele), *prévia* da luta grande da semana que vem (cartéis, estilos, envergadura, confronto anterior, rivalidade, apostas e o palpite do site, mais a enquete dos leitores), *perfil* de quem está em alta (sequência, fama, campeão; não repete a mesma pessoa em 30 semanas), *promessa* (semanas pares; jovem com nota alta, não repete em 52 semanas), *despedida* de quem se aposentou com nome (cinturões, defesas, a vitória mais lembrada, Hall da Fama) e a *retrospectiva* do ano na primeira edição de janeiro (os prêmios da liga). Guarda as 12 últimas edições.
- **Bastidores** (seis por edição): visual novo de quem tem nome (`Combate.visual`, chamado pelo `Development` quando muda cabelo ou barba), curiosidades tiradas dos números entre os dez primeiros de cada categoria (maior envergadura, mais velho e mais novo, nunca finalizado ou nocauteado em 14+ lutas, vitórias no primeiro round, aniversário, mesma cidade; a mesma curiosidade não volta em 26 semanas), fofocas leves pelo jeito de cada um (`GOSSIP_TRAIT`, `GOSSIP_ANY`; o falastrão implica com o rival mais quente ou o vizinho de ranking) e a enquete da luta grande.
- **Lido do mundo na hora**: peso por peso masculino e feminino (só quem está entre o campeão e o 10º; seta comparada com a lista de 4 semanas atrás, "Novo" para quem entrou), listas (invictos, maiores sequências, nocauteadores, finalizadores, mais populares, veteranos, academias e países com mais nomes no ranking), promessas (até 24 anos, nota do site = potencial ±10 fixo por lutador, `grade`) e aposentados dos últimos dois anos com nome.
- **A tela**: faixa amarela com o logo, abas (Capa, Notícias, Matérias, Peso por peso, Listas, Promessas, Aposentados, Bastidores). A Capa tem a manchete com o encontro dos dois (ou o rosto), as outras matérias (completa com as da edição anterior quando a semana tem pouca), as últimas notícias, os bastidores e o top 5 do peso por peso. Tocar numa matéria abre a leitura (com a enquete na prévia e os dois lutadores, que abrem a ficha). As Notícias são as do jogo (`w.news`), com chapéu por tipo.
- **Sorteio próprio**: `Combate._rng` semeia com semente + semana, não gasta `w.rng` nem `new_id`; o mundo segue igual com ou sem o site (conferido: um ano simulado dá os mesmos cartéis e campeões com e sem as chamadas do site). `Career.resolve` agora guarda no resultado as posições de ranking antes da luta (`ra`, `rb`) e a diferença de rating (`edge`), que o site usa para saber de zebra e cinturão perdido.
- **Custo**: uns 13 ms por semana simulada; o site ocupa uns 22 KB no save.
- **Texto**: o texto das matérias é gravado em português e traduzido na tela pelos moldes (como as notícias). 168 chaves novas nos seis idiomas. Em russo as fofocas estão no presente e as idades viram "Возраст — %d" (sem concordância de gênero nem de "год/года/лет"); em francês as frases evitam particípio com concordância. "Combate" é marca e não traduz (`tools/i18n_ignore.txt`). Frases com duas partes usam `Combate._then` (cada frase traduz sozinha). Fonte chinesa recortada de novo (34 caracteres).
- **Ferramentas**: `tools/combate_probe.gd` (anda N semanas e imprime as edições inteiras, o peso por peso, as listas, as promessas e os aposentados: `-- --weeks=60 [--seed=2027] [--every=10]`) e `tools/combate_shots_runner.gd` (cartão no Início, capa, leitura e cada aba depois de 42 semanas).

**Não feito**: retratos (próximo pedido); o jogador não escreve nem responde no site; nada testado em celular de verdade.

## Rodada 29 de 03/12/2026: rumo à 2.0, novas rendas da academia (APK 1.12.0)

O dono: "Ganhar dinheiro de outras formas, tem alunos na academia tbm q precisam pagar né... patrocinios, eetc.". Tudo mora em `scripts/systems/business.gd` (classe `Business`, regras; save em `GameWorld.biz`, chave `"biz"`: `price`, `classes`, `store`, `sponsor`, `offers`, `next_offer`, `sem`) e na tela nova `business` (`scripts/ui/screens/business_screen.gd`, "Negócios").

- **Preço da mensalidade** (`PRICES`): popular (mensalidade ×0,75, procura ×1,25), normal, premium (×1,4; a procura cai para 0,55 a 0,95 conforme estrutura e reputação, `price_demand_k`). Entra em `Career.student_demand` e `Career.tuition`. A tela mostra, para cada preço, quantos alunos e quanto entra (`preview`), e a fila de espera quando a procura passa das vagas: com fila, o premium rende mais.
- **Turmas além da de MMA** (`CLASSES`): infantil, feminina e condicionamento. Cada uma custa para abrir, paga um professor por semana e tem procura própria (base + reputação, vezes a estrutura de apoio; condicionamento cresce com o físico). Vagas por turma: 25 + 20 por nível de tatame. A turma infantil aumenta a chance de aparecer promessa da casa e a feminina puxa mais meninas (`Career.home_prospects`).
- **Loja** (`STORE`): lojinha no balcão (US$ 12 mil) e loja online (US$ 40 mil); vende pelo número de alunos, pela fama dos lutadores e pelos campeões (`store_income`).
- **Patrocínio da academia**: de tempos em tempos chegam duas ou três marcas fictícias (`BRAND_WORDS` + `BRAND_KINDS`) com contratos diferentes (`DEALS`: valor fixo por 52 semanas, contrato curto que paga mais por 26, ou fixo menor com bônus por vitória). O valor sai de `sponsor_value` (reputação, campeões, o lutador mais famoso, alunos). As propostas vencem em 3 semanas; o pedido aparece na caixa de entrada (`patro:<id>`, "Comercial") e abre a tela Negócios. O bônus por vitória entra em `Career._pay` (`Business.on_win`).
- **Seminários**: o profissional com popularidade 25+ dá um seminário (US$ 300 + pop^1,7), sem lesão, sem luta nas próximas 3 semanas e com 8 semanas entre um e outro (`seminar_block`). Perde a semana de treino, ganha um pouco de popularidade, e a moral sobe ou desce pelo jeito dele.
- **Onde entra no caixa**: `Business.net` soma turmas, loja e patrocínio em `Career.weekly_net`; `Business.week` lança tudo no extrato toda semana (chamado em `Career._finances`). As Finanças da Academia mostram as linhas novas e um botão "Negócios" (amarelo quando há proposta na mesa).
- **O assistente**: área nova "Negócios da academia" (gestão). Fecha a marca que paga mais no contrato inteiro, ajusta o preço todo mês pela prévia, abre a turma que se paga, abre a loja quando sobra caixa e marca seminário com quem pode. Errando, fecha a marca pior ("Tinha marca pagando mais."), põe o preço que menos rende ("Leu mal a procura...") ou abre turma que não se paga.
- **Equilíbrio** (`tools/assistant_probe.gd`, agora com uma linha de negócios por ano; tudo delegado, 5 anos, oito sementes): os negócios rendem de US$ 4 mil por semana no primeiro ano a 9 a 16 mil no quinto. Assistente fraco (q 35): caixa médio US$ 358 mil, rep média 73, 20% a 25% de erros (10% nos negócios). Bom (q 83): caixa médio US$ 416 mil, rep média 74, 6% a 9% de erros, mais vitórias no córner. Ninguém quebrou.
- **Texto novo**: 92 chaves nos seis idiomas. O nome do preço usa contexto (`I18n.tc("mensalidade", ...)`), porque "Popular" já era o preço de ingresso do evento. Nomes das marcas e sufixos ficam sem tradução (`tools/i18n_ignore.txt`).
- **Conserto**: as metas do ano na caixa de entrada eram juntadas com "; " e saíam meio em português nas outras línguas; agora com " · ".
- **Cuidado com o sorteio**: as propostas de marca têm numeração própria (`biz.seq`). Com `w.new_id()` o id das lutas seguintes mudava, e como o id semeia a luta (`Career.engine_for`), o mundo inteiro tomava outro rumo (a regressão pegou: o lutador do passeio de atletas se aposentava). Sistema novo não deve gastar `new_id` nem `w.rng` sem necessidade.
- **Fonte chinesa**: recorte refeito com os 6 caracteres novos (剂品案舞莓讨).
- **Ferramentas**: `tools/business_shots_runner.gd` (pedido das marcas no Início, a tela Negócios antes e depois de fechar a marca, as Finanças).

**Não feito**: site Combate (pedido do dono, próximo); retratos; patrocínio e turmas no papel de presidente; nada testado em celular de verdade.

## Rodada 28 de 03/12/2026: rumo à 2.0, frente 3 (jogar fácil): o assistente (APK 1.11.0)

O dono: "adicionar opçao de assistente para fazer tudo por vc automatico... nem tudo vai dar certo né, tem que ser realista e justo" e, logo depois, "O assistente vc bota por opçao e nao uma opçao unica. é tipo proposta voce delega, no camp vc delega pra ele e tal... e da para contratar assistentes melhores, ou com x atributos melhor ou pior".

- **Quem é**: um papel novo no staff, `"assistente"` (`StaffMarket.ROLES`, primeiro em `ORDER`). Cada candidato tem cinco atributos (`attrs`: `negocio`, `olho`, `treino`, `trato`, `gestao`, desvio de ±15 em torno da qualidade e média igual a ela); a qualidade é a média e o salário é `Assistant.wage_for` (200 + q²×0,2: uns US$ 450 o fraco, 900 o médio, 1.650 o bom). Três candidatos por mês, com gerador próprio (`StaffMarket.ensure_assistants`, que também completa o mercado de saves antigos), para não mexer no sorteio do resto do mundo. Ele não dá aula: não soma vagas de aluno (`Career.student_capacity`).
- **O que ele toca** (`scripts/systems/assistant.gd`, classe `Assistant`; save em `GameWorld.assist`, chave `"asst"`: `areas`, `log`, `n`, `ch`): oito áreas, cada uma ligada a um atributo, ligadas uma por uma pelo jogador (ou "Delegar tudo"):
  - *Propostas de luta* (negociação): aceita cinturão sempre e luta contra quem está até 3 níveis acima (ou com o lutador parado há 16 semanas), recusa o resto quando a proposta vai vencer; negociador bom arranca até ~9% a mais na bolsa (`_haggle`). Lutador profissional parado há 12 semanas sem proposta: desafia alguém pelo ranking (no máximo a cada 4 semanas).
  - *Renovações* (negociação): renova contrato vencido escolhendo a comissão mais alta que ele acha que passa (`Signing.renew_chance`, novo).
  - *Contratações* (olho): todo mês completa o elenco até `roster_target` (4 a 8, cresce com estrutura e reputação), pelo valor que ele enxerga (`value_seen`: nível, o teto que a casa conhece e o erro fixo do olho dele).
  - *Treino e camp* (treino): monta o camp (`camp_focus`: corte de peso grande, fôlego em luta de 5 rounds, estudar quem é do nível dele, senão o ponto forte; fora de casa com técnicos fracos; sparring se o caixa deixa) e a intensidade (pesado no começo, leve no fim, leve fora do camp com o corpo cansado).
  - *Córner nas lutas* (treino): a luta da casa sai na virada da semana (`Assistant.fight`, chamado em `Career.advance_week`), com o plano da comissão técnica.
  - *Coletiva e entrevista* (trato): o falastrão provoca, o favorito promete, o resto respeita; na entrevista pede o cinturão, chama alguém, ou reconhece a derrota (revanche quando foi apertado com rivalidade quente).
  - *Conversas com a equipe* (trato): conversa com quem está de cabeça baixa (`talk_choice`).
  - *Staff e obras* (gestão): todo mês contrata o técnico que falta, o melhor que o caixa aguenta contando o que ele traz de alunos (`spare`, `seats_gain`); com menos de meio ano de fôlego, dispensa quem custa mais do que traz (`seats_lost`, nunca ele mesmo); obra mais barata quando sobra caixa acima de uma reserva.
- **Nem tudo dá certo** (`err_p`: (100 − atributo)/100 × 0,5, entre 3% e 45%; sorteio fixo por semana e decisão, `_slip`): fecha luta contra alguém bem acima ou deixa a boa passar, esquece a renovação, erra o foco do camp ou não alivia o treino na semana da luta, monta o plano de luta torto, pega o nome pior do mercado, começa obra com o caixa apertado. O erro aparece no diário em vermelho e com o motivo ("O plano de luta de X não encaixou.", "Tinha nome melhor no mercado.").
- **Onde aparece**: tela própria `assistant` (`scripts/ui/screens/assistant_screen.gd`: o contratado com os cinco atributos, forte e fraco; um interruptor por área com o atributo que manda nela; o diário; os candidatos do mês para contratar ou trocar, herdando as áreas; dispensar), aberta pelo Início (cartão com as duas últimas anotações e linha "Assistente" no menu), pela Academia (linha do staff) e pelo Mercado (Staff). O que está com ele sai da caixa de entrada (`Inbox._manager`) e não para o Adiantar (`DashKit.needs_player`); com o córner delegado, a semana da luta mostra "Ir para a luta" e "Avançar semana". A faixa da virada da semana mostra as lutas que ele levou e quantas decisões tomou (frases longas ganham linha própria no `UIManager.banner`).
- **Equilíbrio** (`tools/assistant_probe.gd`, academia do zero, tudo delegado, 5 anos, sementes 2027 e 4242): o bom (q 83 a 84) termina com rep 69 a 79, elenco 8, estrutura 6 a 8, 45 a 54 vitórias, ~10% de decisões erradas; o médio e o fraco variam mais (rep 30 a 65), com 15% a 25% de erros; ninguém quebrou a academia. O jogador ativo do `season_probe` (semente 4242) termina 2030 com mais caixa (US$ 415 mil contra 185 mil) e menos reputação (50 contra 79).
- **Texto novo**: 86 chaves nos seis idiomas (áreas, atributos, forte/fraco, diário, linhas por foco do camp e por função contratada). Russo sem concordância de gênero em volta do nome (frases nominais). O chinês usa caracteres que já estão no recorte.
- **Ferramentas**: `tools/assistant_probe.gd` (`-- --years=N --q=60 [--seed=S] [--areas=propostas,camp]`), `tools/assistant_shots_runner.gd` (candidatos, Início com o cartão, a tela e o diário).

**Não feito**: assistente no papel de presidente; ele não decide os eventos da temporada (gala e sócios continuam pedindo o jogador); delegar direto de dentro de cada tela (proposta, camp) ainda passa pela tela do assistente; retratos (pedido do dono, depois desta); nada testado em celular de verdade.

## Rodada 27 de 02/12/2026: rumo à 2.0, frente 2 (semana da luta): coletiva e entrevista no octógono (APK 1.10.0)

Frente 2 do plano da 2.0 (ver rodada 26): a semana da luta com drama, para o empresário. Tudo novo mora em `scripts/systems/press.gd` (classe `Press`, regras) e `scripts/ui/press_kit.gd` (classe `PressKit`, telas); a luta guarda o que foi dito em `Bout.press` (save `"press"`: `k`, `fid`, `ol`, `q`, `r`, `brawl`, `kind`, `fine`, `paid`, `t`, `tq`, `tr`).

- **Coletiva** (semana da luta, no cartaz "Noite de luta" do Início, `PressKit.presser_block`): o adversário fala primeiro (`Press.opp_line`: rival com nome, campeão, desafiante do seu campeão, revanche ganha ou perdida, ou pelo jeito dele: esquentado provoca, humilde respeita, frio não fala; o resto, frase neutra) e o seu lutador responde de um jeito, num toque:
  - *respeitar*: moral +3, e na luta QI +4 e defesa +1,5;
  - *provocar*: rivalidade +16 (confusão +28), fama (×`Persona.fame_k`), hype da luta +5 (confusão +9, `Press.hype_reasons` entra em `Hype.bout`); na luta, coração +3 e QI -3 para ele, coração +3 e potência +1,5 para o adversário (menos o frio). Encrenqueiro parte para cima (50%, falastrão 15%, +25% com adversário esquentado): confusão, notícia e multa de 10% da bolsa de entrada. Humilde que provoca perde moral;
  - *prometer nocaute* (ou *finalização*, para quem é do chão, `promise_kind`): fama agora, potência (ou finalização) +4 e cardio -4 na luta (nervoso ainda perde QI). Depois (`Press.after_fight`, chamado em `Career.resolve`): cumpriu, fama +5 e moral +3 com notícia; perdeu, fama -4 e moral -3 com notícia; ganhou de outro jeito, fama -1,5. Quem provocou e ganhou ganha fama e moral; quem provocou e perdeu perde.
  - A folha da manchete mostra a frase, o que saiu dela e o que mexeu (verde para cima, vermelho para baixo). Os ajustes entram somados aos da pesagem em `Career.engine_for` (o cache da pesagem não muda).
- **Entrevista no octógono** (no resultado, logo depois da luta, `PressKit.talk_card`; rever luta antiga só mostra o que foi dito): depois da vitória, pedir o cinturão (top 6 com campeão de fora), chamar o próximo (quem é campeão) ou chamar quem está logo acima no ranking (`_callout_target`), agradecer a equipe (moral +4, +1 para o resto da equipe, reputação +0,6); depois da derrota, pedir revanche (rivalidade +22, o bastante para destravar a revanche em `Rivalry.rematch_ok` junto com o que a luta já deu), reclamar dos juízes (só na decisão) ou reconhecer a derrota; no empate, revanche ou equipe. Chamar alguém esquenta a rivalidade, e rival já aparece mais nas propostas e paga mais pelo hype.
- **Cinturão pedido pesa** (`Matchmaker.shot_promised` e a chance da proposta de cinturão): a rivalidade com o campeão soma na fila.
- **Encarada quente** (`FightStage2D.heated`, `STARE_X_HOT` 1,08): quem provocou na coletiva chega cabeça com cabeça, peito estufado, e ninguém toca as luvas. `fight_strip.gd --hot` mostra.
- **Equilíbrio** (`tools/press_probe.gd`, 6 anos, respostas em rodízio): as três respostas vencem ~60%; provocar finaliza um pouco menos, prometer cumpre ~1 em 3; confusão em ~1 de 4 provocações (multas de uns US$ 2 mil).
- **Texto novo**: 99 chaves nos seis idiomas (falas, respostas, efeitos, manchetes, motivos). Frases citadas são traduzidas antes de ganhar as aspas (`PressKit.quote`). O recorte da fonte chinesa foi refeito com os 13 caracteres novos (a partir do NotoSansSC[wght].ttf 2.004 do google/fonts, mantendo tudo o que já estava no recorte).
- **Ferramentas**: `tools/press_probe.gd` (`-- --years=N --pick=rot|respeito|provocar|prometer|nada`), `tools/press_shots_runner.gd` (coletiva, manchete, cartaz respondido, entrevista antes e depois; `-- --pick=... --talk=N`).

**Não feito**: coletiva no papel de presidente continua a de antes (depois da noite); entrevista não muda a próxima proposta diretamente (só pela rivalidade); frentes 3 e 4; nada testado em celular de verdade.

## Rodada 26 de 02/12/2026: rumo à 2.0, frente 1 (luta): encarada, anúncio do vencedor e cinturão (APK 1.9.0)

O dono: "Vamos melhorar o jogo para chegar a versão 2.0 muito melhorado de vdd". Plano proposto no mesmo dia, quatro frentes com APK cada uma, 2.0 quando as quatro estiverem prontas: 1) luta e bonecos; 2) semana da luta com drama (encarada, coletiva com escolhas, provocação, revanche); 3) jogar fácil (semana em um toque, uma decisão por vez, menos telas e números); 4) acabamento (sons, música, celular). Esta rodada é a frente 1.

- **Encarada** (`FightStage2D._intro_base`, `_staring`, `STARE_X`, `INTRO_S` 6,6 s): depois das placas de cada canto, os dois vêm ao centro, testa quase na testa, queixo baixo, punhos na cintura, o árbitro atrás no meio; a câmera fecha nos rostos (`_shot` [1,9, 0,34]); depois voltam um passo, tocam as luvas e armam a guarda.
- **Anúncio do vencedor** (`announce`, `_tick_announce`, `_announce_pose`; o corpo antigo de `_end_pose` virou `_celebrate`): depois da comemoração e do replay, os dois vêm ao centro, quem caiu levanta e baixa a cabeça, o árbitro segura os pulsos e levanta o braço de quem venceu. Em luta de cinturão o cinturão aparece na cintura (`Rig2D.belt`, `_belt`: couro preto, placas laterais e a placa grande dourada com a pedra) e o locutor fala "E O NOVO CAMPEÃO!" / "E AINDA CAMPEÃO!" (e as femininas, e o interino). A tela da luta chama `_announce` quando o resultado aparece (depois dos cartões, na decisão) e guarda o campeão de antes da luta (`_champ_before`).
- **Decisão** (`FightStage2D.decision`): o motor não manda lance "fim" quando a luta vai para os juízes; `_finish` avisa o palco, e os dois esperam os cartões lado a lado sem comemorar até o anúncio.
- **Vista 3D fora** (`AppSettings.FIGHT_VIEWS` só "2d" e "texto"; um "3d" salvo volta para "2d"; `fight_view_3d.gd` continua no projeto).
- **Câmera**: no fim por nocaute o quadro não desce mais (quem caiu não some atrás da borda); só no anúncio ele desce um pouco para caber o braço erguido.
- **Rosto**: barba por fazer em três camadas, com a borda sumindo na pele.
- **Texto novo** (seis idiomas): as seis frases do locutor. O chinês usa caracteres que já estão no recorte.
- **Ferramentas**: `fight_strip.gd` com `--announce=cinturao|simples` e `--decision=N`; os runners que pegavam "lutador livre" agora pulam os aposentados (desde a 1.6.0 o passado da liga deixa veteranos aposentados sem equipe, e o `fight_clip_runner` quebrava).

**Não feito**: rosto de perto continua no traço simples (só a barba mudou); entrada do lutador pelo túnel; frentes 2, 3 e 4; nada testado em celular de verdade.

## Rodada 25 de 02/12/2026: mundo de verdade, academia que cresce e o dono que também é empresário (APK 1.8.0)

O dono, depois da 1.7.0: "As academias n deveria ser mais facil trazer pessoas do proprio pais? E os lutadores nao deveriam refletir mais o mundo real? tipo os russos, brasileiros, etc.. etc..? sem ficar repetitido? Faça um foco em realismo" e, um minuto depois, "e lutadores deveriam pagar pra estar nas academias nao? além de dono de academia, deveriamos poder ganhar como empresario dos atletas tbm né? e melhorar a academia tbm, ter esse senso de progressão".

- **Elite com cara de mundo real** (`data/world/mma.json` `nations`: `w`, `fem`, `elite`, `elite_f`, `hub`): o país de cada lutador pesa pelo nível (`FighterGenerator.elite_t`, de 62 a 84; `pick_nation` multiplica por `elite^(3t)`), então o topo fica com EUA, Brasil e Rússia (com Daguestão e Chechênia, `elite` por origem em `fight_names.json`), mais Geórgia e Cazaquistão; China pesa mais no feminino. Na criação, o top 15 de todas as categorias: ~29% EUA, ~18% Brasil, ~7% Rússia (30% deles daguestaneses), 45 países. Amador não passa pelo filtro da elite.
- **Equipes do país e com nome local** (`WorldGenerator._make_teams`, `TEAMS_BY_NATION`, `team_local` no mma.json): EUA 8, Brasil 6, Rússia 5 (`RUS_TEAM_CULT`: duas no Daguestão, uma na Chechênia), França e Tailândia 2... Nome no idioma do lugar ("Khunzakh Wrestling Club", "Akademia Grom", "Sitchokdee", "Team Fujin"), cidade de verdade do lugar (`_team_city`), nada de nome de equipe famosa (`famous_teams`). Nome de equipe local é nome próprio: não passa pela tradução.
- **Cada um treina no seu país** (`WorldGenerator.team_for`): primeiro as equipes do país dele (mesma cidade x4, mesma região x3; os bons olham a reputação), 5% vão para fora (12% dos de nível 74+); país sem equipe manda para o polo (`hub` do país ou `default_hub`: EUA, Tailândia, Inglaterra, Brasil). Usado na criação, nas contratações das rivais (`Signing.cpu_signings`, 10 melhores livres por mês) e na metade dos amadores novos. ~80% de cada equipe rival é do país dela.
- **Sem repetir**: apelido único no mundo (`nick_used`), da cultura dele (`nicknames` por idioma, `nick_lang`, 30% em inglês), feminino para mulher (`nick_f`), de peso pesado só para os grandes e de leve só para os pequenos; sobrenome não se repete dentro da categoria (`div_last`, `NameGenerator.generate(..., avoid)`). Tailandeses com nomes novos.
- **Terra pesa na assinatura** (`Signing.home_bonus`, `home_reason`): cria da casa +0,30; mesma cidade +0,18; mesma região +0,14; conterrâneo +0,10 (mais o alojamento); de fora -0,10, compensado por alojamento e reputação acima de 55. A proposta mostra o motivo em verde ou laranja. Mercado com filtro "Conterrâneos".
- **Cria da casa** (`Career.home_prospects`, mensal): os alunos da academia viram amadores do país e da cidade dela, com `Fighter.from_gym` (save `"fg"`); chance pela quantidade de alunos.
- **Mensalidade do atleta** (`Facilities.athlete_fee`, US$ 150 por semana mais 12% por nível de estrutura; `Signing.FEES`): na proposta, bolsa integral, meia ou cheia. Amador aceita pagar; quem já é alguém quer treinar de graça (`chance` desconta pelo status). Vai no contrato (`"fee"`) e a renovação mantém.
- **Empresário** (`Career.sponsor_of`, `sponsor_commission`, `_night_bonuses`): a comissão do contrato agora vale também sobre os patrocínios pessoais dos atletas (profissional com popularidade 15+) e sobre os bônus de luta e performance da noite nas organizações grandes (`NIGHT_BONUS`). Tudo aparece no caixa e na tela da academia.
- **Estrutura** (`scripts/systems/facilities.gd`, classe `Facilities`; save `"fac"` e `"obra"` na equipe do jogador): cinco partes (tatame e salas, ringue e octógono, preparação física, recuperação, alojamento), três níveis cada, uma obra por vez, com preço, semanas e manutenção semanal. Porte pela soma (0 a 15): academia de bairro, de luta, centro de treinamento, centro de alto rendimento, referência mundial. Efeitos: mais alunos e mensalidade maior, treino técnico, físico e camp rendem mais, corte de peso mais leve, menos lesão e volta mais rápida, estrangeiro e gente de outra cidade assinam mais fácil. Obra pronta dá um pouco de reputação (0,4 + 0,3 por nível).
- **Academia desenhada** (`scripts/ui/components/gym_view.gd`, classe `GymView`): o prédio alarga com o porte, ganha letreiro aceso, segundo andar com beliches e refeitório, ringue que vira octógono com luz de evento, sala de musculação que vira laboratório, maca que vira sauna; obra com andaime, fita e as semanas que faltam. Na tela da academia, cada parte com marcas de nível, o que faz agora e o botão da próxima obra (preço e semanas, confirmação com a manutenção nova).
- **Texto novo**: 70 chaves nos seis idiomas; o chinês usa só caracteres que já estão no recorte da fonte. Apelidos e nomes locais de equipe são nomes próprios.
- **Ferramentas**: `tools/realism_probe.gd` (países, top 15, estilos por país, nomes, apelidos, sobrenomes, equipes, mercado; `-- --weeks=N`), `tools/gym_shots_runner.gd` (academia de 0 a 15, obra, mercado, propostas, ranking, ficha de um daguestanês). `season_probe.gd` e `economy_probe.gd` fazem obra, cobram mensalidade e contam as receitas novas.

**Não feito**: o lutador livre ainda acumula com os anos (o mercado cresce); nada testado em celular de verdade.

## Rodada 24 de 02/12/2026: pés para a frente, bonecos mais de verdade e menus com os bonecos vivos (APK 1.7.0)

O dono, depois da 1.6.0: "Pés dos bonecos fica ao contrario, parece curupira e podemos tornar os bonecos bem mais realistas, tanto em desenho, quando em animações. Hora de caprichar absurdamente nas animações e nos menus".

- **Curupira** (`Rig2D.joints`, bloco final "Ajoelhado, sentado ou de bruços"): quando a ponta do pé passava um pouco da lona, o ajuste deitava o pé seguindo a inclinação da canela; em toda base com o joelho na frente do tornozelo a canela inclina para trás e o pé virava para trás. Agora a perna de pé (canela mais em pé que deitada, `along.y > 0.5`) só sobe o pé até a lona do lado para onde ele já apontava (bola do pé na lona, calcanhar alto); seguir a canela ficou para quem está ajoelhado ou deitado. Varredura quadro a quadro de todos os casos da `fight_strip` (19.690 quadros, homens e mulheres): de 3.641 pés para trás em perna de pé a zero. Para conferir: `tools/feet_scan.gd`.
- **Luz e contorno** (`rig2d.gd`): luz do ginásio com mais contraste (`LIGHT`, `AMB`, `DIF`), luz de recorte dos refletores (`RIM` na textura de sombreado e `_rim(t0, t1, a, w)`, faixa clara na beirada virada para `RIM_DIR`, nos braços, pernas, costas e calção) e contorno no tom escuro de cada peça (`_ol_of`) em vez de preto chapado.
- **Desenho**: pé com peito alto e calcanhar redondo (`FOOT_TAB` novo), sem o ponto claro no tornozelo, e mais claro (`dim * 1.12`); orelha com aba, concha e lóbulo; órbita funda, têmpora em sombra e luz na testa; pescoço mais grosso com esternocleidomastoide e trapézio (`_neck`); músculos mais marcados, cotovelo e joelho avermelhados; dobras no calção (`_shorts_leg`).
- **Vida na luta** (`FightStage2D._life`, `Rig2D.blink`, `Rig2D.gasp`): piscada de cada um no seu tempo, respiração que sobe os ombros sempre que estão de pé, boca aberta com o protetor bucal na cor do córner quando falta fôlego. Pé de apoio de quem chuta ou gira o quadril (`tw` alto com a outra perna no ar) aparece encurtado, girando para o alvo sem virar para trás.
- **Bonecos nos menus** (`scripts/ui/components/fighter_stage.gd`, classe `FighterStage`): os mesmos bonecos da luta fora dela, na guarda da escola de cada um, balançando, respirando e piscando debaixo do refletor; enquadra pelo mais alto (`_tall`), `crop` corta embaixo (cartaz do joelho para cima), cada um entra do seu lado e com "Menos animação" fica parado. `FighterStage.of` (frente a frente) e `FighterStage.lineup` (fila).
  - Abertura do menu: dois lutadores frente a frente, de calção vermelho e azul, no lugar dos três rostos.
  - Cartaz grande da luta (`FightKit.faceoff` com `px >= 200`: Início e noite de luta): os dois de corpo sobre os campos do córner; o VS desce para a cintura e aparece depois que eles chegam. Os cartazes menores continuam com os rostos.
  - Ficha, Físico: o lutador de lado na guarda dele, ao lado da pesagem de frente.
  - Equipe: o vestiário, a academia em fila do mais leve ao mais pesado, com o calção da academia.
  - A barra amarela da navegação desliza da aba de antes para a nova (`bottom_nav.gd`).
- **Texto**: nada novo na tela. `M77` (código de categoria) entrou em `tools/i18n_ignore.txt`.
- **Ferramentas**: `tools/menus_shots_runner.gd` (abertura, Início, Equipe, ficha, noite de luta; roda pelo `design_shots.gd`). A varredura de pés (`tools/feet_scan.gd`) roda todos os casos quadro a quadro, sem tela, e conta perna de pé (`(an - kn).normalized().y > 0.6`, tornozelo a menos de 0,6 U da lona) com o pé para trás (`(toe - an).normalized().x * dir < -0.2`).

**Não feito**: rosto de perto ainda é simples (traço de perfil); a pesagem de frente (`BodyView`) ficou como estava; nada testado em celular de verdade.

## Rodada 23 de 02/12/2026: o passado da liga com gente de verdade e o sorteio na criação (APK 1.6.0)

O dono: "Poder Aleatorizar escudo, nome de organização, arena, pais, etc... Um problema bem ruim é que no historico dos atletas, há lutas anteriores na organização, mas os lutadores que eles lutaram não existem.. como foi feita luta por cinturão com alguém que nem está na organização".

- **De onde vinha**: `PastFights` inventava todo o passado de cada lutador, inclusive as lutas na liga (tier 2) e as de cinturão, contra nomes que não existiam no mundo (`opp` -1).
- **A liga antes do jogo** (`scripts/systems/league_past.gd`, classe `LeaguePast`; save `"lp"` em `GameWorld.league_past`): na criação do mundo (e ao abrir um save antigo sem `"lp"`) cada categoria ganha as lutas de elite de antes do jogo, uma vez só, com os dois lados de verdade: `[semana, vencedor, perdedor, tipo, cinturão]` (tipo `ko`/`sub`/`dec`/`e`/`nc`). Quem está entre os de cima tem as últimas lutas na liga (o campeão, as de cinturão: conquista e defesas); quem está mais embaixo pode ter passado pela liga, perdido e voltado para os circuitos (`kind` `cut`, as lutas depois da passagem são `after_count`); o resultado e o método de cada luta batem com o cartel dos dois e a sequência com que cada um chega ao jogo continua valendo.
- **Quem fecha a conta**: o cartel dos lutadores de cima tem muito mais vitória que derrota, então os perdedores que faltam são veteranos gerados com ficha (rosto, cartel, aposentados logo depois da última luta; `_filler`, até 8 lutas na liga cada) e cada campeão tomou o cinturão de um ex-campeão aposentado (`_ex_champ`, com as defesas dele). Num mundo novo: ~1.650 lutas na liga, ~260 veteranos e 12 ex-campeões; ~500 lutas entre dois lutadores da ativa. O save novo cresce uns 12%.
- **PastFights**: tira do cartel as lutas de `LeaguePast` e inventa só o resto, nos circuitos regional e continental (sem cinturão); as lutas da liga entram com o adversário de verdade (a linha abre a ficha dele) e o cartel que ele tinha naquela noite (`_rec_before`, pela lista crua `_raw`, sem recursão). `how()` dá método, detalhe, round e tempo.
- **Linhagem** (`title_history`): o "campeão no começo da carreira" virou o começo de verdade (cinturão vago, ex-campeão, campeão de hoje), com o nome da noite; no presidente, `LeaguePast.rename_lineage` troca para o nome da organização.
- **Save**: `Legacy._prune` não apaga quem aparece no histórico de alguém da ativa (dentro do jogo e na liga de antes); quem sai do save deixa o nome na luta (`LeaguePast.forget`).
- **Sorteio na criação** (`new_career_screen.gd`, `scripts/generation/identity_gen.gd`): "Sortear tudo" e um "Sortear" em cada seção: nome (organização ou academia, nomes inventados), país, cidade (o presidente agora escolhe a cidade da sede), arena da casa (presidente; acompanha a cidade até ser digitada), escudo (6 formatos e 8 desenhos em `TeamBadge.SHAPES`/`PATTERNS`, cores dos pares prontos ou de uma paleta forte, "Inverter"). `Team.crest_shape`, `crest_pattern` e `arena` vão no save; as equipes do mundo ganham escudo próprio (`IdentityGen.crest_of`, também em save antigo). Sigla nunca sai "SS".
- **Arena da casa**: a cidade da sede entra na lista de sedes (`Venue.cities_for`, marcada "Casa"), uma noite a cada 16 semanas é nela (`Calendar._lgc`) e, quando a noite é na arena da sede, a tela da noite e a de sede mostram o nome da arena (`Venue.place`).
- **Texto novo** (chaves nos seis idiomas): "Sortear tudo", "Cidade da sede", "Arena da casa", "Escudo", "Formato do escudo", "Desenho", "Inverter", "Casa". O chinês usa só caracteres que já estão no recorte da fonte.
- **Ferramentas**: `tools/origin_shots_runner.gd` (criação com sorteio nos dois papéis, campeão, ex-campeão, desafiante e cinturões).

**Não feito**: uns poucos lutadores de baixo chegam à liga com 0 vitórias (0-1) na passagem pela liga; a cidade da sede pode ter grafia diferente da lista da liga (Warszawa e Varsóvia); nada testado em celular de verdade.

## Rodada 22 de 02/12/2026: corpos na lona, pés e bonecos (APK 1.5.1)

O dono, depois da 1.5.0: "Corpos flutuando nas finalizaçoes, ajuste as animações e melhore os bonecos" e "Arrumar os pés tbm".

- **Por que flutuava**: a cena da finalização herdava a pose da posição em que a luta estava (`ground_pair(g)`), então uma cena escrita para a lateral, tocada da meia ou da montada, deixava os corpos inclinados no ar. Agora `SubScenes.eval` parte da posição do motor (`base_pose(g)`) e chega nos quadros da cena montados em cima da base da própria cena (`base_pose(sc["g"])`): a pose do encaixe é sempre a mesma, venha de onde vier.
- **Apoio** (`Rig2D.joints`): cada parte encosta na lona pelo próprio raio (joelho `KNEE_R`, quadril, tronco e cabeça). Sentado ou deitado (`sit`) o pé não segura o corpo: a perna é que se ajeita (pé perto da lona pisa nela, perna ao comprido deita). Mão e cotovelo não entram na lona. `hold` (perna presa numa pegada não procura a lona e fica de ponta de pé) e `swing` (perna trocando de lado no chão não levanta o corpo nem atravessa a lona).
- **Corpo em cima de corpo** (`SubScenes.support`, chaves `"on": [papel, modo, partes]` e `"lean": [papel, partes]` na cena): `"k"` abre ou fecha as coxas até o quadril sentar no outro com os joelhos na lona (montada, meia, chave de braço de cima); sem modo, deita em cima (`y` sobe o que entraria no outro); `lean` limita o tronco para o peito apoiar no de baixo. Roda antes e depois das pegadas em `_apply_ik` (`_sup`, `_sup_w`).
- **Cenas refeitas**: mata-leão, neck crank e twister (os dois deitados, quem ataca por baixo), chave de braço de cima, as três chaves de perna (quem ataca deitado de costas, quem defende sentado com a mão na lona), guilhotina e kimura de baixo, katagatame, d'arce, anaconda, ezequiel e as bases da meia, lateral e montada.
- **Quem levantava ficava "sentado"**: `Rig2D.stance()` não trazia `sit`, `zz`, `lz`, `az`, `tw`, e a mola só mexe no que o alvo traz, então quem saía do chão ficava com `sit = 1` para sempre (sem plantar os pés; com o apoio novo, ficava de joelho). `stance()` agora zera esses campos.
- **Pé** (`FOOT_TAB`, `ANKLE_H`, `Rig2D._leg`): calcanhar redondo atrás da canela, peito do pé, arco, bola e dedos. Gira em volta do osso do tornozelo (acima da sola), é desenhado por baixo da canela e sem contorno entre os dois; de ponta esticada a canela termina no osso. No ar a ponta cai (`FOOT_DROP`).
- **Bonecos**: perna e braço têm tabela própria do 2D (`LEG2D`, `ARM2D`: rótula, panturrilha, tornozelo fino, ponta do cotovelo, antebraço cheio) refinada em curva (`_profile(..., step)`, `_curve_at`). Os riscos de músculo viraram sombra e luz suaves: `_soft` (divisa que escurece para um lado e afina nas pontas) e `_glow` (mancha que some até a borda), com a transparência vinda das quatro últimas linhas da textura de sombreado (`V_FADE`), sem cor por vértice. Gomos do abdômen, peitoral, costelas, clavícula, costas, deltoide, bíceps, quadríceps, rótula e panturrilha usam isso. O 3D continua com as tabelas do `Body3D`.
- **Ferramentas**: `tools/pose_lab.gd` roda o apoio e aceita `--from=g` (cena entrando de outra posição). `_at` usa busca binária.

Custo: o desenho de um lutador passou de uns 0,49 ms para uns 0,67 ms no computador (mais vértices); a animação ficou igual. **Não feito**: omoplata e o cem quilos continuam difíceis de ler de perfil; o pé apoiado na ponta (calcanhar alto) dobra em quina; nada testado em celular de verdade.

## Rodada 21 de 01/12/2026: artes marciais de verdade na luta 2D (APK 1.5.0)

O dono: "A jogabilidade me parece um pouco estranha e os desenhos não estão bons [...] é necessário estudar os movimentos das artes marciais envolvidas (karatê, judô, jiu jitsu, Muay-thai, Boxe e etc)" e "Muito mais realismo, muito mais profundidade nos movimentos e nas lutas, que reproduzam de vdd TODOS os estilos marciais, incluindo finalizaçoes". Só a luta 2D mudou; o motor (`fight_engine.gd`), as telas e os textos ficaram iguais (nada novo para traduzir).

- **Golpes quadro a quadro** (`FightStage2D.MOVES`): cada golpe é uma lista de `[instante, pose]` como se ensina na academia (pé que gira, quadril, ombro, mão que volta para o queixo). Todos os golpes em pé têm quadros, inclusive backfist, superman, joelhada voadora, oblíquo, giratório e rodado. Nos giros o lutador fica de costas entre 0,12 e 0,82 do lance: os quadros desse trecho são escritos de costas. `_moves_for` troca os quadros por escola (karatê e taekwondo dobram o joelho alto e avançam no soco; muay thai chuta de perna reta na ponta do pé; capoeira troca os giros pela meia-lua de compasso).
- **Contato** (`CONTACT`, `_contact`): no instante do contato a luva, a canela, o joelho ou o cotovelo vai por cinemática inversa até o ponto do corpo do outro (queixo, costelas, coxa, panturrilha); bloqueado, para na guarda ou na canela dele. `_planned` calcula desde o começo do golpe o passo que falta para alcançar (`_act["reach"]`).
- **Defesa por escola** (`_defense`, `_react`): boxe esquiva e faz o pêndulo, holandês fecha a guarda, muay thai recua o tronco e apara com a canela, karatê e taekwondo saem do alcance ou aparam, capoeira desce na esquiva, quem vem da luta agarrada muda de nível.
- **Quedas** (`TD_*`, `_takedown`): double e single com entrada de nível e as mãos atrás dos joelhos ou na perna; projeções de judô (quadril, seoi, uchi mata, trip) de costas, com pegada na gola e na manga. A queda da projeção é um corte seco (`_snap`).
- **Chão** (`scripts/ui/fight2d/sub_scenes.gd`, classe `SubScenes`): cada posição (`base_guarda`, `base_meia`, `base_lateral`, `base_montada`, `base_costas`) e cada finalização é uma cena com quadros para quem está por cima (`T`) e por baixo (`B`), lista de pegadas (`grab`), aperto que pulsa (`sq`), batida (`tap`) e ordem de desenho por membro (`draw`, camadas 0 a 7 do `Rig2D.draw`). São 23 cenas de finalização mais as espelhadas de perna; `SubScenes.key_for` escolhe a cena pelo golpe do motor, por quem ataca e pela posição. O eixo da cena é `_ground_e` (para onde apontam as pernas de quem está embaixo); nas costas quem deu as costas vira para o outro lado, e ao levantar ele se vira em vez de atravessar o outro.
- **Pegadas** (`_ik`, `_apply_ik`, `SubScenes.apply_grab`): formato `[quem, membro, em quem ou "mat", junta, dx, dy, dobra, t0]`. As da posição entram e saem aos poucos (`_holds`); as da cena e as do golpe têm peso direto. `"nk"/"fk"` leva só o joelho ao alvo e `"ne"/"fe"` só o cotovelo. A pose crua das molas é guardada em `_raw` e devolvida no quadro seguinte, então a cinemática nunca entra na mola.
- **Clinch**: plum com as duas mãos na nuca, ou nuca e costas; quem bate solta só o braço do golpe.
- **Transições**: raspagem (quadril sobe, o de cima tomba, corte), mat return (o de baixo senta para levantar e é puxado pela cintura), passagem e reposição mais rápidas e sem flutuar.
- **Rig** (`Rig2D.joints`): pé que ficaria abaixo da lona deita seguindo a canela (ajoelhado, sentado, de bruços).
- **Ferramentas**: `tools/pose_lab.gd` desenha as cenas de `SubScenes` numa régua em U, sem molas (`--only=base_guarda,armbar_t --ps=0.3,1.0 --u=62`). `tools/fight_strip.gd` ganhou `--peak`, `--ptype`, `--only`, `--tones`, `--ba/--bb`, `--sw/--sh` e os casos `fins` (`--subs="triangulo:b:guarda:fim,..."`), `quedas`, `golpes`, `golpes2`, `defesas`, `trans`.

**Não feito**: a anaconda no chão usa a cena do d'arce; o cem quilos é desenhado como kesa gatame (o boneco é de perfil e não deita atravessado); depois da projeção o derrubado aparece de bruços um instante antes da guarda; sons continuam os mesmos; nada testado em celular de verdade.

## Rodada 20 de 25/11/2026: retoque na luta, nos bonecos e atalhos (APK 1.4.1)

O dono: "Acho que podemos dar mais um retoque em todo o jogo e nas animações e lutas" e depois "Caprichar bastante nos bonecos 2d e em mecanicas de qualidade de vida".

- **Chão** (`FightStage2D._ground_base`): guarda fechada com quem está por cima ajoelhado colado no quadril e a perna de baixo passando por cima da cintura (desenho em camadas: `layered` vale também para a guarda, não só para as costas); meia e lateral peito no peito com os braços dobrados; montada com a guarda alta; nas costas os braços fecham no pescoço. No chão o `plant` (pé plantado) desliga. O `y` negativo da pose é zerado em `_spring`: não serve para afundar ninguém.
- **Juiz** (`_animate_ref`): no chão fica do lado das pernas de quem está embaixo, a 4 U; colado na grade dá a volta pela cabeça.
- **Impacto**: `_kick` é um tranco de câmera na direção do golpe (mola), além do tremor. No knockdown as pernas cedem logo (`kd` entrou na lista `fast` e a câmera lenta dura 0,9 s), então a queda é o que passa devagar.
- **Bonecos** (`Rig2D`): luva com almofada, costuras, pontas dos dedos, polegar e tira do punho; pé com dedos, peito do pé e tornozelo; olho com íris na cor do rosto gerado (`eye_col`), pupila, brilho e pálpebra; narina e maçã do rosto; `sheen` (suor) só aumenta com o cansaço e acende ombro, antebraço e testa.
- **Atalhos** (`inbox_screen._bulk`): presidente com duas ou mais pendências de card ou cinturão vago ganha "Deixar N com o matchmaker" (`Org.matchmaker_now`: fecha as disputas vagas sem esperar as 10 semanas e completa os cards das próximas 6); manager com dois ou mais camps ganha "Deixar N camps com o técnico".
- **Texto**: frases de apoio de temporada, sócios, metas e eventos do presidente encurtadas. Essas chaves mudaram no português: os catálogos de idioma precisam das novas.
- `tools/fight_strip.gd` ganhou o caso `pos` (as cinco posições de chão em sequência). Para ver o chão use `--sw=780 --sh=790`.

**Não feito**: raspagem, levantar e finalizações continuam com a animação antiga; o interino e a unificação não entram no atalho do matchmaker; nada testado em celular de verdade.

## Rodada 19 de 25/11/2026: seis idiomas (APK 1.4.0)

O dono: "Acho que já vale fazer a tradução pro Ingles, Espanhol, Alemão, Frances, Russo e Chines". O português continua sendo o texto-fonte escrito no código e nos JSON; os outros idiomas são catálogos.

- **Catálogo** `data/i18n/<idioma>.json` (en, es, de, fr, ru, zh): chave = texto em português, valor = tradução. Chaves com `%s`/`%d`/`{nome}` viram moldes; no valor, `{1}`, `{2}` reordenam os trechos e `[[m|f]]` escolhe o gênero que o português marcou (`{o}`, `{ao}`, `Nascid%s`). Chave com contexto `ctx|texto` (lida por `I18n.tc`): `visual|Mosca` (barba) e `treino|Leve` (intensidade). Plural russo "2–4|5+"; adjetivos de nacionalidade "masc|fem".
- **Motor** `scripts/core/i18n.gd` + `pattern_translation.gd` (o auto-translate dos Controls chama sozinho). Para texto montado sem chave inteira, corta em " · ", ": ", ", ", ". " etc., guarda número, ponto e "(…)" do fim e número do começo; moldes quase sem texto fixo ("%s a %s") só por último. Texto desenhado à mão (placas da luta 2D, tabelas, gráfico) passa por `I18n.t`. `I18n.shutdown()` (chamado pelo GameManager) evita o abort na saída.
- **Nomes próprios** (02/12/2026): a palavra de um nome de equipe, organização ou arena (o `{w}`/`{c}` dos moldes "Equipe {w}", "Liga {w} de Combate", "Arena {w}") traduz pela chave `marca|palavra` (`marca|Tubarão`), antes do sentido comum da palavra ("Samurai" o coque, "Âncora" a barba). A cidade de um molde (`{c}`) tem a chave `cidade|nome` para os poucos casos que batem com outra palavra (`cidade|Vitória`, `cidade|Granada`). Equipes do mundo ficam gravadas em português e aparecem traduzidas; o nome que o jogador sorteia na criação (`IdentityGen`) já nasce no idioma do jogo (`I18n.t(molde)` + `I18n.brand(palavra)`), porque vai para um campo de texto e é o que fica gravado. Palavra nova em `IdentityGen` ou em `team_words` pede a chave `marca|…` nos seis JSON (o `i18n_check.py` cobra). Os catálogos são editados direto no JSON. `I18n.ctx("nivel", "Médio")` separa o "médio" de volume e ritmo do peso-médio, que é a chave `Médio` (antes saía "Medium" no lugar de "Middleweight").
- **Revisão da 1.8.0** (02/12/2026): (1) equipe estrangeira com nome local fica inteira como veio; em russo e chinês os moldes em inglês têm duas formas no catálogo (`"{w} Fight Club": "Файт-клуб «{w}»|{w} Fight Club"`) e a segunda vale quando a palavra não tem chave `marca|` (antes saía "Академия «Table Bay Fight»"). (2) A palavra de um nome (`{w}`, `{c}`) só traduz por chave exata (`marca|`, `cidade|` ou a própria palavra), nunca por pedaços. (3) Nome e sobrenome de lutador (listas de `data/names`) não se traduzem dentro de frase: "Cruz", "Marco", "Mercado", "Moreno", "Russo" também são palavras do jogo e viravam "Cross", "Milestone", "Market". Rótulo que mostra só o nome, o sobrenome ou o apelido desliga a tradução do nó (`auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED`); faça o mesmo em rótulo novo desse tipo. (4) Os moldes aceitam `%+d` e `%02d` (as três frases com `%+d%%` da academia não traduziam). (5) Em alemão a tradução de um trecho em minúsculas guarda a maiúscula do substantivo. (6) Nome de equipe com " e " dentro pede chave própria igual ao nome ("Team Ferro e Fuoco"), senão o molde "%s e %s" traduz o meio.
- **Formatos** (`Fmt`): dinheiro (M/K, Mio./Tsd., млн/тыс., 万/亿), separador decimal e de milhar, meses, datas, ordinais, plural russo. Pesos (`Matchmaker.division_name`) vêm do catálogo fora do português.
- **Fontes**: Noto Sans (cirílico) e um recorte do Noto Sans SC entram como fallback de cada Saira (`Fonts.add_fallbacks`). O recorte chinês só tem os caracteres usados em zh.json: mudou o zh, recorte de novo com `pyftsubset NotoSansSC.ttf --text-file=… --layout-features='*'`. Créditos e licenças com a entrada Noto.
- **Idioma**: o do aparelho na primeira vez (sem tradução, inglês), Opções › Idioma, ou `--lang=xx`. Rodando pelo editor/ferramentas sem `--lang` fica em português, para os `tools/*_runner.gd` (que acham botões pelo texto em português) continuarem funcionando.
- **Ferramentas**: `tools/i18n_check.py --lang=xx --list` (o que falta), `--i18n-miss=ARQ` nos passeios de tela grava todo texto que apareceu sem tradução, `tools/i18n_cover.py` confere um desses arquivos. Texto novo no código precisa de chave nos seis JSON.
- Conferido com os passeios de tela nos seis idiomas (início, ficha, card e sede do presidente, luta ao vivo com narração e gritos do corner, coletiva, visual).

**Não feito**: nomes de cidades natais ficam na grafia local (Roma, München); apelidos brasileiros ficam em português; algumas concordâncias de gênero em russo/francês foram resolvidas com frase neutra. Ninguém nativo revisou as traduções.

## Rodada 18 de 25/11/2026: cara de cartaz de luta (APK 1.3.0)

O dono, ao receber o 1.2.0: "deixar ui e UX com menos cara de ia por favor". Leitura: azul-escuro com dourado, cartões arredondados com filete empilhados, cápsulas, frases de apoio e slogan em três tempos são o que dá cara de coisa gerada. Resposta: identidade própria de cartaz e transmissão de luta. Nenhuma regra do jogo mudou.

- **Cor** (`UIColors`): preto neutro em degraus (sem azul), texto cor de papel, amarelo de cartaz `#FFCF0D` no lugar do dourado. `UITokens.HAIRLINE` e `BAR` acompanham.
- **Forma** (`UITokens`, `tools/build_theme_runner.gd`): nada arredondado. `R_*` valem zero; botões, etiquetas, destaques e retratos levam o corte em diagonal nos quatro cantos (`CUT_SM`, `CUT`, `CUT_LG`, feito com `corner_detail = 1`), que é o octógono do emblema. `sb(bg, cut, ...)` agora recebe o corte. Cartão é chapa lisa sem contorno; destaque é moldura amarela de 3 px. O retrato (`Portrait.SHADER_TILE`) corta os cantos no shader.
- **Letra**: títulos (`UIKit.HEADLINES`: Title, Screen, Section, H2, Display) em Saira comprimida pesada e caixa alta, com entrelinha fechada; botão primário e abas em caixa alta; etiquetas (`UIKit.pill`) em caixa alta; `UIKit.badge` é só o número grande, sem quadrinho.
- **Peças**: `UIKit.section_header` é título de cartaz sobre um fio grosso (sem a marquinha colorida); segmento escolhido é chapa clara; a aba ativa da navegação é uma barra amarela no alto (sem cápsula); fundo das telas quase liso (`main.gd › _add_night`).
- **Cartaz** (`FightKit.faceoff`): os dois lutadores recortados sobre o campo do corner, cortado em diagonal, "VS" no meio, sobrenome em letra de cartaz. Vale para Início, Noite de luta, propostas, card, gala. O cabeçalho da ficha (`FighterScreen._header`) segue a mesma ideia com um lutador só.
- **Texto**: slogan do menu desligado (`BrandLogo` com `with_tagline` falso por padrão); o guia do Início ficou só com o passo e o botão; frases que explicavam regra saíram ou viraram uma linha de dado na ficha, academia, camp, propostas, desafio, noite; subtítulos das linhas de menu do Início e da Equipe saíram; botões primários mais curtos.

**Não feito nesta rodada**: telas do presidente só passaram pela troca de tema e pela revisão visual, os textos de apoio delas (TV, sede, organização, temporada) continuam longos; ícones são os mesmos; a tela de visual (`look_screen`) não foi redesenhada.

## Rodada 17 de 25/11/2026: luta viva e vida dos lutadores (APK 1.2.0)

O dono, depois do 1.1.0: "ta rapido o jogo ta perfeito, mas nao é divertido, nem intuitivo, nem facil de jogar", "numeros e telas demais, clique demais", "animações absurdas", "mais personalidade, mais historico dos lutadores, mais vida deles", "sem microcopy", "chechenos e russos", "todos que refletem a vida real", "estilos diferentes, coisas raras".

**Luta 2D**
- `Rig2D`: pés plantados (`plant`, `feet`, `feet_up`, `feet_tap`, `free`), passos (`step_feet`, um pé de cada vez, o mais atrasado primeiro) e perna resolvida do quadril até o pé dentro de `joints()`; o quadril desce na passada larga e o calcanhar de trás levanta. Chute e joelhada soltam a perna (`free`, ligado pelo palco em `_free_legs`).
- `FightStage2D._spring`: cada junta é uma mola (tabela `SPRING`: frequência parado, no lance, amortecimento); cansado responde mais mole. `_jolt` soma velocidade no impacto, `_push` empurra o corpo e a dupla anda junto (`_cx`).
- `_life` por escola (`guard`: boxe, dutch, thai, karate, tkd, capoeira, wrestler, judo, bjj, mma) e por lutador (`Rig2D.manner`: ritmo, balanço, altura das mãos, cacoete, pressão, comemoração). Castigo aparece na postura (perna batida, costela, rosto).
- Nocaute cai de quatro jeitos (`_ko_kind`, pelo último golpe); comemoração pela personalidade (`manner.cele`: frio sai andando, humilde ajoelha, guerra grita, show pula).
- Calção de cada um (`kit_cut`, `kit_stripe`, `kit_band`, cores próprias para quem não tem equipe).
- Palco com 47% da altura da tela em pé; a câmera usa `tall` para fechar mais.

**Luta jogável**
- `FightEngine.begin_round()` / `step_round()`: o round corre aos poucos (mesma sequência do `run_round`). A tela gera os trechos conforme o relógio anda, então `set_plan` no meio do round vale dali em diante.
- `FightScreen.SHOUTS`: gritos do corner no rodapé (em pé, por cima, por baixo). Gritar de novo solta. Sem abas durante o round: só as três últimas linhas da narração. Números e placar ficam no intervalo; o plano completo abre por um botão.
- "Noite de luta" (antigo plano de luta): frente a frente, leitura do técnico, plano em uma linha, Simular e Ir para a luta. O resto abre em "Plano e detalhes".

**Vida dos lutadores**
- `PastFights`: lutas de antes do jogo, geradas na hora a partir do cartel (nunca gravadas), coerentes com sequência, cinturões e datas. `tools/past_probe.gd` confere.
- `Bio` + `data/world/bio.json`: terra por cultura (Daguestão, Chechênia, Tartaristão, Ossétia), herança de família, frases de vida, linha do tempo, dons raros (`Fighter.gift`, entram no `Styles.profile`) e artes raras para o país.
- Ficha: primeiro quem ele é (escola, dom, traços, história), depois três barras, pontos fortes e fracos; os dezoito atributos abrem em "Todos os atributos". Carreira: marcos, lutas (do jogo e de antes), depois curvas e médias.
- `TutorialKit.tip` desligado (`force_tips` liga de volta).

**Não feito nesta rodada**: revisão de todos os textos de apoio das outras telas; animações de chão continuam as antigas (só ganharam mola); 3D não foi tocado.

## Rodada 16 de 24/11/2026: interface 2.0 (APK 1.1.0)

Pedido do dono logo depois do 1.0.0, nas palavras dele: "Eu acho toda a UI lenta, feia e
demorada. UX também péssimo, repense toda ela e refaça". A rodada refaz a base da interface
(velocidade), o visual (tema) e os caminhos (menos toques e menos leitura). Nenhuma regra do
jogo mudou: `fight_soak` dá os mesmos números e os saves antigos abrem igual.

**O que estava lento (medido no servidor; celular fraco é 6 a 8 vezes mais):**

- Cada retrato era uma malha de ~30 mil triângulos, refeita em 90 a 180 ms e redesenhada em
  todo quadro. Doze retratos na tela custavam ~100 ms por quadro no desenho por software.
- Toda tela remontava todos os nós a cada vez que aparecia (30 a 70 ms já com tudo em cache).
- A virada da semana (~350 ms) rodava na linha principal, com a tela parada.
- Dicas grandes e avisos empilhados cobriam o conteúdo.

**Velocidade:**

- **Retratos em imagem** (`scripts/autoload/portraits.gd`, autoload `Portraits`, e
  `scripts/ui/components/portrait.gd`, classe `Portrait`). O `PortraitView` continua sendo quem
  desenha, mas uma vez só: as camadas são montadas numa linha de trabalho (`build_layers()`),
  fotografadas num `SubViewport` e guardadas como textura, na memória (até 80 MB, sai a menos
  usada) e no disco (`user://cache/retratos`, WebP, até 4000 arquivos). A tela mostra uma
  silhueta até a imagem chegar. Três tamanhos guardados (`SIZES`); `VERSION` entra na chave:
  **aumente quando o desenho do retrato mudar**, senão o disco devolve o retrato antigo.
  `FightKit.portrait`, `cutout` e `staff_portrait` já devolvem `Portrait`; `Portraits.prewarm`
  adianta a equipe e os campeões. Um `spec` com `"temp": true` não vai para o disco (miniaturas
  do editor de visual). Quem ainda usa `PortraitView` vivo: o retrato grande do editor de
  visual e as três caras do menu.
- **Telas em cache** (`BaseScreen.on_show`): a tela só é remontada se o carimbo mudou
  (`GameManager.rev`, a semana, o formato da janela, menos animação). `rev` sobe quando o mundo
  muda (`save_now`, virada de semana, abrir ou começar carreira) e a cada toque que não trocou
  de tela (`main.gd`, `_after_tap`): quem muda o mundo sem salvar precisa subir `rev`.
- **Virada de semana fora da tela** (`GameManager.advance_week_async`, `WorkerThreadPool`), com
  o aviso animado (`UIManager.busy`). Sem tela (`--headless`) roda direto. O fluxo inteiro dos
  dois Inícios está em `DashKit.close_week(screen, many)`.
- **Figura de corpo inteiro e editor de visual**: a cabeça do `BodyView` é montada em outra
  thread quando `live = false` (é assim em `FightKit.body`, o da ficha; o padrão `true` segue
  na hora, para as folhas de teste). No editor, o retrato grande troca por
  `PortraitView.set_face_async` (monta num retrato solto, guarda com `cache_store` e só então
  mostra) e as miniaturas são `Portrait` em imagem. **Toda tarefa do `WorkerThreadPool` precisa
  de `wait_for_task_completion`**: sem isso o jogo aborta ao fechar (aconteceu no teste).
- Scripts das telas carregados em segundo plano na abertura; transições de 0,07 a 0,14 s;
  entrada dos cartões mais curta (`Anim`); um aviso por vez, no alto, por cima da barra.

**Visual ("noite de arena"):** paleta nova em `UIColors` (azul quase preto, dourado da marca
como única cor de ação, estados vivos, cantos vermelho e azul), raios e fios em `UITokens` e o
tema inteiro refeito em `tools/build_theme_runner.gd` (**rodar `build_theme.gd` depois de
mexer nele**): cartões arredondados com fio, botão principal dourado com "lábio", fichas em
cápsula, abas com filete, rótulos `Kicker`. Fundo com brilho no alto e os dois cantos
(`main.gd`, `_add_night`), caixa numa cápsula na barra do topo, cápsula dourada no item ativo
da navegação. A cor da equipe saiu dos botões: fica no escudo e no fundo do retrato
(`FightKit.tone_of`). Peças novas no `UIKit`: `kicker`, `badge`, `pill` em cápsula.

**Caminhos:**

- **Início** (os dois papéis) na ordem do que a semana pede: a luta de hoje ou a próxima, o
  passo do guia, o que espera decisão; depois a casa, a equipe, a temporada, a agenda e as
  notícias. Com luta da casa na semana, o rodapé tem **Simular** e **Ir para a luta** (não há
  mais botão travado).
- **Adiantar** (ao lado de Avançar semana): fecha semanas até aparecer algo que peça o jogador
  (luta da casa ou noite da liga, novidade na caixa de entrada, gala, sócios, caixa no
  vermelho), no máximo 12, e para com um toque (`DashKit.needs_player`). O arquivo é gravado
  uma vez, no fim (`GameManager.batch`).
- **Ficha do lutador**: os 18 atributos num cartão só, em duas colunas, na primeira dobra
  (`FightKit.attr_card`); depois potencial e moral (o "o que pesa" abre com um toque), rivais,
  físico, estilo e personalidade. O mesmo cartão de atributos serve a proposta e o plano.
- **Plano de luta**: o plano e a leitura do técnico vêm logo abaixo do confronto; pesagem e
  camp viraram um cartão ("Como chegam").
- **Mercado**, **Equipe** e **Academia** com menos texto: uma linha no lugar de cada
  parágrafo, finanças em três números e cinco lançamentos, atalho para o Mercado na Equipe.
- **Dicas** em faixa de duas linhas (um toque abre, outro fecha); guia dos primeiros passos
  compacto; a faixa da semana virou o aviso do alto.
- **Editor de visual**: as miniaturas de cabelo e barba são imagens (eram trinta retratos
  vivos na tela).

**Ferramenta nova:** `tools/page_shots_runner.gd` abre um save e captura cada tela do topo ao
fim da rolagem (comando no fim desta nota). As rotas de captura que apertam "Avançar semana"
esperam a virada terminar (`DashKit.closing`, `GameManager.turning`).

**Verificação:**

- `check_scripts`: 164 scripts, 0 erros. `fight_soak --n=100`: KO 10,8%, TKO 10,6%, FIN 23,6%,
  DEC 53,6%, EMP 1,5% (igual à 1.0.0). `world_sim` de 52 semanas nos dois papéis, sem erro.
- As 23 rotas de captura (em pé, deitado e tablet), 0 erros de script. A gala deitada ganhou
  uma dobra (24 e 20 telas em `l_sea` e `l_seap`): as linhas com retrato ficaram mais altas.
- `screens_perf` no save de 60 semanas, tempo até a tela estar desenhada (dois quadros, desenho
  por software, cache de retratos vazio), 1.0.0 → 1.1.0: Início 2092 → 336 ms, Rankings 3900 →
  274, Mercado 1526 → 226, Resultados 3282 → 230, Cinturões 994 → 217, ficha de campeão 710 →
  289, ficha de lutador da casa 566 → 251, Equipe 254 → 181. A montagem do editor de visual
  caiu de 802 para 19 ms (o retrato grande chega depois, sem travar). O piso desse teste é de
  ~160 ms (a tela de opções), que é o custo de dois quadros no desenho por software.
- `save_flow_test`: virada pelo botão, Adiantar e Continuar (ver a saída do teste).

**Não testado em celular de verdade**; a velocidade em aparelho fraco continua estimativa.

**Em aberto:** o primeiro desenho de cada retrato ainda custa (a silhueta aparece antes); as
telas do presidente herdaram o tema e a ordem nova do Início, mas não foram redesenhadas uma
a uma; o dono ainda não disse qual celular usa.

## Rodada 15 de 24/11/2026: lançamento (APK 1.0.0)

Última etapa do roteiro: ícone, abertura, créditos, configurações finais e build. Nenhum
sistema do jogo mudou: é marca, interface e um caminho novo no `GameManager` (voltar à cópia
de antes da atualização).

- **Marca** (`tools/gera_marca.py`, Pillow e numpy; sai em `assets/brand/`). O emblema é o
  octógono com o anel metade vermelho e metade azul (os dois cantos), a lona escura e a lua
  dourada da "noite". Peças: `emblema.png` (768 px, usado no jogo; o `.import` dele tem
  `mipmaps/generate=true`), `icone.png` (512, `config/icon`), `icone_192.png`,
  `icone_frente_432.png`, `icone_fundo_432.png` e `icone_mono_432.png` (os quatro
  `launcher_icons/*` do preset: ícone antigo, adaptável e de uma cor), `abertura.png` (1024,
  `boot_splash/image`: o emblema ocupa 40% do lado) e `facho.png` (o facho de luz). Com uma
  segunda pasta o script gera também as peças da loja (`icone_loja_512.png` sem cantos e
  `destaque_1024x500.png`). O `icon.svg` antigo saiu do projeto.
- **Abertura** (`scripts/ui/brand/`). `BrandBackdrop` desenha o clarão e os dois fachos
  (`beam` de 0 a 1). `BrandLogo` põe emblema, "NOITE DE", "LUTA", filete e chamada à mão,
  medindo pela tinta da fonte (`ASCENT` e `CAP`), com `mix` (0 = só o emblema no meio) e
  `bar_grow` para animar e `side_by_side` para o celular deitado. `IntroOverlay` começa igual
  à imagem de abertura da engine (mesma cor, mesmo tamanho), traz os fachos, toca o gongo com
  vibração, pulso e eco do emblema, abre espaço para o nome e sai sozinho em 2,25 s (um toque
  pula). Toca uma vez por vez que o app abre (`MenuScreen.opened`); não toca com "Menos
  animação", sem tela, nem com `AppSettings.intro = false` (as ferramentas `design_shots`,
  `look_shots`, `save_flow_test` e `screens_perf` desligam; `--abertura` liga).
- **Tela inicial** (`menu_screen.gd`): a marca em cima, os três rostos no meio, os botões
  embaixo (o conteúdo tem a altura da tela como mínimo e dois espaçadores), "Opções" e
  "Créditos" lado a lado e a versão no rodapé. Deitado vira duas colunas. Os tamanhos mudam
  com a altura (`tall` a partir de 1200) e no tablet (`big`).
- **Créditos e licenças** (`credits_screen.gd` e `licenses_screen.gd`, telas `credits` e
  `licenses`): versão, o que é o jogo, a assinatura lida de `data/credits.json` (linha com
  nome vazio não aparece, e **hoje está vazia: o dono ainda não disse como quer assinar**),
  "Feito com" (Godot com o texto da licença MIT de `Engine.get_license_text()`; fonte Saira
  com `assets/fonts/OFL-Saira.txt`; os 102 componentes de `Engine.get_copyright_info()`, cada
  um com seus avisos e o texto das licenças de `Engine.get_license_info()`), universo fictício
  e privacidade (sem internet, sem anúncios, sem coleta de dados). `_reflow` desfaz as quebras
  de 80 colunas dos textos.
- **Opções** (`settings_screen.gd`): cartões de Som (efeitos, volume Baixo, Médio ou Alto =
  30, 60 ou 100, vibração), Luta ao vivo (velocidade e 2D, 3D ou texto), Tela (menos
  animação), com a carreira aberta a ajuda e "Sair para o menu", ou, no menu, "Carreira salva"
  (voltar à cópia de antes da atualização, com `GameManager.restore_backup()`, e apagar a
  carreira) e Sobre. As chaves
  de ligar e desligar ganharam desenho próprio (`UIKit.install_switches`, chamado em
  `main.gd`): a desligada do Godot quase sumia no fundo dos cartões.
- **Build**: versão 1.0.0, código 17. `armeabi-v7a` ligado: o APK serve também em celular de
  32 bits (passou de 35 para 61 MB). Descrição do projeto atualizada.
- **O AAB da loja não foi gerado.** O build com Gradle baixa o plugin do Android do Maven do
  Google (`dl.google.com`), que a rede deste ambiente não alcança, e montar o AAB por fora
  (bundletool) foi barrado pelas regras da sessão. Com o dono liberando o endereço (um
  ambiente da nuvem próprio para este repositório, com `dl.google.com` permitido) ou fazendo o
  build no PC dele, o que falta é: Android SDK com plataforma e build-tools, o modelo de build
  do Godot (`Projeto > Instalar modelo de build do Android`, ou `android_source.zip` dos
  modelos de exportação em `android/build`), e no preset `gradle_build/use_gradle_build=true`
  com `gradle_build/export_format=1`.
- **Antes de publicar** (tudo depende do dono): decidir se publica; chave de envio dele (a de
  teste tem senha fraca e está anotada); de onde vieram os sons herdados do Mais Uma Rodada,
  que não têm licença registrada aqui (`achievement`, `applause`, `boo`, `lose`, `title` e
  `win` em `.ogg`; `back`, `click`, `tab`, `toggle_on`, `toggle_off`, `notify`, `notify_good`,
  `notify_bad` e `sign` em `.wav`; os outros saem de `tools/gera_sons.py`); a assinatura dos
  créditos; a ficha da loja (capturas em 16:9, textos, classificação indicativa, política de
  privacidade). O nome do pacote, `com.noitedeluta.mma`, não pode mudar depois de publicado.
- **Verificado**: `check_scripts` (161 scripts, 0 com erro); os 20 passeios de telas da rodada
  14 de novo (dois papéis, atletas, eventos, `look_shots`, `ui_shots` e temporada, em pé,
  deitado e tablet) com as mesmas contagens e sem erro de script; o passeio novo
  `brand_shots_runner` com a abertura ligada em pé, deitado e tablet (21 telas cada) e sem ela
  em tela curta (720×1280) e tablet em pé, que também aperta de verdade "Sair para o menu",
  "Voltar à cópia" e "Apagar a carreira" e confere o resultado; `save_flow_test` com todas as
  conferências verdadeiras; ícones e imagem de abertura conferidos dentro do APK (as quatro
  peças em cada densidade e `assets/brand/abertura.png`). `fight_soak` e `world_sim` não foram
  rodados de novo: nenhum arquivo de `scripts/systems`, `scripts/models` ou do motor mudou
  desde a 0.9.0. **Não testado em celular de verdade** (a passagem da imagem
  de abertura do Android para a do jogo, o som do gongo e a vibração só dá para conferir no
  aparelho).
- **Ficou para depois**: música; levar o save de um aparelho para outro (exportar e importar);
  o que já estava na lista da rodada 14.

## Rodada 14 de 24/11/2026: equilíbrio e polimento (APK 0.9.0)

Quinta etapa da lista do dono rumo à 1.0: economia nos dois papéis em 10 anos ou mais,
desempenho em celular fraco, migração de saves e varredura de bugs. O resultado das lutas não
mudou (`fight_soak --n=100` dá os mesmos totais, linha por linha).

- **Achado principal da varredura: "Continuar" nunca abriu o save.** `GameManager.load_save`
  lia a primeira linha (o resumo do menu) e depois chamava `get_as_text()`, que no Godot 4
  devolve o arquivo inteiro sem olhar onde a leitura parou; o JSON vinha com duas raízes, a
  leitura falhava e o menu dizia "Não foi possível abrir o save". Estava assim desde a 0.1.
  Agora o resto do arquivo é lido como bytes. Nenhum passeio apertava "Continuar"; o teste novo
  `tools/save_flow_test.gd` aperta.
- **Academia: economia refeita** (`scripts/systems/career.gd`). Antes entravam US$ 70 a 290 mil
  por ano contra US$ 260 a 300 mil de custo (caixa de 250 mil para −827 mil em 12 anos). Agora:
  **mensalidades** (`FEE` 36 por aluno por semana) de `students(w) = min(procura, capacidade)`;
  a procura vem da reputação e do apoio da cidade (`student_demand`: 60 + rep × 2,2 + (apoio −
  50) × 0,8, de 45 a 400) e a capacidade do staff (`student_capacity`: 45 do dono mais 25 +
  qualidade × 0,4 por profissional). Despesas (`upkeep`): **aluguel que acompanha a reputação**
  (`rent` = 700 + 25 por ponto), 8 por aluno e 150 por lutador mais 20 por ponto de nível acima
  de 50 (`fighter_cost`). `weekly_net` é o saldo fixo, mostrado no Início ("Fixo por semana")
  e na Academia, com aviso de procura maior que a casa ou de staff com turma vazia.
  **Dívida** (`_debt`): caixa negativo paga 0,4% de juros por semana; passando de
  `debt_limit` (80 mil + 2,5 mil por ponto de reputação) o profissional mais caro sai a cada
  4 semanas; sem staff, um **investidor local** assume a dívida (`_bailout`: caixa volta a 20
  mil, reputação cai até 2 pontos com piso de 8, apoio −2). O patrocínio do comércio agora
  cresce com reputação e alunos (`Season.sponsor`).
- **Liga: economia refeita** (`scripts/systems/org.gd`, `season.gd`). Antes sobravam US$ 140
  milhões por ano (1,69 bilhão em 12 anos, prestígio 100 no quarto ano). Agora: folha e
  estrutura de `Org.overhead` (650 mil + 15 mil por ponto de prestígio, por semana); **os sócios
  retiram 40% do lucro do ano** em dividendos (`Org.DIVIDEND`, pago em `Season.year_end`, com
  linha na cerimônia) e ano no prejuízo custa confiança; prestígio sobe cada vez mais devagar
  (`Org.prestige_gain`), decai acima de 50 e se recupera abaixo de 40; piso de 30 nas punições
  dos sócios (`Season.REP_FLOOR`). **Campeão defende duas vezes por ano**: descanso de 24
  semanas depois de luta de cinturão (`Matchmaker.REST_TITLE`; 7 nas outras) e 40 semanas para
  ser destituído por inatividade (`Titles.IDLE_WEEKS`); com isso a noite de cinturão volta a
  ser rara (antes 75% das noites tinham uma). Interesse por ingresso recalibrado em `Venue`.
  Cinturão vago há 10 semanas sem disputa marcada é preenchido pelo matchmaker quando o
  jogador delega o card (`Org._fill_vacant_belts`): antes ficava vago para sempre.
- **Fama com teto** (`scripts/systems/fame.gd`, `class_name Fame`). Todo ganho de fama passa
  por `Fame.add`: o teto depende do ranking (campeão 88 + 4 por defesa até 100, interino 88,
  top 5 86, top 10 78, top 15 70, top 30 62, resto 52, fora do ranking 42) e quem está perto
  ou acima do teto ganha cada vez menos; acima dele a fama escorre toda semana (`Fame.week`).
  Em 12 anos a elite fica estável (43 a 57 lutadores com 75 ou mais, 14 a 25 com 90 ou mais;
  antes passava de 100 e de 50).
- **Metas e conquistas ao dinheiro novo**. `Season.FIRST` com alvos menores para o primeiro
  ano do presidente; meta de caixa da academia usa `Career.weekly_net`. Duas conquistas eram
  impossíveis (500 mil e 1 milhão de pay-per-view numa noite; a conta para perto de 370 mil):
  agora 200, 300 e 350 mil. Também mexidos: ingressos esgotados (75 noites), noites quentes
  (15 e 100), 10 lutadores com fama 95 e reserva de US$ 250 milhões.
- **Desempenho** (medido aqui; celular fraco é perto de 6 a 8 vezes mais lento):
  - **Salvar não trava mais o toque.** `GameManager.save_now` (47 chamadas nas telas) só marca
    que há o que salvar; o arquivo é escrito por `flush` depois de 2,5 s sem toque, ao pausar
    ou fechar o app, no botão voltar do menu e ao fechar a carreira. A virada da semana também
    espera a pausa do jogador, mas a segunda semana seguida grava na hora (no máximo uma
    semana fica sem ir para o arquivo). Antes cada toque que salvava custava 120 ms no começo
    e perto de 1 s numa carreira de 12 anos.
  - **Save de carreira longa**: em 12 anos caiu de 13,4 MB (academia) e 10,4 MB (liga) para
    5,8 MB, e leva perto de 300 ms. Histórico de lutas, números da luta, atributos e progresso
    viram listas curtas no arquivo (`Fighter._pack_hist`, `Bout._pack_stats`,
    `Fighter._packed_attrs`; a leitura aceita o formato antigo); o histórico e o resultado já
    convertidos ficam guardados (`_hist_pack`, `_res_pack`); números quebrados com poucas
    casas; `Career._trim` agora tira das noites antigas as lutas que não são de cinturão nem
    da equipe do jogador (antes a noite inteira ficava por causa de uma luta), e aposentado
    sem título sai depois de 2 anos (`Legacy.PRUNE_AFTER` 104). Chaves do JSON sem ordenar.
  - **Semana**: 244 ms no começo e 335 ms em média em 12 anos (antes 324 a 370). Luta sem
    narração não monta mais as frases (gasta o mesmo sorteio, ver `HIT_PICKS` em
    `fight_engine.gd`: quem mudar as frases de `_hit_text` mantém a tabela igual) e o treino
    tirou contas repetidas do laço. Avisos "Fechando a semana…" e "Abrindo a carreira…"
    (`UIManager.busy`) aparecem antes de a tela parar.
  - **Telas** (mundo de 12 anos): Início 37 ms, Mercado de 123 para 57 ms (a lista comprida
    chega em blocos, `UIKit.fill_rows`), Rankings 39, Cinturões 63, Resultados 45.
- **Migração de saves**. 16 saves de oito versões (0.1.2, 0.1.6, 0.2.0, 0.2.3, 0.3.0, 0.4.0,
  0.5.0 e 0.6.0, nos dois papéis, 60 semanas cada) abrem na 0.9.0 e jogam mais 30 semanas sem
  erro; o save sai menor do que entrou. As telas foram percorridas com saves da 0.1.2, 0.3.0 e
  0.6.0. Save aberto por outra versão do jogo ganha uma cópia em `user://carreira_anterior.json`
  antes de ser regravado (o resumo do save agora leva a versão do app).
- **Outros acertos**: bandeiras que faltavam em 19 países (Cazaquistão, Uzbequistão,
  Quirguistão, Tajiquistão, Azerbaijão, Armênia, Belarus, Moldávia, Lituânia, Bulgária,
  Tailândia, Filipinas, Cuba, República Dominicana, Porto Rico, Afeganistão, Índia, Taipé
  Chinês e Vietnã; `FlagView` ganhou cruz no padrão "quarters" e crescente sobre faixas);
  "cansada de cortar peso" para lutadora; dicas da Academia, de casar lutas e da Organização
  com as regras novas; card de noite antiga avisa que só ficaram as lutas de cinturão e as da
  equipe.
- **Ferramentas novas**: `tools/economy_probe.gd` (de onde o dinheiro vem e para onde vai, ano
  a ano, por categoria), `tools/perf_probe.gd` (tempo da semana, parte por parte, e do save),
  `tools/screens_perf.gd` (abre um save e mede a montagem de cada tela) e
  `tools/save_flow_test.gd` (o caminho real: botão de avançar, save adiado, pausa do app e
  "Continuar"). O robô do `season_probe` agora disputa cinturão vago, demite staff com turma
  vazia e recusa luta acima do nível.
- **Calibragem** (12 anos). Academia ativa em quatro mundos: primeiro ano de +22 a +65 mil;
  três chegam a US$ 1,2 a 3,2 milhões com reputação de 65 a 100; o mundo de elenco fraco
  (semente 99) perde de 30 a 60 mil por ano, corta o staff e estaciona perto de zero, sem
  quebrar. Liga ativa (semente 2027): lucro de US$ 13 a 35 milhões por ano depois dos
  dividendos, prestígio 63, 73, 77, 78, 82, 85, 87, 88, 89, 93, caixa de 291 milhões no fim,
  22 a 27 lutas de cinturão por ano. Liga parada (semente 7): caixa oscila entre −19 e +18
  milhões por ano e o prestígio escorre de 48 para 27. Temporada em 6 anos (sementes 2027 e
  7): academia com 3, 0, 3, 1, 1, 3 e 3, 2, 3, 3, 3, 3 metas, 10 conquistas no primeiro ano e
  22 a 23 em seis; presidente com 3, 3, 2, 0, 3, 2 e 3, 1, 2, 2, 3, 0 metas, 14 conquistas no
  primeiro ano (eram 18) e 32 em seis, sem ultimato.
- **Verificado**: `check_scripts` (155 scripts, 0 com erro); `fight_soak --n=100` igual linha por
  linha ao da 0.6.0; `world_sim --weeks=156` nos dois papéis sem erro de script (saves de 3,4 e
  3,6 MB reabrem); `economy_probe` de 12 anos em quatro sementes da academia e na liga ativa e
  parada; `season_probe` de 6 anos nos dois papéis; 16 saves de oito versões antigas (0.1.2 a
  0.6.0, dois papéis) abrem e jogam mais 30 semanas sem erro; `save_flow_test` com todas as
  conferências verdadeiras (botão de avançar, save adiado, pausa do app, "Continuar");
  `screens_perf` num mundo de 12 anos; os 20 passeios de telas (`design_shots` nos dois papéis,
  atletas, eventos, `look_shots`, `ui_shots` e temporada, em pé, deitado 1688×780 e tablet
  1280×800) sem erro de script, e o passeio da luta de novo depois do último ajuste. O único
  `ERROR` nos registros é o do driver de som do servidor (ALSA), que não existe aqui.
  **Não testado em celular de verdade.**
- **Ficou para depois**: o save ainda é remontado inteiro a cada gravação (perto de 300 ms aqui
  numa carreira de 12 anos, alguns segundos em celular fraco, agora só quando o jogador para);
  a primeira abertura do Início e da ficha de um lutador na sessão custa uns 250 ms aqui; a
  dica "No corner" (`fight`) continua sem tela; a academia rica tem pouco onde gastar no fim.
- **Próximo**: 1.0 (ícone, abertura, créditos, configurações finais e build pronto para loja,
  AAB, se o dono quiser publicar).

## Rodada 13 de 24/11/2026: viciar (APK 0.6.0)

Quarta etapa da lista do dono rumo à 1.0: motivo para jogar a próxima semana e o próximo ano.
O motor da luta não mudou (`fight_soak --n=100` dá os mesmos totais).

- **Metas da temporada** (`scripts/systems/season.gd`, `class_name Season`). Três metas por ano,
  escolhidas na virada com sorteio próprio (`hash([seed, ano, "metas"])`, não gasta o do mundo):
  uma esportiva, uma de resultados ou de público e uma da casa. Empresário: defender cinturão,
  degrau no ranking (o melhor da casa × 0,9), disputar cinturão, vitórias, vitórias antes do
  fim, saldo positivo, três seguidas, equipe, reputação, caixa na virada, bolsas, estrear na
  Liga Global. Presidente: disputas de cinturão, noites quentes, público, cards completos,
  pay-per-view, lucro das noites, prestígio. Modos: `c` conta no ano, `r` basta alcançar, `h`
  vale como o ano terminar. Meta batida paga na hora (`Season.check` e `_reward`: dinheiro,
  reputação e +6 no termômetro); meta perdida custa na virada (5 para o presidente, 3 para a
  academia); as três cumpridas dão +5. O alvo do presidente sai da média dos últimos três anos
  (`_base`) vezes 1,03 (0,97 com prestígio de 95 para cima), com piso de 80% do alvo do
  primeiro ano (`FIRST`) e teto do calendário. Contadores do ano em `w.goals["c"]`, da
  carreira em `w.life` (`Season.bump`, `peak`); os ganchos estão em `Career.resolve`
  (`on_bout`), `Org.close_event` (`on_night`), `Signing` e `Career._pay`.
- **Pressão** (mesmo arquivo). Um termômetro de 0 a 100 em `w.support["v"]`: **apoio da
  cidade** para a academia (começa em 42) e **confiança dos sócios** para o presidente (50).
  Faixas em 20, 40 e 75 (`LOW`, `COLD`, `WARM`), com cinco nomes (`level_name`). Cada mexida
  tem motivo guardado (`nudge`, junta o mesmo motivo por até 8 semanas; `reasons` para a
  tela) e toda semana o valor volta 1,2% em direção a 50. Academia: vitória sobe (mais em
  evento grande e em casa), derrota desce pouco, campeão segura, equipe vazia, academia parada
  e caixa negativo descem; de 40 para cima o comércio local paga patrocínio semanal
  (`sponsor`), de 75 para cima lutador da terra assina mais fácil (`sign_bonus`) e a prefeitura
  premia na virada; três semanas abaixo de 20 e a cidade vira as costas (−3 de reputação, sem
  patrocínio até voltar a 40). Presidente: cada noite é comparada com as últimas seis do mesmo
  tipo (lucro e hype), noite cancelada e no prejuízo pesam, cinturão vago há mais de 6 semanas
  sem disputa marcada desce, prestígio subindo ou caindo mexe; de 75 para cima os sócios
  liberam verba (+3 de hype em toda noite, `hype_bonus`), abaixo de 20 seguram (−2); três
  semanas abaixo de 20 e vem o **ultimato** (12 semanas para voltar a 35). Ultimato perdido:
  na primeira vez, **intervenção** (15% do caixa em dividendos, −6 de prestígio, volta a 42);
  na segunda, **fim do mandato** (`Season.fired`): o jogador escolhe "Começar novo mandato"
  (`new_term`: caixa volta ao mínimo ou perde um quarto, −8 de prestígio, termômetro em 50) ou
  sai para o menu. Uma semana sem escolher e o mandato novo começa sozinho.
- **Conquistas** (`scripts/systems/achievements.gd`). 82 no total: 46 para o empresário e 44
  para o presidente (8 valem para os dois), em cinco grupos (lutas, cinturões, noites, a casa,
  temporada) e três níveis (bronze 10, prata 25, ouro 50 pontos). Cada linha de `DEFS` é
  `[chave, papel, grupo, nível, título, texto, medida, alvo, escondida]`; a medida é um
  contador de carreira (`life:...`) ou `rep`, `cash`, `debt`, `roster`, `staff`, `champs`,
  `sup`, `stars95`. `Achievements.check` roda depois de cada luta, noite e semana. Os pontos
  dão o **título de gestor** (`RANKS`: Novato, Promessa, Profissional, Respeitado, Estrela aos
  500, Lenda aos 800).
- **Cerimônia de fim de ano** (`gala_screen.gd`, tela "gala"). `Season.year_end` roda depois de
  `Legacy.year_end`, fecha as metas, guarda o balanço em `w.goals["past"]` (até 15 anos),
  sorteia as metas novas e deixa `w.gala = {year, seen: false}`. Ao avançar a semana da virada,
  `SeasonKit.after_week` abre a noite de gala sozinha, em etapas: abertura com os números da
  casa, prêmios do ano (os da academia destacados), Hall da Fama, "Sua temporada" (veredito,
  metas, termômetro do ano e conquistas) e as metas do ano novo. Dá para rever em Temporada,
  aba Anos. Os avisos de conquista esperam a cerimônia acabar.
- **Tutorial guiado** (`scripts/systems/tutorial.gd`, `scripts/ui/tutorial_kit.gd`). Cartão
  "Primeiros passos" no Início com seis passos por papel, botão que leva à tela certa e
  "Pular o guia"; os passos se cumprem jogando (`Tutorial.sync`), o último rende US$ 3 mil à
  academia e a conquista. **Dica de primeira vez** no alto de 16 telas (`TutorialKit.tip`,
  textos em `Tutorial.TIPS`), com "Entendi" e "Não mostrar dicas"; em Opções dá para religar e
  rever todas. A nova carreira tem o interruptor "Tutorial guiado".
- **Telas e peças**: tela "season" (`season_screen.gd`) com as abas Metas, Cidade ou Sócios
  (termômetro grande, linha das últimas 26 semanas, o que cada faixa rende, os motivos),
  Conquistas e Anos; cartão da temporada no Início dos dois papéis; `scripts/ui/season_kit.gd`
  (termômetro, linha de meta, linha de conquista, cartão de título, comemorações, aviso de
  intervenção e de fim de mandato); `scripts/ui/components/support_bar.gd`;
  `UIManager.award_toast` (aviso dourado com fila: dois por vez). Caixa de entrada: grupo
  "Temporada" com pendências da cerimônia, das metas novas, do ultimato e do apoio baixo.
- **Save**: `GameWorld.goals`, `support`, `life`, `feats`, `gala`, `tut` (e `pops`, que não é
  salvo). Save antigo ganha metas proporcionais ao que falta do ano, o termômetro no valor
  inicial, as conquistas que já merece sem aviso, o guia desligado e só a dica da tela nova.
- **Acertos de carona**: estreante sem luta aparecia como "sem luta há 1000 semanas" na caixa
  de entrada; prêmio do ano dizia "nocauteia com nocaute"; texto do Hall da Fama repetia as
  vitórias.
- **Ferramentas novas**: `tools/season_probe.gd` (joga N anos sozinho, ativo ou parado com
  `--lazy`, e mostra metas, termômetro, contadores e conquistas ano a ano) e
  `tools/season_shots_runner.gd` (passeio pelas telas da etapa; `--part=presidente`).
  `save_migrate.gd` agora mostra o que a temporada preencheu no save antigo.
- **Calibragem** (6 anos, sementes 2027 e 7). Academia ativa: 3, 1, 3, 3, 1, 3 e 3, 0, 1, 2,
  1, 0 metas, cidade entre 23 e 93. Academia parada: 3, 0, 0, 2, 2, 0, cidade caindo até 18.
  Presidente ativo: 3, 3, 2, 3, 2, 1 e 3, 2, 3, 3, 1, 0, sem ultimato em 6 anos. Presidente
  parado: 0, 3, 1, 3, 0, 3, com uma intervenção no segundo ano.
- **Verificado**: `check_scripts` 148 scripts, 0 erros; `fight_soak --n=100` igual; `world_sim
  --weeks=156` nos dois papéis sem erro; saves da 0.5.0 migrados nos dois papéis; passeio da
  etapa em pé, deitado e tablet; `design_shots` nos dois papéis, atletas, eventos, `look_shots`
  e os passeios da 0.5 em pé, deitado e tablet sem erro. **Não testado em celular de verdade.**
- **Ficou para a 0.9**: a economia da academia é negativa de nascença (bolsas de uns US$ 10 a
  30 mil por ano contra mais de US$ 130 mil de custo; o patrocínio local só ajuda) e a do
  presidente é generosa demais (US$ 115 milhões de lucro no primeiro ano); por isso os alvos
  de `FIRST` e as conquistas de caixa precisam de outra passada depois do reequilíbrio. O
  presidente ativo ganha 18 conquistas no primeiro ano (muita coisa de uma vez). A fama infla
  com os anos. O save cresce cerca de 1,3 MB por ano de jogo. "Cansado de cortar peso" sai no
  masculino para lutadora.
- **Próximo**: 0.9 (equilíbrio e polimento: economia nos dois papéis em 10 anos ou mais,
  desempenho em celular fraco, migração de saves, varredura de bugs).

## Rodada 12 de 24/11/2026: UI e HUD profissionais (APK 0.5.0)

Terceira etapa da lista do dono rumo à 1.0. O motor da luta só ganhou dados para a tela (não
gasta sorteio: `fight_soak --n=100` dá os mesmos totais).

- **Caixa de entrada com ações** (`scripts/systems/inbox.gd`, `scripts/ui/inbox_kit.gd`, tela
  "inbox"). `Inbox.scan(w)` roda no fim de `Career.advance_week` e ao abrir o Início ou a caixa:
  calcula as condições vivas do papel (`_manager` ou `_president`), fecha a mensagem cuja chave
  sumiu, atualiza título, texto e prioridade das que continuam e cria as novas. Mensagem:
  `{id, wk, key, cat, from, t, x, f, act, arg, pri, pend, st, rd}`. Pendência (`pend`) pede
  decisão e some sozinha quando a causa acaba; informação é notícia importada do mundo
  (`_import_news`, sem repetir, lida sozinha depois de uma semana). Empresário: noite de luta,
  proposta, equipe vazia, moral, contrato, camp, vaga de cinturão sinalizada, lutador parado,
  caixa. Presidente: incidente da semana, noite, TV, card incompleto, sede, cinturão vago,
  interino, unificação, caixa. `InboxKit.run` leva à tela da ação e `InboxKit.buttons` resolve
  ali mesmo o que dá (aceitar ou recusar proposta, renovar por 5 lutas, completar o card,
  conversar). O envelope da barra superior mostra quantas pendências estão abertas.
- **Painel inicial novo** nos dois papéis (`hub_screen.gd`, `org_hub_screen.gd`, peças em
  `scripts/ui/dash_kit.gd`): cartão da casa (selo, estrelas com "subindo" ou "caindo", caixa com
  a diferença em 4 semanas e linha de tendência `Sparkline`, três números), a noite desta
  semana ou a próxima luta com a contagem e o camp, "Para resolver" (as 4 pendências de maior
  prioridade), agenda das próximas semanas, faixa da equipe (ou dos campeões) que rola para o
  lado e as notícias. `Team.cash_log` e `rep_log` guardam 26 semanas (`Team.log_week`). Em tela
  larga a casa e o caixa dividem a mesma linha.
- **HUD da luta** (`fight_screen.gd` refeita, peças em `scripts/ui/fight_hud.gd`). Placar de
  transmissão: nome, ranking e cartel, round com as marcas dos rounds, relógio, fôlego e dano
  com o rótulo no meio e a linha de números da luta inteira (golpes, quedas, controle). Embaixo
  do palco, três abas: **Lances** (a narração), **Números** (comparação completa, da luta
  inteira ou do round, com barra dividida vermelho e azul) e **Placar** (o placar não oficial
  da transmissão round a round, feito com `FightHud.broadcast_round`, e quem leva o round de
  agora). O motor manda em cada lance narrado os números do round até ali (`ev["ls"]`, só com
  `narrate`), e o resultado guarda os cartões round a round (`result["rcards"]`, 3 juízes).
  **Ficha dos juízes**: na decisão a tabela juiz por round aparece um juiz por vez (som
  `score`, botão "Ver o resultado" corta a espera) e só depois vem o anúncio; depois de nocaute
  ou finalização entra "Como estava nos cartões". O resultado ainda ganhou "Números da luta".
  Juízes têm nome fictício fixo por luta (`FightHud.judge_names`). Luta antiga (save da 0.4.0)
  não tem `rcards` e mostra os totais como antes.
- **Celular deitado e tablet**. A luta deitada põe placar e palco à esquerda e abas, conteúdo e
  rodapé numa coluna à direita (`FightScreen._layout`, chamada de novo quando o aparelho gira;
  `BaseScreen` agora guarda as peças do esqueleto por referência e tem `fit_content`). O palco
  limita a escala pela largura (`_U = min(h / 9,6, w / 12,5)`) e fica mais alto em tela alta
  (teto de 560). Em pé, o palco encolhe para 66% quando a luta acaba, para o resultado caber.
- **Transições e animações** (`scripts/ui/anim.gd`: `stagger`, `count`, `grow`, `pulse`,
  `flash`, tudo desligado por "Menos animação" e sem tela). Cartões entram em sequência na
  primeira vez e depois de avançar a semana (`BaseScreen.play_intro`); a tela que sai desliza e
  some (`UIManager._animate_out`); a janela desce ao fechar, com um escudo que engole toque
  repetido; o aviso chega assentando; avançar a semana mostra uma faixa com a data nova, a
  diferença do caixa e as novidades (`UIManager.banner`, `DashKit.week_turn`); o saldo da barra
  superior conta até o valor novo e pisca verde ou vermelho; o envelope pulsa quando chega
  pendência. `UIManager.back` agora chama `on_hide` da tela que sai.
- **Sons de interface** sintetizados em `tools/gera_sons.py`: `week` (semana que vira), `score`
  (cartão de juiz), `cash` (dinheiro entrando), `mail` (novidade para resolver) e `sheet` (folha
  que abre). Os sons da luta saem idênticos do mesmo script.
- **Save**: `GameWorld.inbox`, `inbox_seq`, `inbox_nw`; `Team.clog` e `rlog`; `rcards` dentro do
  resultado da luta. Save antigo abre com a caixa vazia e sem importar notícia velha.
- **Ferramenta nova**: `tools/ui_shots_runner.gd` (painel e caixa de entrada do empresário; com
  `--part=presidente` os do presidente; com `--part=luta` o HUD numa luta que vai à decisão e
  noutra que acaba antes). `--prefix=`, `--tablet` e a resolução dão as versões deitada e tablet.
- **Verificado**: `check_scripts` 138 scripts, 0 erros; `fight_soak --n=100` igual; `world_sim
  --weeks=156` nos dois papéis sem erro; saves da 0.4.0 migrados nos dois papéis; `design_shots`
  nos dois papéis em pé e deitado, passeio dos atletas, dos eventos, `look_shots` e os três
  passeios da etapa em pé, deitado (1688×780) e tablet (1280×800 e 800×1280) sem erro.
  **Não testado em celular de verdade** (os sons novos também não foram ouvidos em aparelho).
- **Ficou para depois**: no tablet em pé sobra espaço embaixo dos lances (dá para pôr lances e
  números lado a lado); som de torcida de fundo na luta; a economia do presidente (0.9).
- **Próximo**: 0.6 (viciar: metas da temporada, conquistas, pressão dos sócios ou da cidade,
  cerimônia de fim de ano, tutorial guiado nas primeiras semanas).

## Rodada 11 de 24/11/2026: montagem dos eventos (APK 0.4.0)

Segunda etapa da lista do dono rumo à 1.0. Sete sistemas novos em `scripts/systems/`, com as
telas nos dois papéis. O motor da luta não mudou (`fight_soak --n=100` dá os mesmos totais).

- **Card em blocos** (`card.gd`). `FightEvent.bouts` vai da abertura até a principal (a última).
  De trás para a frente: luta principal, co-principal, resto do card principal (3, 4 ou 5 lutas
  por camada, `MAIN_CARD`) e preliminares. A ordem sai sozinha pelo peso de cada luta (`weight`:
  fama, ranking, cinturão, rivalidade, lugar combinado) até o presidente mexer à mão (`move`,
  `set_main`; daí `FightEvent.manual`). Disputa de cinturão não sai do topo. O lugar muda a fama
  de quem vence (`fame_k`: principal 1,3, co 1,15, card 1,0, preliminar 0,8) e nome grande nas
  preliminares fica contrariado (`Morale`).
- **Termômetro de hype com motivo** (`hype.gd`). `Hype.pair` devolve o valor de 0 a 100 e a
  lista de motivos com os pontos: fama dos dois (30% do nome maior, 22% do menor, pela curva
  `fame_pull`), superluta, cinturão (12), unificação (16), interino (7), rivalidade, revanche e
  trilogia (com desconto quando o público já viu demais), duelo de ranqueados, sequência,
  invicto, finalizadores, falastrão, lutar em casa. `Hype.event` é a principal inteira, 12% da
  co-principal, 2% de cada luta do resto do card principal e o que cerca a noite (numerado, TV
  aberta, card incompleto esfria). Faixas: frio até 35, morno, aquecendo a partir de 52, quente a
  partir de 70, pegando fogo a partir de 85. É este número que enche a arena, vende pay-per-view e
  paga o bônus de audiência.
- **Sede, arena e ingresso** (`venue.gd`, presidente). Cada cidade tem tamanho de mercado e poder
  de compra (`MARKET`) e lotação (`CITY_CAP`). Três arenas (`TYPES`: ginásio com 36% da lotação,
  arena, estádio com três vezes) e cinco faixas de preço (`PRICE_K` de 0,6 a 1,8). A procura sai
  do hype, da reputação e dos fatores da cidade (`crowd_factors`: mercado, lutadores da casa,
  cidade cansada de receber a liga, cidade que não vê a liga há mais de um ano e meio). Casa
  cheia dá prestígio, casa vazia tira (`fill_rep`). Sede e arena travam 3 semanas antes
  (`LOCK_WEEKS`); o preço muda até a semana da luta. `Venue.preview` faz a conta de uma escolha
  sem mexer no evento (é o que enche as tabelas da tela).
- **Contrato de TV** (`tv_deal.gd`, presidente; `GameWorld.tv`, `tv_offers`). Três parceiros
  (`PARTNERS`): TV aberta (paga 78%, patrocínio +45%, fama 25% mais rápida, +3 de hype),
  assinatura (o meio-termo) e streaming (paga 120% e leva o pay-per-view por um fixo alto por
  evento numerado). Bônus de audiência de 15% quando a noite passa de 65 de hype. Oito semanas
  antes do fim chegam três propostas; dá para pedir 10% ou 20% a mais (`ask`, pela força na mesa:
  reputação e hype médio das últimas noites); no segundo "não" o parceiro sai da mesa. Sem
  decisão, o contrato atual renova por seis meses com desconto. Saves antigos ganham um contrato
  curto de assinatura (`ensure`).
- **Rivalidades e revanches** (`rivalry.gd`, `GameWorld.rivalries`). Par de lutadores com calor
  de 0 a 100 e o motivo que mais pesou: luta apertada, disputa de cinturão, zebra, peso perdido,
  provocação pública, briga na coletiva. Esfria com o tempo e depois de trilogia decidida. Vende
  a luta, mexe com a moral, facilita o aceite e libera a revanche imediata (`rematch_ok`: calor a
  partir de 34, luta apertada, ou ex-campeão com defesas). Limite: quatro lutas entre os mesmos
  dois (`Matchmaker.face_reason`). Só guarda rivalidade de quem importa (top 40, equipe do
  jogador, seguidos).
- **Cinturão interino e unificação** (`titles.gd`, `GameWorld.interim`, `Bout.interim`). Campeão
  com lesão de 10 semanas ou mais, ou parado há 34 sem luta marcada, abre o interino (bolsa 1,3
  vez a tabela, cinco rounds, luta principal). Na volta, a luta seguinte dele é a unificação. Se
  o cinturão vagar, o interino é promovido; se o interino perder luta que não vale cinturão, o
  interino fica vago. No mundo que anda sozinho a liga marca tudo (`Titles.week`); o presidente
  decide na oferta. Para isso existir, `development.gd` passou a sortear lesões sérias (ombro 6 a
  14 semanas, joelho 8 a 24): 16% das lesões de treino e 24% das de luta dura.
- **Empresário negocia bolsa e luta** (`negotiation.gd`). A proposta chega com hype, lugar no
  card e bolsa. Pedidos (`ASKS`): 15%, 30% ou 50% a mais, mais garantido e menos bônus, apostar
  na vitória, outra data (para o camp inteiro) e um lugar melhor no card. A organização responde
  pela força do lutador na mesa (`leverage`, com motivos: fama para aquela camada, ranking,
  sequência, hype da luta, aviso curto, reputação da academia; chance de cinturão tira 14
  pontos). Ela aceita, chega no meio, mantém ou perde a paciência (3) e retira a proposta. Cada
  assunto só uma vez. No desafio (`challenge_screen`) dá para pedir tabela, 20% ou 40% a mais.
- **Vaga reservada para o cinturão** (`Matchmaker.shot_promised`, `user_shot`). Lutador do
  jogador entre os quatro primeiros pode ter a próxima disputa sinalizada (85%, 55%, 30%, 15%
  pela posição, sorteio fixo pelo campeão): a liga não marca o campeão com outro enquanto isso e
  a proposta chega com 80% de chance por semana. A ficha e a proposta avisam que vale esperar.
  O mesmo vale para o interino (`Titles.waiting_user`, `GameWorld.belt_wait`, espera 3 semanas).
- **Telas**. Novas: `venue_screen` ("venue", sede e ingressos), `tv_screen` ("tv"). Refeitas:
  `org_event_screen` (termômetro, sede, previsão das contas, card em blocos, ficha da luta com
  subir, descer, virar principal), `event_screen`, `offer_screen` (com a folha "Negociar"),
  `challenge_screen`. Mexidas: `book_screen` (interino e unificação, hype e lugar no card na
  oferta), `titles_screen`, `fighter_screen` (cartão "Rivais"), os dois inícios, `org_screen`.
  Peças: `scripts/ui/event_kit.gd` (termômetro, etiqueta de hype, card em blocos, tabelas de
  escolha) e `scripts/ui/components/heat_bar.gd` (barra de cinco faixas).
- **Save**: `Bout.interim` e `billing`; `FightEvent.venue`, `ticket`, `manual`; `GameWorld`
  `rivalries`, `interim`, `belt_wait`, `tv`, `tv_offers` (tudo só quando diferente do padrão).
  Saves da 0.3.0 abrem nos dois papéis e seguem 30 semanas sem erro. Save de 3 anos: 5,6 MB.
- **Ferramentas novas**: `tools/events_probe.gd` (hype por faixa, revanches, interinos,
  negociações e contas em números) e `tools/events_shots_runner.gd` (21 telas do presidente e,
  com `--part=empresario`, 13 do empresário).
- **Verificado**: `check_scripts` 130 scripts, 0 erros; `fight_soak --n=100` igual; `world_sim
  --weeks=156` nos dois papéis sem erro; saves da 0.3.0 migrados nos dois papéis; `design_shots`
  nos dois papéis, passeio dos atletas, `look_shots`, os dois passeios da etapa e um passeio em
  tablet (1280×800) sem erro. **Não testado em celular de verdade.**
- **Ficou para depois (0.9)**: a economia do presidente continua frouxa (de US$ 12 mi para perto
  de US$ 200 mi em 2 anos; Fight Night dá perto de US$ 1,9 mi e numerado perto de US$ 6,6 mi de
  resultado): sede, ingresso e TV já mudam a conta de cada noite, mas o nível geral precisa de
  aperto. Na sonda do presidente quase toda noite fica de "aquecendo" para cima porque ela marca
  cinturão em toda noite; conferir jogando. O equilíbrio da negociação só foi visto por sonda.
- **Próximo**: 0.5 (UI e HUD profissionais: painel inicial novo, caixa de entrada com ações,
  transições e animações, HUD da luta com estatísticas ao vivo e ficha dos juízes, sons, celular
  deitado e tablet).

## Rodada 10 de 24/11/2026: atletas de verdade (APK 0.3.0)

Primeira etapa da lista do dono rumo à 1.0. Seis coisas, todas ligadas à simulação e às telas, nos
dois papéis. O motor da luta não mudou (`fight_soak --n=100` dá os mesmos totais).

- **Moral e humor** (`scripts/systems/morale.gd`, `Fighter.morale` 0 a 100, `mood_log`). A moral
  anda 7% por semana na direção de um alvo (`Morale.target`) feito de motivos com texto
  (`Morale.factors`: sequência, último resultado, luta marcada, tempo parado, ranking, qualidade
  da academia, contrato, lesão). Resultado de luta dá um tranco na hora (`after_fight`), pesado
  pelo jeito do lutador (frio sente menos, nervoso mais). Efeitos: treino de 0,88 a 1,10
  (`train_k`), coração e QI na luta (`fight_mods`), renovação (`renew_mod`); infeliz por muito
  tempo avisa e pode ir embora. **Conversa** (`TalkSheet`, a cada 4 semanas): elogiar, cobrar,
  prometer luta ou dar folga; cada traço reage de um jeito (`Morale.talk`). Cartão "Moral" na
  ficha, etiqueta ao lado do nome na Equipe, seção "Pedem atenção" no Início.
- **Potencial escondido e olheiro** (`scripts/systems/scouting.gd`, `Fighter.known` 0 a 1,
  `GameWorld.scouting`). O teto nunca aparece como número: `Scouting.estimate` devolve uma faixa
  (centro com erro fixo por lutador, largura pelo que falta conhecer) que vira estrelas com a
  parte duvidosa apagada (`FightKit.potential_stars`) e frases (`report_lines`). O conhecimento
  vem do olheiro contratado (até 40% de todo mundo), de mandar observar (2 a 4 semanas, custa a
  viagem, fecha até o limite do olheiro, no máximo 2 ao mesmo tempo) e da casa (quem treina na
  equipe é conhecido um pouco mais por semana). Todo mês o olheiro indica 1 ou 2 nomes livres
  (`month`, seção "Indicações do olheiro" no Mercado). O presidente tem o departamento da
  organização (qualidade pela reputação) e não recebe indicações.
- **Campo de treino** (`scripts/systems/camp.gd`, `Fighter.camp`). Vale nas 8 semanas antes da
  luta marcada: foco (estudar o adversário, afiar o ponto forte, fôlego, corte de peso), onde
  (em casa ou fora, 2% da bolsa por semana) e sparring contratado (1,2% da bolsa por semana, 20%
  mais forma, 0,6% de risco de corte por semana). Junta pontos de forma (`week_gain`, até 100) e
  na pesagem vira ajuste de atributo (`mods_for`) ou alívio do corte de peso (`cut_relief`).
  Durante o camp o treino normal rende 75%. As outras equipes fazem o camp sozinhas
  (`auto_points`, sorteio fixo pela luta). Aparece na aba Treino, na proposta ("Tempo de camp"),
  no plano de luta (cartão "Camp" dos dois) e no Início ("camp 42%").
- **Estatísticas de carreira por luta** (`career_stats.gd`): cada luta do histórico guarda os
  números dele (`h["st"]`: golpes certos e tentados, quedas, tentativas de finalização,
  knockdowns) e o perfil mostra 11 medidas contra a média da categoria (verde ou vermelho quando
  a diferença passa de 10%).
- **Gráfico de evolução** (`scripts/ui/components/evolution_chart.gd`): nível pela idade, lutas do
  jogo em cima da linha (vitória ponto cheio, derrota anel, cinturão losango), faixa do teto que
  o olheiro enxerga e idade do auge. O trecho de antes do jogo é reconstruído pela idade e vem
  apagado. A curva só é guardada para os lutadores do jogador, os seguidos e os perfis já
  abertos (`sample_all`); os outros são reconstruídos quando o perfil abre.
- **Marcos de carreira** (`CareerStats.check_marks`, `weekly_marks`, `Fighter.marks` com a
  semana): vitórias, lutas, nocautes, finalizações, sequências, estreia, primeira luta principal,
  disputa e cinturão, defesas, ranking. Viram notícia (chapéu "marco"), linha dourada no
  resultado da luta e cartão no perfil com data e "A seguir". O que veio de antes do jogo entra
  sem data, de uma vez (`ensure_all_marks`, na criação do mundo e ao carregar um save).
- **Save**: campos novos em `Fighter.to_dict` (`mor`, `mlog`, `talk`, `prom`, `push`, `known`,
  `camp`, só quando diferentes do padrão), números da carreira como lista de inteiros na ordem de
  `Fighter.STAT_KEYS`, marcos antigos numa cadeia só (`mk0`) e `GameWorld.scouting`. Saves da
  0.2.3 abrem nos dois papéis (`tools/save_dump.gd` gera, `tools/save_migrate.gd` abre, anda 20
  semanas e salva de novo). O save de 3 anos ficou em 5,6 MB (era 5,3 MB).
- **Acertos de tela na passagem**: pesagem mostra o limite com a tolerância de meio quilo e "no
  peso"; placar de luta simulada mostra onde ela acabou (antes ficava em R1 5:00 com as barras
  cheias); linhas do Início e da Equipe encurtadas para não cortar em celular estreito.
- **Ferramentas novas**: `tools/athletes_shots_runner.gd` (20 telas da etapa, pelo
  `design_shots.gd -- --runner=athletes_shots_runner`), `tools/athletes_probe.gd` (moral, camp e
  olheiro em números), `tools/save_dump.gd` e `tools/save_migrate.gd`.
- **Verificado**: `check_scripts` 117 scripts, 0 erros; `fight_soak --n=100` igual; `world_sim
  --weeks=156` nos dois papéis sem erro (58 s contra 50 s antes); `design_shots` nos dois papéis, `look_shots` e o passeio da etapa sem erro; saves da
  0.2.3 migrados nos dois papéis. **Não testado em celular de verdade.**
- **Ficou para depois**: a folha de salários do staff completo afunda o caixa da academia em um
  ano e o save cresce perto de 1 MB por ano (os dois para a etapa 0.9); lutas de saves antigos
  não têm os números por luta; o equilíbrio fino de moral e camp só foi conferido por sonda
  (`athletes_probe`: moral média perto de 60, camps de 41 a 100 pontos), não jogando.
- **Próximo**: 0.4 (montagem dos eventos: card com principal, co-principal e preliminares, sede
  e arena, ingresso, TV, termômetro de hype, rivalidades, revanches, cinturão interino e, no
  papel de empresário, negociar bolsa e luta).

## Rodada 9 de 24/11/2026: retratos mais bonitos, realistas e variados (APK 0.2.3)

Terceira entrega da ordem combinada na rodada 7. Arquivos: `scripts/ui/components/portrait_view.gd`,
`face_shade.gd` e `scripts/generation/face_gen.gd`. Nada mudou no motor nem no mundo.

- **Luz por relevo ligada para todos** (`PortraitView.mesh_light_default = true`). O `FaceShade`
  já existia como teste: o rosto vira um mapa de altura (crânio, órbitas, nariz com dorso, ponta e
  asas, maçãs, lábios, queixo) e dele saem a luz, a sombra projetada, a oclusão e o brilho. Antes
  o rosto era iluminado por manchas pintadas, fracas demais (o nariz quase não aparecia).
  Vale a partir de 50 px; abaixo disso segue a pele antiga (`_skin_px`).
- **Acertos no `FaceShade`**: a borda do rosto não cai no preto (o traço escuro de "máscara" na
  mandíbula sumiu: sem oclusão no contorno e piso de luz ali); luz mais de frente e sombra
  projetada mais leve nas mulheres (`_soft`); borda antisserrilhada mais larga.
- **Olhos** (`_eyes_finish`, por cima da luz): devolve luz ao branco, acende a metade de baixo
  da íris, refaz o reflexo (dois nas mulheres e nos homens) e a linha dos cílios.
- **Enquadramento de lutador mais perto** (`FIGHT_ZOOM` 1,2 e `FIGHT_EYE_Y` 0,385): a cabeça
  ocupa metade do quadro; pescoço um pouco mais curto (`_body_setup`).
- **Pele muito escura exposta mais alto** (`_setup`: sobe a luz de quem tem luminância < 0,24).
- **Sete formatos de rosto** (`FaceGen._face_shape`, sorteio próprio pela semente: oval, comprido,
  redondo, quadrado, coração, diamante, retangular). **Atenção**: o formato do rosto de quem já
  existe num save muda; cabelo, pele, barba e traços continuam os mesmos.
- **Sobrancelha**: cor própria (`brow_col`: embranquece bem depois da barba; nas mulheres não
  embranquece) e mais cheia nos homens. Lábio dos homens mais perto do tom da pele, linha da
  boca mais firme, narinas e asas do nariz mais marcadas.
- **Corpo no retrato**: clavículas desenhadas por cima (`_clavicles`; na malha em colunas elas
  viravam riscos na base do pescoço), trapézio, deltoide e peitoral com mais volume, sombra do
  queixo mais funda, malha do tronco mais densa, orelhas no tom da borda do rosto.
- **Custo**: a luz por relevo soma cerca de 10 ms por retrato pequeno e 125 ms por retrato grande
  (420 px) na primeira vez; depois vem do cache de comandos. **Não medido em celular.**
- **Verificado**: `check_scripts` 108 scripts, 0 erros; `fight_soak --n=100` igual; `world_sim
  --weeks=156` nos dois papéis sem erro; `design_shots` nos dois papéis e `look_shots` sem erro;
  folhas de 56, 72, 96, 128, 180 e 420 px conferidas. **Não testado em celular de verdade.**
- **Próximo**: 0.3 (atletas de verdade; `career_stats.gd` já começado). Ideias que ficaram nos
  retratos: barba por fazer menos granulada, cabelo com menos luz colorida de recorte no black
  power, mais marcas de luta (cicatrizes, orelha) por tempo de carreira.

## Rodada 8 de 24/11/2026: salto grande na luta 2D (APK 0.2.2)

Segunda entrega da ordem combinada na rodada 7 ("Vamos deixar o 3d de lado e evoluir de forma
ABSURDA o 2d"). Tudo em `scripts/ui/fight2d/fight_stage_2d.gd` (o "cérebro" que o 3D também usa),
`rig2d.gd` e `fight_screen.gd`. **Nada mudou no motor da luta**: o `fight_soak` dá os mesmos números.

- **Câmera**: o desenho inteiro passa por `_view()` (transformação do canvas: zoom em volta do
  centro da linha do chão, quadro descendo `_vy`, tremor). `_shot()` devolve `[zoom máximo, quanto
  o chão pode descer]` por momento (em pé por distância, clinch, chão, finalização encaixada,
  queda, replay, intervalo, fim) e `_camera()` enquadra a caixa de quem está em cena, sem cortar
  cabeça nem quem está na lona (`down`). O zoom nunca fica abaixo de 1 (a arena só cobre [0, w]).
  Fecha devagar (2/s) e abre depressa (6/s). `AppSettings.reduce_motion` trava o zoom em 1.
- **Palco maior**: `FightStage2D.stage_height()` = 36% da altura lógica (300 a 440).
- **Impacto** (`_impact`): parada no golpe (`_hitstop`), tranco de zoom (`_punch`), clarão
  (`_flash`), faísca com pontas, onda (`ring`), suor (`sweat`), faísca de bloqueio (`block`),
  protetor bucal voando (`mouth`), rastro do golpe na cor do canto (`_trail`), quadro de impacto
  com linhas de velocidade para dano ≥ 1,3 (`_slam`), torcida reagindo (`_hype`, flashes).
  A parada só entra com `time_scale < 2` e fila curta, para não atrasar a luta rápida.
- **Marcas de dano no boneco**: `Rig2D.leg_dmg` (coxa da frente) e `body_dmg` (costelas).
- **Apresentação do round 1** (só no 2D, `INTRO_S` 4,4 s): cada lutador no seu canto com placa
  (canto, apelido, nome, cartel, país, estilo), árbitro chama, toque de luvas, "ROUND 1".
  `holding()` segura o relógio da tela da luta enquanto isso.
- **Intervalo no canto** (só no 2D, `_corner_on()`): banquinho, treinador (um `Rig2D.referee` com
  a camisa da equipe e `hand` cor de pele), cortes de câmera entre os cantos a cada 3,8 s e placa
  com os números do round (`_stat`: golpes certos e quedas).
- **Legendas**: faixa presa no alto (`_draw_caption`), com entrada grande no meio só para
  KNOCKDOWN!, ENCAIXOU! e as de fim de luta. Placas no terço de baixo (`_plate`).
- **Lona com o nome do evento**: `FightStage2D.logo` (a tela da luta passa o nome sem o número).
- **Sons** (`assets/audio/efeitos/`: soco, soco_forte, chute, bloqueio, queda, gongo): feitos por
  código em `tools/gera_sons.py` (numpy). **Ninguém ouviu ainda**: só conferi duração, pico e
  espectro. `_sound()` só toca com o palco visível e limita a repetição.
- **No 3D** o cérebro é filho escondido (`is_visible_in_tree()` falso): câmera 2D, apresentação,
  intervalo no canto e sons 2D ficam desligados; o 3D continua como estava.
- **Ferramenta nova**: `tools/fight_strip.gd` (tira de quadros da luta em movimento, por caso:
  intro, troca, clinch, chao, intervalo, ko; `--at=` escolhe quadros exatos). `stage_sheet` agora
  usa células de 500×384.
- **Verificado**: `check_scripts` 108 scripts, 0 erros; `fight_soak --n=100` igual (KO 10,8% TKO
  10,6% FIN 23,6% DEC 53,6% EMP 1,5%); `world_sim --weeks=156` nos dois papéis sem erro;
  `design_shots` nos dois papéis sem erro (23 e 30 telas); `fight_strip` de todos os casos e
  `stage_sheet` (2D e 3D) conferidos. **Não testado em celular de verdade** (desempenho da câmera
  e volume dos sons são as dúvidas).
- **Próximo**: 0.2.3, retratos mais bonitos, realistas e variados para todo mundo. Ideias que
  ficaram para a luta 2D: entrada dos lutadores andando até o cage, árbitro levantando o braço
  do vencedor na decisão, replay com outro ângulo de zoom, narração curta por cima.

## Rodada 7 de 23/11/2026: lutadoras mais bonitas e editor de visual (APK 0.2.1)

Mudança de direção do dono ("Quero poder deixar as mulheres bonitas, gostosas" e "Vamos deixar o
3d de lado e evoluir de forma ABSURDA o 2d"). Ordem combinada: 0.2.1 (esta), 0.2.2 salto grande
na luta 2D, 0.2.3 retratos melhores para todo mundo, depois 0.3 em diante. **Sem tempo novo no
3D por enquanto.** Limite de conteúdo: atletas adultas em roupa de luta (top e shorts), sem nudez.

- **Rosto feminino** (`FaceGen._apply_female`, `_apply_glam`, `_fem_finish`): rosto oval
  (`jaw_soft`, mistura em `PortraitView._hw`), olhos amendoados maiores, cílios, delineado com
  gatinho, sombra, sobrancelha limpa e preenchida, batom com brilho, blush, luz de beleza
  (`soft_light`: refletor mais de frente e sombras macias), linhas de expressão mais tardias.
  `_fem_finish` roda por último e segura pescoço, largura do rosto, bochecha e ombro, para a
  categoria e o físico não deixarem a lutadora com cara de peso-pesado. `FEM_STYLE_W` agora
  prefere cabelo solto e comprido.
- **Chaves novas de `look`**: `mk` maquiagem 0–3, `lp` batom 0–8, `sd` sombra 0–7, `bu` busto,
  `ws` cintura (0 = fina), `hp` quadril (todas 0–1), `fm` massa do rosto (-1 a 1) e `ed` (marca de
  "editado": `Development.yearly_look` não troca cabelo nem barba de quem tem).
- **Erro antigo corrigido**: `_apply_mass` lia `ms` como massa do rosto, mas no lutador `ms` é o
  músculo do físico. Todo lutador forte saía de rosto gordo, olho pequeno e pescoço largo. A massa
  do rosto agora é `fm`; os rostos de homens e mulheres do elenco ficaram mais secos.
- **Corpo feminino**: `BodyView` com ampulheta por `bust`/`waist`/`hips`, shorts justo
  (`_shorts_fem`) e top esportivo com volume (`_top_fem`); `Body3D.torso_row` ganhou busto, cintura
  e quadril (vale para o 2D e o 3D); `Rig2D` tem perna, shorts, pescoço e detalhes de rosto
  femininos. A cabeça do `BodyView` são dois `PortraitView` (`layers`): o cabelo de trás fica
  atrás do corpo, não por cima do pescoço. No gerador, a gordura delas usa `wt * 0.55`.
- **Editor de visual** (`scripts/ui/screens/look_screen.gd`, tela `look`): aberto pelo perfil
  ("Visual" no cabeçalho e "Editar visual" no Físico), para qualquer lutador. Quadro fixo com
  retrato, corpo inteiro e boneco da luta; abas Cabelo (cor e miniaturas por tipo), Rosto (beleza,
  pele, olhos, formato, nariz, boca...), Maquiagem (elas) ou Barba (eles) e Corpo (barras). Cada
  ajuste vai direto para `Fighter.look`; `Fighter.look0` guarda o visual de antes ("Original").
  "Sortear" troca penteado e maquiagem/barba. Salva ao sair.
- **Ferramentas novas**: `fem_lab` (a mesma pessoa variando uma chave do `look`), `roster_sheet`
  (elenco como o jogo gera, retrato e corpo), `look_shots` (capturas do editor),
  `rig2d_sheet --fem`.
- **Verificado**: `check_scripts` 108 scripts, 0 erros; `fight_soak --n=100` igual (KO 10,8% TKO
  10,6% FIN 23,6% DEC 53,6%); `world_sim --weeks=156` nos dois papéis sem erro; `design_shots`
  nos dois papéis sem erro; `looks_sheet`, `roster_sheet` e `look_shots` conferidos.
  **Não testado em celular de verdade.**
- **Próximo**: 0.2.2 (salto na luta 2D). Ideias que ficaram: penteados novos de luta para elas
  (duas tranças boxeadoras, rabo alto); `BodyView._top` antigo não é mais usado.

## Rodada 6 de 23/11/2026: mundo vivo e realismo do 2D e do 3D (APK 0.2.0)

Primeira etapa do roteiro da 1.0 (documento "Noite de Luta: roteiro para a versão 1.0", nos
artefatos do projeto) mais a rodada de realismo que o dono pediu ("melhorar o 2D, 3D e o
realismo do jogo todo").

- **Mundo vivo** (`scripts/systems/legacy.gd`): `on_bout` guarda os candidatos a luta, nocaute e
  finalização do ano; `year_end` (primeira semana do ano) entrega os prêmios, faz a cerimônia do
  Hall da Fama (`legacy_score`, até 4 por ano), envelhece o visual de todo mundo
  (`Development.yearly_look`: cabelo, barba, entradas, grisalho, gordura depois de aposentar) e
  tira do save os aposentados sem história (`_prune`). Tela `legacy` (Prêmios, Hall da Fama,
  Recordes), aberta pelo Início nos dois papéis; honrarias no perfil do lutador (`honors`).
- **Corpo 3D** (`scripts/ui/fight2d/body3d.gd`): malha anatômica com pele (`ARM_TAB`, `LEG_TAB`,
  `TORSO_TAB`, `torso_row`, `arm_scale`, `leg_scale`), no lugar das formas simples. `skin_tone`
  segura a pele clara para não estourar na luz.
- **Lutador 2D redesenhado** (`Rig2D`): cada parte é uma tira com o mesmo perfil anatômico do 3D
  (frente = bíceps/quadríceps), leque na junta, volume por textura de sombreado (`_shading`),
  contorno em uma passada e desenho na outra (`_parts` guarda as tiras entre as duas). Giro de
  ombros e quadril, músculos que aparecem conforme o giro, tatuagens em traço, pé que dobra na
  bola. `joints()` usa tornozelo e joelho para o chão e puxa o pé perto da lona com IK.
- **Malha única** (seção "Malha única" do `Rig2D`): tudo que o lutador desenha (`_emit`, `_ov`,
  `_dot`, `_ln`, `_pl`, `_push_flat`...) entra em uma fita só de linhas de dois vértices, emendada
  por linhas sem área, e `_flush` manda uma chamada por lutador. Peças chapadas apontam para a
  faixa branca da textura (`UV_FLAT`). **Toda peça tem que ter número par de vértices.** A arena
  2D é pré-montada (`FightStage2D._bake_arena`: torcida em três camadas, grade, flashes). O quadro
  do palco 2D caiu de 7,96 ms para 2,1 ms nesta máquina.
- **Cabelo e barba na luta** (`scripts/ui/fight2d/hair_shape.gd`): lê o nome do penteado e da
  barba (`FaceGen.HAIR_STYLES`, `FaceGen.BEARDS`) e devolve um volume (alto, lados, nuca, franja,
  topete, coque/rabo/puffs, tranças, moicano, cacheado; barba por fazer, bigode, cavanhaque,
  curta, média, longa). Usado no 2D (`Rig2D._prep_head`) e no 3D (`FightView3D._pose_fighter`).
  Penteado novo entra sozinho pelo nome.
- **Arenas**: 2D com torcida de gente, treliça de luz, placas e lona pintada; 3D com arquibancada,
  torcida em `MultiMesh` (corpo e cabeça), três telões com o nome do evento, pintura da lona,
  base da grade na cor da organização, luz de contorno e tonemap mais contido.
- **Ferramentas novas**: `rig2d_sheet` (bonecos 2D soltos), `looks_sheet` (12 duplas variadas em
  guarda, 2D ou `--3d`), `body3d_sheet` (corpos 3D de frente, lado e costas), `aging_sheet` (o
  mesmo lutador aos 23, 31 e 39). `design_shots` agora avança um ano e captura a tela de Legado.
- **Verificado**: `check_scripts` 101 scripts, 0 erros; `fight_soak --n=100` igual ao de antes
  (KO 10,8% TKO 10,6% FIN 23,6% DEC 53,6%); `world_sim --weeks=156` nos dois papéis sem erro;
  `design_shots` completo; folhas 2D e 3D conferidas. **Não testado em celular de verdade.**
- **Próximo**: etapas 0.3 em diante do roteiro. No 2D ainda dá para pré-montar a arena em um nó
  filho (hoje a geometria é reenviada a cada quadro) se o celular pedir.

## Rodada 5 de 23/11/2026: segunda rodada da luta animada (APK 0.1.6)

- **3D**: giro de ombros e quadril (`tw` na tabela `STRIKE`; o soco esticado e a perna que sobe
  fecham no centro), antebraço, dorsais, abdômen em gomos (some com barriga), faixa lateral no
  calção, luva com dedos dobrados, rosto com maçãs, queixo, lábios, branco dos olhos; pele com
  rim light. Grid de luz com refletores, fachos no ar, dois spots e o nome do evento na lona
  (`Label3D`, passado pela tela da luta).
- **Direção de TV** (`FightView3D._direct`): planos aberto, lateral, fechado e de cima (no chão),
  corte a cada 4,5–7,5 s, fechado no knockdown e no fim; enquadra a caixa das juntas dos dois
  (cabeça e pés dentro). Lados da grade entre a câmera e a luta somem (`_fence`).
- **2D**: contorno escuro em cada boneco (passada `_ol` em `Rig2D`, primitivas `_cap/_circ/_poly/
  _cpoly/_line`), cem quilos e costas redesenhados; nas costas a perna e o braço de cá de quem
  pega por trás ficam por cima (`layer` 2).
- **Árbitro**: abre o round com o braço, chega perto de quem balança; no 3D tem gola, distintivo
  e luvas de látex. **Sangue**: nariz sangra com dano alto na cabeça, luva de quem bate em
  alguém cortado escurece (`glove_blood`), olhos fecham no knockdown/nocaute (`ko`).
- **Replay** em dois takes (inteiro a 0,5× e o golpe final a 0,22×, outro ângulo no 3D); no 2D
  faixas de cinema em vez de zoom.

## Rodada 4 de 23/11/2026: refinamento da luta animada (APK 0.1.5)

- **Bonecos 3D** (`FightView3D._build_fighter/_pose_fighter`): membros em cilindros que afinam
  (malhas compartilhadas por afinamento), deltoide, bíceps, quadríceps, panturrilha, joelho e
  cotovelo, peitorais, trapézio, abdômen (barriga), calção com barra e cós, luvas com polegar e
  punho na cor do corner, pés; rosto com mandíbula, orelhas, olhos, sobrancelhas, nariz, cabelo e
  barba. Músculo pelo físico (`arm_k`). Bases sempre destras (`_ell`), senão a malha vira do avesso.
- **Chão sem embolar**: chaves de pose só do 3D, `lz`/`az` (abrem pernas/braços para os lados) e
  `zz` (tira o corpo do plano); usadas em guarda, meia, cem quilos, montada e costas. No 2D, `zz`
  desce o boneco um pouco na tela (fica na frente).
- **Árbitro** (`FightStage2D.ref`, `Rig2D.referee`): camisa e calça escuras; acompanha pelo lado
  com mais espaço, agacha no chão, separa o clinch, aponta no knockdown, entra para parar a luta e
  levanta a mão do vencedor (também na decisão). No 3D fica atrás (z −3.4).
- **Sangue**: os lances trazem `cut` e `head` dos dois; o rosto ganha corte escorrendo e olho
  inchado (2D e 3D), golpe forte na cabeça de quem está cortado respinga gotas e deixa mancha na
  lona (`stains`, até 30).
- **Replay do nocaute**: o cérebro grava ~4 s de quadros (`_record`); depois do fim por KO/TKO
  toca de novo a 0,4× com zoom (2D) ou câmera baixa girando (3D) e selo REPLAY. `skip()` cancela.

## Rodada 3 de 23/11/2026: luta animada 2D e 3D (APK 0.1.4)

- **Lances estruturados** (`FightEngine.beats`, só com `narrate`): cada ação vira um dicionário
  `{r, t, type, side, pos, g, top, cage, dist, ...}` — golpe (técnica, zona, acertou, dano,
  contra-ataque), balança, knockdown, clinch/solta, queda (técnica, deu certo), puxar guarda,
  segurar chute, pegar o pescoço, ground and pound, passagem, levantar, raspagem, repor guarda,
  finalização (encaixou ou não), escapar, fim e fim de round. Não usa RNG (soak igual).
  `tools/beat_dump.gd -- --seed=3` imprime os lances de uma luta.
- **2D** (`scripts/ui/fight2d/`): `Rig2D` é o boneco de lado (cinemática direta; pose = ângulos;
  físico, rosto, cores da equipe, guarda por escola: boxe, thai, caratê, wrestler, MMA; canhoto
  troca a frente). `FightStage2D` é o "cérebro" e o palco: fila de lances, pose de base por
  posição (em pé por distância, clinch/plum, grade, guarda, meia, cem quilos, montada, costas,
  intervalo, fim) + o movimento de cada lance (tabela `STRIKE`/`CHAMBER`, reações de quem apanha,
  quedas de entrada e arremesso, sprawl, gnp, finalizações com tapinha), brilho do impacto,
  tremida, câmera lenta no nocaute, legenda. A fila acelera quando acumula e `skip()` resume.
- **3D** (`FightView3D`): o mesmo cérebro escondido dentro; a vista monta bonecos de cápsulas e
  esferas a partir das juntas 2D (profundidade nos ombros/quadril), octógono com alambrado
  (textura gerada), postes dos corners, lona, torcida (MultiMesh), luz com sombra e câmera de TV
  que acompanha e chega perto no chão. Renderizador de compatibilidade (mesmo do celular).
- **Tela da luta**: a vista fica entre o placar e a narração; botão no rodapé alterna 2D → 3D →
  Texto (`AppSettings.fight_view`, salvo no aparelho). O fim do round espera a animação acabar.
- Folha de poses: `tools/stage_sheet.gd -- --out=... [--3d] [--a=boxe --b=muay_thai]`.
- Ideias seguintes: árbitro, cortes/sangue no rosto, mais variação de passagens e raspagens,
  replay do nocaute, câmera 3D com cortes (close/aberta) e bonecos 3D com malha de verdade.

## Rodada 2 de 23/11/2026: rostos, corpos e personalidade

- **Rostos pequenos legíveis** (`PortraitView`): no recorte FM abaixo de 96 px o enquadramento chega
  mais perto (`FM_ZOOM_SMALL`), e abaixo de ~165 px `_small_cues()` reforça sombra sob o nariz,
  narinas, linha da boca e sombra sob o lábio.
- **Físico** (`FighterGenerator.physique`, chaves de `look`): `ms` músculo (força + luta agarrada),
  `bf` gordura (categoria, fôlego, idade; alguns pesados de barriga), `tr` trapézio/pescoço de
  wrestler, `tt` tatuagens 0–3 pela cultura (raras no Cáucaso e no Leste Asiático).
  `FaceGen._apply_physique` leva isso ao retrato (ombros mais largos por categoria, trapézio alto,
  pescoço grosso, tatuagens no tronco em `_body_tattoos`). Saves antigos ganham físico ao carregar.
- **Corpo inteiro** (`scripts/ui/components/body_view.gd`, `BodyView`): de frente, como na pesagem,
  com shorts nas cores da equipe e luvas; altura real em escala (`ref_cm`). A cabeça é um
  `PortraitView` com `head_only`. Aparece no perfil (card Físico, com o texto de
  `FightKit.physique_text`) e no alto da ficha de comparação (`FightKit.tape` → `bodies`).
  Folha de teste: `tools/body_sheet.gd -- --out=... [--fem] [--nations=BRA,RUS] [--h=700]`.
- **Personalidade** (`scripts/systems/persona.gd`, `Fighter.traits`): dois traços entre falastrão,
  humilde, disciplinado, preguiçoso, encrenqueiro, frio, nervoso, mercenário, guerreiro e showman.
  Pesam na balança, no treino, na fama, em aceitar luta (Org e substituto), na noite grande
  (mods do motor), na coletiva pós-luta (aposentar) e numa **coletiva pré-luta** nova: com um
  esquentado na luta principal pode sair provocação ou briga (`FightEvent.hype` soma no apelo).
  A expressão da foto segue o primeiro traço (`look.ex`). Card "Personalidade" no perfil.
- Ideias seguintes: corpo em guarda/de lado, mulheres no corpo inteiro com mais variação,
  rivalidades entre lutadores (falastrão × falastrão), humor do lutador com a equipe/organização.

## Rodada de 23/11/2026: vida de presidente (semana da luta e coletiva)

Ramo de trabalho: `claude/project-thread-cbowjz` (sai de `claude/inspiring-wright-xx78jb`).

- **Semana da luta** (`scripts/systems/fight_week.gd`, imprevistos em `GameWorld.incidents`):
  - **Lesão** nas 3 semanas antes da noite (chance própria `INJURY_P` + as lesões de treino do
    `Development._injure`, que no modo presidente viram decisão em vez de cancelar direto).
    Decisão: substituto em cima da hora (lista com chance de fechar e prêmio por aceitar de 30% da
    bolsa; o adversário pode recusar alguém muito abaixo), cancelar pagando a bolsa de quem ficou
    sem luta, ou cancelar sem pagar (perde prestígio). Campeão machucado tira o cinturão da luta.
  - **Balança** na semana da noite (a pesagem foi antecipada para segunda): peso combinado com
    20% da bolsa para o adversário (que pode recusar), peso combinado com extra da organização, ou
    cancelar. Campeão fora do peso **perde o cinturão na balança** (`Bout.title_for`: só o outro
    pode ganhar); desafiante fora do peso tira o cinturão da luta.
  - A chance de errar o peso em `Career.weigh_in` foi recalibrada: antes quase ninguém errava;
    agora ~3% por lutador (perto de uma luta a cada 2–3 noites).
  - O que o presidente não decide sai pelo padrão (`FightWeek.resolve_default`) antes das lutas.
  - Telas: cartões "Problemas da semana" no Início do presidente e na noite (a noite não começa
    com problema aberto), folha de decisão em `scripts/ui/week_kit.gd`. O card mostra "Peso
    combinado" e "Cinturão vago".
- **Coletiva pós-luta** (no relatório da noite): até 2 falas entre bônus extra do bolso, criticar
  os juízes de uma decisão dividida (multa possível), pagar a vitória a quem perdeu a dividida,
  anunciar a próxima defesa do campeão na próxima PPV (pode dar saia justa), mandar um veterano
  em fase ruim se aposentar (aceita ou se ofende) e exaltar a casa cheia. Tudo vira notícia.
- Verificado: `check_scripts` (85, 0 erros), `world_sim` de 52 semanas nos dois papéis com save,
  capturas `design_shots --role=presidente` (novas: `p09a`, `p09b_decidir_*`, `p17b_coletiva`).
- **APK** em `releases/` (0.1.2 código 3; depois 0.1.3 código 4 na rodada 2, mesma chave). A chave de teste fica nos arquivos do projeto, em `noite-de-luta/chave-teste/` (fora do git), para os próximos APKs instalarem por cima. Assinado com uma **chave de teste nova** (a da 0.1.1 não
  estava no repositório): no celular, desinstalar a 0.1.1 antes de instalar. Sem acesso ao
  `dl.google.com`, o `apksigner` veio do `uber-apk-signer` (GitHub) dentro de um SDK mínimo
  (`build-tools/34.0.0/apksigner` + um `platform-tools/adb` vazio só para passar na checagem).
- Próximos passos da vida de presidente: briga/declaração na coletiva **pré-luta**, cinturão
  interino quando o campeão fica muito tempo fora, programa de verão de olheiro, contratos e
  humor dos lutadores com a organização (ver `docs/PRESIDENTE.md`).

---

# Nota anterior (08/10/2026)

Ramo: `claude/inspiring-wright-xx78jb` (parte do trabalho do colega em `claude/festive-maxwell-iuncob`,
já incorporado). O jogo **roda nos dois papéis**: empresário de academia e presidente da organização.

## Decisões do dono

- A ideia do jogo é **acompanhar carreiras como um fã acompanha o mundo do MMA**. O papel do
  jogador é a lente: **empresário** (academia, como no LEATHER) ou **presidente** da Liga Global
  (como um Dana White). Os dois existem; a escolha é na nova carreira.
- Muito inspirado no **LEATHER: Tactical Boxing Management**, levado para o MMA.
- **Não usar nada do Corner Office antigo** (`corner-office/`). Base técnica: Mais Uma Rodada.
- Pedidos em aberto do dono: presidente **realista e divertido** (ver `docs/PRESIDENTE.md`),
  **etnias e aparência** (ex.: daguestanês de barba sem bigode) e **estilos de luta com muito
  realismo** — os dois últimos foram feitos nesta rodada.

## O que está pronto

**Mundo e dados**
- 12 categorias, cerca de 1.000 lutadores, 50 academias rivais, campeões e linhagem dos cinturões.
- Nomes por cultura (`data/names/names.json` do MUR + `data/names/fight_names.json` do MMA).
  Culturas novas: **Daguestão, Chechênia, tártaros, Afeganistão** (além de Ásia Central, Cáucaso,
  Tailândia...). Na Rússia do MMA, ~24% vêm do Daguestão e ~10% da Chechênia (raros entre as
  mulheres: peso `fw` nas origens).
- **22 etnias** nos rostos: as 9 novas do MUR foram trazidas (eslava, balcânica, celta,
  Cáucaso/Anatólia/Irã, norte-africana, centro-asiática, nilótica, melanésia, saheliana).
- **Aparência de lutador** (`FighterGenerator._grooming` e `_marks`, tabela `grooming` em
  `data/world/mma.json`): cabelo na máquina e barba cheia **sem bigode** no Daguestão e na
  Chechênia, rosto limpo na Tailândia, cabelo curto de quem treina; **orelha de couve-flor** em quem
  vem da luta agarrada, **nariz torto** em quem trocou muito ou foi nocauteado, **cicatriz na
  sobrancelha** (cotovelada). As marcas também chegam depois das lutas (`battle_marks`).
  Chaves de `look`: `hs` cabelo, `bd` barba, `er` orelha, `ns` nariz, `sc` cicatriz, `wt` peso, `fem`.

**Rostos vindos do Mais Uma Rodada** (o gerador é o mesmo): a anatomia do Codex (72 perfis faciais,
volume, olhos, lábios e fios, ramo `codex/visual-escudos-uniformes-rostos`) já estava aqui; em
08/10 entrou também o commit `870169c` do MUR ("rostos mais bonitos e humanos": `_pleasant`, olhos
sem cara de réptil, sorriso de boca fechada, pele escura sem sombra preta, 11 penteados e 6 barbas
novos no fim das listas). Ficaram de fora só as partes que dependem de código que o Noite de Luta não
tem (máscara de lábio `_ml_masks` e o sombreamento novo de cabelo e roupa no `face_shade`).

**Estilos de luta** (`data/world/styles.json`, `scripts/systems/styles.gd`)
- **23 artes de base**: MMA, boxe, muay thai, kickboxing, kickboxing holandês, caratê tradicional,
  kyokushin, taekwondo, sanda, capoeira, savate, wrestling livre, wrestling universitário,
  greco-romana, judô, sambo esportivo, sambo de combate, jiu-jitsu, grappling sem kimono, luta livre
  esportiva, catch wrestling, kurash e luta senegalesa.
- Cada lutador tem a base e uma **segunda arte** (`Fighter.base2`, 45% nos atributos, 50% no
  repertório). Base por país e **por cultura** (o daguestanês vem do wrestling, o russo étnico do
  sambo e do boxe, o holandês do kickboxing holandês, o filipino do sanda...).
- O **motor usa o estilo**: golpes preferidos (inclusive giratório, joelhada voadora, chute na
  panturrilha, oblíquo), 15 técnicas de queda com lugar de queda e impacto (baiana, single, suplex,
  uchi mata, arremesso de cinturão...), 17 finalizações por posição (chave de calcanhar, d'arce,
  guilhotina na entrada da queda...) e **21 marcas de escola** (luta encadeada, controle por cima e
  "mat return", clinch tailandês, segura o chute, guarda perigosa, chaves de perna, entra e sai...).
  O plano sugerido pelo técnico também segue a escola. Narração com o nome do golpe da escola
  ("meia-lua de compasso", "teep", "mae-geri").
- Perfil do lutador: card "Estilo de luta" (descrição, marcas, quedas e finalizações favoritas).

**Motor de luta** (`fight_engine.gd`, `fight_plan.gd`): round a round, plano de 10 escolhas, três
juízes. Calibragem atual (`fight_soak`, 2.400 lutas): nocaute 24%, finalização 22%, decisão 54%.
Aproveitamento por base no mundo gerado (`style_lab --world`): wrestling ~60%, judô/sambo ~57-60%,
boxe ~50%, jiu-jitsu ~48%, MMA ~46%, muay thai/kickboxing ~42% (no MMA real o wrestling também é a
base que mais vence).

**Carreira** (`scripts/systems/`): Calendar, Matchmaker, Rankings (Elo), Signing, StaffMarket,
Development, Career, **Org** (modo Presidente: cards, ofertas com chance de aceite, bolsas, luta
principal em 5 rounds, PPV a cada 4 semanas, público, bônus, prestígio, finanças, delegar cards).

**Telas**: as da academia (Início, Equipe, Rankings, Mercado, Academia, plano e luta ao vivo) e as do
presidente (Início, Eventos, card, marcar luta, noite de luta com "Assistir"/"Simular", bônus e
relatório, Cinturões, Organização). Para os dois: **Seguir** lutadores, Resultados da semana e
Cinturões com linhagem.

## Verificação feita (nesta rodada)

- `tools/check_scripts.gd`: 83 scripts, 0 erros.
- `tools/world_sim.gd`: 52 semanas como empresário e como presidente, sem erro; save recarrega.
- `tools/fight_soak.gd` e `tools/style_lab.gd` (números acima).
- `tools/face_sheet.gd -- --nations=RUS,KAZ,... [--only=dag,chech]`: rostos por país conferidos.
- **Não refeito nesta rodada:** capturas de tela (`design_shots`) depois do card "Estilo de luta".
  **Não testado:** celular deitado e tablet, APK, carreira longa jogada à mão.

## Próximos passos (para o colega)

1. **Vida de presidente** — tarefa aberta do dono. Pesquisa e mecânicas em `docs/PRESIDENTE.md`;
   começar pela semana da luta (lesão → substituto, peso perdido → multa/peso combinado) e pela
   coletiva pós-luta.
2. Capturas das telas (`design_shots` nos dois papéis) e conferir o card "Estilo de luta".
3. Economia do presidente: a popularidade infla e satura público/PPV com o tempo (`Org.draw`).
4. Bandeiras que faltam no `nations.json` (THA, KAZ, UZB e outros aparecem como sigla).
5. Rostos: o renderizador mostra pouco nariz e boca em alguns tamanhos; conferir em 56–120 px.
6. Ideias do LEATHER que faltam: step-aside, mudar de categoria, torneios, comparar dois lutadores.

## APK de teste

- APKs novos (0.1.2+) ficam nos arquivos do projeto (`noite-de-luta/`), assinados com a chave de
  teste guardada em `chave-teste/` lá; o atual é o 1.0.0 (arm64 e armeabi-v7a).
- `releases/NoiteDeLuta-0.1.1.apk` (release, arm64, Android 7+; instala por cima da 0.1.0). Assinado com uma chave de teste
  local: um APK novo assinado com outra chave pede desinstalar o antigo antes.
- Para gerar de novo: modelos de exportação do Godot 4.7.2 (só `android_*.apk` e `version.txt` em
  `~/.local/share/godot/export_templates/4.7.2.stable`), Android SDK com `build-tools;34.0.0`
  (caminho em `export/android/android_sdk_path` nas configurações do editor) e o preset
  `export_presets.cfg` (sem gradle). Release:
  `GODOT_ANDROID_KEYSTORE_RELEASE_PATH=… _USER=… _PASSWORD=… godot --headless --path . --export-release Android build/NoiteDeLuta.apk`
  (ou `--export-debug` com a chave de debug do editor).

## Avisos

- **`trait` é palavra reservada no Godot 4.7** (por isso `Styles.mark`, não `Styles.trait`).
- Classe nova (`class_name`) precisa de `godot --headless --path . --import` antes do `check_scripts`.
- Há um `git stash` antigo ("wip-corner-office-tokens-e-motor"); não faz parte deste jogo.
- Não integrar ramos `codex/*`; perguntar ao dono antes de juntar na `main`.

## Comandos (na pasta `noite-de-luta`)

```
godot --headless --path . --import
godot --headless --path . --script res://tools/check_scripts.gd
godot --headless --path . --script res://tools/world_sim.gd -- --weeks=52 [--role=presidente]
godot --headless --path . --script res://tools/fight_soak.gd -- --n=300 --seed=7
godot --headless --path . --script res://tools/style_lab.gd -- --a=wrestling --b=muay_thai --log=1   # ou --world
godot --headless --path . --script res://tools/style_dna_probe.gd -- [--n=60] [--only=boxe,muay_thai]   # como cada arte luta e quantas marcas da escola passam
xvfb-run -a -s "-screen 0 1900x1300x24" godot --path . --resolution 1800x1200 --script res://tools/guard_sheet.gd -- --out=/tmp/guardas.png [--fem]   # a guarda de cada escola
xvfb-run -a -s "-screen 0 1600x1600x24" godot --path . --resolution 1400x1300 --script res://tools/face_sheet.gd -- --out=/tmp/rostos.png --nations=RUS,KAZ,GEO
xvfb-run -a -s "-screen 0 1700x1500x24" godot --path . --resolution 1600x1300 --script res://tools/hair_sheet.gd -- --out=/tmp/cabelos.png --hs=44,82,83 [--bd=1,10] [--eth=1,4,7,3,8] [--size=260] [--fem]   # um penteado por linha, em várias peles
xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --out=/tmp/telas [--role=presidente]
godot --headless --path . --script res://tools/logo_sheet.gd -- --out=/tmp/logos.png [--px=160] [--style=asas]   # 20 símbolos × 7 molduras das academias
godot --headless --path . --script res://tools/org_sheet.gd -- --out=/tmp/orgs.png [--px=200]   # emblemas das organizações, uma cor e molduras de liga
godot --headless --path . --script res://tools/gera_emblema.gd   # grava o emblema, os ícones e a abertura em assets/brand (depois --import)
xvfb-run -a -s "-screen 0 2100x3200x24" godot --path . --resolution 2020x3110 --script res://tools/stage_sheet.gd -- --out=/tmp/palco.png [--3d]
xvfb-run -a -s "-screen 0 700x520x24" godot --path . --resolution 600x420 --script res://tools/fight_strip.gd -- --out=/tmp/tira.png --case=troca [--every=5] [--at=30,90] [--cols=6] [--scale=0.5] [--tail=1.2] [--fem]   # intro, troca, clinch, chao, intervalo, ko, golpes, defesas, corpo, estalo
xvfb-run -a -s "-screen 0 900x700x24" godot --path . --resolution 780x560 --script res://tools/fight_reel.gd -- --out=/tmp/reel [--seed=3] [--secs=20] [--from=0] [--stand] [--sheet=/tmp/f.png --cols=6 --scale=0.5]   # depois: ffmpeg -framerate 30 -i /tmp/reel/f%05d.png -pix_fmt yuv420p /tmp/reel.mp4
godot --headless --path . --script res://tools/fight_pace_probe.gd -- --n=200 --seed=7 [--div=M77]   # tempo em pé/clinch/chão e mistura dos golpes
xvfb-run -a -s "-screen 0 700x520x24" godot --path . --resolution 600x420 --script res://tools/contact_probe.gd -- [--ba=boxe --bb=muay_thai] [--miss] [--z=body]   # braço/perna esticados no contato
python3 tools/gera_sons.py assets/audio/efeitos   # refaz os sons da luta e da interface (precisa de numpy)
xvfb-run -a -s "-screen 0 1700x1300x24" godot --path . --resolution 1600x1230 --script res://tools/looks_sheet.gd -- --out=/tmp/visuais.png [--3d] [--seed=9]
xvfb-run -a -s "-screen 0 1700x1000x24" godot --path . --resolution 1600x900 --script res://tools/rig2d_sheet.gd -- --out=/tmp/bonecos.png [--fem]
xvfb-run -a -s "-screen 0 1900x1500x24" godot --path . --resolution 1860x1080 --script res://tools/roster_sheet.gd -- --out=/tmp/elenco.png --fem --n=20 --cols=5 --size=240
xvfb-run -a -s "-screen 0 1700x1500x24" godot --path . --resolution 1640x1440 --script res://tools/fem_lab.gd -- --out=/tmp/lab.png --key=bu --vals=0.1,0.5,0.9 [--body] [--look=mk:2,lp:5]
xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/look_shots.gd -- --out=/tmp/editor
xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/design_shots.gd -- --runner=athletes_shots_runner --out=/tmp/atletas
godot --headless --path . --script res://tools/athletes_probe.gd -- --weeks=104
godot --headless --path . --script res://tools/save_dump.gd -- --out=/tmp/save.json --weeks=60 [--role=presidente]
godot --headless --path . --script res://tools/save_migrate.gd -- --in=/tmp/save.json [--weeks=20]
xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/design_shots.gd -- --runner=events_shots_runner --out=/tmp/eventos [--part=empresario]
godot --headless --path . --script res://tools/events_probe.gd -- --weeks=104 [--role=presidente]
xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/design_shots.gd -- --runner=ui_shots_runner --out=/tmp/ui [--part=presidente|luta] [--prefix=l_] [--tablet]   # deitado: --resolution 1688x780; tablet: 1280x800 com --tablet
xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/design_shots.gd -- --runner=nav_shots_runner --out=/tmp/nav --in=SAVE.json [--tablet]   # Menu do cabeçalho, busca e páginas com a barra (1.72)
xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=v123_shots_runner --out=/tmp/v123 [--orgs]   # História, carta inicial, eventos e assistente
python3 tools/historia_build.py   # gera data/world/historia.json a partir de tools/historia/
godot --headless --path . --script res://tools/season_probe.gd -- --years=5 [--role=presidente] [--seed=2027] [--lazy]
godot --headless --path . --script res://tools/assistant_probe.gd -- --years=5 --q=60 [--seed=2027] [--areas=propostas,camp]
xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/design_shots.gd -- --runner=season_shots_runner --out=/tmp/temporada [--part=presidente] [--tablet]
godot --headless --path . --script res://tools/economy_probe.gd -- --years=12 [--role=presidente] [--seed=2027] [--lazy] [--funds=0|1|2] [--csv=ARQ]
godot --headless --path . --script res://tools/perf_probe.gd -- --weeks=104 [--role=presidente] [--seed=2027] [--save=ARQ]
xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/screens_perf.gd -- --in=SAVE.json
xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/save_flow_test.gd -- --out=/tmp/fluxo
python3 tools/gera_marca.py assets/brand [PASTA_DA_LOJA]   # refaz emblema, ícones e abertura (Pillow e numpy); depois, --import
xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/design_shots.gd -- --runner=brand_shots_runner --out=/tmp/marca --abertura [--tablet] [--prefix=l_]
xvfb-run -a -s "-screen 0 1900x1900x24" godot --path . --resolution 780x1688 --script res://tools/design_shots.gd -- --runner=page_shots_runner --out=/tmp/paginas --in=SAVE.json [--only=hub,team]   # cada tela do topo ao fim da rolagem
godot --headless --path . --script res://tools/build_theme.gd   # refaz assets/theme/main_theme.tres
```

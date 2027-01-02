# Carreira de atleta

Entre em **Nova carreira → Carreira livre → Atleta**. Há dois começos: criar um amador do zero (nome, origem, rosto, corpo e a assinatura na ficha de matrícula da academia) ou assumir um atleta que já está no mundo. Ao assumir quem tem luta marcada, você assume também o compromisso.

## A frente da 4.63

Pedidos do dono: "que o jogador se sinta 100% sendo um LUTADOR de verdade", academia 3D explorável, campeonato amador, família, conversas, empresário, patrocínio, camp e promoção realistas, sparring e sacos "viciantes, sem serem chatos". Cada parte, onde mora e como provar:

| Parte | Regra | Tela |
| --- | --- | --- |
| Academia 3D e treinos | `gym_day.gd` | `place_screen.gd`, `scripts/ui/gym3d/` |
| Golpes da casa | `athlete_arsenal.gd` | `athlete_moves_screen.gd` |
| Camp | `athlete_camp.gd` | `athlete_camp_screen.gd` |
| Sparring | `athlete_sparring.gd` sobre `fight_training.gd` | `athlete_spar_screen.gd`, `sparring_screen.gd` |
| Amador e virada para profissional | `amateur_circuit.gd`, `athlete_origin.gd` | `amateur_screen.gd`, `hall_screen.gd`, `turn_pro_screen.gd` |
| Família e conversas | `athlete_people.gd`, `athlete_story.gd` e os livros de texto | `athlete_phone_screen.gd` |
| Empresário | `athlete_manager.gd` | `athlete_phone_screen.gd` |
| Redes | `athlete_feed.gd` | `athlete_phone_screen.gd` |
| Patrocínio | `athlete_brands.gd` | `athlete_brands_screen.gd` |
| Promoção da luta | `athlete_promo.gd` | `promo_screen.gd` e `scripts/ui/fightweek/` |
| Contender Series | `athlete_contender.gd` ([regras](CONTENDER_SERIES.md)) | `contender_night_screen.gd` |
| Trajetória | `athlete_path.gd` | `athlete_path_screen.gd` |
| Viradas e despedida | `athlete_turns.gd` | `athlete_turn_screen.gd`, `farewell_screen.gd` |

O estado de cada parte fica em `w.athlete` e nasce sozinho em carreiras antigas. Os sorteios são próprios: não mexem no do mundo, e a impressão de 26 semanas não muda por causa deles.

### Academia e treinos

O atleta anda pela academia (direcional no celular, WASD ou controle no PC), conversa com técnico e colegas e treina em cada aparelho. Cada sessão dura perto de um minuto, tem três desafios e guarda a melhor marca. Saco, teto-solo, pera, manopla, aparador de chute, corda, esteira, barra, sprawl e vídeo do adversário: o ritmo e a sequência certa valem mais do que bater rápido. A semana tem um número de sessões. Treinar não obriga a jogar: a sessão pode ser resolvida pelo técnico.

### Sparring

Parte do salão (tatame) ou do camp. Dez treinos: imitar o próximo adversário (o parceiro copia a base, a distância e as armas dele), só jab, só boxe, chute contra chute, defender a queda, briga na grade, sair de baixo, segurar por cima, **Tubarões** (cinco rounds de um minuto, um parceiro descansado a cada round) e **Rei do tatame** (ganhou, fica). A mão pode ser leve, viva ou guerra. Abaixo de 0,70 de força ninguém cai; na guerra pode haver nocaute, e o corpo cobra a semana.

### Patrocínio

São seis lugares à venda: lateral, frente e traseira do calção, camisa de entrada, camisa de treino e redes. Cada marca ocupa um lugar, e só cabe uma de cada ramo. A marca assinada aparece costurada no atleta (`KitBrands` lê o contrato). Ela paga por semana, por vitória ou adiantado, pede algo em troca (post, imprensa, lutar, bater o peso) e vai embora depois de faltas. No UFC o calção e a entrada são da liga, que paga por luta conforme a experiência.

### Viradas

Mudar de categoria (na hora ou ganhando massa antes), sair de uma luta com o que isso custa, ser cortado e voltar, a revanche prometida, anunciar a última luta e escolher o que vem depois: técnico, academia própria, comentarista ou vida longe das lutas. Na despedida as luvas ficam no meio da lona. Depois dela dá para seguir com um aluno, e o antigo atleta vai para o canto dele.

### Como provar

```bash
godot --headless --path . --script res://tools/atleta_amador_probe.gd -- --semente=3
godot --headless --path . --script res://tools/atleta_camp_probe.gd -- --semente=3
godot --headless --path . --script res://tools/atleta_vida_probe.gd -- --semente=3
godot --headless --path . --script res://tools/contender_atleta_probe.gd -- --semente=3
godot --headless --path . --script res://tools/viradas_probe.gd
godot --headless --path . --script res://tools/sparring_probe.gd
```

`vida_atleta_runner` joga cada cena e fotografa (`--cena=academia`, `tatame`, entre outras; a lista está no próprio arquivo). Use um perfil vazio em `XDG_DATA_HOME`.

Falta ver: celular de verdade, PC com placa de vídeo e controle na mão. Textos novos em português, inglês e espanhol, sem revisão de falante nativo.

## Uma semana de cada vez

- **Início** apresenta sua condição, agenda, proposta ou resultado e as decisões pendentes.
- **Camp** mostra o quadro da semana, a academia, o sparring, o foco técnico, a carga e a dieta. Escolha ainda uma atividade para a semana. Folga e fisioterapia recuperam a condição. A imprensa aumenta sua popularidade. Seminários custam energia e reforçam o fundo de treino.
- **Ranking** mostra a categoria, o peso por peso e adversários para desafiar. Abra uma ficha para comparar habilidades ou acompanhar o nome. Adversários acompanhados aparecem em **Seguindo**.
- **Celular** reúne mensagens, redes, empresário, convites para lutar e decisões com prazo, inclusive tratamentos e contratos de ligas. Ao assinar uma luta, você encerra as outras negociações da rodada. Organizações com contrato de exclusividade podem definir o calendário.
- **Trajetória** guarda os resultados, a evolução por habilidade, o diário das últimas 52 semanas e os lançamentos do fundo.

O camp começa até oito semanas antes da luta. Estude o adversário, reforce seu ponto forte, priorize o fôlego ou reduza o risco na balança. Treinar fora e contratar sparring consomem recursos do fundo. A cada bolsa, 15% vão para esse fundo e 85% ficam com o atleta. A semana da luta abre o plano tático. Você pode acompanhar os rounds ou simular o combate.

No PC, use **1 a 5** para navegar entre as áreas, **I** para as propostas e **Ctrl + F** para buscar um atleta. A opção **Salvar e sair** fica no Início. Abra o mesmo espaço para continuar.

## Agenda e contratos

No **Início** ou em **Seções**, abra **Agenda e contratos**. A agenda inclui esta semana e as cinco seguintes. Toque na atividade de cada data para alterá-la. É possível manter o treino técnico e reservar uma atividade extra na mesma semana. A atividade de hoje também aparece em **Camp**.

| Atividade | Efeito ao fechar a semana |
| --- | --- |
| Folga | Recupera até 3 pontos de condição |
| Imprensa | Ganha 1 de popularidade e gasta 4 de condição |
| Seminário | Recebe de acordo com a popularidade e gasta 6 de condição |
| Fisioterapia | Gasta US$ 180 do fundo e recupera até 9 de condição |

A atividade escolhida precisa ser viável ao fechar a semana. Um seminário exige contato liberado. Tanto o seminário quanto a imprensa exigem 30 pontos de condição. Se faltar dinheiro ou condição, a atividade vira folga. Veja o motivo no diário.

### Academia

Escolha entre escolas do universo da carreira. A especialidade, o nível dos atletas e a reputação da equipe influenciam a seleção. Só há espaço para uma orientação individual de cada vez.

- **Aulas particulares** trabalham uma habilidade durante quatro sessões. A carga intensiva custa 4 de condição por sessão e melhora em 35 pontos percentuais o bônus de aprendizado. A carga baixa automaticamente na reta final e em condições físicas desfavoráveis. Lesão, folga do treino, camp fora e semana da luta pausam as aulas. A mudança de carga acerta só a diferença das sessões restantes. Ao encerrar o ciclo, o fundo recebe de volta as sessões não usadas.
- **Análise de vídeo** fica disponível durante o camp. Observe qual defesa é prioritária e compare o custo das academias. Uma escola que corresponda à principal ameaça do adversário acrescenta 28% ao ganho semanal de preparação. O preparo físico também alcança 28% em lutas de cinco rounds. As demais opções acrescentam 14%. São até quatro sessões voltadas àquela luta, com devolução pelo saldo não usado. Esse trabalho continua disponível a atletas que já atingiram seu potencial técnico.

### Imprensa e rivalidades

A cada quatro semanas, o atleta profissional pode publicar uma mensagem. Mostrar bastidores fortalece a imagem, mobilizar a torcida aumenta o alcance e provocar um rival chama atenção, com risco para a imagem. O efeito na moral depende da personalidade. Depois da luta, pode surgir uma opção para comentar o resultado. A publicação nas redes é independente das obrigações com a imprensa.

Abra **Imprensa → Minhas rivalidades** para rever o confronto direto e o histórico da rivalidade. Aqueça a disputa ou diminua o tom quando o intervalo entre ações permitir. Em **Ranking**, abra o perfil de um adversário e compare os termos de um desafio. Pedir 20% ou 40% a mais reduz a chance de fechar a luta. Uma recusa bloqueia a nova tentativa por seis semanas.

## Antes de assinar a luta

Em **Celular**, abra a proposta e confira a força de negociação, os fatores de interesse, as probabilidades e a paciência da organização. É possível pedir um aumento, mudar a divisão entre valor garantido e bônus, tentar outra data ou pedir um lugar melhor no card. Cada tipo de pedido pode ser feito uma vez. Uma resposta pode aceitar só parte do aumento ou retirar a proposta. A luta só fica marcada depois da assinatura.

A ficha de outro atleta aberta por **Seções** permite comparar, acompanhar e desafiar. Para editar a carreira de propósito, use **Opções → Editor**. A contratação de outros atletas e a gestão de equipes pertencem aos outros papéis.

## Teste em perfil vazio

O roteiro de teste exige um perfil sem carreiras e usa o espaço 2. Ele verifica o titular, os termos da proposta, a agenda, o patrocínio, o treinamento e a persistência. O cenário fictício também simula a luta e fecha a campanha. Em Linux com Godot 4.7.2, execute um comando por vez a partir da pasta do jogo.

```bash
perfil=$(mktemp -d)
XDG_DATA_HOME="$perfil" XDG_CONFIG_HOME="$perfil/config" xvfb-run -a godot --resolution 1280x720 --audio-driver Dummy --script res://tools/design_shots.gd -- --runner=athlete_runner --pc --out="$perfil"
perfil=$(mktemp -d)
XDG_DATA_HOME="$perfil" XDG_CONFIG_HOME="$perfil/config" xvfb-run -a godot --resolution 390x844 --audio-driver Dummy --script res://tools/design_shots.gd -- --runner=athlete_runner --real --out="$perfil"
```

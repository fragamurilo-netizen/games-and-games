# Como cada lutador real se posta e anda (4.63)

Pedidos do dono, de 01/01/2027: "Estudar movimentação real dos atletas dentro das lutas, como se comportam, por peso, tipo de lutador
tbm" e "Deixar os rostos dos lutadores reais bem mais parecidos com eles de vdd, o corpo e a movimentação também".

Este documento é a parte da movimentação: o que se sabe de cada um, de onde veio e como a luta 3D mostra. Rosto e corpo são de outra
frente. O estudo geral, com as medidas de vídeo, está em `COMPORTAMENTO_REAL.md`.

## O perfil

`Movimento.de(f)` (`scripts/systems/movimento.gd`) devolve como o atleta se posta e anda. Nada é salvo e nada sorteia: ele anda igual em
toda luta, no Mundo real, no mundo fictício e na loja. **O motor da luta não lê nada daqui.** É só o que se vê.

| Campo | O que é | Escala |
| --- | --- | --- |
| `mao_f`, `mao_t` | altura da mão da frente e da de trás | 0 cintura, 1 peito, 2 queixo, 3 alta |
| `longe_f` | mão da frente esticada | 0 colada, 2 esticada |
| `perfil` | corpo de lado | 0 de frente, 3 todo de lado |
| `tronco` | inclinação | 0 para trás, 1 reto, 3 curvado |
| `base`, `altura` | pés e joelhos | 0 curta ou agachada, 2 comprida ou em pé |
| `cadencia`, `quica`, `passada` | pressa dos pés, quique e tamanho do passo | 1 é o comum |
| `vai` | espera ou vai para cima | -2 a 2 |
| `gira`, `lado` | quanto anda de lado e para que lado | 0 a 3; -1 esquerda dele, 1 direita dele |
| `dist` | distância que gosta | -1 colado, 1 longe |
| `puxa`, `linha`, `rola` | o que faz com a cabeça | 0 a 3 |
| `finta`, `fintas` | quanto finge e com o quê | 0 a 3; jab, mão, direto, queda, cabeça, ombro, chute |
| `entra`, `sai` | como entra e como sai | pesos por jeito |
| `troca` | troca de base | 0 nunca, 2 o tempo todo |
| `fonte` | 2 tabela à mão, 1 números do UFC, 0 jeito de lutar e peso | |

Onde a luta 3D lê:

- `OwnStyle.guard` → `Movimento.guarda`: altura das mãos, perfil, inclinação, base, altura, quique e fintas da guarda.
- `Rig2D` → `Movimento.no_boneco`: passo, ritmo, pressão e manias. O perfil inteiro fica em `Rig2D.manner.mov`.
- `FightStage2D._advance_circle`: quem roda e para que lado (`roda`, `lado`). Quem roda sempre para o mesmo lado não freia na volta, e por
  isso roda um pouco mais devagar (`ritmo_da_roda`): em velocidade cheia os dois pés saíam da lona.
- `FightStage2D._advance_dart`: quem entra e sai, quantas vezes, se sai para fora e se ameaça a queda (`ida_e_volta`).
- `FightStage2D._advance_switch`: troca de base na luta assistida (`ate_trocar`). Os pés ficam onde estão; muda qual é o da frente, e o
  passo seguinte arruma a base. É o mesmo caminho da troca de quem joga.

Dois limites do corpo valem para todos. A base comprida pede joelho dobrado: o quadril sobe até onde a perna ainda tem folga para dar o
passo (`FOLGA`). E o gesto da guarda (`GuardPlay.pick`) termina antes de o próximo entrar: quando um passo de entrada acabava, a luva
pulava para o meio do gesto seguinte, um tranco de 22 g que já existia antes do perfil. Em um minuto de guarda o pico agora é de 6 g.

`NDL_SEM_MOVIMENTO=1` liga o jogo como era antes, para comparar.

## De onde vem

1. **Tabela à mão, 189 lutadores** (`tools/movimento_real.tsv`). Para 54 há análise técnica publicada, e a coluna `visto` diz quais das
   colunas ela confirma (301 ao todo). O resto é leitura de luta, sem fonte para citar. Nos 41 que já tinham guarda acertada à mão, o
   que nenhuma fonte confirma ficou na média das duas leituras.
2. **Números do UFC, 502 atletas.** Uma regressão aprende com a tabela o que os números de cada um dizem sobre o movimento. Ela é
   julgada deixando um atleta de fora por vez. Explica bem a distância, a iniciativa, a altura e o tronco (R² perto de 0,4), e quase
   nada da altura das mãos (0,03 a 0,08). Campo que os números não explicam fica na média de quem luta do mesmo jeito.
3. **Gerados e circuito.** O jeito em pé (`OwnStyle.STAND`), o peso e um pouco que é só dele. A base e o compasso dos pés continuam os da
   escola: o peso e o costume só os tiram um pouco do lugar.

A base de cada um (destro, canhoto) foi conferida com a ficha do UFC em 689 atletas. Três estavam erradas: Trent Miller, Anthony Romero e
Ramiro Jimenez.

## Por peso

Média dos atletas da tabela. 1 é o comum em pressa, quique e andar de lado.

| | Pesado | Meio-pesado e médio | Meio-médio e leve | Pena, galo e mosca | Mulheres |
| --- | --- | --- | --- | --- | --- |
| Pressa dos pés | 1,09 | 0,97 | 1,13 | 1,24 | 1,02 |
| Quique | 0,97 | 0,80 | 1,03 | 1,16 | 0,90 |
| Anda de lado | 1,01 | 0,99 | 0,91 | 1,17 | 0,75 |
| Cabeça fora da linha | 0,32 | 0,46 | 0,72 | 0,78 | 0,38 |
| Fintas | 1,41 | 1,45 | 1,50 | 1,55 | 1,04 |
| Troca de base | 0,40 | 0,40 | 0,63 | 0,65 | 0,12 |

O pesado da tabela tem gente que se mexe muito (Gane, Aspinall), e por isso não aparece mais lento que o médio. Para o mesmo jeito de
lutar, a conta (`PESO`) diz que o mais pesado anda mais devagar, quica menos, dá passo menor e tira menos a cabeça do lugar.

Por tipo: quem luta de longe fica de lado, circula, espera, finge muito e troca de base. Quem trabalha na grade fica plantado e colado.

## O que o palco mostra

`tools/movimento_palco_probe.gd` põe 24 lutadores na luta 3D, mede o corpo quadro a quadro e compara com o perfil. O número é a correlação
de postos: 1 quer dizer que a ordem dos lutadores na tela é a ordem da tabela.

| O que se vê | Antes | Agora |
| --- | --- | --- |
| Altura da mão da frente | 0,67 | 0,87 |
| Altura da mão de trás | 0,59 | 0,94 |
| Distância que mantém | 0,60 | 0,70 |
| Quanto fica de lado | 0,38 | 0,94 |
| Inclinação do tronco | 0,71 | 0,79 |
| Altura da base | -0,14 | 0,52 |
| Quica | 0,22 | 0,46 |
| Fintas | 0,02 | 0,54 |

`-- --check` reprova se alguma cair abaixo do piso (`PISO`), para uma junção não apagar o jeito de cada um sem ninguém ver.

## O que não dá para afirmar

- A tabela é leitura, não medida. Vídeo de luta do UFC não foi medido atleta por atleta: o que foi medido em vídeo são lutas de domínio
  público, sem nome, e elas dão a régua geral.
- Quem entrou no UFC há pouco tem poucos números, e o perfil dele fica perto da média.
- A altura da base e o quicar aparecem pela metade: as gravações de guarda têm quase todas a mesma flexão, e quem golpeia ou é golpeado
  sai da própria altura por alguns instantes.

## Medir de novo

```bash
python3 tools/movimento_real.py --write --mostra alex-pereira                                  # refaz o arquivo do jogo
godot --headless --path . --script res://tools/movimento_probe.gd                              # o perfil
godot --headless --path . --script res://tools/movimento_palco_probe.gd -- --check             # o que se vê, uns 4 minutos
xvfb-run -a godot --path . --resolution 420x560 --script res://tools/movimento_folha.gd -- --nomes=alex-pereira,petr-yan --dir=/tmp/folha
```

## Análises lidas

| Lutador | Análises lidas |
| --- | --- |
| Alex Pereira | [Evolve MMA](https://evolve-mma.com/blog/how-to-fight-like-alex-pereira-breaking-down-the-style-of-poatan/), [EssentiallySports](https://www.essentiallysports.com/ufc-mma-news-why-does-alex-pereira-keep-his-hands-low), [Fight Library](https://fightlibrary.substack.com/p/how-alex-pereira-conducts-his-offensive), [Bloody Elbow](https://bloodyelbow.com/2025/10/05/what-alex-pereira-changed-to-knock-out-magomed-ankalaev-in-ufc-320-title-rematch/), [Sherdog](https://www.sherdog.com/news/articles/Scouting-Report-Alex-Pereira-190600/amp) |
| Ilia Topuria | [Fight Primer](https://www.fightprimer.com/ilia-topuria-and-the-v-step-and-the-pivot-and-the-shoulder-roll), [The MMA Draw](https://www.themmadraw.com/p/ufc-308-technical-preview-topuria), [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-317-topuria-vs-oliveira), [Sherdog](https://www.sherdog.com/news/articles/Scouting-Report-Ilia-Topuria-190316/amp) |
| Sean Strickland | [Fight Library](https://fightlibrary.substack.com/p/sean-strickland-and-the-use-of-foundational), [Sherdog](https://www.sherdog.com/news/articles/Scouting-Report-Sean-Strickland-190383/amp) |
| Islam Makhachev | [The MMA Draw](https://www.themmadraw.com/p/ufc-302-technical-preview-can-poirier), [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-330-islam-makhachev-vs-ian-machado-garry), [Sherdog](https://www.sherdog.com/news/articles/Scouting-Report-Islam-Makhachev-188257/amp) |
| Tom Aspinall | [ESPN](https://africa.espn.com/mma/story/_/id/46706704/ufc-321-secrets-tom-aspinall-heavyweight-fighting-approach) |
| Alexander Volkanovski | [Fight Primer](https://www.fightprimer.com/advanced-striking-20-alexander-volkanovski-inside-low-kick-footsie), [The MMA Draw](https://www.themmadraw.com/p/alexander-volkanovski-objects-in), [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-333-alexander-volkanovski-vs-movsar-evloev) |
| Petr Yan | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-333-petr-yan-vs-merab-dvalishvili-3), [Fight Library](https://fightlibrary.substack.com/p/what-can-yadong-song-do-to-beat-petr) |
| Merab Dvalishvili | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-333-petr-yan-vs-merab-dvalishvili-3), [Bloody Elbow](https://bloodyelbow.com/2020/06/19/ufc-merab-dvalishvili-takedown-breakdown-overhand-punches-mma-wrestling-technique-analysis/), [Fight Library](https://fightlibrary.substack.com/p/merab-dvalishvili-climbing-the-mountain) |
| Ciryl Gane | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-polymarket-ufc-334-ciryl-gane-vs-josh-hokit), [Fight Library](https://fightlibrary.substack.com/p/ufc-paris-aftermath-ciryl-ganes-perfect) |
| Josh Hokit | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-polymarket-ufc-334-ciryl-gane-vs-josh-hokit) |
| Jiri Prochazka | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-327-prochazka-vs-ulberg), [Fight Primer](https://www.fightprimer.com/a-new-look-for-jiri-prochazka) |
| Carlos Ulberg | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-327-prochazka-vs-ulberg) |
| Joshua Van | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-cryptocom-ufc-331-joshua-van-vs-alexandre-pantoja-2) |
| Alexandre Pantoja | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-cryptocom-ufc-331-joshua-van-vs-alexandre-pantoja-2), [Fight Primer](https://www.fightprimer.com/alexandre-pantoja-why-you-no-grapple-man) |
| Steve Erceg | [The MMA Draw](https://www.themmadraw.com/p/ufc-301-technical-preview-steve-erceg) |
| Paddy Pimblett | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-justin-gaethje-vs-paddy-pimblett) |
| Justin Gaethje | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-justin-gaethje-vs-paddy-pimblett), [Bloody Elbow](https://bloodyelbow.com/2020/05/09/ufc-249-tony-ferguson-vs-justin-gaethje-toe-to-toe-preview-complete-breakdown/) |
| Charles Oliveira | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-317-topuria-vs-oliveira), [Bloody Elbow](https://bloodyelbow.com/2021/05/15/ufc-262-charles-oliveira-michael-chandler-toe-to-toe-preview-complete-breakdown/) |
| Michael Chandler | [Bloody Elbow](https://bloodyelbow.com/2021/05/15/ufc-262-charles-oliveira-michael-chandler-toe-to-toe-preview-complete-breakdown/) |
| Max Holloway | [Bloody Elbow](https://bloodyelbow.com/2019/04/12/ufc-236-max-holloway-dustin-poirier-footwork-aldo-ortega-fight-technique-gif/), [The MMA Draw](https://www.themmadraw.com/p/ufc-308-technical-preview-topuria) |
| Israel Adesanya | [Bloody Elbow](https://bloodyelbow.com/2018/11/02/ufc-230-israel-adesanya-striking-technique-breakdown-derek-brunson-fight-overview-editorial-mma/) |
| Valentina Shevchenko | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-315-shevchenko-vs-fiorot), [Bloody Elbow](https://bloodyelbow.com/2019/06/07/valentina-shevchenko-begrudging-analysis-jessica-eye-ufc-238-mma-technique-gif/) |
| Manon Fiorot | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-315-shevchenko-vs-fiorot) |
| Conor Mcgregor | [Evolve MMA](https://evolve-mma.com/blog/breaking-down-conor-mcgregors-style-of-fighting/) |
| Jon Jones | [Evolve MMA](https://evolve-mma.com/blog/breaking-down-jon-joness-style-of-fighting/), [Fight Primer](https://www.fightprimer.com/articles/2019/7/4/ktk) |
| Khabib Nurmagomedov | [Evolve MMA](https://evolve-mma.com/blog/breaking-down-khabib-nurmagomedovs-style-of-fighting/) |
| Sean Omalley | [The MMA Draw](https://www.themmadraw.com/p/ufc-292-sean-omalley-better-than) |
| Dustin Poirier | [Fight Primer](https://www.fightprimer.com/advanced-striking-20-dustin-poirier-and-his-sexy-ass-hair) |
| Sharabutdin Magomedov | [Fight Primer](https://www.fightprimer.com/the-unorthodox-kicking-game-of-shara-bullet) |
| Ian Machado Garry | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-330-islam-makhachev-vs-ian-machado-garry) |
| Dricus Du Plessis | [The MMA Draw](https://www.themmadraw.com/p/making-sense-of-dricus-du-plessis) |
| Robert Whittaker | [The MMA Draw](https://www.themmadraw.com/p/making-sense-of-dricus-du-plessis), [Fight Library](https://fightlibrary.substack.com/p/how-reinier-de-ridder-stopped-robert) |
| Reinier De Ridder | [Fight Library](https://fightlibrary.substack.com/p/how-reinier-de-ridder-stopped-robert) |
| Cory Sandhagen | [Fight Primer](https://www.fightprimer.com/sandhagen-vs-moraes-post-fight-99) |
| Leon Edwards | [Bloody Elbow](https://bloodyelbow.com/2023/03/17/what-is-wrong-with-leon-edwards-kamaru-usman-ufc-286-fight-mma-technique-strategy-gameplan-style/) |
| Kamaru Usman | [Bloody Elbow](https://bloodyelbow.com/2023/03/17/what-is-wrong-with-leon-edwards-kamaru-usman-ufc-286-fight-mma-technique-strategy-gameplan-style/), [Bloody Elbow](https://bloodyelbow.com/2019/12/14/ufc-245-kamaru-usman-versus-colby-covington-toe-to-toe-preview-complete-breakdown/) |
| Colby Covington | [Bloody Elbow](https://bloodyelbow.com/2019/12/14/ufc-245-kamaru-usman-versus-colby-covington-toe-to-toe-preview-complete-breakdown/) |
| Dominick Cruz | [Bloody Elbow](https://bloodyelbow.com/2014/09/26/ufc-178-dominick-cruz-mizugaki-mma-technique-footwork-judo-chop-bridge-builder-gif/) |
| Magomed Ankalaev | [Bloody Elbow](https://bloodyelbow.com/2025/10/05/what-alex-pereira-changed-to-knock-out-magomed-ankalaev-in-ufc-320-title-rematch/) |
| Song Yadong | [Fight Library](https://fightlibrary.substack.com/p/what-can-yadong-song-do-to-beat-petr) |
| Amanda Nunes | [The MMA Draw](https://www.themmadraw.com/p/amanda-nunes-and-charles-oliveira) |
| Rose Namajunas | [Bloody Elbow](https://bloodyelbow.com/2021/04/28/namajunas-vs-zhang-aint-that-a-kick-in-the-head-mma-fight-technique/) |
| Weili Zhang | [Bloody Elbow](https://bloodyelbow.com/2021/04/28/namajunas-vs-zhang-aint-that-a-kick-in-the-head-mma-fight-technique/), [Bloody Elbow](https://bloodyelbow.com/2020/03/07/ufc-248-adesanya-vs-romero-zhang-weili-vs-joanna-jedrzejczyk-toe-to-toe-preview-complete-breakdown/) |
| Joanna Jedrzejczyk | [Bloody Elbow](https://bloodyelbow.com/2020/03/07/ufc-248-adesanya-vs-romero-zhang-weili-vs-joanna-jedrzejczyk-toe-to-toe-preview-complete-breakdown/) |
| Natalia Silva | [Fight Library](https://fightlibrary.substack.com/p/taekwondo-sanda-natalia-silva-defeats) |
| Cong Wang | [Fight Library](https://fightlibrary.substack.com/p/taekwondo-sanda-natalia-silva-defeats) |
| Jean Silva | [Fight Primer](https://www.fightprimer.com/jean-silva-the-thoughtful-striking-of-a-madman) |
| Movsar Evloev | [UFC.com, conversa com treinadores](https://www.ufc.com/news/coach-conversation-ufc-333-alexander-volkanovski-vs-movsar-evloev), [Fight Library](https://fightlibrary.substack.com/p/the-contender-nobody-wants-movsar) |
| Khamzat Chimaev | [Fight Library](https://fightlibrary.substack.com/p/khamzat-chimaev-film-study-how-borz) |
| Tatsuro Taira | [Fight Library](https://fightlibrary.substack.com/p/tatsuro-taira-is-very-good-at-fist) |
| Stipe Miocic | [Bloody Elbow](https://bloodyelbow.com/2021/03/27/ufc-260-stipe-miocic-francis-ngannou-2-toe-to-toe-preview-complete-breakdown-analysis/) |
| Francis Ngannou | [Bloody Elbow](https://bloodyelbow.com/2021/03/27/ufc-260-stipe-miocic-francis-ngannou-2-toe-to-toe-preview-complete-breakdown-analysis/) |
| Stephen Thompson | [Bloody Elbow](https://bloodyelbow.com/2018/05/26/ufc-fight-night-liverpool-stephen-thompson-vs-darren-till-toe-to-toe-preview-a-complete-breakdown/) |
| Tony Ferguson | [Bloody Elbow](https://bloodyelbow.com/2020/05/09/ufc-249-tony-ferguson-vs-justin-gaethje-toe-to-toe-preview-complete-breakdown/) |

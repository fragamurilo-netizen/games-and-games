# Estilo próprio de cada atleta (4.38.0)

Pedido do dono: "Torne cada lutador com estilo de luta único, movimentos próximos e como lutam", na versão pessoal e na da loja ("os indicadores são os mesmos, só muda no rosto").

Até a 4.37 a escola (`Styles`) dizia o que a turma aprende, o estilo de jogo (`Archetype`) dizia onde o atleta quer a luta e o repertório do UFC (`RealRep`) dava alvo, ritmo e três golpes por grupo a quem tinha números. Dois boxeadores de nível parecido soltavam quase os mesmos golpes, e a guarda própria existia para 41 atletas, só no Mundo real. O estilo próprio (`scripts/systems/own_style.gd`, `OwnStyle`) acrescenta o que é só de cada um.

## O cartão

`OwnStyle.card(f)` monta, sem salvar nada:

| Campo | O que é |
|---|---|
| `pe` | Jeito em pé, um de onze (`STAND`): jab e distância, boxe de pressão, contragolpe, mão pesada, castigo na perna, chute de canela, entra e sai de lado, giros e surpresas, joelho e cotovelo, briga de perto, volume |
| `entrada` | Como derruba (`ENTRY`): duas pernas, uma perna e corrente, cintura na grade, arremessos. Vazio para quem não leva a luta para o chão |
| `chao` | O que procura no chão (`MAT`): costas, pescoço, guarda, finalização por cima, chaves de perna, castigo por cima |
| `armas` | Até quatro golpes do motor, do mais usado para o menos. São os "Golpes marcantes" da ficha |
| `k` | Peso de cada golpe na escolha dele (armas para cima, o que ele quase não usa para baixo) |
| `combos` | Duas combinações dele e, para quem derruba, a emenda da queda. Mesmo formato de `styles.json` |
| `td`, `subs`, `t` | Pesos somados às quedas, às finalizações e às marcas da escola |
| `guarda` | Guarda na luta 3D: a da escola com a inclinação, o perfil, a altura das mãos e o ritmo dele |

Três camadas, da mais fraca para a mais forte:

1. **Sorteio fixo do atleta**, pesado pela escola (`SCHOOL_STAND`), pelos atributos, pela envergadura e pelo estilo de jogo (`ARCH_STAND`). O sorteio de cada opção é fixo (`_pick`), então o jeito só muda quando a ficha muda de verdade.
2. **O que os números e o cartel mostram**: alvo, distância, marcas e golpes marcantes do repertório do UFC (`vida.rep`), e os desfechos da carreira (`history`: "nocaute (chute alto)" vira arma, três mata-leões puxam "Caça as costas"). Vale para o atleta real e para o gerado, e acompanha a carreira.
3. **A ficha escrita à mão** em `data/world/estilos_proprios.json`: 136 atletas, 118 deles no elenco da carreira nova de 2027 e 18 aposentados que entram pelo editor.

## Onde o jogo lê

- `Archetype.profile` chama `OwnStyle.blend`: combinações, quedas, finalizações e marcas entram no perfil que o motor já lia.
- `Persona.strike_k` multiplica por `OwnStyle.strike_k`: é o único ponto em que o motor pergunta golpe por golpe, com o nome da variação.
- `Rig2D.from_fighter` põe `OwnStyle.guard` em `capture_style`, o ponto que a frente da luta reservou para a guarda por atleta. `fight_engine.gd`, `capture_layer.gd`, `fight_view_3d.gd` e `steady_3d.gd` não foram tocados.
- Desde a 4.63 a guarda passa também por `Movimento.guarda`: mãos, perfil, tronco, base, altura, quique, fintas, para que lado roda e troca
  de base vêm do perfil de movimento de cada lutador real (`docs/MOVIMENTO_REAL.md`). Para quem é gerado continua valendo a guarda daqui.
- Ficha do atleta, cartão "Como luta": "Em pé", "Na agarrada", os golpes marcantes e, com os detalhes abertos, a frase e as duas combinações.

O peso das armas (`RANK_W`) é o lugar que cada uma passa a ocupar no repertório geral. Golpe arriscado (giro, salto, chute na cabeça) fica com 40% disso (`RISKY`). Como quase metade dos golpes sai de séries treinadas, as duas primeiras armas ganham também séries curtas (`LEAD_W`): a arma sozinha e o jab seguido dela. A emenda de queda de quem derruba pesa mais que as outras (`ENTRY_W`), para o lutador de chão não trocar a queda por golpes em pé.

## Mundo fictício e edição da loja

A chave do atleta (`OwnStyle.key`) é a de origem. No mundo fictício do app pessoal o nome volta ao de origem por `MirrorWorld.original`; na edição da loja o gerador troca as chaves do arquivo de dados pelo nome do personagem. O sorteio usa o nome do personagem fictício, que é o mesmo nos três mundos.

A edição da loja cortava de propósito as tabelas por atleta que moram nos scripts, entre elas `Capture.OWN`. Por isso a guarda dos 41 foi copiada para a ficha de dados (`guarda` com os seis campos vale inteira). A sonda cobra que as duas batam. A entrada, a comemoração e o uniforme de cada atleta (`RealStyle`, `UfcFightwear`) continuam fora da loja.

Medido em 31/12/2026:

- Mundo fictício do app: 2.181 de 2.183 personagens com o cartão idêntico ao do atleta de origem (os outros dois são homônimos).
- Cópia da loja: 118 fichas à mão e 37 guardas inteiras aplicadas, 0 nome de origem na conferência, e 2.069 de 2.183 personagens (95%) com o mesmo cartão do app pessoal. Os outros 114 mudam porque a loja não leva as medidas do atleta e os atributos saem diferentes.

## De onde vêm os dados

- **Ficha à mão**: leitura minha, para o jogo, do que se vê nas lutas públicas de cada atleta. Não é estatística e não foi conferida luta a luta. Atleta que surgiu em 2026 ficou de fora de propósito.
- **Números**: `repertorio_real.json` (UFCStats, 645 atletas) e os desfechos de `carreiras.json` e `lutas_ufc.json` que o jogo já carregava no histórico.
- **Gerados**: escola, atributos e corpo do próprio atleta.

## Sondas

```sh
godot --headless --path . --script res://tools/estilo_proprio_probe.gd -- --ver=alex-pereira,islam-makhachev
godot --headless --path . --script res://tools/estilo_proprio_luta_probe.gd
NDL_SEM_ESTILO_PROPRIO=1 godot --headless --path . --script res://tools/fight_soak.gd -- --n=100 --seed=7
```

- `estilo_proprio_probe`: confere as fichas, monta o cartão do elenco inteiro, conta os cartões repetidos, compara o mundo fictício com o real e cobra a guarda. Roda também dentro da cópia da loja. `--lista` imprime todas as fichas à mão.
- `estilo_proprio_luta_probe`: atletas iguais em escola e nível lutam contra os mesmos rivais, sem e com o estilo próprio. Em 6 escolas, 6 atletas e 14 lutas cada, a diferença média na mistura de golpes entre dois atletas foi de 20,0 para 33,3 (de 0 a 100), e as armas passaram de 3% para 8% a 25% dos golpes.
- `NDL_SEM_ESTILO_PROPRIO=1` desliga o estilo próprio em qualquer sonda ou filme, para o antes e depois.
- `tools/estilos_filme.gd` filma dois atletas pelo nome, no Mundo real ou no fictício.

Resultado das lutas, três sementes de `fight_soak` (3.600 lutas cada lado): nocaute e nocaute técnico foram de 27,2% para 27,6%, finalização de 16,0% para 15,6% e decisão de 55,7% para 55,9%. No `style_dna_probe`, 53 de 54 marcas de escola na semente 7, com a mesma marca em falta de antes (chave de perna do sambo), e 54 de 54 nas sementes 11 e 23. O `decade_gate` de dez anos passa nos dois papéis.

## Como mexer

- Atleta novo na ficha à mão: uma linha em `estilos_proprios.json` com `pe`, `armas` e `combos`. `queda` e `chao` vazios dizem que ele não derruba; ausentes, o jogo decide. A `linha` não leva nome de gente, porque o arquivo vai para a loja.
- Jeito novo: uma entrada em `STAND` com armas, combinações e guarda, e o peso por escola em `SCHOOL_STAND`.
- Golpe novo no motor só vira arma se entrar em algum `arms` ou numa ficha.
- Mexeu em pesos? Rode as duas sondas, o `style_dna_probe` e o `fight_soak` com e sem.

## Limites

- Ninguém jogou. As medidas são de sonda e os filmes saíram do Linux, sem celular.
- A passada e os gestos da luta 2D (`Rig2D._manner_of`) continuam sorteados pelo nome, então mudam entre o atleta e o personagem fictício.
- O estilo não muda a animação de um golpe: o gancho de um atleta é desenhado como o de outro. Muda quais golpes saem, em que ordem, de que guarda e com que ritmo.
- No ringue de boxe vale a guarda da escola e o `bx_style`: `Rig2D.equip_boxer` limpa `capture_style`. Os jeitos são de MMA, e com a guarda própria o uppercut errava o contato na prova `contato-boxe-3d-30`.
- A página de golpes do jogador (`FightPilot.school_actions`) lê as combinações do perfil, então as armas do atleta aparecem ali. Golpe novo no repertório precisa de nome curto em `FightPilot.SCHOOL_LABELS` (até 15 letras), senão `direct_school_test` reprova.
- A frase escrita à mão de cada atleta só existe em português. Nos outros idiomas a ficha mostra a frase do jeito de lutar.
- Provas que medem a pose de base (`striking_arc_probe`) limpam `capture_style` e medem na guarda da escola.
- O ritmo da guarda toca a passada gravada mais depressa ou mais devagar. `OwnStyle.pace` vale metade da diferença para 1 e fica entre 0,86 e 1,14: com 1,28 a 1,35 (os mais rápidos das fichas) as pernas tremiam. A ficha continua com o número original; `NDL_RITMO_GUARDA=x` força um ritmo para sonda.

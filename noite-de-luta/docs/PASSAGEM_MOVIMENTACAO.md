# Passagem: movimentação nova do CagePulse

Nota para quem continuar este trabalho.
**Parado em 02/01/2027, 13h56 (Brasília), a pedido do Eduardo, que vai seguir com um colega. INCOMPLETO: não juntar na `main` nem gerar versão daqui.**

O corpo em pé novo já roda dentro da luta, mas nenhuma prova foi rodada com ele, e ninguém o viu ainda com o boneco 3D: só foi medido pelo esqueleto.
Os outros defeitos da lista do fim ainda não foram tocados. Para voltar ao corpo da 4.63, `var standing := false` em `fight_view_3d.gd` (linha 4052); esse retorno não foi testado.

Branch: `claude/project-thread-btns3d`, criada da `claude/project-thread-v58a7x` em `391fbe934` (4.63.0, código 327). Versão não subida. Sem PR.
A base já andou até `6f6d1cf9d` (código 328). Outra thread ensaiou a junção de `d1edb8d6e` com a base e os PRs 406 a 409 sem conflito; os commits de
depois, que mexem em `fight_view_3d.gd`, `punch_flow_3d.gd`, `strike_flow_3d.gd` e `reel_3d.gd`, não entraram nesse ensaio.
Pedido do Eduardo: quadril e jogo de pés primeiro, trocando a causa e não reajustando parâmetro antigo. Lista de defeitos no fim.

## A causa que foi achada

O palco empurra o corpo (`rig.px`) e os pés correm atrás. Medido em lutas inteiras, o peso fica fora dos dois apoios de 30% a 65% do
tempo, a base vai de 6 a 75 cm, o pé escorrega até 3 m/s e a bacia dá trancos de 6 cm/quadro². Cada camada seguinte (captura, passada, `Steady`,
correções de contato) conserta um defeito da anterior e cria outro. Ajustar número não resolve: a ordem está invertida.

## Como o corpo novo funciona

`scripts/ui/fight2d/stand_3d.gd`: os pés levam e o peso vai atrás.

- A luta só diz onde quer o atleta (`Scene.root`) e para quem ele olha. `_follow` suaviza esse lugar.
- `_pick`/`_plan`/`_landing` escolhem qual pé sai e onde pisa: passos alternados, nunca cruza, base entre 0,17 e 0,80 perna de largura e 0,24 e 0,98 de
  comprimento. O pé pisado não escorrega: gira na bola e levanta o calcanhar.
- `_weigh`: o peso é uma mola (12 rad/s) presa ao meio dos dois pés. Só anda quando um pé anda.
- Bacia, tronco, cabeça e mãos são molas em cima disso (`_trunk`, `_post`); `_shape` monta os 17 pontos com cinemática inversa.
- `adopt` recebe o corpo de qualquer pose da tela (fim de soco, chute, queda) e a base se refaz em passos. `shove` é o tranco de um golpe.
- `SCHOOLS` é a base de cada escola; `Manner` junta o jeito de cada atleta (`Capture.OWN`, ficha e Oficina).

`scripts/ui/fight2d/stand_cues_3d.gd`: transforma o lance da luta (`motion_cue`) no pedido que o corpo entende: defesa, finta, gesto, cansaço, dor.

Descartado, não voltar: pêndulo invertido, ponto de captura e planejamento de três passos. Divergiam ou ficavam pisando no lugar ao circular.

Escala: nos corpos 1 U = 25,974 cm (180 cm = 6,93 U); no piso da arena 1 U = 21,5 cm. Não misturar.

## Como usar o laboratório

```
tools/laboratorio/rodar.sh PASTA [casos.json] tras lado jogo1 cpu1 cpu2   # toca lutas sem tela, 60 quadros/s, e grava cada quadro
python3 tools/captura/laboratorio.py medir PASTA/jogo1.bin                # bacia, joelho, base, peso fora dos apoios, deslize, trancos
python3 tools/captura/laboratorio.py piores PASTA/jogo1.bin 12            # os piores instantes
python3 tools/captura/laboratorio.py folha PASTA/jogo1.bin SAIDA.png 1.8 4.2 4   # boneco de palito, tempos em segundos
tools/laboratorio/base_em_pe.sh PASTA PASTA2 tras,lado,jogo1              # só o corpo novo, em cima dos lugares gravados
python3 tools/laboratorio/plota.py PASTA/jogo1.bin 0 100 400 SAIDA.png    # caminho do peso e dos pés (precisa de matplotlib)
tools/laboratorio/foto.sh tools/laboratorio/foto.json PASTA foto1         # fotos do boneco 3D (xvfb)
python3 tools/laboratorio/antes_depois.py ANTES.bin DEPOIS.bin SAIDA.png 6  # as duas versões lado a lado, em palito
```

Casos em `tools/laboratorio/casos.json` (`modo` cpu ou jogo, `roteiro` = [segundos, frente, lado, comando]). Godot 4.7.2 pelo `tools/setup_godot.sh`.

Números da 4.63 → corpo novo ligado na luta (atleta 0 / atleta 1, primeira rodada, sem ajuste):

| Caso | Tempo com o peso fora dos pés |
| --- | --- |
| andando para trás | 30,5% / 64,2% → 0,0% / 32,9% (em 90% dos quadros, menos de 1,2 cm) |
| andando de lado | 17,7% / 46,5% → 11,0% / 47,3% (em 90% dos quadros, menos de 3 cm) |
| luta jogada | 52,8% / 51,0% → 7,2% / 12,1% |
| luta da máquina | 23,1% / 42,1% → 12,8% / 7,0% |

Na luta jogada, a base mediana foi de 41 para 41 e 63 cm, o joelho (5%, 50%, 95%) de 8/45/90° para 26/42/66° e o tranco da bacia (95%) de 0,7 para 0,2 cm/quadro².
Meta: peso sobre os pés, joelho entre 20 e 55°, base de 50 a 75 cm, pé parado sem escorregar, tronco 5 a 20° à frente.
A medida de deslize em `laboratorio.py` mudou para olhar só a bola do pé perto do chão; as gravações não foram medidas de novo com ela.

## O que está ligado

Em `fight_view_3d.gd::_let_go`, cada quadro tem um dono só do corpo: base, canto, clinch, chão, levanta, solto, fim ou desenho (pose antiga).

- `on_feet_3d.gd` é quem rege. `loose` diz quando o corpo novo manda (em pé, solto, lance de `Cues.FREE`, golpe coberto); `drive` junta base, soco, chute e tranco;
  `_settle` puxa o lugar da luta para perto do corpo; `join` chama a emenda quando o dono muda.
- `seam_3d.gd` é a emenda: leva o corpo de um dono ao outro com a velocidade que ele tinha, e os pés vão um de cada vez.
- `punch_flow_3d.gd` e `strike_flow_3d.gd` ganharam `solo`: largam o corpo para a base assim que o golpe acaba.
- `reel_3d.gd::shed` devolve o empurrão e o pé arrancado para a base, que se recupera pisando.
- Seguem na pose antiga, com emenda: joelhadas, cotoveladas, golpes com técnica, `chute_alto_chicote`, `chute_frontal_salto`, `chute_brasileiro` e giros.
- O modo boxe continua todo no caminho antigo.

## Por onde seguir

1. Ver o boneco 3D. O laboratório já desenha a arena (as fotos saíam vazias porque a tela 3D não se redesenhava), mas em 512x512, e nas
   duas fotos que saíram (0,6 e 0,8 s) os atletas ainda estavam no canto, fora do quadro. Falta acertar o tamanho e fotografar os dois juntos. O Eduardo pediu essa foto e ainda não recebeu.
2. Ajustes já vistos no esqueleto, em `stand_3d.gd`: o pé da frente sobe demais no passo (linha 841: trocar para perto de `clampf(0.05 + 0.17k, 0.06, 0.18)`);
   a bola do pé da frente deve ir mais à frente (linha 589: cerca de 0,30 U na frente e 0,12 U atrás, hoje 0,16 nos dois); a perna de trás dobra demais; o
   tronco ficou reto demais (mediana de 1,4 a 8°), e o desconto por `s.far` na linha 962 ajuda nisso.
3. Olhar `piores` das gravações, principalmente entrada e saída de golpe do atleta 1 na luta da máquina (trancos de 17 a 23 cm em 0,1% dos quadros).
4. A emenda só começa quando o dono muda. Um salto dentro do mesmo dono (desenho para desenho, como na queda que teleporta) ainda passa: falta detectar o
   salto e emendar também.
5. Rodar as provas de movimento e só então seguir a lista abaixo.

## Defeitos que o Eduardo mandou (02/01/2027)

Fotos numeradas em `/mnt/project-files/cagepulse-movimentacao/defeitos/` (não entram no git).

- [ ] Quadril e jogo de pés; guarda de cócoras (01); passada em afundo do Aspinall, pé da frente flutuando (03). "Muito bug de quadril ainda, jogo de pés horrivel"
- [ ] Queda que teleporta para o chão (relatada duas vezes em poucos minutos). Suspeita: `add_beat` em `fight_stage_2d.gd` resume a fila com mais de 14 lances
      chamando `_apply_state(..., true)` sem animação
- [ ] Pés de curupira
- [ ] Postura depois do golpe; braço e perna que dão 360. Suspeita: o `hint` de `pose_limb` em `_lay` inverte quando o membro fica quase reto
- [ ] Chute giratório refeito inteiro (`chute_rodado`), pé esquisito na descida; giros aleatórios
- [ ] Caída para trás esquisita com chute; levantada "igual o Michael Jackson"; braços para cima depois do nocaute técnico
- [ ] Clinch que não agarra, ombro deformado (02)
- [ ] Chão: corpos atravessados, braço ao contrário (04); guarda feminina com pernas retas e mãos soltas (08, 09)
- [ ] Boca escancarada durante a luta
- [ ] Apresentação: pescoço de tartaruga, caras, árbitro de olho arregalado, coque de outra cor (11); atleta ajoelhado (12); locutor com microfone
      atravessando a mão, terno inflado, gola solta (10)
- [ ] Camisetas tremendo, bonés tortos, cortes secos depois da luta
- [ ] Comemoração própria de cada atleta, abraço e equipe no tamanho certo (05, 06); entrevista: microfone, camiseta balão, paletó (07)
- [ ] Altura, peso e corpo de cada atleta iguais à vida real, na ficha e no 3D
- [ ] Alex Pereira careca e mais parecido; Aspinall sem afro; Johnny Walker sem cabelo de cuia; conferir o cabelo de todos os reais
- [ ] Rostos muito melhores
- [ ] Áudio muito melhor

## Regras que valem

- Nada de chave de assinatura, senha, APK nem foto de atleta no git. Nada copiado de Fight Night, Undisputed ou EA UFC. Captura só de fonte livre (CMU, Kyokushin CC0,
  GrappleMap, Quaternius CC0).
- Não afrouxar limite de prova nem desligar teste. Não mexer nos outros jogos. Saves antigos continuam abrindo.
- Provas com `XDG_DATA_HOME` e `XDG_CONFIG_HOME` vazios. Mudou passada ou captura: rodar juntas andar-*, rebolado, pernas-tremor, corpos, corpos-quedas, nocaute-queda,
  passos-palco, luz-da-luta.
- As provas precisam de `CAGEPULSE_ATLETAS=referencia`, como no CI. Sem a variável, andar-canto, cabeca-braco, fluidez-3d, pendulo, corpos, pernas-no-chao e boxe-jogado
  falham à toa. Com ela a 4.63 passa inteira: o que falhar é regressão desta branch.
- O trailer está parado a pedido dele: quando a movimentação ficar pronta, perguntar antes de retomar.
- Outras branches saem da mesma base e precisam ser juntadas no fim: luta rápida (PR 406), IA dos rivais (PR 407), cartazes dos menus (PR 408) e replay na pausa (PR 409).
- Nada disto foi testado em celular nem em PC com placa de vídeo.

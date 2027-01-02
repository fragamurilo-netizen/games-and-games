# Passagem: movimentação nova do CagePulse

Nota curta para quem continuar este trabalho. Atualizada a cada etapa; a data de cima manda.
**Estado em 02/01/2027, 13h45 (Brasília): em andamento. O corpo novo existe e está medido fora da luta; a ligação na luta está sendo escrita.**

Branch: `claude/project-thread-btns3d`, criada da `claude/project-thread-v58a7x` (4.63.0, código 327). PR ainda não aberto.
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
```

Casos em `tools/laboratorio/casos.json` (`modo` cpu ou jogo, `roteiro` = [segundos, frente, lado, comando]). Godot 4.7.2 pelo `tools/setup_godot.sh`.

Antes → corpo novo, tempo com o peso fora dos apoios: andando para trás 30/64% → 1,2/1,9%; de lado 18/46% → 16/12%; luta jogada 53/51% → 11/9%;
luta da máquina 23/42% → 14/11%. Quando sai, passa menos de 5 cm. Tranco da bacia: 6 → 2 a 3 cm/quadro². Base mediana 46 a 55 cm.
Meta: peso sobre os pés, joelho entre 20 e 55°, base de 50 a 75 cm, pé parado sem escorregar, tronco 5 a 20° à frente.

## O que está ligado e o que falta

Nada ligado na luta ainda. O plano da ligação, em `fight_view_3d.gd::_let_go`:

1. Solto e em pé (`st.pos == "solto"`, lances `Cues.FREE`), quem manda é o corpo novo. Se outra camada mandou no quadro anterior, `adopt` com as duas
   últimas poses da tela; depois `drive`. `rest` dá a guarda parada no lugar que a luta pede.
2. `punch_flow_3d.gd` e `strike_flow_3d.gd` recebem essas poses e, com `solo`, largam o corpo assim que o golpe acaba em vez de misturar com a pose antiga.
3. `reel_3d.gd`: o empurrão da base e o pé arrancado viram `shove`, e os passos de recuperação saem sozinhos.
4. Golpes sem camada própria (joelhadas, cotoveladas, giros, chute no salto, técnicas) continuam na pose antiga, com emenda que decai em 0,3 s.
5. Entrada no clinch, queda, chão, levantar e canto: mesma emenda na troca de quem manda no corpo. É o que deve matar a queda que teleporta e os cortes secos.

Depois: a lista abaixo, na ordem em que está.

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
- Três outras branches saem da mesma base e precisam ser juntadas no fim: replay no pause, luta rápida lenta (PR 406) e IA dos rivais (PR 407).
- Nada disto foi testado em celular nem em PC com placa de vídeo.

# Handoff: quadril, corpos 1:1 e tatuagens dos atletas reais

Escrito em 01/01/2027. Branch `claude/project-thread-2ipbhk`, sobre a 4.16.0.

## Antes de tudo: não continue desta branch

O jogo já está na **4.62.0** (versionCode 326), PR #385, branch `claude/project-thread-brpsk8`, que contém a 4.16.0.
Parta dela, ou da que for mais nova. Leia lá `docs/HANDOFF.md` e `docs/PROXIMO_PASSO_463.md`.

Não junte o código de movimento desta branch inteiro: `capture_layer.gd` e `fight_view_3d.gd` mudaram muito desde então.
Ele fica aqui como referência.

## O pedido (28/12/2026)

> "Refine um por um dos atletas com corpos e tatuagens realistas, CORPOS 1:1 para eles na vida real. Corrija definitivamente movimentação e quebras de quadril."

| Parte | Estado |
| --- | --- |
| Quebra de quadril | Corrigida nesta branch para a 4.16.0. Nas versões seguintes outras tarefas corrigiram por outro caminho (4.22, 4.31, 4.43, 4.51 e 4.62) |
| Corpos um por um | **Não comecei.** Na 4.62.0, 768 de 2.150 atletas têm medida própria (`mc`), o mesmo número da 4.16.0 |
| Tatuagens um por um | **Não comecei.** Na 4.62.0, 1.706 atletas têm notas de tatuagem, com motivos do catálogo. Só seis fichas de `atletas_reais.json` mudaram desde a 4.16.0 |
| APK | Nenhum gerado por esta tarefa depois da 4.15.0 |

## Quadril: causa e correção na 4.16.0

Duas causas, achadas comparando as versões 4.1.1, 4.2.0, 4.6.0 e 4.16.0:

1. **Salto lateral a cada passo.** Desde a 4.3 a 4.6, `Capture._stand` levava a bacia ao pé de apoio no mesmo quadro em que o outro saía do chão. Agora o peso passa com atraso (`_weight`, `WEIGHT_TIME` 0,38 s).
2. **Giro sem emenda.** `Capture.join` emenda as posições na troca de lance, mas não o giro da bacia e do peito. Entrou `FightView3D._spine_flow`: emenda de 0,06 s, teto de 10 rad/s na bacia e 15 no peito, e no máximo 41° de torção entre os dois. A sobra vai na fita (índice 6) e a reprise a repete.

| Medida | 4.16.0 | Aqui | Limite |
| --- | --- | --- | --- |
| Giro médio da bacia | 36,96 °/s | 26,30 °/s | 36 |
| Giro médio do peito | 43,85 °/s | 35,84 °/s | 40 |
| Quadril sobre os pés | 0,82 U/s | 0,40 U/s | 0,40 (no limite) |
| Pico de giro da bacia em golpe | até 1.723 °/s | 634 °/s | — |

Se a quebra aparecer na versão atual, rode primeiro `quadril_probe` e confira se o **giro** da bacia e do peito tem emenda nas trocas de lance. É a segunda causa, que a sonda de médias quase não acusa.

### Testes desta branch

- Passam: `quadril_probe`, `footplant_probe`, `footwork_3d_probe`, `standing_flow_probe`, `strike_chain`, `exchange_motion`, `impact_sequence`, `drape_motion`.
- Reprovam, como já reprovavam antes: `golpes` (3 de 480 contatos), `style_motion` (1), `stance_broadcast` (1).
- Não rodei a bateria completa, nem contato 3D a 30 e 60 Hz, nem em celular. Filmei trechos com o código novo, mas não cheguei a conferir as imagens.
- Ficou por ver na 4.16.0: a queda defendida segura a pose mais de 1 s, com braços longos e retos (semente 25, `jiu_jitsu,kickboxing`, 23 a 25 s).

## Próximo passo: corpos e tatuagens

1. **Fotos de corpo inteiro agora abrem no ambiente de nuvem.** O dono liberou em 28/12 `ufc.com`, `www.ufc.com`, `dmxg5wxfqgb4u.cloudfront.net`, `a.espncdn.com` e `upload.wikimedia.org`.
   Em `https://www.ufc.com/athlete/<nome-sobrenome>`, procure no HTML `styles/athlete_bio_full_body`. Testei McGregor e Jon Jones. Use `curl -A "Mozilla/5.0"`, com pausa entre pedidos.
2. **Foto só para olhar e medir.** Nenhuma entra no repositório, no save ou no APK. Só números e escolhas de motivo.
3. **Corpo.** `tools/modelagem/corpo_medidas.py` mede (modos `medir` e `curvas`) e grava `corpo_fotos.json`; `corpo_ficha.gd` gera a ficha de altura. Priorize quem não tem `mc`. A foto do UFC é cortada na coxa em alguns atletas: nesse caso ela não serve para perna.
4. **Tatuagem.** Edite a linha do atleta em `tools/modelagem/notas_atletas.txt` (`nome;corpo;cabelo;barba;lugar=motivo`). Lugares: `d` ombro, `f` antebraço, `p` peitoral, `k` costela, `v` clavícula, `n` pescoço, `C` peito, `s` esterno, `b` barriga, com `l` ou `r` para o lado. Os oito de `REVISADOS` e os acertos finos vão em `acertos_atletas.txt`.
   Falta variedade: 1.039 dos desenhos são o mesmo fechamento (`mural`). Motivos novos entram em `InkArt`.
5. **Gere de novo** com `python3 tools/modelagem/atletas_reais.py`. Antes, compare: a 4.17 a 4.62 podem ter mudado `atletas_reais.json` à mão, e o gerador escreve o arquivo inteiro. Leve essas mudanças para `acertos_atletas.txt`. Não há entrada `jon-jones`; `sean-omalley` existe.
6. **Ordem sugerida:** campeões e os 15 primeiros de cada categoria, depois o resto do elenco do UFC, depois as outras ligas.
7. **Confira** com `tools/retrato3d_sheet.gd` e `tools/atletas_reais_sheet.gd` ao lado da foto. Suba `Portraits.VERSION` quando o retrato mudar. Lutadoras sempre com roupa de luta.

## Armadilhas

- Na nuvem, o desenho 3D cai com "Illegal instruction" sem `GALLIUM_OVERRIDE_CPU_CAPS=sse4.1`.
- A importação altera centenas de `.import`. Não os inclua no commit.
- O APK só instala por cima do jogo do dono com o certificado `353de71e…`. O dono autoriza o uso da chave **a cada APK**: pergunte antes. Chave, senha e APK nunca entram no git.

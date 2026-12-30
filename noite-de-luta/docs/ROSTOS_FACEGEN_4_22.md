# Rostos da 4.22 (FaceGen 5): passagem para quem continuar

Atualizado em 29/12/2026, 23h15 (Brasília). Branch `claude/project-thread-cn8lce`, saída da 4.21.2 (`9a74c49`). Versão e código do APK não foram mexidos.

> **Não junte esta branch à 4.22 do jeito que está.** A técnica funciona, mas o banco tem só 24 pessoas fotografadas, 2 cabelos e 2 barbas. No jogo, todo atleta gerado sai com o mesmo penteado. Se a 4.22 sair antes do banco, deixe esta branch de fora.

Pedido do dono (29/12): o prompt "PROJETO FACEGEN AAA", na conversa do projeto. Às 19h02 ele pediu: "handoff de tudo e termine pro meu colega continuar".

Imagens do estado atual: [homens](visual/facegen/galeria-homens.jpg), [expressões e mulheres](visual/facegen/expressoes-e-mulheres.jpg), [cabeça 3D](visual/facegen/cabeca-3d.jpg).

## Esta branch e o PR #341

O PR #341 (`claude/project-thread-ujz6ex`, lido no commit `fb4e7fe8`) tem outra solução para os rostos. As duas partem da mesma ideia, a foto de uma pessoa inteira. **Não dá para juntar com um merge**: a malha daqui tem outro número de pontos, e o `person_bank.gd` de lá usa `FaceBank.points` e `FaceBank.canon` da 4.21.2.

| | PR #341 | Esta branch |
|---|---|---|
| Cabelo e barba | vêm na foto da pessoa | camadas soltas, trocáveis e tingíveis em qualquer rosto |
| Variedade | listas de 1.200 e 710 pessoas, geradas pela Action | 24 pessoas prontas, fila de mais 358 fotos |
| Medidas humanas (Face DNA) e irmãos parecidos | não vi | `scripts/generation/face_dna.gd`, `data/retratos/dna.json`, `PortraitCast._heir` |
| Expressões que movem o rosto | não vi | `scripts/generation/face_motion.gd`, `FaceBank.field`, `StudioHead.pose` |
| Envelhecer a mesma pessoa até os 70 | não vi | `FaceMotion.ageing`, mapas `i55` e `i68` |
| Malha do crânio ao ombro | malha da 4.21.2 | `data/retratos/molde.bin`, `tools/facegen/2_molde.py` |

Minha recomendação: usar o banco do #341 pela variedade e trazer daqui, nesta ordem:

1. **Expressões e idades.** `face_motion.gd` soma um deslocamento por ponto e um mapa de razão de cor (0,5 é neutro). Os 478 primeiros marcos do rosto têm o mesmo índice nas duas malhas. Os campos `x_*` de `molde.bin` teriam de ser cortados para eles ou refeitos com `tools/facegen/6_movimento.py`.
2. **Face DNA**, que só lida com medidas e não depende da foto. Precisa que o retrato aceite medidas.
3. **Camadas de cabelo e barba**, se o editor precisar trocar o corte sem trocar a pessoa.

## Pronto

- **Malha e desenho.** 662 pontos do crânio ao ombro, textura de 768. A foto inteira é a cabeça, sem recorte colado no corpo.
- **Face DNA.** Medidas sorteadas dentro do que foi medido em 1.626 lutadores reais (só números). Mesma semente, mesmo rosto. Irmãos dividem olhos, nariz ou boca.
- **Expressões**: riso, raiva, surpresa, grito e olhos fechados movem a geometria, com dentes e língua no riso e no grito. Também funcionam os controles feitos delas, como erguer uma sobrancelha só.
- **Idade.** Rugas, volume e pele mudam sem trocar a pessoa.
- **Saves antigos.** O número de cada pessoa continua o mesmo. Quem não tem `studio_cast` segue a conta de antes, só com as pessoas até `BEFORE_5`.
- **Cabeça 3D.** `HumanPortrait` lê o retrato novo e o leva ao boneco.
- **Ferramentas.** `tools/facegen/` (leitura, malha, camadas, pacote, DNA, movimento) e `tools/facegen/geracao/` (geração das fotos), com [LEIAME](../tools/facegen/LEIAME.md).

## Pela metade

- **Banco.** 186 pessoas no arquivo, e 162 usam a foto de outra (campo `de`, com o número de quem empresta). Fotografadas de verdade: 19 homens e 5 mulheres. O sorteio de atletas novos já ignora as emprestadas (`StudioPortrait.sources`).
- **Cabelos e barbas.** 2 de cada. O curto masculino aparece até nas mulheres.
- **Expressões sem foto ainda:** sorriso, tristeza, medo, desconfiança, dor, cansaço e concentração. Os controles existem em `FaceMotion.CONTROLS`, mas não fazem nada até a medida `x_*` entrar no banco. Faltam também as idades `i19` e `i42`.
- **Tudo medido em duas pessoas.** Expressões em `tm006`, idade 55 em `tm005`, e o riso de `tw001`. A mulher usa os mapas do homem no resto.
- **Vida no retrato.** Piscar, microexpressão e fala existem em `face_motion.gd`, mas nenhuma tela chama.

## Defeitos que eu vi

- Loiro sai dourado demais e ruivo, laranja. Conta em `dye`, no `rosto.gdshader`.
- Grisalho deixa pontos brancos na borda do cabelo.
- Ao fechar os olhos, a pálpebra ainda mostra uma linha de olho aberto.
- Na surpresa, sobra um risco claro acima do olho.
- O lábio de baixo no grito foi ajustado por último e pede outra olhada.
- No 3D, a barba cheia vira cavanhaque.
- Tatuagem de pescoço e de ombro sai cortada na borda da foto.
- O corpo do estúdio ainda é o antigo e parece mais fraco que a cabeça.

## Falta

- Gerar o banco. A fila está em `geracao/listas/fila.json`, na ordem de prioridade: 358 fotos, de 70 a 150 s cada no processador, umas 10 horas. Um mínimo aceitável: 40 homens, 18 mulheres e 50 cabelos.
- Editor de rosto: semente, anatomia, idade, cabelo, barba, pele, modelos prontos, salvar e carregar.
- Desempenho e níveis de qualidade. Nada foi medido.
- Galeria com mais de 100 rostos e provas automáticas de variedade.
- Capas e coletiva com as expressões novas (`press_mood`): ligado, sem conferir em imagem.
- Nada foi testado em celular de verdade.

## Testes, rodados nesta branch

| Resultado | Provas |
|---|---|
| Passaram | `check_scripts`, `portrait_standard_test`, `face_proportion_probe` (com e sem `--fem`), `face_identity_3d_probe`, `rosto_medidas_probe`, `faceoff_pose_probe`, `lineup_pose_probe`, `portrait_detail_probe`, `studio_identity_probe`, `hair_motion_probe`, `skin_light_probe`, `ink_studio_probe`, `studio_pose_runner` (1.440 verificações), `retrato_jogo_test` (precisa de janela ou Xvfb) |
| Reprovou: `portrait_cast_probe` | 287 de 22.813. "Poucos contornos" e "Poucas pessoas de referência": falta gente no banco |
| Reprovou: `portrait_likeness_test` | 2.536 de 14.903, "cabelo do banco" e "barba do banco". A prova espera a peça antiga de cada pessoa. Com o banco completo, trocar por `Bank.hair_of` e `Bank.beard_of` |
| Não rodei | `identity_3d_runner`, `look_studio_runner`, `studio_identity_runner`, `studio_portrait_runner`, `portrait_editorial_runner` e a bateria inteira do GitHub |

`studio_pose_runner` mudou: a prova de idade agora lê `years.x`, porque a ruga saiu de `marks.w`.

## Cuidados

- O número de cada pessoa é permanente. Gente nova entra só no fim, na ordem de `geracao/listas/ordem.json`.
- Não rode `monta_fila.py` sem ler o LEIAME: ele refaz a fila contando as pessoas do banco atual.
- Mudou o banco ou o shader? Suba `Portraits.VERSION` (116 aqui) e `HumanPortrait.VERSION` (4 aqui).
- As pessoas das fotos são adultos fictícios. Foto de atleta real nunca entra no repositório, no save nem no APK.
- A importação do Godot altera centenas de `.import`. Ficaram fora do commit.

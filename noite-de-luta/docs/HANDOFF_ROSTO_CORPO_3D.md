# Handoff: rosto, cabelo e corpo 3D a partir dos retratos

Atualizado em 28/12/2026, 10:34 (Brasília). Base: CagePulse 4.15.0, branch `claude/project-thread-2ipbhk` (PR #313).

- Pasta: `C:\Users\fraga\Projetos\trabalho\cagepulse-rostos-3d-por-foto-0416\noite-de-luta`
- Branch: `claude/cagepulse-rostos-3d-por-foto-0416`. PR #335, aberto contra `claude/project-thread-2ipbhk` (PR #313).

## O que o Calitos pediu

1. Atletas 3D parecidos com a foto, como na imagem que ele mandou: foto ao lado do boneco em frente, três quartos e perfil.
2. "A partir dos próprios retratos baixados pelo jogo ou os retratos realistas."
3. "Ficou bom, podemos partir disso e deixar AINDA melhor e mais refinado."
4. "Também consegue fazer do corpo de todos?"
5. "Olhos também tem que ajustar, e ajuste muito o cabelo do Paddy Pimblett; expressões também, proporcionalidade dos corpos, tamanho de braços, pernas, tatuagens. Ficou ótimo, vamos seguir sim!"
6. "Ajustar os corpos mais proporcionais, mais parecidos com os atletas na vida real, movimentação e estilo de luta, acessórios/calções/estilo de cada atleta com base na vida real refinadinho, tatuagens também." (28/12, 08:31)
7. Handoff sempre pronto, caso os créditos acabem.

## Estado

Entregue na 4.16.0. O detalhe está em [ROSTOS_4_16_0.md](ROSTOS_4_16_0.md).

| Parte | Estado |
| --- | --- |
| Pele, barba, cabelo, olhos e expressão pelo retrato | Prontos e vistos em imagem |
| Cabelo comprido (Pimblett) | Pronto e visto em imagem |
| Ligação dentro do jogo | Pronta, com prova em `tools/retrato_jogo_test.gd` |
| Corpo | Volume, antebraço, coxa, quadril, peito e pose corrigidos. Pescoço pela foto. Faltam ombro 1,5% mais alto e base em pé mais fechada |
| Tatuagens pela foto | Tentadas e retiradas: só chegavam retalhos |

## Como funciona

- `scripts/ui/fight2d/human_portrait.gd`: `read(imagem, pontos, mulher, slug, sem_barba)` devolve o pacote do atleta. `store(key, pacote)` e `pack(key)` guardam na memória (12 atletas). `key_of(f, w)` dá a chave. `restyle` corrige corte e barba quando a foto diz outra coisa. `offsets` tira a forma da malha do retrato realista. `crown` e `fit_crown` acertam a altura do crânio e do fio.
- `rig2d.gd` (`from_fighter`) põe `portrait_key` na ficha. `human_3d.gd` usa a forma e o crânio. `human_dress.gd` usa pele, barba e cor. `human_locks.gd` usa a cor nas mechas soltas.
- `human_head.gdshaderinc`: `hair_rim`/`rimmed` (altura do fio por ângulo) e `whole_fur` (barba toda pela foto). `human_hair.gdshader`: `hair_photo`/`dyed` (cor da foto).
- Sem pacote guardado, tudo segue o caminho antigo.

## Prancha

```sh
godot --path . --audio-driver Dummy --resolution 1640x1060 --script res://tools/retrato3d_sheet.gd -- \
  --out=saida.png --cell=200 --fotos=PASTA --nomes=alex-pereira,merab-dvalishvili
```

Sem `--nomes` usa dez atletas gerados com o retrato realista. `--antes` mostra o jogo sem a leitura.

- Godot 4.7.2: `C:\Users\fraga\Projetos\Vigiados-PC\Godot\Godot_v4.7.2-stable_win64_console.exe`.
- Fotos baixadas (2.051): `%APPDATA%\Godot\app_userdata\CagePulse MMA\fotos_reais`. Só ler. Defina `APPDATA` para uma pasta descartável antes de rodar.
- `MUNDO=arquivo` guarda o mundo sorteado: a prancha de quatro atletas sai em cerca de 20 s, e duas podem rodar juntas.
- A primeira importação pode parar no meio com código 0. Repita até existirem `relevo_male` e `pele` em `.godot/imported`.
- A importação altera centenas de `.import`. Não os inclua no commit.

## Testes

- Passam: compilação, rosto, retrato, medidas, anatomia, proporções, contato 3D a 30 e 60 Hz, passada, quedas e a prova da leitura no jogo.
- Reprovam e já reprovavam antes desta versão: `contorno-membros` (projeção da patela, números idênticos com a régua antiga) e `arcos` (subida do uppercut 2D).
- Segundo o GitHub, a 4.15.0 já reprovava também em: contato dos golpes da transmissão (3 de 480), Reality (2), 31 estilos e posturas (1) e dez anos (2 papéis). Não foram investigados.
- O resultado da bateria completa no commit final fica no PR #335.

## APK

O APK da 4.16.0 (commit `697b25cf`) saiu pela Action **APK do Noite de Luta**, mas com chave de teste nova (certificado `05757188…`): os segredos `NDL_KEYSTORE_*` não estão no GitHub. **Ele não instala por cima da versão atual, e desinstalar apaga a carreira.** Exporte a carreira, o boxe e o elenco antes, ou espere o APK com a chave certa.

- Os seis APKs conferidos na pasta Downloads deste computador, da 3.56.0 à 4.15.0, têm o certificado `353de71e…` (CN=CagePulse MMA). É essa chave que instala por cima.
- O certificado `9315de2c…`, citado no `HANDOFF.md`, é da chave de teste antiga, das versões 1.x a 3.2x. Não serve para as atuais.
- O `HANDOFF.md` diz que uma chave ficou em `noite-de-luta-chave/`, nos arquivos do projeto do Claude, com um `LEIA.md`. Essa pasta não está nos arquivos do projeto atual, e não se sabe se é a chave `353de71e…`.
- Antes de entregar, confira com `apksigner verify --print-certs`: tem de aparecer `353de71e…`.

## Próximos passos

Desenvolvimento parado nesta branch em 28/12, 13:15. O CagePulse segue na tarefa "Continuar o CagePulse do colega", que deve juntar esta branch.

Do pedido 6 ainda não há trabalho aqui em calções e acessórios, movimentação e estilo de luta. Pontos de partida: `scripts/generation/wardrobe.gd`, `scripts/generation/ufc_fightwear.gd` e `data/world/indumentaria_ufc.json` (roupa); `OWN` em `scripts/ui/fight2d/capture_layer.gd` (guarda e ritmo próprios de 33 atletas) e `data/world/repertorio_real.json` (golpes).

1. Ombro cerca de 1,5% mais alto e base em pé mais fechada na ficha e na pesagem.
2. Contraluz forte: risco claro ao lado da boca (Adesanya) e mancha na bochecha (Kevin Holland).
3. Entradas do cabelo com borda reta (Jon Jones, McGregor). Bo Nickal sai careca, mas tem cabelo raspado.
4. Tatuagens de verdade precisam de foto de corpo inteiro (`InkScan`). Da foto de busto só chegavam retalhos.
5. Medir a leitura e a memória num celular Android.

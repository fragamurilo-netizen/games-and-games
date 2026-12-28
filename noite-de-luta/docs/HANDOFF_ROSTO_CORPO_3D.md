# Handoff: rosto, cabelo e corpo 3D a partir dos retratos

Atualizado em 28/12/2026, 08:50 (Brasília). Base: CagePulse 4.15.0, branch `claude/project-thread-2ipbhk` (PR #313).

- Pasta: `C:\Users\fraga\Projetos\trabalho\cagepulse-rostos-3d-por-foto-0416\noite-de-luta`
- Branch: `claude/cagepulse-rostos-3d-por-foto-0416`. O PR, quando houver, aponta para `claude/project-thread-2ipbhk`.

## O que o Calitos pediu

1. Atletas 3D parecidos com a foto, como na imagem que ele mandou: foto ao lado do boneco em frente, três quartos e perfil.
2. "A partir dos próprios retratos baixados pelo jogo ou os retratos realistas."
3. "Ficou bom, podemos partir disso e deixar AINDA melhor e mais refinado."
4. "Também consegue fazer do corpo de todos?"
5. "Olhos também tem que ajustar, e ajuste muito o cabelo do Paddy Pimblett; expressões também, proporcionalidade dos corpos, tamanho de braços, pernas, tatuagens. Ficou ótimo, vamos seguir sim!"
6. Handoff sempre pronto, caso os créditos acabem.

## Estado

| Parte | Estado |
| --- | --- |
| Leitura do retrato (pele, barba, cor e contorno do cabelo) | Escrita e vista em imagem |
| Retrato realista dando a forma do rosto (gerados) | Escrita e vista em imagem |
| Último ajuste de barba, volume lateral e sombra na bochecha | Escrito, **ainda não visto em imagem** |
| Ligação dentro do jogo | **Falta.** Só a ferramenta de prancha chama `HumanPortrait.store`; no jogo nada muda ainda |
| Corpo | **Falta.** Só foi feito o levantamento abaixo |
| Testes do projeto, versão, APK | **Faltam** |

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
- Com o PC ocupado, só abrir e gerar o mundo leva de 30 a 70 s. Rode um processo só, com `--tudo`, que faz as duas pranchas, e dê limite de 240 s.
- A primeira importação pode parar no meio com código 0. Repita até existirem `relevo_male` e `pele` em `.godot/imported`.
- A importação altera centenas de `.import`. Não os inclua no commit.

## Próximos passos

1. Rosto e cabelo: já vistos e bons Merab, Khamzat, O'Malley, Garry e os gerados. Escritos e não vistos: sombra da bochecha (Adesanya e gerados de pele escura) e franja só para cabelo claro. Faltam: olhos, cabelo do Pimblett, expressões, e o gerado 325, que ficou careca porque `restyle` troca o corte sem olhar o corte da ficha (a troca só vale para quem cai no ombro no 3D e não no retrato).
2. Tirar os `print` que dependem da variável `RIM` em `human_portrait.gd` e `human_3d.gd`.
3. Ligar no jogo: ler o retrato em segundo plano (1 a 3 s por atleta), guardar em `user://escaneados` com versão e trocar o material quando ficar pronto. Modelo: `HumanPhoto.request`. Respeitar as edições do jogador (`portrait_keys`).
4. Corpo. Já existe: `mc`, desvio de dez medidas por foto, em `tools/modelagem/corpo_fotos.json` e `AthleteAnatomy.MEASURED`; `HumanFit.body`, que leva a malha às medidas; `InkScan`, que acha tatuagens em foto de corpo inteiro; `BodyScan`, que abre a pele do corpo, mas só para o desenho 2D. As fotos baixadas são de busto, 512 x 512. 1.704 dos 2.150 atletas de `atletas_reais.json` têm físico lido em foto, 768 têm `mc` e 1.706 têm tatuagens do catálogo. Ideia em curso: medir o pescoço na foto contra o rosto e ajustar a malha; levar a tinta do busto da foto para peito, ombros e braços num mapa de frente do molde.
5. Rodar os testes de `docs/RETRATOS_4_15_0.md`, `docs/ATLETAS_4_3_0.md` e `tools/check_scripts.gd`; subir a versão; gerar o APK.

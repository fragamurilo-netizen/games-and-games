# CagePulse MMA 4.16.0 — cabeça 3D feita a partir do retrato

## Onde conferir

Abra a ficha 3D, a pesagem ou a encarada de um atleta com foto baixada (**Fotos online**) ou de um atleta gerado no modo de retrato Realista. Na primeira vez o boneco aparece como antes e se refaz sozinho quando a leitura termina, em cerca de 2 segundos no PC. Depois disso ele já abre pronto. Na luta, entra o retrato que já tiver sido lido: a pesagem e a encarada adiantam a leitura.

## O que mudou no boneco

- **Cabelo comprido.** As mechas saem do alto, correm rentes ao crânio do próprio atleta e só se soltam abaixo da parte mais larga. A risca fica onde a franja sobe mais na foto. A espessura vem do contorno do cabelo, o comprimento vem da queda ao lado do rosto e a cor vem ponto a ponto.
- **Mullet.** A foto de frente quase não mostra a nuca, então ela não desfaz o corte da ficha. As mechas saem só de trás, de orelha a orelha.
- **Barba.** Bigode e cavanhaque da ficha limitam onde a foto pode pôr pelo (Diego Lopes fica só com o bigode). Na maçã do rosto só conta como pelo o que é mais neutro que a pele. O bigode começa abaixo do nariz.
- **Pele.** O reflexo cinza do estúdio volta para o tom do atleta, e o couro, as orelhas e o corpo seguem a pele da borda do mapa.
- **Olhos e expressão.** A cor da íris vem da foto. Em repouso, o olho, a testa e o canto da boca guardam um pouco do jeito da foto e cedem quando a luta pede outra expressão.
- **Pescoço.** Vai na direção da largura medida na foto, com limite.

## Proporções do corpo

A pessoa que pediu a versão apontou pernas, braços e corpos desproporcionais. Medido na malha, contra ANSUR II (circunferências), Drillis e Winter (comprimentos) e Dempster (peso por segmento):

| Defeito | Causa | Correção |
| --- | --- | --- |
| 10% de volume a mais, peito fundo demais | `HumanFit` convertia centímetros com o boneco 3% mais baixo que a ficha | A escala sai da sola ao alto da cabeça (`HumanFit._tall`) |
| Braço e coxa 13% a 16% grossos e quadril 5 cm largo nos atletas reais | As fotos mediram calção, luva e fita junto | `AthleteAnatomy.BARE` desconta isso |
| Antebraço 3 cm comprido | Só 0,44 cabeça reservada para a mão | 0,55 em `AthleteAnatomy.measure` |
| Coxa longa e canela curta em alguns | Divisão da perna com faixa larga | Faixa mais estreita |
| Braços abertos na ficha e na pesagem | Folga calculada para o quadril antigo | `athlete_studio_3d._stand` |

A régua é a mesma para ficha, pesagem, luta 3D e boneco 2D. Os testes que pesam a malha passaram a usar a altura do atleta, com a mesma tolerância de antes.

Ainda dá para melhorar: o ombro fica cerca de 1,5% da altura mais baixo que o de uma pessoa, a base em pé é aberta e o pescoço mede menos que a tabela na malha.

## Como funciona no jogo

`HumanPortrait.ensure(f, w, then)` devolve `true` se a leitura está na memória ou em `user://escaneados/<chave>~retrato<VERSION>.bin`. Senão entra numa fila, uma leitura por vez em segundo plano, e chama `then` no fim. Só o desenho do retrato realista usa a linha principal. `Rig2D.from_fighter` usa a leitura quando ela existe e segue o caminho antigo quando não.

Não usam a leitura: atleta real sem foto no aparelho ou com o rosto editado pelo jogador, reprise com visual antigo, boxe e o modo de retrato 2D. Atleta gerado que muda de visual ganha outra leitura. Trocar a foto refaz o arquivo. Mudou a leitura no código: suba `HumanPortrait.VERSION`.

Nada disso entra no save nem no APK.

## Conferir

```sh
godot --path . --audio-driver Dummy --resolution 1060x1060 --script res://tools/retrato3d_sheet.gd -- --out=saida.png --cell=260 --fotos=PASTA --nomes=paddy-pimblett,alex-pereira [--busto]
godot --path . --audio-driver Dummy --resolution 400x300 --script res://tools/retrato_jogo_test.gd -- --slug=paddy-pimblett --foto=ARQUIVO.png
```

Os dois precisam de janela ou Xvfb. A variável `MUNDO=arquivo` guarda o mundo sorteado e poupa 20 segundos por vez.

## Limites

- As fotos baixadas são de busto. Braços e pernas vêm das medidas de corpo inteiro que o jogo já tinha, corrigidas como descrito acima.
- A tinta do busto pela foto foi tentada e saiu: a foto some em degradê logo abaixo do pescoço e só chegavam retalhos. As tatuagens seguem as da ficha.
- Contraluz forte ainda deixa um risco claro ao lado da boca (Adesanya) e mancha na bochecha (Kevin Holland). Entradas no cabelo ficam com borda reta em alguns atletas (Jon Jones).
- A leitura pode demorar mais no celular. Não houve teste em aparelho Android físico.

# Rostos de foto, um por atleta (4.22.0)

Pedido do dono em 29/12/2026: trazer um banco novo de rostos, com "etnia realista", e "não pode repetir pessoas". Em 30/12 ele confirmou que o sistema continua procedural, dentro do aparelho e sem internet.

## Antes e agora

Até a 4.21 o retrato realista era montado: pele de um, olhos de outro, nariz de outro, cabelo de um quarto, sobre um corpo. Com 165 rostos no banco, as emendas e as médias deixavam os atletas com ar de família e pele de desenho.

Agora o atleta gerado recebe a foto inteira de uma pessoa fictícia: rosto, cabelo, barba, orelhas, pescoço e ombros saem da mesma foto. A malha é a mesma de antes, então ferimento, olho roxo, suor, idade, tatuagem, espelho, corpo inteiro, cinturão, imprensa em preto e branco e cabeça 3D continuam a funcionar.

## Quem fica com qual foto

- `PersonCast.wish` lê a ficha e `PersonCast.cost` compara com cada pessoa livre do mesmo sexo: origem, país, tom de pele, corte e cor do cabelo, barba, idade e peso. Origem pesa mais que tudo.
- `PortraitCast` guarda a reserva da carreira. Quem luta escolhe antes de quem já parou. Uma pessoa serve a um atleta só. A escolha vai no save, em `look.gente`.
- Quando uma origem fica sem ninguém livre, entra uma pessoa nova: cabeça, cabelo e corpo de uma, olhos, nariz e, se a barba deixa, boca de outra da mesma origem. O par também não se repete.
- O corte, a barba e a cor da ficha passam a ser os da foto (`PersonCast.dress`), para o boneco 2D e 3D combinar com o retrato.
- Saves antigos ganham as fotos na primeira abertura (`PortraitCast.index_of`), sem mexer em atleta real nem em rosto editado pelo jogador.

## Banco

- **1.554 pessoas**: 1.201 homens e 353 mulheres, de 86 países e das 22 origens do jogo.
- 51 MB no APK: `gente.json` (ficha), `gente_formas.bin` (malha de 702 pontos) e `gente_0.bin`/`gente_1.bin` (fotos de 640 px).
- Saiu de 1.687 fotos geradas. Ficaram fora as de dentes à mostra, capuz ou toalha, enquadramento torto, rosto novo demais, origem que não convencia e 19 parecidas demais com outra do banco (semelhança de 0,68 ou mais no SFace).
- Toda foto foi olhada uma a uma antes de entrar.

Todas as pessoas são fictícias e adultas, geradas para o jogo. Como refazer ou aumentar: `tools/retratos_hd/LEIAME.md`. Origem das ferramentas: `assets/portrait/studio/FONTES.md`.

## Provas

`tools/pessoas_probe.gd`, com o banco completo:

| Mundo | Atletas gerados | Mesma origem | Mesmo país | Rostos de duas pessoas |
|---|---|---|---|---|
| Carreira nova de 2027 | 1.277 | 100% | 70% | 11 |
| Save antigo, na primeira abertura (2 s a mais) | 1.277 | 100% | 72% | 11 |
| A mesma carreira com mais 1.000 estreantes | 2.277 | 98,6% (o resto é origem vizinha) | 61% | 755 |

Nenhuma pessoa e nenhum par se repete em nenhum dos três. O corpo do retrato sai com o tom medido na foto (diferença média de 0,065).

O CI roda essa prova no trabalho `verificar`, junto das de proporção, estúdio, ateliê, tatuagem, corpo e cabeça 3D.

## Limites

- Quem recebe os traços de duas pessoas divide cabelo e ombros com outro atleta. O rosto é outro, mas a silhueta lembra.
- A foto não envelhece de verdade: rugas e grisalho entram por cima com a idade.
- Atleta real sem foto baixada continua com o retrato medido da 4.15.
- Nada foi testado em celular de verdade.

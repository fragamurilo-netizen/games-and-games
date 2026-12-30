# CagePulse MMA 4.17.0 — Rosto, corpo e estilo de cada atleta

Base `cd862c16` da 4.16.0.

## Rosto (`human_portrait.gd`, `human_head.gdshaderinc`, `human_hair.gdshader`)

- Barba: a sombra do queixo no pescoço não vira pelo, e a bochecha só conta como barba quando perde a cor da pele. Sumiram as pontas escuras sob a mandíbula.
- Contraluz: o cinza e o lilás do estúdio na maçã, na mandíbula e na têmpora voltam para o tom do atleta. O azul no cabelo raspado também.
- Linha do cabelo: a foto manda no meio da testa. Passada a quina, quem desenha a têmpora é o corte, encostado na altura lida (`brow_line`).
- Pele escura: a sombra da têmpora deixou de contar como raiz (`_unshade`).
- Cabelo descolorido, ruivo e na máquina: Charles Oliveira ficou loiro claro e Bo Nickal deixou de sair careca.
- A leitura mudou: `HumanPortrait.VERSION` é 2, e o aparelho refaz os arquivos sozinho.

## Corpo

- `AthleteAnatomy.measure` usa o alcance de perna oficial (`perna` em `perfis_ufc.json`, 633 atletas) para a altura do quadril. O tronco fica com o resto. A foto ainda pesa 38%.
- A envergadura oficial já resolvia os braços e continua igual.
- Ombro em pé subiu de 0,803 para 0,817 da altura, e os pés ficaram mais juntos (de 0,194 para 0,156), média de 24 atletas na pose da ficha.

## Estilo (`real_style.gd`)

- 37 atletas com entrada, ritual, encarada, comemoração ou voz conhecidos das transmissões. O que falta segue o sorteio próprio, e atleta gerado não muda.
- Oito guardas próprias novas em `CaptureLayer.OWN`, ajustadas no olho, sem captura de cada um.
- `WalkHat3D`: papakha para Makhachev, Khabib, Umar, Usman e Merab, e tymaq para Rakhmonov. Só na caminhada em 3D.
- Calção de Jon Jones entrou na lista (preto e branco, escolha minha).

## Testes

- `estilo_real_test` é novo e entrou na Action.
- 29 de 30 sondas de corpo, contato, rosto, entrada e passada passaram. `contorno-membros` reprova como na 4.16.0 (projeção da patela em F57 e M120).
- `retrato_jogo_test` passou com a foto de Alex Pereira.

## Limites

- Tatuagens não foram conferidas uma a uma: faltam fotos de corpo inteiro.
- O cabelo de Weili Zhang segue cacheado e o de Merab, alto demais.
- Sem teste em aparelho físico.

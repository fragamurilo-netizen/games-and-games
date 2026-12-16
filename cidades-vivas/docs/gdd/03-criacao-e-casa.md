# 3. Criação de personagem, objetos e casa

Régua: o detalhamento dos simuladores de vida modernos. Tudo procedural (regra do
`AGENTS.md`), com parâmetros finos o bastante para ninguém sair igual.

## 3.1 Criador de personagem

**Corpo** (deslizadores contínuos, simétricos ou não)
- Altura, peso, gordura localizada (barriga, quadril, coxa, braço, rosto), músculo por grupo,
  largura de ombro, cintura, quadril, tamanho do busto e glúteos, comprimento de perna e
  braço, postura (curvada, reta), mãos e pés.
- Pele: tom contínuo (escala ampla, realista para o Brasil), subtom, sardas, manchas,
  vitiligo, estrias, celulite, poros, oleosidade, bronzeado com marca de biquíni/regata,
  pelos corporais por região.
- Marcas: cicatrizes (posição e tamanho), tatuagens (catálogo + editor de camadas com
  posição/escala/rotação em qualquer parte do corpo), piercings, queimaduras, prótese.

**Rosto** (~70 controles)
- Crânio, testa, têmporas, maçãs, mandíbula, queixo, nariz (ponte, ponta, narinas), olhos
  (formato, distância, inclinação, pálpebra), sobrancelha, boca (lábios, cantos, arco),
  orelhas, rugas, olheiras, covinhas, dentes (aparelho, falha, dente de ouro).
- Olhos: íris com padrão procedural, heterocromia, lente.
- Maquiagem em camadas (base, blush, sombra, delineado, batom, glitter).

**Cabelo**: comprimento, volume, textura (liso, ondulado, cacheado 3A–4C, crespo), corte
(degradê, nevou, black power, tranças, dreads, raspado, careca), cor e mechas, barba e
bigode por região, crescimento real com o tempo (barba por fazer depois de 2 dias).

**Voz**: timbre, altura, sotaque (carioca, paulistano, nordestino, gaúcho, nortista,
mineiro, caipira), velocidade, e risada.

**Personalidade**: escolha de traços, sonho de vida e passado (de onde veio, profissão
inicial, família viva ou morta) que mudam o começo do jogo.

## 3.2 Roupa

- Sistema de **camadas** (íntima, base, meio, casaco, acessório) com física de tecido simples
  (saia, vestido, camisa aberta, cabelo comprido balançam).
- Peças paramétricas: comprimento, caimento, decote, gola, manga, barra, estampa procedural
  (listra, xadrez, floral, oncinha, camuflado, time), cor por parte, desgaste.
- Estado: limpa, suja, molhada, rasgada, ensanguentada. Roupa molhada gruda e escurece.
- Coleções por estilo: praia, social, esportivo, periferia, gospel, executivo, balada,
  festa de gala, lingerie, fantasia de carnaval, uniformes de profissão, roupas de facção.
- Loja de roupa de verdade: experimentar no provador, comprar, roubar, mandar costurar.

## 3.3 Objetos: tudo tem uso

Meta: **1.500 objetos** em `data/objects.json`, cada um com malha procedural, estados e
interações. Princípios:

- **Estados**: novo, sujo, quebrado, ligado/desligado, aberto/fechado, cheio/vazio.
  Geladeira tem itens dentro que acabam; pia entope; TV pega canais; chuveiro esquenta.
- **Interações por pessoa**: o mesmo sofá permite sentar, deitar, dormir, namorar, pular,
  esconder arma debaixo da almofada.
- **Uso realista**: pegar o copo, encher na torneira, beber; abrir a geladeira, tirar a
  marmita, esquentar no micro-ondas, comer à mesa, lavar o prato.
- **Itens pequenos visíveis**: celular, chave, carteira, cigarro, copo, garrafa, livro,
  controle, maquiagem, escova de dentes, documentos — todos com malha e lugar no mundo.
- **Rótulos e marcas** inventados (cerveja "Litorânea", refrigerante "Guaraná Aurora", banco
  "Banco Sol"), sem logo real.

## 3.4 Casa e construção

- Todo imóvel tem dono, valor e pode ser **comprado, alugado, invadido ou herdado**.
- **Modo construção** dentro do mundo (não tela separada): paredes, pisos, portas, janelas,
  escadas, telhado, piscina, laje, puxadinho. Usa o mesmo formato de planta de
  `data/buildings/` (o jogador "desenha" em grade de 1 m).
- **Modo decoração** com 1.500 objetos, cor e material por parte, encaixe livre e por grade.
- **Reforma do morro**: na favela, o jogador pode subir andar na casa, bater laje, alugar
  quitinete, como os moradores fazem.
- **Casa reflete vida**: louça acumula, lixo cheira, planta morre sem água, bagunça de
  criança, cama desarrumada. Visita julga a casa.
- **Segurança doméstica**: tranca, grade, câmera, alarme, cachorro, cofre. Ladrão (NPC ou
  jogador) avalia antes de entrar.

## 3.5 Veículos detalhados

- Carroceria por seções (já existe) + **interior visível** com zoom: painel, volante,
  bancos, som, lixo no chão, terço no retrovisor.
- **Dano por zona**: amassado em 12 regiões, vidro trincado e estilhaçado, farol quebrado,
  pneu furado, porta caída, capô aberto, fumaça, vazamento, incêndio.
- **Mecânica**: motor, freio, suspensão, combustível, óleo. Carro sem manutenção quebra.
- **Customização**: oficina, pintura, rebaixar, roda, som automotivo (paredão), insulfilm,
  adesivos, placa.
- Meta: **150 modelos** inventados (lista completa no cap. 17.2) (populares, sedãs, picapes, SUVs, esportivos, motos 50–1000 cc,
  bicicletas, ônibus, caminhões, vans, kombis, tratores, barcos, lanchas, jet ski, aviões de
  pequeno porte, helicópteros).

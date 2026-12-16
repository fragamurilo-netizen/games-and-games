# 14. Lugares por dentro

Catálogo dos interiores que o jogo precisa ter. Cada tipo vira plantas em
`data/buildings/` (formato atual de texto, 1 caractere = 1 m), com variações por classe
social e bairro. Meta: **~420 plantas** na versão 1.0, mais variação procedural de móveis,
cores e bagunça, para que dois apartamentos iguais nunca pareçam iguais.

## 14.1 Moradias

| Tipo | Classe | Cômodos e detalhes |
|---|---|---|
| Barraco de madeira | E | 1–2 cômodos, chão de cimento ou terra, banheiro externo, fiação aparente |
| Casa de favela | D/E | 2–4 andares que cresceram aos poucos, laje, escada externa, quitinete de aluguel em cima |
| Palafita | E | sala-cozinha, quarto, varanda sobre a água, canoa amarrada |
| Cortiço | D | quartos alugados em casarão velho, banheiro e cozinha coletivos |
| Casa térrea de bairro | C | sala, cozinha, 2 quartos, quintal com churrasqueira e varal, garagem |
| Sobrado | B/C | dois andares, suíte, área gourmet |
| Apartamento popular (COHAB) | C/D | 2 quartos pequenos, área de serviço mínima |
| Apartamento de classe média | B | 3 quartos, suíte, varanda, dependência de empregada |
| Cobertura | A | duplex, piscina, terraço, vista |
| Casa de condomínio | A | 4 suítes, piscina, home theater, casa do caseiro |
| Mansão | A+ | cap. 5.5; ala de funcionários, adega, cofre, sala de pânico |
| Chalé de serra | B/A | lareira, sótão, deck com vista |
| Casa de sítio | C | varanda grande, fogão a lenha, curral |
| Kitnet e república | C/D | estudantes e solteiros, bagunça |

Cada casa conta quem mora: fotos da família na parede, troféu do filho, imagem de santo,
bandeira do time, remédios do idoso, brinquedos, garrafas vazias, contas atrasadas na mesa.

## 14.2 Comércio

Padaria, mercadinho, supermercado, açougue, peixaria, hortifrúti, farmácia, loja de roupa,
sapataria, loja de celular, assistência técnica, ótica, joalheria, papelaria, livraria,
sebo, loja de material de construção, loja de móveis, eletrodomésticos, concessionária,
oficina, borracharia, lava-rápido, posto, loja de conveniência, lotérica, banca de jornal,
bar, boteco, restaurante a quilo, churrascaria, pizzaria, lanchonete, sorveteria,
cafeteria, restaurante fino, food truck, salão de beleza, barbearia, estúdio de tatuagem,
academia, sex shop, tabacaria, loja de armas (licença e controle), casa de câmbio,
penhor, loja de produtos religiosos, floricultura, pet shop, clínica veterinária,
lavanderia, chaveiro, costureira, shopping inteiro.

## 14.3 Serviços e Estado

Delegacia, batalhão da PM, quartel dos bombeiros, base do SAMU, posto de saúde (UBS),
UPA, hospital (pronto-socorro, centro cirúrgico, UTI, maternidade, necrotério), IML,
prefeitura, câmara, fórum, cartório, Detran, agência dos Correios, agência bancária (com
cofre e caixa-forte), escola pública e particular, creche, universidade, biblioteca,
museu, teatro, cinema, igrejas e templos, terreiro, centro espírita, cemitério e capela
mortuária, presídio, quadra, estádio, ginásio, piscina pública, rodoviária, estação de
metrô e trem, aeroporto, porto, sede de jornal e de TV, estúdio de rádio.

## 14.4 Trabalho e indústria

Escritórios (do pequeno contador à sede de banco com 30 andares), coworking, call center,
fábrica de eletrônicos, usina de etanol, metalúrgica, frigorífico, galpão de logística,
armazém do porto, estaleiro, madeireira, pedreira, garagem de ônibus, centro de
distribuição, obra em andamento (prédio em construção com andaime e operários).

## 14.5 Noite e submundo

Boate, casa de shows adultos, motel (recepção, garagem fechada, suítes temáticas),
casa de swing, clube privado, cassino clandestino, rinha (só de pessoas: luta
clandestina), boca de fumo, laboratório de drogas, desmanche, depósito de contrabando,
cativeiro, cofre de facção, escritório de agiota, banca do bicho, sede de milícia,
apartamento de "base" para operações, túnel de fuga.

## 14.6 Regra de qualidade por interior

- Toda planta tem **função**: os móveis permitem que funcionários e clientes façam as
  atividades daquele lugar (o `check` confere se cada emprego tem onde trabalhar).
- Densidade de detalhe: **1 objeto interagível a cada 2 m²** em área mobiliada.
- Cada interior tem **sons próprios** (geladeira, ventilador, rádio, chuveiro, máquina).
- Iluminação própria (lâmpada fria do mercado, luz quente do bar, neon da boate).
- Estado muda com a vida: sujo, arrumado, vandalizado, queimado, em reforma.

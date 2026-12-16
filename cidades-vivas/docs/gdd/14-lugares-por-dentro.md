# 14. Lugares por dentro

Catálogo dos interiores que o jogo precisa ter. Regra do dono: **todo interior é único,
explorável, realista e coerente com o prédio visto de fora.** O catálogo abaixo lista os
*tipos*; cada prédio do mapa ganha o seu interior próprio (seção 14.7). A lógica que faz
cada casa ter sentido (época, reformas, quem mora, estado) está no cap. 45.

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

## 14.7 Todo interior é único e bate com o lado de fora

**Único**
- Não existe interior repetido no mapa. Os ~420 tipos acima são **regras de programa**
  (que cômodos um tipo precisa, tamanhos mínimos, ligações), não plantas para copiar.
- Cada prédio tem uma **semente própria** e passa pelo gerador de interiores
  (`world/interior_gen.gd`, a criar), que monta a planta dentro da forma real do prédio:
  divide o espaço em cômodos, liga por corredores e portas, escolhe móveis, cores,
  revestimentos, estado de conservação e objetos pessoais de quem mora ou trabalha ali.
- Em prédio de apartamentos, a **estrutura** se repete andar a andar (como na vida real:
  pilares, poço do elevador, prumada de banheiro), mas **cada apartamento é diferente por
  dentro**: reforma, paredes derrubadas, piso trocado, móveis, cores e a vida da família.
- Lugares marcantes (mansão, delegacia, hospital, cassino, estádio, prédios da história)
  são **feitos à mão** em planta de texto, como hoje, e não passam pelo gerador.
- Todo interior gerado é **salvo** com a semente: volta igual na próxima visita, com o que
  mudou desde então (bagunça, dano, móveis novos).

**Coerente com o lado de fora**
- **Interior e fachada nascem juntos**: a mesma planta gera paredes de fora e de dentro,
  então não existe "prédio maior por dentro".
- **Janela de fora = janela de dentro**, no cômodo certo: banheiro com janela pequena e
  alta, sala com janela grande ou varanda, cozinha com basculante, loja com vitrine.
  Cômodo sem janela só onde faz sentido (closet, depósito, corredor).
- **Andares**: número de andares, pé-direito, escada e elevador visíveis na fachada
  conferem com os de dentro. Varanda, sacada e marquise têm acesso por dentro.
- **Classe e uso**: casa simples por fora é simples por dentro (e uma casa simples
  reformada por um traficante pode surpreender, mas o portão novo e a câmera já avisam).
  Loja de fachada luxuosa tem interior luxuoso.
- **Luz e vida**: janela acesa de fora corresponde a cômodo com luz e alguém dentro;
  cortina, ar-condicionado, grade, varal e plantas na varanda vêm do interior real.
- **Teste automático** (`check`): confere que toda janela dá para um cômodo, toda porta de
  fora leva a um espaço, nenhum cômodo fica sem acesso, nenhuma escada termina no nada, e
  a área de dentro bate com a de fora.

**Explorável**
- Tudo se abre: armários, gavetas, geladeira, guarda-roupa, cofre, porão, sótão, forro,
  casa de máquinas, telhado, poço de elevador, garagem subterrânea.
- Cada interior guarda algo que conta uma história: cartas, fotos, contas, diário,
  computador, remédios, esconderijo de dinheiro ou arma, segredo do morador.

## 14.8 Tudo que existe na vida real, distribuído de forma natural

Regra do dono: **tudo que existe na vida real precisa existir no jogo, de forma natural.**
O gerador de território (cap. 1.9) coloca comércio e serviço pela **demanda real** de
quem mora e passa por perto, e a economia (cap. 2.10) faz abrir e fechar com o tempo.

Referências de cobertura (ajustadas por classe do bairro e pelo fluxo):

| Serviço | Proporção de partida | Onde aparece |
|---|---|---|
| Posto de combustível com conveniência | 1 a cada ~1.500 moradores + saídas de cidade e rodovia a cada ~8 km | avenidas, esquinas grandes, rodovias |
| Padaria | 1 a cada ~600 moradores | todo bairro residencial |
| Mercadinho ou minimercado | 1 a cada ~400 moradores | todo bairro; mais na favela |
| Supermercado | 1 a cada ~3.000 moradores | avenidas com estacionamento |
| Farmácia | 1 a cada ~1.200 moradores | esquinas e avenidas |
| Bar e boteco | 1 a cada ~250 moradores | toda parte; mais em bairro D/E |
| Salão e barbearia | 1 a cada ~500 moradores | toda parte |
| Igreja ou templo | 1 a cada ~700 moradores | toda parte; muitas pequenas na periferia |
| Escola | pelo número de crianças do bairro | entrequadras e bairros |
| Posto de saúde | 1 a cada ~3.000 moradores | bairros |
| Lotérica, banca, chaveiro, borracharia, oficina, lava-rápido, pet shop, açougue, hortifrúti, papelaria, assistência de celular | pela demanda | como na vida real, em ruas de passagem |

- **Postos de combustível** completos: bombas com frentista, calibrador, troca de óleo,
  lava-rápido, loja de conveniência 24 h (com pão de queijo, cerveja gelada e caixa que
  já foi assaltado), estacionamento de caminhões nos de rodovia, banheiro, borracharia ao
  lado. Preço muda por cidade e por crise.
- **Conveniências e mercados** funcionam de verdade: estoque nas prateleiras que acaba e
  é reposto pelo repositor, caixa com fila, preço na etiqueta, promoção, vencido, câmera,
  segurança, entrega de fornecedor no fundo.
- **Nada de lugar decorativo**: se existe na fachada, existe por dentro, tem dono,
  funcionários, horário, clientes e caixa (cap. 14.7 e 21.11).
- **Checagem**: o `check` mede, por bairro, a distância a pé até padaria, mercado,
  farmácia, ponto de ônibus e escola, e acusa "deserto de serviço" que não seja
  intencional (ex.: um condomínio isolado pode ser intencional; registrado no bairro).

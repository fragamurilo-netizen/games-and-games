# 18. Inventário funcional e sistema de drogas

## 18.1 Inventário funcional

O inventário é físico: tudo que o personagem carrega existe no corpo e no mundo.

**Onde se carrega**

| Lugar | Capacidade | Observação |
|---|---|---|
| Mãos | 2 objetos | o que está na mão aparece; mão ocupada não abre porta nem atira |
| Bolsos da calça | pequenos (celular, chave, carteira, maço) | conforme a roupa: bermuda tem 2, calça cargo tem 6, legging tem 0 |
| Bolsos do casaco | médios | só se estiver de casaco |
| Cintura / coldre | 1 arma curta | aparece com camiseta justa |
| Bolsa ou mochila | volume e peso reais | pode ser roubada, revistada, esquecida |
| Porta-malas e porta-luvas | volume do veículo | polícia revista em blitz |
| Casa | ilimitado nos móveis | geladeira, armário, cofre, esconderijo no forro |

- **Peso** reduz velocidade e fôlego; **volume** limita o que cabe; itens grandes (TV,
  botijão, corpo) são carregados nos braços ou no ombro, com animação própria.
- **Itens têm estado**: celular com bateria e tela que trinca, comida que estraga, roupa
  que molha, arma que suja, dinheiro em espécie que molha e rasga.
- **Dinheiro**: notas na carteira (roubáveis), cartão (pode ser bloqueado), PIX no
  celular. Dinheiro sujo em maço chama atenção em revista.
- **Revista**: polícia e segurança podem revistar; item ilegal visível ou encontrado gera
  crime. Esconder em lugar inteligente (meia, fundo falso, painel do carro) reduz a chance.
- **Interface**: grade por recipiente com o formato real dos itens, arrastar entre mãos,
  bolsos e bolsa; atalhos rápidos para arma, celular e item de cura.
- **Itens no mundo**: o que se larga fica no chão e pode ser pego por qualquer NPC;
  catadores recolhem latinha e papelão; alguém pode achar sua arma descartada.
- Meta: **~900 itens** em `items.json`, cada um com malha, peso, volume, preço, uso.

## 18.2 Sistema de drogas

Tratado com o mesmo peso realista do resto: prazer, negócio, violência, doença e morte.
As substâncias do jogo são **inventadas** (nomes e efeitos próprios, inspirados em
categorias gerais), sem receita, sem dosagem real e sem instrução de produção do mundo
real. Produção no jogo é um minijogo abstrato.

**Categorias de substâncias do jogo**

| Categoria | Efeito no jogo | Risco |
|---|---|---|
| Álcool (legal) | desinibe, euforia, depois sono e enjoo; direção pior | ressaca, coma alcoólico, cirrose a longo prazo |
| Tabaco (legal) | acalma levemente | fôlego menor, doença a longo prazo |
| Erva (fictícia) | relaxa, fome, riso, percepção mais lenta | paranoia leve, preguiça |
| Estimulante em pó (fictício) | energia, confiança, agressividade | coração, paranoia, dependência forte |
| Pedra (fictícia) | euforia curta e intensa | dependência devastadora, ruína social |
| Sintéticos de festa (fictícios) | dança, afeto, cores intensas | desidratação, queda de humor no dia seguinte |
| Remédios desviados | calma, sono, alívio da dor | overdose, dependência |

**Efeitos no corpo e na tela**: cada uma muda animação (andar, fala, pupilas), percepção
(cores, distorção, som abafado ou alto), habilidades (mira, direção, luta, sedução), humor
e necessidades. Efeitos somam com mistura, e a mistura pode matar.

**Dependência**: tolerância, abstinência (tremor, irritação, suor, insônia, desejo
intenso), recaída. Tratamento: CAPS, clínica, grupo de apoio, igreja, família. Dependentes
na simulação vendem coisas de casa, roubam a família, perdem emprego, vão para a rua.

**Economia do tráfico** (ligada às facções, cap. 4.10)
- Cadeia: produção (laboratório escondido, plantação na mata) → transporte (barco no rio,
  avião na pista clandestina, caminhão com fundo falso) → atacado → boca → usuário.
- **Boca de fumo** como negócio jogável: gerente, vapores, olheiros, preços, qualidade,
  segurança, propina, guerra com a boca rival, operação policial.
- Preço muda com oferta, apreensões e guerras. Apreensão grande vira notícia.
- O jogador pode ser usuário, vendedor, dono de boca, chefe do atacado, ou policial que
  combate (ou que cobra "arrego").

**Consequências sociais**: overdose na festa leva à ambulância e à polícia; bairro com
boca tem mais violência e menos comércio; família de dependente sofre; cracolândia do
centro (cap. 1.4, "Boca do Centro") tratada com humanidade, com assistentes sociais,
ONGs e operações policiais.

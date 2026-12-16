# 4. Crime, violência e "entrar em tudo"

Régua: violência crua, pesada e física, num mundo em que cada ato tem consequência sistêmica.
O jogo não pune o jogador por escolher o crime; ele faz o mundo reagir.

## 4.1 Entrar em tudo

- **100% dos prédios entráveis** (pilar 3). Sem porta falsa.
- Formas de entrar: porta aberta no horário, campainha (morador decide se abre), chave
  (comprada, roubada, copiada no chaveiro), arrombar (pé de cabra, chute, ombro), gazua
  (minijogo), janela, varanda, telhado, garagem, porta dos fundos, duto, se passar por
  entregador/técnico/policial, subornar o porteiro, seduzir o morador (cap. 5).
- Áreas restritas (já existe a `unidade` "restrito") com níveis: funcionário, gerente, cofre,
  sala segura. Uniforme e crachá certos deixam passar.
- **Dentro**, tudo funciona: gavetas com itens reais (`loot.json`), cofre com senha (achada
  num papel, tirada de alguém, ou arrombada com tempo e barulho), computador com e-mails e
  senhas, câmera de segurança com gravação que pode ser apagada.
- Invasão de casa com gente dentro: morador acorda pelo barulho, se esconde, liga para a
  polícia, pega uma arma, ou enfrenta.

## 4.2 Combate

**Movimento de combate**: corpo reage a cada impacto (cambaleia, gira, cai, se apoia na
parede), com ragdoll ativo misturado à animação (cap. 7). Ninguém "absorve" tiro parado.

**Corpo a corpo**: soco, chute, cotovelada, joelhada, agarrar, empurrar, derrubar,
estrangular, bater com objeto (garrafa, cadeira, taco, pé de cabra, extintor, tijolo), faca
e facão. Golpes por direção e força, defesa, esquiva, contra-ataque; cansaço e dor reduzem
a força. Bêbado briga mal.

**Armas de fogo** (modelos inventados, inspirados em categorias reais): revólver, pistola,
espingarda, submetralhadora, fuzil, arma de caça, arma artesanal. Recuo real, mira por
cursor na visão isométrica com linha de visada, cobertura automática atrás de muro, carro
e pilastra, tiro cego, recarga com animação completa, munição que acaba, arma que trava.

**Arremessáveis e explosivos**: pedra, garrafa, coquetel incendiário, rojão, granada
(restrita a facções e polícia de elite), botijão de gás atingido por tiro.

**Veículos como arma**: atropelar, jogar o carro contra outro, tiroteio de dentro do carro,
perseguição com batidas, PIT da polícia.

## 4.3 Dano no corpo

- **14 regiões**: cabeça, pescoço, peito, abdômen, costas, pelve, ombros, braços, mãos,
  coxas, pernas, pés.
- **6 tipos de ferimento**: hematoma, corte, perfuração, fratura, queimadura, trauma de
  cabeça. Cada um tem sangramento, dor e efeito: perna ferida manca, braço ferido erra a
  mira, cabeça ferida desmaia, pulmão perfurado perde fôlego.
- **Sangue**: respingo por calibre e ângulo, poça que cresce, rastro de quem foge ferido,
  roupa manchada, marcas que ficam na parede e no chão até alguém limpar.
- **Sangue que respinga de verdade**: cada impacto lança partículas com velocidade e
  direção do tiro ou golpe; onde batem viram **decalques persistentes** na parede, no chão,
  no teto, no carro, na roupa de quem está perto e na câmera de segurança. Escorre em
  parede vertical, empoça em piso, é pisado e espalhado em pegadas, seca e escurece com as
  horas. Só some quando alguém limpa (faxineira, perícia, o próprio jogador com balde e
  água sanitária) ou com chuva forte na rua.
- **Desmembramento**: o corpo é dividido em 11 partes destacáveis (cabeça, braços em 2
  segmentos, mãos, pernas em 2 segmentos, pés). Separação acontece por dano acumulado no
  ponto: alto calibre de perto, espingarda, explosão, facão, atropelamento em alta
  velocidade, hélice de barco, trem. A malha é cortada com tampa interna e o membro vira
  objeto físico. Ferido com membro perdido entra em choque e sangra até ser socorrido.
- **Gore com controle**: opção "Violência" no menu — *Contida* (pouco sangue, sem
  desmembramento), *Realista* e *Brutal* (padrão do dono: tudo ligado, golpes finais
  contextuais). Gore só existe em adultos.
- **Morte não é instantânea**: ferido grave cai, rasteja, pede ajuda, pode ser socorrido.
  Ambulância leva ao hospital (cirurgia, internação, sequelas). Morto vai para o IML.
- **Jogador também se fere**: mancar, desmaiar, ir ao hospital, ficar com cicatriz.

## 4.4 Reação das pessoas à violência

- **Pânico em ondas**: quem vê foge, se joga no chão, se esconde atrás do carro, entra na
  loja e baixa a porta; quem só ouve fica alerta e olha. Multidão corre de verdade, com
  empurrão e queda.
- **Heroísmo e oportunismo**: o corajoso enfrenta, o policial de folga saca a arma, o
  segurança reage, o malandro furta na confusão, o fofoqueiro filma.
- **Trauma**: quem presencia ganha medo duradouro; evita o lugar, tem pesadelo, muda de
  bairro. Família do morto entra em luto e pode buscar vingança.

## 4.5 Crianças, adolescentes e proteção

Decisão do dono (dez/2026): **criança é intocável; adolescente entra em briga, mas sem morte.**

- **Crianças (até 12 anos) não podem ser mortas nem atacadas**, por ninguém: jogador, NPC,
  polícia ou facção. Não recebem dano de nenhuma fonte, a mira não trava nelas, golpes
  passam direto, veículos desviam e freiam (atropelamento bloqueado), explosões e fogo as
  afastam.
- **Adolescentes (13 a 17 anos): briga sem morte.** Podem brigar entre si e com adultos,
  levar e dar soco, chute, empurrão e agarrão, ser assaltados e revidar. Ficam com roxo,
  nariz sangrando e dor, mas **nunca morrem**: quando a vida chegaria a zero, caem
  **nocauteados** e acordam depois (ou são levados ao posto de saúde). Armas de fogo,
  facas, explosões, fogo e atropelamento **não os atingem** (a bala passa, a mira não trava,
  o carro freia), e não há ferimento grave, sangue persistente nem desmembramento neles.
- O mesmo `ActionGate` (cap. 7.5) que bloqueia conteúdo sexual aplica estas regras.
- Quando um tiroteio começa, crianças e adolescentes são levados por adultos ou correm
  para dentro de casa e somem da área de combate.
- Escolas e creches são áreas sem armas: o jogador não saca arma dentro delas.

## 4.6 Emergências realistas

**Ambulância (SAMU)**: ligação ao 192 por testemunha ou pelo jogador → central despacha a
unidade mais próxima livre → ambulância vem pelo trânsito com sirene (carros abrem passagem,
ou não) → socorristas descem, avaliam, estancam, imobilizam, põem na maca, levam ao
hospital → pronto-socorro com triagem, cirurgia, UTI, alta ou óbito. Em tiroteio ativo,
esperam a polícia liberar. Ambulância e hospital têm capacidade: catástrofe lota tudo.

**Polícia**: ligação ao 190 → viatura mais próxima, reforço por gravidade, cerco, helicóptero,
tropa de elite. Isola a área com fita, perícia fotografa, recolhe cápsulas e mede sangue,
rabecão leva o corpo ao IML. Interroga testemunhas no local.

**Bombeiros**: ligação ao 193 → caminhão com escada e tanque, mangueira ligada ao hidrante,
resgate em altura, desencarceramento em acidente, combate a incêndio cômodo a cômodo,
rescaldo. Defesa Civil em enchente e deslizamento.

## 4.7 Fogo e destruição

**Fogo que se alastra**: simulação em grade de 0,5 m por cômodo e por lote. Cada material
(`surfaces.json` ganha `inflamabilidade`, `ponto_ignicao`, `combustivel`) queima diferente:
cortina e sofá pegam rápido, madeira sustenta, concreto não queima mas esquenta. Fogo sobe
por escada e forro, passa por porta aberta, é contido por porta fechada, vira fumaça que
enche o cômodo de cima para baixo (sufoca quem fica), estoura vidro, alcança a casa vizinha
em favela de madeira e mata seca no campo. Vento espalha queimada no cerrado. Chuva e
bombeiros apagam. O que queima fica **carbonizado** (material troca para versão queimada).

**Lugares destrutíveis de verdade**
- Paredes internas de alvenaria leve, drywall e madeira quebram com explosão, veículo ou
  marreta; ficam buracos com tijolo exposto e entulho físico.
- Móveis quebram em pedaços; vidros estilhaçam; portas saem da dobradiça; teto de gesso cai.
- Estruturas pequenas **desabam**: barraco, quiosque, banca, palafita, galpão de madeira,
  ponte de madeira, laje mal feita (quando sobrecarregada ou queimada).
- Prédios grandes não caem inteiros (escopo e desempenho), mas perdem fachada, janelas,
  andares queimados e ficam interditados pela Defesa Civil até a reforma (obra acontece
  com operários reais durante dias de jogo).
- Detalhe completo do que quebra, desabamentos e limites no cap. 47.
- Todo dano tem **reparo pela cidade**: vidraceiro, pedreiro, pintor, seguradora. O mundo
  se recupera aos poucos e lembra (placa "em reforma", memória dos moradores).

## 4.8 Crimes e o sistema de estrelas

Hoje: `crimes.json` com 10 crimes, testemunhas e estrelas. Expansão:

- **Meta de 45 crimes**: furto, furto de celular, saidinha de banco, golpe do falso
  funcionário, estelionato, invasão, roubo de carga, sequestro-relâmpago, tráfico, jogo do
  bicho, extorsão, corrupção, receptação, desmanche, racha, embriaguez ao volante,
  vandalismo, pichação, lesão corporal, homicídio, chacina, ataque a policial, fuga…
- **Estrelas por sistema**, não por nível fixo: polícia sabe *quem* (descrição, nome,
  placa) e *onde*. Trocar de roupa e carro quebra a descrição; se souberem o nome, vão na
  sua casa.

## 4.9 Polícia e investigação

- **Polícias**: Militar (rua, viatura, moto), Civil (investigação, delegacia), Rodoviária
  (estradas), tropa de elite (operações), Federal (tráfico entre cidades, capital), Guarda
  Municipal (camelô, praça).
- **Investigação**: crime sem flagrante gera um caso. O delegado junta **provas**:
  testemunhos (com memória imperfeita, cap. 2.6), câmeras, digitais, DNA (sangue no
  local), cápsulas, pegadas, marcas de pneu, celular. Com prova suficiente, mandado de
  prisão. O jogador pode destruir provas, ameaçar testemunhas, subornar o delegado.
- **Justiça**: preso vai para a delegacia, audiência de custódia, advogado (pago ou
  defensor), julgamento, fiança, condenação, **presídio** jogável (rotina, rebeliões,
  facções dentro, fuga, visita íntima regulada por regra de adultos).
- **Corrupção**: policial que aceita propina, milícia formada por ex-policiais, delegado
  que trabalha para o bicho.

## 4.10 Facções e mundo do crime

As três facções do tráfico, o mapa de territórios, as guerras e os bandidos sem facção
estão no cap. 48.

| Grupo | Onde | Negócio | Estilo |
|---|---|---|---|
| **Comando da Maré** | Porto Aurora (morro e porto) | tráfico, contrabando no porto | jovem, funk, motos |
| **Sindicato do Asfalto** | Nova Paulânia, presídios | tráfico, roubo de carga, controle de presídio | organizado, disciplina rígida |
| **Liga da Serra** | Serra Azul | cassino ilegal, lavagem | elegante, famílias tradicionais |
| **Os Barqueiros** | Ribeira do Norte | rota fluvial, madeira, garimpo | rural, barcos rápidos |
| **Escritório do Lago** | Planalto Central | corrupção, licitação, lobby | terno, gabinete, nunca sujam a mão |
| **Milícia Bom Pastor** | bairros de Nova Paulânia e Planalto | "taxa de segurança", gás, TV a cabo, transporte | ex-policiais, culto à ordem |
| **Bicheiros do Centro** | Centro Velho e Centro Histórico | jogo do bicho, samba, imóveis | tradição, mecenas da escola de samba |

- Cada facção tem hierarquia de NPCs reais (chefe, gerentes, soldados, olheiros),
  território no mapa, renda, inimizades e alianças. **Guerras** entre facções acontecem
  sozinhas e mudam o mapa.
- O jogador pode subir dentro de uma facção, fundar a própria, ou derrubar todas.
- **Negócios ilegais** jogáveis: boca, desmanche, receptação, cassino, agiotagem,
  falsificação de documentos, contrabando por barco e avião.

## 4.11 Assaltos planejados

Bancos, joalherias, transportadora de valores, mansões, cassinos, cofres de políticos.
Fases: **observar** (horários de guardas, câmeras, rotina do gerente — os NPCs são
simulados, então a rotina é real), **preparar** (equipe de NPCs recrutados com habilidades,
veículos, disfarces, ferramentas), **executar** (tudo sistêmico: o plano pode dar errado de
mil jeitos), **fugir e lavar** o dinheiro.

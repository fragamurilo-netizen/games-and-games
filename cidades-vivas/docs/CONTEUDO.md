# Como criar conteúdo

Tudo é JSON em `data/`. Depois de mexer, rode `godot --headless --path . -- --tool=check`.

## Prédio novo (`data/buildings/ID.json`)

```json
{
 "id": "farmacia", "nome": "Farmácia", "tipo": "comercio", "horario": [8, 22],
 "andares": [[
  "####VV##P###",
  "#aaaaaaaaaa#",
  "#a1a2a3aaaa#",
  "#####D######",
  "#bb4bbb#ccc#",
  "############"
 ]],
 "comodos": {"a": {"tipo": "loja"}, "b": {"tipo": "estoque", "unidade": "restrito"}, "c": {"tipo": "banheiro"}},
 "mobilia": {"1": {"obj": "prateleira_mercado", "encostar": "N"}, "4": {"obj": "caixa_balcao", "rot": 180}},
 "empregos": [{"job": "farmaceutico", "vagas": 2}]
}
```

- Caracteres: `#` parede, `W` janela, `V` vitrine, `D` porta, `P` porta principal (letreiro),
  `M` muro, `G` portão, `X` grade, `^` vão de escada, espaço = fora do lote, minúscula =
  cômodo, qualquer outro = âncora de móvel.
- Andares: um bloco de texto por andar; `"escadas": [{"andar": 0, "de": [x, z], "dir": "N", "comp": 5}]`.
- `unidade` separa apartamentos (`"{andar}01"` vira 101, 201…) e áreas restritas.
- Coloque o prédio num lote da cidade (`"lotes"` em `data/cities/*.json`) com `pos`, `rot`,
  `nome` e `fachada`.
- Prévia: `-- --tool=preview_building --id=farmacia --fotos=fora,dentro,noite`.

## Móvel ou objeto (`data/objects.json`)

`tam` [x, z, altura], `tags` (o que é), `atividades` (o que se faz nele), `slots` (onde a
pessoa fica: `usar`, `chegar`, `rot`, `pose`, `altura`, `papel` cliente/funcionario),
`recipiente` (tabela de `loot.json`) e `partes` (receita da malha: `box`, `rbox`, `cyl`,
`sphere`, `tube`, `extrude` com materiais de `surfaces.json` ou `$cor` sorteada).

## Atividade (`data/activities.json`)

`efeitos` (quanto cada necessidade sobe por hora), `pose`, `duracao` [min, max] em minutos,
`ate` (termina quando a necessidade enche), `precisa` (só faz se a necessidade estiver abaixo),
`contexto` (casa, publico, qualquer, trabalho, escola, rua), `horario` e `bonus_horario`,
`alvo` (tag do objeto).

## Emprego (`data/jobs.json`) e traço (`data/traits.json`)

Emprego: `atividade` de trabalho, `turno` [início, fim] (pode virar a meia-noite), `dias`
(0 = domingo), `salario`, `uniforme` (estilo de `appearance.json`), `idade`.
Traço: `decai` (multiplica a queda de necessidades) e `gosta` (multiplica atividades).

## Veículo (`data/vehicles.json`)

`perfil` (hatch, sedan, suv, picape, onibus, moto, bicicleta, skate, lancha), medidas,
`cores`, `vel_max`, `acel`, `freio`, `giro`. O `VehicleBuilder` monta a carroceria.

## Cidade (`data/cities/ID.json`)

`ruas` (eixo, faixas por sentido, canteiro, calçada, semáforo, prioridade, velocidade),
`quadras`, `lotes`, `objetos` soltos, `onibus` (linhas com rota e pontos), `relevo` (morros,
praia, nível do mar), `arborizacao`, `estacionamento`, `transito` (carros, táxis, tempos de
semáforo) e `spawn_jogador`. Quadra pode ter `piso_calcada` (piso da calçada sem dono) e
`praca` (calçada de praça, com piso tátil).

## Rua e calçada (`data/rua.json` e `data/objects/rua.json`)

Regras do acabamento da rua, iguais para toda cidade: piso da calçada de cada lote sorteado
pelo `tipo` do prédio (`calcada.por_tipo`, com peso; `@verde` e `@servico:<piso>` montam
faixas), meio-fio por prioridade da rua e amarelo nas esquinas, rampas, bocas de lobo, golas,
tronco caiado, folhas no chão, capim (`mato`), sinalização pintada (`sinalizacao`: textos do
PARE, ÔNIBUS e ESCOLA, setas, lombada) e mobiliário (`mobiliario`: poste, fiação, padrão de
energia, lixeira de grade, orelhão, banca, frades, placas, caçamba). Os objetos da rua ficam em
`data/objects/rua.json` e os pisos novos em `surfaces.json` (`ladrilho_hidraulico`,
`intertravado`, `piso_tatil` com `s` 1 alerta, 2 barras em x e 3 barras em z, `granito`,
`meio_fio_pintado`, `folhas`).

Quintais (`quintais` em `rua.json`): o miolo do quarteirão é repartido entre os prédios (o
lote vai até o meio da quadra; os da rua lateral têm a vez primeiro). Lá se escolhem altura dos
muros, cores (`muros`), pisos por tipo de prédio (`pisos`, `pisos_comercio`, `pisos_publico`),
edícula (`edicula`: chance, tamanhos, paredes, caixa d'água), árvores, varal, tanque e as
coisas sorteadas do quintal (`coisas`, `coisas_comercio`, com peso). Para encher uma quadra,
ponha lotes com os modelos pequenos (`sobrado_geminado`, `casa_estreita`, `loja_sobreloja`,
`predio_pequeno`); cada lote ganha planta, interior e fachada próprios.

## Falas (`data/lines.json`)

Listas por situação (`cumprimento`, `trabalho`, `panico`, `conversa_casal`…). Basta
acrescentar frases.

## Nomes (`data/names.json`)

- `geracoes.m` / `geracoes.f`: nomes por época (`crianca` até 13 anos, `jovem` até 29, `adulto`
  até 54, `idoso` daí em diante). O morador sorteia da sua geração, com um pouco de mistura.
  `m` e `f` são a lista geral, usada se faltar a geração.
- `sobrenomes`: a família leva um ou dois (o da mãe e o do pai); `particulas` diz quais ganham
  "de"/"dos" (`Souza` → `de Souza`).
- `apelidos`: nome → lista de apelidos (`José` → Zé, Zezinho). Quem tem 62 anos ou mais às
  vezes vira "Seu"/"Dona" + nome.
- `apelidos_jeito`: apelidos pelo corpo (loiro, ruivo, alto, baixo, forte, careca, barbudo),
  por sexo. Cada um aparece no máximo duas vezes na cidade.

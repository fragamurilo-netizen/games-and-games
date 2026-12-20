# Atletas fictícios de MMA

A geração usa medidas e idades por divisão. A ficha de um atleta existente continua com a altura, envergadura, atributos e aparência que estavam salvos. Ao iniciar o Mundo real, a geração das vagas e a aplicação do elenco permanecem no caminho anterior. Depois da semana inicial, os novos prospectos fictícios nessa carreira também usam o modelo novo.

## O que mudou

Nos leves, a envergadura média de referência é **182,10 cm**, com desvio de 5,61 cm. O gerador anterior produzia média de 181,66 e desvio de 7,64. A nova amostra deu média de 181,81 e desvio de 5,62. Dois atletas da mesma altura podem ter alcances bem distintos.

- **Medidas.** Dois sorteios normais independentes dão a altura padronizada `z` e a variação individual `u`. A envergadura padronizada é `r × z + √(1 − r²) × u`. Cada divisão tem médias, desvios e correlação de Pearson próprios. O gerador limita extremos, arredonda para centímetros e respeita os limites do editor. O peso habitual continua estimado. O teto de 120% do limite é aplicado também depois do arredondamento em décimos de kg.
- **Idade.** A média de cada divisão serve de referência no nível 73. Até o nível 85, o acréscimo chega a 1,84 ano, diferença observada entre todas as participações e as disputas de título. Esses níveis são escolhas de jogo. As divisões regionais mantêm uma média mais baixa. A idade informada na criação tem precedência, e os amadores sem idade definida continuam entre 18 e 24 anos.
- **Treino.** Quatro fatores compartilhados ligam trocação, distância e leitura, quedas e controle, e técnicas no solo. Uma parte do sorteio continua exclusiva de cada fundamento. Uma das duas especialidades tem preferência pelo que as duas artes treinam, a outra é livre. O mesmo vale para as lacunas. O ajuste final preserva o nível solicitado.
- **Porte.** A massa em relação à altura, a força em relação ao nível e o treino influenciam musculatura e pescoço. Na geração nova, trocar apenas a nacionalidade, mantendo os sorteios físicos, estilo e divisão, não altera essas medidas. As escalas de aparência são controles visuais. O jogo não estima percentuais clínicos de gordura.

## Atletas do circuito expandido

Na geração nova, as quatro medidas de treino são seguidas de seis coeficientes de estrutura corporal. Eles distribuem volume entre tronco e pernas, relacionam a largura de punhos, ombros e tornozelos e variam a inserção muscular. A estatura e a envergadura da ficha continuam determinando as distâncias finais entre as articulações. As alterações manuais do Editor têm prioridade em cada região. Fichas que já existiam mantêm os valores salvos.

Os atletas gerados com tatuagem podem ter um conjunto de peças relacionadas. Oito coleções combinam motivos, faixas e escritas de um mesmo tema. A tinta é gravada no formato editável da ficha. O estúdio, a pesagem e as vistas de combate compartilham a região anatômica e o desenho. Luvas, braços, top e cinturão escondem parte do corpo conforme a pose. Não se desenham tatuagens sobre as fotos pessoais do jogador.

A experiência amadora e a idade da estreia limitam o histórico fictício. As armas preferidas do atleta influenciam tanto a descrição de vitórias simuladas anteriores quanto as decisões na luta. A escolha de golpes responde a defesas e contragolpes recentes, base aberta ou fechada e fôlego. A troca de nível pode ser preparada por golpes em pé. A escolha de desenho, repertório e composição corporal é uma decisão de simulação. As estatísticas públicas abaixo descrevem a amostra usada nas medidas.

Para repetir as verificações, rode na pasta do jogo com Godot 4.7.2.

```sh
godot --headless --script res://tools/circuit_generation_probe.gd -- --mundos
godot --headless --script res://tools/studio_identity_probe.gd
godot --headless --script res://tools/weapon_reads_probe.gd -- --n=720
godot --audio-driver Dummy --resolution 960x540 --script res://tools/design_shots.gd -- --runner=generated_cast_runner --out=/tmp/elenco
```

O último comando grava as 12 categorias, cada uma com três atletas, em quatro vistas. Para isolar o caso de comparação do meio-médio, acrescente `--div=M77`.

## Identidade do retrato

Na criação de uma carreira, `portrait_cast.gd` distribui as peças de estúdio depois da montagem dos times e do espelhamento. No decorrer da carreira o gerador consulta as combinações que já estão em uso. A reserva por pessoa tem quatro índices em `look.studio_cast`. Cada índice ocupa sete bits. Os 28 bits e o marcador de formato entram na chave do cache. O leitor conserva o formato anterior de quatro índices de seis bits e valida cada posição antes de buscar a textura. Uma coincidência de sementes recebe uma semente visual própria, preservando a que o simulador usa. Cada rascunho do Editor trabalha com uma cópia das reservas.

Para evitar sósias nas mesmas listas, o gerador prefere combinações inéditas, penaliza a repetição de contorno na categoria e no país dentro da categoria e verifica a compatibilidade da barba. Dois atletas podem compartilhar um penteado, uma mandíbula ou a textura de uma região. A forma de cada parte, a posição, a cor e as proporções variam de forma contínua. Em grupos extremos que esgotem todas as combinações compatíveis, a anatomia individual continua a distinguir quem usa os mesmos recortes. O jogo preserva edições manuais, fotos importadas e os recortes já escolhidos nas carreiras antigas.

```sh
godot --headless --script res://tools/portrait_cast_probe.gd -- --mundos
godot --audio-driver Dummy --script res://tools/design_shots.gd -- --runner=studio_identity_runner --out=/tmp/fisionomias
```

O controle com país fixo reúne 36 homens e 36 mulheres por grupo, em 22 grupos de aparência já presentes no jogo. Cada sexo fica na mesma categoria de peso. A seleção original com 36 bases deu 1.416 combinações de quatro peças em 1.584 pessoas. Com as 126 bases e as reservas houve 1.584 combinações. Em mais 400 tentativas com a mesma semente de entrada, as 400 sementes visuais e as 400 combinações também ficaram distintas. O ensaio com o mundo espelhado de semente 2027 contou 2.580 fichas com combinações próprias, de 117 países. Os testes de peças incluem a reabertura e o envelhecimento. A folha gráfica separa a variação de anatomia das diferenças de luz, pigmentação, penteado e textura. Rostos parecidos continuam possíveis.

## Referência pública

Usamos [UFCStats](http://ufcstats.com/statistics/events/completed?page=all) pelo [espelho de Greco1899](https://github.com/Greco1899/scrape_ufc_stats) nos anos completos de 2021 a 2025. A análise usa apenas as 12 divisões do jogo com identificação direta na coluna de categoria, incluindo disputas interinas. Os totais podem diferir de análises que incluem peso casado e torneios especiais. Os quatro CSVs servem para análise local. O aplicativo leva só os parâmetros agregados.

- 2.550 confrontos e 5.044 idades válidas no dia da luta. A média foi 31,03 anos, com 32,87 entre as 200 participações em disputas de título. Cada presença conta, portanto atletas mais ativos têm mais peso.
- 1.289 pares válidos de altura e envergadura, com 1.066 nomes únicos. Cada atleta conta uma vez por divisão em que competiu. A ficha atual pode ter sofrido correções após as lutas. Nomes ambíguos ou sem correspondência são excluídos. As medidas em polegadas foram convertidas com 2,54 cm por polegada e arredondadas.
- A categoria F66 teve só 19 pares e 30 idades. O jogo aproxima seus parâmetros das referências anteriores, com média de 171,95 cm de altura e 174,58 cm de envergadura. A sonda compara o resultado com as observações originais.
- Para a relação entre técnicas, 606 atletas somaram 4.099 participações com estatísticas utilizáveis. Cada um lutou pelo menos quatro vezes e acumulou ao menos 900 segundos. As taxas individuais de quedas concluídas e a fração do tempo em controle tiveram correlação de 0,790. Entre tentativas de finalização e fração de controle, o valor foi 0,379. Essas relações orientam a geração. O tempo real de controle também depende do adversário e da estratégia. O atributo do jogo de controle por cima não mede diretamente esse tempo.
- O recorte privilegia uma grande liga. A extrapolação para iniciantes, veteranos fora da elite e ligas regionais é uma hipótese de projeto. As medições abaixo são de calibração na mesma referência, sem validação externa.

## Comparação no Godot

Execute `godot --headless --path . --script res://tools/geracao_probe.gd`. Foram gerados 240 profissionais por categoria, 2.880 no total, com sementes de 270000 a 272879 em mundos independentes. A sequência de níveis é 73, 85, 73 e 58. Repetimos a medição sobre a versão anterior (`18ee20a`) com as mesmas sementes e sem as verificações que chamam o código novo. Os primeiros seis indicadores são erros absolutos médios entre cada divisão simulada e sua referência, com peso igual por divisão.

| Indicador | 2.6 | Atual |
| --- | ---: | ---: |
| Erro de altura média em cm | 0,618 | 0,236 |
| Erro do desvio da altura em cm | 0,716 | 0,205 |
| Erro de envergadura média em cm | 0,774 | 0,293 |
| Erro do desvio da envergadura em cm | 1,217 | 0,243 |
| Erro de correlação entre altura e envergadura | 0,089 | 0,039 |
| Erro de idade média no nível 73 em anos | 0,571 | 0,271 |
| Correlação entre queda e controle por cima¹ | 0,322 | 0,623 |
| Correlação entre movimentação e defesa¹ | 0,461 | 0,687 |
| Correlação entre finalização e jogo por baixo¹ | 0,519 | 0,716 |
| Musculatura no máximo do editor | 35,49% | 0,38% |
| Pesos fora da faixa após arredondar | 2 | 0 |
| Erro absoluto médio do nível gerado em pontos | 0,148 | 0,148 |

¹ Descontamos o nível solicitado de cada atributo para reduzir a influência de comparar profissionais com níveis distintos. No boxe, a média das mãos ficou 15,10 pontos acima do alvo. No wrestling, a queda ficou 11,12 pontos acima. São médias em 327 e 251 amostras respectivamente, com variação individual.

## Como repetir a medição dos CSVs

Os SHA-256 dos arquivos usados são os seguintes.

```text
26f83e0199b52aaa3c3b2ee2fc48b001c03518d5bbed4cb8b8bb3f59755f5b5e  ufc_event_details.csv
c6c09dc847d34088dfad8d764be534463b1cd25bfacdf1a7841b40a7613befba  ufc_fight_results.csv
78f88dd2fb475884c442d0135ad3d05e4d570caa47c3c2b3ba0205e00c9c7073  ufc_fight_stats.csv
d8d0a75556a86a18b236916fc67bb581385f7c72361ac3e83ade6a121c362fdc  ufc_fighter_tott.csv
```

Execute o trecho com Python 3.10 ou superior na pasta dos CSVs, com `LC_ALL=C` para ler os meses em inglês. Cada linha de divisão traz a contagem de pares e de idades, média e desvio da altura, média e desvio da envergadura, correlação das medidas e média e desvio da idade.

```python
import csv
import re
import statistics as s
from collections import Counter, defaultdict
from datetime import datetime


def rows(table):
    with open("ufc_" + table + ".csv", encoding="utf-8-sig") as src:
        for record in csv.DictReader(src):
            yield {k: " ".join(v.split()) for k, v in record.items()}


classes = ["Flyweight", "Bantamweight", "Featherweight", "Lightweight",
           "Welterweight", "Middleweight", "Light Heavyweight", "Heavyweight",
           "Women's Strawweight", "Women's Flyweight", "Women's Bantamweight", "Women's Featherweight"]
dates = {r["EVENT"]: datetime.strptime(r["DATE"], "%B %d, %Y")
         for r in rows("event_details") if r["DATE"]}
for event in ("Lopes vs. Silva", "Grasso vs. Shevchenko 2"):
    dates["UFC Fight Night: " + event] = dates["Noche UFC: " + event]
roster, rounds = defaultdict(list), defaultdict(list)
for r in rows("fighter_tott"):
    roster[r["FIGHTER"]].append(r)
for r in rows("fight_stats"):
    rounds[r["EVENT"], r["BOUT"], r["FIGHTER"]].append(r)
body, ages = defaultdict(dict), defaultdict(list)
stats, titles = defaultdict(Counter), []
fights = 0
for bout in rows("fight_results"):
    event = bout["EVENT"]
    date = dates.get(event)
    if not date or "UFC" not in event or not 2021 <= date.year <= 2025:
        continue
    div = re.sub(r"^UFC (Interim )?| (Title )?Bout$", "", bout["WEIGHTCLASS"])
    if div not in classes:
        continue
    fights += 1
    for name in bout["BOUT"].split(" vs. "):
        if len(roster[name]) != 1:
            continue
        f = roster[name][0]
        if f["DOB"] != "--":
            born = datetime.strptime(f["DOB"], "%b %d, %Y")
            age = date.year - born.year - ((date.month, date.day) < (born.month, born.day))
            if 18 <= age <= 50:
                ages[div].append(age)
                if "Title Bout" in bout["WEIGHTCLASS"]:
                    titles.append(age)
        if "--" not in (f["HEIGHT"], f["REACH"]):
            ft, inch = map(int, re.findall(r"\d+", f["HEIGHT"]))
            h = round((ft * 12 + inch) * 2.54)
            span = round(float(f["REACH"][:-1]) * 2.54)
            if 145 <= h <= 215 and -15 <= span - h <= 25:
                body[div][name] = h, span
        mm, ss = map(int, bout["TIME"].split(":"))
        elapsed = 300 * (int(bout["ROUND"]) - 1) + mm * 60 + ss
        data = rounds[event, bout["BOUT"], name]
        if not elapsed or len(data) != int(bout["ROUND"]) or any(":" not in r["CTRL"] for r in data):
            continue
        p = stats[name]
        p.update(n=1, secs=elapsed)
        for r in data:
            m, sec = map(int, r["CTRL"].split(":"))
            p.update(ctrl=m * 60 + sec, td=int(r["TD"].split()[0]), sub=int(float(r["SUB.ATT"])))

for d in classes:
    h, span = zip(*body[d].values())
    values = [s.mean(h), s.stdev(h), s.mean(span), s.stdev(span),
              s.correlation(h, span), s.mean(ages[d]), s.stdev(ages[d])]
    print(d, len(h), len(ages[d]), *(round(x, 3) for x in values))
all_ages = sum(ages.values(), [])
print(fights, len(set().union(*body.values())), len(all_ages), s.mean(all_ages), len(titles), s.mean(titles))
sample = [p for p in stats.values() if p["n"] >= 4 and p["secs"] >= 900]
print(len(sample), sum(p["n"] for p in sample))
for key in ["td", "sub"]:
    print(key, s.correlation([p[key] / p["secs"] for p in sample], [p["ctrl"] / p["secs"] for p in sample]))
```

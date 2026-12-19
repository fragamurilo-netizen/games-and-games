# Elencos e cinturões das outras organizações

Revisão de 19 de dezembro de 2026 para o Mundo real, versão 3.49.0.

## O que entra na carreira

A base tem 328 profissionais adicionais nesta revisão das ligas, 153 em 14 organizações regionais e 175 na PFL. Os 175 incluem 115 nomes da lista global, 33 da PFL MENA e 27 da PFL Africa. Essas inscrições representam o vínculo esportivo usado pela simulação. Uma apresentação recente em um evento pode ocorrer sem contrato exclusivo.

Os novos nomes e os cinturões iniciais entram ao criar uma carreira com a base do jogo. Carreiras anteriores conservam os elencos, as chaves e os resultados que já tinham. As duas edições do jogo usam a mesma base offline.

O arquivo `data/world/lutas_ligas.json` soma 10.638 resultados individuais de 796 atletas. Há 8.352 registros de 598 atletas da ESPN e 2.286 de 198 atletas do Sherdog. A atualização da versão acrescentou 5.481 linhas em 456 históricos. Quando os dois lutadores estão na base, a mesma luta pode aparecer em duas fichas. Na semente 2027, 475 históricos atendem ao critério de carreira completa do jogo, que tolera a falta de até uma luta.

## Como conferir a origem

- A [PFL publica os campeões e o top 10](https://pflmma.com/rankings). O recorte traz sete campeões nas oito divisões do torneio e o cinturão masculino dos galos vago. A tabela de [atletas atuais da PFL](https://en.wikipedia.org/wiki/List_of_current_PFL_fighters) complementa o elenco global e as filiais. Foram considerados nomes com país, categoria representável e cartel profissional. No grupo global, priorizamos atividade nos últimos 18 meses e a classificação da liga. A listagem secundária é uma fotografia da data indicada, sujeita a divergências de grafia, data e cartel.
- As fichas oficiais de [Daniel Marcos](https://pflmma.com/all-fighter/daniel-marcos) e [Viviane Araújo](https://pflmma.com/all-fighter/viviane-araujo) registram partidas na PFL. Os dois mantêm o histórico e a referência anterior do UFC. A carreira começa com os cartéis de 19–1 e 14–8 registrados pela nova organização.
- Também consultamos as fichas de [Gabriel Braga](https://pflmma.com/all-fighter/gabriel-braga), [Asaël Adjoudj](https://pflmma.com/all-fighter/asael-adjoudj), [Ibragim Ibragimov](https://pflmma.com/all-fighter/ibragim-ibragimov), [Khasan Magomedsharipov](https://pflmma.com/all-fighter/khasan-magomedsharipov), [Alexei Pergande](https://pflmma.com/all-fighter/alexei-pergande), [Marcirley Alves](https://pflmma.com/all-fighter/marcirley-alves) e [Cédric Doumbé](https://pflmma.com/all-fighter/cedric-doumbe).
- Para consultar um histórico da ESPN, use o campo `espn` em `https://www.espn.com/mma/fighter/history/_/id/{espn}`. A incorporação da PFL exigiu nome normalizado, país e ano de nascimento compatíveis quando disponíveis, sem repetição de ID. O jogo reserva uma chave própria para homônimos. Por exemplo, o atleta do ONE com `chave_ligas = one:magomed-magomedov-3` fica separado do Magomed Magomedov da PFL.
- No Sherdog, a página de cada participante está em `https://www.sherdog.com/fighter/{sherdog}`, usando o campo `sherdog` do histórico. Conferimos o card e o quadro profissional da ficha. A revisão cobre atletas das últimas edições de 2026 disponíveis nas páginas abaixo. Excluímos dados amadores, resultados posteriores ao recorte, lutas sem tempo ou método aproveitável e identidades duvidosas. Em históricos parciais o jogo ainda pode preencher lacunas por simulação. Uma luta do Sherdog sem indicação verificável de cinturão fica sem essa marca.

| Cards do Sherdog | Fichas com histórico do Sherdog | Nomes regionais adicionados |
| --- | ---: | ---: |
| [Alash Pride](https://www.sherdog.com/organizations/Alash-Pride-6187) | 15 | 14 |
| [Cage Warriors](https://www.sherdog.com/organizations/Cage-Warriors-186) | 12 | 6 |
| [Caged Steel](https://www.sherdog.com/organizations/Caged-Steel-4465) | 1 | 0 |
| [DEEP](https://www.sherdog.com/organizations/DEEP-24) | 12 | 10 |
| [Eternal MMA](https://www.sherdog.com/organizations/Eternal-MMA-5231) | 17 | 15 |
| [Fight Nights](https://www.sherdog.com/organizations/Fight-Nights-Global-2988) | 19 | 12 |
| [FightStar](https://www.sherdog.com/organizations/FightStar-Championship-7285) | 12 | 11 |
| [Fury FC](https://www.sherdog.com/organizations/Fury-Fighting-Championship-Texas-7617) | 14 | 14 |
| [Hex Fight Series](https://www.sherdog.com/organizations/Hex-Fight-Series-9085) | 12 | 9 |
| [Levels Fight League](https://www.sherdog.com/organizations/Levels-Fight-League-16637) | 7 | 5 |
| [LUX Fight League](https://www.sherdog.com/organizations/LUX-Fight-League-12569) | 20 | 17 |
| [SFT](https://www.sherdog.com/organizations/Standout-Fighting-Tournament-7369) | 10 | 6 |
| [UAE Warriors](https://www.sherdog.com/organizations/UAE-Warriors-5307) | 23 | 16 |
| [Unified MMA](https://www.sherdog.com/organizations/Unified-MMA-2802) | 17 | 15 |
| [We Love MMA](https://www.sherdog.com/organizations/We-Love-MMA-15647) | 8 | 3 |

## Decisões da simulação

As regras publicadas e suas fontes estão nas fichas de `data/world/competicoes_reais.json`. O calendário projetado pelo jogo usa sedes e formatos de eventos reais, com datas e confrontos simulados. Há 16 eventos globais e 8 regionais da PFL por ano. O jogo conserva o World Tournament de 2025 como modo de disputa anual da carreira e distribui outras noites entre cards globais, Africa e MENA. A [mudança de formato anunciada pela liga para 2026](https://pflmma.com/news/pfl-announces-first-four-events-of-2026) está descrita na ficha da organização.

O jogo permite um contrato exclusivo por atleta. Razhabali Shaydullaev, grafado Radzhabali Shaidullaev pela PFL, tem uma só ficha, mantém a origem do RIZIN e começa como campeão dos penas da PFL. Quando dois pesos da vida real caem na mesma categoria do jogo, só um cinturão por casa e divisão fica ativo. O jogador pode encontrar vagas em categorias sem confirmação suficiente. Não há garantia de cobertura completa ou de contratos atualizados em tempo real.

Os campeões das seis organizações continentais iniciam o livro de cinturões dos respectivos circuitos. Nas demais casas regionais, o título usa uma chave própria por categoria. Quando um campeão enfrenta um atleta da casa em evento dela, o cinturão entra em jogo. Na ausência de campeão, os dois atletas precisam ter cinco vitórias ou mais e estar sem sequência negativa. Empate, anulação e falha do desafiante na balança impedem a troca de titular. Uma falha do campeão na pesagem deixa o cinturão disponível. Na PFL, uma final vencida por atleta acima do limite deixa a divisão sem campeão.

Os atributos são estimativas do jogo. O perfil considera até dez lutas recentes e dá peso maior às mais novas, com ajuste limitado por técnica. Entram sinais como finalizações específicas, golpes no clinche, rendimento nas lutas longas e interrupções sofridas. A base marcial explícita e as notas editadas têm prioridade. Quando falta uma base declarada, uma amostra com padrão repetido pode sugerir uma escola de jogo. Com poucas evidências, o perfil segue generalista. Essas inferências não certificam formação marcial ou graduação do atleta.

## Testes

Na pasta do jogo, execute os comandos abaixo.

```sh
python3 tools/elencos_ligas_test.py
godot --headless --script res://tools/organizacoes_349_test.gd -- --carreira
godot --headless --script res://tools/real_world_test.gd -- --semanas=8
```

A auditoria Python verifica as chaves, a relação dos atletas com o elenco, a ordem das datas, os vínculos recíprocos e a preservação dos históricos ao remontar o catálogo com cache vazio. A sonda do Godot cobre a abertura de uma carreira, campeões e vagas, temporadas, penalidades e prioridades da edição manual.

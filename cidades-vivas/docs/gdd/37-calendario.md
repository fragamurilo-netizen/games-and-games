# 37. O ano inteiro nas cinco cidades

Um ano de jogo tem 12 meses com clima, feriados, festas, esportes e acontecimentos
próprios em cada cidade. O calendário fica em `data/events.json` (cap. 8.4) e repete
todo ano com variação (o carnaval muda de data; a final do estadual tem times diferentes).

| Mês | Clima geral | Em todo o estado | Porto Aurora | Nova Paulânia | Serra Azul | Ribeira do Norte | Planalto Central |
|---|---|---|---|---|---|---|---|
| **Janeiro** | calor, chuva de verão | férias escolares, praia lotada, liquidação | temporada de turistas, ressacas | aniversário da cidade (25), cidade mais vazia | baixa temporada, trilhas | cheia começando | chuvas fortes, alagamentos |
| **Fevereiro** | calor | **carnaval** (data móvel), volta às aulas | Festa de Iemanjá (2), blocos no Centro Velho, Navegantes | desfile no Sambódromo Paulano, apuração | carnaval de salão no clube | carnaval de rua, banho de rio | blocos no Eixo, cidade esvazia |
| **Março** | calor, chuvas | início do estadual, imposto de renda | campeonato de surf (pré) | Grande Prêmio no autódromo | colheita da uva, festa do vinho | cheia alta | volta do Congresso estadual |
| **Abril** | ameno | Páscoa (chocolate, procissão), Tiradentes | campeonato de surf | Marcha evangélica | Páscoa alemã, chocolate em alta | Festival de Ópera | aniversário da capital (21) |
| **Maio** | ameno | Dia das Mães (comércio lotado), Dia do Trabalho | festa da Colônia Z-3 | Parada da Diversidade | início do frio | cheia no pico, palafitas ilhadas | começo da seca |
| **Junho** | frio no sul, seca no centro | **festas juninas**, **Dia dos Namorados** (12; restaurante lotado, motel com fila), Copa do estado | Festa Junina do Marapé | quermesses, festa da Vila Hikari | Festa do Pinhão, geada | **Festival dos Bois** (3 noites) | ipês roxos, festa junina nas satélites |
| **Julho** | frio | férias escolares | pipas nos morros | Noite Cultural (24 h de shows) | **Festival de Inverno**, alta temporada | vazante começa | seca forte, umidade baixa |
| **Agosto** | frio e seco | Dia dos Pais, final do 1º turno | Regata da Ilha (prep.) | Festival das Lanternas (Vila Hikari) | fim da temporada | praias de rio aparecem | ipês amarelos, queimadas |
| **Setembro** | primavera | Independência (7), desfiles | Regata da Ilha | Primavera nos parques | Festa das Flores | Círio fluvial (prep.) | desfile cívico, queimadas no pico |
| **Outubro** | calor volta | Dia das Crianças, **eleições** (ano par) | aniversário da cidade (12) | Bienal do livro | Oktoberfest da Colônia | **Círio fluvial** | campanha e apuração |
| **Novembro** | calor, primeiras chuvas | Finados, Consciência Negra, Black Friday | Festival de Música da Orla | final do estadual (clássico) | Natal Luz começa | vazante no ponto mais baixo | primeiras chuvas |
| **Dezembro** | calor, chuvas | **Natal** (shopping lotado, 13º salário), festas de firma, **Réveillon** | réveillon na orla (fogos, branco, oferendas) | Corrida da Virada (31 de dezembro) | Natal Luz (desfile e coral) | Natal no rio (barcos iluminados) | recesso, cidade vazia |

**O que o calendário muda na simulação**
- Agenda dos moradores (férias, viagem para a praia ou para a serra, visitas de família).
- Economia (13º, liquidações, turismo em alta e em baixa, preço do pinhão em junho).
- Crime (mais furtos no carnaval e no Natal, mais brigas na Copa e nos clássicos).
- Trânsito (estradas lotadas nos feriados prolongados, cidade vazia no Natal).
- Humor coletivo (cidade alegre na vitória do time, tensa na eleição, de luto numa tragédia).
- Saúde (dengue no verão, gripe no inverno, problemas respiratórios na seca).

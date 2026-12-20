# Calendário, elencos e classificação em 3.49.0

## Como a carreira monta as noites

No recorte de 19 de dezembro de 2026, comparamos as chamadas das 41 organizações do circuito com calendários, resultados e fichas públicas. As quatro marcas de arquivo ficam separadas da programação regular. Os nomes das noites acompanham o card da carreira, inclusive quando a principal muda. As cidades, os confrontos futuros e as datas que a simulação cria são hipotéticos.

O [calendário do UFC](https://www.ufc.com/events) e o [histórico de eventos](https://www.sherdog.com/organizations/Ultimate-Fighting-Championship-UFC-2/recent-events/1) orientam a distinção entre eventos numerados e Fight Night. A chamada usa os sobrenomes da luta principal confirmada ou a praça, se a luta ainda estiver em aberto. A contagem para uma revanche exclui a própria luta e resultados sem efeito. O jogo não usa o resultado futuro para compor a chamada.

As outras ligas usam os padrões de suas séries. A PFL destaca a cidade e a fase do torneio. O ONE distingue Fight Night de Friday Fights. O circuito contempla a grafia RIZIN.56, o número de três dígitos de ROAD FC 080 e a chamada local de CW 218 em Recife. São exemplos de composição. A organização que recebe o evento ganha prioridade para montar confrontos, respeitando as exclusividades. Na simulação de 52 semanas de `tools/circuito_349_test.gd`, as 31 organizações nacionais tiveram uma data.

## Atletas e rankings

A [classificação do UFC](https://www.ufc.com.br/rankings) consultada em 19/12 com atualização de 15/12 orienta a abertura. São 176 posições nas 11 divisões. Alex Pereira e Diego Lopes aparecem em dois pesos, cada um com uma ficha e um contrato. Há 706 fichas do UFC, 685 contratos e 21 registros fora desse elenco inicial. Daniel Marcos e Viviane Araújo começam na PFL e conservam seu histórico no UFC.

O peso por peso começa com 15 homens e 15 mulheres. A influência da classificação publicada cai com o tempo e os combates até desaparecer após três lutas ou 52 semanas. A simulação considera o nível do oponente na ocasião da luta, a força da categoria, o reinado e as defesas. O retrospecto usa até seis lutas nas últimas 104 semanas e reduz o crédito por adversários repetidos. A inatividade começa a pesar no P4P após 32 semanas. Uma vitória regional não entra diretamente nesse cálculo. O modelo é uma interpretação para o jogo, independente da votação dos jornalistas.

A revisão das fichas do UFC acrescentou 15 participantes que já constavam em eventos e seis nomes com perfis oficiais, [Conor McGregor](https://www.ufc.com.br/athlete/conor-mcgregor), [Rafael dos Anjos](https://www.ufc.com.br/athlete/rafael-dos-anjos), [Víctor Valenzuela](https://www.ufc.com.br/athlete/victor-valenzuela-0), [Luis Rodríguez](https://www.ufc.com.br/athlete/luis-rodriguez), [Stephanie Luciano](https://www.ufc.com.br/athlete/stephanie-bruna-luciano) e [Juan Martinetti](https://www.ufc.com.br/athlete/juan-martinetti). As 120 linhas adicionais de 12 históricos usam o [recorte do UFCStats](https://github.com/Greco1899/scrape_ufc_stats/tree/32a944381ee622963a979cc40fa6a9c12d401f4e) até 12/12. Uma luta pode aparecer no cartel de ambos os participantes.

O ONE ganhou [Willie van Rooyen](https://www.onefc.com/athletes/willie-van-rooyen/), [Bokang Masunyane](https://www.onefc.com/athletes/bokang-masunyane/), [Stamp](https://www.onefc.com/athletes/stamp/) e [Magomed Magomedov](https://www.onefc.com/athletes/magomed-magomedov-3/). Para vínculos, cinturões, estimativas e lacunas, consulte [Outras ligas](ELENCOS_349.md) e [Histórico](ARQUIVO_MMA.md). As notas esportivas e estilos são avaliações do jogo. O recorte não inclui todos os profissionais ou todos os combates.

## Referências de eventos por organização

- [ACA](https://aca-mma.com)
- [Alash Pride](https://www.sherdog.com/organizations/Alash-Pride-6187)
- [Ares FC](https://mma-official.com/en/ares-fc/)
- [Brave CF](https://www.bravecf.com)
- [CFFC](https://www.cffc.tv)
- [Cage Titans](https://cagetitans.com)
- [Cage Warriors](https://www.cagewarriors.com)
- [Caged Steel](https://www.sherdog.com/organizations/Caged-Steel-4465)
- [Clan Wars](https://clanwarsmma.com)
- [DEEP](https://www.deep2001.com)
- [EFC](https://efcworldwide.com)
- [Eternal MMA](https://eternalmma.com)
- [FEN](https://en.wikipedia.org/wiki/Fight_Exclusive_Night)
- [Fight Nights](https://fightnights.ru/)
- [FightStar](https://www.sherdog.com/organizations/FightStar-Championship-7285)
- [Full Metal Dojo](https://en.wikipedia.org/wiki/Full_Metal_Dojo)
- [Fury FC](https://combat-edge.com/event/fury-fc-124-whitehead-vs-abouzalam-2975/)
- [Future FC](https://www.sherdog.com/events/Future-MMA-17-Back-to-the-Future-111998)
- [Hex Fight Series](https://hexfightseries.com)
- [Jungle Fight](https://junglefc.com.br)
- [KSW](https://www.kswmma.com/)
- [LFA](https://www.lfa.com/events/)
- [Levels Fight League](https://www.sherdog.com/organizations/Levels-Fight-League-16637)
- [Lux Fight League](https://luxfightleague.com)
- [ONE Championship](https://www.onefc.com/events/)
- [Oktagon MMA](https://oktagonmma.com/en/events/)
- [Professional Fighters League](https://pflmma.com/events)
- [RCC](https://agentmma.com/news/85763-rcc-25-full-results-kovalev-klimov-mugidinov-claim-gold)
- [RIZIN](https://jp.rizinff.com/)
- [Road FC](https://ko.wikipedia.org/wiki/%EB%A1%9C%EB%93%9C_FC)
- [SFT](https://www.sherdog.com/organizations/Standout-Fighting-Tournament-7369)
- [Shooto Brasil](https://www.oliberal.com/esportes/maisesportes/mmasportclub/shooto-brasil-142-tera-disputa-de-cinturao-entre-fernanda-guersone-e-livia-castr-1.1201880)
- [Superior Challenge](https://www.superiorchallenge.com)
- [Thunder Fight](https://thunderfight.com.br)
- [Tuff-N-Uff](https://tuffnuff.com/events/)
- [UAE Warriors](https://www.uaewarriors.com)
- [UFC](https://www.ufc.com/events)
- [UWC Mexico](https://zetatijuana.com/2026/08/516636/)
- [Unified MMA](https://www.sherdog.com/organizations/Unified-MMA-2802)
- [WWFC](https://www.sherdog.com/organizations/World-Warriors-Fighting-Championship-8517)
- [We Love MMA](https://welovemma.de)

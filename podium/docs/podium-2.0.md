# Podium 2.0

Base: 1.8.0 em `a17297ef`. A 2.0 só acrescenta o que a 1.8.0 não tem. Este texto cresce a cada etapa juntada em `claude/podium-2.0`.

## Etapa 1

### Regras de cada edição
- **Opções → Jogo → Regras de qual edição**: Jogos Mundiais 2028, Paris 2024, Tóquio 2020, Rio 2016, Londres 2012 e Pequim 2008. A carreira usa sempre 2028.
- Em 2028: futebol feminino com 16 seleções e masculino com 12, polo e basquete 3x3 com 12 equipes, squash com 16 atletas, badminton a 15 pontos com teto de 21, líderes do beisebol direto na semifinal e softbol em turno único.
- Em edições passadas: judô sem yuko (2020 e 2024), taekwondo somando os pontos dos três rounds (até 2020), hóquei em dois tempos (até 2012), final masculina de tênis em cinco sets (até 2016), queima coletiva na largada (2008).
- A tela de regras de cada prova diz o formato por extenso. Quando o número de equipes está confirmado e a divisão dos grupos ainda não, ela avisa.

### Repescagem e bronzes
- **Judô**: quem perde nas quartas volta. **Luta e taekwondo**: volta quem perdeu para um finalista. Saem dois bronzes, também no boxe, e o quadro de medalhas conta os dois.
- Repescagem nas barreiras. Cota de atletas por país nas séries e nas chaves: o tênis pode ter até quatro do mesmo país.

### Recordes
- **Mundial, dos Jogos e nacional** na lista de provas, na aba de recordes, na abertura e no resultado. Os dos Jogos são os oficiais depois de Paris 2024; os do Brasil, os que valem hoje. Nos outros países a marca é estimada e aparece com `~`.
- O recorde que cai no jogo fica valendo. Com vento acima de 2,0 m/s conta a medalha, não o recorde.
- Marcas dos rivais revistas em 100 m, barreiras, remo, disco, 100 m peito, 100 m costas e 200 m medley: antes eles passavam do recorde em boa parte das finais.
- Levantamento de peso na categoria de 95 kg, a nova dos Jogos.

### Atletas
- Movimento captado na cortada, no saque, no arremesso do handebol, no dardo e no boxe.

### Memória
Qualidade Alta, sete provas seguidas, em MB vivos com a prova aberta:

| Prova | 1.8.0 | 2.0 |
|---|---|---|
| Futebol | 1687 | 1247 |
| Basquete | 1695 | 982 |
| 100 m | 1577 | 1002 |
| 50 m livre | 1401 | 846 |
| Vôlei | 1600 | 1042 |
| Surfe | 1366 | 983 |

`bash tools/run.sh desempenho --ids=fut_m,basq_m --seguidas` mede.

## Fontes das regras
COI e LA28 (programa e cotas), FIFA, World Aquatics, FIBA, IJF, UWW, BWF, IWF (categorias de 2028), ITF, World Athletics. Ainda sem formato publicado, marcados como prováveis: polo aquático, basquete 3x3, flag, lacrosse e críquete.

## Conferir
`tournament_test`, `percurso_test`, `regulation_test`, `recordes_test`.

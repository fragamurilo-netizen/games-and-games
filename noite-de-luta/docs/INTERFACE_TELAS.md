# Telas do CagePulse: o que já passou pelo passe de interface

> **Histórico.** Na 4.63.0 todas estas telas foram redesenhadas na [linguagem de cartaz e fita](INTERFACE_CARTAZ.md), por
> pedido do dono. As tabelas abaixo contam o que mudou até a 4.34.0 e servem de lista de chaves para as fotos.

Inventário feito em 31/12/2026 com `tools/todas_telas_runner.gd`, que abre e fotografa uma tela por vez no celular (390×844) e, com `--pc`, no computador (1280×720). São 93 telas. A luta ao vivo, o boxe ao vivo e o replay ficam fora da lista: são da frente da luta e só receberam a cortina de carregamento da 4.26.0.

Como refazer as fotos:

```
xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --resolution 390x844 \
  --script res://tools/design_shots.gd -- --runner=todas_telas_runner --out=PASTA [--so=menu|empresario|presidente|atleta] [--telas=emp_offer,emp_season] [--pc]
```

Colunas: **4.26.0** e **4.30.0** dizem o que mudou em cada versão. Linha sem nada nas duas foi revista nas fotos e ficou como estava.

## Sem carreira

| Tela | Chave | 4.26.0 | 4.30.0 |
|---|---|---|---|
| Menu principal | `menu_menu` | Abertura com barra no lugar da imagem parada |  |
| CagePulse TV (menu) | `menu_cagepulse_tv` |  |  |
| Luta rápida | `menu_quick_fight` |  | Espera dos elencos com barra de tempo |
| Noite de luta (modo) | `menu_fight_night` |  |  |
| Competição | `menu_cup` |  | Idem |
| Arcade | `menu_arcade` |  | Idem |
| Montar card | `menu_card_builder` |  | Idem |
| Luta livre | `menu_free_fight` |  |  |
| Boxe | `menu_boxing` |  |  |
| Nova carreira | `menu_new_career` | Barra com etapas e tempo estimado ao criar a carreira |  |
| Opções | `menu_settings` | Cinco abas no celular |  |
| Mods | `menu_mods` | Instalar pacote não tira mais o jogador de Mods |  |
| Créditos | `menu_credits` |  |  |
| Licenças | `menu_licenses` |  |  |
| Editor | `menu_world_editor` | Busca em lote não dispara duas vezes; folha de espera fecha certo |  |
| Catálogo real | `menu_real_catalog` |  |  |
| Laboratório | `menu_laboratorio` |  |  |
| Carreira Completa | `menu_full_career` |  |  |
| Perfis de MMA | `menu_perfis_mma` |  |  |
| Técnicas | `menu_tecnicas` |  |  |

## Empresário

| Tela | Chave | 4.26.0 | 4.30.0 |
|---|---|---|---|
| Proposta de luta | `emp_offer` |  | Bolsa, bônus e chance em números grandes; lugar no card, rounds, camp, fuso e fama em selos; recusar pede confirmação |
| Início | `emp_area_hub` |  |  |
| Equipe | `emp_area_team` |  |  |
| Rankings | `emp_area_rankings` |  |  |
| Mercado | `emp_area_market` | Ordem por nível, idade e vitórias; "Mostrar mais" | Grade de duas colunas no PC e no tablet |
| Academia | `emp_area_gym` |  |  |
| Ficha do atleta | `emp_fighter_ficha` |  |  |
| Ficha: técnicas | `emp_fighter_tecnicas` |  |  |
| Ficha: carreira | `emp_fighter_carreira` |  |  |
| Ficha: treino | `emp_fighter_treino` |  |  |
| Ficha: contrato | `emp_fighter_contrato` |  |  |
| Ficha de campeão | `emp_fighter_campeao` |  |  |
| Fighter Stats | `emp_fighter_stats` |  |  |
| Visual | `emp_look` |  |  |
| Rivalidade | `emp_rivalidade` |  |  |
| Plano de luta | `emp_fight_plan` |  |  |
| Evento | `emp_event` |  |  |
| Caixa de entrada | `emp_inbox` |  | Recusar proposta pela caixa pede confirmação |
| Menu de seções | `emp_secoes` |  |  |
| Temporada | `emp_season` |  | Meta com anel de andamento, número grande e prêmio em selos; explicação abre no toque |
| Cinturões | `emp_titles` |  |  |
| Resultados | `emp_results` |  |  |
| Legado | `emp_legacy` |  |  |
| Combate (revista) | `emp_combate` |  |  |
| Mundo | `emp_competicao` |  |  |
| Circuito mundial | `emp_circuito` |  |  |
| História | `emp_history` |  |  |
| Livro de recordes | `emp_records` |  |  |
| Academias | `emp_academias` |  |  |
| Buscar talentos | `emp_talentos` |  |  |
| Elenco UFC | `emp_ufc_roster` |  |  |
| Elencos | `emp_elencos` |  | Grade de duas colunas no PC e no tablet |
| Negócios | `emp_business` | Compra e fechamento de turma pedem confirmação |  |
| Assistente | `emp_assistant` |  |  |
| Logo da casa | `emp_gym_logo` |  |  |
| Pesquisa de MMA | `emp_scout` |  |  |
| Melhores momentos | `emp_highlights` |  |  |
| Especiais da TV | `emp_tv_specials` |  |  |
| Mundo da academia | `emp_hub_world` |  |  |
| Projetos | `emp_projects` |  |  |
| Opções (carreira) | `emp_settings` | Cinco abas no celular |  |
| Editor da carreira | `emp_career_editor` |  |  |
| Replay | `emp_replay` |  |  |
| Noite de gala | `emp_gala` |  | Metas novas no mesmo desenho |
| Desafio | `emp_challenge` |  | Abre com aviso em vez de erro quando o alvo some |
| Caminhos de luta | `emp_offer_set` |  | Abre com aviso quando o lote some; "Recusar todas" pede confirmação |

## Presidente

| Tela | Chave | 4.26.0 | 4.30.0 |
|---|---|---|---|
| Início | `pres_area_hub` |  |  |
| Eventos | `pres_area_events` |  |  |
| Rankings | `pres_area_rankings` |  |  |
| Cinturões | `pres_area_titles` |  |  |
| Organização | `pres_area_org` |  |  |
| Evento da liga | `pres_org_event` |  |  |
| Marcar luta | `pres_book` |  |  |
| Noite do evento | `pres_night` |  |  |
| Sede e ingressos | `pres_venue` |  | Idem |
| Contrato de TV | `pres_tv` |  | Valores e prazo em números grandes; condições em selos |
| Caixa de entrada | `pres_inbox` |  | Idem |
| Menu de seções | `pres_secoes` |  |  |
| Temporada | `pres_season` |  | Idem |
| Combate (revista) | `pres_combate` |  |  |
| Elencos | `pres_elencos` |  | Idem |
| Elenco UFC | `pres_ufc_roster` |  |  |
| Opções (carreira) | `pres_settings` | Cinco abas no celular |  |

## Atleta

| Tela | Chave | 4.26.0 | 4.30.0 |
|---|---|---|---|
| Meu camp | `atl_area_hub` |  |  |
| Treino | `atl_area_athlete_train` |  |  |
| Ranking | `atl_area_rankings` |  |  |
| Propostas | `atl_area_athlete_offers` |  | Bolsa, bônus e chance em números grandes |
| Trajetória | `atl_area_athlete_history` |  |  |
| Agenda e contratos | `atl_athlete_office` |  |  |
| Caixa de entrada | `atl_inbox` |  | Idem |
| Menu de seções | `atl_secoes` |  |  |
| Temporada | `atl_season` |  | Idem |
| Opções (carreira) | `atl_settings` | Cinco abas no celular |  |

Telas novas do atleta na 4.63, no padrão de [cartaz](INTERFACE_CARTAZ.md). As fotos saem do `vida_atleta_runner`, e as regras estão em [MODO_ATLETA.md](MODO_ATLETA.md):

| Tela | Registro em `UIManager` |
|---|---|
| Academia 3D | `place` |
| Golpes | `athlete_moves` |
| Sparring: escolha, fila e nota | `athlete_spar` |
| Trajetória e recordes | `athlete_path` |
| Celular: mensagens, redes, empresário e propostas | `athlete_phone` |
| Patrocínios | `athlete_brands` |
| Escritório | `athlete_office` |
| Viradas: peso, sair da luta, parar, seguir com um aluno | `athlete_turn` |
| Despedida | `farewell` |
| Noite do Contender Series | `contender_night` |
| Campeonato amador e dia no ginásio | `amateur`, `amateur_hall` |
| Primeiro dia de profissional | `turn_pro` |

## Medição das telas (4.34.0)

O `todas_telas_runner` passou a medir cada tela que abre e grava dois arquivos ao lado das fotos:

- `texto.txt`: parágrafos com mais de duas linhas e quantas letras eles somam, na tela inteira.
- `toque.txt`: botões visíveis com menos de 44 px de altura ou de largura, com a barra do topo e a navegação.

Resultado em 31/12/2026, no celular (390×844):

- **Texto.** 76 das 92 telas medidas não têm nenhum parágrafo com mais de duas linhas (o Replay saiu da lista: só abre com uma luta gravada). Das 16 que têm, só Créditos passa de 700 letras (é o texto de licença). As seguintes: Início do presidente (aviso do tutorial), Caixa de entrada (mensagens, já cortadas em três linhas), Mundo da academia, Contrato de TV, Sede e ingressos e Projetos.
- **Toque.** 64 botões abaixo de 44 px em 4 telas, todos com 42 px ou em cabeçalho de tabela: "Replay" em Resultados (corrigido na 4.34.0), as linhas da tabela de TV dos Rankings (a altura acompanha a largura da arte) e cinco cabeçalhos de coluna no Editor da carreira. Nas outras 88 telas, nenhum.
- **Navegação.** Trocar de aba arrastando o dedo, aba que fica presa no alto ao rolar, voltar pelo gesto do sistema e a posição da rolagem guardada já existiam em `BaseScreen` e valem para as 17 telas com abas.

Na 4.34.0 mudaram: **Negócios** (resumo no alto com mensalidades, negócios paralelos e total por semana) e **Resultados** (botão Replay com 44 px).

Conclusão do passe: as telas que não mudaram foram fotografadas e medidas, e não têm defeito de texto, toque ou encaixe para corrigir. Mudar o desenho delas seria trocar a identidade visual do jogo (regras em `AGENTS.md`), e isso é decisão do dono.

## Resumo

- 10 telas mudaram na 4.26.0, 20 na 4.30.0 e 2 na 4.34.0 (Negócios e Resultados). Em todas valem a abertura nova, o aviso de espera, a cortina antes da luta 3D e o botão travado que explica o motivo.
- 62 telas foram fotografadas e medidas e não mudaram.

## O que falta, em ordem

1. **Início** (empresário, presidente e atleta): é a tela mais usada e está boa; falta só medir os alvos de toque do topo, que seguem pequenos.
2. **Plano de luta, Evento, Noite do evento**: dependem do que a frente da luta entregar na 4.27.0. Rever depois dela.
3. **Projetos, História e o resto do Contrato de TV**: têm dois ou três parágrafos cada (medição acima). Só vale mexer junto de uma mudança de conteúdo.
4. **Resultados e Buscar talentos no PC**: lista em uma coluna só. Em Resultados o título do evento precisa ocupar a linha inteira; em Buscar talentos a largura é a da coluna da lista, não a da tela.
5. Sem medir: celular de verdade, APK e versão de Windows exportada.

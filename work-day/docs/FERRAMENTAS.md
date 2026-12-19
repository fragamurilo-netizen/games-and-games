# Ferramentas e bases prontas para o Work Day (Godot 4.7)

Pesquisa de 18/12/2026. Todas gratuitas e com licença que permite vender o jogo, a não ser onde
está escrito. Nada foi instalado no projeto: cada item entra só quando o dono aprovar, porque a
regra do repositório hoje é "malhas procedurais, sem modelos importados" e algumas sugestões
mudam isso.

## O que eu recomendo adotar primeiro

| Para quê | Ferramenta | Licença | Por que |
|---|---|---|---|
| Diálogo com condições e variáveis | **Dialogue Manager 3** (Nathan Hoad) | MIT | Roteiro em texto, condições, variáveis do jogo e chamadas de função. Casa com a conversa procedural: o gerador monta as falas e o Dialogue Manager toca. Godot 4.4+. |
| Comportamento dos NPCs | **LimboAI** | MIT | Árvores de comportamento e máquinas de estado com editor visual e depurador. Bom para rotina, reação ao chefe e eventos. Tem versão para Godot 4.6+. |
| Dia e noite, sol e céu | **Sky3D** (Tokisan Games) | MIT | Sol, lua, estrelas, nuvens e relógio do jogo. Serve para a casa e o quintal à noite. Godot 4.3+. |
| Animações do corpo | **Universal Animation Library** (Quaternius) | CC0 (parte grátis; versão Pro paga) | 120+ animações num esqueleto humano único, testado no Godot: andar, sentar, comer, digitar, gestos. Exige aceitar modelos importados. |
| Personagens mais realistas | **MakeHuman / MPFB2** (plugin do Blender) | Ativos CC0; o plugin é GPL, o que sai dele é livre | Gera corpos e rostos variados com esqueleto pronto para exportar em glTF. É a alternativa aberta ao MetaHuman. |
| Móveis e casa | **Kenney Furniture Kit** e **Building Kit** | CC0 | Móveis de casa e escritório em estilo limpo. Bom para protótipo da casa antes da arte própria. |

## Também vale conhecer

| Para quê | Ferramenta | Licença | Observação |
|---|---|---|---|
| Diálogo com editor visual | Dialogic 2 | MIT | Mais pesado; bom para cenas roteirizadas, pior para fala gerada. |
| Máquina de estados simples | Godot State Charts | MIT | Alternativa leve ao LimboAI para portas, elevador e cenas. |
| Câmeras | Phantom Camera | MIT | Câmeras com transição suave; útil para cortes de cena e casa. |
| Fala livre com IA local | NobodyWho | EUPL-1.2 | Roda um modelo de linguagem no PC do jogador, sem internet. A licença EUPL pede cuidado se o código do plugin for modificado; usar como está é tranquilo. Pesa no PC e precisa de filtro de conteúdo. |
| Testes automáticos | GUT ou gdUnit4 | MIT | O projeto já tem testes próprios em tools/; só se quiser relatório padrão. |
| Console de depuração | Panku Console | MIT | Comandos durante o jogo (pular hora, contratar alguém, abrir evento). |
| Inventário (marmita, objetos) | GLoot | MIT | Se o chefe passar a carregar coisas. |
| Montar andares no editor | Cyclops Level Builder, ou TrenchBroom + func_godot | MIT | Só se as plantas deixarem de ser geradas por script. |

## MetaHuman

Desde junho de 2025 a Epic permite usar MetaHuman fora da Unreal, inclusive no Godot, sem a taxa
de 5%. É grátis para quem fatura menos de US$ 1 milhão por ano. Os pontos contra: não há caminho
oficial de exportação para Godot (passa pelo Blender ou Maya), cada personagem é pesado demais para
30 pessoas na tela, e o visual fotorrealista foge do estilo próprio que o jogo quer. Recomendo
MakeHuman/MPFB2 com a arte própria por cima; a frente de gráficos decide.

## O que já foi feito sem ferramenta de fora

- Móveis novos só com dados: a forma `caixas` em `data/moveis_extra.json` desenha cama, fogão,
  carro, chuveiro, casinha do cachorro e o que mais for preciso, sem código.
- Interações, RH, casa e papéis em JSON (`data/interacoes.json`, `rh.json`, `casa.json`, `papeis.json`).

Fontes: páginas dos projetos na Godot Asset Library e nos sites dos autores; notícia da CG Channel
sobre a licença do MetaHuman (04/06/2025).

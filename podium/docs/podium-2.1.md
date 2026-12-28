# Podium 2.1

Opções antes da partida, escolha do país no mapa, quadras à escolha, condução de bola, noção de espaço, imagem e desempenho. Base: 1.8.1 (PR 290) e 2.0 (PR 314), juntas.

## O que muda para quem joga

### Antes da partida
- Dificuldade, duração, regras, clima, piso, público e lugar são escolhidos antes de começar, em três páginas, em todos os modos. A pausa fica só com o que se muda durante o jogo.

### País
- Mapa-múndi com as 206 delegações por região, bandeira grande e pouco texto. Funciona com teclado, controle e mouse.

### Quadras
- Onze esportes têm quadras à escolha, com cores e materiais de piso diferentes. Os de ginásio podem ir para uma arena pequena, média ou grande, e basquete, vôlei, handebol e futsal também para uma quadra aberta de dia, à tarde ou à noite. Há três praias novas, horários no tênis e no 3x3, e estádio pequeno ou grande no futebol, no hóquei e no lacrosse.

### Bola no pé e na mão
- Futebol, futsal e areia: a bola rola sozinha entre um toque e outro, e cada toque a manda para onde o corpo estará na próxima passada. Na virada, o pé chega nela.
- O passe recebido já sai para o rumo de quem recebe. Com marcador perto, o corpo protege a bola.
- Handebol: a bola batida no chão conserva o impulso quando o corpo gira.

### Noção de espaço e IA
- Quem corre contorna quem está no caminho em vez de atravessar. O marcador fecha a linha do passe e o portador percebe o bote.
- Os times ficam mais compactos, e no futsal e na areia os companheiros procuram espaço para receber.

### Imagem
- Contraste de dia e de ginásio mais perto da transmissão, com luz de volta do chão no rosto que está na sombra. Gramado com touceiras.
- Pele com um pouco de óleo mesmo em descanso e tom mais vivo. A pele muito clara não estoura mais. Cabelo ruivo em cobre.
- Furos, canais e elástico do uniforme não fazem mais ondas nem serrilhado no ombro, no peito e na cintura.

### Desempenho
- A meta padrão é 120 quadros por segundo, com três modos de sincronia vertical.
- No futebol em Ultra, a câmera do jogo desenha 1,22 milhão de triângulos (eram 2,71) e a sombra 1,55 milhão (eram 3,61).
- A pose de cada atleta é calculada no ritmo que o tamanho dele na tela pede.

## Medidas da bola no pé

`conducao_test`, mesmo trajeto, antes e depois:

| | Antes | 2.1 |
| --- | --- | --- |
| Vezes em que a bola escapou nas viradas | 73 | 0 |
| Desvios sem pé perto, por minuto | 66 a 139 | 1 a 8 |
| Maior distância até a bola na corrida | 1,39 m | 0,96 m |

A virada de 90 graus em corrida ficou mais lenta: 0,80 s, contra 0,64 s.

## Onde fica

| Parte | Arquivos |
| --- | --- |
| Condução | `scripts/sports/conducao.gd`; `_leva`, `_mostra_bola` e `_contorna` em `team.gd` |
| Espaço e marcação | `_fecha_linha`, `_ve_o_bote` e `_desmarque` em `team.gd`, `tatica.gd` |
| Quadras e lugares | `scripts/venue/lugares.gd` |
| Antes da partida | `scripts/ui/telas_partida.gd` |
| Mapa | `scripts/ui/mapa_mundi.gd`, `scripts/ui/telas_pais.gd`, `data/mapa.json`, feito por `tools/mapa_mundi.py` |
| Ritmo da pose | `scripts/athlete/athlete.gd` |
| Sombra simples das estruturas | `scripts/venue/build.gd` |
| Tecido e pele | `athlete_kit.gdshader`, `kit_tailoring.gdshaderinc`, `athlete_skin.gdshader`, `_fio` em `athlete_body.gd` |

Relevo de tecido novo: o desenho precisa sumir antes de ficar menor que quatro pixels. O relevo sai da diferença entre pixels vizinhos e vira curva de nível quando fica menor.

## Conferir

```bash
bash tools/run.sh conducao_test; bash tools/run.sh lugares_test --f=telas,basquete; bash tools/run.sh ritmo_pose_test
bash tools/run.sh --foto cena_custo --ev=fut_m
bash tools/run.sh --foto cena_rapida --ev=futsal_m --local=6 --t=9.8 --w=1400 --q=3 --fino
```

## Falta

- Medir os quadros por segundo em uma placa de vídeo (F3 mostra). Aqui não há placa: só a carga da cena foi medida.
- Jogar com um controle físico.
- `basquete_lances_test` continua com a falha do flutuante, que já existia na 1.8.0.
- As branches `claude/podium-2.0-confronto` e `claude/podium-2.0-atletas` continuam de fora.

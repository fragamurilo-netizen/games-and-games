# Podium 1.8.1

Bola, controle, jogo livre, etapas da partida, contato das mãos, juízes, quedas e desempenho. Base: 1.8.0 (PR 312).

## O que muda para quem joga

### Futebol
- A bola tem arrasto, giro e quique de bola de verdade, sem rastro no ar. Passe rasteiro rola e perde velocidade no gramado, cruzamento e lançamento sobem à altura de jogo real e o domínio depende de como ela chega.
- O goleiro lê o chute, fecha o ângulo e escolhe a defesa pelo tempo que tem.
- Bola parada com todas as etapas: alguém busca a bola, leva, põe no chão, espera o juiz e cobra. A saída de bola, os replays e as câmeras seguem o mesmo ritmo, sem corte apressado.
- Quem conduz ergue a cabeça para procurar o passe. Com marcador em cima, olha para a bola.

### Basquete
- Bola ao alto com o juiz, e o botão de confirmar salta. Depois da cesta, um jogador pega a bola, vai para trás da linha e repõe.
- No arremesso a mão de chute fica atrás e embaixo da bola e a outra apoia de lado. No passe os braços se esticam.

### Vôlei e praia
- A mão encosta na bola no toque, na manchete, no ataque e no bloqueio. No ar, a alavanca direita leva a mão.
- Entre os pontos a bola volta rolando ou na mão de alguém até quem saca. Ela não voa sozinha.

### Depois do ponto
- O jogador continua no controle do atleta para comemorar depois do gol e da vitória.

### Controle
- Controle reconhecido troca todos os textos e botões. O futebol usa a disposição dos jogos de futebol, e o basquete a dos jogos de basquete.
- `data/controles.txt` tem o mapa dos controles que o Godot não conhece (licença em `CREDITOS.md`).

### Jogo livre
- Prova, equipes, formação e ajustes em sequência. Dá para escolher a seleção a favor e a contra, ver atributos, trocar titulares e mudar atletas.

### Juízes, corpos e quedas
- Cada modalidade tem o próprio uniforme de árbitro, sem patrocínio. No futebol a cor é escolhida para não confundir com os times.
- Quem cai leva as mãos ao chão ao lado do corpo, se acomoda e levanta. A simulação é a mesma em falta, trombada, skate e quedas de prova.
- A divisão dos músculos em repouso ficou mais suave e a pele molhada brilha menos.

### Imagem e desempenho
- Na primeira vez que abre, ou quando a placa de vídeo muda, o jogo escolhe a qualidade pelo nome da placa e liga a resolução automática a 60 quadros por segundo. A RTX 3060 recebe Ultra.
- Luz do dia mais baixa, gramado menos saturado e câmera do futebol mais perto do chão. As redes são cordas 3D também na câmera do jogo.

## Onde fica

| Parte | Arquivos |
| --- | --- |
| Bola do futebol | `scripts/fisica/bola_campo.gd`, `scripts/sports/domina_alto.gd` |
| Goleiro | `scripts/sports/keeper.gd` |
| Bola parada | `scripts/sports/reposicao.gd`, `scripts/sports/reposicao_cesta.gd` |
| Mãos | `scripts/sports/mao_na_bola.gd` (vôlei), `scripts/sports/mao_no_arremesso.gd` (basquete) |
| Saque do vôlei | `scripts/sports/saque_volei.gd` |
| Comemoração | `scripts/cine/festa_livre.gd`, `scripts/sports/comemora.gd` |
| Jogo livre | `scripts/ui/telas_partida.gd`, `scripts/core/escalacao.gd`, `scripts/sports/trocas.gd` |
| Juízes | `scripts/core/kit_juiz.gd` |
| Queda | `scripts/anim/ragdoll.gd` |
| Olhar | `_olhar` em `scripts/sports/team.gd` |
| Placa de vídeo | `Gfx.sugere`, `Save.conhece_placa` |

## Conferir

```bash
bash tools/run.sh bola_campo_test; bash tools/run.sh goleiro_test; bash tools/run.sh reposicao_test
bash tools/run.sh volei_toque_test; bash tools/run.sh basquete_etapas_test; bash tools/run.sh festa_livre_test
bash tools/run.sh partida_test; bash tools/run.sh comandos_test; bash tools/run.sh impacto_test
bash tools/run.sh --foto queda_shot --r=tras,frente,lado --n=9 --dt=0.18
bash tools/run.sh --foto juiz_shot --estilos=futebol,basquete,volei,boxe
```

## Falta

- Medir os quadros por segundo no Ultra em uma RTX 3060 (F3 mostra). Aqui não há placa de vídeo.
- Jogar com um controle físico.
- DLSS: o Godot 4.7.2 não traz. A opção equivalente é **Suavização** com reconstrução (FSR 2).
- `basquete_lances_test` acusa erro no flutuante. A falha já existia na 1.8.0 e o teste não está no `ci.sh`.

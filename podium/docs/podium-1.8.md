# Podium 1.8.0

Corpos, uniformes, cabelo, água, bolas, redes, vôlei, skate, BMX, futebol, basquete, cenários e transmissão. Base: 1.7.0 em `f9213053`.

## O que muda para quem joga

### Futebol
- **Impedimento** no campo. Lance claro para na hora; no ajustado o jogo segue e o vídeo confere se sair gol. Com a direção apontada, a seta mostra quem recebe o passe e avisa **IMPEDIDO** quando ele está adiantado.
- **Lei da vantagem**: a falta não para o jogo quando a bola sobra para um companheiro. Se o rival recupera a bola em até 2,6 s, o juiz volta à falta. O cartão sai na primeira parada.
- Voleio, bicicleta, roleta, chapéu e caneta. Câmera mais baixa e mais perto.
- O gol tem **comemoração**: deslize de joelhos, soco no ar, dedos para o céu, coração ou pose fria, conforme o traço do atleta, e abraço do time. {a} pula.

### Basquete
- Ponte aérea, flutuante, passo europeu, mão quente, corta-luz e jogadas desenhadas no **pedido de tempo** ({y} com a bola parada).

### Vôlei e praia
- A bola voa com arrasto, giro e flutuação. Embalo, tempo técnico com conselho do treinador, desafio de vídeo e radar de saque.

### Skate e BMX
- As manobras saem da alavanca direita, com base trocada, grinds novos, revert e queda com física.

### Transmissão
- No replay a **bola desenha o caminho** e um cartão mede o lance: velocidade, distância do gol, ângulo e altura do arremesso, altura do contato na cortada. A imagem para por um instante no toque.
- Nas paradas a câmera fecha em quem errou, em quem fez ou sofreu a falta, no goleiro ou no técnico, e volta antes da cobrança. {cam} troca de câmera e desliga os planos fechados. As três novidades têm opção própria em **Opções → Transmissão**.

## Imagem
- Corpos com perímetros por prova; uniformes com caimento solto; barba e cabelo fio a fio.
- Mar aberto, piscina, corredeira e lagos com a mesma água. A praia tem ondas que quebram, areia molhada, morros, calçadão e avenida.
- Campo com relevo, bosque e vila do evento; cidade com ruas e prédios nos quatro lados; trilha dentro da mata.
- Nuvens em 8192×2048 para dia, manhã e tarde (`tools/content/gerar_ceu.py`).
- Vôlei, handebol e futsal usam a luz de arena do basquete: quadra forte e plateia na penumbra.

## Onde fica cada parte

| Parte | Arquivo |
| --- | --- |
| Caminho da bola e medidas | `scripts/cine/rastro.gd`, `assets/shaders/rastro.gdshader` |
| Planos fechados | `scripts/cine/corte.gd` |
| Comemoração, vantagem, impedimento | `scripts/sports/comemora.gd`, `vantagem.gd`, `impedimento.gd` |
| Praia, campo, cidade, árvores, lagos | `scripts/venue/praia.gd`, `entorno.gd`, `arvores.gd`, `lago.gd` |

## Conferência

`bash tools/chk.sh`, depois `bash tools/provas.sh "fut_m basq_m volei_m areia_m hand_m" "1 2 3"`. Fotos: `paisagem_shot --cena=praia|campo|cidade`, `cena_shot --ev=ID`, `cine_shot --so=replay`, `gesto_shot --g=festa_joelhos`. As fotos rodam em Vulkan por software; desempenho em placa de vídeo precisa ser medido na máquina de destino.

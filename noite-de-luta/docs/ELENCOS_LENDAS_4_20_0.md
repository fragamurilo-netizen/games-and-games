# CagePulse MMA 4.20.0 — Elencos das ligas, aviso do assistente e arte de lenda

Versão 4.20.0, código 279. Base `170db14c` (4.19.0).

## Pedidos do dono e o que entrou

| Pedido | O que mudou |
|---|---|
| Ver o elenco de outras organizações, os principais e as promessas | Tela **Elencos**, no menu e no Mundo, por organização e categoria |
| Assistente avisar quando der para assinar com alguém de fora | Aviso semanal na caixa de entrada e na agenda do assistente. O empresário precisa de um assistente contratado |
| Arte de lenda nos aposentados | Cartaz dourado, placa e selo na ficha e no Legado |
| Aviso de recusa ficava tempo demais | Dura de 0,9 a 1,9 s e sai com um toque |
| Retratos mais fiéis às etnias | 117 países ganharam origem própria de rosto e nome |

## Luta

- **Luva no vazio:** na volta de um soco esquivado a mão passava por dentro do rosto. Agora volta por cima ou fica na frente. `strike_path` foi de 66 falhas para 0.
- **Soco no corpo:** o joelho cede 5,6 cm (eram 2,2). `tranco` passa.
- **Costela antes da bacia:** a onda do golpe no corpo corre na ordem certa. `resposta-impacto` passa.
- **Jab:** chega com o cotovelo em 130 graus. `distancia-soco` passa.

## Em aberto

- `arcos`: no 3D a mão do reto chega a 2,23 a 2,25 da cabeça, para um piso de 2,32. Mudar `_spatial_reach` não altera, porque o quadril compensa.
- `contato-3d-30`: o gancho entra 0,245 na superfície a 30 Hz. A 60 Hz passa.
- `rebolado`: quadril sobre os pés acima do limite na guarda.
- Dez anos: o presidente passa. No empresário o top 5 cai 3,1 pontos, para um limite de 3,0.
- As fotos que o dono mandou para modelar atletas não foram achadas.
- Sem teste em celular.

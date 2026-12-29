# Podium 2.6

Base: 2.5.0 em `52471e5f` (PR #333), que já trazia a primeira etapa de [Podium 2.0](podium-2.0.md): regras por edição, repescagem, recordes e memória. A 2.6 junta por cima as frentes de confronto e de atletas. **231 provas de 54 esportes.**

## O que entra
- **Esgrima**: florete e sabre, com prioridade de ataque, luz branca, ponta em linha e a frase de armas narrada. A janela do toque duplo da espada é a da 2.5.
- **Lutas**: greco-romana, com suplê, quadril, cintura e arrastão. Boxe, taekwondo, judô e luta nas categorias de peso de 2028.
- **Tiro esportivo** refeito: respiração, coração, gatilho em dois estágios e vento nos 50 m. Entram carabina três posições, tiro rápido, pistola 25 m e equipes mistas.
- **Duplas** masculinas, femininas e mistas no tênis, no tênis de mesa e no badminton.
- **Atletas**: deslize, giro e soltura de peso, disco e martelo; guarda do boxe na altura do queixo; cortada, saque, handebol e dardo com movimento captado.

## Escolhas na junção
- O arremesso do peso usa `Arremessos`, que liga o giro à soltura. As poses da 2.5 (`shot_keys`) ficaram no código, com o teste delas.
- O comando guardado da 2.5 (`Ctl.Command`) vale para as três armas.

## Conferir
`tournament_test`, `percurso_test`, `recordes_test`, `reading_test`, `roster24_test`, `limb_path_test`.

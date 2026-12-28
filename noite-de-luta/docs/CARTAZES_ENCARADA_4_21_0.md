# CagePulse MMA 4.21.0 (versionCode 281) — Cartazes com atletas 3D, encarada filmada, estatísticas e scouting

Base `bc9ee4c8` da 4.20.0. Em andamento: o que falta está na [PASSAGEM.md](PASSAGEM.md).

## Cartaz de cada noite

- `NightArt.of` lê o que a noite é (cinturão, revanche, rixa, cidade, países) e devolve sempre o mesmo plano para o mesmo evento, sem usar o sorteio da carreira.
- São dez fundos e nove composições: encarada, coluna central, nomes nas laterais, nome gigante, corte na diagonal, impressão em retícula, preto e branco sobre cor viva, principal e co-principal, e moldura.
- `NightFigure` fotografa o boneco 3D da luta em estúdio (perfil, frente ou guarda), uma vez, com fundo transparente. Cinco tratamentos de cor.
- "Ver cartaz" na página do evento abre a peça inteira.

## Encarada filmada

- `FaceoffFilm` é uma cena 3D de 17 segundos: os dois entram, param cara a cara com o dirigente no meio, cada um tem seu close e o jeito dele (`Signature.habit`), e os dois viram para os fotógrafos.
- Com rixa quente há um empurrão e o dirigente separa.
- Os atletas ficam descalços e sem luvas, na altura da ficha. A cena sai só do instante pedido, então repete igual.

## Estatísticas e scouting

- `FightSplits`: recortes por golpe, nível do adversário e fase da luta, momento recente, projeção do encontro em 15 minutos e quem luta parecido. Mapa da categoria em `StatMap`.
- `ScoutDossier`: raio X contra o top 15, próximos anos, leitura de luta e mapa de alvos.

## Luta

- O quadril da guarda ganhou freio (`SETTLE_BRAKE`), o reto para antes de entrar na cabeça e o gancho não passa do rosto a 30 quadros.
- Cada escola tem sua guarda de repouso (`GuardRead.HOME`).

## Elite

- Com o elenco cheio, talentos prontos ficavam anos fora do UFC. `Promotions._call_elite` chama até um por mês em cada categoria. Em dez anos de empresário o top 5 foi de 82,8 para 81,0, dentro do limite de 3 pontos.

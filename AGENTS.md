# AGENTS.md — games-and-games

Repositório de jogos do Murilo. Jogos ativos:

- **Noite de Luta** (pasta `noite-de-luta/`, Godot 4.7.2, jogo de gestão de MMA para Android).
  Instruções em `noite-de-luta/AGENTS.md`; leia antes de mexer lá.
- **Cidades Vivas** (pasta `cidades-vivas/`, Godot 4.7.2, mundo aberto isométrico para PC, +18,
  cinco cidades feitas uma por vez). Instruções em `cidades-vivas/AGENTS.md`; leia antes de mexer
  lá. A verificação automática fica em `.github/workflows/verificar-cidades-vivas.yml`.
- **Work Day** (pasta `work-day/`, Godot 4.7.2, gestão de escritório em 3D para PC, +18: você é
  o chefe de uma agência, de um escritório de advocacia ou de uma central de atendimento).
  Instruções em `work-day/AGENTS.md`; leia antes de mexer lá.
- **Podium** (pasta `podium/`, Godot 4.7.2, jogo de olimpíadas para PC com 152 provas de 49 esportes,
  marca fictícia "Jogos Mundiais 2028"). Instruções em `podium/AGENTS.md` e estado em
  `podium/HANDOFF.md`; leia antes de mexer lá. A verificação automática fica em
  `.github/workflows/verificar-podium.yml`.
- **Filmdom**, antes Claquete (pasta `claquete/`, Godot 4.7.2, simulador do mundo do cinema para PC). Instruções em
  `claquete/AGENTS.md` e design em `claquete/docs/GDD.md`; leia antes de mexer lá. A verificação automática
  fica em `.github/workflows/verificar-claquete.yml`.

## Regras gerais

- O dono escreve em português do Brasil. Responda, comente PRs e escreva commits em pt-BR.
- Trabalhe num branch próprio e abra PR para a `main`. Não faça force-push em branch dos outros.
- Há muitos branches antigos (`claude/*`, `codex/*`, `backup/*`) de outros jogos e tentativas
  passadas. Não junte nenhum deles sem o dono pedir.
- Não coloque chaves de assinatura, senhas ou APKs novos no git. APKs e a chave de teste ficam
  fora do repositório.

# 32. Regras de realismo do mundo aberto

Um resumo das regras que tornam o mundo aberto realista, valendo para todo sistema.
Serve como checklist de revisão em todo PR que mexe no mundo.

## 32.1 Nada surge, nada some

- **Sem "spawn"**: ninguém e nada aparece do nada perto do jogador. Pessoas saem de casa,
  carros saem de garagens e estacionamentos, entregas vêm do depósito (cap. 21.11).
- **Sem "despawn"**: ninguém some quando o jogador vira a câmera. Quem saiu da vista
  continua o caminho na camada de simulação certa (cap. 7.3).
- **Mortos ficam mortos**: um morador que morre não volta; a vaga de emprego abre, a casa
  fica com a família ou vai à venda, o túmulo existe no cemitério.
- **Objetos ficam onde foram deixados** até alguém mexer (cap. 18.1, 23.5).

## 32.2 Tempo coerente

- Tudo leva o tempo que leva (cap. 20.7): viagem, cozinhar, consertar, curar, construir,
  crescer cabelo, engordar, a obra do prédio, a investigação da polícia.
- Comércio abre e fecha no horário; fim de semana é diferente; feriado muda a cidade.
- A notícia de um crime demora para chegar (fofoca, jornal do dia seguinte).

## 32.3 Causa e consequência

- Todo acontecimento tem causa na simulação (cap. 19.6).
- Toda ação do jogador deixa rastro em quem viu, no lugar e nos sistemas (cap. 20.6).
- A reputação acompanha o jogador de bairro em bairro e de cidade em cidade, com a
  velocidade da fofoca e da mídia.
- Economia reage: roubos fecham lojas, guerras de facção derrubam aluguéis, a obra
  valoriza o bairro.

## 32.4 Limites físicos e humanos

- Personagem cansa, sente fome, sono, dor e medo; carrega o que cabe; corre o que o
  fôlego deixa; erra a mira quando ferido ou bêbado.
- Carro gasta combustível, quebra, bate de verdade; avião precisa de pista e brevê;
  barco precisa de água funda.
- Ninguém sabe o que não viu nem ouviu: NPCs e polícia agem pelo que perceberam
  (cap. 2.5, 4.9).

## 32.5 Coerência visual

- Interior bate com a fachada (cap. 14.7); o que está aceso tem alguém; o que está
  quebrado foi quebrado por algo.
- Clima e hora mudam tudo de forma consistente (cap. 22).
- Pessoas vestidas para o lugar, a hora, o clima e a classe.

## 32.6 Sem conveniências que quebram a ilusão

- Sem marcador mágico sobre a cabeça das pessoas por padrão (opção de acessibilidade).
- Sem carro "da missão" que aparece do nada, sem polícia que esquece o crime após 30
  segundos, sem loja que reabastece em um segundo.
- Atalhos permitidos são os que existem na vida: táxi, ônibus, avião, dormir, delegar
  para um empregado (cap. 13.8).

## 32.7 Testes que guardam o realismo

| Teste | O que confere |
|---|---|
| `check` | ninguém criado sem morador por trás, interiores coerentes, colisão, serviços por bairro, `ActionGate` |
| `sim_test --dias=30` | variedade de acontecimentos, causas válidas, economia estável, ninguém preso |
| `play_test` com "dia comum" | um dia inteiro vivendo normal (cap. 28.5) com coisas que valem a pena acontecendo |
| `preview_*` | fotos por hora, clima, cidade e andar, para revisão visual |

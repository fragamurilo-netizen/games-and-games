# 26. Animações para tudo

Regra do dono: **tudo que existe como possibilidade tem animação, e tem gente fazendo.**
Se o jogador pode mergulhar, há moradores mergulhando; se há trilha, há gente na trilha.
Base técnica no cap. 7.1. Este capítulo é o catálogo.

## 26.1 Regras

1. **Possibilidade = animação = NPC fazendo.** Nenhuma ação do jogador fica sem moradores
   que também a façam (pela agenda, pelo gosto e pela profissão), e nenhuma ação existe
   sem animação própria de entrada, ciclo e saída.
2. **Variação**: cada ação tem pelo menos 3 variantes (jeito de quem é idoso, atleta,
   desajeitado; com pressa, cansado, bêbado) e se adapta ao corpo (retarget, cap. 7.1).
3. **Contato real**: mãos e pés presos ao que tocam (IK), sem atravessar objetos.
4. **Ambiente**: na água, no frio, na chuva, no escuro, a animação muda.

## 26.2 Catálogo por área (meta total ~2.400 clipes base + variantes)

**Água**
- Nado: crawl, peito, costas, borboleta, cachorrinho, boiar, nadar debaixo d'água,
  virar, cansar, afogar, ser resgatado e resgatar (rebocar, carregar até a areia).
- Mergulho: pular do píer (de pé, de cabeça, bomba, mortal), entrar no mar correndo,
  furar onda, mergulho livre (descer, equalizar, subir sem ar), mergulho com cilindro
  (equipar, nadadeiras, sinalizar, pegar objeto no fundo).
- Surf, bodyboard, stand-up, caiaque, jet ski, lancha (pilotar, amarrar, ancorar,
  pular do barco), pesca de linha, rede e arpão, catar caranguejo no mangue.
- Na praia: estender canga, montar guarda-sol, passar protetor (em si e em outro),
  deitar de bruços e de costas, castelo de areia, enterrar alguém na areia, frescobol,
  altinha, vôlei, correr na areia fofa (mais lento), tirar areia do pé.

**Natureza e aventura**
- Trilha: caminhar com mochila e cajado, subir e descer pedra (mãos e pés), atravessar
  rio pisando em pedras, escorregar na lama, cair, descansar, beber água do cantil,
  tirar foto da vista, se perder (olhar em volta, voltar).
- Camping: montar barraca (estacas, varetas, lona), fazer fogueira (juntar lenha,
  acender, soprar), cozinhar no fogareiro, sentar em roda, violão, deitar no saco de
  dormir, acordar com frio, desmontar.
- Escalada e rapel (equipar, ancorar, descer), parapente (correr, decolar, voar, pousar),
  caverna (agachar, rastejar, lanterna, corda), cachoeira (banho debaixo da queda, pular
  do alto no poço), pescaria no rio, observar pássaros com binóculos.
- Montaria completa (cap. 15.2), cuidar do cavalo, laço, ordenha, plantar e colher.

**Cidade e cotidiano**
- Todas as profissões (cap. 25) com 3 a 6 ações cada.
- Casa: cozinhar por etapas, lavar louça, estender roupa, passar, varrer, passar pano,
  arrumar a cama, trocar lâmpada, consertar torneira, dar banho no cachorro, cuidar de
  bebê (dar mamadeira, trocar fralda, ninar), cuidar de idoso.
- Rua: esperar o ônibus, se segurar em pé no ônibus em movimento, pular a catraca,
  pegar táxi, empurrar carro que não pega, trocar pneu, abastecer, estacionar de ré.
- Social: todas as interações do cap. 20, danças do cap. 5.4, conversas com gestos.

**Esporte e lazer**: os ~120 minijogos do cap. 15 com animação completa: sinuca
(mirar, giz, tacada, comemorar), futebol (chutar, driblar, cabecear, defender,
comemorar, xingar o juiz), corrida, academia por aparelho, luta (cap. 16).

**Corpo e estado**: andar e correr em 12 estilos, mancar por região ferida, bêbado,
drogado (por substância), com frio, com calor, com fome, chorando, rindo até perder o
ar, vomitar, desmaiar, levantar do chão, morrer (com ragdoll ativo), carregar e ser
carregado.

**Íntimo (só adultos)**: beijo, abraço, carícias, deitar juntos, cenas do cap. 5.3
(realistas e não explícitas), dormir de conchinha, acordar junto.

## 26.3 Gente fazendo

- Cada atividade do catálogo tem um **público de moradores** pela agenda e pelo gosto:
  trilheiros no domingo de manhã na Serra Azul, campistas no feriado, mergulhadores no
  Litoral Sul, pescadores de madrugada no píer, crianças (com responsáveis) na piscina do
  clube, idosos na hidroginástica, casais no pôr do sol.
- O diretor da cidade (cap. 19.2) garante que o jogador **veja** essas possibilidades
  acontecendo ao passar pelos lugares certos, sem inventar gente (cap. 21.11).
- Ver alguém fazendo é o convite: aproximar e usar a roda de interação oferece "fazer
  junto" (cap. 15.4).

## 26.4 Produção das animações

- Captura própria (cap. 7.1) organizada por sessões temáticas (água em piscina, trilha
  em parque, cozinha em casa), com lista de clipes deste capítulo.
- Ações na água usam captura em seco + procedural (flutuação, arrasto, ondas) para
  dispensar captura submersa.
- Catálogo em `data/anims/*.json` com camada, máscara, pontos de contato e variantes;
  o `check` acusa qualquer ação do jogo sem animação ou sem NPC que a faça.

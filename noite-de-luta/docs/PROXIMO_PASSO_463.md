# Prompt para continuar o CagePulse MMA depois da 4.62.0

Copie tudo abaixo da linha e cole para o próximo colega.

---

Você vai continuar o **CagePulse MMA**, jogo de MMA em Godot 4.7.2, na pasta `noite-de-luta/` do repositório `fragamurilo-netizen/games-and-games`. Trabalhe e responda em português do Brasil. Parta da `main` na versão **4.62.0 (código 326)** ou da mais nova que houver. Faça sua própria branch e um PR.

**Antes de editar, leia:** `AGENTS.md`, `noite-de-luta/CLAUDE.md`, `noite-de-luta/AGENTS.md` e o topo de `noite-de-luta/docs/HANDOFF.md`.

## O que o dono quer

Um salto grande, e não retoques. A referência é o **UFC Undisputed 3** em gráficos, ritmo e jogabilidade, com atletas iguais aos de verdade em rosto, corpo, altura, envergadura, cabelo, calção, guarda e jeito de lutar. Ele colou críticas ao UFC 6 para o jogo **não repetir** estes erros: golpe sem custo, bloqueio que quebra em dois ou três socos, golpe que atravessa sem registrar, deslize depois da esquiva, chute alto à queima-roupa, chão reaproveitado, carreira sem pesagem e encarada, placar espalhado, luz estourada e som de estalo repetido. **Não crie flow state nem poder especial.**

## O que já está pronto na 4.62.0 (não refaça)

- Passo de luta refeito, com pé, joelho e bacia medidos por `tools/andar_probe.gd`.
- Dano acumulado, sequência repetida com custo e estalo só no golpe cheio (`abuso_jogo_probe`, `dano_ritmo_probe`). `toque_probe` mede se o golpe que conta encosta.
- Suor, falta de fôlego, olhar, pescoço, cabelo, barba e pele dos atletas reais.
- Saída do canto, resultado no meio do octógono, comemoração própria de cada lutador e a opção Apresentação na luta rápida.
- No chão, quem apanha se fecha em casulo e quem bate olha para o alvo.
- Placar maior com placa escura.
- Windows só em 3D (`AppSettings.only_3d()`), com três câmeras, e imagens 3D dos atletas guardadas em `user://elenco3d`.
- Já existiam antes: clinch e solo no analógico com níveis amador e pro (`AppSettings.pad_level`), ground and pound até o árbitro parar e parada médica por corte.

## O que fazer agora, nesta ordem

**1. Corpos e rostos de verdade no PC.** É a maior distância para o Undisputed 3. Hoje o corpo é montado por código a partir de medidas, o que custa de 300 a 550 ms por atleta e deixa os rostos parecidos demais.
   - Faça uma malha de PC mais densa na cabeça, nas mãos, nos pés e nos ombros, com mapas de relevo e de poros próprios. Mantenha o esqueleto atual para não perder as animações.
   - Comece por 20 atletas muito conhecidos e compare cada um lado a lado, de frente, de perfil e em três quartos.
   - Guarde a malha pronta em disco só para quem vai lutar. Assar os 2.404 atletas ocupa gigabytes e não compensa.
   - Pronto quando: um jogador reconhece os 20 sem ler o nome, e a luta começa sem montagem visível.

**2. Elenco dentro do pacote do Windows.** `tools/assar_elenco.gd` já gera as imagens da seleção em `data/elenco3d` e foi testado com o campeão de cada categoria.
   - Rode com os 16 primeiros por categoria, exporte com `tools/export_windows.py` e abra no PC do dono.
   - Confira nesse PC se o nome do arquivo calculado bate com o do pacote, a taxa de quadros e as três câmeras. Nada disso foi medido com placa de vídeo.

**3. Animação por lutador.** Hoje todos dividem a mesma base de movimento.
   - Crie de 8 a 10 perfis de movimento: boxeador baixo, kickboxer alto, wrestler, karateca de base larga, muay thai, canhoto de contragolpe e outros. Cada um precisa de guarda, passada, balanço de cabeça, recuo e ritmo próprios.
   - Ligue os perfis aos atletas reais pelos dados já existentes, com golpes de assinatura.
   - Pronto quando: dois lutadores em silhueta são distinguíveis só pelo jeito de andar.

**4. Impacto com resposta física.** O golpe encosta, mas o corpo atingido ainda responde pouco.
   - Cabeça, tronco e perna devem reagir conforme a direção, a força e o ponto de contato. Inclua tropeço, perna que cede com chute baixo, guarda empurrada pelo golpe bloqueado e queda diferente para cada nocaute.
   - Chute alto à queima-roupa deve virar joelhada ou sair fraco.
   - Pronto quando: `toque_probe` e `corpos_probe` passam e não há duas quedas iguais seguidas em dez nocautes.

**5. Chão e clinch com mais transições.** Acrescente passagem de guarda em etapas, raspagem, disputa de mãos, postura na guarda, grade para levantar e ground and pound com variação de peso. Cada etapa precisa de uma defesa jogável e de tempo de reação legível.

**6. Transmissão.** Ajuste corte de câmera, reprise, luz da arena, público e narração para parecer TV. Mantenha a imagem sem azul forçado, sem branco estourado e sem filtro preto e branco.

**7. Carreira.** Confira o que já existe de pesagem e encarada, e leve para o 3D com provocação, reação do público e consequência na luta. Dê variedade às entrevistas.

## Defeitos conhecidos para corrigir

- Microfone e braço do repórter na entrevista depois da luta.
- Mão do árbitro ajoelhado quando o médico entra.
- Ombro e axila da camiseta do vencedor.
- Jab: o joelho afunda um pouco acima do limite na prova `tranco` (5,1 para cerca de 5).
- Queda de duas pernas no peso M77: o antebraço entra até 11 cm no peito em alguns casos.

## Regras que não mudam

- Não suba chave de assinatura, senha nem APK no git. Foto de atleta não entra no repositório, no save nem no pacote.
- Não mexa nos outros jogos do repositório. Saves antigos precisam continuar abrindo.
- Não afrouxe limite de prova nem desligue teste para passar. Conserte a causa.
- Se mudar a simulação, rode `tools/world_fingerprint.gd` e grave de novo só quando a mudança for de propósito.
- Mudou a aparência do retrato, suba `Portraits.VERSION`. Classe nova exige importar e rodar `python3 tools/gen_screen_warmup.py`.
- Texto novo passa por `I18n.t`.
- Mostre antes e depois com a mesma luta, semente e câmera. Diga o que não testou em aparelho de verdade.
- Ao fechar a versão, atualize `project.godot`, `export_presets.cfg` e `docs/HANDOFF.md`.

Comece pelo item 1 com três atletas, mostre a comparação e siga para os outros sem esperar entre um item e outro.

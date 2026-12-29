# Corpos e retratos em 2.5

## Referências e limites

A direção de arte usa a distribuição de massa magra por segmento e a variação observada entre atletas de diferentes modalidades como referências de proporção. [Santos e colaboradores](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0097846) publicaram intervalos por sexo e por esporte em 21 modalidades. A variação entre posições no futebol também foi examinada em [uma amostra de jogadores brasileiros](https://scielo.pt/scielo.php?pid=S1646-107X2014000400011&script=sci_arttext). A amostra masculina de futebol tem alcance limitado para outras categorias.

Os coeficientes de forma são escolhas artísticas. O elenco tem identidades próprias. A delegação não define o relevo muscular. A altura, as medidas, os limites de peso e a composição corporal continuam seguindo [as tabelas do projeto](medidas-atletas.md).

## Fluxo dos dados

1. `Physique.calibrate` guarda em `spec.porte.relevo` seis fatores no intervalo de 0 a 1. Ombros, peito, costas, coxas, panturrilhas e abdome variam com a prova e as proporções individuais. O editor recalcula esses fatores quando muda o modelo corporal. A escolha explícita de corpo prevalece sobre a posição.
2. `Physique.role_contours` acrescenta diferenças de função ao montar o time. O ajuste visual deixa intactas as notas físicas e a pesagem. A ausência de `relevo` preserva o contorno anterior.
3. `MhBase._silhouette` desloca a pele uma única vez antes do ajuste da roupa e do cálculo das normais. As curvas do deltoide, tríceps, peitoral, dorsal, abdome e perna dependem dos eixos dos membros. A face interna do braço tem uma zona de transição para a pose de braços cruzados.
4. `athlete_skin.gdshader` usa os mesmos fatores para modular a definição de superfície e a resposta da pele à contração. O nariz, a testa, o contorno orbital e o filtro labial recebem variações próprias de brilho e relevo. `FineHead` varia a ponte nasal, o queixo e o arco do lábio por pessoa e mantém a possibilidade de fechar as pálpebras por completo.

O editor também permite ajustar a base da mandíbula, o arco frontal, a projeção das maçãs e dos lábios, a raiz do nariz e o vinco sob os olhos. O subtom, a oleosidade e o relevo dos poros variam de forma independente. O esforço leva ao rubor e à transpiração conforme o perfil de cada atleta. Os valores artísticos dessas respostas não influenciam o condicionamento.

A chuva incide com mais intensidade na pele voltada para cima. A água acompanha a orientação do braço e pode inverter o sentido do escoamento acima da cabeça. A película se distribui por uma textura ancorada ao corpo e suaviza a normal dos poros. Na resolução em que as gotas se tornam pequenas demais para aparecer com estabilidade, a película continua visível.

## Penteados

O editor ganhou taper baixo, risca curva, franja partida, afro taper, moicano cacheado, bob curto, ondas longas, coque nó, rabo longo, rabo em gomos, trança longa e tranças de boxe. As barbas novas são degradê curto, circular, Verdi, bigode fino e queixo marcado. As chaves anteriores continuam válidas.

Os quatro penteados presos mais longos medem a distância até o dorso durante a montagem. O feixe inteiro contorna a roupa e o trapézio antes do cálculo dos pesos. A corrente segue esse percurso em cada atleta. As tranças de boxe usam duas correntes, uma para cada lado da nuca.

As fitas recebem normais curvas na largura e brilho filtrado conforme a variação de direção por pixel. O comprimento de rabos e tranças se prende ao elástico. As duas bordas da mecha usam o mesmo elo da corrente para evitar aberturas durante o giro. Em planos abertos o material reduz variações menores que um pixel. O resultado ainda depende da resolução e do antisserrilhamento da cena.

## Reprodução

Execute `godot --headless --path . -- --tool=identidade25_test`. O teste percorre oito fichas do Brasil por prova, verifica geração determinística, categorias de peso, diferenças por função e compatibilidade das fichas. Compara a malha de repouso com e sem o relevo, mede o avanço interno do braço e confere articulações, pálpebras, máscaras de barba, normais e vínculos dos penteados. A medição em repouso não cobre interseções em todas as poses animadas.

Para revisão visual, compare a pose de braços cruzados nos 100 m femininos do Brasil, o retrato do sexto atleta do futebol masculino do Brasil e as miniaturas individuais de cortes. O teste sem tela não mede a cobertura dos pixels no vídeo.

O cenário com cabelo longo percorre 150 quadros por penteado em uma atleta brasileira dos 100 m. A sequência combina corrida, giro, chuva e parada. Verifica a distância dos nós da corrente às costas, ao crânio e à cápsula dos braços. A cobertura de pele sob as raízes dos fios pode ser verificada separadamente com `godot --headless --path . -- --tool=cabelos_test --so=rabo_longo,rabo_gomos,tranca_longa,trancas_boxe`. A amostragem por nós não exclui interseções de fios isolados entre duas amostras.

## Apoio e soltura no atletismo

No ciclo de corrida CMU 09_01 usado pelo jogo, o antepé passa próximo ao eixo do quadril nos quadros 5 e 27 de 44. O ajuste usa o relógio da passada para escolher a fase e mantém a velocidade da animação para que os braços e o tronco recebam a intensidade da corrida. A [análise da World Athletics sobre o tempo de contato na velocidade máxima](https://worldathletics.org/download/downloadnsa?filename=4b5bd54f-42ba-4899-9494-8947ee4f8fe4.pdf&urlslug=how-fast-can-a-human-run#page=4) orientou o uso de um apoio breve. A fase exata foi estimada com os ossos da captura local.

No salto em distância e no triplo, o quadril baixa antes do impulso. A posição dos dedos determina o recuo do tornozelo no alvo de animação. O alvo se desfaz nos primeiros instantes de voo. No triplo, o primeiro pouso usa a perna de impulsão, o segundo troca de perna e o último apresenta os dois pés à areia. A preparação usa como referência a [análise tridimensional da última passada](https://worldathletics.org/download/downloadnsa?filename=5ea7964b-d38a-4845-ba3f-768cecbbfd76.pdf&urlslug=3d-biomechanical-analysis-of-the-preparation#page=2) e a [descrição da prova](https://www.worldathletics.org/en/disciplines/jumps/long-jump).

A biblioteca local de gestos capturados inclui o dardo. Para o arremesso de peso foram feitos oito quadros-chave. A palma acompanha o pescoço na preparação, o quadril inicia a rotação e o braço se estende até o instante original de soltura, aos 160 ms. O peso acompanha a orientação da palma de jogadores e rivais. A sequência se inspira na [análise cinemática do arremesso rotacional](https://worldathletics.org/download/downloadnsa?filename=493237d4-6d79-485c-a479-1af7999fae4d.pdf&urlslug=3-d-kinematic-analysis-of-the-rotational-shot#page=1). As poses e os intervalos intermediários são ajustes visuais para a janela de jogo existente.

Execute `godot --headless --path . -- --tool=atletismo25_test`. No Godot 4.7.2, o ensaio fez 346 verificações sem falhas com fichas masculinas e femininas da delegação brasileira. Com velocidade fixa de 9,2 m/s e quatro passos por segundo, o desvio longitudinal médio do antepé em relação ao eixo da raiz no instante marcado caiu de 28,9 para 2,0 cm na amostra masculina e de 34,8 para 6,4 cm na feminina. Essa medida indica a fase da passada. Ela não mede o deslizamento durante todo o contato.

Nos quatro impulsos simulados, com as duas pernas e marcas antes ou depois da borda da tábua, o erro longitudinal da ponta do pé ficou entre 1,0 e 1,8 mm. Na preparação do arremesso, o maior afastamento do centro do peso ao osso do pescoço variou de 14,2 a 14,7 cm nas quatro combinações de atleta e técnica. O teste também verificou a posição inicial do voo e a continuidade da trajetória de referência. As amostras cobrem poses e transições isoladas.

As tranças longas de competição, os rabos presos em seções e os penteados com volume usam as [fotografias da Associated Press em Paris](https://www.thescore.com/news/3050118) como referência visual. As mechas são construídas no motor, sem usar fotos como texturas.

## Braço da raquete e bloqueio

No badminton, a recuperação da esquerda baixa tomada junto ao corpo agora afasta a empunhadura em arco. A correção depende do deslocamento em relação ao contato de referência e da escala do atleta. Começa após a batida e termina em 180 ms. No vôlei, a influência da alavanca sobre as mãos do bloqueio livre cresce entre 2 e 29 cm de elevação e diminui no pouso. O ajuste para receber a bola continua tendo prioridade.

Para repetir a amostra de continuidade, mantenha a ordem das provas. O resultado mudou quando o badminton abriu o lote.

```
godot --headless --path . -- --tool=continuity_test --ev=luta,tenis_m,mesa_m,badminton,squash,volei_m --sd=2 --max=9 --trace
```

Com diagnóstico temporário por quadro no mesmo ensaio, aos 3,130 s do badminton o giro local do braço direito caiu de 144,1° para 35,7° e a distância entre punho e ombro passou de 2,9 para 12,0 cm. A posição do alvo e a do punho em relação ao ombro coincidiram antes e depois no contato aos 3,085 s. Aos 7,067 s do vôlei masculino, o maior giro local entre os ossos medidos passou de 89,4° para 9,5°. O máximo em nove segundos dessa prova ficou em 32,1°.

O teste comum relata picos acima de 60°. Na amostra corrigida, nenhum braço cruzou esse limite nas duas provas. Ainda aparece um giro local de 103,4° na raiz do badminton aos 7,925 s, com deslocamento de 2,1 cm e giro de 5,5° da bacia no mundo. Os resultados são da simulação sem tela a 60 passos por segundo.

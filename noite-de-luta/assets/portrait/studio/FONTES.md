# Retratos de estúdio do CagePulse

As pranchas de `m1.png` a `m7.png` e de `w1.png` a `w7.png` foram geradas para o jogo com o gerador de imagens da OpenAI. São 126 atletas adultos fictícios em roupa de treino, 63 homens e 63 mulheres. Cada prancha contém nove recortes transparentes. Nenhuma foto do elenco ou do aparelho entra nessas pranchas.

O jogo usa as medidas de `scripts/generation/studio_portrait.gd` para encaixar olhos, nariz, boca, cabelo e contorno. O genoma do atleta controla as proporções, e a semente mantém as escolhas entre sessões. Algumas combinações preservam partes juntas, como o bigode com a boca e as tranças com os ombros. É possível reconhecer um mesmo corte de cabelo ou contorno em retratos diferentes.

A partir do cache 90, em Realista, a ficha mostra a foto disponível no aparelho. Sem foto, o elenco real tem o mesmo tratamento de rosto e corpo do estúdio, com as medidas disponíveis da ficha. Trata-se de uma aproximação procedural. A escolha 2D usa sombras simplificadas e menos brilho na pele nas três poses. Nenhuma opção grava a montagem no atleta. O editor permite alterar proporções do retrato de estúdio. Os controles específicos do desenho, como as opções do catálogo de penteados e as marcas de rosto, usam o desenho detalhado. Desfazer essas personalizações restaura o retrato gerado.

## Enquadramento e anatomia

A partir do cache 80, o estúdio substitui as camisetas das pranchas pelo recorte das clavículas de `assets/portrait/poses/athletic.png`, compartilhado com a galeria. As alças e a gola do top seguem a paleta de luta. O motor combina a largura da garganta medida em cada uma das 126 bases com as proporções do atleta, a categoria, o peso natural, os ombros e o trapézio. A sombra do queixo e o tom da pele são calculados depois do encaixe. Os retratos locais permanecem intactos.

A partir do cache 89, a foto quadrada mostra as clavículas, os ombros e parte do peito. A largura dos ombros, o caimento das alças, a musculatura e o contorno dos braços acompanham a constituição e a estatura. O recorte usa a mesma tinta da pose frontal. A luz principal vem do alto à esquerda e o reflexo lateral aproveita o relevo da pele.

Para estudar o enquadramento, o porte das atletas e a direção da luz, a equipe consultou os perfis de [Zhang Weili](https://www.ufc.com.br/athlete/zhang-weili), [Valentina Shevchenko](https://www.ufc.com.br/athlete/valentina-shevchenko), [Jéssica Andrade](https://www.ufc.com.br/athlete/jessica-andrade) e [Kayla Harrison](https://www.ufc.com.br/athlete/kayla-harrison), entre outros. Esses arquivos de referência ficam fora das pranchas.

A escala e a margem superior estão em `Studio.FRAMING`. No meio corpo e no cinturão o compositor desfaz esse enquadramento antes de posicionar a mandíbula sobre o tronco. Os limites do pescoço e do lóbulo seguem curvas independentes.

A geração compensa o tamanho do pixel nas pranchas. A exibição faz uma segunda redução conforme a escala real de tela. O cache conta a textura de anatomia uma vez, mesmo se o jogador visualizar ambos os sexos. A versão de 144 px usa WebP sem perdas. As maiores usam WebP com qualidade de 96,5%.

## Verificação

Com renderização gráfica e pasta de dados de teste, use o comando abaixo na raiz do jogo.

```
godot --audio-driver Dummy --resolution 390x460 --script res://tools/design_shots.gd -- --runner=studio_portrait_runner --out=/tmp/retratos --lote --amplo
```

A galeria de 24 atletas usa a fila de retratos do jogo e seleciona contornos diferentes. As duas amostras de 64 atletas usam sementes consecutivas da sequência de teste. O lote amplo renderiza 8.192 retratos de cada sexo em grupos de 64. O teste compara os pixels da área da face e de uma versão reduzida para 16 × 16 em cinza. Ele mede repetições exatas. Semelhanças visuais e qualidade das emendas precisam de inspeção humana.

O argumento opcional `--editor` abre uma carreira de teste, compara a chave da ficha com a prévia, muda a largura da face, seleciona um formato desenhado e desfaz a última alteração. Para essa verificação, use uma janela de pelo menos 390 × 844.

O argumento `--pesos` adiciona uma grade com as 12 categorias de peso do jogo. Cada linha mantém a mesma pessoa em quatro divisões. Também testa os parâmetros geométricos e de superfície isoladamente em três níveis cada e compara as miniaturas em cinza de 48 px. A diferença de pixels não garante que um observador distinga todas as pessoas. O teste não multiplica parâmetros para estimar um total de identidades.

Para obter `escalas.png`, passe `--runner=portrait_clarity_runner` e uma pasta vazia. A folha compara a versão de 360 px com versões de 216, 112, 72 e 48 px, pelo cache real do jogo. O log mede o erro médio de luminância em relação à imagem de 360 px reduzida por Lanczos. As duas primeiras linhas usam o estúdio procedural e as duas últimas usam o retrato desenhado com personalização.

### Amostra medida com o cache 80

No Godot 4.7.2, o lote padrão de 2.048 sementes por sexo produziu 1.683 combinações de recortes masculinos e 1.945 femininos. Cada grupo usou 18 contornos. Em cada grupo as 2.048 faces deram resultados diferentes, inclusive em cinza a 16 × 16. Em um rosto de cada sexo, 27 parâmetros masculinos e 26 femininos geraram diferenças entre três níveis por parâmetro a 48 px. Esses números medem diferenças de pixels na amostra. A repetição de traços pode ser perceptível e não há estimativa de quantas pessoas um observador distinguiria.

Na grade por categoria a largura cervical aumentou de 6,64% a 10,32% entre as pontas de cada linha. O erro médio de luminância das quatro faces de estúdio a 216 px passou de 1,735 para 1,193 numa escala de 255. A 48 px passou de 7,871 para 2,669.

### Desenho 2D e cache 81

A preferência 2D usa a aparência desenhada, mesmo quando o aparelho guarda uma foto. Mudar a preferência preserva o arquivo e os ajustes do editor. A altura do penteado determina o espaço livre acima da cabeça. O queixo permanece alinhado no quadro. A pesagem usa a mesma cabeça do desenho frontal. Na luta os fios longos ficam presos e o movimento das pontas acompanha os dados do replay. O perfil e a pesagem usam a mesma composição corporal como base para modelar a cintura, os músculos e as sombras.

O teste `--runner=grooming_pairs_runner` gera `perfis.png` com seis atletas fictícios, cada um na ficha, na pesagem e em guarda. As sondas `tools/grooming_probe.gd`, `tools/hair_motion_probe.gd` e `tools/profile_geometry_probe.gd` conferem o catálogo, a fixação e a deformação das mechas e a geometria dos perfis com `--headless --script`.

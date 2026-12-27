# Uniformes de competição

Os moldes usam as medidas e a folga escolhidas no editor. A cor da delegação, os números e os símbolos dos fornecedores fictícios continuam independentes do corte. Os links abaixo documentam características de construção. As peças do jogo usam geometria procedural, materiais do projeto e recortes originais. Nenhuma fotografia, marca ou estampa comercial foi incorporada.

## Referências de construção

| Modalidade | Referência consultada | Aplicação no Podium |
| --- | --- | --- |
| Esqui alpino | O [macacão de competição da Spyder](https://www.spyder.com/products/mens-performance-gs-race-suit-free-blue) combina malha laminada e proteções em braços e pernas. | A manga e a calça acompanham o corpo. Reservas de volume acompanham o lado externo do cotovelo e a frente do joelho. As divisões dos protetores aparecem no relevo. |
| Snowboard | A [calça de duas camadas da Burton](https://www.burton.com/en-us/products/mens-burton-ak-cyclic-gore-tex-2l-pants-100001b-o) tem corte articulado, bolsos de carga e ventilação com zíper. | Calça mais solta, bainha sobre a bota, bolsos laterais com abas e reserva de tecido na flexão do joelho. A jaqueta fecha no punho e a vista do zíper restringe a oscilação do pano. |
| Futebol | A [camisa de partida da Nike](https://www.nike.com/t/chelsea-fc-2026-match-home-mens-nike-dri-fit-adv-soccer-jersey-HNqjjlF7/II2749-453) usa malha aberta nas áreas de maior calor. A [camisa de jogo da adidas](https://www.adidas.com/us/san-jose-earthquakes-25-26-home-authentic-jersey/KH2962.html) usa painéis laterais de tela. | Variação de trama nas laterais e no dorso, com menor intensidade perto da manga. Abertura aparente em função da tração. A cobertura continua opaca. |
| Basquete | A [regata de malha da Jordan](https://www.nike.com/t/jordan-essentials-mens-summer-jersey-sJCLwx) exemplifica o acabamento canelado das cavas e da gola. | Tela mais aberta na regata e no calção. Duas linhas do debrum variam conforme o fornecedor fictício. |
| Ciclismo | A [camisa de estrada da Castelli](https://www.castelli-cycling.com/GB/en/Men/Cycling/Top/Jerseys/AERO-RACE-6-1-JERSEY/p/4233000) usa tela no dorso, zíper e bolsos traseiros. | Trilho e cursor em relevo, ventilação dorsal e três compartimentos no molde curto. As peças longas de inverno têm um acabamento próprio. |
| Natação | O [traje de competição da Speedo](https://speedo.com/en-us/collections/men-racing/products/mens-fastskin-lzr-pure-valor-2-0-jammer-purple-blue-815861007) emprega emendas planas coladas. | Faixas de união de baixo relevo, bainha de menor espessura e menos pespontos aparentes. |
| Judô | O [judogi de competição da KuSakura](https://www.kusakurashop.com/products/judogi-jacket-ijf-competition-white-jofc) distingue trama em grão de arroz e losangos. O [modelo Shiai da Mizuno](https://emea.mizuno.com/eu/en/shiai/HY0180101.html) ilustra costuras de reforço. | Mantidas as tramas separadas nas abas e na parte superior do casaco. A camada dupla na frente da calça agora altera a geometria e a liberdade do tecido ao redor do joelho. |

## Comportamento e verificação

A função `Kits.make` produz as medidas do molde e as propriedades do tecido. Nas provas de neve, `winter_cut` vale 1 no esqui e 2 no snowboard. Em `Garment.build`, cada vértice recebe um limite de movimento e uma margem até a pele. As peças usam a simulação de tecido existente. As proteções, bolsos e zíperes combinam o perfil da peça com relevo no material. Não há colisores independentes nos bolsos ou cursores.

As tramas finas usam a projeção do molde em pixels para sumir à distância. A malha de ventilação altera cor, rugosidade e normal com a tensão do tecido. O cálculo exclui as áreas identificadas como estampa e escudo.

- `godot --headless --path . -- --tool=garment_fit_test` mede a margem no cotovelo e no joelho, exercita os extremos do ajuste e verifica os dados da malha em repouso.
- `godot --headless --path . -- --tool=proportions_test` confere combinações de delegação e uniforme.
- `bash tools/run.sh --foto fabric_motion_test` requer Vulkan para medir o movimento da camisa e do calção em campo e na quadra.
- Ao conferir imagens de `ski_m` e `snow_f`, observar punhos, joelhos e bainha sobre a bota durante a flexão. Para `fut_m` e `basq_f`, comparar vista próxima e de transmissão para verificar se a trama perde contraste antes de cintilar.

As dimensões dos reforços, espaçamentos e coeficientes de absorção do jogo são parâmetros artísticos de simulação. As referências descrevem a construção das peças e não fornecem uma calibração física desses valores.

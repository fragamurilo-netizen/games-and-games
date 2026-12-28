# Atletas e apoio no piso · 2.4

## Identidade

As fichas geradas guardam a altura em milímetros, enquanto a apresentação continua em centímetros. A pesagem das categorias com limite de massa conserva o arredondamento e os limites anteriores. As distribuições de estatura continuam dependendo da prova e, nos esportes coletivos, da posição.

O molde desloca o ponto de maior volume do braço e do antebraço sem alterar a articulação. O retrato recebe diferenças discretas entre as duas faces nas maçãs do rosto, no nariz, na mandíbula e na lateral da bochecha. Fichas antigas recebem valores neutros para os campos ausentes. Nenhum desses ajustes usa o país como critério.

A geração também pode escolher dez alternativas de penteado e oito de barba que antes ficavam disponíveis somente no editor. O acabamento usa sorteio independente da partida. Um parâmetro de cor por pessoa varia o tom de mechas e fios da barba, com fios claros modulados pela idade. O material aproxima as variações pequenas da cor média à distância.

## Pele das mãos e dos pés

O arquivo `assets/texturas/extremidades_4k.png` contém um campo de alturas periódico de 4096 × 4096 amostras. Ele descreve cristas, sulcos, bifurcações e pequenas depressões. É um detalhe procedural compartilhado sobre a malha articulada. A fase varia por atleta. As unhas têm máscara própria. A pele clareia e perde parte do relevo nas zonas sob pressão.

O primeiro atleta carrega o mapa para o perfil gráfico atual e gera os mipmaps uma vez. O formato R8 usa um byte por amostra. A tabela indica o tamanho teórico dos dados da textura com os mipmaps, sem incluir a importação, o alinhamento do dispositivo ou cópias temporárias.

| Perfil | Lado | Dados aproximados |
| --- | --- | --- |
| Baixo | 1024 | 1,33 MiB |
| Médio | 2048 | 5,33 MiB |
| Alto e superiores | 4096 | 21,33 MiB |

Para regenerar o campo, execute `python tools/content/gerar_extremidades.py` com NumPy e Pillow instalados e reimporte o PNG no Godot. O jogo usa o recurso pronto.

## Contato

O apoio considera o ponto mais baixo entre o calcanhar e a frente de cada pé, com orientação da pose final. Em modalidades que usam `Impacto`, a altura do salto, a velocidade vertical e a massa estimada influem nos efeitos de aterrissagem. O deslocamento abrupto de reinício limpa o histórico de impacto.

Nos tatames e no tablado de solo e fita, a depressão segue o eixo de cada pé. A espuma cede com a carga e volta por uma mola criticamente amortecida. A malha do atleta acompanha a compressão dos apoios com deslocamento de até 18 mm. O ajuste é visual. A posição dos ossos que alimentam o contato e a altura oficial da prova ficam preservadas. A areia e a água mantêm seus próprios sistemas.

## Verificação

Com os recursos importados no Godot 4.7.2, execute na pasta do projeto.

```sh
godot --headless --path . -- --tool=atleta24_test
godot --headless --path . -- --tool=anatomy_test
godot --headless --path . -- --tool=surface_contact_test
```

O teste de atletas passou em 805 verificações. Nas 384 fichas da amostra brasileira de 100 m e solo, houve 251 alturas, 41 cortes e 14 opções de barba, incluindo ausência de barba. No ensaio de aproximação vertical a 4 m/s, o deslocamento da malha foi 7,93 mm a 30, 60 e 120 Hz. O teste verifica também a recuperação, o afastamento do piso, a geometria do retrato e a estabilidade das articulações.

Os testes de anatomia e de superfície passaram sem falhas. A inspeção visual do editor em Vulkan, a 1440 × 810, cobriu o cabelo, a barba e o dorso da mão. Alguns contornos de mechas ainda ficam serrilhados em primeiro plano. A resolução 4K refere-se ao mapa de relevo. O efeito de compressão foi medido no ensaio controlado, sem validação biomecânica externa.

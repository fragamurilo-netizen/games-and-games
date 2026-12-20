# Ensaio de estúdio

As quatro pranchas transparentes deste diretório são arte original produzida com o gerador de imagens da OpenAI para Cage Pulse. Elas representam atletas fictícios adultos de MMA em roupa de competição. Os arquivos não contêm retratos pessoais nem fotografias dos atletas do jogo.

Cada prancha tem 1.254 × 1.254 pixels, com quatro recortes de 627 × 627. Na linha de cima ficam os homens, na de baixo as mulheres com top esportivo. Na primeira coluna fica a postura de meio corpo e na segunda a pose com cinturão. O enquadramento de rosto reaproveita a primeira coluna para manter os mesmos ombros e clavículas. A prancha `athletic.png` é compartilhada com a composição das miniaturas de rosto.

| Arquivo | Postura de meio corpo |
| --- | --- |
| `lean.png` | Guarda com punhos elevados |
| `athletic.png` | Braços nas laterais |
| `compact.png` | Luvas encostadas à frente do abdômen |
| `power.png` | Braços cruzados |

`scripts/ui/components/studio_pose.gd` usa o avatar da ficha ou do rascunho do editor e a mesma textura de rosto em todos os ângulos. A estatura, a massa, as proporções, as cores do uniforme e uma semente própria determinam o enquadramento e a composição. Em `studio_pose.gdshader` os ajustes do corpo são regionais. O rosto só recebe escala uniforme, rotação e iluminação. Os recortes corporais podem se repetir.

### Variações visuais

* O peso habitual, a altura e as proporções salvas definem o porte. A diferença entre envergadura e estatura altera a posição de cotovelos e punhos. A forma do braço varia em torno do próprio eixo. A inclinação da pelve, altura das costelas, distribuição de volume e flexão dos cotovelos também respondem ao genoma. Cada atleta tem um ajuste de altura e distância das luvas. Os campos de composição do editor modulam tórax, cintura, quadril, antebraços e trapézio.
* Força e potência modulam discretamente o volume muscular aparente. Definição e gordura alteram relevo e sombras locais. As luvas e a placa usam áreas rígidas, enquanto o couro acompanha a cintura. A orientação leva em conta a guarda e permanece estável nas três fotos.
* A composição do rosto usa o genoma, a forma das maçãs, o volume dos músculos da mandíbula, idade, sardas e pintas. A linha do cabelo e a cor dos fios acompanham a idade atual. O envelhecimento altera a superfície sem sortear outros olhos ou outro crânio. As calotas de cabeça raspada se estendem até as têmporas. Tranças de boxeadora e box braids usam pontos separados para a raiz na cabeça, o início do feixe atrás de cada orelha e a queda sobre o ombro. Os recortes vêm das mesmas pranchas femininas do estúdio. A cor, o comprimento e os fios de contraste vêm do penteado na ficha. As pontas ficam atrás da luva elevada e do cinturão. Os recortes de cabelo do desenho têm tratamento próprio.
* Essas relações são escolhas visuais do jogo, sem valor de avaliação física. O estúdio projeta as tatuagens da ficha sobre as áreas de pele visíveis em cada pose. Os detalhes de cabelo, barba, tinta e uniforme são aproximações e podem diferir do desenho na luta.

O cinturão é um acessório do ensaio. A tela da ficha só o usa no cartaz de um campeão vigente. O ensaio não altera títulos, atributos, fotos armazenadas ou a aleatoriedade da carreira.

**Salvar PNG** renderiza a pose atual em 1.080 × 1.350 com o fundo de estúdio, sem a interface. A imagem só é gravada no local escolhido, com um seletor de arquivo do sistema onde houver suporte ou o seletor do Godot. Não há envio pela rede. O mesmo vale para a prévia de uma edição ainda sem salvar.

## Verificação

Executar no diretório do projeto com Godot 4.7.2. A primeira chamada valida as quatro pranchas e a separação entre avatar e foto em ambos os estilos, sem abrir a janela. As duas seguintes geram galerias comparáveis de todas as categorias de MMA em ambos os estilos, exercitam a ficha e o editor e verificam a gravação e releitura dos PNGs pixel a pixel. A opção `--anatomy` gera `proporcoes.png`, uma prova controlada com duas identidades e quatro configurações por pessoa. A mesma chamada produz `cortes.png`, com 12 combinações de cortes e tons de pele. Com `--cohort`, a verificação usa os três atletas da divisão M77 da safra 1478, de 2D e de estúdio, e grava `coorte.png`. Com `--braids`, a divisão F57 da mesma safra verifica o penteado e gera `trancas.png`. Para gerar a galeria alternativa de extremos de pigmentação e estatura, omitir a opção `--divisions`. A interação manual com o seletor do sistema fica fora do teste automatizado.

```sh
godot --headless -s res://tools/design_shots.gd -- --runner=studio_pose_runner
godot --audio-driver Dummy --resolution 390x844 -s res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/poses-telefone --divisions --anatomy --editor --png
godot --audio-driver Dummy --resolution 1280x720 -s res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/poses-pc --divisions --anatomy --editor --png --pc
```

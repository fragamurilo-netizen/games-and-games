# Atletas em cena na 4.51.0

## Como comparar

A referência é a 4.50.0 em `4350611`. Use o Godot 4.7.2 e os mesmos atletas fictícios, câmera, instante, qualidade e renderer nos dois projetos. O retrato pode terminar de carregar depois de uma troca de tela. Antes de comparar cabelo ou barba, confirme o corte na saída de `cabelo_3d_sheet`. As telas de seleção e de luta podem vestir o mesmo atleta com kits diferentes.

O primeiro ensaio mostra a pele em repouso sob a luz da luta. Na segunda linha, examine o lado de dentro da escápula. O segundo ensaio aproxima a lente na apresentação. O terceiro mostra a musculatura durante a troca. Os comandos de imagem precisam de uma tela.

```sh
godot --audio-driver Dummy --fixed-fps 60 --resolution 410x520 --script res://tools/cabelo_3d_sheet.gd -- --out=/tmp/corpo.png --qualidade=1 --semente=7 --n=4 --cams=frente,nuca --suor=0.11 --reto --zoom=0.304 --abaixo=1.52
godot --audio-driver Dummy --fixed-fps 60 --resolution 960x540 --script res://tools/apresentacao_3d_probe.gd -- --q=1 --out=/tmp/cantos
godot --audio-driver Dummy --fixed-fps 60 --resolution 960x540 --script res://tools/luta3d_filme.gd -- --dir=/tmp/luta --de=4.9 --ate=12.95 --semente=18 --cada=3 --qualidade=1 --diario
```

Para repetir a apresentação vertical, use `--resolution 390x630` e passe `--div=F57` depois de `--`. Para usar a lente com leitura de profundidade no PC, escolha `--rendering-method forward_plus` antes de `--script`, habilite Cinema e selecione qualidade 2 ou 3. A comparação entre renderizadores deve ser feita à mesma distância.

## O que procurar

**Forma e postura.** Na 4.50 a borda inferior do peitoral chegava a dobrar sobre as costelas. Alterar só o brilho deixava a quina na silhueta. Em `human_shape.gd`, a passagem do peitoral para o úmero e para o esterno recebeu uma distribuição própria. O volume da clavícula, do tríceps, da lombar e da panturrilha acompanha a massa e a cobertura da pele. O cálculo de medidas continua depois das correções locais. No dorso, uma marca do molde de braços abertos continuava escura quando o braço avançava. O material agora reduz a oclusão e a inclinação da mesma área conforme a escápula se desloca.

**Pele.** A luz do teto produzia um clarão largo e uniforme nos ombros. Em `human_skin.gdshader`, as áreas de oleosidade alteram a rugosidade e a parcela de luz que volta em um reflexo estreito. Pele seca, suor fresco e sangue seco conservam respostas diferentes. A contribuição da orelha e da asa do nariz depende da direção da luz. A pigmentação usa o espaço do molde, e a largura de um pixel nesse espaço determina quando tirar o detalhe fino. Na troca de plano, observar se as pintas ficam no corpo e se o abdome preserva o volume sem cintilar.

**Olhos e cabelo.** No esforço e durante a piscada, confira a luz na córnea, a sombra projetada pela pálpebra e a raiz dos cílios. Na guarda, o sorriso de repouso cede à tensão. A provocação explícita ainda prevalece. Na inclinação do tronco, uma trança podia sair pela frente do ombro. A restrição agora acompanha a orientação das costas, inclusive na reprise. Em closes extremos ainda se distinguem segmentos da malha na orelha e na pálpebra.

**Luvas e tecido.** Conferir de perto a borda da fita, a área de contato da luva, a junção dos painéis e a cintura. De longe, o xadrez do ripstop e os poros do couro precisam desaparecer antes de virar pontos intermitentes. Com os dois shaders de equipamento isolados, a contagem de chamadas de desenho e de primitivas foi igual à base nos 20 quadros de M77 e F57. A medição descreve a geometria enviada à GPU. O custo por pixel e os FPS em aparelho real ainda dependem de aferição.

**Câmera.** A luz da seleção preserva os tons de pele de ambos os cantos. A apresentação volta da revista para o nome do atleta com uma lente de 20° e acompanha a posição final da cabeça. O deslocamento no sentido do olhar é menor na tela vertical. O placar com nome e cartel desaparece em conjunto. No controle direto a luta continua com o enquadramento próprio do modo Jogo.

**Apoios no chão.** O volume dos braços mudou o espaço disponível para trocar a pegada. Na guarda e na montada, uma orientação boa no destino podia forçar o ombro no meio do percurso. O jogo agora testa o giro do quadro seguinte antes de aplicá-lo. Se a torção aumentar demais, o cotovelo volta gradualmente ao arco natural, com o punho preso. No teste M77, o excesso máximo de rotação na transição 3→4 da guarda caiu de 1,76 para 0,24 rad, e na transição 2→3 da montada, de 1,75 para 1,57 rad. Os limites da prova são os mesmos.

## Medições locais

| Amostra | 4.50.0 | 4.51.0 |
| --- | ---: | ---: |
| Ângulo máximo entre triângulos na base do peitoral | 179,99° | 58,88° |
| Percentil 95 do mesmo ângulo | 35,18° | 15,88° |
| Dobras acima de 90° em 33.360 medições | 731 | 0 |
| Erro médio do peso estimado pelo volume em 48 atletas | 1,9% | 1,6% |
| Maior erro do peso nessa amostra | 6,4% | 5,3% |
| Flexão média do joelho de apoio em guarda | 51,11° | 46,22° |

A prova do tórax avalia 695 arestas por pose em 16 atletas masculinos, em repouso, guarda e extensão. Usa a malha deformada pelos ossos antes de aplicar o material. Para medir a referência, execute o arquivo da 4.51 por caminho absoluto com `--path` apontando para a cópia importada da versão anterior. A prova de apresentação verifica a projeção da cabeça nos dois cantos e nas duas proporções de tela. As provas de geometria, enquadramento e movimento também rodam sem tela.

```sh
for prova in torax_3d_probe corpo_medidas_probe apresentacao_3d_probe faceoff_pose_probe groom_3d_probe eyelid_damage_probe striking_arc_probe quadril_probe fluidez_3d_probe posturas_probe
do
    godot --headless --path . --script "res://tools/$prova.gd" || exit 1
done
```

# Distância e imagem da transmissão

## O que muda na luta

O motor escolhe a iniciativa, a defesa, o resultado do golpe e o dano. `duel_space.gd` distribui os passos a partir desses dados, da diferença de envergadura, da escola e da condição dos atletas. Um contragolpe aproveita o avanço do rival. Junto à grade, o atleta sem espaço para recuar tenta sair de lado. Uma esquiva confirmada desloca o defensor em profundidade. Uma defesa na guarda ainda oferece contato para a luva.

O palco trava o centro da dupla na extensão do golpe. Isso evita que a câmera mostre um chute acertando o ar quando a simulação muda de região da lona. A pose gravada inclui o deslocamento lateral e pode ser lida nas duas direções do replay. Lances antigos sem `mover` continuam com a divisão anterior da passada. A escala das medições de contato é a unidade interna do esqueleto.

## Perfis da transmissão

As opções valem para a próxima montagem da transmissão. A resolução da cena 3D usa a área do combate em pixels físicos. O placar e as legendas usam a resolução da interface em todos os perfis.

| Perfil | Escala de referência | MSAA 3D | Limite de pixels no celular / PC | Pós-processamento 2D com cinema |
| --- | --- | --- | --- | --- |
| Desempenho | 74% | desligado | 0,52 / 0,90 MP | iluminação dos atletas |
| Equilibrado | 92% | 2× | 1,08 / 1,64 MP | também foco do fundo |
| Alto | 112% | 4× | 1,73 / 2,88 MP | também tratamento de cor |
| Ultra | 142% | 4× | 2,44 / 5,40 MP | também desfoque de nove amostras |

A placa de vídeo e o driver determinam o suporte efetivo a MSAA. Em 3D, o perfil Desempenho mantém as sombras de contato. A partir de Equilibrado, a luz principal também projeta sombra. Alto e Ultra usam filtragem anisotrópica na lona e na grade. Há menos fileiras e refletores nos níveis leves.

O modo automático estima o perfil inicial com base em plataforma, RAM, núcleos de processamento e adaptador gráfico. O PC pode começar em Alto e o celular em Equilibrado. Ultra é uma escolha manual. Em modo automático, duas janelas seguidas de 1,5 s abaixo de 75% da taxa de referência reduzem a resolução interna do 3D. São necessárias quatro janelas acima de 94% para iniciar a recuperação. Essa adaptação não interfere nos passos, nos resultados ou na frequência dos controles.

## Verificação

Executar na raiz do jogo com Godot 4.7.2. A última linha precisa de uma janela com saída gráfica.

```sh
godot --headless --script res://tools/duel_space_test.gd
godot --headless --script res://tools/strike_motion_probe.gd -- --space
godot --headless --script res://tools/fight_quality_test.gd
godot --audio-driver Dummy --resolution 650x360 --script res://tools/fight_quality_test.gd -- --draw
```

A última sonda alterna 3D e 2D, mede a montagem e registra o número de primitivas enviadas em cada perfil. O tempo de montagem varia com a carga do sistema. A sonda não mede autonomia, temperatura ou taxa sustentada em um celular físico.

### Referência local

Na janela de 650 × 360, usando Mesa llvmpipe e o renderizador Compatibility, os quatro perfis enviaram respectivamente 145.692, 255.194, 454.296 e 618.280 primitivas no quadro observado. O primeiro perfil reduziu a contagem em 76,4% em relação ao último. Alterações nas malhas, nos refletores ou na equipe de transmissão também podem alterar essas contagens.

A sonda de distância verificou 48 lances e 96 reproduções entre 30, 60 e 120 Hz. O ensaio de contato com deslocamento de posição verificou 40 técnicas em 480 casos. A maior distância observada ficou em 0,901 unidade do esqueleto para o limite de 0,93 usado pela sonda.

# CagePulse MMA 4.6.0 • Queixo, guarda e queda

Base `4e302e5a` da 4.5.0. O aplicativo Android usa o código 265. A versão do cache de retratos passou para 109. As fichas, os dados de escaneamento, as tatuagens e a persistência da carreira continuam com o mesmo formato.

## Onde conferir

Abra uma ficha com o retrato **Realista**. Compare o perfil do queixo e a abertura do pescoço na base das clavículas. Para ver a animação, abra **Noite de lutas**, escolha a vista lateral ou a espacial e inicie a demonstração. Observe o início de um jab a partir da guarda, o pé de apoio no chute ao corpo, a mudança de peso ao frear e a aterrissagem da queda.

### O retrato

O gerador mede cada lado da mandíbula separadamente na malha que já recebeu o giro e a assimetria. A curva entre o mento e o ângulo mandibular orienta a sombra sob o queixo. O busto passa da nuca ao trapézio usando comprimento, largura, composição corporal e direção da luz. No centro da face, triângulos muito estreitos podem levar a textura a buscar um nível de detalhe que inclui o fundo transparente. O shader limita essa leitura quando ela afeta a opacidade, preservando o recorte externo.

As oito fichas foram comparadas de frente e viradas para cada lado, com o mesmo material de origem. O ajuste se aplica ao estúdio Realista. O estilo ilustrado e as fotos pessoais continuam usando seus próprios caminhos.

### O movimento

O pé livre, a velocidade e a freada controlam a transferência de peso. O tórax acompanha a bacia com um atraso que depende da inércia e do cansaço. Esses dados entram na gravação da luta. A posição em que a luva saiu da guarda serve de origem ao golpe em 2D. A junção dura até 140 ms e termina antes do contato. Combinações têm a própria transição.

O pivô de apoio no chute deixa o calcanhar livre sem levantar a ponta junto com ele. A tomada espacial assume o giro de uma queda concluída para lateral, meia, guarda ou montada em 49% da animação. Usa a última pegada para posicionar os corpos e separa o giro do tronco da descida da bacia. Na reposição de guarda lateral, o joelho, o tornozelo e os dedos se acomodam no plano da lona.

| Amostra a 60 Hz | 4.5.0 | 4.6.0 |
|---|---:|---:|
| Pico entre a guarda e a entrada da luva em 2D | 1,22956 | 0,04182 |
| Pico de deslize sob apoio fixo em 3D | 0,07635 | 0,02371 |
| Pico na entrada da luva em 3D | 0,05192 | 0,05192 |
| Falhas em 20 trajetórias de golpe ao corpo a 30 e 60 Hz | 3 | 0 |

Os três primeiros valores são distâncias em unidades da altura da cabeça. A sonda repetiu oito ataques em cada vista a 30 e 60 Hz. Os 32 instantes de contato coincidiram com os respectivos instantes anteriores. A reprise reproduziu as posições amostradas. As durações podem diferir entre vistas. As mãos no 3D mudaram pouco nesta sequência.

### A imagem

Em 2D, a direção de cada fileira da malha e o identificador do atleta mantêm relevo, luz e suor no membro certo quando as silhuetas se sobrepõem. O plano aberto respeita a altura visível do palco e o enquadramento acompanha o combate até a lona. Em 3D, queixo, tendões e clavícula recebem relevo na posição do molde. A trança segue a curva do crânio e a barba perde densidade na borda. O pano e a pele compartilham os pontos de oclusão. O perfil Desempenho dispensa esse cálculo, o Equilibrado e os dispositivos móveis usam até oito centros e o Alto e o Ultra no PC usam dezesseis. Cada ponta da sombra projetada de um membro tem sua própria densidade.

## Verificação local

Com Godot 4.7.2 na pasta `noite-de-luta`, importe o projeto e rode as sondas. Os dois últimos comandos precisam de vídeo disponível.

```sh
godot --headless --import
godot --headless -s res://tools/check_scripts.gd
godot --headless -s res://tools/guard_flow_probe.gd
godot --headless -s res://tools/sole_contact_probe.gd
godot --headless -s res://tools/feet_scan.gd
godot --headless -s res://tools/muscle_probe.gd
godot --headless -s res://tools/anatomy_3d_probe.gd
godot --headless -s res://tools/kit_fit_3d_probe.gd
godot --rendering-method gl_compatibility -s res://tools/arena_depth_probe.gd
godot --rendering-method gl_compatibility -s res://tools/design_shots.gd -- --runner=portrait_junction_runner --out=/tmp/juncao
```

Os registros de entrega incluem as sondas e os comparativos. A sequência de sete segundos usa a mesma fita de simulação nas árvores de código das duas versões. O vídeo tem 30 quadros por segundo de simulação, com dois passos de 1/60 s entre imagens. Os pares de luz 2D isolam o material na pose anterior. Os closes 3D usam as mesmas fichas no mesmo passo de combate com a postura e a iluminação de cada versão. Os arquivos com sufixo `suor` usam umidade controlada para observar o material.

## Desempenho em GL Compatibility

Janela de 640 × 360 em Linux, Mesa llvmpipe em um núcleo, seis quadros de aquecimento e dezoito amostras por combinação. A memória residente máxima inclui Godot e o renderizador. As cenas são carregadas em sequência no mesmo processo por versão. Outros testes disputaram CPU durante as tomadas. A primeira rodada deu os valores abaixo.

| Vista | Qualidade | Resolução interna | FPS 4.5 | FPS 4.6 | MiB 4.5 | MiB 4.6 |
|---|---|---:|---:|---:|---:|---:|
| 2D | Desempenho | 640x360 | 6,70 | 4,69 | 969,5 | 954,9 |
| 2D | Equilibrado | 640x360 | 7,05 | 5,54 | 965,8 | 951,0 |
| 2D | Alto | 640x360 | 6,04 | 4,85 | 965,8 | 951,0 |
| 2D | Ultra | 640x360 | 5,76 | 4,71 | 965,8 | 951,0 |
| 3D | Desempenho | 474x266 | 3,76 | 4,32 | 1628,0 | 1341,8 |
| 3D | Equilibrado | 589x331 | 0,91 | 0,80 | 1862,7 | 1536,6 |
| 3D | Alto | 717x403 | 0,42 | 0,46 | 2090,3 | 1719,7 |
| 3D | Ultra | 909x511 | 0,35 | 0,47 | 2283,5 | 1906,3 |

O primeiro ensaio marcou menos FPS em 2D em todos os perfis e em 3D no Equilibrado. O arquivo `Medidas/desempenho.csv` também traz o tempo do percentil 95 e o consumo estático. O vídeo e os testes em software não certificam a taxa de quadros em telefone ou GPU dedicada.

Para separar a variação entre execuções, repetimos o 2D na ordem 4.5, 4.6, 4.6, 4.5, com processos novos. Com 36 amostras por perfil e versão, o Desempenho passou de 5,53 a 5,86 FPS, o Equilibrado de 5,31 a 4,42, o Alto de 4,33 a 4,61 e o Ultra de 4,52 a 4,32. O RSS de pico das repetições subiu 1,1 MiB em cada perfil. A queda no Equilibrado se repetiu. A carga concorrente e a ausência de GPU limitam a interpretação.

As 1.200 lutas de teste terminaram. Os modos empresário e presidente completaram 52 semanas. Os saves de teste de 4.1.1 e 4.3.0 avançaram quatro semanas e foram regravados. O teste de caimento fez 4.118 verificações em 162 moldes. O teste de profundidade da arena fez 2.934 verificações. Nos dados do APK e no PCK de Windows, a mesma demonstração terminou em decisão com 312 eventos e abriu a reprise 3D e a análise. Ao fechar, o Godot indicou dois objetos RefCounted pendentes, também observados na versão anterior.

## Limites observados

Ainda há sobreposição em lances de chão, sobretudo nos pés em uma troca de guarda. O relevo lateral perde profundidade nas torções. Barba, tranças e alças de alguns tops revelam bordas em close. Os dados dos pacotes são verificados no Linux. Falta testar em Windows nativo, Android físico e com controle físico. A pendência histórica de equilíbrio do empresário em dez anos da 4.5.0 continua aberta.

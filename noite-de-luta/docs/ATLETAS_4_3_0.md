# CagePulse MMA 4.3.0 · Atletas no estúdio e na luta

A comparação parte da 4.2.0, revisão `0586ec02`. Para ver o gerador em ação, abra **Noite de lutas → 3D → Demonstração · Lessa × Brook**. A semente 412 continua igual em 2D e 3D. No estúdio, use o perfil de um atleta já conhecido para conferir o retrato atualizado. O cache 107 força a nova renderização.

## O que procurar

- **De frente**, compare a distância entre ombros e as larguras de braço, cintura e coxa. A 4.2.0 multiplicava o braço masculino por 1,085 e a largura do pescoço por 1,105 depois de já considerar o porte. A 4.3.0 tira esse acréscimo, calibra os contornos separadamente por sexo e distribui parte do volume no tórax e nos flancos.
- **De perfil**, observe a transição da barriga para o cós e a curva da panturrilha até o tornozelo. A forma combina altura na categoria, massa magra, gordura, musculatura, idade e proporções da ficha. O gerador mistura os seis perfis já existentes. As medidas editadas manualmente continuam prioritárias.
- **De costas**, compare trapézio e escápulas. Braço, perna, costas e abdômen têm controles separados. A base desta rodada já tinha três canais de relevo por sexo e lia `rel.a` diretamente para as veias. Ainda havia uma definição mínima na preparação do material. Retirá-la deixa o relevo abdominal desaparecer em quem tem mais gordura.
- **Nos retratos**, o rosto e o busto passam pela mesma curva de luminância. A sombra do queixo acompanha o rosto da ficha. A luz da íris, a cobertura da barba, os fios curtos e a textura da pele variam com a escala do retrato.
- **Na transmissão**, a grade distante perde contraste e nitidez com o foco na dupla. A mão de guarda sobe, o antebraço gira no contato e a passada encurta quando o oponente está perto. A pele sob o top e o calção recua para dar espaço à roupa. Foram revistos a trama, as dobras, a palma da luva, o velcro e o volume das mechas.

O trabalho incide no gerador compartilhado. As fichas, os dados de rosto escaneado, as tatuagens, os resultados e o formato do save permanecem na mesma estrutura. O sistema de dano e a simulação tática continuam os da base. A referência visual foi usada para orientar proporções e leitura da luta. A captura usa os personagens e o renderizador do CagePulse.

## Medidas e testes

A média das variações percentuais individuais em 12 fichas foi de −5,45% no diâmetro dos braços, −2,45% nos antebraços, −3,32% nas coxas e −0,50% nas panturrilhas. Na largura do tórax foi de +3,70% e na cintura, +1,73%. As seções são da malha em repouso. Na prancha de quatro, a altura é normalizada para comparar formas. As oito silhuetas em cinza usam escala comum.

| Prova | Resultado obtido |
|---|---|
| Compilação | 1.036 scripts, zero erros |
| Anatomia | 32 atletas, erro absoluto médio de massa estimada de 0,41%, pior caso de 1,56% |
| Proporções e perfis | 204 e 226 verificações, zero falhas |
| Identidade | 14.894 verificações de semelhança, 64 geometrias distintas em cada grupo de 64 por sexo |
| Vestuário | 4.118 verificações de caimento em 162 moldes e 2.129 de resposta do calção, zero erros |
| Golpes e apoios | 48 lances, 1.028 quadros, variação máxima de comprimento dos braços de 0,118%. A varredura de pés passou em 36.524 quadros |
| Contato a 1× e 0,25× | 510 e 1.830 quadros. Picos de deslizamento de 0,0016 e 0,0003 unidade. Na raspa a 0,25× as aproximações das cabeças se sobrepuseram em 0,023 unidade |
| Carreira | Save da 4.1.1 com 1.326 atletas e 832 lutas, quatro semanas adicionais e nova leitura sem falhas. A impressão de 26 semanas continuou em `b48e8742b4a324af` com 615 lutas |
| Pacotes | O Godot no Linux leu os dados exportados de Android e Windows, completou a demonstração de 271 lances por decisão e abriu a reprise 3D e a leitura. A captura GL com o conteúdo do APK também exercitou a luz de contato móvel |

## Como repetir

Use Godot 4.7.2 em GL Compatibility, na pasta `noite-de-luta`, com um perfil descartável. As capturas precisam de um monitor ou Xvfb. A sequência controlada de poses e o vídeo incluem eventos escolhidos para comparar golpes, clinch e chão. A demonstração Lessa × Brook é uma luta simulada pelo motor.

```sh
export XDG_DATA_HOME="$(mktemp -d)"
pasta="$(mktemp -d)"
godot --headless --import
godot --headless -s res://tools/check_scripts.gd
godot --headless -s res://tools/athlete_proportions_probe.gd
godot --headless -s res://tools/anatomy_3d_probe.gd
godot --headless -s res://tools/strike_contact_3d_probe.gd -- --hz=30
godot --headless -s res://tools/broadcast_contact_probe.gd
godot --headless -s res://tools/release_compat_probe.gd -- --in=res://tests/saves/4.1.1-empresario-26sem.json.gz
godot --resolution 1600x900 -s res://tools/morphology_sheet.gd -- "$pasta" --four
godot --resolution 1560x880 -s res://tools/athlete_silhouettes.gd -- "$pasta/cinza.png"
godot --resolution 1560x880 -s res://tools/athlete_silhouettes.gd -- "$pasta/lateral.png" --perfil
godot -s res://tools/design_shots.gd -- --runner=portrait_light_runner --out="$pasta"
godot --resolution 864x580 -s res://tools/athlete_action_sheet.gd -- "$pasta/M77" M77 5
godot --resolution 864x580 -s res://tools/athlete_action_sheet.gd -- "$pasta/F57" F57 11
godot --resolution 688x520 -s res://tools/realismo_sheet.gd -- --cams=tv,a,b --em=6 --out="$pasta/arena.png"
```

Para comparar retratos, copie apenas `tools/portrait_light_runner.gd` para uma árvore da 4.2.0 e rode a mesma chamada nessa árvore. Acrescente `--antes=/pasta/da/420/retratos.png` na 4.3.0.

## Limites da revisão

Há rigidez nos dedos e quinas nos joelhos em alguns ângulos. Em aproximações grandes ainda se distinguem camadas da barba, mechas espessas e emendas laterais da mandíbula. Os testes de contato usam aproximações e as capturas cobrem uma amostra de poses. Ainda pode haver interseções em transições rápidas. A verificação de identidade é numérica e não mede reconhecimento humano.

Não houve execução nativa no Windows nem em um celular físico. O teste dos dois pacotes registrou duas instâncias do ObjectDB ainda vivas ao encerrar. A compatibilidade de instalação com uma 3.73 específica precisa do certificado daquele APK. A assinatura v2/v3 da 4.3.0 coincide com a da 4.2.0 e com o certificado fornecido.

## Desempenho no ambiente de teste

Godot 4.7.2, Linux, Mesa 25.0.7 com llvmpipe (LLVM 19.1.7), renderização por CPU, GL Compatibility, janela 390 × 844, duas CPUs lógicas por processo. Houve outros trabalhos em paralelo. Para cada versão e qualidade foram registrados 18 intervalos entre desenhos depois de sincronizar e descartar seis quadros de aquecimento. Os dois jogos receberam os mesmos eventos. O pico de RSS é a memória residente do processo durante a amostra, incluindo o driver.

| Modo e qualidade | Resolução interna | FPS 4.2.0 | FPS 4.3.0 | RSS 4.2.0 em MiB | RSS 4.3.0 em MiB |
|---|---|---:|---:|---:|---:|
| 3D Desempenho | 289 × 625 | 9,39 | 8,52 | 1.153,4 | 1.139,5 |
| 3D Equilibrado | 359 × 776 | 1,50 | 1,69 | 1.238,5 | 1.254,0 |
| 3D Alto | 437 × 945 | 1,00 | 0,71 | 1.344,1 | 1.351,1 |
| 3D Ultra | 554 × 1198 | 0,79 | 0,77 | 1.481,6 | 1.493,9 |
| 2D Desempenho | 390 × 844 | 7,59 | 12,02 | 949,9 | 934,2 |
| 2D Equilibrado | 390 × 844 | 6,70 | 11,12 | 946,1 | 930,3 |
| 2D Alto | 390 × 844 | 6,45 | 6,02 | 946,1 | 930,4 |
| 2D Ultra | 390 × 844 | 7,46 | 7,04 | 946,1 | 930,4 |

No 3D cada linha acima inicia outro processo. No 2D cada versão percorre os quatro níveis em sequência. Os níveis mudam sobretudo a cena 3D. Há muita variação entre amostras curtas. O perfil Alto perdeu FPS nos dois ensaios 3D. O consumo ao abrir o Ultra diretamente ficou 12,3 MiB acima da 4.2.0. Ao trocar os níveis no mesmo processo, de Desempenho até Ultra, o pico no Ultra foi de 1.531,5 para 1.902,6 MiB. O alocador, os recursos retidos e o driver precisam ser isolados em testes mais longos.

As metas de 30 FPS no 3D e 60 FPS no 2D continuam sem validação em aparelho. Os vídeos foram capturados em passos fixos de 1/60 s, guardando um quadro a cada três passos. A taxa do arquivo é de 20 quadros por segundo e independe do tempo de renderização.

O ensaio de 1.200 lutas terminou sem erro de script. As simulações de 52 semanas passaram como empresário e presidente. A análise dos textos ainda lista lacunas de tradução em seis idiomas.

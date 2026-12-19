# Work Day: estilo visual

## A proposta: realismo ilustrado

Não é fotorrealismo e não é desenho animado. O Work Day mostra gente de verdade, com proporção de
gente de verdade, num escritório que parece um escritório, mas com as formas simplificadas e os
materiais "pintados" pelo shader, como uma ilustração cuidadosa. Isso deixa o jogo bonito sem
depender de modelos escaneados, e permite o que o jogo precisa: dezenas de pessoas na tela, vários
andares, uma casa cheia de coisas para mexer e um gerador que cria gente nova a cada partida.

Cinco regras guiam tudo o que entra na tela:

1. **Proporção real, forma limpa.** Adultos com 7,5 cabeças de altura, ombro, cintura e quadril de
   gente comum (inclusive gente acima do peso, sem caricatura). O detalhe pequeno (poro, fio,
   costura) vem do shader e some de longe; a malha só carrega a silhueta.
2. **Pele de gente, não de boneco.** Tons de pele dentro da faixa natural (matiz entre 14° e 32°,
   saturação limitada pelo brilho; ver `HumanBuilder.natural_skin`). Corado só onde aparece de
   verdade e fraco em pele escura. Nada de laranja.
3. **Leitura de cima.** A câmera passa a maior parte do tempo no alto. Cada pessoa precisa ser achada
   pela silhueta e pela cor da roupa: roupas com cor firme, cabelo com volume, crachá e headset
   legíveis.
4. **Luz que conta a hora.** Dia claro pelas janelas, luminárias quentes no fim da tarde, escritório
   vazio azulado à noite. A luz e o pós-processamento ficam com o escritório (`OfficeBuilder`).
5. **Leve por padrão.** Um material só para todos os corpos, três níveis de detalhe por malha,
   detalhe fino desligado quando a pessoa fica pequena na tela. Meta: 30 pessoas ou mais na tela a
   60 quadros por segundo numa placa de vídeo média.

## Personagens prontos: o que dá para usar

| Opção | Licença | Funciona no Godot? | Serve para o Work Day? |
|---|---|---|---|
| **Gerador próprio** (o que já existe: `HumanBuilder`, `body/`) | Nosso | Sim, nativo | Sim. Gente nova a cada partida, editor com prévia, leve. É a base. |
| **MetaHuman** (Epic) | Licença do Unreal Engine. Desde junho de 2025 pode ir para outros motores, inclusive Godot. Grátis para quem fatura menos de US$ 1 milhão por ano; acima disso precisa de assento pago do Unreal. Não pode ser usado para treinar IA. | Só exportando | Não como base. Cada pessoa é criada à mão dentro do Unreal 5.6 (com serviços na nuvem), sai pesada (texturas grandes, dezenas de milhares de triângulos) e o cabelo de fios não vem para o Godot. Para 30 NPCs ao mesmo tempo e gente gerada por partida, não encaixa. |
| **MakeHuman / MPFB 2** (plugin do Blender) | Código GPLv3; os modelos e os personagens gerados são CC0 (uso comercial livre, jogo fechado incluído). | Sim, por glTF | É a melhor opção pronta. Corpo base realista com "morphs" (idade, peso, músculo, etnia), esqueleto e níveis de detalhe. Daria para trocar a malha do nosso gerador pela base do MakeHuman e manter o sorteio e o editor. Exige Blender no fluxo de trabalho e mudar a regra "sem modelos importados" do `AGENTS.md`. |
| **Quaternius: Universal Animation Library e Universal Base Characters** | CC0. Uma parte é grátis; o pacote completo sai pelo Patreon (pago). | Sim, com versão pronta para Godot | Bom para animações (120+ animações num esqueleto universal). Os personagens dele são estilizados, mais simples que o nosso. |
| **Mixamo** (Adobe) | Grátis com conta Adobe; animações podem ir em jogo comercial, mas não podem ser redistribuídas soltas. | Sim, por FBX | Possível para animações, mas depende de conta e termos da Adobe. |
| **Ready Player Me** | Fechou (comprado pela Netflix em dezembro de 2025). | Não | Não usar. |

Recomendação: manter o gerador próprio como base e, se o Eduardo topar, o próximo passo grande é
trazer o corpo base do MakeHuman (CC0) para dentro do gerador. Nada pago entra sem o sim dele.

## Censura e momentos íntimos

- `SceneCut` (`scripts/fx/scene_cut.gd`): escurece a tela, mostra uma linha ("Mais tarde...") e
  volta. Emite `dark` quando a tela está preta, para o jogo mover gente e avançar o relógio.
- `CensorMosaic` (`scripts/fx/censor_mosaic.gd` e `assets/shaders/mosaic.gdshader`): cartão de
  mosaico que cobre qualquer coisa no 3D, virado para a câmera, em blocos que acompanham a
  resolução. Só aparece com a opção "Censura com mosaico" ligada no menu (`GameOptions`, salva em
  `user://work_day_opcoes.cfg`, ligada por padrão).
- Limite do conteúdo: beijo, abraço e amasso entre adultos que consentem; corte de cena antes de
  qualquer coisa a mais; a piada do chefe de janela fechada fica sugerida e fora de quadro. Sem
  nudez e sem ato mostrado em modelos ou animações.
- Foto de conferência: `-- --tool=fx_shot --out=/tmp/x`.

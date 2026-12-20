# Boxe profissional

O circuito tem oito categorias e 112 atletas. A carreira, os campeões, o sorteio e o saldo ficam em `user://boxe.cpb`. Em **Boxe → Opções**, use **Exportar boxe** para guardar uma cópia antes de reiniciar o circuito.

## Da proposta ao primeiro round

1. Em **Carreira**, selecione a proposta e abra **Observar**. Compare alcance, mãos, potência, movimentação, defesa, cardio, queixo e leitura de luta. A porcentagem de KO considera só as vitórias. Os resultados recentes, quando existem, aparecem depois da comparação.
2. Em **Contrato**, compare a garantia, o bônus por vitória e a TV. A TV exige duas semanas de divulgação e reduz em 20% o rendimento dos treinos. O repouso médico dos dois lados é cumprido antes da preparação.
3. Em **Treino**, escolha uma base, um exercício técnico e a reta final. A projeção separa os ganhos permanentes dos modificadores da luta. A ficha da pesagem tem limite de 99 por atributo.
4. Em **Plano**, selecione a abertura e a política do canto. A sugestão do olheiro muda a sessão técnica e a abertura. É possível substituir qualquer uma das duas escolhas.
5. Confira os valores em **Revisar contrato**. Assinar aplica o treino uma vez, desconta a entrada e salva a preparação. Ao reabrir o jogo, a ação da carreira retoma a luta.

### Equipe e caixa

A equipe local dispensa entrada. O técnico particular custa US$ 380 mais 5,5% da garantia e amplia em 27% os ganhos permanentes do camp. A fisioterapia custa US$ 240 mais 3,2% da garantia, retira até três pontos da carga anterior, acrescenta um ponto de cardio e velocidade na luta e reduz a carga seguinte em um ponto.

A conta de **Líquido garantido** já inclui a entrada. No fim, o caixa recebe a bolsa mais o bônus devido, descontados os custos comuns. A entrada já paga não é cobrada de novo. **Minha equipe → Extrato** detalha as últimas dez lutas.

### Treino e recuperação

| Escolha | Efeito na carreira |
| --- | --- |
| Base | Destina 68% do treino regular aos dois atributos da especialidade |
| Trabalho técnico | Destina os outros 32% aos atributos específicos e dá um ajuste temporário conforme o exercício |
| Descarga | Acrescenta três pontos de cardio e velocidade na luta |
| Precisão | Acrescenta dois pontos de mãos e QI de luta na luta |
| Sparring duro | Desenvolve defesa e velocidade, reduz cardio e velocidade em quatro pontos na luta e acrescenta dois pontos de carga futura |

O desgaste no combate e o fôlego restante determinam a carga do próximo compromisso, de zero a sete. Cada ponto que sobra reduz temporariamente o cardio e a velocidade. Um camp de cinco semanas mantém a carga anterior, o de oito absorve um ponto e o de doze absorve até três.

## No canto

**Round** mostra o combate. **Simular R** joga apenas o round selecionado, aplica as instruções e salva no próximo intervalo. No PC, use **R** quando estiver no canto. **Até o fim** mantém a ordem atual no primeiro round simulado e delega os seguintes conforme a política escolhida.

| Política | Decisão do canto |
| --- | --- |
| Adaptar | Ajustar o plano com os golpes observados, o fôlego e as lesões |
| Manter | Repetir a estratégia ensaiada e escolher o cuidado conforme os danos |
| Arrancada | Poupar no início e apertar no terço final quando a leitura não aponta vantagem |

A leitura do canto não consulta os cartões dos jurados nem a próxima ordem do adversário. Os comandos de cada round ficam salvos com a luta para a reprise na **CagePulse TV**.

## Verificação

Execute na pasta do jogo com Godot 4.7.2. Os testes criam arquivos temporários próprios.

```sh
godot --headless --script res://tools/boxing_camp_probe.gd
godot --headless --script res://tools/boxing_world_probe.gd
godot --headless --script res://tools/boxing_match_probe.gd
godot --headless --script res://tools/design_shots.gd -- --runner=boxing_runner
godot --resolution 1280x720 --script res://tools/design_shots.gd -- --pc --runner=boxing_camp_shots --out=/tmp/boxe-pc
godot --resolution 390x844 --script res://tools/design_shots.gd -- --runner=boxing_camp_shots --out=/tmp/boxe-celular
```

Os campos opcionais `prep`, `advance` e `fatigue` entram no registro da luta. Arquivos anteriores conservam a preparação já aplicada. As regras de combate e a sequência de sorteio da liga foram preservadas.

## Referência de gênero

A [descrição pública das mecânicas de LEATHER](https://leatherthegame.com/features/) apresenta a observação dos atributos do rival, a gestão de distância e ritmo e o desenvolvimento de atletas ao longo da carreira. O cálculo das três etapas, os preços, o desgaste e as políticas do canto são decisões próprias de Cage Pulse.

# Podium 1.2.1 · Continuidade do movimento

Mantivemos o design, o ícone e o catálogo de 156 provas em 51 esportes. A versão de comparação é a 1.2.0 em `aa2e1621`. A revisão acompanha a posição do quadril, os giros das articulações e o que acontece com o equipamento na passagem de uma ação para outra.

## Como reproduzir

Use o Godot 4.7.2 e os recursos já importados. Os dois primeiros comandos oferecem caminhos alternativos para medir, com os arquivos do projeto ou com os dados embutidos na versão de Windows.

```bash
python3 tools/continuidade.py --out /tmp/podium-projeto
python3 tools/continuidade.py --out /tmp/podium-pacote --pack build/windows/Podium.exe
python3 tools/continuidade.py --out /tmp/podium-costas --ev 100costas,100costas_m --seconds 45
bash tools/run.sh pose_continuity_test
bash tools/run.sh replay_control_test
bash tools/run.sh raquete_test --ev=tenis_m --sd=1,2 --max=140
bash tools/run.sh duelo_test --ev=boxe_m,judo_m,tenis_m,tkd --max=82
bash tools/run.sh bat_flow_test --max=150
```

O teste geral executa 600 passos de 1/60 s por prova com o robô e a semente 1, a partir da abertura. Seis IDs por processo, na ordem do catálogo. O esqueleto completo continua ativo com a malha visual simplificada e sem redução da frequência de pose. As variações cosméticas podem alterar os extremos entre execuções. A comparação exige o mesmo atleta visível em dois quadros consecutivos. Aparições e saídas de cena não contam como deslocamentos. A simulação pode desacelerar em trechos específicos.

Cada lote produz um registro com uma linha `MOV` por prova. Com `--trace`, o medidor inclui até cinquenta alertas `PICO` por prova com o instante, atleta, ação, osso e corte. O CSV identifica amostras (`samples`), matrizes ou rotações inválidas (`bad`), maior distância em metros (`meters`), maior distância sem corte (`live_peak`), quantidades acima de 0,5 e 1 m (`half`, `jumps`) e quantas acima de 1 m coincidiram com cortes (`on_cut`). Os giros acima de 60 graus correspondem à bacia no mundo (`rot`) e ao maior giro entre onze ossos locais (`snap`). A troca de referência da raiz pode gerar um alerta local com a bacia quase imóvel.

## Resultados da amostra de partida

| Medida em 93.600 quadros por versão | 1.2.0 | 1.2.1 |
|---|---:|---:|
| Comparações consecutivas por atleta visível | 726.467 | 726.409 |
| Deslocamentos do quadril acima de 1 m, incluindo cortes | 290 | 9 |
| Deslocamentos acima de 50 cm, incluindo cortes | 320 | 9 |
| Giros do quadril acima de 60° no mundo | 161 | 3 |
| Alertas de giro local acima de 60° | 475 | 23 |
| Amostras inválidas | 0 | 0 |

Na 1.2.1, os nove deslocamentos ocorreram na passagem de bola morta para a pausa, sete no softbol e dois no críquete. O maior avanço no mesmo plano foi de 49,8 cm no BMX de corrida. A versão anterior não registrava o corte no medidor. Por isso a tabela mantém os cortes nas duas colunas. São medições da abertura de cada prova. A conclusão das partidas com o robô é um teste separado de regras, controle e transmissão.

## Mudanças e limites

- **Integrado**. Na entrada, o atleta percorre o caminho até a marca com aceleração, frenagem e giro. O relógio da tentativa espera a chegada. O botão de ação acelera a passagem. No boulder o retorno é parte do tempo da prova. No replay, uma mudança de plano preserva todo o quadro anterior até a troca, inclusive bola, pose e malhas que surgem depois da abertura.
- **Integrado**. Na primeira virada e na saída dos 100 m costas, o maior deslocamento por passo em 45 s caiu de 75,9 para 9,4 cm nos dois eventos. No tênis masculino, entre 123 batidas, os contatos acima de 17 cm do centro das cordas caíram de cinco para zero. Na escalada guiada feminina, a descida pela corda passou de 99 cm para 13,7 cm de pico em 50 s.
- **Integrado**. Na vara o momento do comando determina a precisão, e o atleta segue a corrida até o encaixe. A curvatura é ajustada às palmas após a solução da pose. No lacrosse, os 33 alertas de giro brusco nas duas provas desapareceram da amostra. A origem dos passes acompanha o novo arco do taco.
- **Integrado**. Na primeira varredura com três sementes, o cobrador no futsal feminino ficou cercado pela barreira e por um companheiro na semente 1. A preparação agora abre espaço no trajeto e recompõe a barreira quando ele passa. A mesma partida terminou em 304,3 s. A regressão é reproduzível com `bash tools/provas.sh "futsal_f" "1"`.
- **Em aprimoramento**. Restam alertas de braço e coxa em lances de basquete, flag, arremesso de peso e tênis, além das mudanças de referência em acrobacias e no judô. Em duas amostras de 18 s com trajetórias controladas, o indicador de trancos caiu de 34,5 para 13,5 por minuto no basquete e de 11,6 para 6,6 no vôlei. A velocidade média do pé perto do chão cresceu ligeiramente, de 0,302 para 0,306 m/s e de 0,174 para 0,175 m/s, respectivamente. O apoio ainda merece revisão nas mudanças laterais.
- **Validação pendente**. O teste sem tela não mede tempo de GPU, qualidade de imagem, atraso do controle físico nem todas as interações de uma partida. A leitura do pacote Windows pelo Godot Linux não testa o carregador do Windows.

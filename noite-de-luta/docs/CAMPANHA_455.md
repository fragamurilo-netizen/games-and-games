# A Chamada

CagePulse MMA 4.55.0 • Android e PC

Em **Jogar → Campanha → Criar atleta**, escolha um nome, um país, uma categoria e uma base. A aparência pode ser sorteada de novo antes da estreia. Você já tem três vitórias quando o empresário Davi aparece na academia de Leda às cinco da manhã. Ele tem duas lutas para oferecer. Só dá tempo de fechar uma.

## Até a defesa

| Capítulo | O que está em jogo | Rounds |
| --- | --- | --- |
| Circuito regional | Faça seu nome em uma luta no Brasil. | 3 |
| A seletiva | Ganhe o contrato e conheça um possível rival. | 3 |
| Estreia | Entre no card de um Fight Night. | 3 |
| A rivalidade | Volte a enfrentar um conhecido ou aceite uma substituição. | 3 |
| Top 10 | Conquiste o oitavo lugar na divisão. | 3 |
| Eliminatória | Chegue ao primeiro lugar entre os desafiantes. | 5 |
| Pelo cinturão | Mantenha a data em Las Vegas ou adiante o confronto para Nova York. O campeão é o mesmo. | 5 |
| Primeira defesa | Defenda o título para encerrar a história como campeão. | 5 |

O percurso mais curto leva oito vitórias. Derrotas permitem novas propostas e podem abrir uma revanche. Quem perde a disputa pelo título volta à eliminatória. Quem perde o cinturão tem outra oportunidade contra quem o tomou. Empate e luta anulada mantêm a etapa. Três derrotas seguidas encerram a campanha. O jogo registra o histórico em **Cartel**.

## A semana da luta

- Compare prazo, adversário, bolsa e público potencial. O camp completo dura oito semanas e passa a dez na eliminatória. A substituição oferece duas ou quatro semanas, com bolsa maior.
- Escolha boxe e chutes, quedas e chão, defesa e fôlego ou recuperação. Há ganhos permanentes de atributos e preparação específica para o combate. O desgaste afeta defesa, velocidade e cardio. Dano recebido e resultado também determinam o descanso.
- Na pesagem ou na coletiva, respeito reduz o desgaste em até seis pontos. Provocação aumenta a rivalidade e a exposição. As falas posteriores lembram escolhas e resultados.
- **Lutar** entrega o canto vermelho ao jogador no sino. **Assistir** deixa a simulação conduzir os dois atletas. Quando os modelos estão ativos, é possível escolher 2D ou 3D e, com movimento habilitado, ligar ou dispensar a entrada.
- O resultado fechado pelo motor vale mesmo ao sair durante a reprise. A bolsa é garantida. A vitória paga outra bolsa e uma interrupção a seu favor pode somar um bônus. O valor acumulado mede a trajetória financeira e não tem loja associada.

## Cenas e acessibilidade

Academia, vestiário, balança, coletiva, grade e entrega do cinturão usam atletas gerados no jogo. Os nomes, protagonistas e acontecimentos da história são fictícios. O modo automático acompanha o comprimento das falas. No manual, use **Avançar**. **Pular cena**, a tecla S ou Start param na escolha quando há uma resposta pendente. Os diálogos são legendados em português do Brasil, sem dublagem. A boca dos atores se move por animação procedural.

Com **Reduzir movimento**, a câmera fica parada, o avanço começa manual e a caminhada é dispensada. O perfil sem modelos mantém as falas e respostas sobre fundos estáticos.

## Progresso

O modo tem um único espaço em `user://campanha.sav`. O conteúdo anterior válido fica em `user://campanha.sav.bak` para recuperação. Começar outra história pede confirmação. Os espaços de carreira e os outros modos têm arquivos próprios.

O jogo salva por etapa. Ao interromper uma cena, a retomada pode repetir suas falas. A resposta é confirmada ao concluir a réplica. Sair antes do resultado de um combate retorna ao confronto pendente. Não há retomada de uma troca de golpes pela metade.

## Ensaios

Na pasta `noite-de-luta`, com Godot 4.7.2 e o projeto importado, use um diretório vazio por execução. A prova de tela recusa sobrepor uma campanha.

```bash
XDG_DATA_HOME="$(mktemp -d)" bash tools/ci_run.sh campanha-motor res://tools/campanha_probe.gd
XDG_DATA_HOME="$(mktemp -d)" bash tools/ci_run.sh campanha-tela res://tools/design_shots.gd -- --runner=campanha_runner
XDG_DATA_HOME="$(mktemp -d)" bash tools/ci_run.sh campanha-tv res://tools/design_shots.gd -- --runner=campanha_runner --feminino --sem-entrada --assistir
```

A primeira prova abre cada etapa a partir do save, testa os dois desfechos com resultados controlados, confere recuperação, pagamento único e disputa uma luta pelo motor. A segunda percorre os menus, interrompe e retoma antes do combate, verifica o controle no sino e entrega a luta à simulação para testar o resultado e a semana seguinte. A terceira cobre o caminho de assistir sem entrada. Para capturas, execute o mesmo `design_shots.gd` com tela e `--out=PASTA`. As opções `--pc --alta --palco` usam a disposição do computador e o octógono 3D.

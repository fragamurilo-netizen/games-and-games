# Histórias do escritório

Entre em uma das três empresas. Quando a diretoria estiver livre no escritório, clique em **Assistir** no topo da tela ou pressione **H** para abrir o arquivo **História**. O primeiro capítulo já está disponível no primeiro expediente. Se a diretoria estiver andando ou atendendo alguém, espere a ação terminar. Feche os painéis abertos antes de chamar a história.

| Empresa | História | O que chega à mesa |
| --- | --- | --- |
| Agência | Sete segundos de volta | Uma gravação de uma oficina de costura. O cliente quer a risada de uma das costureiras. |
| Advocacia | O piano do salão | Uma mudança marcada para amanhã. Oito itens no inventário e quarenta e três recibos para um piano. |
| Atendimento | Às cinco e dezessete | Um passageiro liga sempre à mesma hora. Toda vez que o trem apita, a chamada cai. |

## Durante a reunião

- **Espaço**, **Enter** e **Avançar** passam à fala seguinte. Alterne entre **Automático** e **Manual** para ler no seu ritmo.
- **Pular diálogo** leva à decisão. Clique numa das opções ou use **1** e **2**. A história espera sua resposta. Há uma alternativa sem desembolso em cada decisão.
- **Esc** antes da escolha adia o capítulo. Reabra pelo **H** para recomeçar. Depois da escolha, **Esc** volta ao expediente e mantém a decisão.
- O tempo do escritório para durante a cena e o arquivo. Ao sair, a câmera e a velocidade anterior voltam, inclusive se o jogo estava em pausa.

Cada escolha registra uma lembrança nos dois participantes. Depois da reunião, pergunte a cada um **“O que você achou da reunião?”** e siga com **“Por quê?”**. A resposta depende de quem estava lá e da última decisão.

O capítulo seguinte fica disponível no dia posterior à escolha, mesmo para quem começou a história mais tarde. Cada empresa tem cinco capítulos. As três escolhas iniciais dão oito rumos ao caso. Nos dois capítulos seguintes, o que você viu no bairro e o estado do escritório podem mudar o diálogo e as consequências. Se alguém sair da empresa, outra pessoa da equipe pode assumir o caso. São necessários dois funcionários para uma reunião nova.

No arquivo **H**, use **Rever** para ver o elenco e a decisão daquele dia. A reprise não cobra custos nem repete recompensas. Desmarque **Avisar ao liberar um capítulo** para ocultar os convites. O arquivo continua disponível.

## Roteiro e testes

Os três roteiros ficam em `data/story/`. Cada fala guarda participante, gesto, enquadramento e texto. `echo` usa a sequência das escolhas anteriores, começando em zero, para selecionar a abertura e a consequência do capítulo. O roteiro principal usa as três primeiras escolhas em `endings`. A continuação lê as escolhas a partir de `ending_from`.

Em `scripts/story/`, `story_arc.gd` registra as escolhas na campanha e chama o mesmo sistema de efeitos dos eventos do escritório. A confirmação é o único ponto que altera a simulação. O identificador `story_last` publica a decisão para as conversas. `story_player.gd` controla o arquivo e a leitura. `meeting_stage.gd` usa a mesa de reunião da empresa e cópias dos personagens com esqueletos próprios.

Na raiz do projeto, use Godot 4.7.2 para percorrer as 96 sequências de escolhas e verificar o palco nas três empresas.

```sh
godot --headless -- --tool=story_test
godot --headless -- --tool=story_test --logic-only
godot --headless -- --tool=story_dialogue_test
```

A primeira ferramenta testa também os atalhos, a troca de elenco, a restauração da câmera e a ausência de efeitos repetidos. O modo `--logic-only` pula a montagem do escritório. A última verifica as conversas sobre a reunião.

Para inspecionar os planos do primeiro capítulo, rode com imagem e informe uma pasta de saída. Use `agencia`, `advocacia` ou `atendimento` em `--company`. Acrescente `--record` para salvar a segunda e a terceira falas em quadros PNG a 12 fps.

```sh
godot --rendering-driver vulkan -- --tool=story_shot --company=agencia --out=/tmp/work-day-historia
```

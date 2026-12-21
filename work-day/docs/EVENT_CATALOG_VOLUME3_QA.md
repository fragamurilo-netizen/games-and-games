# Catálogo de ocorrências, volume III

O volume acrescenta 30 situações e 90 decisões. Cada empresa recebe as seis situações comuns e oito exclusivas. O catálogo total tem 162 entradas. As primeiras 132 mantêm a ordem e os dados dos volumes anteriores.

Cada situação nova tem uma escolha que depende do saldo em caixa e duas alternativas sem desembolso imediato. O custo aparece no botão quando a escolha paga está disponível. O resultado entra nas memórias dos dois participantes com o dia da decisão. Os efeitos mecânicos usam o sistema de projetos, caixa, relações e atributos da equipe. Os detalhes narrativos da ocorrência não criam novas ações autônomas de longa duração.

O grupo `social_v1` mantém o limite conjunto de uma ocorrência por dia nos três volumes. A repetição da mesma situação tem intervalo de 35 dias. O jogador pode passar vários dias sem ver uma situação específica.

## Como editar

As fontes são os quatro arquivos `tools/content/eventos_autorais/volume3_*.wd`. O pacote pode declarar `# empresa=agencia`, `# empresa=advocacia` ou `# empresa=atendimento` para restringir a empresa. A diretiva `# escolhas=3` define quantas opções seguem cada cabeçalho. A diretiva `# memorias` guarda o resultado de cada escolha nas fichas dos papéis participantes.

O campo do gesto aceita `gesto:ator:interlocutor:resposta`. O quarto valor é opcional. Durante a janela de escolha, a resposta começa 380 ms depois da iniciativa. Cabeça e ombros antecipam a mão, com gestos de ideia, ponderação, interrupção e hesitação. Os dois usam o tempo de tela enquanto o expediente fica parado. A dupla conserva a posição no escritório. Personagens em deslocamento não interrompem a caminhada para gesticular. A reação dos braços depende de a pose estar livre e a expressão facial depende do nível de detalhe.

## Como verificar

A partir da pasta do jogo, use Godot 4.7.2 e uma pasta de dados de usuário separada para abrir o jogo nos testes de apresentação.

```sh
python3 -B tools/content/gerar_eventos.py
godot --headless -- --tool=event_catalog_test --natural
godot --headless -- --tool=event_catalog_volume2_test --natural
godot --headless -- --tool=event_catalog_volume2_test --presentation=agencia
godot --headless -- --tool=event_catalog_volume3_test
godot --headless -- --tool=animation_regression
```

O teste do terceiro volume verifica os botões reais da janela com e sem saldo nas três empresas. Ele percorre os 126 caminhos válidos em cenários controlados e confere as 48 exclusões por empresa. Examina as memórias, o caixa e a retirada da opção paga com saldo insuficiente. Em esqueletos de personagens sentados e em pé, confere a defasagem das reações, o assento, o cotovelo, os parâmetros de expressão e a retomada da pose. A verificação sem tela mede a transformação dos ossos. A avaliação visual com luz, câmera e oclusão exige renderização.

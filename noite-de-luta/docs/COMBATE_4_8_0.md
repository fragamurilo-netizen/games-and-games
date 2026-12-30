# Combate e retratos de imprensa na versão 4.8.0

Em **Início → Combate**, abra a manchete ou escolha uma das seções. Uma carreira nova já tem fotos, entrevistas e demonstrações de técnica. Na edição de uma semana com lutas gravadas, abra **Matérias → Raio X** para ver o lance citado. O texto conta o tempo transcorrido e o relógio da luta mostra o tempo restante.

## O que está na edição

- **Notícias** reúne as notas da carreira e as matérias recentes. Os filtros separam os atletas seguidos, as lutas e o mercado. A busca aceita palavras fora de ordem e dispensa acentos. Uma nota com atletas abre a leitura com links para as respectivas fichas.
- **Entrevistas** usa o histórico do personagem, a base técnica, o adversário e as declarações dadas na carreira. Os diálogos são fictícios. A edição apresenta um aviso quando há um atleta real. Os textos publicados ficam congelados. O retrato acompanha o visual atual do atleta.
- **Matérias** mantém o arquivo de 12 semanas. A redação seleciona duelos de estilos, análises de lutas encerradas, academias e atletas para acompanhar. A oferta depende da semana. Carreiras anteriores ganham o suplemento da edição corrente em memória sem reescrever o passado.
- **Fotos** aceita busca por atleta. Escolha entre arena, academia, octógono, coletiva, túnel e estúdio. A foto e a capa podem ser salvas em PNG de 1080 × 1350.
- **Vídeos** exibe até seis lances de arquivo e quatro treinos simulados. O jogador pode percorrer as fotos da sequência, salvar uma delas, tocar ou pausar a reprodução e alternar entre velocidade normal e meia velocidade. O atalho da TV abre a gravação quando ela existe. Os treinos usam personagens fictícios, com uma simulação isolada. Não entram no cartel.

## Relação com o motor

Em `scripts/systems/combate.gd`, as quatro chamadas principais continuam antes do suplemento de `combate_redacao.gd`. As pautas específicas levam o identificador da luta. No Raio X, `cue` guarda os índices do recorte e da ação, além de round, tempo, tipo e lado. O leitor confere esses dados antes de mostrar uma foto. Uma fita ausente ou incompatível não pode ser substituída por um treino na matéria.

`combate_player.gd` usa um palco 2D por reprodutor. Ele prepara o estado precedente, avança até o contato e retém o quadro no SubViewport. Só lê os pixels da foto ao exportar. Pausa fora da área visível. O processamento do lance não dispara som nem vibração.

`combate_photo.gd` pede a identidade da ficha na fila de retratos. O estúdio aplica expressões e luzes de imprensa aos personagens gerados. Os shaders usam normais da face e da cabeça, órbita, nariz, maçãs do rosto, pálpebras e córnea. O contorno do pescoço acompanha a rotação da mandíbula. A chave do cache v110 distingue as tomadas. Fotos importadas e rostos escaneados mantêm a origem. A rotação ainda é limitada pela malha e pelas texturas disponíveis.

## Como conferir

Com Godot 4.7.2 na pasta do projeto, use um perfil de teste e uma sessão gráfica para as capturas.

```sh
godot --headless --import
godot --headless -s res://tools/combate_redacao_probe.gd -- --full --weeks=12
godot --headless -s res://tools/combate_redacao_probe.gd -- --legacy
godot --resolution 600x1072 -s res://tools/combate_media_probe.gd -- --out=/tmp/midia
godot --resolution 540x1080 -s res://tools/design_shots.gd -- --runner=combate_portal_runner --out=/tmp/portal --ensaio
godot --resolution 1366x768 -s res://tools/design_shots.gd -- --runner=combate_portal_runner --out=/tmp/arquivo --legado
godot -s res://tools/design_shots.gd -- --runner=portrait_editorial_runner --out=/tmp/retratos
```

A semente 2027 gerou nove matérias no primeiro dia e 133 em 13 edições, incluindo 26 entrevistas e 20 análises. Passaram 885 verificações da redação, 89 com o save da 4.3.0 e 48 da mídia no GL. Na carreira antiga, **Szymański × Fall** abre no chute alto aos 31 segundos do primeiro round, com 4:29 restantes.

A verificação usou Linux com GL Compatibility e Mesa llvmpipe. A preparação da primeira foto de cada cenário da sonda levou entre 1,18 e 2,13 segundos nesse ambiente. O teste do portal emite um aviso de duas instâncias no encerramento, também observado na 4.7.0. Os pacotes foram verificados com o Godot do ambiente. Instalação, seletor nativo de arquivos e desempenho em Android e Windows físicos continuam sem aferição. As novas pautas estão em português e os catálogos de outros idiomas têm lacunas.

# Streaming exterior de Costa Verde

O recorte usa a grade **de 250 m já gravada nos índices do mapa**, não converte o mundo para
256 m do plano do GDD. A janela pede 5 × 5 células e retém uma margem de uma célula ao sair.
Planeja de novo só quando muda a célula do foco, após pré-carga ou remoção. Até três tarefas
geram ou leem os dados. No caminho assíncrono entra no máximo uma célula pronta na árvore por
quadro. Início e teletransporte ainda esperam a colisão do destino, inclusive se ela já estava
na fila. Uma célula densa pode levar mais de um quadro de orçamento para virar nó.

O horizonte usa blocos de até 32 × 32 quadrados de 100 m, para que o Godot descarte blocos
fora da vista. O relevo e as normais nas emendas usam a mesma grade global. Os postes são
selecionados pelas posições reais, que às vezes extrapolam a célula de origem.

## Cache

- `user://cache/costa_verde/`: índice de campo e resultados estáticos do gerador, incluindo
  malhas, buffers de instâncias e colisões. Não contém saves, personagens ou recursos executáveis.
- Recriado conforme a exploração. Dados ou geradores diferentes, arquivo truncado ou falha de
  leitura levam à geração normal. O limite de 64 MiB é por entrada, não por mundo; se
  ultrapassado, a célula continua funcionando sem ser gravada.
- Em exportação sem código-fonte legível, incremente `WorldCache.VERSION` ao mudar geradores
  ou formato. Para medições sem cache, use `CostaVerde.setup(terrain, root, "")`.
- `WorldData.load_all()` avulso não grava nada por padrão. O jogo ativa o cache em `CostaVerde.setup`.

## Verificação

Após importar com Godot 4.7.2 na pasta do projeto:

```bash
bash tools/ci_run.sh stream_test
bash tools/ci_run.sh perf_test --quadros=400
```

O primeiro usa diretório vazio próprio. Compara a mesma janela na primeira e segunda passagem
por área urbana e mata, verifica a recuperação de corrupção, confere o índice, as malhas,
as luzes, as colisões e as trocas rápidas de foco. A contagem do horizonte compara a grade
inteira com os blocos que tocam uma área de teste; **não** é medição real da GPU.
Os tempos das janelas incluem espera de tarefas e criação dos nós, não as verificações.

O segundo mede a partida completa, incluindo outros sistemas. Execute duas vezes com o mesmo
perfil para separar a geração inicial da reabertura. As médias por célula em `stats_text()`
são custos individuais das tarefas, não tempo total decorrido, porque elas podem se sobrepor.
O modo sem tela não atesta taxa de quadros com iluminação e pós-processamento no Windows.

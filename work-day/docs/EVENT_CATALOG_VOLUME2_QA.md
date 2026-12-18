# Catálogo de ocorrências: volume II
Base: `9a96a1429b398371b1c83ad1974a890ee92c9806`, branch Work Day. Documento sem revelar roteiros.
- 60 cenas autorais novas, duas escolhas com consequências simuladas em cada uma, em seis arquivos. São 36 universais e oito exclusivas de cada empresa.
- 132 entradas no total: 24 originais, 48 do volume I, 60 do volume II. As 72 anteriores permanecem idênticas por entrada, na ordem anterior.
- IDs exclusivos `wdx_v2_*`, mesmo lote `social_v1`, mesma cota compartilhada de um modal novo/dia, peso e cooldown de 35 dias. Reaproveita os campos e o despachante já publicados: `empresa`, condição e período, papéis, efeitos e cue.
- Um tópico exclusivo pode ser marcado em um shard com `# empresa=agencia` (ou `advocacia`, `atendimento`). O compilador rejeita escopo inválido e continua compatível com os arquivos do volume I.
- Sem mudanças no Game, OfficeSim, HUD, animação, editor ou save. Nenhuma imagem externa ou conteúdo explícito. Sem texto de cena nos logs de aprovação.
## Testes
```sh
python3 -B work-day/tools/content/gerar_eventos.py
godot --headless --path work-day --editor --import --quit
godot --headless --path work-day -- --tool=event_catalog_test
godot --headless --path work-day -- --tool=event_catalog_volume2_test --natural
godot --headless --path work-day -- --tool=event_catalog_volume2_test --presentation=agencia
```
Repetir apresentação em `advocacia` e `atendimento`. Use HOME/XDG descartáveis para qualquer execução de Game.
- Volume II: 3.542 verificações, zero falhas. 44 cenas elegíveis e 16 excluídas pelo filtro em cada empresa. Total de 264 ramos: papéis, período, cooldown real, condição, duas consequências distintas, bloqueio de opção paga quando o orçamento não basta e conclusão do modal.
- Amostra natural de oito dias, duas execuções por empresa com mesma seed da simulação e seeds globais diferentes: sequência idêntica por empresa, no máximo um modal social/dia somando ambos os volumes, sem repetição em cooldown e sem vazamento de empresa. Dez cenas distintas do volume II apareceram na amostra, sem confundir esse resultado com o alcance controlado de todas as 60.
- Game/HUD/pose: seis tipos de reação, 32 verificações por empresa, 96 no total. Ator oficial, cue ativo enquanto o modal estiver aberto, sem teleporte ou reação no papel não escolhido e retorno à pose anterior após fechar. Executado headless; isso não valida aparência em Forward+, duração visual percebida ou FPS.
## Escopo restante
108 dos 250 eventos novos planejados estão escritos e testados em dois volumes. Restam 142 para o objetivo, além dos 24 originais. Novas ondas devem reutilizar a cota e o filtro publicado, incluir mais consequências baseadas em ações reais quando o motor expuser o contexto e refazer o teste de não diluição em sessões longas. Não declarar seguimento, contato, profissão ou mudança permanente quando só o texto existe.

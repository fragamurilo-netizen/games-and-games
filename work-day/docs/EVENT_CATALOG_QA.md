# Catálogo de ocorrências: volume 1
Base de conteúdo: `1b363e724d8bc8b79a09ce072fac9294856c12b0`. Documento sem revelações de enredo.
## Entrega
- 48 eventos novos autorais, 96 escolhas. Catálogo acumulado: 72, mantendo os 24 originais intactos.
- Três coleções: operação (20), convivência e políticas (16), clientes/gestão (12). Nenhum aumento de contagem por troca de fala, papel, empresa ou resultado.
- ID estável, cenário e duas resoluções escritas manualmente. A simulação usa condição de escritório, equipe/papéis e escolha com consequências estruturadas; orçamento limita as despesas e a última opção fica disponível. Intervalo individual de 35 dias.
- A forma compilada continua em `data/eventos.json`. As fontes editáveis são lotes UTF-8 em `tools/content/eventos_autorais/*.wd`. O compilador valida IDs/textos, expressões por contexto, papéis, marcas de fala, efeitos, compras e cues.
- `lote: social_v1` e `cue` são metadados para o despachante e apresentador correspondentes. O motor anterior ignora ambos, mas já executa as escolhas. A cota global do lote e a atuação no 3D não são validadas pelo delta apenas de conteúdo. Não conflitam com as 24 cenas originais.
## QA
```sh
python3 -B work-day/tools/content/gerar_eventos.py
godot --headless --path work-day --editor --import --quit
godot --headless --path work-day -- --tool=event_catalog_test
godot --headless --path work-day -- --tool=event_catalog_test --natural
```
48/48 entradas elegíveis em fixture nas três empresas. 288 ramificações passam pela resolução de opções real. Com os mesmos seeds e controle, a amostra original de 12 dias por empresa repetiu a sequência do próprio motor e encontrou 25 ocorrências novas no total. O teste atual também pode rodar a rotina curta, com seis dias por empresa. Não confundir fixture elegível com a frequência de uma partida específica.
## Extensão até 250 eventos inéditos
48 prontos. Faltam 202. Fases orientativas, sem contar variações como eventos:
1. 38 de processos e operação, incluindo interrupções, ciclos, qualidade e manutenção.
2. 32 de contratos, negociação e consequências financeiras.
3. 32 de trabalho coletivo, tensões, confiança e comportamento contextual.
4. 36 de carreira, responsabilidades, treinamento e passagens de função.
5. 36 exclusivos das três empresas, após o filtro de empresa integrado.
6. 28 de desdobramentos condicionados a decisões explícitas, após existir contexto de ações anteriores e acionamento de seguimentos.
Os novos lotes devem demonstrar alcance, opções com diferenças observáveis, persistência quando prometida, incidência e cues integrados. O volume 1 não implementa novas regras de simulação, não cria biografia nova, não usa modelos externos e não altera o editor nem o save.

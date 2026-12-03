# Validação visual da 1.15.0 — em andamento

- `referencia-anatomica.png`: referência isolada de 178 cm, 77 kg e 180 cm de envergadura; contorno e corpo usam a mesma geometria. As linhas marcam unidades de cabeça.
- `referencia-medidas.json`: marcos físicos calculados pelo motor, em cabeças.
- `atletas.json`: as 20 identidades exatas da primeira comparação, incluindo sementes, medidas e aparência. Nenhum atleta foi recriado para melhorar a comparação.
- `antes/`: capturas da referência V2 preservada no checkpoint `aab8445` (páginas 01 e 04 de `build/galeria-2.2-final`). Os rótulos 2.x são ensaios internos da V2.
- `estudo-visual-pre-anatomia/`: primeira revisão de cabelo, pele, equipamento e massa corporal, anterior ao pedido de refazer as proporções. **Não representa o esqueleto atual nem a comparação final.**

## Etapa pendente

A referência ainda não foi comparada lado a lado com uma fotografia real de atleta de altura e peso documentados. O ambiente respondeu 403 às tentativas de acessar Wikimedia e UFC; nenhuma fotografia real apropriada foi anexada. Não foi fabricada uma referência fotográfica com IA. A folha final dos 40 atletas aguarda essa etapa, conforme a ordem solicitada.

## Reproduzir

```sh
DISPLAY=:17 godot --path . --resolution 1000x1000 --script res://tools/anatomy_reference.gd
godot --headless --path . --script res://tools/anatomy_probe.gd
```

As imagens de auditoria são excluídas do APK. Instalação e desempenho em celular físico ainda não foram testados.

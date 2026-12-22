# Arte de reinado — recorte Cage Pulse

Autoria: vetores originais feitos para este patch, codificados dentro de `scripts/ui/title_art_kit.gd`. Sem fotos, marcas de ligas reais, fontes agregadas ou assets de terceiros. Tipografia e controles existentes do jogo continuam.

| Motivo | Estado | Silhueta / material | Escala |
|---|---|---|---|
| Ascensão | conquista confirmada | octógono de bronze e ouro, duas marcas ascendentes, raios curtos | SVG 112 px, 64 px pós-luta, 42 px evento |
| Guarda | defesa confirmada, retenção ou campeão atual (títulos distintos) | escudo azul-aço com emblema fechado e nervuras de proteção | SVG 112 px, mesmas escalas |
| Passagem | perda registrada | duas metades abertas, aço dessaturado, rosa no veio partido | SVG 112 px, 42 px, sem competir com o campeão |

Texto impresso permanece texto real e informa o evento sem depender da cor. “Nova defesa” só lê evento `defended`; retenção e vigência atual não são novas defesas. O perfil lê o cinturão atual real da divisão e a arte do evento aparece só para duelos concluídos com histórico confirmado. Não muda regras, saves, probabilidades, marcas, renderizador ou composição do placar de ranking. Sem animação, shaders ou trabalho por quadro. Três texturas de 112×112 no máximo (~147 KiB RGBA cruas, sem estimar VRAM total).

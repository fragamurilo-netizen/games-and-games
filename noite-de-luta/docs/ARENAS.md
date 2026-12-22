# Arenas da transmissão

O evento fornece sede, cidade, porte e tipo de card. O arquivo [venue_design.gd](../scripts/ui/fight2d/venue_design.gd) resolve os dados uma vez e compartilha a decisão entre as câmeras. Um nome conhecido tem prioridade sobre a cidade. Eventos sem arena identificada usam o porte e a cidade como referências visuais.

O catálogo tem 31 perfis, incluindo as sedes do calendário, três plantas genéricas e nomes equivalentes. A modelagem é autoral e estilizada. Quantidades de setores, dimensões na escala da luta, cores de assentos e luzes são escolhas artísticas. Nenhum desses valores determina bilheteria ou resultado esportivo.

- O [APEX](https://en.wikipedia.org/wiki/UFC_Apex) tem arquibancada curta, parede de estúdio, telão único e luz mais baixa. UFC APEX, Meta APEX e AFC Forum levam à mesma planta.
- A [T-Mobile Arena](https://www.populous.com/project/t-mobile-arena) tem dois volumes de camarotes sobre a plateia. Os tons de cobre e violeta vêm da descrição dos arquitetos.
- O [Madison Square Garden](https://www.msg.com/madison-square-garden) recebeu a [galeria suspensa](https://en.wikipedia.org/wiki/Madison_Square_Garden) com tirantes, iluminação na borda e vigas radiais.
- A [Etihad Arena](https://www.hok.com/projects/view/etihad-arena/) tem dois níveis de camarotes com luz quente. O [Singapore Indoor Stadium](https://en.wikipedia.org/wiki/Singapore_Indoor_Stadium) e [The O2](https://en.wikipedia.org/wiki/The_O2_Arena) usam estruturas radiais em alturas distintas.
- A [Saitama Super Arena](https://en.wikipedia.org/wiki/Saitama_Super_Arena) usa um grande salão em módulos. [Lumpinee](https://en.wikipedia.org/wiki/Lumpinee_Boxing_Stadium) recebe arquibancada próxima nas noites da ONE em Bangcoc. O [Tokyo Dome](https://en.wikipedia.org/wiki/Tokyo_Dome) é a referência para estádio em Tóquio.
- [Farmasi Arena](https://farmasiarena.com.br/), [Ibirapuera](https://en.wikipedia.org/wiki/Gin%C3%A1sio_do_Ibirapuera), [Arena CDMX](https://www.arenacdmx.com/) e as demais praças do calendário combinam os modelos de arquibancada, camarotes e teto. As equivalências entre nomes da arena de Sydney preservam a aparência do local.

No 2D, fachada e público percorrem a imagem em profundidades diferentes. No 3D, uma única MultiMesh agrupa as peças da arquitetura. A qualidade de imagem controla luzes, número de fileiras e detalhes dos espectadores. Há perfis separados de ombros e rostos, com inclinações e estaturas variadas. A semente da plateia é independente da luta.

A torcida 3D usa dois lotes para todas as fileiras, um para os troncos e outro para as cabeças. Nos níveis Alto e Ultra, o segundo inclui braços com ombro, cotovelo e punho articulados. A fase e o gesto variam por pessoa e a intensidade acompanha a ação da luta. A reprise grava o relógio e a reação do público para repetir o movimento nas duas câmeras. Com movimento reduzido, a arquibancada permanece parada.

## Conferência

```sh
godot --headless --script res://tools/venue_design_probe.gd
godot --resolution 888x512 --script res://tools/audience_probe.gd -- --out=/tmp/torcida
godot --resolution 852x568 --script res://tools/fight_strip.gd -- --sw=852 --sh=568 --case=arena --at=6 --cols=1 --scale=1 --out=/tmp/arena.png --org=ufc --sede="Madison Square Garden" --3d
```

Repita sem `--3d` no mesmo quadro. O teste sem janela usa as transformações calculadas antes da submissão à GPU. O teste com janela lê as transformações de volta da malha de instâncias.

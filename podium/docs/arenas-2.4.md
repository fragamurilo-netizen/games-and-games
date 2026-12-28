# Sedes da competição em 2.4

A opção **Sede da arena** escolhe a arquitetura antes da montagem. Vale para os campos de futebol de onze, hóquei sobre grama e lacrosse e para os ginásios montados por `Arch.arena`, incluindo as piscinas. A quadra de rua, o 3×3, a praia, a pista de atletismo e os percursos mantêm seu ambiente próprio.

| Sede | Campo | Ginásio |
| --- | --- | --- |
| Vale de Pasadena | Galeria de arcos nas cabeceiras, tribunas de imprensa em dois pisos, palmeiras e morros secos | Tons quentes, painéis escalonados e treliça espacial |
| Costa de Long Beach | Marquises de lona com mastros, guindastes do porto e névoa junto ao horizonte | Fachada interna ondulada, luz fria e abóbada |
| Baía de Tóquio | Camarotes e segundo anel nas arquibancadas grandes, frisos de madeira, torre de transmissão e prédios altos | Treliças em losango e forro modular |
| Alpes de Innsbruck | Marquise de madeira em serra, pinheiros e linha de neve variável nas encostas | Paredes ripadas com escoras, luz de tom âmbar e abóbada |

**Da prova** distribui as instalações entre as duas regiões californianas. Futebol e basquete usam Pasadena. Hóquei, lacrosse, handebol, vôlei de quadra, polo aquático, natação e nado artístico usam Long Beach. **Clássica** recupera o desenho arquitetônico da 2.3. As melhorias de textura do campo, estabilidade e gestos luminosos da torcida também funcionam com a arquitetura clássica.

## Referências e escolhas de arte

O plano oficial associa o futebol ao estádio de Pasadena e o handebol à arena de Long Beach. O horizonte portuário aparece na referência da praia de Alamitos. [Estádio de Pasadena](https://la28.org/en/games-plan/venues/rose-bowl-stadium.html), [Arena de Long Beach](https://la28.org/en/games-plan/venues/long-beach-arena.html) e [Praia de Alamitos](https://la28.org/en/games-plan/venues/alamitos-beach-stadium.html).

As sedes do jogo são fictícias. A distribuição das provas, as fachadas, as instalações portuárias e os perfis internacionais são escolhas de arte do PODIUM. Os cenários usam geometria procedural e materiais do projeto. Os placares e letreiros mantêm a identidade fictícia dos Jogos Mundiais 2028.

## Integração

- `Save.d["opcoes"]["sede_3d"]` guarda o índice em `Lugares.ARENAS`. O valor 0 é automático, de 1 a 4 seguem a tabela e 5 escolhe a clássica. O locutor usa outra opção.
- `Lugares.prepare` fixa a sede na raiz da prova. O setor reverso e os painéis de cobertura acompanham o nó que o trilho oculta. Os novos detalhes da arquibancada aproveitam a malha de cada setor. A vegetação usa os lotes de instâncias de `Arvores`.
- `district.gd` monta as estruturas e o horizonte da sede. `arch.gd` mantém as aberturas das paredes e os lados sem assentos da piscina. A escolha explícita do porte pelo jogador prevalece sobre as sugestões de planta e cobertura.
- `Lights` usa as treliças existentes. A cor das fileiras de refletores também chega ao reflexo do teto. O brilho dos celulares acompanha a distância ao lance, e a opção de movimentos reduzidos suprime flashes e a elevação dos aparelhos.
- O desgaste da pequena área e dos corredores, a faixa de segurança e o tom da grama usam as mesmas coordenadas no piso, nas cascas e nas folhas de perto. O perfil de corte de `Grass.pitch` e a física de `FieldWeather.surface` continuam independentes da sede. O horário e a chuva seguem as opções da partida.

## Como verificar

O ensaio monta as quatro sedes com a mesma semente para futebol e basquete e verifica a seleção, a arquitetura esperada e a resposta física do piso. Para conferir também piscinas e campos menores, passe os IDs em `--ev`.

```sh
bash tools/run.sh arena24_test
bash tools/run.sh arena24_test --ev=50livre,hoq_f,lax_m --sede=0,3,5
```

Na verificação da 2.4, `--ev=fut_m,basq_m,50livre,hoq_f,lax_m --sede=0,1,2,3,4,5` completou 30 montagens e 198 verificações sem falha no Godot 4.7.2 sem janela. O estado do gerador de números aleatórios da partida coincidiu nas seis opções ao final de cada montagem. O ensaio verifica a criação das cenas e a configuração. A validação de uma partida inteira cabe ao robô de `play_test`.

Com Vulkan, crie uma pasta de saída e indique seu caminho absoluto. A ferramenta fotografa a mesma câmera em cada sede e um segundo plano rente à relva nos campos. Use uma janela por vez para reduzir a pressão sobre a placa.

```sh
bash tools/run.sh --foto arena24_test --ev=fut_m,basq_m --sede=1,2,3,4 --hora=dia --q=2 --out=C:/temp/arenas
```

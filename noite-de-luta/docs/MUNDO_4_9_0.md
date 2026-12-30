# CagePulse MMA 4.9.0 · As ligas da carreira

## O que testar no jogo

1. Abra **CagePulse TV** no menu. Escolha uma das três exibições e assista ou assuma um dos cantos. As exibições têm um mundo separado da carreira.
2. Em **Início**, alterne entre agenda e resultados. A ação do destaque depende da data da luta e do cargo. O presidente tem acesso ao card da organização. O empresário consegue preparar a luta de sua equipe.
3. Entre em **Mundo**. Procure uma liga pelo nome ou país, filtre a região e abra o cartaz. O site da competição tem a agenda, os campeões e o regulamento. Em **A liga** ficam as informações históricas e os menus específicos das casas. Para trocar, toque na marca ou use as setas.
4. Na VFL, abra uma categoria a partir da chave da temporada. A tela indica o prêmio e quantos participantes seguem na disputa. Na Zenith, veja os detentores dos títulos. Quando ainda não há uma luta marcada, a capa usa a marca da competição.
5. Abra **Radar** e escolha um nome entre os destaques, atletas de até 25 anos, candidatos disponíveis ou alvos salvos. O cadastro diferencia participação em evento de vínculo com a liga. Confira o cartel e a comparação com o campeão. As ações dependem da elegibilidade do lutador, da equipe e do cargo. O custo e o prazo da observação aparecem antes da confirmação.
6. Marque um alvo ou configure avisos por organização e categoria. O correio pode acompanhar todos os cards, as disputas de título ou apenas os alvos. Quem está marcado tem prioridade sobre o filtro. O sistema reúne até dois destaques e novas oportunidades de contrato ou escalação em uma mensagem semanal por liga. Esses avisos não interrompem o avanço automático.
7. Em **Balanço**, filtre por peso e por 13, 26, 52 semanas ou toda a carreira. A barra indica a proporção de cada tipo de desfecho. Quando há amostra anterior, o traço compara com o intervalo anterior de mesma duração. Abra uma barra para ver as lutas. A lista oferece o replay quando houver gravação e o card nas demais. **Vídeos** também dá acesso ao arquivo por período.
8. Durante a luta, observe a emissora, a ficha dos atletas e as informações no relógio do round. As duas visualizações usam o mesmo pacote da competição. As estatísticas da transmissão vêm das ações observadas. A reprodução de trechos do arquivo não reconstrói totais de um round incompleto.

## Regras dos dados

A rota de cada casa vem de `Promotions.series_route`. O índice inclui o catálogo e as séries do calendário da carreira. O diretório pode crescer conforme são gerados eventos locais. Contar os nomes alternativos como outras organizações duplicaria resultados. As sete famílias gráficas compartilham a implementação de menus e transmissão. O escudo, a tipografia, o canal, o padrão, as cores e o desenho das faixas dependem da identidade da casa.

O radar usa `w.site.radar` por carreira. A ausência da chave equivale a nenhuma inscrição. A consulta não sorteia lutas. As ações de viagem, observação, negociação e escalação usam as condições dos sistemas existentes. As estatísticas usam a categoria da luta e apenas súmulas concluídas ainda preservadas pelo save. O arquivo pode reter uma parte dos cards antigos. O total da carreira reflete esse limite. O jogo não baixa vídeos ou resultados externos.

## Validação

No Godot 4.7.2, a partir de `noite-de-luta`, rode os testes abaixo em um perfil de teste.

```sh
godot --headless --import
godot --headless -s res://tools/check_scripts.gd
godot --headless -s res://tools/design_shots.gd -- --runner=competition_world_runner
godot --headless -s res://tools/design_shots.gd -- --runner=competition_radar_runner --test
godot --headless -s res://tools/tv_world_probe.gd
godot --headless -s res://tools/competition_tv_probe.gd
godot --headless -s res://tools/broadcast_profiles_probe.gd
godot --headless -s res://tools/world_fingerprint.gd -- --sequencial
godot --headless -s res://tools/world_fingerprint.gd -- --paralelo
godot --headless -s res://tools/world_sim.gd -- --weeks=52
godot --headless -s res://tools/world_sim.gd -- --weeks=52 --role=presidente
godot --headless -s res://tools/fight_soak.gd -- --n=100 --seed=7
godot --headless -s res://tools/direct_gamepad_test.gd
godot --headless -s res://tools/feet_scan.gd
godot --resolution 960x540 -s res://tools/design_shots.gd -- --runner=tv_houses_runner --out=/tmp/cage-2d
godot --resolution 960x540 -s res://tools/design_shots.gd -- --runner=tv_houses_runner --out=/tmp/cage-3d --spatial --short
```

- O catálogo apresentou 49 organizações na ficção e 53 em cada um dos mundos real e espelhado. O teste da TV inclui os nomes alternativos e cobriu 159 entradas em 2.862 combinações. As verificações adicionais de placar e perfil cobriram 414 e 825 casos.
- O save 4.3.0 da semana 26 apresentou 72 organizações, 203 eventos distintos e 625 súmulas. Na liga de topo, 68 lutas nas últimas 13 semanas e 69 no período anterior. A carreira nova de presidente apresentou 55 organizações e 58 eventos. Os saves 4.1.1 e 4.3.0 avançaram mais quatro semanas.
- O teste de 26 semanas nas duas modalidades produziu 616 lutas e a mesma impressão `b98d3530451348ba`. Também passaram 52 semanas como empresário e como presidente, 1.200 lutas, 90 verificações de controle, 24 de navegação no PC e 36.524 quadros de apoio dos pés.
- Nas capturas de TV, os mesmos 26 lances de dois personagens fictícios foram repetidos em seis casas em 2D e três em 3D. Não há pesagem nessa amostra. Os dados extraídos do APK e o PCK de Windows chegaram ao fim da demonstração com nocaute técnico e abriram o replay 3D no Godot em Linux.

## Limites

As capturas vieram do renderizador de compatibilidade em Linux com Mesa por software. Falta medir desempenho, toque e instalação em Android físico e testar o executável no Windows nativo. O encerramento de alguns testes gráficos ainda indica objetos pendentes no Godot. Nomes extensos podem aparecer abreviados nas barras estreitas. Há textos pendentes nos idiomas secundários. As sete famílias têm variações por casa e usam a arte disponível no jogo.

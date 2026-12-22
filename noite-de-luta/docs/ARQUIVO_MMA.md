# Histórico de lutas e acompanhamento

No Mundo real, abra **História → Histórico de lutas**. A busca aceita o nome e o apelido, inclusive sem acentos. Na carreira, use os filtros **Seguindo**, **Aposentados** e **Sem contrato exclusivo**. O último filtro se refere aos vínculos dentro da simulação. A saída de uma promoção por si só não confirma aposentadoria na vida real.

Toque no nome de um adversário para abrir a ficha dele. A navegação também funciona pelo editor do mundo, pela pesquisa esportiva, pelos torneios antigos, pelas eras, pelos prêmios, pelo Hall da Fama, pelo livro de recordes e pela seção **Outras ligas** do site de MMA. Se uma pessoa não tiver cadastro individual, o jogo abre o confronto disponível. Na ficha, **Seguir** guarda o acesso para outra consulta.

## Fontes e cobertura em 19 de dezembro de 2026

| Conteúdo | Cobertura |
| --- | --- |
| Sherdog | 224 históricos profissionais das 224 lendas com a marca de arquivo no cadastro de origem, inclusive as que voltaram ao elenco da temporada |
| Resultados desses perfis | 7.558 linhas, das quais 494 trazem marcação de título ou final do UFCStats |
| Outros adversários do Sherdog | 3.344 IDs, com 889 correspondências ao UFCStats por confronto inverso |
| UFCStats local | 4.630 fichas e 17.072 linhas de resultados |
| Outras ligas | 796 fichas de origem ESPN ou Sherdog com 10.638 resultados |
| Ligas históricas | 61 menções de campeões em seis organizações, com links para cada atleta |

Essas contagens se sobrepõem. Uma luta pode aparecer nos dois cartéis. A pesquisa sem carreira reúne 7.888 referências com chaves distintas, incluindo cinco fichas adicionais do catálogo editorial. Referências distintas podem pertencer à mesma pessoa quando as fontes têm grafias ou identificadores incompatíveis.

- [Anderson Silva](https://www.sherdog.com/fighter/Anderson-Silva-1356) tem 34 vitórias, 11 derrotas e 1 resultado sem efeito. O [perfil da promoção](https://www.ufc.com/athlete/anderson-silva) registra inatividade. O catálogo conserva a distinção entre esse status e uma aposentadoria confirmada.
- [Chael Sonnen](https://www.sherdog.com/fighter/Chael-Sonnen-4112) tem 31 vitórias, 17 derrotas e 1 empate. A ficha inclui sua aposentadoria do MMA em 2019.
- Os dois encontros pelo cinturão dos médios ficam disponíveis nos dois sentidos. O UFC 117 terminou por finalização no quinto round. O UFC 148 terminou por nocaute técnico no segundo.
- As fontes, datas de conferência e ligações do catálogo ficam em `tools/catalogo_real/revisados.json`. O jogo reúne os marcos da trajetória e as passagens por academias na aba Carreira. URLs e notas da revisão ficam fora da ficha.

Os históricos de adversários avulsos mostram somente o que foi localizado. O cartel completo de alguém não pode ser inferido a partir das lutas dos outros. Uma luta antiga de Gleison Tibau e três súmulas das outras ligas não identificam o adversário na base usada. Cada confronto continua acessível em sua própria ficha. Oito perfis têm divergência de nascimento entre as fontes. A ligação exige confronto, nome e ID revisado, e a ficha do arquivo omite a data conflitante. Desclassificações mantêm o motivo na luta individual e entram na terceira coluna do resumo de métodos da carreira.

## Carreiras e dados

Os IDs esportivos separam as fontes. Cada perfil consultado abre o lutador da carreira quando a ligação está disponível. Uma visita ao arquivo não cria um competidor, não altera o sorteio da semana e não muda o contrato. Os atletas que voltaram ao elenco usam o cadastro ativo. Um adversário sem identificação suficiente recebe uma referência do confronto baseada no atleta, no adversário, na data e no evento.

- Na carreira, os atletas do mundo usam os favoritos existentes. As fichas externas ficam em `w.lore.archive_follow` no mesmo save. Saves antigos sem a chave continuam válidos. Os cartéis já salvos permanecem intactos.
- Fora da carreira, os acompanhamentos ficam em `user://arquivo_mma_favoritos.json`. O conteúdo do arquivo histórico é local. A consulta ao histórico funciona offline.
- No mundo espelhado, os nomes, as organizações e os eventos seguem o mapa da carreira. O diretório omite URLs, fotos e o catálogo factual. Os vínculos esportivos continuam pelos IDs internos.
- Os resultados da atividade simulada são preservados. Nas lutas antigas reconstruídas, a ficha do adversário pertence àquela carreira. Os perfis completos do arquivo substituem a reconstrução das lendas cobertas.

## Reprodução e validação

O gerador usa Python 3 com lxml, as páginas profissionais do Sherdog salvas em HTML com o último segmento da URL como nome de arquivo e a mesma revisão local de CSVs do UFCStats usada em `tools/ufc_sample.py`. As páginas brutas e os CSVs ficam fora da distribuição. O JSON publicado contém as chaves de origem.

```sh
python3 tools/arquivo_mma.py PASTA_HTML PASTA_CSV
python3 tools/historia_build.py --real
python3 tools/catalogo_build.py
python3 tools/catalogo_audit.py
python3 tools/arquivo_mma_check.py
python3 tools/catalogo_build.py --check
python3 tools/catalogo_audit.py --check
```

O teste do arquivo confere nomes do espelho, IDs, resultados, cronologia e a integridade das 61 fichas, 14 equipes e 117 fontes das coortes anteriores. Os testes de cada coorte arquivada têm contagens fechadas da respectiva publicação.

Para testar a interface, use uma pasta de dados vazia e diferente em cada execução. O roteiro usa um slot de teste e verifica navegação por toque, busca, largura de 320 px, favorito externo, persistência após gravar e recarregar e os quatro retornos ao elenco.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --script res://tools/design_shots.gd -- --runner=arquivo_mma_runner
XDG_DATA_HOME="$(mktemp -d)" godot --headless --script res://tools/design_shots.gd -- --runner=arquivo_mma_runner --arquivo-espelho
XDG_DATA_HOME="$(mktemp -d)" godot --headless --script res://tools/real_catalog_test.gd
```

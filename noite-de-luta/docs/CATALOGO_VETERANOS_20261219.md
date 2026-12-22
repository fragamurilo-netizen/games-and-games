# Quinta coorte factual — recorte de veteranos

Candidato isolado após main 75f1c073 e coortes 346–349. Não é uma nova versão publicada. Nenhum Fighter ou Team é criado; os arquivos de elenco, Scout, histórico e lógica de gravação não mudam.

## Lacunas preenchidas

- Brian Stann: ID histórico arquivo_brian_stann, aposentadoria documentada pelo UFC em julho de 2013.
- Kenny Florian: ID arquivo_kenny_florian, aposentadoria de maio de 2012 e atuação posterior documentada pela biografia própria.
- Martin Kampmann: ID arquivo_martin_kampmann. Aposentadoria anunciada em janeiro de 2016 não deve ser confundida com a última luta de 2013.
- Mark Munoz: somente consulta, ligado ao registro Scout 179f1948dc234f1f. Não confundir com Alexander ou Johnny Munoz; nenhuma entidade nova foi criada. Despedida em Manila em maio de 2015.
- Florian Martial Arts Center: ficha documental em Brookline, cofundação de Kenny e Keith. Nenhuma filiação, contrato ou camp automático.

Total acumulado: 58 fichas factuais, 47 com vínculos runtime existentes, 13 academias/equipes. Não significa que todo o catálogo mundial esteja completo.

Joseph Benavidez já estava coberto e não foi reescrito. Rick Story não foi incluído: o perfil UFC informa Not Fighting e o artigo PFL acessível contém apenas título sindicado de MMA Junkie, sem corpo. Nenhum status atual foi inferido a partir disso.

## Fontes e limitações

URLs, data de verificação, evidência e forma de acesso estão em tools/catalogo_real/revisados.json. UFC foi consultado por texto indexado; aberturas diretas falharam em algumas páginas. A biografia de Florian e o site da academia foram abertos. A página da academia contém placeholders: não foram importados endereço nem horários, só nome, cidade e vínculo corroborado pelo fundador.

Não se importaram placares, anos de nascimento ou números atuais divergentes de cabeçalhos oficiais. Ano de nascimento, quando presente, identifica o registro legado existente, não uma nova revisão biográfica. Os quatro fatos foram adicionados sem alterar as 54 fichas, 12 academias e fontes anteriores.

## Testes

Use catalogo_build.py --check, catalogo_veteranos_check.py, catalogo_audit.py, real_catalog_test.gd e real_catalog_veteranos_runner.gd. Checkers das coortes anteriores têm contagens fechadas e permanecem como snapshots; o novo checker prova preservação semântica exata das quatro coortes anteriores.

Os runners usam saves sintéticos descartáveis. Não se tocou em save pessoal. As capturas são Linux por software, não Android. Conferir handoff/evidence para os resultados concluídos e avisos; não confundir execução de sinais de botões reais com toque humano.

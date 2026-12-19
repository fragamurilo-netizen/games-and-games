# Arquivo factual: terceira coorte e triagem da madrugada

Escopo: somente aposentadorias confirmadas e revisão de identidade. Base: main 75f1c073cc747aab738b68c262aadd97553ffb64, mais os dois pacotes anteriores. Esta não é uma versão 3.48. Não houve alteração de roster, regras de contratação, saves, versão, GitHub, APK ou publicação.

## Contagem auditável

Das 23 lacunas factuais confirmadas, 15 já tinham Fighter histórico, seis tinham ficha em Scout/perfis de ligas, mas não no Arquivo do MMA, e só duas não tinham entidade nos insumos consultados: Cosmo Alexandre e Dejdamrong Sor Amnuaysirichoke. Dejdamrong já era citado como adversário no histórico de lutas. Nada foi contado duas vezes e nenhum Fighter foi criado.

- IDs históricos reutilizados: Dominick Cruz, Donald Cerrone, Dustin Poirier, Anthony Smith, Cub Swanson, Michael Chiesa, Joanne Wood, Michelle Waterson-Gomez, Felice Herrig, Jessica Eye, Joseph Benavidez, Roxanne Modafferi, Angela Lee, Brandon Vera e Kanna Asakura.
- Consulta histórica de entidades já indexadas por Scout/perfis: Mike Pyle, Chris Leben, Julie Kedzie, Bibiano Fernandes, Martin Nguyen e Aung La N Sang.
- Consulta de duas entidades não listadas naqueles insumos: Cosmo Alexandre e Dejdamrong. Ambas têm fonte oficial ONE; a última competição profissional de Cosmo foi de muay thai, não uma luta a acrescentar ao cartel de MMA. A organização registra aposentadoria profissional ampla.
- O elenco e os IDs legados dos dois modos permanecem inalterados. As oito fichas sem vínculo com um Fighter existente não exibem botão para abrir ficha na carreira.

O Arquivo passa de 271 para 279 fichas, com 49 revisadas e 40 vinculadas a Fighter existente. As 10 academias revisadas nas duas coortes anteriores foram preservadas. Os novos status são de consulta: a abertura da carreira não sobrescreve jogador, contrato, equipe, status, atributos ou cartel com base neles. Não são censo completo nem certificação de todos os atributos legados.

## Auditoria de identidade

A triagem está em tools/catalogo_real/triagem_20261219.json. Dos sete conflitos, cinco já compartilham um ID nos dois insumos: Diego Ferreira, Felipe Franco, Javad Mahjoub, Ketlen Souza e Nina Milošević. O livro oficial dos Jogos Asiáticos confirma 1991 para Mahjoub. Idades informadas para os demais são pistas, não substituições à força. No grupo de Zhang Weili, dois insumos compartilham ID e a linha histórica não; no de Regina Tarin, só um dos dois insumos tem ID. Nenhuma alteração de identificador, ano ou merge foi executada.

A lista oficial ONE de 2022 traz cinco despedidas, das quais três qualificam-se no recorte de MMA: Vera, Cosmo e Dejdamrong. John Wayne Parr e Mehdi Zatout são excluídos desse recorte; as despedidas ali não comprovam carreira de MMA. Nenhum dos cinco nomes se sobrepõe aos agrupamentos por nome do auditor.

Os anúncios e perfis UFC adicionais cruzam cinco grupos por nome: Amanda Nunes e Miesha Tate efetivamente voltaram; Jorge Masvidal tem retorno anunciado; Cody Garbrandt tem despedida anunciada para fevereiro de 2027, ainda futura ao corte; Holly Holm está Not Fighting no UFC, sem confirmação de aposentadoria do MMA naquela fonte. Zero nova aposentadoria confirmada nesse cruzamento. Os outros 140 grupos não foram verificados neste lote e não representam 140 faltantes. Folayang teve atividade documentada pela ONE em julho de 2026; uma saída de academia não é aposentadoria.

## Reproduzir

- python3 tools/catalogo_build.py --check
- python3 tools/catalogo_audit.py --check
- python3 tools/catalogo_triagem_check.py
- Godot 4.7.2, tools/check_scripts.gd e tools/real_catalog_test.gd
- tools/release_compat_probe.gd nos saves de teste 2.1.0 empresário e 1.55.0 presidente
- tools/real_catalog_triagem_runner.gd por tools/design_shots.gd, nos dois modos, 320 px claro e 390 px escuro. Busca por Joanne Calderwood abre Joanne Wood; Cosmo tem ficha de consulta mas nenhum Fighter criado.

O gate da terceira coorte confere a integridade das duas anteriores por hashes, os IDs e aliases, e nove arquivos de roster/história/Scout. O gate específico da segunda coorte fica preservado como verificação do snapshot anterior. Fontes abertas quando disponíveis; alguns documentos UFC foram conferidos pelo conteúdo indexado e títulos/descrições oficiais, não por vídeo ou íntegra quando inacessível. Capturas do Linux/OpenGL não certificam Android, APK ou sessão longa.

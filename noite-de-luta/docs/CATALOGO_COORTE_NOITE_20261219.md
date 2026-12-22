# Catálogo factual: segunda coorte da madrugada

Base: commit `75f1c073cc747aab738b68c262aadd97553ffb64` mais o primeiro pacote `cage346-catalogo`. Este incremento não é uma versão 3.47, release, APK ou push. Não altera o roster, os IDs de Fighters/Teams, o histórico bruto, os atributos, os carteis ou saves existentes.

## Lacunas preenchidas

Onze pessoas que já existiam no jogo passam a ter ficha factual documentada: Randy Couture, Chuck Liddell, Matt Hughes, Rich Franklin, Michael Bisping, Forrest Griffin, Maurício Shogun Rua, Glover Teixeira, Frankie Edgar, Carlos Condit e Chan Sung Jung (The Korean Zombie). A ligação usa o ID histórico existente e o ano de nascimento como barreira; nenhuma pessoa jogável foi criada por nome.

Seis academias recebem documentação primária: Xtreme Couture, American Top Team, American Kickboxing Academy (AKA), Tristar Gym, Jackson Wink MMA e Teixeira MMA & Fitness. AKA era ausente no catálogo legado; é uma ficha factual, não uma nova academia simulada criada à força no save. ATT e AKA são entidades distintas. A sede documentada da Teixeira é Bethel; o dado legado de Danbury não é migrado no save. Glover aparece como técnico documentado e Couture como fundador, sem transformar esses vínculos em contratos de atleta.

O arquivo continua com 271 entradas. A cobertura revisada sobe de 15 para 26 pessoas, das quais 25 têm identidade ligada ao mundo jogável. As academias documentadas sobem de 4 para 10, em 37 fichas canônicas. As 15 pessoas, quatro academias e fontes anteriores permanecem semanticamente idênticas. Não é cobertura completa do MMA.

A busca agora encontra os aliases documentados, como Shogun e Korean Zombie, sem gerar outra ficha. Liddell mantém uma única identidade para a aposentadoria de 2010, retorno em 2018 e nova aposentadoria em 2020. A aposentadoria de Edgar é específica do MMA; participação em outra modalidade não é tratada como retorno ao MMA.

## Fontes e escopo factual

URLs, editor, observação e justificativa por fato ficam em `tools/catalogo_real/revisados.json`. As novas fontes são UFC, IMMAF, site do atleta, sua agência e sites oficiais das academias. Algumas páginas UFC estavam acessíveis pelo índice da busca, mas não pela abertura integral: não houve download da página completa nem validação audiovisual do vídeo. O link do Forrest foi trocado pelo artigo textual oficial que registra a coletiva do UFC 160. Seu `status_at` representa a publicação de 26/05/2013; não redefine o dia local do anúncio, na noite anterior.

As pequenas biografias usam fatos esportivos e profissionais públicos. Não há vida privada, saúde, familiares, atributos psicológicos ou histórias inventadas. Campos desconhecidos não são completados por inferência. Cargos antigos têm data; não se afirma que permanecem atuais. A revisão não certifica automaticamente os carteis e atributos legados.

## Gates

Godot correto: 4.7.2, não o 4.8 disponível como padrão na máquina.

- `python3 tools/catalogo_build.py --check`: resultado determinístico atualizado.
- `python3 tools/catalogo_audit.py --check`: identidades canônicas únicas; 3.007 linhas, 2.076 chaves normalizadas, sete conflitos e 145 grupos apenas por nome continuam explicitamente pendentes.
- `python3 tools/catalogo_cohort_check.py`: hashes confirmam preservação da primeira coorte e de seis insumos de roster/história; IDs/aliases das novas fichas conferidos, sem colisão entre as pessoas revisadas.
- `tools/check_scripts.gd`: 666 scripts, zero erros.
- `tools/real_catalog_test.gd`: 101 verificações aprovadas. Ambos os modos, novos aposentados ligados ao ID correto e fora do matchmaking, roundtrip de save, retorno deliberado e bloqueios de memorial, homônimos não fundidos, consultas sem mutação, sem duplicação de atleta no mundo.
- `tools/release_compat_probe.gd`: save 2.1.0 empresário com 1.328 atletas e save 1.55.0 presidente com 1.323 atletas, quatro semanas cada, regravação e zero falhas.
- `tools/real_catalog_cohort_runner.gd`: cenas reais, não mockups; controles reais acionados por sinais, História → Arquivo → busca por alias → perfil → academia → ficha do atleta. Claro 320 px e escuro 390 px em empresário e presidente, 96 verificações, zero falhas; 24 capturas PNG. Não é teste manual de toque físico.

As capturas de Glover e Teixeira foram inspecionadas: texto e navegação presentes, sem estouro horizontal. O subtítulo de vínculos usa truncamento previsto pelo componente legado. O runner foi executado em Linux/OpenGL via llvmpipe. Android, APK e sessão longa não foram testados. A execução final do runner registrou oito instâncias ObjectDB pendentes no encerramento de cada modo; não é evidência de ausência de vazamento em jogo. Nenhum teste foi ocultado por causa desse aviso.

## Integração posterior

Aplicar depois do primeiro pacote, conferindo os hashes do manifest. O delta é restrito ao catálogo, busca por aliases, testes e documentação. Não substituir uma árvore com alterações concorrentes. Não houve push, merge na main, APK ou alteração de versão. Esta coorte não resolve os sete conflitos globais nem a revisão dos demais aposentados/academias.

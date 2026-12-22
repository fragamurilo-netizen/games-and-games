# Sexta coorte factual: RIZIN

Recorte conferido em 19/12/2026. Candidato isolado sobre a quinta coorte; sem publicação, alteração de versão, APK ou main.

## Conteúdo

| Pessoa | Marco confirmado | Integração segura |
| --- | --- | --- |
| Takeya Mizugaki | Anúncio de aposentadoria em junho de 2020; última luta em agosto de 2019 | Ligado ao `arquivo_takeya_mizugaki`, sem criar outro atleta |
| Masanori Kanehara | Aposentadoria após Super RIZIN 4, em 27/07/2025 | Ficha factual; referências Scout e regional auditadas, mas sem atribuir novo ID runtime |
| Miyuu Yamamoto | Despedida do MMA no RIZIN 45 em 31/12/2023; atividade posterior no boxe documentada pela agência | Ficha factual, sem criar Fighter, cartel ou resultados |

Reversal Gym Tachikawa ALPHA: academia em Tachikawa, com Masanori identificado como representante no site próprio e filiação documentada pela RIZIN. A ficha não muda equipes, contratações nem camps da carreira.

Total do candidato: 61 pessoas documentadas, 48 ligações a identidades existentes e 14 academias documentadas. As 58 pessoas, 13 academias e fontes das cinco coortes anteriores ficam semanticamente idênticas. Estes números descrevem o arquivo factual, não um censo completo, nem 61 atletas novos.

## Fontes primárias

- [RIZIN: anúncio de Mizugaki](https://jp.rizinff.com/_ct/17367059). Publicação japonesa em 03/06/2020; a legenda da última luta informa 18/08/2019.
- [RIZIN: identidade de Mizugaki](https://jp.rizinff.com/_tags/%E6%B0%B4%E5%9E%A3%E5%81%89%E5%BC%A5). Nome bilíngue e nascimento conferidos com a identidade histórica.
- [RIZIN: Kanehara no Super RIZIN 4](https://jp.rizinff.com/_ct/17780682). Depoimento após o combate registra a aposentadoria na data do evento.
- [RIZIN: perfil de Kanehara](https://jp.rizinff.com/_tags/%E9%87%91%E5%8E%9F%E6%AD%A3%E5%BE%B3?p=3). Nome, nascimento e academia confirmados. Hiromitsu Kanehara é outra pessoa.
- [RIZIN: despedida de Miyuu](https://jp.rizinff.com/_ct/17676722). Cerimônia de aposentadoria após a luta no RIZIN 45.
- [U-PROJECT: Miyuu](https://www.u-pro-inc.com/management/%E5%B1%B1%E6%9C%AC-%E7%BE%8E%E6%86%82). Nascimento, nacionalidade canadense adquirida em 2015 e passagem para o boxe profissional em 2026. Uma linha da tabela troca o ano do RIZIN 45; foi rejeitada em favor da fonte oficial do evento e do próprio texto da agência. Dados familiares e informações privadas não foram importados.
- [ALPHA: apresentação própria](https://reversal-alpha.jp/concept.html). Nome da academia, cidade e representante.

## Identidade e lacunas

- Kanna Asakura já tinha ficha: nenhuma reescrita ou duplicação.
- Masanori Kanehara: Scout `f3a078277b3b8ff4` e regional `M66:14`, nascimento em 1982. Hiromitsu Kanehara: Scout `eda579d906cf0ca2`, nascimento em 1970. Não houve merge por sobrenome.
- Miyuu não tinha ID histórico suportado. Um registro documental não equivale a criar uma lutadora contratável.
- A busca existente usa normalização latina. Um teste exploratório em japonês falhou; os nomes japoneses ficaram nas fontes de identidade, sem depender de aliases japoneses nos três atletas. Busca Unicode permanece fora desta coorte, sem reescrever o buscador.
- Permanecem sete grupos de conflito e 145 grupos de nomes sem ID comum na auditoria anterior; nenhum foi resolvido por suposição.
- Aposentadoria factual do MMA e estado da carreira simulada continuam separados. Não se bloqueia a vida esportiva fora do MMA nem se reescreve a história de saves.

## Validação

Rodar `tools/catalogo_rizin_check.py`, `tools/catalogo_build.py --check`, `tools/catalogo_audit.py --check`, `tools/check_scripts.gd`, `tools/real_catalog_test.gd` e o runner `tools/real_catalog_rizin_runner.gd` em diretório de usuário descartável contendo `cage351`. Compatibilidade: 11 fixtures legadas, quatro semanas cada, ambos os modos.

Os testes e a inspeção visual final ficam no pacote de evidências. Não equivale a QA de Android, APK ou validação física de touchscreen.

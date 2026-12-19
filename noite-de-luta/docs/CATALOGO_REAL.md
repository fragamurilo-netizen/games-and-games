# Arquivo factual de atletas e equipes

Recorte conferido em **19/12/2026 UTC** (noite de 18/12 no Brasil). Implementação incremental para o catálogo existente do Cage Pulse, não uma promessa de cobertura mundial.

## O que está pronto neste corte

- Arquivo pesquisável de atletas e academias, acessível em História e na ficha do atleta, em organização e empresário.
- 271 entradas no arquivo: as 266 lendas existentes e cinco fichas de consulta adicionais. Dessas, **15 pessoas** têm revisão factual específica: oito aposentadorias do MMA, quatro atletas com atividade documentada, dois casos de inatividade na promoção e um memorial. As demais entradas estão explicitamente não revisadas.
- 14 dessas pessoas já estão ligadas a IDs do mundo jogável. Bruna Brasil possui ficha factual, mas nenhum atleta novo é inventado para preencher uma lacuna de identidade no elenco.
- Fighting Nerds, Freestyle MMA, Vale Top Team e City Kickboxing com vínculos separados entre equipe, academia-base e camp. VTT não é apresentada como filial dos Nerds. Uma visita a CKB não vira filiação permanente.
- Ruffy: Fighting Nerds como vínculo histórico; Freestyle MMA no recorte de 2026. Caio Borralho, Carlos Prates e Jean Silva permanecem vinculados aos Nerds segundo as fontes consultadas. Bruna aparece conforme o perfil oficial, sem inferir contrato ou aposentadoria.
- Aldo: primeira aposentadoria, retorno de 2024 e nova aposentadoria de 2025 na mesma identidade. GSP, Khabib, Miocic, Cormier, Joanna, Lawler e Demetrious Johnson têm marcos e pequenas biografias profissionais com fontes.
- Randleman: memorial, sem causa de morte ou informações familiares. Identidade falecida não retorna nem pode ser marcada em lutas, inclusive em saves antigos sem o novo metadado.
- Arlovski: retirada a falsa data de aposentadoria de junho de 2024 do insumo e do resultado do gerador histórico. O perfil UFC só comprova inatividade na promoção; não comprova aposentadoria nem volta ao MMA. A ficha permanece no arquivo e não volta por sorteio. Não se usa atividade em boxe ou bare-knuckle para inferir status no MMA.

## Contrato de dados

`tools/catalogo_real/revisados.json` é a fonte revisada. Cada pessoa tem um `canonical_id` persistente, referências externas, identificadores legados explícitos, URLs primárias e data de conferência. `verified` significa que os textos, estados e vínculos adicionados neste recorte foram revisados; **não certifica todos os atributos, carteis, datas de nascimento ou dados gerados herdados do jogo**. O ano de nascimento herdado serve de barreira de segurança para não anexar a biografia a uma ficha editada.

Campos desconhecidos continuam desconhecidos. Datas de observação não são datas de contratação. Os textos são pequenas paráfrases de fatos esportivos e profissionais públicos, não biografias copiadas. O módulo não inventa parentes, saúde, vida íntima, trabalho atual ou academia para preencher ausência de fonte. Traços e relações simuladas não são fatos da pessoa real.

Reproduzir sem rede:

```
python3 tools/historia_build.py --real
python3 tools/catalogo_build.py
python3 tools/catalogo_build.py --check
python3 tools/catalogo_audit.py
python3 tools/catalogo_audit.py --check
```

O gerador histórico mudou semanticamente apenas Arlovski neste corte. O catálogo é separado dos dados simulados; nenhum JSON de save muda de esquema.

## Identidade e duplicação

Nomes, acentos e apelidos são candidatos de busca, nunca autorização de merge. Runtime exige UFCStats ou um ID histórico já ligado ao mesmo `Fighter.id`, além de barreiras contra fichas renomeadas. Dois personagens com o mesmo nome, ano e país, mas sem a mesma referência, continuam distintos. O retorno de Aldo não cria outro atleta.

`tools/catalogo_real/identidade_pendencias.json` enumera a base inteira: 3.007 linhas, 2.076 chaves de nome, 886 grupos recorrentes entre fontes. São 734 grupos com referência compartilhada, 145 candidatos apenas por nome e sete grupos com divergência de ano/ID. Há dez conjuntos de grafias diferentes associados à mesma referência externa. **Repetição entre fontes não equivale a duas pessoas duplicadas no save.** Os sete conflitos e os 145 grupos sem referência comum continuam pendentes; não se declara zero duplicatas no universo inteiro.

Os IDs de `Team` nos saves não são fundidos. O arquivo factual usa aliases documentados para a entidade, sem apagar academias simuladas, camps, filiais ou histórico. A normalização da cobertura do catálogo usa outra chave legada e conta 2.078 chaves: não é um censo de pessoas e não se deve misturar esse total com as 2.076 chaves do auditor.

## Saves e comportamento

A correção inicial roda somente em nova carreira Mundo real oficial, após construir a história e antes do matchmaking. Não roda como migração de saves. Consultar o arquivo não transfere atletas, reescreve cartel, retira decisões do jogador ou consome o RNG.

Aposentados documentados não retornam por sorteio. A função existente de retorno deliberado continua possível para vivos; a ficha mantém o mesmo ID e cartel. Falecimento documentado é bloqueio separado, inclusive para um save antigo que não tenha o metadado. Registros inativos, sem confirmação de atividade no MMA, não são promovidos automaticamente ao elenco ativo. O booleano legado `retired` também funciona como indisponibilidade do arquivo; o painel factual esclarece que isso não transforma Arlovski em aposentado real.

Uma carreira nova com o relógio de 2023, 2024 ou 2025 respeita as transições documentadas de Aldo. Isso é teste do módulo de abertura, não um novo seletor de temporadas nem suporte geral do jogo a eras anteriores.

## Gates e limites

- `tools/check_scripts.gd`: compilação integral.
- `tools/real_catalog_test.gd`: dois modos, identidade, homônimos, equipes, datas antes/depois do retorno, falecidos em saves antigos, ausência de retorno automático, retorno deliberado, preservação de alterações do jogador e roundtrip de save.
- `tools/real_catalog_runner.gd`: interface real renderizada, navegação História → Arquivo → Equipe → Atleta → Ficha; claro 320 px e escuro 390 px, ambos os modos.
- `tools/release_compat_probe.gd`: saves arquivados 2.1.0 empresário e 1.55.0 presidente, quatro semanas cada.

Os testes visuais usam Godot Linux/OpenGL em software. Não são teste em aparelho Android nem validação de APK. Não há push, APK ou alteração de versão neste pacote.

## Próximos lotes e critério de conclusão

1. Revisar as 131 linhas de aposentadorias, priorizando saída de promoção, última luta sem anúncio e retornos cancelados. Frank Mir e Ben Rothwell são exemplos de casos pendentes, não novas conclusões factuais.
2. Resolver os sete conflitos de identidade com fontes primárias e revisar os 145 grupos apenas por nome. Não apagar IDs legados: se for necessária uma união real, preservar aliases e referências de saves em migração separada, testada e reversível.
3. Ampliar fontes e vínculos das outras academias. Há 36 entradas canônicas no arquivo, apenas quatro revisadas; camps e filiais precisam de evidência própria.
4. Ampliar biografias profissionais e marcos de carreira dos demais integrantes. Nenhum atleta deve receber vida privada ou história inventada para aumentar a contagem.
5. Só declarar catálogo completo quando cada registro do escopo tiver identidade resolvida, status datado, fontes, vínculos conhecidos/desconhecidos explícitos e os mesmos gates de save e interface aprovados.

Rollback: remover a rota/botão e reverter os arquivos do patch, restaurando os insumos originais fornecidos na cápsula de revisão. Os campos extras em `vida` são compatíveis com o formato extensível existente. Não excluir nem regravar os saves do jogador para fazer rollback.

### Resultado do corte validado

Em 19/12/2026 UTC: 665 scripts compilados sem erro; gate lógico e save nos dois modos com zero falhas, incluindo 14 identidades verificadas reabertas corretamente após serialização; compatibilidade dos dois saves antigos com zero falhas; navegação e largura nos quatro cenários de UI com zero falhas. As capturas nativas mostram as telas reais, não mockups. O encerramento do runner visual registra seis instâncias ObjectDB pendentes ao sair; é um aviso de shutdown, não um teste de ausência de vazamentos durante sessões longas. Validação Android e teste prolongado continuam pendentes.

## Incremento posterior

A segunda coorte de 19/12/2026 está documentada em `CATALOGO_COORTE_NOITE_20261219.md`; os números acima descrevem o primeiro corte, não a cobertura atual.

# Chat offline do Work Day

Conversa por texto é aberta na ficha da pessoa, perto dela, em uma área comum. Não atravessa o bloqueio do elevador/prédio ou permite conversar em locais privados. Enquanto aberto, pausa o expediente, mantém foco no campo e restaura a velocidade ao fechar.

A interface interpreta um vocabulário local e limitado. Usa a pessoa e o projeto reais; o projeto selecionado permanece por ID após mudar a ordem. O jogador pode retomar o assunto, perguntar sobre agenda, selecionar projeto e pedir devolutiva, solicitar café ou orientar retorno ao trabalho. Café e supervisão chamam as regras do OfficeSim; agenda e atualização chamam as mesmas validações dos aplicativos locais. Pedido com mais de uma ação ou negação não dispara nenhuma das ações. Uma resposta desconhecida explica o limite do chat.

As últimas 12 interações reconhecidas por pessoa guardam intenção, resposta ficcional e contexto do projeto no arquivo social da própria empresa. Texto bruto digitado não é gravado. Esta é uma extensão retrocompatível: arquivos sociais sem player_chats continuam válidos. Não usa API, rede, credenciais, pesquisa externa ou inferência de consentimento; não lê mensagens pessoais, segredos ou fichas indisponíveis. Não é um chatbot aberto nem salva a campanha completa.

Testes Godot 4.7.2 Linux headless: as três empresas, intenção ambígua e negativa não mutantes, compartilhamento com café/supervisão/projeto/agenda, lembrança entre dias e recarga, e UI com foco/pausa/restauração; sem verificação gráfica ou pacote Windows.

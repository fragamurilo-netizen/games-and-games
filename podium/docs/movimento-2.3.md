# Recuperação depois de um esforço breve

A animação já calculava o esforço pelo giro dos membros e pela velocidade. No levantamento de peso, a prova também informa a carga enquanto o atleta sustenta a barra. Esse trabalho aparece no rosto e na musculatura. Quando o movimento acabava, a respiração de repouso podia voltar ao nível de quem ainda não tinha competido. O cansaço acumulado numa tentativa curta era pequeno.

## O que muda

`Manner` guarda uma medida visual do esforço recente. A subida é rápida no levantamento de peso e nos lançamentos. Na escalada e na ginástica, o esforço se acumula mais devagar e permanece por mais tempo. Nos saltos, a inclinação do tronco é menor. A primeira expiração abaixa os ombros, o tronco cede e o pescoço compensa parte da inclinação. Com o descanso, a frequência e a amplitude retornam gradualmente ao ritmo habitual de cada pessoa.

`Acabamento` usa a mesma fase para expandir peito e abdome. A camada só aparece na postura livre de repouso. Mãos ocupadas, alvos de cinemática inversa, movimento técnico, reação, queda, celebração ofegante e pose do editor têm prioridade. A simulação mantém o esforço medido, a resistência, o tempo de cada ação e o resultado da prova. Os coeficientes são escolhas de animação e não foram calibrados em indivíduos reais.

## Como conferir

```sh
bash tools/run.sh motion23_test
bash tools/provas.sh "peso_m esc_guia_f solo cama_m dardo plataforma_f" "1 2 3"
```

O primeiro comando passou em 179 verificações no Godot 4.7.2 sem tela. O ensaio emparelha duas fichas idênticas. Apenas uma recebe um segundo de esforço simulado. Depois de um décimo de segundo com a mão ocupada e meio segundo em repouso livre, a camada de recuperação teve os pesos abaixo. O peso de mistura varia de 0 a 1 e não é uma medida fisiológica.

| Prova | Peso aos 0,5 s |
| --- | ---: |
| Levantamento de peso | 0,730 |
| Escalada guiada e solo | 0,603 |
| Trampolim acrobático e plataforma | 0,559 |
| Dardo | 0,616 |
| Futebol, controle fora do grupo | 0,000 |

A diferença entre 30, 60 e 120 Hz ficou abaixo de 0,001. A raiz e o apoio permaneceram iguais aos do controle. O retorno de um alvo de pé interrompeu a camada sem modificar a pose em relação ao controle. O peso caiu abaixo de 0,035 após doze segundos. O teste mede os dados de pose e a entrada da deformação da malha. A duração visível de cada pausa depende de quando a prova aceita um novo gesto.

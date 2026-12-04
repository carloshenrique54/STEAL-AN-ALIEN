# Eventos de servidor (Etapa 8)

GDD seção 11 e passo 8 da seção 16. Números em `shared/Config/Events`.

## Como funciona

- Um evento por vez. Do começo de um ao começo do próximo passam 10 a 12 minutos (o primeiro
  conta da abertura do servidor). O sorteio não repete o evento anterior; com dois eventos no
  MVP, eles se alternam.
- 15 s antes vêm a sirene e a faixa no alto da tela com a contagem; durante o evento a faixa
  mostra quanto falta.
- A agenda é lógica pura (`Logic/EventSchedule`). `EventService` a segue, liga os efeitos de
  `server/Events/<Id>` e replica nos atributos do Workspace `EventId`, `EventPhase`
  (`Warning` ou `Active`) e `EventEndsAt` (`GetServerTimeNow`). Quem entra no meio vê o estado.
- O cliente (`EventController`) só desenha: faixa, sirene, OVNI, cápsulas caindo, céu e raios.

## Chuva de OVNIs (90 s)

- Um OVNI voa sobre a Cratera e solta uma cápsula a cada 4 s (no máximo 12 no mapa; nenhuma nos
  últimos 8 s). A cápsula cai em 2 s e deixa um alien já fora do esconderijo por 25 s.
- Raridade sorteada no servidor quando a cápsula pousa, com o teto da Cratera e Rare ou melhor em
  dobro. O Secret, que a isca comum não solta, pode sair (cerca de 0,02% por cápsula).
- **A Cratera abre para todo mundo** (decisão de 04/12/2026): as cercas da Cratera e do Cânion,
  que é o caminho, caem durante o evento. Quem não tem a credencial só pode arpoar os aliens das
  cápsulas; as rochas das duas zonas continuam exigindo a compra (Detector, iscas e Arpão).
- No fim, as cápsulas livres somem. As cercas voltam 10 s depois (ou quando acabar o puxão de uma
  cápsula, se alguém ainda estiver puxando), e quem não tem a credencial é posto para fora.
- A cápsula é um esconderijo sem rocha (`HuntService:DropCapsule`, atributo `Capsule`): não conta
  nos limites de 40 esconderijos e 15 aliens soltos e some em vez de se esconder.

## Tempestade Radioativa (60 s)

- Cada alien solto e cada alien de câmara é atingido por um raio uma vez, em um instante sorteado
  (os soltos, antes de voltarem a se esconder). Nenhum raio nos últimos 3 s.
- Cada atingido tem 15% de chance de ganhar uma mutação, sorteada com os pesos da Câmara de
  Mutação. **A mutação de graça nunca piora**: só vale se multiplicar mais que a atual.
- Na câmara, a Gosma já produzida é paga e o alien passa a render o novo valor na hora. O dono
  recebe um aviso. Valem os mesmos destaques para o servidor da Câmara de Mutação.
- Solto, o alien muda de visual na hora (até no meio de um puxão) e a mutação vai junto na
  captura.
- Ficam de fora: mochila, reserva, alien em experimento e alien sendo levado.

## Testar

Comandos de chat (Studio ou admin):

| Comando | Efeito |
|---|---|
| `/evento` | Mostra o evento em curso ou quanto falta para o próximo |
| `/evento ovnis` ou `/evento tempestade` | Anuncia o evento (com os 15 s) |
| `/evento tempestade ja` | Começa sem aviso |
| `/evento fim` | Cancela o aviso ou encerra o evento |

Para ver a tempestade agir nas câmaras, encha a base antes (`/nivel 3` e vários `/alien Zorp`):
com poucas câmaras é comum nenhum alien ganhar mutação.

### Resultado (04/12/2026)

No Studio, em um lugar local (`tools/teste-local.project.json`), com um jogador:

- Chuva de OVNIs: aviso com sirene e contagem, OVNI, cápsulas, cercas abertas sem credencial,
  Arpão e captura de um alien de cápsula, fim antecipado, cercas voltando 10 s depois e o jogador
  posto para fora.
- Tempestade Radioativa: céu esverdeado, 12 aliens de câmara atingidos (1 mutou, com aviso e
  Gosma/s nova), alien solto mutado capturado com a mutação, fim aos 60 s.
- Simulador de celular (Samsung Galaxy A06): faixa entre os menus e o radar; some durante o puxão.

Falta testar: com vários jogadores, em celular de verdade e em servidor publicado, e ver a agenda
automática correr sem comando (a regra é testada no Lune).

## Para polir depois

Ideias levantadas em 04/12/2026, ainda sem decisão de design:

- Repensar cada evento individualmente.
- Alguns eventos aleatórios e outros fixos.
- Novos eventos.
- Tempestade Radioativa: o céu ir fechando aos poucos antes de ela começar.

## Decisões e limites

- A faixa do evento fica no alto, no centro: o canto superior direito já é da Gosma.
- Os efeitos visuais e os sons são provisórios (o mesmo bipe do jogo faz a sirene).
- Fora do MVP: Apagão, Fuga em Massa, Queda da Nave-Mãe, Invasão Alienígena, Avistamento Secreto
  e Mutagênese Global.

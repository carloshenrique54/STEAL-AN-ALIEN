# Roubo e defesa (Etapa 7, GDD seção 10)

## Como funciona

1. O ladrão entra pela porta destrancada. O botão "Roubar" só aparece para quem tem câmara livre.
2. Segurar 2 s (tecla E). O servidor confere todas as proteções e se o ladrão está mesmo dentro
   da base, perto da câmara.
3. O vidro da câmara sobe, a lâmpada da porta pisca com sirene, e o dono vê a borda vermelha
   piscando, a faixa de alarme e a seta para casa. Amigos no servidor também são avisados.
4. O alien vai nas costas do ladrão, que fica 35% mais lento, sem Arpão nem iscas. Aliens Mythic
   ou acima acendem um holofote vermelho que o servidor inteiro vê.
5. O dono ou um amigo atordoa o ladrão com o Bastão (tecla R; no celular o botão BASTÃO toma o
   lugar do Arpão quando há um ladrão a até 24 studs). 2 s parado, e o alien volta voando.
6. A posse só passa quando o ladrão coloca o alien numa câmara livre dele ("Colocar alien").
   A mutação vai junto. A Gosma que o alien tinha produzido é paga ao dono antigo.

## Proteções

| Proteção | Regra |
|---|---|
| Offline | Nada se perde: o alien só muda de dados na entrega. Quem sai no meio, de um lado ou de outro, fica com o que era seu. |
| Novato | 15 min de jogo acumulado: não é roubado nem rouba. A porta mostra o tempo que falta. |
| Trava da Porta | Nível 1: botão vermelho na sala, 60 s (75 e 90 s com melhoria), recarga de 60 s contada do fim da trava. |
| Depois de um roubo | Porta trancada sozinha por 2 min, mesmo se o dono sair e voltar. |
| Câmara Selada | 1 selo (até 3 com melhoria). O alien selado não oferece "Roubar". |
| Mesma vítima | 1 roubo bem-sucedido por ladrão contra a mesma vítima a cada 10 min. |
| Anti-predador | Quem tem valor de base total acima de 20× o da vítima não consegue roubá-la. |
| Experimento | Alien na Câmara de Mutação não pode ser roubado. |
| Alarme (nível 1) | Aviso ao dono e aos amigos no começo do roubo. |
| Lasers (nível 3) | Corredor na entrada com dois feixes em ritmo visível. Quem carrega e toca num feixe aceso solta o alien. |

O alien também volta para casa se o ladrão morrer ou sair, se o dono sair, se passarem 150 s, ou
se o ladrão se mover mais depressa do que um carregador conseguiria (trapaça).

## Decisões que o GDD não fixa (preliminares, em `Config/Security` e `Config/Upgrades`)

- Custos das melhorias: Trava 10 mil e 200 mil; Câmaras Seladas 40 mil e 800 mil.
- Bastão: alcance 10 studs, recarga 1,2 s, um ladrão por golpe; paredes e porta trancada barram.
- Porta trancada: só o dono passa; os outros são postos para fora. Quem já estava fugindo com um
  alien dali ainda consegue sair.
- Alarme vem de graça no nível 1 e os lasers vêm com o nível 3 (não são compra à parte).
- Selar é feito no próprio alien (segurar C ou tocar no botão); não há selo automático, porque a
  Ficha do Espécime ainda não existe.
- Tempo máximo carregando: 150 s. Ritmo dos lasers: 1,4 s aceso, 1,6 s apagado, o segundo feixe
  meio segundo atrasado.
- O limite por vítima e o escudo ficam salvos no perfil (v5), então trocar de servidor não zera.
- Mochila e Arpão de quem já carrega: uma câmara livre fica guardada para o alien roubado, e a
  base não pode ser melhorada no meio do roubo (seria um teleporte para casa).
- O Radar de Bolso continua na tela durante o roubo: no toque fica abaixo dos menus, longe da
  faixa do alto; no teclado e mouse, embaixo à direita. (Antes do refino da HUD ele sumia no
  toque.)

## Onde está no código

- Regras puras e testadas: `Logic/Steal`, `Logic/DoorLock`, `Logic/Seals`, `Logic/Laser`.
- `AlienService`: roubo em andamento, transferência de posse e selos.
- `SecurityService`: porta, escudo, novato e expulsão. `StealService`: roubar, carregar, Bastão,
  lasers, fiscalização. `FriendService`: amizades no servidor.
- Cliente: `TheftController` (avisos e Bastão), `SecurityController` (porta, lasers, sirene e
  quais botões aparecem), `State/TheftState`.

Todo ProximityPrompt novo precisa da marca `OwnerPrompt` (só o dono vê) ou `VisitorPrompt`.

## Comandos de teste

| Comando | Faz |
|---|---|
| `/novato fim` ou `inicio` | Encerra ou recomeça a sua proteção de novato |
| `/nivel 3` | Reconstrói a sua base no nível 3 (lasers) |
| `/amigo Player3` | Liga ou desliga a amizade (no teste local ninguém é amigo) |
| `/roubo Player1` | Diz o que impede você de roubar cada alien dele |
| `/limpardefesa` | Destranca a porta, zera recarga, escudo e o seu histórico de roubos sofridos |

## Roteiro do teste do GDD (servidor local, 3 jogadores)

Dá para testar num lugar separado, sem Rojo e sem tocar no lugar publicado nem no save (o
arquivo local não tem DataStore, então nada é gravado):

```powershell
rojo build tools/teste-local.project.json -o build/teste-local.rbxl
```

Abra `build/teste-local.rbxl` no Studio, aba Test → Server & Clients, 3 jogadores. Player1 é a
vítima, Player2 o ladrão e Player3 o amigo. Os comandos valem para quem os digita.

Cuidado: com um `rojo serve` de outra pasta no ar, o plugin pode conectar sozinho ao abrir o
arquivo e trocar o código pelo dela. Confira no painel do Rojo e, se preciso, desconecte e use
`rojo serve tools/teste-local.project.json --port 34873` (o projeto de teste se recusa a
sincronizar em lugar publicado).

Preparo: Player1 digita `/alien Zorp Dourado`, `/alien Abduktor` e `/gosma 10000`.

| # | Proteção | Passos | Esperado |
|---|---|---|---|
| 1 | Novato | Antes de qualquer `/novato`, Player2 segura "Roubar" | Aviso de que ele só pode roubar daqui a alguns minutos |
| 2 | Novato da vítima | Player2: `/novato fim`; tenta de novo | Aviso de que Player1 está protegido; Player1: `/novato fim` libera |
| 3 | Câmara livre | Player2 enche as 6 câmaras com `/alien Zorp` | O botão "Roubar" some; vender um (X) faz voltar |
| 4 | Trava | Player1 aperta o botão vermelho com Player2 dentro | Player2 é posto para fora e não entra; Player1 passa; letreiro conta o tempo, depois a recarga |
| 5 | Câmara Selada | Player1 segura C no Zorp Dourado | Luz dourada e "SELADO"; Player2 não vê "Roubar" nele |
| 6 | Experimento | Player1 muta um alien; Player2: `/roubo Player1` | "Alien em experimento não pode ser roubado" |
| 7 | Carregar e Alarme | Player2 rouba o Abduktor | Alien nas costas, passo lento, sem ARPÃO nem ISCA; Player1 vê borda, faixa e seta; sirene; holofote vermelho |
| 8 | Bastão | Player1 bate (R) perto de Player2 | 2 s atordoado com estrelas; o alien volta voando |
| 9 | Amigo | Player3 tenta bater: nada. Player1: `/amigo Player3`; repetir o roubo | Agora Player3 recebe o aviso e atordoa |
| 10 | Lasers | Player1: `/nivel 3`; Player2 rouba e atravessa um feixe aceso | O alien volta; passando com ele apagado, não |
| 11 | Entrega | Player2 rouba e usa "Colocar alien" numa câmara dele | Alien (com mutação) passa para Player2; porta de Player1 trancada por 2 min |
| 12 | Mesma vítima | Passados os 2 min, Player2 tenta Player1 de novo | "Você já roubou Player1 há pouco" |
| 13 | Anti-predador | Player1: `/limpardefesa`. Player2: `/alien Null Cosmico`, vende um Zorp (X) e tenta | "Player1 é pequeno demais para você" |
| 14 | Dono sai | Com outro par liberado, a vítima sai enquanto é roubada | O ladrão fica sem o alien; a vítima o encontra ao voltar |
| 15 | Ladrão sai | O ladrão sai enquanto carrega | O alien volta para a câmara da vítima |

O item 14 só confere o "ao voltar" com o salvamento de verdade ligado (lugar publicado); no
lugar local o progresso some quando o jogador sai.

### Resultado (03/12/2026)

Os 15 itens passaram no servidor local com 3 jogadores (no 14, sem o "ao voltar"). No simulador
de celular (Samsung Galaxy A06) passaram: "Roubar" segurado no toque, BASTÃO no lugar do ARPÃO,
"Colocar alien", a faixa sem cobrir a coluna da esquerda nem a Gosma e o radar saindo durante a
faixa; os botões "Selar" e "Vender" aparecem no alien. O teste achou três coisas, já consertadas:
o letreiro da porta cortado pela parede, a recusa do roubo avisada duas vezes e o quadro da isca na
tela de quem carrega.

Falta testar em celular de verdade e em servidor publicado (salvamento e atraso de rede).

## Fica para depois

Câmeras (nível 2) e Armadilhas (nível 4) são atualização, fora do MVP. Também ficam para depois a
reação do alien nas costas do ladrão, o botão "Voltar para a base" e as artes e os sons finais.

# Animações do caçador

## Escolha de estilo
Três estilos comparados em vídeo (`tools/blender/cacador.py`). Escolhida a mistura: **andar e
correr** do desenho animado, **parado** do cientista maluco.

## Como funciona
- As poses são fórmulas em `shared/Logic/HunterMoves` (as mesmas da prévia), escritas no
  `Transform` das juntas R15 em cada tela. Nada é publicado na conta.
- O ciclo anda pela distância percorrida; a velocidade mistura parado, andar e correr. O quadril
  sobe e desce conforme o pé de apoio, na escala do `HipHeight` do avatar.
- Pulo, queda, escalada, assento, tombo e emotes continuam os do Roblox. Avatar R6 fica como antes.
- Sem a ferramenta na mão (guardada ou carregando alien), o braço direito balança como o esquerdo.

- Depois do primeiro teste no jogo as pernas ficaram mais a prumo que na prévia.

## Pegadas
- Tocam quando o pé encosta (duas por ciclo): areia fora, batida seca dentro do laboratório.
- Areia em uso: a segunda ("areia seca"), escolhida pelo usuário. Três opções em `Config/Footsteps`; no Studio, `DebugFootsteps` (1 a 3) no Player, pelo
  cliente, troca na hora. Os áudios são gratuitos da Creator Store, de outros criadores: se um
  for retirado pela moderação, o passo fica mudo.

## Correr
- Andar 16, correr 22; fôlego de 5 s, que volta em 4 s; zerou, espera recuperar um quarto.
- PC: segurar Shift; a barra de gomos entra pulando de baixo e desce sumindo
  depois de encher (sem movimento para quem pede menos animação). Toque: botão das
  setas acima do Arpão (liga e desliga), com o fôlego num anel em volta. Zerado, fica vermelho.
- Não corre quem carrega alien roubado, está no puxão ou atordoado.

## Roteiro de teste
Testado pelo usuário: as poses aparecem. Faltam os itens abaixo depois dos ajustes.
1. Parado, andar e correr com avatar R15: pés no chão, ferramenta apontada para a frente.
2. Pular, cair, subir numa escada e dançar (`/e dance`): ficam as animações do Roblox.
3. Shift: corre, a barra esvazia, para sem fôlego e volta.
4. Celular simulado: botão de correr não encosta no Arpão nem na Isca; some no puxão.
5. Roubar um alien: não corre; Bastão atordoa e ninguém anda nem pula.
6. Abrir o relógio: o braço esquerdo sobe como antes.
7. Dois jogadores: um vê o outro andar e correr.

## Ferramenta
- O `HarpoonService` põe `HuntAct` ("Shot", "Pull", "Captured", "Perfect", "Escaped") e
  `HuntActAt` no Player; cada tela monta a pose (`HunterMoves.Act`).
- Coice no disparo; no puxão, duas mãos, corpo para trás e o caçador virado para o alien; tremida
  no tranco (só na tela de quem puxa, junto do cabo vermelho); comemoração na captura (maior na
  perfeita); ombros caídos quando o alien foge.
- Sem pose com a ferramenta guardada ou o relógio aberto. Andando, as pernas seguem o passo.

### Roteiro de teste
O usuário testou as poses no jogo e aprovou; a lista não foi confirmada item a item.
1. Disparar no vazio: coice.
2. `/sair` e arpoar: vira para o alien, duas mãos na ferramenta, o cabo sai do bocal.
3. Brutamontes: no tranco o corpo treme.
4. Capturar, capturar sem erro e deixar escapar.
5. Aspirador e Raio Trator: as mãos ficam bem neles.
6. Dois jogadores: um vê o puxão e a comemoração do outro.

## Mercadores e soldados
- Só visual; números e falas em `Config/NpcMoves`, poses em `Logic/NpcMoves`.
- Mercadores (`MerchantAnimationController`): cada um cuida da própria loja numa rotina calculada
  pela hora do servidor (`Config/ShopRoutines`, `Logic/ShopRoutine`), igual em todas as telas. Os
  caminhos saem do meio da loja e o teste confere que não atravessam móvel. As pernas usam o passo
  do caçador (`Logic/HunterMoves.Walk`); o Cósmico flutua.
  - Zé Sucata martela na bigorna (faísca e som), leva sucata à pilha e à balança, mexe na bancada
    e enxuga a testa. Dona Cometa sacode potes, conta moedas, mexe o barril, dá comida no aquário e
    dança. O Colecionador examina redomas com a lupa, lustra, anota e pensa. O Cósmico carrega os
    pedestais, faz malabarismo e medita no ar.
  - Quem chega à frente da loja faz o mercador largar tudo e vir ao balcão: cumprimento com balão,
    atenção e comemoração no negócio (atributo `DealAt` da barraca). Especiais chegam e vão embora
    com clarão.
  - Para não ter tranco entre gestos, os trechos entram e saem aos poucos (o teste confere que
    nenhum gesto salta de um quadro para o outro) e cada junta alcança a pose com um pequeno atraso
    (`SmoothSeconds`); o controlador comanda todas as juntas, sem voltar ao parado do Roblox.
  - O corpo na tela vai atrás do ponto do caminho (`ShopRoutine.Glide`): arranca, freia e faz
    curva macio, sem o passo piscar. O mercador não tem Animator (`CatalogNpc.Spawn` com `posed`):
    nada disputa as juntas com o controlador.
  - Objetos na mão em `client/Effects/ShopProps`; ímã, lanternas, iscas, anéis e luzes das lojas em
    `client/Effects/ShopFx` (atributos `Motion`, `Group`, `Pivot`).
  - Com menos movimento, o mercador fica no balcão com gestos leves e a loja fica parada.
- Soldados (`GuardController`): agacham ao pousar e antes de decolar, com areia; rifle baixo no
  ar; miram na altura do alvo; coice e cápsula a cada tiro.

### Roteiro de teste
Ainda não testado no jogo.
1. Chegar perto de Zé Sucata e Dona Cometa; vender e comprar.
2. `/mercador colecionador`, `/mercador cosmico`, `/mercador fim`.
3. Entrar numa zona sem credencial: pouso, tiros, saída.
4. Conferir se as mãos não atravessam o balcão ou o chapéu.

## Efeitos de ação
- Só visual; números em `Config/ActionFx`, contas em `Logic/ActionFx`. Formas e cores são peças
  (`client/Effects/Burst`), para aparecer igual no gráfico baixo.
- Disparo (`Effects/Shot`): clarão na ponta e um projétil por ferramenta (ponta de arpão, anéis de
  vento, anel de luz) na cor do cabo. Acertou: estrelas; errou: areia e pedrinhas (fumaça se o
  tiro acabou no ar).
- Fim do puxão: coluna de luz e estrelas na captura; dourada, maior e com anel na perfeita; poeira
  na fuga. Quem puxou, com "Cenas animadas", vê a cena de antes e só o clarão.
- O `HarpoonService` replica o ponto em `HuntAim`; o `ActionFxController` escuta `HuntActAt`.
- Gosma ganha (só na própria tela, `GosmaHudController`): "+valor" ao lado do contador, gotinhas
  em escadinha e, em ganho grande, respingos verdes saindo do boneco.
- Movimento reduzido: traço parado no lugar do projétil, sem pedaços voando nem número subindo.

### Facho do puxão e sons
- `client/Effects/Cable`: Arpão com cabo de energia, pulsos e garra no alien; Aspirador com
  redemoinho em espiral; Raio Trator com cone, anéis e halo. No tranco tudo fica vermelho e treme.
- Configurações: "Som" (tudo), "Música da captura" e "Sons de efeitos" (disparo e Gosma), salvos
  no perfil.
- Música da captura: opções em `Config/CaptureMusic`; `/somcaptura <1-5>` toca e escolhe na
  sessão. Em uso: a 2 ("resposta certa"), escolhida pelo usuário.

### Roteiro de teste
O usuário testou os efeitos e aprovou; faltam o facho novo, os botões de som e as músicas.
1. Atirar no chão e para o céu; atirar num alien (`/sair`) com cada ferramenta.
2. Capturar, capturar sem erro e deixar escapar, com "Cenas animadas" ligada e desligada.
3. `/coletar` com pouco e com muito acumulado; vender um alien.
4. Celular simulado: o "+valor" não cobre a Gosma nem a Mochila.
5. Dois jogadores: um vê o disparo e a captura do outro.

## Memória por objeto

Estado guardado por Instance usa tabela comum com `shared/Util/InstanceMemory.Watch`. Tabela com
chave fraca (`__mode = "k"`) perde a entrada com o objeto ainda vivo: foi a causa das animações dos
mercadores "resetando" e travando (medido no Studio em 05/12/2026). Um teste barra o padrão.

## Rastro na areia

`client/Effects/SandTracks` (números em `Config/Footsteps.Tracks`): cada passo na areia deixa uma
pegada que some em alguns segundos; correndo, sobe uma nuvem com grãos. Vale para todos os
caçadores, só na tela de quem vê.

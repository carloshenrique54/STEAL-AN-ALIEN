# Mapa vivo

Plano de 05/12/2026, aprovado no mesmo dia com o mapa montado pelo código (opção A). **M1 feita**;
as outras etapas ainda não. Parte das ideias de `docs/IDEIAS.md`. O GDD continua sendo a fonte do
design.

## Contornos, bordas e cercas (feito, 05/12/2026)

Pedido do usuário depois da M1. Vale por cima dos números da seção da M1.

- **Nada de círculo perfeito:** bordas das zonas e paredão são perfis ondulados (`Logic/Shape`). O
  Deserto recua na frente das bases e a fuga dos aliens segue o contorno.
- **Bases perto da borda:** anel de raio 520 (era 300); o paredão fica por volta do raio 640.
- **Morros e dunas** em volta e entre as zonas, com círculos sem esconderijos.
- **Cercas com 4 portões** nos graus 22,5, 112,5, 202,5 e 292,5. Qualquer um passa; sem a
  credencial, alarme em seguida, 4 soldados descem do céu e atiram (aviso de 2,5 s, 17 de dano a
  cada 0,45 s: queda em uns 4,75 s). Morrer devolve o alien roubado, mantém a mochila e volta à
  base. **Muda o GDD**, onde a cerca barra a passagem.
- **Distâncias a pé** (16 studs/s): da base à cerca do Cânion ~14 s, à Cratera ~23 s; entre bases
  vizinhas ~25 s (era ~14), entre opostas ~65 s. Atravessar o mapa carregando um alien leva ~100 s,
  dentro do limite de 150 s. A prancha flutuante da M4 passou a fazer mais falta.
- **Mercadores:** ver `docs/MERCADORES.md`.

## Relevo, muro militar e soldados (feito, 05/12/2026)

Pedidos do usuário jogando.

- **Chão irregular:** ondulações baixas de areia em triângulos low-poly (`Config/Map.Relief`,
  `Logic/Relief`, `Util/Ground.Height`). Não é o Terrain do Roblox. Rochas, aliens, iscas, cápsulas
  e setas pousam na altura delas.
- **Montinho do tutorial:** monte de facetas (`server/Map/SandPile`).
- **Muro de base militar** (`server/Map/FenceBuilder`): chapas de metal de 26,5 studs, faixa amarela
  e preta, placas de perigo no meio do painel, portões com pilares e uma barreira invisível até 70
  studs. **Muda o jogo:** o muro agora também barra o disparo do Arpão (os portões não).
- **Fios elétricos matam** quem encosta (`Config/Intrusion.Wire`, `Logic/Intrusion.TouchesWire`,
  decidido no `GuardService`), com ou sem credencial. Do chão, nem pulando se alcança: é preciso
  subir em algo. Muro derrubado por evento não dá choque.
- **Soldados:** personagens R15 com farda e capacete do catálogo (`Config/Intrusion.Outfit`: camisa
  e calça de Thinking Project, capacete de Shadow Revenants), o jetpack do Roblox nas costas e rifle
  (`server/Guards/SoldierTemplate`, `client/Guards/Soldier`). Chegam e vão embora voando.
- Regra para todo NPC novo: personagem do Roblox com roupa pronta do catálogo
  (`server/Npc/CatalogNpc`).

### Testado no Studio (05/12/2026)

Andar sobre o relevo, montinho e Detector; pular contra o muro; fio mata e chão não; muro aberto
pela Chuva de OVNIs (sem colisão e sem choque); portão sem credencial, soldados correndo, atirando,
decolando; PC e celular simulado (Galaxy A06).

**Não visto:** disparo barrado pelo muro jogando, aparelho de verdade, dois jogadores, FPS.

## M1: chão, céu, horizonte e Cratera (feito)

Tudo em `Config/Map`; `Logic/MapLayout` calcula as peças (puro, testado) e `server/Map/MapBuilder`
monta em `Workspace.Scenery`, criado pelo `MapService` junto com o céu.

| Model | O que é |
|---|---|
| `Ground` | disco de areia (raio 920) e o tom avermelhado do Cânion |
| `Crater` | chão roxo da Cratera e rachaduras de luz |
| `Rim` | borda de pedra entre os raios 118 e 129, com entradas em 0°, 90°, 180° e 270° |
| `Scraps` | destroços em volta da nave |
| `Wreck` | a Nave-Mãe cravada, na mesma pose em que a abertura termina a queda, e o facho roxo |
| `Horizon` | paredão contínuo no raio 730 (fecha o mapa) e 18 mesas atrás |

- Cerca de 370 peças, todas ancoradas, em Models `Persistent`. O teto é 1.500.
- A atmosfera **só aparece se houver um `Sky` no Lighting**: o `MapService` cria um se faltar.
- Mudança no jogo: a Cratera passou a começar no raio 30 (a nave fica no meio), para nenhum
  esconderijo nem alien entrar nela; as cápsulas dos OVNIs caem a partir do raio 34.
- A abertura esconde `Wreck`, `Crater`, `Rim` e `Scraps`, que só existem depois da queda; a borda,
  as rachaduras e os destroços surgem no impacto. O anoitecer dela passou de 17,7 para 17,1.
- O lugar de teste (`tools/teste-local.project.json`) perdeu o chão antigo, e o ponto de nascimento
  saiu do meio.

### Testado no Studio (05/12/2026)

Menu, abertura (antes e depois do impacto, e tudo de volta no fim), vistas do chão no PC e no
celular simulado (Galaxy A06), Chuva de OVNIs (cápsulas nos raios 60 e 76), passagem pela entrada
da Cratera, bloqueio pela borda e pelo paredão, esconderijo mais próximo no raio 31.

**Não visto:** aparelho de verdade, servidor publicado, FPS, e a Cratera de perto com o boneco. Com
a qualidade gráfica baixa, o Roblox pode deixar de desenhar as montanhas do lado oposto do mapa.

### Antes de publicar

Conferir o place publicado: chão ou cenário antigo fica por cima ou por baixo do novo, e um
`SpawnLocation` no meio nasce dentro da nave (o servidor avisa no log).

## Como o mapa era antes da M1

| Peça | Estado |
|---|---|
| Zonas | Discos no centro: Cratera (raio 0–110), Cânion (130–230), Deserto (380–700) |
| Bases | 8 terrenos no raio 300, de frente para o centro |
| Cenário | Só rochas de esconderijo, cercas, bases e aliens em greybox |
| Chão | Plano na altura 0; esconderijos, fuga, eventos, cercas e abertura contam com isso |
| Céu | Nenhum ajuste pelo código |
| Andar | 16 studs/s: da base à Cratera ~12 s; atravessar o mapa inteiro ~88 s |

O GDD pede: laboratório de desenho animado no deserto da Área 51, céu roxo e laranja sempre claro,
areia alaranjada, rochas vermelhas, SmoothPlastic e Neon. Deserto com cactos de cristal e carcaças
de carro; Cânion com destroços e gêiseres de gosma; Cratera com a nave cravada e névoa roxa.

## O que as referências ensinam

Estudo feito por artigos e fórum, **sem jogar** os jogos citados.

| Fonte | Lição | Como entra aqui |
|---|---|---|
| [Tutorial de mundo aberto (DevForum)](https://devforum.roblox.com/t/ruskis-tutorial-5-how-to-design-an-open-world-map/3554962) | Cada local com um marco alto e uma cor própria; pelo menos três à vista; uns 40 s entre um e outro; coisas pequenas no caminho; mapa compacto e cheio vale mais que grande e repetido | Nave no centro + 5 marcos no deserto; não aumentar o mapa agora |
| [Arte de ambiente (documentação do Roblox)](https://create.roblox.com/docs/tutorials/curriculums/environmental-art) | Greybox primeiro, depois peças reaproveitáveis, depois montar e otimizar | Mesma ordem nas etapas |
| [Streaming (documentação do Roblox)](https://create.roblox.com/docs/workspace/streaming) | Modelo `Persistent` ocupa memória para sempre: só para pouca peça | Só as montanhas do horizonte, com poucas peças grandes |
| [Posse de rede (documentação do Roblox)](https://create.roblox.com/docs/scripting/security/network-ownership) | O servidor não confere a física de quem tem a posse de um veículo | Começar sem veículo de física |
| Lumber Tycoon 2 (wikis de fãs, fontes fracas) | Regiões bem diferentes e lugares escondidos alcançados por um caminho | Um segredo por marco, mais tarde |

Do Arizona e do Grand Canyon: paredes em camadas (creme, vermelhão, roxo, chocolate), mesas e
colunas de topo chato porque a camada dura protege a mole, arco de pedra, cacto grande de braços,
posto de beira de estrada, cratera de impacto. Tudo redesenhado no nosso low-poly; nenhuma arte,
nome ou layout copiado.

## Proposta

### Desenho geral

- **Centro:** a nave cravada, alta, com um facho roxo. É o marco que se vê de qualquer lugar.
- **Cratera:** borda de pedra levantada, com quatro entradas.
- **Cânion:** colunas e paredes em camadas, gêiseres de gosma, destroços da nave.
- **Bases:** ficam onde estão; ganham uma trilha de cada porta até o centro e outra até o deserto.
- **Deserto, cinco marcos a uns 40 s a pé um do outro:**

| Marco | Cor que o identifica | O que se vê de longe |
|---|---|---|
| Posto da Estrada | turquesa | caixa d'água e letreiro apagado |
| Arco Vermelho | vermelho | arco de pedra |
| Antena da Área 51 | branco e amarelo | prato girando |
| Ferro-velho | ferrugem | pilha de carcaças e um guindaste |
| Mesas Gêmeas | roxo | duas mesas altas com aves em volta |

- **Rastro de destroços** do deserto até a Cratera: guia o novato sem seta (história "A Queda da
  Nave-Mãe").
- **Horizonte:** anel de montanhas e mesas depois do raio 700, que também fecha o mapa.

### Regras de jogo que o cenário respeita

- O chão de caça continua **plano**. Relevo dentro das zonas obrigaria a mudar esconderijos, fuga,
  eventos e cercas; fica para depois, se fizer falta.
- Cada marco tem um círculo sem esconderijos (raio do marco + 30 studs, a folga da fuga) em
  `Config/Map`; `Logic/SpotPlacement` ganha essa regra e teste no Lune.
- Nada do cenário treme, solta partícula ou parece rocha de esconderijo: esses são os sinais da
  caça.
- Orçamento para celular: até 1.500 peças ancoradas no mapa inteiro; enfeite sem colisão de raio,
  sem toque e, se pequeno, sem sombra.
- Conferir de novo a abertura, a câmera do menu e a Chuva de OVNIs.

### Onde o mapa mora

Hoje o CLAUDE.md diz que o mapa vive no place publicado, fora do Git.

| Opção | Ganha | Perde |
|---|---|---|
| **A. Montado pelo código** a partir de `Config/Map` (recomendada) | versionado, testável, eu consigo construir e revisar; combina com o low-poly | ajuste fino é por número, não arrastando peça |
| B. Montado à mão no Studio | liberdade total de escultura | fora do Git, sem teste, quem monta é você |
| C. Terrain do Roblox gerado uma vez | relevo bonito | textura realista foge do estilo; precisa salvar o place |

Com a A, o CLAUDE.md muda. Não sei o que existe hoje no place publicado: antes de publicar, olhar se
há chão ou cenário que fique por baixo do novo.

### Mapa vivo (só no cliente, sem rede)

Bolas de mato rolando, gêiseres de gosma, fumaça e névoa na nave, prato da antena girando, holofote
e drone de patrulha, um OVNI passando longe, aves sobre as mesas, redemoinhos de areia, cactos de
cristal pulsando. Tudo perto da câmera, com limite de quantidade, parado com "reduzir movimento"
quando for efeito de tela. Som ambiente depois, pelo `State/Audio`.

### Locomoção

1. **Prancha flutuante** (primeiro): um botão; o servidor aumenta a velocidade (16 → 26) e mostra a
   prancha. É andar normal: sem física nova, bom no celular. Não vale carregando alien roubado,
   atordoado, no puxão nem dentro de base. Comprada em Gosma, como o Radar (mudança no GDD).
2. **Gêiseres que lançam** no Cânion, longe das cercas: diversão barata.
3. **Jipe** de dois lugares, estilo carro de verdade: só depois do teste fechado. Precisa de posse de
   rede com conferência no servidor, tratar capotagem e controles de toque.
4. O Jetpack continua onde o GDD pôs: atualização.

### Animações próprias

Aliens com amassa-e-estica feito por código (respirar, piscar, pular), uma base para cada uma das 3
famílias do GDD. Animações do personagem (montar, carregar, arpoar) precisam ser publicadas na sua
conta; ficam por último.

## Etapas

Uma branch por etapa, teste no Studio (PC e celular simulado), merge só com o seu OK.

| Etapa | Entrega | Mexe no jogo? |
|---|---|---|
| M1 | céu, chão, montanhas do horizonte, nave e borda da Cratera | não |
| M2 | cinco marcos, trilhas, rastro de destroços, Cânion | só onde nascem esconderijos |
| M3 | mapa vivo | não |
| M4 | prancha flutuante e gêiseres | sim |
| M5 | animações dos aliens | não |

## Custo de fazer agora

No GDD, o próximo passo é o **teste fechado** (passo 10) e o acabamento vem depois. Fazer o mapa
antes adia a primeira prova com jogadores de verdade. Meio-termo sugerido: M1 e M2, teste fechado,
e então M3 a M5.

## Em aberto

- Ordem depois da M2: teste fechado antes do resto, como sugerido, ou seguir direto.
- Nomes dos marcos (provisórios).
- Relevo dentro das zonas, mapa maior e jipe: depois do teste.

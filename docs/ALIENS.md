# Corpos e animações dos aliens

Feito em 05/12/2026 (branch `animacoes`). Visual ainda provisório: o usuário aprovou os modelos e
pediu uma próxima versão mais detalhada e fofa.

## Famílias

O GDD previa três famílias de rig (Biped, Blob, Floater). Por pedido do usuário são oito
(`Species.Rig`):

| Família | Espécies | Como se mexe |
|---|---|---|
| Blob (gelatina) | Zorp, Pipoco | respira largo, anda aos pulos |
| Biped | Glub, Fritz Antena | passos, braços balançando |
| Beast (quadrúpede) | Ozzo | galope em diagonal, rabo |
| Bug (inseto) | Blib | seis patas e asas que zumbem |
| Tentacle (polvo) | Mimi Tentáculo, Cerebrox | tentáculos ondulando |
| Brute (brutamontes) | Glorbo, Bonk, Gorbul | passo pesado, punhos grandes |
| Floater (flutuante) | Sputnik, Rei Quasar, Abduktor | paira; peças em órbita |
| Ghost (espectro) | Xyron, Null | paira; cauda ondulando, mãos soltas |

Espécies, raridades, produção e comportamento de fuga não mudaram.

## Como funciona

- `Logic/AlienRig` (puro): cada espécie é uma lista de peças em unidades do raio (chão em y = -1,
  frente em -Z), no máximo 18.
- `server/Aliens/AlienRigBuilder`: a peça `Alien` continua sendo o corpo (agora um bloco com malha de
  elipsoide, mesmo tamanho de antes) e as demais são presas por `Motor6D`. Cor "Skin", "Dark" e
  "Light" acompanham o corpo e a mutação (atributo `Shade`, `Visual/AlienPaint`).
- `Logic/AlienAnimation` (puro): três humores (parado, andando, se debatendo), piscada e um pulinho
  de tempos em tempos.
- `AlienAnimationController`: anima no cliente, só a menos de 110 studs da câmera, mexendo na malha
  do corpo e no `Motor6D.Transform` (não muda tamanho de peça).
- O alien solto vira para onde anda (`AlienMotionController`); o carregado continua se mexendo nas
  costas do ladrão.

O corpo por peças é todo por código. Espécies com malha precisam dos assets na conta.

## Corpos em malha (Blender)

Aprovado o modelo, o Zorp passou a ser uma malha feita por script:

1. `tools/blender/zorp.py` (Blender 5.3 sem janela; com `export`, gera o FBX em dez partes e as
   medidas): `blender --background --factory-startup --python tools/blender/zorp.py -- <pasta> export`.
2. O FBX (`assets/aliens/zorp.fbx`) vai à conta por Open Cloud ou **File → Import 3D**. Zorp:
   modelo `122622535641629` (a Bolha, de `tools/blender/zorp_bolha.py`; o primeiro Zorp em malha,
   `103288332369917`, saiu do jogo).
3. `Config/AlienMeshes` guarda o id de cada malha, centro, tamanho e ponto de balanço, em unidades
   do raio. As malhas saem do importador 100 vezes maiores e viradas para +Z; as cores são por
   vértice (peça branca = cor original).

No jogo, `server/Aliens/AlienMeshTemplates` baixa as malhas uma vez por servidor; até chegarem (ou se
falharem), vale o corpo por peças, trocado quando chegam. A peça `Alien` fica invisível (atributo
`Meshed`). A mutação pinta só a pele (`Tinted`); no Sombrio vai um ponto vermelho sobre cada olho. A
malha não achata: o alien balança nos pés, e pisca mudando a altura dos olhos.

Testado no Studio (cópia local): câmaras, Sombrio, Dourado, Congelado, Gigante, solto no deserto e
reduzido como no roubo. Falta: roubo com dois jogadores, celular (cerca de 9,5 mil triângulos por
Zorp), a troca quando a malha demora e o carregamento no jogo publicado.

## Testado no Studio (PC)

As 16 espécies, as 7 mutações, câmaras, corrida do alien solto, arpoado, tubo da mutação e o corpo
nas costas (montado à mão no teste). Custo medido do laço de animação: cerca de 1,8 ms por quadro no
PC com 80 aliens andando e todos dentro do alcance.

Falta: roubo de verdade com dois jogadores, aparência e desempenho no celular.

## Para a próxima versão

Piloto do Zorp (05/12/2026), em comparação pelo usuário:

- **A, por código:** o Zorp atual do `Logic/AlienRig` (olhos com brilho, bochechas, barriga, cor
  própria em `Rig.Tint`; a raridade segue no letreiro). Os outros 15 ainda estão no visual anterior.
- **B, IA do Studio:** malha única com textura, asset `106624041954592` na conta do usuário. Não está
  no jogo; sem partes separadas não pisca nem mexe os pés, e as mutações teriam que ser adaptadas.

Referências: [Motor6D.Transform e animação no cliente](https://create.roblox.com/docs/performance-optimization/improve),
[animação procedural (DevForum)](https://devforum.roblox.com/t/procedural-animation-what-it-is-and-how-to-do-it/564782).

### A Bolha (Zorp escolhido)

Blob dorminhoco: dorme de olhos fechados com uma bolha no nariz que enche e esvazia. Peças `Shut` e
`Eye` juntas marcam o corpo como `Sleeper`. No minigame "Não acorde" o cliente de quem puxa grava o
atributo local `Noise` no alien: a bolha incha e treme e, a partir de 0,85, estoura e os olhos
abrem. Quem escapa some na hora (o servidor o enterra), então o despertar só aparece perto do
limite. Os outros jogadores veem o alien arpoado dormindo.
Carregado ou no tubo, fica acordado (`Logic/AlienAnimation.Awake` e `Bubble`).

Testado no Studio (cópia local): câmaras, Sombrio (olhos fechados vermelhos), barulho 0,7 e 0,95 e
o arpão num Zorp solto. Falta: puxar segurando o botão de verdade, tubo, roubo, celular.
Mutado (menos Gigante), a pele usa a segunda malha em tons de cinza (`Plain` em
`Config/AlienMeshes`), para a cor da mutação sair pura: sobre o verde, o Dourado saía
verde-amarelado.

## Mutações, auras e cenas

- O visual das mutações (`server/Aliens/MutationLooks`) é o mesmo para todos os aliens: cor e
  acabamento do corpo, enfeites e uma aura em halo. O Cósmico é roxo, com estrelas brancas rentes à
  pele, cometas com rastro, planetinhas e uma galáxia em espiral.
- Gráfico baixo corta partículas; no alto, `Neon` e `LightEmission` estouram. O que identifica a
  mutação vem de cor e peças; partícula e luz são extra e se calibram olhando o gráfico alto.
- Durante a cutscene do primeiro encontro os personagens de todos os jogadores somem, só na tela de
  quem a vê (`client/Effects/HidePlayers`).
- Primeiro encontro (`EncounterController`, `EncounterService`, `Config/Encounter`): uma vez por
  espécie, salvo em `data.Encounters`; o alien fica um pouco mais de tempo fora.
- Captura e fuga (`CaptureSceneController`, `client/Effects/AlienPuppet`): cópia local, só para
  quem puxou.
- Configurações → **Cenas animadas** desliga encontro, captura e fuga.

Testado no Studio (cópia local, 05/12/2026): Cósmico na câmara no gráfico alto, encontro (visto
gravado no servidor), captura, fuga e "Cenas animadas" desligada. Falta: Cósmico no gráfico baixo,
as outras mutações lado a lado depois do ajuste, o novo enquadramento do cartão, celular, tubo,
roubo e jogo publicado.

## Aparição e cartinha

- Aparição própria por espécie em `client/Effects/Appearances` (tocada pelo `AppearanceController`;
  `State/AlienAct` passa altura, olhos e bolha às animações). Só o Zorp tem: a areia treme, a bolha
  sai primeiro, ele brota dormindo, ronca, se espreguiça, a bolha estoura, pisca, dá dois pulinhos e
  volta a cochilar. As falas aparecem numa caixa em cima dele, letra por letra com som de teclado (`client/Effects/SpeechBox`).
  Dura 9,8 s (`Config/Appearance`); o servidor soma esse tempo ao que ele fica
  fora, e todo alien sai a `Hunt.EmergeDistance` da rocha. O Arpão interrompe. Cápsulas de evento
  não têm.
- O chão treme (torrões e câmera de quem está perto; não com "reduzir movimento"), sobe um monte de
  areia que fica até o alien sair (`client/Effects/SandMound`) e há som de terra cavada (Creator
  Store 9114092514, Pro Sound Effects) e de bolha estourando (109359226723492, de um usuário).
- Cartinha: `Config/AlienCards` (imagem, família e descrição) montada por `client/UI/AlienCard`,
  mostrada pelo `AlienCardController` na primeira captura da espécie.
- Ilustração: gerador de imagens do Canva (só o que a conta já dá), a partir de renders do modelo
  (`tools/blender/zorp_carta.py`). O Zorp escolhido é a opção 4, "bolha de manhã"
  (`assets/aliens/zorp_carta.png`, enviada como imagem 138453398981749 e aprovada na moderação). Pedido usado,
  para repetir o estilo nos outros aliens (trocar a descrição do corpo e a cena):

  > Illustration for an original collectible creature card. Keep the creature in the reference
  > exactly: [corpo]. Scene: [cena]. Style: premium hand-painted cartoon game art, bold clean
  > outlines, soft cel shading, rich colors, dramatic light, cute and friendly for kids. Single
  > creature, centered. No card frame, no border, no text, no logos, no existing franchise
  > characters.

- Ainda não testado no Studio: a aparição e a carta.

## Cinco opções por alien (procedimento padrão)

Pedido do usuário (05/12/2026), vale para o Zorp e para cada um dos outros: antes de pôr um visual no
jogo, apresentar **cinco opções** bem diferentes e esperar a escolha. Só a escolhida é exportada.
Cada opção tem de seguir a família (`Species.Rig`) e a captura (`Species.Behavior`) do alien, com um
sinal visual que sirva ao minigame. Zorp: Blob e Dorminhoco ("Não acorde"). As opções dele saem de
`tools/blender/zorp_opcoes.py` (Pompom, Bolha, Pudim, Touca, Brotinho).

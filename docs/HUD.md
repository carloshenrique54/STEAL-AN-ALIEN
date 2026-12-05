# Refino da HUD

Situação (05/12/2026): rascunho e melhorias aprovados; os passos 1 a 6 da ordem de trabalho
estão feitos (branch `refino-hud`). A nota abaixo é a de antes.

## Mudou depois (relógio, `docs/RELOGIO.md`)

O Laboratório saiu da HUD (05/12/2026): é um computador dentro da base. Sem botão LAB nem tecla L;
no alto à esquerda ficam LOJA e RELÓGIO.

O catálogo, as configurações e a lista de controles viraram abas do menu do relógio (tecla M; no
toque, botão RELÓGIO no lugar de CATÁLOGO). O Laboratório e a Aparência usam o desenho da carta
(`UI/Plate`). A tecla M deixou de ligar o bipe do Detector. O que está abaixo registra o refino
anterior.

## Passo 1: janelas por cima da HUD (feito)

- `client/UI/Modal`: Laboratório, Loja e Catálogo abrem em `DisplayOrder` 10, com véu que
  escurece a HUD, segura os toques e fecha ao ser tocado; uma janela por vez. Um puxão ou um
  alarme de roubo que comece fecha a janela.
- Fechar 44×44 em todas as janelas; botões de compra e de
  configuração com 44 px ou mais de altura.
- Telas novas: `LabWindow`, `CatalogWindow` e `ShopHud` (a antiga `LabHud` e a `CatalogHud`
  ficaram só com os botões).
- Testado no Studio: no simulador, abrir e ler o Laboratório (3 linhas visíveis, antes cerca
  de 1,5), tocar dentro (não fecha) e fora (fecha), comprar o radar na Loja, abrir Catálogo e
  Configurações; no PC, L seguido de B troca de janela. Não testado: fechar por puxão ou por
  alarme, aparelho de verdade.

## Passos 2 e 3: tema, peças e HUD nova (feito)

Peças em `client/UI`:
- `Theme`: cores, tamanhos de texto, cantos, traços e o lábio dos botões.
- `Kit`: placa, texto, contorno e o botão que afunda ao tocar.
- `Icons`: ícones montados com retângulos (gota, frasco, sacola, livro, mochila, troca, arpão,
  bastão, engrenagem, radar, fechar, marca, menos, mais, seta, estrela, pular, esquerda e
  direita). Mais simples que um desenho; imagens bonitas exigiriam enviar arquivos para a conta do
  Roblox.
- `MenuBar`: LAB, LOJA e CATÁLOGO no alto à esquerda (só no toque, somem no puxão).

Na tela:
- Gosma numa pílula clara com a gota para fora; "pronta" na linha do Gosma/s.
- Mochila com um espaço por vaga, vermelha quando lota.
- ARPÃO é o maior botão; ISCA tem a cor e o nome da isca e um selo (GRÁTIS, quantidade ou
  segundos); a troca é um botão redondo com a cor da próxima.
- Radar no toque: mostrador redondo abaixo dos menus; tocar guarda e deixa um botão pequeno no
  lugar. Como saiu do alto, não some mais durante o roubo. No PC continua o celular embaixo.
- RADAR e CONFIG saíram da tela; a engrenagem fica no topo do Laboratório.
- Ao ganhar Gosma, gotas voam do boneco até o contador (respeita "reduzir movimento").
- Faixas de evento e roubo claras ou na cor do alerta, entre os menus e a Gosma
  (`TouchLayout.TopReserve`); balão do tutorial com botão de 44 px pendurado embaixo.
- Puxar, lados do Cabo de guerra e Bastão no mesmo formato; botão CONTROLES e quadro da isca
  claros no PC.

Medido no simulador `samsung_galaxy_a06` (705×338, retângulo de cada peça): cerca de 15% da
tela sem radar e 19% com radar (antes 26% e 35%). São 6 botões fixos, 7 com o radar.

Testado no Studio: simulador (menus, engrenagem, compra do radar, guardar e tirar o radar, voo da
gota, faixa de evento, puxão com um botão, Catálogo) e PC (HUD, lista de controles, Laboratório,
radar). A faixa de roubo e o Bastão foram vistos só em cópias montadas para a foto; os lados do
Cabo de guerra, só o ícone. Não testado: roubo de verdade com dois jogadores, aparelho de
verdade, servidor publicado, controle de videogame.

## Passo 4: janelas no visual novo (feito)

- `client/UI/Window` é a peça única: placa clara de contorno grosso, faixa amarelo/preto no topo,
  fechar 44×44, cartões brancos com uma etiqueta da cor do assunto (raridade, zona, isca), botão
  que afunda e a janela de lista que fecha ao se afastar.
- Botão de compra sem Gosma fica cinza e diz o preço e quanto falta (`Window.Price`). Na Loja, o
  botão de várias iscas mostra quantas o servidor vai mesmo vender.
- Refeitas: Laboratório, Loja (agora em `UI/ShopWindow`), Catálogo (marca de descoberto
  desenhada, no lugar do `✓`), Configurações, Câmara de Mutação, base cheia e ganhos offline.
- Câmara de Mutação, base cheia e ganhos offline passaram a usar o `Modal`, como as outras: véu
  e uma janela por vez. Um relatório offline que chega durante o menu aparece depois do JOGAR.
- `UI/Widgets` ficou só para o menu, a abertura e o balão do tutorial.

Testado no Studio: no simulador (`samsung_galaxy_a06`), Laboratório (compra do Detector),
engrenagem, volume e bipe, Loja (iscas e radar), Catálogo, Câmara de Mutação pelo console, com a
confirmação em dois toques; base cheia e ganhos offline com dados montados e enviados pelo
servidor. No PC, Configurações pelo menu, ganhos offline depois do JOGAR, Laboratório, Loja e
Catálogo pelas teclas L, B e K. Não testado: base cheia descarregando de verdade, fechar por
puxão ou alarme, aparelho de verdade, servidor publicado, controle de videogame.

## Passo 5: ícones no lugar dos símbolos (feito)

- Não sobrou `▲ ★ ▼ ◀ ▶ ✓` em `src/`.
- `Icons` ganhou seta (a do evento, do roubo e do tutorial; quem usa gira o desenho), estrela do
  atordoado e pular. `Icons.new` aceita uma cor para trocar a do desenho. A estrela é fatiada em
  faixas deitadas, porque retângulos soltos pareciam um asterisco.
- PULAR da abertura virou botão do `Kit`, 112×44, com o ícone.
- Os lados do Cabo de guerra usam os ícones de esquerda e direita.
- O letreiro da Câmara de Mutação mostra `NOME!` no lugar de `★ NOME ★`.

Testado no Studio (`samsung_galaxy_a06`): PULAR na abertura (pula), seta da faixa de evento com a
Chuva de OVNIs, seta da faixa de roubo com dados montados, Cabo de guerra de verdade (setas da
barra e dos botões) e os desenhos novos numa cópia montada para a foto. Não visto: seta do
tutorial e estrelas do atordoado no mundo 3D (as capturas não mostram letreiros do mundo), letreiro
da mutação, PC, aparelho de verdade.

## Passo 6: preferências do jogador (feito)

Ajustes do menu do Roblox, que o jogo só lê.

**Reduzir movimento** (`client/State/Accessibility`). Sai o movimento da interface, da câmera e os
clarões de tela: voo das gotas de Gosma, texto que pula no acerto e na mutação, texto que sobe no
raio, confete, setas do tutorial paradas, estrelas do atordoado paradas, borda do alarme sem
piscar, alien devolvido sem giro, corda do puxão sem tremer (continua vermelha), radar sem deslize
e sem varredura, câmera do menu parada, abertura sem tremor e sem clarão. O que é sinal de jogo no
mundo continua: alien, rocha, cabo, OVNI, cápsulas, raios, máquina de mutação.

**Transparência do fundo**. A lista de controles, o quadro do puxão, a faixa da mutação e os avisos
de roubo ficam opacos conforme o ajuste. Véus atrás das janelas não mudam: não há texto sobre eles.

**Tamanho do texto**. O motor soma pontos a todo texto que não é `TextScaled` (medido: Grande +4,
Maior +10, máximo +14), e no máximo o menu já se sobrepunha. `TextSizeController` dá a cada texto
do `PlayerGui` um teto: o tamanho desenhado mais `Theme.TextRoom` (4), ou seja, Grande vale por
inteiro e os dois maiores param ali. O atributo `TextRoom` no texto ou num pai muda a folga (2 no
detalhe dos cartões, nos nomes dos menus e na lista de controles). Texto `TextScaled` (botões de
preço, faixas de evento e roubo) e letreiros do mundo não mudam com o ajuste.

Para testar sem mexer nos ajustes: atributos `DebugReducedMotion` e `DebugTransparency` no Player,
postos pelo cliente no Studio. O tamanho do texto só muda no menu do Roblox.

Testado no Studio:
- Com o texto no máximo, no `samsung_galaxy_a06`: menu, HUD, Laboratório, Loja, Catálogo,
  Configurações, Cabo de guerra, faixa de evento e, com dados montados, ganhos offline e base cheia.
  O corte do detalhe dos cartões visto aí foi corrigido e conferido na Loja.
- Menos movimento: câmera do menu parada, nenhum clarão na abertura, gotas, varredura do radar,
  borda do alarme, faixa da mutação e texto do resultado.
- Transparência: lista de controles (0 e de volta a 0,15), aviso de roubo e faixa da mutação.

Não visto: a lista de controles alargada com o ajuste de verdade (conferida pondo o texto no
tamanho do teto), os níveis Grande e Maior na tela, PC no texto máximo além do menu, da HUD e da
lista, confete, estrelas do atordoado, aparelho de verdade, servidor publicado.

Fora da ordem de trabalho, ainda no visual antigo: os avisos de texto, os efeitos da mutação, a
legenda da abertura e o balão (`UI/Widgets`). As janelas, o puxão e a tela inicial passaram depois
ao desenho da carta (`UI/Plate`), que substitui a placa clara do passo 4.

## Exemplos olhados e melhorias (aprovadas)

Referências no Game UI Database, só como ideia de organização (nada de copiar arte ou layout):
- Slime Rancher 2: moeda numa pílula clara com ícone; itens em espaços com quantidade; pouca
  coisa na tela.
- Brawl Stars (celular): contorno escuro grosso; uma única ação enorme; menus como ícone com
  nome nas laterais.

Propostas sobre o rascunho:
1. Gosma numa pílula com a gota saltando para fora.
2. Mochila como espaços que enchem (2, 4 ou 6), no lugar do texto "1/2".
3. ARPÃO como única ação grande; ISCA com a quantidade num selo e a troca num botão redondo de
   44 px com a cor da próxima isca (menos tela que a faixa de 96×44).
4. Menus quadrados, ícone em cima e nome embaixo.
5. Ao coletar, a Gosma voa até o contador (pedido do GDD, seção 13).

Skills vistas: `rbx-device-simulator-lua` (já vem no Studio; útil para testar mais aparelhos).
Não instalar a "Stud UI Clean Roblox": o estilo foi medido de um jogo já publicado.

## Nota de antes: 13/36 (régua da skill `roblox-ui-review`: abaixo de 20 = refazer o visual)

"Refazer" vale para a aparência e o arranjo. As regras no servidor e a lógica pura ficam.

| # | Categoria | Nota | Motivo |
|---|---|---|---|
| 1 | Identidade | 1 | Painéis azul-escuros com ciano; o GDD pede botões grandes, contorno preto grosso e cor por função |
| 2 | Hierarquia | 1 | Gosma e ARPÃO aparecem primeiro, mas a Gosma é um número sem nome e disputa com 7–8 botões |
| 3 | Layout | 1 | Janela do Laboratório por baixo da HUD no celular; lista de controles cobre a Mochila |
| 4 | Tipografia | 1 | 1 fonte, porém 7 tamanhos no celular e texto de 11 px no radar |
| 5 | Cor e contraste | 1 | Cores repetidas em 14 arquivos; letreiros do mundo atravessam os painéis translúcidos |
| 6 | Componentes | 1 | Só as janelas de lista compartilham peças; o balão do tutorial é de outro estilo |
| 7 | Celular | 1 | Botões abaixo de 44 px, HUD em 26% da tela (35% com radar), Laboratório quase ilegível |
| 8 | Controle e teclado | 1 | Teclado completo; nada de controle de videogame (visto só no código) |
| 9 | Movimento e resposta | 1 | Contador e minigame animam; janelas abrem secas; ignora "reduzir movimento" |
| 10 | Textos | 2 | Dados reais, verbos curtos |
| 11 | Acessibilidade | 0 | Nenhuma leitura de movimento reduzido, transparência ou tamanho de texto do jogador |
| 12 | Código e segurança | 2 | Cliente só manda intenção; falta um tema único de interface |

Medido no Studio: PC 1485×583 e simulador `samsung_galaxy_a06` (705×338). Não visto: linter da
skill (não instalado), controle de videogame, aparelho de verdade, servidor publicado, estados de
puxão, roubo e evento.

## Achados

Bloqueio
- `LabHud` tem `DisplayOrder` 0: no celular, Gosma, ARPÃO, isca e radar ficam por cima do
  Laboratório, que passa a ocupar 64% da tela com 17 botões visíveis.

Graves
- Alvos abaixo de 44 px: fechar das janelas (30×28 a 34×30), LOJA, CATÁLOGO, RADAR, CONFIG,
  LABORATÓRIO (36 de altura), botão do balão (86×22).
- 7 botões fixos no celular, 8 com o radar (GDD: no máximo 5 elementos fixos).
- Radar no terço central da tela (21% do centro).
- Gosma sem nome nem ícone; "pronta" e Gosma/s minúsculas.
- Símbolos no lugar de ícones: `✓` (Catálogo), `▲` (evento e roubo), `★` (roubo e mutação),
  `▼` (tutorial), `◀ ▶` (puxão), `▶▶` (pular a abertura).
- Loja sem véu atrás: a HUD continua viva em volta e cobre parte dela.

Menores
- Raios de canto 1, 2, 3, 4, 8, 10, 12, 14; traços 1, 2 e 3.
- Letreiros "TRAVA PRONTA" e "Câmara de Mutação" aparecem através dos painéis.
- Muitos objetos com nome padrão (`Frame`, `TextLabel`), difíceis de testar.

Manter
- Botões de caça agrupados no pulo (`Logic/TouchLayout`).
- Teclado sem botões na tela, com a lista na tecla H.
- Confirmação em dois toques (hoje `Window.Confirmed`) e janela que fecha ao se afastar.

## Briefing

### O jogo
- Em uma frase: cientista caça aliens, cuida do laboratório e rouba o dos outros.
- A cada 10 s: andar, olhar o sinal, jogar isca ou arpoar, conferir a Gosma.
- Público: 9–16 anos. Plataforma que manda: celular na horizontal; PC em seguida.

### Direção
- Material: plástico de brinquedo de laboratório (GDD: contorno preto grosso, branco-gelo, cinza
  metálico, faixa amarelo/preto, neon ciano; "telas escuras prejudicam a leitura no celular").
- Forma: cantos de 8 e 14. Traços de 3 e 2 px.
- Profundidade: "lábio" preto embaixo do botão, que afunda ao tocar.
- Fonte: FredokaOne em tudo. Tamanhos: 12, 14, 16, 20, 32.
- Assinatura: faixa de segurança amarelo/preto no topo de toda janela.
- Não fazer: brilho neon em volta de painel, degradê, botão pulsando parado.

### Cores
| Papel | RGB | De onde vem |
|---|---|---|
| surface | 236, 242, 247 | GDD: branco-gelo |
| surfaceRaised | 196, 208, 222 | GDD: cinza metálico |
| line | 14, 16, 22 | GDD: contorno preto |
| text | 20, 24, 36 | `Widgets.Colors.Panel` |
| textMuted | 74, 84, 108 | versão clara do texto |
| accent | 0, 229, 255 | GDD: neon ciano |
| onAccent | 20, 24, 36 | texto |
| positive | 150, 255, 90 | ganhar (GDD) |
| warning | 255, 205, 40 | comprar (GDD) e faixa de segurança |
| danger | 255, 90, 90 | perigo (GDD) |

### HUD fixo (celular)
| Lugar | Elemento |
|---|---|
| Topo direito | Gosma com ícone e nome, Gosma/s e "pronta" |
| Abaixo da Gosma | Mochila (informação, não é botão) |
| Topo esquerdo | LAB, LOJA, CATÁLOGO (64×48) |
| Esquerda, acima do analógico | Radar pequeno (88×88); tocar guarda, tocar de novo tira |
| Volta do pulo | ARPÃO, ISCA e troca de isca (96×44) |
| Topo centro | Só quando há aviso: evento, tutorial, puxão |

- Saem da tela: RADAR (o próprio radar é o botão) e CONFIG (engrenagem no topo do Laboratório;
  no teclado a tecla P continua).
- 6 botões fixos (a troca de isca precisa de alvo próprio; um toque longo ficaria escondido).
- Cobertura calculada do rascunho: cerca de 18% sem radar e 22% com radar (hoje 26% e 35%). O
  orçamento de 15% da skill não fecha com os 3 botões do GDD mais a caça. Medir depois de feito.

### Janelas
Uma peça só para todas: véu escurecendo a HUD, `DisplayOrder` acima dela, fechar 44×44, uma ação
principal por linha, preço que falta escrito no botão desligado.

## Ordem de trabalho

1. Janelas por cima da HUD, com véu e fechar 44×44 (resolve o bloqueio).
2. Tema e peças em `src/client/UI`, trocando as cores repetidas.
3. HUD nova no celular e no PC.
4. Laboratório, Loja, Catálogo e Configurações nas peças novas.
5. Ícones montados com peças da interface no lugar dos símbolos.
6. Movimento reduzido, transparência e tamanho de texto do jogador.

Fora deste refino: "Voltar para a base" (está no GDD, mas é recurso novo, com regra no servidor),
controle de videogame, artes e sons finais.

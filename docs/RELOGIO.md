# Relógio holográfico do laboratório

Feito em 05/12/2026 (branch `animacoes`). Pedido do usuário: menus como um computador de pulso
moderno e fofo, com o personagem olhando para ele e a tela saindo como holograma. Desenho próprio.

## Decisões

- O relógio é o menu do jogo, com três abas: Catálogo, Configurações e Controles. Abre no M.
- Laboratório e Aparência são janelas próprias, no mesmo desenho. LOJA e mercadores também são
  janelas.
- O Laboratório abre só num computador dentro da base (pedido depois do teste).
- O relógio é personalizável: quatro modelos e as oito cores, na aba RELÓGIO da Aparência.
- Desenho: o da carta aprovada (placa azul-escura, aba grande, moldura colorida, dica amarela).
  Substitui o holograma claro da primeira versão; a borda e o feixe ciano continuam.
- A tela do JOGAR entra no estilo numa rodada seguinte.
- Figuras em modelos 3D do próprio jogo; ilustração 2D só na carta de quem já tem (Zorp).
- Depois dos menus: VFX e animações (`docs/IDEIAS.md`).

## Feito

- **Carta:** na primeira captura o desenho gira, para de frente com um brilho e a ficha abre para
  o lado (`UI/CardReveal`). Toque pula. Sem "Cenas animadas" ou com "reduzir movimento", aparece
  pronta. As 16 espécies têm carta (textos em `Config/AlienCards`, a revisar).
- **Relógio:** no pulso esquerdo (R15 e R6; a pose só no R15). Abre pelo botão RELÓGIO ou M (K, P e
  H vão direto a uma aba); fecha no X, tocando fora, andando, atordoado, derrubado, morrendo,
  puxando ou com alarme.
- **Catálogo:** progresso, grade com figura 3D (sombra se não descoberta), pontos dos estados;
  tocar abre a carta com os estados por nome.
- **Configurações:** volume, bipe do Detector e cenas animadas. Na tela inicial continua a janela
  própria.
- **Controles:** no teclado, as teclas; no toque, o que cada botão faz. Substitui o quadro antigo;
  no canto inferior esquerdo ficou o botão MENU (M).
- **Computador do Laboratório:** na parede esquerda da base, depois da Trava. Prompt "Usar" só para
  o dono; o servidor recusa compras longe dele; a janela fecha ao se afastar. Melhorar a base leva o
  dono ao Spawn, então a janela fecha.
- **Relógios:** a cor escolhida pinta também o holograma.
- **Laboratório:** base, equipamento e credenciais, cada um com figura 3D
  (`Logic/GearLayout.Figures`; Arpão e Mochila usam o modelo escolhido pelo jogador), nível em
  pontinhos, "agora → depois" e reação ao comprar.
- **Aparência:** mesma tela de antes no desenho novo, com a moldura na cor escolhida.
- **BIP:** quando fala no tutorial, sai do relógio como holograma (`Effects/WatchBip`). Ao terminar
  o tutorial, convida a abrir o menu (botão ABRIR, some em 25 s).
- A tecla M não liga mais o bipe do Detector (fica nas Configurações).

## Falta

Nesta ordem:

- Tela inicial (JOGAR) e a janela de Configurações dela.
- Depois: VFX e animações.

Feito depois: a LOJA virou prateleira (abas ISCAS e APARELHOS, figuras 3D) e as raridades passaram
a aparecer em português. A captura também: quadro com a figura do alien, o alien dentro dos
desafios, selos de acerto e erro e cartaz do resultado (`client/Minigames/Board`; os botões redondos
do toque não mudaram). Depois do teste do usuário, o cartaz do resultado virou a tela inteira verde
(capturado) ou vermelha (fugiu), com som (`Effects/CaptureSounds`). Mercadores no desenho novo e
botões de teleporte (base, Zé Sucata e Dona Cometa).

Também no desenho novo: mercadores, mutação e base cheia (`client/UI/PlateList`) e os ganhos offline,
com a figura de quem aprontou.

## Roteiro de teste

Já testado pelo usuário: relógio, Catálogo e carta, na primeira versão (clara).

Ainda não testado:

1. Stop e Play no Teste.
2. M: três abas. K, P e H vão direto; M de novo fecha. Botão MENU (M) no canto.
3. Catálogo no desenho escuro; tocar numa descoberta.
4. Configurações: volume, bipe e cenas.
5. Computador na base (E): figuras, pontinhos, comprar com `/gosma 100000`; afastar fecha. Melhorar
   a base e ver o computador na base nova. Na base de outro jogador o aviso não aparece.
6. Camiseta no topo do Laboratório (aba RELÓGIO: modelos e cores): Aparência, trocar e confirmar. `/resetdados` e JOGAR para a
   escolha obrigatória.
7. `/tutorial reiniciar`: o BIP sai do pulso; jogar até o fim e ver o convite com ABRIR.
9. LOJA (B): comprar 1 e 5, tocar numa isca, aba APARELHOS.
8. Simulador de celular: botões LOJA e RELÓGIO, altura das janelas e rolagem.
10. Capturar um alien de cada comportamento, no teclado e no simulador de celular: quadro, figura do
    alien nos desafios, selos e o cartaz do fim.
11. Tela verde na captura e vermelha na fuga, com os sons. Mercadores: vender e comprar.
12. Botões BASE, SUCATA e COMETA, no teclado e no simulador de celular (radar mais abaixo).
13. Câmara de Mutação (`/gosma 100000`), base cheia (descarregar com as câmaras ocupadas) e ganhos
    offline (`/fora 90`).

# Relógio holográfico do laboratório

Feito em 05/12/2026 (branch `animacoes`). Pedido do usuário: menus como um computador de pulso
moderno e fofo, com o personagem olhando para ele e a tela saindo como holograma. Desenho próprio.

## Decisões

- LOJA do HUD e mercadores continuam janelas próprias.
- A tela do JOGAR entra no estilo numa rodada seguinte.
- Holograma claro (fundo quase branco, borda ciano, contorno preto), pela leitura no celular.
- Figuras em modelos 3D do próprio jogo; ilustração 2D só na carta de quem já tem (Zorp).

## Feito

- **Carta:** na primeira captura o desenho gira, para de frente com um brilho e a ficha abre para
  o lado (`UI/CardReveal`). Toque pula. Sem "Cenas animadas" ou com "reduzir movimento", aparece
  pronta. Agora as 16 espécies têm carta (textos em `Config/AlienCards`, a revisar).
- **Desenho da carta:** refeito a partir de um mockup aprovado pelo usuário: placa escura, aba
  grande com o nome e a carinha 3D, moldura na cor do alien, ficha com raridade, família, dica,
  descrição com um destaque (`Highlight`) e os estados. Desenhada em 600×376 e escalada.
- **Relógio:** no pulso esquerdo (R15 e R6; a pose só no R15). Abre pelo botão RELÓGIO ou tecla K;
  fecha no X, tocando fora, andando, atordoado, derrubado, morrendo, puxando ou com alarme.
- **Aba Catálogo:** progresso, grade com figura 3D (sombra se não descoberta), pontos dos estados;
  tocar abre a carta com os estados por nome.

## Falta (plano aprovado)

- Abas Lab, Visual e Ajustes; LAB vira parte do relógio.
- BIP saindo do relógio no tutorial.
- LOJA em prateleira com figuras e entrada animada nas outras janelas.

## Roteiro de teste (ainda não testado no Studio)

1. Stop e Play no Teste; `/tutorial pular`.
2. K ou RELÓGIO: braço, cabeça, câmera, feixe e holograma. Testar dentro da base, perto de parede.
3. Andar com o relógio aberto (deve fechar).
4. Catálogo: figuras, sombras, tocar numa descoberta.
5. `/ir`, `/sair Zorp`, capturar: a carta deve girar e abrir (a primeira vez da espécie).
6. Simulador de celular: tamanho das células e rolagem.

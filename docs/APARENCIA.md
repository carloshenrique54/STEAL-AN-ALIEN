# Aparência: ferramenta de captura, mochila e relógio

Pedido do usuário em 05/12/2026: antes de começar o jogo, a pessoa customiza a mochila e a
ferramenta de captura (arpão, aspirador e uma terceira), como numa criação de personagem.

## O que existe

- **Ferramentas:** Arpão (cabo fino ciano), Aspirador (bocal em funil, facho largo e claro) e Raio
  Trator (emissor com anéis, facho verde). O Raio Trator foi a terceira escolhida porque a Rede
  Lançadora já está no GDD como item de atualização.
- **Mochilas:** Tanque, Redoma, Foguete e Gaiola. Todas mostram as bolinhas dos aliens.
- **Relógios:** Clássico, Redondo, Robusto e Sonar (`Logic/WatchLayout`). A cor pinta a caixa e a
  tela, e também a borda, as abas e o feixe do holograma. Desde 05/12/2026.
- **Cores:** 8, separadas para a ferramenta, a mochila e o relógio.
- Tudo grátis e **só visual**. O GDD prevê skins do Arpão, da Mochila e do Bastão entre os itens
  pagos: se isso vier, estas opções são a base de graça.
- Modelos desenhados em peças pelo código (`Logic/GearLayout`); nenhum asset de terceiros.

## Como funciona

- No primeiro JOGAR (perfil sem escolha confirmada) a tela abre antes do jogo; fechar sem
  confirmar volta ao menu. Depois: botão APARÊNCIA do menu ou a camiseta no topo do Laboratório
  (computador da base).
- Prévia 3D do próprio avatar, que gira arrastando.
- O cliente manda `LoadoutSet(ferramenta, cor, mochila, cor, relógio, cor)`; o servidor valida os ids, grava em
  `data.Loadout` e remonta o equipamento. No meio de um puxão a troca é recusada.
- Acessórios de costas do avatar ficam invisíveis no jogo e na prévia: tapariam a mochila e as
  bolinhas dos aliens.
- A ferramenta some da mão enquanto o jogador carrega um alien roubado e no golpe do Bastão.
- No toque, o botão principal muda de nome e desenho (ARPÃO, SUGAR, RAIO).

## Roteiro de teste

Feito no Studio em 05/12/2026 (parte): tela de Aparência no PC e no celular simulado, mochilas,
X e PRONTO!, camiseta do Laboratório, ferramenta e mochila no jogo, cabo do Arpão e do Raio Trator.
Faltam a captura com o Aspirador, o cabo vermelho no tranco, o roubo e dois jogadores.

1. Perfil novo (`/resetdados`) e reentrar: JOGAR abre a Aparência; X volta ao menu; PRONTO! segue
   para a abertura.
2. Trocar ferramenta, mochila e cores; girar a prévia; conferir o avatar com acessórios.
3. No jogo: ferramenta na mão (posição andando e parado, R15), mochila nas costas com aliens.
4. Capturar com cada ferramenta: o cabo sai do bocal e fica vermelho e treme no tranco
   (Brutamontes).
5. Camiseta no Laboratório; alarme de roubo fecha a tela.
6. Carregar um alien roubado e dar com o Bastão: a ferramenta some.
7. Celular simulado (Galaxy A06): tudo cabe na tela da Aparência e os botões do menu não encostam.
8. Dois jogadores: um vê o equipamento do outro.
9. Aba RELÓGIO: os quatro modelos e as cores na prévia; confirmar e conferir o pulso e o menu (M).

## A rever

- Pose do braço: parado, andar e correr já seguram a ferramenta (`docs/ANIMACOES.md`); faltam as
  poses do disparo, do puxão e da captura.
- O nome do equipamento no Laboratório continua "Arpão de Contenção", seja qual for a ferramenta.

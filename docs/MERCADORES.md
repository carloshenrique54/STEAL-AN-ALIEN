# Mercadores

Animações dos mercadores: ver `docs/ANIMACOES.md`.

A janela dos mercadores usa o desenho da carta (`client/UI/MerchantWindow`), e os botões SUCATA e
COMETA da tela teleportam para os fixos (`Config/Travel`).

Estoque da Dona Cometa (pedido do usuário): cada jogador pode comprar 30 Comuns e 10 Radioativas
por ciclo de 30 minutos, que vira na hora cheia e na meia hora; o que comprou fica no perfil. A
janela mostra quanto falta. Valores preliminares.

A janela do Colecionador mostra um cartaz de procurado, de papel rasgado, por espécie da visita
(`client/UI/WantedPoster`), com a recompensa de um sem mutação calculada no servidor (`Wanted` em
`MerchantOpen`) e o carimbo "NA MOCHILA!".

Pedido do usuário em 05/12/2026: dois mercadores fixos e alguns especiais que vão aparecendo. Não
está no GDD. Tudo em Gosma, sem Robux. Valores preliminares em `Config/Merchants`.

| Mercador | Quando | O que faz |
|---|---|---|
| Zé Sucata | sempre | compra qualquer alien da mochila pagando 30% a mais que a venda na base |
| Dona Cometa | sempre | iscas Comum e Radioativa 20% mais baratas que na loja |
| Colecionador Misterioso | visita | paga 2,5x por 3 espécies sorteadas na visita (até Épico) |
| Mercador Cósmico | visita | iscas com 30% de desconto; por jogador e por visita, 3 Cósmicas e 20 Radioativas |

- Os fixos ficam entre as bases, na borda do mapa. Os especiais se revezam: o primeiro 4 min depois
  que o servidor abre, fica 3 min, avisa 30 s antes de sair e o próximo vem 6 a 8 min depois.
- Vender a um mercador só vale para o que está na **mochila**: levar o alien até lá é o risco que
  paga o bônus. Fechado enquanto o tutorial não termina.
- Cada loja tem um facho alto na cor do mercador, a placa e o ProximityPrompt "Negociar".
- Servidor (`MerchantService`) confere presença, distância (`Reach`), o que o mercador aceita,
  estoque, cota e preço; o cliente só manda os ids.
- Debug: `/mercador colecionador`, `/mercador cosmico`, `/mercador fim`.

## Personagens

Cada mercador é um personagem R15 vestido com itens do catálogo (`Look` em `Config/Merchants`,
montado por `server/Npc/CatalogNpc`), no chão da loja atrás do balcão. Enquanto o Roblox monta o
personagem, um boneco de blocos segura o lugar.

## Lojas

Uma loja por mercador (pedido do usuário; prévia aprovada em 05/12/2026), no mesmo terreno plano,
com uma torre própria atrás de onde sai o facho:
ferro-velho do Zé Sucata, empório da Dona Cometa, gabinete do Colecionador (redomas com os três
alienígenas procurados na visita) e nave do Mercador Cósmico. As peças são uma lista pura
(`Logic/ShopLayout`, testada: cabem no terreno e deixam a frente livre), montada pelo
`StallBuilder`. Prévia: `lune run tools/blender/lojas.luau` e depois `tools/blender/lojas.py` no
Blender. A rotina dos mercadores dentro delas está em `docs/ANIMACOES.md`.

## Roteiro de teste

Feito no Studio em 05/12/2026: os quatro personagens, a janela do Zé Sucata (mochila vazia),
compra de 5 iscas na Dona Cometa (80 de Gosma) e a janela dela no celular simulado. Faltam a venda
da mochila e a cota do Cósmico.

1. Achar as duas barracas pelo facho; conferir que não atravessam duna, morro, base ou paredão.
2. Com alien na mochila, vender ao Zé Sucata (dois toques) e conferir a Gosma.
3. Comprar 1 e 5 iscas na Dona Cometa; sem Gosma e com estoque cheio.
4. `/mercador colecionador`: placa com as procuradas; vender uma delas; outra espécie não aparece.
5. `/mercador cosmico`: comprar até acabar a cota; sair de perto fecha a janela.
6. Celular simulado: botões da janela e o prompt.

Falta testar as lojas novas e a rotina:

7. Olhar cada loja de longe e de perto; chegar pelo botão de teleporte: o mercador vem ao balcão.
8. Ficar longe da frente e ver a rotina; chegar perto no meio de uma tarefa.
9. Comprar e vender: ele comemora. `/mercador colecionador` (alienígenas nas redomas) e
   `/mercador cosmico`.
10. Com menos movimento, ele fica no balcão e a loja não se mexe.

## A rever

- O bônus do Colecionador e o desconto das iscas contra a economia (nenhuma simulação feita).
- Aviso de chegada para quem está longe: hoje é um Toast e o facho.

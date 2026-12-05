# Câmara de Mutação (Etapa 6, GDD seções 6 e 7)

## Como funciona

1. No console da própria máquina (à direita, perto da entrada), "Mutar" abre a lista dos aliens
   das câmaras com o preço.
2. Preço: 25% do valor base do alien, no mínimo 50 Gosma. Cada botão pede um segundo toque.
3. O alien vai para o tubo por 8 s e vira uma roleta: troca de visual entre as mutações, com o
   nome grande acima do tubo e as luzes na mesma cor. Vai desacelerando e para no resultado
   (marcado com ★) 1,6 s antes do fim. Quem estiver por perto vê também.
4. O alien volta para a câmara e o resultado aparece em texto grande, com o multiplicador.

A roleta passa por todas as mutações com a mesma frequência; é só a cena. O resultado já foi
sorteado pelas chances da tabela no momento do pagamento.

Sempre sai uma mutação. Mutar de novo substitui a atual, até por uma pior.

| Mutação | Multiplicador | Chance | Visual provisório |
|---|---|---|---|
| Radioativo | ×1,5 | 40% | Verde-limão com bolhas e halo |
| Congelado | ×2 | 22% | Gelo translúcido, cristais e fumaça fria |
| Sombrio | ×2,5 | 15% | Preto-arroxeado, olhos vermelhos, névoa |
| Dourado | ×3 | 12% | Metal dourado com brilhos |
| Glitch | ×4 | 6% | Cores trocando e pedaços pulando (sem som ainda) |
| Gigante | ×5 | 4% | 2,5 vezes maior |
| Cósmico | ×8 | 1% | Corpo escuro com estrelas e anel girando |

Anúncios: Dourado ou melhor em Epic ou acima avisa o servidor no chat; Cósmico em Legendary ou
acima mostra uma faixa na tela e um clarão para quem está perto.

## Regras no servidor

- O sorteio e o pagamento acontecem juntos; o resultado já fica salvo. Sair no meio não perde nada.
- A Gosma que o alien tinha acumulado é paga ao entrar no tubo; ele volta a produzir depois dos 8 s.
- No tubo ele não pode ser vendido nem trocado (nem roubado, quando a Etapa 7 chegar).
- Cada combinação criada é anotada em `data.Catalog`, para o Catálogo (Etapa 9).

## Teste do GDD

`/mutacoes 100` sorteia 100 vezes com o mesmo sorteio da máquina e compara com a tabela (não gasta
Gosma nem muda aliens). Com poucos sorteios as porcentagens variam; use 100000 para conferir fino.
`/alien Zorp Dourado` cria um alien já mutado, para ver o visual.

## Fica para depois

Mutação grátis garantida no tutorial (Etapa 9), som do Glitch e efeitos finais (Fase 4), mutação
dupla e Modo Instável (pós-MVP).

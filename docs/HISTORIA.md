# História, cutscene e menu

**História escolhida em 04/12/2026: "A Queda da Nave-Mãe".** O resto deste documento ainda é
proposta e **nada foi programado**.

Também decidido: a meta de "primeiro alien em menos de 60 s" pode aumentar para caber a abertura,
e o jogo pode ganhar um menu.

## 1. A história

Uma nave que transportava aliens caiu no deserto da Área 51 e abriu a Cratera. A carga fugiu e se
escondeu nas pedras e na areia. O governo mandou fingir que nada aconteceu. Você herdou um
laboratório secreto e resolveu não fingir. O problema: outros sete cientistas pensaram o mesmo.

Mistério: o **Null** não está na lista de carga. Ninguém sabe de onde veio.

| No jogo | Na história |
|---|---|
| Cratera, Cânion e Deserto | Quanto mais perto da queda, mais raro o que se escondeu |
| Gosma | O que os aliens soltam; move o laboratório |
| Câmara de Mutação | Experimento com a energia que vazou da nave |
| Roubo | Os outros sete cientistas |
| Chuva de OVNIs | Alguém veio procurar a carga |
| Tempestade Radioativa | O reator da nave soltando energia |
| Catálogo | A lista de carga, sendo refeita |
| Queda da Nave-Mãe (futuro) | A segunda nave |

## 2. Personagem guia (proposta)

**BIP**, um robozinho de tela flutuante que é o assistente do laboratório. Narra a abertura e vira
o rosto dos balões do tutorial. Fala pouco, em frases curtas, sem voz gravada: bipes e texto.

Os balões na voz dele (no celular, as teclas viram os nomes dos botões, como hoje):

| Passo | Texto |
|---|---|
| Ir ao montinho | "Sinal na areia! Siga a seta, chefe." |
| Isca | "Jogue a isca: aperte G." |
| Esperar | "Shh... tem alguém acordando." |
| Arpão | "Agora o Arpão! Aperte F." |
| Primeiro puxão | "Segure E. Muito barulho? Solte!" |
| Descarregar | "Pegamos um! Leve pro painel laranja." |
| Coletar | "Olha a Gosma! Pegue no painel azul." |
| Segundo sinal | "Esse sinal corre! Atrás dele!" |
| Puxão do corredor | "Puxe pro lado contrário!" |
| Fim | "Muito bem, chefe. O laboratório é seu." |
| Mutação grátis | "A máquina acordou. A primeira é grátis!" |

## 3. Roteiro da cutscene (cerca de 35 s)

| Tempo | Na tela | Texto | Som |
|---|---|---|---|
| 0–5 s | Deserto no entardecer, câmera deslizando, tudo quieto | "Deserto da Área 51." | vento |
| 5–11 s | A Nave-Mãe risca o céu e cai; clarão, tremor, Cratera brilhando | (sem texto) | assobio e estrondo |
| 11–18 s | Aliens saem da fumaça: Zorp boceja, Ozzo sai correndo, e cada um se enterra | "A carga escapou." | estalos engraçados |
| 18–24 s | Fachada discreta se abre; as luzes do laboratório acendem uma a uma; BIP liga | BIP: "Chefe! Choveu alien!" | bipes |
| 24–29 s | Câmera sobe: os outros sete laboratórios acendem em volta | BIP: "E não fomos os únicos a ver." | alarme curto |
| 29–35 s | Câmera desce até o jogador, ao lado da câmara vazia piscando; título | BIP: "Vamos encher essa câmara?" | música sobe |

No fim, a câmera volta ao jogador e o tutorial começa.

- Botão **PULAR** sempre visível a partir de 2 s.
- Toca sozinha só na primeira vez; depois, só pelo menu.
- Num canto escuro do último quadro, os olhos brancos do Null piscam uma vez, sem explicação.

## 4. Menu

```
+--------------------------------------------------+
|                 STEAL AN ALIEN!                  |
|      (ao fundo, a câmera girando pelo mapa)      |
|                                                  |
|                  [   JOGAR   ]                   |
|                                                  |
|          [ HISTÓRIA ]      [ SOM: SIM ]          |
+--------------------------------------------------+
```

- Jogador novo: JOGAR → cutscene → tutorial.
- Quem volta: JOGAR → direto na base, e aí a janela "Enquanto você estava fora...".
- Aparece uma vez por sessão, nunca ao renascer.
- Três botões só, grandes, para funcionar no celular. Loja, Catálogo e Laboratório continuam
  dentro do jogo.

## 5. Propostas para confirmar antes de programar

- Guia: BIP.
- Meta de tempo: manter 60 s para o primeiro alien, **contados depois da abertura**.
- Quem já tem progresso também vê a abertura uma vez, podendo pular.
- No menu, a base fica protegida de roubo por até 60 s.

## 6. Como seria feito

- Cutscene dentro do próprio jogo (câmera animada no cliente com peças simples), sem vídeo
  enviado. Começa em greybox e ganha a arte final depois.
- O perfil guarda que a abertura já foi vista.
- O roubo é no servidor e hoje não sabe do menu: a proteção da seção 5 é uma regra nova,
  decidida pelo servidor.
- Ordem: menu e proteção, depois a cutscene, depois o BIP nos balões.

## Ideias descartadas por enquanto

- "O Experimento que Deu Errado": a máquina do jogador abre um portal e os aliens vazam.
- "O Prêmio Jaleco de Ouro": chuva de meteoros e competição entre cientistas.

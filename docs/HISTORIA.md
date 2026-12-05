# História, menu e abertura

**História escolhida em 04/12/2026: "A Queda da Nave-Mãe".** Menu, abertura, tela de
configurações e o guia BIP foram programados no mesmo dia, em versão greybox.

Decidido junto:

- O guia é o robozinho **BIP**.
- A meta de "primeiro alien em menos de 60 s" é contada **depois da abertura**.
- Quem já tinha progresso também vê a abertura uma vez, podendo pular.
- No menu, a base fica protegida de roubo por até 60 s.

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

## 2. BIP

Um robozinho de tela flutuante, assistente do laboratório. Narra a abertura e é o rosto dos balões
do tutorial. Fala pouco, em frases curtas, sem voz gravada. Os textos dos balões estão em
`Config/Tutorial`; o rosto 2D em `client/UI/BipFace` e o modelo 3D em `client/Intro/Props`.

## 3. Menu

```
+--------------------------------------------------+
|                     (logo)                       |
|              A Queda da Nave-Mãe                 |
|      (ao fundo, a câmera girando pelo mapa)      |
|                  [   JOGAR   ]                   |
|   [ APARÊNCIA ] [ HISTÓRIA ] [ CONFIGURAÇÕES ]   |
+--------------------------------------------------+
```

- Desenho da carta (05/12/2026). A logo (`client/UI/Logo`) é a imagem 2:1 de `Config/Intro.Logo`,
  desenhada no ChatGPT e recortada em `assets/logo/logo.png`; enquanto o id está vazio, aparece o
  nome numa placa. A mesma logo fecha a abertura. A janela de Configurações da tela inicial tem a
  placa e a fala do BIP das outras janelas.

- Aparece uma vez por sessão, nunca ao renascer. JOGAR fica em "CARREGANDO..." até o perfil
  chegar.
- **Primeira vez** (`data.IntroSeen` falso): JOGAR sempre passa pela abertura, mesmo que ela já
  tenha sido vista pelo botão HISTÓRIA. Depois vem o jogo (e o tutorial, para o novato).
- **Quem volta:** JOGAR vai direto para a base.
- HISTÓRIA repete a abertura e volta ao menu.
- Enquanto o menu ou a abertura estão na tela, `client/Intro/Takeover` esconde o resto da
  interface, os letreiros do mundo e os prompts, e trava o movimento e os atalhos.

## 4. Abertura (35 s)

Tempos e legendas em `Config/Intro`; qual quadro está na tela é conta pura (`Logic/Intro`); a
câmera e os atores em `client/Intro/Cutscene` e `Props`, criados no aparelho e apagados no fim.

| Tempo | Na tela | Texto |
|---|---|---|
| 0–5 s | Deserto no entardecer, câmera deslizando | "Deserto da Área 51." |
| 5–11 s | A Nave-Mãe risca o céu e cai; clarão, tremor, Cratera brilhando | (sem texto) |
| 11–18 s | Zorp, Ozzo, Glub e Sputnik saem da fumaça e se enterram; o Zorp para para bocejar | "A carga escapou." |
| 18–24 s | A fachada discreta sobe; as luzes das câmaras acendem uma a uma; BIP liga | BIP: "Chefe! Choveu alien!" |
| 24–29 s | A câmera sobe: os outros laboratórios acendem em volta | BIP: "E não fomos os únicos a ver." |
| 29–35 s | Câmera desce até a câmara vazia piscando, com BIP ao lado; título | BIP: "Vamos encher essa câmara?" |

- Botão **PULAR** a partir de 2 s (no teclado, Espaço ou Enter; no controle, B).
- No último quadro, dois olhos brancos aparecem numa sombra no fundo, piscam uma vez e somem. É o
  Null, sem explicação.
- Os bonecos dos jogadores ficam escondidos durante a cena.

## 5. Configurações

Abre pelo menu, pela tecla **P** ou pela engrenagem no topo do Laboratório. Só o básico:

- **Som do jogo:** volume de 0 a 100% em passos de 25.
- **Bipe do Detector:** ligado ou desligado (é a mesma escolha da tecla M).

As duas ficam salvas no perfil (`data.Settings`). O aparelho aplica na hora e avisa o servidor
(`SettingsSet`), que valida e replica em `Setting_Volume` e `Setting_DetectorSound`. Todo som novo
precisa entrar no grupo do jogo com `State/Audio.Add`, senão o volume não vale para ele.

## 6. O que fica no servidor

- `IntroService` replica `IntroSeen` e grava quando o aparelho manda `IntroFinished` (sem
  argumentos).
- **Proteção no menu:** conta a partir do carregamento do perfil, acaba no `IntroFinished` ou em
  60 s, o que vier primeiro. `Logic/Steal` recusa o roubo com o aviso "ainda está no menu".

## 7. Testar

Num lugar sem DataStore (`tools/teste-local.project.json`) todo Play é um jogador novo. Para
simular quem volta, ponha o atributo `IntroSeen` do Player como `true` pelo servidor antes de
apertar JOGAR.

### Resultado (04/12/2026)

No Studio, em um lugar local, com um jogador.

- PC: menu, configurações (volume e bipe chegando ao servidor), abertura no primeiro JOGAR,
  HISTÓRIA voltando ao menu, pular com Espaço e pelo botão, JOGAR de quem já viu indo direto,
  teclas P e M, BIP no balão.
- Simulador de celular (Samsung Galaxy A06): menu, configurações, abertura inteira, botão CONFIG e
  balão com BIP na tela do jogo.

Falta testar: a proteção no menu com dois jogadores (a regra está nos testes Lune), celular de
verdade, servidor publicado (se `IntroSeen` e as configurações voltam na sessão seguinte) e o som.

## 8. Provisório

- Cenário e atores em blocos.
- Todos os sons da abertura são o mesmo bipe do Roblox em tons diferentes: não há vento,
  estrondo nem música.

## Ideias descartadas por enquanto

- "O Experimento que Deu Errado": a máquina do jogador abre um portal e os aliens vazam.
- "O Prêmio Jaleco de Ouro": chuva de meteoros e competição entre cientistas.

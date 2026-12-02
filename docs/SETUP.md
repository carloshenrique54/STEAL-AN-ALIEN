# Setup do ambiente

## Ferramentas
1. Instale o Git e o Roblox Studio.
2. Instale o Rokit (https://github.com/rojo-rbx/rokit) e, na pasta do projeto:
   ```
   rokit install
   wally install
   ```
3. Plugin do Rojo no Studio: `rojo plugin install` (Windows/macOS) ou pela Creator Store.
4. VS Code com a extensão Luau LSP (`JohnnyMorganz.luau-lsp`).

## Dia a dia
- `rojo serve` e, no Studio, plugin Rojo → Connect.
- Checagens: `selene src`, `stylua --check src tests`, `./tools/typecheck.sh`
  (bash; no Windows use o Git Bash), `lune run tests/run.luau`.

## Dados no Studio
O place precisa estar publicado e com Game Settings → Security →
Enable Studio Access to API Services ligado; sem isso o ProfileStore roda em
modo simulado e nada é salvo.

## Estado do projeto
- Etapa 0 (ferramentas) e Etapa 1 (dados e salvamento): concluídas e testadas no Studio.
- Etapa 2 (terrenos e base nível 1): concluída e testada no Studio com 2 jogadores
  (Servidor e clientes + Adicionar clientes). Já está na `main`.
- Etapa 3 (câmaras, aliens e produção): concluída e testada no Studio. Já está na `main`.
- Etapa 4a (Net e esconderijos): concluída e testada no Studio. Já está na `main`.
  `/esconderijos`, `/ir` e `/sair` servem para testar a caçada; as respostas aparecem no chat.
  Dica: se um código novo "não faz nada" no Studio, o Rojo provavelmente ficou desatualizado:
  Disconnect e Connect no plugin e Play de novo.
- Etapa 4b (Arpão e puxão): branch `etapa-4b-arpao`, **ainda não testada no Studio**.
  Teste: `/ir`, `/sair Zorp` (Common) e dispare com o botão **ARPÃO** (ou tecla F) olhando
  para o alien; segure **PUXAR** (ou E). Common enche em ~1,5 s. `/sair Glorbo` (Rare) tem
  2 trancos: quando a barra para e fica vermelha, SOLTE até acabar; segurar arrebenta o cabo.
  Capturado: o alien vai para uma câmara livre (provisório até a Mochila).
  Com 2 jogadores, só um consegue arpoar o mesmo alien.
- Etapas 4c a 4e (mochila, detector/iscas, outros comportamentos): pendentes.
- Pendente de etapas futuras: animação dos aliens no cliente (arte) e ganhos offline a 50% (Etapa 9).
  Por enquanto, a produção acumulada durante a ausência vale 100%, até o teto de 30 min.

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
- Etapa 2 (terrenos e base nível 1): código pronto na branch `etapa-2-terrenos`,
  passa em lint, tipos e testes Lune, mas **ainda não foi testada no Studio**.
  Teste: aba Test → Clients and Servers → 2 Players → Start; cada jogador deve
  nascer numa base diferente e a base deve sumir quando o dono sai.
- Próxima: Etapa 3 (câmaras, aliens e produção), seção 16 do GDD.

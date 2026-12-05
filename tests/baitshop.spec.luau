-- Loja de iscas: quanto dá para comprar.

local Check = require("./lib/Check")
local Baits = require("../src/shared/Config/Baits")
local BaitShop = require("../src/shared/Logic/BaitShop")
local Migrations = require("../src/server/Services/DataService/Migrations")
local Template = require("../src/server/Services/DataService/Template")

return function()
	local full = BaitShop.Plan(1000, 0, 100, 5, 99)
	Check.that(full.Count == 5 and full.Cost == 500 and full.Limit == nil, "compra tudo que pediu")

	local poor = BaitShop.Plan(250, 0, 100, 5, 99)
	Check.that(poor.Count == 2 and poor.Cost == 200 and poor.Limit == "Poor", "limitada pela Gosma")

	local none = BaitShop.Plan(50, 0, 100, 1, 99)
	Check.that(none.Count == 0 and none.Cost == 0 and none.Limit == "Poor", "sem Gosma não compra")

	local cap = BaitShop.Plan(10000, 97, 100, 5, 99)
	Check.that(cap.Count == 2 and cap.Cost == 200 and cap.Limit == "Full", "limitada pelo estoque máximo")

	local atMax = BaitShop.Plan(10000, 99, 100, 1, 99)
	Check.that(atMax.Count == 0 and atMax.Limit == "Full", "estoque cheio não compra")

	Check.that(BaitShop.Plan(-5, 0, 20, 1, 99).Count == 0, "Gosma negativa não compra")

	Check.that(BaitShop.Plan(59.9, 0, 20, 5, 99).Count == 2, "Gosma fracionária arredonda para baixo")
	Check.that(BaitShop.Plan(0, 0, 0, 3, 99).Count == 3, "preço zero")
	Check.that(BaitShop.Plan(10000, 120, 100, 1, 99).Count == 0, "estoque acima do máximo não compra")
	Check.that(BaitShop.Plan(300, 97, 100, 5, 99).Limit == "Full", "empate Gosma/espaço é Full")

	local ready = BaitShop.Badge(4, true, 0)
	Check.that(ready.Text == "GRÁTIS" and ready.Tone == "Free", "selo: grátis pronta vem primeiro")
	local stocked = BaitShop.Badge(4, true, 12)
	Check.that(stocked.Text == "4" and stocked.Tone == "Stock", "selo: com estoque mostra a quantidade")
	local waiting = BaitShop.Badge(0, true, 11.2)
	Check.that(waiting.Text == "12s" and waiting.Tone == "Waiting", "selo: sem estoque conta para a grátis")
	local empty = BaitShop.Badge(0, false, 0)
	Check.that(empty.Text == "0" and empty.Tone == "Empty", "selo: sem isca e sem grátis")

	local kept: any = { Version = 4, BaitStock = { Common = 3 } }
	Migrations.Run(kept)
	Check.that(kept.BaitStock.Common == 3, "migração não zera o estoque existente")

	Check.that(Baits.MaxStock == 99 and #Baits.BuyQuantities >= 1, "config da loja")

	-- Migração v3 → v4 cria o estoque sem perder nada.
	local old: any = { Version = 3, Gosma = 7 }
	Check.that(
		Migrations.Run(old) and old.Version == Migrations.CURRENT_VERSION,
		"migra para a versão atual"
	)
	Check.that(type(old.BaitStock) == "table" and old.Gosma == 7, "estoque criado, dados mantidos")
	Check.that(type(Template.Create().BaitStock) == "table", "perfil novo tem estoque")
end

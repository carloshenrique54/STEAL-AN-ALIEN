-- Mercadores fixos e especiais.

local Check = require("./lib/Check")
local Baits = require("../src/shared/Config/Baits")
local Config = require("../src/shared/Config/Merchants")
local Rarities = require("../src/shared/Config/Rarities")
local Merchants = require("../src/shared/Logic/Merchants")

return function()
	do
		local Rules = require("../src/shared/Logic/Merchants")
		local cycle, left = Rules.Cycle(3599, 1800)
		Check.that(cycle == 1 and left == 1, "fim do ciclo de estoque")
		local following, full = Rules.Cycle(3600, 1800)
		Check.that(following == 2 and full == 1800, "ciclo novo começa cheio")
	end
	Check.that(#Config.Fixed == 2, "2 mercadores fixos")
	Check.that(#Config.Special >= 2, "mais de um especial")
	local seen = {}
	for id, merchant in Config.ById do
		Check.that(id == merchant.Id and not seen[id], `{id}: id único`)
		seen[id] = true
		Check.that(string.match(merchant.Color, "^#%x%x%x%x%x%x$") ~= nil, `{id}: tem cor`)
		if merchant.Kind == "Baits" then
			Check.that(merchant.Baits ~= nil and #merchant.Baits > 0, `{id}: tem o que vender`)
			Check.that(
				merchant.Discount ~= nil and merchant.Discount > 0 and merchant.Discount < 0.5,
				`{id}: desconto razoável`
			)
			for _, baitId in merchant.Baits or {} do
				Check.that(Baits.ById[baitId] ~= nil, `{id}: isca {baitId} existe`)
			end
		else
			Check.that(merchant.Bonus ~= nil and merchant.Bonus > 1, `{id}: paga melhor que a base`)
		end
		if merchant.Kind == "Collector" then
			Check.that((merchant.WantedCount or 0) > 0, `{id}: procura algo`)
			Check.that(Rarities.ById[merchant.WantedMaxRarity or ""] ~= nil, `{id}: teto de raridade`)
		end
	end
	-- Quem vende a isca Cósmica com desconto tem cota.
	for _, merchant in Config.ById do
		if merchant.Baits and table.find(merchant.Baits, "Cosmic") then
			Check.that(merchant.PerVisit ~= nil and merchant.PerVisit.Cosmic ~= nil, "Cósmica com cota")
		end
	end
	-- O que compra paga no máximo 2,5x o valor de venda (1,25x o valor base).
	for _, merchant in Config.ById do
		Check.that((merchant.Bonus or 1) <= 2.5, `{merchant.Id}: bônus com teto`)
	end

	Check.that(Merchants.Price(2000, 0.2) == 1600, "desconto de 20%")
	Check.that(Merchants.Price(1, 0.4) == 1, "nunca de graça")
	Check.that(Merchants.Offer(15, 1.3) == 20, "oferta arredondada")

	local rules = Config.Visit
	local first = Merchants.FirstVisit(rules, 100)
	Check.that(first.Number == 1 and first.StartsAt == 100 + rules.FirstSeconds, "primeira visita")
	Check.that(first.EndsAt - first.StartsAt == rules.StaySeconds, "fica o tempo combinado")
	local second = Merchants.NextVisit(rules, first, 0)
	Check.that(second.StartsAt == first.EndsAt + rules.GapMinSeconds, "intervalo mínimo")
	local third = Merchants.NextVisit(rules, second, 1)
	Check.that(
		third.StartsAt == second.EndsAt + rules.GapMaxSeconds and third.Number == 3,
		"intervalo máximo"
	)
	Check.that(
		Merchants.Turn(1, 2) == 1 and Merchants.Turn(2, 2) == 2 and Merchants.Turn(3, 2) == 1,
		"os especiais se revezam"
	)
	Check.that(rules.LeavingSeconds < rules.StaySeconds, "o aviso de saída cabe na visita")

	local pool = { "a", "b", "c", "d" }
	local rolls = { 0, 0.999, 0.5 }
	local index = 0
	local picked = Merchants.Pick(pool, 3, function()
		index += 1
		return rolls[index]
	end)
	Check.that(#picked == 3 and picked[1] == "a" and picked[2] == "d" and picked[3] == "c", "sem repetir")
	Check.that(#Merchants.Pick({ "a" }, 3, function()
		return 0.2
	end) == 1, "só o que há")
	Check.that(#pool == 4, "não mexe na lista original")
end

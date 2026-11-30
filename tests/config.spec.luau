-- Integridade das tabelas de Config contra o GDD.

local Check = require("./lib/Check")
local Rarities = require("../src/shared/Config/Rarities")
local Mutations = require("../src/shared/Config/Mutations")
local Species = require("../src/shared/Config/Species")

return function()
	-- Raridades
	local weightSum = 0
	for index, rarity in Rarities.List do
		weightSum += rarity.Weight
		Check.that(rarity.Order == index, `raridade {rarity.Id} fora de ordem`)
		Check.that(Rarities.ById[rarity.Id] == rarity, `raridade {rarity.Id} ausente em ById`)
	end
	Check.near(weightSum, 100, "pesos das raridades somam 100")
	Check.that(#Rarities.List == 7, "7 raridades")

	-- Mutações
	local mutationSum = 0
	for index, mutation in Mutations.List do
		mutationSum += mutation.Weight
		Check.that(mutation.Order == index, `mutação {mutation.Id} fora de ordem`)
		Check.that(mutation.Multiplier > 1, `mutação {mutation.Id} multiplica`)
		Check.that(Mutations.ById[mutation.Id] == mutation, `mutação {mutation.Id} ausente em ById`)
	end
	Check.near(mutationSum, 100, "pesos das mutações somam 100")
	Check.that(#Mutations.List == 7, "7 mutações")
	Check.that(Mutations.ById[Mutations.NormalKey] == nil, "NormalKey não colide com uma mutação")

	-- Espécies
	local perRarity: { [string]: number } = {}
	for index, species in Species.List do
		local rarity = Rarities.ById[species.Rarity]
		Check.that(species.Order == index, `espécie {species.Id} fora de ordem`)
		Check.that(rarity ~= nil, `espécie {species.Id} com raridade inválida`)
		if rarity then
			Check.that(
				species.GosmaPerSecond >= rarity.MinGosmaPerSecond
					and species.GosmaPerSecond <= rarity.MaxGosmaPerSecond,
				`produção de {species.Id} dentro da faixa de {rarity.Id}`
			)
		end
		perRarity[species.Rarity] = (perRarity[species.Rarity] or 0) + 1
	end
	Check.that(#Species.List == 16, "16 espécies no MVP")
	local expected = { Common = 4, Uncommon = 3, Rare = 3, Epic = 2, Legendary = 2, Mythic = 1, Secret = 1 }
	for rarityId, count in expected do
		Check.that(perRarity[rarityId] == count, `{count} espécies {rarityId}`)
	end
end

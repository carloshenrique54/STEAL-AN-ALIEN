-- Câmara de Mutação: preço, chances da tabela e anúncios.

local Check = require("./lib/Check")
local Economy = require("../src/shared/Config/Economy")
local Mutations = require("../src/shared/Config/Mutations")
local Rarities = require("../src/shared/Config/Rarities")
local Chamber = require("../src/shared/Config/MutationChamber")
local Mutation = require("../src/shared/Logic/Mutation")

return function()
	Check.that(Mutation.Cost(100, Economy.MutationCostFraction, 50) == 50, "preço mínimo")
	Check.that(Mutation.Cost(1000, 0.25, 50) == 250, "preço é 25% do valor base")
	Check.that(Mutation.Cost(1001, 0.25, 50) == 250, "preço sem fração de Gosma")

	-- Sorteios espalhados por igual em [0, 1) reproduzem a tabela.
	local counts: { [string]: number } = {}
	local rolls = 10000
	for index = 1, rolls do
		local id = Mutation.Roll(Mutations.List, (index - 0.5) / rolls)
		counts[id] = (counts[id] or 0) + 1
	end
	for _, mutation in Mutations.List do
		Check.that(
			counts[mutation.Id] == mutation.Weight * rolls / 100,
			`{mutation.Id}: {mutation.Weight}% dos sorteios`
		)
		Check.that(#mutation.Color == 6, `{mutation.Id}: tem cor`)
	end
	Check.that(Mutation.Roll(Mutations.List, 0) == "Radioativo", "começo da faixa")
	Check.that(Mutation.Roll(Mutations.List, 0.999999) == "Cosmico", "fim da faixa")

	local rules = {
		NoticeMutationOrder = Mutations.ById[Chamber.NoticeMinMutation].Order,
		NoticeRarityOrder = Rarities.ById[Chamber.NoticeMinRarity].Order,
		BannerMutationOrder = Mutations.ById[Chamber.BannerMinMutation].Order,
		BannerRarityOrder = Rarities.ById[Chamber.BannerMinRarity].Order,
	}
	local function kind(mutation: string, rarity: string): string
		return Mutation.Announcement(Mutations.ById[mutation].Order, Rarities.ById[rarity].Order, rules)
	end
	Check.that(kind("Dourado", "Epic") == "Notice", "Dourado em Epic avisa o servidor")
	Check.that(kind("Gigante", "Secret") == "Notice", "melhor que Dourado também avisa")
	Check.that(kind("Dourado", "Rare") == "None", "Rare não avisa")
	Check.that(kind("Sombrio", "Mythic") == "None", "abaixo de Dourado não avisa")
	Check.that(kind("Cosmico", "Legendary") == "Banner", "Cósmico em Legendary abre a faixa")
	Check.that(kind("Cosmico", "Epic") == "Notice", "Cósmico em Epic só avisa")
end

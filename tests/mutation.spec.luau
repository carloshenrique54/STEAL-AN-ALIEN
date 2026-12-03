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

	-- Roleta do tubo.
	local ids = {}
	for _, mutation in Mutations.List do
		table.insert(ids, mutation.Id)
	end
	local seed = 7
	local function nextNumber(): number
		seed = (seed * 48271) % 2147483647
		return seed / 2147483647
	end
	local function goodReel(result: string): boolean
		local frames = Mutation.Reel(ids, result, Chamber.DurationSeconds, Chamber.Reel, nextNumber)
		local last = frames[#frames]
		local ok = #frames >= 10
			and #frames <= 25
			and last.Id == result
			and math.abs(last.At - (Chamber.DurationSeconds - Chamber.Reel.HoldSeconds)) < 1e-6
			and math.abs(frames[1].At - Chamber.Reel.StartSeconds) < 1e-6
		local gap = 0
		for index = 2, #frames do
			local now = frames[index].At - frames[index - 1].At
			ok = ok and now > 0 and now >= gap - 1e-6 and frames[index].Id ~= frames[index - 1].Id
			gap = now
		end
		return ok
	end
	for _, result in ids do
		local all = true
		for _ = 1, 50 do
			all = all and goodReel(result)
		end
		Check.that(all, `roleta até {result}: desacelera, não repete e para no resultado`)
	end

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

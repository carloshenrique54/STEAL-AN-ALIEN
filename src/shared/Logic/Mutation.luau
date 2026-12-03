--!strict
-- Regras puras da Câmara de Mutação: preço, sorteio e quem merece anúncio.

export type Option = { Id: string, Weight: number }

export type Announcement = "None" | "Notice" | "Banner"

export type AnnounceRules = {
	NoticeMutationOrder: number,
	NoticeRarityOrder: number,
	BannerMutationOrder: number,
	BannerRarityOrder: number,
}

local Mutation = {}

-- Preço em Gosma: fração do valor base do alien, nunca abaixo do mínimo.
function Mutation.Cost(baseValue: number, fraction: number, minCost: number): number
	return math.max(minCost, math.floor(baseValue * fraction))
end

-- Sorteio pelos pesos; random01 em [0, 1).
function Mutation.Roll(options: { Option }, random01: number): string
	local total = 0
	for _, option in options do
		total += option.Weight
	end
	local pick = random01 * total
	for _, option in options do
		pick -= option.Weight
		if pick < 0 then
			return option.Id
		end
	end
	return options[#options].Id
end

function Mutation.Announcement(mutationOrder: number, rarityOrder: number, rules: AnnounceRules): Announcement
	if mutationOrder >= rules.BannerMutationOrder and rarityOrder >= rules.BannerRarityOrder then
		return "Banner"
	end
	if mutationOrder >= rules.NoticeMutationOrder and rarityOrder >= rules.NoticeRarityOrder then
		return "Notice"
	end
	return "None"
end

return Mutation

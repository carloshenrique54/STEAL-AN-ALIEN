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

export type Frame = { At: number, Id: string }

export type ReelRules = {
	StartSeconds: number,
	FirstStepSeconds: number,
	StepGrowth: number,
	HoldSeconds: number,
}

local Mutation = {}

-- Roteiro da roleta no tubo: que mutação mostrar e quando. Os intervalos só crescem e o último
-- quadro é o resultado, HoldSeconds antes do fim. Precisa de ao menos 3 mutações em ids;
-- random devolve um número em [0, 1).
function Mutation.Reel(
	ids: { string },
	result: string,
	seconds: number,
	rules: ReelRules,
	random: () -> number
): { Frame }
	local span = seconds - rules.HoldSeconds - rules.StartSeconds
	local steps: { number } = {}
	local total = 0
	local step = rules.FirstStepSeconds
	while total < span do
		table.insert(steps, step)
		total += step
		step *= rules.StepGrowth
	end

	local frames: { Frame } = {}
	local at = rules.StartSeconds
	local previous: string? = nil
	for index = 1, #steps do
		-- Nunca repete o quadro anterior, e o penúltimo não pode já ser o resultado.
		local choices: { string } = {}
		for _, id in ids do
			if id ~= previous and not (index == #steps and id == result) then
				table.insert(choices, id)
			end
		end
		local id = choices[math.floor(random() * #choices) + 1]
		table.insert(frames, { At = at, Id = id })
		previous = id
		at += steps[index] * span / total
	end
	table.insert(frames, { At = seconds - rules.HoldSeconds, Id = result })
	return frames
end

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

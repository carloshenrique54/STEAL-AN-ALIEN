--!strict
-- Sorteio de raridade (GDD seções 5 e 9). Lógica pura: o chamador passa o número aleatório
-- (0 <= random < 1), então o resultado é determinístico e testável.
-- A raridade é sempre sorteada no servidor, no momento em que o alien sai do esconderijo.

export type Entry = {
	Id: string,
	Order: number,
	Weight: number,
}

local RarityRoll = {}

-- Junta multiplicadores: o que `override` define substitui o valor de `base`
-- (assim a Isca Cósmica pode liberar o Secret, que a base mantém em 0).
function RarityRoll.Merge(base: { [string]: number }, override: { [string]: number }?): { [string]: number }
	local merged = table.clone(base)
	if override then
		for id, multiplier in override do
			merged[id] = multiplier
		end
	end
	return merged
end

-- entries: raridades (qualquer ordem). maxOrder: teto da zona; um sorteio acima dele vira a
-- raridade de ordem maxOrder. multipliers: peso extra por raridade (iscas e eventos).
function RarityRoll.Roll(
	entries: { Entry },
	maxOrder: number,
	random: number,
	multipliers: { [string]: number }?
): string
	local sorted = table.clone(entries)
	table.sort(sorted, function(a, b)
		return a.Order < b.Order
	end)

	local weights: { number } = {}
	local total = 0
	for index, entry in sorted do
		local weight = entry.Weight * (if multipliers then multipliers[entry.Id] or 1 else 1)
		weights[index] = weight
		total += weight
	end

	local target = random * total
	local picked = sorted[#sorted]
	local accumulated = 0
	for index, entry in sorted do
		accumulated += weights[index]
		if target < accumulated then
			picked = entry
			break
		end
	end

	if picked.Order <= maxOrder then
		return picked.Id
	end
	local capped = sorted[1]
	for _, entry in sorted do
		if entry.Order <= maxOrder then
			capped = entry
		end
	end
	return capped.Id
end

return RarityRoll

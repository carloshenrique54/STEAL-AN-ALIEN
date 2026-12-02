--!strict
-- Regras puras da Mochila de Contenção (testáveis no Lune).

export type Placement = {
	AlienId: string,
	Slot: number,
}

local Backpack = {}

function Backpack.Capacity(capacityByLevel: { number }, level: number): number
	return capacityByLevel[math.clamp(math.floor(level), 1, #capacityByLevel)]
end

-- Distribui os aliens da mochila (em ordem) pelas câmaras livres (em ordem).
-- Devolve as colocações e os ids que sobraram porque não havia câmara livre.
function Backpack.PlanUnload(backpack: { string }, freeSlots: { number }): ({ Placement }, { string })
	local placements: { Placement } = {}
	local remaining: { string } = {}
	for _, alienId in backpack do
		local slot = freeSlots[#placements + 1]
		if slot ~= nil then
			table.insert(placements, { AlienId = alienId, Slot = slot })
		else
			table.insert(remaining, alienId)
		end
	end
	return placements, remaining
end

return Backpack

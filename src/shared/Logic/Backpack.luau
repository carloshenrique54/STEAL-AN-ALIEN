--!strict
-- Regras puras da Mochila de Contenção (testáveis no Lune).

export type Placement = {
	AlienId: string,
	Slot: number,
}

export type Producer = {
	AlienId: string,
	GosmaPerSecond: number,
}

local Backpack = {}

function Backpack.Capacity(capacityByLevel: { number }, level: number): number
	return capacityByLevel[math.clamp(math.floor(level), 1, #capacityByLevel)]
end

-- Posição (x, y) da bolinha do alien número index dentro do tanque: grade de columns colunas,
-- enchida de cima para baixo. step é a distância entre centros.
function Backpack.BallOffset(index: number, capacity: number, columns: number, step: number): (number, number)
	local rows = math.ceil(capacity / columns)
	local column = (index - 1) % columns
	local row = (index - 1) // columns
	return (column - (columns - 1) / 2) * step, ((rows - 1) / 2 - row) * step
end

-- O alien que menos produz (empate: o primeiro da lista). nil se a lista estiver vazia.
function Backpack.Weakest(producers: { Producer }): Producer?
	local weakest: Producer? = nil
	for _, producer in producers do
		if not weakest or producer.GosmaPerSecond < weakest.GosmaPerSecond then
			weakest = producer
		end
	end
	return weakest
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

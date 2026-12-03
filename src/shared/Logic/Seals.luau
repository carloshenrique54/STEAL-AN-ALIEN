--!strict
-- Câmaras Seladas (lógica pura): quais aliens estão protegidos contra roubo.

export type Sealed = { [string]: boolean }

export type Result = "Sealed" | "Unsealed" | "Moved" | "Full"

local Seals = {}

function Seals.Count(sealed: Sealed): number
	local count = 0
	for _, value in sealed do
		if value then
			count += 1
		end
	end
	return count
end

-- Sela o alien, ou tira o selo se ele já tiver. Com um selo só e ocupado, o selo muda de alien;
-- com mais, é preciso liberar um antes. Altera a tabela recebida.
function Seals.Toggle(sealed: Sealed, alienId: string, slots: number): Result
	if sealed[alienId] then
		sealed[alienId] = nil
		return "Unsealed"
	end
	if Seals.Count(sealed) < slots then
		sealed[alienId] = true
		return "Sealed"
	end
	if slots == 1 then
		table.clear(sealed)
		sealed[alienId] = true
		return "Moved"
	end
	return "Full"
end

return Seals

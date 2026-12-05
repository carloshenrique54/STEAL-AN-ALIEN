--!strict
-- Regras puras das configurações (testáveis no Lune).

local Settings = {}

-- Volume válido: múltiplo do passo, de 0 a 100.
function Settings.Volume(value: number, step: number): number
	return math.clamp(math.floor(value / step + 0.5) * step, 0, 100)
end

return Settings

--!strict
-- Progressão dos níveis da base (testável no Lune).

-- Mesmo formato de Config/BaseLevels.BaseLevel (declarado aqui para a lógica seguir pura).
export type Level = { Level: number, Name: string, Chambers: number, Cost: number, InMVP: boolean }

local BaseProgress = {}

-- Próximo nível comprável (nil se já está no último disponível no MVP).
function BaseProgress.Next(levels: { Level }, current: number): Level?
	local nextLevel = levels[math.max(1, math.floor(current)) + 1]
	if nextLevel and nextLevel.InMVP then
		return nextLevel
	end
	return nil
end

return BaseProgress

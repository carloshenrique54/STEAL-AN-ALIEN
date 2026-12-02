--!strict
-- Produção de Gosma (GDD seção 12). Lógica pura: sem serviços do Roblox, testável no Lune.
-- A produção é calculada pelo horário (último recolhimento até agora, com teto), nunca somada
-- a cada segundo. Isso é barato, à prova de exploit e reaproveitado nos ganhos offline.

local Production = {}

-- Gosma por segundo de um alien: produção da espécie vezes o multiplicador da mutação (1 se não houver).
function Production.GosmaPerSecond(speciesGps: number, mutationMultiplier: number?): number
	return speciesGps * (mutationMultiplier or 1)
end

-- Gosma acumulada numa câmara. Relógio que anda para trás nunca gera valor negativo.
function Production.Accrued(gps: number, collectedAt: number, now: number, capSeconds: number): number
	local elapsed = math.clamp(now - collectedAt, 0, capSeconds)
	return gps * elapsed
end

-- Quanto falta (em segundos) para a câmara encher o teto de acúmulo.
function Production.SecondsUntilFull(collectedAt: number, now: number, capSeconds: number): number
	return math.max(0, capSeconds - math.max(0, now - collectedAt))
end

return Production

--!strict
-- Ganhos offline (GDD seção 12): ao voltar, o jogador recebe uma fração da produção pelo tempo
-- fora, com limite. O que as câmaras já tinham acumulado antes de sair continua esperando no
-- Painel de Coleta, sem contar o tempo fora duas vezes. Lógica pura, testada no Lune.

export type Chamber = { Gps: number, CollectedAt: number }

export type Rules = {
	Fraction: number,
	CapSeconds: number,
	ChamberCapSeconds: number,
	-- Saídas mais curtas que isto não contam como ausência.
	MinAwaySeconds: number,
}

export type Result = {
	-- Segundos fora (sem o limite); 0 quando nada muda.
	Away: number,
	Amount: number,
	-- Novo horário de recolhimento de cada câmara.
	CollectedAt: { [string]: number },
}

local Offline = {}

function Offline.Settle(chambers: { [string]: Chamber }, lastSeen: number, now: number, rules: Rules): Result
	local away = now - lastSeen
	if lastSeen <= 0 or away < rules.MinAwaySeconds then
		return { Away = 0, Amount = 0, CollectedAt = {} }
	end
	local paid = math.min(away, rules.CapSeconds)
	local rate = 0
	local collectedAt: { [string]: number } = {}
	for slot, chamber in chambers do
		rate += chamber.Gps
		local waiting = math.clamp(lastSeen - chamber.CollectedAt, 0, rules.ChamberCapSeconds)
		collectedAt[slot] = now - waiting
	end
	return { Away = away, Amount = math.floor(rate * rules.Fraction * paid), CollectedAt = collectedAt }
end

return Offline

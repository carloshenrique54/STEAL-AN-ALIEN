--!strict
-- Puxão do Arpão (GDD seção 9). Lógica pura: o relógio é passado por quem chama.
-- O servidor roda esta simulação; o cliente só mostra o resultado.
--
-- Regras:
--  * a barra só enche enquanto o jogador segura "Puxar";
--  * ao chegar em cada marca de tranco, o alien dá um tranco (cabo vermelho) que dura
--    JerkSeconds; durante ele a barra para e o jogador precisa soltar;
--  * se ainda estiver segurando depois de GraceSeconds do início do tranco, o cabo arrebenta
--    (a tolerância cobre latência e tempo de reação);
--  * sem segurar por IdleTimeoutSeconds (fora dos trancos) ou passando de MaxSeconds, o alien escapa.
-- Os trancos são disparados pelo progresso, não pelo relógio: não dá para "esperar passarem".

export type Plan = {
	-- Tempo segurando para encher a barra, já considerando a força do arpão.
	Seconds: number,
	-- Progresso (0 a 1, crescente) em que cada tranco começa.
	Markers: { number },
	JerkSeconds: number,
	GraceSeconds: number,
	IdleTimeoutSeconds: number,
	MaxSeconds: number,
}

export type Status = "Pulling" | "Captured" | "Broken" | "Escaped"

export type PlanParams = {
	Seconds: number,
	Jerks: number,
	Power: number,
	JerkSeconds: number,
	GraceSeconds: number,
	IdleTimeoutSeconds: number,
	MaxSeconds: number,
}

export type Pull = {
	Plan: Plan,
	-- Avança a simulação até `now` e devolve o estado.
	Update: (self: Pull, now: number) -> Status,
	SetHolding: (self: Pull, holding: boolean, now: number) -> (),
	GetProgress: (self: Pull) -> number,
	IsJerking: (self: Pull) -> boolean,
	GetStatus: (self: Pull) -> Status,
}

local FIRST_MARKER = 0.15
local MARKER_SPAN = 0.7

local Pull = {}

-- randoms: um número (0 a 1) por tranco, para variar a posição das marcas sem sair da faixa.
function Pull.MakePlan(params: PlanParams, randoms: { number }): Plan
	local markers: { number } = {}
	local jerks = params.Jerks
	for index = 1, jerks do
		local center = FIRST_MARKER + MARKER_SPAN * (index - 0.5) / jerks
		local jitter = ((randoms[index] or 0.5) - 0.5) * 0.4 * (MARKER_SPAN / jerks)
		markers[index] = center + jitter
	end
	return {
		Seconds = params.Seconds / math.max(params.Power, 0.01),
		Markers = markers,
		JerkSeconds = params.JerkSeconds,
		GraceSeconds = params.GraceSeconds,
		IdleTimeoutSeconds = params.IdleTimeoutSeconds,
		MaxSeconds = params.MaxSeconds,
	}
end

function Pull.new(plan: Plan, startedAt: number): Pull
	local progress = 0
	local holding = false
	local jerking = false
	local jerkStart = 0
	local nextMarker = 1
	local status: Status = "Pulling"
	local clock = startedAt
	local idleSince: number? = startedAt
	local deadline = startedAt + plan.MaxSeconds

	local self = {}
	self.Plan = plan

	function self.Update(_: Pull, now: number): Status
		while status == "Pulling" and clock < now do
			local from, to = clock, math.min(now, deadline)
			if jerking then
				local jerkEnd = jerkStart + plan.JerkSeconds
				local checkFrom = math.max(from, jerkStart + plan.GraceSeconds)
				local segmentEnd = math.min(to, jerkEnd)
				if holding and segmentEnd > checkFrom then
					status = "Broken"
					clock = checkFrom
					break
				end
				clock = segmentEnd
				if segmentEnd >= jerkEnd then
					jerking = false
					idleSince = if holding then nil else jerkEnd
				end
			elseif holding then
				local marker = plan.Markers[nextMarker]
				local target = marker or 1
				local needed = (target - progress) * plan.Seconds
				if from + needed <= to then
					progress = target
					clock = from + needed
					if marker then
						jerking = true
						jerkStart = clock
						nextMarker += 1
					else
						status = "Captured"
					end
				else
					progress += (to - from) / plan.Seconds
					clock = to
				end
			else
				local limit = (idleSince or from) + plan.IdleTimeoutSeconds
				if limit <= to then
					status = "Escaped"
					clock = limit
				else
					clock = to
				end
			end
			if status == "Pulling" and clock >= deadline then
				status = "Escaped"
			end
		end
		return status
	end

	function self.SetHolding(selfRef: Pull, value: boolean, now: number)
		selfRef:Update(now)
		if status ~= "Pulling" or holding == value then
			return
		end
		holding = value
		if value then
			idleSince = nil
		else
			idleSince = if jerking then nil else clock
		end
	end

	function self.GetProgress(_: Pull): number
		return progress
	end

	function self.IsJerking(_: Pull): boolean
		return jerking
	end

	function self.GetStatus(_: Pull): Status
		return status
	end

	return self :: Pull
end

return Pull

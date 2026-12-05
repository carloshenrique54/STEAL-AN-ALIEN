--!strict
-- Minigames de captura, um por comportamento de fuga (ver docs/MINIGAMES.md). Lógica pura: o
-- relógio e o sorteio vêm de quem chama. O servidor roda a simulação; o cliente só envia
-- comandos e desenha o estado.
--
-- Comandos: 0 solta; 1 ação (segurar ou tocar); 2 puxar à esquerda; 3 puxar à direita.
-- No Teleportador, 1 a 3 escolhem o ponto.
-- Em todos: Seconds e Jerks (dificuldade) vêm da raridade, Power é a força do arpão e
-- acaba em "Captured", "Broken" (cabo arrebentou) ou "Escaped". Captura sem nenhum erro é
-- "perfeita". O minigame só começa a valer em startedAt (antes disso é o preparo).

export type Status = "Pulling" | "Captured" | "Broken" | "Escaped"

export type Context = {
	Seconds: number,
	Jerks: number,
	Power: number,
	JerkSeconds: number,
	GraceSeconds: number,
	IdleTimeoutSeconds: number,
	MaxSeconds: number,
	-- Impossível falhar (primeiro puxão do tutorial): o minigame só acaba capturando.
	Safe: boolean?,
	-- Número entre 0 e 1.
	Random: () -> number,
}

export type Game = {
	-- Dados fixos que o cliente precisa para desenhar o minigame.
	Setup: { [string]: any },
	Update: (self: Game, now: number) -> Status,
	-- lag: atraso da mensagem, usado só nos minigames de tempo certo.
	Input: (self: Game, code: number, now: number, lag: number?) -> (),
	GetProgress: (self: Game) -> number,
	GetStatus: (self: Game) -> Status,
	-- Nenhum erro até agora.
	IsPerfect: (self: Game) -> boolean,
	-- Estado que muda durante o minigame.
	GetState: (self: Game) -> { [string]: any },
	-- Sobe a cada mudança brusca (virada, tranco, rodada): o servidor reenvia na hora.
	GetRevision: (self: Game) -> number,
}

type Core = {
	Progress: number,
	Status: Status,
	Revision: number,
	Perfect: boolean,
	Safe: boolean,
}

type Rules = {
	Setup: { [string]: any },
	Step: (core: Core, dt: number, now: number) -> (),
	Input: (core: Core, code: number, now: number, lag: number) -> (),
	State: () -> { [string]: any },
}

local STEP = 1 / 60
local FIRST_MARKER = 0.15
local MARKER_SPAN = 0.7

local Minigames = {}

local function finish(core: Core, status: Status)
	if core.Status == "Pulling" and (status == "Captured" or not core.Safe) then
		core.Status = status
		core.Revision += 1
	end
end

local function add(core: Core, amount: number)
	core.Progress = math.clamp(core.Progress + amount, 0, 1)
	if core.Progress >= 1 - 1e-6 then
		core.Progress = 1
		finish(core, "Captured")
	end
end

local function between(low: number, high: number, alpha: number): number
	return low + (high - low) * alpha
end

local function dorminhoco(config: any, context: Context): Rules
	local rise = math.max(
		config.MinNoiseRiseSeconds,
		config.NoiseRiseSeconds - config.NoiseRisePerJerk * context.Jerks
	)
	local holding = false
	local noise = 0
	local idle = 0
	return {
		Setup = { NoiseRiseSeconds = rise, NoiseFallSeconds = config.NoiseFallSeconds },
		Step = function(core, dt)
			if holding then
				idle = 0
				noise += dt / rise
				if context.Safe then
					noise = math.min(noise, 1)
				end
				if noise > config.PerfectNoise then
					core.Perfect = false
				end
				add(core, dt * context.Power / context.Seconds)
			else
				idle += dt
				noise = math.max(0, noise - dt / config.NoiseFallSeconds)
			end
			if noise >= 1 + config.WakeGraceSeconds / rise or idle >= context.IdleTimeoutSeconds then
				finish(core, "Escaped")
			end
		end,
		Input = function(core, code)
			holding = code ~= 0
			core.Revision += 1
		end,
		State = function()
			return { Noise = math.min(noise, 1), Holding = holding }
		end,
	}
end

local function corredor(config: any, context: Context, startedAt: number): Rules
	local pace = math.max(0.5, 1 - config.SwitchFasterPerJerk * context.Jerks)
	local function interval(): number
		return between(config.SwitchMinSeconds, config.SwitchMaxSeconds, context.Random()) * pace
	end
	-- -1 esquerda, 1 direita (para o jogador).
	local side = if context.Random() < 0.5 then -1 else 1
	local pull = 0
	local nextSwitch = startedAt + interval()
	local sinceSwitch = 0
	local failing = 0
	return {
		Setup = {},
		Step = function(core, dt, now)
			sinceSwitch += dt
			if now >= nextSwitch then
				side = -side
				sinceSwitch = 0
				nextSwitch = now + interval()
				core.Revision += 1
			end
			local rate = dt * context.Power / context.Seconds
			if pull == -side then
				failing = 0
				add(core, rate)
			elseif sinceSwitch > config.GraceSeconds then
				if pull ~= 0 then
					core.Perfect = false
					add(core, -rate * config.DrainFactor)
				end
				failing += dt
				if failing >= context.IdleTimeoutSeconds then
					finish(core, "Escaped")
				end
			end
		end,
		Input = function(core, code)
			pull = if code == 2 then -1 elseif code == 3 then 1 else 0
			core.Revision += 1
		end,
		State = function()
			return { Side = side, Pull = pull }
		end,
	}
end

local function saltador(config: any, context: Context, startedAt: number, maxLag: number): Rules
	local needed = config.BaseHits + context.Jerks
	local share = context.Power / needed
	local pace = math.max(0.6, 1 - config.HopFasterPerJerk * context.Jerks)
	-- Instantes em que o alien bate no chão.
	local landings: { number } = {}
	local at = startedAt + config.LeadSeconds
	while at < startedAt + context.MaxSeconds do
		table.insert(landings, at)
		at += between(config.HopMinSeconds, config.HopMaxSeconds, context.Random()) * pace
	end
	local used: { [number]: boolean } = {}
	local pending = 1
	local hits, misses, idleHops, perfects = 0, 0, 0, 0
	return {
		Setup = {
			Landings = landings,
			StartedAt = startedAt,
			HopHeight = config.HopHeight,
			MaxMisses = config.MaxMisses,
		},
		Step = function(core, _, now)
			-- Só conta o pulo como perdido quando nem um toque atrasado pode mais chegar.
			while landings[pending] and now > landings[pending] + config.WindowSeconds + maxLag do
				if not used[pending] then
					idleHops += 1
					if idleHops >= config.MaxIdleHops then
						finish(core, "Escaped")
					end
				end
				pending += 1
			end
		end,
		Input = function(core, code, now, lag)
			if code ~= 1 then
				return
			end
			local tappedAt = now - lag
			local best, bestOff = 0, math.huge
			for index, landing in landings do
				local off = math.abs(tappedAt - landing)
				if off < bestOff then
					best, bestOff = index, off
				end
			end
			core.Revision += 1
			if bestOff <= config.WindowSeconds and not used[best] then
				used[best] = true
				hits += 1
				idleHops = 0
				if bestOff <= config.WindowSeconds * config.PerfectFraction then
					perfects += 1
					add(core, share * (1 + config.PerfectExtra))
				else
					add(core, share)
				end
			else
				core.Perfect = false
				misses += 1
				add(core, -share * config.MissPenalty)
				if misses >= config.MaxMisses then
					finish(core, "Broken")
				end
			end
		end,
		State = function()
			return { Hits = hits, Misses = misses, Perfects = perfects }
		end,
	}
end

local function brutamontes(config: any, context: Context): Rules
	local taps = math.max(1, context.Seconds * config.TapsPerSecondOfPull)
	local share = context.Power / taps
	local drain = config.DrainTapsPerSecond / taps
	local grace =
		math.max(config.MinGraceSeconds, context.GraceSeconds - config.GraceShorterPerJerk * context.Jerks)
	-- Marcas de progresso em que o alien dá um tranco.
	local markers: { number } = {}
	for index = 1, context.Jerks do
		local center = FIRST_MARKER + MARKER_SPAN * (index - 0.5) / context.Jerks
		markers[index] = center + (context.Random() - 0.5) * 0.4 * (MARKER_SPAN / context.Jerks)
	end
	local nextMarker = 1
	local jerking = false
	local jerkStart = 0
	local idle = 0
	local lastTap = -math.huge
	return {
		Setup = { Markers = markers },
		Step = function(core, dt, now)
			if jerking then
				if now >= jerkStart + context.JerkSeconds then
					jerking = false
					idle = 0
					core.Revision += 1
				end
				return
			end
			add(core, -drain * dt)
			idle += dt
			if idle >= context.IdleTimeoutSeconds then
				finish(core, "Escaped")
			end
		end,
		Input = function(core, code, now)
			if code ~= 1 or now - lastTap < config.MinTapInterval then
				return
			end
			lastTap = now
			if jerking then
				-- A tolerância cobre os toques que já estavam a caminho.
				if now - jerkStart > config.PerfectGraceSeconds then
					core.Perfect = false
				end
				if now - jerkStart > grace then
					finish(core, "Broken")
				end
				return
			end
			idle = 0
			local marker = markers[nextMarker]
			if marker and core.Progress + share >= marker then
				core.Progress = marker
				nextMarker += 1
				jerking = true
				jerkStart = now
				core.Revision += 1
			else
				add(core, share)
			end
		end,
		State = function()
			return { Jerking = jerking }
		end,
	}
end

local function teleportador(config: any, context: Context, startedAt: number, maxLag: number): Rules
	local rounds = config.BaseRounds + context.Jerks // config.JerksPerExtraRound
	local hops = config.BaseHops + context.Jerks // config.JerksPerExtraHop
	local hopSeconds =
		math.max(config.MinHopSeconds, config.HopSeconds - config.HopFasterPerJerk * context.Jerks)
	local spots = config.Spots
	local answerSeconds =
		math.max(config.MinAnswerSeconds, config.AnswerSeconds - config.AnswerShorterPerJerk * context.Jerks)

	local round = 0
	local lives = config.Lives
	local sequence: { number } = {}
	local showStart, showEnd, chooseEnd = 0, 0, 0

	local function newRound(now: number)
		round += 1
		sequence = {}
		local last = 0
		for index = 1, hops do
			local choices = if last == 0 then spots else spots - 1
			local pick = math.min(choices, 1 + math.floor(context.Random() * choices))
			-- Nunca repete o ponto anterior, para cada salto ser visível.
			if last ~= 0 and pick >= last then
				pick += 1
			end
			sequence[index] = pick
			last = pick
		end
		showStart = now + config.PauseSeconds
		showEnd = showStart + hops * hopSeconds
		chooseEnd = showEnd + answerSeconds
	end

	local function loseLife(core: Core, now: number, status: Status)
		lives -= 1
		core.Perfect = false
		core.Revision += 1
		if lives <= 0 then
			finish(core, status)
		else
			newRound(now)
		end
	end

	newRound(startedAt)

	return {
		Setup = { Spots = spots, Rounds = rounds },
		Step = function(core, _, now)
			if now > chooseEnd + maxLag then
				loseLife(core, now, "Escaped")
			end
		end,
		Input = function(core, code, now, lag)
			local chosenAt = now - lag
			if code < 1 or code > spots or chosenAt < showEnd - 0.15 or chosenAt > chooseEnd then
				return
			end
			if code == sequence[#sequence] then
				core.Revision += 1
				add(core, context.Power / rounds)
				if core.Status == "Pulling" then
					newRound(now)
				end
			else
				loseLife(core, now, "Broken")
			end
		end,
		State = function()
			return {
				Round = round,
				Lives = lives,
				Sequence = sequence,
				ShowStart = showStart,
				HopSeconds = hopSeconds,
				ShowEnd = showEnd,
				ChooseEnd = chooseEnd,
			}
		end,
	}
end

-- Centro da faixa do Equilíbrio no instante dado (usado também pelo desenho no cliente).
function Minigames.BandCenter(setup: { [string]: any }, now: number): number
	local elapsed = math.max(0, now - setup.StartedAt)
	local center = 0.5
		+ setup.Amplitude * math.sin(2 * math.pi * elapsed / setup.Period)
		+ setup.Wobble * math.sin(2 * math.pi * elapsed / setup.WobblePeriod)
	return math.clamp(center, setup.HalfWidth, 1 - setup.HalfWidth)
end

-- Altura do alien (0 no chão, 1 no alto) no Tempo certo.
function Minigames.HopHeight(setup: { [string]: any }, now: number): number
	local previous = setup.StartedAt
	for _, landing in setup.Landings do
		if now < landing then
			local phase = math.clamp((now - previous) / (landing - previous), 0, 1)
			return math.sin(math.pi * phase)
		end
		previous = landing
	end
	return 0
end

local function flutuante(config: any, context: Context, startedAt: number): Rules
	local setup = {
		StartedAt = startedAt,
		Period = math.max(
			config.MinBandPeriodSeconds,
			config.BandPeriodSeconds - config.BandFasterPerJerk * context.Jerks
		),
		Amplitude = config.BandAmplitude * (if context.Random() < 0.5 then -1 else 1),
		HalfWidth = math.max(
			config.MinBandHalfWidth,
			config.BandHalfWidth - config.BandNarrowerPerJerk * context.Jerks
		),
		Wobble = math.min(config.MaxWobble, config.WobblePerJerk * context.Jerks),
		WobblePeriod = config.WobblePeriodSeconds,
		RiseSpeed = config.RiseSpeed,
		FallSpeed = config.FallSpeed,
		AlienLift = config.AlienLift,
	}
	local marker = 0.5
	local holding = false
	local outside, totalOutside = 0, 0
	return {
		Setup = setup,
		Step = function(core, dt, now)
			local speed = if holding then config.RiseSpeed else -config.FallSpeed
			marker = math.clamp(marker + speed * dt, 0, 1)
			local rate = dt * context.Power / context.Seconds
			if math.abs(marker - Minigames.BandCenter(setup, now)) <= setup.HalfWidth + config.Margin then
				outside = 0
				add(core, rate)
			else
				add(core, -rate * config.DrainFactor)
				outside += dt
				totalOutside += dt
				if totalOutside > config.PerfectOutsideSeconds then
					core.Perfect = false
				end
				if outside >= config.OutsideTimeoutSeconds then
					finish(core, "Escaped")
				end
			end
		end,
		Input = function(core, code)
			holding = code ~= 0
			core.Revision += 1
		end,
		State = function()
			return { Marker = marker, Holding = holding }
		end,
	}
end

-- config: Config/Minigames. behavior: comportamento de fuga da espécie.
function Minigames.new(config: any, behavior: string, context: Context, startedAt: number): Game
	local maxLag = config.MaxLagSeconds
	local rules: Rules
	if behavior == "Dorminhoco" then
		rules = dorminhoco(config.Dorminhoco, context)
	elseif behavior == "Corredor" then
		rules = corredor(config.Corredor, context, startedAt)
	elseif behavior == "Saltador" then
		rules = saltador(config.Saltador, context, startedAt, maxLag)
	elseif behavior == "Brutamontes" then
		rules = brutamontes(config.Brutamontes, context)
	elseif behavior == "Teleportador" then
		rules = teleportador(config.Teleportador, context, startedAt, maxLag)
	elseif behavior == "Flutuante" then
		rules = flutuante(config.Flutuante, context, startedAt)
	else
		error(`comportamento sem minigame: {behavior}`)
	end

	rules.Setup.StartedAt = startedAt
	-- Segurar um comando já durante o preparo vale; toques e escolhas antes da hora, não.
	local holds = behavior == "Dorminhoco" or behavior == "Corredor" or behavior == "Flutuante"

	local core: Core =
		{ Progress = 0, Status = "Pulling", Revision = 0, Perfect = true, Safe = context.Safe == true }
	local clock = startedAt
	local deadline = if context.Safe then math.huge else startedAt + context.MaxSeconds

	local self = {}
	self.Setup = rules.Setup

	function self.Update(_: Game, now: number): Status
		while core.Status == "Pulling" and clock < now do
			local dt = math.min(STEP, now - clock, deadline - clock)
			clock += dt
			rules.Step(core, dt, clock)
			if clock >= deadline - 1e-9 then
				finish(core, "Escaped")
			end
		end
		return core.Status
	end

	function self.Input(selfRef: Game, code: number, now: number, lag: number?)
		selfRef:Update(now)
		local late = math.clamp(lag or 0, 0, maxLag)
		if core.Status == "Pulling" and (holds or now - late >= startedAt) then
			rules.Input(core, code, now, late)
		end
	end

	function self.GetProgress(_: Game): number
		return core.Progress
	end

	function self.GetStatus(_: Game): Status
		return core.Status
	end

	function self.IsPerfect(_: Game): boolean
		return core.Perfect
	end

	function self.GetState(_: Game): { [string]: any }
		return rules.State()
	end

	function self.GetRevision(_: Game): number
		return core.Revision
	end

	return self :: Game
end

return Minigames

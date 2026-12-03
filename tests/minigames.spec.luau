-- Minigames de captura: cada um é vencível em todas as raridades e perde quando mal jogado.

local Check = require("./lib/Check")
local Config = require("../src/shared/Config/Minigames")
local Harpoon = require("../src/shared/Config/Harpoon")
local Minigames = require("../src/shared/Logic/Minigames")
local Rarities = require("../src/shared/Config/Rarities")
local Species = require("../src/shared/Config/Species")

local FRAME = 0.05

local function make(behavior: string, rarity: string, power: number?, random: number?)
	local tier = Harpoon.Pull[rarity]
	local state = 0
	return Minigames.new(Config, behavior, {
		Seconds = tier.Seconds,
		Jerks = tier.Jerks,
		Power = power or 1,
		JerkSeconds = Harpoon.JerkSeconds,
		GraceSeconds = Harpoon.GraceSeconds,
		IdleTimeoutSeconds = Harpoon.IdleTimeoutSeconds,
		MaxSeconds = Harpoon.MaxPullSeconds,
		Random = function()
			if random then
				return random
			end
			-- Sequência determinística e variada.
			state = (state + 0.381966) % 1
			return state
		end,
	}, 100)
end

-- Joga até acabar, chamando player a cada quadro. Devolve o resultado e quando acabou.
local function play(game, player: ((game: any, now: number) -> ())?): (string, number)
	local now = 100
	while now < 100 + Harpoon.MaxPullSeconds + 5 do
		now += FRAME
		if game:Update(now) ~= "Pulling" then
			break
		end
		if player then
			player(game, now)
		end
	end
	return game:GetStatus(), now - 100
end

-- Jogadores que sabem jogar cada minigame.
local function good(behavior: string)
	local memory = { holding = false, last = 0, tapped = 0, round = 0 }
	local function hold(game, now, value: boolean)
		if memory.holding ~= value then
			memory.holding = value
			game:Input(if value then 1 else 0, now)
		end
	end
	if behavior == "Dorminhoco" then
		return function(game, now)
			local noise = game:GetState().Noise
			if noise > 0.8 then
				hold(game, now, false)
			elseif noise < 0.2 then
				hold(game, now, true)
			end
		end
	elseif behavior == "Corredor" then
		return function(game, now)
			local state = game:GetState()
			local wanted = -state.Side
			if state.Pull ~= wanted then
				game:Input(if wanted < 0 then 2 else 3, now)
			end
		end
	elseif behavior == "Saltador" then
		return function(game, now)
			local landings = game.Setup.Landings
			local nextIndex = memory.tapped + 1
			-- Toca no pulo e chega ao servidor 0,1 s depois.
			if landings[nextIndex] and now >= landings[nextIndex] + 0.1 then
				game:Input(1, now, 0.1)
				memory.tapped = nextIndex
			end
		end
	elseif behavior == "Brutamontes" then
		return function(game, now)
			if not game:GetState().Jerking and now - memory.last >= 0.2 then
				memory.last = now
				game:Input(1, now)
			end
		end
	elseif behavior == "Teleportador" then
		return function(game, now)
			local state = game:GetState()
			if now >= state.ShowEnd + 0.4 and memory.round ~= state.Round then
				memory.round = state.Round
				game:Input(state.Sequence[#state.Sequence], now)
			end
		end
	else
		return function(game, now)
			local state = game:GetState()
			hold(game, now, state.Marker < Minigames.BandCenter(game.Setup, now))
		end
	end
end

return function()
	local behaviors = {}
	for _, species in Species.List do
		behaviors[species.Behavior] = true
	end

	for behavior in behaviors do
		for _, rarity in Rarities.List do
			local result, seconds = play(make(behavior, rarity.Id), good(behavior))
			Check.that(
				result == "Captured",
				`{behavior} {rarity.Id}: dá para vencer ({result} em {seconds} s)`
			)
		end
		local result = play(make(behavior, "Rare"))
		Check.that(result == "Escaped", `{behavior}: sem fazer nada o alien escapa ({result})`)
	end

	-- Arpão mais forte captura mais depressa.
	local _, weak = play(make("Corredor", "Epic", 1), good("Corredor"))
	local _, strong = play(make("Corredor", "Epic", 1.5), good("Corredor"))
	Check.that(strong < weak, "força do arpão encurta o puxão")

	-- Não acorde: segurar direto acorda o alien em qualquer raridade.
	for _, rarity in Rarities.List do
		local game = make("Dorminhoco", rarity.Id)
		game:Input(1, 100)
		Check.that(play(game) == "Escaped", `Dorminhoco {rarity.Id}: segurar direto acorda`)
	end

	-- Cabo de guerra: puxar para o mesmo lado não captura; logo após a virada nada volta.
	local game = make("Corredor", "Rare")
	local result = play(game, function(current, now)
		local state = current:GetState()
		if state.Pull ~= state.Side then
			current:Input(if state.Side < 0 then 2 else 3, now)
		end
	end)
	Check.that(result == "Escaped", "Corredor: puxar para o mesmo lado perde")

	game = make("Corredor", "Rare", 1, 0.5)
	local side = game:GetState().Side
	game:Input(if side < 0 then 3 else 2, 100)
	local revision = game:GetRevision()
	local switched = 100
	while game:GetState().Side == side and switched < 104 do
		switched += FRAME
		game:Update(switched)
	end
	Check.that(game:GetState().Side == -side and game:GetRevision() > revision, "Corredor: o alien vira")
	local before = game:GetProgress()
	game:Update(switched + Config.Corredor.GraceSeconds - 0.1)
	Check.that(game:GetProgress() >= before, "Corredor: tempo para reagir depois da virada")
	game:Update(switched + Config.Corredor.GraceSeconds + 0.4)
	Check.that(game:GetProgress() < before, "Corredor: lado errado faz a barra voltar")

	-- Tempo certo: tocar fora de hora arrebenta o cabo.
	game = make("Saltador", "Rare", 1, 0.5)
	local landings = game.Setup.Landings
	local middle = (landings[1] + landings[2]) / 2
	for index = 1, Config.Saltador.MaxMisses do
		game:Input(1, middle + index * 0.01)
	end
	Check.that(game:GetStatus() == "Broken", "Saltador: muitos toques errados arrebentam")

	game = make("Saltador", "Rare", 1, 0.5)
	landings = game.Setup.Landings
	game:Input(1, landings[1] + 0.35, 5)
	Check.that(game:GetState().Hits == 1, "Saltador: compensação de latência tem teto")
	game:Input(1, landings[1] + 0.4, 0.25)
	Check.that(game:GetState().Misses == 1, "Saltador: cada pulo vale um acerto só")
	Check.near(Minigames.HopHeight(game.Setup, landings[1]), 0, "Saltador: no chão no instante do pulo")
	Check.that(
		Minigames.HopHeight(game.Setup, (landings[1] + landings[2]) / 2) > 0.99,
		"Saltador: no alto entre dois pulos"
	)

	-- Queda de braço: tocar no tranco arrebenta; autoclique é ignorado.
	game = make("Brutamontes", "Rare", 1, 0.5)
	result = play(game, function(current, now)
		current:Input(1, now)
		current:Input(1, now + 0.01)
	end)
	Check.that(result == "Broken", "Brutamontes: não parar no tranco arrebenta")

	game = make("Brutamontes", "Rare", 1, 0.5)
	game:Input(1, 100.5)
	local one = game:GetProgress()
	game:Input(1, 100.52)
	Check.that(game:GetProgress() <= one, "Brutamontes: toque rápido demais não conta")

	-- Cadê ele?: errar gasta vidas; responder durante a sequência não vale.
	game = make("Teleportador", "Epic")
	local state = game:GetState()
	game:Input(state.Sequence[#state.Sequence], state.ShowStart + 0.1)
	Check.that(
		game:GetProgress() == 0 and game:GetState().Lives == 2,
		"Teleportador: cedo demais é ignorado"
	)
	local distinct = true
	for index = 2, #state.Sequence do
		distinct = distinct and state.Sequence[index] ~= state.Sequence[index - 1]
	end
	Check.that(distinct, "Teleportador: cada salto muda de ponto")
	for _ = 1, 2 do
		state = game:GetState()
		local wrong = state.Sequence[#state.Sequence] % 3 + 1
		game:Input(wrong, state.ShowEnd + 0.5)
	end
	Check.that(game:GetStatus() == "Broken", "Teleportador: dois erros perdem")

	-- Equilíbrio: sem controle o marcador não captura.
	game = make("Flutuante", "Rare")
	game:Input(1, 100)
	Check.that(play(game) == "Escaped", "Flutuante: só segurar não captura")

	-- Jogar sem errar dá captura perfeita em todas as raridades.
	for behavior in behaviors do
		for _, rarity in { "Common", "Rare", "Epic" } do
			local current = make(behavior, rarity)
			play(current, good(behavior))
			Check.that(current:IsPerfect(), `{behavior} {rarity}: jogada limpa é perfeita`)
		end
	end

	-- Um erro tira o "perfeito" sem impedir a captura.
	game = make("Teleportador", "Rare")
	state = game:GetState()
	game:Input(state.Sequence[#state.Sequence] % 3 + 1, state.ShowEnd + 0.5)
	local sloppy = good("Teleportador")
	local now = state.ShowEnd + 0.5
	while game:GetStatus() == "Pulling" and now < 140 do
		now += FRAME
		game:Update(now)
		sloppy(game, now)
	end
	Check.that(game:GetStatus() == "Captured" and not game:IsPerfect(), "captura com erro não é perfeita")

	-- Tempo certo: toque em cima da hora vale mais que um toque na beirada da janela.
	local sharp = make("Saltador", "Rare", 1, 0.5)
	sharp:Input(1, sharp.Setup.Landings[1])
	local loose = make("Saltador", "Rare", 1, 0.5)
	loose:Input(1, loose.Setup.Landings[1] + Config.Saltador.WindowSeconds * 0.9)
	Check.that(sharp:GetState().Perfects == 1 and loose:GetState().Perfects == 0, "Saltador: toque perfeito")
	Check.that(sharp:GetProgress() > loose:GetProgress(), "Saltador: o perfeito enche mais")

	-- Preparo: toques antes da hora não contam; segurar um lado já vale quando começar.
	game = make("Brutamontes", "Rare", 1, 0.5)
	game:Input(1, 99.5)
	Check.that(game:GetProgress() == 0, "toque durante o preparo é ignorado")
	game = make("Saltador", "Rare", 1, 0.5)
	game:Input(1, 99)
	Check.that(game:GetState().Misses == 0, "toque durante o preparo não é erro")
	game = make("Corredor", "Rare", 1, 0.5)
	game:Input(if game:GetState().Side < 0 then 3 else 2, 99.2)
	game:Update(100.5)
	Check.that(game:GetProgress() > 0, "puxar desde o preparo vale")

	-- Raros dão bem mais trabalho; a faixa do Equilíbrio nunca sai do medidor.
	Check.that(Harpoon.Pull.Rare.Seconds >= 2 * Harpoon.Pull.Uncommon.Seconds, "salto no Rare")
	for _, rarity in Rarities.List do
		local current = make("Flutuante", rarity.Id)
		local inside = true
		for step = 0, 400 do
			local center = Minigames.BandCenter(current.Setup, 100 + step * 0.05)
			inside = inside
				and center - current.Setup.HalfWidth >= -1e-9
				and center + current.Setup.HalfWidth <= 1 + 1e-9
		end
		Check.that(inside, `Flutuante {rarity.Id}: faixa dentro do medidor`)

		local fastest = 0
		for step = 1, 2000 do
			local from = Minigames.BandCenter(current.Setup, 100 + (step - 1) * 0.01)
			local to = Minigames.BandCenter(current.Setup, 100 + step * 0.01)
			fastest = math.max(fastest, math.abs(to - from) / 0.01)
		end
		local slowest = math.min(Config.Flutuante.RiseSpeed, Config.Flutuante.FallSpeed)
		Check.that(fastest < slowest, `Flutuante {rarity.Id}: o marcador alcança a faixa`)
	end

	-- Estado final não muda.
	game = make("Dorminhoco", "Common")
	play(game, good("Dorminhoco"))
	game:Input(0, 200)
	Check.that(game:GetStatus() == "Captured", "capturado continua capturado")
end

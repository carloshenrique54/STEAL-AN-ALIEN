-- Correr, fôlego e velocidade.

local Check = require("./lib/Check")
local Config = require("../src/shared/Config/Movement")
local Movement = require("../src/shared/Logic/Movement")

local FREE = { Carrying = false, Pulling = false, Stunned = false }

local function advance(stamina, wants, moving, flags, seconds)
	local running = false
	for _ = 1, math.floor(seconds * 10 + 0.5) do
		stamina, running = Movement.Step(Config, stamina, wants, moving, flags, 0.1)
	end
	return stamina, running
end

return function()
	Check.that(Config.RunSpeed > Config.WalkSpeed, "correr é mais rápido que andar")

	local stamina, running = advance(Movement.Full(Config), true, true, FREE, 1)
	Check.that(running, "corre com fôlego")
	Check.that(stamina.Seconds < Config.StaminaSeconds, "correr gasta fôlego")

	local still = advance(Movement.Full(Config), true, false, FREE, 1)
	Check.that(still.Seconds == Config.StaminaSeconds, "parado não gasta")

	stamina, running = advance(Movement.Full(Config), true, true, FREE, Config.StaminaSeconds + 0.2)
	Check.that(not running and stamina.Exhausted, "sem fôlego para de correr")

	stamina, running = advance({ Seconds = 0, Exhausted = true }, true, true, FREE, 0.5)
	Check.that(not running, "zerado, espera recuperar um pouco")
	stamina, running = advance(stamina, true, true, FREE, Config.RecoverSeconds * Config.RestartFraction)
	Check.that(running, "depois de recuperar, volta a correr")

	stamina = advance({ Seconds = 0, Exhausted = true }, false, true, FREE, Config.RecoverSeconds + 0.2)
	Check.that(stamina.Seconds == Config.StaminaSeconds, "o fôlego volta no tempo certo")

	for _, name in { "Carrying", "Pulling", "Stunned" } do
		local flags = table.clone(FREE)
		flags[name] = true
		local _, blocked = advance(Movement.Full(Config), true, true, flags, 0.5)
		Check.that(not blocked, `{name} não corre`)
		Check.that(
			Movement.Speed(Config, flags, true, 11) < Config.RunSpeed,
			`{name} sem velocidade de corrida`
		)
	end
	Check.that(Movement.Speed(Config, FREE, true, 11) == Config.RunSpeed, "correndo")
	Check.that(Movement.Speed(Config, FREE, false, 11) == Config.WalkSpeed, "andando")
	Check.that(
		Movement.Speed(Config, { Carrying = true, Pulling = false, Stunned = false }, false, 11) == 11,
		"carregando"
	)
	Check.that(
		Movement.Speed(Config, { Carrying = true, Pulling = false, Stunned = true }, false, 11) == 0,
		"atordoado"
	)
end

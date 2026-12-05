-- Parado, andar e correr do caçador.

local Check = require("./lib/Check")
local Config = require("../src/shared/Config/HunterMoves")
local Movement = require("../src/shared/Config/Movement")
local HunterMoves = require("../src/shared/Logic/HunterMoves")

local function close(a, b)
	for name, angles in a.Joints do
		for index = 1, 3 do
			if math.abs(angles[index] - b.Joints[name][index]) > 0.01 then
				return false
			end
		end
	end
	return math.abs(a.Lift - b.Lift) < 0.001
end

local function count(pose)
	local total = 0
	for _ in pose.Joints do
		total += 1
	end
	return total
end

return function()
	for _, armed in { true, false } do
		for name, pose in
			{
				parado = HunterMoves.Idle(1.3, armed),
				andar = HunterMoves.Walk(0.3, armed),
				correr = HunterMoves.Run(0.3, armed),
			}
		do
			Check.that(count(pose) == 15, `{name}: as 15 juntas do R15`)
		end
		Check.that(close(HunterMoves.Walk(0, armed), HunterMoves.Walk(1, armed)), "andar fecha o ciclo")
		Check.that(close(HunterMoves.Run(0, armed), HunterMoves.Run(1, armed)), "correr fecha o ciclo")
	end

	local walk, run = HunterMoves.Weights(Config, 0)
	Check.that(walk == 0 and run == 0, "parado")
	walk, run = HunterMoves.Weights(Config, Movement.WalkSpeed)
	Check.that(walk == 1 and run == 0, "andando na velocidade normal")
	walk, run = HunterMoves.Weights(Config, Movement.RunSpeed)
	Check.that(walk == 1 and run == 1, "correndo na velocidade de corrida")

	local speed = Movement.WalkSpeed
	local phase = HunterMoves.Advance(Config, 0, speed, Config.WalkStride / speed / 2)
	Check.that(math.abs(phase - 0.5) < 0.001, "meio passo largo anda meio ciclo")
	Check.that(HunterMoves.Advance(Config, 0.3, 0, 1) == 0.3, "parado não gira o ciclo")

	Check.that(close(HunterMoves.Sample(Config, 0, 0.2, 2, true), HunterMoves.Idle(2, true)), "parado puro")
	Check.that(
		close(HunterMoves.Sample(Config, Movement.RunSpeed, 0.2, 2, true), HunterMoves.Run(0.2, true)),
		"corrida pura"
	)

	Check.that(HunterMoves.Stepped(0.2, 0.3), "o pé direito encosta")
	Check.that(HunterMoves.Stepped(0.7, 0.8), "o pé esquerdo encosta")
	Check.that(not HunterMoves.Stepped(0.3, 0.7), "no meio do passo não há pegada")
	Check.that(not HunterMoves.Stepped(0.95, 0.05), "a volta do ciclo não é pegada")

	-- Parado, as pernas ficam a prumo.
	local idle = HunterMoves.Idle(0, true)
	for _, side in { "Right", "Left" } do
		Check.that(math.abs(idle.Joints[side .. "UpperLeg"][1]) <= 4, "coxa a prumo")
		Check.that(math.abs(idle.Joints[side .. "LowerLeg"][1]) <= 6, "joelho quase reto")
	end

	local base = HunterMoves.Idle(1, true)
	for _, act in { "Shot", "Pull", "Captured", "Perfect", "Escaped" } do
		local pose = HunterMoves.Act(Config, base, act, 0.2, 0, false)
		Check.that(count(pose) == 15, `{act}: as 15 juntas`)
		Check.that(not close(pose, base), `{act}: muda a pose`)
		local offset = HunterMoves.Offset(pose)
		Check.that(offset > -1.2 and offset < 1.5, `{act}: quadril no lugar`)
	end
	Check.that(close(base, HunterMoves.Idle(1, true)), "o momento não estraga a pose de baixo")
	for act, seconds in Config.Acts do
		Check.that(HunterMoves.Act(Config, base, act, seconds + 0.1, 0, false) == base, `{act} acaba`)
	end
	Check.that(HunterMoves.Act(Config, base, "Pull", 30, 0, false) ~= base, "o puxão continua")
	Check.that(
		not close(
			HunterMoves.Act(Config, base, "Pull", 3.01, 0, true),
			HunterMoves.Act(Config, base, "Pull", 3.01, 0, false)
		),
		"o tranco treme"
	)
	local walking = HunterMoves.Walk(0.2, true)
	local pulled = HunterMoves.Act(Config, walking, "Pull", 2, 1, false)
	Check.that(
		math.abs(pulled.Joints.RightUpperLeg[1] - walking.Joints.RightUpperLeg[1]) < 0.001,
		"andando no puxão, as pernas seguem o passo"
	)

	-- O quadril nunca sobe nem desce a ponto de arrancar o corpo do lugar.
	for step = 0, 40 do
		local phaseNow = step / 40
		for _, pose in
			{
				HunterMoves.Walk(phaseNow, true),
				HunterMoves.Run(phaseNow, true),
				HunterMoves.Idle(step / 4, true),
			}
		do
			local offset = HunterMoves.Offset(pose)
			Check.that(offset > -1.2 and offset < 1.2, "ajuste do quadril pequeno")
		end
	end
	Check.that(math.abs(HunterMoves.Offset({ Joints = {}, Lift = 0 })) < 0.001, "em repouso não ajusta")
end

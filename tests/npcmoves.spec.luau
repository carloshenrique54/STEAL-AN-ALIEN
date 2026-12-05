-- Gestos dos mercadores e dos soldados.

local Check = require("./lib/Check")
local Config = require("../src/shared/Config/NpcMoves")
local Merchants = require("../src/shared/Config/Merchants")
local NpcMoves = require("../src/shared/Logic/NpcMoves")
local ShopRoutines = require("../src/shared/Config/ShopRoutines")

local function close(a, b)
	return math.abs(a - b) < 0.001
end

return function()
	for id in Merchants.ById do
		local voice = Config.Voices[id]
		Check.that(voice ~= nil and #voice.Phrases > 0, `{id} tem falas`)
		local idle = NpcMoves.Merchant(id, nil, 1.3, nil, Config.FadeSeconds)
		Check.that(idle.Joints.RightUpperArm ~= nil, `{id} tem um parado próprio`)
		for _, name in { "Greet", "Deal" } do
			local duration = if name == "Greet" then Config.GreetSeconds else Config.DealSeconds
			local start =
				NpcMoves.Merchant(id, nil, 1.3, { Name = name, Elapsed = 0, Duration = duration }, 0.25)
			Check.that(
				close(start.Joints.RightUpperArm[1], idle.Joints.RightUpperArm[1]),
				`{id} {name} começa no parado`
			)
			local middle = NpcMoves.Merchant(
				id,
				nil,
				1.3,
				{ Name = name, Elapsed = duration / 2, Duration = duration },
				0.25
			)
			Check.that(middle.Joints.Head ~= nil, `{id} {name} tem pose`)
		end
	end

	for id, routine in ShopRoutines.Routines do
		for _, stop in routine.Stops do
			if stop.Activity ~= "Serve" then
				Check.that(NpcMoves.Activities[stop.Activity] ~= nil, `{id}: gesto {stop.Activity} existe`)
				local pose = NpcMoves.Merchant(id, stop.Activity, 1.3, nil, 0.25)
				Check.that(pose.Joints.RightUpperArm ~= nil, `{stop.Activity} mexe os braços`)
			end
		end
	end
	-- Nenhum gesto dá salto de um quadro para o outro.
	local function worst(sample): (number, string)
		local biggest, where = 0, ""
		local before = sample(0)
		for index = 1, 60 * 20 do
			local now = sample(index / 60)
			for name, angles in now.Joints do
				for axis = 1, 3 do
					local change = math.abs(angles[axis] - before.Joints[name][axis])
					if change > biggest then
						biggest, where = change, name
					end
				end
			end
			before = now
		end
		return biggest, where
	end
	for id, routine in ShopRoutines.Routines do
		for _, stop in routine.Stops do
			local change, where = worst(function(time)
				return NpcMoves.Merchant(id, stop.Activity, time, nil, 0.25)
			end)
			Check.that(change < 13, `{id} {stop.Activity} é contínuo ({where} {change})`)
		end
	end

	local strikes = 0
	for index = 1, 270 do
		if NpcMoves.Struck((index - 1) / 30, index / 30) then
			strikes += 1
		end
	end
	Check.that(strikes == 10, `uma batida por ciclo do martelo ({strikes})`)

	Check.that(NpcMoves.Envelope(1, 2, 0.25) == 1, "no meio o gesto vale inteiro")
	Check.that(NpcMoves.Envelope(2, 2, 0.25) == 0, "gesto acabado não aparece")

	local torso, head = NpcMoves.Turn(0, -10, 28, 45)
	Check.that(torso == 0 and head == 0, "quem está na frente não faz virar")
	torso, head = NpcMoves.Turn(-10, 0, 28, 45)
	Check.that(torso > 0 and head > 0, "quem está à esquerda faz virar para a esquerda")
	torso, head = NpcMoves.Turn(1, 10, 28, 45)
	Check.that(torso == -28 and head == -45, "atrás, vira só até o limite")

	Check.that(NpcMoves.Crouch(0).RightLowerLeg[1] == 0, "sem agachar, nada muda")
	Check.that(NpcMoves.Crouch(1).RightLowerLeg[1] < 0, "agachado, o joelho dobra")
	Check.that(NpcMoves.Recoil(0.054, 0.3) > 0.9, "o coice é um tranco")
	Check.that(NpcMoves.Recoil(0.3, 0.3) == 0, "e acaba")
	Check.that(NpcMoves.Aim(100, 1, 40) == 40, "a mira tem limite")
	Check.that(NpcMoves.Aim(0, 10, 40) == 0, "alvo na altura: mira reta")
end

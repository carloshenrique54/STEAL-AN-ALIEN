-- Mira assistida e dificuldade do puxão por raridade.

local Check = require("./lib/Check")
local Aim = require("../src/shared/Logic/Aim")
local Harpoon = require("../src/shared/Config/Harpoon")
local Rarities = require("../src/shared/Config/Rarities")

return function()
	-- Toda raridade tem configuração de puxão; mais rara = mais difícil.
	local previousSeconds, previousJerks = 0, -1
	for _, rarity in Rarities.List do
		local entry = Harpoon.Pull[rarity.Id]
		Check.that(entry ~= nil, `{rarity.Id} tem puxão`)
		if entry then
			Check.that(
				entry.Seconds > previousSeconds and entry.Jerks >= previousJerks,
				`{rarity.Id} mais difícil que a anterior`
			)
			previousSeconds, previousJerks = entry.Seconds, entry.Jerks
		end
	end
	Check.that(
		Harpoon.Pull.Common.Jerks == 0 and Harpoon.Pull.Common.Seconds == 1.5,
		"Common: 1,5 s e sem trancos"
	)

	-- Mira assistida.
	local origin = { X = 0, Y = 0, Z = 0 }
	local forward = { X = 0, Y = 0, Z = 5 }
	local cone = math.rad(Harpoon.ConeHalfAngleDegrees)
	local near = { Id = 1, X = 0, Y = 0, Z = 10 }
	local far = { Id = 2, X = 0, Y = 0, Z = 30 }
	local side = { Id = 3, X = 30, Y = 0, Z = 10 }
	local tooFar = { Id = 4, X = 0, Y = 0, Z = 50 }
	local behind = { Id = 5, X = 0, Y = 0, Z = -5 }

	Check.that(
		Aim.PickTarget(origin, forward, { far, near, side, tooFar, behind }, 40, cone) == 1,
		"pega o mais próximo no cone"
	)
	Check.that(
		Aim.PickTarget(origin, forward, { far, side, tooFar, behind }, 40, cone) == 2,
		"sem o próximo, pega o seguinte"
	)
	Check.that(
		Aim.PickTarget(origin, forward, { side, tooFar, behind }, 40, cone) == nil,
		"fora do cone ou do alcance: nada"
	)
	Check.that(
		Aim.PickTarget(origin, { X = 0, Y = 0, Z = 0 }, { near }, 40, cone) == nil,
		"direção zero não mira"
	)
	Check.that(Aim.PickTarget(origin, forward, {}, 40, cone) == nil, "sem candidatos")
	local slight = { Id = 6, X = 5, Y = 0, Z = 10 } -- ~26° do eixo: dentro de 35°
	Check.that(Aim.PickTarget(origin, forward, { slight }, 40, cone) == 6, "dentro do cone por pouco")
end

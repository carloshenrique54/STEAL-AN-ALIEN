-- Efeitos de ação: voo do disparo, arco dos pedaços e ganho grande.

local Check = require("./lib/Check")
local Config = require("../src/shared/Config/ActionFx")
local ActionFx = require("../src/shared/Logic/ActionFx")
local CableShape = require("../src/shared/Logic/CableShape")

return function()
	local shot = Config.Shot
	Check.that(ActionFx.FlightSeconds(shot, 0) == shot.MinSeconds, "tiro colado ainda se vê")
	Check.that(ActionFx.FlightSeconds(shot, 10000) == shot.MaxSeconds, "tiro longo não demora")
	Check.that(ActionFx.FlightSeconds(shot, 30) < ActionFx.FlightSeconds(shot, 60), "mais longe, mais tempo")

	local x, y, z = ActionFx.Arc(2, 10, -4, 20, 0)
	Check.that(x == 0 and y == 0 and z == 0, "o pedaço sai do ponto")
	x, y, z = ActionFx.Arc(2, 10, -4, 20, 1)
	Check.that(x == 2 and y == 0 and z == -4, "o pedaço sobe e volta à altura de onde saiu")

	Check.that(CableShape.Travel(1, 4, 0, 1) == 0.25, "as peças começam espaçadas")
	Check.that(CableShape.Travel(4, 4, 0.5, 1) == 0.5, "quem passa do fim volta ao começo")
	Check.that(CableShape.Swirl(0, 3, 0, 2, 0) == 0, "o primeiro braço começa em zero")

	local gain = Config.Gain
	Check.that(not ActionFx.IsBigGain(gain, gain.BigMinimum - 1, 0), "ganho miúdo")
	Check.that(ActionFx.IsBigGain(gain, gain.BigMinimum, 0), "ganho grande sem produção")
	Check.that(not ActionFx.IsBigGain(gain, 500, 100), "com muita produção, 500 é pouco")
	Check.that(ActionFx.IsBigGain(gain, 100 * gain.BigSeconds, 100), "minutos de produção é grande")
end

-- Configurações: volume em passos e valores iniciais.

local Check = require("./lib/Check")
local Config = require("../src/shared/Config/Settings")
local Settings = require("../src/shared/Logic/Settings")

return function()
	local step = Config.VolumeStep
	Check.that(100 % step == 0, "o passo divide 100")
	Check.that(Config.Defaults.Volume == 100, "começa no volume cheio")
	Check.that(Config.Defaults.DetectorSound == true, "o bipe começa ligado")
	Check.that(
		Config.Defaults.Sound and Config.Defaults.CaptureSound and Config.Defaults.EffectSounds,
		"os sons começam ligados"
	)
	Check.that(
		Settings.Volume(Config.Defaults.Volume, step) == Config.Defaults.Volume,
		"o inicial é válido"
	)

	Check.that(Settings.Volume(75, step) == 75, "valor no passo não muda")
	Check.that(Settings.Volume(60, step) == 50, "arredonda para o passo mais perto")
	Check.that(Settings.Volume(65, step) == 75, "arredonda para cima")
	Check.that(Settings.Volume(-25, step) == 0, "não passa de mudo")
	Check.that(Settings.Volume(125, step) == 100, "não passa do máximo")
end

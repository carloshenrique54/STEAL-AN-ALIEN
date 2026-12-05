-- Menu e abertura: quadros da cutscene, botão PULAR e proteção de quem está no menu.

local Check = require("./lib/Check")
local Config = require("../src/shared/Config/Intro")
local Intro = require("../src/shared/Logic/Intro")

return function()
	-- Config conforme o roteiro (docs/HISTORIA.md).
	Check.that(Intro.Duration(Config.Shots) == 35, "a abertura dura 35 s")
	Check.that(Config.SkipAfterSeconds == 2, "dá para pular a partir de 2 s")
	Check.that(Config.MenuProtectionSeconds == 60, "o menu protege por até 60 s")
	local seen: { [string]: boolean } = {}
	for _, shot in Config.Shots do
		Check.that(not seen[shot.Id], `quadro {shot.Id} aparece uma vez`)
		seen[shot.Id] = true
		Check.that(shot.Speaker == nil or shot.Caption ~= nil, `quem fala em {shot.Id} diz algo`)
	end

	local index, inside = Intro.At(Config.Shots, 0)
	Check.that(index == 1 and inside == 0, "começa no primeiro quadro")
	index, inside = Intro.At(Config.Shots, 5)
	Check.that(index == 2 and inside == 0, "aos 5 s vem o segundo")
	index, inside = Intro.At(Config.Shots, 34.5)
	Check.that(index == 6 and inside == 5.5, "o último vai até o fim")
	index = Intro.At(Config.Shots, 35)
	Check.that(index == nil, "depois do fim não há quadro")
	index, inside = Intro.At(Config.Shots, -1)
	Check.that(index == 1 and inside == 0, "relógio adiantado não quebra")

	Check.that(not Intro.CanSkip(1.9, 2), "cedo demais para pular")
	Check.that(Intro.CanSkip(2, 2), "aos 2 s já pula")

	Check.that(Intro.Protection(100, 100, false, 60) == 60, "protegido ao entrar")
	Check.that(Intro.Protection(100, 130, false, 60) == 30, "vai acabando")
	Check.that(Intro.Protection(100, 200, false, 60) == 0, "acaba sozinha")
	Check.that(Intro.Protection(100, 110, true, 60) == 0, "saiu do menu: acabou")
	Check.that(Intro.Protection(100, 90, false, 60) == 60, "nunca passa do limite")
end

--- Relógio do laboratório.

local Check = require("./lib/Check")
local WatchLayout = require("../src/shared/Logic/WatchLayout")

return function()
	for _, arm in { { 1, 1.05, 1 }, { 0.6, 0.8, 0.6 }, { 1.4, 2, 1.4 } } do
		local pieces = WatchLayout.Pieces(arm[1], arm[2], arm[3])
		local screen = false
		for _, piece in pieces do
			screen = screen or piece.Name == WatchLayout.ScreenName
			Check.that(piece.Size[1] > 0 and piece.Size[2] > 0 and piece.Size[3] > 0, `{piece.Name}: tamanho`)
			Check.that(math.abs(piece.Offset[2]) <= arm[2], `{piece.Name}: perto do antebraço`)
		end
		Check.that(screen, "o relógio tem tela")
	end

	Check.that(WatchLayout.Shift(2, 70, 7, 0.5) == 0, "no meio a câmera não anda")
	Check.that(WatchLayout.Shift(2, 70, 7, 0.16) > 0, "à esquerda a câmera anda para a direita")
end

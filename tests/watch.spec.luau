--- Relógio do laboratório.

local Check = require("./lib/Check")
local Loadout = require("../src/shared/Config/Loadout")
local WatchLayout = require("../src/shared/Logic/WatchLayout")

return function()
	Check.that(#Loadout.Watches >= 3, "pelo menos três relógios")
	for _, watch in Loadout.Watches do
		Check.that(#watch.Id <= 16, `{watch.Id}: id cabe na remote`)
		Check.that(WatchLayout.Has(watch.Id), `{watch.Id}: tem modelo`)
		for _, arm in { { 1, 1.05, 1 }, { 0.6, 0.8, 0.6 }, { 1.4, 2, 1.4 } } do
			local pieces = WatchLayout.Pieces(arm[1], arm[2], arm[3], watch.Id)
			local screens, colored = 0, false
			Check.that(#pieces >= 4 and #pieces <= 10, `{watch.Id}: número de peças`)
			for _, piece in pieces do
				local tag = `{watch.Id}/{piece.Name}`
				if piece.Name == WatchLayout.ScreenName then
					screens += 1
				end
				colored = colored or piece.Role == "Main"
				Check.that(piece.Size[1] > 0 and piece.Size[2] > 0 and piece.Size[3] > 0, `{tag}: tamanho`)
				Check.that(math.abs(piece.Offset[2]) <= arm[2], `{tag}: perto do antebraço`)
				if piece.Shape then
					Check.that(piece.Size[2] == piece.Size[3], `{tag}: redondo`)
				end
				if piece.Name ~= "Band" then
					Check.that(piece.Offset[1] < 0, `{tag}: do lado de fora do braço`)
				end
			end
			Check.that(screens == 1, `{watch.Id}: o relógio tem uma tela`)
			Check.that(colored, `{watch.Id}: leva a cor escolhida`)
		end
	end
	Check.that(#WatchLayout.Pieces(1, 1, 1, "Sumiu") > 0, "modelo desconhecido vira o clássico")

	Check.that(WatchLayout.Shift(2, 70, 7, 0.5) == 0, "no meio a câmera não anda")
	Check.that(WatchLayout.Shift(2, 70, 7, 0.16) > 0, "à esquerda a câmera anda para a direita")
end

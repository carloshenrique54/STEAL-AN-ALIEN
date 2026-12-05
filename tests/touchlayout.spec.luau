-- Posições dos botões de toque: não se sobrepõem, cabem na tela e deixam o meio livre.

local Check = require("./lib/Check")
local TouchLayout = require("../src/shared/Logic/TouchLayout")

-- Área útil aproximada, deitada: celulares pequenos e grandes e dois tablets.
-- 705x280 é a área medida no Samsung Galaxy A06 simulado.
local SCREENS = {
	{ 640, 280 },
	{ 705, 280 },
	{ 667, 375 },
	{ 896, 414 },
	{ 1024, 768 },
	{ 1180, 820 },
}

-- A Gosma e a Mochila ocupam o canto superior direito até esta distância do topo.
local STATUS_BOTTOM = 100
-- Menor lado de um botão para o dedo.
local TOUCH = 44

local function overlaps(a, b)
	return a.Right < b.Right + b.Width
		and b.Right < a.Right + a.Width
		and a.Bottom < b.Bottom + b.Height
		and b.Bottom < a.Bottom + a.Height
end

return function()
	for _, screen in SCREENS do
		local width, height = screen[1], screen[2]
		local layout = TouchLayout.Compute(width, height)
		local label = `{width}x{height}`
		local pairsToCheck = {
			{ "Harpoon", "Jump" },
			{ "Harpoon", "Bait" },
			{ "Harpoon", "BaitSwap" },
			{ "Pull", "Jump" },
			{ "Pull", "Bait" },
			{ "Pull", "BaitSwap" },
			{ "Bait", "Jump" },
			{ "Bait", "BaitSwap" },
			{ "BaitSwap", "Jump" },
			{ "PullLeft", "Jump" },
			{ "PullRight", "Jump" },
			{ "PullLeft", "PullRight" },
			{ "Baton", "Jump" },
			{ "Baton", "Bait" },
			{ "Baton", "BaitSwap" },
			{ "Run", "Jump" },
			{ "Run", "Bait" },
			{ "Run", "BaitSwap" },
			{ "Run", "Harpoon" },
			{ "Run", "Baton" },
		}
		for _, pair in pairsToCheck do
			local a, b = (layout :: any)[pair[1]], (layout :: any)[pair[2]]
			Check.that(not overlaps(a, b), `{label}: {pair[1]} não cobre {pair[2]}`)
		end
		for _, name in { "Harpoon", "Pull", "PullLeft", "PullRight", "Bait", "BaitSwap", "Baton", "Run" } do
			local slot = (layout :: any)[name]
			Check.that(slot.Right >= 0 and slot.Bottom >= 0, `{label}: {name} dentro da tela`)
			Check.that(slot.Right + slot.Width <= width * 0.38, `{label}: {name} deixa o meio livre`)
			Check.that(slot.Bottom + slot.Height <= height - STATUS_BOTTOM, `{label}: {name} abaixo da Gosma`)
			Check.that(math.min(slot.Width, slot.Height) >= TOUCH, `{label}: {name} cabe no dedo`)
		end
		-- O Arpão é a ação principal: maior que os outros botões fora do puxão.
		Check.that(layout.Harpoon.Width > layout.Bait.Width, `{label}: Arpão maior que a Isca`)

		local menu = TouchLayout.Menu
		local menuRight = menu.Left + menu.Widths.Shop + menu.Widths.Watch + menu.Gap
		local bannerLeft = TouchLayout.TopReserve / 2
		Check.that(menuRight <= bannerLeft, `{label}: faixas do alto não cobrem os menus`)
		local travel = TouchLayout.Travel
		local travelRight = menu.Left + travel.Width * 3 + menu.Gap * 2
		Check.that(travelRight <= bannerLeft, `{label}: faixas do alto não cobrem os teleportes`)
		Check.that(travel.Top >= menu.Top + menu.Height, `{label}: teleportes abaixo dos menus`)
		Check.that(TouchLayout.RadarTop >= travel.Top + travel.Height, `{label}: radar abaixo dos teleportes`)
	end
end

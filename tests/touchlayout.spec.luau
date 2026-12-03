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

-- O quadro da Gosma ocupa o canto superior direito até esta distância do topo.
local GOSMA_BOTTOM = 96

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
			{ "Harpoon", "BaitSelector" },
			{ "Pull", "Jump" },
			{ "Pull", "Bait" },
			{ "Pull", "BaitSelector" },
			{ "Bait", "Jump" },
			{ "Bait", "BaitSelector" },
			{ "BaitSelector", "Jump" },
			{ "PullLeft", "Jump" },
			{ "PullRight", "Jump" },
			{ "PullLeft", "PullRight" },
			{ "Baton", "Jump" },
			{ "Baton", "Bait" },
			{ "Baton", "BaitSelector" },
		}
		for _, pair in pairsToCheck do
			local a, b = (layout :: any)[pair[1]], (layout :: any)[pair[2]]
			Check.that(not overlaps(a, b), `{label}: {pair[1]} não cobre {pair[2]}`)
		end
		for _, name in { "Harpoon", "Pull", "PullLeft", "PullRight", "Bait", "BaitSelector", "Baton" } do
			local slot = (layout :: any)[name]
			Check.that(slot.Right >= 0 and slot.Bottom >= 0, `{label}: {name} dentro da tela`)
			Check.that(slot.Right + slot.Width <= width * 0.38, `{label}: {name} deixa o meio livre`)
			Check.that(slot.Bottom + slot.Height <= height - GOSMA_BOTTOM, `{label}: {name} abaixo da Gosma`)
		end
	end
end

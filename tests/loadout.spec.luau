-- Aparência: catálogo, escolha salva e os modelos da ferramenta e da mochila.

local Check = require("./lib/Check")
local Backpack = require("../src/shared/Config/Backpack")
local Config = require("../src/shared/Config/Loadout")
local Gadgets = require("../src/shared/Config/Gadgets")
local Upgrades = require("../src/shared/Config/Upgrades")
local GearLayout = require("../src/shared/Logic/GearLayout")
local Logic = require("../src/shared/Logic/Loadout")

local function bounds(part)
	local half = { part.Size[1] / 2, part.Size[2] / 2, part.Size[3] / 2 }
	return part.At[1] - half[1],
		part.At[1] + half[1],
		part.At[2] - half[2],
		part.At[2] + half[2],
		part.At[3] - half[3],
		part.At[3] + half[3]
end

return function()
	Check.that(#Config.Tools == 3, "três ferramentas")
	Check.that(Config.ToolById.Harpoon ~= nil and Config.ToolById.Vacuum ~= nil, "arpão e aspirador")
	Check.that(#Config.Packs >= 3, "pelo menos três mochilas")
	Check.that(#Config.Colors >= 6, "pelo menos seis cores")
	for _, color in Config.Colors do
		Check.that(string.match(color.Hex, "^#%x%x%x%x%x%x$") ~= nil, `{color.Id}: cor válida`)
		Check.that(#color.Id <= 16, `{color.Id}: id cabe na remote`)
	end

	local default = Config.Default
	Check.that(Logic.Valid(Config, default), "o padrão é válido")
	local function with(field: string, value: string)
		local choice = table.clone(default)
		choice[field] = value
		return choice
	end
	Check.that(not Logic.Valid(Config, with("Tool", "Bazuca")), "ferramenta inventada")
	Check.that(not Logic.Valid(Config, with("PackColor", "Ouro")), "cor inventada")
	Check.that(not Logic.Valid(Config, with("Watch", "Ampulheta")), "relógio inventado")
	Check.that(not Logic.Valid(Config, with("WatchColor", "Ouro")), "cor de relógio inventada")
	local clean = Logic.Sanitize(Config, { Tool = "Vacuum", Pack = "Sumiu", Chosen = true })
	Check.that(clean.Tool == "Vacuum" and clean.Pack == default.Pack, "troca só o que não existe")
	Check.that(clean.ToolColor == default.ToolColor and clean.Chosen, "completa o que falta")
	Check.that(not Logic.Sanitize(Config, nil).Chosen, "perfil novo ainda não escolheu")

	for _, tool in Config.Tools do
		local layout = GearLayout.Tools[tool.Id]
		Check.that(layout ~= nil, `{tool.Id}: tem modelo`)
		Check.that(#layout.Parts >= 5 and #layout.Parts <= 16, `{tool.Id}: número de peças`)
		local front = layout.Muzzle[3]
		Check.that(front < -1.5, `{tool.Id}: o cabo sai pela frente`)
		for _, part in layout.Parts do
			local _, _, _, _, minZ, maxZ = bounds(part)
			Check.that(minZ >= front - 0.01 and maxZ <= 1.2, `{tool.Id}/{part.Name}: cabe na mão`)
		end
		-- O vermelho é o aviso de tranco.
		local r = tonumber(string.sub(tool.Cable.Color, 2, 3), 16) :: number
		local g = tonumber(string.sub(tool.Cable.Color, 4, 5), 16) :: number
		Check.that(g > r * 0.9, `{tool.Id}: cabo sem tom de vermelho`)
	end

	-- Figuras do relógio: toda melhoria tem a sua (Arpão e Mochila usam o modelo do jogador).
	local needed = { "Base", "Credential", "Bait" }
	for _, gadget in Gadgets.List do
		table.insert(needed, gadget.Id)
	end
	for _, kind in Upgrades.List do
		if kind.Id ~= "Harpoon" and kind.Id ~= "Backpack" then
			table.insert(needed, kind.Id)
		end
	end
	for _, id in needed do
		Check.that(GearLayout.Figures[id] ~= nil, `{id}: tem figura`)
	end
	for id, figure in GearLayout.Figures do
		Check.that(string.match(figure.Color, "^#%x%x%x%x%x%x$") ~= nil, `{id}: cor válida`)
		Check.that(#figure.Parts >= 4 and #figure.Parts <= 16, `{id}: número de peças`)
		for _, part in figure.Parts do
			for _, edge in { bounds(part) } do
				Check.that(math.abs(edge) <= 1.7, `{id}/{part.Name}: cabe na moldura`)
			end
		end
	end

	-- Caixa das bolinhas com a capacidade máxima.
	local tank = Backpack.Tank
	local capacity = Backpack.CapacityByLevel[#Backpack.CapacityByLevel]
	local rows = math.ceil(capacity / tank.Columns)
	local halfX = (tank.Columns - 1) / 2 * tank.BallStep + tank.BallSize / 2
	local halfY = (rows - 1) / 2 * tank.BallStep + tank.BallSize / 2
	for _, pack in Config.Packs do
		local layout = GearLayout.Packs[pack.Id]
		Check.that(layout ~= nil, `{pack.Id}: tem modelo`)
		Check.that(#layout.Parts <= 16, `{pack.Id}: número de peças`)
		for _, part in layout.Parts do
			local minX, maxX, minY, maxY, minZ, maxZ = bounds(part)
			Check.that(minZ >= -tank.Depth / 2 - 0.001, `{pack.Id}/{part.Name}: não entra no corpo`)
			if part.Role ~= "Glass" and part.Role ~= "Field" then
				-- Nada opaco entre quem olha de trás e as bolinhas (as barras ficam nas bordas).
				local covers = minX < halfX
					and maxX > -halfX
					and minY < halfY
					and maxY > -halfY
					and maxZ > -tank.BallSize / 2
				Check.that(not covers, `{pack.Id}/{part.Name}: não tapa as bolinhas`)
			end
		end
	end
end

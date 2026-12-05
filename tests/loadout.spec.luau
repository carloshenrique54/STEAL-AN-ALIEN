-- Aparência: catálogo, escolha salva e os modelos da ferramenta e da mochila.

local Check = require("./lib/Check")
local Backpack = require("../src/shared/Config/Backpack")
local Config = require("../src/shared/Config/Loadout")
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
	Check.that(
		Logic.Valid(Config, default.Tool, default.ToolColor, default.Pack, default.PackColor),
		"o padrão é válido"
	)
	Check.that(not Logic.Valid(Config, "Bazuca", "Cyan", "Tank", "Cyan"), "ferramenta inventada")
	Check.that(not Logic.Valid(Config, "Harpoon", "Cyan", "Tank", "Ouro"), "cor inventada")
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

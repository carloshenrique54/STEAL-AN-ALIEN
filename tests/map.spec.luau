-- Cenário do mapa.

local Check = require("./lib/Check")
local Events = require("../src/shared/Config/Events")
local Map = require("../src/shared/Config/Map")
local MapLayout = require("../src/shared/Logic/MapLayout")
local Plots = require("../src/shared/Config/Plots")
local Zones = require("../src/shared/Config/Zones")

return function()
	local desert, canyon, crater = Zones.ById.Desert, Zones.ById.Canyon, Zones.ById.Crater
	local pieces = MapLayout.Pieces(Map)
	local again = MapLayout.Pieces(Map)

	Check.that(#pieces == #again and pieces[#pieces].SY == again[#again].SY, "o sorteio é sempre o mesmo")
	-- A nave e o facho (Config.Wreck) são montados à parte: sobra folga para eles.
	Check.that(#pieces + 20 <= Map.MaxParts, `cabe no orçamento de peças ({#pieces})`)

	local plotInner = Plots.RingRadius - Plots.Size / 2 * math.sqrt(2)
	local inLimits, rimFits, horizonFits, scrapsFit = true, true, true, true
	for _, piece in pieces do
		local near, far = MapLayout.RadialSpan(piece)
		if far > Map.Floor.Radius or math.max(piece.SX, piece.SY, piece.SZ) > 2048 then
			inLimits = false
		end
		if piece.Group == "Rim" then
			-- 4 de folga: é onde a cerca devolve quem passou sem credencial.
			if near < crater.OuterRadius + 6 or far > canyon.InnerRadius then
				rimFits = false
			end
		elseif piece.Group == "Horizon" then
			if near < Map.Horizon.MinRadius or near < desert.OuterRadius then
				horizonFits = false
			end
		elseif piece.Group == "Scraps" then
			if far > Map.Wreck.KeepOutRadius then
				scrapsFit = false
			end
		end
		if piece.Collide and piece.Group ~= "Ground" and near < Plots.RingRadius + 60 and far > plotInner then
			inLimits = false
		end
	end
	Check.that(inLimits, "tudo sobre o chão e nada sólido no anel das bases")
	Check.that(rimFits, "borda entre a cerca da Cratera e o Cânion")
	Check.that(horizonFits, "horizonte fora do Deserto")
	Check.that(scrapsFit, "destroços dentro do raio sem esconderijos")

	-- Entradas da borda abertas, com folga para o corpo.
	local open = true
	for _, degrees in Map.Rim.EntranceDegrees do
		for offset = -14, 14, 2 do
			local angle = math.rad(degrees) + offset / Map.Rim.Radius
			for radius = crater.OuterRadius, canyon.InnerRadius do
				for _, piece in pieces do
					if
						piece.Group == "Rim"
						and MapLayout.Covers(piece, math.cos(angle) * radius, math.sin(angle) * radius)
					then
						open = false
					end
				end
			end
		end
	end
	Check.that(open, "entradas da Cratera livres")

	-- Paredão sem fresta: em toda direção há pé de paredão sólido.
	local closed = true
	for step = 0, 1439 do
		local angle = step / 1440 * 2 * math.pi
		local blocked = false
		for radius = Map.Horizon.MinRadius, Map.Horizon.Cliff.Radius + 20, 2 do
			for _, piece in pieces do
				if
					piece.Group == "Horizon"
					and piece.Collide
					and MapLayout.Covers(piece, math.cos(angle) * radius, math.sin(angle) * radius)
				then
					blocked = true
					break
				end
			end
			if blocked then
				break
			end
		end
		if not blocked then
			closed = false
		end
	end
	Check.that(closed, "paredão do horizonte fechado")

	local wreck = Map.Wreck
	Check.that(crater.InnerRadius == wreck.KeepOutRadius, "a Cratera começa fora da nave")
	Check.that(wreck.Ring.Diameter / 2 < wreck.KeepOutRadius, "a nave cabe no raio sem esconderijos")
	Check.that(Events.Ufo.LandingInnerRadius >= wreck.KeepOutRadius + 3, "cápsula não cai na nave")

	local shares = 0
	for _, layer in Map.Horizon.Mesas.Layers do
		shares += layer.Share
	end
	Check.that(math.abs(shares - 1) < 1e-9, "fatias das mesas somam a altura")
end

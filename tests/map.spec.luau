-- Cenário do mapa.

local Check = require("./lib/Check")
local Events = require("../src/shared/Config/Events")
local FleeConfig = require("../src/shared/Config/Flee")
local Map = require("../src/shared/Config/Map")
local Merchants = require("../src/shared/Config/Merchants")
local Plots = require("../src/shared/Config/Plots")
local Tutorial = require("../src/shared/Config/Tutorial")
local Zones = require("../src/shared/Config/Zones")
local BaseLayout = require("../src/shared/Logic/BaseLayout")
local MapLayout = require("../src/shared/Logic/MapLayout")
local Shape = require("../src/shared/Logic/Shape")
local SpotPlacement = require("../src/shared/Logic/SpotPlacement")

local TAU = math.pi * 2

local function outline(name: string, angle: number): number
	if name == "Cliff" then
		return Shape.Radius(Map.Horizon.Cliff.Outline, angle)
	end
	return Shape.Radius(Zones.ById[name].Outer, angle)
end

-- O ponto cai num terreno de base (com a folga)?
local function inPlot(x: number, z: number, margin: number): boolean
	for index = 1, Plots.Count do
		local center = BaseLayout.PlotPosition(index, Plots.Count, Plots.RingRadius)
		local facing = (index - 1) / Plots.Count * TAU
		local dx, dz = x - center.X, z - center.Z
		local out = dx * math.cos(facing) + dz * math.sin(facing)
		local side = dz * math.cos(facing) - dx * math.sin(facing)
		if math.abs(out) < Plots.Size / 2 + margin and math.abs(side) < Plots.Size / 2 + margin then
			return true
		end
	end
	return false
end

return function()
	local desert, canyon, crater = Zones.ById.Desert, Zones.ById.Canyon, Zones.ById.Crater
	local pieces = MapLayout.Pieces(Map, outline)
	local again = MapLayout.Pieces(Map, outline)
	local triangles = MapLayout.Triangles(Map, outline)

	Check.that(#pieces == #again and pieces[#pieces].SY == again[#again].SY, "o sorteio é sempre o mesmo")
	-- Cada triângulo vira duas peças; a nave e o facho (Wreck) são montados à parte.
	local total = #pieces + #triangles * 2 + 20
	Check.that(total <= Map.MaxParts, `cabe no orçamento de peças ({total})`)

	local inLimits, rimFits, horizonFits, scrapsFit, basesFree = true, true, true, true, true
	for _, piece in pieces do
		local near, far = MapLayout.RadialSpan(piece)
		if far > Map.Floor.Radius or math.max(piece.SX, piece.SY, piece.SZ) > 2048 then
			inLimits = false
		end
		if piece.Group == "Rim" then
			for _, corner in MapLayout.Corners(piece) do
				local angle = math.atan2(corner.Z, corner.X)
				local radius = math.sqrt(corner.X * corner.X + corner.Z * corner.Z)
				-- 4 de folga para a cerca de um lado e o Cânion do outro.
				if
					radius < Shape.Radius(crater.Outer, angle) + 4
					or radius > Shape.Radius(canyon.Inner, angle) - 3
				then
					rimFits = false
				end
			end
		elseif piece.Group == "Horizon" then
			if near < Shape.Bounds(desert.Outer) then
				horizonFits = false
			end
		elseif piece.Group == "Scraps" then
			if far > Map.Wreck.KeepOutRadius then
				scrapsFit = false
			end
		end
		if piece.Collide and piece.Group ~= "Ground" then
			-- Cantos e meio da peça, longe dos terrenos.
			for _, corner in MapLayout.Corners(piece) do
				if
					inPlot(corner.X, corner.Z, 8)
					or inPlot((corner.X + piece.X) / 2, (corner.Z + piece.Z) / 2, 8)
				then
					basesFree = false
				end
			end
		end
	end
	Check.that(inLimits, "tudo sobre o chão")
	Check.that(basesFree, "nada sólido encostado nas bases")
	Check.that(rimFits, "borda entre a cerca da Cratera e o Cânion")
	Check.that(horizonFits, "horizonte fora do Deserto")
	Check.that(scrapsFit, "destroços dentro do raio sem esconderijos")

	-- Entradas da borda nos mesmos ângulos dos portões e abertas, com folga para o corpo.
	Check.that(#Map.Rim.EntranceDegrees == #Zones.GateDegrees, "uma entrada por portão")
	local open = true
	for index, degrees in Map.Rim.EntranceDegrees do
		Check.that(degrees == Zones.GateDegrees[index], `entrada {index} diante do portão`)
		local gate = math.rad(degrees)
		for offset = -Zones.GateWidth / 2, Zones.GateWidth / 2, 2 do
			local angle = gate + offset / Shape.Radius(crater.Outer, gate)
			for radius = Shape.Radius(crater.Outer, angle) - 2, Shape.Radius(canyon.Inner, angle) do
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
	local low, high = Shape.Bounds(Map.Horizon.Cliff.Outline)
	for step = 0, 1439 do
		local angle = step / 1440 * TAU
		local blocked = false
		for radius = low - 20, high + 30, 2 do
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

	-- Morros e dunas: fora das bases, dentro do paredão, longe da nave e dos portões.
	local placed, inside, gatesFree = true, true, true
	for _, triangle in triangles do
		if triangle.Collide then
			for _, vertex in { triangle.A, triangle.B, triangle.C } do
				local radius = math.sqrt(vertex.X * vertex.X + vertex.Z * vertex.Z)
				local angle = math.atan2(vertex.Z, vertex.X)
				if inPlot(vertex.X, vertex.Z, 6) or radius < Map.Wreck.KeepOutRadius then
					placed = false
				end
				if radius > outline("Cliff", angle) - Map.Horizon.Cliff.Depth / 2 + 4 then
					inside = false
				end
				for _, degrees in Zones.GateDegrees do
					for _, zone in { canyon, crater } do
						local x, z = Shape.Point(zone.Outer, math.rad(degrees))
						if (vertex.X - x) ^ 2 + (vertex.Z - z) ^ 2 < (Zones.GateWidth / 2 + 6) ^ 2 then
							gatesFree = false
						end
					end
				end
			end
		end
	end
	Check.that(placed, "morros e dunas fora das bases e da nave")
	Check.that(inside, "morros e dunas para dentro do paredão")
	Check.that(gatesFree, "morros e dunas não tapam os portões")

	-- A área reservada cobre o morro ou a duna com a folga da fuga.
	local reach = 14 + 2
	Check.that(Map.FeatureMargin >= reach, "folga cobre a fuga")
	local keepOuts = MapLayout.KeepOuts(Map)
	local covered = true
	for _, triangle in triangles do
		if triangle.Collide then
			for _, vertex in { triangle.A, triangle.B, triangle.C } do
				if SpotPlacement.IsClear(keepOuts, { X = vertex.X, Z = vertex.Z }) then
					covered = false
				end
			end
		end
	end
	Check.that(covered, "nenhum esconderijo nasce em morro ou duna")

	-- E ainda sobra lugar de sobra para os esconderijos de cada zona.
	for _, zone in Zones.List do
		local free, tries = 0, 0
		for i = 1, 60 do
			for j = 1, 60 do
				local angle = j / 60 * TAU
				local point = SpotPlacement.RandomPointInAnnulus(
					Shape.Radius(zone.Inner, angle),
					Shape.Radius(zone.Outer, angle),
					(i - 0.5) / 60,
					j / 60
				)
				tries += 1
				if SpotPlacement.IsClear(keepOuts, point) then
					free += 1
				end
			end
		end
		Check.that(free / tries > 0.6, `{zone.Id}: sobra área para esconderijos ({free / tries})`)
	end

	-- Os montinhos do tutorial ficam livres.
	for index = 1, Plots.Count do
		local base = (index - 1) / Plots.Count * TAU
		for _, angle in { base, base + math.rad(Tutorial.RunnerAngleDegrees) } do
			local point =
				{ X = math.cos(angle) * Tutorial.MoundRadius, Z = math.sin(angle) * Tutorial.MoundRadius }
			Check.that(SpotPlacement.IsClear(keepOuts, point), `montinho do terreno {index} livre`)
		end
	end

	-- Barracas: fora das zonas de caça e das bases, para dentro do paredão e longe dos morros.
	local stalls = table.clone(Merchants.SpecialSpots)
	for _, entry in Merchants.Fixed do
		table.insert(stalls, entry.Spot)
	end
	for _, spot in stalls do
		local angle = math.rad(spot.Degrees)
		local x, z = math.cos(angle) * spot.Distance, math.sin(angle) * spot.Distance
		local radius = 10
		Check.that(
			spot.Distance - radius > Shape.Radius(desert.Outer, angle),
			`barraca {spot.Degrees}: fora do Deserto`
		)
		Check.that(
			spot.Distance + radius < outline("Cliff", angle) - Map.Horizon.Cliff.Depth / 2,
			`barraca {spot.Degrees}: antes do paredão`
		)
		Check.that(not inPlot(x, z, radius), `barraca {spot.Degrees}: fora das bases`)
		local clear = true
		for _, triangle in triangles do
			if triangle.Collide then
				for _, vertex in { triangle.A, triangle.B, triangle.C } do
					if (vertex.X - x) ^ 2 + (vertex.Z - z) ^ 2 < radius * radius then
						clear = false
					end
				end
			end
		end
		Check.that(clear, `barraca {spot.Degrees}: sem morro nem duna em cima`)
	end

	local wreck = Map.Wreck
	Check.that(crater.Inner.Radius == wreck.KeepOutRadius, "a Cratera começa fora da nave")
	Check.that(wreck.Ring.Diameter / 2 < wreck.KeepOutRadius, "a nave cabe no raio sem esconderijos")
	Check.that(Events.Ufo.LandingInnerRadius >= wreck.KeepOutRadius + 3, "cápsula não cai na nave")
	Check.that(
		Map.Floor.Cracks.StartRadius + Map.Floor.Cracks.MaxLength < Shape.Bounds(crater.Outer),
		"rachaduras na Cratera"
	)
	Check.that(FleeConfig.RingMargin > 0, "folga da borda")

	local shares = 0
	for _, layer in Map.Horizon.Mesas.Layers do
		shares += layer.Share
	end
	Check.that(math.abs(shares - 1) < 1e-9, "fatias das mesas somam a altura")
end

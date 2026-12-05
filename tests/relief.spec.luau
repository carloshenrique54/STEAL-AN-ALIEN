-- Chão irregular.

local Check = require("./lib/Check")
local Map = require("../src/shared/Config/Map")
local Merchants = require("../src/shared/Config/Merchants")
local Plots = require("../src/shared/Config/Plots")
local Zones = require("../src/shared/Config/Zones")
local BaseLayout = require("../src/shared/Logic/BaseLayout")
local MapLayout = require("../src/shared/Logic/MapLayout")
local Relief = require("../src/shared/Logic/Relief")
local Shape = require("../src/shared/Logic/Shape")

local function outline(name: string, angle: number): number
	if name == "Cliff" then
		return Shape.Radius(Map.Horizon.Cliff.Outline, angle)
	end
	return Shape.Radius(Zones.ById[name].Outer, angle)
end

local function build()
	local plots = {}
	for index = 1, Plots.Count do
		table.insert(plots, BaseLayout.PlotPosition(index, Plots.Count, Plots.RingRadius))
	end
	local stalls = table.clone(Merchants.SpecialSpots)
	for _, entry in Merchants.Fixed do
		table.insert(stalls, entry.Spot)
	end
	return Relief.Build(Map, outline, Relief.Blocked(Map, plots, Plots.Size, stalls)), plots, stalls
end

return function()
	local swells, plots, stalls = build()
	local again = build()
	Check.that(#swells == #again and swells[#swells].X == again[#again].X, "o relevo é sempre o mesmo")

	local count: { [string]: number } = {}
	local triangles = 0
	for _, swell in swells do
		count[swell.Style] = (count[swell.Style] or 0) + 1
		triangles += #swell.Triangles
	end
	for style, band in Map.Relief.Bands do
		local made = count[style] or 0
		Check.that(made >= band.Count * 0.8, `{style}: ondulações suficientes ({made} de {band.Count})`)
	end

	-- Orçamento: o resto do cenário mais o relevo (cada triângulo são duas peças).
	local others = #MapLayout.Pieces(Map, outline) + #MapLayout.Triangles(Map, outline) * 2 + 20
	local total = others + triangles * 2
	Check.that(total <= Map.MaxParts, `cabe no orçamento de peças ({total})`)

	local gentle, inside, fences, basesFlat, stallsFlat, rimFree = true, true, true, true, true, true
	for _, swell in swells do
		for _, triangle in swell.Triangles do
			local a, b, c = triangle.A, triangle.B, triangle.C
			local ux, uy, uz = b.X - a.X, b.Y - a.Y, b.Z - a.Z
			local vx, vy, vz = c.X - a.X, c.Y - a.Y, c.Z - a.Z
			local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
			local slope = math.deg(math.acos(math.abs(ny) / math.sqrt(nx * nx + ny * ny + nz * nz)))
			if slope > 30 then
				gentle = false
			end
			for _, vertex in { a, b, c } do
				local angle = math.atan2(vertex.Z, vertex.X)
				local radius = math.sqrt(vertex.X * vertex.X + vertex.Z * vertex.Z)
				if radius > outline("Cliff", angle) - Map.Horizon.Cliff.Depth / 2 then
					inside = false
				end
				if radius < Map.Wreck.KeepOutRadius then
					inside = false
				end
				for _, name in { "Crater", "Canyon" } do
					if math.abs(radius - outline(name, angle)) < 1.5 then
						fences = false
					end
				end
			end
		end
		for _, piece in MapLayout.Pieces(Map, outline) do
			if piece.Group == "Rim" then
				for _, corner in MapLayout.Corners(piece) do
					if (corner.X - swell.X) ^ 2 + (corner.Z - swell.Z) ^ 2 < (swell.Radius * 0.75) ^ 2 then
						rimFree = false
					end
				end
			end
		end
	end
	Check.that(gentle, "ladeiras suaves")
	Check.that(inside, "relevo entre a nave e o paredão")
	Check.that(fences, "relevo longe das cercas")
	Check.that(rimFree, "relevo fora das pedras da borda")

	for _, plot in plots do
		for dx = -Plots.Size / 2, Plots.Size / 2, 10 do
			for dz = -Plots.Size / 2, Plots.Size / 2, 10 do
				if Relief.HeightAt(swells, plot.X + dx, plot.Z + dz) > 0 then
					basesFlat = false
				end
			end
		end
	end
	for _, stall in stalls do
		local angle = math.rad(stall.Degrees)
		local x, z = math.cos(angle) * stall.Distance, math.sin(angle) * stall.Distance
		for dx = -9, 9, 3 do
			for dz = -9, 9, 3 do
				if Relief.HeightAt(swells, x + dx, z + dz) > 0 then
					stallsFlat = false
				end
			end
		end
	end
	Check.that(basesFlat, "terrenos das bases planos")
	Check.that(stallsFlat, "barracas no plano")

	-- A altura calculada bate com as facetas.
	local matches, covered = true, 0
	for _, swell in swells do
		for _, triangle in swell.Triangles do
			local x = (triangle.A.X + triangle.B.X + triangle.C.X) / 3
			local z = (triangle.A.Z + triangle.B.Z + triangle.C.Z) / 3
			local y = (triangle.A.Y + triangle.B.Y + triangle.C.Y) / 3
			if Relief.HeightAt(swells, x, z) < y - 1e-6 then
				matches = false
			end
		end
	end
	Check.that(matches, "a altura cobre cada faceta")

	-- Quanto do Deserto deixou de ser plano.
	local desert = Zones.ById.Desert
	for i = 1, 40 do
		for j = 1, 90 do
			local angle = j / 90 * math.pi * 2
			local from, to = Shape.Radius(desert.Inner, angle), Shape.Radius(desert.Outer, angle)
			local radius = from + (to - from) * (i - 0.5) / 40
			if Relief.HeightAt(swells, math.cos(angle) * radius, math.sin(angle) * radius) > 0.4 then
				covered += 1
			end
		end
	end
	Check.that(covered / 3600 > 0.25, `o Deserto fica irregular ({covered / 3600})`)

	local heap = Relief.Heap({
		Group = "Sand",
		X = 0,
		Z = 0,
		Radius = Map.Mound.Radius,
		Height = Map.Mound.Height,
		Bottom = Map.Mound.Bottom,
		Sides = Map.Mound.Sides,
		Jitter = Map.Mound.Jitter,
		Lean = Map.Mound.Lean,
		Seed = 7,
		Layers = Map.Mound.Layers,
		Color = Map.Mound.Color,
		TopColor = Map.Mound.TopColor,
	})
	local top, footed = 0, true
	for _, triangle in heap do
		for _, vertex in { triangle.A, triangle.B, triangle.C } do
			top = math.max(top, vertex.Y)
			if
				math.sqrt(vertex.X ^ 2 + vertex.Z ^ 2) > Map.Mound.Radius + 1e-6
				or vertex.Y < Map.Mound.Bottom
			then
				footed = false
			end
		end
	end
	Check.near(top, Map.Mound.Height, "montinho com cume")
	Check.that(footed, "montinho apoiado no chão e dentro do raio")
	local flat = {
		{
			X = 0,
			Z = 0,
			Radius = Map.Mound.Radius,
			Height = Map.Mound.Height,
			Style = "Sand",
			Triangles = heap,
		},
	}
	Check.that(Relief.HeightAt(flat, 0, 0) > Map.Mound.Height * 0.8, "monte alto no meio")
	Check.that(Relief.HeightAt(flat, Map.Mound.Radius + 1, 0) == 0, "chão plano fora do monte")
end

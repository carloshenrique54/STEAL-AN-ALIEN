-- O dia dos mercadores: paradas válidas, caminhos sem atravessar móvel e o seguidor.

local Check = require("./lib/Check")
local Merchants = require("../src/shared/Config/Merchants")
local ShopRoutines = require("../src/shared/Config/ShopRoutines")
local ShopLayout = require("../src/shared/Logic/ShopLayout")
local ShopRoutine = require("../src/shared/Logic/ShopRoutine")

-- Meia largura do corpo do mercador e a faixa de altura em que um móvel o atrapalha.
local BODY = 0.7
local LOW, HIGH = 1.2, 5
local STEP = 0.25

-- Meia extensão em x e z de uma peça girada.
local function extents(piece): (number, number, number)
	local rx, ry, rz = math.rad(piece.Turn[1]), math.rad(piece.Turn[2]), math.rad(piece.Turn[3])
	local cx, sx = math.cos(rx), math.sin(rx)
	local cy, sy = math.cos(ry), math.sin(ry)
	local cz, sz = math.cos(rz), math.sin(rz)
	-- Mesma ordem de CFrame.Angles: Rx * Ry * Rz.
	local m = {
		{ cy * cz, -cy * sz, sy },
		{ cx * sz + sx * sy * cz, cx * cz - sx * sy * sz, -sx * cy },
		{ sx * sz - cx * sy * cz, sx * cz + cx * sy * sz, cx * cy },
	}
	local half = {}
	for row = 1, 3 do
		local sum = 0
		for column = 1, 3 do
			sum += math.abs(m[row][column]) * piece.Size[column] / 2
		end
		half[row] = sum
	end
	return half[1], half[2], half[3]
end

-- O corpo (um círculo) encosta na peça vista de cima? Redondas valem como círculo e peças só
-- giradas no eixo vertical, como retângulo girado.
local function touches(piece, x: number, z: number, BODY: number): boolean
	local dx, dz = x - piece.At[1], z - piece.At[3]
	local upright = piece.Shape == "Cylinder" and math.abs(piece.Turn[3]) == 90
	if piece.Shape == "Ball" or upright then
		return math.sqrt(dx * dx + dz * dz) < piece.Size[2] / 2 + BODY
	end
	if piece.Turn[1] == 0 and piece.Turn[3] == 0 then
		local yaw = math.rad(piece.Turn[2])
		local lx = math.cos(yaw) * dx - math.sin(yaw) * dz
		local lz = math.sin(yaw) * dx + math.cos(yaw) * dz
		return math.abs(lx) < piece.Size[1] / 2 + BODY and math.abs(lz) < piece.Size[3] / 2 + BODY
	end
	local hx, _, hz = extents(piece)
	return math.abs(dx) < hx + BODY and math.abs(dz) < hz + BODY
end

local function hits(shop, x: number, z: number, size: number?): string?
	for _, piece in shop.Pieces do
		if piece.Solid then
			local _, hy = extents(piece)
			if piece.At[2] + hy > LOW and piece.At[2] - hy < HIGH and touches(piece, x, z, size or BODY) then
				return piece.Name
			end
		end
	end
	return nil
end

return function()
	for id in Merchants.ById do
		local routine = ShopRoutines.Routines[id]
		Check.that(routine ~= nil, `{id} tem rotina`)
		local shop = ShopLayout.Build(id)
		Check.that(routine.Spots.Counter ~= nil, `{id} atende no balcão`)
		for _, stop in routine.Stops do
			Check.that(routine.Spots[stop.Spot] ~= nil, `{id}: ponto {stop.Spot} existe`)
		end
		if not routine.Floats then
			local crossed = {}
			for name in routine.Spots do
				local length = ShopRoutine.Length(routine, name)
				for index = 0, math.ceil(length / STEP) do
					local x, z = ShopRoutine.Point(routine, name, math.min(index * STEP, length))
					local piece = hits(shop, x, z)
					if piece then
						table.insert(crossed, `{name}/{piece} ({x}, {z})`)
						break
					end
				end
			end
			Check.that(#crossed == 0, `{id} não atravessa móvel: {table.concat(crossed, "; ")}`)
		end

		-- A rotina pela hora é contínua: nenhum salto, inclusive na volta do ciclo.
		local duration = ShopRoutine.Duration(routine, ShopRoutines.WalkSpeed)
		local lastX, lastZ = nil, nil
		local jumps = 0
		for index = 0, math.ceil(duration * 20) + 40 do
			local plan = ShopRoutine.Sample(routine, ShopRoutines.WalkSpeed, index / 20)
			local x, z = ShopRoutine.Point(routine, plan.Spot, plan.Along)
			if
				lastX
				and math.sqrt((x - lastX) ^ 2 + (z - lastZ) ^ 2) > ShopRoutines.WalkSpeed / 20 + 0.01
			then
				jumps += 1
			end
			lastX, lastZ = x, z
		end
		Check.that(jumps == 0, `{id}: rotina sem saltos ({jumps})`)

		-- Na tela, com quadros irregulares: o passo não liga e desliga e o corpo não salta.
		local body, place = nil, nil
		local clock, runs, since, was = 0, {}, 0, false
		local jerk, previous, crossing = 0, 0, {}
		for index = 1, math.ceil(duration * 2 * 60) do
			local delta = if index % 7 == 0 then 0.028 else 0.016
			clock += delta
			local plan = ShopRoutine.Sample(routine, ShopRoutines.WalkSpeed, clock)
			if not place then
				place = { Spot = plan.Spot, Along = plan.Along }
			else
				place =
					ShopRoutine.Follow(routine, place, plan.Spot, plan.Along, ShopRoutines.HurrySpeed * delta)
			end
			local x, z = ShopRoutine.Point(routine, place.Spot, place.Along)
			local dx, dz
			body, dx, dz = ShopRoutine.Glide(ShopRoutines.Glide, body, x, z, delta)
			local speed = math.sqrt(dx * dx + dz * dz) / delta
			jerk = math.max(jerk, math.abs(speed - previous))
			previous = speed
			since += delta
			if body.Walking ~= was then
				table.insert(runs, since)
				since, was = 0, body.Walking
			end
			if not routine.Floats and #crossing == 0 then
				local piece = hits(shop, body.X, body.Z, 0.45)
				if piece then
					table.insert(crossing, `{place.Spot}/{piece}`)
				end
			end
		end
		local short = 0
		for index = 2, #runs do
			if runs[index] < 0.2 then
				short += 1
			end
		end
		Check.that(short == 0, `{id}: o passo não pisca ({short} trechos curtos)`)
		Check.that(jerk < 1.6, `{id}: a velocidade não dá tranco ({jerk})`)
		Check.that(
			#crossing == 0,
			`{id}: o corpo suavizado não atravessa móvel: {table.concat(crossing, ", ")}`
		)

		-- O seguidor volta ao meio antes de trocar de caminho e chega ao balcão.
		local first = routine.Stops[1].Spot
		local place = { Spot = first, Along = ShopRoutine.Length(routine, first) }
		local goal = ShopRoutine.Length(routine, "Counter")
		local previousX, previousZ = ShopRoutine.Point(routine, place.Spot, place.Along)
		local smooth = true
		for _ = 1, 200 do
			local moved
			place, moved = ShopRoutine.Follow(routine, place, "Counter", goal, 0.4)
			local x, z = ShopRoutine.Point(routine, place.Spot, place.Along)
			smooth = smooth
				and moved <= 0.4001
				and math.sqrt((x - previousX) ^ 2 + (z - previousZ) ^ 2) <= 0.4001
			previousX, previousZ = x, z
		end
		Check.that(smooth, `{id}: o seguidor anda passo a passo`)
		Check.that(place.Spot == "Counter" and math.abs(place.Along - goal) < 0.001, `{id}: chega ao balcão`)
		local still, moved = ShopRoutine.Follow(routine, place, "Counter", goal, 0.4)
		Check.that(moved == 0 and still.Along == place.Along, `{id}: parado no destino`)
	end
end

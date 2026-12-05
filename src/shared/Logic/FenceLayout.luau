--!strict
-- Desenho de uma cerca em volta do centro do mapa: pedaços retos sobre um contorno irregular,
-- com vãos para os portões (puro, testado no Lune).

export type Segment = { AX: number, AZ: number, BX: number, BZ: number }
-- A e B são os dois pés do portão; Degrees é o ângulo do meio do vão.
export type Gate = { Degrees: number, AX: number, AZ: number, BX: number, BZ: number }
export type Fence = { Arcs: { { Segment } }, Gates: { Gate } }

local FenceLayout = {}

-- gateDegrees em ordem crescente. Arcs[i] são os pedaços do portão i até o seguinte.
function FenceLayout.Build(
	radiusAt: (angle: number) -> number,
	gateDegrees: { number },
	gateWidth: number,
	segmentLength: number
): Fence
	local function point(angle: number): (number, number)
		local radius = radiusAt(angle)
		return math.cos(angle) * radius, math.sin(angle) * radius
	end

	local gates: { Gate } = {}
	local halves: { number } = {}
	for index, degrees in gateDegrees do
		local angle = math.rad(degrees)
		local half = gateWidth / 2 / radiusAt(angle)
		local ax, az = point(angle - half)
		local bx, bz = point(angle + half)
		halves[index] = half
		gates[index] = { Degrees = degrees, AX = ax, AZ = az, BX = bx, BZ = bz }
	end

	local arcs: { { Segment } } = {}
	for index, degrees in gateDegrees do
		local following = index % #gateDegrees + 1
		local from = math.rad(degrees) + halves[index]
		local span = math.rad((gateDegrees[following] - degrees) % 360) - halves[index] - halves[following]
		if #gateDegrees == 1 then
			span = 2 * math.pi - 2 * halves[index]
		end
		local count = math.max(1, math.ceil(span * radiusAt(from + span / 2) / segmentLength))
		local arc: { Segment } = {}
		local ax, az = point(from)
		for step = 1, count do
			local bx, bz = point(from + span * step / count)
			table.insert(arc, { AX = ax, AZ = az, BX = bx, BZ = bz })
			ax, az = bx, bz
		end
		arcs[index] = arc
	end
	return { Arcs = arcs, Gates = gates }
end

return FenceLayout

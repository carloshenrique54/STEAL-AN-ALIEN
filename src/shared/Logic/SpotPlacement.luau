--!strict
-- Posição dos esconderijos. Lógica pura: o chamador passa os números aleatórios (0 a 1).

export type Point = { X: number, Z: number }

local SpotPlacement = {}

-- Ponto uniforme (por área) numa coroa circular centrada na origem.
function SpotPlacement.RandomPointInAnnulus(inner: number, outer: number, u1: number, u2: number): Point
	local radius = math.sqrt(u1 * (outer * outer - inner * inner) + inner * inner)
	local angle = u2 * 2 * math.pi
	return { X = math.cos(angle) * radius, Z = math.sin(angle) * radius }
end

function SpotPlacement.IsFarEnough(points: { Point }, candidate: Point, minDistance: number): boolean
	for _, point in points do
		local dx, dz = point.X - candidate.X, point.Z - candidate.Z
		if dx * dx + dz * dz < minDistance * minDistance then
			return false
		end
	end
	return true
end

-- Quantas rochas de uma zona escondem um alien (as outras ficam vazias).
function SpotPlacement.OccupiedQuota(total: number, fraction: number): number
	if total <= 0 then
		return 0
	end
	return math.clamp(math.floor(total * fraction + 0.5), 1, total)
end

return SpotPlacement

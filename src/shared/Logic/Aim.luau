--!strict
-- Mira assistida do Arpão: trava no alien mais próximo dentro de um cone à frente.
-- Lógica pura (números, sem Vector3), testável no Lune.

export type Candidate = {
	Id: number,
	X: number,
	Y: number,
	Z: number,
}

local Aim = {}

-- origin/direction em coordenadas do mundo; direction não precisa estar normalizada.
-- Devolve o Id do candidato mais próximo dentro do alcance e do cone, ou nil.
function Aim.PickTarget(
	origin: { X: number, Y: number, Z: number },
	direction: { X: number, Y: number, Z: number },
	candidates: { Candidate },
	range: number,
	coneHalfAngleRadians: number
): number?
	local length = math.sqrt(direction.X ^ 2 + direction.Y ^ 2 + direction.Z ^ 2)
	if length == 0 or length ~= length then
		return nil
	end
	local dx, dy, dz = direction.X / length, direction.Y / length, direction.Z / length
	local minCosine = math.cos(coneHalfAngleRadians)

	local best: number? = nil
	local bestDistance = math.huge
	for _, candidate in candidates do
		local vx, vy, vz = candidate.X - origin.X, candidate.Y - origin.Y, candidate.Z - origin.Z
		local distance = math.sqrt(vx * vx + vy * vy + vz * vz)
		if distance <= range then
			local cosine = if distance == 0 then 1 else (vx * dx + vy * dy + vz * dz) / distance
			if cosine >= minCosine and distance < bestDistance then
				best, bestDistance = candidate.Id, distance
			end
		end
	end
	return best
end

return Aim

--!strict
-- Um triângulo qualquer (Logic/MapLayout, Logic/Relief) vira duas cunhas, cortando pela altura do
-- lado maior.

export type Vertex = { X: number, Y: number, Z: number }
export type Triangle = {
	Group: string,
	A: Vertex,
	B: Vertex,
	C: Vertex,
	Thickness: number,
	Color: string,
	Material: string,
	Collide: boolean,
}

local Triangles = {}

-- `lift` leva o triângulo para o mundo. Com `onFace` a espessura fica toda por baixo: a
-- superfície que se vê e se pisa é o próprio triângulo (o chão irregular); sem ele, fica no meio.
function Triangles.Build(parent: Instance, triangle: Triangle, lift: Vector3, onFace: boolean?)
	local function point(vertex: Vertex): Vector3
		return Vector3.new(vertex.X, vertex.Y, vertex.Z) + lift
	end
	local a, b, c = point(triangle.A), point(triangle.B), point(triangle.C)
	local ab, ac, bc = b - a, c - a, c - b
	if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then
		c, a = a, c
	elseif ac:Dot(ac) > bc:Dot(bc) and ac:Dot(ac) > ab:Dot(ab) then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local normal = ac:Cross(ab)
	if normal.Magnitude < 1e-6 then
		return
	end
	local right = normal.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local outward = if right.Y >= 0 then right else -right
	local sink = if onFace then -outward * (triangle.Thickness / 2) else Vector3.zero

	local function wedge(size: Vector3, frame: CFrame)
		local part = Instance.new("WedgePart")
		part.Name = triangle.Group
		part.Anchored = true
		part.CanTouch = false
		part.CanCollide = triangle.Collide
		part.CanQuery = triangle.Collide
		part.CastShadow = false
		part.Color = Color3.fromHex(triangle.Color)
		part.Material = (Enum.Material :: any)[triangle.Material] :: Enum.Material
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Size = size
		part.CFrame = frame + sink
		part.Parent = parent
	end
	local first = math.abs(ab:Dot(back))
	local second = math.abs(ac:Dot(back))
	if first > 0.05 then
		wedge(Vector3.new(triangle.Thickness, height, first), CFrame.fromMatrix((a + b) / 2, right, up, back))
	end
	if second > 0.05 then
		wedge(
			Vector3.new(triangle.Thickness, height, second),
			CFrame.fromMatrix((a + c) / 2, -right, up, -back)
		)
	end
end

return Triangles

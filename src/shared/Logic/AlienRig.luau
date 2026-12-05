--!strict
-- Corpo de cada espécie como lista de peças, em unidades do raio do alien: o chão fica em y = -1,
-- a frente é -Z. O corpo é a própria peça "Alien" (um elipsoide); o resto são peças presas a ele
-- por juntas, que o cliente anima (Logic/AlienAnimation). A família vem de Species.Rig.

export type Vec = { number }

export type Kind =
	"Eye"
	| "Pupil"
	| "Shine"
	| "Cheek"
	| "Mouth"
	| "Leg"
	| "Foot"
	| "Arm"
	| "Tentacle"
	| "Antenna"
	| "Wing"
	| "Tail"
	| "Orbit"
	| "Deco"

export type Piece = {
	Kind: Kind,
	-- Ordem dentro do mesmo tipo (defasa a animação) e lado (-1 esquerda, 1 direita, 0 meio).
	Index: number,
	Side: number,
	-- Ponto da junta no corpo e centro da peça em relação a ele.
	Pivot: Vec,
	Offset: Vec,
	Size: Vec,
	-- Graus.
	Turn: Vec,
	Shape: "Ellipsoid" | "Block",
	-- "Skin", "Dark", "Light" (acompanham o corpo e a mutação) ou uma cor "#RRGGBB".
	Color: string,
	Neon: boolean,
}

export type Rig = {
	-- Semi-eixos do corpo e altura do centro dele.
	Body: Vec,
	Lift: number,
	Pieces: { Piece },
	-- Cor própria do corpo no lugar da cor da raridade (que segue no letreiro).
	Tint: string?,
}

type Options = {
	Index: number?,
	Side: number?,
	Offset: Vec?,
	Turn: Vec?,
	Block: boolean?,
	Neon: boolean?,
}

local WHITE = "#FFFFFF"
local BLACK = "#141420"

local function piece(kind: Kind, pivot: Vec, size: Vec, color: string, options: Options?): Piece
	local chosen: Options = options or {}
	return {
		Kind = kind,
		Index = chosen.Index or 1,
		Side = chosen.Side or 0,
		Pivot = pivot,
		Offset = chosen.Offset or { 0, 0, 0 },
		Size = size,
		Turn = chosen.Turn or { 0, 0, 0 },
		Shape = if chosen.Block then "Block" else "Ellipsoid",
		Color = color,
		Neon = chosen.Neon == true,
	}
end

local function rig(body: Vec, lift: number): Rig
	return { Body = body, Lift = lift, Pieces = {} }
end

local function add(target: Rig, ...: Piece)
	for _, item in { ... } do
		table.insert(target.Pieces, item)
	end
end

-- z da superfície da frente do corpo na altura e afastamento dados.
local function front(target: Rig, x: number, y: number): number
	local body = target.Body
	local rest = 1 - (x / body[1]) ^ 2 - ((y - target.Lift) / body[2]) ^ 2
	return -body[3] * math.sqrt(math.max(rest, 0.05))
end

local function eye(target: Rig, x: number, y: number, size: number, index: number, iris: string?)
	local side = if x < 0 then -1 elseif x > 0 then 1 else 0
	local z = front(target, x, y)
	add(
		target,
		piece("Eye", { x, y, z }, { size, size * 1.1, size * 0.6 }, WHITE, { Index = index, Side = side }),
		piece(
			"Pupil",
			{ x * 0.96, y, z - size * 0.28 },
			{ size * 0.5, size * 0.6, size * 0.22 },
			iris or BLACK,
			{ Index = index, Side = side, Neon = iris ~= nil }
		)
	)
end

local function eyes(target: Rig, apart: number, y: number, size: number, iris: string?)
	eye(target, -apart, y, size, 1, iris)
	eye(target, apart, y, size, 2, iris)
end

local function mouth(target: Rig, y: number, width: number)
	add(target, piece("Mouth", { 0, y, front(target, 0, y) }, { width, 0.1, 0.1 }, BLACK))
end

local function antenna(target: Rig, x: number, height: number, tip: string, index: number)
	local side = if x < 0 then -1 elseif x > 0 then 1 else 0
	local top = target.Lift + target.Body[2] * 0.85
	local turn = { 0, 0, -x * 50 }
	add(
		target,
		piece("Antenna", { x, top, 0 }, { 0.09, height, 0.09 }, "Dark", {
			Index = index,
			Side = side,
			Offset = { x * 0.2, height / 2, 0 },
			Turn = turn,
		}),
		piece("Antenna", { x, top, 0 }, { 0.26, 0.26, 0.26 }, tip, {
			Index = index,
			Side = side,
			Offset = { x * 0.4, height, 0 },
			Neon = true,
		})
	)
end

-- Perna que vai do corpo ao chão, com pé.
local function leg(target: Rig, x: number, z: number, hip: number, thick: number, index: number)
	local side = if x < 0 then -1 else 1
	local length = hip + 1
	add(
		target,
		piece("Leg", { x, hip, z }, { thick, length, thick }, "Dark", {
			Index = index,
			Side = side,
			Offset = { 0, -length / 2, 0 },
		}),
		piece("Foot", { x, hip, z }, { thick * 1.5, 0.22, thick * 2 }, "Skin", {
			Index = index,
			Side = side,
			Offset = { 0, -length + 0.11, -thick * 0.35 },
		})
	)
end

local function arm(target: Rig, side: number, y: number, thick: number, length: number, fist: number)
	local x = side * (target.Body[1] * 0.9)
	local lean = side * 22
	add(
		target,
		piece("Arm", { x, y, 0 }, { thick, length, thick }, "Skin", {
			Side = side,
			Offset = { side * length * 0.18, -length * 0.45, 0 },
			Turn = { 0, 0, lean },
		}),
		piece("Arm", { x, y, 0 }, { fist, fist, fist }, "Dark", {
			Side = side,
			Offset = { side * length * 0.36, -length * 0.88, 0 },
		})
	)
end

-- Gelatina: baixa e larga, anda aos pulos.
local function blob(): Rig
	local target = rig({ 1.05, 0.82, 1 }, -0.18)
	eyes(target, 0.33, 0.05, 0.42)
	mouth(target, -0.4, 0.42)
	add(
		target,
		piece("Deco", { -0.55, -0.82, -0.3 }, { 0.55, 0.3, 0.55 }, "Skin", { Index = 1, Side = -1 }),
		piece("Deco", { 0.6, -0.84, 0.25 }, { 0.5, 0.28, 0.5 }, "Skin", { Index = 2, Side = 1 })
	)
	return target
end

local function biped(): Rig
	local target = rig({ 0.82, 0.78, 0.75 }, 0.16)
	leg(target, -0.36, 0, -0.42, 0.24, 1)
	leg(target, 0.36, 0, -0.42, 0.24, 2)
	arm(target, -1, 0.18, 0.2, 0.75, 0.3)
	arm(target, 1, 0.18, 0.2, 0.75, 0.3)
	return target
end

-- Quadrúpede: comprido, rasteiro e rápido.
local function beast(): Rig
	local target = rig({ 0.72, 0.58, 0.98 }, -0.08)
	leg(target, -0.45, -0.55, -0.4, 0.22, 1)
	leg(target, 0.45, -0.55, -0.4, 0.22, 2)
	leg(target, -0.45, 0.55, -0.4, 0.22, 3)
	leg(target, 0.45, 0.55, -0.4, 0.22, 4)
	return target
end

-- Inseto: seis patas, antenas e asas que zumbem.
local function bug(): Rig
	local target = rig({ 0.72, 0.58, 0.85 }, -0.12)
	local index = 0
	for _, z in { -0.45, 0.05, 0.55 } do
		for _, side in { -1, 1 } do
			index += 1
			add(
				target,
				piece("Leg", { side * 0.55, -0.35, z }, { 0.13, 0.85, 0.13 }, "Dark", {
					Index = index,
					Side = side,
					Offset = { side * 0.25, -0.28, 0 },
					Turn = { 0, 0, side * 42 },
				})
			)
		end
	end
	return target
end

-- Polvo: tentáculos em roda por baixo.
local function tentacle(lift: number): Rig
	local target = rig({ 0.85, 0.8, 0.85 }, lift)
	local reach = lift - 0.45 + 1
	for index = 1, 6 do
		local angle = (index - 0.5) / 6 * 2 * math.pi
		local x, z = math.cos(angle), math.sin(angle)
		add(
			target,
			piece(
				"Tentacle",
				{ x * 0.5, lift - 0.45, z * 0.5 },
				{ 0.26, reach, 0.26 },
				if index % 2 == 0 then "Skin" else "Dark",
				{
					Index = index,
					Side = if x < 0 then -1 else 1,
					Offset = { x * 0.3, -reach * 0.42, z * 0.3 },
					Turn = { -z * 34, 0, x * 34 },
				}
			)
		)
	end
	return target
end

-- Brutamontes: ombros largos, punhos enormes, pernas curtas.
local function brute(): Rig
	local target = rig({ 0.98, 0.8, 0.78 }, 0.14)
	leg(target, -0.45, 0.05, -0.42, 0.34, 1)
	leg(target, 0.45, 0.05, -0.42, 0.34, 2)
	arm(target, -1, 0.35, 0.34, 0.95, 0.58)
	arm(target, 1, 0.35, 0.34, 0.95, 0.58)
	eyes(target, 0.24, 0.36, 0.25)
	add(
		target,
		piece("Deco", { 0, 0.56, front(target, 0, 0.5) }, { 0.8, 0.13, 0.2 }, "Dark", { Block = true }),
		piece("Mouth", { 0, -0.06, front(target, 0, -0.06) }, { 0.62, 0.16, 0.12 }, BLACK)
	)
	return target
end

local function orbit(target: Rig, count: number, radius: number, y: number, size: number, color: string)
	for index = 1, count do
		local angle = index / count * 2 * math.pi
		add(
			target,
			piece("Orbit", { 0, y, 0 }, { size, size, size }, color, {
				Index = index,
				Offset = { math.cos(angle) * radius, 0, math.sin(angle) * radius },
				Neon = true,
			})
		)
	end
end

-- Espectro: sem pernas, cauda que ondula e mãos soltas.
local function ghost(): Rig
	local target = rig({ 0.74, 0.86, 0.7 }, 0.24)
	local sizes = { 0.8, 0.52, 0.3 }
	local heights = { -0.45, -0.72, -0.9 }
	for index, size in sizes do
		add(
			target,
			piece("Tail", { 0, heights[index], index * 0.14 }, { size, size * 0.6, size }, "Skin", {
				Index = index,
			})
		)
	end
	for _, side in { -1, 1 } do
		add(target, piece("Arm", { side * 0.98, 0.1, -0.15 }, { 0.32, 0.4, 0.32 }, "Dark", { Side = side }))
	end
	return target
end

local builders: { [string]: () -> Rig } = {}

-- Olho fofo: grande, quase todo pupila, com dois brilhos.
local function cuteEye(target: Rig, x: number, y: number, size: number, index: number)
	local side = if x < 0 then -1 else 1
	local z = front(target, x, y)
	local pupil = z - size * 0.28
	local options = { Index = index, Side = side }
	add(
		target,
		piece("Eye", { x, y, z }, { size, size * 1.12, size * 0.6 }, WHITE, options),
		piece(
			"Pupil",
			{ x * 0.97, y - size * 0.02, pupil },
			{ size * 0.78, size * 0.9, size * 0.32 },
			BLACK,
			options
		),
		piece(
			"Shine",
			{ x * 0.97 + size * 0.15, y + size * 0.2, pupil - size * 0.14 },
			{ size * 0.3, size * 0.32, size * 0.14 },
			WHITE,
			{ Index = index, Side = side, Neon = true }
		),
		piece(
			"Shine",
			{ x * 0.97 - size * 0.14, y - size * 0.2, pupil - size * 0.14 },
			{ size * 0.13, size * 0.13, size * 0.08 },
			WHITE,
			{ Index = index, Side = side, Neon = true }
		)
	)
end

-- Piloto do visual fofo.
builders.Zorp = function()
	local target = rig({ 1.05, 0.9, 1 }, -0.1)
	target.Tint = "#B9F0A0"
	cuteEye(target, -0.4, 0, 0.5, 1)
	cuteEye(target, 0.4, 0, 0.5, 2)
	for _, side in { -1, 1 } do
		add(
			target,
			piece(
				"Cheek",
				{ side * 0.66, -0.34, front(target, side * 0.66, -0.34) },
				{ 0.36, 0.22, 0.1 },
				"#FF7FAA",
				{
					Side = side,
					Turn = { 0, -side * 40, 0 },
				}
			),
			piece("Foot", { side * 0.46, -0.86, -0.5 }, { 0.44, 0.28, 0.54 }, "#FFB7A1", {
				Index = if side < 0 then 1 else 2,
				Side = side,
			})
		)
	end
	local lips = front(target, 0, -0.34)
	add(
		target,
		piece("Mouth", { 0, -0.34, lips }, { 0.26, 0.18, 0.1 }, "#5A2438"),
		piece("Mouth", { 0, -0.39, lips - 0.035 }, { 0.16, 0.07, 0.07 }, "#FF7A9C"),
		piece("Deco", { 0, -0.66, front(target, 0, -0.66) + 0.1 }, { 0.92, 0.38, 0.3 }, "Light")
	)
	antenna(target, 0, 0.55, "#FFE45E", 1)
	return target
end

builders.Pipoco = function()
	local target = blob()
	local lumps = { { -0.4, 0.58, 0.05 }, { 0.12, 0.72, -0.05 }, { 0.5, 0.5, 0.2 } }
	for index, at in lumps do
		add(target, piece("Deco", at, { 0.5, 0.46, 0.5 }, "#FFF3C4", { Index = index }))
	end
	return target
end

builders.Ozzo = function()
	local target = beast()
	eyes(target, 0.27, 0.12, 0.32)
	mouth(target, -0.24, 0.3)
	for _, side in { -1, 1 } do
		add(
			target,
			piece("Antenna", { side * 0.35, 0.38, -0.45 }, { 0.16, 0.55, 0.1 }, "Light", {
				Side = side,
				Offset = { side * 0.1, 0.22, 0 },
				Turn = { 0, 0, -side * 25 },
			})
		)
	end
	add(
		target,
		piece(
			"Tail",
			{ 0, 0, 0.92 },
			{ 0.18, 0.18, 0.75 },
			"Dark",
			{ Offset = { 0, 0.12, 0.3 }, Turn = { -22, 0, 0 } }
		)
	)
	return target
end

builders.Blib = function()
	local target = bug()
	eyes(target, 0.3, 0.02, 0.38)
	antenna(target, -0.25, 0.5, "#7CFFD2", 1)
	antenna(target, 0.25, 0.5, "#7CFFD2", 2)
	for _, side in { -1, 1 } do
		add(
			target,
			piece("Wing", { side * 0.3, 0.38, 0.25 }, { 0.8, 0.06, 0.5 }, "#DDF6FF", {
				Side = side,
				Offset = { side * 0.42, 0.06, 0.15 },
				Turn = { 0, -side * 22, side * 18 },
			})
		)
	end
	return target
end

builders.Glub = function()
	local target = biped()
	eyes(target, 0.28, 0.42, 0.33)
	mouth(target, 0.02, 0.5)
	add(
		target,
		piece("Deco", { 0, -0.12, -0.52 }, { 0.82, 0.62, 0.42 }, "Light"),
		piece("Deco", { 0, 0.98, 0.1 }, { 0.14, 0.4, 0.55 }, "Dark")
	)
	return target
end

builders.FritzAntena = function()
	local target = biped()
	eyes(target, 0.27, 0.34, 0.35)
	mouth(target, -0.04, 0.34)
	antenna(target, -0.3, 0.72, "#FF5CD6", 1)
	antenna(target, 0.3, 0.72, "#5CF2FF", 2)
	return target
end

builders.MimiTentaculo = function()
	local target = tentacle(0.1)
	eyes(target, 0.3, 0.24, 0.38)
	mouth(target, -0.16, 0.26)
	add(
		target,
		piece("Deco", { 0.42, 0.82, 0 }, { 0.5, 0.22, 0.22 }, "#FF6FB5", { Side = 1, Turn = { 0, 0, 25 } }),
		piece("Deco", { 0.42, 0.82, 0 }, { 0.18, 0.26, 0.24 }, "#FFB3DA", { Side = 1 })
	)
	return target
end

builders.Cerebrox = function()
	local target = tentacle(0.18)
	eye(target, 0, 0.16, 0.58, 1, "#B517FF")
	local folds = { { -0.34, 0.86, -0.2 }, { 0.34, 0.86, -0.2 }, { -0.32, 0.9, 0.3 }, { 0.32, 0.9, 0.3 } }
	for index, at in folds do
		add(target, piece("Deco", at, { 0.68, 0.46, 0.62 }, "#FF8FB8", { Index = index }))
	end
	return target
end

builders.Glorbo = function()
	local target = brute()
	add(target, piece("Deco", { 0, 0.98, -0.1 }, { 0.24, 0.6, 0.24 }, "#FFF1D6", { Turn = { -18, 0, 0 } }))
	return target
end

builders.Bonk = function()
	local target = brute()
	add(
		target,
		piece("Deco", { 0, 0.84, -0.05 }, { 1.15, 0.5, 1 }, "#8A93A6"),
		piece("Deco", { 0, 1.12, -0.05 }, { 0.24, 0.24, 0.24 }, "#FF5A3C", { Neon = true })
	)
	return target
end

builders.Gorbul = function()
	local target = brute()
	for _, side in { -1, 1 } do
		add(
			target,
			piece("Deco", { side * 0.3, -0.12, -0.76 }, { 0.13, 0.38, 0.13 }, "#FFF1D6", {
				Side = side,
				Turn = { 0, 0, -side * 14 },
			})
		)
	end
	for index = 1, 2 do
		add(
			target,
			piece("Deco", { 0, 1 - index * 0.28, 0.2 + index * 0.22 }, { 0.2, 0.46, 0.2 }, "Dark", {
				Index = index,
				Turn = { 20 + index * 18, 0, 0 },
			})
		)
	end
	return target
end

builders.Sputnik = function()
	local target = rig({ 0.72, 0.72, 0.72 }, 0.12)
	eye(target, 0, 0.18, 0.56, 1, "#2EA8FF")
	local index = 0
	for _, side in { -1, 1 } do
		for _, up in { -1, 1 } do
			index += 1
			add(
				target,
				piece("Antenna", { side * 0.4, 0.12 + up * 0.35, 0.4 }, { 0.07, 0.07, 1.15 }, "#D8DEE9", {
					Index = index,
					Side = side,
					Offset = { side * 0.22, up * 0.2, 0.45 },
					Turn = { -up * 20, side * 24, 0 },
				})
			)
		end
	end
	add(target, piece("Deco", { 0, 0.12, 0 }, { 1.56, 0.16, 1.56 }, "#D8DEE9"))
	orbit(target, 1, 1.05, 0.55, 0.2, "#FF4D4D")
	return target
end

builders.ReiQuasar = function()
	local target = rig({ 0.8, 0.8, 0.76 }, 0.1)
	eyes(target, 0.28, 0.24, 0.33, "#FF9D00")
	mouth(target, -0.18, 0.36)
	add(target, piece("Deco", { 0, 0.9, 0 }, { 0.92, 0.22, 0.92 }, "#FFC62E", { Neon = true }))
	local spikes = { { -0.32, 0, -0.1 }, { 0, 0, -0.32 }, { 0.32, 0, -0.1 }, { 0, 0, 0.32 } }
	for index, at in spikes do
		add(
			target,
			piece(
				"Deco",
				{ at[1], 1.14, at[3] },
				{ 0.18, 0.4, 0.18 },
				"#FFC62E",
				{ Index = index, Neon = true }
			)
		)
	end
	orbit(target, 4, 1.25, -0.35, 0.26, "#FFE9A3")
	return target
end

builders.Abduktor = function()
	local target = rig({ 0.66, 0.68, 0.66 }, 0.16)
	eyes(target, 0.24, 0.42, 0.3, "#39FF88")
	add(
		target,
		piece("Deco", { 0, -0.12, 0 }, { 2.3, 0.34, 2.3 }, "#AEB7C9"),
		piece("Deco", { 0, -0.42, 0 }, { 1.1, 0.4, 1.1 }, "Dark"),
		piece("Deco", { 0, -0.68, 0 }, { 0.42, 0.18, 0.42 }, "#39FF88", { Neon = true })
	)
	orbit(target, 6, 1.12, -0.1, 0.2, "#FFF36B")
	return target
end

builders.Xyron = function()
	local target = ghost()
	eyes(target, 0.26, 0.46, 0.32, "#00E5FF")
	for _, side in { -1, 1 } do
		add(
			target,
			piece("Deco", { side * 0.42, 0.98, 0 }, { 0.16, 0.62, 0.16 }, "Dark", {
				Side = side,
				Turn = { 0, 0, -side * 28 },
			})
		)
	end
	return target
end

builders.Null = function()
	local target = ghost()
	eye(target, 0, 0.36, 0.44, 1, "#FF2D55")
	orbit(target, 5, 1.2, 0.3, 0.24, "#FFFFFF")
	return target
end

local AlienRig = {}

local built: { [string]: Rig } = {}

function AlienRig.Get(speciesId: string): Rig?
	local cached = built[speciesId]
	if cached then
		return cached
	end
	local builder = builders[speciesId]
	if not builder then
		return nil
	end
	local result = builder()
	built[speciesId] = result
	return result
end

return AlienRig

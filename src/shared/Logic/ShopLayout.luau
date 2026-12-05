--!strict
-- As lojas dos mercadores como listas de peças (puro). Coordenadas da loja: chão em y = 0, frente
-- em -Z, mercador atrás do balcão. Cada uma tem a cara do dono e do que ele negocia.

export type Triple = { number }

export type Piece = {
	Name: string,
	Shape: "Block" | "Ball" | "Cylinder",
	-- Cylinder deita no eixo X, como no Roblox.
	Size: Triple,
	At: Triple,
	-- Graus, na ordem de CFrame.Angles.
	Turn: Triple,
	Color: string,
	Material: "Plastic" | "Neon" | "Wood" | "Metal" | "Glass" | "Fabric",
	Alpha: number,
	-- Barra o jogador.
	Solid: boolean,
	-- Movimento no cliente: "Swing", "Float", "Spin" ou "Pulse".
	Motion: string?,
	-- Peças do mesmo grupo se mexem juntas, em torno do mesmo ponto.
	Group: string?,
	Pivot: Triple?,
}

export type Shop = {
	Pieces: { Piece },
	-- Onde o mercador atende: pés, atrás do balcão.
	Keeper: Triple,
	-- Redomas para figuras de aliens (só o Colecionador).
	Displays: { Triple },
	-- Centro do losango no alto da torre, de onde sobe o facho.
	Beacon: Triple,
}

type Extra = {
	Turn: Triple?,
	Material: any,
	Alpha: number?,
	Solid: boolean?,
	Motion: string?,
	Group: string?,
	Pivot: Triple?,
}

-- Meio diâmetro do terreno plano reservado a cada loja (Config/Map.Relief.StallRadius).
local FLOOR = 0.4

-- Altura do prato da torre e quanto o losango fica acima dele.
local TOWER_TOP = 20
local CRADLE = 2.4

local ShopLayout = {}
ShopLayout.Floor = FLOOR
ShopLayout.Ids = { "Sucateiro", "Cometa", "Colecionador", "Cosmico" }

local function builder()
	local pieces: { Piece } = {}
	local function add(name: string, shape: any, size: Triple, at: Triple, color: string, extra: Extra?)
		local options: any = extra or {}
		table.insert(pieces, {
			Name = name,
			Shape = shape,
			Size = size,
			At = at,
			Turn = options.Turn or { 0, 0, 0 },
			Color = color,
			Material = options.Material or "Plastic",
			Alpha = options.Alpha or 0,
			Solid = options.Solid == true,
			Motion = options.Motion,
			Group = options.Group,
			Pivot = options.Pivot,
		})
	end
	local kit = {}
	function kit.block(name: string, size: Triple, at: Triple, color: string, extra: Extra?)
		add(name, "Block", size, at, color, extra)
	end
	function kit.ball(name: string, diameter: number, at: Triple, color: string, extra: Extra?)
		add(name, "Ball", { diameter, diameter, diameter }, at, color, extra)
	end
	-- Disco ou poste em pé: o cilindro do Roblox é virado para o eixo Y.
	function kit.post(
		name: string,
		diameter: number,
		height: number,
		at: Triple,
		color: string,
		extra: Extra?
	)
		local options: any = if extra then table.clone(extra :: any) else {}
		options.Turn = options.Turn or { 0, 0, 90 }
		add(name, "Cylinder", { height, diameter, diameter }, at, color, options)
	end
	-- Cilindro com o eixo escolhido em Turn.
	function kit.tube(
		name: string,
		diameter: number,
		length: number,
		at: Triple,
		color: string,
		extra: Extra?
	)
		add(name, "Cylinder", { length, diameter, diameter }, at, color, extra)
	end
	-- Aro de blocos no plano deitado ("Flat") ou em pé de frente ("Front").
	function kit.ring(
		name: string,
		radius: number,
		thick: number,
		count: number,
		center: Triple,
		color: string,
		plane: "Flat" | "Front",
		extra: Extra?
	)
		local length = radius * math.pi * 2 / count * 1.06
		for index = 1, count do
			local angle = index / count * math.pi * 2
			local degrees = math.deg(angle)
			local options: any = if extra then table.clone(extra :: any) else {}
			if plane == "Flat" then
				options.Turn = { 0, -degrees, 0 }
				add(name, "Block", { thick, thick, length }, {
					center[1] + math.cos(angle) * radius,
					center[2],
					center[3] + math.sin(angle) * radius,
				}, color, options)
			else
				options.Turn = { 0, 0, degrees }
				add(name, "Block", { thick, length, thick }, {
					center[1] + math.cos(angle) * radius,
					center[2] + math.sin(angle) * radius,
					center[3],
				}, color, options)
			end
		end
	end
	return kit, pieces
end

-- O prato no alto da torre, com quatro garras em volta do losango.
local function cradle(kit: any, z: number, dish: string, claw: string, glow: string)
	kit.post("Dish", 3.4, 0.5, { 0, TOWER_TOP, z }, dish, { Material = "Metal" })
	kit.ring(
		"DishGlow",
		1.8,
		0.24,
		12,
		{ 0, TOWER_TOP + 0.3, z },
		glow,
		"Flat",
		{ Material = "Neon", Motion = "Pulse" }
	)
	for _, side in { -1, 1 } do
		kit.block("Claw", { 0.35, 2.6, 0.35 }, { side * 2.05, TOWER_TOP + 1.3, z }, claw, {
			Turn = { 0, 0, side * -14 },
			Material = "Metal",
		})
		kit.block("Claw", { 0.35, 2.6, 0.35 }, { 0, TOWER_TOP + 1.3, z + side * 2.05 }, claw, {
			Turn = { side * 14, 0, 0 },
			Material = "Metal",
		})
	end
end

-- Zé Sucata: torre de ferro-velho em treliça, com pneus e uma antena de prato.
local function scrapTower(kit: any, z: number)
	local rust, zinc, yellow, dark = "#A8522A", "#8C97A0", "#FFCD28", "#3E3A38"
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			kit.block(
				"TowerLeg",
				{ 0.45, TOWER_TOP, 0.45 },
				{ sx * 1.15, TOWER_TOP / 2, z + sz * 1.15 },
				rust,
				{
					Turn = { -sz * 2.6, 0, sx * 2.6 },
					Material = "Metal",
					Solid = true,
				}
			)
		end
	end
	for level = 1, 4 do
		local y = level * 4
		local half = 1.6 - y * 0.045
		for _, side in { -1, 1 } do
			kit.block(
				"TowerBar",
				{ half * 2, 0.25, 0.25 },
				{ 0, y, z + side * half },
				yellow,
				{ Material = "Metal" }
			)
			kit.block(
				"TowerBar",
				{ 0.25, 0.25, half * 2 },
				{ side * half, y, z },
				yellow,
				{ Material = "Metal" }
			)
		end
		kit.block("TowerBrace", { 0.18, 4.6, 0.18 }, { 0, y - 2, z - half - 0.05 }, zinc, {
			Turn = { 0, 0, if level % 2 == 0 then 34 else -34 },
			Material = "Metal",
		})
	end
	for index = 0, 2 do
		kit.post("TowerTire", 3.4 - index * 0.3, 0.7, { 0, 0.4 + index * 0.72, z }, "#26242A", {})
	end
	kit.tube(
		"TowerDish",
		2.6,
		0.3,
		{ 1.9, 14.5, z - 0.4 },
		zinc,
		{ Turn = { 0, 40, 18 }, Material = "Metal" }
	)
	kit.tube(
		"TowerFeed",
		0.25,
		1.2,
		{ 2.4, 14.7, z - 0.9 },
		dark,
		{ Turn = { 0, 40, 18 }, Material = "Metal" }
	)
	cradle(kit, z, dark, rust, "#FF9F1C")
end

-- Dona Cometa: farol listrado, com aletas de foguete.
local function stripedTower(kit: any, z: number)
	local pink, cream, gold, teal = "#FF78BE", "#F5E8CD", "#FFD21F", "#148CAA"
	kit.post("TowerBase", 4.2, 1, { 0, 0.5, z }, teal, { Solid = true })
	local count = 8
	local height = (TOWER_TOP - 1) / count
	for index = 0, count - 1 do
		kit.post(
			"TowerStripe",
			2.7 - index * 0.19,
			height,
			{ 0, 1 + height * (index + 0.5), z },
			if index % 2 == 0 then pink else cream,
			{ Solid = index < 3 }
		)
	end
	for _, side in { -1, 1 } do
		kit.block("TowerFin", { 0.35, 4, 1.6 }, { side * 1.75, 2.8, z }, teal, { Turn = { 0, 0, side * 16 } })
	end
	for _, y in { 8, 14.6 } do
		kit.ring("TowerRing", 1.5, 0.22, 12, { 0, y, z }, gold, "Flat", { Material = "Neon" })
	end
	cradle(kit, z, teal, cream, gold)
end

-- Colecionador: obelisco escuro com cintas douradas e um olho verde.
local function obelisk(kit: any, z: number)
	local night, gold, green = "#17151F", "#E0B04A", "#39E58C"
	kit.block("TowerBase", { 3.8, 1, 3.8 }, { 0, 0.5, z }, night, { Solid = true })
	local bottom = 1
	for index, width in { 2.7, 2.2, 1.7 } do
		local height = (TOWER_TOP - 1) / 3
		kit.block(
			"TowerShaft",
			{ width, height, width },
			{ 0, bottom + height / 2, z },
			night,
			{ Solid = index == 1 }
		)
		kit.block(
			"TowerBand",
			{ width + 0.4, 0.45, width + 0.4 },
			{ 0, bottom + height, z },
			gold,
			{ Material = "Metal" }
		)
		kit.block(
			"TowerRune",
			{ 0.3, height * 0.6, 0.1 },
			{ 0, bottom + height / 2, z - width / 2 - 0.06 },
			green,
			{
				Material = "Neon",
				Motion = "Pulse",
			}
		)
		bottom += height
	end
	cradle(kit, z, night, gold, green)
end

-- Mercador Cósmico: agulha com cristais e anéis girando.
local function crystalSpire(kit: any, z: number)
	local purple, mint, violet, cyan, gold = "#5C2A96", "#96FFBE", "#B14DFF", "#59E8FF", "#FFD21F"
	kit.post("TowerBase", 3.6, 0.9, { 0, 0.55, z }, "#3A2A58", { Solid = true })
	kit.post(
		"TowerCore",
		0.9,
		TOWER_TOP - 1,
		{ 0, (TOWER_TOP + 1) / 2, z },
		purple,
		{ Material = "Metal", Solid = true }
	)
	for index, y in { 2.4, 6.2, 10, 13.8, 17.4 } do
		kit.block(
			"TowerCrystal",
			{ 1.7 - index * 0.16, 2.3, 1.7 - index * 0.16 },
			{ 0, y, z },
			if index % 2 == 0 then cyan else violet,
			{
				Turn = { 0, 45, 0 },
				Material = "Neon",
				Alpha = 0.15,
			}
		)
	end
	for index, y in { 8.1, 15.6 } do
		kit.ring("TowerRing", 1.9, 0.18, 12, { 0, y, z }, gold, "Flat", {
			Material = "Neon",
			Motion = "Spin",
			Group = `Tower{index}`,
			Pivot = { 0, y, z },
		})
	end
	cradle(kit, z, purple, mint, mint)
end

local function junkyard(): Shop
	local kit, pieces = builder()
	local block, post, tube, ball, ring = kit.block, kit.post, kit.tube, kit.ball, kit.ring
	local rust, zinc, dark, wood = "#A8522A", "#8C97A0", "#3E3A38", "#8A5F3C"
	local orange, yellow = "#FF9F1C", "#FFCD28"

	-- Chão de tábuas gastas.
	for index = -6, 6 do
		block(
			"Deck",
			{ 1.9, FLOOR, 12 },
			{ index * 2, FLOOR / 2, 0.5 },
			if index % 2 == 0 then "#6E5442" else "#7D604A",
			{
				Material = "Wood",
				Solid = true,
			}
		)
	end
	-- Postes tortos e telhado de zinco remendado.
	for _, spec in { { -8, -2.6, 9.4, 3 }, { 8, -2.6, 9.4, -4 }, { -8, 5.4, 11, -2 }, { 8, 5.4, 11, 2 } } do
		block("Post", { 0.7, spec[3], 0.7 }, { spec[1], spec[3] / 2, spec[2] }, wood, {
			Turn = { 0, 0, spec[4] },
			Material = "Wood",
			Solid = true,
		})
	end
	for index = 0, 8 do
		local x = -8.4 + index * 2.1
		block(
			"Roof",
			{ 2.2, 0.3, 10 },
			{ x, 10.3 + (index % 3) * 0.12, 1.4 },
			if index % 3 == 1 then rust else zinc,
			{
				Turn = { -10, 0, (index % 2) * 2 - 1 },
				Material = "Metal",
			}
		)
		block(
			"Ridge",
			{ 0.25, 0.35, 10 },
			{ x - 1.05, 10.55, 1.4 },
			dark,
			{ Turn = { -10, 0, 0 }, Material = "Metal" }
		)
	end
	block(
		"Patch",
		{ 3, 0.2, 2.6 },
		{ -3, 10.75, -0.5 },
		orange,
		{ Turn = { -10, 18, 0 }, Material = "Metal" }
	)
	block("Patch", { 2.2, 0.2, 2 }, { 5, 11.2, 3 }, "#4E8C8A", { Turn = { -10, -25, 0 }, Material = "Metal" })

	-- Balcão: tábuas sobre tambores, com uma porta de carro na frente.
	for _, x in { -3.6, 3.6 } do
		post("Drum", 2.2, 2.2, { x, FLOOR + 1.1, -3 }, rust, { Material = "Metal", Solid = true })
		post("DrumBand", 2.35, 0.2, { x, FLOOR + 1.5, -3 }, dark, { Material = "Metal" })
	end
	block("Counter", { 9.6, 0.5, 2.4 }, { 0, 2.85, -3 }, wood, { Material = "Wood", Solid = true })
	block(
		"CarDoor",
		{ 4.6, 2.1, 0.3 },
		{ 0, 1.5, -4 },
		"#C8463C",
		{ Turn = { 0, 0, -3 }, Material = "Metal", Solid = true }
	)
	block(
		"CarWindow",
		{ 2.6, 0.7, 0.1 },
		{ -0.3, 2.05, -4.18 },
		"#9FD8E8",
		{ Turn = { 0, 0, -3 }, Material = "Glass" }
	)
	block("Handle", { 0.7, 0.18, 0.15 }, { 1.4, 1.35, -4.2 }, zinc, { Material = "Metal" })
	for index = 1, 4 do
		post(
			"Coin",
			0.5,
			0.14 * index,
			{ -3.4 + index * 0.55, 3.1 + 0.07 * index, -3.3 },
			yellow,
			{ Material = "Metal" }
		)
	end

	-- Bigorna no toco.
	post("Stump", 1.8, 1.5, { 6, FLOOR + 0.75, 1.3 }, wood, { Material = "Wood", Solid = true })
	block("AnvilBase", { 1.2, 0.4, 0.9 }, { 6, 2.1, 1.3 }, dark, { Material = "Metal" })
	block("AnvilWaist", { 0.6, 0.5, 0.6 }, { 6, 2.5, 1.3 }, dark, { Material = "Metal" })
	block("AnvilTop", { 1.9, 0.5, 0.9 }, { 6, 2.95, 1.3 }, "#555B66", { Material = "Metal" })
	tube("AnvilHorn", 0.5, 0.9, { 4.75, 2.95, 1.3 }, "#555B66", { Material = "Metal" })
	ball("Glow", 0.4, { 6.3, 3.35, 1.3 }, "#FF7A1A", { Material = "Neon", Motion = "Pulse" })

	-- Bancada de ferramentas no fundo.
	block("Bench", { 7, 0.4, 1.8 }, { -1.5, 2.6, 5.6 }, wood, { Material = "Wood", Solid = true })
	for _, x in { -4.6, 1.6 } do
		block("BenchLeg", { 0.4, 2.2, 1.6 }, { x, FLOOR + 1.1, 5.6 }, dark, { Material = "Metal" })
	end
	block("Board", { 7, 3.2, 0.3 }, { -1.5, 5.4, 6.4 }, "#5C4433", { Material = "Wood" })
	for index = 0, 3 do
		local x = -4 + index * 1.7
		block(
			"Tool",
			{ 0.25, 1.8, 0.2 },
			{ x, 5.2, 6.15 },
			zinc,
			{ Turn = { 0, 0, index * 12 - 18 }, Material = "Metal" }
		)
		block(
			"ToolHead",
			{ 0.9, 0.45, 0.35 },
			{ x - (index * 12 - 18) / 70, 6.1, 6.15 },
			if index % 2 == 0 then orange else dark,
			{
				Material = "Metal",
			}
		)
	end
	block("Vise", { 0.8, 0.6, 0.8 }, { 1, 3.1, 5.4 }, "#2F7FB5", { Material = "Metal" })

	-- Pilha de sucata à esquerda.
	-- tamanho (3), posição (3), giros (2) e cor.
	local junk: { { any } } = {
		{ 2.6, 1.4, 2, -10.4, 1, 3, 20, 12, rust },
		{ 2, 1.2, 1.6, -9.4, 2, 4, -30, -18, zinc },
		{ 1.4, 2.4, 0.5, -11.4, 2.4, 3.6, 10, 35, "#4E8C8A" },
		{ 3.2, 0.4, 0.4, -9.8, 3, 3, 40, 24, dark },
		{ 1.2, 1.2, 1.2, -10.6, 2.6, 2.2, 35, 40, orange },
		{ 0.5, 3.4, 0.5, -11.8, 2.8, 4.4, 0, -28, zinc },
		{ 1.8, 0.9, 1.8, -9.2, 0.85, 1.6, 55, 4, "#C8463C" },
	}
	for _, spec in junk do
		block("Junk", { spec[1], spec[2], spec[3] }, {
			spec[4],
			spec[5],
			spec[6],
		}, spec[9], { Turn = { 0, spec[7], spec[8] }, Material = "Metal", Solid = true })
	end
	tube("Pipe", 0.7, 4.2, { -9.6, 3.4, 4.6 }, zinc, { Turn = { 0, 30, 38 }, Material = "Metal" })
	-- Engrenagens: x, y, z, raio e cor.
	local gears: { { any } } = {
		{ -10.2, 4.4, 2.6, 1.1, orange },
		{ -7.6, 6.2, 6.4, 0.8, yellow },
		{ 4.2, 5.6, 6.2, 1.3, zinc },
	}
	for _, gear in gears do
		local x, y, z, radius, color = gear[1], gear[2], gear[3], gear[4], gear[5]
		tube("Gear", radius * 1.7, 0.45, { x, y, z }, color, { Turn = { 0, 90, 0 }, Material = "Metal" })
		ring("Tooth", radius, 0.42, 8, { x, y, z }, color, "Front", { Material = "Metal" })
		tube("Axle", radius * 0.5, 0.55, { x, y, z }, dark, { Turn = { 0, 90, 0 }, Material = "Metal" })
	end
	-- Pneus empilhados e tambores à direita.
	for index = 0, 3 do
		post(
			"Tire",
			2.8,
			0.8,
			{ 10.4 + (index % 2) * 0.2, 0.4 + index * 0.82, 3.4 },
			"#26242A",
			{ Solid = true }
		)
		post(
			"Hub",
			1.2,
			0.84,
			{ 10.4 + (index % 2) * 0.2, 0.4 + index * 0.82, 3.4 },
			zinc,
			{ Material = "Metal" }
		)
	end
	post("Barrel", 2.2, 2.8, { 9.4, 1.4, 6.2 }, "#2F7FB5", { Material = "Metal", Solid = true })
	post("Barrel", 2, 2.4, { 11.4, 1.2, 0.8 }, yellow, { Material = "Metal", Solid = true })

	-- Balança de pesar alien, na frente à direita.
	block("ScaleBase", { 3, 0.4, 3 }, { 9, 0.2, -5 }, dark, { Material = "Metal", Solid = true })
	block("ScalePan", { 2.6, 0.2, 2.6 }, { 9, 0.55, -5 }, zinc, { Material = "Metal" })
	block("ScalePole", { 0.35, 4.4, 0.35 }, { 10.3, 2.6, -4 }, dark, { Material = "Metal" })
	tube("Dial", 1.8, 0.35, { 10.3, 5.1, -4 }, "#F5E8CD", { Turn = { 0, 90, 0 } })
	ring("DialRim", 0.95, 0.22, 14, { 10.3, 5.1, -4.05 }, orange, "Front", { Material = "Metal" })
	block("Needle", { 0.12, 0.8, 0.08 }, { 10.12, 5.35, -4.22 }, "#C8463C", {
		Turn = { 0, 0, 30 },
		Motion = "Swing",
		Group = "Needle",
		Pivot = { 10.3, 5.1, -4.22 },
	})

	-- Guindaste de ímã com sucata pendurada.
	block("Mast", { 0.9, 15, 0.9 }, { -10.5, 7.5, -3.5 }, yellow, { Material = "Metal", Solid = true })
	block("Jib", { 6.4, 0.6, 0.6 }, { -7.8, 14.6, -3.5 }, yellow, { Material = "Metal" })
	block("Brace", { 4, 0.35, 0.35 }, { -9, 13.2, -3.5 }, dark, { Turn = { 0, 0, 42 }, Material = "Metal" })
	local hang: Extra = { Material = "Metal", Motion = "Swing", Group = "Magnet", Pivot = { -5, 14.4, -3.5 } }
	local function swung(extra: Extra): Extra
		local result: any = table.clone(hang :: any)
		for key, value in extra :: any do
			result[key] = value
		end
		return result
	end
	block("Chain", { 0.2, 5.8, 0.2 }, { -5, 11.4, -3.5 }, dark, hang)
	post("Magnet", 2.4, 0.8, { -5, 8.2, -3.5 }, "#C8463C", swung({}))
	post("MagnetCap", 1.2, 0.5, { -5, 8.8, -3.5 }, zinc, swung({}))
	block("Caught", { 1.6, 0.5, 0.9 }, { -5.2, 7.55, -3.4 }, rust, swung({ Turn = { 0, 25, 14 } }))
	tube("CaughtPipe", 0.35, 1.7, { -4.6, 7.4, -3.8 }, zinc, swung({ Turn = { 0, -20, -30 } }))

	-- Placa com uma chave inglesa.
	block(
		"SignBoard",
		{ 7.4, 2.2, 0.4 },
		{ 1.2, 12.3, -3.2 },
		"#5C4433",
		{ Turn = { 0, 0, -3 }, Material = "Wood" }
	)
	block(
		"Wrench",
		{ 4, 0.55, 0.3 },
		{ 1.2, 12.3, -3.5 },
		orange,
		{ Turn = { 0, 0, 14 }, Material = "Metal" }
	)
	for _, side in { -1, 1 } do
		ring(
			"Jaw",
			0.65,
			0.35,
			8,
			{ 1.2 + side * 2.2, 12.3 + side * 0.55, -3.5 },
			orange,
			"Front",
			{ Material = "Metal" }
		)
	end
	scrapTower(kit, 11)
	return { Pieces = pieces, Keeper = { 0, FLOOR, 0 }, Displays = {}, Beacon = { 0, TOWER_TOP + CRADLE, 11 } }
end

local function emporium(): Shop
	local kit, pieces = builder()
	local block, post, tube, ball, ring = kit.block, kit.post, kit.tube, kit.ball, kit.ring
	local teal, pink, cream, gold = "#148CAA", "#FF78BE", "#F5E8CD", "#FFD21F"
	local radio, navy = "#7CFF4F", "#2A2350"

	post("Deck", 20, FLOOR, { 0, FLOOR / 2, 0 }, navy, { Solid = true })
	ring("DeckRim", 10, 0.45, 40, { 0, 0.4, 0 }, pink, "Flat", { Material = "Neon" })
	post("Rug", 8, 0.1, { 0, 0.45, 0.4 }, teal, { Material = "Fabric" })

	-- Parede curva atrás, em gomos.
	for index = -4, 4 do
		local angle = math.rad(90 + index * 17)
		local x, z = math.cos(angle) * 8.6, math.sin(angle) * 8.6
		local turn = { 0, -index * -17, 0 }
		block(
			"Wall",
			{ 2.7, 7.6, 0.5 },
			{ x, 4.2, z },
			if index % 2 == 0 then teal else "#1B7F9B",
			{ Turn = turn, Solid = true }
		)
		block("Trim", { 2.75, 0.5, 0.7 }, { x, 8.2, z }, pink, { Turn = turn })
		ball("Bulb", 0.55, { x * 0.96, 8.7, z * 0.96 }, if index % 2 == 0 then gold else cream, {
			Material = "Neon",
			Motion = "Pulse",
		})
	end
	-- Prateleiras de potes de isca.
	for row, y in { 2.7, 4.9 } do
		for index = -3, 3 do
			if index ~= 0 or row == 1 then
				local angle = math.rad(90 + index * 17)
				local x, z = math.cos(angle) * 7.7, math.sin(angle) * 7.7
				local turn = { 0, index * 17, 0 }
				block("Shelf", { 2.5, 0.25, 1.4 }, { x, y, z }, cream, { Turn = turn })
				local glow = if (index + row) % 3 == 0
					then radio
					elseif (index + row) % 3 == 1 then pink
					else gold
				post("Jar", 1.15, 1.35, { x, y + 0.8, z }, "#BFEFFF", { Material = "Glass", Alpha = 0.55 })
				ball("Bait", 0.62, { x, y + 0.65, z }, glow, {
					Material = "Neon",
					Motion = "Float",
					Group = `Bait{row}{index}`,
					Pivot = { x, y + 0.65, z },
				})
				post("Lid", 1.25, 0.25, { x, y + 1.6, z }, pink)
			end
		end
	end
	-- Cúpula em andares com antena de estrela.
	local roof: Extra = {}
	post("Canopy", 15, 0.6, { 0, 10.4, 2.6 }, pink, roof)
	post("Canopy", 12, 0.9, { 0, 11.1, 2.6 }, cream, roof)
	post("Canopy", 8.4, 0.9, { 0, 12, 2.6 }, pink, roof)
	post("Canopy", 4.6, 0.8, { 0, 12.8, 2.6 }, cream, roof)
	ring("CanopyEdge", 7.5, 0.4, 30, { 0, 10.1, 2.6 }, gold, "Flat", { Material = "Neon" })
	for _, x in { -6.6, 6.6 } do
		post("Column", 0.7, 10, { x, 5.2, 1 }, cream, { Solid = true })
		ball("Knob", 1.1, { x, 10.1, -1 }, gold, { Material = "Neon" })
	end
	post("Antenna", 0.25, 2.2, { 0, 14.2, 2.6 }, cream)
	ball("Star", 1.2, { 0, 15.6, 2.6 }, gold, { Material = "Neon", Motion = "Pulse" })

	-- Cometa do letreiro, na frente da cúpula.
	ball("CometHead", 2.1, { -5.4, 13.4, -4 }, gold, { Material = "Neon", Motion = "Pulse" })
	for index = 1, 7 do
		local size = 1.7 - index * 0.19
		block(
			"CometTail",
			{ 1.5, size * 0.55, 0.4 },
			{ -4.5 + index * 1.05, 13.4 + index * 0.22, -4 },
			if index % 2 == 0 then pink else "#8CF5FF",
			{
				Turn = { 0, 0, 11 },
				Material = "Neon",
			}
		)
	end
	block("SignArm", { 0.3, 0.3, 3.8 }, { -5.2, 12, -2.4 }, cream)

	-- Balcão curvo em três pedaços, com caixa registradora.
	block("Counter", { 5.6, 2.4, 1.8 }, { 0, FLOOR + 1.2, -3.4 }, teal, { Solid = true })
	block("CounterTop", { 6, 0.35, 2.3 }, { 0, 3, -3.4 }, cream)
	for _, side in { -1, 1 } do
		block(
			"CounterWing",
			{ 3, 2.4, 1.8 },
			{ side * 4, FLOOR + 1.2, -2.7 },
			teal,
			{ Turn = { 0, side * 24, 0 }, Solid = true }
		)
		block("WingTop", { 3.3, 0.35, 2.3 }, { side * 4, 3, -2.7 }, cream, { Turn = { 0, side * 24, 0 } })
	end
	for index = -2, 2 do
		post("Dot", 0.7, 0.15, { index * 1.15, 1.7, -4.36 }, if index % 2 == 0 then pink else gold, {
			Turn = { 0, 90, 0 },
			Material = "Neon",
		})
	end
	block("Register", { 1.5, 0.8, 1 }, { 4, 3.55, -2.7 }, pink, { Turn = { 0, 24, 0 } })
	block(
		"Screen",
		{ 0.9, 0.5, 0.15 },
		{ 4.1, 4.2, -2.6 },
		"#8CF5FF",
		{ Turn = { -15, 24, 0 }, Material = "Neon" }
	)
	-- Pote grande de isca grátis no balcão.
	post("BigJar", 1.5, 1.7, { -3.8, 4, -2.8 }, "#BFEFFF", { Material = "Glass", Alpha = 0.5 })
	for index = 1, 5 do
		ball(
			"Candy",
			0.45,
			{ -3.8 + math.sin(index * 2.2) * 0.35, 3.4 + index * 0.2, -2.8 + math.cos(index * 2.2) * 0.35 },
			if index % 2 == 0 then pink else gold,
			{
				Material = "Neon",
			}
		)
	end
	post("BigLid", 1.65, 0.25, { -3.8, 5, -2.8 }, gold)

	-- Barril radioativo borbulhando.
	post("Drum", 3, 3.2, { 9.2, 2, -1 }, "#FFCD28", { Material = "Metal", Solid = true })
	for _, y in { 1, 3 } do
		post("Hoop", 3.2, 0.25, { 9.2, y, -1 }, "#26242A", { Material = "Metal" })
	end
	post("Ooze", 2.7, 0.2, { 9.2, 3.65, -1 }, radio, { Material = "Neon" })
	for index = 1, 3 do
		ball(
			"Bubble",
			0.3 + index * 0.14,
			{ 8.6 + index * 0.35, 4 + index * 0.45, -1 + (index - 2) * 0.4 },
			radio,
			{
				Material = "Neon",
				Motion = "Float",
				Group = `Bubble{index}`,
				Pivot = { 8.6 + index * 0.35, 4 + index * 0.45, -1 },
			}
		)
	end
	for index = 0, 2 do
		local angle = math.rad(90 + index * 120)
		block(
			"Trefoil",
			{ 0.7, 0.8, 0.12 },
			{ 9.2 + math.cos(angle) * 0.55, 2 + math.sin(angle) * 0.55, -2.56 },
			"#26242A",
			{
				Turn = { 0, 0, index * 120 },
			}
		)
	end
	-- Aquário de iscas vivas.
	block("TankStand", { 3.4, 1.6, 2.4 }, { -9.2, 1.2, -1 }, cream, { Solid = true })
	block("Tank", { 3.2, 2.8, 2.2 }, { -9.2, 3.4, -1 }, "#59D6FF", { Material = "Glass", Alpha = 0.6 })
	block("TankLid", { 3.4, 0.3, 2.4 }, { -9.2, 4.95, -1 }, pink)
	for index = 1, 4 do
		local x, y = -10.2 + index * 0.45, 2.5 + (index % 3) * 0.7
		ball(
			"Swimmer",
			0.45,
			{ x, y, -1 + (index % 2) * 0.5 - 0.25 },
			if index % 2 == 0 then gold else pink,
			{
				Material = "Neon",
				Motion = "Float",
				Group = `Swimmer{index}`,
				Pivot = { x, y, -1 },
			}
		)
	end
	-- Lanternas penduradas.
	for _, x in { -4.8, 4.8 } do
		local lantern: Extra = { Motion = "Swing", Group = `Lantern{x}`, Pivot = { x, 10, -3 } }
		block("Cord", { 0.12, 1.8, 0.12 }, { x, 9.1, -3 }, cream, lantern)
		local glow: any = table.clone(lantern :: any)
		glow.Material = "Neon"
		ball("Lantern", 1.2, { x, 7.7, -3 }, if x < 0 then pink else gold, glow)
	end
	tube("Rail", 0.2, 10.4, { 0, 10, -3 }, cream)
	stripedTower(kit, 11.2)
	return {
		Pieces = pieces,
		Keeper = { 0, FLOOR, -0.4 },
		Displays = {},
		Beacon = { 0, TOWER_TOP + CRADLE, 11.2 },
	}
end

local function gallery(): Shop
	local kit, pieces = builder()
	local block, post, tube, ball, ring = kit.block, kit.post, kit.tube, kit.ball, kit.ring
	local night, velvet, shade, gold = "#17151F", "#5A1030", "#3D0A22", "#E0B04A"
	local green, glass = "#39E58C", "#BFEFFF"

	block("Deck", { 24, FLOOR, 13 }, { 0, FLOOR / 2, 0.8 }, night, { Solid = true })
	block("Carpet", { 4.4, 0.12, 6 }, { 0, 0.06, -8.7 }, velvet, { Material = "Fabric" })
	for _, x in { -2.3, 2.3 } do
		block("CarpetEdge", { 0.25, 0.16, 6 }, { x, 0.08, -8.7 }, gold, { Material = "Metal" })
	end
	for _, x in { -11.8, 11.8 } do
		block("DeckEdge", { 0.35, 0.2, 13 }, { x, 0.45, 0.8 }, gold, { Material = "Metal" })
	end
	-- Cortinas de veludo em pregas.
	for index = -7, 7 do
		post(
			"Fold",
			1.5,
			11,
			{ index * 1.35, 5.9, 6.4 + (index % 2) * 0.4 },
			if index % 2 == 0 then velvet else shade,
			{
				Material = "Fabric",
				Solid = true,
			}
		)
	end
	for _, side in { -1, 1 } do
		for index = 0, 3 do
			post(
				"SideFold",
				1.4,
				11 - index * 0.2,
				{ side * (10.9 + (index % 2) * 0.35), 5.9, 5.4 - index * 1.1 },
				if index % 2 == 0 then shade else velvet,
				{
					Material = "Fabric",
				}
			)
		end
		ball("Tassel", 0.8, { side * 10.9, 6, 2 }, gold, { Material = "Metal" })
	end
	tube("Rod", 0.5, 22.6, { 0, 11.6, 6.4 }, gold, { Material = "Metal" })
	for _, x in { -11.4, 11.4 } do
		ball("RodEnd", 1, { x, 11.6, 6.4 }, gold, { Material = "Metal" })
	end
	for index = -6, 6 do
		ball(
			"Drape",
			1.5,
			{ index * 1.65, 11 - (index % 2) * 0.35, 5.9 },
			if index % 2 == 0 then velvet else shade,
			{
				Material = "Fabric",
			}
		)
	end

	-- Frontão com um olho verde.
	for _, x in { -6.4, 6.4 } do
		post("Pillar", 1, 9.4, { x, 5.1, -2.4 }, night, { Solid = true })
		for _, y in { 0.8, 9.6 } do
			post("PillarBand", 1.35, 0.45, { x, y, -2.4 }, gold, { Material = "Metal" })
		end
		ball("Flame", 0.75, { x, 10.4, -2.4 }, green, { Material = "Neon", Motion = "Pulse" })
	end
	block("Lintel", { 14, 1.2, 0.8 }, { 0, 12.4, -2.4 }, night)
	block("LintelEdge", { 14.4, 0.25, 1 }, { 0, 13.1, -2.4 }, gold, { Material = "Metal" })
	for _, side in { -1, 1 } do
		block(
			"Pediment",
			{ 5, 0.35, 0.8 },
			{ side * 2.2, 14.3, -2.4 },
			gold,
			{ Turn = { 0, 0, side * -26 }, Material = "Metal" }
		)
		block("Hanger", { 0.3, 2.4, 0.3 }, { side * 6.4, 11.4, -2.4 }, gold, { Material = "Metal" })
	end
	ring("EyeRim", 0.85, 0.24, 14, { 0, 13.9, -2.9 }, gold, "Front", { Material = "Metal" })
	ball("Eye", 1.05, { 0, 13.9, -2.7 }, green, { Material = "Neon", Motion = "Pulse" })
	block("Pupil", { 0.2, 0.75, 0.15 }, { 0, 13.9, -3.25 }, night)

	-- Três redomas para os aliens procurados.
	local displays: { Triple } = { { -8.4, 3.4, -2.6 }, { 8.4, 3.4, -2.6 }, { -5.4, 4.6, 3.8 } }
	for _, at in displays do
		local x, y, z = at[1], at[2], at[3]
		local base = y - 0.3
		post("Plinth", 3, base - FLOOR, { x, FLOOR + (base - FLOOR) / 2, z }, night, { Solid = true })
		post("PlinthTop", 3.5, 0.3, { x, y - 0.15, z }, gold, { Material = "Metal" })
		post("Dome", 3.2, 3.2, { x, y + 1.6, z }, glass, { Material = "Glass", Alpha = 0.82, Solid = true })
		ball("DomeCap", 3.2, { x, y + 3.2, z }, glass, { Material = "Glass", Alpha = 0.86 })
		ball("DomeKnob", 0.55, { x, y + 4.95, z }, gold, { Material = "Metal" })
		ring("Halo", 1.9, 0.16, 20, { x, base - 0.6, z }, green, "Flat", { Material = "Neon" })
		block("Lamp", { 0.9, 0.5, 0.9 }, { x, 9.6, z }, night, { Material = "Metal" })
		block("Cord", { 0.1, 1.9, 0.1 }, { x, 10.75, z }, gold, { Material = "Metal" })
		post("Ray", 1.7, 4, { x, 7.2, z }, green, { Material = "Neon", Alpha = 0.96 })
	end

	-- Balcão de madeira escura com filetes dourados.
	block(
		"Counter",
		{ 8.4, 2.4, 1.9 },
		{ 0, FLOOR + 1.2, -3.2 },
		"#2E1B16",
		{ Material = "Wood", Solid = true }
	)
	block("CounterTop", { 9, 0.35, 2.4 }, { 0, 3, -3.2 }, night)
	block("Gilding", { 8.6, 0.18, 0.1 }, { 0, 2.5, -4.18 }, gold, { Material = "Metal" })
	block("Gilding", { 8.6, 0.18, 0.1 }, { 0, 0.9, -4.18 }, gold, { Material = "Metal" })
	for _, x in { -2.8, 0, 2.8 } do
		block(
			"Inlay",
			{ 0.9, 0.9, 0.1 },
			{ x, 1.7, -4.18 },
			gold,
			{ Turn = { 0, 0, 45 }, Material = "Metal" }
		)
	end
	-- Cofre aberto de Gosma, castiçal e livro.
	block("Chest", { 1.7, 0.8, 1.1 }, { 3, 3.55, -3.2 }, "#2E1B16", { Material = "Wood" })
	for index = 1, 5 do
		ball(
			"Treasure",
			0.45,
			{ 2.35 + index * 0.25, 4.05, -3.2 + (index % 2) * 0.3 - 0.15 },
			if index % 2 == 0 then gold else green,
			{
				Material = "Neon",
			}
		)
	end
	post("Candlestick", 0.25, 1.3, { -3.4, 3.8, -3.2 }, gold, { Material = "Metal" })
	ball("Candle", 0.4, { -3.4, 4.65, -3.2 }, "#FFB347", { Material = "Neon", Motion = "Pulse" })
	block("Book", { 1.5, 0.3, 1.1 }, { -1.6, 3.33, -3.4 }, velvet, { Turn = { 0, 18, 0 } })
	block("Page", { 1.35, 0.1, 0.98 }, { -1.6, 3.52, -3.4 }, "#F5E8CD", { Turn = { 0, 18, 0 } })

	-- Lupa gigante encostada à direita.
	ring("Lens", 1.9, 0.45, 20, { 5.6, 5.6, 4.6 }, gold, "Front", { Material = "Metal" })
	tube(
		"LensGlass",
		3.5,
		0.15,
		{ 5.6, 5.6, 4.6 },
		glass,
		{ Turn = { 0, 90, 0 }, Material = "Glass", Alpha = 0.65 }
	)
	tube("Grip", 0.65, 3.8, { 7.5, 2.4, 4.6 }, "#2E1B16", { Turn = { 0, 0, -60 }, Material = "Wood" })
	obelisk(kit, 10.4)
	return {
		Pieces = pieces,
		Keeper = { 0, FLOOR, -0.4 },
		Displays = displays,
		Beacon = { 0, TOWER_TOP + CRADLE, 10.4 },
	}
end

local function saucer(): Shop
	local kit, pieces = builder()
	local block, post, tube, ball, ring = kit.block, kit.post, kit.tube, kit.ball, kit.ring
	local purple, deep, mint, gold = "#5C2A96", "#24123F", "#96FFBE", "#FFD21F"
	local violet, cyan = "#B14DFF", "#59E8FF"

	post("Deck", 21, FLOOR, { 0, FLOOR / 2, 0 }, deep, { Solid = true })
	for index, radius in { 10.4, 7, 3.6 } do
		ring(
			"Orbit",
			radius,
			0.22,
			36,
			{ 0, 0.42, 0 },
			if index % 2 == 0 then cyan else violet,
			"Flat",
			{ Material = "Neon" }
		)
	end
	-- Disco voador pousado torto, servindo de toldo.
	local tilt = { -14, 0, 90 }
	post("Hull", 15, 1.1, { 0, 11, 4.4 }, "#9AA3B8", { Turn = tilt, Material = "Metal" })
	post("HullRim", 16.2, 0.45, { 0, 11, 4.4 }, violet, { Turn = tilt, Material = "Neon" })
	post("Belly", 9, 1.2, { 0, 10, 4.15 }, purple, { Turn = tilt, Material = "Metal" })
	post("Engine", 4.4, 0.5, { 0, 9.15, 3.95 }, mint, { Turn = tilt, Material = "Neon" })
	post("Deckhouse", 8, 1.1, { 0, 12, 4.65 }, "#9AA3B8", { Turn = tilt, Material = "Metal" })
	ball("Cockpit", 5.6, { 0, 12.6, 4.8 }, mint, { Material = "Glass", Alpha = 0.45 })
	for index = 0, 9 do
		local angle = index / 10 * math.pi * 2
		local x, z = math.cos(angle) * 7.5, math.sin(angle) * 7.5
		ball("Porthole", 0.7, { x, 11 + z * 0.249, 4.4 + z * 0.97 }, if index % 2 == 0 then gold else cyan, {
			Material = "Neon",
			Motion = "Pulse",
		})
	end
	-- Trem de pouso: dois pés inteiros e um quebrado.
	for _, side in { -1, 1 } do
		tube(
			"Leg",
			0.6,
			10.4,
			{ side * 6.6, 5, 4.4 },
			"#9AA3B8",
			{ Turn = { 0, 0, 90 - side * 13 }, Material = "Metal" }
		)
		post("Foot", 2, 0.4, { side * 7.8, 0.6, 4.4 }, purple, { Material = "Metal", Solid = true })
	end
	tube("BrokenLeg", 0.6, 4.4, { 2.4, 1.2, 8.2 }, "#9AA3B8", { Turn = { 0, 28, 20 }, Material = "Metal" })
	-- Cristais.
	-- x, z e cor.
	local clusters: { { any } } =
		{ { -9, 3, violet }, { 9.2, 2.4, cyan }, { -5.6, 7.4, mint }, { 6.8, -4.8, violet } }
	for _, cluster in clusters do
		local x, z, color = cluster[1], cluster[2], cluster[3]
		post("Rock", 3, 0.8, { x, 0.7, z }, "#3A2A58", { Solid = true })
		for index, spec in { { 0, 3.6, 0, 0 }, { 0.8, 2.4, 22, -0.2 }, { -0.8, 2, -26, 0.3 } } do
			block(
				"Crystal",
				{ 0.75, spec[2], 0.75 },
				{ x + spec[1], 0.6 + spec[2] / 2, z + spec[4] },
				color,
				{
					Turn = { index * 6 - 12, 45, -spec[3] },
					Material = "Neon",
					Alpha = 0.1,
				}
			)
		end
	end
	-- Balcão: laje de meteoro com filete de luz.
	block("Counter", { 8, 2.2, 2 }, { 0, FLOOR + 1.1, -3.2 }, "#3A2A58", { Solid = true })
	block("Slab", { 8.8, 0.45, 2.5 }, { 0, 2.85, -3.2 }, purple)
	block("Glowline", { 8.8, 0.18, 0.1 }, { 0, 2.8, -4.47 }, mint, { Material = "Neon" })
	for _, x in { -3, -0.4, 2.6 } do
		ball("Crater", 1.1, { x, 1.4 + (x % 2) * 0.3, -4 }, deep)
	end
	-- Isca Cósmica em destaque sobre pedestais, com orbes flutuando.
	for _, side in { -1, 1 } do
		local x = side * 7.4
		post("Pedestal", 1.8, 2.6, { x, 1.7, -2.6 }, purple, { Material = "Metal", Solid = true })
		post("Cup", 2.4, 0.4, { x, 3.2, -2.6 }, gold, { Material = "Metal" })
		local orb: Extra =
			{ Material = "Neon", Motion = "Float", Group = `Orb{side}`, Pivot = { x, 5, -2.6 } }
		ball("Orb", 1.6, { x, 5, -2.6 }, if side < 0 then violet else cyan, orb)
		local turning: Extra =
			{ Material = "Neon", Motion = "Spin", Group = `Ring{side}`, Pivot = { x, 5, -2.6 } }
		ring("OrbRing", 1.45, 0.16, 16, { x, 5, -2.6 }, gold, "Flat", turning)
	end
	-- Anel de pedrinhas em volta da nave e estrelas soltas.
	for index = 0, 13 do
		local angle = index / 14 * math.pi * 2
		ball(
			"Pebble",
			0.45 + (index % 3) * 0.28,
			{ math.cos(angle) * 10.4, 8 + (index % 4) * 0.45, 2 + math.sin(angle) * 8 },
			if index % 3 == 0 then gold else "#7A6AA8",
			{
				Material = if index % 3 == 0 then "Neon" else "Plastic",
				Motion = "Spin",
				Group = "Belt",
				Pivot = { 0, 8.6, 2 },
			}
		)
	end
	for index, spec in { { -8, 14, -1 }, { 7.4, 15.4, 0 }, { -3, 16.8, 3 }, { 4, 13.6, -4 } } do
		local star: Extra = { Material = "Neon", Motion = "Float", Group = `Star{index}`, Pivot = spec }
		block("Spark", { 1.1, 0.25, 0.25 }, spec, gold, star)
		block("Spark", { 0.25, 1.1, 0.25 }, spec, gold, star)
	end
	crystalSpire(kit, 13.8)
	return {
		Pieces = pieces,
		Keeper = { 0, FLOOR, -0.4 },
		Displays = {},
		Beacon = { 0, TOWER_TOP + CRADLE, 13.8 },
	}
end

local BUILDERS: { [string]: () -> Shop } = {
	Sucateiro = junkyard,
	Cometa = emporium,
	Colecionador = gallery,
	Cosmico = saucer,
}

function ShopLayout.Build(id: string): Shop
	local build: () -> Shop = BUILDERS[id] or BUILDERS.Sucateiro
	return build()
end

return ShopLayout

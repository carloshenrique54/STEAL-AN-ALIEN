--!strict
-- Aparência do caçador: ferramenta de captura, mochila, relógio e as cores. É só visual: alcance,
-- puxão e capacidade são os mesmos em todas as escolhas (modelos em Logic/GearLayout e
-- Logic/WatchLayout).

export type Cable = {
	-- Nunca vermelho nem laranja: o vermelho é o aviso de tranco.
	Color: string,
	-- Largura na ferramenta e no alien, e transparência do facho.
	Width0: number,
	Width1: number,
	Transparency: number,
}

export type Tool = {
	Id: string,
	DisplayName: string,
	-- Legenda do botão no toque e ícone (client/UI/Icons).
	Button: string,
	Icon: string,
	Pitch: string,
	Cable: Cable,
}

export type Pack = { Id: string, DisplayName: string, Pitch: string }

export type Color = { Id: string, DisplayName: string, Hex: string }

export type Watch = { Id: string, DisplayName: string, Pitch: string }

local tools: { Tool } = {
	{
		Id = "Harpoon",
		DisplayName = "Arpão",
		Button = "ARPÃO",
		Icon = "Harpoon",
		Pitch = "O clássico: ponta brilhante e cabo de energia.",
		Cable = { Color = "#00E5FF", Width0 = 0.35, Width1 = 0.35, Transparency = 0 },
	},
	{
		Id = "Vacuum",
		DisplayName = "Aspirador",
		Button = "SUGAR",
		Icon = "Vacuum",
		Pitch = "Bocal gigante que puxa o alien num redemoinho.",
		Cable = { Color = "#E6FAFF", Width0 = 0.5, Width1 = 2.6, Transparency = 0.35 },
	},
	{
		Id = "Tractor",
		DisplayName = "Raio Trator",
		Button = "RAIO",
		Icon = "Tractor",
		Pitch = "Tecnologia de OVNI: anéis que prendem no facho verde.",
		Cable = { Color = "#7CFF6B", Width0 = 1.1, Width1 = 1.7, Transparency = 0.4 },
	},
}

local packs: { Pack } = {
	{ Id = "Tank", DisplayName = "Tanque", Pitch = "Vidro reforçado e canos." },
	{ Id = "Dome", DisplayName = "Redoma", Pitch = "Cápsula redonda com antena." },
	{ Id = "Rocket", DisplayName = "Foguete", Pitch = "Dois propulsores (não voa, ainda)." },
	{ Id = "Cage", DisplayName = "Gaiola", Pitch = "Barras de energia à mostra." },
}

-- Relógio do laboratório (o menu do jogo), no pulso esquerdo; modelos em Logic/WatchLayout.
local watches: { Watch } = {
	{ Id = "Classic", DisplayName = "Clássico", Pitch = "Mostrador quadrado com anteninha." },
	{ Id = "Round", DisplayName = "Redondo", Pitch = "Disco de aro claro e ponteiro." },
	{ Id = "Rugged", DisplayName = "Robusto", Pitch = "Para-choques nos cantos: aguenta tombo." },
	{ Id = "Sonar", DisplayName = "Sonar", Pitch = "Comprido, com parabólica ao lado da tela." },
}

local colors: { Color } = {
	{ Id = "Cyan", DisplayName = "Ciano", Hex = "#00C8E6" },
	{ Id = "Orange", DisplayName = "Laranja", Hex = "#FF8C1A" },
	{ Id = "Green", DisplayName = "Verde", Hex = "#4FD13B" },
	{ Id = "Purple", DisplayName = "Roxo", Hex = "#9B4DFF" },
	{ Id = "Pink", DisplayName = "Rosa", Hex = "#FF5FB0" },
	{ Id = "Yellow", DisplayName = "Amarelo", Hex = "#FFD21F" },
	{ Id = "Red", DisplayName = "Vermelho", Hex = "#E8463C" },
	{ Id = "Graphite", DisplayName = "Grafite", Hex = "#4A5268" },
}

local function index<T>(list: { T }): { [string]: T }
	local map: { [string]: T } = {}
	for _, entry in list do
		map[(entry :: any).Id] = entry
	end
	return map
end

return table.freeze({
	Tools = tools,
	ToolById = index(tools),
	Packs = packs,
	PackById = index(packs),
	Watches = watches,
	WatchById = index(watches),
	Colors = colors,
	ColorById = index(colors),
	Default = table.freeze({
		Tool = "Harpoon",
		ToolColor = "Cyan",
		Pack = "Tank",
		PackColor = "Orange",
		Watch = "Classic",
		WatchColor = "Cyan",
	}),
})

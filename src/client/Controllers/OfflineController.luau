--!strict
-- "Enquanto você estava fora...": o que as câmaras renderam e a bagunça que os aliens fizeram. O
-- servidor já pagou; a janela só conta.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local Colors = Widgets.Colors
local MAX_LINES = 3

-- Uma travessura por comportamento de fuga.
local MISCHIEF: { [string]: string } = {
	Dorminhoco = "dormiu em cima do Painel de Coleta",
	Corredor = "deu mil voltas no laboratório",
	Saltador = "ficou pulando na sua cadeira",
	Brutamontes = "arrancou a porta do armário",
	Teleportador = "apareceu dentro da geladeira",
	Flutuante = "grudou os parafusos no teto",
}

local OfflineController = {}

-- Ausências são longas: horas e minutos leem melhor que o relógio mm:ss.
local function awayText(seconds: number): string
	local minutes = math.max(1, math.floor(seconds / 60))
	if minutes < 60 then
		return `{minutes} min`
	end
	local rest = minutes % 60
	return if rest == 0 then `{minutes // 60} h` else `{minutes // 60} h {rest} min`
end

local function show(parent: ScreenGui, amount: number, away: number, species: { any })
	parent:ClearAllChildren()
	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(400, 250)
	window.BackgroundColor3 = Colors.Panel
	window.Active = true
	window.Parent = parent
	Widgets.Round(window, 16)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Cyan
	stroke.Thickness = 2
	stroke.Parent = window

	local function line(text: string, y: number, height: number, size: number, color: Color3)
		local new = Widgets.FitLabel(window, text, size, color)
		new.TextXAlignment = Enum.TextXAlignment.Center
		new.Position = UDim2.fromOffset(14, y)
		new.Size = UDim2.new(1, -28, 0, height)
	end

	line("Enquanto você estava fora...", 10, 28, 22, Colors.Cyan)
	local limit = Economy.OfflineEarningsCapSeconds
	local capped = if away > limit then ` (conta até {limit // 3600} h)` else ""
	line(`Você sumiu por {awayText(away)}{capped}`, 40, 18, 14, Colors.Muted)

	local shown = 0
	local seen: { [string]: boolean } = {}
	for _, id in species do
		local info = if type(id) == "string" then Species.ById[id] else nil
		if info and not seen[info.Id] and shown < MAX_LINES then
			seen[info.Id] = true
			line(
				`{info.DisplayName} {MISCHIEF[info.Behavior]}.`,
				66 + shown * 22,
				20,
				15,
				Color3.new(1, 1, 1)
			)
			shown += 1
		end
	end

	line(`+{Format.Number(amount)} Gosma`, 136, 40, 34, Colors.Green)
	local close = Widgets.Button(window, "Close", "OBA!", Colors.Yellow)
	close.AnchorPoint = Vector2.new(0.5, 1)
	close.Position = UDim2.new(0.5, 0, 1, -14)
	close.Size = UDim2.fromOffset(160, 44)
	close.TextSize = 20
	close.Activated:Connect(function()
		parent:ClearAllChildren()
	end)
end

function OfflineController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "OfflineHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	NetClient.On("OfflineReport", function(amount: any, away: any, species: any)
		if type(amount) == "number" and type(away) == "number" and type(species) == "table" then
			show(gui, amount, away, species)
		end
	end)
end

return OfflineController

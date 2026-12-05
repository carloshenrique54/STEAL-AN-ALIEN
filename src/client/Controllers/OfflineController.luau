--!strict
-- "Enquanto você estava fora...": o que as câmaras renderam e a bagunça que os aliens fizeram. O
-- servidor já pagou; a janela só conta.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Modal = require(script.Parent.Parent.UI.Modal)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local MAX_LINES = 3
local LINE_HEIGHT = 20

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

local function line(parent: Instance, name: string, y: number, color: Color3): TextLabel
	local label = Window.Text(parent, name, "", Theme.TextSize.Small, color)
	label.Position = UDim2.fromOffset(16, y)
	label.Size = UDim2.new(1, -32, 0, LINE_HEIGHT)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

function OfflineController:Start()
	local modal = Modal.new("OfflineHud", Players.LocalPlayer:WaitForChild("PlayerGui"))
	local panel = Window.new(modal.Gui, "Window", "Enquanto você estava fora...", UDim2.fromOffset(400, 264))
	panel.Close.Activated:Connect(modal.Close)

	local away = line(panel.Root, "Away", Window.ContentTop - 4, Colors.TextMuted)
	local lines: { TextLabel } = {}
	for index = 1, MAX_LINES do
		table.insert(lines, line(panel.Root, `Mischief{index}`, 58 + index * LINE_HEIGHT, Colors.Text))
	end

	local earned = Kit.Panel(panel.Root, "Earned", Colors.Light, Theme.Radius.Small)
	earned.Position = UDim2.fromOffset(16, 144)
	earned.Size = UDim2.new(1, -32, 0, 48)
	local drop = Icons.new(earned, "Drop", UDim2.fromOffset(36, 36))
	drop.Position = UDim2.fromOffset(12, 6)
	local amountLabel = Kit.Label(earned, "Amount", "", Theme.TextSize.Number, Colors.Text)
	amountLabel.Size = UDim2.fromScale(1, 1)

	local done = Window.Action(panel.Root, "Done", "OBA!", Colors.Warning)
	done.Root.AnchorPoint = Vector2.new(0.5, 1)
	done.Root.Position = UDim2.new(0.5, 0, 1, -8)
	done.Root.Size = UDim2.fromOffset(160, Window.ActionHeight)
	done.Root.Activated:Connect(modal.Close)

	NetClient.On("OfflineReport", function(amount: any, seconds: any, species: any)
		if type(amount) ~= "number" or type(seconds) ~= "number" or type(species) ~= "table" then
			return
		end
		local limit = Economy.OfflineEarningsCapSeconds
		local capped = if seconds > limit then ` (conta até {limit // 3600} h)` else ""
		away.Text = `Você sumiu por {awayText(seconds)}{capped}`

		local shown = 0
		local seen: { [string]: boolean } = {}
		for _, label in lines do
			label.Text = ""
		end
		for _, id in species do
			local info = if type(id) == "string" then Species.ById[id] else nil
			if info and not seen[info.Id] and shown < MAX_LINES then
				seen[info.Id] = true
				shown += 1
				lines[shown].Text = `{info.DisplayName} {MISCHIEF[info.Behavior]}.`
			end
		end

		amountLabel.Text = `+{Format.Number(amount)} Gosma`
		modal.Open()
	end)
end

return OfflineController

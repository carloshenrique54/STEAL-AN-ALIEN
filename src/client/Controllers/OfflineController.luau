--!strict
-- "Enquanto você estava fora...": o que as câmaras renderam e a bagunça que os aliens fizeram,
-- no desenho da carta. O servidor já pagou; a janela só conta.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Modal = require(script.Parent.Parent.UI.Modal)
local Plate = require(script.Parent.Parent.UI.Plate)
local Portrait = require(script.Parent.Parent.UI.Portrait)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local MAX_CARDS = 3
local CARD_HEIGHT = 96
local ART = 52
local DONE_WIDTH = 120
local GAP = 8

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

-- A travessura de um alien: a figura dele em cima e o que aprontou embaixo.
local function mischiefCard(parent: Instance, order: number, species: Species.Species)
	local color = Color3.fromHex(Rarities.ById[species.Rarity].Color)
	local card = Instance.new("Frame")
	card.Name = species.Id
	card.LayoutOrder = order
	card.Size = UDim2.new(1 / MAX_CARDS, -GAP, 1, 0)
	Plate.Paint(card, Plate.Sheet, 10, nil, Theme.Stroke.Thin)
	card.Parent = parent
	local art = Plate.Art(card, "Art", color:Lerp(Plate.Background, 0.5), 10)
	art.AnchorPoint = Vector2.new(0.5, 0)
	art.Position = UDim2.new(0.5, 0, 0, 5)
	art.Size = UDim2.fromOffset(ART, ART)
	Portrait.new(art, species.Id, false)
	local words = Plate.Words(
		card,
		"Deed",
		`{species.DisplayName} {MISCHIEF[species.Behavior]}.`,
		Theme.TextSize.Small,
		Plate.Soft
	)
	words.Position = UDim2.fromOffset(5, ART + 8)
	words.Size = UDim2.new(1, -10, 1, -(ART + 11))
end

function OfflineController:Start()
	local modal = Modal.new("OfflineHud", Players.LocalPlayer:WaitForChild("PlayerGui"))
	local panel = Plate.Window(modal.Gui, {
		Name = "Window",
		Title = "BEM-VINDO DE VOLTA!",
		Icon = "Flask",
		Size = UDim2.new(1, -16, 0, 262),
		MaxSize = Vector2.new(480, 262),
		Accent = Colors.Positive,
		Tip = false,
	})
	panel.Close.Activated:Connect(modal.Close)

	local away = Plate.Words(panel.Body, "Away", "", Theme.TextSize.Small, Plate.Soft)
	away.Size = UDim2.new(1, 0, 0, 18)

	local cards = Plate.Box(panel.Body, "Mischief", 0, 22, 0, CARD_HEIGHT)
	cards.Size = UDim2.new(1, 0, 0, CARD_HEIGHT)
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, GAP)
	row.Parent = cards

	local earned = Kit.Panel(panel.Body, "Earned", Plate.Slot, Theme.Radius.Small)
	earned.AnchorPoint = Vector2.new(0, 1)
	earned.Position = UDim2.new(0, 2, 1, -2)
	earned.Size = UDim2.new(1, -(DONE_WIDTH + GAP + 4), 0, 50)
	local drop = Icons.new(earned, "Drop", UDim2.fromOffset(34, 34))
	drop.Position = UDim2.fromOffset(10, 8)
	local amountLabel = Plate.Words(earned, "Amount", "", Theme.TextSize.Number, Colors.Light)
	amountLabel.Position = UDim2.fromOffset(50, 6)
	amountLabel.Size = UDim2.new(1, -58, 1, -12)
	Kit.Inked(amountLabel)

	local done = Window.Action(panel.Body, "Done", "OBA!", Colors.Warning)
	done.Root.AnchorPoint = Vector2.new(1, 1)
	done.Root.Position = UDim2.fromScale(1, 1)
	done.Root.Size = UDim2.fromOffset(DONE_WIDTH, Window.ActionHeight)
	done.Root.Activated:Connect(modal.Close)

	NetClient.On("OfflineReport", function(amount: any, seconds: any, species: any)
		if type(amount) ~= "number" or type(seconds) ~= "number" or type(species) ~= "table" then
			return
		end
		local limit = Economy.OfflineEarningsCapSeconds
		local capped = if seconds > limit then ` (conta até {limit // 3600} h)` else ""
		away.Text = `Você sumiu por {awayText(seconds)}{capped}. Olha o que aprontaram:`

		for _, child in cards:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local shown = 0
		local seen: { [string]: boolean } = {}
		for _, id in species do
			local info = if type(id) == "string" then Species.ById[id] else nil
			if info and not seen[info.Id] and shown < MAX_CARDS then
				seen[info.Id] = true
				shown += 1
				mischiefCard(cards, shown, info)
			end
		end

		amountLabel.Text = `+{Format.Number(amount)} Gosma`
		modal.Open()
		if modal.Gui.Enabled then
			Plate.Pop(earned)
		end
	end)
end

return OfflineController

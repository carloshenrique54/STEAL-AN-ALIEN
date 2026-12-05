--!strict
-- Laboratório: tela de melhorias do equipamento de caça (botão LAB / tecla L). Mostra o
-- nível, o efeito atual e o próximo, e o custo. Quem melhora é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Backpack = require(ReplicatedStorage.Shared.Config.Backpack)
local Detector = require(ReplicatedStorage.Shared.Config.Detector)
local Harpoon = require(ReplicatedStorage.Shared.Config.Harpoon)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Security = require(ReplicatedStorage.Shared.Config.Security)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local BaseProgress = require(ReplicatedStorage.Shared.Logic.BaseProgress)
local UpgradeLogic = require(ReplicatedStorage.Shared.Logic.Upgrades)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local SettingsController = require(script.Parent.SettingsController)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Icons = require(script.Parent.Parent.UI.Icons)
local MenuBar = require(script.Parent.Parent.UI.MenuBar)
local Modal = require(script.Parent.Parent.UI.Modal)
local Theme = require(script.Parent.Parent.UI.Theme)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local CYAN = Color3.fromRGB(0, 229, 255)
local YELLOW = Color3.fromRGB(255, 205, 40)
local GREY = Color3.fromRGB(90, 94, 110)
local PANEL = Color3.fromRGB(20, 24, 36)
-- As credenciais de zona vêm depois da base e dos equipamentos na lista.
local CREDENTIAL_ORDER = 100

local LabController = {}

-- Texto do efeito de um equipamento num nível.
local function effectText(kindId: string, level: number): string
	if kindId == "Harpoon" then
		local power = Harpoon.PowerByLevel[math.min(level, #Harpoon.PowerByLevel)]
		return `Força do puxão ×{power}`
	elseif kindId == "Detector" then
		return `Alcance {Detector.RangeByLevel[math.min(level, #Detector.RangeByLevel)]} studs`
	elseif kindId == "DoorLock" then
		local seconds = Security.Door.LockSecondsByLevel
		return `Trava {seconds[math.min(level, #seconds)]} s`
	elseif kindId == "SealedChamber" then
		local slots = Security.Seal.SlotsByLevel
		return `Selos: {slots[math.min(level, #slots)]}`
	end
	return `Capacidade {Backpack.CapacityByLevel[math.min(level, #Backpack.CapacityByLevel)]} aliens`
end

function LabController:Start()
	local Fusion =
		require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion") :: ModuleScript) :: any
	local scope = Fusion.scoped(Fusion)
	local Children, OnEvent = Fusion.Children, Fusion.OnEvent

	local player = Players.LocalPlayer
	local modal = Modal.new("LabWindow", player:WaitForChild("PlayerGui"))
	local gosma = scope:Value(0)
	local levels: { [string]: any } = {}

	local function bind(name: string, state: any, default: number)
		local function sync()
			local value = player:GetAttribute(name)
			state:set(if type(value) == "number" then value else default)
		end
		player:GetAttributeChangedSignal(name):Connect(sync)
		sync()
	end
	local function bindFlag(name: string, state: any)
		local function sync()
			state:set(player:GetAttribute(name) == true)
		end
		player:GetAttributeChangedSignal(name):Connect(sync)
		sync()
	end
	bind("Gosma", gosma, 0)
	for _, kind in Upgrades.List do
		levels[kind.Id] = scope:Value(1)
		bind(`Upgrade_{kind.Id}`, levels[kind.Id], 1)
	end

	local function row(kind: Upgrades.Kind)
		local level = levels[kind.Id]
		return scope:New("Frame")({
			Name = kind.Id,
			Size = UDim2.new(1, 0, 0, 62),
			BackgroundTransparency = 1,
			LayoutOrder = kind.Order,
			[Children] = {
				scope:New("TextLabel")({
					Size = UDim2.fromScale(0.62, 1),
					BackgroundTransparency = 1,
					Font = Enum.Font.FredokaOne,
					TextSize = 14,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextWrapped = true,
					TextColor3 = Color3.new(1, 1, 1),
					Text = scope:Computed(function(use)
						local current = use(level)
						local top = UpgradeLogic.MaxLevel(kind.Costs)
						local text = `{kind.DisplayName}  Nv {current}/{top}\n{effectText(kind.Id, current)}`
						if current < top then
							text ..= `  →  {effectText(kind.Id, current + 1)}`
						end
						return text
					end),
				}),
				scope:New("TextButton")({
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromScale(1, 0.5),
					Size = UDim2.new(0.36, 0, 0, 46),
					Font = Enum.Font.FredokaOne,
					TextSize = 14,
					TextColor3 = Color3.fromRGB(20, 24, 36),
					BackgroundColor3 = scope:Computed(function(use)
						local cost = UpgradeLogic.NextCost(kind.Costs, use(level))
						if not cost then
							return GREY
						end
						return if use(gosma) >= cost then YELLOW else GREY
					end),
					Text = scope:Computed(function(use)
						local cost = UpgradeLogic.NextCost(kind.Costs, use(level))
						return if cost then `Melhorar\n{Format.Number(cost)}` else "MÁXIMO"
					end),
					[OnEvent("Activated")] = function()
						NetClient.Send("UpgradeBuy", kind.Id)
					end,
					[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }) } :: any,
				}),
			} :: any,
		})
	end

	local baseLevel = scope:Value(1)
	bind("BaseLevel", baseLevel, 1)

	local function baseRow()
		local function nextLevel(use: any): BaseProgress.Level?
			return BaseProgress.Next(BaseLevels.List, use(baseLevel))
		end
		return scope:New("Frame")({
			Name = "Base",
			Size = UDim2.new(1, 0, 0, 62),
			BackgroundTransparency = 1,
			LayoutOrder = 0,
			[Children] = {
				scope:New("TextLabel")({
					Size = UDim2.fromScale(0.62, 1),
					BackgroundTransparency = 1,
					Font = Enum.Font.FredokaOne,
					TextSize = 14,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextWrapped = true,
					TextColor3 = Color3.new(1, 1, 1),
					Text = scope:Computed(function(use)
						local current = BaseLevels.List[math.clamp(use(baseLevel), 1, BaseLevels.Max)]
						local text = `Base: {current.Name}\n{current.Chambers} câmaras`
						local nextOne = nextLevel(use)
						if nextOne then
							text ..= `  →  {nextOne.Chambers} câmaras`
						end
						return text
					end),
				}),
				scope:New("TextButton")({
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromScale(1, 0.5),
					Size = UDim2.new(0.36, 0, 0, 46),
					Font = Enum.Font.FredokaOne,
					TextSize = 14,
					TextColor3 = Color3.fromRGB(20, 24, 36),
					BackgroundColor3 = scope:Computed(function(use)
						local nextOne = nextLevel(use)
						return if nextOne and use(gosma) >= nextOne.Cost then YELLOW else GREY
					end),
					Text = scope:Computed(function(use)
						local nextOne = nextLevel(use)
						return if nextOne then `Melhorar\n{Format.Number(nextOne.Cost)}` else "MÁXIMO"
					end),
					[OnEvent("Activated")] = function()
						NetClient.Send("BaseUpgrade")
					end,
					[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }) } :: any,
				}),
			} :: any,
		})
	end

	local function credentialRow(zone: Zones.Zone, order: number)
		local owned = scope:Value(false)
		bindFlag(`Credential_{zone.Id}`, owned)
		local required = if zone.Requires then Zones.ById[zone.Requires] else nil
		local requiredOwned = scope:Value(required == nil)
		if required then
			bindFlag(`Credential_{required.Id}`, requiredOwned)
		end
		local cost = zone.CredentialCost :: number
		local rarity = Rarities.ById[zone.MaxRarity]

		return scope:New("Frame")({
			Name = `Credential{zone.Id}`,
			Size = UDim2.new(1, 0, 0, 62),
			BackgroundTransparency = 1,
			LayoutOrder = order,
			[Children] = {
				scope:New("TextLabel")({
					Size = UDim2.fromScale(0.62, 1),
					BackgroundTransparency = 1,
					Font = Enum.Font.FredokaOne,
					TextSize = 14,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextWrapped = true,
					TextColor3 = Color3.fromHex(zone.FenceColor or "#FFFFFF"),
					Text = `{zone.CredentialName}\n{zone.DisplayName} · até {rarity.DisplayName}`,
				}),
				scope:New("TextButton")({
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromScale(1, 0.5),
					Size = UDim2.new(0.36, 0, 0, 46),
					Font = Enum.Font.FredokaOne,
					TextSize = 14,
					TextColor3 = Color3.fromRGB(20, 24, 36),
					BackgroundColor3 = scope:Computed(function(use)
						if use(owned) then
							return CYAN
						end
						return if use(requiredOwned) and use(gosma) >= cost then YELLOW else GREY
					end),
					Text = scope:Computed(function(use)
						if use(owned) then
							return "LIBERADA"
						elseif required and not use(requiredOwned) then
							return `Requer a\n{required.CredentialName}`
						end
						return `Liberar\n{Format.Number(cost)}`
					end),
					TextWrapped = true,
					[OnEvent("Activated")] = function()
						NetClient.Send("CredentialBuy", zone.Id)
					end,
					[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }) } :: any,
				}),
			} :: any,
		})
	end

	local rows: { any } = {
		scope:New("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }),
		scope:New("UIPadding")({
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 16),
		}),
	}
	table.insert(rows, baseRow())
	for _, kind in Upgrades.List do
		table.insert(rows, row(kind))
	end
	for index, zone in Zones.List do
		if zone.CredentialCost then
			table.insert(rows, credentialRow(zone, CREDENTIAL_ORDER + index))
		end
	end

	MenuBar.Add({
		Name = "LabButton",
		Id = "Lab",
		Order = 1,
		Label = "LAB",
		Color = Theme.Colors.Accent,
		Icon = "Flask",
		Activated = modal.Toggle,
	})

	local panel = scope:New("Frame")({
		Name = "LabPanel",
		Parent = modal.Gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		-- Em telas baixas (celular) o painel ocupa a altura toda e a lista rola.
		Size = UDim2.new(0, 460, 1, -8),
		BackgroundColor3 = PANEL,
		Active = true,
		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 14) }),
			scope:New("UISizeConstraint")({ MaxSize = Vector2.new(460, 450) }),
			scope:New("TextLabel")({
				Size = UDim2.new(1, -120, 0, Modal.CloseSize),
				Position = UDim2.fromOffset(12, 6),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = 20,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = CYAN,
				Text = "Laboratório",
			}),
			scope:New("TextButton")({
				Name = "Close",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -6, 0, 6),
				Size = UDim2.fromOffset(Modal.CloseSize, Modal.CloseSize),
				BackgroundColor3 = Color3.fromRGB(255, 90, 90),
				Font = Enum.Font.FredokaOne,
				TextSize = 20,
				TextColor3 = Color3.new(1, 1, 1),
				Text = "X",
				[OnEvent("Activated")] = modal.Close,
				[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }) } :: any,
			}),
			scope:New("ScrollingFrame")({
				Name = "Rows",
				Position = UDim2.fromOffset(0, 56),
				Size = UDim2.new(1, 0, 1, -62),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				CanvasSize = UDim2.fromOffset(0, 0),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ScrollBarThickness = 6,
				[Children] = rows :: any,
			}),
		} :: any,
	})

	-- A engrenagem das Configurações fica no topo, ao lado do fechar (no teclado, tecla P).
	local gear = Widgets.Button(panel, "Settings", "", Widgets.Colors.Muted)
	gear.AnchorPoint = Vector2.new(1, 0)
	gear.Position = UDim2.new(1, -(Modal.CloseSize + 14), 0, 6)
	gear.Size = UDim2.fromOffset(Modal.CloseSize, Modal.CloseSize)
	local icon = Icons.new(gear, "Gear", UDim2.fromOffset(28, 28))
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	gear.Activated:Connect(function()
		modal.Close()
		SettingsController.Open()
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.L then
			modal.Toggle()
		end
	end)
end

return LabController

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
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local BaseProgress = require(ReplicatedStorage.Shared.Logic.BaseProgress)
local UpgradeLogic = require(ReplicatedStorage.Shared.Logic.Upgrades)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)

local CYAN = Color3.fromRGB(0, 229, 255)
local YELLOW = Color3.fromRGB(255, 205, 40)
local GREY = Color3.fromRGB(90, 94, 110)
local PANEL = Color3.fromRGB(20, 24, 36)

local LabController = {}

-- Texto do efeito de um equipamento num nível.
local function effectText(kindId: string, level: number): string
	if kindId == "Harpoon" then
		local power = Harpoon.PowerByLevel[math.min(level, #Harpoon.PowerByLevel)]
		return `Força do puxão ×{power}`
	elseif kindId == "Detector" then
		return `Alcance {Detector.RangeByLevel[math.min(level, #Detector.RangeByLevel)]} studs`
	end
	return `Capacidade {Backpack.CapacityByLevel[math.min(level, #Backpack.CapacityByLevel)]} aliens`
end

function LabController:Start()
	local Fusion =
		require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion") :: ModuleScript) :: any
	local scope = Fusion.scoped(Fusion)
	local Children, OnEvent = Fusion.Children, Fusion.OnEvent

	local player = Players.LocalPlayer
	local open = scope:Value(false)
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
	bind("Gosma", gosma, 0)
	for _, kind in Upgrades.List do
		levels[kind.Id] = scope:Value(1)
		bind(`Upgrade_{kind.Id}`, levels[kind.Id], 1)
	end

	local function toggle()
		open:set(not Fusion.peek(open))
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
					Size = UDim2.fromScale(0.36, 0.7),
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
					Size = UDim2.fromScale(0.36, 0.7),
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

	local rows: { any } = {
		scope:New("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }),
		scope:New("UIPadding")({
			PaddingTop = UDim.new(0, 40),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		}),
	}
	table.insert(rows, baseRow())
	for _, kind in Upgrades.List do
		table.insert(rows, row(kind))
	end

	scope:New("ScreenGui")({
		Name = "LabHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
		[Children] = {
			scope:New("TextButton")({
				Name = "LabButton",
				Position = UDim2.fromOffset(16, 116),
				Size = UDim2.fromOffset(150, 36),
				BackgroundColor3 = CYAN,
				Font = Enum.Font.FredokaOne,
				TextSize = 16,
				TextColor3 = PANEL,
				Text = "LABORATÓRIO (L)",
				[OnEvent("Activated")] = toggle,
				[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }) } :: any,
			}),
			scope:New("Frame")({
				Name = "LabPanel",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.36),
				Size = UDim2.fromOffset(400, 330),
				BackgroundColor3 = PANEL,
				BackgroundTransparency = 0.1,
				Active = true,
				Visible = open,
				[Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(0, 14) }),
					scope:New("TextLabel")({
						Size = UDim2.new(1, -50, 0, 32),
						Position = UDim2.fromOffset(12, 4),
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
						Position = UDim2.new(1, -8, 0, 4),
						Size = UDim2.fromOffset(30, 28),
						BackgroundColor3 = Color3.fromRGB(255, 90, 90),
						Font = Enum.Font.FredokaOne,
						TextSize = 16,
						TextColor3 = Color3.new(1, 1, 1),
						Text = "X",
						[OnEvent("Activated")] = toggle,
						[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }) } :: any,
					}),
					scope:New("Frame")({
						Name = "Rows",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						[Children] = rows :: any,
					}),
				} :: any,
			}),
		},
	})

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.L then
			toggle()
		end
	end)
end

return LabController

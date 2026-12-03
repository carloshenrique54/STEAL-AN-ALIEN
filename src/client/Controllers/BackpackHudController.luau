--!strict
-- Contador da Mochila de Contenção ("Mochila 1/2"), lido dos atributos que o servidor replica.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BackpackHudController = {}

function BackpackHudController:Start()
	local Fusion =
		require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion") :: ModuleScript) :: any
	local scope = Fusion.scoped(Fusion)
	local Children = Fusion.Children

	local player = Players.LocalPlayer
	local count = scope:Value(0)
	local capacity = scope:Value(0)

	local function sync()
		count:set(player:GetAttribute("BackpackCount") or 0)
		capacity:set(player:GetAttribute("BackpackCapacity") or 0)
	end
	player:GetAttributeChangedSignal("BackpackCount"):Connect(sync)
	player:GetAttributeChangedSignal("BackpackCapacity"):Connect(sync)
	sync()

	scope:New("ScreenGui")({
		Name = "BackpackHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
		[Children] = {
			scope:New("TextLabel")({
				Name = "Backpack",
				AnchorPoint = Vector2.new(0, 0),
				-- Alta o bastante para a coluna da esquerda não encostar no analógico do celular.
				Position = UDim2.fromOffset(16, 12),
				Size = UDim2.fromOffset(150, 36),
				BackgroundColor3 = Color3.fromRGB(20, 24, 36),
				BackgroundTransparency = 0.2,
				Font = Enum.Font.FredokaOne,
				TextSize = 20,
				TextStrokeTransparency = 0.5,
				Text = scope:Computed(function(use)
					return `Mochila {use(count)}/{use(capacity)}`
				end),
				TextColor3 = scope:Computed(function(use)
					local full = use(capacity) > 0 and use(count) >= use(capacity)
					return if full then Color3.fromRGB(255, 90, 90) else Color3.fromRGB(0, 229, 255)
				end),
				[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 12) }) } :: any,
			}),
		},
	})
end

return BackpackHudController

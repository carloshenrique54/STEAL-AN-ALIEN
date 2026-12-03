--!strict
-- HUD da Gosma (GDD seção 13): contador grande no topo à direita, com Gosma/s embaixo e
-- "pronta para coletar" menor. Tudo lido dos atributos que o servidor replica no Player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Util.Format)

local CYAN = Color3.fromRGB(0, 229, 255)
local PANEL = Color3.fromRGB(20, 24, 36)
local COUNT_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local GosmaHudController = {}

function GosmaHudController:Start()
	local Fusion =
		require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion") :: ModuleScript) :: any
	local scope = Fusion.scoped(Fusion)
	local Children = Fusion.Children

	local player = Players.LocalPlayer
	local gosma = scope:Value(0)
	local perSecond = scope:Value(0)
	local pending = scope:Value(0)
	-- O número "rola" até o valor novo em vez de pular.
	local shown = scope:Tween(gosma, COUNT_TWEEN)

	local function bind(name: string, state: any)
		local function sync()
			local value = player:GetAttribute(name)
			state:set(if type(value) == "number" then value else 0)
		end
		player:GetAttributeChangedSignal(name):Connect(sync)
		sync()
	end
	bind("Gosma", gosma)
	bind("GosmaPerSecond", perSecond)
	bind("GosmaPending", pending)

	local function label(props: { [any]: any })
		props.BackgroundTransparency = 1
		props.Font = Enum.Font.FredokaOne
		props.TextXAlignment = Enum.TextXAlignment.Right
		props.TextStrokeTransparency = 0.4
		return scope:New("TextLabel")(props)
	end

	scope:New("ScreenGui")({
		Name = "GosmaHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
		[Children] = {
			scope:New("Frame")({
				Name = "GosmaPanel",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -16, 0, 12),
				Size = UDim2.fromOffset(190, 84),
				BackgroundColor3 = PANEL,
				BackgroundTransparency = 0.2,
				[Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(0, 14) }),
					scope:New("UIPadding")({ PaddingRight = UDim.new(0, 12), PaddingLeft = UDim.new(0, 12) }),
					label({
						Name = "Total",
						Position = UDim2.fromOffset(0, 4),
						Size = UDim2.new(1, 0, 0, 40),
						TextSize = 34,
						TextColor3 = CYAN,
						Text = scope:Computed(function(use)
							return Format.Number(use(shown))
						end),
					}),
					label({
						Name = "Rate",
						Position = UDim2.fromOffset(0, 44),
						Size = UDim2.new(1, 0, 0, 18),
						TextSize = 16,
						TextColor3 = Color3.fromRGB(190, 255, 120),
						Text = scope:Computed(function(use)
							return `+{Format.Number(use(perSecond))}/s`
						end),
					}),
					label({
						Name = "Pending",
						Position = UDim2.fromOffset(0, 62),
						Size = UDim2.new(1, 0, 0, 16),
						TextSize = 13,
						TextColor3 = Color3.fromRGB(255, 255, 255),
						Text = scope:Computed(function(use)
							return `Pronta: {Format.Number(use(pending))}`
						end),
					}),
				} :: any,
			}),
		},
	})
end

return GosmaHudController

--!strict
-- Iscas: botão ISCA (tecla G) joga a isca escolhida na direção da câmera; o seletor (tecla T)
-- alterna Comum/Radioativa/Cósmica. O servidor escolhe o esconderijo, cobra e sorteia.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Baits = require(ReplicatedStorage.Shared.Config.Baits)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)

local ORANGE = Color3.fromRGB(255, 140, 0)

local BaitController = {}

function BaitController:Start()
	local Fusion =
		require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion") :: ModuleScript) :: any
	local scope = Fusion.scoped(Fusion)
	local Children, OnEvent = Fusion.Children, Fusion.OnEvent

	local player = Players.LocalPlayer
	local selected = scope:Value(1)
	-- Segundos até a isca grátis voltar (0 = pronta); atualizado ~4x/s.
	local freeIn = scope:Value(0)

	local function current()
		return Baits.List[Fusion.peek(selected)]
	end

	local function throw()
		local camera = Workspace.CurrentCamera
		if camera then
			NetClient.Send("BaitThrow", current().Id, camera.CFrame.LookVector)
		end
	end

	local function cycle()
		selected:set(Fusion.peek(selected) % #Baits.List + 1)
	end

	local function label(use: any): string
		local bait = Baits.List[use(selected)]
		local price = if bait.FreeEverySeconds
			then (if use(freeIn) <= 0 then "Grátis" else `{math.ceil(use(freeIn))}s`)
			else Format.Number(bait.Price)
		return `{bait.DisplayName}\n{price}`
	end

	scope:New("ScreenGui")({
		Name = "BaitHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
		[Children] = {
			scope:New("TextButton")({
				Name = "BaitButton",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -250, 1, -40),
				Size = UDim2.fromOffset(84, 84),
				BackgroundColor3 = ORANGE,
				Font = Enum.Font.FredokaOne,
				TextSize = 20,
				TextColor3 = Color3.new(1, 1, 1),
				TextStrokeTransparency = 0.4,
				Text = "ISCA",
				[OnEvent("Activated")] = throw,
				[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 42) }) } :: any,
			}),
			scope:New("TextButton")({
				Name = "BaitSelector",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -250, 1, -130),
				Size = UDim2.fromOffset(110, 44),
				BackgroundColor3 = Color3.fromRGB(20, 24, 36),
				BackgroundTransparency = 0.2,
				Font = Enum.Font.FredokaOne,
				TextSize = 14,
				TextColor3 = ORANGE,
				TextStrokeTransparency = 0.5,
				Text = scope:Computed(label),
				[OnEvent("Activated")] = cycle,
				[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }) } :: any,
			}),
		},
	})

	local function refreshFree()
		local readyAt = player:GetAttribute("FreeBaitReadyAt")
		freeIn:set(
			if type(readyAt) == "number" then math.max(0, readyAt - Workspace:GetServerTimeNow()) else 0
		)
	end
	task.spawn(function()
		while true do
			refreshFree()
			task.wait(0.25)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.G then
			throw()
		elseif input.KeyCode == Enum.KeyCode.T then
			cycle()
		end
	end)
end

return BaitController

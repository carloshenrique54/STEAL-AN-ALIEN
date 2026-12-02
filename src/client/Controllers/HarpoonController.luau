--!strict
-- Arpão e puxão no cliente: botões na tela (toque e mouse), barra de captura e cabo.
-- Só envia intenções (disparar, segurar/soltar); quem decide tudo é o servidor.
-- Teclado: F dispara, E (segurar) puxa.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Harpoon = require(ReplicatedStorage.Shared.Config.Harpoon)
local Cable = require(script.Parent.Parent.Effects.Cable)
local NetClient = require(script.Parent.Parent.Net.NetClient)

local CYAN = Color3.fromRGB(0, 229, 255)
local RED = Color3.fromRGB(255, 60, 60)
local PANEL = Color3.fromRGB(20, 24, 36)

local HarpoonController = {}

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

function HarpoonController:Start()
	local Fusion =
		require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion") :: ModuleScript) :: any
	local scope = Fusion.scoped(Fusion)
	local Children, OnEvent, peek = Fusion.Children, Fusion.OnEvent, Fusion.peek

	-- Estado reativo da interface.
	local progress = scope:Value(0)
	local pulling = scope:Value(false)
	local jerking = scope:Value(false)
	local onCooldown = scope:Value(false)

	-- Estado local (não reativo).
	local cooldownUntil = 0
	local pullSeconds = 1
	local baseProgress = 0
	local baseTime = 0
	local holding = false
	local holdingInput: InputObject? = nil
	local cable: Cable.Cable? = nil

	local function setHolding(value: boolean)
		if holding == value then
			return
		end
		holding = value
		baseProgress = peek(progress)
		baseTime = os.clock()
		NetClient.Send("PullHold", value)
	end

	local function startCooldown()
		cooldownUntil = os.clock() + Harpoon.MissCooldownSeconds
		onCooldown:set(true)
	end

	local function fire()
		if peek(pulling) or peek(onCooldown) then
			return
		end
		local camera = Workspace.CurrentCamera
		if camera then
			NetClient.Send("HarpoonFire", camera.CFrame.LookVector)
		end
	end

	local function beginHold(input: InputObject?)
		if not peek(pulling) then
			return
		end
		holdingInput = input
		setHolding(true)
	end

	local function endHold()
		holdingInput = nil
		setHolding(false)
	end

	local function round(radius: number)
		return scope:New("UICorner")({ CornerRadius = UDim.new(0, radius) })
	end

	-- Barra de captura com as marcas dos trancos.
	local bar = scope:New("Frame")({
		Name = "PullBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.74),
		Size = UDim2.fromOffset(320, 26),
		BackgroundColor3 = PANEL,
		BorderSizePixel = 0,
		Visible = pulling,
		[Children] = {
			round(13),
			scope:New("Frame")({
				Name = "Fill",
				Size = scope:Computed(function(use)
					return UDim2.fromScale(use(progress), 1)
				end),
				BackgroundColor3 = scope:Computed(function(use)
					return if use(jerking) then RED else CYAN
				end),
				BorderSizePixel = 0,
				[Children] = { round(13) },
			}),
		},
	})

	local function setMarkers(markers: { number })
		for _, child in bar:GetChildren() do
			if child.Name == "Marker" then
				child:Destroy()
			end
		end
		for _, marker in markers do
			local tick = Instance.new("Frame")
			tick.Name = "Marker"
			tick.AnchorPoint = Vector2.new(0.5, 0.5)
			tick.Position = UDim2.fromScale(marker, 0.5)
			tick.Size = UDim2.new(0, 3, 1, 8)
			tick.BackgroundColor3 = RED
			tick.BorderSizePixel = 0
			tick.ZIndex = 3
			tick.Parent = bar
		end
	end

	scope:New("ScreenGui")({
		Name = "HuntHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		[Children] = {
			bar,
			scope:New("TextLabel")({
				Name = "JerkWarning",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 0.68),
				Size = UDim2.fromOffset(240, 50),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextScaled = true,
				Text = "SOLTE!",
				TextColor3 = RED,
				TextStrokeTransparency = 0,
				Visible = jerking,
			}),
			scope:New("TextButton")({
				Name = "HarpoonButton",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -130, 1, -40),
				Size = UDim2.fromOffset(96, 96),
				BackgroundColor3 = scope:Computed(function(use)
					return if use(onCooldown) then Color3.fromRGB(70, 74, 90) else CYAN
				end),
				Font = Enum.Font.FredokaOne,
				TextSize = 20,
				TextColor3 = Color3.new(1, 1, 1),
				TextStrokeTransparency = 0.4,
				Text = scope:Computed(function(use)
					return if use(onCooldown) then "..." else "ARPÃO"
				end),
				Visible = scope:Computed(function(use)
					return not use(pulling)
				end),
				[OnEvent("Activated")] = fire,
				[Children] = { round(48) } :: any,
			}),
			scope:New("TextButton")({
				Name = "PullButton",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -120, 1, -40),
				Size = UDim2.fromOffset(120, 120),
				BackgroundColor3 = scope:Computed(function(use)
					return if use(jerking) then RED else CYAN
				end),
				Font = Enum.Font.FredokaOne,
				TextSize = 24,
				TextColor3 = Color3.new(1, 1, 1),
				TextStrokeTransparency = 0.4,
				Text = scope:Computed(function(use)
					return if use(jerking) then "SOLTE!" else "PUXAR"
				end),
				Visible = pulling,
				AutoButtonColor = false,
				[OnEvent("InputBegan")] = function(input: InputObject)
					if isPress(input) then
						beginHold(input)
					end
				end,
				[Children] = { round(60) } :: any,
			}),
		},
	})

	-- Soltar o dedo/mouse em qualquer lugar da tela encerra o "Puxar".
	UserInputService.InputEnded:Connect(function(input)
		if (holdingInput ~= nil and rawequal(input, holdingInput)) or input.KeyCode == Enum.KeyCode.E then
			endHold()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.F then
			fire()
		elseif input.KeyCode == Enum.KeyCode.E then
			beginHold(nil)
		end
	end)

	NetClient.On("HarpoonResult", function(hit: any)
		if hit == false then
			startCooldown()
		end
	end)

	NetClient.On("PullStarted", function(alien: any, markers: any, seconds: any)
		if typeof(alien) ~= "Instance" or not alien:IsA("BasePart") or type(markers) ~= "table" then
			return
		end
		pullSeconds = math.max(0.1, tonumber(seconds) or 1)
		baseProgress, baseTime, holding = 0, os.clock(), false
		progress:set(0)
		jerking:set(false)
		pulling:set(true)
		setMarkers(markers)

		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			cable = Cable.new(root, alien)
		end
	end)

	NetClient.On("PullProgress", function(serverProgress: any, serverJerking: any)
		if type(serverProgress) ~= "number" then
			return
		end
		baseProgress, baseTime = serverProgress, os.clock()
		jerking:set(serverJerking == true)
		if cable then
			cable:SetJerking(serverJerking == true)
		end
	end)

	NetClient.On("PullEnded", function(result: any)
		pulling:set(false)
		jerking:set(false)
		holdingInput = nil
		holding = false
		if cable then
			cable:Destroy()
			cable = nil
		end
		if result ~= "Captured" then
			startCooldown()
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if peek(pulling) then
			local predicted = baseProgress
			if holding and not peek(jerking) then
				predicted += (now - baseTime) / pullSeconds
			end
			progress:set(math.clamp(predicted, 0, 1))
			if cable then
				cable:Step(now)
			end
		end
		if cooldownUntil > 0 and now >= cooldownUntil then
			cooldownUntil = 0
			onCooldown:set(false)
		end
	end)
end

return HarpoonController

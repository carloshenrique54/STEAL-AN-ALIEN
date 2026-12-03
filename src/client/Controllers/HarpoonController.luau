--!strict
-- Arpão e puxão no cliente: botões na tela (só no toque), barra de captura e cabo.
-- Só envia intenções (disparar, segurar/soltar); quem decide tudo é o servidor.
-- Teclado e mouse: F ou clique no alien dispara; E ou botão do mouse (segurar) puxa.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Harpoon = require(ReplicatedStorage.Shared.Config.Harpoon)
local Cable = require(script.Parent.Parent.Effects.Cable)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Credentials = require(script.Parent.Parent.State.Credentials)
local InputMode = require(script.Parent.Parent.State.InputMode)
local TouchSlots = require(script.Parent.Parent.State.TouchSlots)

local CYAN = Color3.fromRGB(0, 229, 255)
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
	local touchButtons = scope:Value(false)
	InputMode.Observe(function(value)
		touchButtons:set(value)
	end)
	local slots = scope:Value(nil :: any)
	TouchSlots.Observe(function(layout)
		slots:set(layout)
	end)

	-- Posição e tamanho de um botão de toque, seguindo o tamanho da tela.
	local function slotPosition(name: string)
		return scope:Computed(function(use: any)
			return TouchSlots.Position(use(slots)[name])
		end)
	end
	local function slotSize(name: string)
		return scope:Computed(function(use: any)
			return TouchSlots.Size(use(slots)[name])
		end)
	end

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

	local spotsFolder = Workspace:WaitForChild("HidingSpots")

	-- Aliens soltos (fora do esconderijo) que o cliente consegue ver.
	local function outAliens(): { BasePart }
		local list: { BasePart } = {}
		for _, spot in spotsFolder:GetChildren() do
			local alien = spot:FindFirstChild("Alien")
			if
				spot:GetAttribute("State") == "Out"
				and Credentials.CanEnter(spot:GetAttribute("Zone"))
				and alien
				and alien:IsA("BasePart")
			then
				table.insert(list, alien)
			end
		end
		return list
	end

	local function eyePosition(): Vector3?
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root.Position + Vector3.new(0, Harpoon.EyeHeight, 0)
		end
		return nil
	end

	local function fireAt(alien: BasePart)
		local origin = eyePosition()
		if origin and (alien.Position - origin).Magnitude > 0 then
			NetClient.Send("HarpoonFire", (alien.Position - origin).Unit)
		end
	end

	-- Mira assistida do cliente: o alien ao alcance mais perto do centro da tela. Sem alvo,
	-- atira para onde a câmera olha (o servidor ainda confere cone, alcance e linha de visão).
	local function fire()
		if peek(pulling) or peek(onCooldown) then
			return
		end
		local camera = Workspace.CurrentCamera
		local origin = eyePosition()
		if not camera then
			return
		end
		local best: BasePart? = nil
		local bestDot = 0.5
		if origin then
			for _, alien in outAliens() do
				local offset = alien.Position - origin
				if offset.Magnitude <= Harpoon.Range then
					local dot = camera.CFrame.LookVector:Dot(offset.Unit)
					if dot > bestDot then
						best, bestDot = alien, dot
					end
				end
			end
		end
		if best then
			fireAt(best)
		else
			NetClient.Send("HarpoonFire", camera.CFrame.LookVector)
		end
	end

	-- Clicar/tocar em cima do alien atira nele.
	local function fireAtPointer(position: Vector2)
		if peek(pulling) or peek(onCooldown) then
			return
		end
		local camera = Workspace.CurrentCamera
		local aliens = outAliens()
		if not camera or #aliens == 0 then
			return
		end
		local ray = camera:ViewportPointToRay(position.X, position.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = aliens :: { any }
		local hit = Workspace:Spherecast(ray.Origin, 2.5, ray.Direction * 300, params)
		if hit and hit.Instance:IsA("BasePart") then
			fireAt(hit.Instance)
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

	-- Barra de captura com as marcas dos trancos. No toque vai para o topo, longe dos
	-- polegares, e encolhe para caber entre a coluna da esquerda e o quadro da Gosma.
	local bar = scope:New("Frame")({
		Name = "PullBar",
		AnchorPoint = scope:Computed(function(use)
			return Vector2.new(0.5, if use(touchButtons) then 0 else 1)
		end),
		Position = scope:Computed(function(use)
			return if use(touchButtons) then UDim2.new(0.5, 0, 0, 14) else UDim2.fromScale(0.5, 0.74)
		end),
		Size = scope:Computed(function(use)
			return if use(touchButtons) then UDim2.new(1, -430, 0, 26) else UDim2.fromOffset(320, 26)
		end),
		BackgroundColor3 = PANEL,
		BorderSizePixel = 0,
		Visible = pulling,
		[Children] = {
			scope:New("UISizeConstraint")({ MinSize = Vector2.new(180, 26), MaxSize = Vector2.new(320, 26) }),
			round(13),
			scope:New("Frame")({
				Name = "Fill",
				Size = scope:Computed(function(use)
					return UDim2.fromScale(use(progress), 1)
				end),
				BackgroundColor3 = CYAN,
				BorderSizePixel = 0,
				[Children] = { round(13) },
			}),
		},
	})

	scope:New("ScreenGui")({
		Name = "HuntHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		[Children] = {
			bar,
			scope:New("TextButton")({
				Name = "HarpoonButton",
				AnchorPoint = Vector2.new(1, 1),
				Position = slotPosition("Harpoon"),
				Size = slotSize("Harpoon"),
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
					return use(touchButtons) and not use(pulling)
				end),
				[OnEvent("Activated")] = fire,
				[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0.5, 0) }) } :: any,
			}),
			scope:New("TextButton")({
				Name = "PullButton",
				AnchorPoint = Vector2.new(1, 1),
				Position = slotPosition("Pull"),
				Size = slotSize("Pull"),
				BackgroundColor3 = CYAN,
				Font = Enum.Font.FredokaOne,
				TextSize = 24,
				TextColor3 = Color3.new(1, 1, 1),
				TextStrokeTransparency = 0.4,
				Text = "PUXAR",
				Visible = scope:Computed(function(use)
					return use(touchButtons) and use(pulling)
				end),
				AutoButtonColor = false,
				[OnEvent("InputBegan")] = function(input: InputObject)
					if isPress(input) then
						beginHold(input)
					end
				end,
				[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0.5, 0) }) } :: any,
			}),
			-- No teclado e mouse não há botões: um aviso curto diz o que fazer.
			scope:New("TextLabel")({
				Name = "KeyboardHint",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0.74, 8),
				Size = UDim2.fromOffset(360, 28),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = 18,
				TextColor3 = Color3.new(1, 1, 1),
				TextStrokeTransparency = 0.3,
				Text = scope:Computed(function(use)
					return if use(pulling) then "Segure E ou o botão do mouse" else "Arpão recarregando..."
				end),
				Visible = scope:Computed(function(use)
					return not use(touchButtons) and (use(pulling) or use(onCooldown))
				end),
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
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and peek(pulling) then
			-- No toque isto fica de fora: arrastar o dedo é para girar a câmera.
			beginHold(input)
		elseif isPress(input) then
			fireAtPointer(Vector2.new(input.Position.X, input.Position.Y))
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

	-- Derrubado por um Brutamontes: o personagem cai e se levanta sozinho.
	NetClient.On("KnockedDown", function(seconds: any)
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if type(seconds) ~= "number" or not humanoid or not root or not root:IsA("BasePart") then
			return
		end
		humanoid.PlatformStand = true
		root:ApplyAngularImpulse(root.CFrame.RightVector * root.AssemblyMass * 12)
		task.delay(seconds, function()
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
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

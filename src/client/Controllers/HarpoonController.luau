--!strict
-- Disparo do Arpão no cliente: botão na tela (só no toque), mira assistida e recarga. Só envia
-- a intenção de disparar; quem decide é o servidor. O puxão fica no MinigameController.
-- Teclado e mouse: F ou clique no alien dispara.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Harpoon = require(ReplicatedStorage.Shared.Config.Harpoon)
local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Credentials = require(script.Parent.Parent.State.Credentials)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local TheftState = require(script.Parent.Parent.State.TheftState)
local TouchSlots = require(script.Parent.Parent.State.TouchSlots)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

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
	local pulling = scope:Value(false)
	local onCooldown = scope:Value(false)
	PullState.Observe(function(value)
		pulling:set(value)
	end)
	local touchButtons = scope:Value(false)
	InputMode.Observe(function(value)
		touchButtons:set(value)
	end)
	-- Carregando um alien roubado não há Arpão; com um ladrão por perto, o Bastão toma o lugar.
	local hidden = scope:Value(false)
	TheftState.Observe(function(carrying, batonMode)
		hidden:set(carrying or batonMode)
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

	-- A ferramenta escolhida dá o nome e o desenho do botão.
	local tool = scope:Value(Loadout.ToolById[Loadout.Default.Tool])
	local function readTool()
		local id = Players.LocalPlayer:GetAttribute("GearTool")
		local chosen = if type(id) == "string" then Loadout.ToolById[id] else nil
		tool:set(chosen or Loadout.ToolById[Loadout.Default.Tool])
	end
	Players.LocalPlayer:GetAttributeChangedSignal("GearTool"):Connect(readTool)
	readTool()

	-- Estado local (não reativo).
	local cooldownUntil = 0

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
				-- Alien de cápsula de evento vale para qualquer um.
				and (spot:GetAttribute("Capsule") == true or Credentials.CanEnter(spot:GetAttribute("Zone")))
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
	local function blocked(): boolean
		return peek(pulling) or peek(onCooldown) or TheftState.IsCarrying() or TheftState.IsStunned()
	end

	local function fire()
		if blocked() then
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
		if blocked() then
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

	local gui = scope:New("ScreenGui")({
		Name = "HuntHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		[Children] = {
			-- No teclado e mouse não há botões: um aviso curto explica a espera.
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
					return `{use(tool).DisplayName} recarregando...`
				end),
				Visible = scope:Computed(function(use)
					return not use(touchButtons) and not use(pulling) and use(onCooldown)
				end),
			}),
		},
	})

	-- O Arpão é a ação principal: o maior botão da tela.
	local button = Kit.Button(gui, "HarpoonButton", Theme.Colors.Accent, Theme.Radius.Round)
	scope:Hydrate(button.Root)({
		AnchorPoint = Vector2.new(1, 1),
		Position = slotPosition("Harpoon"),
		Size = slotSize("Harpoon"),
		Visible = scope:Computed(function(use)
			return use(touchButtons) and not use(pulling) and not use(hidden)
		end),
		[OnEvent("Activated")] = fire,
	})
	scope:Hydrate(button.Face)({
		BackgroundColor3 = scope:Computed(function(use)
			return if use(onCooldown) then Theme.Colors.SurfaceRaised else Theme.Colors.Accent
		end),
	})
	for _, option in Loadout.Tools do
		local icon = Icons.new(button.Face, option.Icon, UDim2.fromScale(0.52, 0.52))
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.fromScale(0.5, 0.1)
		scope:Hydrate(icon)({
			Visible = scope:Computed(function(use)
				return use(tool).Id == option.Id
			end),
		})
	end
	local caption = Kit.Label(button.Face, "Label", "", Theme.TextSize.Title, Theme.Colors.Text)
	caption.Position = UDim2.fromScale(0, 0.62)
	caption.Size = UDim2.fromScale(1, 0.26)
	scope:Hydrate(caption)({
		Text = scope:Computed(function(use)
			return if use(onCooldown) then "ESPERE" else use(tool).Button
		end),
	})

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.F then
			fire()
		elseif isPress(input) then
			fireAtPointer(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)

	NetClient.On("HarpoonResult", function(hit: any)
		if hit == false then
			startCooldown()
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
		if result ~= "Captured" then
			startCooldown()
		end
	end)

	RunService.RenderStepped:Connect(function()
		if cooldownUntil > 0 and os.clock() >= cooldownUntil then
			cooldownUntil = 0
			onCooldown:set(false)
		end
	end)
end

return HarpoonController

--!strict
-- Cena do primeiro encontro com cada espécie: perto de um alien solto nunca visto, a câmera chega
-- nele, entram as faixas de cinema e o cartão com nome, raridade e a dica de captura. Tocar,
-- clicar ou apertar uma tecla pula. Quem decide que foi visto é o servidor (EncounterSeen).
-- Desligável nas Configurações; com "reduzir movimento", só o cartão.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Encounter)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)

local AlienPuppet = require(script.Parent.Parent.Effects.AlienPuppet)
local HidePlayers = require(script.Parent.Parent.Effects.HidePlayers)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local AlienAct = require(script.Parent.Parent.State.AlienAct)
local IntroState = require(script.Parent.Parent.State.Intro)
local PullState = require(script.Parent.Parent.State.PullState)
local SettingsState = require(script.Parent.Parent.State.Settings)
local Theme = require(script.Parent.Parent.UI.Theme)
local Watch = require(script.Parent.Parent.UI.Watch)

local CHECK_SECONDS = 0.2
local ARRIVE_SECONDS = 0.55
local SKIP_AFTER = 0.5
local BAR = 0.1
-- Dorminhoco: quando acorda assustado e quando volta a dormir.
local STARTLE = 1.35
local DOZE = 2.2
local BUBBLE = Color3.fromRGB(205, 244, 255)

local player = Players.LocalPlayer

local EncounterController = {}

local playing = false
local shown: { [string]: boolean } = {}

local function isNew(speciesId: string): boolean
	local caught = player:GetAttribute(`Catalog_{speciesId}`)
	return not shown[speciesId]
		and player:GetAttribute(`Encounter_{speciesId}`) ~= true
		and (type(caught) ~= "number" or caught == 0)
end

local function find(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local spots = Workspace:FindFirstChild("HidingSpots")
	if not root or not root:IsA("BasePart") or not spots then
		return nil
	end
	for _, spot in spots:GetChildren() do
		local alien = spot:FindFirstChild("Alien")
		local owner = spot:GetAttribute("Owner")
		if
			alien
			and alien:IsA("BasePart")
			and alien:GetAttribute("ClaimedAt") == nil
			and (owner == nil or owner == player.UserId)
			and (alien.Position - root.Position).Magnitude <= Config.Distance
		then
			local speciesId = alien:GetAttribute("Species")
			if type(speciesId) == "string" and isNew(speciesId) then
				return alien
			end
		end
	end
	return nil
end

local function text(parent: Instance, content: string, color: Color3, y: number, height: number)
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, y)
	label.Size = UDim2.new(1, -24, 0, height)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Text = content
	label.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = height
	limit.Parent = label
end

local function slide(object: GuiObject, goal: UDim2, seconds: number)
	if Accessibility.ReducedMotion() then
		object.Position = goal
		return
	end
	TweenService:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Back), { Position = goal }):Play()
end

local function buildScreen(speciesId: string): ScreenGui
	local species = Species.ById[speciesId]
	local rarity = Rarities.ById[species.Rarity]
	local gui = Instance.new("ScreenGui")
	gui.Name = "EncounterHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 15

	for _, top in { true, false } do
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.AnchorPoint = Vector2.new(0, if top then 0 else 1)
		bar.Size = UDim2.fromScale(1, BAR)
		bar.Position = UDim2.fromScale(0, if top then -BAR else 1 + BAR)
		bar.Parent = gui
		slide(bar, UDim2.fromScale(0, if top then 0 else 1), 0.35)
	end

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Size = UDim2.new(0.8, 0, 0, 118)
	card.Position = UDim2.fromScale(0.5, 1.4)
	card.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
	card.Parent = gui
	Accessibility.Backing(card, 0.1)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(460, math.huge)
	limit.Parent = card
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex(rarity.Color)
	stroke.Thickness = 3
	stroke.Parent = card

	text(card, `NOVO ALIEN! · {Format.Upper(rarity.DisplayName)}`, Color3.fromHex(rarity.Color), 8, 18)
	text(card, species.DisplayName, Color3.new(1, 1, 1), 28, 40)
	text(card, Config.Tips[species.Behavior] or "", Theme.Colors.Accent, 72, 18)
	text(card, "toque para pular", Color3.fromRGB(160, 170, 195), 95, 13)
	slide(card, UDim2.new(0.5, 0, 1 - BAR, -12), 0.45)

	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

-- Direção (no plano) de onde se vê o alien sem rocha, duna ou parede na frente, a mais perto do
-- lado em que o jogador está.
local function clearSide(alien: BasePart, distance: number, height: number): Vector3
	local character = player.Character
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if character then { alien, character } else { alien }
	params.RespectCanCollide = false

	local root = character and character:FindFirstChild("HumanoidRootPart")
	local toward = if root and root:IsA("BasePart")
		then root.Position - alien.Position
		else alien.CFrame.LookVector
	local flat = Vector3.new(toward.X, 0, toward.Z)
	local base = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	for _, degrees in { 0, 35, -35, 70, -70, 110, -110, 150, -150, 180 } do
		local side = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(base)
		local open = true
		-- Confere também as bordas do enquadramento.
		for _, lean in { -18, 0, 18 } do
			local offset = CFrame.Angles(0, math.rad(lean), 0):VectorToWorldSpace(side) * distance
			local eye = offset + Vector3.new(0, height, 0)
			local focus = alien.Position - AlienAct.Offset(alien)
			if Workspace:Raycast(focus + eye, -eye, params) then
				open = false
				break
			end
		end
		if open then
			return side
		end
	end
	return base
end

local function run(alien: BasePart)
	local speciesId = alien:GetAttribute("Species") :: string
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	playing = true
	shown[speciesId] = true
	NetClient.Send("EncounterSeen", speciesId)

	local gui = buildScreen(speciesId)
	local moveCamera = not Accessibility.ReducedMotion()
	local from = camera.CFrame
	local oldType = camera.CameraType
	if moveCamera then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local sleeper = alien:GetAttribute("Sleeper") == true
	local size = alien.Size.Y
	local started = os.clock()
	-- Se ele ainda está aparecendo, a própria aparição é o susto.
	local appearing = AlienAct.Get(alien) ~= nil
	local startled, dozed, skip = appearing, appearing, false
	-- A cena do primeiro encontro acompanha a apresentação inteira.
	local intro = alien:GetAttribute("EmergedAt")
	local left = if appearing and type(intro) == "number" then intro - Workspace:GetServerTimeNow() else 0
	local seconds = math.max(Config.Seconds, left + 0.3)
	local distance, height = size * 3.1, size * 1.2
	local side = clearSide(alien, distance, height)
	-- O AlienMotionController vira o alien para a lente enquanto a cena dura.
	alien:SetAttribute("FaceTo", side)

	local input = UserInputService.InputBegan:Connect(function(object)
		local kind = object.UserInputType
		if
			os.clock() - started > SKIP_AFTER
			and (
				kind == Enum.UserInputType.Touch
				or kind == Enum.UserInputType.MouseButton1
				or kind == Enum.UserInputType.Keyboard
			)
		then
			skip = true
		end
	end)

	-- Com a câmera na cena, ninguém fica na frente do alien.
	local hidden = if moveCamera then HidePlayers.Start() else nil

	local function finish()
		if hidden then
			hidden.Restore()
		end
		RunService:UnbindFromRenderStep("Encounter")
		input:Disconnect()
		gui:Destroy()
		alien:SetAttribute("FaceTo", nil)
		if moveCamera then
			camera.CameraType = if oldType == Enum.CameraType.Scriptable
				then Enum.CameraType.Custom
				else oldType
		end
		if startled and not dozed and not PullState.IsActive() then
			alien:SetAttribute("Noise", nil)
		end
		playing = false
	end

	RunService:BindToRenderStep("Encounter", Enum.RenderPriority.Camera.Value + 1, function()
		local time = os.clock() - started
		if skip or time >= seconds or not alien.Parent or PullState.IsActive() or IntroState.IsActive() then
			finish()
			return
		end
		if hidden then
			hidden.Update()
		end
		if moveCamera then
			local orbit = CFrame.Angles(0, math.rad(16 - 26 * time / seconds), 0)
			local focus = alien.Position - AlienAct.Offset(alien)
			local eye = focus + orbit:VectorToWorldSpace(side) * distance + Vector3.new(0, height, 0)
			-- Mira abaixo do alien para ele ficar acima do cartão.
			local goal = CFrame.lookAt(eye, focus - Vector3.new(0, size * 0.2, 0))
			local part = math.min(time / ARRIVE_SECONDS, 1)
			camera.CFrame = from:Lerp(goal, part * part * (3 - 2 * part))
		end
		if sleeper then
			if not startled and time >= STARTLE then
				startled = true
				alien:SetAttribute("Noise", 1)
				AlienPuppet.Burst(
					alien.Position + alien.CFrame.LookVector * size * 0.5,
					AlienPuppet.Sparkle,
					BUBBLE,
					0.7,
					16
				)
				AlienPuppet.Say(alien.Position + Vector3.new(0, size, 0), "?!", Color3.new(1, 1, 1), 0.8)
			elseif startled and not dozed and time >= DOZE then
				dozed = true
				alien:SetAttribute("Noise", nil)
				AlienPuppet.Say(alien.Position + Vector3.new(0, size, 0), "Zzz...", Color3.new(1, 1, 1), 0.8)
			end
		end
	end)
end

function EncounterController:Start()
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			if
				not playing
				and SettingsState.Animations()
				and not IntroState.IsActive()
				and not PullState.IsActive()
				and not Watch.IsOpen()
				and player:GetAttribute("CarryingFrom") == nil
			then
				local alien = find()
				if alien then
					run(alien)
				end
			end
		end
	end)
end

return EncounterController

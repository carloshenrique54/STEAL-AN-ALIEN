--!strict
-- O relógio no mundo: ao abrir a tela (UI/Watch), avisa o servidor (para os outros verem a pose),
-- leva a câmera para a frente do personagem, que fica à esquerda, e liga o pulso ao holograma com
-- um feixe. Fecha ao andar, ao ser derrubado ou atordoado e ao morrer; puxão e alarme de roubo
-- fecham pelo Modal. Também é dono do botão RELÓGIO e das teclas M (menu), K, P e H.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local WatchLayout = require(ReplicatedStorage.Shared.Logic.WatchLayout)
local WatchPose = require(script.Parent.Parent.Effects.WatchPose)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local IntroState = require(script.Parent.Parent.State.Intro)
local MenuBar = require(script.Parent.Parent.UI.MenuBar)
local Theme = require(script.Parent.Parent.UI.Theme)
local Watch = require(script.Parent.Parent.UI.Watch)

local STEP = "Watch"
local ARRIVE_SECONDS = 0.4
local DISTANCE = 7
local NEAREST = 3
-- Alturas em relação ao meio do tronco.
local EYE = 1.6
local FOCUS = 0.5
-- Andou isto desde que abriu: fecha.
local MOVED = 1.5
-- M abre o menu na última aba; as outras teclas vão direto a uma.
local MENU_KEY = Enum.KeyCode.M
local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.K] = "Catalog",
	[Enum.KeyCode.P] = "Settings",
	[Enum.KeyCode.H] = "Controls",
}

local player = Players.LocalPlayer

local WatchController = {}

local function rootAndHumanoid(): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if root and root:IsA("BasePart") then root else nil, humanoid
end

-- Parede ou cenário entre o personagem e a lente: a câmera chega mais perto.
local function reach(from: Vector3, to: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(from, to - from, params)
	if not hit then
		return DISTANCE
	end
	return math.max(hit.Distance - 0.4, NEAREST)
end

local function hologramBeam(): (Beam, Part, Attachment)
	local target = Instance.new("Part")
	target.Name = "WatchHologram"
	target.Anchored = true
	target.CanCollide = false
	target.CanQuery = false
	target.CanTouch = false
	target.Transparency = 1
	target.Size = Vector3.one * 0.1
	local finish = Instance.new("Attachment")
	finish.Parent = target
	local start = Instance.new("Attachment")
	local beam = Instance.new("Beam")
	beam.Attachment0 = start
	beam.Attachment1 = finish
	beam.Color = ColorSequence.new(Theme.Colors.Accent)
	beam.Transparency = NumberSequence.new(0.35, 0.8)
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.Segments = 1
	beam.Width0 = 0.12
	beam.Enabled = false
	beam.Parent = target
	target.Parent = Workspace
	return beam, target, start
end

local stop: (() -> ())? = nil

local function start()
	local camera = Workspace.CurrentCamera
	local root, humanoid = rootAndHumanoid()
	if not camera or not root or not humanoid or humanoid.Health <= 0 then
		Watch.Close()
		return
	end
	NetClient.Send("WatchState", true)

	local opened = os.clock()
	local origin = root.Position
	local look = root.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z).Unit
	local from = camera.CFrame
	local oldType = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable

	local beam, target, wrist = hologramBeam()

	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function()
		local now, living = rootAndHumanoid()
		if
			not now
			or not living
			or living.Health <= 0
			or living.MoveDirection.Magnitude > 0.1
			or (now.Position - origin).Magnitude > MOVED
			or IntroState.IsActive()
		then
			Watch.Close()
			return
		end

		local focus = origin + Vector3.new(0, FOCUS, 0)
		local wanted = origin + forward * DISTANCE + Vector3.new(0, EYE, 0)
		local distance = reach(focus, wanted)
		local eye = origin + forward * distance + Vector3.new(0, EYE, 0)
		local base = CFrame.lookAt(eye, focus)
		local viewport = camera.ViewportSize
		local shift = WatchLayout.Shift(
			viewport.X / math.max(viewport.Y, 1),
			camera.FieldOfView,
			distance,
			Watch.Left / 2
		)
		local goal = base + base.RightVector * shift
		local part = if Accessibility.ReducedMotion()
			then 1
			else math.min((os.clock() - opened) / ARRIVE_SECONDS, 1)
		camera.CFrame = from:Lerp(goal, part * part * (3 - 2 * part))

		local worn = player.Character and player.Character:FindFirstChild("Watch")
		local screen = worn and worn:FindFirstChild(WatchLayout.ScreenName)
		if screen and screen:IsA("BasePart") and part >= 1 then
			wrist.Parent = screen
			local position, size = Watch.Area()
			local depth = (screen.Position - camera.CFrame.Position).Magnitude
			local ray = camera:ScreenPointToRay(position.X + 6, position.Y + size.Y / 2)
			target.Position = ray.Origin + ray.Direction * depth
			local tall = size.Y / viewport.Y * 2 * depth * math.tan(math.rad(camera.FieldOfView / 2))
			beam.Width1 = tall * 0.9
			beam.Enabled = true
		else
			beam.Enabled = false
		end
	end)

	stop = function()
		RunService:UnbindFromRenderStep(STEP)
		wrist:Destroy()
		target:Destroy()
		camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
		NetClient.Send("WatchState", false)
	end
end

function WatchController:Start()
	WatchPose.Start()
	Watch.Observe(function(open)
		if open and not stop then
			start()
		elseif not open and stop then
			stop()
			stop = nil
		end
	end)

	NetClient.On("KnockedDown", Watch.Close)
	player:GetAttributeChangedSignal("StunnedUntil"):Connect(Watch.Close)
	player.CharacterRemoving:Connect(Watch.Close)

	local function toggle(tab: string?)
		if not IntroState.IsActive() then
			Watch.Toggle(tab)
		end
	end
	MenuBar.Add({
		Name = "WatchButton",
		Id = "Watch",
		Order = 3,
		Label = "RELÓGIO",
		Color = Theme.Colors.Surface,
		Icon = "Watch",
		Activated = function()
			toggle(nil)
		end,
	})
	UserInputService.InputBegan:Connect(function(input, processed)
		local tab = KEYS[input.KeyCode]
		if not processed and (tab or input.KeyCode == MENU_KEY) then
			toggle(tab)
		end
	end)
end

return WatchController

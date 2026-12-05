--!strict
-- O monte de areia por onde um alien sai: o chão treme (torrões pulando e a câmera de quem está
-- perto), o monte sobe e fica até o alien ir embora. Só visual, local.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Map = require(ReplicatedStorage.Shared.Config.Map)
local Relief = require(ReplicatedStorage.Shared.Logic.Relief)
local Triangles = require(ReplicatedStorage.Shared.Visual.Triangles)

local CLUMPS = 11
-- Até onde a tremida chega à câmera, e quanto ela balança no pico.
local SHAKE_REACH = 45
local SHAKE_STUDS = 0.22
local LINGER = 1.5
local SINK = 1.2

local SandMound = {}

local shakes = 0

local function shakeCamera(center: Vector3, strength: () -> number)
	shakes += 1
	local name = `SandShake{shakes}`
	-- Depois da câmera do Roblox e da cena de encontro, que refazem o enquadramento a cada quadro.
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 2, function()
		local power = strength()
		if power < 0 then
			RunService:UnbindFromRenderStep(name)
			return
		end
		local camera = Workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not camera or not root or not root:IsA("BasePart") then
			return
		end
		local near = 1 - (root.Position - center).Magnitude / SHAKE_REACH
		if near <= 0 or power == 0 then
			return
		end
		local time = os.clock()
		local reach = SHAKE_STUDS * power * math.min(near * 1.5, 1)
		camera.CFrame += Vector3.new(math.sin(time * 53), math.sin(time * 71), math.sin(time * 61)) * reach
	end)
end

-- `ground` é o chão sob o alien, `size` a altura dele. O chão treme por `tremor` segundos e o
-- monte termina de subir junto.
function SandMound.Spawn(alien: BasePart, ground: Vector3, size: number, tremor: number, calm: boolean)
	local config = Map.Mound
	local spot = alien.Parent
	local height = size * 0.24
	local model = Instance.new("Model")
	model.Name = "SandMound"

	local heap = Relief.Heap({
		Group = "Sand",
		X = 0,
		Z = 0,
		Radius = size * 1.25,
		Height = height,
		Bottom = -0.15,
		Sides = config.Sides,
		Jitter = config.Jitter,
		Lean = 0,
		Seed = math.random(1, 10000),
		Layers = config.Layers,
		Color = config.Color,
		TopColor = config.TopColor,
	})
	for _, triangle in heap do
		Triangles.Build(model, triangle, ground, true)
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
		end
	end

	local clumps: { { Part: BasePart, Rest: CFrame, Phase: number } } = {}
	for index = 1, CLUMPS do
		local angle = index / CLUMPS * math.pi * 2 + math.random() * 0.5
		local distance = size * (1.05 + math.random() * 0.75)
		local wide = size * (0.1 + math.random() * 0.15)
		local part = Instance.new("Part")
		part.Name = "Clump"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Sand
		part.Color = Color3.fromHex(if index % 2 == 0 then config.Color else config.TopColor)
		part.Size = Vector3.new(wide, wide * 0.7, wide * 0.85)
		local rest = CFrame.new(
			ground + Vector3.new(math.cos(angle) * distance, wide * 0.2, math.sin(angle) * distance)
		) * CFrame.Angles(math.random() - 0.5, math.random() * math.pi * 2, math.random() - 0.5)
		part.CFrame = rest
		part.Parent = model
		table.insert(clumps, { Part = part :: BasePart, Rest = rest, Phase = math.random() * 10 })
	end

	local pivot = model:GetPivot()
	local buried = Vector3.new(0, height + 0.2, 0)
	model:PivotTo(pivot - buried)
	for _, clump in clumps do
		clump.Part.Transparency = 1
	end
	model.Parent = Workspace

	local started = os.clock()
	local goneAt: number? = nil
	-- Negativo encerra a tremida; zero é chão parado.
	local power = 0
	if not calm then
		shakeCamera(ground, function()
			return power
		end)
	end

	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local time = os.clock() - started
		if not goneAt and alien.Parent ~= spot then
			goneAt = os.clock()
		end
		local gone = if goneAt then os.clock() - goneAt - LINGER else -1
		if gone >= SINK then
			power = -1
			connection:Disconnect()
			model:Destroy()
			return
		end
		local shaking = time < tremor
		-- Cresce enquanto treme; no fim, afunda.
		local risen = math.min(time / tremor, 1)
		if gone > 0 then
			risen = 1 - gone / SINK
		end
		local jitter = if shaking and not calm
			then Vector3.new(math.sin(time * 47), 0, math.sin(time * 39)) * 0.08
			else Vector3.zero
		model:PivotTo(pivot - buried * (1 - risen) + jitter)
		power = if shaking then 0.35 + 0.65 * time / tremor elseif time < tremor + 0.2 then 1 else -1
		for _, clump in clumps do
			local hop = if shaking and not calm
				then math.max(0, math.sin(time * 19 + clump.Phase)) * size * 0.16 * risen
				else 0
			clump.Part.Transparency = if time < 0.25 then 1 else 0
			clump.Part.CFrame = clump.Rest
				- buried * (if gone > 0 then 1 - risen else 0)
				+ Vector3.new(0, hop, 0)
		end
	end)
end

return SandMound

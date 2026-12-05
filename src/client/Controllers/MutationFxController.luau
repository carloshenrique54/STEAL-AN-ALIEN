--!strict
-- Animações da mutação, só visuais: a máquina trabalhando (atributo BusyUntil: luzes na cor da
-- mutação que a roleta mostra no tubo, tremor até ela parar e fumaça no fim) e os aliens Glitch e
-- Cósmico (marca MutationFx).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.MutationChamber)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local AlienPaint = require(ReplicatedStorage.Shared.Visual.AlienPaint)

local SHAKE_STUDS = 0.18

type Machine = {
	Parts: { BasePart },
	Home: { CFrame },
	Lights: { BasePart },
	Colors: { Color3 },
	Tube: BasePart,
}

local MutationFxController = {}

local function part(parent: Instance?, name: string): BasePart?
	local child = parent and parent:FindFirstChild(name)
	return if child and child:IsA("BasePart") then child else nil
end

local function capture(model: Instance): Machine?
	local tube = part(model, "Tube")
	local cap = part(model, "Cap")
	local padLight = part(model, "PadLight")
	local screen = part(part(model, "Console"), "Screen")
	if not tube or not cap or not padLight or not screen then
		return nil
	end
	return {
		Parts = { tube, cap },
		Home = { tube.CFrame, cap.CFrame },
		Lights = { padLight, screen },
		Colors = { padLight.Color, screen.Color },
		Tube = tube,
	}
end

local function smoke(position: Vector3)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(5, 5, 5)
	holder.Position = position
	holder.Parent = Workspace
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Size = NumberSequence.new(3, 6)
	emitter.Transparency = NumberSequence.new(0.2, 1)
	emitter.Lifetime = NumberRange.new(0.8, 1.4)
	emitter.Speed = NumberRange.new(4, 9)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Enabled = false
	emitter.Parent = holder
	emitter:Emit(30)
	Debris:AddItem(holder, 2)
end

local function animateMachines(working: { [Instance]: Machine })
	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		return
	end
	local now = Workspace:GetServerTimeNow()

	for _, plot in plots:GetChildren() do
		local base = plot:FindFirstChild("Base")
		local model = base and base:FindFirstChild("MutationMachine")
		if not model then
			continue
		end
		local busyUntil = model:GetAttribute("BusyUntil")
		local state: Machine? = working[model]
		if type(busyUntil) == "number" then
			state = state or capture(model)
			if not state then
				continue
			end
			working[model] = state
			-- Treme mais conforme o fim chega, e para quando a roleta para no resultado.
			local alien = model:FindFirstChild("TubeAlien")
			local landed = alien ~= nil and alien:GetAttribute("Landed") == true
			local shown = alien and alien:GetAttribute("Mutation")
			local mutation = if type(shown) == "string" then Mutations.ById[shown] else nil
			local near = 1 - math.clamp((busyUntil - now) / Config.DurationSeconds, 0, 1)
			local reach = if landed then 0 else SHAKE_STUDS * (0.3 + near)
			local offset = Vector3.new(math.sin(now * 47), 0, math.cos(now * 59)) * reach
			for index, shaking in state.Parts do
				shaking.CFrame = state.Home[index] + offset
			end
			local lit = landed or math.floor(now * 6) % 2 == 0
			for index, light in state.Lights do
				light.Color = if mutation then Color3.fromHex(mutation.Color) else state.Colors[index]
				light.Transparency = if lit then 0 else 0.5
			end
		elseif state then
			working[model] = nil
			for index, shaking in state.Parts do
				shaking.CFrame = state.Home[index]
			end
			for index, light in state.Lights do
				light.Color = state.Colors[index]
				light.Transparency = 0
			end
			smoke(state.Tube.Position)
		end
	end

	-- Bases desfeitas (saída ou melhoria de nível).
	for model in working do
		if not model:IsDescendantOf(Workspace) then
			working[model] = nil
		end
	end
end

local function animateAliens(now: number)
	for _, body in CollectionService:GetTagged("MutationFx") do
		if not body:IsA("BasePart") then
			continue
		end
		local glitch = body:GetAttribute("Mutation") == "Glitch"
		local step = math.floor(now * 7)
		if glitch then
			body.Color = Color3.fromHSV((step * 0.37) % 1, 0.85, 1)
			AlienPaint.Skin(body)
		end
		for index, child in body:GetChildren() do
			if not child:IsA("BasePart") then
				continue
			end
			if glitch then
				local offset = child:GetAttribute("Offset")
				if typeof(offset) == "Vector3" then
					local jump = Vector3.new(
						math.noise(step * 0.73, index, 0.5),
						math.noise(step * 0.59, index, 1.5),
						math.noise(step * 0.91, index, 2.5)
					) * 1.6
					child.CFrame = body.CFrame * CFrame.new(offset + jump)
				end
			else
				local angle, radius = child:GetAttribute("Angle"), child:GetAttribute("Radius")
				if type(angle) == "number" and type(radius) == "number" then
					local speed = child:GetAttribute("Speed")
					local height = child:GetAttribute("Height")
					local tilt = child:GetAttribute("Tilt")
					local turn = angle + now * (if type(speed) == "number" then speed else 1.8)
					local lean = if typeof(tilt) == "Vector3" then tilt else Vector3.new(0.35, 0, 0.2)
					child.CFrame = body.CFrame
						* CFrame.new(0, if type(height) == "number" then height else 0, 0)
						* CFrame.Angles(lean.X, lean.Y, lean.Z)
						* CFrame.new(math.cos(turn) * radius, 0, math.sin(turn) * radius)
				end
			end
		end
	end
end

function MutationFxController:Start()
	local working: { [Instance]: Machine } = {}
	RunService.RenderStepped:Connect(function()
		animateMachines(working)
		animateAliens(os.clock())
	end)
end

return MutationFxController

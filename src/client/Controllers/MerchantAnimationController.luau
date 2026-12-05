--!strict
-- Jeito de cada mercador: cuida da própria loja seguindo a rotina da hora do servidor
-- (Logic/ShopRoutine, Config/ShopRoutines), com gestos (Logic/NpcMoves) e objetos na mão. Quando
-- alguém chega, larga o que faz, vem ao balcão e cumprimenta; comemora o negócio (atributo DealAt)
-- e os especiais chegam e vão embora com um clarão. Com menos movimento, fica no balcão. Só visual.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Merchants = require(ReplicatedStorage.Shared.Config.Merchants)
local Config = require(ReplicatedStorage.Shared.Config.NpcMoves)
local Routines = require(ReplicatedStorage.Shared.Config.ShopRoutines)
local HunterConfig = require(ReplicatedStorage.Shared.Config.HunterMoves)
local HunterMoves = require(ReplicatedStorage.Shared.Logic.HunterMoves)
local NpcMoves = require(ReplicatedStorage.Shared.Logic.NpcMoves)
local ShopLayout = require(ReplicatedStorage.Shared.Logic.ShopLayout)
local ShopRoutine = require(ReplicatedStorage.Shared.Logic.ShopRoutine)
local Burst = require(script.Parent.Parent.Effects.Burst)
local PoseLayers = require(script.Parent.Parent.Effects.PoseLayers)
local Rig = require(script.Parent.Parent.Effects.Rig)
local ShopFx = require(script.Parent.Parent.Effects.ShopFx)
local ShopProps = require(script.Parent.Parent.Effects.ShopProps)
local SpeechBox = require(script.Parent.Parent.Effects.SpeechBox)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local InstanceMemory = require(ReplicatedStorage.Shared.Util.InstanceMemory)

type Keeper = {
	Time: number,
	-- Último quadro em que a loja estava à vista.
	Seen: number,
	-- A hora do servidor, andando sem os trancos dos acertos do relógio.
	Clock: number,
	-- Alguém na frente da loja.
	Near: boolean,
	-- As juntas e a altura como estão na tela, atrás da pose pedida.
	Joints: { [string]: { number } },
	Lift: number,
	Torso: number,
	Head: number,
	-- Já viu quem está na frente da loja.
	Visited: boolean,
	GreetedAt: number,
	DealAt: number,
	Moment: NpcMoves.Moment?,
	-- Onde está no caminho da loja; nil até o primeiro quadro.
	Place: ShopRoutine.Place?,
	Yaw: number,
	-- O corpo na tela, atrás do ponto do caminho.
	Body: ShopRoutine.Body?,
	-- Ciclo das pernas e quanto de andar aparece (0 a 1).
	Phase: number,
	Walk: number,
	-- Passagem de um gesto para outro.
	Activity: string,
	From: NpcMoves.Pose?,
	Shown: NpcMoves.Pose?,
	Blend: number,
}

local keepers: { [Model]: Keeper } = {}

local MerchantAnimationController = {}

local function nearest(from: Vector3): (Vector3?, number)
	local best: Vector3? = nil
	local distance = math.huge
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local away = (root.Position - from).Magnitude
			if away < distance then
				best, distance = root.Position, away
			end
		end
	end
	return best, distance
end

local function keeperOf(model: Model, stall: Model): Keeper
	local known = keepers[model]
	if known then
		return known
	end
	local deal = stall:GetAttribute("DealAt")
	local keeper: Keeper = {
		Time = math.random() * 10,
		Seen = os.clock(),
		Clock = Workspace:GetServerTimeNow(),
		Near = false,
		Joints = {},
		Lift = 0,
		Torso = 0,
		Head = 0,
		Visited = false,
		GreetedAt = -math.huge,
		DealAt = if type(deal) == "number" then deal else 0,
		Moment = nil,
		Place = nil,
		Yaw = 0,
		Body = nil,
		Phase = 0,
		Walk = 0,
		Activity = "",
		From = nil,
		Shown = nil,
		Blend = 1,
	}
	keepers[model] = keeper
	InstanceMemory.Watch(keepers, model)
	return keeper
end

local function turnTo(from: number, to: number, alpha: number): number
	local change = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + change * alpha
end

type Step = {
	Activity: string?,
	Prop: string?,
	Walking: boolean,
	AtCounter: boolean,
}

-- Leva o mercador pela loja neste quadro e diz o que ele está fazendo.
local function move(stall: Model, model: Model, keeper: Keeper, visiting: boolean, delta: number): Step
	local routine = Routines.Routines[stall.Name]
	local origin = stall:GetAttribute("Origin")
	if not routine or typeof(origin) ~= "CFrame" then
		return { Activity = nil, Prop = nil, Walking = false, AtCounter = true }
	end
	local counter = ShopRoutine.Length(routine, "Counter")
	local calm = Accessibility.ReducedMotion()
	local server = Workspace:GetServerTimeNow()
	keeper.Clock += delta
	local drift = server - keeper.Clock
	keeper.Clock = if math.abs(drift) > 1 then server else keeper.Clock + drift * math.min(1, delta)
	local plan = ShopRoutine.Sample(routine, Routines.WalkSpeed, keeper.Clock)
	local spot, along = plan.Spot, plan.Along
	local place = keeper.Place
	if visiting or calm then
		spot, along = "Counter", counter
	elseif place and place.Spot ~= spot then
		-- Fora de hora (depois de atender): não vai até um ponto que já está acabando.
		local stop = plan.Stop
		local ending = stop ~= nil and stop.Seconds - plan.Elapsed < Routines.WorthSeconds
		if ending or (not stop and not plan.Next) then
			spot, along = place.Spot, 0
		end
	end
	local way = 1
	if not place or calm then
		place = { Spot = spot, Along = along }
	else
		local _
		place, _, way = ShopRoutine.Follow(routine, place, spot, along, Routines.HurrySpeed * delta)
	end
	local now = place :: ShopRoutine.Place
	keeper.Place = now

	local x, z = ShopRoutine.Point(routine, now.Spot, now.Along)
	local body, dx, dz = ShopRoutine.Glide(Routines.Glide, if calm then nil else keeper.Body, x, z, delta)
	keeper.Body = body
	local walking = body.Walking
	local length = ShopRoutine.Length(routine, now.Spot)
	local arrived = not walking and now.Spot == spot and math.abs(now.Along - length) < 0.05
	local travel = math.sqrt(dx * dx + dz * dz)
	local yaw = keeper.Yaw
	if travel > Routines.Glide.StartSpeed * delta then
		yaw = math.atan2(-dx, -dz)
	elseif arrived then
		local face = routine.Spots[now.Spot].Face
		yaw = math.atan2(-(face[1] - body.X), -(face[2] - body.Z))
	end
	keeper.Yaw = turnTo(keeper.Yaw, yaw, if calm then 1 else 1 - math.exp(-delta / Routines.TurnSeconds))
	model:PivotTo(origin * CFrame.new(body.X, ShopLayout.Floor, body.Z) * CFrame.Angles(0, keeper.Yaw, 0))
	keeper.Phase = (keeper.Phase + travel / Routines.Stride) % 1

	local activity: string? = nil
	local prop: string? = nil
	if arrived and not calm then
		if visiting then
			activity = "Serve"
		elseif plan.Stop then
			activity, prop = plan.Stop.Activity, plan.Stop.Prop
		end
	elseif walking and not visiting and way > 0 and plan.Next and plan.Next.Prop == "Junk" then
		prop = "Junk"
	end
	return {
		Activity = activity,
		Prop = prop,
		Walking = walking and not routine.Floats,
		AtCounter = arrived and now.Spot == "Counter",
	}
end

local function strike(stall: Model, from: Vector3)
	local origin = stall:GetAttribute("Origin")
	local camera = Workspace.CurrentCamera
	local anvil = Config.Anvil
	if
		typeof(origin) ~= "CFrame"
		or not camera
		or (camera.CFrame.Position - from).Magnitude > anvil.Distance
	then
		return
	end
	local at = origin:PointToWorldSpace(Vector3.new(anvil.At[1], anvil.At[2], anvil.At[3]))
	Burst.Scatter(at, Color3.fromRGB(255, 176, 56), Enum.Material.Neon, 6, 0.22, 11, 40, 0.4)
	Burst.Sound(at, anvil.Sound, anvil.Volume, anvil.Pitch)
end

-- A pose deste quadro: o gesto (com passagem suave) e, andando, o passo por cima.
local function posture(stall: Model, model: Model, keeper: Keeper, step: Step, delta: number): NpcMoves.Pose
	local key = step.Activity or ""
	if key ~= keeper.Activity then
		keeper.Activity = key
		keeper.From = keeper.Shown
		keeper.Blend = 0
	end
	keeper.Blend = math.min(1, keeper.Blend + delta / Routines.BlendSeconds)
	local blend = keeper.Blend * keeper.Blend * (3 - 2 * keeper.Blend)
	local pose = NpcMoves.Merchant(stall.Name, step.Activity, keeper.Time, keeper.Moment, Config.FadeSeconds)
	if keeper.From and keeper.Blend < 1 then
		pose = NpcMoves.Mix(keeper.From, pose, blend)
	end
	keeper.Shown = pose

	local change = delta / Routines.BlendSeconds
	keeper.Walk = math.clamp(keeper.Walk + (if step.Walking then change else -change), 0, 1)
	if keeper.Walk > 0 then
		local walk = HunterMoves.Walk(keeper.Phase, false)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local height = if humanoid then humanoid.HipHeight else HunterConfig.HipHeight
		local stride: NpcMoves.Pose = {
			Joints = walk.Joints,
			Lift = HunterMoves.Offset(walk) * height / HunterConfig.HipHeight,
			Spin = 0,
		}
		if step.Prop == "Junk" then
			for name, angles in NpcMoves.Carry() do
				stride.Joints[name] = angles
			end
		end
		stride.Spin = pose.Spin
		pose = NpcMoves.Mix(pose, stride, keeper.Walk * keeper.Walk * (3 - 2 * keeper.Walk))
		pose.Spin = stride.Spin
	end
	return pose
end

-- Escreve a pose em todas as juntas, com cada uma alcançando o alvo aos poucos: nada volta ao
-- parado do Roblox no meio do caminho.
local function apply(model: Model, keeper: Keeper, pose: NpcMoves.Pose, delta: number, calm: boolean)
	local ease = 1 - math.exp(-delta / Config.SmoothSeconds)
	local first = next(keeper.Joints) == nil
	local lift = if calm then 0 else pose.Lift
	keeper.Lift += (lift - keeper.Lift) * (if first then 1 else ease)
	local amount = if calm then Config.CalmAmount else 1
	for partName, jointName in Rig do
		local angles = pose.Joints[partName]
		local x, y, z = 0, 0, 0
		if angles then
			x, y, z = angles[1], angles[2], angles[3]
		end
		if partName == "UpperTorso" then
			x += Config.Breath * math.sin(keeper.Time * 2.2)
			y += keeper.Torso
		elseif partName == "Head" then
			y += keeper.Head
		end
		local shown = keeper.Joints[partName]
		if not shown then
			shown = { x, y, z }
			keeper.Joints[partName] = shown
		end
		shown[1] += (x - shown[1]) * ease
		shown[2] += (y - shown[2]) * ease
		shown[3] += (z - shown[3]) * ease
		local joint = PoseLayers.Joint(model, partName, jointName)
		if joint then
			local goal = CFrame.Angles(math.rad(shown[1]), math.rad(shown[2]), math.rad(shown[3]))
			if partName == "LowerTorso" then
				-- O giro da comemoração não passa pela suavização, senão desenrolaria no fim.
				local spin = if calm then 0 else pose.Spin
				joint.Transform = CFrame.new(0, keeper.Lift, 0) * CFrame.Angles(0, math.rad(spin), 0) * goal
			else
				joint.Transform = joint.Transform:Lerp(goal, amount)
			end
		end
	end
end

local function update(stall: Model, delta: number)
	local camera = Workspace.CurrentCamera
	local origin = stall:GetAttribute("Origin")
	if not camera or typeof(origin) ~= "CFrame" then
		return
	end
	if (camera.CFrame.Position - origin.Position).Magnitude > Config.ViewDistance then
		return
	end
	local calm = Accessibility.ReducedMotion()
	if not calm then
		ShopFx.Update(stall, os.clock())
	end
	local model = stall:FindFirstChild("Keeper")
	if not model or not model:IsA("Model") then
		return
	end
	local root = model.PrimaryPart
	local voice = Config.Voices[stall.Name]
	if not root or not voice then
		return
	end
	local keeper = keeperOf(model, stall)
	local clock = os.clock()
	-- De volta depois de ficar longe: já está onde a rotina manda.
	if clock - keeper.Seen > 0.5 then
		keeper.Place = nil
		keeper.Body = nil
		keeper.Clock = Workspace:GetServerTimeNow()
		table.clear(keeper.Joints)
	end
	keeper.Seen = clock
	local before = keeper.Time
	keeper.Time += delta
	local moment = keeper.Moment
	if moment then
		moment.Elapsed += delta
		if moment.Elapsed >= moment.Duration then
			keeper.Moment = nil
		end
	end

	local deal = stall:GetAttribute("DealAt")
	if type(deal) == "number" and deal ~= keeper.DealAt then
		keeper.DealAt = deal
		-- Negócios em sequência não recomeçam a comemoração.
		if not keeper.Moment or keeper.Moment.Name ~= "Deal" then
			keeper.Moment = { Name = "Deal", Elapsed = 0, Duration = Config.DealSeconds }
		end
	end

	local _, frontDistance = nearest(origin:PointToWorldSpace(Vector3.new(0, 3, Config.Front)))
	local near = frontDistance <= (if keeper.Near then Config.LeaveDistance else Config.GreetDistance)
	keeper.Near = near
	local trading = keeper.Moment ~= nil and keeper.Moment.Name == "Deal"
	local step = move(stall, model, keeper, near or trading, delta)

	if near and step.AtCounter and not keeper.Visited then
		keeper.Visited = true
		if not trading and clock - keeper.GreetedAt >= Config.GreetAgainSeconds then
			keeper.GreetedAt = clock
			keeper.Moment = { Name = "Greet", Elapsed = 0, Duration = Config.GreetSeconds }
			SpeechBox.Say(
				root,
				root.Position + Vector3.new(0, Config.SpeechHeight, 0),
				voice.Phrases[math.random(#voice.Phrases)],
				Config.SpeechSeconds,
				voice.Pitch
			)
		end
	elseif not near then
		keeper.Visited = false
	end

	local torso, head = 0, 0
	local target, distance = nearest(root.Position)
	-- Olha para quem está perto quando não está ocupado nem andando.
	if target and distance <= Config.LookDistance and not step.Walking and (near or step.Activity == nil) then
		local relative = root.CFrame:PointToObjectSpace(target)
		torso, head = NpcMoves.Turn(relative.X, relative.Z, Config.TorsoTurn, Config.HeadTurn)
	end
	local ease = math.min(1, delta / Config.TurnSeconds)
	keeper.Torso += (torso - keeper.Torso) * ease
	keeper.Head += (head - keeper.Head) * ease

	local pose = posture(stall, model, keeper, step, delta)
	local busy = keeper.Moment ~= nil
	ShopProps.Show(model, if busy then nil else step.Prop)
	ShopProps.Juggle(model, keeper.Time, pose.Lift)
	if step.Activity == "Hammer" and not busy and NpcMoves.Struck(before, keeper.Time) then
		strike(stall, root.Position)
	end

	apply(model, keeper, pose, delta, calm)
end

-- Clarão onde um especial monta ou desmonta a barraca.
local function flare(position: Vector3, merchant: Merchants.Merchant)
	local color = Color3.fromHex(merchant.Color)
	if not Accessibility.ReducedMotion() then
		Burst.Flash(position + Vector3.new(0, 5, 0), color, 14, 0.5)
		Burst.Column(position, color, 7, 60, 1)
		Burst.Scatter(position + Vector3.new(0, 4, 0), color, Enum.Material.Neon, 18, 0.9, 26, 35, 1.2)
	end
	for _, side in { -5, 5 } do
		Burst.Dust(position + Vector3.new(side, 0.5, 0), Color3.fromRGB(222, 178, 120), 4)
	end
end

local function isSpecial(stall: Instance): Merchants.Merchant?
	for _, merchant in Merchants.Special do
		if merchant.Id == stall.Name then
			return merchant
		end
	end
	return nil
end

function MerchantAnimationController:Start()
	local folder = Workspace:WaitForChild("Merchants")
	local places: { [Instance]: Vector3 } = {}
	folder.ChildAdded:Connect(function(stall)
		local merchant = isSpecial(stall)
		if merchant and stall:IsA("Model") then
			task.defer(function()
				local position = stall:GetPivot().Position
				local origin = stall:GetAttribute("Origin")
				if typeof(origin) == "CFrame" then
					position = origin.Position
				end
				places[stall] = position
				flare(position, merchant)
			end)
		end
	end)
	folder.ChildRemoved:Connect(function(stall)
		local merchant = isSpecial(stall)
		local position = places[stall]
		places[stall] = nil
		if merchant and position then
			flare(position, merchant)
		end
	end)
	for _, stall in folder:GetChildren() do
		local origin = stall:GetAttribute("Origin")
		if isSpecial(stall) and typeof(origin) == "CFrame" then
			places[stall] = origin.Position
		end
	end
	PoseLayers.Add(3, function(delta: number)
		for _, stall in folder:GetChildren() do
			if stall:IsA("Model") then
				update(stall, delta)
			end
		end
	end)
end

return MerchantAnimationController

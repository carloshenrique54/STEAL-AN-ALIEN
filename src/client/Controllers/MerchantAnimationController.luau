--!strict
-- Jeito de cada mercador (Logic/NpcMoves) por cima do parado do Roblox: olha para quem chega,
-- cumprimenta com um balão, comemora o negócio (atributo DealAt da barraca) e os especiais chegam
-- e vão embora com um clarão. Só visual.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Merchants = require(ReplicatedStorage.Shared.Config.Merchants)
local Config = require(ReplicatedStorage.Shared.Config.NpcMoves)
local NpcMoves = require(ReplicatedStorage.Shared.Logic.NpcMoves)
local Burst = require(script.Parent.Parent.Effects.Burst)
local PoseLayers = require(script.Parent.Parent.Effects.PoseLayers)
local Rig = require(script.Parent.Parent.Effects.Rig)
local SpeechBox = require(script.Parent.Parent.Effects.SpeechBox)
local Accessibility = require(script.Parent.Parent.State.Accessibility)

type Keeper = {
	Time: number,
	Torso: number,
	Head: number,
	-- Alguém estava perto no quadro anterior.
	Visited: boolean,
	GreetedAt: number,
	DealAt: number,
	Moment: NpcMoves.Moment?,
}

local keepers: { [Model]: Keeper } = setmetatable({}, { __mode = "k" }) :: any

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
		Torso = 0,
		Head = 0,
		Visited = false,
		GreetedAt = -math.huge,
		DealAt = if type(deal) == "number" then deal else 0,
		Moment = nil,
	}
	keepers[model] = keeper
	return keeper
end

local function update(stall: Model, delta: number)
	local model = stall:FindFirstChild("Keeper")
	local camera = Workspace.CurrentCamera
	if not model or not model:IsA("Model") or not camera then
		return
	end
	local root = model.PrimaryPart
	local voice = Config.Voices[stall.Name]
	if not root or not voice or (camera.CFrame.Position - root.Position).Magnitude > Config.ViewDistance then
		return
	end
	local keeper = keeperOf(model, stall)
	keeper.Time += delta
	local moment = keeper.Moment
	if moment then
		moment.Elapsed += delta
		if moment.Elapsed >= moment.Duration then
			keeper.Moment = nil
		end
	end

	local target, distance = nearest(root.Position)
	local near = distance <= Config.GreetDistance
	local clock = os.clock()
	if near and not keeper.Visited and clock - keeper.GreetedAt >= Config.GreetAgainSeconds then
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
	keeper.Visited = near

	local deal = stall:GetAttribute("DealAt")
	if type(deal) == "number" and deal ~= keeper.DealAt then
		keeper.DealAt = deal
		-- Negócios em sequência não recomeçam a comemoração.
		if not keeper.Moment or keeper.Moment.Name ~= "Deal" then
			keeper.Moment = { Name = "Deal", Elapsed = 0, Duration = Config.DealSeconds }
		end
	end

	local torso, head = 0, 0
	if target and distance <= Config.LookDistance then
		local relative = root.CFrame:PointToObjectSpace(target)
		torso, head = NpcMoves.Turn(relative.X, relative.Z, Config.TorsoTurn, Config.HeadTurn)
	end
	local ease = math.min(1, delta / Config.TurnSeconds)
	keeper.Torso += (torso - keeper.Torso) * ease
	keeper.Head += (head - keeper.Head) * ease

	local calm = Accessibility.ReducedMotion()
	local pose = NpcMoves.Merchant(stall.Name, keeper.Time, keeper.Moment, Config.FadeSeconds)
	local amount = if calm then Config.CalmAmount else 1
	for partName, angles in pose.Joints do
		local joint = PoseLayers.Joint(model, partName, Rig[partName])
		if joint then
			local x, y, z = angles[1], angles[2], angles[3]
			if partName == "UpperTorso" then
				y += keeper.Torso
			elseif partName == "Head" then
				y += keeper.Head
			end
			local goal = CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
			joint.Transform = joint.Transform:Lerp(goal, amount)
		end
	end
	-- Gestos que não tomam o tronco ainda assim viram para o jogador.
	local turns: { [string]: number } = { UpperTorso = keeper.Torso, Head = keeper.Head }
	for partName, turn in turns do
		local joint = not pose.Joints[partName] and PoseLayers.Joint(model, partName, Rig[partName])
		if joint then
			PoseLayers.Nudge(joint, CFrame.Angles(0, math.rad(turn), 0))
		end
	end
	local body = PoseLayers.Joint(model, "LowerTorso", Rig.LowerTorso)
	if body then
		local lift = if calm then 0 else pose.Lift
		local spin = if calm then 0 else pose.Spin
		PoseLayers.Nudge(body, CFrame.new(0, lift, 0) * CFrame.Angles(0, math.rad(spin), 0))
	end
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
		if isSpecial(stall) and stall:IsA("Model") then
			places[stall] = stall:GetPivot().Position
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

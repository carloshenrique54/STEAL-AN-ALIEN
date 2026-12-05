--!strict
-- A zona restrita na tela: os soldados descem em volta do invasor (qualquer um vê), correm atrás
-- dele e atiram quando o servidor manda (GuardShot). Quem invade ganha borda vermelha, faixa e
-- sirene. Pouso, mira, coice e decolagem são poses (Logic/NpcMoves). Só desenho: o GuardService
-- decide tudo.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Intrusion)
local NpcConfig = require(ReplicatedStorage.Shared.Config.NpcMoves)
local NpcMoves = require(ReplicatedStorage.Shared.Logic.NpcMoves)
local Burst = require(script.Parent.Parent.Effects.Burst)
local PoseLayers = require(script.Parent.Parent.Effects.PoseLayers)
local Rig = require(script.Parent.Parent.Effects.Rig)
local Soldier = require(script.Parent.Parent.Guards.Soldier)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Audio = require(script.Parent.Parent.State.Audio)
local IntroState = require(script.Parent.Parent.State.Intro)
local Kit = require(script.Parent.Parent.UI.Kit)
local Plate = require(script.Parent.Parent.UI.Plate)
local Theme = require(script.Parent.Parent.UI.Theme)

local RED = Color3.fromRGB(255, 45, 45)
local TRACER = Color3.fromRGB(255, 214, 64)
local BEEP_ID = "rbxasset://sounds/electronicpingshort.wav"
local SIREN_SECONDS = 0.3
local LEAVE_SECONDS = Config.TakeOffSeconds
-- Altura do centro do corpo em relação aos pés.
local ROOT_HEIGHT = 3
-- Quanto o soldado continua correndo depois do último passo (o alvo replicado anda aos trancos).
local RUN_HOLD_SECONDS = 0.2
local RUN_MIN_SPEED = 2
local PROBE_UP = 12
local PROBE_DOWN = 60
local SAND = Color3.fromRGB(222, 178, 120)
local BRASS = Color3.fromRGB(240, 190, 80)
local Moves = NpcConfig.Soldier

local player = Players.LocalPlayer

type Squad = {
	Folder: Folder,
	Soldiers: { Model },
	Gaits: { (running: boolean) -> () },
	SteppedAt: { number },
	Feet: { Vector3 },
	Shooter: number,
	-- os.clock() em que o alarme acabou (os soldados sobem de volta).
	LeftAt: number?,
	Anchor: Vector3,
	-- os.clock() do pouso e de cada tiro; Raised = quanto o rifle está erguido (0 a 1).
	LandedAt: number?,
	ShotAt: { number },
	Raised: number,
	TookOff: boolean,
}

local squads: { [Player]: Squad } = {}

local GuardController = {}

local function rootOf(who: Player): BasePart?
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function sound(parent: Instance, pitch: number, volume: number)
	local new = Instance.new("Sound")
	new.SoundId = BEEP_ID
	new.PlaybackSpeed = pitch
	new.Volume = volume
	new.RollOffMaxDistance = 160
	Audio.Add(new)
	new.Parent = parent
	new:Play()
	Debris:AddItem(new, 2)
end

-- Lugar do soldado `index` em volta do alvo.
local function post(index: number, feet: Vector3): Vector3
	local angle = (index - 0.5) / Config.Soldiers * 2 * math.pi
	return feet + Vector3.new(math.cos(angle) * Config.Distance, 0, math.sin(angle) * Config.Distance)
end

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include

-- O lugar com a altura do cenário ali embaixo (areia irregular, morros); sem nada, a do alvo.
local function onGround(at: Vector3, fallback: number): Vector3
	local scenery = Workspace:FindFirstChild("Scenery")
	ground.FilterDescendantsInstances = if scenery then { scenery } else {}
	local hit = Workspace:Raycast(
		Vector3.new(at.X, fallback + PROBE_UP, at.Z),
		Vector3.new(0, -PROBE_DOWN, 0),
		ground
	)
	return Vector3.new(at.X, if hit then hit.Position.Y else fallback, at.Z)
end

local function spawnSquad(root: BasePart): Squad
	local folder = Instance.new("Folder")
	folder.Name = "Guards"
	local squad: Squad = {
		Folder = folder,
		Soldiers = {},
		Gaits = {},
		SteppedAt = {},
		Feet = {},
		Shooter = 0,
		LeftAt = nil,
		Anchor = root.Position,
		LandedAt = nil,
		ShotAt = {},
		Raised = 0,
		TookOff = false,
	}
	local feet = root.Position - Vector3.new(0, ROOT_HEIGHT, 0)
	for index = 1, Config.Soldiers do
		local soldier = Soldier.Build()
		squad.Feet[index] = onGround(post(index, feet), feet.Y)
		soldier:PivotTo(CFrame.new(squad.Feet[index] + Vector3.new(0, Config.DropHeight, 0)))
		soldier.Parent = folder
		squad.Soldiers[index] = soldier
		squad.SteppedAt[index] = 0
	end
	folder.Parent = Workspace
	-- As animações só carregam com o personagem já no mundo.
	for index, soldier in squad.Soldiers do
		squad.Gaits[index] = Soldier.Animate(soldier)
	end
	return squad
end

local function moveSquad(squad: Squad, who: Player, root: BasePart?, delta: number, clock: number)
	local target = if root then root.Position else squad.Anchor
	squad.Anchor = target
	local feet = target - Vector3.new(0, ROOT_HEIGHT, 0)
	local arrives = who:GetAttribute("IntrusionAt")
	local falling = if type(arrives) == "number"
		then math.clamp((arrives - Workspace:GetServerTimeNow()) / Config.WarnSeconds, 0, 1)
		else 0
	local left = squad.LeftAt
	-- Antes de decolar, um agachamento.
	local crouching = Moves.TakeOffCrouchSeconds
	local leaving = if left
		then math.clamp((clock - left - crouching) / (LEAVE_SECONDS - crouching), 0, 1)
		else 0
	local landed = falling == 0 and not squad.LandedAt and not left
	if landed then
		squad.LandedAt = clock
	end
	local takingOff = left ~= nil and clock - left >= crouching and not squad.TookOff
	if takingOff then
		squad.TookOff = true
	end
	local ready = squad.LandedAt ~= nil and not left
	local step = delta / Moves.RaiseSeconds
	squad.Raised = math.clamp(squad.Raised + (if ready then step else -step), 0, 1)
	for index, soldier in squad.Soldiers do
		local at = squad.Feet[index]
		if not left then
			local goal = post(index, feet)
			local offset = Vector3.new(goal.X - at.X, 0, goal.Z - at.Z)
			local reach = Config.RunSpeed * delta
			local move = if offset.Magnitude <= reach then offset else offset.Unit * reach
			if move.Magnitude > RUN_MIN_SPEED * delta then
				squad.SteppedAt[index] = clock
			end
			at = onGround(at + move, feet.Y)
			squad.Feet[index] = at
		end
		if landed or takingOff then
			Burst.Dust(at + Vector3.new(0, 0.5, 0), SAND, 3)
		end
		squad.Gaits[index](falling == 0 and not left and clock - squad.SteppedAt[index] < RUN_HOLD_SECONDS)
		-- Chegam e vão embora de jetpack, balançando um pouco no ar.
		local flying = falling > 0 or (left ~= nil and clock - left >= crouching)
		Soldier.SetThrust(soldier, flying)
		local sway = if flying and not Accessibility.ReducedMotion()
			then math.sin(clock * 7 + index * 2) * 0.35 * math.max(falling, leaving)
			else 0
		local height = falling * falling * Config.DropHeight + leaving * leaving * Config.DropHeight + sway
		local position = at + Vector3.new(0, height, 0)
		local look = Vector3.new(target.X, position.Y, target.Z)
		if (look - position).Magnitude < 0.1 then
			look = position - Vector3.zAxis
		end
		soldier:PivotTo(CFrame.lookAt(position, look))
	end
end

local function nudge(soldier: Model, partName: string, x: number, y: number?)
	local joint = PoseLayers.Joint(soldier, partName, Rig[partName])
	if joint then
		local offset = CFrame.Angles(math.rad(x), 0, 0)
		PoseLayers.Nudge(joint, if y then offset + Vector3.new(0, y, 0) else offset)
	end
end

-- Agachamento do pouso ou da decolagem, mira na altura do alvo, rifle baixo no ar e coice.
local function pose(squad: Squad, clock: number)
	local crouch = 0
	local left = squad.LeftAt
	local landed = squad.LandedAt
	if left then
		local part = (clock - left) / (Moves.TakeOffCrouchSeconds * 2)
		crouch = if part < 1 then math.sin(part * math.pi) else 0
	elseif landed then
		local part = (clock - landed) / Moves.LandSeconds
		crouch = if part < 1 then math.sin(math.sqrt(part) * math.pi) else 0
	end
	if Accessibility.ReducedMotion() then
		crouch = 0
	end
	local legs = NpcMoves.Crouch(crouch)
	for index, soldier in squad.Soldiers do
		local feet = squad.Feet[index]
		local flat = Vector3.new(squad.Anchor.X - feet.X, 0, squad.Anchor.Z - feet.Z).Magnitude
		local aim = NpcMoves.Aim(squad.Anchor.Y - (soldier:GetPivot().Position.Y + 4), flat, Moves.MaxAim)
			* squad.Raised
		local kick = NpcMoves.Recoil(clock - (squad.ShotAt[index] or -math.huge), Moves.RecoilSeconds)
		for partName, angles in legs do
			if partName ~= "UpperTorso" then
				nudge(soldier, partName, angles[1])
			end
		end
		nudge(soldier, "LowerTorso", 0, -Moves.CrouchDrop * crouch)
		nudge(soldier, "UpperTorso", legs.UpperTorso[1] + aim * 0.5 + 9 * kick)
		nudge(soldier, "Head", aim * 0.2 - 5 * kick)
		nudge(soldier, "RightUpperArm", aim * 0.5 + 20 * kick + Moves.LoweredArm * (1 - squad.Raised))
		nudge(soldier, "RightHand", 12 * kick)
	end
end

local function fire(squad: Squad, root: BasePart)
	squad.Shooter = squad.Shooter % #squad.Soldiers + 1
	local soldier = squad.Soldiers[squad.Shooter]
	local muzzle = soldier:FindFirstChild("Muzzle")
	if not muzzle or not muzzle:IsA("BasePart") then
		return
	end
	squad.ShotAt[squad.Shooter] = os.clock()
	local from = muzzle.Position
	Burst.Scatter(from - soldier:GetPivot().LookVector * 2, BRASS, Enum.Material.Metal, 1, 0.35, 12, 55, 0.5)
	local to = root.Position + Vector3.new(math.random() - 0.5, math.random() - 0.2, math.random() - 0.5)
	local length = (to - from).Magnitude
	local function spark(size: Vector3, frame: CFrame, seconds: number)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = TRACER
		part.Size = size
		part.CFrame = frame
		part.Parent = squad.Folder
		Debris:AddItem(part, seconds)
	end
	spark(Vector3.new(0.25, 0.25, length), CFrame.lookAt(from:Lerp(to, 0.5), to), 0.09)
	spark(Vector3.one * 1.2, CFrame.new(from), 0.06)
	spark(Vector3.one * 0.9, CFrame.new(to), 0.12)
	sound(muzzle, 2.6 + math.random() * 0.3, 0.35)
end

local function buildHud(): (ScreenGui, Frame, UIStroke, Frame, TextLabel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "AlarmHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	-- Urgente: por cima do HUD e do balão do tutorial.
	gui.DisplayOrder = 4
	gui.Enabled = false

	local border = Instance.new("Frame")
	border.Name = "Border"
	border.Size = UDim2.new(1, -16, 1, -16)
	border.Position = UDim2.fromOffset(8, 8)
	border.BackgroundTransparency = 1
	border.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = RED
	stroke.Thickness = 8
	stroke.Parent = border
	local rounded = Instance.new("UICorner")
	rounded.CornerRadius = UDim.new(0, 14)
	rounded.Parent = border

	local banner = Plate.Alarm(gui, "Banner", RED)
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.fromScale(0.5, 0.25)
	banner.Size = UDim2.new(0.5, 0, 0, 40)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(260, 40)
	limit.MaxSize = Vector2.new(420, 40)
	limit.Parent = banner
	local text = Kit.Label(banner, "Text", "", Theme.TextSize.Body, Theme.Colors.Light)
	text.Position = UDim2.fromOffset(8, 4)
	text.Size = UDim2.new(1, -16, 1, -8)
	text.TextScaled = true
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 18
	textLimit.Parent = text
	Kit.Inked(text)

	gui.Parent = player:WaitForChild("PlayerGui")
	return gui, border, stroke, banner, text
end

function GuardController:Start()
	local gui, _, stroke, _, text = buildHud()
	local nextSiren = 0
	local sirenHigh = false

	local function drop(who: Player)
		local squad = squads[who]
		if squad then
			squad.Folder:Destroy()
			squads[who] = nil
		end
	end
	Players.PlayerRemoving:Connect(drop)

	NetClient.On("GuardShot", function(userId: any)
		local who = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
		local squad = who and squads[who]
		local root = who and rootOf(who)
		if squad and root then
			fire(squad, root)
		end
	end)

	PoseLayers.Add(4, function()
		local clock = os.clock()
		for _, squad in squads do
			pose(squad, clock)
		end
	end)

	RunService.Stepped:Connect(function()
		for _, squad in squads do
			for _, soldier in squad.Soldiers do
				Soldier.Ghost(soldier)
			end
		end
	end)

	RunService.RenderStepped:Connect(function(delta)
		local clock = os.clock()
		for _, who in Players:GetPlayers() do
			local wanted = who:GetAttribute("Intrusion") ~= nil
			local root = rootOf(who)
			local current: Squad? = squads[who]
			if wanted and root and (not current or current.LeftAt) then
				drop(who)
				squads[who] = spawnSquad(root)
				sound(root, 0.7, 0.7)
			end
			local squad: Squad? = squads[who]
			if squad then
				if not wanted and not squad.LeftAt then
					squad.LeftAt = clock
				end
				local left = squad.LeftAt
				if left and clock - left >= LEAVE_SECONDS then
					drop(who)
				else
					-- Depois do alarme os soldados ficam onde estavam, mesmo que o alvo reapareça.
					moveSquad(squad, who, if left then nil else root, delta, clock)
				end
			end
		end

		local mine = player:GetAttribute("Intrusion") ~= nil and not IntroState.IsActive()
		gui.Enabled = mine
		if not mine then
			return
		end
		local arrives = player:GetAttribute("IntrusionAt")
		local wait = if type(arrives) == "number" then arrives - Workspace:GetServerTimeNow() else 0
		text.Text = if wait > 0
			then `ALARME! Saia da área: tiros em {math.ceil(wait)} s`
			else "SOLDADOS ATIRANDO! CORRA PARA FORA!"
		-- Com menos movimento a borda fica acesa, sem piscar.
		local lit = Accessibility.ReducedMotion() or math.floor(clock * 4) % 2 == 0
		stroke.Transparency = if lit then 0 else 0.75
		if clock >= nextSiren then
			nextSiren = clock + SIREN_SECONDS
			sirenHigh = not sirenHigh
			sound(SoundService, if sirenHigh then 1.4 else 0.9, 0.5)
		end
	end)
end

return GuardController

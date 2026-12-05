--!strict
-- Roubo (GDD seção 10): segurar "Roubar" na câmara alheia, carregar o alien devagar até uma
-- câmara própria, e o Bastão Atordoante do dono ou de um amigo. As regras ficam em Logic/Steal;
-- a posse só passa em AlienService:CompleteTheft. O cliente só manda a intenção de bater.
--
-- Replicado para o cliente:
--   Player (ladrão)  CarryingFrom (UserId da vítima), CarrySpecies, CarryMutation,
--                    CarryUntil (relógio do jogo), CarryDefenders (",id,id,")
--   Player (todos)   StunnedUntil (relógio do jogo), FreeChambers
--   Base da vítima   Alarm

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Security = require(ReplicatedStorage.Shared.Config.Security)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local BaseLayout = require(ReplicatedStorage.Shared.Logic.BaseLayout)
local Laser = require(ReplicatedStorage.Shared.Logic.Laser)
local Steal = require(ReplicatedStorage.Shared.Logic.Steal)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Types = require(ReplicatedStorage.Shared.Types)
local AlienModel = require(script.Parent.Parent.Aliens.AlienModel)
local NetServer = require(script.Parent.Parent.Net.NetServer)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local ChamberService = require(script.Parent.ChamberService)
local DataService = require(script.Parent.DataService)
local FriendService = require(script.Parent.FriendService)
local HarpoonService = require(script.Parent.HarpoonService)
local IntroService = require(script.Parent.IntroService)
local LoadoutService = require(script.Parent.LoadoutService)
local SecurityService = require(script.Parent.SecurityService)

local GLASS_LIFT = Vector3.new(0, 9, 0)
local GLASS_SECONDS = 0.4
local CARRY_SCALE = 0.7
local PLACE_DISTANCE = 9
local PLACE_REACH = 12
local SWING_SECONDS = 0.45
local MAX_LAG_SECONDS = 0.25

local RULES: Steal.Rules = {
	NoviceSeconds = Economy.NoviceProtectionSeconds,
	VictimCooldownSeconds = Security.Steal.VictimCooldownSeconds,
	PredatorRatio = Security.Steal.PredatorRatio,
}
local RHYTHM: Laser.Rhythm = {
	OnSeconds = Security.Lasers.OnSeconds,
	OffSeconds = Security.Lasers.OffSeconds,
}

type ReturnReason = "Stunned" | "Laser" | "Left" | "Died" | "Timeout" | "Cheat" | "VictimLeft"

type Carry = {
	Owner: Player,
	-- Câmara de onde o alien saiu.
	Slot: number,
	SpeciesId: string,
	MutationId: string?,
	Until: number,
	Visual: Model?,
	Spotlight: Model?,
	Connections: { RBXScriptConnection },
	PlacePrompts: { ProximityPrompt },
	-- Fiscalização do deslocamento.
	LastPosition: Vector3,
	WindowPosition: Vector3,
	WindowAt: number,
	Strikes: number,
	-- Z local anterior dentro do corredor de lasers da vítima.
	CorridorZ: number?,
}

local carries: { [Player]: Carry } = {}
local stunnedUntil: { [Player]: number } = {}
local swingReadyAt: { [Player]: number } = {}
-- Recusa já mostrada ao começar a segurar "Roubar", para não repeti-la no fim.
local warnedBlock: { [Player]: string? } = {}

local StealService = {}

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function toast(player: Player, text: string, kind: "info" | "good" | "bad")
	if player.Parent == Players then
		NetServer.Send(player, "Toast", text, kind)
	end
end

local function aliveCharacter(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil, nil, nil
	end
	return character, humanoid, root
end

function StealService:IsStunned(player: Player): boolean
	return serverNow() < (stunnedUntil[player] or 0)
end

-- Velocidade conforme o estado: atordoado não anda nem pula; carregando anda mais devagar.
local function applySpeed(player: Player)
	local _, humanoid = aliveCharacter(player)
	if not humanoid then
		return
	end
	local walk = StarterPlayer.CharacterWalkSpeed
	if StealService:IsStunned(player) then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
		return
	end
	humanoid.WalkSpeed = if carries[player]
		then Steal.CarrySpeed(walk, Security.Steal.CarrySlowFraction)
		else walk
	humanoid.JumpPower = StarterPlayer.CharacterJumpPower
	humanoid.JumpHeight = StarterPlayer.CharacterJumpHeight
end

local function chamberOf(owner: Player, slot: number): (Model?, BasePart?)
	local base = BaseService:GetBase(owner)
	local chambers = base and base:FindFirstChild("Chambers")
	local chamber = chambers and chambers:FindFirstChild(`Chamber{slot}`)
	local pedestal = chamber and chamber:FindFirstChild("Pedestal")
	if not chamber or not chamber:IsA("Model") or not pedestal or not pedestal:IsA("BasePart") then
		return nil, nil
	end
	return chamber, pedestal
end

-- O vidro sobe enquanto o alien está fora.
local function liftGlass(owner: Player, slot: number, lifted: boolean)
	local chamber = chamberOf(owner, slot)
	local glass = chamber and chamber:FindFirstChild("Glass")
	if not glass then
		return
	end
	for _, pane in glass:GetChildren() do
		if pane:IsA("BasePart") then
			local home = pane:GetAttribute("Home")
			if typeof(home) ~= "CFrame" then
				home = pane.CFrame
				pane:SetAttribute("Home", home)
			end
			local goal = if lifted then (home :: CFrame) + GLASS_LIFT else home :: CFrame
			TweenService:Create(pane, TweenInfo.new(GLASS_SECONDS), { CFrame = goal }):Play()
		end
	end
end

local function refreshAlarm(owner: Player)
	local base = BaseService:GetBase(owner)
	if not base then
		return
	end
	local ringing = false
	for _, carry in carries do
		ringing = ringing or carry.Owner == owner
	end
	base:SetAttribute("Alarm", ringing)
end

local function defendersOf(owner: Player): string
	local ids = { tostring(owner.UserId) }
	for _, friend in FriendService:GetFriends(owner) do
		table.insert(ids, tostring(friend.UserId))
	end
	return `,{table.concat(ids, ",")},`
end

-- O alien nas costas do ladrão, pequeno e sem massa.
local function buildCarried(record: Types.AlienRecord, character: Model): Model?
	local torso = character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:FindFirstChild("HumanoidRootPart")
	if not torso or not torso:IsA("BasePart") then
		return nil
	end
	local body = AlienModel.Build(
		record.Species,
		record.Mutation,
		AlienService:GetGosmaPerSecond(record),
		torso.CFrame * CFrame.new(0, 3.4, 0.6)
	)
	local gui = body:FindFirstChild("Label")
	local label = gui and gui:FindFirstChildOfClass("TextLabel")
	if label then
		label.Text = `{Species.ById[record.Species].DisplayName}\nROUBADO`
		label.TextColor3 = Color3.fromRGB(255, 80, 80)
	end
	-- Os enfeites que se mexem presos no lugar: nas costas eles viajam soldados.
	CollectionService:RemoveTag(body, "MutationFx")

	local model = Instance.new("Model")
	model.Name = "StolenAlien"
	body.Parent = model
	model.PrimaryPart = body
	model:ScaleTo(CARRY_SCALE)

	local parts: { BasePart } = { body }
	for _, descendant in body:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	for _, part in parts do
		-- As peças do corpo já vêm presas por juntas e seguem o corpo (e continuam se mexendo).
		if not part:FindFirstChildOfClass("Motor6D") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = torso
			weld.Part1 = part
			weld.Parent = part
		end
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.Anchored = false
	end
	model.Parent = character
	return model
end

-- Holofote vermelho visto por todo o servidor em quem carrega um alien muito raro.
local function buildSpotlight(speciesId: string, position: Vector3): Model?
	local rarity = Rarities.ById[Species.ById[speciesId].Rarity]
	if rarity.Order < Rarities.ById[Security.SpotlightMinRarity].Order then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "ThiefSpotlight"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local beam = Instance.new("Part")
	beam.Name = "Beam"
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(200, 3, 3)
	beam.CFrame = CFrame.new(position + Vector3.new(0, 108, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	beam.Color = Color3.fromRGB(255, 30, 30)
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.6
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Parent = model

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(150, 32)
	gui.StudsOffsetWorldSpace = Vector3.new(0, -96, 0)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 70, 70)
	label.TextStrokeTransparency = 0
	label.Text = "LADRÃO!"
	label.Parent = gui
	gui.Parent = beam

	model.PrimaryPart = beam
	model.Parent = Workspace
	return model
end

local function clearPlacePrompts(carry: Carry)
	for _, prompt in carry.PlacePrompts do
		prompt:Destroy()
	end
	table.clear(carry.PlacePrompts)
end

local place: (thief: Player, slot: number) -> ()

-- Enquanto carrega, as câmaras livres do próprio ladrão oferecem "Colocar alien".
local function refreshPlacePrompts(thief: Player)
	local carry = carries[thief]
	local data = DataService:GetData(thief)
	if not carry or not data then
		return
	end
	clearPlacePrompts(carry)
	for slot = 1, AlienService:GetChamberCount(thief) do
		local _, pedestal = chamberOf(thief, slot)
		if pedestal and data.Chambers[tostring(slot)] == nil then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "PlacePrompt"
			prompt.ActionText = "Colocar alien"
			prompt.ObjectText = `Câmara {slot}`
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = PLACE_DISTANCE
			prompt.RequiresLineOfSight = false
			prompt.Triggered:Connect(function(who: Player)
				if who == thief then
					place(thief, slot)
				end
			end)
			CollectionService:AddTag(prompt, "OwnerPrompt")
			prompt.Parent = pedestal
			table.insert(carry.PlacePrompts, prompt)
		end
	end
end

-- Desfaz tudo o que o carregamento montou. O registro já saiu de `carries`.
local function cleanup(thief: Player, carry: Carry)
	for _, connection in carry.Connections do
		connection:Disconnect()
	end
	clearPlacePrompts(carry)
	if carry.Visual then
		carry.Visual:Destroy()
	end
	if carry.Spotlight then
		carry.Spotlight:Destroy()
	end
	thief:SetAttribute("CarryingFrom", nil)
	thief:SetAttribute("CarrySpecies", nil)
	thief:SetAttribute("CarryMutation", nil)
	thief:SetAttribute("CarryUntil", nil)
	thief:SetAttribute("CarryDefenders", nil)
	liftGlass(carry.Owner, carry.Slot, false)
	refreshAlarm(carry.Owner)
	applySpeed(thief)
end

local THIEF_TEXT: { [ReturnReason]: string } = {
	Stunned = "Você foi atordoado! O alien voltou para casa.",
	Laser = "O laser te pegou! O alien voltou para casa.",
	Left = "",
	Died = "Você deixou o alien escapar.",
	Timeout = "Você demorou demais: o alien escapou.",
	Cheat = "O alien voltou para casa.",
	VictimLeft = "O dono saiu do jogo: o alien foi junto.",
}

-- O roubo falhou: o alien volta para a câmara de origem.
local function returnAlien(thief: Player, reason: ReturnReason)
	local carry = carries[thief]
	if not carry then
		return
	end
	carries[thief] = nil
	local visual = carry.Visual and carry.Visual.PrimaryPart
	local from = if visual then visual.Position else nil
	AlienService:CancelTheft(thief)
	cleanup(thief, carry)

	local text = THIEF_TEXT[reason]
	if text ~= "" then
		toast(thief, text, "bad")
	end
	if reason == "VictimLeft" then
		return
	end
	local name = Species.ById[carry.SpeciesId].DisplayName
	toast(carry.Owner, `{name} voltou para a sua câmara!`, "good")
	local _, pedestal = chamberOf(carry.Owner, carry.Slot)
	if from and pedestal then
		for _, player in Players:GetPlayers() do
			NetServer.Send(
				player,
				"AlienReturned",
				from,
				pedestal.Position,
				carry.SpeciesId,
				carry.MutationId
			)
		end
	end
end

-- Por que este roubo seria recusado agora (nil = liberado, sem contar a posição): o texto
-- para o ladrão e o nome do impedimento.
local function refusal(thief: Player, owner: Player, alienId: string): (string?, string?)
	local thiefData = DataService:GetData(thief)
	local ownerData = DataService:GetData(owner)
	if not thiefData or not ownerData then
		return "Espere um instante.", "NotLoaded"
	end
	local block, left = Steal.Check({
		OwnLab = thief == owner,
		ThiefStunned = StealService:IsStunned(thief),
		ThiefPulling = HarpoonService:IsPulling(thief),
		ThiefCarrying = AlienService:IsCarrying(thief),
		ThiefFreeChambers = AlienService:CountFreeChambers(thief),
		ThiefPlaytime = DataService:GetPlaytime(thief),
		VictimPlaytime = DataService:GetPlaytime(owner),
		VictimMenuSeconds = IntroService:GetMenuProtection(owner),
		DoorLocked = SecurityService:IsDoorLocked(owner),
		Sealed = AlienService:IsSealed(owner, alienId),
		InExperiment = AlienService:IsBusy(owner, alienId),
		BeingStolen = AlienService:IsBeingStolen(owner, alienId),
		LastSuccessAt = ownerData.RobbedBy[tostring(thief.UserId)],
		Now = os.time(),
		ThiefValue = AlienService:GetTotalBaseValue(thief),
		VictimValue = AlienService:GetTotalBaseValue(owner),
	}, RULES)
	if not block then
		return nil, nil
	end
	local time = Format.Duration(math.ceil(left or 0))
	local name = owner.DisplayName
	local texts: { [string]: string } = {
		OwnLab = "Este laboratório é seu.",
		Stunned = "Você está atordoado.",
		Pulling = "Termine o puxão antes de roubar.",
		Carrying = "Você já está carregando um alien.",
		NoFreeChamber = "Você precisa de uma câmara livre no seu laboratório.",
		ThiefNovice = `Proteção de novato: você só pode roubar daqui a {time}.`,
		VictimNovice = `{name} está sob proteção de novato por mais {time}.`,
		VictimInMenu = `{name} ainda está no menu. Espere {time}.`,
		DoorLocked = "A porta está trancada.",
		Sealed = "Este alien está numa Câmara Selada.",
		Experiment = "Alien em experimento não pode ser roubado.",
		Taken = "Outro ladrão já pegou este alien.",
		VictimCooldown = `Você já roubou {name} há pouco. Espere {time}.`,
		Predator = `{name} é pequeno demais para você: seu laboratório vale mais de `
			.. `{Security.Steal.PredatorRatio}× o dele.`,
	}
	return texts[block], block
end

-- O prompt alcança através da parede: o ladrão precisa estar dentro e perto da câmara.
local function isAtChamber(thief: Player, owner: Player, slot: number): boolean
	local _, _, root = aliveCharacter(thief)
	local _, pedestal = chamberOf(owner, slot)
	return root ~= nil
		and pedestal ~= nil
		and BaseService:IsInside(owner, root.Position, 0)
		and (root.Position - pedestal.Position).Magnitude <= Security.Steal.ReachDistance
end

local function startCarry(thief: Player, owner: Player, alienId: string)
	if owner.Parent ~= Players then
		return
	end
	local reason, block = refusal(thief, owner, alienId)
	if reason then
		if warnedBlock[thief] ~= block then
			toast(thief, reason, "bad")
		end
		return
	end
	local slot = AlienService:GetChamberAlienIdOf(owner, alienId)
	local record = AlienService:GetAlien(owner, alienId)
	local character, humanoid, root = aliveCharacter(thief)
	if not slot or not record or not character or not humanoid or not root then
		return
	end
	if not isAtChamber(thief, owner, slot) then
		toast(thief, "Entre pela porta e chegue perto da câmara.", "bad")
		return
	end
	if not AlienService:BeginTheft(owner, alienId, thief) then
		return
	end

	local now = serverNow()
	local carry: Carry = {
		Owner = owner,
		Slot = slot,
		SpeciesId = record.Species,
		MutationId = record.Mutation,
		Until = now + Security.Steal.MaxCarrySeconds,
		Visual = buildCarried(record, character),
		Spotlight = buildSpotlight(record.Species, root.Position),
		Connections = {},
		PlacePrompts = {},
		LastPosition = root.Position,
		WindowPosition = root.Position,
		WindowAt = os.clock(),
		Strikes = 0,
		CorridorZ = nil,
	}
	carries[thief] = carry

	table.insert(
		carry.Connections,
		humanoid.Died:Connect(function()
			returnAlien(thief, "Died")
		end)
	)
	table.insert(
		carry.Connections,
		thief.CharacterRemoving:Connect(function()
			returnAlien(thief, "Died")
		end)
	)
	humanoid:UnequipTools()
	table.insert(
		carry.Connections,
		character.ChildAdded:Connect(function(child)
			if child:IsA("Tool") then
				task.defer(function()
					humanoid:UnequipTools()
				end)
			end
		end)
	)

	thief:SetAttribute("CarrySpecies", record.Species)
	thief:SetAttribute("CarryMutation", record.Mutation)
	thief:SetAttribute("CarryUntil", carry.Until)
	thief:SetAttribute("CarryDefenders", defendersOf(owner))
	thief:SetAttribute("CarryingFrom", owner.UserId)
	liftGlass(owner, slot, true)
	refreshAlarm(owner)
	applySpeed(thief)
	refreshPlacePrompts(thief)

	local name = Species.ById[record.Species].DisplayName
	toast(thief, `Você pegou {name}! Leve até uma câmara livre do seu laboratório.`, "good")
	toast(owner, `ALARME! {thief.DisplayName} está roubando seu {name}!`, "bad")
	NetServer.Send(owner, "Notice", `ALARME! {thief.DisplayName} está roubando seu {name}!`)
	for _, friend in FriendService:GetFriends(owner) do
		if friend ~= thief then
			toast(friend, `{owner.DisplayName} está sendo roubado! Ajude com o Bastão.`, "info")
		end
	end
end

function place(thief: Player, slot: number)
	local carry = carries[thief]
	local _, _, root = aliveCharacter(thief)
	local _, pedestal = chamberOf(thief, slot)
	if
		not carry
		or not root
		or not pedestal
		or not BaseService:IsInside(thief, root.Position, 0)
		or (root.Position - pedestal.Position).Magnitude > PLACE_REACH
	then
		return
	end
	local owner = carry.Owner
	-- Sai da lista antes da transferência: quem reage à câmara mudando já não o vê carregando.
	carries[thief] = nil
	local record = AlienService:CompleteTheft(thief, slot)
	if not record then
		carries[thief] = carry
		toast(thief, "Escolha uma câmara livre.", "bad")
		return
	end
	cleanup(thief, carry)

	local ownerData = DataService:GetData(owner)
	if ownerData then
		local now = os.time()
		for key, at in ownerData.RobbedBy do
			if now - at >= Security.Steal.VictimCooldownSeconds then
				ownerData.RobbedBy[key] = nil
			end
		end
		ownerData.RobbedBy[tostring(thief.UserId)] = now
	end
	SecurityService:Shield(owner)
	DataService:Save(thief)
	DataService:Save(owner)

	local name = Species.ById[record.Species].DisplayName
	toast(thief, `Roubo concluído! {name} agora é seu.`, "good")
	toast(owner, `{thief.DisplayName} levou seu {name}. Sua porta fica trancada por 2 min.`, "bad")
	NetServer.Send(thief, "Notice", `Você roubou {name} de {owner.DisplayName}!`)
	NetServer.Send(owner, "Notice", `{thief.DisplayName} roubou seu {name}.`)
end

local function onAlienShown(owner: Player, _chamber: Model, part: BasePart, alienId: string)
	if AlienService:IsSealed(owner, alienId) then
		return
	end
	local speciesId = part:GetAttribute("Species")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StealPrompt"
	prompt.ActionText = "Roubar"
	prompt.ObjectText = if type(speciesId) == "string" then Species.ById[speciesId].DisplayName else "Alien"
	prompt.HoldDuration = Security.Steal.HoldSeconds
	prompt.MaxActivationDistance = Security.Steal.PromptDistance
	prompt.RequiresLineOfSight = false
	-- Avisa já ao começar a segurar, para não perder os 2 s à toa.
	prompt.PromptButtonHoldBegan:Connect(function(who: Player)
		if who == owner then
			return
		end
		local reason, block = refusal(who, owner, alienId)
		warnedBlock[who] = block
		if reason then
			toast(who, reason, "bad")
		end
	end)
	prompt.Triggered:Connect(function(who: Player)
		if who ~= owner then
			startCarry(who, owner, alienId)
		end
	end)
	CollectionService:AddTag(prompt, "VisitorPrompt")
	prompt.Parent = part
end

-- Debug: o que impede este jogador de roubar cada alien daquele laboratório.
function StealService:Explain(thief: Player, owner: Player): string
	local data = DataService:GetData(owner)
	if not data then
		return "Sem dados."
	end
	local lines = {}
	for slot = 1, AlienService:GetChamberCount(owner) do
		local alienId = data.Chambers[tostring(slot)]
		local record = if alienId then data.Aliens[alienId] else nil
		if alienId and record then
			table.insert(
				lines,
				`{slot} {Species.ById[record.Species].DisplayName}: {refusal(thief, owner, alienId) or "liberado"}`
			)
		end
	end
	return if #lines == 0 then "Nenhum alien nas câmaras." else table.concat(lines, " | ")
end

-- Paredes e portas trancadas das bases barram o Bastão.
local function isBlocked(from: Vector3, to: Vector3): boolean
	local solids: { Instance } = {}
	for _, player in Players:GetPlayers() do
		local base = BaseService:GetBase(player)
		if base then
			for _, name in { "Structure", "Door" } do
				local child = base:FindFirstChild(name)
				if child then
					table.insert(solids, child)
				end
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = solids
	return Workspace:Raycast(from, to - from, params) ~= nil
end

local function showSwing(character: Model)
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local stick = Instance.new("Part")
	stick.Name = "Baton"
	stick.Size = Vector3.new(0.35, 0.35, 3.4)
	stick.Color = Color3.fromRGB(0, 229, 255)
	stick.Material = Enum.Material.Neon
	stick.CanCollide = false
	stick.CanQuery = false
	stick.CanTouch = false
	stick.Massless = true
	stick.CFrame = hand.CFrame
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = stick
	weld.C0 = CFrame.Angles(math.rad(60), 0, 0) * CFrame.new(0, 0, -1.6)
	weld.Parent = stick
	stick.Parent = character
	TweenService:Create(
		weld,
		TweenInfo.new(0.2, Enum.EasingStyle.Back),
		{ C0 = CFrame.Angles(math.rad(-70), 0, 0) * CFrame.new(0, 0, -1.6) }
	):Play()
	task.delay(SWING_SECONDS, function()
		stick:Destroy()
	end)
end

local function stun(thief: Player)
	stunnedUntil[thief] = serverNow() + Security.Baton.StunSeconds
	thief:SetAttribute("StunnedUntil", stunnedUntil[thief])
	returnAlien(thief, "Stunned")
	applySpeed(thief)
	task.delay(Security.Baton.StunSeconds + 0.05, function()
		if thief.Parent == Players then
			applySpeed(thief)
		end
	end)
end

local function onSwing(player: Player)
	local character, _, root = aliveCharacter(player)
	local now = os.clock()
	if
		not character
		or not root
		or now < (swingReadyAt[player] or 0)
		or carries[player]
		or StealService:IsStunned(player)
		or HarpoonService:IsPulling(player)
	then
		return
	end
	swingReadyAt[player] = now + Security.Baton.CooldownSeconds
	LoadoutService:Stow(player, SWING_SECONDS)
	showSwing(character)

	-- Só quem está carregando um alien do próprio batedor (ou de um amigo dele) leva.
	local best: Player? = nil
	local bestDistance = Security.Baton.Range
	for thief, carry in carries do
		local _, _, target = aliveCharacter(thief)
		if target and (carry.Owner == player or FriendService:AreFriends(carry.Owner, player)) then
			local distance = (target.Position - root.Position).Magnitude
			if distance <= bestDistance and not isBlocked(root.Position, target.Position) then
				best = thief
				bestDistance = distance
			end
		end
	end
	if best then
		toast(player, `Você atordoou {best.DisplayName}!`, "good")
		stun(best)
	end
end

local function touchesLaser(thief: Player, carry: Carry, position: Vector3): boolean
	local base = BaseService:GetBase(carry.Owner)
	local room = BaseService:GetRoom(carry.Owner)
	local point = BaseService:ToLocal(carry.Owner, position)
	local level = base and base:GetAttribute("Level")
	if
		not room
		or not point
		or type(level) ~= "number"
		or level < Security.Lasers.MinBaseLevel
		or math.abs(point.X) > room.DoorWidth / 2 + 0.5
		or point.Y < -2
		or point.Y > 14
	then
		carry.CorridorZ = nil
		return false
	end
	local previous = carry.CorridorZ or point.Z
	carry.CorridorZ = point.Z
	-- O servidor vê o ladrão um pouco atrasado: confere o ritmo no instante em que ele andou.
	local time = serverNow() - math.min(thief:GetNetworkPing() / 2, MAX_LAG_SECONDS)
	for _, row in Security.Lasers.Rows do
		if
			Laser.Crosses(
				previous,
				point.Z,
				BaseLayout.FromDoor(room, row.Depth),
				Security.Lasers.HalfThickness
			) and Laser.IsHot(RHYTHM, row.Phase, time, Security.Lasers.GraceSeconds)
		then
			return true
		end
	end
	return false
end

local function flat(offset: Vector3): number
	return Vector3.new(offset.X, 0, offset.Z).Magnitude
end

-- Teleporte ou velocidade adulterada devolvem o alien.
local function isCheating(carry: Carry, position: Vector3): boolean
	local check = Security.CarryCheck
	if flat(position - carry.LastPosition) > check.TeleportStuds then
		return true
	end
	carry.LastPosition = position
	local now = os.clock()
	local seconds = now - carry.WindowAt
	if seconds < check.WindowSeconds then
		return false
	end
	local speed = Steal.CarrySpeed(StarterPlayer.CharacterWalkSpeed, Security.Steal.CarrySlowFraction)
	if
		Steal.TooFast(
			flat(position - carry.WindowPosition),
			seconds,
			speed,
			check.SpeedTolerance,
			check.SlackStuds
		)
	then
		carry.Strikes += 1
	else
		carry.Strikes = 0
	end
	carry.WindowAt = now
	carry.WindowPosition = position
	return carry.Strikes >= check.Strikes
end

local function step()
	local now = serverNow()
	for thief, carry in table.clone(carries) do
		local _, _, root = aliveCharacter(thief)
		if not root then
			returnAlien(thief, "Died")
			continue
		end
		local position = root.Position
		if now >= carry.Until then
			returnAlien(thief, "Timeout")
		elseif isCheating(carry, position) then
			returnAlien(thief, "Cheat")
		elseif touchesLaser(thief, carry, position) then
			returnAlien(thief, "Laser")
		elseif carry.Spotlight then
			carry.Spotlight:PivotTo(
				CFrame.new(position + Vector3.new(0, 108, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			)
		end
	end
end

local function syncFreeChambers(player: Player)
	if DataService:IsLoaded(player) then
		player:SetAttribute("FreeChambers", AlienService:CountFreeChambers(player))
	end
end

function StealService:Init()
	ChamberService.AlienShown:Connect(onAlienShown)
	AlienService.ChamberChanged:Connect(function(player)
		syncFreeChambers(player)
		refreshPlacePrompts(player)
	end)
	DataService.ProfileLoaded:Connect(syncFreeChambers)
	BaseService.Built:Connect(function(player)
		syncFreeChambers(player)
		refreshPlacePrompts(player)
		-- A vítima melhorou a base no meio de um roubo: a base nova mostra o alarme.
		for _, carry in carries do
			if carry.Owner == player then
				carry.CorridorZ = nil
				liftGlass(player, carry.Slot, true)
			end
		end
		refreshAlarm(player)
	end)
	FriendService.Changed:Connect(function()
		for thief, carry in carries do
			thief:SetAttribute("CarryDefenders", defendersOf(carry.Owner))
		end
	end)
end

function StealService:Start()
	NetServer.On("BatonSwing", onSwing)
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		returnAlien(player, "Left")
		for thief, carry in table.clone(carries) do
			if carry.Owner == player then
				returnAlien(thief, "VictimLeft")
			end
		end
		stunnedUntil[player] = nil
		swingReadyAt[player] = nil
		warnedBlock[player] = nil
	end)
end

return StealService

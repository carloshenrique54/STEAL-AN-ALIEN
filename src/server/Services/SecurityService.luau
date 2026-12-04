--!strict
-- Defesas da porta (GDD seção 10): a Trava que o dono aperta na sala, o escudo automático de
-- depois de um roubo e a proteção de novato. O estado de cada porta mora aqui; quem pode roubar
-- o quê é com o StealService. Com a porta trancada só o dono passa; quem já está fugindo com um
-- alien dali ainda consegue sair.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Security = require(ReplicatedStorage.Shared.Config.Security)
local BaseLayout = require(ReplicatedStorage.Shared.Logic.BaseLayout)
local DoorLock = require(ReplicatedStorage.Shared.Logic.DoorLock)
local Steal = require(ReplicatedStorage.Shared.Logic.Steal)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local BaseBuilder = require(script.Parent.Parent.Base.BaseBuilder)
local NetServer = require(script.Parent.Parent.Net.NetServer)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local DataService = require(script.Parent.DataService)

local STEP_SECONDS = 0.2
local EXPEL_TOAST_SECONDS = 3
local DOOR_SIGN_DISTANCE = 45

local doors: { [Player]: DoorLock.State } = {}
local expelToastAt: { [Player]: number } = {}
local wasNovice: { [Player]: boolean } = {}

local SecurityService = {}

local function doorOf(owner: Player): DoorLock.State
	local state = doors[owner]
	if not state then
		state = DoorLock.new()
		doors[owner] = state
	end
	return state
end

function SecurityService:IsDoorLocked(owner: Player): boolean
	return DoorLock.IsLocked(doorOf(owner), Workspace:GetServerTimeNow())
end

function SecurityService:GetNoviceRemaining(player: Player): number
	return Steal.NoviceRemaining(DataService:GetPlaytime(player), Economy.NoviceProtectionSeconds)
end

local function newBillboard(name: string, parent: Instance, offset: Vector3, size: UDim2): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = size
	gui.StudsOffsetWorldSpace = offset
	gui.MaxDistance = 70
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = ""
	label.Parent = gui
	gui.Parent = parent
	return label
end

local function labelOf(part: Instance?, name: string): TextLabel?
	local gui = part and part:FindFirstChild(name)
	local label = gui and gui:FindFirstChild("Text")
	return if label and label:IsA("TextLabel") then label else nil
end

local function refreshDoor(owner: Player)
	local base = BaseService:GetBase(owner)
	local door = base and base:FindFirstChild("Door")
	if not base or not door then
		return
	end
	local state = doorOf(owner)
	local now = Workspace:GetServerTimeNow()
	local remaining = DoorLock.LockedRemaining(state, now)
	local locked = remaining > 0
	if door:GetAttribute("Locked") ~= locked then
		BaseBuilder.SetDoorLocked(base, locked)
	end

	local novice = SecurityService:GetNoviceRemaining(owner)
	local lines = {}
	if novice > 0 then
		table.insert(lines, `PROTEÇÃO DE NOVATO {Format.Duration(math.ceil(novice))}`)
	end
	if locked then
		table.insert(lines, `PORTA TRANCADA {Format.Duration(math.ceil(remaining))}`)
	end
	local sign = labelOf(door:FindFirstChild("Panel"), "DoorGui")
	if sign then
		sign.Text = table.concat(lines, "\n")
	end

	local button = labelOf(base:FindFirstChild("LockPanel"), "LockGui")
	if button then
		local cooldown = DoorLock.CooldownRemaining(state, now)
		button.Text = if locked
			then `TRANCADA {Format.Duration(math.ceil(remaining))}`
			elseif cooldown > 0 then `RECARGA {Format.Duration(math.ceil(cooldown))}`
			else "TRAVA PRONTA"
	end
end

-- Tranca a porta sozinha depois de o dono perder um alien. Vale mesmo se ele sair e voltar.
function SecurityService:Shield(owner: Player)
	local data = DataService:GetData(owner)
	DoorLock.Shield(doorOf(owner), Workspace:GetServerTimeNow(), Security.Door.ShieldSeconds)
	if data then
		data.ShieldUntil = os.time() + Security.Door.ShieldSeconds
	end
	refreshDoor(owner)
end

-- Debug: porta destrancada, sem recarga nem escudo.
function SecurityService:Reset(owner: Player)
	local data = DataService:GetData(owner)
	if data then
		data.ShieldUntil = 0
	end
	doors[owner] = DoorLock.new()
	refreshDoor(owner)
end

local function pressLock(owner: Player)
	local data = DataService:GetData(owner)
	if not data then
		return
	end
	local durations = Security.Door.LockSecondsByLevel
	local seconds = durations[math.clamp(data.Upgrades.DoorLock, 1, #durations)]
	local state = doorOf(owner)
	local now = Workspace:GetServerTimeNow()
	local refused = DoorLock.Press(state, now, seconds, Security.Door.CooldownSeconds)
	if refused == "Locked" then
		NetServer.Send(owner, "Toast", "A porta já está trancada.", "info")
	elseif refused == "Cooldown" then
		local left = math.ceil(DoorLock.CooldownRemaining(state, now))
		NetServer.Send(owner, "Toast", `A Trava está recarregando: {Format.Duration(left)}.`, "bad")
	else
		NetServer.Send(owner, "Toast", `Porta trancada por {seconds} s.`, "good")
	end
	refreshDoor(owner)
end

local function onBuilt(owner: Player, base: Model)
	local door = base:FindFirstChild("Door")
	local doorPanel = door and door:FindFirstChild("Panel")
	if doorPanel then
		local text = newBillboard("DoorGui", doorPanel, Vector3.new(0, 4, 0), UDim2.fromOffset(230, 52))
		-- Por cima de tudo e só de perto: no vão da porta a parede cortava o letreiro visto de lado.
		local gui = text.Parent :: BillboardGui
		gui.AlwaysOnTop = true
		gui.MaxDistance = DOOR_SIGN_DISTANCE
	end

	local panel = base:FindFirstChild("LockPanel")
	if panel and panel:IsA("BasePart") then
		newBillboard("LockGui", panel, Vector3.new(0, 4.5, 0), UDim2.fromOffset(160, 30))

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "LockPrompt"
		prompt.ActionText = "Trancar a porta"
		prompt.ObjectText = "Trava da Porta"
		prompt.HoldDuration = Security.Door.HoldSeconds
		prompt.MaxActivationDistance = Security.Door.PromptDistance
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(function(who: Player)
			local character = who.Character
			if
				who ~= owner
				or not character
				or (character:GetPivot().Position - panel.Position).Magnitude
					> Security.Door.ReachDistance
			then
				return
			end
			pressLock(owner)
		end)
		CollectionService:AddTag(prompt, "OwnerPrompt")
		prompt.Parent = panel
	end

	-- Escudo guardado no perfil: sair e voltar não destranca.
	local data = DataService:GetData(owner)
	if data then
		local remaining = math.min(data.ShieldUntil - os.time(), Security.Door.ShieldSeconds)
		if remaining > 0 then
			DoorLock.Shield(doorOf(owner), Workspace:GetServerTimeNow(), remaining)
		end
	end
	refreshDoor(owner)
end

-- Põe para fora quem ficou (ou se meteu) numa base trancada.
local function expelIntruders(owner: Player)
	local room = BaseService:GetRoom(owner)
	if not room then
		return
	end
	local outside = BaseLayout.OutsideDoor(room)
	local target = BaseService:ToWorld(owner, Vector3.new(outside.X, 4, outside.Z))
	local center = BaseService:ToWorld(owner, Vector3.new(0, 4, 0))
	if not target or not center then
		return
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local theft = AlienService:GetTheft(player)
		if
			player ~= owner
			and character
			and not (theft and theft.Owner == owner)
			and BaseService:IsInside(owner, character:GetPivot().Position, 1)
		then
			character:PivotTo(CFrame.lookAt(target, center))
			local now = os.clock()
			if now - (expelToastAt[player] or 0) >= EXPEL_TOAST_SECONDS then
				expelToastAt[player] = now
				NetServer.Send(player, "Toast", "A porta está trancada.", "bad")
			end
		end
	end
end

local function updateNovice(player: Player)
	if not DataService:IsLoaded(player) then
		return
	end
	local remaining = math.ceil(SecurityService:GetNoviceRemaining(player))
	player:SetAttribute("NoviceRemaining", remaining)
	if remaining > 0 then
		wasNovice[player] = true
	elseif wasNovice[player] then
		wasNovice[player] = nil
		NetServer.Send(player, "Toast", "A proteção de novato acabou! Sele seu alien favorito.", "info")
	end
end

local function step()
	for _, player in Players:GetPlayers() do
		updateNovice(player)
		if BaseService:GetBase(player) then
			refreshDoor(player)
			if SecurityService:IsDoorLocked(player) then
				expelIntruders(player)
			end
		end
	end
end

function SecurityService:Init()
	BaseService.Built:Connect(onBuilt)
end

function SecurityService:Start()
	Players.PlayerRemoving:Connect(function(player)
		doors[player] = nil
		expelToastAt[player] = nil
		wasNovice[player] = nil
	end)
	while true do
		task.wait(STEP_SECONDS)
		step()
	end
end

return SecurityService

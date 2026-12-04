--!strict
-- Câmara de Mutação (GDD seções 6 e 7). O cliente só pede "mutar este alien"; o servidor confere
-- dono, distância e Gosma, sorteia no instante do pagamento e já salva o resultado. Os segundos
-- no tubo são teatro: o servidor troca o visual do alien como numa roleta (todos veem), que só
-- para no resultado perto do fim, e o cliente anima a máquina pelo atributo BusyUntil.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.MutationChamber)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local MutationLogic = require(ReplicatedStorage.Shared.Logic.Mutation)
local TutorialLogic = require(ReplicatedStorage.Shared.Logic.Tutorial)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local AlienModel = require(script.Parent.Parent.Aliens.AlienModel)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local TUBE_ALIEN = "TubeAlien"
local SIGN = "RouletteSign"

type Entry = {
	AlienId: string,
	Species: string,
	OldMutation: string?,
	Mutation: string,
	EndsAt: number,
	Reel: { MutationLogic.Frame },
	-- Quadro da roleta em exibição; 0 enquanto o alien ainda tem o visual antigo.
	Frame: number,
}

local mutationIds: { string } = {}
for _, mutation in Mutations.List do
	table.insert(mutationIds, mutation.Id)
end

local rules: MutationLogic.AnnounceRules = {
	NoticeMutationOrder = Mutations.ById[Config.NoticeMinMutation].Order,
	NoticeRarityOrder = Rarities.ById[Config.NoticeMinRarity].Order,
	BannerMutationOrder = Mutations.ById[Config.BannerMinMutation].Order,
	BannerRarityOrder = Rarities.ById[Config.BannerMinRarity].Order,
}

local random = Random.new()
local running: { [Player]: Entry } = {}

local MutationService = {}

function MutationService:Roll(): string
	return MutationLogic.Roll(Mutations.List :: any, random:NextNumber())
end

local function machineOf(player: Player): Model?
	local base = BaseService:GetBase(player)
	local machine = base and base:FindFirstChild("MutationMachine")
	return if machine and machine:IsA("Model") then machine else nil
end

local function consoleOf(machine: Model?): BasePart?
	local console = machine and machine:FindFirstChild("Console")
	return if console and console:IsA("BasePart") then console else nil
end

local function isNear(player: Player): boolean
	local console = consoleOf(machineOf(player))
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not console or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - console.Position).Magnitude <= Config.UseDistance
end

-- A máquina do novato fica fechada nos primeiros minutos e depois dá uma mutação grátis.
function MutationService:GetState(player: Player): (TutorialLogic.MutationState, number)
	local data = DataService:GetData(player)
	if not data then
		return "Locked", 0
	end
	return TutorialLogic.Mutation(
		data.Tutorial.MutationUsed,
		DataService:GetPlaytime(player),
		Tutorial.MutationUnlockSeconds
	)
end

local function lockedNotice(player: Player, seconds: number)
	local left = math.ceil(seconds)
	-- Na tela, não no chat: no celular o chat fica fechado e o novato acharia que quebrou.
	NetServer.Send(
		player,
		"Toast",
		`A Câmara de Mutação libera em {left // 60}:{string.format("%02d", left % 60)}, com uma mutação grátis.`,
		"info"
	)
end

-- Aliens das câmaras que podem entrar na máquina, com o preço de cada um.
local function offers(player: Player): { { [string]: any } }
	local data = DataService:GetData(player)
	local list: { { [string]: any } } = {}
	if not data then
		return list
	end
	local state = MutationService:GetState(player)
	for slot = 1, AlienService:GetChamberCount(player) do
		local alienId = data.Chambers[tostring(slot)]
		local record = if alienId then data.Aliens[alienId] else nil
		if alienId and record and AlienService:IsAvailable(player, alienId) then
			-- A grátis só vale em quem não tem mutação: nunca piora um alien.
			local free = state == "Free" and record.Mutation == nil
			table.insert(list, {
				Id = alienId,
				Species = record.Species,
				Mutation = record.Mutation,
				GosmaPerSecond = AlienService:GetGosmaPerSecond(record),
				Cost = if free then 0 else AlienService:GetMutationCost(record),
				Free = free,
			})
		end
	end
	return list
end

-- O letreiro do console sai de cena durante o experimento para não cobrir o da roleta.
local function showConsoleLabel(machine: Model, visible: boolean)
	local console = consoleOf(machine)
	local label = console and console:FindFirstChild("Label")
	if label and label:IsA("BillboardGui") then
		label.Enabled = visible
	end
end

-- Nome da mutação da roleta, grande, acima do tubo.
local function setSign(spot: Attachment, content: string, color: Color3, landed: boolean)
	local sign = spot:FindFirstChild(SIGN) :: BillboardGui?
	if not sign then
		local gui = Instance.new("BillboardGui")
		gui.Name = SIGN
		gui.StudsOffsetWorldSpace = Vector3.new(0, 6.5, 0)
		gui.AlwaysOnTop = true
		gui.MaxDistance = 80
		local text = Instance.new("TextLabel")
		text.Name = "Text"
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.FredokaOne
		text.TextScaled = true
		text.TextStrokeTransparency = 0
		text.Parent = gui
		gui.Parent = spot
		sign = gui
	end
	local gui = sign :: BillboardGui
	gui.Size = if landed then UDim2.fromOffset(260, 52) else UDim2.fromOffset(200, 38)
	local text = gui:FindFirstChild("Text") :: TextLabel
	text.Text = content
	text.TextColor3 = color
end

-- Mostra no tubo o quadro atual da roleta (ou o visual antigo, antes de ela começar) e avisa os
-- clientes que a máquina está trabalhando.
local function showBusy(player: Player, entry: Entry)
	local machine = machineOf(player)
	local pad = machine and machine:FindFirstChild("Pad")
	local spot = pad and pad:FindFirstChild("AlienSpot")
	if not machine or not spot or not spot:IsA("Attachment") then
		return
	end
	local frame = entry.Reel[entry.Frame]
	local shown = if frame then frame.Id else entry.OldMutation
	local landed = entry.Frame == #entry.Reel

	local height = AlienModel.DiameterOf(shown) / 2
	local center = CFrame.new(spot.WorldPosition + Vector3.new(0, height + 0.6, 0))
		* spot.WorldCFrame.Rotation
	local alien = AlienModel.Build(entry.Species, shown, 0, center)
	alien.Name = TUBE_ALIEN
	alien:SetAttribute("Landed", landed)
	local label = alien:FindFirstChild("Label")
	if label then
		label:Destroy()
	end
	local old = machine:FindFirstChild(TUBE_ALIEN)
	if old then
		old:Destroy()
	end
	alien.Parent = machine

	if frame then
		local mutation = Mutations.ById[frame.Id]
		local name = Format.Upper(mutation.DisplayName)
		setSign(spot, if landed then `★ {name} ★` else name, Color3.fromHex(mutation.Color), landed)
	else
		setSign(spot, "? ? ?", Color3.new(1, 1, 1), false)
	end
	showConsoleLabel(machine, false)
	machine:SetAttribute("BusyUntil", entry.EndsAt)
end

local function clearBusy(player: Player)
	local machine = machineOf(player)
	if not machine then
		return
	end
	local alien = machine:FindFirstChild(TUBE_ALIEN)
	if alien then
		alien:Destroy()
	end
	local pad = machine:FindFirstChild("Pad")
	local spot = pad and pad:FindFirstChild("AlienSpot")
	local sign = spot and spot:FindFirstChild(SIGN)
	if sign then
		sign:Destroy()
	end
	showConsoleLabel(machine, true)
	machine:SetAttribute("BusyUntil", nil)
end

local function showFrame(player: Player, entry: Entry, index: number)
	if running[player] == entry then
		entry.Frame = index
		showBusy(player, entry)
	end
end

-- Destaque para o servidor todo quando a combinação é rara o bastante (aviso ou banner).
-- `position` é onde o flash do banner acontece.
function MutationService:Announce(text: string, speciesId: string, mutationId: string, position: Vector3?)
	local mutation = Mutations.ById[mutationId]
	local rarity = Rarities.ById[Species.ById[speciesId].Rarity]
	local kind = MutationLogic.Announcement(mutation.Order, rarity.Order, rules)
	if kind == "None" then
		return
	end
	for _, other in Players:GetPlayers() do
		NetServer.Send(other, "Notice", text)
		if kind == "Banner" and position then
			NetServer.Send(other, "MutationAnnounce", text, mutationId, position)
		end
	end
end

local function announce(player: Player, entry: Entry)
	local species = Species.ById[entry.Species]
	local mutation = Mutations.ById[entry.Mutation]
	local console = consoleOf(machineOf(player))
	MutationService:Announce(
		`{player.DisplayName} criou um {species.DisplayName} {mutation.DisplayName}!`,
		entry.Species,
		entry.Mutation,
		if console then console.Position else nil
	)
end

local function finish(player: Player, entry: Entry)
	if running[player] ~= entry then
		return
	end
	running[player] = nil
	clearBusy(player)
	AlienService:FinishMutation(player, entry.AlienId)
	NetServer.Send(player, "MutationRevealed", entry.Species, entry.Mutation)
	announce(player, entry)
end

local function onStart(player: Player, ...: any)
	local alienId = (...) :: string
	if not isNear(player) then
		NetServer.Send(player, "Notice", "Volte ao console da sua Câmara de Mutação.")
		NetServer.Send(player, "MutationOffers", {})
		return
	end
	if running[player] then
		NetServer.Send(player, "Notice", "A máquina já está trabalhando.")
		return
	end
	local state, left = MutationService:GetState(player)
	if state == "Locked" then
		lockedNotice(player, left)
		NetServer.Send(player, "MutationOffers", {})
		return
	end
	local record = AlienService:GetAlien(player, alienId)
	local data = DataService:GetData(player)
	if not data or not record or not AlienService:GetChamberAlienIdOf(player, alienId) then
		NetServer.Send(player, "MutationOffers", offers(player))
		return
	end
	local free = state == "Free" and record.Mutation == nil
	local cost = if free then 0 else AlienService:GetMutationCost(record)
	if cost > 0 and not CurrencyService:TrySpend(player, cost) then
		NetServer.Send(player, "Notice", `Gosma insuficiente: a mutação custa {Format.Number(cost)}.`)
		return
	end

	local result = if free then Tutorial.FreeMutation else MutationService:Roll()
	local entry: Entry = {
		AlienId = alienId,
		Species = record.Species,
		OldMutation = record.Mutation,
		Mutation = result,
		EndsAt = Workspace:GetServerTimeNow() + Config.DurationSeconds,
		Reel = MutationLogic.Reel(mutationIds, result, Config.DurationSeconds, Config.Reel, function()
			return random:NextNumber()
		end),
		Frame = 0,
	}
	if not AlienService:StartMutation(player, alienId, entry.Mutation, Config.DurationSeconds) then
		if cost > 0 then
			CurrencyService:Add(player, cost)
		end
		return
	end
	if free then
		data.Tutorial.MutationUsed = true
	end
	running[player] = entry
	showBusy(player, entry)
	NetServer.Send(player, "MutationOffers", {})
	for index, frame in entry.Reel do
		task.delay(frame.At, showFrame, player, entry, index)
	end
	task.delay(Config.DurationSeconds, finish, player, entry)
end

local function setupMachine(player: Player, base: Model)
	local machine = base:FindFirstChild("MutationMachine")
	local console = consoleOf(if machine and machine:IsA("Model") then machine else nil)
	if not console then
		return
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Mutar"
	prompt.ObjectText = "Câmara de Mutação"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(who: Player)
		-- Só o dono usa a própria máquina.
		if who ~= player then
			return
		end
		if running[player] then
			NetServer.Send(player, "Notice", "A máquina já está trabalhando.")
			return
		end
		local state, left = MutationService:GetState(player)
		if state == "Locked" then
			lockedNotice(player, left)
			return
		end
		local list = offers(player)
		if #list == 0 then
			NetServer.Send(player, "Notice", "Coloque um alien numa câmara para poder mutar.")
		end
		NetServer.Send(player, "MutationOffers", list)
	end)
	CollectionService:AddTag(prompt, "OwnerPrompt")
	prompt.Parent = console

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(220, 40)
	gui.StudsOffset = Vector3.new(0, 4, 0)
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(150, 255, 90)
	label.TextStrokeTransparency = 0
	label.Text = "Câmara de Mutação"
	label.Parent = gui
	gui.Parent = console

	-- Base refeita (melhoria de nível) no meio de um experimento.
	local entry = running[player]
	if entry then
		task.defer(showBusy, player, entry)
	end
end

function MutationService:Init()
	BaseService.Built:Connect(setupMachine)
	Players.PlayerRemoving:Connect(function(player)
		running[player] = nil
	end)
end

function MutationService:Start()
	NetServer.On("MutationStart", onStart)
end

return MutationService

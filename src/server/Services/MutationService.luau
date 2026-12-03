--!strict
-- Câmara de Mutação (GDD seções 6 e 7). O cliente só pede "mutar este alien"; o servidor confere
-- dono, distância e Gosma, sorteia no instante do pagamento e já salva o resultado. Os segundos
-- no tubo são teatro: o cliente anima a máquina pelo atributo BusyUntil, e só no fim o dono
-- fica sabendo o que saiu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.MutationChamber)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local MutationLogic = require(ReplicatedStorage.Shared.Logic.Mutation)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local AlienModel = require(script.Parent.Parent.Aliens.AlienModel)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local TUBE_ALIEN = "TubeAlien"

type Entry = {
	AlienId: string,
	Species: string,
	OldMutation: string?,
	Mutation: string,
	EndsAt: number,
}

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

-- Aliens das câmaras que podem entrar na máquina, com o preço de cada um.
local function offers(player: Player): { { [string]: any } }
	local data = DataService:GetData(player)
	local list: { { [string]: any } } = {}
	if not data then
		return list
	end
	for slot = 1, AlienService:GetChamberCount(player) do
		local alienId = data.Chambers[tostring(slot)]
		local record = if alienId then data.Aliens[alienId] else nil
		if alienId and record and not AlienService:IsBusy(player, alienId) then
			table.insert(list, {
				Id = alienId,
				Species = record.Species,
				Mutation = record.Mutation,
				GosmaPerSecond = AlienService:GetGosmaPerSecond(record),
				Cost = AlienService:GetMutationCost(record),
			})
		end
	end
	return list
end

-- Põe o alien (com o visual antigo) no tubo e avisa os clientes que a máquina está trabalhando.
local function showBusy(player: Player, entry: Entry)
	local machine = machineOf(player)
	local pad = machine and machine:FindFirstChild("Pad")
	local spot = pad and pad:FindFirstChild("AlienSpot")
	if not machine or not spot or not spot:IsA("Attachment") then
		return
	end
	local height = AlienModel.DiameterOf(entry.OldMutation) / 2
	local center = CFrame.new(spot.WorldPosition + Vector3.new(0, height + 0.6, 0))
		* spot.WorldCFrame.Rotation
	local alien = AlienModel.Build(entry.Species, entry.OldMutation, 0, center)
	alien.Name = TUBE_ALIEN
	local label = alien:FindFirstChild("Label")
	if label then
		label:Destroy()
	end
	alien.Parent = machine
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
	machine:SetAttribute("BusyUntil", nil)
end

local function announce(player: Player, entry: Entry)
	local species = Species.ById[entry.Species]
	local mutation = Mutations.ById[entry.Mutation]
	local kind = MutationLogic.Announcement(mutation.Order, Rarities.ById[species.Rarity].Order, rules)
	if kind == "None" then
		return
	end
	local text = `{player.DisplayName} criou um {species.DisplayName} {mutation.DisplayName}!`
	local console = consoleOf(machineOf(player))
	for _, other in Players:GetPlayers() do
		NetServer.Send(other, "Notice", text)
		if kind == "Banner" and console then
			NetServer.Send(other, "MutationAnnounce", text, entry.Mutation, console.Position)
		end
	end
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
	local record = AlienService:GetAlien(player, alienId)
	if not record or not AlienService:GetChamberAlienIdOf(player, alienId) then
		NetServer.Send(player, "MutationOffers", offers(player))
		return
	end
	local cost = AlienService:GetMutationCost(record)
	if not CurrencyService:TrySpend(player, cost) then
		NetServer.Send(player, "Notice", `Gosma insuficiente: a mutação custa {Format.Number(cost)}.`)
		return
	end

	local entry: Entry = {
		AlienId = alienId,
		Species = record.Species,
		OldMutation = record.Mutation,
		Mutation = MutationService:Roll(),
		EndsAt = Workspace:GetServerTimeNow() + Config.DurationSeconds,
	}
	if not AlienService:StartMutation(player, alienId, entry.Mutation, Config.DurationSeconds) then
		CurrencyService:Add(player, cost)
		return
	end
	running[player] = entry
	showBusy(player, entry)
	NetServer.Send(player, "MutationOffers", {})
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
		local list = offers(player)
		if #list == 0 then
			NetServer.Send(player, "Notice", "Coloque um alien numa câmara para poder mutar.")
		end
		NetServer.Send(player, "MutationOffers", list)
	end)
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

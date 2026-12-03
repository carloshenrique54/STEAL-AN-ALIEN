--!strict
-- Câmaras: mostra o alien de cada câmara (greybox), calcula a produção por horário e
-- recolhe a Gosma no Painel de Coleta. O servidor decide tudo; o cliente só vê o resultado.
-- A animação dos aliens (parado → andar → dormir) é só do cliente e entra com a arte.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Production = require(ReplicatedStorage.Shared.Logic.Production)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Types = require(ReplicatedStorage.Shared.Types)
local AlienModel = require(script.Parent.Parent.Aliens.AlienModel)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)

local PANEL_REFRESH_SECONDS = 1

local ChamberService = {}

local function gpsOf(record: Types.AlienRecord): number
	local species = Species.ById[record.Species]
	local mutation = if record.Mutation then Mutations.ById[record.Mutation] else nil
	return Production.GosmaPerSecond(species.GosmaPerSecond, if mutation then mutation.Multiplier else nil)
end

-- Gosma acumulada em todas as câmaras do jogador neste instante.
function ChamberService:GetPending(player: Player): number
	local data = DataService:GetData(player)
	if not data then
		return 0
	end
	local now = os.time()
	local total = 0
	for slot, alienId in data.Chambers do
		local record = data.Aliens[alienId]
		if record then
			total += Production.Accrued(
				gpsOf(record),
				data.ChamberCollectedAt[slot] or now,
				now,
				Economy.ChamberAccumulationCapSeconds
			)
		end
	end
	return total
end

-- Gosma por segundo somada de todas as câmaras ocupadas.
function ChamberService:GetRate(player: Player): number
	local data = DataService:GetData(player)
	if not data then
		return 0
	end
	local total = 0
	for _, alienId in data.Chambers do
		local record = data.Aliens[alienId]
		if record and not AlienService:IsBusy(player, alienId) then
			total += gpsOf(record)
		end
	end
	return total
end

-- Recolhe a Gosma de todas as câmaras de uma vez. Devolve quanto foi recolhido.
function ChamberService:Collect(player: Player): number
	local data = DataService:GetData(player)
	if not data then
		return 0
	end
	local amount = ChamberService:GetPending(player)
	local now = os.time()
	for slot in data.Chambers do
		-- Um horário no futuro é um alien em experimento: continua valendo.
		data.ChamberCollectedAt[slot] = math.max(now, data.ChamberCollectedAt[slot] or now)
	end
	if amount > 0 then
		CurrencyService:Add(player, amount)
	end
	return amount
end

-- Debug: faz o tempo "passar" nas câmaras para testar o acúmulo e o teto.
function ChamberService:Rewind(player: Player, seconds: number)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	for slot in data.Chambers do
		data.ChamberCollectedAt[slot] = (data.ChamberCollectedAt[slot] or os.time()) - seconds
	end
end

local function showAlien(chamber: Model, record: Types.AlienRecord, player: Player, alienId: string)
	local old = chamber:FindFirstChild("Alien")
	if old then
		old:Destroy()
	end
	-- Em experimento, o alien está no tubo da Câmara de Mutação.
	if AlienService:IsBusy(player, alienId) then
		return
	end
	local pedestal = chamber:FindFirstChild("Pedestal")
	local spot = pedestal and pedestal:FindFirstChild("AlienSpot")
	if not spot or not spot:IsA("Attachment") then
		return
	end

	local height = AlienModel.DiameterOf(record.Mutation) / 2
	local center = CFrame.new(spot.WorldPosition + Vector3.new(0, height, 0)) * spot.WorldCFrame.Rotation
	local part = AlienModel.Build(record.Species, record.Mutation, gpsOf(record), center)

	-- Vender: segurar para confirmar, só o dono. O servidor recalcula o valor ao vender.
	local sell = Instance.new("ProximityPrompt")
	sell.Name = "SellPrompt"
	sell.ActionText = `Vender ({Format.Number(AlienService:GetSellValue(record))} Gosma)`
	sell.ObjectText = Species.ById[record.Species].DisplayName
	sell.KeyboardKeyCode = Enum.KeyCode.X
	sell.HoldDuration = 1.5
	sell.MaxActivationDistance = 7
	sell.RequiresLineOfSight = false
	sell.Triggered:Connect(function(who: Player)
		if who == player and AlienService:GetChamberAlienIdOf(player, alienId) then
			AlienService:Sell(player, alienId)
		end
	end)
	sell.Parent = part

	part.Parent = chamber
end

local function findChamber(base: Model, slot: number): Model?
	local chambers = base:FindFirstChild("Chambers")
	local chamber = chambers and chambers:FindFirstChild(`Chamber{slot}`)
	return if chamber and chamber:IsA("Model") then chamber else nil
end

local function refreshChamber(player: Player, slot: number, alienId: string?)
	local base = BaseService:GetBase(player)
	local data = DataService:GetData(player)
	if not base or not data then
		return
	end
	local chamber = findChamber(base, slot)
	if not chamber then
		return
	end
	local record = if alienId then data.Aliens[alienId] else nil
	if record and alienId then
		showAlien(chamber, record, player, alienId)
	else
		local old = chamber:FindFirstChild("Alien")
		if old then
			old:Destroy()
		end
	end
end

local function populate(player: Player, base: Model)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	for slotKey, alienId in data.Chambers do
		local slot = tonumber(slotKey)
		local chamber = if slot then findChamber(base, slot) else nil
		local record = data.Aliens[alienId]
		if chamber and record then
			showAlien(chamber, record, player, alienId)
		end
	end
end

local function buildPanelUi(player: Player, base: Model)
	local panel = base:FindFirstChild("CollectPanel")
	if not panel or not panel:IsA("BasePart") then
		return
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Coletar Gosma"
	prompt.ObjectText = "Painel de Coleta"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(who: Player)
		-- Só o dono recolhe da própria base (o roubo é outra etapa).
		if who ~= player then
			return
		end
		ChamberService:Collect(player)
	end)
	prompt.Parent = panel

	local gui = Instance.new("BillboardGui")
	gui.Name = "PendingGui"
	gui.Size = UDim2.fromOffset(200, 50)
	gui.StudsOffset = Vector3.new(0, 4.5, 0)
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(0, 229, 255)
	label.TextStrokeTransparency = 0
	label.Text = "Gosma pronta: 0"
	label.Parent = gui
	gui.Parent = panel
end

local function refreshPanels()
	for _, player in Players:GetPlayers() do
		-- Replicados ao HUD do dono (somente leitura no cliente).
		player:SetAttribute("GosmaPerSecond", ChamberService:GetRate(player))
		player:SetAttribute("GosmaPending", math.floor(ChamberService:GetPending(player)))
		local base = BaseService:GetBase(player)
		local panel = base and base:FindFirstChild("CollectPanel")
		local gui = panel and panel:FindFirstChild("PendingGui")
		local label = gui and gui:FindFirstChild("Text")
		if label and label:IsA("TextLabel") then
			label.Text = `Gosma pronta: {Format.Number(ChamberService:GetPending(player))}`
		end
	end
end

function ChamberService:Init()
	BaseService.Built:Connect(function(player, base)
		buildPanelUi(player, base)
		populate(player, base)
	end)
	AlienService.ChamberChanged:Connect(refreshChamber)
end

function ChamberService:Start()
	while true do
		task.wait(PANEL_REFRESH_SECONDS)
		refreshPanels()
	end
end

return ChamberService

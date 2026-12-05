--!strict
-- Mercadores (Config/Merchants): dois fixos e os especiais que se revezam. O cliente só pede
-- "vender este alien" ou "comprar tantas desta isca" a um mercador; o servidor confere se ele
-- está no mapa, a distância, o que ele aceita e o preço.
-- Replicação no Workspace: MerchantSpecial (id do especial presente) e MerchantSpecialEndsAt
-- (hora do servidor em que ele vai embora).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Baits = require(ReplicatedStorage.Shared.Config.Baits)
local Config = require(ReplicatedStorage.Shared.Config.Merchants)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Merchants = require(ReplicatedStorage.Shared.Logic.Merchants)
local AlienService = require(script.Parent.AlienService)
local BaitService = require(script.Parent.BaitService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.Parent.Net.NetServer)
local StallBuilder = require(script.Parent.Parent.Merchants.StallBuilder)

local STEP_SECONDS = 1

type Present = {
	Merchant: Config.Merchant,
	Model: Model,
	Position: Vector3,
}

local present: { [string]: Present } = {}
local folder: Folder
-- Espécies que o colecionador presente procura.
local wanted: { string } = {}
-- Comprado de cada isca na visita do especial, por UserId (sair e voltar não zera).
local bought: { [number]: { [string]: number } } = {}
local visit: Merchants.Visit
local warned = false

local MerchantService = {}

local function announce(text: string, kind: string)
	for _, player in Players:GetPlayers() do
		NetServer.Send(player, "Toast", text, kind)
	end
end

local function notify(player: Player, text: string, kind: string)
	NetServer.Send(player, "Toast", text, kind)
end

local function isSpecial(merchant: Config.Merchant): boolean
	return table.find(Config.Special, merchant) ~= nil
end

local function detail(merchant: Config.Merchant): string
	if merchant.Kind == "Collector" then
		local names = {}
		for _, id in wanted do
			table.insert(names, Species.ById[id].DisplayName)
		end
		return "Procura: " .. table.concat(names, ", ")
	end
	return merchant.Pitch
end

local function place(merchant: Config.Merchant, spot: Config.Spot)
	local angle = math.rad(spot.Degrees)
	local position =
		Vector3.new(math.cos(angle) * spot.Distance, Plots.GroundY, math.sin(angle) * spot.Distance)
	local model, prompt = StallBuilder.Build(
		merchant.Id,
		merchant.DisplayName,
		detail(merchant),
		Color3.fromHex(merchant.Color),
		CFrame.lookAt(position, Vector3.new(0, position.Y, 0)),
		Config.PromptDistance,
		if merchant.Kind == "Collector" then wanted else nil
	)
	model.Parent = folder
	present[merchant.Id] = { Merchant = merchant, Model = model, Position = position }
	prompt.Triggered:Connect(function(player)
		MerchantService:Open(player, merchant.Id)
	end)
end

local function remove(id: string)
	local entry = present[id]
	if entry then
		present[id] = nil
		entry.Model:Destroy()
	end
end

-- O mercador presente ao alcance do jogador, ou nil.
local function reach(player: Player, merchantId: string): Present?
	local entry = present[merchantId]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not entry or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local offset = root.Position - entry.Position
	if math.sqrt(offset.X * offset.X + offset.Z * offset.Z) > Config.Reach then
		return nil
	end
	return entry
end

-- Quanto o jogador já comprou do estoque no ciclo atual (gravado no perfil: trocar de servidor
-- não zera). nil sem perfil.
local function restocked(player: Player, merchant: Config.Merchant): { [string]: number }?
	local data = DataService:GetData(player)
	local restock = merchant.Restock
	if not data or not restock then
		return nil
	end
	local cycle = Merchants.Cycle(os.time(), restock.Seconds)
	local saved = data.Restock[merchant.Id]
	if saved and saved.Cycle == cycle then
		return saved.Bought
	end
	local fresh: { [string]: number } = {}
	data.Restock[merchant.Id] = { Cycle = cycle, Bought = fresh }
	return fresh
end

local function remaining(player: Player, merchant: Config.Merchant, baitId: string): number?
	local restock = merchant.Restock
	if restock then
		local limit = restock.Quota[baitId]
		local mine = restocked(player, merchant)
		return if limit and mine then math.max(0, limit - (mine[baitId] or 0)) else nil
	end
	local limit = merchant.PerVisit and merchant.PerVisit[baitId]
	if not limit then
		return nil
	end
	local mine = bought[player.UserId]
	return math.max(0, limit - ((mine and mine[baitId]) or 0))
end

local function offers(player: Player, merchant: Config.Merchant): { [string]: any }
	local data = DataService:GetData(player)
	if merchant.Kind == "Baits" then
		local items = {}
		local sold: { string } = merchant.Baits or {}
		for _, baitId in sold do
			local bait = Baits.ById[baitId]
			table.insert(items, {
				Id = baitId,
				Price = Merchants.Price(bait.Price, merchant.Discount or 0),
				Full = bait.Price,
				Stock = (data and data.BaitStock[baitId]) or 0,
				Left = remaining(player, merchant, baitId),
			})
		end
		local restockIn: number? = nil
		if merchant.Restock then
			local _, left = Merchants.Cycle(os.time(), merchant.Restock.Seconds)
			restockIn = left
		end
		return { Items = items, RestockIn = restockIn }
	end
	local aliens = {}
	for _, alienId in AlienService:GetBackpack(player) do
		local record = AlienService:GetAlien(player, alienId)
		if record and (merchant.Kind == "Buyer" or table.find(wanted, record.Species)) then
			table.insert(aliens, {
				Id = alienId,
				Species = record.Species,
				Mutation = record.Mutation,
				Value = Merchants.Offer(AlienService:GetSellValue(record), merchant.Bonus or 1),
			})
		end
	end
	if merchant.Kind ~= "Collector" then
		return { Aliens = aliens }
	end
	-- Os cartazes: a recompensa é a de um sem mutação; com mutação paga mais.
	local posters = {}
	for _, speciesId in wanted do
		local value = AlienService:GetSellValue({ Species = speciesId, CapturedAt = 0 })
		local carried = false
		for _, alien in aliens do
			carried = carried or alien.Species == speciesId
		end
		table.insert(posters, {
			Species = speciesId,
			Reward = Merchants.Offer(value, merchant.Bonus or 1),
			Carried = carried,
		})
	end
	return { Aliens = aliens, Wanted = posters }
end

function MerchantService:Open(player: Player, merchantId: string)
	local entry = reach(player, merchantId)
	if entry and DataService:GetData(player) then
		NetServer.Send(player, "MerchantOpen", merchantId, offers(player, entry.Merchant))
	end
end

-- Em frente à barraca de um mercador fixo, virado para ela; nil para os outros.
function MerchantService:GetArrival(merchantId: string, distance: number): CFrame?
	for _, fixed in Config.Fixed do
		local entry = present[merchantId]
		if fixed.Merchant.Id == merchantId and entry then
			local stall = entry.Position
			local inward = Vector3.new(-stall.X, 0, -stall.Z).Unit
			local lift = Vector3.new(0, 4, 0)
			return CFrame.lookAt(stall + inward * distance + lift, stall + lift)
		end
	end
	return nil
end

-- Só visual: o mercador comemora em todas as telas.
local function celebrate(entry: Present)
	entry.Model:SetAttribute("DealAt", Workspace:GetServerTimeNow())
end

local function onSell(player: Player, ...: any)
	local merchantId, alienId = ...
	local entry = reach(player, merchantId :: string)
	local data = DataService:GetData(player)
	if not entry or not data or entry.Merchant.Kind == "Baits" then
		return
	end
	-- No meio do tutorial o alien da mochila é o próximo passo.
	if data.Tutorial.Step ~= "Done" then
		notify(player, "Leve este para o laboratório primeiro (tutorial).", "info")
		return
	end
	local id = alienId :: string
	local record = AlienService:GetAlien(player, id)
	if not record or not table.find(data.Backpack, id) then
		return
	end
	if entry.Merchant.Kind == "Collector" and not table.find(wanted, record.Species) then
		return
	end
	local name = Species.ById[record.Species].DisplayName
	local paid = AlienService:Sell(player, id, entry.Merchant.Bonus)
	if paid then
		notify(player, `{entry.Merchant.DisplayName} levou {name}: +{paid} Gosma.`, "good")
		celebrate(entry)
		MerchantService:Open(player, merchantId :: string)
	end
end

local function onBuy(player: Player, ...: any)
	local merchantId, baitId, quantity = ...
	local entry = reach(player, merchantId :: string)
	local merchant = entry and entry.Merchant
	local bait = Baits.ById[baitId :: string]
	if
		not merchant
		or merchant.Kind ~= "Baits"
		or not bait
		or not table.find(merchant.Baits :: { string }, bait.Id)
		or not table.find(Baits.BuyQuantities, quantity :: number)
	then
		return
	end
	local left = remaining(player, merchant, bait.Id)
	local count = quantity :: number
	if left then
		if left <= 0 then
			local until_ = if merchant.Restock then "até o estoque voltar" else "nesta visita"
			notify(player, `Acabaram as iscas {bait.DisplayName} {until_}.`, "info")
			return
		end
		count = math.min(count, left)
	end
	local got = BaitService:Buy(player, bait.Id, count, Merchants.Price(bait.Price, merchant.Discount or 0))
	if got > 0 then
		celebrate(entry :: Present)
		if merchant.Restock then
			local mine = restocked(player, merchant)
			if mine then
				mine[bait.Id] = (mine[bait.Id] or 0) + got
			end
		elseif left then
			local mine = bought[player.UserId] or {}
			mine[bait.Id] = (mine[bait.Id] or 0) + got
			bought[player.UserId] = mine
		end
		MerchantService:Open(player, merchant.Id)
	end
end

local function pickWanted(merchant: Config.Merchant)
	local ceiling = Rarities.ById[merchant.WantedMaxRarity or "Epic"].Order
	local pool = {}
	for _, species in Species.List do
		if Rarities.ById[species.Rarity].Order <= ceiling then
			table.insert(pool, species.Id)
		end
	end
	wanted = Merchants.Pick(pool, merchant.WantedCount or 1, math.random)
end

local function special(): Config.Merchant?
	for _, merchant in Config.Special do
		if present[merchant.Id] then
			return merchant
		end
	end
	return nil
end

local function arrive(merchant: Config.Merchant, seconds: number)
	table.clear(bought)
	if merchant.Kind == "Collector" then
		pickWanted(merchant)
	end
	place(merchant, Config.SpecialSpots[math.random(#Config.SpecialSpots)])
	warned = false
	Workspace:SetAttribute("MerchantSpecial", merchant.Id)
	Workspace:SetAttribute("MerchantSpecialEndsAt", Workspace:GetServerTimeNow() + seconds)
	announce(`{merchant.DisplayName} apareceu perto da borda! Siga o facho de luz.`, "good")
end

local function leave()
	local merchant = special()
	if merchant then
		remove(merchant.Id)
		announce(`{merchant.DisplayName} foi embora.`, "info")
	end
	Workspace:SetAttribute("MerchantSpecial", nil)
	Workspace:SetAttribute("MerchantSpecialEndsAt", nil)
end

local function advance(now: number)
	if special() then
		if now >= visit.EndsAt then
			leave()
			visit = Merchants.NextVisit(Config.Visit, visit, math.random())
		elseif not warned and now >= visit.EndsAt - Config.Visit.LeavingSeconds then
			warned = true
			announce(
				`{(special() :: Config.Merchant).DisplayName} vai embora em {Config.Visit.LeavingSeconds} s.`,
				"info"
			)
		end
	elseif now >= visit.StartsAt then
		arrive(Config.Special[Merchants.Turn(visit.Number, #Config.Special)], visit.EndsAt - now)
	end
end

-- Debug: chama um especial agora (id) ou manda embora o presente (nil).
function MerchantService:Force(id: string?): boolean
	local now = os.clock()
	local current = special()
	if not id then
		if current then
			visit.EndsAt = now
			advance(now)
		end
		return current ~= nil
	end
	local merchant = Config.ById[id]
	if current or not merchant or not isSpecial(merchant) then
		return false
	end
	visit = { Number = visit.Number, StartsAt = now, EndsAt = now + Config.Visit.StaySeconds }
	arrive(merchant, Config.Visit.StaySeconds)
	return true
end

function MerchantService:Init()
	folder = Instance.new("Folder")
	folder.Name = "Merchants"
	visit = Merchants.FirstVisit(Config.Visit, os.clock())
end

function MerchantService:Start()
	folder.Parent = Workspace
	for _, entry in Config.Fixed do
		place(entry.Merchant, entry.Spot)
	end
	NetServer.On("MerchantSell", onSell)
	NetServer.On("MerchantBuy", onBuy)
	while true do
		task.wait(STEP_SECONDS)
		advance(os.clock())
	end
end

return MerchantService

--!strict
-- Zonas cercadas: vende as credenciais, ergue os muros com os portões (server/Map/FenceBuilder) e
-- diz quem está onde não pode. O muro é sólido para todos e segura o disparo; os vãos dos
-- portões ficam abertos a qualquer um, e quem entra sem a credencial é assunto do GuardService.
-- Credenciais replicadas ao dono nos atributos Credential_<ZoneId> do Player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Intrusion = require(ReplicatedStorage.Shared.Config.Intrusion)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local Shape = require(ReplicatedStorage.Shared.Logic.Shape)
local ZoneAccess = require(ReplicatedStorage.Shared.Logic.ZoneAccess)
local Types = require(ReplicatedStorage.Shared.Types)
local FenceBuilder = require(script.Parent.Parent.Map.FenceBuilder)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local LabService = require(script.Parent.LabService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

-- Cercas derrubadas por um evento: passa quem quiser, mas caçar continua exigindo a credencial.
local opened: { [string]: boolean? } = {}
local fences: Folder? = nil

local ZoneService = {}

local function markFence(zoneId: string)
	local fence = fences and fences:FindFirstChild(zoneId)
	if fence then
		fence:SetAttribute("Open", opened[zoneId])
		-- Muro derrubado também deixa o disparo passar. A colisão quem solta é o cliente.
		for _, part in fence:GetChildren() do
			if part:IsA("BasePart") and part.Name == "Segment" and part.Transparency < 1 then
				part.CanQuery = not opened[zoneId]
			end
		end
	end
end

function ZoneService:IsOpen(zoneId: string): boolean
	return opened[zoneId] == true
end

function ZoneService:SetOpen(zoneIds: { string }, open: boolean)
	for _, zoneId in zoneIds do
		opened[zoneId] = if open then true else nil
		markFence(zoneId)
	end
end

local function sync(player: Player, data: Types.PlayerData)
	for _, zone in Zones.List do
		if zone.CredentialCost then
			player:SetAttribute(`Credential_{zone.Id}`, data.Credentials[zone.Id] == true)
		end
	end
end

function ZoneService:CanHunt(player: Player, zoneId: string): boolean
	local data = DataService:GetData(player)
	local zone = Zones.ById[zoneId]
	return data ~= nil and zone ~= nil and ZoneAccess.CanEnter(zone, data.Credentials)
end

-- Zona restrita em que o jogador está agora sem poder (nil = está onde pode, ou caído).
function ZoneService:TrespassOf(player: Player): Zones.Zone?
	local data = DataService:GetData(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not data or not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil
	end
	local passable = data.Credentials
	if next(opened) then
		passable = table.clone(passable)
		for zoneId in opened do
			passable[zoneId] = true
		end
	end
	local x, z = root.Position.X, root.Position.Z
	local angle = math.atan2(z, x)
	local found = ZoneAccess.Trespass(Zones.List :: any, passable, math.sqrt(x * x + z * z), function(zone)
		return Shape.Radius(zone.Outer, angle) - Intrusion.Tolerance
	end)
	return if found then Zones.ById[found.Id] else nil
end

local function onBuy(player: Player, ...: any)
	local zone = Zones.ById[(...) :: string]
	local data = DataService:GetData(player)
	if not zone or not data or not LabService:Require(player) then
		return
	end
	local block = ZoneAccess.PurchaseBlock(zone, data.Credentials)
	if block == "Owned" then
		NetServer.Send(player, "Notice", `Você já tem a {zone.CredentialName}.`)
		return
	elseif block == "Requires" then
		local previous = Zones.ById[zone.Requires :: string]
		NetServer.Send(player, "Notice", `Compre antes a {previous.CredentialName}.`)
		return
	elseif block then
		return
	end
	if not CurrencyService:TrySpend(player, zone.CredentialCost :: number) then
		NetServer.Send(player, "Notice", `Gosma insuficiente para a {zone.CredentialName}.`)
		return
	end
	data.Credentials[zone.Id] = true
	sync(player, data)
	NetServer.Send(player, "Notice", `{zone.CredentialName} liberada: {zone.DisplayName}!`)
end

function ZoneService:Init()
	DataService.ProfileLoaded:Connect(sync)
end

function ZoneService:Start()
	local folder = Instance.new("Folder")
	folder.Name = "ZoneFences"
	for _, zone in Zones.List do
		if zone.CredentialCost then
			FenceBuilder.Build(zone).Parent = folder
		end
	end
	folder.Parent = Workspace
	fences = folder
	for zoneId in opened do
		markFence(zoneId)
	end
	NetServer.On("CredentialBuy", onBuy)
	for _, player in Players:GetPlayers() do
		local data = DataService:GetData(player)
		if data then
			sync(player, data)
		end
	end
end

return ZoneService

--!strict
-- Zonas cercadas: vende as credenciais e monta as paredes de energia. A parede é sólida para
-- todos; o cliente a abre para quem tem a credencial (ZoneFenceController). Como a física do
-- personagem roda no cliente, o servidor ainda devolve quem aparecer do lado de dentro sem ela.
-- Credenciais replicadas ao dono nos atributos Credential_<ZoneId> do Player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local ZoneAccess = require(ReplicatedStorage.Shared.Logic.ZoneAccess)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Types = require(ReplicatedStorage.Shared.Types)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local CHECK_SECONDS = 0.2
local PUSH_MARGIN = 4
local NOTICE_COOLDOWN = 3
-- Quem anda não passa da parede; só é devolvido quem estiver isto além dela (trapaça).
local BREACH_TOLERANCE = 3
-- Distância do lado de fora em que o jogador barrado recebe o aviso.
local NOTICE_DISTANCE = 4
-- Alta o bastante para não ser pulada, nem de cima de uma rocha.
local FENCE_HEIGHT = 16
-- Fina de propósito: com espessura, as laterais dos pedaços aparecem através do painel como
-- faixas escuras e a parede deixa de parecer uma peça só.
local FENCE_THICKNESS = 0.1
local FENCE_TRANSPARENCY = 0.45
-- Filetes neon contínuos no topo e no pé, que fecham o anel.
local RAIL_SIZE = 0.6
local SEGMENT_LENGTH = 12
local SIGNS_PER_FENCE = 8

local lastNotice: { [Player]: number } = {}
-- Cercas derrubadas por um evento: passa quem quiser, mas caçar continua exigindo a credencial.
local opened: { [string]: boolean? } = {}
local fences: Folder? = nil

local ZoneService = {}

local function markFence(zoneId: string)
	local fence = fences and fences:FindFirstChild(zoneId)
	if fence then
		fence:SetAttribute("Open", opened[zoneId])
	end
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

local function addSign(part: BasePart, text: string, color: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(220, 44)
	gui.StudsOffset = Vector3.new(0, FENCE_HEIGHT / 2 + 3, 0)
	gui.MaxDistance = 220
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

local function buildFence(zone: Zones.Zone, folder: Folder)
	local color = Color3.fromHex(zone.FenceColor or "#FFFFFF")
	local model = Instance.new("Model")
	model.Name = zone.Id
	-- Com StreamingEnabled, a parede precisa existir no cliente antes de o jogador chegar.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local count = math.ceil(2 * math.pi * zone.OuterRadius / SEGMENT_LENGTH)
	local length = 2 * zone.OuterRadius * math.tan(math.pi / count)
	local signEvery = math.max(1, count // SIGNS_PER_FENCE)
	for index = 0, count - 1 do
		local angle = index / count * 2 * math.pi
		local position = Vector3.new(
			math.cos(angle) * zone.OuterRadius,
			Plots.GroundY + FENCE_HEIGHT / 2,
			math.sin(angle) * zone.OuterRadius
		)
		local part = Instance.new("Part")
		part.Name = "Segment"
		part.Anchored = true
		part.CanCollide = true
		-- Só vale quando o cliente abre a parede; sólida, o HarpoonService a ignora no raio.
		part.CanQuery = false
		part.CanTouch = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = color
		-- Abaixo de 0,25 a câmera padrão tentaria se esconder da parede.
		part.Transparency = FENCE_TRANSPARENCY
		part.CastShadow = false
		part.Size = Vector3.new(length, FENCE_HEIGHT, FENCE_THICKNESS)
		part.CFrame = CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
		part.Parent = model
		if index % signEvery == 0 then
			addSign(part, `{zone.CredentialName} ({Format.Number(zone.CredentialCost or 0)})`, color)
		end
		for _, offset in { FENCE_HEIGHT / 2, RAIL_SIZE / 2 - FENCE_HEIGHT / 2 } do
			local rail = Instance.new("Part")
			rail.Name = "Rail"
			rail.Anchored = true
			rail.CanCollide = false
			rail.CanQuery = false
			rail.CanTouch = false
			rail.Material = Enum.Material.Neon
			rail.Color = color
			rail.CastShadow = false
			-- A sobra fecha a fresta do lado de fora entre dois pedaços em ângulo.
			rail.Size = Vector3.new(length + 0.02, RAIL_SIZE, RAIL_SIZE)
			rail.CFrame = part.CFrame + Vector3.new(0, offset, 0)
			rail.Parent = model
		end
	end
	model.Parent = folder
end

local function enforce(player: Player)
	local data = DataService:GetData(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not data or not character or not root or not root:IsA("BasePart") then
		return
	end
	local position = root.Position
	local radius = math.sqrt(position.X * position.X + position.Z * position.Z)
	local passable = data.Credentials
	if next(opened) then
		passable = table.clone(passable)
		for zoneId in opened do
			passable[zoneId] = true
		end
	end
	local breached = ZoneAccess.BlockingRadius(Zones.List, passable, radius + BREACH_TOLERANCE)
	if breached then
		local x, z = ZoneAccess.PushOut(position.X, position.Z, breached, PUSH_MARGIN)
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(root.CFrame.Rotation + Vector3.new(x, position.Y, z))
	end
	local fence = breached or ZoneAccess.BlockingRadius(Zones.List, passable, radius - NOTICE_DISTANCE)
	if not fence then
		return
	end

	local now = os.clock()
	if now - (lastNotice[player] or 0) >= NOTICE_COOLDOWN then
		lastNotice[player] = now
		for _, zone in Zones.List do
			if zone.OuterRadius == fence and zone.CredentialCost then
				NetServer.Send(
					player,
					"Notice",
					`{zone.DisplayName}: precisa da {zone.CredentialName} (compre no Laboratório).`
				)
			end
		end
	end
end

local function onBuy(player: Player, ...: any)
	local zone = Zones.ById[(...) :: string]
	local data = DataService:GetData(player)
	if not zone or not data then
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
	Players.PlayerRemoving:Connect(function(player)
		lastNotice[player] = nil
	end)
end

function ZoneService:Start()
	local folder = Instance.new("Folder")
	folder.Name = "ZoneFences"
	for _, zone in Zones.List do
		if zone.CredentialCost then
			buildFence(zone, folder)
		end
	end
	folder.Parent = Workspace
	fences = folder
	for zoneId in opened do
		markFence(zoneId)
	end
	NetServer.On("CredentialBuy", onBuy)

	while true do
		task.wait(CHECK_SECONDS)
		for _, player in Players:GetPlayers() do
			enforce(player)
		end
	end
end

return ZoneService

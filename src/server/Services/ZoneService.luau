--!strict
-- Zonas cercadas: vende as credenciais, monta as cercas com os portões e diz quem está onde não
-- pode. A cerca é sólida para todos; os vãos dos portões ficam abertos a qualquer um, e quem
-- entra sem a credencial é assunto do GuardService.
-- Credenciais replicadas ao dono nos atributos Credential_<ZoneId> do Player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Intrusion = require(ReplicatedStorage.Shared.Config.Intrusion)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local FenceLayout = require(ReplicatedStorage.Shared.Logic.FenceLayout)
local Shape = require(ReplicatedStorage.Shared.Logic.Shape)
local ZoneAccess = require(ReplicatedStorage.Shared.Logic.ZoneAccess)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Types = require(ReplicatedStorage.Shared.Types)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

-- Alta o bastante para não ser pulada, nem de cima de uma rocha.
local FENCE_HEIGHT = 16
-- Fina de propósito: com espessura, as laterais dos pedaços aparecem através do painel como
-- faixas escuras e a parede deixa de parecer uma peça só.
local FENCE_THICKNESS = 0.1
local FENCE_TRANSPARENCY = 0.45
local BARRIER_TRANSPARENCY = 0.78
-- Filetes neon contínuos no topo e no pé, que fecham a volta.
local RAIL_SIZE = 0.6
local SEGMENT_LENGTH = 12
local PILLAR_SIZE = 2.6
local PILLAR_COLOR = Color3.fromRGB(88, 96, 120)
local ALARM_COLOR = Color3.fromRGB(255, 59, 78)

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

local function addSign(part: BasePart, text: string, color: Color3, height: number, width: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(width, 44)
	gui.StudsOffset = Vector3.new(0, height, 0)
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

local function newPart(model: Model, name: string, size: Vector3, at: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = size
	part.CFrame = at
	part.Parent = model
	return part
end

-- Quadro de um vão reto entre A e B, com o eixo X ao longo dele.
local function spanFrame(ax: number, az: number, bx: number, bz: number): (CFrame, number)
	local middle = Vector3.new((ax + bx) / 2, Plots.GroundY + FENCE_HEIGHT / 2, (az + bz) / 2)
	local along = Vector3.new(bx - ax, 0, bz - az)
	local length = along.Magnitude
	local right = along / length
	return CFrame.fromMatrix(middle, right, Vector3.yAxis), length
end

local function buildSegment(model: Model, segment: FenceLayout.Segment, color: Color3): Part
	local frame, length = spanFrame(segment.AX, segment.AZ, segment.BX, segment.BZ)
	local part = newPart(model, "Segment", Vector3.new(length, FENCE_HEIGHT, FENCE_THICKNESS), frame, color)
	-- Só vale quando o cliente abre a parede; sólida, o HarpoonService a ignora no raio.
	part.CanCollide = true
	-- Abaixo de 0,25 a câmera padrão tentaria se esconder da parede.
	part.Transparency = FENCE_TRANSPARENCY
	for _, offset in { FENCE_HEIGHT / 2, RAIL_SIZE / 2 - FENCE_HEIGHT / 2 } do
		-- A sobra fecha a fresta do lado de fora entre dois pedaços em ângulo.
		local rail = newPart(
			model,
			"Rail",
			Vector3.new(length + 0.02, RAIL_SIZE, RAIL_SIZE),
			frame + Vector3.new(0, offset, 0),
			color
		)
		rail.Material = Enum.Material.Neon
	end
	return part
end

local function buildGate(model: Model, zone: Zones.Zone, gate: FenceLayout.Gate, color: Color3)
	local frame, length = spanFrame(gate.AX, gate.AZ, gate.BX, gate.BZ)
	local top = FENCE_HEIGHT / 2 + 1.5
	for _, side in { -1, 1 } do
		local pillar = newPart(
			model,
			"GatePillar",
			Vector3.new(PILLAR_SIZE, FENCE_HEIGHT + 3, PILLAR_SIZE),
			frame * CFrame.new(side * (length / 2 + PILLAR_SIZE / 2), 1.5, 0),
			PILLAR_COLOR
		)
		pillar.CanCollide = true
		local lamp = newPart(
			model,
			"GateLamp",
			Vector3.one * 1.8,
			pillar.CFrame * CFrame.new(0, (FENCE_HEIGHT + 3) / 2 + 0.9, 0),
			ALARM_COLOR
		)
		lamp.Shape = Enum.PartType.Ball
		lamp.Material = Enum.Material.Neon
	end
	local lintel = newPart(
		model,
		"GateLintel",
		Vector3.new(length + PILLAR_SIZE * 2, 1.6, 1.6),
		frame * CFrame.new(0, top, 0),
		PILLAR_COLOR
	)
	addSign(
		lintel,
		`ÁREA RESTRITA · {zone.CredentialName} ({Format.Number(zone.CredentialCost or 0)})`,
		color,
		4,
		320
	)
	-- A cortina de energia do vão: atravessa-se andando.
	local barrier =
		newPart(model, "GateBarrier", Vector3.new(length, FENCE_HEIGHT, FENCE_THICKNESS), frame, color)
	barrier.Material = Enum.Material.Neon
	barrier.Transparency = BARRIER_TRANSPARENCY
end

local function buildFence(zone: Zones.Zone, folder: Folder)
	local color = Color3.fromHex(zone.FenceColor or "#FFFFFF")
	local model = Instance.new("Model")
	model.Name = zone.Id
	-- Com StreamingEnabled, a parede precisa existir no cliente antes de o jogador chegar.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local fence = FenceLayout.Build(function(angle)
		return Shape.Radius(zone.Outer, angle)
	end, Zones.GateDegrees, Zones.GateWidth, SEGMENT_LENGTH)
	for _, arc in fence.Arcs do
		for index, segment in arc do
			local part = buildSegment(model, segment, color)
			-- Uma placa no meio de cada trecho entre dois portões.
			if index == math.ceil(#arc / 2) then
				addSign(
					part,
					`{zone.CredentialName} ({Format.Number(zone.CredentialCost or 0)})`,
					color,
					FENCE_HEIGHT / 2 + 3,
					220
				)
			end
		end
	end
	for _, gate in fence.Gates do
		buildGate(model, zone, gate, color)
	end
	model.Parent = folder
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
	for _, player in Players:GetPlayers() do
		local data = DataService:GetData(player)
		if data then
			sync(player, data)
		end
	end
end

return ZoneService

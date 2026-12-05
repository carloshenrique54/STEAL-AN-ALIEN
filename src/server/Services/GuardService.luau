--!strict
-- Guarda das zonas restritas (Config/Intrusion): quem está onde não pode dispara o alarme e leva
-- tiros até sair ou cair. O servidor decide quem está invadindo, quando cada tiro sai e o dano;
-- os soldados são só desenho no cliente (GuardController), por isso nada os atinge.
-- Atributos do Player enquanto o alarme toca: Intrusion (zona) e IntrusionAt (hora do servidor do
-- primeiro tiro).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Intrusion)
local Intrusion = require(ReplicatedStorage.Shared.Logic.Intrusion)
local ZoneService = require(script.Parent.ZoneService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local states: { [Player]: Intrusion.State } = {}

local GuardService = {}

local function shoot(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	-- Direto na vida: o campo de força do nascimento não protege dentro da zona restrita.
	humanoid.Health = math.max(0, humanoid.Health - Config.Damage)
	for _, other in Players:GetPlayers() do
		NetServer.Send(other, "GuardShot", player.UserId)
	end
end

local function step(player: Player, now: number)
	local zone = ZoneService:TrespassOf(player)
	local state, happening = Intrusion.Step(Config, states[player], if zone then zone.Id else nil, now)
	states[player] = state :: any
	if state then
		player:SetAttribute("Intrusion", state.Zone)
	end
	if happening == "Alarm" and state and zone then
		player:SetAttribute("IntrusionAt", Workspace:GetServerTimeNow() + Config.WarnSeconds)
		NetServer.Send(
			player,
			"Toast",
			`ALARME! {zone.DisplayName} é restrito: precisa da {zone.CredentialName}.`,
			"bad"
		)
	elseif happening == "Clear" then
		player:SetAttribute("Intrusion", nil)
		player:SetAttribute("IntrusionAt", nil)
	elseif happening == "Shot" then
		shoot(player)
	end
end

function GuardService:Init() end

function GuardService:Start()
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	while true do
		task.wait(Config.TickSeconds)
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			step(player, now)
		end
	end
end

return GuardService

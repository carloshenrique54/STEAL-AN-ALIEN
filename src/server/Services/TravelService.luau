--!strict
-- Teleporte dos botões da tela: o cliente só diz o destino; o servidor confere se o jogador pode
-- ir (quem carrega um roubado, puxa ou está atordoado fica) e é ele que move o personagem.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Travel)
local Steal = require(ReplicatedStorage.Shared.Logic.Steal)
local Travel = require(ReplicatedStorage.Shared.Logic.Travel)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local HarpoonService = require(script.Parent.HarpoonService)
local MerchantService = require(script.Parent.MerchantService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local readyAt: { [Player]: number } = {}

local TravelService = {}

local function onTravel(player: Player, ...: any)
	local destination = ... :: string
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end
	local goal = if destination == "Base"
		then BaseService:GetSpawn(player)
		else MerchantService:GetArrival(destination, Config.StallDistance)
	if not goal then
		return
	end
	local now = os.clock()
	local refusal = Travel.Refusal({
		Carrying = AlienService:IsCarrying(player),
		Pulling = HarpoonService:IsPulling(player),
		Stunned = Steal.IsStunned(player:GetAttribute("StunnedUntil"), Workspace:GetServerTimeNow()),
		Cooldown = (readyAt[player] or 0) - now,
	})
	if refusal then
		NetServer.Send(player, "Toast", refusal, "info")
		return
	end
	readyAt[player] = now + Config.CooldownSeconds
	humanoid.Sit = false
	-- O destino é longe: pede que o mapa em volta chegue ao cliente junto.
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, goal.Position)
	end)
	character:PivotTo(goal)
	root.AssemblyLinearVelocity = Vector3.zero
end

function TravelService:Init() end

function TravelService:Start()
	NetServer.On("Travel", onTravel)
	Players.PlayerRemoving:Connect(function(player)
		readyAt[player] = nil
	end)
end

return TravelService

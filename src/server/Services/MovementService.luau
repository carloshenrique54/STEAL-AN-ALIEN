--!strict
-- Velocidade e pulo dos personagens: só este serviço mexe neles. O cliente envia a intenção de
-- correr (Sprint); o fôlego e a velocidade são decididos aqui (Logic/Movement).
-- Atributos no Player: Stamina (0 a 1) e Running.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Movement)
local Security = require(ReplicatedStorage.Shared.Config.Security)
local Movement = require(ReplicatedStorage.Shared.Logic.Movement)
local Steal = require(ReplicatedStorage.Shared.Logic.Steal)
local NetServer = require(script.Parent.Parent.Net.NetServer)
local HarpoonService = require(script.Parent.HarpoonService)

type Runner = { Wants: boolean, Stamina: Movement.Stamina, Running: boolean }

local runners: { [Player]: Runner } = {}

local MovementService = {}

local function runnerOf(player: Player): Runner
	local runner = runners[player]
	if not runner then
		runner = { Wants = false, Stamina = Movement.Full(Config), Running = false }
		runners[player] = runner
	end
	return runner :: Runner
end

local function flagsOf(player: Player): Movement.Flags
	return {
		Carrying = player:GetAttribute("CarryingFrom") ~= nil,
		Pulling = HarpoonService:IsPulling(player),
		Stunned = Steal.IsStunned(player:GetAttribute("StunnedUntil"), Workspace:GetServerTimeNow()),
	}
end

local function update(player: Player, delta: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	local runner = runnerOf(player)
	local flags = flagsOf(player)
	local velocity = root.AssemblyLinearVelocity
	local moving = Vector2.new(velocity.X, velocity.Z).Magnitude > Config.MovingSpeed
	runner.Stamina, runner.Running = Movement.Step(Config, runner.Stamina, runner.Wants, moving, flags, delta)

	local carrySpeed = Steal.CarrySpeed(Config.WalkSpeed, Security.Steal.CarrySlowFraction)
	local speed = Movement.Speed(Config, flags, runner.Running, carrySpeed)
	if humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end
	-- Atordoado também não pula.
	local power = if flags.Stunned then 0 else StarterPlayer.CharacterJumpPower
	local height = if flags.Stunned then 0 else StarterPlayer.CharacterJumpHeight
	if humanoid.JumpPower ~= power then
		humanoid.JumpPower = power
	end
	if humanoid.JumpHeight ~= height then
		humanoid.JumpHeight = height
	end

	player:SetAttribute("Stamina", math.floor(runner.Stamina.Seconds / Config.StaminaSeconds * 50 + 0.5) / 50)
	player:SetAttribute("Running", runner.Running)
end

-- Aplica já uma mudança de estado, sem esperar o próximo quadro.
function MovementService:Refresh(player: Player)
	update(player, 0)
end

local function prepare(player: Player)
	-- O Shift é o botão de correr: o "Shift Lock" do Roblox sai.
	player.DevEnableMouseLock = false
end

function MovementService:Start()
	NetServer.On("Sprint", function(player: Player, ...: any)
		runnerOf(player).Wants = (...) :: boolean
	end)
	Players.PlayerAdded:Connect(prepare)
	for _, player in Players:GetPlayers() do
		prepare(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		runners[player] = nil
	end)
	RunService.Heartbeat:Connect(function(delta: number)
		for _, player in Players:GetPlayers() do
			update(player, delta)
		end
	end)
end

return MovementService

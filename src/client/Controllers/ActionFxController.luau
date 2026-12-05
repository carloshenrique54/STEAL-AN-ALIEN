--!strict
-- Efeitos do disparo e do fim do puxão, de todos os jogadores, a partir dos atributos HuntAct,
-- HuntActAt e HuntAim que o servidor replica. Só visual.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.ActionFx)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local Ground = require(ReplicatedStorage.Shared.Util.Ground)
local Burst = require(script.Parent.Parent.Effects.Burst)
local Shot = require(script.Parent.Parent.Effects.Shot)
local SettingsState = require(script.Parent.Parent.State.Settings)

local ActionFxController = {}

local function color(name: string): Color3
	return Color3.fromHex((Config.Colors :: any)[name])
end

local function groundAt(position: Vector3): number
	return Plots.GroundY + Ground.Height(position.X, position.Z)
end

local function muzzleOf(player: Player): Vector3?
	local character = player.Character
	if not character then
		return nil
	end
	local tool = character:FindFirstChild(Gear.ToolName)
	local muzzle = tool and tool:FindFirstChild(Gear.MuzzleName)
	if muzzle and muzzle:IsA("BasePart") then
		return muzzle.Position
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function hit(position: Vector3)
	Burst.Flash(position, color("Star"), 2.6, 0.2)
	Burst.Scatter(position, color("Star"), Enum.Material.Neon, 8, 0.45, 15, 30, 0.5)
end

local function missed(point: Vector3)
	local ground = groundAt(point)
	local settings = Config.Shot
	if point.Y - ground <= Config.GroundReach then
		local spot = Vector3.new(point.X, math.max(point.Y, ground + 0.3), point.Z)
		Burst.Dust(spot, color("Sand"), 2.4)
		Burst.Scatter(spot, color("Pebble"), Enum.Material.SmoothPlastic, 3, 0.5, 14, 45, 0.7)
		Burst.Sound(spot, settings.MissSound, settings.MissVolume, settings.MissPitch)
	else
		Burst.Dust(point, color("Air"), 1.6)
	end
end

-- `scene`: quem puxou e vê a cena animada já tem o estouro dela; aqui vai só o clarão.
local function captured(point: Vector3, perfect: boolean, scene: boolean)
	local tint = color(if perfect then "Perfect" else "Capture")
	local floor = Vector3.new(point.X, groundAt(point) + 0.2, point.Z)
	Burst.Flash(point, tint, if perfect then 6 else 4, 0.35)
	if scene then
		return
	end
	Burst.Column(floor, tint, if perfect then 3 else 2, if perfect then 26 else 16, 0.7)
	Burst.Scatter(point, tint, Enum.Material.Neon, if perfect then 16 else 9, 0.55, 18, 30, 0.8)
	if perfect then
		Burst.Ring(floor, tint, 8, 0.8)
	end
end

local function play(player: Player)
	local act = player:GetAttribute("HuntAct")
	local at = player:GetAttribute("HuntActAt")
	local aim = player:GetAttribute("HuntAim")
	local camera = Workspace.CurrentCamera
	if type(act) ~= "string" or type(at) ~= "number" or typeof(aim) ~= "Vector3" or not camera then
		return
	end
	if Workspace:GetServerTimeNow() - at > Config.FreshSeconds then
		return
	end
	local own = player == Players.LocalPlayer
	if not own and (camera.CFrame.Position - aim).Magnitude > Config.ViewDistance then
		return
	end

	if act == "Pull" or act == "Shot" then
		local from = muzzleOf(player)
		local tool = player:GetAttribute("GearTool")
		if from then
			Shot.Fire(if type(tool) == "string" then tool else "", from, aim, function()
				if act == "Pull" then
					hit(aim)
				else
					missed(aim)
				end
			end)
		end
	elseif act == "Captured" or act == "Perfect" then
		captured(aim, act == "Perfect", own and SettingsState.Animations())
	elseif act == "Escaped" and not (own and SettingsState.Animations()) then
		Burst.Dust(Vector3.new(aim.X, groundAt(aim) + 0.5, aim.Z), color("Sand"), 3.2)
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("HuntActAt"):Connect(function()
		play(player)
	end)
end

function ActionFxController:Start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return ActionFxController

--!strict
-- Quando um alien sai do esconderijo, toca o roteiro de aparição da espécie (Effects/Appearances),
-- para todos que o veem. Segue a configuração "Cenas animadas"; com "reduzir movimento", sem pulos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Durations = require(ReplicatedStorage.Shared.Config.Appearance)
local Ground = require(ReplicatedStorage.Shared.Util.Ground)
local Appearances = require(script.Parent.Parent.Effects.Appearances)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local AlienAct = require(script.Parent.Parent.State.AlienAct)
local IntroState = require(script.Parent.Parent.State.Intro)
local SettingsState = require(script.Parent.Parent.State.Settings)

-- Quem chega depois disso (streaming) vê o alien já fora.
local FRESH_SECONDS = 0.8

local AppearanceController = {}

local function perform(alien: BasePart, appearance: Appearances.Appearance)
	local calm = Accessibility.ReducedMotion()
	local spot = alien.Parent
	local home = alien.CFrame
	-- A peça chega na altura do chão; a cena a desenha a partir daí.
	local floor = Ground.Height(home.X, home.Z)
	local props = Instance.new("Folder")
	props.Name = "Appearance"
	props.Parent = Workspace
	local label = alien:FindFirstChild("Label")
	if label and label:IsA("BillboardGui") then
		label.Enabled = false
	end
	AlienAct.Play(alien, appearance, calm)

	local stage = { Body = alien, Home = home, Props = props, Calm = calm }
	local started = os.clock()
	local done: { [number]: boolean } = {}
	local function passed(at: number): boolean
		if done[at] or os.clock() - started < at then
			return false
		end
		done[at] = true
		return true
	end

	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if alien.Parent ~= spot or not AlienAct.Get(alien) then
			connection:Disconnect()
			AlienAct.Stop(alien)
			props:Destroy()
			if label and label:IsA("BillboardGui") then
				label.Enabled = true
			end
			return
		end
		local x, z = alien.Position.X, alien.Position.Z
		local height = home.Y - floor + Ground.Height(x, z)
		stage.Home = CFrame.new(x, height, z) * alien.CFrame.Rotation
		appearance.Update(stage, os.clock() - started, passed)
	end)
end

local function consider(spot: Instance, child: Instance)
	if child.Name ~= "Alien" or not child:IsA("BasePart") then
		return
	end
	local speciesId = child:GetAttribute("Species")
	local emergedAt = child:GetAttribute("EmergedAt")
	local appearance = if type(speciesId) == "string" then Appearances[speciesId] else nil
	if
		not appearance
		or type(emergedAt) ~= "number"
		-- EmergedAt é o fim da apresentação (quando a fuga começa).
		or Workspace:GetServerTimeNow() - (emergedAt - (Durations[speciesId :: string] or 0)) > FRESH_SECONDS
		or spot:GetAttribute("Capsule") == true
		or not SettingsState.Animations()
		or IntroState.IsActive()
	then
		return
	end
	perform(child, appearance)
end

function AppearanceController:Start()
	local spots = Workspace:WaitForChild("HidingSpots")
	local function watch(spot: Instance)
		spot.ChildAdded:Connect(function(child)
			consider(spot, child)
		end)
	end
	spots.ChildAdded:Connect(watch)
	for _, spot in spots:GetChildren() do
		watch(spot)
	end
end

return AppearanceController

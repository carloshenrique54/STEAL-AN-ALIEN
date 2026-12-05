--!strict
-- Cenas do fim do puxão, só para quem puxou: capturado, o alien leva um susto e voa para a
-- mochila; se escapa e some, acorda assustado, reclama e se enterra de novo. Usa uma cópia local
-- (Effects/AlienPuppet), porque o servidor tira o alien na hora. Desligável nas Configurações.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AlienPuppet = require(script.Parent.Parent.Effects.AlienPuppet)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local SettingsState = require(script.Parent.Parent.State.Settings)

local CAPTURE_SECONDS = 1.35
local ESCAPE_SECONDS = 2.1
local GOLD = Color3.fromRGB(255, 225, 90)
local BUBBLE = Color3.fromRGB(205, 244, 255)
local SAND = Color3.fromRGB(222, 178, 120)
local ALERT = Color3.fromRGB(255, 90, 70)
local WHITE = Color3.new(1, 1, 1)

type Watch = {
	Alien: BasePart,
	Puppet: AlienPuppet.Puppet,
	Last: CFrame,
}

local CaptureSceneController = {}

-- Roda `step(segundos)` a cada quadro até o fim e então desfaz a cópia.
local function play(puppet: AlienPuppet.Puppet, seconds: number, step: (time: number) -> ())
	local started = os.clock()
	puppet.Model.Parent = Workspace
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local time = os.clock() - started
		if time >= seconds then
			connection:Disconnect()
			puppet.Model:Destroy()
			return
		end
		step(time)
	end)
end

-- Verdadeiro só no primeiro quadro depois do instante.
local function once(): (time: number, at: number) -> boolean
	local done: { [number]: boolean } = {}
	return function(time, at)
		if time < at or done[at] then
			return false
		end
		done[at] = true
		return true
	end
end

local function capture(puppet: AlienPuppet.Puppet, from: CFrame)
	local root = puppet.Root
	local size = root.Size.Y
	local sleeper = root:GetAttribute("Sleeper") == true
	local calm = Accessibility.ReducedMotion()
	local passed = once()
	local lifted = from.Position + Vector3.new(0, size * 0.9, 0)

	AlienPuppet.SetAwake(root, true)
	AlienPuppet.Say(from.Position + Vector3.new(0, size * 1.5, 0), "!", ALERT, 0.45)
	if sleeper then
		AlienPuppet.Burst(from.Position + from.LookVector * size * 0.5, AlienPuppet.Sparkle, BUBBLE, 0.7, 18)
	end

	play(puppet, CAPTURE_SECONDS, function(time)
		if time < 0.45 then
			local up = math.sin(time / 0.45 * math.pi / 2)
			puppet.Model:PivotTo(from + Vector3.new(0, size * 0.9 * up, 0))
			return
		end
		local part = math.min((time - 0.45) / 0.8, 1)
		local eased = part * part
		local character = Players.LocalPlayer.Character
		local torso = character and character:FindFirstChild("HumanoidRootPart")
		local goal = if torso and torso:IsA("BasePart")
			then (torso.CFrame * CFrame.new(0, 0.6, 1)).Position
			else lifted
		local position = lifted:Lerp(goal, eased) + Vector3.new(0, math.sin(part * math.pi) * 3.5, 0)
		local spin = if calm then 0 else eased * math.pi * 5
		puppet.Model:ScaleTo(math.max(1 - eased * 0.86, 0.14))
		puppet.Model:PivotTo(CFrame.new(position) * from.Rotation * CFrame.Angles(0, spin, 0))
		-- Já a caminho da mochila, volta a cochilar.
		if sleeper and passed(time, 0.75) then
			AlienPuppet.SetAwake(root, false)
		end
		if passed(time, 1.22) then
			AlienPuppet.Burst(goal, AlienPuppet.Sparkle, GOLD, 0.9, 28)
			AlienPuppet.Say(goal + Vector3.new(0, 2.5, 0), "PLOP!", GOLD, 0.7)
		end
	end)
end

local function escape(puppet: AlienPuppet.Puppet, from: CFrame)
	local root = puppet.Root
	local size = root.Size.Y
	local sleeper = root:GetAttribute("Sleeper") == true
	local calm = Accessibility.ReducedMotion()
	local passed = once()
	local above = from.Position + Vector3.new(0, size * 1.4, 0)

	AlienPuppet.SetAwake(root, true)
	AlienPuppet.Say(above, "!!", ALERT, 0.6)
	if sleeper then
		AlienPuppet.Burst(from.Position + from.LookVector * size * 0.5, AlienPuppet.Sparkle, BUBBLE, 0.8, 22)
	end

	play(puppet, ESCAPE_SECONDS, function(time)
		if time < 0.6 then
			-- Pulo de susto.
			local up = math.sin(time / 0.6 * math.pi)
			puppet.Model:PivotTo(from + Vector3.new(0, size * 0.8 * up, 0))
		elseif time < 1.15 then
			-- Emburrado, balança de um lado para o outro.
			local shake = if calm then 0 else math.sin((time - 0.6) * 24) * 0.22
			puppet.Model:PivotTo(from * CFrame.Angles(0, 0, shake))
		else
			local part = math.min((time - 1.15) / (ESCAPE_SECONDS - 1.15), 1)
			local spin = if calm or sleeper then 0 else part * math.pi * 4
			puppet.Model:PivotTo(
				(from - Vector3.new(0, size * 1.2 * part * part, 0)) * CFrame.Angles(0, spin, 0)
			)
			if passed(time, 1.15) then
				AlienPuppet.SetAwake(root, false)
				AlienPuppet.Say(above, if sleeper then "Zzz..." else "Tchau!", WHITE, 0.95)
			end
			for _, at in { 1.2, 1.45, 1.7 } do
				if passed(time, at) then
					AlienPuppet.Burst(
						from.Position - Vector3.new(0, size * 0.4, 0),
						AlienPuppet.Smoke,
						SAND,
						1.4,
						12
					)
				end
			end
		end
	end)
end

function CaptureSceneController:Start()
	local watch: Watch? = nil

	NetClient.On("PullStarted", function(alien: any)
		watch = nil
		if typeof(alien) == "Instance" and alien:IsA("BasePart") and SettingsState.Animations() then
			watch = { Alien = alien, Puppet = AlienPuppet.Copy(alien), Last = alien.CFrame }
		end
	end)

	RunService.RenderStepped:Connect(function()
		local current = watch
		if current and current.Alien.Parent then
			current.Last = current.Alien.CFrame
		end
	end)

	NetClient.On("PullEnded", function(result: any)
		local current = watch
		watch = nil
		if not current then
			return
		end
		if result == "Captured" then
			current.Alien.LocalTransparencyModifier = 1
			capture(current.Puppet, current.Last)
			return
		end
		-- Só há cena de fuga se o alien sumiu; quem continua solto é o próprio alien.
		task.delay(0.15, function()
			if current.Alien.Parent then
				current.Puppet.Model:Destroy()
			else
				escape(current.Puppet, current.Last)
			end
		end)
	end)
end

return CaptureSceneController

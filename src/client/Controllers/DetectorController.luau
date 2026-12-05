--!strict
-- Detector: perto de uma rocha com alien, ela treme e solta faíscas e o bipe fica mais rápido e
-- agudo. Quem comprou o Radar de Bolso (atributo Gadget_Radar) pode tirar o celular (tecla V),
-- que mostra a direção dos sinais no lugar do bipe. O som desliga à parte (tecla M ou
-- Configurações). Só
-- feedback local; o alcance vem do atributo DetectorRange e rocha vazia não dá sinal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local DetectorConfig = require(ReplicatedStorage.Shared.Config.Detector)
local Detector = require(ReplicatedStorage.Shared.Logic.Detector)
local ChatFeedbackController = require(script.Parent.ChatFeedbackController)
local Audio = require(script.Parent.Parent.State.Audio)
local Credentials = require(script.Parent.Parent.State.Credentials)
local IntroState = require(script.Parent.Parent.State.Intro)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local SettingsState = require(script.Parent.Parent.State.Settings)
local TheftState = require(script.Parent.Parent.State.TheftState)
local Radar = require(script.Parent.Parent.UI.Radar)

local SHAKE_STUDS = 0.35
local BEEP_ID = "rbxasset://sounds/electronicpingshort.wav"
local CYAN = Color3.fromRGB(0, 229, 255)
local PANEL = Color3.fromRGB(20, 24, 36)

type Signal = { Rock: BasePart, Position: Vector3, Distance: number }

local DetectorController = {}

function DetectorController:Start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local spotsFolder = Workspace:WaitForChild("HidingSpots")

	local hasRadar = false
	-- O celular está na tela? Só vale para quem tem o radar.
	local radarOut = false
	local touch = false

	local beep = Instance.new("Sound")
	beep.SoundId = BEEP_ID
	beep.Volume = 0.5
	Audio.Add(beep)
	beep.Parent = SoundService

	-- O mesmo ping, grave e com eco, lembra um sonar.
	local ping = Instance.new("Sound")
	ping.SoundId = BEEP_ID
	ping.Volume = 0.35
	ping.PlaybackSpeed = 0.55
	local echo = Instance.new("EchoSoundEffect")
	echo.Delay = 0.16
	echo.Feedback = 0.35
	echo.WetLevel = -6
	echo.Parent = ping
	Audio.Add(ping)
	ping.Parent = SoundService

	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.4, 0.8)
	sparks.Speed = NumberRange.new(4, 8)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Size = NumberSequence.new(0.4, 0)
	sparks.LightEmission = 1
	sparks.Color = ColorSequence.new(CYAN)

	local radar = Radar.new(playerGui)

	-- Botão de toque, na coluna da esquerda abaixo do CATÁLOGO (o CONFIG fica ao lado).
	local buttons = Instance.new("ScreenGui")
	buttons.Name = "DetectorHud"
	buttons.ResetOnSpawn = false
	buttons.Parent = playerGui

	local radarButton = Instance.new("TextButton")
	radarButton.Name = "RadarButton"
	radarButton.Position = UDim2.fromOffset(16, 150)
	radarButton.Size = UDim2.fromOffset(72, 36)
	radarButton.BackgroundColor3 = CYAN
	radarButton.Font = Enum.Font.FredokaOne
	radarButton.TextSize = 15
	radarButton.TextColor3 = PANEL
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = radarButton
	radarButton.Parent = buttons

	local function refresh()
		radarButton.Visible = hasRadar
		radarButton.Text = if radarOut then "RADAR" else "BIPE"
		buttons.Enabled = touch
		radar.SetTouch(touch)
	end

	local function toggleRadar()
		if not hasRadar then
			ChatFeedbackController.Show("Você ainda não tem o Radar de Bolso. Compre na LOJA (tecla B).")
			return
		end
		radarOut = not radarOut
		refresh()
	end

	-- Ao ganhar o radar (compra ou perfil carregado), o celular já aparece.
	local function syncRadar()
		local owned = player:GetAttribute("Gadget_Radar") == true
		if owned ~= hasRadar then
			hasRadar = owned
			radarOut = owned
		end
		refresh()
	end

	radarButton.Activated:Connect(toggleRadar)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.V then
			toggleRadar()
		elseif input.KeyCode == Enum.KeyCode.M then
			SettingsState.ToggleDetectorSound()
		end
	end)
	InputMode.Observe(function(value)
		touch = value
		refresh()
	end)
	player:GetAttributeChangedSignal("Gadget_Radar"):Connect(syncRadar)
	syncRadar()
	-- Ao sair do menu, os botões voltam como o modo de controle pede.
	IntroState.Observe(refresh)

	local shaking: BasePart? = nil
	local shakeOrigin = Vector3.zero
	local emitter: ParticleEmitter? = nil
	local nextBeep = 0
	local lastGlow = 1

	local function stopShake()
		if shaking then
			shaking.Position = shakeOrigin
			if emitter then
				emitter.Rate = 0
			end
		end
		shaking = nil
		emitter = nil
	end

	-- Rochas com alien escondido, em zonas liberadas, dentro do alcance.
	local function findSignals(root: BasePart, range: number): ({ Signal }, Signal?)
		local found: { Signal } = {}
		local nearest: Signal? = nil
		for _, spot in spotsFolder:GetChildren() do
			if
				spot:GetAttribute("State") ~= "Hidden"
				or spot:GetAttribute("Occupied") ~= true
				or not Credentials.CanEnter(spot:GetAttribute("Zone"))
			then
				continue
			end
			local rock = spot:FindFirstChild("Rock")
			if not rock or not rock:IsA("BasePart") then
				continue
			end
			local position = if rock == shaking then shakeOrigin else rock.Position
			local distance = (Vector3.new(position.X, root.Position.Y, position.Z) - root.Position).Magnitude
			if distance <= range then
				local signal: Signal = { Rock = rock, Position = position, Distance = distance }
				table.insert(found, signal)
				if not nearest or distance < nearest.Distance then
					nearest = signal
				end
			end
		end
		return found, nearest
	end

	local function drawRadar(root: BasePart, range: number, signals: { Signal }, nearest: Signal?)
		local camera = Workspace.CurrentCamera
		local look = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
		local sweep = (os.clock() / DetectorConfig.RadarSweepSeconds) % 1 * 2 * math.pi
		local blips: { Radar.Blip } = {}
		local nearestGlow: number? = nil
		for _, signal in signals do
			local offset = signal.Position - root.Position
			local point = Detector.RadarPoint(offset.X, offset.Z, look.X, look.Z, range)
			if point then
				local glow = Detector.SweepGlow(point, sweep)
				local isNearest = signal == nearest
				if isNearest then
					nearestGlow = glow
				end
				table.insert(blips, { X = point.X, Y = point.Y, Glow = glow, Nearest = isNearest })
			end
		end

		local caption = if nearest then `SINAL A {math.floor(nearest.Distance)} m` else "SEM SINAL"
		if not touch then
			caption ..= `\nV guardar · M {if SettingsState.DetectorSound() then "tirar o som" else "som"}`
		end
		radar.Draw(blips, sweep, caption)

		-- Ping quando a varredura passa pelo sinal mais perto (o brilho volta ao máximo).
		if nearestGlow then
			if SettingsState.DetectorSound() and nearestGlow > lastGlow + 0.5 then
				ping:Play()
			end
			lastGlow = nearestGlow
		else
			lastGlow = 1
		end
	end

	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local range = player:GetAttribute("DetectorRange")
		if not (root and root:IsA("BasePart")) or type(range) ~= "number" or IntroState.IsActive() then
			stopShake()
			radar.SetVisible(false)
			return
		end

		local signals, nearest = findSignals(root, range)
		-- No toque o celular ocupa o alto da tela, onde aparece a faixa de roubo.
		local showRadar = radarOut and not PullState.IsActive() and not (touch and TheftState.IsAlert())
		radar.SetVisible(showRadar)
		if showRadar then
			drawRadar(root, range, signals, nearest)
		end

		local interval = if nearest
			then Detector.BeepInterval(
				nearest.Distance,
				range,
				DetectorConfig.SlowestBeepSeconds,
				DetectorConfig.FastestBeepSeconds
			)
			else nil
		if not nearest or not interval then
			stopShake()
			return
		end

		local rock = nearest.Rock
		if rock ~= shaking then
			stopShake()
			shaking = rock
			shakeOrigin = rock.Position
			local clone = sparks:Clone()
			clone.Parent = rock
			emitter = clone
		end

		local intensity = Detector.Intensity(nearest.Distance, range)
		local now = os.clock()
		if SettingsState.DetectorSound() and not radarOut and now >= nextBeep then
			beep.PlaybackSpeed = 0.8 + intensity * 1.2
			beep:Play()
			nextBeep = now + interval
		end
		local jitter = SHAKE_STUDS * intensity
		rock.Position = shakeOrigin
			+ Vector3.new((math.random() - 0.5) * jitter, 0, (math.random() - 0.5) * jitter)
		if emitter then
			emitter.Rate = 30 * intensity
		end
	end)
end

return DetectorController

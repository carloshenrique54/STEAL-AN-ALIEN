--!strict
-- O BIP saindo do relógio: quando começa a falar, um robozinho holográfico brota do pulso, cresce e
-- fica flutuando ao lado do ombro, ligado ao relógio por um facho; calado, volta para dentro. É o
-- mesmo boneco da abertura (Intro/Props), só local. Com "reduzir movimento", aparece e some sem
-- viajar nem balançar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WatchLayout = require(ReplicatedStorage.Shared.Logic.WatchLayout)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local Props = require(script.Parent.Parent.Intro.Props)
local Accessibility = require(script.Parent.Parent.State.Accessibility)

local SCALE = 0.34
local SMALLEST = 0.03
local SECONDS = 0.5
-- Onde fica, em relação ao meio do tronco: à esquerda (o braço do relógio), acima e à frente.
local PLACE = Vector3.new(-2.3, 2.1, -0.5)
local BOB = 0.16
local FADE = 0.15

local WatchBip = {}

local function build(): (Model, Part, Attachment, Beam)
	local bip = Props.Bip(Workspace)
	bip.Name = "WatchBip"
	for _, part in bip:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = FADE
		end
	end

	local accent = Gear.WatchGlow(Players.LocalPlayer:GetAttribute("GearWatchColor"))
	local anchor = Props.Part(bip, Vector3.one * 0.1, CFrame.new(0, -1.7, 0), accent)
	anchor.Transparency = 1
	local bottom = Instance.new("Attachment")
	bottom.Parent = anchor
	local wrist = Instance.new("Attachment")
	local beam = Instance.new("Beam")
	beam.Attachment0 = wrist
	beam.Attachment1 = bottom
	beam.Color = ColorSequence.new(accent)
	beam.Transparency = NumberSequence.new(0.35, 0.85)
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.Segments = 1
	beam.Width0 = 0.1
	beam.Width1 = 0.9
	beam.Parent = anchor
	return bip, anchor, wrist, beam
end

-- Devolve a função a chamar a cada quadro, dizendo se ele está falando.
function WatchBip.new(): (talking: boolean) -> ()
	local player = Players.LocalPlayer
	local bip: Model? = nil
	local wrist: Attachment? = nil
	local grown = 0
	local last = os.clock()

	local function remove()
		if bip then
			bip:Destroy()
			bip = nil
		end
		if wrist then
			wrist:Destroy()
			wrist = nil
		end
		grown = 0
	end

	return function(talking: boolean)
		local now = os.clock()
		local step = now - last
		last = now

		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local worn = character and character:FindFirstChild("Watch")
		local screen = worn and worn:FindFirstChild(WatchLayout.ScreenName)
		local camera = Workspace.CurrentCamera
		if
			not (root and root:IsA("BasePart") and screen and screen:IsA("BasePart") and camera)
			or (not talking and grown <= 0)
		then
			remove()
			return
		end

		local still = Accessibility.ReducedMotion()
		local change = if still then 1 else step / SECONDS
		grown = math.clamp(grown + (if talking then change else -change), 0, 1)
		if grown <= 0 then
			remove()
			return
		end

		local current = bip
		local origin = wrist
		if not current or not origin or origin.Parent ~= screen then
			remove()
			grown = math.min(change, 1)
			local new, _, attachment, beam = build()
			attachment.Parent = screen
			beam.Enabled = true
			current, origin = new, attachment
			bip, wrist = new, attachment
		end

		local ease = grown * grown * (3 - 2 * grown)
		local float = if still then 0 else math.sin(now * 2.6) * BOB
		local goal = root.CFrame:PointToWorldSpace(PLACE) + Vector3.new(0, float, 0)
		local at = screen.Position:Lerp(goal, ease)
		local shown = current :: Model
		shown:ScaleTo(math.max(SCALE * ease, SMALLEST))
		-- Olha para a câmera.
		shown:PivotTo(CFrame.lookAt(at, camera.CFrame.Position))
	end
end

return WatchBip

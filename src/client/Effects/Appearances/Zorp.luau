--!strict
-- Apresentação do Zorp, o dorminhoco: a areia treme, a bolha surge e infla, ele brota dormindo,
-- ronca, se espreguiça, a bolha estoura, acorda assustado, dá dois pulinhos, boceja e volta a
-- cochilar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Durations = require(ReplicatedStorage.Shared.Config.Appearance)
local AlienPuppet = require(script.Parent.Parent.AlienPuppet)
local SandMound = require(script.Parent.Parent.SandMound)
local SpeechBox = require(script.Parent.Parent.SpeechBox)
local AlienAct = require(script.Parent.Parent.Parent.State.AlienAct)

local BUBBLE_OUT = 1.4
local SHOW = 2.5
local HAND_OVER = 2.8
local UP = 3.2
local STRETCH = 5.0
local POP = 5.9
local HOPS = 6.7
local SLEEPY = 7.7
local DOZE = 8.4
local DEPTH = 1.1
-- Áudios da Creator Store: "Dirt Impacts 1" (Pro Sound Effects) e "cartoon bubble pop".
local DIG_SOUND = 9114092514
local POP_SOUND = 109359226723492
local BUBBLE = Color3.fromRGB(205, 244, 255)
local SAND = Color3.fromRGB(222, 178, 120)
-- Tom da voz nas falas.
local VOICE = 1.1

local Zorp = {
	Seconds = Durations.Zorp,
}

-- Passa um pouco do ponto e volta.
local function overshoot(part: number): number
	local back = part - 1
	return 1 + 2.7 * back * back * back + 1.7 * back * back
end

function Zorp.Frame(time: number, calm: boolean): AlienAct.Frame
	local frame: AlienAct.Frame = { Rise = 0, Hidden = 0, Stretch = 0, Awake = false, Bubble = 1 }
	if time < SHOW then
		frame.Rise = -DEPTH
		frame.Hidden = 1
		frame.Bubble = 0
	elseif time < UP then
		local part = (time - SHOW) / (UP - SHOW)
		frame.Rise = -DEPTH * (1 - if calm then part else overshoot(part))
		frame.Bubble = if time < HAND_OVER then 0 else 1
	elseif time < STRETCH then
		-- Dorme: a bolha enche e esvazia com o ronco.
		local breath = math.sin((time - UP) / (STRETCH - UP) * math.pi * 6)
		frame.Bubble = 1 + breath * 0.25
		frame.Stretch = if calm then 0 else breath * 0.06
	elseif time < POP then
		local part = (time - STRETCH) / (POP - STRETCH)
		local reach = math.sin(part * math.pi)
		if not calm then
			frame.Stretch = reach * 0.3
			frame.Rise = reach * 0.3
		end
		frame.Bubble = 1 + part * 0.6
	elseif time < HOPS then
		local since = time - POP
		frame.Awake = true
		frame.Bubble = 0
		local blinking = (since > 0.2 and since < 0.28) or (since > 0.38 and since < 0.46)
		frame.Eyes = if blinking then 0.1 else 1
		if not calm and since < 0.3 then
			frame.Rise = math.sin(since / 0.3 * math.pi) * 0.6
		end
	elseif time < SLEEPY then
		frame.Awake = true
		frame.Bubble = 0
		frame.Eyes = 1
		if not calm then
			local hop = math.abs(math.sin((time - HOPS) / (SLEEPY - HOPS) * math.pi * 2))
			frame.Rise = hop * 0.4
			frame.Stretch = hop * 0.12 - 0.04
		end
	elseif time < DOZE then
		-- Os olhos pesam.
		frame.Awake = true
		frame.Bubble = 0
		frame.Eyes = 1 - 0.75 * (time - SLEEPY) / (DOZE - SLEEPY)
	else
		frame.Bubble = 0.2 + 0.8 * math.min((time - DOZE) / (Zorp.Seconds - DOZE), 1)
	end
	return frame
end

-- Onde fica a bolha do corpo, em relação a ele.
local function bubbleOf(body: BasePart): (CFrame, number)
	local best: BasePart? = nil
	for _, part in body:GetChildren() do
		if part:IsA("BasePart") and part.Name == "Bubble" then
			if not best or part.Size.Magnitude > best.Size.Magnitude then
				best = part
			end
		end
	end
	local joint = best and best:FindFirstChildOfClass("Motor6D")
	if best and joint then
		return joint.C0 * joint.C1:Inverse(), best.Size.Y
	end
	local size = body.Size.Y
	return CFrame.new(0, -size * 0.1, -size * 0.6), size * 0.35
end

function Zorp.Update(
	stage: { Body: BasePart, Home: CFrame, Props: Folder, Calm: boolean },
	time: number,
	passed: (at: number) -> boolean
)
	local body = stage.Body
	local size = body.Size.Y
	local offset, wide = bubbleOf(body)
	local spot = (stage.Home * offset).Position
	local ground = stage.Home.Position - Vector3.new(0, size * 0.45, 0)

	-- O chão treme, a terra é cavada e o monte sobe até ele brotar.
	if passed(0) then
		SandMound.Spawn(body, stage.Home.Position - Vector3.new(0, size * 0.5, 0), size, UP, stage.Calm)
		AlienPuppet.Sound(ground, DIG_SOUND, 0.8, UP + 0.4)
	end

	-- A areia treme cada vez mais forte.
	for index, at in { 0, 0.45, 0.85, 1.15, 1.9, 2.2, SHOW } do
		if passed(at) then
			local grains = if at == SHOW then 28 else 4 + index * 2
			AlienPuppet.Burst(ground, AlienPuppet.Smoke, SAND, size * 0.35, grains)
		end
	end
	local function say(text: string, seconds: number, pitch: number?)
		SpeechBox.Say(
			body,
			stage.Home.Position + Vector3.new(0, size * 0.66, 0),
			text,
			seconds,
			pitch or VOICE
		)
	end
	if passed(0.5) then
		say("...", 1.6)
	end

	-- A bolha que sai da areia na frente; quando o corpo sobe, a dele assume.
	if passed(BUBBLE_OUT) then
		local first = Instance.new("Part")
		first.Name = "FirstBubble"
		first.Shape = Enum.PartType.Ball
		first.Anchored = true
		first.CanCollide = false
		first.CanQuery = false
		first.CanTouch = false
		first.CastShadow = false
		first.Material = Enum.Material.SmoothPlastic
		first.Color = BUBBLE
		first.Transparency = 0.4
		first.Size = Vector3.one * wide * 0.2
		first.Position = ground
		first.Parent = stage.Props
	end
	local first = stage.Props:FindFirstChild("FirstBubble")
	if first and first:IsA("BasePart") then
		if time >= HAND_OVER then
			first:Destroy()
		else
			local part = math.clamp((time - BUBBLE_OUT) / (SHOW - BUBBLE_OUT), 0, 1)
			local wobble = if stage.Calm then 0 else math.sin(time * 14) * 0.08 * part
			first.Size = Vector3.one * wide * (0.2 + 1.2 * part + wobble)
			first.Position = ground:Lerp(spot, math.sin(part * math.pi / 2))
		end
	end

	-- A frase leva uns 1,9 s para ser digitada: entra no começo do ronco e invade o espreguiçar.
	if passed(UP + 0.05) then
		say("Zzz... só mais cinco minutinhos...", STRETCH - UP + 0.25, VOICE * 0.8)
	end
	if passed(STRETCH + 0.3) then
		say("Uaaaah...", POP - STRETCH - 0.3, VOICE * 0.75)
	end
	if passed(POP) then
		AlienPuppet.Sound(spot, POP_SOUND, 1, 2)
		AlienPuppet.Burst(spot, AlienPuppet.Sparkle, BUBBLE, size * 0.25, 22)
		say("?! Minha bolha!", 1.4, VOICE * 1.3)
	end
	if passed(HOPS + 0.65) then
		say("Ah... oi!", 1.1)
		AlienPuppet.Burst(ground, AlienPuppet.Smoke, SAND, size * 0.3, 10)
	end
	if passed(SLEEPY + 0.75) then
		say("Que sono... Zzz...", 2.4, VOICE * 0.7)
	end
end

return Zorp

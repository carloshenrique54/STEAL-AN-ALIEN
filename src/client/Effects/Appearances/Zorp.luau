--!strict
-- Zorp, o dorminhoco: a areia treme, a bolha surge primeiro e infla, ele brota ainda dormindo, se
-- espreguiça com um boing, a bolha estoura, ele pisca assustado e volta a cochilar.

local AlienPuppet = require(script.Parent.Parent.AlienPuppet)
local AlienAct = require(script.Parent.Parent.Parent.State.AlienAct)

local SHOW = 0.75
local HAND_OVER = 0.92
local UP = 1.15
local POP = 1.62
local DOZE = 2.25
local DEPTH = 1.1
local BUBBLE = Color3.fromRGB(205, 244, 255)
local SAND = Color3.fromRGB(222, 178, 120)
local WHITE = Color3.new(1, 1, 1)

local Zorp = {
	Seconds = 2.35,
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
	elseif time < POP then
		local part = (time - UP) / (POP - UP)
		local reach = math.sin(part * math.pi)
		if not calm then
			frame.Stretch = reach * 0.3
			frame.Rise = reach * 0.3
		end
		frame.Bubble = 1 + part * 0.5
	elseif time < DOZE then
		local since = time - POP
		frame.Awake = true
		frame.Bubble = 0
		local blinking = (since > 0.18 and since < 0.25) or (since > 0.36 and since < 0.43)
		frame.Eyes = if blinking then 0.1 else 1
		if not calm and since < 0.25 then
			frame.Rise = math.sin(since / 0.25 * math.pi) * 0.45
		end
	else
		frame.Bubble = 0.2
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
	local head = stage.Home.Position + Vector3.new(0, size, 0)

	for _, at in { 0, 0.22, 0.44, SHOW } do
		if passed(at) then
			local grains = if at == SHOW then 24 else 10
			AlienPuppet.Burst(ground, AlienPuppet.Smoke, SAND, size * 0.35, grains)
		end
	end

	-- A bolha que sai da areia na frente; quando o corpo sobe, a dele assume.
	if passed(0.18) then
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
			local part = math.clamp((time - 0.18) / 0.55, 0, 1)
			local wobble = if stage.Calm then 0 else math.sin(time * 26) * 0.08 * part
			first.Size = Vector3.one * wide * (0.2 + 1.1 * part + wobble)
			first.Position = ground:Lerp(spot, math.sin(part * math.pi / 2))
		end
	end

	if passed(UP + 0.05) then
		AlienPuppet.Say(head, "boing!", BUBBLE, 0.45)
	end
	if passed(POP) then
		AlienPuppet.Burst(spot, AlienPuppet.Sparkle, BUBBLE, size * 0.25, 22)
		AlienPuppet.Say(head, "?!", WHITE, 0.55)
	end
	if passed(DOZE) then
		AlienPuppet.Say(head, "Zzz...", WHITE, 0.8)
	end
end

return Zorp

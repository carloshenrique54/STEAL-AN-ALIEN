--!strict
-- Cabo luminoso do Arpão (só visual, local do cliente). Fica vermelho e treme nos trancos.

local CABLE_COLOR = ColorSequence.new(Color3.fromRGB(0, 229, 255))
local JERK_COLOR = ColorSequence.new(Color3.fromRGB(255, 60, 60))

export type Cable = {
	SetJerking: (self: Cable, jerking: boolean) -> (),
	Step: (self: Cable, now: number) -> (),
	Destroy: (self: Cable) -> (),
}

local Cable = {}

function Cable.new(fromPart: BasePart, toPart: BasePart): Cable
	local start = Instance.new("Attachment")
	start.Name = "CableStart"
	start.Parent = fromPart
	local finish = Instance.new("Attachment")
	finish.Name = "CableEnd"
	finish.Parent = toPart

	local beam = Instance.new("Beam")
	beam.Name = "Cable"
	beam.Attachment0 = start
	beam.Attachment1 = finish
	beam.FaceCamera = true
	beam.Width0 = 0.35
	beam.Width1 = 0.35
	beam.LightEmission = 1
	beam.Color = CABLE_COLOR
	beam.Parent = fromPart

	local jerking = false
	local self = {}

	function self.SetJerking(_: Cable, value: boolean)
		jerking = value
		beam.Color = if value then JERK_COLOR else CABLE_COLOR
		if not value then
			beam.CurveSize0 = 0
			beam.CurveSize1 = 0
		end
	end

	function self.Step(_: Cable, now: number)
		if jerking then
			beam.CurveSize0 = math.sin(now * 45) * 2.5
			beam.CurveSize1 = math.cos(now * 38) * 2.5
		end
	end

	function self.Destroy(_: Cable)
		beam:Destroy()
		start:Destroy()
		finish:Destroy()
	end

	return self :: Cable
end

return Cable

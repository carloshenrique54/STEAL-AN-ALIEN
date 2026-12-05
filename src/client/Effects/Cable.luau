--!strict
-- Cabo da ferramenta de captura (só visual, local do cliente). A forma muda com a ferramenta
-- (Config/Loadout); em todas ele fica vermelho e treme nos trancos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)

local JERK_COLOR = ColorSequence.new(Color3.fromRGB(255, 60, 60))

export type Cable = {
	SetJerking: (self: Cable, jerking: boolean) -> (),
	Step: (self: Cable, now: number) -> (),
	Destroy: (self: Cable) -> (),
}

local Cable = {}

function Cable.new(fromPart: BasePart, toPart: BasePart, toolId: string?): Cable
	local tool = Loadout.ToolById[toolId or ""] or Loadout.ToolById[Loadout.Default.Tool]
	local style = tool.Cable
	local color = ColorSequence.new(Color3.fromHex(style.Color))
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
	beam.Width0 = style.Width0
	beam.Width1 = style.Width1
	beam.Transparency = NumberSequence.new(style.Transparency)
	beam.LightEmission = 1
	beam.Color = color
	beam.Parent = fromPart

	local jerking = false
	local self = {}

	function self.SetJerking(_: Cable, value: boolean)
		jerking = value
		beam.Color = if value then JERK_COLOR else color
		-- No tranco o facho largo fica opaco: o vermelho não pode passar batido.
		beam.Transparency = NumberSequence.new(if value then 0 else style.Transparency)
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

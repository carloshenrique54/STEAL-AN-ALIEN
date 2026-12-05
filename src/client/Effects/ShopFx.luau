--!strict
-- As peças móveis das lojas (atributos Motion, Group e Pivot postos pelo StallBuilder): o ímã e as
-- lanternas balançam, iscas e orbes flutuam, anéis e pedrinhas giram e as luzes pulsam. Só visual.
local InstanceMemory = require(game:GetService("ReplicatedStorage").Shared.Util.InstanceMemory)

type Moving = {
	Part: BasePart,
	Motion: string,
	Group: string,
	-- No mundo.
	Pivot: CFrame,
	Rest: CFrame,
	Alpha: number,
	Shift: number,
}

local SWING = 6
local NEEDLE = 25
local FLOAT = 0.25
local SPIN = 40

local shops: { [Model]: { Moving } } = {}

local ShopFx = {}

local function collect(stall: Model, origin: CFrame): { Moving }
	local list: { Moving } = {}
	for _, item in stall:GetChildren() do
		if not item:IsA("BasePart") then
			continue
		end
		local motion = item:GetAttribute("Motion")
		local group = item:GetAttribute("Group")
		local pivot = item:GetAttribute("Pivot")
		if type(motion) ~= "string" or type(group) ~= "string" or typeof(pivot) ~= "Vector3" then
			continue
		end
		-- Peças do mesmo grupo se mexem juntas.
		local sum = 0
		for index = 1, #group do
			sum += string.byte(group, index)
		end
		table.insert(list, {
			Part = item,
			Motion = motion,
			Group = group,
			Pivot = origin * CFrame.new(pivot),
			Rest = item.CFrame,
			Alpha = item.Transparency,
			Shift = (sum % 97) / 97 * 2 * math.pi,
		})
	end
	return list
end

function ShopFx.Update(stall: Model, time: number)
	local origin = stall:GetAttribute("Origin")
	if typeof(origin) ~= "CFrame" then
		return
	end
	local list = shops[stall]
	if not list then
		list = collect(stall, origin)
		shops[stall] = list
		InstanceMemory.Watch(shops, stall)
	end
	for _, moving in list :: { Moving } do
		local part, shift = moving.Part, moving.Shift
		if moving.Motion == "Swing" then
			local reach = if moving.Group == "Needle" then NEEDLE else SWING
			local angle = math.rad(reach * math.sin(time * 1.4 + shift))
			part.CFrame = moving.Pivot * CFrame.Angles(0, 0, angle) * moving.Pivot:ToObjectSpace(moving.Rest)
		elseif moving.Motion == "Spin" then
			local angle = math.rad(time * SPIN % 360)
			part.CFrame = moving.Pivot * CFrame.Angles(0, angle, 0) * moving.Pivot:ToObjectSpace(moving.Rest)
		elseif moving.Motion == "Float" then
			part.CFrame = moving.Rest + Vector3.new(0, FLOAT * math.sin(time * 1.8 + shift), 0)
		elseif moving.Motion == "Pulse" then
			part.Transparency = moving.Alpha
				+ (1 - moving.Alpha) * 0.4 * (0.5 + 0.5 * math.sin(time * 3 + shift))
		end
	end
end

return ShopFx

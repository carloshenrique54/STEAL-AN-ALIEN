--!strict
-- As peças do alien com o atributo Shade são "pele": repetem a cor e o acabamento do corpo (e da
-- mutação), mais escuras (negativo) ou mais claras (positivo).

local AlienPaint = {}

function AlienPaint.Skin(body: BasePart)
	for _, child in body:GetChildren() do
		if not child:IsA("BasePart") then
			continue
		end
		local shade = child:GetAttribute("Shade")
		if type(shade) ~= "number" then
			continue
		end
		local target = if shade < 0 then Color3.new() else Color3.new(1, 1, 1)
		child.Color = body.Color:Lerp(target, math.abs(shade))
		child.Material = body.Material
		child.Transparency = body.Transparency
		child.Reflectance = body.Reflectance
	end
end

return AlienPaint

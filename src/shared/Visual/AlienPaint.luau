--!strict
-- As peças do alien com o atributo Shade são "pele": repetem a cor e o acabamento do corpo (e da
-- mutação), mais escuras (negativo) ou mais claras (positivo). Nas malhas (corpo com o atributo
-- Meshed, raiz invisível), a pele (atributo Tinted) já tem cor própria e só muda com mutação.

local AlienPaint = {}

local function mesh(body: BasePart)
	local mutation = body:GetAttribute("Mutation")
	local natural = mutation == nil or mutation == "Gigante"
	local transparency = body:GetAttribute("SkinTransparency")
	for _, child in body:GetChildren() do
		if not child:IsA("BasePart") or child:GetAttribute("Tinted") ~= true then
			continue
		end
		child.Color = if natural then Color3.new(1, 1, 1) else body.Color
		child.Material = if natural then Enum.Material.SmoothPlastic else body.Material
		child.Transparency = if type(transparency) == "number" then transparency else 0
		child.Reflectance = body.Reflectance
	end
end

function AlienPaint.Skin(body: BasePart)
	if body:GetAttribute("Meshed") == true then
		mesh(body)
		return
	end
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

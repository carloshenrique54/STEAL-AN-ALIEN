--!strict
-- Carrega todos os ModuleScripts de uma pasta e executa o ciclo Init -> Start.
-- Init: preparar estado e conectar dependências (sem yield).
-- Start: começar a rodar (pode usar task.spawn internamente).

export type Module = {
	Name: string?,
	Init: ((self: any) -> ())?,
	Start: ((self: any) -> ())?,
}

local Loader = {}

function Loader.LoadFolder(folder: Instance): { [string]: Module }
	local modules: { [string]: Module } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			local ok, result = pcall(require, child)
			if ok then
				modules[child.Name] = result :: Module
			else
				warn(`[Loader] falha ao carregar {child:GetFullName()}: {result}`)
			end
		end
	end
	return modules
end

function Loader.Run(modules: { [string]: Module }, label: string)
	for name, module in modules do
		local init = module.Init
		if init then
			local ok, err = pcall(function()
				init(module)
			end)
			if not ok then
				warn(`[{label}] Init de {name} falhou: {err}`)
			end
		end
	end
	for name, module in modules do
		local start = module.Start
		if start then
			task.spawn(function()
				local ok, err = pcall(function()
					start(module)
				end)
				if not ok then
					warn(`[{label}] Start de {name} falhou: {err}`)
				end
			end)
		end
	end
end

return Loader

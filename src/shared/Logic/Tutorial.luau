--!strict
-- Passos da primeira experiência e a liberação da Câmara de Mutação. Lógica pura, testada no
-- Lune.

export type Step = "Hunt" | "Unload" | "Collect" | "Runner" | "Done"
export type Event = "Captured" | "Unloaded" | "Collected" | "Skipped"
-- "Locked": novato antes da hora; "Free": mutação grátis esperando; "Open": normal.
export type MutationState = "Locked" | "Free" | "Open"
-- O que o balão pede enquanto o passo é de caçada.
export type HuntPhase = "Walk" | "Bait" | "Wait" | "Fire" | "Pull"

local Tutorial = {}

-- Próximo passo depois de um acontecimento. `runner` diz se a captura foi de um alien Corredor.
function Tutorial.Next(step: Step, event: Event, runner: boolean?): Step
	if event == "Skipped" then
		return "Done"
	elseif step == "Hunt" and event == "Captured" then
		return "Unload"
	elseif step == "Unload" and event == "Unloaded" then
		return "Collect"
	elseif step == "Collect" and event == "Collected" then
		return "Runner"
	elseif step == "Runner" and event == "Captured" and runner then
		return "Done"
	end
	return step
end

-- Passo possível com o que o jogador tem ao voltar (ou depois de vender o primeiro alien):
-- nunca pede para descarregar uma mochila vazia nem para coletar câmaras vazias.
function Tutorial.Resume(step: string, inBackpack: number, inChambers: number): Step
	if step == "Unload" and inBackpack == 0 then
		return if inChambers > 0 then "Collect" else "Hunt"
	elseif step == "Collect" and inChambers == 0 then
		return if inBackpack > 0 then "Unload" else "Hunt"
	elseif step == "Hunt" or step == "Unload" or step == "Collect" or step == "Runner" then
		return step :: Step
	end
	return "Done"
end

function Tutorial.Mutation(
	freeUsed: boolean,
	playtime: number,
	unlockSeconds: number
): (MutationState, number)
	if freeUsed then
		return "Open", 0
	elseif playtime < unlockSeconds then
		return "Locked", unlockSeconds - playtime
	end
	return "Free", 0
end

function Tutorial.HuntPhase(
	pulling: boolean,
	out: boolean,
	baited: boolean,
	distance: number,
	near: number
): HuntPhase
	if pulling then
		return "Pull"
	elseif out then
		return "Fire"
	elseif baited then
		return "Wait"
	elseif distance <= near then
		return "Bait"
	end
	return "Walk"
end

return Tutorial

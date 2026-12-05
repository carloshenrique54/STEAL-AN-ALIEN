--!strict
-- Pegadas do caçador (HunterAnimationController). Os sons são áudios gratuitos da Creator Store,
-- tocados pelo id; nada é enviado para a conta.

export type Set = { Name: string, Ids: { string }, Volume: number, Pitch: number }

local function set(name: string, ids: { string }, volume: number, pitch: number): Set
	return table.freeze({ Name = name, Ids = table.freeze(ids), Volume = volume, Pitch = pitch })
end

return table.freeze({
	-- Conjunto em uso na areia (posição em Sand). No Studio, o atributo DebugFootsteps (1 a 3) no
	-- Player, pelo cliente, troca para comparar.
	Chosen = 2,
	Sand = table.freeze({
		-- "Sand Footstep 1/2/3", de MaxedPerfection.
		set("Areia solta", {
			"rbxassetid://105524009768242",
			"rbxassetid://134687468754249",
			"rbxassetid://139482312225716",
		}, 0.5, 1),
		-- "Sand Footstep", de Alexander366352wewq.
		set("Areia seca", { "rbxassetid://98912102275037" }, 0.5, 1),
		-- Os mesmos do primeiro, mais agudos e leves.
		set("Areia fofa de desenho", {
			"rbxassetid://105524009768242",
			"rbxassetid://134687468754249",
			"rbxassetid://139482312225716",
		}, 0.4, 1.3),
	}),
	-- Rastro na areia (client/Effects/SandTracks).
	Tracks = table.freeze({
		-- Pegadas na tela ao mesmo tempo; a mais velha é reaproveitada.
		Max = 140,
		HoldSeconds = 9,
		FadeSeconds = 4,
		Color = Color3.fromRGB(112, 74, 46),
		Alpha = 0.45,
		-- Altura acima do chão sólido (os discos de cor das zonas ficam um pouco acima dele).
		Lift = 0.14,
		Sole = table.freeze({ Width = 0.62, Length = 0.74, Offset = -0.26 }),
		Heel = table.freeze({ Width = 0.5, Length = 0.42, Offset = 0.38 }),
		-- Correndo: nuvem e grãos.
		Dust = Color3.fromRGB(222, 178, 120),
		PuffSize = 1.5,
		Grains = 6,
		-- Além disto da câmera não há rastro.
		Distance = 100,
	}),
	-- Dentro do laboratório: uma batida seca e baixa, do próprio Roblox.
	Floor = set("Piso", { "rbxasset://sounds/action_jump_land.mp3" }, 0.16, 1.7),
	-- Cada passo varia o tom para não soar igual.
	PitchJitter = 0.08,
	-- Correndo, mais forte.
	RunVolume = 1.35,
	-- Além disto da câmera ninguém ouve.
	MaxDistance = 60,
})

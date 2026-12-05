-- Layout dos terrenos e da sala da base.

local Check = require("./lib/Check")
local BaseLayout = require("../src/shared/Logic/BaseLayout")
local Plots = require("../src/shared/Config/Plots")
local BaseLevels = require("../src/shared/Config/BaseLevels")
local Security = require("../src/shared/Config/Security")

local function distance(a, b): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

return function()
	-- Terrenos não se sobrepõem e ficam no anel.
	local positions = {}
	for i = 1, Plots.Count do
		positions[i] = BaseLayout.PlotPosition(i, Plots.Count, Plots.RingRadius)
		Check.near(distance(positions[i], { X = 0, Z = 0 }), Plots.RingRadius, `terreno {i} no raio do anel`)
	end
	for i = 1, Plots.Count do
		for j = i + 1, Plots.Count do
			Check.that(
				distance(positions[i], positions[j]) >= Plots.Size * math.sqrt(2),
				`terrenos {i} e {j} não se sobrepõem`
			)
		end
	end

	-- Salas dos níveis do MVP cabem no terreno e têm as câmaras certas.
	local half = BaseLayout.CHAMBER_SIZE / 2
	for _, level in BaseLevels.List do
		if level.InMVP then
			local room = BaseLayout.Room(level.Chambers)
			local tag = `nível {level.Level}`
			Check.that(#room.Chambers == level.Chambers, `{tag}: {level.Chambers} câmaras`)
			Check.that(room.Width <= Plots.Size and room.Depth <= Plots.Size, `{tag}: sala cabe no terreno`)
			Check.that(room.DoorWidth < room.Width, `{tag}: porta menor que a parede`)

			Check.that(
				math.abs(room.UnloadPanel.X) < room.Width / 2
					and math.abs(room.UnloadPanel.Z) < room.Depth / 2,
				`{tag}: painel de descarga dentro da sala`
			)
			Check.that(
				distance(room.UnloadPanel, room.CollectPanel) > 2 * BaseLayout.CHAMBER_SIZE,
				`{tag}: painéis de descarga e de coleta separados`
			)

			local machine = room.MutationMachine
			local reach = BaseLayout.MACHINE_SIZE / 2
			Check.that(
				math.abs(machine.X) + reach <= room.Width / 2
					and math.abs(machine.Z) + reach <= room.Depth / 2,
				`{tag}: Câmara de Mutação dentro da sala`
			)
			for name, other in { descarga = room.UnloadPanel, coleta = room.CollectPanel, spawn = room.Spawn } do
				Check.that(distance(machine, other) > reach + 4, `{tag}: máquina longe ({name})`)
			end
			for i, chamber in room.Chambers do
				Check.that(distance(chamber, machine) > reach + half, `{tag}: máquina longe da câmara {i}`)
			end

			-- Trava da Porta e corredor de segurança (Etapa 7).
			local lock = room.LockPanel
			Check.that(BaseLayout.Contains(room, lock.X, lock.Z, -1), `{tag}: botão da Trava dentro da sala`)
			Check.that(distance(lock, room.UnloadPanel) >= 10, `{tag}: Trava longe da descarga`)
			Check.that(distance(lock, machine) > reach + 4, `{tag}: Trava longe da máquina`)
			local corridorEnd = BaseLayout.FromDoor(room, BaseLayout.CORRIDOR_LENGTH)
			local corridorHalf = room.DoorWidth / 2 + 1
			Check.that(room.Spawn.Z > corridorEnd, `{tag}: spawn depois do corredor`)
			for name, other in { coleta = room.CollectPanel, descarga = room.UnloadPanel, trava = lock } do
				Check.that(
					math.abs(other.X) > corridorHalf + 2,
					`{tag}: corredor não cobre o painel de {name}`
				)
			end
			for i, chamber in room.Chambers do
				Check.that(chamber.Z - half > corridorEnd, `{tag}: câmara {i} fora do corredor`)
				Check.that(distance(lock, chamber) > half + 5, `{tag}: Trava longe da câmara {i}`)
			end
			for _, row in Security.Lasers.Rows do
				local z = BaseLayout.FromDoor(room, row.Depth)
				Check.that(
					row.Depth - Security.Lasers.HalfThickness > 0 and z < corridorEnd,
					`{tag}: feixe dentro do corredor`
				)
			end
			-- Computador do Laboratório: encostado na parede esquerda, sem esbarrar em nada.
			local computer = room.LabComputer
			local halfWidth = BaseLayout.COMPUTER_WIDTH / 2
			local halfDepth = BaseLayout.COMPUTER_DEPTH / 2
			Check.that(
				computer.X - halfDepth >= -room.Width / 2 and computer.Z + halfWidth <= room.Depth / 2,
				`{tag}: computador dentro da sala`
			)
			Check.that(distance(computer, lock) >= 10, `{tag}: computador longe da Trava`)
			Check.that(distance(computer, machine) > reach + 4, `{tag}: computador longe da máquina`)
			for i, chamber in room.Chambers do
				Check.that(
					math.abs(chamber.X - computer.X) >= half + halfDepth + 2
						or math.abs(chamber.Z - computer.Z) >= half + halfWidth,
					`{tag}: computador livre da câmara {i}`
				)
			end
			local outside = BaseLayout.OutsideDoor(room)
			Check.that(
				not BaseLayout.Contains(room, outside.X, outside.Z, 1),
				`{tag}: expulsão fora da sala`
			)
			Check.that(BaseLayout.Contains(room, room.Spawn.X, room.Spawn.Z, 0), `{tag}: spawn dentro`)

			for i, chamber in room.Chambers do
				Check.that(
					math.abs(chamber.X) + half <= room.Width / 2
						and math.abs(chamber.Z) + half <= room.Depth / 2,
					`{tag}: câmara {i} dentro da sala`
				)
				Check.that(
					distance(chamber, room.Spawn) > BaseLayout.CHAMBER_SIZE,
					`{tag}: câmara {i} longe do spawn`
				)
				Check.that(
					distance(chamber, room.UnloadPanel) > BaseLayout.CHAMBER_SIZE / 2 + 2
						and distance(chamber, room.CollectPanel) > BaseLayout.CHAMBER_SIZE / 2 + 2,
					`{tag}: câmara {i} longe dos painéis`
				)
				for j = i + 1, #room.Chambers do
					Check.that(
						distance(chamber, room.Chambers[j]) >= BaseLayout.CHAMBER_SIZE,
						`{tag}: câmaras {i} e {j} não se sobrepõem`
					)
				end
			end
		end
	end
end

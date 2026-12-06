local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- CONFIGURAÇÕES
local IMAGE_URL = "https://raw.githubusercontent.com/CSL-Felso/Grace_shader/refs/heads/main/RobloxImg_72710668992224.png"
local LOCAL_FILE_PATH = "grace_flower_beam.png"

local FLOWER_COUNT = 30
local SPAWN_MIN_RADIUS = 7
local SPAWN_MAX_RADIUS = 29
local RECYCLE_RADIUS = 24
local FLOWER_SIZE = 2.2        -- altura da flor
local ASPECT = 0.72            -- largura / altura da imagem
local HEIGHT_OFFSET = -1.2

-- Animação suave
local NOISE_SPEED = 1.0
local SWAY_ANGLE = 10          -- Graus de balanço
local POSITION_SWAY = 0.08     -- Deslocamento leve na posição

local function loadExecutorTexture(url, fileName)
	local ok, customAsset = pcall(function()
		if type(getcustomasset) == "function" and type(writefile) == "function" then
			local shouldDownload = true
			if type(isfile) == "function" then
				shouldDownload = not isfile(fileName)
			end
			if shouldDownload then
				writefile(fileName, game:HttpGet(url))
			end
			return getcustomasset(fileName)
		end
		return nil
	end)

	if ok and type(customAsset) == "string" and customAsset ~= "" then
		return customAsset
	end
	return url
end

local FLOWER_TEXTURE = loadExecutorTexture(IMAGE_URL, LOCAL_FILE_PATH)

local flowersFolder = workspace:FindFirstChild("PlayerFlowers")
if not flowersFolder then
	flowersFolder = Instance.new("Folder")
	flowersFolder.Name = "PlayerFlowers"
	flowersFolder.Parent = workspace
end

local activeFlowers = {}

local function getRootPart()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function randomPositionAround(centerPos)
	local angle = math.random() * math.pi * 2
	local radius = SPAWN_MIN_RADIUS + math.random() * (SPAWN_MAX_RADIUS - SPAWN_MIN_RADIUS)
	return Vector3.new(
		centerPos.X + math.cos(angle) * radius,
		centerPos.Y + HEIGHT_OFFSET,
		centerPos.Z + math.sin(angle) * radius
	)
end

local function createFlower(spawnPos)
	local part = Instance.new("Part")
	part.Name = "FlowerNode"
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = CFrame.new(spawnPos)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = flowersFolder

	local att0 = Instance.new("Attachment")
	att0.Name = "Att0"
	att0.Parent = part

	local att1 = Instance.new("Attachment")
	att1.Name = "Att1"
	att1.Parent = part

	local beam = Instance.new("Beam")
	beam.Name = "FlowerBeam"
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Texture = FLOWER_TEXTURE
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = 0
	beam.Width0 = FLOWER_SIZE * ASPECT
	beam.Width1 = FLOWER_SIZE * ASPECT
	beam.FaceCamera = true          -- sempre virada pro player
	beam.Segments = 1
	beam.LightEmission = 0
	beam.LightInfluence = 1
	beam.Transparency = NumberSequence.new(0)
	beam.Parent = part

	return {
		part = part,
		att0 = att0,
		att1 = att1,
		origin = spawnPos,
		noiseSeed = math.random() * 100,
	}
end

local function clearFlowers()
	for i, flower in ipairs(activeFlowers) do
		if flower and flower.part then
			flower.part:Destroy()
		end
		activeFlowers[i] = nil
	end
end

local function populateFlowers(rootPos)
	clearFlowers()
	for i = 1, FLOWER_COUNT do
		activeFlowers[i] = createFlower(randomPositionAround(rootPos))
	end
end

player.CharacterAdded:Connect(function(character)
	clearFlowers()
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root then
		populateFlowers(root.Position)
	end
end)

if player.Character then
	local root = getRootPart()
	if root then
		populateFlowers(root.Position)
	end
end

RunService.RenderStepped:Connect(function(dt)
	local root = getRootPart()
	if not root then return end

	if not camera or not camera.Parent then
		camera = workspace.CurrentCamera
	end

	local camCF = camera.CFrame
	local playerPos = root.Position
	local flatPlayer = Vector3.new(playerPos.X, 0, playerPos.Z)
	local half = FLOWER_SIZE / 2

	for i = 1, FLOWER_COUNT do
		local flower = activeFlowers[i]
		if not flower or not flower.part or not flower.part.Parent then
			flower = createFlower(randomPositionAround(playerPos))
			activeFlowers[i] = flower
		end

		local flatOrigin = Vector3.new(flower.origin.X, 0, flower.origin.Z)
		if (flatPlayer - flatOrigin).Magnitude > RECYCLE_RADIUS then
			flower.origin = randomPositionAround(playerPos)
		end

		flower.noiseSeed += dt * NOISE_SPEED

		local nx = math.noise(flower.noiseSeed, 1.3, 0)
		local nz = math.noise(0, 7.1, flower.noiseSeed)
		local nRot = math.noise(flower.noiseSeed, 3.7, 2.2)

		local pos = Vector3.new(
			flower.origin.X + math.clamp(nx * 2, -1, 1) * POSITION_SWAY,
			flower.origin.Y,
			flower.origin.Z + math.clamp(nz * 2, -1, 1) * POSITION_SWAY
		)
		flower.part.CFrame = CFrame.new(pos)

		-- Balanço: eixo vertical (topo = Att0, haste = Att1), girando no plano da câmera
		local angle = math.rad(math.clamp(nRot * 2.5, -1, 1) * SWAY_ANGLE)
		local dir = (camCF.UpVector * math.cos(angle) + camCF.RightVector * math.sin(angle)) * half

		flower.att0.Position = dir    -- topo da flor
		flower.att1.Position = -dir   -- haste
	end
end)

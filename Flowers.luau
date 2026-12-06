local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- ==========================================
-- CONFIGURAÇÕES
-- ==========================================
local IMAGE_URL = "https://raw.githubusercontent.com/CSL-Felso/Grace_shader/refs/heads/main/RobloxImg_72710668992224.png"
local LOCAL_FILE_PATH = "grace_flower_beam.png"

local FLOWER_COUNT = 50
local SPAWN_MIN_RADIUS = 5
local SPAWN_MAX_RADIUS = 50
local RECYCLE_RADIUS = 30

local FLOWER_SIZE = 2.2         -- Altura total da flor
local ASPECT = 0.72             -- Largura / altura da imagem
local GROUND_OFFSET = 0.02      -- Pequeno ajuste para a base encostar no chão sem afundar

local RAY_START_HEIGHT = 35     -- Altura acima do ponto XZ para iniciar o raycast
local RAY_DEPTH = 90            -- Distância máxima para baixo no raycast

-- Animação suave
local NOISE_SPEED = 1.0
local SWAY_ANGLE = 10           -- Graus máximos de balanço
local POSITION_SWAY = 0.08      -- Deslocamento leve horizontal no chão

-- ==========================================
-- TEXTURA (EXECUTOR / FALLBACK URL)
-- ==========================================
local function loadExecutorTexture(url, fileName)
	local ok, customAsset = pcall(function()
		if type(getcustomasset) == "function" and type(writefile) == "function" then
			local shouldDownload = true
			if type(isfile) == "function" then
				shouldDownload = not isfile(fileName)
			end
			if shouldDownload then
				local content = game:HttpGet(url)
				if type(content) == "string" and #content > 0 then
					writefile(fileName, content)
				else
					return nil
				end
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

-- ==========================================
-- PASTA E ESTADO
-- ==========================================
local flowersFolder = workspace:FindFirstChild("PlayerFlowers")
if not flowersFolder or not flowersFolder:IsA("Folder") then
	if flowersFolder then
		flowersFolder:Destroy()
	end
	flowersFolder = Instance.new("Folder")
	flowersFolder.Name = "PlayerFlowers"
	flowersFolder.Parent = workspace
end

local activeFlowers = {}

local function getCharacterParts()
	local char = player.Character
	if not char then
		return nil, nil, nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	return char, root, humanoid
end

local function getFallbackFloorY(root, humanoid)
	if humanoid and humanoid.HipHeight and humanoid.HipHeight > 0 then
		return root.Position.Y - humanoid.HipHeight - (root.Size.Y * 0.5)
	end
	return root.Position.Y - 3
end

local function raycastGroundY(x, z, referenceY, char, fallbackY)
	local rayOrigin = Vector3.new(x, referenceY + RAY_START_HEIGHT, z)
	local rayDirection = Vector3.new(0, -RAY_DEPTH, 0)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignoreList = { flowersFolder }
	if char then
		table.insert(ignoreList, char)
	end
	params.FilterDescendantsInstances = ignoreList
	params.IgnoreWater = false

	local result = workspace:Raycast(rayOrigin, rayDirection, params)
	if result then
		return result.Position.Y + GROUND_OFFSET
	end
	return fallbackY + GROUND_OFFSET
end

local function groundPositionAround(centerPos, char, fallbackY)
	local angle = math.random() * math.pi * 2
	local radius = SPAWN_MIN_RADIUS + math.random() * (SPAWN_MAX_RADIUS - SPAWN_MIN_RADIUS)

	local x = centerPos.X + math.cos(angle) * radius
	local z = centerPos.Z + math.sin(angle) * radius
	local y = raycastGroundY(x, z, centerPos.Y, char, fallbackY)

	return Vector3.new(x, y, z)
end

local function createFlower(groundPos)
	local part = Instance.new("Part")
	part.Name = "FlowerNode"
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = CFrame.new(groundPos)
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
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightEmission = 0
	beam.LightInfluence = 1
	beam.Transparency = NumberSequence.new(0)
	beam.Parent = part

	return {
		part = part,
		att0 = att0,
		att1 = att1,
		beam = beam,
		origin = groundPos,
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

local function populateFlowers(root, char, humanoid)
	clearFlowers()
	local fallbackY = getFallbackFloorY(root, humanoid)
	for i = 1, FLOWER_COUNT do
		activeFlowers[i] = createFlower(groundPositionAround(root.Position, char, fallbackY))
	end
end

-- ==========================================
-- CICLO DE VIDA DO PERSONAGEM
-- ==========================================
player.CharacterAdded:Connect(function(character)
	clearFlowers()
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 10)
	if root then
		populateFlowers(root, character, humanoid)
	end
end)

do
	local char, root, humanoid = getCharacterParts()
	if root then
		populateFlowers(root, char, humanoid)
	end
end

-- ==========================================
-- ATUALIZAÇÃO NO CHÃO E BALANÇO
-- ==========================================
RunService.RenderStepped:Connect(function(dt)
	local char, root, humanoid = getCharacterParts()
	if not root then
		return
	end

	if not camera or not camera.Parent then
		camera = workspace.CurrentCamera
		if not camera then
			return
		end
	end

	local safeDt = math.min(dt, 0.1)
	local camCF = camera.CFrame
	local playerPos = root.Position
	local flatPlayer = Vector3.new(playerPos.X, 0, playerPos.Z)
	local fallbackY = getFallbackFloorY(root, humanoid)
	local half = FLOWER_SIZE / 2

	for i = 1, FLOWER_COUNT do
		local flower = activeFlowers[i]
		if not flower or not flower.part or not flower.part.Parent or not flower.att0 or not flower.att1 then
			flower = createFlower(groundPositionAround(playerPos, char, fallbackY))
			activeFlowers[i] = flower
		end

		local flatOrigin = Vector3.new(flower.origin.X, 0, flower.origin.Z)
		if (flatPlayer - flatOrigin).Magnitude > RECYCLE_RADIUS then
			flower.origin = groundPositionAround(playerPos, char, fallbackY)
		end

		flower.noiseSeed += safeDt * NOISE_SPEED

		local nx = math.noise(flower.noiseSeed, 1.3, 0)
		local nz = math.noise(0, 7.1, flower.noiseSeed)
		local nRot = math.noise(flower.noiseSeed, 3.7, 2.2)

		local swayX = math.clamp(nx * 2, -1, 1) * POSITION_SWAY
		local swayZ = math.clamp(nz * 2, -1, 1) * POSITION_SWAY

		-- Garante que o deslocamento lateral também siga o chão do terreno
		local posX = flower.origin.X + swayX
		local posZ = flower.origin.Z + swayZ
		local posY = raycastGroundY(posX, posZ, flower.origin.Y, char, flower.origin.Y)

		flower.part.CFrame = CFrame.new(posX, posY, posZ)

		-- Balanço no plano da câmera mantendo a base encostada no chão
		local angle = math.rad(math.clamp(nRot * 2.5, -1, 1) * SWAY_ANGLE)
		local upDir = (camCF.UpVector * math.cos(angle) + camCF.RightVector * math.sin(angle)).Unit

		-- Base fica próxima de y = 0 do Part (no chão) e o topo sobe até FLOWER_SIZE
		flower.att1.Position = Vector3.new(0, 0, 0)
		flower.att0.Position = upDir * FLOWER_SIZE
	end
end)

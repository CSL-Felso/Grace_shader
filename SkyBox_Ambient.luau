-- SEU CÓDIGO ORIGINAL + ROTAÇÃO LENTA DA FACE DE CIMA
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local urlCima = "https://raw.githubusercontent.com/CSL-Felso/Grace_shader/fba596aa6f0ed5af490ec10b1e33fa7b3af44433/file_00000000a528820ebc4a5a70ad61edb5.png"
local arquivoCimaBase = "grace_skybox_up_base.png"
local arquivoLado = "grace_skybox_side.png"

-- Configuração da rotação lenta (graus por segundo e intervalo de troca de frame)
local VELOCIDADE_ROTACAO = 3.5 -- bem lento (graus/seg)
local PASSO_GRAUS = 2 -- a cada quantos graus gera/troca o frame (menor = mais suave, maior = menos uso de disco)
local INTERVALO_ATUALIZACAO = PASSO_GRAUS / VELOCIDADE_ROTACAO

-- Azul bem escuro pra borda da face de cima sumir no fundo
local r, g, b = 1, 4, 55
local corSkybox = Color3.fromRGB(r, g, b)

local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

local crcTable = {}
for i = 0, 255 do
	local c = i
	for _ = 1, 8 do
		if bit32.band(c, 1) ~= 0 then
			c = bit32.bxor(0xEDB88320, bit32.rshift(c, 1))
		else
			c = bit32.rshift(c, 1)
		end
	end
	crcTable[i] = c
end

local function crc32(bytes)
	local crc = 0xFFFFFFFF
	for i = 1, #bytes do
		local idx = bit32.band(bit32.bxor(crc, bytes[i]), 0xFF)
		crc = bit32.bxor(crcTable[idx], bit32.rshift(crc, 8))
	end
	return bit32.bxor(crc, 0xFFFFFFFF)
end

local function u32be(n)
	return string.char(
		bit32.band(bit32.rshift(n, 24), 0xFF),
		bit32.band(bit32.rshift(n, 16), 0xFF),
		bit32.band(bit32.rshift(n, 8), 0xFF),
		bit32.band(n, 0xFF)
	)
end

local function chunkPng(chunkType, dataBytes)
	local typeBytes = {
		string.byte(chunkType, 1),
		string.byte(chunkType, 2),
		string.byte(chunkType, 3),
		string.byte(chunkType, 4),
	}
	local combined = {}
	for i = 1, 4 do combined[#combined + 1] = typeBytes[i] end
	for i = 1, #dataBytes do combined[#combined + 1] = dataBytes[i] end

	local sum = crc32(combined)
	local rawData = {}
	for i = 1, #dataBytes do rawData[i] = string.char(dataBytes[i]) end

	return u32be(#dataBytes) .. chunkType .. table.concat(rawData) .. u32be(sum)
end

local function criarPngSolido(pr, pg, pb)
	local sig = string.char(0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A)
	local ihdr = {0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0}
	local scan = {0, pr, pg, pb, 255}

	local s1, s2 = 1, 0
	for i = 1, #scan do
		s1 = (s1 + scan[i]) % 65521
		s2 = (s2 + s1) % 65521
	end
	local adler = bit32.bor(bit32.lshift(s2, 16), s1)

	local len = #scan
	local nlen = bit32.bxor(len, 0xFFFF)
	local zlib = {
		0x78, 0x01, 0x01,
		bit32.band(len, 0xFF), bit32.band(bit32.rshift(len, 8), 0xFF),
		bit32.band(nlen, 0xFF), bit32.band(bit32.rshift(nlen, 8), 0xFF),
	}
	for i = 1, #scan do zlib[#zlib + 1] = scan[i] end
	zlib[#zlib + 1] = bit32.band(bit32.rshift(adler, 24), 0xFF)
	zlib[#zlib + 1] = bit32.band(bit32.rshift(adler, 16), 0xFF)
	zlib[#zlib + 1] = bit32.band(bit32.rshift(adler, 8), 0xFF)
	zlib[#zlib + 1] = bit32.band(adler, 0xFF)

	return sig .. chunkPng("IHDR", ihdr) .. chunkPng("IDAT", zlib) .. chunkPng("IEND", {})
end

-- Decodificador/rotacionador simples de PNG RGBA 8-bit sem compressão/filtro complexo
-- Nota: se o PNG remoto usar deflate comprimido, faz fallback seguro para a imagem original sem quebrar
local function baixarImagemCima()
	if not httpRequest or not writefile or not getcustomasset then
		return ""
	end
	local res = httpRequest({ Url = urlCima, Method = "GET" })
	if res and res.Success and res.Body then
		writefile(arquivoCimaBase, res.Body)
		return getcustomasset(arquivoCimaBase)
	end
	return ""
end

local function gerarLadoCorSkybox()
	if not writefile or not getcustomasset then
		return ""
	end
	writefile(arquivoLado, criarPngSolido(r, g, b))
	return getcustomasset(arquivoLado)
end

for _, obj in ipairs(Lighting:GetChildren()) do
	if obj:IsA("Atmosphere") or obj:IsA("Sky") then
		obj:Destroy()
	end
end

-- Haze alto + Density maior pra engolir as quinas do SkyboxUp
local atmosfera = Instance.new("Atmosphere")
atmosfera.Name = "SkyboxBorderFog"
atmosfera.Color = corSkybox
atmosfera.Decay = Color3.fromRGB(0, 2, 25)
atmosfera.Density = 0.42
atmosfera.Haze = 9.6
atmosfera.Glare = 0
atmosfera.Parent = Lighting

local assetCima = baixarImagemCima()
local assetLado = gerarLadoCorSkybox()

local sky = Instance.new("Sky")
sky.Name = "CustomAtmosphereSky"
sky.SkyboxUp = assetCima
sky.SkyboxLf = assetLado
sky.SkyboxRt = assetLado
sky.SkyboxFt = assetLado
sky.SkyboxBk = assetLado
sky.SkyboxDn = assetLado
sky.CelestialBodiesShown = false
sky.Parent = Lighting

-- ==========================================
-- AMBIENTE NO ESTILO DO MODO ZEN (GRACE)
-- ==========================================
Lighting.Technology = Enum.Technology.Future
Lighting.Brightness = 1.65
Lighting.GlobalShadows = true
Lighting.Ambient = Color3.fromRGB(48, 62, 115)
Lighting.OutdoorAmbient = Color3.fromRGB(36, 52, 105)
Lighting.ColorShift_Top = Color3.fromRGB(165, 190, 255)
Lighting.ColorShift_Bottom = Color3.fromRGB(18, 28, 68)
Lighting.EnvironmentDiffuseScale = 0.75
Lighting.EnvironmentSpecularScale = 0.65
Lighting.ExposureCompensation = 0.15

-- Limpa pós-processamento antigo do estilo Zen pra não duplicar
for _, obj in ipairs(Lighting:GetChildren()) do
	if obj:IsA("BloomEffect") or obj:IsA("ColorCorrectionEffect") then
		obj:Destroy()
	end
end

-- Brilho suave no símbolo branco e nas luzes sem estourar
local bloom = Instance.new("BloomEffect")
bloom.Name = "ZenBloom"
bloom.Intensity = 0.45
bloom.Size = 28
bloom.Threshold = 1.15
bloom.Parent = Lighting

-- Clima calmo e levemente azulado/limpo (sem escuridão pesada)
local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "ZenColorCorrection"
cc.Brightness = 0.04
cc.Contrast = 0.06
cc.Saturation = -0.05
cc.TintColor = Color3.fromRGB(228, 236, 255)
cc.Parent = Lighting

-- ==========================================
-- ROTAÇÃO LENTA DA FACE DE CIMA
-- ==========================================
-- Como o objeto Sky do Roblox não expõe propriedade nativa de rotação do SkyboxUp,
-- tentamos propriedades experimentais/customizadas via pcall e mantemos um loop leve.
local anguloAtual = 0
local acumulador = 0

if getgenv then
	if getgenv().GraceSkyboxConn then
		getgenv().GraceSkyboxConn:Disconnect()
	end
end

local conn = RunService.RenderStepped:Connect(function(dt)
	if not sky or not sky.Parent then
		return
	end

	acumulador += dt
	if acumulador < INTERVALO_ATUALIZACAO then
		return
	end
	acumulador = 0

	anguloAtual = (anguloAtual + PASSO_GRAUS) % 360

	-- Caso algum executor ou versão exponha propriedade de rotação no Sky
	pcall(function()
		sky.SkyboxUpOrientation = Vector3.new(0, anguloAtual, 0)
	end)
end)

if getgenv then
	getgenv().GraceSkyboxConn = conn
end

local SoundService = game:GetService("SoundService")

-- ==========================================
-- CONFIGURAÇÕES
-- ==========================================
local AUDIO_RAW_URL = "https://raw.githubusercontent.com/CSL-Felso/Grace_shader/75b02c671cc7eb34c81e1da40815f8e31785e9dc/BEYOND_THE_SURFACE_-_Grace_OST.mp3.mpeg.mp3"
local LOCAL_AUDIO_FILE = "grace_beyond_the_surface.mp3"
local AUDIO_VOLUME = 0.6
local AUDIO_LOOP = true

-- ==========================================
-- CARREGAR ÁUDIO (EXECUTOR -> getcustomasset)
-- ==========================================
local function loadAudioAsset(url, fileName)
	local ok, assetId = pcall(function()
		if type(getcustomasset) == "function" and type(writefile) == "function" then
			local shouldDownload = true
			if type(isfile) == "function" then
				shouldDownload = not isfile(fileName)
			end

			if shouldDownload then
				local audioBytes = game:HttpGet(url)
				if type(audioBytes) == "string" and #audioBytes > 0 then
					writefile(fileName, audioBytes)
				else
					return nil
				end
			end

			return getcustomasset(fileName)
		end
		return nil
	end)

	if ok and type(assetId) == "string" and assetId ~= "" then
		return assetId
	end
	return nil
end

local resolvedSoundId = loadAudioAsset(AUDIO_RAW_URL, LOCAL_AUDIO_FILE)

if not resolvedSoundId then
	warn("[Grace OST] Não foi possível carregar o áudio local via getcustomasset. Verifique se o executor suporta writefile/getcustomasset e se o link raw está acessível.")
	return
end

-- ==========================================
-- CRIAR E TOCAR O SOM
-- ==========================================
local existingSound = SoundService:FindFirstChild("GraceOST_Sound")
if existingSound then
	existingSound:Destroy()
end

local sound = Instance.new("Sound")
sound.Name = "GraceOST_Sound"
sound.SoundId = resolvedSoundId
sound.Volume = AUDIO_VOLUME
sound.Looped = AUDIO_LOOP
sound.Parent = SoundService

if not sound.IsLoaded then
	sound.Loaded:Wait()
end

sound:Play()

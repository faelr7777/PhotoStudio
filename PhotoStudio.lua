--!nonstrict
------------------------------------------------------------------------
-- PHOTO STUDIO (estilo GTA 6) para Roblox
--
-- VERSÃO EXECUTOR (Xeno): arquivo único, cole e execute. Já inclui a câmera livre.
-- Tudo é local (só você vê). Re-executar remove a versão anterior.
--
-- F3  -> entra / sai da câmera livre (e do modo estúdio)
-- F2  -> oculta / mostra a UI
-- F   -> foco automático (ponto central da tela)
-- P   -> salvar foto
-- PageUp / PageDown -> trocar de aba
-- Backspace -> resetar câmera | Delete -> restaurar tudo ao padrão
-- Enter -> encaixar a luz do slot atual na câmera
-- Câmera livre: WASD move | Q/E desce/sobe | botão direito gira | roda do mouse = zoom
-- Shift = lento | Ctrl = rápido | Setas cima/baixo = velocidade | Z/C = inclinar
------------------------------------------------------------------------

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local ContextActionService = game:GetService("ContextActionService")
local okCS, CaptureService = pcall(function() return game:GetService("CaptureService") end)
if not okCS then CaptureService = nil end

local env = (getgenv and getgenv()) or _G
if env.__PhotoStudioCleanup then pcall(env.__PhotoStudioCleanup) end
local alive = true

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	task.wait()
	LocalPlayer = Players.LocalPlayer
end
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Onde colocar a UI: gethui() > CoreGui > PlayerGui
local function getGuiParent()
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and h then return h end
	local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok2 and cg then
		local t = Instance.new("Folder")
		local ok3 = pcall(function() t.Parent = cg end)
		t:Destroy()
		if ok3 then return cg end
	end
	return PlayerGui
end
local guiParent = getGuiParent()

local Camera = Workspace.CurrentCamera
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	Camera = Workspace.CurrentCamera or Camera
end)

local clamp, rad = math.clamp, math.rad

------------------------------------------------------------------------
-- ESTILO
------------------------------------------------------------------------
local C = {
	bgTop = Color3.fromRGB(46, 42, 82),
	bgBot = Color3.fromRGB(14, 14, 28),
	text = Color3.fromRGB(235, 235, 245),
	dim = Color3.fromRGB(150, 150, 178),
	sel = Color3.fromRGB(246, 246, 250),
	selText = Color3.fromRGB(22, 22, 38),
	accent = Color3.fromRGB(236, 96, 196),
	off = Color3.fromRGB(86, 86, 110),
	white = Color3.new(1, 1, 1),
	black = Color3.new(0, 0, 0),
}
local FONT, FONT_B, FONT_H = Enum.Font.GothamMedium, Enum.Font.GothamBold, Enum.Font.GothamBlack
local ROW_H, EXTRA_H = 34, 26

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

------------------------------------------------------------------------
-- ESTADO
------------------------------------------------------------------------
local active, uiVisible, capturing = false, true, false
local tabIdx = 1
local dragging = nil
local gDrag = nil
local S, Ls = {}, {}
local orig = {}
local fx = {}
local lightParts = {}
local localFolder = nil
local gizmo = {}
local gizmoShown = false
local charHidden = false
local hiddenDecals = {}
local lastRectKey = nil
local rowObjs, selectedRow = {}, nil
local gameUiHidden = false
local hiddenGuis, coreWas = {}, true
local camSaved = nil
local fc = { pos = Vector3.zero, yaw = 0, pitch = 0, fov = 70, fovT = 70, speed = 1, vel = Vector3.zero, rv = Vector2.zero }

local NUM_SLOTS = 5
local EFFECT_DEFAULTS = {
	exposure = 0, brightness = 0, contrast = 0, saturation = 0,
	highlights = 50, shadows = 50, gamma = 50,
	temperature = 0, tint = 0, bloom = 0, flare = 0, chroma = 0, vignette = 0,
}

local ASPECTS = {
	{ "Tela cheia", nil }, { "16:9", 16 / 9 }, { "21:9", 21 / 9 }, { "3:2", 3 / 2 },
	{ "4:3", 4 / 3 }, { "1:1", 1 }, { "4:5", 4 / 5 }, { "9:16", 9 / 16 },
}
local ASPECT_NAMES = {}
for i, a in ipairs(ASPECTS) do ASPECT_NAMES[i] = a[1] end

local FILTERS = {
	{ "Padrão", {} },
	{ "Cinemático", { contrast = 18, saturation = -12, temperature = -12, tint = 6, vignette = 35, bloom = 20, highlights = 45, shadows = 42 } },
	{ "Vintage", { saturation = -28, temperature = 30, tint = 8, contrast = -8, vignette = 45, gamma = 58, bloom = 15 } },
	{ "Preto e branco", { saturation = -100, contrast = 25, vignette = 25 } },
	{ "Vívido", { saturation = 45, contrast = 15, bloom = 15, highlights = 55 } },
	{ "Noir", { saturation = -100, contrast = 45, exposure = -0.5, vignette = 60, shadows = 30 } },
	{ "Pôr do sol", { temperature = 55, tint = 12, saturation = 20, bloom = 35, flare = 25, exposure = 0.1 } },
	{ "Cyberpunk", { temperature = -35, tint = 45, saturation = 40, bloom = 45, contrast = 15, chroma = 25 } },
}
local FILTER_NAMES = {}
for i, f in ipairs(FILTERS) do FILTER_NAMES[i] = f[1] end

local PRESETS = {
	{ name = "Luz de palco", color = Color3.fromRGB(255, 244, 225), intensity = 70, inner = 25, outer = 60, range = 60 },
	{ name = "Refletor", color = Color3.fromRGB(255, 255, 255), intensity = 50, inner = 60, outer = 110, range = 40 },
	{ name = "Preenchimento", color = Color3.fromRGB(200, 220, 255), intensity = 35, inner = 70, outer = 130, range = 30 },
	{ name = "Contraluz", color = Color3.fromRGB(180, 210, 255), intensity = 90, inner = 15, outer = 40, range = 50 },
	{ name = "Neon", color = Color3.fromRGB(255, 60, 200), intensity = 80, inner = 40, outer = 90, range = 35 },
	{ name = "Lanterna", color = Color3.fromRGB(255, 235, 200), intensity = 60, inner = 10, outer = 35, range = 60 },
}
local PRESET_NAMES = {}
for i, p in ipairs(PRESETS) do PRESET_NAMES[i] = p.name end

local function resetState()
	S = {
		filter = 1, grid = false, roll = 0, aspect = 1,
		dof = false, aperture = 5.6, focus = 30, hideChar = false, hideGameUi = false, gizmoMode = 1, clock = nil,
	}
	for k, v in pairs(EFFECT_DEFAULTS) do S[k] = v end
end

local function setPreset(L, idx)
	local p = PRESETS[idx]
	L.preset = idx
	L.intensity, L.inner, L.outer, L.range = p.intensity, p.inner, p.outer, p.range
	local h, s = p.color:ToHSV()
	L.hue, L.sat = h * 360, s * 100
end

local function newLight()
	local L = {
		on = false, placed = false, base = Vector3.zero, ox = 0, oy = 0, oz = 0, yaw = 0, pitch = 0, roll = 0,
		shape = 1, size = 6, vis = true, fxBeam = false, fxStreak = false, fxBloom = false, fxSmoke = false, fxAmt = 60,
	}
	setPreset(L, 1)
	return L
end

resetState()
for i = 1, NUM_SLOTS do Ls[i] = newLight() end

------------------------------------------------------------------------
-- OVERLAY (proporção, grade, vinheta, flash) - fica visível mesmo com F2
------------------------------------------------------------------------
local frameGui = new("ScreenGui", {
	Name = "PhotoStudioFrame", ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 50, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, guiParent)
local root = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, frameGui)
local rect = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true,
}, root)

local function addEdge(anchor, pos, size, rot, color)
	local f = new("Frame", {
		AnchorPoint = anchor, Position = pos, Size = size, BackgroundColor3 = color,
		BorderSizePixel = 0, Visible = false,
	}, rect)
	local g = new("UIGradient", { Rotation = rot, Transparency = NumberSequence.new(1) }, f)
	return { frame = f, grad = g }
end
local vig = {
	addEdge(Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.38), 90, C.black),
	addEdge(Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.38), 270, C.black),
	addEdge(Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.38, 1), 0, C.black),
	addEdge(Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.38, 1), 180, C.black),
}
local fringe = {
	addEdge(Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.06, 1), 0, Color3.fromRGB(255, 40, 70)),
	addEdge(Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.06, 1), 180, Color3.fromRGB(40, 220, 255)),
}

local grid = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 3 }, rect)
for _, p in ipairs({ 1 / 3, 2 / 3 }) do
	new("Frame", { Position = UDim2.new(p, 0, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = C.white, BackgroundTransparency = 0.55, BorderSizePixel = 0 }, grid)
	new("Frame", { Position = UDim2.new(0, 0, p, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.white, BackgroundTransparency = 0.55, BorderSizePixel = 0 }, grid)
end

local bars = {}
for i = 1, 4 do
	bars[i] = new("Frame", { BackgroundColor3 = C.black, BorderSizePixel = 0, ZIndex = 5 }, root)
end

local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, BackgroundTransparency = 1, ZIndex = 20, BorderSizePixel = 0 }, root)

local toastLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -90),
	AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0),
	BackgroundColor3 = C.black, BackgroundTransparency = 1, TextTransparency = 1,
	Font = FONT_B, TextSize = 16, TextColor3 = C.white, Text = "", ZIndex = 30,
}, root)
new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, toastLabel)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, toastLabel)
local toastId = 0
local function toast(msg)
	toastId += 1
	local id = toastId
	toastLabel.Text = msg
	toastLabel.BackgroundTransparency = 0.3
	toastLabel.TextTransparency = 0
	task.delay(2.2, function()
		if id == toastId then
			TweenService:Create(toastLabel, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		end
	end)
end

------------------------------------------------------------------------
-- UI (painel esquerdo + prompts)
------------------------------------------------------------------------
local uiGui = new("ScreenGui", {
	Name = "PhotoStudioGui", ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 100, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, guiParent)

local panel = new("Frame", {
	Name = "Panel", Position = UDim2.fromOffset(28, 72), Size = UDim2.fromOffset(330, 620),
	BackgroundColor3 = C.white, BackgroundTransparency = 0.06, BorderSizePixel = 0,
}, uiGui)
new("UIGradient", { Color = ColorSequence.new(C.bgTop, C.bgBot), Rotation = 90 }, panel)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, panel)
local panelScale = new("UIScale", {}, panel)

local tabBar = new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1 }, panel)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)

local title = new("TextLabel", {
	Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -24, 0, 28), BackgroundTransparency = 1,
	Font = FONT_H, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.white, Text = "",
}, panel)

local scroll = new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 84), Size = UDim2.new(1, 0, 1, -84 - 70),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
	ScrollBarImageColor3 = C.dim, CanvasSize = UDim2.fromScale(0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
}, panel)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, scroll)

new("Frame", { Position = UDim2.new(0, 12, 1, -68), Size = UDim2.new(1, -24, 0, 1), BackgroundColor3 = C.white, BackgroundTransparency = 0.8, BorderSizePixel = 0 }, panel)
local descLabel = new("TextLabel", {
	Position = UDim2.new(0, 12, 1, -62), Size = UDim2.new(1, -24, 0, 56), BackgroundTransparency = 1,
	Font = FONT, TextSize = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = C.text, Text = "",
}, panel)

local overPanel = false
panel.MouseEnter:Connect(function() overPanel = true end)
panel.MouseLeave:Connect(function() overPanel = false end)

-- Prompts (canto inferior direito)
local promptFrame = new("Frame", {
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -28),
	Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
}, uiGui)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 4) }, promptFrame)
local promptScale = new("UIScale", {}, promptFrame)
promptScale.Parent = promptFrame

------------------------------------------------------------------------
-- EFEITOS / LUZES
------------------------------------------------------------------------
local function captureOriginals()
	orig = {
		Brightness = Lighting.Brightness, Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient, Exposure = Lighting.ExposureCompensation,
		ClockTime = Lighting.ClockTime,
	}
end

local function buildFx()
	fx.cc = new("ColorCorrectionEffect", { Name = "PS_ColorCorrection" }, Lighting)
	fx.bloom = new("BloomEffect", { Name = "PS_Bloom", Intensity = 0, Size = 24, Threshold = 2 }, Lighting)
	fx.rays = new("SunRaysEffect", { Name = "PS_Rays", Intensity = 0, Spread = 0.5 }, Lighting)
	fx.dof = new("DepthOfFieldEffect", { Name = "PS_DepthOfField", Enabled = false }, Lighting)
end

local function applyEffects()
	if not fx.cc then return end
	-- Gama aproximado: mexe de leve em brilho e contraste dos tons médios
	local g = (S.gamma - 50) / 50
	fx.cc.Brightness = clamp(S.brightness / 100 * 0.5 + g * 0.12, -1, 1)
	fx.cc.Contrast = clamp(S.contrast / 100 - g * 0.08, -1, 1)
	fx.cc.Saturation = clamp(S.saturation / 100, -1, 1)

	local t, tn = S.temperature / 100, S.tint / 100
	local r = 1 + 0.30 * t + 0.12 * tn
	local gc = 1 - 0.20 * tn
	local b = 1 - 0.30 * t + 0.12 * tn
	local m = math.max(r, gc, b)
	fx.cc.TintColor = Color3.new(clamp(r / m, 0, 1), clamp(gc / m, 0, 1), clamp(b / m, 0, 1))

	local bl = S.bloom / 100
	fx.bloom.Enabled = bl > 0
	fx.bloom.Intensity = bl * 1.5
	fx.bloom.Size = 24 + bl * 40
	fx.bloom.Threshold = 2 - bl * 1.3

	local fl = S.flare / 100
	fx.rays.Enabled = fl > 0
	fx.rays.Intensity = fl * 0.35
	fx.rays.Spread = 0.3 + fl * 0.7

	-- Profundidade de campo
	local blur = clamp(1 - (S.aperture - 1.4) / (22 - 1.4), 0.02, 1)
	fx.dof.Enabled = S.dof
	fx.dof.FarIntensity = blur * 0.95
	fx.dof.NearIntensity = blur * 0.6
	fx.dof.FocusDistance = S.focus
	fx.dof.InFocusRadius = 4 + (S.aperture - 1.4) * 2.5

	-- Iluminação do mundo
	Lighting.ExposureCompensation = orig.Exposure + S.exposure
	Lighting.Brightness = orig.Brightness * (0.2 + 1.6 * S.highlights / 100) -- Realces = brilho do sol
	local lift = (S.shadows - 50) / 50 -- Sombras = luz ambiente
	local function amb(c)
		if lift >= 0 then
			return c:Lerp(C.white, lift * 0.4)
		end
		local k = 1 + lift * 0.9
		return Color3.new(c.R * k, c.G * k, c.B * k)
	end
	Lighting.Ambient = amb(orig.Ambient)
	Lighting.OutdoorAmbient = amb(orig.OutdoorAmbient)
	if S.clock then Lighting.ClockTime = S.clock end
end

local function lightColor(L)
	return Color3.fromHSV(clamp(L.hue / 360, 0, 1), clamp(L.sat / 100, 0, 1), 1)
end

local function lightCFrame(L)
	return CFrame.new(L.base + Vector3.new(L.ox, L.oy, L.oz)) * CFrame.fromEulerAnglesYXZ(rad(L.pitch), rad(L.yaw), rad(L.roll or 0))
end

local function snapLight(i)
	local L = Ls[i]
	local cf = Camera.CFrame
	local x, y = cf:ToEulerAnglesYXZ()
	L.base = cf.Position
	L.ox, L.oy, L.oz = 0, 0, 0
	L.pitch, L.yaw, L.roll = math.deg(x), math.deg(y), 0
	L.placed = true
end

local SHAPE_NAMES = { "Spot (padrão)", "Painel", "Barra", "Anel (ring light)", "Triângulo neon", "Moldura quadrada" }
local GIZMO_MODES = { "Desligado", "Mover", "Girar" }
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"

local function segBlock(a, b, th)
	return { cf = CFrame.lookAt((a + b) / 2, b), size = Vector3.new(th, th, (b - a).Magnitude) }
end

-- Cada formato = vários pontos de luz (aparecem como brilhos no formato nas superfícies lisas)
-- + blocos neon opcionais (a luminária visível)
local function shapeDef(idx, size)
	local em, blocks = {}, {}
	if idx == 1 then
		em[1] = Vector3.zero
	elseif idx == 2 then -- painel
		local w, h = size, size * 0.45
		for cx = -1, 1 do
			for cy = 0, 1 do
				em[#em + 1] = Vector3.new(cx * w / 3, (cy - 0.5) * h / 2, 0)
			end
		end
		blocks[1] = { cf = CFrame.new(), size = Vector3.new(w, h, 0.25) }
	elseif idx == 3 then -- barra
		local len = size * 1.6
		for k = 0, 4 do em[#em + 1] = Vector3.new((k / 4 - 0.5) * len, 0, 0) end
		blocks[1] = { cf = CFrame.new(), size = Vector3.new(len, 0.3, 0.3) }
	elseif idx == 4 then -- anel
		local r = size / 2
		for k = 0, 11 do
			local t = k / 12 * 2 * math.pi
			em[#em + 1] = Vector3.new(r * math.cos(t), r * math.sin(t), 0)
		end
		local n = 20
		local seg = 2 * math.pi * r / n * 1.08
		for k = 0, n - 1 do
			local t = k / n * 2 * math.pi
			blocks[#blocks + 1] = { cf = CFrame.new(r * math.cos(t), r * math.sin(t), 0) * CFrame.Angles(0, 0, t + math.pi / 2), size = Vector3.new(seg, 0.28, 0.28) }
		end
	elseif idx == 5 then -- triângulo
		local R = size * 0.6
		local v = { Vector3.new(0, R, 0), Vector3.new(-R * 0.866, -R / 2, 0), Vector3.new(R * 0.866, -R / 2, 0) }
		for k = 1, 3 do
			local a, b = v[k], v[k % 3 + 1]
			em[#em + 1] = a
			em[#em + 1] = (a + b) / 2
			blocks[#blocks + 1] = segBlock(a, b, 0.28)
		end
	else -- moldura quadrada
		local h = size / 2
		local c = { Vector3.new(-h, h, 0), Vector3.new(h, h, 0), Vector3.new(h, -h, 0), Vector3.new(-h, -h, 0) }
		for k = 1, 4 do
			local a, b = c[k], c[k % 4 + 1]
			em[#em + 1] = a
			em[#em + 1] = (a + b) / 2
			blocks[#blocks + 1] = segBlock(a, b, 0.28)
		end
	end
	return em, blocks
end

local function lightKey(L)
	return table.concat({ L.shape, string.format("%.1f", L.size), tostring(L.vis), tostring(L.fxBeam), tostring(L.fxStreak), tostring(L.fxBloom), tostring(L.fxSmoke) }, "|")
end

local function destroyLight(i)
	local lp = lightParts[i]
	if lp then
		lp.folder:Destroy()
		lightParts[i] = nil
	end
end

local function mkLightPart(parent, size)
	return new("Part", {
		Size = size or Vector3.new(0.2, 0.2, 0.2), Transparency = 1, Anchored = true,
		CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
	}, parent)
end

local function buildLight(i)
	local L = Ls[i]
	local emL, blkL = shapeDef(L.shape, L.size)
	local lp = { em = {}, blocks = {}, key = lightKey(L) }
	lp.folder = new("Folder", { Name = "PS_Light" .. i }, localFolder)
	lp.root = mkLightPart(lp.folder, Vector3.new(0.4, 0.4, 0.4))
	for _, rel in ipairs(emL) do
		local part = mkLightPart(lp.folder)
		local e = { part = part, rel = rel }
		e.wide = new("SpotLight", { Face = Enum.NormalId.Front, Shadows = true }, part)
		if L.shape == 1 then
			e.core = new("SpotLight", { Face = Enum.NormalId.Front, Shadows = true }, part)
		end
		if L.fxBloom then
			e.bloom = new("ParticleEmitter", {
				Texture = SMOKE_TEX, Lifetime = NumberRange.new(0.12), Rate = 40, Speed = NumberRange.new(0),
				LightEmission = 1, LightInfluence = 0, EmissionDirection = Enum.NormalId.Front,
				Rotation = NumberRange.new(0), RotSpeed = NumberRange.new(0),
			}, part)
		end
		lp.em[#lp.em + 1] = e
	end
	if L.vis then
		for _, b in ipairs(blkL) do
			local p = new("Part", {
				Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
				Material = Enum.Material.Neon, Size = b.size,
			}, lp.folder)
			lp.blocks[#lp.blocks + 1] = { part = p, cf = b.cf }
		end
	end
	local a0 = new("Attachment", {}, lp.root)
	lp.a1 = new("Attachment", {}, lp.root)
	if L.fxBeam then
		lp.beam = new("Beam", { Attachment0 = a0, Attachment1 = lp.a1, FaceCamera = true, LightEmission = 1, LightInfluence = 0, Segments = 12 }, lp.root)
	end
	if L.fxStreak then
		lp.streak = new("Beam", {
			Attachment0 = a0, Attachment1 = lp.a1, FaceCamera = true, LightEmission = 1, LightInfluence = 0, Segments = 12,
			Texture = SMOKE_TEX, TextureMode = Enum.TextureMode.Stretch,
		}, lp.root)
	end
	if L.fxSmoke then
		lp.smoke = new("ParticleEmitter", {
			Texture = SMOKE_TEX, Lifetime = NumberRange.new(2.5, 4.5), Speed = NumberRange.new(1, 4),
			LightEmission = 0.8, LightInfluence = 0, EmissionDirection = Enum.NormalId.Front,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20), Drag = 1,
			Acceleration = Vector3.new(0, 0.4, 0),
		}, lp.root)
	end
	return lp
end

local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

local function applyLight(i)
	local L = Ls[i]
	if not L.on then destroyLight(i) return end
	if not L.placed then snapLight(i) end
	local lp = lightParts[i]
	if lp and lp.key ~= lightKey(L) then
		destroyLight(i)
		lp = nil
	end
	if not lp then
		lp = buildLight(i)
		lightParts[i] = lp
	end
	local pose = lightCFrame(L)
	local col = lightColor(L)
	local cs = ColorSequence.new(col)
	local total = L.intensity / 100 * 8
	local N = #lp.em
	local op = L.fxAmt / 100
	lp.root.CFrame = pose
	for _, e in ipairs(lp.em) do
		e.part.CFrame = pose * CFrame.new(e.rel)
		e.wide.Color, e.wide.Range = col, L.range
		if e.core then
			e.core.Angle = clamp(L.inner, 1, 180)
			e.core.Brightness = total * 0.6
			e.core.Range = L.range
			e.core.Color = col
			e.wide.Angle = clamp(math.max(L.outer, L.inner), 1, 180)
			e.wide.Brightness = total * 0.45
		else
			e.wide.Angle = clamp(L.outer, 1, 180)
			e.wide.Brightness = total * 1.3 / N
		end
		if e.bloom then
			e.bloom.Color = cs
			e.bloom.Size = NumberSequence.new((2 + L.fxAmt * 0.1) * (L.shape == 1 and 1 or 0.6))
			e.bloom.Transparency = NumberSequence.new(1 - 0.75 * op)
		end
	end
	for _, b in ipairs(lp.blocks) do
		b.part.CFrame = pose * b.cf
		b.part.Color = col
	end
	local len = clamp(L.range, 5, 60) * 0.8
	lp.a1.Position = Vector3.new(0, 0, -len)
	local w1 = clamp(2 * len * math.tan(rad(clamp(L.outer, 5, 170)) / 2), 1, 45) * 0.5
	if lp.beam then
		lp.beam.Color = cs
		lp.beam.Width0 = 0.3 + (L.shape == 1 and 0 or L.size * 0.1)
		lp.beam.Width1 = w1
		lp.beam.Transparency = NumberSequence.new({ kp(0, 1 - op * 0.8), kp(1, 1) })
	end
	if lp.streak then
		lp.streak.Color = cs
		lp.streak.Width0 = 1.2 + (L.shape == 1 and 0 or L.size * 0.15)
		lp.streak.Width1 = w1 * 1.3
		lp.streak.Transparency = NumberSequence.new({ kp(0, 1 - op * 0.85), kp(0.5, 1 - op * 0.45), kp(1, 1) })
	end
	if lp.smoke then
		local a = clamp(L.outer / 2, 5, 70)
		lp.smoke.Rate = 6 + L.fxAmt * 0.5
		lp.smoke.SpreadAngle = Vector2.new(a, a)
		lp.smoke.Color = cs
		lp.smoke.Size = NumberSequence.new({ kp(0, 2), kp(1, 9) })
		lp.smoke.Transparency = NumberSequence.new({ kp(0, 1), kp(0.2, 1 - 0.55 * op), kp(1, 1) })
	end
end

local function setCharHidden(h)
	local ch = LocalPlayer.Character
	if not ch then return end
	for _, d in ipairs(ch:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = h and 1 or 0
		elseif d:IsA("Decal") then
			if h then
				if hiddenDecals[d] == nil then hiddenDecals[d] = d.Transparency end
				d.Transparency = 1
			elseif hiddenDecals[d] ~= nil then
				d.Transparency = hiddenDecals[d]
			end
		end
	end
	if not h then hiddenDecals = {} end
end

local function setGameUiHidden(h)
	gameUiHidden = h
	if h then
		hiddenGuis = {}
		pcall(function() coreWas = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.All) end)
		pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
		for _, g in ipairs(PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g.Enabled and string.sub(g.Name, 1, 11) ~= "PhotoStudio" then
				hiddenGuis[#hiddenGuis + 1] = g
				g.Enabled = false
			end
		end
	else
		for _, g in ipairs(hiddenGuis) do
			if g.Parent then g.Enabled = true end
		end
		hiddenGuis = {}
		pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, coreWas) end)
	end
end

local function updateOverlay()
	grid.Visible = S.grid and uiVisible and not capturing
	local v = S.vignette / 100
	for _, e in ipairs(vig) do
		e.frame.Visible = v > 0.001
		e.grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - v * 0.9), NumberSequenceKeypoint.new(1, 1) })
	end
	local c = S.chroma / 100
	for _, e in ipairs(fringe) do
		e.frame.Visible = c > 0.001
		e.grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - c * 0.55), NumberSequenceKeypoint.new(1, 1) })
	end
end

local function apply()
	if not active then return end
	applyEffects()
	for i = 1, NUM_SLOTS do applyLight(i) end
	if S.hideChar ~= charHidden then
		charHidden = S.hideChar
		setCharHidden(charHidden)
	end
	if S.hideGameUi ~= gameUiHidden then
		setGameUiHidden(S.hideGameUi)
	end
	updateOverlay()
end

local function applyFilter(idx)
	S.filter = idx
	for k, v in pairs(EFFECT_DEFAULTS) do S[k] = v end
	for k, v in pairs(FILTERS[idx][2]) do S[k] = v end
end

-- Gizmo da luz selecionada: cone + (opcional) setas de Mover / anéis de Girar, como no Studio
local AXES = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
local AXCOL = { Color3.fromRGB(255, 70, 70), Color3.fromRGB(90, 230, 90), Color3.fromRGB(80, 130, 255) }
local RING_SEG = 24

local function mkPart(shape)
	return new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Material = Enum.Material.Neon, Shape = shape or Enum.PartType.Block, Transparency = 0.25,
		Size = Vector3.new(0.1, 0.1, 0.1),
	}, nil)
end

local function buildGizmo()
	gizmo.folder = Instance.new("Folder")
	gizmo.folder.Name = "PS_Gizmo"
	gizmo.ball = mkPart(Enum.PartType.Ball)
	gizmo.ball.Parent = gizmo.folder
	gizmo.edges = {}
	for i = 1, 8 do
		gizmo.edges[i] = mkPart()
		gizmo.edges[i].Parent = gizmo.folder
	end
	gizmo.aim = mkPart(Enum.PartType.Ball)
	gizmo.aim.Color = Color3.fromRGB(255, 225, 90)
	gizmo.moveF = Instance.new("Folder")
	gizmo.shafts, gizmo.tips = {}, {}
	for a = 1, 3 do
		gizmo.shafts[a] = mkPart()
		gizmo.shafts[a].Parent = gizmo.moveF
		gizmo.tips[a] = mkPart(Enum.PartType.Ball)
		gizmo.tips[a].Parent = gizmo.moveF
	end
	gizmo.ringF = Instance.new("Folder")
	gizmo.rings = {}
	for a = 1, 3 do
		gizmo.rings[a] = {}
		for sIdx = 1, RING_SEG do
			gizmo.rings[a][sIdx] = mkPart()
			gizmo.rings[a][sIdx].Parent = gizmo.ringF
		end
	end
	gizmoShown = false
end

local function setParentIf(inst, parent)
	if inst.Parent ~= parent then inst.Parent = parent end
end

local function updateGizmo(slot)
	local show = slot ~= nil and active and uiVisible and not capturing and Ls[slot].on
	if show ~= gizmoShown then
		gizmoShown = show
		gizmo.folder.Parent = show and localFolder or nil
	end
	if not show then return end
	local L = Ls[slot]
	local cf, col = lightCFrame(L), lightColor(L)
	local pos = cf.Position
	local k = clamp((Camera.CFrame.Position - pos).Magnitude / 18, 0.35, 8)
	gizmo.ball.CFrame = cf
	gizmo.ball.Color = col
	gizmo.ball.Size = Vector3.new(0.8, 0.8, 0.8) * math.max(k, 0.6)

	-- cone (feixe externo e interno)
	local h = 8
	for set = 1, 2 do
		local ang = (set == 1) and L.outer or L.inner
		local r = math.min(h * math.tan(rad(math.min(ang, 170)) / 2), 30)
		for kk = 1, 4 do
			local t = (kk - 1) * math.pi / 2
			local pt = cf:PointToWorldSpace(Vector3.new(r * math.cos(t), r * math.sin(t), -h))
			local part = gizmo.edges[(set - 1) * 4 + kk]
			part.Size = Vector3.new(0.08, 0.08, (pt - pos).Magnitude)
			part.CFrame = CFrame.lookAt((pos + pt) / 2, pt)
			part.Color = col
			part.Transparency = (set == 1) and 0.25 or 0.65
		end
	end

	local mode = S.gizmoMode
	setParentIf(gizmo.moveF, (mode == 2) and gizmo.folder or nil)
	setParentIf(gizmo.ringF, (mode == 3) and gizmo.folder or nil)
	setParentIf(gizmo.aim, (mode > 1) and gizmo.folder or nil)

	if mode > 1 then
		gizmo.aim.CFrame = CFrame.new(pos + cf.LookVector * 8)
		gizmo.aim.Size = Vector3.new(0.9, 0.9, 0.9) * k
	end
	if mode == 2 then
		for a = 1, 3 do
			local dir = AXES[a]
			local up = (dir.Y ~= 0) and Vector3.xAxis or Vector3.yAxis
			local sh = gizmo.shafts[a]
			sh.Size = Vector3.new(0.14 * k, 0.14 * k, 6 * k)
			sh.CFrame = CFrame.lookAt(pos + dir * 3 * k, pos + dir * 6 * k, up)
			sh.Color = AXCOL[a]
			local tp = gizmo.tips[a]
			tp.Size = Vector3.new(0.9, 0.9, 0.9) * k
			tp.CFrame = CFrame.new(pos + dir * 6.4 * k)
			tp.Color = AXCOL[a]
		end
	elseif mode == 3 then
		local R = 5 * k
		local axes = { Vector3.yAxis, cf.RightVector, cf.LookVector }
		local cols = { AXCOL[2], AXCOL[1], AXCOL[3] }
		for a = 1, 3 do
			local n = axes[a]
			local u = (math.abs(n.Y) < 0.9) and n:Cross(Vector3.yAxis).Unit or n:Cross(Vector3.xAxis).Unit
			local v = n:Cross(u)
			local prev = pos + u * R
			for sIdx = 1, RING_SEG do
				local th = sIdx / RING_SEG * 2 * math.pi
				local nxt = pos + (u * math.cos(th) + v * math.sin(th)) * R
				local part = gizmo.rings[a][sIdx]
				part.Size = Vector3.new(0.12 * k, 0.12 * k, (nxt - prev).Magnitude * 1.03)
				part.CFrame = CFrame.lookAt((prev + nxt) / 2, nxt, n)
				part.Color = cols[a]
				prev = nxt
			end
		end
	end
end

------------------------------------------------------------------------
-- AÇÕES
------------------------------------------------------------------------
local refreshAll -- definido mais abaixo (depende das linhas da UI)
local setUiVisible
local setStudio

local function autoFocus()
	local cf = Camera.CFrame
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { localFolder }
	local res = Workspace:Raycast(cf.Position, cf.LookVector * 1000, params)
	if res then
		S.focus = clamp((res.Position - cf.Position).Magnitude, 0, 300)
		apply()
		if refreshAll then refreshAll() end
		toast(string.format("Foco: %.0f studs", S.focus))
	else
		toast("Nada para focar")
	end
end

local function resetCamera()
	S.roll, S.dof, S.aperture, S.focus = 0, false, 5.6, 30
	fc.fov, fc.fovT = 70, 70
	apply()
	if refreshAll then refreshAll() end
	toast("Câmera resetada")
end

local function restoreDefaults()
	resetState()
	for i = 1, NUM_SLOTS do
		destroyLight(i)
		Ls[i] = newLight()
	end
	fc.fov, fc.fovT = 70, 70
	apply()
	if refreshAll then refreshAll() end
	toast("Padrão restaurado")
end

local function currentSlot(tabs, idx)
	return tabs[idx] and tabs[idx].slot or nil
end

local TABS = {}

local function mouseRay()
	local m = UserInputService:GetMouseLocation()
	local r = Camera:ViewportPointToRay(m.X, m.Y)
	return r.Origin, r.Direction.Unit
end

-- parâmetro t no eixo (p0 + a*t) mais próximo do raio
local function axisParam(o, d, p0, a)
	local w = p0 - o
	local b = d:Dot(a)
	local den = 1 - b * b
	if den < 1e-4 then return nil end
	return (b * d:Dot(w) - a:Dot(w)) / den
end

local function planeHit(o, d, pt, n)
	local den = n:Dot(d)
	if math.abs(den) < 1e-4 then return nil end
	local t = n:Dot(pt - o) / den
	if t < 0 then return nil end
	return o + d * t
end

local function rayDistToSegment(o, d, p0, a, len)
	local t = axisParam(o, d, p0, a)
	if not t then return nil end
	local P = p0 + a * clamp(t, 0, len)
	local sDist = d:Dot(P - o)
	if sDist < 0 then return nil end
	return (o + d * sDist - P).Magnitude
end

local function rayDistToPoint(o, d, P)
	local sDist = d:Dot(P - o)
	if sDist < 0 then return nil end
	return (o + d * sDist - P).Magnitude
end

local function startGizmoDrag()
	local slot = TABS[tabIdx] and TABS[tabIdx].slot
	if not slot or S.gizmoMode <= 1 or not gizmoShown then return end
	local L = Ls[slot]
	local cf = lightCFrame(L)
	local pos = cf.Position
	local o, d = mouseRay()
	local k = clamp((Camera.CFrame.Position - pos).Magnitude / 18, 0.35, 8)
	local best, bestD = nil, math.huge
	local function consider(h, dist, tol)
		if dist and dist < tol and dist < bestD then
			bestD, best = dist, h
		end
	end
	consider({ kind = "aim" }, rayDistToPoint(o, d, pos + cf.LookVector * 8), 0.8 * k)
	if S.gizmoMode == 2 then
		consider({ kind = "center" }, rayDistToPoint(o, d, pos), 0.8 * k)
		for a = 1, 3 do
			consider({ kind = "axis", axis = AXES[a] }, rayDistToSegment(o, d, pos, AXES[a], 6.6 * k), 0.5 * k)
		end
	else
		local axes = { Vector3.yAxis, cf.RightVector, cf.LookVector }
		for a = 1, 3 do
			local hit = planeHit(o, d, pos, axes[a])
			if hit then
				consider({ kind = "ring", n = axes[a] }, math.abs((hit - pos).Magnitude - 5 * k), 0.5 * k)
			end
		end
	end
	if not best then return end
	gDrag = best
	gDrag.slot, gDrag.p0, gDrag.cf0 = slot, pos, cf
	local camLook = Camera.CFrame.LookVector
	if best.kind == "axis" then
		gDrag.t0 = axisParam(o, d, pos, best.axis) or 0
	elseif best.kind == "center" then
		local hit = planeHit(o, d, pos, camLook)
		gDrag.off = hit and (hit - pos) or Vector3.zero
	elseif best.kind == "aim" then
		local ap = pos + cf.LookVector * 8
		local hit = planeHit(o, d, ap, camLook)
		gDrag.ap = ap
		gDrag.off = hit and (hit - ap) or Vector3.zero
	elseif best.kind == "ring" then
		local hit = planeHit(o, d, pos, best.n)
		gDrag.v0 = hit and (hit - pos).Unit or nil
	end
end

local function updateGizmoDrag()
	local g = gDrag
	if not g then return end
	local L = Ls[g.slot]
	local o, d = mouseRay()
	local camLook = Camera.CFrame.LookVector
	local off = Vector3.new(L.ox, L.oy, L.oz)
	if g.kind == "axis" then
		local t = axisParam(o, d, g.p0, g.axis)
		if not t then return end
		L.base = g.p0 + g.axis * (t - g.t0) - off
	elseif g.kind == "center" then
		local hit = planeHit(o, d, g.p0, camLook)
		if not hit then return end
		L.base = hit - g.off - off
	elseif g.kind == "aim" then
		local hit = planeHit(o, d, g.ap, camLook)
		if not hit then return end
		local dir = hit - g.off - g.p0
		if dir.Magnitude < 0.01 then return end
		dir = dir.Unit
		L.pitch = math.deg(math.asin(clamp(dir.Y, -1, 1)))
		L.yaw = math.deg(math.atan2(-dir.X, -dir.Z))
	elseif g.kind == "ring" then
		if not g.v0 then return end
		local hit = planeHit(o, d, g.p0, g.n)
		if not hit then return end
		local v1 = hit - g.p0
		if v1.Magnitude < 0.01 then return end
		v1 = v1.Unit
		local ang = math.atan2(g.n:Dot(g.v0:Cross(v1)), g.v0:Dot(v1))
		local rot = CFrame.fromAxisAngle(g.n, ang) * (g.cf0 - g.cf0.Position)
		local x, y, z = rot:ToEulerAnglesYXZ()
		L.pitch, L.yaw, L.roll = math.deg(x), math.deg(y), math.deg(z)
	end
	applyLight(g.slot)
end

local function snapSelected()
	local slot = currentSlot(TABS, tabIdx)
	if not slot then toast("Abra a aba de um SLOT de luz") return end
	Ls[slot].on = true
	snapLight(slot)
	apply()
	if refreshAll then refreshAll() end
	toast("Luz encaixada na câmera")
end

local function savePhoto()
	if capturing then return end
	capturing = true
	uiGui.Enabled = false
	updateOverlay()
	task.wait(0.15)
	local ok = false
	if CaptureService then
		ok = pcall(function()
			CaptureService:CaptureScreenshot(function(contentId)
				pcall(function()
					CaptureService:PromptSaveCapturesToGallery({ contentId }, function() end)
				end)
			end)
		end)
	end
	task.wait(0.35)
	flash.BackgroundTransparency = 0.1
	TweenService:Create(flash, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
	capturing = false
	if active then
		uiGui.Enabled = uiVisible
		updateOverlay()
	end
	toast(ok and "Foto capturada!" or "Não foi possível capturar. Use a tecla de captura do Roblox.")
end

setUiVisible = function(v)
	uiVisible = v
	uiGui.Enabled = active and v
	UserInputService.MouseIconEnabled = v
	updateOverlay()
end

------------------------------------------------------------------------
-- LINHAS DA UI
------------------------------------------------------------------------
local function selectRow(r)
	if selectedRow and selectedRow.frame.Parent then selectedRow.setSelected(false) end
	selectedRow = r
	if not r then descLabel.Text = "" return end
	r.setSelected(true)
	descLabel.Text = r.def.desc or ""
	task.defer(function()
		if not r.frame.Parent then return end
		local s = panelScale.Scale
		local top = (r.frame.AbsolutePosition.Y - scroll.AbsolutePosition.Y) / s + scroll.CanvasPosition.Y
		local bottom = top + r.frame.AbsoluteSize.Y / s
		local view = scroll.AbsoluteSize.Y / s
		if top < scroll.CanvasPosition.Y then
			scroll.CanvasPosition = Vector2.new(0, top)
		elseif bottom > scroll.CanvasPosition.Y + view then
			scroll.CanvasPosition = Vector2.new(0, bottom - view)
		end
	end)
end

local function makeRow(def, order)
	local r = { def = def }
	local frame = new("Frame", { Name = "Row", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, ROW_H), LayoutOrder = order }, scroll)
	r.frame = frame
	r.bg = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.sel, BackgroundTransparency = 1, BorderSizePixel = 0 }, frame)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, r.bg)
	r.div = new("Frame", { Position = UDim2.new(0, 12, 1, -1), Size = UDim2.new(1, -24, 0, 1), BackgroundColor3 = C.white, BackgroundTransparency = 0.88, BorderSizePixel = 0 }, frame)
	r.label = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.62, -12, 0, ROW_H),
		Font = FONT, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.text,
		Text = def.label, TextTruncate = Enum.TextTruncate.AtEnd,
	}, frame)
	r.value = new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(0.5, -12, 0, ROW_H),
		Font = FONT, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.text, Text = "",
	}, frame)
	r.hit = new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 1, AutoButtonColor = false }, frame)

	if def.kind == "toggle" then
		r.pill = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, (ROW_H - 18) / 2), Size = UDim2.fromOffset(36, 18), BorderSizePixel = 0 }, frame)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, r.pill)
		r.knob = new("Frame", { Size = UDim2.fromOffset(14, 14), BackgroundColor3 = C.white, BorderSizePixel = 0 }, r.pill)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, r.knob)
	end

	r.extra = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, ROW_H - 4), Size = UDim2.new(1, 0, 0, EXTRA_H), Visible = false }, frame)
	if def.kind == "slider" then
		r.track = new("Frame", { Position = UDim2.new(0, 12, 0, 8), Size = UDim2.new(1, -24, 0, 4), BackgroundColor3 = Color3.fromRGB(150, 150, 180), BackgroundTransparency = 0.3, BorderSizePixel = 0 }, r.extra)
		r.fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.accent, BorderSizePixel = 0 }, r.track)
		r.handle = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(5, 16), BackgroundColor3 = Color3.fromRGB(35, 30, 60), BorderSizePixel = 0 }, r.track)
		new("UIStroke", { Color = C.accent, Thickness = 1.5 }, r.handle)
	elseif def.kind == "list" then
		r.opt = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.55, 0, 0, 20), Font = FONT_B, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.selText, Text = "" }, r.extra)
		r.cnt = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.new(0.55, 0, 0, 0), Size = UDim2.new(0.45, -60, 0, 20), Font = FONT, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.selText, Text = "" }, r.extra)
		r.prev = new("TextButton", { Position = UDim2.new(1, -54, 0, 0), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Font = FONT_B, TextSize = 20, Text = "‹", TextColor3 = C.selText, ZIndex = 3 }, r.extra)
		r.next = new("TextButton", { Position = UDim2.new(1, -28, 0, 0), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Font = FONT_B, TextSize = 20, Text = "›", TextColor3 = C.selText, ZIndex = 3 }, r.extra)
		local function step(dir)
			local n = #def.options
			def.set(((def.get() - 1 + dir) % n) + 1)
			r.update()
		end
		r.prev.MouseButton1Click:Connect(function() selectRow(r) step(-1) end)
		r.next.MouseButton1Click:Connect(function() selectRow(r) step(1) end)
	end

	function r.update(v)
		local d = def
		if d.kind == "slider" then
			if v == nil then v = d.get() end
			r.value.Text = string.format(d.fmt, d.step >= 1 and math.round(v) or v)
			local a = clamp((v - d.min) / (d.max - d.min), 0, 1)
			r.fill.Size = UDim2.fromScale(a, 1)
			r.handle.Position = UDim2.fromScale(a, 0.5)
		elseif d.kind == "toggle" then
			local on = d.get()
			r.pill.BackgroundColor3 = on and C.accent or C.off
			r.knob.AnchorPoint = Vector2.new(on and 1 or 0, 0.5)
			r.knob.Position = UDim2.new(on and 1 or 0, on and -2 or 2, 0.5, 0)
		elseif d.kind == "list" then
			local i = d.get()
			r.value.Text = d.options[i]
			r.opt.Text = d.options[i]
			r.cnt.Text = i .. " / " .. #d.options
		else
			r.value.Text = "›"
		end
	end

	function r.setSelected(sel)
		local hasExtra = def.kind == "slider" or def.kind == "list"
		frame.Size = UDim2.new(1, 0, 0, ROW_H + ((sel and hasExtra) and EXTRA_H or 0))
		r.bg.BackgroundTransparency = sel and 0 or 1
		r.div.Visible = not sel
		r.extra.Visible = sel and hasExtra
		local col = sel and C.selText or C.text
		r.label.TextColor3 = col
		r.value.TextColor3 = col
	end

	r.hit.MouseButton1Down:Connect(function()
		local wasSel = selectedRow == r
		selectRow(r)
		local d = def
		if d.kind == "toggle" then
			d.set(not d.get())
			r.update()
		elseif d.kind == "button" then
			d.onClick()
		elseif d.kind == "list" then
			if wasSel then
				d.set((d.get() % #d.options) + 1)
				r.update()
			end
		elseif d.kind == "slider" and wasSel then
			dragging = r
		end
	end)

	r.update()
	return r
end

local function slider(label, min, max, step, fmt, get, set, desc, live)
	return { kind = "slider", label = label, min = min, max = max, step = step, fmt = fmt, get = get, set = set, desc = desc, live = live }
end
local function toggle(label, get, set, desc) return { kind = "toggle", label = label, get = get, set = set, desc = desc } end
local function list(label, options, get, set, desc) return { kind = "list", label = label, options = options, get = get, set = set, desc = desc } end
local function button(label, fn, desc) return { kind = "button", label = label, onClick = fn, desc = desc } end

local function fxSlider(key, label, min, max, step, fmt, desc)
	return slider(label, min, max, step, fmt, function() return S[key] end, function(v) S[key] = v apply() end, desc)
end

local function lightSlider(i, key, label, min, max, step, fmt, desc, after)
	return slider(label, min, max, step, fmt, function() return Ls[i][key] end, function(v)
		Ls[i][key] = v
		if after then after(Ls[i]) end
		apply()
		if after and refreshAll then refreshAll() end
	end, desc)
end

local function cameraRows()
	return {
		toggle("Grade", function() return S.grid end, function(v) S.grid = v apply() end, "Mostra a grade de composição (regra dos terços)."),
		slider("Inclinação (Roll)", -180, 180, 1, "%.0f°", function() return S.roll end, function(v) S.roll = v apply() end, "Gira a imagem no próprio eixo (Z / C também).", true),
		list("Proporção", ASPECT_NAMES, function() return S.aspect end, function(i) S.aspect = i apply() end, "A altura e a largura da imagem."),
		slider("Campo de visão", 5, 120, 0.1, "%.1f°", function() return fc.fov end, function(v) fc.fov = clamp(v, 1, 120) fc.fovT = fc.fov end, "Abertura da lente. Menor = mais zoom (roda do mouse também).", true),
		toggle("Profundidade de campo", function() return S.dof end, function(v) S.dof = v apply() end, "Desfoca o que está fora da distância de foco."),
		slider("Abertura", 1.4, 22, 0.1, "ƒ/%.1f", function() return S.aperture end, function(v) S.aperture = v apply() end, "Quantidade de desfoque. Número menor = mais desfoque."),
		slider("Distância do foco", 0, 300, 1, "%.0f studs", function() return S.focus end, function(v) S.focus = v apply() end, "Distância em que a imagem fica nítida."),
		button("Foco automático (F)", autoFocus, "Foca no que está no centro da tela."),
		toggle("Ocultar personagem", function() return S.hideChar end, function(v) S.hideChar = v apply() end, "Esconde seu personagem para a foto."),
		toggle("Ocultar UI do jogo", function() return S.hideGameUi end, function(v) S.hideGameUi = v apply() end, "Esconde a interface do jogo (chat, vida, menus)."),
		button("Resetar câmera", resetCamera, "Volta roll, FOV e foco ao padrão."),
	}
end

local function effectsRows()
	return {
		list("Filtro", FILTER_NAMES, function() return S.filter end, function(i) applyFilter(i) apply() refreshAll() end, "Aplica um conjunto pronto de ajustes de cor."),
		fxSlider("exposure", "Exposição", -3, 3, 0.1, "%+.1f EV", "A quantidade total de luz que chega à câmera."),
		fxSlider("brightness", "Brilho", -100, 100, 1, "%+.0f%%", "Clareia ou escurece a imagem inteira."),
		fxSlider("contrast", "Contraste", -100, 100, 1, "%+.0f%%", "A diferença entre claros e escuros."),
		fxSlider("saturation", "Saturação", -100, 100, 1, "%+.0f%%", "A intensidade das cores. -100% = preto e branco."),
		fxSlider("highlights", "Realces", 0, 100, 1, "%.0f%%", "O brilho das partes mais claras (luz do sol)."),
		fxSlider("shadows", "Sombras", 0, 100, 1, "%.0f%%", "O quanto as áreas escuras são clareadas (luz ambiente)."),
		fxSlider("gamma", "Gama", 0, 100, 1, "%.0f%%", "Ajusta os tons médios da imagem."),
		fxSlider("temperature", "Temperatura", -100, 100, 1, "%+.0f", "Frio (azul) ou quente (laranja)."),
		fxSlider("tint", "Matiz", -100, 100, 1, "%+.0f", "Desloca entre verde e magenta."),
		fxSlider("bloom", "Bloom", 0, 100, 1, "%.0f%%", "A intensidade do brilho em volta das áreas claras."),
		fxSlider("flare", "Reflexo de lente", 0, 100, 1, "%.0f%%", "Raios e reflexos de luz da lente."),
		fxSlider("chroma", "Aberração cromática", 0, 100, 1, "%.0f%%", "Franjas de cor nas bordas da imagem."),
		fxSlider("vignette", "Vinheta", 0, 100, 1, "%.0f%%", "Escurece as bordas da imagem."),
		slider("Hora do dia", 0, 24, 0.1, "%.1f h", function() return S.clock or Lighting.ClockTime end, function(v) S.clock = v apply() end, "Muda a hora do dia do mundo (só para você)."),
	}
end

local function slotRows(i)
	local function lightToggle(key, label, desc)
		return toggle(label, function() return Ls[i][key] end, function(v) Ls[i][key] = v apply() end, desc)
	end
	return {
		list("Predefinição", PRESET_NAMES, function() return Ls[i].preset end, function(idx) setPreset(Ls[i], idx) apply() refreshAll() end, "Tipo de luz. Define intensidade, ângulos e cor iniciais."),
		toggle("Visibilidade", function() return Ls[i].on end, function(v) Ls[i].on = v apply() end, "Liga ou desliga esta luz."),
		list("Arrastar luz no mundo", GIZMO_MODES, function() return S.gizmoMode end, function(idx) S.gizmoMode = idx end, "Como no Studio: Mover = setas, Girar = anéis, bolinha amarela = apontar. Arraste com o botão esquerdo."),
		lightSlider(i, "intensity", "Intensidade", 0, 100, 1, "%.0f%%", "A força da luz."),
		lightSlider(i, "inner", "Ângulo do feixe interno", 1, 179, 1, "%.0f°", "O alcance da luz interna (núcleo forte).", function(L) if L.outer < L.inner then L.outer = L.inner end end),
		lightSlider(i, "outer", "Ângulo do feixe externo", 1, 180, 1, "%.0f°", "O alcance da luz externa (borda suave).", function(L) if L.inner > L.outer then L.inner = L.outer end end),
		lightSlider(i, "range", "Alcance", 5, 60, 1, "%.0f studs", "Distância máxima que a luz alcança."),
		lightSlider(i, "hue", "Cor (matiz)", 0, 360, 1, "%.0f°", "A cor da luz."),
		lightSlider(i, "sat", "Cor (saturação)", 0, 100, 1, "%.0f%%", "0% = luz branca."),
		lightSlider(i, "yaw", "Rotação", -180, 180, 1, "%.0f°", "Direção horizontal da luz."),
		lightSlider(i, "pitch", "Inclinação da luz", -90, 90, 1, "%.0f°", "Aponta a luz para cima ou para baixo."),
		lightSlider(i, "ox", "Mover X", -40, 40, 0.5, "%+.1f", "Move a luz no eixo X do mundo."),
		lightSlider(i, "oy", "Mover Y (altura)", -40, 40, 0.5, "%+.1f", "Move a luz para cima ou para baixo."),
		lightSlider(i, "oz", "Mover Z", -40, 40, 0.5, "%+.1f", "Move a luz no eixo Z do mundo."),
		lightSlider(i, "roll", "Giro (roll)", -180, 180, 1, "%.0f°", "Gira a luz no próprio eixo (útil para painéis e formatos)."),
		list("Formato da luz", SHAPE_NAMES, function() return Ls[i].shape end, function(idx) Ls[i].shape = idx apply() end, "Formato geométrico: vários pontos de luz desenham o formato nos brilhos de superfícies lisas, como a lataria."),
		lightSlider(i, "size", "Tamanho do formato", 1, 20, 0.5, "%.1f studs", "Tamanho do formato (não afeta o Spot padrão)."),
		lightToggle("vis", "Mostrar luminária", "Mostra a peça neon do formato na cena (aparece na foto)."),
		lightToggle("fxBeam", "Raio de luz", "Feixe de luz visível saindo da luminária."),
		lightToggle("fxStreak", "Rastro borrado", "Rastro suave e desfocado, como luz na fumaça."),
		lightToggle("fxBloom", "Bloom na luz", "Brilho difuso em volta da fonte de luz."),
		lightToggle("fxSmoke", "Fumaça / névoa", "Partículas de fumaça iluminadas na direção da luz."),
		lightSlider(i, "fxAmt", "Intensidade dos efeitos", 0, 100, 1, "%.0f%%", "Força do raio, rastro, bloom e fumaça."),
		button("Encaixar na câmera (Enter)", snapSelected, "Coloca a luz na posição e direção da câmera."),
	}
end

TABS[1] = { name = "CÂMERA", icon = "📷", rows = cameraRows }
TABS[2] = { name = "EFEITOS", icon = "✨", rows = effectsRows }
for i = 1, NUM_SLOTS do
	TABS[#TABS + 1] = { name = "SLOT " .. i, icon = "💡" .. i, rows = function() return slotRows(i) end, slot = i }
end

local tabBtns = {}
for i, tab in ipairs(TABS) do
	local b = new("TextButton", {
		Size = UDim2.new(1 / #TABS, 0, 1, 0), BackgroundTransparency = 1, Text = tab.icon,
		Font = FONT_B, TextSize = 17, TextColor3 = C.dim, AutoButtonColor = false, LayoutOrder = i,
	}, tabBar)
	local u = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(0.7, 0, 0, 3), BackgroundColor3 = C.white, BorderSizePixel = 0, Visible = false }, b)
	tabBtns[i] = { b = b, u = u }
end

local function loadTab(i)
	tabIdx = clamp(i, 1, #TABS)
	for _, r in ipairs(rowObjs) do r.frame:Destroy() end
	rowObjs, selectedRow, dragging = {}, nil, nil
	title.Text = TABS[tabIdx].name
	for k, d in ipairs(TABS[tabIdx].rows()) do
		rowObjs[#rowObjs + 1] = makeRow(d, k)
	end
	for k, t in ipairs(tabBtns) do
		t.u.Visible = k == tabIdx
		t.b.TextColor3 = k == tabIdx and C.white or C.dim
	end
	scroll.CanvasPosition = Vector2.new(0, 0)
	selectRow(rowObjs[1])
end

for i, t in ipairs(tabBtns) do
	t.b.MouseButton1Click:Connect(function() loadTab(i) end)
end

refreshAll = function()
	for _, r in ipairs(rowObjs) do
		if r.frame.Parent then r.update() end
	end
end

-- Prompts clicáveis
local PROMPTS = {
	{ "OCULTAR UI", "F2", function() setUiVisible(not uiVisible) end },
	{ "FOCO AUTOMÁTICO", "F", autoFocus },
	{ "ABA ANTERIOR / PRÓXIMA", "PgUp/PgDn", function() end },
	{ "ENCAIXAR LUZ NA CÂMERA", "Enter", snapSelected },
	{ "RESETAR CÂMERA", "Backspace", resetCamera },
	{ "RESTAURAR PADRÃO", "Delete", restoreDefaults },
	{ "SALVAR FOTO", "P", savePhoto },
	{ "SAIR", "F3", function() if setStudio then setStudio(false) end end },
}
for i, p in ipairs(PROMPTS) do
	local btn = new("TextButton", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, LayoutOrder = i }, promptFrame)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, btn)
	new("TextLabel", {
		LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), BackgroundTransparency = 1,
		Font = FONT_B, TextSize = 14, TextColor3 = C.white, TextStrokeTransparency = 0.5, Text = p[1],
	}, btn)
	local chip = new("TextLabel", {
		LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), BackgroundColor3 = C.black,
		BackgroundTransparency = 0.35, Font = FONT_B, TextSize = 12, TextColor3 = C.white, Text = p[2],
	}, btn)
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, chip)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, chip)
	btn.MouseButton1Click:Connect(p[3])
end

------------------------------------------------------------------------
-- LOOP (depois do Freecam atualizar a câmera)
------------------------------------------------------------------------
local lastLive = 0

local SINK_KEYS = {
	Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Q, Enum.KeyCode.E,
	Enum.KeyCode.Space, Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right,
	Enum.KeyCode.Z, Enum.KeyCode.C, Enum.KeyCode.LeftShift, Enum.KeyCode.LeftControl,
}

local function freecamStep(dt)
	dt = math.min(dt, 0.1)
	if Camera.CameraType ~= Enum.CameraType.Scriptable then
		Camera.CameraType = Enum.CameraType.Scriptable
	end
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local function down(k) return (not typing) and UserInputService:IsKeyDown(k) end
	local function n(b) return b and 1 or 0 end

	-- Rotação (botão direito)
	local rmb = (not typing) and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	local target = Vector2.zero
	if rmb then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		target = UserInputService:GetMouseDelta() * (0.0035 * (fc.fov / 70))
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	fc.rv = fc.rv + (target - fc.rv) * (1 - math.exp(-30 * dt))
	fc.yaw = fc.yaw - fc.rv.X
	fc.pitch = clamp(fc.pitch - fc.rv.Y, -rad(89), rad(89))

	-- Movimento
	local mv = Vector3.new(
		n(down(Enum.KeyCode.D)) - n(down(Enum.KeyCode.A)),
		n(down(Enum.KeyCode.E)) - n(down(Enum.KeyCode.Q)),
		n(down(Enum.KeyCode.S)) - n(down(Enum.KeyCode.W))
	)
	fc.speed = clamp(fc.speed + dt * (n(down(Enum.KeyCode.Up)) - n(down(Enum.KeyCode.Down))) * 0.75, 0.01, 4)
	local mult = (down(Enum.KeyCode.LeftShift) and 0.25 or 1) * (down(Enum.KeyCode.LeftControl) and 3 or 1)
	fc.vel = fc.vel:Lerp(mv, 1 - math.exp(-8 * dt))
	local rot = CFrame.fromEulerAnglesYXZ(fc.pitch, fc.yaw, 0)
	local move = rot:VectorToWorldSpace(Vector3.new(fc.vel.X, 0, fc.vel.Z)) + Vector3.new(0, fc.vel.Y, 0)
	fc.pos = fc.pos + move * 64 * fc.speed * mult * dt

	-- Inclinação (Z / C)
	local rollIn = n(down(Enum.KeyCode.C)) - n(down(Enum.KeyCode.Z))
	if rollIn ~= 0 then S.roll = clamp(S.roll + rollIn * 45 * dt, -180, 180) end

	Camera.CFrame = CFrame.new(fc.pos) * rot * CFrame.Angles(0, 0, -rad(S.roll))
	Camera.Focus = CFrame.new(fc.pos) * rot
	-- zoom suave: o FOV persegue o alvo (a roda só muda o alvo)
	fc.fov = fc.fov + (fc.fovT - fc.fov) * (1 - math.exp(-9 * dt))
	Camera.FieldOfView = fc.fov
	UserInputService.MouseIconEnabled = uiVisible
end

local function updateRect()
	local sz = root.AbsoluteSize
	if sz.X < 1 or sz.Y < 1 then return end
	local key = sz.X .. "," .. sz.Y .. "," .. S.aspect
	if key == lastRectKey then return end
	lastRectKey = key
	local asp = ASPECTS[S.aspect][2]
	local w, h = sz.X, sz.Y
	if asp then
		if asp >= sz.X / sz.Y then h = w / asp else w = h * asp end
	end
	rect.Size = UDim2.fromOffset(w, h)
	local bx, by = (sz.X - w) / 2, (sz.Y - h) / 2
	bars[1].Size, bars[1].Position = UDim2.fromOffset(sz.X, by), UDim2.fromOffset(0, 0)
	bars[2].Size, bars[2].Position = UDim2.fromOffset(sz.X, by), UDim2.fromOffset(0, sz.Y - by)
	bars[3].Size, bars[3].Position = UDim2.fromOffset(bx, sz.Y), UDim2.fromOffset(0, 0)
	bars[4].Size, bars[4].Position = UDim2.fromOffset(bx, sz.Y), UDim2.fromOffset(sz.X - bx, 0)
	local s = clamp(sz.Y / 1000, 0.55, 1.25)
	panelScale.Scale = s
	promptScale.Scale = s
end

local function postStep(dt)
	freecamStep(dt)

	updateRect()

	if dragging and dragging.track and dragging.frame.Parent then
		local d = dragging.def
		local track = dragging.track
		local mx = UserInputService:GetMouseLocation().X
		local a = clamp((mx - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		local v = d.min + a * (d.max - d.min)
		v = clamp(math.floor(v / d.step + 0.5) * d.step, d.min, d.max)
		if v ~= dragging.last then
			dragging.last = v
			d.set(v)
			dragging.update(v)
		end
	end

	updateGizmoDrag()
	updateGizmo(currentSlot(TABS, tabIdx))

	local now = os.clock()
	if now - lastLive > 0.2 then
		lastLive = now
		for _, r in ipairs(rowObjs) do
			if r.def.live and dragging ~= r and r.frame.Parent then r.update() end
		end
	end
end

------------------------------------------------------------------------
-- ENTRAR / SAIR
------------------------------------------------------------------------
local function enable()
	active, capturing = true, false
	Camera = Workspace.CurrentCamera or Camera
	camSaved = { type = Camera.CameraType, fov = Camera.FieldOfView, icon = UserInputService.MouseIconEnabled }
	do
		local x, y = Camera.CFrame:ToEulerAnglesYXZ()
		fc.pitch, fc.yaw = x, y
	end
	fc.pos, fc.fov = Camera.CFrame.Position, Camera.FieldOfView
	fc.fovT = fc.fov
	fc.vel, fc.rv = Vector3.zero, Vector2.zero
	Camera.CameraType = Enum.CameraType.Scriptable
	pcall(function()
		ContextActionService:BindActionAtPriority("PhotoStudioSink", function()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, unpack(SINK_KEYS))
	end)
	captureOriginals()
	localFolder = new("Folder", { Name = "PS_Local" }, Camera)
	buildFx()
	buildGizmo()
	lastRectKey = nil
	frameGui.Enabled = true
	uiVisible = true
	uiGui.Enabled = true
	UserInputService.MouseIconEnabled = true
	charHidden = false
	loadTab(tabIdx)
	apply()
	RunService:BindToRenderStep("PhotoStudioPost", Enum.RenderPriority.Camera.Value + 1, postStep)
end

local function disable()
	active, dragging = false, nil
	pcall(function() RunService:UnbindFromRenderStep("PhotoStudioPost") end)
	frameGui.Enabled = false
	uiGui.Enabled = false
	overPanel = false
	pcall(function() ContextActionService:UnbindAction("PhotoStudioSink") end)
	if gameUiHidden then setGameUiHidden(false) end
	if camSaved then
		Camera.CameraType = camSaved.type
		Camera.FieldOfView = camSaved.fov
		UserInputService.MouseIconEnabled = camSaved.icon
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		camSaved = nil
	end
	if charHidden then setCharHidden(false) charHidden = false end
	for i = 1, NUM_SLOTS do destroyLight(i) end
	for _, e in pairs(fx) do e:Destroy() end
	fx = {}
	if gizmo.folder then gizmo.folder:Destroy() end
	gizmo = {}
	if localFolder then localFolder:Destroy() localFolder = nil end
	if orig.Brightness then
		Lighting.Brightness = orig.Brightness
		Lighting.Ambient = orig.Ambient
		Lighting.OutdoorAmbient = orig.OutdoorAmbient
		Lighting.ExposureCompensation = orig.Exposure
		if S.clock then Lighting.ClockTime = orig.ClockTime end
	end
end

setStudio = function(on)
	if on and not active then
		enable()
	elseif not on and active then
		disable()
	end
end

------------------------------------------------------------------------
-- ENTRADAS
------------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input, gp)
	if not alive then return end
	if not gp and input.KeyCode == Enum.KeyCode.F3 then
		setStudio(not active)
		return
	end
	if not active then return end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if not gp then startGizmoDrag() end
		return
	end
	if gp then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.F2 then
		setUiVisible(not uiVisible)
	elseif k == Enum.KeyCode.F then
		autoFocus()
	elseif k == Enum.KeyCode.P then
		savePhoto()
	elseif k == Enum.KeyCode.PageUp then
		loadTab(tabIdx == 1 and #TABS or tabIdx - 1)
	elseif k == Enum.KeyCode.PageDown then
		loadTab(tabIdx == #TABS and 1 or tabIdx + 1)
	elseif k == Enum.KeyCode.Backspace then
		resetCamera()
	elseif k == Enum.KeyCode.Delete then
		restoreDefaults()
	elseif k == Enum.KeyCode.Return then
		snapSelected()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if not alive then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if dragging then dragging.last = nil end
		dragging = nil
		if gDrag then
			gDrag = nil
			refreshAll()
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		if active then UserInputService.MouseBehavior = Enum.MouseBehavior.Default end
	end
end)

UserInputService.InputChanged:Connect(function(input, gp)
	if not alive or not active then return end
	if input.UserInputType == Enum.UserInputType.MouseWheel and not gp and not overPanel then
		fc.fovT = clamp(fc.fovT * (1 - 0.1 * input.Position.Z), 5, 120)
	end
end)

env.__PhotoStudioCleanup = function()
	alive = false
	if active then disable() end
	frameGui:Destroy()
	uiGui:Destroy()
end

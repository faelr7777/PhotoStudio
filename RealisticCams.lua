--!nonstrict
--[[
================================================================================
  REALISTICSCAMS v2  -  Câmera realista + Drone FPV + Filtro de gravação
  100% visual: só mexe na câmera do SEU cliente (não altera física/dinheiro do jogo).

  F3 (configurável) abre/fecha o menu.  Tudo pode ser remapeado na aba "Teclas".

  ESTADOS (mutuamente exclusivos, controlados por um único controlador):
    Padrão       -> câmera normal do Roblox
    1ª Pessoa    -> câmera realista (a pé / veículo)
    Drone        -> drone (Normal / FPV / FPV Pro) - pausa a câmera realista
  Ao desligar o drone, o script devolve CameraType, CameraSubject e FOV.
  Ao ligar a 1ª pessoa com o drone ativo, o drone é encerrado primeiro.

  NOVO NA v2 (teclas padrão, todas remapeáveis na aba Teclas):
    0 = liga/desliga Path Mode | 1-9 = vai para a cena | J / L = cena anterior / próxima
    B = adiciona ponto na câmera atual | U = toca/para a rota
    X = Freecam (Shift = turbo, Ctrl = lento) | Z = Rig no carro | ; = Dolly zoom
    Home = drone volta para casa | C = olhar para trás | End = PÂNICO (desliga tudo)

  LOGO: já vem embutida no script (gravada sozinha na pasta workspace do executor).
  Para trocar, salve outra imagem como RealisticsCams_logo.png (ou .jpg) na mesma pasta.
================================================================================
]]

local env = (getgenv and getgenv()) or _G
for _, name in ipairs({ "RealisticsCams", "RealisticCam", "FPVDrone" }) do
	if env[name] and env[name].Destroy then pcall(env[name].Destroy) end
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local clamp, exp, rad, abs, sign = math.clamp, math.exp, math.rad, math.abs, math.sign

local conns = {}
local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(conns, c)
	return c
end

local function mk(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local function guiParent()
	if gethui then
		local ok, h = pcall(gethui)
		if ok and h then return h end
	end
	local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok2 and cg then return cg end
	return LocalPlayer:WaitForChild("PlayerGui")
end
local function parentGui(g)
	local ok = pcall(function() g.Parent = guiParent() end)
	if not ok or not g.Parent then g.Parent = LocalPlayer:WaitForChild("PlayerGui") end
end

------------------------------------------------------------------------
-- CONFIGURAÇÕES
------------------------------------------------------------------------
local DEFAULTS = {
	-- geral
	Enabled = true, FirstPerson = true, Splash = true,
	MenuScale = 1, MenuAccent = 1, MenuAlpha = 0.04,

	-- a pé
	Height = 0, FOV = 80, FOVBoost = 12,
	StepIntensity = 1, StepSpeed = 1, Sway = 1, Roll = 1, Landing = 1, Breath = 1,
	SmoothBob = 0.5, SmoothRoll = 0.5, SmoothFOV = 0.6, SmoothHeight = 0.5,

	-- veículo
	VEnabled = true, VLookTurn = 1, VMaxYaw = 12, VLean = 1, VMaxRoll = 5, VHeadSway = 1,
	VPitchAccel = 1, VBump = 1, VBumpStiff = 140, VVibration = 1, VRoadNoise = 1, VSpeedShake = 1,
	VFOV = 85, VFOVBoost = 15, VFOVSpeed = 150, VHeadX = 0, VHeadY = 0, VHeadZ = 0,
	VSmoothLook = 0.55, VSmoothLean = 0.6, VSmoothG = 0.6, VSmoothVib = 0.3,

	-- drone
	DType = "FPV", DFOV = 110, DSpeedFOV = 0.06, DTilt = 30, DGimbal = 0, DSmooth = 0.25,
	DVibration = 1, DCrash = 1, DPower = 4.5, DAccel = 1, DLinDrag = 0.25, DQuadDrag = 0.02,
	DMotor = 20, DRadius = 1.2, DBounce = 0.25, DCollisions = true,
	DRatePitch = 650, DRateRoll = 650, DRateYaw = 380, DExpo = 0.55, DYawK = 1, DTiltK = 1,
	DTurnAssist = 0.7, DMaxBank = 45, DAutoLevel = 0.6, DReverse = true, DReverseAmt = 0.6,
	DNormalAngle = 32, DLevelSpeed = 12, DClimb = 40, DMouse = true, DMouseSens = 0.045,
	DClassic = false, DSpawn = 10,
	DFollowDist = 18, DFollowHeight = 6, DFollowLag = 0.5,
	DOrbitRadius = 22, DOrbitHeight = 8, DOrbitSpeed = 0.35,

	-- filtro de gravação
	FEnabled = true, FAlsoFP = false, FColorIdx = 1, FSize = 1, FLineAlpha = 0.9,
	FGrid = true, FGridAlpha = 0.5, FCorners = true, FCross = true, FRec = true,
	FBattery = true, FBatMin = 12, FSignal = true, FHorizon = true, FTelemetry = true,
	FExposure = true, FVignette = 0.45, FNoise = 1,
	FGrade = true, FSat = 0.1, FContrast = 0.08, FBright = 0,
	FExpText = "ISO 100  |  1/120  |  EV 0.0  |  WB AUTO",
	FResText = "4K  60fps",

	-- olhar para trás
	VBackAngle = 180, VBackSmooth = 0.4, VBackX = 0, VBackY = 0.05, VBackZ = 0.35, VBackPitch = 0, VBackHold = true, VBackFoot = true,
	-- drone extras
	DFollowHeading = false, DFailsafe = false,
	-- path
	PTransition = 1.2, PSpeed = 40, PLoop = false, PEase = false, PLook = false, PLookSmooth = 0.5, PShake = 0, PSink = true,
	-- freecam
	XSpeed = 40, XBoost = 3, XSlow = 0.25, XSmoothMove = 0.6, XLook = 1, XSmoothLook = 0.5, XInvertY = false, XLevel = true,
	XRollSpeed = 60, XFOV = 70, XSpeedFOV = 0, XHandheld = 0, XCollide = false, XLock = false,
	-- rig no carro
	ZX = 0, ZY = 2.4, ZZ = -2.5, ZPitch = -3, ZYaw = 0, ZFOV = 85, ZFOVBoost = 10, ZSmooth = 0.2, ZShake = 1,
	-- efeitos de vídeo
	FxEnabled = false, FxBars = false, FxBarIdx = 3, FxBarAlpha = 1, FxPhone = false, FxPhoneIdx = 1, FxPhoneUI = true,
	FxPhoneGrid = true, FxPhoneDim = 0.75, FxBloom = false, FxBloomInt = 0.4, FxBloomSize = 24, FxBloomThr = 0.9,
	FxSun = false, FxSunInt = 0.12, FxDof = false, FxDofFar = 0.4, FxDofNear = 0.1, FxDofDist = 60, FxDofRadius = 40,
	FxBlur = 0, FxMotion = 0, FxPhotoSec = 5,
	-- atalhos / perfis
	AutoProfile = false,
}
local S = {}
for k, v in pairs(DEFAULTS) do S[k] = v end

local VEHICLE_PRESETS = {
	{ "Assetto Corsa", {} },
	{ "Suave / cinemático", {
		VLookTurn = 0.7, VMaxYaw = 8, VLean = 0.6, VMaxRoll = 4, VHeadSway = 0.7, VPitchAccel = 0.7,
		VBump = 0.6, VVibration = 0.4, VRoadNoise = 0.5, VFOVBoost = 10,
		VSmoothLook = 0.8, VSmoothLean = 0.85, VSmoothG = 0.85, VSmoothVib = 0.6 } },
	{ "Intenso / adrenalina", {
		VLookTurn = 1.4, VMaxYaw = 18, VLean = 1.6, VMaxRoll = 9, VHeadSway = 1.6, VPitchAccel = 1.5,
		VBump = 1.4, VVibration = 1.6, VRoadNoise = 1.3, VFOVBoost = 28,
		VSmoothLook = 0.35, VSmoothLean = 0.4, VSmoothG = 0.4, VSmoothVib = 0.15 } },
	{ "Estável (anti-enjoo)", {
		VLookTurn = 0.5, VMaxYaw = 6, VLean = 0.3, VMaxRoll = 2, VHeadSway = 0.4, VPitchAccel = 0.5,
		VBump = 0.4, VVibration = 0.3, VRoadNoise = 0.2, VFOVBoost = 6,
		VSmoothLook = 0.85, VSmoothLean = 0.9, VSmoothG = 0.9, VSmoothVib = 0.7 } },
}

local FILTER_PRESETS = {
	{ "DJI (branco)", { FEnabled = true, FColorIdx = 1, FGrid = true, FCorners = true, FCross = true, FRec = true,
		FBattery = true, FSignal = true, FHorizon = true, FTelemetry = true, FExposure = true, FVignette = 0.45, FNoise = 1 } },
	{ "FPV (verde)", { FEnabled = true, FColorIdx = 3, FGrid = false, FCorners = true, FCross = true, FRec = true,
		FBattery = true, FSignal = true, FHorizon = true, FTelemetry = true, FExposure = false, FVignette = 0.6, FNoise = 1.5 } },
	{ "Só REC", { FEnabled = true, FColorIdx = 1, FGrid = false, FCorners = true, FCross = false, FRec = true,
		FBattery = false, FSignal = false, FHorizon = false, FTelemetry = false, FExposure = false, FVignette = 0.25, FNoise = 0 } },
	{ "Cinema (limpo)", { FEnabled = true, FColorIdx = 1, FGrid = false, FCorners = false, FCross = false, FRec = false,
		FBattery = false, FSignal = false, FHorizon = false, FTelemetry = false, FExposure = false, FVignette = 0.5, FNoise = 0 } },
}

local FCOLORS = {
	{ "Branco", Color3.fromRGB(255, 255, 255) }, { "Vermelho", Color3.fromRGB(255, 70, 70) },
	{ "Verde", Color3.fromRGB(90, 255, 130) }, { "Amarelo", Color3.fromRGB(255, 220, 70) },
	{ "Ciano", Color3.fromRGB(70, 220, 255) }, { "Laranja", Color3.fromRGB(255, 150, 50) },
}
local ACCENTS = {
	{ "Roxo", Color3.fromRGB(139, 92, 246) }, { "Azul", Color3.fromRGB(46, 115, 255) }, { "Ciano", Color3.fromRGB(0, 190, 255) },
	{ "Verde", Color3.fromRGB(60, 210, 120) }, { "Laranja", Color3.fromRGB(255, 120, 40) }, { "Vermelho", Color3.fromRGB(240, 60, 70) },
}
local function accent() return ACCENTS[clamp(S.MenuAccent, 1, #ACCENTS)][2] end

------------------------------------------------------------------------
-- TECLAS (configuráveis)
------------------------------------------------------------------------
local BINDLIST = {
	{ "Menu", "Abrir / fechar menu", "F3", "Geral" },
	{ "Drone", "Ligar / desligar drone", "P", "Geral" },
	{ "Realistic", "Câmera realista (1ª pessoa)", "V", "Geral" },
	{ "Filter", "Filtro de gravação on/off", "O", "Geral" },
	{ "Clean", "Modo gravação (esconde UI do jogo)", "H", "Geral" },
	{ "Mode", "Trocar tipo (Normal / FPV / Pro)", "M", "Drone" },
	{ "Follow", "Seguir alvo", "F", "Drone" },
	{ "Orbit", "Orbitar alvo", "G", "Drone" },
	{ "Target", "Próximo alvo", "Y", "Drone" },
	{ "Collide", "Colisão on/off", "N", "Drone" },
	{ "Throttle", "Throttle hover / clássico", "T", "Drone" },
	{ "Reset", "Reposicionar drone", "R", "Drone" },
	{ "TiltUp", "Câmera do drone p/ cima", "RightBracket", "Drone" },
	{ "TiltDown", "Câmera do drone p/ baixo", "LeftBracket", "Drone" },
	{ "PowerUp", "Mais potência", "I", "Drone" },
	{ "PowerDown", "Menos potência", "K", "Drone" },
	{ "ThrUp", "Pilotar: subir (throttle)", "W", "Pilotagem" },
	{ "ThrDown", "Pilotar: descer", "S", "Pilotagem" },
	{ "YawL", "Pilotar: girar à esquerda", "A", "Pilotagem" },
	{ "YawR", "Pilotar: girar à direita", "D", "Pilotagem" },
	{ "PitchUp", "Pilotar: nariz p/ baixo (frente)", "Up", "Pilotagem" },
	{ "PitchDn", "Pilotar: nariz p/ cima (trás)", "Down", "Pilotagem" },
	{ "RollL", "Pilotar: rolar à esquerda", "Left", "Pilotagem" },
	{ "RollR", "Pilotar: rolar à direita", "Right", "Pilotagem" },
	{ "RollL2", "Pilotar: rolar esquerda (alt)", "Q", "Pilotagem" },
	{ "RollR2", "Pilotar: rolar direita (alt)", "E", "Pilotagem" },
	{ "Path", "Ligar / desligar Path Mode", "Zero", "Path / Cenas" },
	{ "PathAdd", "Adicionar ponto (câmera atual)", "B", "Path / Cenas" },
	{ "PathPrev", "Cena anterior", "J", "Path / Cenas" },
	{ "PathNext", "Próxima cena", "L", "Path / Cenas" },
	{ "PathPlay", "Tocar / parar a rota", "U", "Path / Cenas" },
	{ "Scene1", "Ir para a cena 1", "One", "Path / Cenas" },
	{ "Scene2", "Ir para a cena 2", "Two", "Path / Cenas" },
	{ "Scene3", "Ir para a cena 3", "Three", "Path / Cenas" },
	{ "Scene4", "Ir para a cena 4", "Four", "Path / Cenas" },
	{ "Scene5", "Ir para a cena 5", "Five", "Path / Cenas" },
	{ "Scene6", "Ir para a cena 6", "Six", "Path / Cenas" },
	{ "Scene7", "Ir para a cena 7", "Seven", "Path / Cenas" },
	{ "Scene8", "Ir para a cena 8", "Eight", "Path / Cenas" },
	{ "Scene9", "Ir para a cena 9", "Nine", "Path / Cenas" },
	{ "Free", "Ligar / desligar Freecam", "X", "Freecam / Rig / Extras" },
	{ "FreeBoost", "Freecam: turbo (segurar)", "LeftShift", "Freecam / Rig / Extras" },
	{ "FreeSlow", "Freecam: devagar (segurar)", "LeftControl", "Freecam / Rig / Extras" },
	{ "Rig", "Rig no carro on/off", "Z", "Freecam / Rig / Extras" },
	{ "Dolly", "Dolly zoom on/off", "Semicolon", "Freecam / Rig / Extras" },
	{ "Home", "Drone: voltar para casa", "Home", "Freecam / Rig / Extras" },
	{ "LookBack", "Olhar para trás (carro / a pé)", "C", "Freecam / Rig / Extras" },
	{ "Panic", "PÂNICO: desliga tudo e restaura", "End", "Freecam / Rig / Extras" },
}
local FLIGHT_IDS = { "ThrUp", "ThrDown", "YawL", "YawR", "PitchUp", "PitchDn", "RollL", "RollR", "RollL2", "RollR2" }
local KEYSHOW = { LeftBracket = "[", RightBracket = "]", Equals = "=", Minus = "-", Comma = ",", Period = ".",
	Slash = "/", Backslash = "\\", Semicolon = ";", Quote = "'", Return = "Enter", Backquote = "`" }

local binds, KC, BIND_IDS = {}, {}, {}
for _, b in ipairs(BINDLIST) do binds[b[1]] = b[3]; BIND_IDS[b[1]] = true end

local function validKey(name)
	local ok, k = pcall(function() return Enum.KeyCode[name] end)
	return ok and k or nil
end
local function rebuildKC()
	KC = {}
	for id, name in pairs(binds) do KC[id] = validKey(name) end
end
rebuildKC()

------------------------------------------------------------------------
-- ESTADO
------------------------------------------------------------------------
local A = {
	droneOn = false, menuOpen = false, minimized = false, cleanMode = false,
	autoMode = "None", target = LocalPlayer, destroyed = false, recStart = os.clock(),
	freeOn = false, pathOn = false, rigOn = false, dolly = false, lookBack = false, failsafeDone = false,
	capture = nil, menuTimer = 0,
}
local M = {} -- menu
local O = {} -- overlay
local X = { PRE = { drone = {}, real = {}, path = {} }, PROF = {} } -- módulos extras

local originalCameraMode = LocalPlayer.CameraMode
local originalFov = (Workspace.CurrentCamera and Workspace.CurrentCamera.FieldOfView) or 70
local CONFIG_FILE = "RealisticsCams_config.json"

local STUDS_PER_G = 35
local R = {
	phase = 0, moveAmt = 0, sx = 0, sy = 0, sPitch = 0, sRoll = 0,
	landPos = 0, landVel = 0, lastYVel = 0,
	vX = 0, vY = 0, vZ = 0, vPitch = 0, vYaw = 0, vRoll = 0,
	vibX = 0, vibY = 0, vibPitch = 0, vibRoll = 0, bumpPos = 0, bumpVel = 0,
	vWeight = 0, wasInCar = false, lastFwd = 0, lastVy = 0, gLongS = 0, back = 0,
	sFov = nil, sHeight = 0, lastSet = nil, lastOff = CFrame.new(), lastDelta = Vector3.new(),
	live = "",
}

local D = {
	pos = Vector3.zero, vel = Vector3.zero, rot = CFrame.new(), angleYaw = 0,
	thr = 0, prevThr = 0, throttleLevel = 0, fovNow = 110, crashShake = 0,
	groundedT = 0, airFac = 0, punch = 0, bankNow = 0,
	smoothInit = false, smoothPos = Vector3.zero, smoothRot = CFrame.new(),
	kb = { pitch = 0, roll = 0, yaw = 0, thr = 0 }, mouseStick = Vector2.zero,
	followVel = Vector3.zero, followDir = Vector3.new(0, 0, -1), followRoll = 0, orbitAng = 0,
	filterTimer = 0, saved = {},
}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function lerp(a, b, t) return a + (b - a) * t end
local function alphaFor(smooth, dt) return 1 - math.exp(-(30 - 28 * smooth) * dt) end
local function typing() return UIS:GetFocusedTextBox() ~= nil end
local function isDown(id)
	local k = KC[id]
	return k ~= nil and UIS:IsKeyDown(k)
end
local function axis(neg, pos) return (isDown(pos) and 1 or 0) - (isDown(neg) and 1 or 0) end
local function refreshUI(full) if M.refreshAll then M.refreshAll(full) end end

local function scriptableOn() return A.droneOn or A.freeOn or A.pathOn or A.rigOn end

local function applyCameraMode()
	pcall(function()
		if S.Enabled and S.FirstPerson and not scriptableOn() then
			LocalPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
		else
			LocalPlayer.CameraMode = originalCameraMode
		end
	end)
end

local function currentModeName()
	if A.freeOn then return "Freecam" end
	if A.pathOn then return "Path" end
	if A.rigOn then return "Rig no carro" end
	if A.droneOn then return "Drone" end
	if S.Enabled then return "1ª Pessoa" end
	return "Padrão"
end

------------------------------------------------------------------------
-- CÂMERA REALISTA (a pé + veículo estilo cockpit)
------------------------------------------------------------------------
local stateConn
local function hookCharacter(char)
	if stateConn then stateConn:Disconnect() stateConn = nil end
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	stateConn = hum.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Landed then
			local kick = math.clamp(-R.lastYVel / 50, 0, 1.5) * S.Landing
			R.landVel -= kick * 6
		elseif new == Enum.HumanoidStateType.Jumping then
			R.landVel += 1.5 * S.Landing
		end
	end)
end
connect(LocalPlayer.CharacterAdded, hookCharacter)
if LocalPlayer.Character then task.spawn(hookCharacter, LocalPlayer.Character) end

local function realPre()
	if scriptableOn() then R.lastSet = nil return end
	local cam = Workspace.CurrentCamera
	if R.lastSet and cam then
		local c = cam.CFrame
		if (c.Position - R.lastSet.Position).Magnitude < 1e-3 and c.LookVector:Dot(R.lastSet.LookVector) > 0.99999 then
			cam.CFrame = (c - R.lastDelta) * R.lastOff:Inverse()
		end
		R.lastSet = nil
	end
end

local function realPost(dt)
	local cam = Workspace.CurrentCamera
	if not S.Enabled or scriptableOn() or not cam then return end
	dt = math.min(dt, 0.1)

	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if not hum or not root then return end

	local seat = hum.SeatPart
	local obj = seat or root
	local vel = obj.AssemblyLinearVelocity
	local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local t = os.clock()
	local aBob = alphaFor(S.SmoothBob, dt)
	local inCar = seat ~= nil and S.VEnabled

	-- A PÉ
	local tx, ty, tPitch, tRoll = 0, 0, 0, 0
	if not seat then
		local state = hum:GetState()
		local grounded = hum.FloorMaterial ~= Enum.Material.Air
		local walking = grounded and speed > 1
			and state ~= Enum.HumanoidStateType.Climbing
			and state ~= Enum.HumanoidStateType.Swimming
		local f = walking and math.clamp(speed / math.max(hum.WalkSpeed, 1), 0, 1.6) or 0
		R.moveAmt = lerp(R.moveAmt, f, aBob)
		if walking then R.phase += dt * (speed / 7) * 2 * math.pi * S.StepSpeed end

		local idle = 1 - math.clamp(R.moveAmt, 0, 1)
		ty += math.sin(t * 1.4) * 0.015 * S.Breath * idle
		tPitch += math.sin(t * 1.1 + 0.7) * math.rad(0.12) * S.Breath * idle
		ty += math.sin(R.phase * 2) * 0.11 * S.StepIntensity * R.moveAmt
		tx += math.sin(R.phase) * 0.07 * S.Sway * R.moveAmt
		tPitch += math.sin(R.phase * 2 + 1.2) * math.rad(0.7) * S.StepIntensity * R.moveAmt
		tRoll += math.sin(R.phase) * math.rad(0.9) * S.Roll * R.moveAmt
		local lat = cam.CFrame.RightVector:Dot(vel)
		tRoll += -(lat / 16) * math.rad(2.5) * S.Roll
		R.lastYVel = vel.Y
	else
		R.moveAmt = lerp(R.moveAmt, 0, aBob)
	end
	R.sx = lerp(R.sx, tx, aBob)
	R.sy = lerp(R.sy, ty, aBob)
	R.sPitch = lerp(R.sPitch, tPitch, aBob)
	R.sRoll = lerp(R.sRoll, tRoll, alphaFor(S.SmoothRoll, dt))

	-- VEÍCULO
	local tvYaw, tvRoll, tvX, tvY, tvZ, tvPitch = 0, 0, 0, 0, 0, 0
	local tvibX, tvibY, tvibPitch, tvibRoll = 0, 0, 0, 0
	local gLat, gLong = 0, 0

	if inCar then
		local rcf = root.CFrame
		local fwdV, upV = rcf.LookVector, rcf.UpVector
		local fwdSpeed = vel:Dot(fwdV)
		local vy = vel:Dot(upV)
		local yawRate = obj.AssemblyAngularVelocity:Dot(upV)
		local speedFactor = math.clamp(math.abs(fwdSpeed) / 25, 0, 1)
		local sf = math.clamp(speed / 120, 0, 1.5)

		local steer, throttle = 0, 0
		if seat:IsA("VehicleSeat") then
			steer = seat.SteerFloat
			throttle = seat.ThrottleFloat
		end

		if not R.wasInCar then
			R.lastFwd, R.lastVy, R.gLongS = fwdSpeed, vy, 0
			R.bumpPos, R.bumpVel = 0, 0
		end

		gLat = math.clamp(yawRate * fwdSpeed / STUDS_PER_G, -2.5, 2.5)
		local accLong = (fwdSpeed - R.lastFwd) / math.max(dt, 1e-3)
		R.lastFwd = fwdSpeed
		R.gLongS = lerp(R.gLongS, math.clamp(accLong / STUDS_PER_G, -2.5, 2.5), alphaFor(0.75, dt))
		gLong = R.gLongS

		local look = math.clamp(yawRate / 0.8, -1, 1) * 0.7 * speedFactor + (-steer) * 0.5 * speedFactor
		look = math.clamp(look, -1, 1)
		tvYaw = math.clamp(look * math.rad(S.VMaxYaw) * S.VLookTurn, -math.rad(45), math.rad(45))

		local maxRoll = math.rad(S.VMaxRoll)
		tvRoll = math.clamp(gLat * math.rad(3) * S.VLean, -maxRoll, maxRoll)
		tvX = gLat * 0.30 * S.VHeadSway

		tvPitch = gLong * math.rad(2.5) * S.VPitchAccel
		tvZ = gLong * 0.22 * S.VPitchAccel

		local impulse = math.clamp(vy - R.lastVy, -25, 25)
		R.lastVy = vy
		R.bumpVel -= impulse * 0.18 * S.VBump
		do
			local k = S.VBumpStiff
			local c = 2 * math.sqrt(k) * 0.45
			local sdt = math.min(dt, 0.033)
			R.bumpVel += (-k * R.bumpPos - c * R.bumpVel) * sdt
			R.bumpPos += R.bumpVel * sdt
		end

		local engine = math.max(sf, math.abs(throttle) * 0.5, 0.25)
		local hs = math.clamp((speed - 80) / 120, 0, 1) * S.VSpeedShake -- tremor extra em alta velocidade
		local amp = engine * S.VVibration + hs * 1.2
		tvibY = math.noise(t * 31, 5.3, 0) * 0.012 * amp
		tvibX = math.noise(t * 27, 1.7, 0) * 0.008 * amp
		tvibRoll = math.noise(t * 23, 8.1, 0) * math.rad(0.25) * amp
		tvibPitch = math.noise(t * 29, 3.3, 0) * math.rad(0.25) * amp
		tvY = math.noise(t * 1.8, 4.4, 0) * 0.05 * sf * S.VRoadNoise

		R.live = string.format("Velocidade: %.0f studs/s   G lateral: %.2f   G long.: %.2f\nOlhar: %.1f°   Inclinação: %.1f°",
			speed, gLat, gLong, math.deg(R.vYaw), math.deg(R.vRoll))
	else
		R.bumpPos = lerp(R.bumpPos, 0, aBob)
		R.bumpVel = 0
		R.live = "Fora do veículo. Sente em um carro para ver a leitura ao vivo."
	end
	R.wasInCar = inCar

	R.vWeight = lerp(R.vWeight, inCar and 1 or 0, alphaFor(0.5, dt))
	do -- olhar para trás
		local backOn = false
		if not typing() then
			if S.VBackHold then backOn = isDown("LookBack") else backOn = A.lookBack end
		end
		if not inCar and not S.VBackFoot then backOn = false end
		R.back = lerp(R.back, backOn and 1 or 0, alphaFor(S.VBackSmooth, dt))
	end
	R.vYaw = lerp(R.vYaw, tvYaw, alphaFor(S.VSmoothLook, dt))
	R.vRoll = lerp(R.vRoll, tvRoll, alphaFor(S.VSmoothLean, dt))
	local aG = alphaFor(S.VSmoothG, dt)
	R.vX = lerp(R.vX, tvX, aG)
	R.vZ = lerp(R.vZ, tvZ, aG)
	R.vY = lerp(R.vY, tvY, aG)
	R.vPitch = lerp(R.vPitch, tvPitch, aG)
	local aV = alphaFor(S.VSmoothVib, dt)
	R.vibX = lerp(R.vibX, tvibX, aV)
	R.vibY = lerp(R.vibY, tvibY, aV)
	R.vibPitch = lerp(R.vibPitch, tvibPitch, aV)
	R.vibRoll = lerp(R.vibRoll, tvibRoll, aV)

	-- FOV, altura, mola de aterrissagem
	local fovTarget
	if inCar then
		fovTarget = S.VFOV + S.VFOVBoost * math.clamp(speed / math.max(S.VFOVSpeed, 1), 0, 1)
	else
		fovTarget = S.FOV + S.FOVBoost * math.clamp(speed / 40, 0, 1)
	end
	R.sFov = R.sFov and lerp(R.sFov, fovTarget, alphaFor(S.SmoothFOV, dt)) or fovTarget
	R.sHeight = lerp(R.sHeight, S.Height, alphaFor(S.SmoothHeight, dt))

	R.landVel += (-140 * R.landPos - 16 * R.landVel) * dt
	R.landPos += R.landVel * dt

	local offX = R.sx + R.vX + R.vibX + R.vWeight * S.VHeadX + R.back * S.VBackX
	local offY = R.sy + R.landPos + R.vY + R.bumpPos + R.vibY + R.vWeight * S.VHeadY + R.back * S.VBackY
	local offZ = R.vZ + R.vWeight * S.VHeadZ + R.back * S.VBackZ
	local off = CFrame.new(offX, offY, offZ)
		* CFrame.Angles(R.sPitch + R.vPitch + R.vibPitch + R.back * rad(S.VBackPitch), R.vYaw + R.back * rad(S.VBackAngle), R.sRoll + R.vRoll + R.vibRoll)
	local delta = Vector3.new(0, R.sHeight, 0)
	local newCF = (cam.CFrame * off) + delta

	cam.CFrame = newCF
	cam.FieldOfView = R.sFov
	R.lastSet, R.lastOff, R.lastDelta = newCF, off, delta
end

------------------------------------------------------------------------
-- DRONE
------------------------------------------------------------------------
local function charParts(plr)
	local ch = plr and plr.Character
	if not ch then return nil, nil, nil end
	local hum = ch:FindFirstChildOfClass("Humanoid")
	local root = ch:FindFirstChild("HumanoidRootPart")
	return ch, root, hum and hum.SeatPart
end

local function targetPart()
	local plr = A.target
	if not plr or plr.Parent ~= Players then A.target = LocalPlayer plr = LocalPlayer end
	local _, root, seat = charParts(plr)
	return seat or root, plr
end

local function refreshFilter()
	local list = {}
	local function add(plr)
		local ch, _, seat = charParts(plr)
		if ch then table.insert(list, ch) end
		if seat then
			local m = seat
			while m.Parent and m.Parent ~= Workspace do m = m.Parent end
			table.insert(list, m)
		end
	end
	add(LocalPlayer)
	if A.target ~= LocalPlayer then add(A.target) end
	rayParams.FilterDescendantsInstances = list
end

local function yawFromLook(look) return math.atan2(-look.X, -look.Z) end

local function expoCurve(x) return x * (1 - S.DExpo) + x * x * x * S.DExpo end
local function deadzone(v, dz)
	if abs(v) < dz then return 0 end
	return sign(v) * (abs(v) - dz) / (1 - dz)
end
local function approach(cur, target, dt, attack, release)
	local rate = release
	if target ~= 0 and (sign(target) ~= sign(cur) or abs(target) > abs(cur)) then rate = attack end
	return cur + clamp(target - cur, -rate * dt, rate * dt)
end

local function readGamepad()
	local l, r = Vector2.zero, Vector2.zero
	local ok, states = pcall(function() return UIS:GetGamepadState(Enum.UserInputType.Gamepad1) end)
	if ok and states then
		for _, io in ipairs(states) do
			if io.KeyCode == Enum.KeyCode.Thumbstick1 then
				l = Vector2.new(deadzone(io.Position.X, 0.12), deadzone(io.Position.Y, 0.12))
			elseif io.KeyCode == Enum.KeyCode.Thumbstick2 then
				r = Vector2.new(deadzone(io.Position.X, 0.12), deadzone(io.Position.Y, 0.12))
			end
		end
	end
	return l, r
end

local function moveWithCollision(p, v, dt)
	local move = v * dt
	local dist = move.Magnitude
	if not S.DCollisions or dist < 1e-4 then return p + move, v end

	local dir = move.Unit * (dist + 0.05)
	local result
	local ok, res = pcall(function() return Workspace:Spherecast(p, S.DRadius, dir, rayParams) end)
	if ok then result = res else result = Workspace:Raycast(p, dir, rayParams) end

	if result then
		local n = result.Normal
		local newPos = result.Position + n * (S.DRadius + 0.05)
		local vn = v:Dot(n)
		if vn < 0 then
			local impact = -vn
			if impact > 40 then D.crashShake = math.max(D.crashShake, clamp(impact / 150, 0, 1) * S.DCrash) end
			local bounce = impact > 8 and S.DBounce or 0
			v = v - n * vn * (1 + bounce)
		end
		v = v * exp(-2.5 * dt)
		if n.Y > 0.5 then
			D.groundedT = 0.15
			v = Vector3.new(v.X * exp(-6 * dt), v.Y, v.Z * exp(-6 * dt))
		end
		return newPos, v
	end
	return p + move, v
end

-- Seguir / Orbitar (automático)
local function stepAuto(dt)
	local part = targetPart()
	if not part then return end
	local tPos = part.Position
	local tVel = part.AssemblyLinearVelocity
	local flat = Vector3.new(tVel.X, 0, tVel.Z)
	local desired
	if A.autoMode == "Home" then tPos = D.home or tPos tVel = Vector3.zero end

	if A.autoMode == "Follow" then
		local newDir = D.followDir
		if flat.Magnitude > 6 then newDir = flat.Unit end
		if S.DFollowHeading then
			local lv = part.CFrame.LookVector
			local h = Vector3.new(lv.X, 0, lv.Z)
			if h.Magnitude > 0.05 then newDir = h.Unit end
		end
		newDir = D.followDir:Lerp(newDir, 1 - exp(-dt * 3))
		if newDir.Magnitude < 1e-3 then newDir = D.followDir end
		newDir = newDir.Unit
		local yawRate = D.followDir:Cross(newDir).Y / math.max(dt, 1e-3)
		D.followRoll = D.followRoll + (clamp(yawRate * 0.35, -0.6, 0.6) - D.followRoll) * (1 - exp(-dt * 5))
		D.followDir = newDir
		desired = tPos - D.followDir * S.DFollowDist + Vector3.new(0, S.DFollowHeight, 0)
	elseif A.autoMode == "Orbit" then
		D.orbitAng += S.DOrbitSpeed * dt
		D.followRoll = D.followRoll + (0 - D.followRoll) * (1 - exp(-dt * 5))
		desired = tPos + Vector3.new(math.cos(D.orbitAng), 0, math.sin(D.orbitAng)) * S.DOrbitRadius
			+ Vector3.new(0, S.DOrbitHeight, 0)
	else
		desired = tPos + Vector3.new(0, 4, 0)
	end

	local kp = 12 + 58 * (1 - clamp(S.DFollowLag, 0, 1))
	local kd = 2 * math.sqrt(kp)
	local acc = (desired - D.pos) * kp + (tVel - D.followVel) * kd
	D.followVel = D.followVel + acc * dt
	D.pos = D.pos + D.followVel * dt
	D.vel = D.followVel

	if A.autoMode == "Home" and (D.pos - desired).Magnitude < 3 then X.setAutoMode("None") end
	local aim = tPos + tVel * 0.12
	if (aim - D.pos).Magnitude > 0.1 then
		local target = CFrame.lookAt(D.pos, aim).Rotation
		D.rot = D.rot:Lerp(target, 1 - exp(-dt * 8))
	end
	D.angleYaw = yawFromLook(D.rot.LookVector)
end

local function readSticks(dt)
	local kbRate = 7
	local kb = D.kb
	if typing() then
		kb.pitch = approach(kb.pitch, 0, dt, kbRate, 12)
		kb.roll = approach(kb.roll, 0, dt, kbRate, 12)
		kb.yaw = approach(kb.yaw, 0, dt, kbRate, 12)
		kb.thr = approach(kb.thr, 0, dt, 4, 8)
		return 0, 0, 0, kb.thr, 0
	end

	local kPitch = axis("PitchDn", "PitchUp")
	local kRoll = axis("RollL", "RollR") + axis("RollL2", "RollR2")
	local kYaw = axis("YawL", "YawR")
	local kThr = axis("ThrDown", "ThrUp")

	kb.pitch = approach(kb.pitch, clamp(kPitch, -1, 1), dt, kbRate, 12)
	kb.roll = approach(kb.roll, clamp(kRoll, -1, 1), dt, kbRate, 12)
	kb.yaw = approach(kb.yaw, kYaw, dt, kbRate, 12)
	kb.thr = approach(kb.thr, kThr, dt, 4 * S.DAccel, 8)

	local md = UIS:GetMouseDelta()
	if A.menuOpen or not S.DMouse then md = Vector2.zero end
	local scale = S.DMouseSens / (60 * math.max(dt, 1 / 240))
	local target = Vector2.new(clamp(md.X * scale, -1, 1), clamp(md.Y * scale, -1, 1))
	D.mouseStick = D.mouseStick:Lerp(target, 0.4)

	local gl, gr = readGamepad()
	local pitch = clamp(kb.pitch + D.mouseStick.Y + (-gr.Y), -1, 1)
	local roll = clamp(kb.roll + D.mouseStick.X + gr.X, -1, 1)
	local yaw = clamp(kb.yaw + gl.X, -1, 1)
	local tStick = clamp(kb.thr + gl.Y, -1, 1)
	return pitch, roll, yaw, tStick, gl.Y
end

local function stepManual(dt)
	local pitch, roll, yaw, tStick, gpThr = readSticks(dt)
	local dtype = S.DType
	local g = Workspace.Gravity
	local twr = S.DPower
	local hover = 1 / twr
	local grounded = S.DCollisions and D.groundedT > 0

	-- throttle
	local target
	if dtype ~= "Normal" then
		if S.DClassic then
			D.throttleLevel = clamp(D.throttleLevel + D.kb.thr * dt * 0.6, 0, 1)
			if abs(gpThr) > 0.02 then D.throttleLevel = (gpThr + 1) / 2 end
			target = D.throttleLevel
		else
			if tStick > 0 then
				target = hover + tStick * (1 - hover)
			else
				local down = (dtype == "Pro" and S.DReverse) and (hover + S.DReverseAmt) or hover
				target = hover + tStick * down
			end
			if grounded and tStick <= 0.02 then target = 0 end
		end
	else
		local vzTarget = tStick * S.DClimb
		local needed = g + (vzTarget - D.vel.Y) * 4
		local upY = math.max(D.rot.UpVector.Y, 0.5)
		target = clamp(needed / upY / (twr * g), 0, 1)
		if grounded and tStick <= 0.02 then target = 0 end
	end
	D.thr = D.thr + (target - D.thr) * (1 - exp(-dt * S.DMotor * S.DAccel))

	-- rotação
	local yawK, tiltK = S.DYawK, S.DTiltK
	local rm = (dtype == "Pro") and 1.3 or 1
	if dtype ~= "Normal" then
		local dp = -expoCurve(pitch) * rad(S.DRatePitch * tiltK * rm) * dt
		local dr = -expoCurve(roll) * rad(S.DRateRoll * tiltK * rm) * dt
		local dy = -expoCurve(yaw) * rad(S.DRateYaw * yawK * rm) * dt
		local assist = (dtype == "FPV") and clamp(S.DTurnAssist, 0, 1) or 0
		if assist > 0 and D.rot.UpVector.Y > 0.25 then
			D.rot = CFrame.fromEulerAnglesYXZ(0, dy, 0) * D.rot * CFrame.fromEulerAnglesYXZ(dp, 0, dr)
			local bankTarget = -expoCurve(yaw) * rad(S.DMaxBank) * assist
			local newBank = D.bankNow + (bankTarget - D.bankNow) * (1 - exp(-dt * 6))
			D.rot = D.rot * CFrame.Angles(0, 0, newBank - D.bankNow)
			D.bankNow = newBank
		else
			D.rot = D.rot * CFrame.fromEulerAnglesYXZ(dp, dy, dr)
			D.bankNow = 0
		end

		-- auto-level (só FPV): nivela quando solta pitch/roll/yaw. O modo Pro é acro puro.
		if dtype == "FPV" and S.DAutoLevel > 0 and abs(pitch) < 0.05 and abs(roll) < 0.05
			and abs(yaw) < 0.05 and abs(D.bankNow) < rad(1) and abs(D.rot.LookVector.Y) < 0.95 then
			local level = CFrame.fromEulerAnglesYXZ(0, yawFromLook(D.rot.LookVector), 0)
			D.rot = D.rot:Lerp(level, 1 - exp(-dt * S.DAutoLevel * 4))
		end

		D.rot = CFrame.fromMatrix(Vector3.zero, D.rot.RightVector, D.rot.UpVector)
		D.angleYaw = yawFromLook(D.rot.LookVector)

		if grounded and D.thr < 0.05 then
			local level = CFrame.fromEulerAnglesYXZ(0, D.angleYaw, 0)
			D.rot = D.rot:Lerp(level, 1 - exp(-dt * 6))
		end
	else
		D.angleYaw = D.angleYaw - expoCurve(yaw) * rad(S.DRateYaw * yawK) * 0.5 * dt
		local maxA = rad(S.DNormalAngle) * clamp(tiltK, 0.4, 1.5)
		local p = -expoCurve(pitch) * maxA
		local r = -expoCurve(roll) * maxA
		local targetRot = CFrame.fromEulerAnglesYXZ(p, D.angleYaw, r)
		D.rot = D.rot:Lerp(targetRot, 1 - exp(-dt * S.DLevelSpeed))
	end

	-- física
	local thrust = D.thr * twr * g
	local speed = D.vel.Magnitude
	local lin = S.DLinDrag * (dtype ~= "Normal" and 1 or 2.2)
	local acc = D.rot.UpVector * thrust + Vector3.new(0, -g, 0) - D.vel * lin - D.vel * speed * S.DQuadDrag
	D.vel = D.vel + acc * dt
	D.pos, D.vel = moveWithCollision(D.pos, D.vel, dt)
end

local function spawnDrone()
	local cam = Workspace.CurrentCamera
	local part = targetPart()
	local mine = charParts(LocalPlayer) and select(2, charParts(LocalPlayer))
	local _, myRoot, mySeat = charParts(LocalPlayer)
	part = mySeat or myRoot or part
	refreshFilter()

	local base = part and part.Position or cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, -1) end
	flat = flat.Unit

	local ahead = base + flat * S.DSpawn
	local hit = Workspace:Raycast(ahead + Vector3.new(0, 6, 0), Vector3.new(0, -300, 0), rayParams)
	if hit then D.pos = hit.Position + hit.Normal * (S.DRadius + 0.05) else D.pos = ahead end

	D.vel = Vector3.zero
	D.followVel = Vector3.zero
	D.rot = CFrame.lookAt(Vector3.zero, flat).Rotation
	D.home = D.pos
	D.angleYaw = yawFromLook(flat)
	D.thr, D.prevThr, D.throttleLevel, D.punch, D.bankNow = 0, 0, 0, 0, 0
	D.fovNow = S.DFOV
	D.crashShake = 0
	D.groundedT = 1
	D.airFac = 0
	D.smoothInit = false
	D.kb.pitch, D.kb.roll, D.kb.yaw, D.kb.thr = 0, 0, 0, 0
	D.mouseStick = Vector2.zero
end

-- Bloqueia as teclas de pilotagem para o personagem não andar junto
local function setSink(on)
	CAS:UnbindAction("RCDroneSink")
	if on then
		local keys = { Enum.KeyCode.Space }
		for _, id in ipairs(FLIGHT_IDS) do
			if KC[id] then table.insert(keys, KC[id]) end
		end
		CAS:BindActionAtPriority("RCDroneSink", function() return Enum.ContextActionResult.Sink end,
			false, Enum.ContextActionPriority.High.Value, table.unpack(keys))
	end
end

local function droneStep(dt)
	if not A.droneOn then return end
	dt = math.min(dt, 1 / 20)
	if dt <= 0 then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	cam.CameraType = Enum.CameraType.Scriptable

	D.filterTimer -= dt
	if D.filterTimer <= 0 then D.filterTimer = 0.5 refreshFilter() end
	D.groundedT = math.max(0, D.groundedT - dt)

	if S.DFailsafe and not A.failsafeDone and A.autoMode == "None" and (os.clock() - A.recStart) > S.FBatMin * 60 then
		A.failsafeDone = true
		X.setAutoMode("Home")
	end
	UIS.MouseIconEnabled = A.menuOpen
	if A.autoMode ~= "None" or A.menuOpen then
		UIS.MouseBehavior = Enum.MouseBehavior.Default
	else
		UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
	end

	if A.autoMode ~= "None" then
		stepAuto(dt)
	else
		if not typing() then
			S.DPower = clamp(S.DPower + axis("PowerDown", "PowerUp") * dt * 2.5, 2, 12)
		end
		stepManual(dt)
	end

	local speed = D.vel.Magnitude
	local t = os.clock()

	local dthr = (D.thr - D.prevThr) / dt
	D.prevThr = D.thr
	D.punch = D.punch + (clamp(-dthr * 0.006, -0.05, 0.05) - D.punch) * (1 - exp(-dt * 8))

	local airTarget = (S.DCollisions and D.groundedT > 0 and A.autoMode == "None") and 0 or 1
	D.airFac = D.airFac + (airTarget - D.airFac) * (1 - exp(-dt * 4))

	local viewRot
	if A.autoMode ~= "None" then
		viewRot = D.rot * CFrame.Angles(rad(S.DGimbal), 0, D.followRoll)
	elseif S.DType ~= "Normal" then
		viewRot = D.rot * CFrame.Angles(rad(S.DTilt), 0, 0)
	else
		local bodyPitch = math.asin(clamp(D.rot.LookVector.Y, -1, 1))
		viewRot = CFrame.fromEulerAnglesYXZ(bodyPitch * 0.4 + rad(S.DGimbal), D.angleYaw, 0)
	end

	if not D.smoothInit then
		D.smoothPos = D.pos
		D.smoothRot = viewRot
		D.smoothInit = true
	end
	local rate = 3 + 77 * (1 - clamp(S.DSmooth, 0, 1)) ^ 2
	D.smoothRot = D.smoothRot:Lerp(viewRot, 1 - exp(-dt * rate))
	D.smoothPos = D.smoothPos:Lerp(D.pos, 1 - exp(-dt * rate * 2.5))

	D.crashShake = math.max(0, D.crashShake - dt * 2.5)
	local motors = clamp(D.thr * 1.5, 0, 1)
	local turb = clamp(speed / 260, 0, 1) * 0.6 + clamp(abs(dthr) * 0.05, 0, 1) * 0.5
	local stab = (A.autoMode == "None" and S.DType == "Normal") and 0.5 or 1
	local vib = S.DVibration * 0.0035 * (0.25 + 0.75 * motors) * (motors > 0.02 and 1 or 0) * (1 + 2 * turb) * stab
		+ D.crashShake * 0.06
	local sx = math.noise(t * 37, 0.5, 0) * vib
	local sy = math.noise(1.5, t * 41, 0) * vib
	local sz = math.noise(t * 29, 7.3, 0) * vib

	local swayA = 0.010 * S.DVibration * D.airFac * stab
	local swayP = 0.30 * S.DVibration * D.airFac * stab
	local wx = math.noise(t * 0.7, 0.1, 0) * swayA
	local wy = math.noise(0.2, t * 0.6, 0) * swayA
	local wz = math.noise(t * 0.5, 3.3, 0) * swayA
	local swayPos = Vector3.new(math.noise(t * 0.45, 10, 0), math.noise(20, t * 0.5, 0), math.noise(t * 0.4, 30, 0)) * swayP

	local view = CFrame.new(D.smoothPos + swayPos) * D.smoothRot
		* CFrame.Angles(sx + wx + D.punch * stab, sy + wy, sz + wz)

	local targetFov = clamp(S.DFOV + clamp(speed * S.DSpeedFOV, 0, 15), 20, 120)
	D.fovNow = D.fovNow + (targetFov - D.fovNow) * (1 - exp(-dt * 6))

	cam.CFrame = view
	cam.Focus = view
	cam.FieldOfView = X.dollyFov(view.Position, D.fovNow)

	if A.cleanMode and M.hiddenGuis then
		for gui in pairs(M.hiddenGuis) do
			if gui.Parent and gui.Enabled then gui.Enabled = false end
		end
	end
end

------------------------------------------------------------------------
-- FILTRO DE GRAVAÇÃO (overlay estilo drone)
------------------------------------------------------------------------
local function buildOverlay()
	local g = mk("ScreenGui", { Name = "RCOverlay", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 900,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
	parentGui(g)
	A.overlayGui = g
	local full = UDim2.fromScale(1, 1)
	local root = mk("Frame", { Size = full, BackgroundTransparency = 1, BorderSizePixel = 0 }, g)

	local tint, texts, strokes, gridLines = {}, {}, {}, {}
	local function rect(parent, props, list)
		props.BorderSizePixel = 0
		props.BackgroundColor3 = Color3.new(1, 1, 1)
		local f = mk("Frame", props, parent)
		table.insert(list or tint, f)
		return f
	end
	local function txt(parent, props, base)
		local p = { BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.55, TextSize = base, TextXAlignment = Enum.TextXAlignment.Left, Text = "" }
		for k, v in pairs(props) do p[k] = v end
		local l = mk("TextLabel", p, parent)
		table.insert(texts, { l, base })
		return l
	end

	-- vinheta
	local vig = mk("Frame", { Size = full, BackgroundTransparency = 1 }, root)
	local vigGrads = {}
	local function edge(pos, size, rot, anchor)
		local f = mk("Frame", { Position = pos, Size = size, AnchorPoint = anchor, BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, vig)
		table.insert(vigGrads, mk("UIGradient", { Rotation = rot }, f))
	end
	edge(UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.3), 90, Vector2.new(0, 0))
	edge(UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.3), 270, Vector2.new(0, 1))
	edge(UDim2.fromScale(0, 0), UDim2.fromScale(0.22, 1), 0, Vector2.new(0, 0))
	edge(UDim2.fromScale(1, 0), UDim2.fromScale(0.22, 1), 180, Vector2.new(1, 0))

	-- chiado
	local noise = {}
	for i = 1, 7 do
		noise[i] = mk("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1, BorderSizePixel = 0 }, root)
	end

	-- grade (regra dos terços)
	local gridF = mk("Frame", { Size = full, BackgroundTransparency = 1 }, root)
	for i = 1, 2 do
		rect(gridF, { Position = UDim2.new(i / 3, 0, 0, 0), Size = UDim2.new(0, 1, 1, 0) }, gridLines)
		rect(gridF, { Position = UDim2.new(0, 0, i / 3, 0), Size = UDim2.new(1, 0, 0, 1) }, gridLines)
	end

	-- cantos de enquadramento
	local corners = mk("Frame", { Size = full, BackgroundTransparency = 1 }, root)
	do
		local m, len, th = 28, 46, 3
		for ax = 0, 1 do
			for ay = 0, 1 do
				local pos = UDim2.new(ax, ax == 0 and m or -m, ay, ay == 0 and m or -m)
				local anchor = Vector2.new(ax, ay)
				rect(corners, { Position = pos, AnchorPoint = anchor, Size = UDim2.fromOffset(len, th) })
				rect(corners, { Position = pos, AnchorPoint = anchor, Size = UDim2.fromOffset(th, len) })
			end
		end
	end

	-- mira central
	local cross = mk("Frame", { Size = full, BackgroundTransparency = 1 }, root)
	rect(cross, { Position = UDim2.new(0.5, -8, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(14, 2) })
	rect(cross, { Position = UDim2.new(0.5, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(14, 2) })
	rect(cross, { Position = UDim2.new(0.5, 0, 0.5, -8), AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(2, 14) })
	rect(cross, { Position = UDim2.new(0.5, 0, 0.5, 8), AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(2, 14) })
	rect(cross, { Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(3, 3) })

	-- REC (canto superior esquerdo)
	local recGrp = mk("Frame", { Position = UDim2.fromOffset(46, 38), Size = UDim2.fromOffset(260, 26), BackgroundTransparency = 1 }, root)
	local recDot = mk("Frame", { Position = UDim2.fromOffset(0, 5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.fromRGB(255, 40, 40), BorderSizePixel = 0 }, recGrp)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, recDot)
	local recLbl = txt(recGrp, { Position = UDim2.fromOffset(22, 0), Size = UDim2.fromOffset(46, 24), Text = "REC", Font = Enum.Font.GothamBold }, 17)
	local timeLbl = txt(recGrp, { Position = UDim2.fromOffset(72, 0), Size = UDim2.fromOffset(120, 24), Text = "00:00:00" }, 17)

	-- horizonte artificial (topo central)
	local horizon = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 34), Size = UDim2.fromOffset(200, 50), BackgroundTransparency = 1 }, root)
	local hRot = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.35), Size = UDim2.fromOffset(170, 2), BackgroundTransparency = 1 }, horizon)
	rect(hRot, { Position = UDim2.fromScale(0, 0), Size = UDim2.new(0.38, 0, 1, 0) })
	rect(hRot, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.38, 0, 1, 0) })
	rect(horizon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.35), Size = UDim2.fromOffset(2, 12) })
	local pitchLbl = txt(horizon, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.7, 0), Size = UDim2.fromOffset(120, 16), TextXAlignment = Enum.TextXAlignment.Center }, 13)

	-- bateria / sinal (topo direito)
	local topR = mk("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -46, 0, 38), Size = UDim2.fromOffset(190, 26), BackgroundTransparency = 1 }, root)
	local batGrp = mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, topR)
	local batBody = mk("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -5, 0.5, 0), Size = UDim2.fromOffset(30, 14), BackgroundTransparency = 1, BorderSizePixel = 0 }, batGrp)
	table.insert(strokes, mk("UIStroke", { Thickness = 1.5, Color = Color3.new(1, 1, 1) }, batBody))
	local batNub = rect(batGrp, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(3, 6) })
	local batFill = mk("Frame", { Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, batBody)
	local batLbl = txt(batGrp, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -42, 0.5, 0), Size = UDim2.fromOffset(46, 20), Text = "100%", TextXAlignment = Enum.TextXAlignment.Right }, 14)
	local sigGrp = mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, topR)
	local sigBars = {}
	for i = 1, 4 do
		sigBars[i] = rect(sigGrp, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(1, -118 + (i - 1) * 6, 0.5, 8), Size = UDim2.fromOffset(4, 3 + i * 3) })
	end
	local hdLbl = txt(sigGrp, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -126, 0.5, 0), Size = UDim2.fromOffset(34, 20), Text = "HD", Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Right }, 14)

	-- rodapé
	local expLbl = txt(root, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 46, 1, -38), Size = UDim2.new(0.34, 0, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd }, 14)
	local resLbl = txt(root, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -46, 1, -38), Size = UDim2.new(0.2, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Right }, 14)
	local telLbl = txt(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -38), Size = UDim2.new(0.3, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd }, 14)

	-- correção de cor
	local grade = mk("ColorCorrectionEffect", { Name = "RC_Grade", Enabled = false })
	pcall(function() grade.Parent = Lighting end)

	local col = Color3.new(1, 1, 1)
	local lastVig = -1

	function O.apply()
		col = FCOLORS[clamp(S.FColorIdx, 1, #FCOLORS)][2]
		local la = 1 - clamp(S.FLineAlpha, 0, 1)
		for _, f in ipairs(tint) do f.BackgroundColor3 = col f.BackgroundTransparency = la end
		for _, f in ipairs(gridLines) do f.BackgroundColor3 = col f.BackgroundTransparency = 1 - clamp(S.FGridAlpha, 0, 1) end
		for _, s in ipairs(strokes) do s.Color = col end
		for _, e in ipairs(texts) do
			e[1].TextColor3 = col
			e[1].TextSize = math.max(8, math.floor(e[2] * S.FSize))
		end
		gridF.Visible = S.FGrid
		corners.Visible = S.FCorners
		cross.Visible = S.FCross
		recGrp.Visible = S.FRec
		batGrp.Visible = S.FBattery
		sigGrp.Visible = S.FSignal
		horizon.Visible = S.FHorizon
		expLbl.Visible = S.FExposure
		resLbl.Visible = S.FExposure
		telLbl.Visible = S.FTelemetry
		expLbl.Text = S.FExpText
		resLbl.Text = S.FResText
		lastVig = -1
		grade.Saturation = S.FSat
		grade.Contrast = S.FContrast
		grade.Brightness = S.FBright
		grade.Enabled = S.FGrade and g.Enabled
	end

	local noiseT = 0
	function O.update(dt)
		local show = S.FEnabled and (scriptableOn() or S.FAlsoFP)
		if g.Enabled ~= show then
			g.Enabled = show
			grade.Enabled = show and S.FGrade
		end
		if not show then return end

		local now = os.clock()
		local el = now - A.recStart

		if lastVig ~= S.FVignette then
			lastVig = S.FVignette
			for _, gr in ipairs(vigGrads) do gr.Transparency = NumberSequence.new(1 - clamp(S.FVignette, 0, 1), 1) end
		end

		recDot.BackgroundTransparency = (math.floor(now * 1.2) % 2 == 0) and 0 or 0.85
		timeLbl.Text = string.format("%02d:%02d:%02d", math.floor(el / 3600), math.floor(el / 60) % 60, math.floor(el) % 60)

		-- bateria simulada (só visual)
		local pct = 1
		if A.droneOn then pct = clamp(1 - el / math.max(S.FBatMin * 60, 1), 0.01, 1) end
		batFill.Size = UDim2.new(pct, -4 * pct, 1, -4)
		batLbl.Text = string.format("%d%%", math.floor(pct * 100 + 0.5))
		local low = pct < 0.2
		local lowCol = Color3.fromRGB(255, 60, 60)
		local blink = low and (math.floor(now * 2) % 2 == 0)
		batFill.BackgroundColor3 = low and lowCol or col
		batLbl.TextColor3 = blink and lowCol or col

		-- sinal e chiado conforme a distância até você
		local bars, noiseLvl = 4, 0
		if A.droneOn then
			local _, myRoot = charParts(LocalPlayer)
			if myRoot then
				local dist = (D.pos - myRoot.Position).Magnitude
				bars = dist < 150 and 4 or dist < 300 and 3 or dist < 500 and 2 or dist < 800 and 1 or 0
				noiseLvl = clamp((dist - 300) / 700, 0, 1) * S.FNoise
			end
			noiseLvl = clamp(noiseLvl + D.crashShake * 0.8 * S.FNoise, 0, 1)
		end
		local la = 1 - clamp(S.FLineAlpha, 0, 1)
		for i, b in ipairs(sigBars) do b.BackgroundTransparency = (i <= bars) and la or 0.75 end

		noiseT -= dt
		if noiseT <= 0 then
			noiseT = 0.06
			for _, n in ipairs(noise) do
				if math.random() < noiseLvl then
					n.Position = UDim2.new(0, 0, math.random(), 0)
					n.Size = UDim2.new(1, 0, 0, math.random(1, 6))
					n.BackgroundTransparency = 0.78 + math.random() * 0.15
				else
					n.BackgroundTransparency = 1
				end
			end
		end

		-- horizonte
		local cam = Workspace.CurrentCamera
		if cam then
			local cf = cam.CFrame
			hRot.Rotation = math.deg(math.asin(clamp(cf.RightVector.Y, -1, 1)))
			pitchLbl.Text = string.format("%+.0f°", math.deg(math.asin(clamp(cf.LookVector.Y, -1, 1))))
		end

		-- telemetria
		if A.droneOn then
			local _, myRoot = charParts(LocalPlayer)
			local dist = myRoot and (D.pos - myRoot.Position).Magnitude or 0
			local hv = Vector3.new(D.vel.X, 0, D.vel.Z).Magnitude
			telLbl.Text = string.format("D %dm   H %dm   HS %d km/h   VS %.1f m/s",
				math.floor(dist * 0.28), math.floor(D.pos.Y * 0.28), math.floor(hv * 0.28 * 3.6), D.vel.Y * 0.28)
		else
			telLbl.Text = ""
		end
	end

	O.gui = g
	O.grade = grade
	O.apply()
end

------------------------------------------------------------------------
-- MODO GRAVAÇÃO (esconde a UI do jogo)
------------------------------------------------------------------------
local CORE_TYPES = {
	Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Chat, Enum.CoreGuiType.EmotesMenu,
	Enum.CoreGuiType.Health, Enum.CoreGuiType.PlayerList,
}
M.hiddenGuis = {}
local cleanSaved, cleanConn = {}, nil

local function isOurGui(gui)
	return gui == A.menuGui or gui == A.overlayGui or gui == A.splashGui or gui == A.frameGui or gui == A.hintsGui
end

local function setCleanMode(on)
	if on == A.cleanMode then return end
	A.cleanMode = on
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if on then
		M.hiddenGuis = {}
		cleanSaved = {}
		for _, ct in ipairs(CORE_TYPES) do
			local ok, v = pcall(function() return StarterGui:GetCoreGuiEnabled(ct) end)
			cleanSaved[ct] = ok and v or false
			pcall(function() StarterGui:SetCoreGuiEnabled(ct, false) end)
		end
		local okT, topbar = pcall(function() return StarterGui:GetCore("TopbarEnabled") end)
		cleanSaved.topbar = not okT or topbar ~= false
		pcall(function() StarterGui:SetCore("TopbarEnabled", false) end)
		if pg then
			for _, gui in ipairs(pg:GetChildren()) do
				if gui:IsA("ScreenGui") and gui.Enabled and not isOurGui(gui) then
					M.hiddenGuis[gui] = true
					gui.Enabled = false
				end
			end
			cleanConn = pg.ChildAdded:Connect(function(child)
				if child:IsA("ScreenGui") and not isOurGui(child) and child.Enabled then
					M.hiddenGuis[child] = true
					child.Enabled = false
				end
			end)
		end
	else
		if cleanConn then cleanConn:Disconnect() cleanConn = nil end
		for _, ct in ipairs(CORE_TYPES) do
			if cleanSaved[ct] then pcall(function() StarterGui:SetCoreGuiEnabled(ct, true) end) end
		end
		if cleanSaved.topbar then pcall(function() StarterGui:SetCore("TopbarEnabled", true) end) end
		for gui in pairs(M.hiddenGuis) do
			if gui.Parent then gui.Enabled = true end
		end
		M.hiddenGuis = {}
	end
	refreshUI()
end

------------------------------------------------------------------------
-- CONTROLADOR DE ESTADOS
------------------------------------------------------------------------
local function freeMouse()
	if UIS.MouseBehavior ~= Enum.MouseBehavior.Default then UIS.MouseBehavior = Enum.MouseBehavior.Default end
	if not UIS.MouseIconEnabled then UIS.MouseIconEnabled = true end
end

local function dropMouseConns()
	if X.mouseConns then
		for _, c in ipairs(X.mouseConns) do pcall(function() c:Disconnect() end) end
	end
	X.mouseConns = {}
	pcall(function() RunService:UnbindFromRenderStep("RCMouse") end)
end

local function setMenu(open)
	A.menuOpen = open
	if M.gui then M.gui.Enabled = open end
	dropMouseConns()
	if open then
		-- o jogo pode retravar o mouse depois do nosso ajuste; por isso reforçamos em todas as camadas
		RunService:BindToRenderStep("RCMouse", Enum.RenderPriority.Last.Value, freeMouse)
		table.insert(X.mouseConns, RunService.Heartbeat:Connect(freeMouse))
		table.insert(X.mouseConns, RunService.Stepped:Connect(freeMouse))
		table.insert(X.mouseConns, UIS:GetPropertyChangedSignal("MouseBehavior"):Connect(function()
			if A.menuOpen then freeMouse() end
		end))
		table.insert(X.mouseConns, UIS:GetPropertyChangedSignal("MouseIconEnabled"):Connect(function()
			if A.menuOpen then freeMouse() end
		end))
		freeMouse()
		refreshUI(true)
		if M.popIn then M.popIn() end
	end
end

local function disableDrone()
	if not A.droneOn then return end
	A.droneOn = false
	A.autoMode = "None"
	pcall(function() RunService:UnbindFromRenderStep("RCDrone") end)
	setSink(false)

	local cam = Workspace.CurrentCamera
	if cam then
		cam.FieldOfView = D.saved.fov or 70
		cam.CameraType = D.saved.cameraType or Enum.CameraType.Custom
		if D.saved.subject then cam.CameraSubject = D.saved.subject end
	end
	UIS.MouseBehavior = D.saved.mouseBehavior or Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = D.saved.mouseIcon ~= false
	R.lastSet = nil
	R.sFov = nil
	applyCameraMode()
	refreshUI()
end

local function enableDrone()
	if A.droneOn then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	X.stopOthers("Drone")
	A.failsafeDone = false
	A.dolly, A.dollyD0 = false, nil
	D.saved = { cameraType = cam.CameraType, fov = cam.FieldOfView, subject = cam.CameraSubject,
		mouseBehavior = UIS.MouseBehavior, mouseIcon = UIS.MouseIconEnabled }
	A.autoMode = "None"
	R.lastSet = nil
	spawnDrone()
	A.droneOn = true
	A.recStart = os.clock()
	setSink(true)
	applyCameraMode()
	RunService:BindToRenderStep("RCDrone", Enum.RenderPriority.Camera.Value + 2, droneStep)
	refreshUI()
end

local function toggleDrone()
	if A.droneOn then disableDrone() else enableDrone() end
end

local function setRealistic(on)
	if on then X.stopOthers("Real") end
	S.Enabled = on
	if not on then
		R.lastSet = nil
		R.sFov = nil
		local cam = Workspace.CurrentCamera
		if cam and not A.droneOn then cam.FieldOfView = originalFov end
	end
	applyCameraMode()
	refreshUI()
end

local function setDefaultCamera()
	X.stopOthers(nil)
	if A.droneOn then disableDrone() end
	setRealistic(false)
end

local function setDroneType(v)
	S.DType = v
	D.angleYaw = yawFromLook(D.rot.LookVector)
	D.throttleLevel = D.thr
	refreshUI()
end

local function setAutoMode(m)
	if not A.droneOn or m == A.autoMode then return end
	local was = A.autoMode
	A.autoMode = m
	if was == "None" then
		D.followVel = D.vel
		local look = D.rot.LookVector
		D.followDir = Vector3.new(look.X, 0, look.Z)
		if D.followDir.Magnitude < 0.1 then D.followDir = Vector3.new(0, 0, -1) end
		D.followDir = D.followDir.Unit
		D.followRoll = 0
		setSink(false) -- libera WASD para dirigir o carro
	end
	if m == "Orbit" then
		local part = targetPart()
		if part then
			D.orbitAng = math.atan2(D.pos.Z - part.Position.Z, D.pos.X - part.Position.X)
		end
	end
	if m == "None" then
		D.vel = D.followVel
		D.angleYaw = yawFromLook(D.rot.LookVector)
		D.throttleLevel = D.thr
		setSink(true)
	end
	refreshUI()
end

local function nextTarget()
	local list = { LocalPlayer }
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer then table.insert(list, p) end
	end
	local idx = table.find(list, A.target) or 1
	A.target = list[idx % #list + 1]
	refreshFilter()
	refreshUI()
end

local function resetDrone()
	if not A.droneOn then return end
	if A.autoMode ~= "None" then A.autoMode = "None" end
	setSink(true)
	spawnDrone()
	refreshUI()
end

local function setBind(id, keyName)
	for other, name in pairs(binds) do
		if other ~= id and name == keyName then binds[other] = binds[id] end -- troca se já estava em uso
	end
	binds[id] = keyName
	if A.pathOn then task.defer(function() X.setNumSink(true) end) end
	rebuildKC()
	if A.droneOn and A.autoMode == "None" then setSink(true) end
end

local function onAction(id)
	if id == "Menu" then setMenu(not A.menuOpen) return end
	if id == "Drone" then toggleDrone() return end
	if id == "Realistic" then setRealistic(not S.Enabled) return end
	if id == "Filter" then S.FEnabled = not S.FEnabled O.apply() refreshUI() return end
	if id == "Clean" then setCleanMode(not A.cleanMode) return end
	if X.onAction(id) then return end
	if not A.droneOn then return end

	if id == "Mode" then
		local order = { "Normal", "FPV", "Pro" }
		local idx = table.find(order, S.DType) or 2
		setDroneType(order[idx % 3 + 1])
	elseif id == "Follow" then setAutoMode(A.autoMode == "Follow" and "None" or "Follow")
	elseif id == "Orbit" then setAutoMode(A.autoMode == "Orbit" and "None" or "Orbit")
	elseif id == "Target" then nextTarget()
	elseif id == "Collide" then S.DCollisions = not S.DCollisions refreshUI()
	elseif id == "Throttle" then S.DClassic = not S.DClassic D.throttleLevel = D.thr refreshUI()
	elseif id == "Reset" then resetDrone()
	elseif id == "TiltUp" or id == "TiltDown" then
		local d = (id == "TiltUp") and 5 or -5
		if A.autoMode ~= "None" then
			S.DFollowHeight = clamp(S.DFollowHeight + d / 5, 0, 60)
		elseif S.DType ~= "Normal" then
			S.DTilt = clamp(S.DTilt + d, -45, 80)
		else
			S.DGimbal = clamp(S.DGimbal + d, -45, 80)
		end
		refreshUI()
	end
end

------------------------------------------------------------------------
-- SALVAR / CARREGAR
------------------------------------------------------------------------
local function saveConfig()
	return pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode({ settings = S, binds = binds, presets = X.PRE, profiles = X.PROF })) end)
end
local function loadConfig()
	return pcall(function()
		if not (isfile and isfile(CONFIG_FILE)) then error("sem arquivo") end
		local data = HttpService:JSONDecode(readfile(CONFIG_FILE))
		if type(data.presets) == "table" then
			for _, c in ipairs({ "drone", "real", "path" }) do
				X.PRE[c] = type(data.presets[c]) == "table" and data.presets[c] or {}
		end
		end
		if type(data.profiles) == "table" then X.PROF = data.profiles end
		for k, v in pairs(data.settings or {}) do
			if DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]) then S[k] = v end
		end
		for id, name in pairs(data.binds or {}) do
			if BIND_IDS[id] and type(name) == "string" and validKey(name) then binds[id] = name end
		end
		rebuildKC()
	end)
end
pcall(loadConfig)
applyCameraMode()

------------------------------------------------------------------------
-- MOD MENU
------------------------------------------------------------------------
------------------------------------------------------------------------
-- MÓDULOS EXTRAS: Path / Freecam / Rig / Dolly / Efeitos / Presets / Atalhos
------------------------------------------------------------------------
for i, n in ipairs({ "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" }) do
	KEYSHOW[n] = tostring(i - 1)
end

local BAR_ASPECTS = { { "16:9", 16 / 9 }, { "1.85:1", 1.85 }, { "2.39:1", 2.39 }, { "2.76:1", 2.76 }, { "1:1", 1 } }
local PHONE_ASPECTS = { { "9:16", 9 / 16 }, { "4:5", 0.8 }, { "1:1", 1 } }

local function camSave()
	local cam = Workspace.CurrentCamera
	return { cameraType = cam.CameraType, fov = cam.FieldOfView, subject = cam.CameraSubject,
		mouseBehavior = UIS.MouseBehavior, mouseIcon = UIS.MouseIconEnabled }
end
local function camRestore(s)
	local cam = Workspace.CurrentCamera
	if cam and s then
		cam.FieldOfView = s.fov or 70
		cam.CameraType = s.cameraType or Enum.CameraType.Custom
		if s.subject then cam.CameraSubject = s.subject end
	end
	UIS.MouseBehavior = (s and s.mouseBehavior) or Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = (not s) or s.mouseIcon ~= false
end

local function catmull(p0, p1, p2, p3, t)
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end
local function angLerp(a, b, t)
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * t
end

local P = { points = {}, cf = CFrame.new(), fov = 70, idx = 0, tt = 1, dur = 1, playing = false, pending = false, seg = 1, u = 0 }
local F = { pos = Vector3.zero, vel = Vector3.zero, yaw = 0, pitch = 0, roll = 0, cyaw = 0, cpitch = 0, croll = 0, curFov = 70 }
local G = { cf = nil }
local FXI = {}
X.P = P
X.setAutoMode = setAutoMode
X.fxStart = os.clock()
X.motionNow = 0

------------------------------------------------------------------------
-- Exclusão mútua entre as câmeras
------------------------------------------------------------------------
function X.stopOthers(except)
	if except ~= "Drone" and A.droneOn then disableDrone() end
	if except ~= "Free" and A.freeOn then X.freeDisable() end
	if except ~= "Path" and A.pathOn then X.pathDisable() end
	if except ~= "Rig" and A.rigOn then X.rigDisable() end
end

------------------------------------------------------------------------
-- DOLLY ZOOM (drone / freecam): o alvo mantém o tamanho, o fundo "respira"
------------------------------------------------------------------------
function X.dollyFov(camPos, baseFov)
	if not A.dolly or not (A.droneOn or A.freeOn) then return baseFov end
	local part = targetPart()
	if not part then return baseFov end
	local d = (part.Position - camPos).Magnitude
	if not A.dollyD0 then A.dollyD0, A.dollyF0 = math.max(d, 1), baseFov end
	local f = 2 * math.atan(math.tan(rad(A.dollyF0) / 2) * A.dollyD0 / math.max(d, 1))
	return clamp(math.deg(f), 5, 120)
end
function X.dollyToggle()
	A.dolly = not A.dolly
	A.dollyD0 = nil
	refreshUI()
end

------------------------------------------------------------------------
-- PATH MODE (cenas 1-9 + rota)
------------------------------------------------------------------------
local function pathUI() if M.rebuildPath then M.rebuildPath() end end

function X.pathAdd()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	table.insert(P.points, { cf = cam.CFrame, fov = cam.FieldOfView })
	pathUI()
end
function X.pathRemove(i)
	table.remove(P.points, i)
	if P.idx > #P.points then P.idx = #P.points end
	pathUI()
end
function X.pathUpdatePoint(i)
	local cam = Workspace.CurrentCamera
	if cam and P.points[i] then
		P.points[i].cf = cam.CFrame
		P.points[i].fov = cam.FieldOfView
		pathUI()
	end
end
function X.pathMove(i, d)
	local j = i + d
	if j < 1 or j > #P.points then return end
	P.points[i], P.points[j] = P.points[j], P.points[i]
	if P.idx == i then P.idx = j elseif P.idx == j then P.idx = i end
	pathUI()
end
function X.pathClear()
	P.points = {}
	P.idx = 0
	P.playing, P.pending, P.to = false, false, nil
	pathUI()
end

function X.pathGo(i)
	local pt = P.points[i]
	if not pt or not A.pathOn then return end
	P.idx = i
	P.playing, P.pending = false, false
	P.from, P.fovFrom = P.cf, P.fov
	P.to, P.fovTo = pt.cf, pt.fov
	P.tt = 0
	P.dur = math.max(S.PTransition, 0)
	pathUI()
end

function X.pathPlay()
	if not A.pathOn or #P.points < 2 then return end
	if P.playing or P.pending then
		P.playing, P.pending, P.to = false, false, nil
		return
	end
	X.pathGo(1)
	P.pending = true
end

local function pathStep(dt)
	if not A.pathOn then return end
	dt = math.min(dt, 0.1)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	cam.CameraType = Enum.CameraType.Scriptable
	UIS.MouseBehavior = Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = true

	if P.playing then
		local n = #P.points
		local p1, p2 = P.points[P.seg], P.points[P.seg + 1]
		if n < 2 or not p1 or not p2 then
			P.playing = false
		else
			local p0 = P.points[P.seg - 1] or p1
			local p3 = P.points[P.seg + 2] or p2
			local len = (p2.cf.Position - p1.cf.Position).Magnitude
			local segT = math.max(len / math.max(S.PSpeed, 1), 0.4)
			P.u += dt / segT
			local u = clamp(P.u, 0, 1)
			local e = S.PEase and (u * u * (3 - 2 * u)) or u
			local pos = catmull(p0.cf.Position, p1.cf.Position, p2.cf.Position, p3.cf.Position, e)
			P.cf = CFrame.new(pos) * p1.cf.Rotation:Lerp(p2.cf.Rotation, e)
			P.fov = lerp(p1.fov, p2.fov, e)
			P.idx = P.seg + (u > 0.5 and 1 or 0)
			if P.u >= 1 then
				P.u -= 1
				P.seg += 1
				if P.seg >= n then
					if S.PLoop then
						P.from, P.fovFrom = P.cf, P.fov
						P.to, P.fovTo = P.points[1].cf, P.points[1].fov
						P.tt, P.dur = 0, math.max(S.PTransition, 0.3)
						P.playing, P.pending = false, true
						P.idx = 1
					else
						P.playing = false
						P.idx = n
					end
				end
			end
		end
	elseif P.to then
		P.tt += dt
		local a = (P.dur <= 0) and 1 or clamp(P.tt / P.dur, 0, 1)
		a = a * a * (3 - 2 * a)
		P.cf = P.from:Lerp(P.to, a)
		P.fov = lerp(P.fovFrom, P.fovTo, a)
		if a >= 1 then
			if P.pending then
				P.playing, P.pending, P.seg, P.u = true, false, 1, 0
			end
			P.to = nil
		end
	end

	local cf = P.cf
	local part = targetPart()
	if S.PLook and part then
		local want = CFrame.lookAt(cf.Position, part.Position + part.AssemblyLinearVelocity * 0.1)
		P.lookCF = P.lookCF and P.lookCF:Lerp(want, alphaFor(S.PLookSmooth, dt)) or want
		cf = CFrame.new(cf.Position) * P.lookCF.Rotation
	else
		P.lookCF = nil
	end
	if S.PShake > 0 then
		local t, sh = os.clock(), S.PShake
		cf = cf * CFrame.Angles(math.noise(t * 0.9, 1.1, 0) * rad(0.8) * sh, math.noise(2.2, t * 0.8, 0) * rad(0.8) * sh,
			math.noise(t * 0.7, 4.4, 0) * rad(0.5) * sh)
	end
	cam.CFrame = cf
	cam.Focus = cf
	cam.FieldOfView = clamp(P.fov, 5, 120)
end

function X.setNumSink(on)
	CAS:UnbindAction("RCPathSink")
	if on and S.PSink then
		local keys = {}
		for i = 1, 9 do
			local k = KC["Scene" .. i]
			if k then table.insert(keys, k) end
		end
		if #keys > 0 then
			CAS:BindActionAtPriority("RCPathSink", function() return Enum.ContextActionResult.Sink end,
				false, Enum.ContextActionPriority.High.Value, table.unpack(keys))
		end
	end
end

function X.pathEnable()
	if A.pathOn then return end
	X.stopOthers("Path")
	local cam = Workspace.CurrentCamera
	if not cam then return end
	X.saved = camSave()
	P.cf, P.fov = cam.CFrame, cam.FieldOfView
	P.to, P.playing, P.pending, P.lookCF = nil, false, false, nil
	A.pathOn = true
	A.recStart = os.clock()
	R.lastSet = nil
	applyCameraMode()
	X.setNumSink(true)
	RunService:BindToRenderStep("RCPath", Enum.RenderPriority.Camera.Value + 2, pathStep)
	if #P.points > 0 then X.pathGo((P.idx >= 1 and P.idx <= #P.points) and P.idx or 1) end
	refreshUI()
end
function X.pathDisable()
	if not A.pathOn then return end
	A.pathOn = false
	pcall(function() RunService:UnbindFromRenderStep("RCPath") end)
	X.setNumSink(false)
	camRestore(X.saved)
	R.lastSet, R.sFov = nil, nil
	applyCameraMode()
	refreshUI()
end

------------------------------------------------------------------------
-- FREECAM
------------------------------------------------------------------------
local function freeStep(dt)
	if not A.freeOn then return end
	dt = math.min(dt, 0.1)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	cam.CameraType = Enum.CameraType.Scriptable
	UIS.MouseIconEnabled = A.menuOpen
	UIS.MouseBehavior = A.menuOpen and Enum.MouseBehavior.Default or Enum.MouseBehavior.LockCenter

	local isTyping = typing()
	local md = Vector2.zero
	if not A.menuOpen and not isTyping then md = UIS:GetMouseDelta() end
	local sens = rad(0.2 * S.XLook)
	local inv = S.XInvertY and -1 or 1
	F.yaw = F.yaw - md.X * sens
	F.pitch = clamp(F.pitch - md.Y * sens * inv, -rad(89), rad(89))

	local part = targetPart()
	if S.XLock and part then
		local d = part.Position - F.pos
		if d.Magnitude > 0.1 then
			F.yaw = math.atan2(-d.X, -d.Z)
			F.pitch = math.asin(clamp(d.Unit.Y, -1, 1))
		end
	end

	local rr = 0
	if not isTyping then rr = (isDown("RollR") and 1 or 0) - (isDown("RollL") and 1 or 0) end
	F.roll = F.roll - rr * rad(S.XRollSpeed) * dt
	if rr == 0 and S.XLevel then F.roll = F.roll * exp(-3 * dt) end

	local a = alphaFor(S.XSmoothLook, dt)
	F.cyaw = angLerp(F.cyaw, F.yaw, a)
	F.cpitch = lerp(F.cpitch, F.pitch, a)
	F.croll = lerp(F.croll, F.roll, a)
	local rot = CFrame.fromEulerAnglesYXZ(F.cpitch, F.cyaw, F.croll)

	local mv = Vector3.zero
	if not isTyping then
		mv = rot.LookVector * axis("ThrDown", "ThrUp") + rot.RightVector * axis("YawL", "YawR")
			+ Vector3.new(0, 1, 0) * axis("RollL2", "RollR2")
	end
	local spd = S.XSpeed
	if not isTyping then
		if isDown("FreeBoost") then spd = spd * S.XBoost end
		if isDown("FreeSlow") then spd = spd * S.XSlow end
	end
	local tv = mv.Magnitude > 0.01 and mv.Unit * spd or Vector3.zero
	F.vel = F.vel:Lerp(tv, alphaFor(S.XSmoothMove, dt))

	local step = F.vel * dt
	if S.XCollide and step.Magnitude > 1e-4 then
		local r = Workspace:Raycast(F.pos, step + step.Unit * 1.2, rayParams)
		if r then
			F.pos = r.Position - step.Unit * 1.2
			F.vel = Vector3.zero
		else
			F.pos = F.pos + step
		end
	else
		F.pos = F.pos + step
	end

	local t = os.clock()
	local hh = S.XHandheld
	local shake = CFrame.new()
	if hh > 0 then
		shake = CFrame.Angles(math.noise(t * 0.9, 1.1, 0) * rad(0.9) * hh, math.noise(2.2, t * 0.8, 0) * rad(0.9) * hh,
			math.noise(t * 0.7, 4.4, 0) * rad(0.6) * hh)
	end
	local cf = CFrame.new(F.pos) * rot * shake
	local fovT = S.XFOV + S.XSpeedFOV * clamp(F.vel.Magnitude / 100, 0, 1)
	F.curFov = lerp(F.curFov, fovT, alphaFor(0.5, dt))

	cam.CFrame = cf
	cam.Focus = cf
	cam.FieldOfView = X.dollyFov(F.pos, F.curFov)
end

function X.freeEnable()
	if A.freeOn then return end
	X.stopOthers("Free")
	local cam = Workspace.CurrentCamera
	if not cam then return end
	X.saved = camSave()
	local look = cam.CFrame.LookVector
	F.pos = cam.CFrame.Position
	F.yaw = math.atan2(-look.X, -look.Z)
	F.pitch = math.asin(clamp(look.Y, -1, 1))
	F.roll = 0
	F.cyaw, F.cpitch, F.croll = F.yaw, F.pitch, 0
	F.vel = Vector3.zero
	F.curFov = cam.FieldOfView
	A.freeOn = true
	A.dolly, A.dollyD0 = false, nil
	A.recStart = os.clock()
	R.lastSet = nil
	refreshFilter()
	setSink(true)
	applyCameraMode()
	RunService:BindToRenderStep("RCFree", Enum.RenderPriority.Camera.Value + 2, freeStep)
	refreshUI()
end
function X.freeDisable()
	if not A.freeOn then return end
	A.freeOn = false
	A.dolly = false
	pcall(function() RunService:UnbindFromRenderStep("RCFree") end)
	setSink(false)
	camRestore(X.saved)
	R.lastSet, R.sFov = nil, nil
	applyCameraMode()
	refreshUI()
end
function X.freeToggle()
	if A.freeOn then X.freeDisable() else X.freeEnable() end
end

------------------------------------------------------------------------
-- RIG NO CARRO (câmera presa ao veículo do alvo)
------------------------------------------------------------------------
local function rigStep(dt)
	if not A.rigOn then return end
	dt = math.min(dt, 0.1)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	cam.CameraType = Enum.CameraType.Scriptable
	UIS.MouseBehavior = Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = true
	local part = targetPart()
	if not part then return end
	local want = part.CFrame * CFrame.new(S.ZX, S.ZY, S.ZZ) * CFrame.fromEulerAnglesYXZ(rad(S.ZPitch), rad(S.ZYaw), 0)
	G.cf = G.cf and G.cf:Lerp(want, alphaFor(S.ZSmooth, dt)) or want
	local sp = part.AssemblyLinearVelocity.Magnitude
	local t = os.clock()
	local sh = clamp(sp / 120, 0, 1.5) * S.ZShake
	local cf = G.cf * CFrame.Angles(math.noise(t * 28, 1.1, 0) * rad(0.35) * sh, math.noise(2.3, t * 26, 0) * rad(0.35) * sh,
		math.noise(t * 22, 4.1, 0) * rad(0.3) * sh)
	cam.CFrame = cf
	cam.Focus = cf
	cam.FieldOfView = S.ZFOV + S.ZFOVBoost * clamp(sp / 150, 0, 1)
end

function X.rigEnable()
	if A.rigOn then return end
	X.stopOthers("Rig")
	local cam = Workspace.CurrentCamera
	if not cam then return end
	X.saved = camSave()
	G.cf = nil
	A.rigOn = true
	A.recStart = os.clock()
	R.lastSet = nil
	applyCameraMode()
	RunService:BindToRenderStep("RCRig", Enum.RenderPriority.Camera.Value + 2, rigStep)
	refreshUI()
end
function X.rigDisable()
	if not A.rigOn then return end
	A.rigOn = false
	pcall(function() RunService:UnbindFromRenderStep("RCRig") end)
	camRestore(X.saved)
	R.lastSet, R.sFov = nil, nil
	applyCameraMode()
	refreshUI()
end
function X.rigToggle()
	if A.rigOn then X.rigDisable() else X.rigEnable() end
end
function X.rigPreset(x, y, z, pitch, yaw)
	S.ZX, S.ZY, S.ZZ, S.ZPitch, S.ZYaw = x, y, z, pitch, yaw
	G.cf = nil
	refreshUI()
end

------------------------------------------------------------------------
-- Pânico / Modo foto / Roda do mouse
------------------------------------------------------------------------
function X.panic()
	X.stopOthers(nil)
	A.dolly, A.lookBack = false, false
	setCleanMode(false)
	S.FxEnabled = false
	X.fxApply()
	setRealistic(false)
	setMenu(false)
end

function X.photo(sec)
	if X.photoBusy then return end
	X.photoBusy = true
	local wasClean = A.cleanMode
	setMenu(false)
	setCleanMode(true)
	A.hintsHidden = true
	task.delay(sec, function()
		A.hintsHidden = false
		if not A.destroyed then
			if not wasClean then setCleanMode(false) end
			setMenu(true)
		end
		X.photoBusy = false
	end)
end

function X.wheel(input)
	if input.UserInputType ~= Enum.UserInputType.MouseWheel or A.menuOpen then return false end
	if A.freeOn then S.XFOV = clamp(S.XFOV - input.Position.Z * 3, 5, 120) return true end
	if A.rigOn then S.ZFOV = clamp(S.ZFOV - input.Position.Z * 3, 20, 120) return true end
	return false
end

------------------------------------------------------------------------
-- Teclas dos módulos
------------------------------------------------------------------------
function X.onAction(id)
	if id == "LookBack" then
		if not S.VBackHold then A.lookBack = not A.lookBack end
		return true
	end
	if id == "Path" then
		if A.pathOn then X.pathDisable() else X.pathEnable() end
		return true
	end
	if id == "PathAdd" then X.pathAdd() return true end
	if id == "Free" then X.freeToggle() return true end
	if id == "Rig" then X.rigToggle() return true end
	if id == "Dolly" then X.dollyToggle() return true end
	if id == "Panic" then X.panic() return true end
	if id == "Home" then
		if A.droneOn then setAutoMode(A.autoMode == "Home" and "None" or "Home") end
		return true
	end
	if id == "Target" and (A.freeOn or A.rigOn or A.pathOn) then
		nextTarget()
		return true
	end
	if A.pathOn then
		local n = tonumber(string.match(id, "^Scene(%d)$"))
		local cnt = #P.points
		if n then X.pathGo(n) return true end
		if cnt > 0 and id == "PathPrev" then X.pathGo(P.idx <= 1 and cnt or P.idx - 1) return true end
		if cnt > 0 and id == "PathNext" then X.pathGo(P.idx >= cnt and 1 or P.idx + 1) return true end
		if id == "PathPlay" then X.pathPlay() return true end
	end
	return false
end

------------------------------------------------------------------------
-- EFEITOS DE VÍDEO: barras de cinema, moldura de celular, bloom, DOF, blur
------------------------------------------------------------------------
local function buildFrameGui()
	local g = mk("ScreenGui", { Name = "RCFrame", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 890,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
	parentGui(g)
	A.frameGui = g
	local function box()
		return mk("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Visible = false }, g)
	end
	local bars = { top = box(), bot = box(), left = box(), right = box() }
	local dim = { top = box(), bot = box(), left = box(), right = box() }
	local ui = mk("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false }, g)

	local WHT, YEL = Color3.new(1, 1, 1), Color3.fromRGB(255, 214, 10)
	local gl = {}
	for i = 1, 2 do
		table.insert(gl, mk("Frame", { Position = UDim2.new(i / 3, 0, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = WHT, BackgroundTransparency = 0.6, BorderSizePixel = 0 }, ui))
		table.insert(gl, mk("Frame", { Position = UDim2.new(0, 0, i / 3, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = WHT, BackgroundTransparency = 0.6, BorderSizePixel = 0 }, ui))
	end
	local dot = mk("Frame", { Position = UDim2.fromOffset(18, 28), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.fromRGB(255, 59, 48), BorderSizePixel = 0 }, ui)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	local tl = mk("TextLabel", { Position = UDim2.fromOffset(34, 20), Size = UDim2.fromOffset(110, 26), BackgroundTransparency = 1, Text = "00:00",
		Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = WHT, TextXAlignment = Enum.TextXAlignment.Left }, ui)
	mk("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 20), Size = UDim2.fromOffset(90, 26), BackgroundTransparency = 1,
		Text = "4K  60", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = WHT, TextXAlignment = Enum.TextXAlignment.Right }, ui)
	local focus = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(78, 78), BackgroundTransparency = 1 }, ui)
	mk("UIStroke", { Color = YEL, Thickness = 1.5 }, focus)
	mk("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -158), Size = UDim2.fromOffset(320, 22), BackgroundTransparency = 1, RichText = true,
		Text = 'CINEMÁTICO      <font color="rgb(255,214,10)"><b>VÍDEO</b></font>      FOTO', Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = WHT }, ui)
	mk("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -122), Size = UDim2.fromOffset(240, 26), BackgroundTransparency = 1, RichText = true,
		Text = '0.5      <font color="rgb(255,214,10)"><b>1x</b></font>      2', Font = Enum.Font.GothamMedium, TextSize = 15, TextColor3 = WHT }, ui)
	local ring = mk("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40), Size = UDim2.fromOffset(66, 66), BackgroundTransparency = 1 }, ui)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
	mk("UIStroke", { Color = WHT, Thickness = 3 }, ring)
	local inner = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(48, 48), BackgroundColor3 = Color3.fromRGB(255, 59, 48), BorderSizePixel = 0 }, ring)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, inner)

	local function fit(b, aspect, transp, on, W, H)
		for _, f in pairs(b) do f.Visible = on end
		if not on then return end
		local sw, th = 0, 0
		if W / H > aspect then sw = (W - H * aspect) / 2 else th = (H - W / aspect) / 2 end
		b.left.Position, b.left.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(sw, H)
		b.right.Position, b.right.Size = UDim2.fromOffset(W - sw, 0), UDim2.fromOffset(sw, H)
		b.top.Position, b.top.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(W, th)
		b.bot.Position, b.bot.Size = UDim2.fromOffset(0, H - th), UDim2.fromOffset(W, th)
		for _, f in pairs(b) do f.BackgroundTransparency = transp end
	end

	function X.layoutFrame()
		local W, H = g.AbsoluteSize.X, g.AbsoluteSize.Y
		if W < 10 or H < 10 then return end
		local barAsp = BAR_ASPECTS[clamp(S.FxBarIdx, 1, #BAR_ASPECTS)][2]
		local phAsp = PHONE_ASPECTS[clamp(S.FxPhoneIdx, 1, #PHONE_ASPECTS)][2]
		fit(bars, barAsp, 1 - clamp(S.FxBarAlpha, 0, 1), S.FxBars, W, H)
		fit(dim, phAsp, 1 - clamp(S.FxPhoneDim, 0, 1), S.FxPhone, W, H)
		local showUi = S.FxPhone and S.FxPhoneUI
		ui.Visible = showUi
		if showUi then
			local w, h
			if W / H > phAsp then w, h = H * phAsp, H else w, h = W, W / phAsp end
			ui.Position = UDim2.fromOffset((W - w) / 2, (H - h) / 2)
			ui.Size = UDim2.fromOffset(w, h)
			for _, l in ipairs(gl) do l.Visible = S.FxPhoneGrid end
			local now = os.clock()
			local el = now - X.fxStart
			dot.BackgroundTransparency = (math.floor(now * 1.2) % 2 == 0) and 0 or 0.8
			inner.BackgroundTransparency = (math.floor(now * 1.2) % 2 == 0) and 0 or 0.6
			tl.Text = string.format("%02d:%02d", math.floor(el / 60) % 100, math.floor(el) % 60)
		end
	end
end

function X.hintText()
	local function k(id) return KEYSHOW[binds[id]] or binds[id] end
	local tail = "\n" .. k("Panic") .. " pânico  |  " .. k("Menu") .. " menu"
	if A.pathOn then
		return "PATH\n" .. k("Scene1") .. "–" .. k("Scene9") .. " cenas   " .. k("PathPrev") .. "/" .. k("PathNext") .. " anterior/próxima\n"
			.. k("PathPlay") .. " tocar rota   " .. k("PathAdd") .. " + ponto   " .. k("Path") .. " sair" .. tail
	elseif A.freeOn then
		return "FREECAM\n[" .. k("ThrUp") .. k("YawL") .. k("ThrDown") .. k("YawR") .. "] mover   " .. k("RollL2") .. "/" .. k("RollR2") .. " descer/subir\n"
			.. k("FreeBoost") .. " turbo   " .. k("FreeSlow") .. " lento   " .. k("Dolly") .. " dolly zoom\n"
			.. k("PathAdd") .. " + ponto   " .. k("Free") .. " sair" .. tail
	elseif A.rigOn then
		return "RIG NO CARRO\n" .. k("Target") .. " trocar alvo   " .. k("PathAdd") .. " + ponto   " .. k("Rig") .. " sair" .. tail
	elseif A.droneOn then
		return "DRONE\n" .. k("Mode") .. " tipo   " .. k("Follow") .. " seguir   " .. k("Orbit") .. " orbitar   " .. k("Home") .. " voltar\n"
			.. k("Reset") .. " reset   " .. k("PathAdd") .. " + ponto   " .. k("Dolly") .. " dolly zoom   " .. k("Drone") .. " sair" .. tail
	end
	return k("LookBack") .. " olhar para trás\n" .. k("Drone") .. " drone   " .. k("Free") .. " freecam   " .. k("Path") .. " path   " .. k("Rig") .. " rig" .. tail
end

function X.fxApply()
	if not FXI.bloom then return end
	local on = S.FxEnabled
	if on and not X.fxWasOn then X.fxStart = os.clock() end
	X.fxWasOn = on
	FXI.bloom.Intensity, FXI.bloom.Size, FXI.bloom.Threshold = S.FxBloomInt, S.FxBloomSize, S.FxBloomThr
	FXI.bloom.Enabled = on and S.FxBloom
	FXI.sun.Intensity, FXI.sun.Spread = S.FxSunInt, 0.6
	FXI.sun.Enabled = on and S.FxSun
	FXI.dof.FarIntensity, FXI.dof.NearIntensity = S.FxDofFar, S.FxDofNear
	FXI.dof.FocusDistance, FXI.dof.InFocusRadius = S.FxDofDist, S.FxDofRadius
	FXI.dof.Enabled = on and S.FxDof
end

function X.buildFx()
	local function eff(class, name)
		local e = mk(class, { Name = name, Enabled = false })
		pcall(function() e.Parent = Lighting end)
		return e
	end
	FXI.bloom = eff("BloomEffect", "RC_Bloom")
	FXI.sun = eff("SunRaysEffect", "RC_Sun")
	FXI.dof = eff("DepthOfFieldEffect", "RC_Dof")
	FXI.blur = eff("BlurEffect", "RC_Blur")
	buildFrameGui()
	X.ready = true
	X.fxApply()
end

function X.update(dt)
	if not X.ready or A.destroyed then return end
	local cam = Workspace.CurrentCamera

	-- desfoque de movimento (pela velocidade da câmera)
	local target = 0
	if S.FxEnabled and S.FxMotion > 0 and cam and dt > 0 then
		local cf = cam.CFrame
		if X.lastPos then
			local sp = (cf.Position - X.lastPos).Magnitude / dt
			local rv = math.acos(clamp(cf.LookVector:Dot(X.lastLook), -1, 1)) / dt
			target = clamp(sp / 250 + rv / 4, 0, 1) * 16 * S.FxMotion
		end
		X.lastPos, X.lastLook = cf.Position, cf.LookVector
	else
		X.lastPos = nil
	end
	X.motionNow = lerp(X.motionNow, target, 1 - exp(-dt * 8))
	local sz = S.FxBlur + X.motionNow
	FXI.blur.Size = clamp(sz, 0, 40)
	FXI.blur.Enabled = S.FxEnabled and sz > 0.05

	-- barras de cinema / moldura de celular
	if A.frameGui then
		local show = S.FxEnabled and (S.FxBars or S.FxPhone)
		if A.frameGui.Enabled ~= show then A.frameGui.Enabled = show end
		if show then X.layoutFrame() end
	end


end

function X.cleanup()
	for _, i in pairs(FXI) do pcall(function() i:Destroy() end) end
	for _, g in ipairs({ A.frameGui, A.hintsGui }) do
		if g then pcall(function() g:Destroy() end) end
	end
	pcall(function() CAS:UnbindAction("RCPathSink") end)
end

------------------------------------------------------------------------
-- PRESETS (drone / câmera realista / path+freecam+rig) e PERFIS POR JOGO
------------------------------------------------------------------------
local REAL_SET = { Height = true, FOV = true, FOVBoost = true, StepIntensity = true, StepSpeed = true, Sway = true, Roll = true,
	Landing = true, Breath = true, SmoothBob = true, SmoothRoll = true, SmoothFOV = true, SmoothHeight = true }

local function catKeys(cat)
	local keys = {}
	for k in pairs(DEFAULTS) do
		local c = string.sub(k, 1, 1)
		if (cat == "drone" and c == "D") or (cat == "real" and (c == "V" or REAL_SET[k]))
			or (cat == "path" and (c == "P" or c == "X" or c == "Z")) then
			table.insert(keys, k)
		end
	end
	return keys
end

function X.snapshot(cat)
	local d = {}
	for _, k in ipairs(catKeys(cat)) do d[k] = S[k] end
	if cat == "path" then
		d.__points = {}
		for _, pt in ipairs(P.points) do
			table.insert(d.__points, { c = { pt.cf:GetComponents() }, f = pt.fov })
		end
	end
	return d
end

function X.applyData(cat, d)
	local allowed = {}
	for _, k in ipairs(catKeys(cat)) do allowed[k] = true end
	for k, v in pairs(d) do
		if allowed[k] and DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]) then S[k] = v end
	end
	if cat == "path" and type(d.__points) == "table" then
		P.points = {}
		for _, e in ipairs(d.__points) do
			if type(e.c) == "table" and #e.c == 12 then
				table.insert(P.points, { cf = CFrame.new(table.unpack(e.c)), fov = tonumber(e.f) or 70 })
			end
		end
		P.idx = math.min(P.idx, #P.points)
		P.playing, P.pending, P.to = false, false, nil
		pathUI()
	end
	if cat == "drone" then
		D.angleYaw = yawFromLook(D.rot.LookVector)
	end
	applyCameraMode()
	if O.apply then O.apply() end
	X.fxApply()
	refreshUI(true)
end

function X.presetSave(cat, name)
	if not name or name == "" then name = "Preset " .. (#X.PRE[cat] + 1) end
	table.insert(X.PRE[cat], { name = name, data = X.snapshot(cat) })
	saveConfig()
	if M.presetRebuild and M.presetRebuild[cat] then M.presetRebuild[cat]() end
end
function X.presetOverwrite(cat, i)
	if X.PRE[cat][i] then
		X.PRE[cat][i].data = X.snapshot(cat)
		saveConfig()
	end
end
function X.presetDelete(cat, i)
	table.remove(X.PRE[cat], i)
	saveConfig()
	if M.presetRebuild and M.presetRebuild[cat] then M.presetRebuild[cat]() end
end

function X.exportCode(cat)
	return HttpService:JSONEncode({ cat = cat, data = X.snapshot(cat) })
end
function X.importCode(str)
	local ok, d = pcall(function() return HttpService:JSONDecode(str) end)
	if not ok or type(d) ~= "table" or type(d.data) ~= "table" or not X.PRE[d.cat] then return false end
	X.applyData(d.cat, d.data)
	X.presetSave(d.cat, "Importado " .. (#X.PRE[d.cat] + 1))
	return true
end

function X.snapshotAll()
	local d = {}
	for k, v in pairs(S) do
		if not (string.sub(k, 1, 4) == "Menu" or k == "Splash" or k == "AutoProfile" or k == "HintsOn") then d[k] = v end
	end
	return d
end
function X.saveProfile()
	X.PROF[tostring(game.PlaceId)] = X.snapshotAll()
	return saveConfig()
end
function X.loadProfile()
	local d = X.PROF[tostring(game.PlaceId)]
	if type(d) ~= "table" then return false end
	for k, v in pairs(d) do
		if DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]) then S[k] = v end
	end
	return true
end
function X.deleteProfile()
	X.PROF[tostring(game.PlaceId)] = nil
	return saveConfig()
end

local C = {
	BG = Color3.fromRGB(22, 19, 32), SIDE = Color3.fromRGB(16, 14, 24), ELEM = Color3.fromRGB(33, 29, 46),
	ELEM2 = Color3.fromRGB(48, 43, 66), TEXT = Color3.fromRGB(240, 238, 248), MUTED = Color3.fromRGB(150, 145, 172),
}

local function buildMenu()
	local gui = mk("ScreenGui", { Name = "RealisticsCamsMenu", ResetOnSpawn = false, IgnoreGuiInset = true,
		DisplayOrder = 999, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	parentGui(gui)
	M.gui = gui
	A.menuGui = gui

	local W, H, HEAD = 680, 500, 54
	local main = mk("Frame", { Name = "Main", Size = UDim2.fromOffset(W, H), Position = UDim2.fromOffset(40, 60),
		BackgroundColor3 = C.BG, BackgroundTransparency = S.MenuAlpha, BorderSizePixel = 0, Active = true }, gui)
	mk("UICorner", { CornerRadius = UDim.new(0, 16) }, main)
	mk("UIStroke", { Color = Color3.fromRGB(78, 68, 108), Thickness = 1, Transparency = 0.25 }, main)
	local uiScale = mk("UIScale", { Scale = S.MenuScale }, main)

	local themeFns, refreshers, textRefreshers, dynRefreshers = {}, {}, {}, {}
	local function theme(fn) fn() table.insert(themeFns, fn) end

	local function label(parent, props)
		local p = { BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = C.TEXT, TextXAlignment = Enum.TextXAlignment.Left }
		for k, v in pairs(props) do p[k] = v end
		return mk("TextLabel", p, parent)
	end

	------------------------------------------------------------ cabeçalho
	local header = mk("TextButton", { Size = UDim2.new(1, 0, 0, HEAD), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Modal = true }, main)
	local icon = mk("Frame", { Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = C.ELEM2, BorderSizePixel = 0 }, header)
	mk("UICorner", { CornerRadius = UDim.new(0, 9) }, icon)
	local iconL = label(icon, { Size = UDim2.fromScale(1, 1), Text = "◆", Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center })
	theme(function() iconL.TextColor3 = accent() end)
	label(header, { Position = UDim2.fromOffset(58, 0), Size = UDim2.fromOffset(170, HEAD), RichText = true, Font = Enum.Font.GothamBlack, TextSize = 19,
		Text = '<font color="rgb(240,238,248)">Realistic</font><font color="rgb(46,115,255)">Cams</font>' })
	M.headStatus = label(header, { Position = UDim2.fromOffset(222, 0), Size = UDim2.new(1, -330, 0, HEAD), TextSize = 12, TextColor3 = C.MUTED,
		TextTruncate = Enum.TextTruncate.AtEnd })
	mk("Frame", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.ELEM2, BorderSizePixel = 0, BackgroundTransparency = 0.3 }, header)

	local body = mk("Frame", { Position = UDim2.fromOffset(0, HEAD), Size = UDim2.new(1, 0, 1, -HEAD), BackgroundTransparency = 1 }, main)

	-- botões de janela (estilo macOS): vermelho fecha, amarelo minimiza, verde alterna o tamanho
	local function dotBtn(color, xOff, onClick)
		local b = mk("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xOff, 0.5, 0), Size = UDim2.fromOffset(14, 14),
			BackgroundColor3 = color, BorderSizePixel = 0, Text = "", AutoButtonColor = false }, header)
		mk("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
		b.MouseButton1Click:Connect(onClick)
		return b
	end
	dotBtn(Color3.fromRGB(40, 200, 64), -18, function()
		local sizes = { 0.8, 1, 1.2 }
		local nxt = sizes[1]
		for _, v in ipairs(sizes) do
			if v > S.MenuScale + 0.01 then nxt = v break end
		end
		S.MenuScale = nxt
		uiScale.Scale = nxt
		refreshUI()
	end)
	dotBtn(Color3.fromRGB(254, 188, 46), -40, function()
		A.minimized = not A.minimized
		body.Visible = not A.minimized
		main.Size = A.minimized and UDim2.fromOffset(W, HEAD) or UDim2.fromOffset(W, H)
	end)
	dotBtn(Color3.fromRGB(255, 95, 87), -62, function() setMenu(false) end)

	-- arrastar a janela / sliders
	header.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			M.dragWin = { sp = main.Position, sm = i.Position }
		end
	end)
	connect(UIS.InputChanged, function(i)
		if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
		if M.dragWin then
			local d = (i.Position - M.dragWin.sm) / math.max(S.MenuScale, 0.1)
			local sp = M.dragWin.sp
			main.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
		end
		if M.drag then M.drag(i.Position.X) end
	end)
	connect(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			M.dragWin = nil
			M.drag = nil
		end
	end)

	function M.popIn()
		uiScale.Scale = S.MenuScale * 0.9
		TweenService:Create(uiScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = S.MenuScale }):Play()
	end

	------------------------------------------------------------ barra lateral
	local side = mk("Frame", { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(0, 158, 1, -16), BackgroundColor3 = C.SIDE, BorderSizePixel = 0 }, body)
	mk("UICorner", { CornerRadius = UDim.new(0, 12) }, side)
	local tabScroll = mk("ScrollingFrame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -66), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, side)
	mk("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, tabScroll)
	local pinned = mk("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8), Size = UDim2.new(1, -16, 0, 40), BackgroundTransparency = 1 }, side)

	local pages, tabBtns = {}, {}
	local page
	local order = 0
	local function nextOrder() order += 1 return order end

	local function showPage(id)
		for pid, p in pairs(pages) do p.Visible = (pid == id) end
		for pid, b in pairs(tabBtns) do
			local on = (pid == id)
			b.BackgroundColor3 = on and accent() or C.ELEM
			b.TextColor3 = on and Color3.new(1, 1, 1) or C.MUTED
		end
		M.currentTab = id
	end
	local function makePage(id)
		local p = mk("ScrollingFrame", { Position = UDim2.fromOffset(178, 8), Size = UDim2.new(1, -188, 1, -16), BackgroundTransparency = 1,
			BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, body)
		theme(function() p.ScrollBarImageColor3 = accent() end)
		mk("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, p)
		mk("UIPadding", { PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 2) }, p)
		pages[id] = p
		page = p
		order = 0
		return p
	end

	local TABS = {
		{ "home", "◆", "Início" }, { "real", "◉", "Câmera Realista" }, { "drone", "▲", "Drone" }, { "path", "◈", "Path / Cenas" },
		{ "free", "◎", "Freecam" }, { "rig", "■", "Rig no carro" }, { "fx", "◐", "Efeitos de vídeo" }, { "filter", "●", "Filtro REC" },
		{ "presets", "◧", "Presets" }, { "keys", "▦", "Teclas" }, { "help", "◍", "Ajuda" },
	}
	local function addTab(id, glyph, text, parent, ord)
		local b = mk("TextButton", { Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = C.ELEM, BorderSizePixel = 0, AutoButtonColor = false,
			Text = glyph .. "   " .. text, Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = C.MUTED,
			TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = ord }, parent)
		mk("UICorner", { CornerRadius = UDim.new(0, 10) }, b)
		mk("UIPadding", { PaddingLeft = UDim.new(0, 12) }, b)
		b.MouseButton1Click:Connect(function() showPage(id) end)
		b.MouseEnter:Connect(function()
			if M.currentTab ~= id then b.BackgroundColor3 = C.ELEM2 end
		end)
		b.MouseLeave:Connect(function()
			if M.currentTab ~= id then b.BackgroundColor3 = C.ELEM end
		end)
		tabBtns[id] = b
	end
	for i, t in ipairs(TABS) do addTab(t[1], t[2], t[3], tabScroll, i) end
	addTab("cfg", "⚙", "Configurações", pinned, 1)

	------------------------------------------------------------ componentes
	local function card(h)
		local f = mk("Frame", { Size = UDim2.new(1, -2, 0, h), BackgroundColor3 = C.ELEM, BorderSizePixel = 0, LayoutOrder = nextOrder() }, page)
		mk("UICorner", { CornerRadius = UDim.new(0, 11) }, f)
		return f
	end
	local function section(text)
		local h = mk("Frame", { Size = UDim2.new(1, -2, 0, 30), BackgroundTransparency = 1, LayoutOrder = nextOrder() }, page)
		local bar = mk("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 2), Size = UDim2.fromOffset(3, 14), BorderSizePixel = 0 }, h)
		mk("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
		theme(function() bar.BackgroundColor3 = accent() end)
		label(h, { Position = UDim2.fromOffset(12, 2), Size = UDim2.new(1, -12, 1, 0), Text = text, Font = Enum.Font.GothamBold, TextSize = 15 })
	end
	local function note(text, hgt)
		return label(page, { Size = UDim2.new(1, -2, 0, hgt or 32), Text = text, TextSize = 12, TextColor3 = C.MUTED, TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = nextOrder() })
	end

	local function toggle(text, key, onChange)
		local c = card(40)
		label(c, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -80, 1, 0), Text = text })
		local sw = mk("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(44, 24), BackgroundColor3 = C.ELEM2, BorderSizePixel = 0 }, c)
		mk("UICorner", { CornerRadius = UDim.new(1, 0) }, sw)
		local knob = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18), Position = UDim2.new(0, 12, 0.5, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, sw)
		mk("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
		local hit = mk("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, c)
		local function refresh()
			local on = S[key]
			sw.BackgroundColor3 = on and accent() or C.ELEM2
			knob.Position = UDim2.new(0, on and 32 or 12, 0.5, 0)
		end
		hit.MouseButton1Click:Connect(function()
			S[key] = not S[key]
			refresh()
			if onChange then onChange(S[key]) end
		end)
		refresh()
		table.insert(refreshers, refresh)
	end

	local function slider(text, key, min, max, step, fmt, onChange)
		local c = card(58)
		label(c, { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -110, 0, 18), Text = text })
		local val = label(c, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), Size = UDim2.fromOffset(86, 18),
			TextXAlignment = Enum.TextXAlignment.Right, Font = Enum.Font.GothamBold })
		local track = mk("Frame", { Position = UDim2.new(0, 14, 0, 40), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = C.ELEM2, BorderSizePixel = 0 }, c)
		mk("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
		local fill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0 }, track)
		mk("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
		local knob = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, track)
		mk("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
		local ks = mk("UIStroke", { Thickness = 2 }, knob)
		local hit = mk("TextButton", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 1, -26), BackgroundTransparency = 1, Text = "" }, c)
		local function refresh()
			local a = clamp((S[key] - min) / (max - min), 0, 1)
			fill.BackgroundColor3 = accent()
			ks.Color = accent()
			fill.Size = UDim2.new(a, 0, 1, 0)
			knob.Position = UDim2.new(a, 0, 0.5, 0)
			val.Text = string.format(fmt, S[key])
		end
		local function setX(x)
			local a = clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
			local v = min + a * (max - min)
			S[key] = clamp(math.floor(v / step + 0.5) * step, min, max)
			refresh()
			if onChange then onChange(S[key]) end
		end
		hit.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				M.drag = setX
				setX(i.Position.X)
			end
		end)
		refresh()
		table.insert(refreshers, refresh)
	end

	-- botão: linha com texto e um botão redondo de ação à direita (como o "Click Me" do modelo)
	local function button(text, color, onClick, h)
		local c = card(h or 40)
		local lbl = label(c, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -78, 1, 0), Text = text, TextTruncate = Enum.TextTruncate.AtEnd })
		local pill = mk("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(44, 26), BorderSizePixel = 0 }, c)
		mk("UICorner", { CornerRadius = UDim.new(0, 9) }, pill)
		local ic = label(pill, { Size = UDim2.fromScale(1, 1), Text = "▶", Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Color3.new(1, 1, 1) })
		if color and color ~= C.ELEM2 then pill.BackgroundColor3 = color else theme(function() pill.BackgroundColor3 = accent() end) end
		local hit = mk("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, c)
		hit.MouseButton1Click:Connect(function() onClick(lbl) end)
		return lbl, pill, ic
	end
	-- botão com texto/estado dinâmicos: a bolinha acende quando está ativo
	local function dynButton(getText, getColor, onClick)
		local lbl, pill, ic = button("", nil, onClick)
		local function refresh()
			lbl.Text = getText()
			local col = getColor()
			pill.BackgroundColor3 = col
			ic.Text = (col == C.ELEM2) and "○" or "●"
		end
		refresh()
		table.insert(dynRefreshers, refresh)
		table.insert(refreshers, refresh)
		return lbl
	end

	local function buttonGrid(items, cols)
		local rows = math.ceil(#items / cols)
		local c = card(rows * 36 + 10)
		mk("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7) }, c)
		mk("UIGridLayout", { CellSize = UDim2.new(1 / cols, -6, 0, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, c)
		for i, it in ipairs(items) do
			local b = mk("TextButton", { BackgroundColor3 = C.ELEM2, BorderSizePixel = 0, Text = it[1], Font = Enum.Font.GothamMedium,
				TextSize = 12, TextColor3 = C.TEXT, LayoutOrder = i, AutoButtonColor = true }, c)
			mk("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
			b.MouseButton1Click:Connect(function() it[2]() end)
		end
	end

	local function segment(text, opts, get, set)
		local c = card(68)
		label(c, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 20), Text = text })
		local holder = mk("Frame", { Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 28), BackgroundTransparency = 1 }, c)
		mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
		local n = #opts
		local btns = {}
		for i, o in ipairs(opts) do
			local b = mk("TextButton", { Size = UDim2.new(1 / n, -5 * (n - 1) / n, 1, 0), BackgroundColor3 = C.ELEM2, BorderSizePixel = 0, Text = o[2],
				Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Color3.new(1, 1, 1), LayoutOrder = i, AutoButtonColor = false }, holder)
			mk("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
			b.MouseButton1Click:Connect(function() set(o[1]) end)
			btns[i] = b
		end
		local function refresh()
			for i, o in ipairs(opts) do btns[i].BackgroundColor3 = (get() == o[1]) and accent() or C.ELEM2 end
		end
		refresh()
		table.insert(refreshers, refresh)
		table.insert(dynRefreshers, refresh)
	end

	local function swatches(text, list, key, onChange)
		local c = card(68)
		local lbl = label(c, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 20) })
		local holder = mk("Frame", { Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 28), BackgroundTransparency = 1 }, c)
		mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
		local strokesL = {}
		for i, e in ipairs(list) do
			local b = mk("TextButton", { Size = UDim2.fromOffset(34, 28), BackgroundColor3 = e[2], BorderSizePixel = 0, Text = "", LayoutOrder = i }, holder)
			mk("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
			strokesL[i] = mk("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, Enabled = false }, b)
			b.MouseButton1Click:Connect(function()
				S[key] = i
				refreshUI()
				if onChange then onChange(i) end
			end)
		end
		local function refresh()
			lbl.Text = text .. ": " .. list[clamp(S[key], 1, #list)][1]
			for i = 1, #list do strokesL[i].Enabled = (S[key] == i) end
		end
		refresh()
		table.insert(refreshers, refresh)
	end

	local function textbox(text, key, onChange)
		local c = card(64)
		label(c, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 20), Text = text })
		local box = mk("TextBox", { Position = UDim2.fromOffset(14, 31), Size = UDim2.new(1, -28, 0, 28), BackgroundColor3 = C.ELEM2, BorderSizePixel = 0,
			Text = S[key], TextColor3 = C.TEXT, Font = Enum.Font.Gotham, TextSize = 13, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
			PlaceholderText = "(vazio = esconde o texto)" }, c)
		mk("UICorner", { CornerRadius = UDim.new(0, 8) }, box)
		mk("UIPadding", { PaddingLeft = UDim.new(0, 10) }, box)
		box.FocusLost:Connect(function()
			S[key] = box.Text
			if onChange then onChange() end
		end)
		table.insert(textRefreshers, function() box.Text = S[key] end)
	end

	local function keybind(id, text)
		local c = card(40)
		label(c, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -150, 1, 0), Text = text, TextSize = 12 })
		local b = mk("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(122, 26), BackgroundColor3 = C.ELEM2,
			BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.new(1, 1, 1), Text = "", AutoButtonColor = false }, c)
		mk("UICorner", { CornerRadius = UDim.new(0, 9) }, b)
		b.MouseButton1Click:Connect(function()
			A.capture = (A.capture == id) and nil or id
			refreshUI()
		end)
		local function refresh()
			if A.capture == id then
				b.Text = "pressione uma tecla..."
				b.BackgroundColor3 = accent()
			else
				b.Text = KEYSHOW[binds[id]] or binds[id]
				b.BackgroundColor3 = C.ELEM2
			end
		end
		refresh()
		table.insert(refreshers, refresh)
	end

	local function applyFilter() O.apply() end

	-------------------------------------------------------------- INÍCIO
	makePage("home")
	do
		local logoId = X.getLogo and X.getLogo()
		local c = card(logoId and 132 or 74)
		if logoId then
			mk("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -24, 1, -12),
				BackgroundTransparency = 1, Image = logoId, ScaleType = Enum.ScaleType.Fit }, c)
		else
			label(c, { Size = UDim2.fromScale(1, 1), RichText = true, Font = Enum.Font.GothamBlack, TextSize = 32, TextXAlignment = Enum.TextXAlignment.Center,
				Text = '<font color="rgb(240,238,248)">Realistic</font><font color="rgb(46,115,255)">Cams</font>' })
		end
	end
	do
		local st = card(74)
		M.statusLbl = label(st, { Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 22), Font = Enum.Font.GothamBold, TextSize = 15 })
		M.liveLbl = label(st, { Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 40), TextSize = 12, TextColor3 = C.MUTED,
			TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	end
	section("Modo de câmera")
	do
		local c = card(58)
		local holder = mk("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), BackgroundTransparency = 1 }, c)
		mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
		local function big(getText, isOn, onClick, ord)
			local b = mk("TextButton", { Size = UDim2.new(0.5, -4, 1, 0), BackgroundColor3 = C.ELEM2, BorderSizePixel = 0, Font = Enum.Font.GothamBold,
				TextSize = 14, TextColor3 = Color3.new(1, 1, 1), LayoutOrder = ord, Text = "" }, holder)
			mk("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
			b.MouseButton1Click:Connect(onClick)
			local function refresh()
				b.Text = getText()
				b.BackgroundColor3 = isOn() and accent() or C.ELEM2
			end
			refresh()
			table.insert(refreshers, refresh)
			table.insert(dynRefreshers, refresh)
		end
		big(function() return A.droneOn and "DRONE: LIGADO" or "DRONE: desligado" end, function() return A.droneOn end, toggleDrone, 1)
		big(function() return S.Enabled and "1ª PESSOA: LIGADA" or "1ª PESSOA: desligada" end, function() return S.Enabled end,
			function() setRealistic(not S.Enabled) end, 2)
	end
		do
		local c = card(46)
		local holder = mk("Frame", { Position = UDim2.fromOffset(8, 7), Size = UDim2.new(1, -16, 1, -14), BackgroundTransparency = 1 }, c)
		mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
		local function mini(text, isOn, fn, ord)
			local b = mk("TextButton", { Size = UDim2.new(1 / 3, -4, 1, 0), BackgroundColor3 = C.ELEM2, BorderSizePixel = 0, Font = Enum.Font.GothamBold,
				TextSize = 12, TextColor3 = Color3.new(1, 1, 1), Text = text, LayoutOrder = ord }, holder)
			mk("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
			b.MouseButton1Click:Connect(fn)
			local function refresh() b.BackgroundColor3 = isOn() and accent() or C.ELEM2 end
			refresh()
			table.insert(refreshers, refresh)
			table.insert(dynRefreshers, refresh)
		end
		mini("PATH", function() return A.pathOn end, function() if A.pathOn then X.pathDisable() else X.pathEnable() end end, 1)
		mini("FREECAM", function() return A.freeOn end, function() X.freeToggle() end, 2)
		mini("RIG NO CARRO", function() return A.rigOn end, function() X.rigToggle() end, 3)
	end
	button("Câmera padrão do Roblox (desliga tudo)", C.ELEM2, setDefaultCamera)
	button("Reposicionar drone na minha frente", C.ELEM2, resetDrone)
	toggle("Filtro de gravação (REC)", "FEnabled", applyFilter)
	dynButton(function() return A.cleanMode and "Modo gravação: ATIVO (UI do jogo escondida)" or "Modo gravação: desligado (esconde UI do jogo)" end,
		function() return A.cleanMode and accent() or C.ELEM2 end, function() setCleanMode(not A.cleanMode) end)
	note("Ligar a 1ª pessoa encerra o drone; ligar o drone pausa a câmera realista. Remapeie qualquer tecla na aba \"Teclas\". Arraste o título para mover o menu.", 44)

	-------------------------------------------------------------- CÂMERA REALISTA
	makePage("real")
	section("Geral")
	toggle("Câmera realista", "Enabled", function(on) setRealistic(on) end)
	toggle("Forçar 1ª pessoa", "FirstPerson", applyCameraMode)
	note("Se o jogo tiver câmera própria e ela ficar estranha, desligue \"Forçar 1ª pessoa\".", 30)

	section("A pé - câmera")
	slider("Altura", "Height", -2, 3, 0.05, "%.2f")
	slider("FOV", "FOV", 40, 120, 1, "%.0f")
	slider("FOV extra por velocidade", "FOVBoost", 0, 40, 1, "%.0f")
	section("A pé - efeitos")
	slider("Intensidade dos passos", "StepIntensity", 0, 3, 0.05, "%.2f")
	slider("Ritmo dos passos", "StepSpeed", 0.3, 2.5, 0.05, "%.2f")
	slider("Balanço lateral", "Sway", 0, 3, 0.05, "%.2f")
	slider("Inclinação lateral", "Roll", 0, 3, 0.05, "%.2f")
	slider("Respiração (parado)", "Breath", 0, 4, 0.05, "%.2f")
	slider("Impacto pulo/aterrissagem", "Landing", 0, 3, 0.05, "%.2f")
	section("A pé - suavidade (0 seco / 1 macio)")
	slider("Suavidade dos passos", "SmoothBob", 0, 1, 0.01, "%.2f")
	slider("Suavidade da inclinação", "SmoothRoll", 0, 1, 0.01, "%.2f")
	slider("Suavidade do FOV", "SmoothFOV", 0, 1, 0.01, "%.2f")
	slider("Suavidade da altura", "SmoothHeight", 0, 1, 0.01, "%.2f")

	section("Veículo (estilo Assetto Corsa)")
	toggle("Câmera de veículo", "VEnabled")
	section("Presets de veículo")
	do
		local items = {}
		for _, p in ipairs(VEHICLE_PRESETS) do
			table.insert(items, { p[1], function()
				for k, v in pairs(DEFAULTS) do
					if string.sub(k, 1, 1) == "V" and k ~= "VEnabled" and string.sub(k, 1, 5) ~= "VHead" and string.sub(k, 1, 5) ~= "VBack" then S[k] = v end
				end
				for k, v in pairs(p[2]) do S[k] = v end
				refreshUI()
			end })
		end
		buttonGrid(items, 2)
	end
	section("Posições rápidas da cabeça")
	buttonGrid({
		{ "Motorista (padrão)", function() S.VHeadX, S.VHeadY, S.VHeadZ = 0, 0, 0 refreshUI() end },
		{ "Para-brisa (frente)", function() S.VHeadX, S.VHeadY, S.VHeadZ = 0, -0.05, -0.7 refreshUI() end },
		{ "Alto e recuado", function() S.VHeadX, S.VHeadY, S.VHeadZ = 0, 0.5, 0.8 refreshUI() end },
		{ "Baixo e à frente", function() S.VHeadX, S.VHeadY, S.VHeadZ = 0, -0.4, -1.2 refreshUI() end },
	}, 2)
	section("Olhar e inclinar nas curvas")
	slider("Olhar para a curva", "VLookTurn", 0, 3, 0.05, "%.2f")
	slider("Giro máximo da cabeça (graus)", "VMaxYaw", 0, 35, 1, "%.0f")
	slider("Inclinação da cabeça (negativo inverte)", "VLean", -3, 3, 0.05, "%.2f")
	slider("Inclinação máxima (graus)", "VMaxRoll", 0, 20, 0.5, "%.1f")
	slider("Cabeça deslizando (força G lateral)", "VHeadSway", 0, 3, 0.05, "%.2f")
	section("Frenagem e aceleração")
	slider("Empurrão de frenagem/aceleração", "VPitchAccel", 0, 3, 0.05, "%.2f")
	section("Pista e motor")
	slider("Impacto de buracos/lombadas", "VBump", 0, 3, 0.05, "%.2f")
	slider("Rigidez do pescoço (impactos)", "VBumpStiff", 60, 300, 5, "%.0f")
	slider("Vibração motor/pista", "VVibration", 0, 3, 0.05, "%.2f")
	slider("Ondulação da pista", "VRoadNoise", 0, 3, 0.05, "%.2f")
	slider("Tremor em alta velocidade", "VSpeedShake", 0, 3, 0.05, "%.2f")
	section("FOV no veículo")
	slider("FOV base", "VFOV", 40, 120, 1, "%.0f")
	slider("FOV extra por velocidade", "VFOVBoost", 0, 50, 1, "%.0f")
	slider("Velocidade do FOV máximo (studs/s)", "VFOVSpeed", 50, 300, 5, "%.0f")
	section("Posição da cabeça")
	slider("Esquerda / direita", "VHeadX", -2, 2, 0.05, "%.2f")
	slider("Altura", "VHeadY", -2, 2, 0.05, "%.2f")
	slider("Frente (-) / trás (+)", "VHeadZ", -2, 2, 0.05, "%.2f")
		section("Olhar para trás (carro e a pé)")
	toggle("Segurar a tecla (desligado = alternar)", "VBackHold")
	toggle("Também funciona a pé", "VBackFoot")
	slider("Ângulo do giro (graus)", "VBackAngle", 60, 200, 1, "%.0f°")
	slider("Inclinação da cabeça ao olhar", "VBackPitch", -30, 30, 1, "%.0f°")
	slider("Velocidade do movimento (0 rápido / 1 lento)", "VBackSmooth", 0, 1, 0.05, "%.2f")
	slider("Posição: esquerda / direita", "VBackX", -2, 2, 0.05, "%.2f")
	slider("Posição: altura", "VBackY", -2, 2, 0.05, "%.2f")
	slider("Posição: frente (-) / trás (+)", "VBackZ", -2, 2, 0.05, "%.2f")
	section("Veículo - suavidade (0 seco / 1 macio)")
	slider("Suavidade do olhar", "VSmoothLook", 0, 1, 0.01, "%.2f")
	slider("Suavidade da inclinação", "VSmoothLean", 0, 1, 0.01, "%.2f")
	slider("Suavidade das forças G", "VSmoothG", 0, 1, 0.01, "%.2f")
	slider("Suavidade da vibração", "VSmoothVib", 0, 1, 0.01, "%.2f")

	-------------------------------------------------------------- DRONE
	makePage("drone")
	section("Controle do drone")
	dynButton(function() return A.droneOn and "DRONE LIGADO  (clique para desligar)" or "DRONE DESLIGADO  (clique para ligar)" end,
		function() return A.droneOn and accent() or C.ELEM2 end, toggleDrone)
	segment("Tipo de drone", { { "Normal", "Normal" }, { "FPV", "FPV" }, { "Pro", "FPV Pro" } }, function() return S.DType end, setDroneType)
	note("Normal: estabilizado, segura a altura. FPV: ágil, inclina nas curvas e nivela sozinho. FPV Pro: acrobático (acro puro, flips, voo reverso).", 44)
	segment("Modo automático", { { "None", "Manual" }, { "Follow", "Seguir" }, { "Orbit", "Orbitar" }, { "Home", "Voltar" } },
		function() return A.autoMode end, setAutoMode)
	dynButton(function()
		local _, plr = targetPart()
		return "Alvo: " .. ((plr == LocalPlayer) and "Eu / meu carro" or plr.Name) .. "   (clique para trocar)"
	end, function() return C.ELEM2 end, nextTarget)
	button("Reposicionar drone na minha frente", C.ELEM2, resetDrone)
	toggle("Colisão", "DCollisions")
	toggle("Throttle clássico (sem hover)", "DClassic", function() D.throttleLevel = D.thr end)
	toggle("Controlar inclinação com o mouse", "DMouse")

	section("Câmera")
	slider("FOV", "DFOV", 60, 120, 1, "%.0f")
	slider("Inclinação da câmera (FPV/Pro)", "DTilt", -45, 80, 1, "%.0f°")
	slider("Inclinação do gimbal (Normal/auto)", "DGimbal", -45, 80, 1, "%.0f°")
	slider("Suavidade da câmera", "DSmooth", 0, 1, 0.05, "%.2f")
	slider("Vibração / movimento de drone", "DVibration", 0, 2, 0.05, "%.2fx")
	slider("Tremor de impacto", "DCrash", 0, 2, 0.05, "%.2fx")

	section("Voo")
	slider("Potência dos motores", "DPower", 2, 12, 0.25, "%.2f")
	slider("Aceleração (resposta)", "DAccel", 0.3, 3, 0.1, "%.1fx")
	slider("Força de giro (yaw)", "DYawK", 0.3, 2, 0.05, "%.2fx")
	slider("Força de inclinação (pitch/roll)", "DTiltK", 0.3, 2, 0.05, "%.2fx")
	slider("Curva de resposta (expo)", "DExpo", 0, 1, 0.05, "%.2f")
	slider("Inclinação auto nas curvas (FPV)", "DTurnAssist", 0, 1, 0.05, "%.2f")
	slider("Auto-level (FPV)", "DAutoLevel", 0, 1, 0.05, "%.2f")
	slider("Inclinação máx. nas curvas (graus)", "DMaxBank", 10, 80, 1, "%.0f")
	section("FPV Pro")
	toggle("Voo reverso (S empurra ao contrário)", "DReverse")
	slider("Força do empuxo reverso", "DReverseAmt", 0.1, 1, 0.05, "%.2f")
	section("Drone Normal")
	slider("Ângulo máximo", "DNormalAngle", 10, 60, 1, "%.0f°")
	slider("Velocidade de nivelamento", "DLevelSpeed", 2, 25, 0.5, "%.1f")
	slider("Velocidade de subida", "DClimb", 10, 100, 1, "%.0f")
	section("Seguir / Orbitar")
	slider("Distância (seguir)", "DFollowDist", 4, 120, 1, "%.0f")
	slider("Altura (seguir)", "DFollowHeight", 0, 60, 1, "%.0f")
	slider("Folga do drone (0 rígido / 1 solto)", "DFollowLag", 0, 1, 0.05, "%.2f")
	slider("Raio da órbita", "DOrbitRadius", 6, 120, 1, "%.0f")
	slider("Altura da órbita", "DOrbitHeight", 0, 60, 1, "%.0f")
	slider("Velocidade da órbita (negativo inverte)", "DOrbitSpeed", -2, 2, 0.05, "%.2f")
		section("Extras do drone")
	toggle("Seguir pelo nariz do carro (desligado = pela direção do movimento / drift)", "DFollowHeading")
	toggle("Failsafe: voltar sozinho quando a bateria simulada acabar", "DFailsafe")
	button("Voltar para casa agora (Return Home)", C.ELEM2, function() X.setAutoMode("Home") end)
	section("Física e entrada")
	slider("Arrasto linear", "DLinDrag", 0, 1.5, 0.01, "%.2f")
	slider("Arrasto quadrático", "DQuadDrag", 0, 0.1, 0.002, "%.3f")
	slider("Resposta dos motores", "DMotor", 5, 40, 1, "%.0f")
	slider("Sensibilidade do mouse", "DMouseSens", 0.01, 0.15, 0.005, "%.3f")
	slider("Distância de decolagem", "DSpawn", 4, 40, 1, "%.0f")

	-------------------------------------------------------------- FILTRO REC
	makePage("filter")
	section("Filtro de gravação")
	toggle("Filtro ligado", "FEnabled", applyFilter)
	toggle("Mostrar também na 1ª pessoa", "FAlsoFP", applyFilter)
	button("Remover filtro (desligar por completo)", Color3.fromRGB(150, 50, 50), function()
		S.FEnabled = false
		applyFilter()
		refreshUI()
	end)
	section("Presets")
	do
		local items = {}
		for _, p in ipairs(FILTER_PRESETS) do
			table.insert(items, { p[1], function()
				for k, v in pairs(p[2]) do S[k] = v end
				applyFilter()
				refreshUI(true)
			end })
		end
		buttonGrid(items, 2)
	end
	section("Elementos")
	toggle("Indicador REC + tempo", "FRec", applyFilter)
	toggle("Bateria", "FBattery", applyFilter)
	toggle("Sinal / HD", "FSignal", applyFilter)
	toggle("Horizonte artificial", "FHorizon", applyFilter)
	toggle("Grade (regra dos terços)", "FGrid", applyFilter)
	toggle("Cantos de enquadramento", "FCorners", applyFilter)
	toggle("Mira central", "FCross", applyFilter)
	toggle("Dados de câmera (rodapé)", "FExposure", applyFilter)
	toggle("Telemetria (distância/altura/velocidade)", "FTelemetry", applyFilter)
	section("Aparência")
	swatches("Cor do HUD", FCOLORS, "FColorIdx", applyFilter)
	slider("Tamanho dos textos", "FSize", 0.6, 1.8, 0.05, "%.2fx", applyFilter)
	slider("Opacidade das linhas", "FLineAlpha", 0.1, 1, 0.05, "%.2f", applyFilter)
	slider("Opacidade da grade", "FGridAlpha", 0.1, 1, 0.05, "%.2f", applyFilter)
	slider("Vinheta", "FVignette", 0, 1, 0.05, "%.2f", applyFilter)
	slider("Chiado de sinal (longe/batida)", "FNoise", 0, 3, 0.1, "%.1fx")
	slider("Duração da bateria (min)", "FBatMin", 1, 60, 1, "%.0f")
	section("Correção de cor")
	toggle("Correção de cor ligada", "FGrade", applyFilter)
	slider("Saturação", "FSat", -1, 1, 0.05, "%.2f", applyFilter)
	slider("Contraste", "FContrast", -1, 1, 0.05, "%.2f", applyFilter)
	slider("Brilho", "FBright", -0.5, 0.5, 0.02, "%.2f", applyFilter)
	section("Textos editáveis")
	textbox("Dados de câmera (canto inferior esquerdo)", "FExpText", applyFilter)
	textbox("Resolução / fps (canto inferior direito)", "FResText", applyFilter)

	-------------------------------------------------------------- TECLAS
		-------------------------------------------------------------- AJUDANTES DAS NOVAS ABAS
	local function fxA() X.fxApply() end
	local function smallBtn(parent, txt, off, w, col, fn)
		local b = mk("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, off, 0.5, 0), Size = UDim2.fromOffset(w, 24),
			BackgroundColor3 = col or C.ELEM2, BorderSizePixel = 0, Text = txt, Font = Enum.Font.GothamBold, TextSize = 11,
			TextColor3 = Color3.new(1, 1, 1) }, parent)
		mk("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
		b.MouseButton1Click:Connect(fn)
		return b
	end
	local function dynList()
		local list = mk("Frame", { Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder() }, page)
		mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
		return list
	end
	local function clearList(list)
		for _, ch in ipairs(list:GetChildren()) do
			if ch:IsA("Frame") then ch:Destroy() end
		end
	end
	local function listRow(list, i, text, rightPad)
		local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = C.ELEM, BorderSizePixel = 0, LayoutOrder = i }, list)
		mk("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
		label(row, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -rightPad, 1, 0), Text = text, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd })
		return row
	end
	local RED = Color3.fromRGB(150, 50, 50)
	local function targetButton()
		dynButton(function()
			local _, plr = targetPart()
			return "Alvo: " .. ((plr == LocalPlayer) and "Eu / meu carro" or plr.Name) .. "   (clique para trocar)"
		end, function() return C.ELEM2 end, nextTarget)
	end
	local function modeButton(onTxt, offTxt, isOn, fn)
		dynButton(function() return isOn() and onTxt or offTxt end, function() return isOn() and accent() or C.ELEM2 end, fn)
	end

	-------------------------------------------------------------- PATH / CENAS
	makePage("path")
	section("Path Mode (câmeras fixas e rotas)")
	modeButton("PATH MODE LIGADO  (clique para desligar)", "PATH MODE DESLIGADO  (clique para ligar)", function() return A.pathOn end,
		function() if A.pathOn then X.pathDisable() else X.pathEnable() end end)
	note("Como usar: posicione a câmera com o Drone, Freecam ou Rig e guarde o ponto (botão abaixo ou atalho). Ligue o Path e troque de câmera com as teclas 1 a 9 (ou anterior/próxima). As teclas ficam na aba Teclas.", 58)
	button("Adicionar ponto na câmera atual", Color3.fromRGB(45, 110, 70), function() X.pathAdd() end)
	modeButton("Parar rota", "Tocar rota passando por todos os pontos", function() return X.P.playing or X.P.pending end, function() X.pathPlay() end)
	button("Limpar todos os pontos", RED, function() X.pathClear() end)
	do
		local list = dynList()
		function M.rebuildPath()
			clearList(list)
			for i, pt in ipairs(X.P.points) do
				local row = listRow(list, i, string.format("%d   •   FOV %.0f%s", i, pt.fov, i <= 9 and ("   [tecla " .. i .. "]") or "   [use anterior/próxima]"), 170)
				smallBtn(row, "Ir", -152, 38, C.ELEM2, function()
					if A.pathOn then X.pathGo(i) else X.P.idx = i X.pathEnable() end
				end)
				smallBtn(row, "Atual.", -94, 54, C.ELEM2, function() X.pathUpdatePoint(i) end)
				smallBtn(row, "▲", -64, 26, C.ELEM2, function() X.pathMove(i, -1) end)
				smallBtn(row, "▼", -34, 26, C.ELEM2, function() X.pathMove(i, 1) end)
				smallBtn(row, "X", -4, 26, RED, function() X.pathRemove(i) end)
			end
		end
		M.rebuildPath()
	end
	section("Transições e rota")
	slider("Duração da transição (0 = corte seco)", "PTransition", 0, 6, 0.1, "%.1f s")
	slider("Velocidade da rota (studs/s)", "PSpeed", 5, 400, 5, "%.0f")
	toggle("Repetir rota (loop)", "PLoop")
	toggle("Desacelerar em cada ponto", "PEase")
	section("Câmera do Path")
	toggle("Olhar sempre para o alvo (tracking)", "PLook")
	slider("Suavidade do tracking", "PLookSmooth", 0, 1, 0.05, "%.2f")
	slider("Tremor de câmera na mão", "PShake", 0, 3, 0.05, "%.2f")
	targetButton()
	toggle("Bloquear teclas 1–9 do jogo enquanto o Path estiver ligado", "PSink", function() if A.pathOn then X.setNumSink(true) end end)

	-------------------------------------------------------------- FREECAM
	makePage("free")
	section("Freecam independente")
	modeButton("FREECAM LIGADA  (clique para desligar)", "FREECAM DESLIGADA  (clique para ligar)", function() return A.freeOn end, X.freeToggle)
	note("Mover com as teclas de pilotagem (padrão W/A/S/D, Q desce, E sobe), mouse olha, scroll dá zoom, setas esquerda/direita inclinam.", 44)
	targetButton()
	modeButton("Dolly zoom: LIGADO (voe para perto/longe do alvo)", "Dolly zoom: desligado", function() return A.dolly end, X.dollyToggle)
	section("Movimento")
	slider("Velocidade", "XSpeed", 5, 300, 1, "%.0f")
	slider("Multiplicador do turbo", "XBoost", 1, 10, 0.1, "%.1fx")
	slider("Multiplicador do modo lento", "XSlow", 0.05, 1, 0.05, "%.2fx")
	slider("Suavidade do movimento", "XSmoothMove", 0, 1, 0.05, "%.2f")
	toggle("Colisão com o mapa", "XCollide")
	section("Olhar")
	slider("Sensibilidade do mouse", "XLook", 0.2, 4, 0.05, "%.2fx")
	slider("Suavidade do olhar", "XSmoothLook", 0, 1, 0.05, "%.2f")
	toggle("Inverter eixo Y", "XInvertY")
	toggle("Travar o olhar no alvo", "XLock")
	section("Inclinação (roll)")
	slider("Velocidade do roll", "XRollSpeed", 10, 180, 5, "%.0f°/s")
	toggle("Auto-nivelar o roll", "XLevel")
	section("Lente")
	slider("FOV", "XFOV", 5, 120, 1, "%.0f")
	slider("FOV extra por velocidade", "XSpeedFOV", 0, 30, 1, "%.0f")
	slider("Tremor na mão (handheld)", "XHandheld", 0, 3, 0.05, "%.2f")
	section("Desfoque e efeitos rápidos")
	toggle("Efeitos de vídeo ligados (mestre)", "FxEnabled", fxA)
	toggle("Profundidade de campo", "FxDof", fxA)
	slider("Distância do foco", "FxDofDist", 5, 500, 1, "%.0f", fxA)
	slider("Raio em foco", "FxDofRadius", 1, 200, 1, "%.0f", fxA)
	slider("Desfoque ao fundo", "FxDofFar", 0, 1, 0.05, "%.2f", fxA)
	slider("Desfoque em primeiro plano", "FxDofNear", 0, 1, 0.05, "%.2f", fxA)
	slider("Desfoque geral", "FxBlur", 0, 24, 0.5, "%.1f")
	slider("Desfoque de movimento", "FxMotion", 0, 2, 0.05, "%.2f")

	-------------------------------------------------------------- RIG NO CARRO
	makePage("rig")
	section("Rig no carro")
	modeButton("RIG LIGADO  (clique para desligar)", "RIG DESLIGADO  (clique para ligar)", function() return A.rigOn end, X.rigToggle)
	note("A câmera fica presa ao carro do alvo (você ou outro jogador). Escolha um preset e ajuste a posição.", 32)
	targetButton()
	buttonGrid({
		{ "Capô", function() X.rigPreset(0, 2.4, -2.5, -3, 0) end },
		{ "Para-choque", function() X.rigPreset(0, 1, -6, 0, 0) end },
		{ "Traseira (olhando p/ trás)", function() X.rigPreset(0, 1.2, 6, 0, 180) end },
		{ "Lateral baixa", function() X.rigPreset(-6, 1.2, 0, 0, -90) end },
		{ "Roda dianteira", function() X.rigPreset(-3.2, 0.6, -2.5, 0, -90) end },
		{ "Alto atrás (chase)", function() X.rigPreset(0, 6, 14, -18, 0) end },
	}, 2)
	section("Posição")
	slider("Esquerda (-) / direita (+)", "ZX", -30, 30, 0.1, "%.1f")
	slider("Altura", "ZY", -5, 30, 0.1, "%.1f")
	slider("Frente (-) / trás (+)", "ZZ", -40, 40, 0.1, "%.1f")
	slider("Inclinação vertical", "ZPitch", -80, 80, 1, "%.0f°")
	slider("Giro (180 = olhar para trás)", "ZYaw", -180, 180, 1, "%.0f°")
	section("Comportamento")
	slider("FOV", "ZFOV", 20, 120, 1, "%.0f")
	slider("FOV extra por velocidade", "ZFOVBoost", 0, 40, 1, "%.0f")
	slider("Suavidade ao seguir o carro", "ZSmooth", 0, 1, 0.05, "%.2f")
	slider("Vibração com a velocidade", "ZShake", 0, 3, 0.05, "%.2f")

	-------------------------------------------------------------- EFEITOS DE VÍDEO
	makePage("fx")
	section("Efeitos de vídeo")
	toggle("Efeitos ligados (mestre)", "FxEnabled", fxA)
	section("Barras de cinema")
	toggle("Barras ligadas", "FxBars")
	segment("Proporção", { { 1, "16:9" }, { 2, "1.85:1" }, { 3, "2.39:1" }, { 4, "2.76:1" }, { 5, "1:1" } },
		function() return S.FxBarIdx end, function(v) S.FxBarIdx = v refreshUI() end)
	slider("Opacidade das barras", "FxBarAlpha", 0.3, 1, 0.05, "%.2f")
	section("Enquadramento de celular")
	toggle("Moldura de celular ligada", "FxPhone")
	segment("Formato", { { 1, "9:16 (Reels/TikTok)" }, { 2, "4:5" }, { 3, "1:1" } },
		function() return S.FxPhoneIdx end, function(v) S.FxPhoneIdx = v refreshUI() end)
	toggle("Interface do app de câmera (REC, foco, zoom)", "FxPhoneUI")
	toggle("Grade 3x3", "FxPhoneGrid")
	slider("Escurecer fora do quadro", "FxPhoneDim", 0, 1, 0.05, "%.2f")
	section("Brilho e luz")
	toggle("Bloom (brilho)", "FxBloom", fxA)
	slider("Intensidade do bloom", "FxBloomInt", 0, 2, 0.05, "%.2f", fxA)
	slider("Tamanho do bloom", "FxBloomSize", 1, 56, 1, "%.0f", fxA)
	slider("Limite do bloom", "FxBloomThr", 0, 2, 0.05, "%.2f", fxA)
	toggle("Raios de sol", "FxSun", fxA)
	slider("Intensidade dos raios", "FxSunInt", 0, 1, 0.02, "%.2f", fxA)
	section("Desfoque")
	toggle("Profundidade de campo", "FxDof", fxA)
	slider("Distância do foco", "FxDofDist", 5, 500, 1, "%.0f", fxA)
	slider("Raio em foco", "FxDofRadius", 1, 200, 1, "%.0f", fxA)
	slider("Desfoque ao fundo", "FxDofFar", 0, 1, 0.05, "%.2f", fxA)
	slider("Desfoque em primeiro plano", "FxDofNear", 0, 1, 0.05, "%.2f", fxA)
	slider("Desfoque geral", "FxBlur", 0, 24, 0.5, "%.1f")
	slider("Desfoque de movimento", "FxMotion", 0, 2, 0.05, "%.2f")
	section("Modo foto")
	slider("Tempo escondendo tudo (s)", "FxPhotoSec", 1, 20, 1, "%.0f s")
	button("Modo foto: esconder menu e UI do jogo pelo tempo acima", C.ELEM2, function() X.photo(S.FxPhotoSec) end)
	note("Durante o tempo, tire o print pelo seu sistema ou pelo Roblox. Depois o menu volta sozinho.", 32)

	-------------------------------------------------------------- PRESETS
	makePage("presets")
	section("Presets salvos")
	note("Salve o estado atual com um nome e carregue quando quiser. Os presets ficam no arquivo de configuração. Cada categoria é independente.", 44)
	local BUILTIN = {
		drone = {
			{ "Cinemático suave", { DType = "Normal", DSmooth = 0.7, DVibration = 0.4, DAccel = 0.6, DYawK = 0.6, DTiltK = 0.6, DFOV = 85 } },
			{ "Racing (carros)", { DType = "FPV", DSmooth = 0.15, DPower = 6, DAccel = 1.6, DFOV = 115, DTurnAssist = 0.9 } },
			{ "Freestyle acro", { DType = "Pro", DSmooth = 0.1, DPower = 7, DAccel = 2, DReverse = true, DFOV = 120 } },
		},
		real = {}, path = {},
	}
	M.presetRebuild = {}
	local function presetArea(cat, title)
		section(title)
		local c = card(60)
		label(c, { Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -24, 0, 20), Text = "Nome do novo preset" })
		local box = mk("TextBox", { Position = UDim2.fromOffset(12, 28), Size = UDim2.new(1, -24, 0, 26), BackgroundColor3 = C.ELEM2, BorderSizePixel = 0,
			Text = "", PlaceholderText = "ex.: Perseguição noturna", TextColor3 = C.TEXT, Font = Enum.Font.Gotham, TextSize = 13,
			ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left }, c)
		mk("UICorner", { CornerRadius = UDim.new(0, 6) }, box)
		mk("UIPadding", { PaddingLeft = UDim.new(0, 8) }, box)
		button("Salvar o estado atual com esse nome", Color3.fromRGB(45, 110, 70), function()
			X.presetSave(cat, box.Text)
			box.Text = ""
		end)
		local list = dynList()
		M.presetRebuild[cat] = function()
			clearList(list)
			local n = 0
			for _, b in ipairs(BUILTIN[cat]) do
				n += 1
				local row = listRow(list, n, b[1] .. "   (padrão)", 90)
				smallBtn(row, "Carregar", -4, 70, C.ELEM2, function() X.applyData(cat, b[2]) end)
			end
			for i, p in ipairs(X.PRE[cat]) do
				n += 1
				local row = listRow(list, n, p.name, 214)
				smallBtn(row, "Carregar", -136, 70, C.ELEM2, function() X.applyData(cat, p.data) end)
				smallBtn(row, "Atualizar", -62, 70, C.ELEM2, function() X.presetOverwrite(cat, i) end)
				smallBtn(row, "X", -4, 26, RED, function() X.presetDelete(cat, i) end)
			end
		end
		M.presetRebuild[cat]()
		local code = mk("TextBox", { Size = UDim2.new(1, -4, 0, 28), BackgroundColor3 = C.ELEM, BorderSizePixel = 0, Text = "",
			PlaceholderText = "Código para copiar / colar (compartilhar preset)", TextColor3 = C.TEXT, Font = Enum.Font.Gotham, TextSize = 11,
			ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrder() }, page)
		mk("UICorner", { CornerRadius = UDim.new(0, 6) }, code)
		mk("UIPadding", { PaddingLeft = UDim.new(0, 8) }, code)
		button("Gerar código do estado atual", C.ELEM2, function(b)
			local txt = X.exportCode(cat)
			local copied = false
			if setclipboard then copied = pcall(setclipboard, txt) end
			code.Text = txt
			b.Text = copied and "Copiado para a área de transferência!" or "Código gerado no campo acima (selecione e copie)"
			task.delay(2, function() if b.Parent then b.Text = "Gerar código do estado atual" end end)
		end, 30)
		button("Importar código colado no campo", C.ELEM2, function(b)
			local ok = X.importCode(code.Text)
			b.Text = ok and "Importado e salvo na lista!" or "Código inválido"
			task.delay(2, function() if b.Parent then b.Text = "Importar código colado no campo" end end)
		end, 30)
	end
	presetArea("drone", "Drone")
	presetArea("real", "Câmera realista")
	presetArea("path", "Path / Freecam / Rig (inclui os pontos)")

		-------------------------------------------------------------- AJUDA
	makePage("help")
	section("Atalhos do modo atual")
	do
		local l = label(page, { Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextSize = 13,
			TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = nextOrder() })
		local function r() l.Text = X.hintText() end
		r()
		table.insert(refreshers, r)
		table.insert(dynRefreshers, r)
	end
	section("Todos os atalhos (mude na aba Teclas)")
	do
		local groups, order2 = {}, {}
		for _, b in ipairs(BINDLIST) do
			if not groups[b[4]] then
				groups[b[4]] = {}
				table.insert(order2, b[4])
			end
			table.insert(groups[b[4]], b)
		end
		for _, gname in ipairs(order2) do
			local l = label(page, { Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextSize = 12,
				TextColor3 = C.MUTED, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = nextOrder() })
			local function r()
				local lines = { string.upper(gname) }
				for _, b in ipairs(groups[gname]) do
					table.insert(lines, "   " .. (KEYSHOW[binds[b[1]]] or binds[b[1]]) .. "   -   " .. b[2])
				end
				l.Text = table.concat(lines, "\n")
			end
			r()
			table.insert(refreshers, r)
		end
	end
	section("Como usar")
	note("1) Drone: ligue com a tecla do drone e pilote. Seguir/Orbitar/Voltar ficam na aba Drone.\n2) Path: voe com o Drone/Freecam/Rig, guarde pontos e ligue o Path para trocar de câmera com 1 a 9.\n3) Efeitos: barras de cinema e moldura de celular na aba Efeitos de vídeo.\n4) Se algo travar, use a tecla de Pânico.", 110)

	makePage("keys")
	note("Clique em uma tecla e pressione a nova. ESC cancela. Se a tecla já estiver em uso, as duas funções trocam de lugar.", 44)
	do
		local lastGroup
		for _, b in ipairs(BINDLIST) do
			if b[4] ~= lastGroup then
				section(b[4])
				lastGroup = b[4]
			end
			keybind(b[1], b[2])
		end
	end
	button("Restaurar teclas padrão", Color3.fromRGB(150, 50, 50), function()
		for _, b in ipairs(BINDLIST) do binds[b[1]] = b[3] end
		rebuildKC()
		if A.droneOn and A.autoMode == "None" then setSink(true) end
		A.capture = nil
		refreshUI()
	end)

	-------------------------------------------------------------- CONFIG
	makePage("cfg")
	section("Configuração")
	button("Salvar configuração (inclui teclas)", Color3.fromRGB(45, 110, 70), function(b)
		local ok = saveConfig()
		b.Text = ok and "Salvo!" or "Não foi possível salvar (executor sem writefile)"
		task.delay(1.5, function() if b.Parent then b.Text = "Salvar configuração (inclui teclas)" end end)
	end)
	button("Carregar configuração salva", C.ELEM2, function(b)
		local ok = loadConfig()
		if ok then
			applyCameraMode()
			O.apply()
			uiScale.Scale = S.MenuScale
			main.BackgroundTransparency = S.MenuAlpha
			for _, f in ipairs(themeFns) do f() end
			refreshUI(true)
		end
		b.Text = ok and "Carregado!" or "Nenhuma configuração salva"
		task.delay(1.5, function() if b.Parent then b.Text = "Carregar configuração salva" end end)
	end)
	button("Restaurar tudo ao padrão (menos teclas)", Color3.fromRGB(150, 50, 50), function()
		for k, v in pairs(DEFAULTS) do S[k] = v end
		uiScale.Scale = S.MenuScale
		main.BackgroundTransparency = S.MenuAlpha
		for _, f in ipairs(themeFns) do f() end
		applyCameraMode()
		O.apply()
		refreshUI(true)
	end)
	section("Menu")
	toggle("Animação de carregamento ao iniciar", "Splash")
	slider("Tamanho do menu", "MenuScale", 0.6, 1.4, 0.05, "%.2fx", function(v) uiScale.Scale = v end)
	slider("Transparência do menu", "MenuAlpha", 0, 0.6, 0.02, "%.2f", function(v) main.BackgroundTransparency = v end)
	swatches("Cor de destaque", ACCENTS, "MenuAccent", function()
		for _, f in ipairs(themeFns) do f() end
		showPage(M.currentTab)
		refreshUI()
	end)
		section("Atalhos e perfis")
	toggle("Carregar o perfil deste jogo automaticamente ao iniciar", "AutoProfile")
	button("Salvar perfil deste jogo", C.ELEM2, function(b)
		local ok = X.saveProfile()
		b.Text = ok and "Perfil salvo!" or "Não foi possível salvar"
		task.delay(1.5, function() if b.Parent then b.Text = "Salvar perfil deste jogo" end end)
	end)
	button("Apagar o perfil deste jogo", Color3.fromRGB(150, 50, 50), function() X.deleteProfile() end)
	section("Script")
	button("Desligar RealisticsCams (remove tudo)", Color3.fromRGB(150, 50, 50), function()
		if env.RealisticsCams and env.RealisticsCams.Destroy then env.RealisticsCams.Destroy() end
	end)

	-- atualização
	function M.refreshAll(full)
		for _, f in ipairs(refreshers) do f() end
		if full then for _, f in ipairs(textRefreshers) do f() end end
		if M.currentTab then showPage(M.currentTab) end
	end
	function M.tick(dt)
		if not A.menuOpen then return end
		-- status
		local modeTxt = currentModeName()
		if A.droneOn then
			local names = { Normal = "Normal", FPV = "FPV", Pro = "FPV Pro" }
			modeTxt = "Drone " .. names[S.DType]
			if A.autoMode ~= "None" then modeTxt = modeTxt .. " | " .. (A.autoMode == "Follow" and "Seguindo" or "Orbitando") end
		end
		M.headStatus.Text = "Modo: " .. modeTxt
		M.statusLbl.Text = "Modo atual: " .. modeTxt
		if A.droneOn then
			local hv = Vector3.new(D.vel.X, 0, D.vel.Z).Magnitude
			M.liveLbl.Text = string.format("Velocidade: %d km/h   Altura: %d m   Throttle: %d%%   Potência: %.1f\nFOV: %.0f   Colisão: %s",
				math.floor(hv * 0.28 * 3.6), math.floor(D.pos.Y * 0.28), math.floor(D.thr * 100), S.DPower, D.fovNow, S.DCollisions and "on" or "off")
		else
			M.liveLbl.Text = R.live ~= "" and R.live or "Sente em um carro para ver a leitura ao vivo."
		end
		A.menuTimer -= dt
		if A.menuTimer <= 0 then
			A.menuTimer = 0.15
			for _, f in ipairs(dynRefreshers) do f() end
			if M.currentTab == "drone" or M.currentTab == "real" or M.currentTab == "free" or M.currentTab == "rig" then
				-- mantém sliders sincronizados com teclas (ex.: I/K, [ ])
				for _, f in ipairs(refreshers) do f() end
			end
		end
	end

	for _, tb in pairs(tabBtns) do tb.BackgroundColor3 = C.ELEM end
	showPage("home")
	M.refreshAll(true)
end

------------------------------------------------------------------------
-- TELA DE CARREGAMENTO (animada)
------------------------------------------------------------------------
local function b64decode(data)
	local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local lookup = {}
	for i = 1, #chars do lookup[string.byte(chars, i)] = i - 1 end
	local out, chunk, buf, bits = {}, {}, 0, 0
	for i = 1, #data do
		local v = lookup[string.byte(data, i)]
		if v then
			buf = buf * 64 + v
			bits += 6
			if bits >= 8 then
				bits -= 8
				local p = 2 ^ bits
				local byte = math.floor(buf / p)
				buf = buf - byte * p
				chunk[#chunk + 1] = string.char(byte)
				if #chunk >= 4096 then
					out[#out + 1] = table.concat(chunk)
					chunk = {}
				end
			end
		end
	end
	out[#out + 1] = table.concat(chunk)
	return table.concat(out)
end

-- Logo embutido (PNG com transparência). É gravado uma vez na pasta workspace do executor.
-- Se existir RealisticsCams_logo.png / .jpg na pasta, esse arquivo tem prioridade.
X.LOGO_B64 = [==[
iVBORw0KGgoAAAANSUhEUgAAAtAAAAFOCAMAAACYDdoAAAADAFBMVEVdXF4eHh4eHyFXICCkpKTeHC1jXVodXV0NDmkpJxpUVCgfICBhSzfp3tSRdHRbIiJJ
OkllY2KdmZwfgf+fn5+SICyFeXBjXVrVw7o+PkArVSuRb5H4UlZLQzzLyspFPTh+gH6SkneOgXd9fYhwkHD6nJBBPDpYRDZyk5NAPUBBPkD29vZ3e4E9PUAg
RHL4NEPFxMU+PkAAPqSDSTg+Qj4+QEAhb+l9fYB9iZWDenKBfoGAgH6RhHjBv7/AvsA+QUFAP0N/f4J/gYGCf3+Cf4K/wb+/wL/4hHfAvsPAv8ABAQEEBAQC
AgIXFxcWFhcoKCo1NDgGBgcGBwgFBQUFBQUICAgVFRUWFhaXl5cBVtQnJydHRkoVFhaop6i2trc4ODgOaO3Hx8jX1tdWVVjn5udoZ2omJid9fX2Hh4k9PUFW
VlYWFhd2dXcmJiYZHCM3NzdIR0gZc/n39vdHR0dnZ2hWVlYUFRYlJSUPGicWFhY3NjYTGCdnZmcDXeFcXGEmJieWlpYlJSUoKBYNFyUNFyRAPkIhHiGKioqc
naFHRkcmJicVJSampaYmGRp1dXZHR0h2d3doZ2gATso2NjeXlpd7fIE2NjcAACu9vsA3NzhISElXV1gnFhYEI1NXVlc2NTUDOYoESq5FRUbe3uAKNHIEK2kD
HEZNKCuIh4klJQygnqBoaGgORZUpAABWVlapqak5OUgLYdgBDSR2dnYQGCQcIREqBwg+QERgXmJHNi4eICIXIinAvsCIh4gOU7fg3uAUGiKeoKQZISkjHBuA
foFdYWhIR0cjIhxJRTA0RkYvMR1WVldqJy63tregnp4cHSEINzenp6cCDiJoZ2ciIR1YV1d8gomGhoaXl5hDPTxoZ2h2dnaJiImWlZYhd/rGxcYnJ0nHx8dD
Qz1lW1Wnp6chHh5qOSuHhoeXl5cCDiE9PUNJOTlZWWxKFha4t7gZICZ3dneoqKhvWFiuFyje4OE8QTF3dnaVlZW3trfAvr4qGSojHSMhHSG2trW+wMINJA2A
rfy1AAABAHRSTlMdZ5n1W/zaDAQTCc708g0FGWcj+ur86pv5nBYO/FWUVfoP8hsO/JmdEF+gAdVa+vxt2/n8So78neC6jGesnoxO0VKGYsq+/Px33QX10g/6
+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
]==]

function X.getLogo()
	if X.logoId ~= nil then return X.logoId or nil end
	local ok, res = pcall(function()
		if not (isfile and writefile and getcustomasset) then return nil end
		for _, f in ipairs({ "RealisticsCams_logo.png", "RealisticsCams_logo.jpg" }) do
			if isfile(f) then return getcustomasset(f) end
		end
		local name = "RealisticsCams_logo_v2.png"
		if not isfile(name) then writefile(name, b64decode(X.LOGO_B64)) end
		return getcustomasset(name)
	end)
	X.logoId = (ok and res) or false
	return X.logoId or nil
end

local function runSplash(onDone)
	local g = mk("ScreenGui", { Name = "RCSplash", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1000,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	parentGui(g)
	A.splashGui = g
	local root = mk("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, GroupTransparency = 1 }, g)
	mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, BorderSizePixel = 0 }, root)

	local holder = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.55, 0.55), BackgroundTransparency = 1 }, root)
	mk("UIAspectRatioConstraint", { AspectRatio = 1482 / 687, AspectType = Enum.AspectType.FitWithinMaxSize, DominantAxis = Enum.DominantAxis.Width }, holder)
	mk("UISizeConstraint", { MaxSize = Vector2.new(860, 400) }, holder)
	local scale = mk("UIScale", { Scale = 0.8 }, holder)

	local logoId = X.getLogo()
	local halo
	if logoId then
		halo = mk("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.06, 1.06), BackgroundTransparency = 1,
			Image = logoId, ImageColor3 = Color3.fromRGB(46, 115, 255), ImageTransparency = 0.7, ScaleType = Enum.ScaleType.Fit }, holder)
		mk("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = logoId, ScaleType = Enum.ScaleType.Fit }, holder)
	else
		-- plano B (executor sem writefile/getcustomasset): logo em texto
		mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, RichText = true, Font = Enum.Font.GothamBlack, TextScaled = true,
			Text = '<i><font color="rgb(235,238,245)">Realistic</font><font color="rgb(46,115,255)">Cams</font></i>', TextColor3 = Color3.new(1, 1, 1) }, holder)
	end

	task.spawn(function()
		local t0 = os.clock()
		local fin, hold, fout = 0.85, 1.7, 0.7
		local total = fin + hold + fout
		while not A.destroyed do
			local t = os.clock() - t0
			if t >= total then break end
			local gt, sc = 0, 1
			if t < fin then
				local u = t / fin
				gt = (1 - u) ^ 3
				local c1 = 1.70158
				local c3 = c1 + 1
				local e = 1 + c3 * (u - 1) ^ 3 + c1 * (u - 1) ^ 2
				sc = 0.8 + 0.2 * e
			elseif t < fin + hold then
				local u = (t - fin) / hold
				sc = 1 + 0.035 * u
			else
				local u = (t - fin - hold) / fout
				gt = u * u
				sc = 1.035 + 0.06 * u
			end
			holder.Position = UDim2.new(0.5, 0, 0.5, math.sin(t * 2.4) * 6)
			scale.Scale = sc
			if halo then halo.ImageTransparency = 0.68 + 0.14 * math.sin(t * 3.2) end
			root.GroupTransparency = gt
			RunService.RenderStepped:Wait()
		end
		pcall(function() g:Destroy() end)
		A.splashGui = nil
		if onDone and not A.destroyed then onDone() end
	end)
end

------------------------------------------------------------------------
-- ENTRADAS (teclas)
------------------------------------------------------------------------
connect(UIS.InputBegan, function(input)
	if A.destroyed or input.UserInputType ~= Enum.UserInputType.Keyboard then return end

	if A.capture then
		local id = A.capture
		A.capture = nil
		if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.Unknown then
			setBind(id, input.KeyCode.Name)
		end
		refreshUI()
		return
	end

	if typing() then return end
	local k = input.KeyCode
	for id, key in pairs(KC) do
		if key == k then
			onAction(id)
			return
		end
	end
end)

connect(UIS.InputChanged, function(input)
	if X.wheel(input) then return end
	if not A.droneOn or A.menuOpen or input.UserInputType ~= Enum.UserInputType.MouseWheel then return end
	if A.autoMode ~= "None" then
		S.DFollowDist = clamp(S.DFollowDist - input.Position.Z * 2, 4, 120)
		S.DOrbitRadius = clamp(S.DOrbitRadius - input.Position.Z * 2, 6, 120)
	else
		S.DFOV = clamp(S.DFOV + input.Position.Z * 5, 40, 120)
	end
end)

------------------------------------------------------------------------
-- INICIAR
------------------------------------------------------------------------
RunService:BindToRenderStep("RCRealPre", Enum.RenderPriority.Camera.Value - 1, realPre)
RunService:BindToRenderStep("RCRealPost", Enum.RenderPriority.Camera.Value + 1, realPost)
RunService:BindToRenderStep("RCOverlayStep", Enum.RenderPriority.Camera.Value + 3, function(dt)
	if A.destroyed then return end
	if O.update then O.update(dt) end
	if X.update then X.update(dt) end
	if M.tick then M.tick(dt) end
end)

if S.AutoProfile then pcall(X.loadProfile) end
applyCameraMode()
buildOverlay()
X.buildFx()
buildMenu()

local function Destroy()
	A.destroyed = true
	pcall(X.stopOthers, nil)
	if A.droneOn then pcall(disableDrone) end
	setCleanMode(false)
	for _, n in ipairs({ "RCRealPre", "RCRealPost", "RCOverlayStep", "RCMouse", "RCDrone", "RCFree", "RCPath", "RCRig" }) do
		pcall(function() RunService:UnbindFromRenderStep(n) end)
	end
	pcall(function() CAS:UnbindAction("RCDroneSink") end)
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	if stateConn then pcall(function() stateConn:Disconnect() end) end
	pcall(function() LocalPlayer.CameraMode = originalCameraMode end)
	pcall(function()
		local cam = Workspace.CurrentCamera
		if cam and not A.droneOn then cam.FieldOfView = originalFov end
	end)
	pcall(function() if O.grade then O.grade:Destroy() end end)
	pcall(X.cleanup)
	pcall(dropMouseConns)
	pcall(function() if A.menuGui then A.menuGui:Destroy() end end)
	pcall(function() if A.overlayGui then A.overlayGui:Destroy() end end)
	pcall(function() if A.splashGui then A.splashGui:Destroy() end end)
	env.RealisticsCams = nil
end
env.RealisticsCams = { Destroy = Destroy, Settings = S, Binds = binds }

if S.Splash then
	runSplash(function() setMenu(true) end)
else
	setMenu(true)
end

print("[RealisticsCams] Carregado. Menu: " .. (binds.Menu or "F3") .. " | Drone: " .. (binds.Drone or "P"))

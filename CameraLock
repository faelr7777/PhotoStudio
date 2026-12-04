--[[
    FREECAM + FOCUS LOCK
    Freecam oficial do Roblox com o sistema de foco integrado.

    F3                = liga/desliga a freecam (abre/fecha o sistema de foco)
    O  (segurar)      = mira (cruz, distancia e nome do alvo)
    O  (soltar)       = trava o foco no que esta na mira (Ctrl ao soltar = centro do objeto)
    O  (de novo)      = destrava
    F2                = mostra/oculta o menu de foco
    F4                = liga/desliga a inclinacao automatica (opcional)
    F5                = liga/desliga o efeito de celular (aba Efeito)
    Menu novo: barra lateral com abas (Inicio, Foco, Seguir, Camera, Visual, Efeito, Config)
    Seguir objeto: a camera acompanha o alvo travado enquanto ele se move (aba Seguir)
    Efeito de celular: interface de camera de celular + tremida de mao + cores de celular (aba Efeito)
    Tela de carregamento com imagem (fade-in) e audio sincronizados ao iniciar
                        painel aberto  -> cursor livre (clique nos botoes; botao direito + mover gira a camera)
                        painel oculto  -> controles normais da freecam, o foco continua travado

    Travado: WASD/Q/E movem a camera ao redor do alvo, Z/C inclinam, scroll muda o zoom.
    Demais teclas da freecam oficial: WASD, Q/E, botao direito, setas, [ ] ; ' V B N M, \ (DoF),
    / R T (travar em jogador), G (informacoes), X (UI do jogo), L (lista de jogadores).
]]

local ENV = (getgenv and getgenv()) or _G
if ENV.__FCF_CLEANUP then pcall(ENV.__FCF_CLEANUP) end

local pi    = math.pi
local abs   = math.abs
local clamp = math.clamp
local exp   = math.exp
local rad   = math.rad
local sign  = math.sign
local sqrt  = math.sqrt
local tan   = math.tan

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local MarketplaceService = game:GetService("MarketplaceService")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	LocalPlayer = Players.LocalPlayer
end

local Camera = Workspace.CurrentCamera
local conns = {}
table.insert(conns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	local newCamera = Workspace.CurrentCamera
	if newCamera then Camera = newCamera end
end))

------------------------------------------------------------------------
-- CONFIGURACAO
------------------------------------------------------------------------
local CFG = {
	ToggleKey        = Enum.KeyCode.F3,
	FocusKey         = Enum.KeyCode.O,
	PanelKey         = Enum.KeyCode.F2,
	AutoTiltKey      = Enum.KeyCode.F4,
	PhoneKey         = Enum.KeyCode.F5,
	Accent           = Color3.fromRGB(176, 74, 255), -- cor de destaque do menu
	-- tela de carregamento
	ShowLoading      = true,
	LoadingImage     = "rbxassetid://101265009885516",
	LoadingSound     = "rbxassetid://98198580060183",
	LoadingImageSize = 280,   -- tamanho da imagem (pixels); nao ocupa a tela toda
	LoadingMinTime   = 2.5,   -- duracao minima (s)
	LoadingMaxTime   = 7,     -- duracao maxima (s); normalmente acompanha o tamanho do audio
	CenterModifier   = Enum.KeyCode.LeftControl,
	PanelOpenOnStart = true,
	StudToMeter      = 0.28,
	MaxAimDistance   = 5000,
}

-- opcoes ajustaveis pelo painel
local S = {
	mode = "point",    -- "point" = ponto exato | "model" = centro do objeto
	smooth = 0.25,     -- 0 = trava instantanea, 1 = bem suave
	offX = 0,          -- enquadramento horizontal (graus)
	offY = 0,          -- enquadramento vertical (graus)
	freeDist = 120,    -- distancia do ponto livre (quando nao ha nada na mira)
	showCross = true,
	showDist = true,
	showInfo = true,
	allowChars = true, -- permitir focar em personagens
	useVehicleBox = true, -- detectar veiculos mesmo se o corpo nao for atingido pelo raycast
	allowFree = true,  -- permitir travar em ponto livre (ceu/vazio)
	showCrossLocked = false, -- manter a mira visivel depois de travar
	-- inclinacao automatica (opcional, desligada por padrao)
	autoTilt = false,
	autoTiltMode = "follow", -- "follow" = segue o movimento | "left" = sempre esquerda | "right" = sempre direita
	autoTiltInvert = false,    -- inverte o sentido no modo "follow"
	autoTiltAngle = 12,        -- angulo maximo (graus)
	autoTiltSpeed = 1.2,       -- velocidade de resposta da inclinacao
	autoTiltSmooth = 0.4,      -- suavidade (0 = direto, 1 = bem suave)
	-- seguir objeto
	follow = false,
	followRot = false,         -- gira junto com o objeto
	followSmooth = 0.0,        -- 0 = exato, 1 = bem suave
	followDist = 20,
	-- interface / carregamento
	uiScale = 1,
	loadingSound = true,
	loadingVolume = 0.6,
	-- efeito de celular
	phoneFx = false,         -- liga o filtro
	phoneStyle = "photo",    -- "photo" (iOS foto) | "video" (iOS video, com REC) | "pro" (app manual)
	phoneUI = true,          -- mostra a interface do celular
	phoneGrid = false,       -- grade de tercos
	phoneFocus = true,       -- quadrado amarelo de foco no alvo travado
	phoneBars = true,        -- faixa preta lateral (desligada = faixa translucida)
	phoneShake = true,       -- tremida de mao
	shakeAmount = 0.5,
	shakeSpeed = 1,
	phoneBreath = true,      -- "respiracao" do foco (FOV oscila de leve)
	phoneVignette = 0.5,
	phoneColor = true,       -- cores/contraste de celular
	phoneSoft = 0,           -- suavizacao leve da imagem
}

local FREECAM_MACRO_KB = {CFG.ToggleKey}
local TOGGLE_INPUT_PRIORITY = Enum.ContextActionPriority.Low.Value
local INPUT_PRIORITY = Enum.ContextActionPriority.High.Value

local FREECAM_TILT_RESET_KB = {[Enum.KeyCode.Z] = true, [Enum.KeyCode.C] = true}
local FREECAM_TILT_RESET_GP = {[Enum.KeyCode.ButtonL1] = true, [Enum.KeyCode.ButtonR1] = true}
local FREECAM_DOF_TOGGLE = {[Enum.KeyCode.BackSlash] = true}
local FREECAM_PLAYER_LOCK_TOGGLE = {[Enum.KeyCode.Slash] = true}
local FREECAM_PLAYER_LOCK_SWITCH = {[Enum.KeyCode.R] = true, [Enum.KeyCode.T] = true}
local FREECAM_CUSTOM_GUI_TOGGLE = {[Enum.KeyCode.G] = true}
local FREECAM_PLAYER_GUI_TOGGLE = {[Enum.KeyCode.X] = true}
local FREECAM_LEADERBOARD_TOGGLE = {[Enum.KeyCode.L] = true}

local NAV_GAIN = Vector3.new(1, 1, 1)*64
local PAN_GAIN = Vector2.new(0.75, 1)*8
local FOV_GAIN = 300
local ROLL_GAIN = -pi/2

local VEL_STIFFNESS = 1.5
local PAN_STIFFNESS = 1.0
local FOV_STIFFNESS = 4.0
local ROLL_STIFFNESS = 1.0

local VEL_ADJ_STIFFNESS = 0.75
local PAN_ADJ_STIFFNESS = 0.75
local FOV_ADJ_STIFFNESS = 0.75
local ROLL_ADJ_STIFFNESS = 0.75

local VEL_MIN_STIFFNESS, PAN_MIN_STIFFNESS, FOV_MIN_STIFFNESS, ROLL_MIN_STIFFNESS = 0.01, 0.01, 0.01, 0.01
local VEL_MAX_STIFFNESS, PAN_MAX_STIFFNESS, FOV_MAX_STIFFNESS, ROLL_MAX_STIFFNESS = 10.0, 10.0, 10.0, 10.0

local lastPressTime = {}
local lastResetTime = 0
local DOUBLE_TAP_TIME_THRESHOLD = 0.25
local DOUBLE_TAP_DEBOUNCE_TIME = 0.1

local postEffects = {}
local playerGuiConnection = nil
local cameraConnection = nil
local lightingConnection = nil
local playerAddedConnection = nil
local playerRemovingConnection = nil

local PLAYER_LOCK_DEFAULT_ZOOM = 20
local PLAYER_LOCK_MIN_ZOOM = 5
local PLAYER_LOCK_MAX_ZOOM = 50
local PLAYER_LOCK_DEFAULT_HEIGHT = 0
local PLAYER_LOCK_HEIGHT_RANGE = 10
local playerLockEnabled = false
local playerLockZoom = 20
local playerLockHeight = 0
local playerList = {}
local currentTargetIndex = 1
local rootPart = nil

local screenGuisEnabled = false
local leaderboardEnabled = false
local infoVisible = false

local FreecamDepthOfField = nil

-- estado do efeito de celular (funcoes definidas mais abaixo)
local Phone = {active = false, styles = {}, strips = {}, zoomLbls = {}, lockLbls = {}, vig = {}, t0 = 0, wasOn = false}

------------------------------------------------------------------------
-- ESTADO DA CAMERA E DO FOCO
------------------------------------------------------------------------
local cameraPos = Vector3.new()
local cameraRot = Vector3.new()
local cameraFov = 0

local Focus = {
	aiming = false, locked = false, anchor = nil, localPt = Vector3.zero, worldPt = Vector3.zero,
	name = "", roll = 0, smoothRot = nil, aimRes = nil,
}

local panelOpen = false
local rmbDown = false
local refreshAllUI = function() end
local runLoading = function() end

-- elementos de GUI (criados em buildGui)
local focusGui, cross, topLbl, botLbl, panel, infoLabel, statusLbl, targetLbl = nil, nil, nil, nil, nil, nil, nil, nil
local COL_BG, COL_BTN, COL_ON, COL_TXT = Color3.fromRGB(26, 28, 33), Color3.fromRGB(45, 48, 56), Color3.fromRGB(60, 140, 255), Color3.fromRGB(205, 210, 220)

local function overPanel()
	if not (panelOpen and panel) then return false end
	local m = UserInputService:GetMouseLocation()
	local p, s = panel.AbsolutePosition, panel.AbsoluteSize
	return m.X >= p.X and m.X <= p.X + s.X and m.Y >= p.Y and m.Y <= p.Y + s.Y
end

local function setPanel(v)
	panelOpen = v
	if panel then panel.Visible = v end
	if not v then
		rmbDown = false
		UserInputService.MouseIconEnabled = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

------------------------------------------------------------------------
-- FOCO: escolher o alvo
------------------------------------------------------------------------
local boxCache = setmetatable({}, {__mode = "k"})

local function modelBox(m)
	local c = boxCache[m]
	local now = os.clock()
	if c and now - c.t < 0.1 then return c.cf, c.size end
	local ok, cf, size = pcall(function() return m:GetBoundingBox() end)
	if not ok or not cf then return nil, nil end
	boxCache[m] = {t = now, cf = cf, size = size}
	return cf, size
end

-- sobe de modelo em modelo enquanto o conjunto continuar com tamanho "de objeto" (ex.: um carro inteiro)
local function focusModelOf(inst)
	local m = inst:FindFirstAncestorOfClass("Model")
	if not m then return nil end
	while m.Parent and m.Parent:IsA("Model") do
		local _, size = modelBox(m.Parent)
		if not size or size.Magnitude > 90 then break end
		m = m.Parent
	end
	return m
end

local function describe(part)
	local m = focusModelOf(part)
	if m then return m.Name .. "." .. part.Name end
	return part.Name
end

local function characterOf(part)
	local inst = part
	while inst and inst ~= Workspace do
		if inst:IsA("Model") and inst:FindFirstChildOfClass("Humanoid") then return inst end
		inst = inst.Parent
	end
	return nil
end

-- grupos de colisao: carros costumam ficar em um grupo que NAO colide com o "Default",
-- e o raycast comum atravessa esses carros. Por isso lancamos um raio por grupo.
local collisionGroups = {"Default"}
local groupsT = -100
local function refreshGroups()
	local now = os.clock()
	if now - groupsT < 10 then return end
	groupsT = now
	local ok, list = pcall(function() return PhysicsService:GetRegisteredCollisionGroups() end)
	if ok and type(list) == "table" and #list > 0 then
		local names = {}
		for _, g in ipairs(list) do names[#names + 1] = g.name end
		collisionGroups = names
	end
end

local function castGroup(origin, dir, group)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	pcall(function() params.CollisionGroup = group end)
	local ignore = {}
	for _ = 1, 10 do
		params.FilterDescendantsInstances = ignore
		local res = Workspace:Raycast(origin, dir, params)
		if not res then return nil end
		local part = res.Instance
		if part:IsA("Terrain") then return res end
		local skipInst = nil
		if part.Transparency >= 0.95 then
			skipInst = part -- hitbox invisivel
		elseif not S.allowChars then
			skipInst = characterOf(part)
		end
		if not skipInst then return res end
		ignore[#ignore + 1] = skipInst
	end
	return nil
end

-- veiculos: caixa do modelo (para carros cujo corpo nao responde ao raycast)
local vehicleSeats = {}
local function trackSeat(inst)
	if inst:IsA("VehicleSeat") or inst:IsA("Seat") then vehicleSeats[inst] = true end
end
local seatsScanned = false
local function scanSeats()
	if seatsScanned then return end
	seatsScanned = true
	task.spawn(function()
		local n = 0
		for _, d in ipairs(Workspace:GetDescendants()) do
			trackSeat(d)
			n = n + 1
			if n % 4000 == 0 then task.wait() end
		end
	end)
	table.insert(conns, Workspace.DescendantAdded:Connect(trackSeat))
	table.insert(conns, Workspace.DescendantRemoving:Connect(function(d) vehicleSeats[d] = nil end))
end

local function rayBox(origin, dir, cf, size)
	local o = cf:PointToObjectSpace(origin)
	local d = cf:VectorToObjectSpace(dir)
	local h = size * 0.5
	local tmin, tmax = -math.huge, math.huge
	for _, ax in ipairs({"X", "Y", "Z"}) do
		local oa, da, ha = o[ax], d[ax], h[ax]
		if abs(da) < 1e-8 then
			if oa < -ha or oa > ha then return nil end
		else
			local t1, t2 = (-ha - oa) / da, (ha - oa) / da
			if t1 > t2 then t1, t2 = t2, t1 end
			tmin = math.max(tmin, t1)
			tmax = math.min(tmax, t2)
			if tmin > tmax then return nil end
		end
	end
	if tmax < 0 then return nil end
	return math.max(tmin, 0), tmax
end

local function pickVehicleBox(origin, look)
	local best = nil
	local seen = {}
	for seat in pairs(vehicleSeats) do
		if seat.Parent then
			local root = seat.AssemblyRootPart
			local okSeat = seat:IsA("VehicleSeat") or (root ~= nil and root.AssemblyMass >= 150)
			local m = okSeat and focusModelOf(seat) or nil
			if m and not seen[m] then
				seen[m] = true
				local cf, size = modelBox(m)
				if cf and size.Magnitude > 3 and size.Magnitude < 90 then
					local t1, t2 = rayBox(origin, look, cf, size)
					if t1 and (not best or t1 < best.tEnter) then
						best = {tEnter = t1, tMid = (t1 + t2) * 0.5, model = m, root = root or seat}
					end
				end
			end
		end
	end
	return best
end

-- retorna {pos, part, dist, name, model, free}
local function pickTarget(origin, look)
	refreshGroups()
	local dir = look * CFG.MaxAimDistance
	local best, bestD = nil, nil
	for _, g in ipairs(collisionGroups) do
		local res = castGroup(origin, dir, g)
		if res then
			local d = (res.Position - origin).Magnitude
			if not bestD or d < bestD then best, bestD = res, d end
		end
	end

	local result = nil
	if best then
		local part = best.Instance
		result = {pos = best.Position, part = part, dist = bestD, name = describe(part), model = focusModelOf(part)}
	end

	if S.useVehicleBox then
		local car = pickVehicleBox(origin, look)
		if car then
			local sameCar = result and result.part and result.part:IsDescendantOf(car.model)
			if (not result or car.tEnter < result.dist - 1) and not sameCar then
				result = {pos = origin + look * car.tMid, part = car.root, dist = car.tMid,
					name = car.model.Name .. " (veiculo)", model = car.model}
			end
		end
	end

	if not result and S.allowFree then
		result = {pos = origin + look * S.freeDist, part = nil, dist = S.freeDist, name = "Ponto livre", free = true}
	end
	return result
end

------------------------------------------------------------------------
-- FOCO: travar / destravar / aplicar
------------------------------------------------------------------------
function Focus.unlock(msg)
	Focus.locked = false
	Focus.anchor = nil
	Focus.smoothRot = nil
end

function Focus.acquire(t, centerMode)
	if not t then return end
	local point = t.pos
	if centerMode and t.model then
		local cf, size = modelBox(t.model)
		if cf and size.Magnitude < 300 then point = cf.Position end
	end
	local part = t.part
	if part and not part:IsA("Terrain") then
		-- ancora na peca "raiz" do conjunto: acompanha carros e nao gira junto com as rodas
		local root = part.AssemblyRootPart or part
		Focus.anchor = root
		Focus.localPt = root.CFrame:PointToObjectSpace(point)
	else
		Focus.anchor = nil
		Focus.worldPt = point
	end
	Focus.name = t.name
	Focus.locked = true
	Focus.roll = cameraRot.Z
	Focus.smoothRot = Camera.CFrame.Rotation
end

local function focusTargetPos()
	if Focus.anchor then return Focus.anchor.CFrame:PointToWorldSpace(Focus.localPt) end
	return Focus.worldPt
end

-- recebe o CFrame calculado pela freecam, devolve o CFrame olhando para o alvo
local function focusApply(cf, dt)
	if not Focus.locked then return cf end
	if Focus.anchor and not Focus.anchor:IsDescendantOf(Workspace) then
		Focus.unlock()
		return cf
	end
	local pos = cf.Position
	local target = focusTargetPos()
	local dir = target - pos
	if dir.Magnitude < 0.05 then return cf end

	local up = (abs(dir.Unit.Y) > 0.999) and Vector3.xAxis or Vector3.yAxis
	local desired = CFrame.lookAt(pos, target, up).Rotation
		* CFrame.Angles(-rad(S.offY), rad(S.offX), 0)
		* CFrame.Angles(0, 0, Focus.roll)

	if (not Focus.smoothRot) or S.smooth < 0.01 then
		Focus.smoothRot = desired
	else
		local rate = 2.5 + 90 * (1 - S.smooth) ^ 2
		Focus.smoothRot = Focus.smoothRot:Lerp(desired, 1 - exp(-rate * dt))
	end

	local out = CFrame.new(pos) * Focus.smoothRot
	-- a freecam passa a "acreditar" nessa rotacao: o movimento (WASD) fica relativo ao alvo e nao ha salto ao destravar
	cameraRot = Vector3.new(out:ToEulerAnglesYXZ())
	return out
end

------------------------------------------------------------------------
-- SEGUIR OBJETO: a camera acompanha o alvo travado enquanto ele se move
------------------------------------------------------------------------
local Follow = {prev = nil, prevYaw = nil, fp = nil, wantDist = nil, dist = 0}

local function followReset()
	Follow.prev, Follow.prevYaw, Follow.fp, Follow.wantDist = nil, nil, nil, nil
	Follow.dist = 0
end

-- chamada a cada quadro ANTES de montar o CFrame da freecam (mexe so em cameraPos)
local function followApply(dt, vel)
	if not Focus.locked then
		Follow.prev, Follow.prevYaw, Follow.fp = nil, nil, nil
		Follow.dist = 0
		return
	end

	local tp = focusTargetPos()
	local fp = tp

	if S.follow then
		-- suavidade: o ponto seguido anda um pouco atras do alvo real
		if not Follow.fp then Follow.fp = tp end
		if S.followSmooth > 0.01 and dt > 0 then
			local rate = 1 / (S.followSmooth * 0.8)
			Follow.fp = Follow.fp:Lerp(tp, 1 - exp(-rate * dt))
		else
			Follow.fp = tp
		end
		fp = Follow.fp

		-- acompanha o deslocamento do objeto
		if Follow.prev then
			cameraPos = cameraPos + (fp - Follow.prev)
		end

		-- gira junto com o objeto (mantem o mesmo lado dele nas curvas)
		if S.followRot and Focus.anchor then
			local lv = Focus.anchor.CFrame.LookVector
			if Vector3.new(lv.X, 0, lv.Z).Magnitude > 0.2 then
				local yaw = math.atan2(-lv.X, -lv.Z)
				if Follow.prevYaw and Follow.prev then
					local d = (yaw - Follow.prevYaw + pi) % (2 * pi) - pi
					cameraPos = fp + CFrame.Angles(0, d, 0):VectorToWorldSpace(cameraPos - fp)
				end
				Follow.prevYaw = yaw
			end
		else
			Follow.prevYaw = nil
		end
	else
		Follow.prev, Follow.prevYaw, Follow.fp = nil, nil, nil
	end

	-- distancia: aproximar/afastar (funciona com ou sem "seguir")
	local off = cameraPos - fp
	local d = off.Magnitude
	if Follow.wantDist and d > 0.01 then
		if vel.Magnitude > 0.05 then
			Follow.wantDist = nil -- voce mexeu a camera: a distancia volta a ser livre
		else
			local nd = d + (Follow.wantDist - d) * (1 - exp(-5 * dt))
			cameraPos = fp + off.Unit * nd
			d = nd
			if abs(nd - Follow.wantDist) < 0.05 then Follow.wantDist = nil end
		end
	end
	Follow.dist = d

	if S.follow then Follow.prev = fp end
end

------------------------------------------------------------------------
-- MOLA
------------------------------------------------------------------------
local Spring = {}
Spring.__index = Spring

function Spring.new(freq, pos)
	local self = setmetatable({}, Spring)
	self.f = freq
	self.p = pos
	self.v = pos*0
	return self
end

function Spring:Update(dt, goal)
	local f = self.f*2*pi
	local p0 = self.p
	local v0 = self.v

	local offset = goal - p0
	local decay = exp(-f*dt)

	local p1 = goal + (v0*dt - offset*(f*dt + 1))*decay
	local v1 = (f*dt*(offset*f - v0) + v0)*decay

	self.p = p1
	self.v = v1
	return p1
end

function Spring:SetFreq(freq) self.f = freq end

function Spring:Reset(pos)
	self.p = pos
	self.v = pos*0
end

local velSpring = Spring.new(VEL_STIFFNESS, Vector3.new())
local panSpring = Spring.new(PAN_STIFFNESS, Vector2.new())
local fovSpring = Spring.new(FOV_STIFFNESS, 0)
local rollSpring = Spring.new(ROLL_STIFFNESS, 0)
local autoTiltSpring = Spring.new(1.2, 0)
local autoTiltFiltered = 0

------------------------------------------------------------------------
-- ENTRADAS
------------------------------------------------------------------------
local PlayerState = {}

local Input = {}
do
	local thumbstickCurve
	do
		local K_CURVATURE = 2.0
		local K_DEADZONE = 0.15

		local function fCurve(x)
			return (exp(K_CURVATURE*x) - 1)/(exp(K_CURVATURE) - 1)
		end

		local function fDeadzone(x)
			return fCurve((x - K_DEADZONE)/(1 - K_DEADZONE))
		end

		function thumbstickCurve(x)
			return sign(x)*clamp(fDeadzone(abs(x)), 0, 1)
		end
	end

	local gamepad = {
		ButtonX = 0, ButtonY = 0,
		DPadDown = 0, DPadUp = 0, DPadLeft = 0, DPadRight = 0,
		ButtonL2 = 0, ButtonR2 = 0, ButtonL1 = 0, ButtonR1 = 0,
		Thumbstick1 = Vector2.new(), Thumbstick2 = Vector2.new(),
	}

	local keyboard = {
		W = 0, A = 0, S = 0, D = 0, E = 0, Q = 0, U = 0, H = 0, J = 0, K = 0, I = 0, Y = 0,
		Up = 0, Down = 0, Left = 0, Right = 0, LeftShift = 0, RightShift = 0,
		Z = 0, C = 0, Comma = 0, Period = 0,
		LeftBracket = 0, RightBracket = 0, Semicolon = 0, Quote = 0,
		V = 0, B = 0, N = 0, M = 0,
		BackSlash = 0, Minus = 0, Equals = 0, Slash = 0, R = 0, T = 0, G = 0, X = 0, L = 0,
	}

	local mouse = {Delta = Vector2.new(), MouseWheel = 0}

	local DEFAULT_FPS         = 60
	local NAV_GAMEPAD_SPEED   = Vector3.new(1, 1, 1)
	local NAV_KEYBOARD_SPEED  = Vector3.new(1, 1, 1)
	local PAN_MOUSE_SPEED     = Vector2.new(1, 1)*(pi/64)
	local PAN_MOUSE_SPEED_DT  = PAN_MOUSE_SPEED/DEFAULT_FPS
	local PAN_GAMEPAD_SPEED   = Vector2.new(1, 1)*(pi/8)
	local FOV_WHEEL_SPEED     = 1.0
	local FOV_WHEEL_SPEED_DT  = FOV_WHEEL_SPEED/DEFAULT_FPS
	local FOV_GAMEPAD_SPEED   = 0.25
	local ROLL_GAMEPAD_SPEED  = 1.0
	local ROLL_KEYBOARD_SPEED = 1.0
	local NAV_ADJ_SPEED       = 0.75
	local NAV_MIN_SPEED       = 0.01
	local NAV_MAX_SPEED       = 4.0
	local NAV_SHIFT_MUL       = 0.25
	local FOV_ADJ_SPEED       = 0.75
	local FOV_MIN_SPEED       = 0.01
	local FOV_MAX_SPEED       = 4.0
	local ROLL_ADJ_SPEED      = 0.75
	local ROLL_MIN_SPEED      = 0.01
	local ROLL_MAX_SPEED      = 4.0
	local DoFConstants = {
		FarIntensity = {ADJ = 0.1, MIN = 0.0, MAX = 1.0},
		NearIntensity = {ADJ = 0.1, MIN = 0.0, MAX = 1.0},
		FocusDistance = {ADJ = 20.0, MIN = 0.0, MAX = 200.0},
		FocusRadius = {ADJ = 5.0, MIN = 0.0, MAX = 50.0},
	}

	local navSpeed = 1
	local rollSpeed = 1
	local fovSpeed = 1

	function Input.Vel(dt)
		navSpeed = clamp(navSpeed + dt*(keyboard.Up - keyboard.Down + gamepad.DPadUp - gamepad.DPadDown)*NAV_ADJ_SPEED, NAV_MIN_SPEED, NAV_MAX_SPEED)

		local kGamepad = Vector3.new(
			thumbstickCurve(gamepad.Thumbstick1.X),
			thumbstickCurve(gamepad.ButtonR2) - thumbstickCurve(gamepad.ButtonL2),
			thumbstickCurve(-gamepad.Thumbstick1.Y)
		)*NAV_GAMEPAD_SPEED

		local kKeyboard = Vector3.new(
			keyboard.D - keyboard.A + keyboard.K - keyboard.H,
			keyboard.E - keyboard.Q + keyboard.I - keyboard.Y,
			keyboard.S - keyboard.W + keyboard.J - keyboard.U
		)*NAV_KEYBOARD_SPEED

		local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
		return (kGamepad + kKeyboard)*(navSpeed*(shift and NAV_SHIFT_MUL or 1))
	end

	function Input.Pan(dt)
		local kGamepad = Vector2.new(
			thumbstickCurve(gamepad.Thumbstick2.Y),
			thumbstickCurve(-gamepad.Thumbstick2.X)
		)*PAN_GAMEPAD_SPEED
		local kMouse = mouse.Delta*PAN_MOUSE_SPEED
		if dt > 0 then
			kMouse = (mouse.Delta/dt)*PAN_MOUSE_SPEED_DT
		end
		mouse.Delta = Vector2.new()
		return kGamepad + kMouse
	end

	function Input.Fov(dt)
		fovSpeed = clamp(fovSpeed + dt*(keyboard.Right - keyboard.Left + gamepad.DPadRight - gamepad.DPadLeft)*FOV_ADJ_SPEED, FOV_MIN_SPEED, FOV_MAX_SPEED)
		local kGamepad = (gamepad.ButtonX - gamepad.ButtonY)*FOV_GAMEPAD_SPEED
		local kMouse = mouse.MouseWheel*FOV_WHEEL_SPEED
		if dt > 0 then
			kMouse = (mouse.MouseWheel/dt)*FOV_WHEEL_SPEED_DT
		end
		mouse.MouseWheel = 0
		return (kGamepad + kMouse)*fovSpeed
	end

	function Input.Roll(dt)
		rollSpeed = clamp(rollSpeed + dt*(keyboard.Period - keyboard.Comma)*ROLL_ADJ_SPEED, ROLL_MIN_SPEED, ROLL_MAX_SPEED)
		local kGamepad = (gamepad.ButtonR1 - gamepad.ButtonL1)*ROLL_GAMEPAD_SPEED
		local kKeyboard = (keyboard.C - keyboard.Z)*ROLL_KEYBOARD_SPEED
		return (kGamepad + kKeyboard)*rollSpeed
	end

	function Input.SpringControl(dt)
		local shiftIsDown = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
		local ctrlIsDown = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
		if shiftIsDown or ctrlIsDown then
			return -- Shift/Ctrl + colchetes sao usados pelo Depth of Field
		end

		VEL_STIFFNESS = clamp(VEL_STIFFNESS + dt*(keyboard.RightBracket - keyboard.LeftBracket)*VEL_ADJ_STIFFNESS, VEL_MIN_STIFFNESS, VEL_MAX_STIFFNESS)
		velSpring:SetFreq(VEL_STIFFNESS)

		PAN_STIFFNESS = clamp(PAN_STIFFNESS + dt*(keyboard.Quote - keyboard.Semicolon)*PAN_ADJ_STIFFNESS, PAN_MIN_STIFFNESS, PAN_MAX_STIFFNESS)
		panSpring:SetFreq(PAN_STIFFNESS)

		FOV_STIFFNESS = clamp(FOV_STIFFNESS + dt*(keyboard.B - keyboard.V)*FOV_ADJ_STIFFNESS, FOV_MIN_STIFFNESS, FOV_MAX_STIFFNESS)
		fovSpring:SetFreq(FOV_STIFFNESS)

		ROLL_STIFFNESS = clamp(ROLL_STIFFNESS + dt*(keyboard.M - keyboard.N)*ROLL_ADJ_STIFFNESS, ROLL_MIN_STIFFNESS, ROLL_MAX_STIFFNESS)
		rollSpring:SetFreq(ROLL_STIFFNESS)
	end

	function Input.DoF(dt)
		local shiftIsDown = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
		local ctrlIsDown = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)

		if shiftIsDown then
			FreecamDepthOfField.FarIntensity = clamp(
				FreecamDepthOfField.FarIntensity + dt * (keyboard.RightBracket - keyboard.LeftBracket) * DoFConstants.FarIntensity.ADJ,
				DoFConstants.FarIntensity.MIN, DoFConstants.FarIntensity.MAX)
			FreecamDepthOfField.InFocusRadius = clamp(
				FreecamDepthOfField.InFocusRadius + dt * (keyboard.Equals - keyboard.Minus) * DoFConstants.FocusRadius.ADJ,
				DoFConstants.FocusRadius.MIN, DoFConstants.FocusRadius.MAX)
		elseif ctrlIsDown then
			FreecamDepthOfField.NearIntensity = clamp(
				FreecamDepthOfField.NearIntensity + dt * (keyboard.RightBracket - keyboard.LeftBracket) * DoFConstants.NearIntensity.ADJ,
				DoFConstants.NearIntensity.MIN, DoFConstants.NearIntensity.MAX)
		else
			FreecamDepthOfField.FocusDistance = clamp(
				FreecamDepthOfField.FocusDistance + dt * (keyboard.Equals - keyboard.Minus) * DoFConstants.FocusDistance.ADJ,
				DoFConstants.FocusDistance.MIN, DoFConstants.FocusDistance.MAX)
		end
	end

	do
		local function resetKeys(keys, tbl)
			for keyEnum, _ in pairs(keys) do
				if tbl[keyEnum.Name] then
					tbl[keyEnum.Name] = 0
				end
			end
		end

		local function handleDoubleTapReset(keyCode)
			local currentTime = os.clock()
			local previousPressTime = lastPressTime[keyCode]
			local timeSinceLastPress = previousPressTime and (currentTime - previousPressTime) or -1

			if previousPressTime and (timeSinceLastPress <= DOUBLE_TAP_TIME_THRESHOLD) then
				if (currentTime - lastResetTime) >= DOUBLE_TAP_DEBOUNCE_TIME then
					cameraRot = Vector3.new(cameraRot.X, cameraRot.Y, 0)
					Focus.roll = 0
					rollSpring:Reset(0)
					resetKeys(FREECAM_TILT_RESET_GP, gamepad)
					resetKeys(FREECAM_TILT_RESET_KB, keyboard)
					lastResetTime = currentTime
				end
			end
			lastPressTime[keyCode] = currentTime
		end

		local function findPlayerLockRootPart(switchDirection)
			if not playerList or #playerList < 1 then
				return nil
			end

			for i = 1, #playerList do
				currentTargetIndex = ((currentTargetIndex - 1) + switchDirection) % #playerList + 1

				local targetPlayer = playerList[currentTargetIndex]
				local targetCharacter = targetPlayer and targetPlayer.Character

				if targetCharacter then
					local humanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
					if humanoid and humanoid.RootPart then
						return humanoid.RootPart
					end
				end

				if switchDirection == 0 then
					switchDirection = 1
				end
			end

			playerLockEnabled = false
			return nil
		end

		local function Keypress(action, state, input)
			keyboard[input.KeyCode.Name] = state == Enum.UserInputState.Begin and 1 or 0

			if FREECAM_TILT_RESET_KB[input.KeyCode] and input.UserInputState == Enum.UserInputState.Begin then
				handleDoubleTapReset(input.KeyCode)
			end

			if FREECAM_DOF_TOGGLE[input.KeyCode] and input.UserInputState == Enum.UserInputState.Begin then
				if not FreecamDepthOfField.Enabled then
					postEffects = {}
					for _, effect in ipairs(Camera:GetChildren()) do
						if effect:IsA("DepthOfFieldEffect") and effect.Enabled and effect ~= FreecamDepthOfField then
							postEffects[#postEffects + 1] = effect
							effect.Enabled = false
						end
					end
					for _, effect in ipairs(Lighting:GetChildren()) do
						if effect:IsA("DepthOfFieldEffect") and effect.Enabled then
							postEffects[#postEffects + 1] = effect
							effect.Enabled = false
						end
					end
					cameraConnection = Camera.ChildAdded:Connect(function(child)
						if child:IsA("DepthOfFieldEffect") and child.Enabled and child ~= FreecamDepthOfField then
							postEffects[#postEffects + 1] = child
							child.Enabled = false
						end
					end)
					lightingConnection = Lighting.ChildAdded:Connect(function(child)
						if child:IsA("DepthOfFieldEffect") and child.Enabled then
							postEffects[#postEffects + 1] = child
							child.Enabled = false
						end
					end)
				else
					for _, effect in ipairs(postEffects) do
						if effect.Parent then
							effect.Enabled = true
						end
					end
					if cameraConnection then cameraConnection:Disconnect() cameraConnection = nil end
					if lightingConnection then lightingConnection:Disconnect() lightingConnection = nil end
					postEffects = {}
				end
				FreecamDepthOfField.Enabled = not FreecamDepthOfField.Enabled
				resetKeys(FREECAM_DOF_TOGGLE, keyboard)
			end

			if FREECAM_PLAYER_LOCK_TOGGLE[input.KeyCode] and input.UserInputState == Enum.UserInputState.Begin then
				playerLockEnabled = not playerLockEnabled
				if playerLockEnabled then
					playerLockZoom = PLAYER_LOCK_DEFAULT_ZOOM
					playerLockHeight = PLAYER_LOCK_DEFAULT_HEIGHT
					rootPart = findPlayerLockRootPart(0)
				end
				resetKeys(FREECAM_PLAYER_LOCK_TOGGLE, keyboard)
			end
			if FREECAM_PLAYER_LOCK_SWITCH[input.KeyCode] and input.UserInputState == Enum.UserInputState.Begin then
				if playerLockEnabled and #playerList > 0 then
					local switchDirection = keyboard.T - keyboard.R
					rootPart = findPlayerLockRootPart(switchDirection)
				end
				resetKeys(FREECAM_PLAYER_LOCK_SWITCH, keyboard)
			end

			if FREECAM_CUSTOM_GUI_TOGGLE[input.KeyCode] and input.UserInputState == Enum.UserInputState.Begin then
				infoVisible = not infoVisible
				if infoLabel then infoLabel.Visible = infoVisible end
				resetKeys(FREECAM_CUSTOM_GUI_TOGGLE, keyboard)
			end

			if FREECAM_PLAYER_GUI_TOGGLE[input.KeyCode] and input.UserInputState == Enum.UserInputState.Begin then
				screenGuisEnabled = not screenGuisEnabled
				local screenGuis = PlayerState.getScreenGuis()
				for _, g in pairs(screenGuis) do
					if g.Parent and g ~= focusGui then
						g.Enabled = screenGuisEnabled
					end
				end
				resetKeys(FREECAM_PLAYER_GUI_TOGGLE, keyboard)
			end

			if FREECAM_LEADERBOARD_TOGGLE[input.KeyCode] and input.UserInputState == Enum.UserInputState.Begin then
				leaderboardEnabled = not leaderboardEnabled
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, leaderboardEnabled)
				resetKeys(FREECAM_LEADERBOARD_TOGGLE, keyboard)
			end

			return Enum.ContextActionResult.Sink
		end

		local function GpButton(action, state, input)
			gamepad[input.KeyCode.Name] = state == Enum.UserInputState.Begin and 1 or 0

			if FREECAM_TILT_RESET_GP[input.KeyCode] and input.UserInputState == Enum.UserInputState.Begin then
				handleDoubleTapReset(input.KeyCode)
			end

			return Enum.ContextActionResult.Sink
		end

		-- com o painel aberto o cursor fica livre: so gira a camera segurando o botao direito
		local function MousePan(action, state, input)
			if panelOpen and not rmbDown then
				mouse.Delta = Vector2.new()
				return Enum.ContextActionResult.Pass
			end
			local delta = input.Delta
			mouse.Delta = Vector2.new(-delta.Y, -delta.X)
			return Enum.ContextActionResult.Sink
		end

		local function Thumb(action, state, input)
			gamepad[input.KeyCode.Name] = input.Position
			return Enum.ContextActionResult.Sink
		end

		local function Trigger(action, state, input)
			gamepad[input.KeyCode.Name] = input.Position.Z
			return Enum.ContextActionResult.Sink
		end

		local function MouseWheel(action, state, input)
			if panelOpen and overPanel() then
				return Enum.ContextActionResult.Pass -- rolar a lista do painel nao muda o zoom
			end
			mouse[input.UserInputType.Name] = -input.Position.Z
			return Enum.ContextActionResult.Sink
		end

		-- foco: segurar = mirar, soltar = travar, apertar de novo = destravar
		local function FocusAction(action, state, input)
			if state == Enum.UserInputState.Begin then
				if Focus.locked then
					Focus.unlock()
				else
					Focus.aiming = true
				end
			elseif state == Enum.UserInputState.End then
				if Focus.aiming then
					Focus.aiming = false
					local centerMode = (S.mode == "model") or UserInputService:IsKeyDown(CFG.CenterModifier)
					Focus.acquire(Focus.aimRes, centerMode)
				end
			end
			return Enum.ContextActionResult.Sink
		end

		local function PanelAction(action, state, input)
			if state == Enum.UserInputState.Begin then
				setPanel(not panelOpen)
			end
			return Enum.ContextActionResult.Sink
		end

		local function AutoTiltAction(action, state, input)
			if state == Enum.UserInputState.Begin then
				S.autoTilt = not S.autoTilt
				refreshAllUI()
			end
			return Enum.ContextActionResult.Sink
		end

		local function PhoneAction(action, state, input)
			if state == Enum.UserInputState.Begin then
				S.phoneFx = not S.phoneFx
				Phone.apply()
				refreshAllUI()
			end
			return Enum.ContextActionResult.Sink
		end

		local function Zero(t)
			for k, v in pairs(t) do
				t[k] = v*0
			end
		end

		function Input.StartCapture()
			ContextActionService:BindActionAtPriority("FCF_Keyboard", Keypress, false, INPUT_PRIORITY,
				Enum.KeyCode.W, Enum.KeyCode.U, Enum.KeyCode.A, Enum.KeyCode.H,
				Enum.KeyCode.S, Enum.KeyCode.J, Enum.KeyCode.D, Enum.KeyCode.K,
				Enum.KeyCode.E, Enum.KeyCode.I, Enum.KeyCode.Q, Enum.KeyCode.Y)
			ContextActionService:BindActionAtPriority("FCF_KeyboardControlSpeed", Keypress, false, INPUT_PRIORITY,
				Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right)
			ContextActionService:BindActionAtPriority("FCF_GamepadControlSpeed", GpButton, false, INPUT_PRIORITY,
				Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight)
			ContextActionService:BindActionAtPriority("FCF_KeyboardTilt", Keypress, false, INPUT_PRIORITY,
				Enum.KeyCode.Z, Enum.KeyCode.C)
			ContextActionService:BindActionAtPriority("FCF_GamepadTilt", GpButton, false, INPUT_PRIORITY,
				Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)
			ContextActionService:BindActionAtPriority("FCF_KeyboardTiltSpeed", Keypress, false, INPUT_PRIORITY,
				Enum.KeyCode.Comma, Enum.KeyCode.Period)
			ContextActionService:BindActionAtPriority("FCF_KeyboardSmoothness", Keypress, false, INPUT_PRIORITY,
				Enum.KeyCode.LeftBracket, Enum.KeyCode.RightBracket, Enum.KeyCode.Semicolon, Enum.KeyCode.Quote,
				Enum.KeyCode.V, Enum.KeyCode.B, Enum.KeyCode.N, Enum.KeyCode.M)
			ContextActionService:BindActionAtPriority("FCF_KeyboardDoFToggle", Keypress, false, INPUT_PRIORITY, Enum.KeyCode.BackSlash)
			ContextActionService:BindActionAtPriority("FCF_KeyboardDoFControls", Keypress, false, INPUT_PRIORITY,
				Enum.KeyCode.Minus, Enum.KeyCode.Equals)
			ContextActionService:BindActionAtPriority("FCF_KeyboardPlayerLockToggle", Keypress, false, INPUT_PRIORITY, Enum.KeyCode.Slash)
			ContextActionService:BindActionAtPriority("FCF_KeyboardPlayerLockSwitch", Keypress, false, INPUT_PRIORITY,
				Enum.KeyCode.R, Enum.KeyCode.T)
			ContextActionService:BindActionAtPriority("FCF_KeyboardCustomGuiToggle", Keypress, false, INPUT_PRIORITY, Enum.KeyCode.G)
			ContextActionService:BindActionAtPriority("FCF_KeyboardPlayerGuiToggle", Keypress, false, INPUT_PRIORITY, Enum.KeyCode.X)
			ContextActionService:BindActionAtPriority("FCF_KeyboardLeaderboardToggle", Keypress, false, INPUT_PRIORITY, Enum.KeyCode.L)
			ContextActionService:BindActionAtPriority("FCF_Focus", FocusAction, false, INPUT_PRIORITY, CFG.FocusKey)
			ContextActionService:BindActionAtPriority("FCF_Panel", PanelAction, false, INPUT_PRIORITY, CFG.PanelKey)
			ContextActionService:BindActionAtPriority("FCF_AutoTilt", AutoTiltAction, false, INPUT_PRIORITY, CFG.AutoTiltKey)
			ContextActionService:BindActionAtPriority("FCF_Phone", PhoneAction, false, INPUT_PRIORITY, CFG.PhoneKey)
			ContextActionService:BindActionAtPriority("FCF_MousePan", MousePan, false, INPUT_PRIORITY, Enum.UserInputType.MouseMovement)
			ContextActionService:BindActionAtPriority("FCF_MouseWheel", MouseWheel, false, INPUT_PRIORITY, Enum.UserInputType.MouseWheel)
			ContextActionService:BindActionAtPriority("FCF_GamepadButton", GpButton, false, INPUT_PRIORITY, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY)
			ContextActionService:BindActionAtPriority("FCF_GamepadTrigger", Trigger, false, INPUT_PRIORITY, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonL2)
			ContextActionService:BindActionAtPriority("FCF_GamepadThumbstick", Thumb, false, INPUT_PRIORITY, Enum.KeyCode.Thumbstick1, Enum.KeyCode.Thumbstick2)
		end

		function Input.StopCapture()
			Zero(gamepad)
			Zero(keyboard)
			Zero(mouse)
			for _, name in ipairs({
				"FCF_Keyboard", "FCF_KeyboardControlSpeed", "FCF_GamepadControlSpeed", "FCF_KeyboardTilt",
				"FCF_GamepadTilt", "FCF_KeyboardTiltSpeed", "FCF_KeyboardSmoothness", "FCF_KeyboardDoFToggle",
				"FCF_KeyboardDoFControls", "FCF_KeyboardPlayerLockToggle", "FCF_KeyboardPlayerLockSwitch",
				"FCF_KeyboardCustomGuiToggle", "FCF_KeyboardPlayerGuiToggle", "FCF_KeyboardLeaderboardToggle",
				"FCF_Focus", "FCF_Panel", "FCF_AutoTilt", "FCF_Phone", "FCF_MousePan", "FCF_MouseWheel", "FCF_GamepadButton",
				"FCF_GamepadTrigger", "FCF_GamepadThumbstick",
			}) do
				ContextActionService:UnbindAction(name)
			end
		end

		function Input.getNavSpeed() return navSpeed end
		function Input.getFovSpeed() return fovSpeed end
		function Input.getRollSpeed() return rollSpeed end
		function Input.setNavSpeed(v) navSpeed = clamp(v, NAV_MIN_SPEED, NAV_MAX_SPEED) end
	end
end

------------------------------------------------------------------------
-- INTERFACE (mira, painel de foco, informacoes)
------------------------------------------------------------------------
local uiRefreshers = {}
refreshAllUI = function()
	for _, f in ipairs(uiRefreshers) do f() end
end
local guiConns = {}

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local function parentGui(g)
	local ok = pcall(function() g.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
	if not ok or not g.Parent then g.Parent = LocalPlayer:WaitForChild("PlayerGui") end
end

local uiRefs = {}
local fpsS = 60

local function buildGui()
	if focusGui and focusGui.Parent then return end

	local P = {
		bg = Color3.fromRGB(12, 10, 18), side1 = Color3.fromRGB(42, 17, 66), side2 = Color3.fromRGB(14, 8, 22),
		card = Color3.fromRGB(19, 17, 27), stroke = Color3.fromRGB(42, 37, 58),
		text = Color3.fromRGB(236, 232, 245), sub = Color3.fromRGB(128, 122, 148),
		accent = CFG.Accent, off = Color3.fromRGB(52, 50, 66), green = Color3.fromRGB(110, 230, 140),
	}
	local function corner(o, r) new("UICorner", {CornerRadius = UDim.new(0, r)}, o) end
	local function stroke(o, col, th) return new("UIStroke", {Color = col, Thickness = th or 1}, o) end

	focusGui = new("ScreenGui", {
		Name = "FreecamFocusGui", ResetOnSpawn = false, IgnoreGuiInset = true,
		DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false,
	}, nil)
	parentGui(focusGui)

	-- informacoes da camera (tecla G)
	infoLabel = new("TextLabel", {
		Name = "Info", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -10),
		Size = UDim2.new(0, 420, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.SourceSansBold, TextSize = 18, TextStrokeTransparency = 0,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Right, Visible = infoVisible, Text = "",
	}, focusGui)

	-- mira (so aparece enquanto mira)
	cross = new("Frame", {Name = "Cross", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 1, Visible = false}, focusGui)
	local function tick(px, py, sx, sy)
		new("Frame", {Position = UDim2.fromOffset(px, py), Size = UDim2.fromOffset(sx, sy),
			BackgroundColor3 = Color3.fromRGB(255, 214, 0), BorderSizePixel = 0}, cross)
	end
	tick(13, 0, 2, 9) tick(13, 19, 2, 9) tick(0, 13, 9, 2) tick(19, 13, 9, 2)
	local function hudLabel(anchorY, posY)
		return new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, anchorY), Position = UDim2.new(0.5, 0, posY, anchorY == 1 and -3 or 3),
			Size = UDim2.fromOffset(300, 16), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = Color3.fromRGB(255, 214, 0), TextStrokeTransparency = 0.4, Text = "",
		}, cross)
	end
	topLbl, botLbl = hudLabel(1, 0), hudLabel(0, 1)

	------------------------------------------------------------------
	-- JANELA
	------------------------------------------------------------------
	panel = new("Frame", {
		Name = "Window", Position = UDim2.fromOffset(70, 60), Size = UDim2.fromOffset(720, 500),
		BackgroundColor3 = P.bg, BorderSizePixel = 0, Visible = false, ClipsDescendants = true,
	}, focusGui)
	corner(panel, 12)
	stroke(panel, Color3.fromRGB(70, 40, 105), 1)
	local scaleObj = new("UIScale", {Scale = S.uiScale}, panel)

	-- barra lateral
	local side = new("Frame", {Size = UDim2.new(0, 184, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0}, panel)
	new("UIGradient", {Rotation = 90, Color = ColorSequence.new(P.side1, P.side2)}, side)
	new("Frame", {Position = UDim2.fromOffset(184, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = P.stroke, BorderSizePixel = 0}, panel)

	local titleLbl = new("TextLabel", {
		Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1,
		Text = "freecam", Font = Enum.Font.GothamBold, TextSize = 30, TextColor3 = Color3.new(1, 1, 1),
	}, side)
	local pill = new("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(58, 22),
		BackgroundTransparency = 1}, side)
	corner(pill, 6)
	stroke(pill, P.accent, 1)
	new("TextLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "v2.0", Font = Enum.Font.GothamMedium,
		TextSize = 12, TextColor3 = P.text}, pill)
	new("Frame", {Position = UDim2.fromOffset(16, 94), Size = UDim2.new(1, -32, 0, 1), BackgroundColor3 = Color3.fromRGB(110, 50, 150),
		BorderSizePixel = 0}, side)

	local tabsHolder = new("Frame", {Position = UDim2.fromOffset(0, 108), Size = UDim2.new(1, 0, 1, -150), BackgroundTransparency = 1}, side)
	new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, tabsHolder)
	new("TextLabel", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -12), Size = UDim2.new(1, -32, 0, 28),
		BackgroundTransparency = 1, Text = "F2 oculta o menu  |  F3 liga/desliga", Font = Enum.Font.Gotham, TextSize = 11,
		TextColor3 = P.sub, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true}, side)

	-- area de conteudo
	local content = new("Frame", {Position = UDim2.fromOffset(185, 0), Size = UDim2.new(1, -185, 1, 0), BackgroundTransparency = 1}, panel)
	local header = new("Frame", {Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1}, content)
	new("Frame", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = P.stroke,
		BorderSizePixel = 0}, header)
	new("TextLabel", {Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -200, 1, 0), BackgroundTransparency = 1,
		Text = "Freecam + Focus Lock", Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = P.sub,
		TextXAlignment = Enum.TextXAlignment.Left}, header)
	uiRefs.fps = new("TextLabel", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -86, 0.5, 0), Size = UDim2.fromOffset(80, 20),
		BackgroundTransparency = 1, Text = "-- FPS", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = P.green,
		TextXAlignment = Enum.TextXAlignment.Right}, header)
	uiRefs.ping = new("TextLabel", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(64, 20),
		BackgroundTransparency = 1, Text = "-- ms", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = P.green,
		TextXAlignment = Enum.TextXAlignment.Right}, header)

	------------------------------------------------------------------
	-- COMPONENTES
	------------------------------------------------------------------
	local function nextOrder(sc)
		local n = (sc:GetAttribute("o") or 0) + 1
		sc:SetAttribute("o", n)
		return n
	end
	local function label(parent, text, size, color, font, pos, sz, xa)
		return new("TextLabel", {
			BackgroundTransparency = 1, Text = text, TextSize = size, TextColor3 = color, Font = font or Enum.Font.Gotham,
			Position = pos or UDim2.new(), Size = sz or UDim2.fromScale(1, 1), TextXAlignment = xa or Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center, TextWrapped = true,
		}, parent)
	end
	local function section(sc, title)
		local l = label(sc, "-  " .. string.upper(title), 11, P.accent, Enum.Font.GothamBold, nil, UDim2.new(1, 0, 0, 22))
		l.LayoutOrder = nextOrder(sc)
	end
	local function card(sc, h)
		local f = new("Frame", {Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = P.card, BorderSizePixel = 0, LayoutOrder = nextOrder(sc)}, sc)
		corner(f, 8)
		stroke(f, P.stroke, 1)
		return f
	end
	local function noteCard(sc, text, h)
		local c = card(sc, h)
		label(c, text, 12, P.sub, Enum.Font.Gotham, UDim2.fromOffset(16, 6), UDim2.new(1, -32, 1, -12))
		return c
	end
	local function switch(c, get, set, onChange)
		local track = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(44, 22),
			BackgroundColor3 = P.off, Text = "", AutoButtonColor = false, BorderSizePixel = 0}, c)
		corner(track, 11)
		local knob = new("Frame", {Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0}, track)
		corner(knob, 8)
		local function refresh()
			local on = get()
			track.BackgroundColor3 = on and P.accent or P.off
			knob.Position = on and UDim2.fromOffset(25, 3) or UDim2.fromOffset(3, 3)
			knob.BackgroundColor3 = on and Color3.new(1, 1, 1) or Color3.fromRGB(190, 188, 205)
		end
		track.MouseButton1Click:Connect(function()
			set(not get())
			refresh()
			if onChange then onChange() end
		end)
		table.insert(uiRefreshers, refresh)
		refresh()
	end
	local function toggleCard(sc, title, sub, get, set, onChange)
		local c = card(sc, sub and 58 or 46)
		label(c, title, 14, P.text, Enum.Font.GothamMedium, UDim2.fromOffset(16, sub and 9 or 0), UDim2.new(1, -90, 0, sub and 20 or 46))
		if sub then
			label(c, sub, 11, P.sub, Enum.Font.Gotham, UDim2.fromOffset(16, 29), UDim2.new(1, -90, 0, 22))
		end
		switch(c, get, set, onChange)
	end
	local function sliderCard(sc, title, minV, maxV, get, set, fmt, onChange)
		local c = card(sc, 66)
		label(c, title, 14, P.text, Enum.Font.GothamMedium, UDim2.fromOffset(16, 8), UDim2.new(1, -120, 0, 20))
		local val = label(c, "", 14, P.accent, Enum.Font.GothamBold, UDim2.new(1, -106, 0, 8), UDim2.fromOffset(90, 20), Enum.TextXAlignment.Right)
		local hit = new("Frame", {Position = UDim2.fromOffset(16, 36), Size = UDim2.new(1, -32, 0, 22), BackgroundTransparency = 1}, c)
		local bar = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 5),
			BackgroundColor3 = P.off, BorderSizePixel = 0}, hit)
		corner(bar, 3)
		local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = P.accent, BorderSizePixel = 0}, bar)
		corner(fill, 3)
		local knob = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), Position = UDim2.fromScale(0, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0}, bar)
		corner(knob, 7)
		stroke(knob, P.accent, 2)

		local function refresh()
			local v = get()
			local a = clamp((v - minV) / (maxV - minV), 0, 1)
			fill.Size = UDim2.fromScale(a, 1)
			knob.Position = UDim2.fromScale(a, 0.5)
			val.Text = fmt(v)
		end
		local dragging = false
		local function setFromX(x)
			local a = clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
			set(minV + (maxV - minV) * a)
			refresh()
			if onChange then onChange() end
		end
		hit.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				setFromX(input.Position.X)
			end
		end)
		table.insert(guiConns, UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				setFromX(input.Position.X)
			end
		end))
		table.insert(guiConns, UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end))
		table.insert(uiRefreshers, refresh)
		refresh()
	end
	local function choiceCard(sc, title, options, get, set, onChange)
		local c = card(sc, 76)
		label(c, title, 14, P.text, Enum.Font.GothamMedium, UDim2.fromOffset(16, 8), UDim2.new(1, -32, 0, 20))
		local holder = new("Frame", {Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -32, 0, 28), BackgroundTransparency = 1}, c)
		new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, holder)
		local n = #options
		local btns = {}
		local refresh
		for i, opt in ipairs(options) do
			local b = new("TextButton", {Size = UDim2.new(1 / n, -(6 * (n - 1)) / n, 1, 0), BackgroundColor3 = P.off, BorderSizePixel = 0,
				Text = opt.label, Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Color3.new(1, 1, 1),
				AutoButtonColor = false, LayoutOrder = i}, holder)
			corner(b, 6)
			b.MouseButton1Click:Connect(function()
				set(opt.value)
				refresh()
				if onChange then onChange() end
			end)
			btns[i] = b
		end
		refresh = function()
			for i, opt in ipairs(options) do
				btns[i].BackgroundColor3 = (get() == opt.value) and P.accent or P.off
			end
		end
		table.insert(uiRefreshers, refresh)
		refresh()
	end
	local function buttonCard(sc, buttons)
		local c = card(sc, 54)
		local holder = new("Frame", {Position = UDim2.fromOffset(14, 11), Size = UDim2.new(1, -28, 0, 32), BackgroundTransparency = 1}, c)
		new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, holder)
		local n = #buttons
		for i, b in ipairs(buttons) do
			local btn = new("TextButton", {Size = UDim2.new(1 / n, -(8 * (n - 1)) / n, 1, 0),
				BackgroundColor3 = b.primary and P.accent or P.off, BorderSizePixel = 0, Text = b.label, Font = Enum.Font.GothamMedium,
				TextSize = 13, TextColor3 = Color3.new(1, 1, 1), LayoutOrder = i}, holder)
			corner(btn, 6)
			btn.MouseButton1Click:Connect(b.fn)
		end
	end
	-- linhas "chave: valor" (como o cartao de servidor)
	local function infoCard(sc, rows)
		local c = card(sc, 18 + 26 * #rows)
		local vals = {}
		for i, r in ipairs(rows) do
			local y = 9 + 26 * (i - 1)
			label(c, r[1], 12, P.sub, Enum.Font.Gotham, UDim2.fromOffset(16, y), UDim2.fromOffset(120, 22))
			vals[i] = label(c, r[2], 12, r[3] or P.text, Enum.Font.GothamMedium, UDim2.fromOffset(140, y), UDim2.new(1, -156, 0, 22))
		end
		return vals
	end

	local function G(key) return function() return S[key] end end
	local function Set(key) return function(v) S[key] = v end end
	local function pct(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end

	------------------------------------------------------------------
	-- ABAS E PAGINAS
	------------------------------------------------------------------
	local TABS = {
		{id = "home", name = "Inicio"},
		{id = "focus", name = "Foco"},
		{id = "follow", name = "Seguir"},
		{id = "camera", name = "Camera"},
		{id = "visual", name = "Visual"},
		{id = "fx", name = "Efeito"},
		{id = "config", name = "Config"},
	}
	local pages, tabBtns = {}, {}

	local function selectTab(id)
		for _, t in ipairs(TABS) do
			local on = (t.id == id)
			pages[t.id].Visible = on
			local b = tabBtns[t.id]
			b.btn.BackgroundTransparency = on and 0.55 or 1
			b.bar.Visible = on
			b.lbl.TextColor3 = on and Color3.new(1, 1, 1) or P.sub
		end
	end

	for i, t in ipairs(TABS) do
		local sc = new("ScrollingFrame", {
			Position = UDim2.fromOffset(0, 47), Size = UDim2.new(1, 0, 1, -47), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 3, ScrollBarImageColor3 = P.accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Visible = false,
		}, content)
		new("UIPadding", {PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 16)}, sc)
		new("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, sc)
		pages[t.id] = sc

		local btn = new("TextButton", {Size = UDim2.new(1, -24, 0, 40), Position = UDim2.fromOffset(12, 0), BackgroundColor3 = Color3.fromRGB(70, 30, 105),
			BackgroundTransparency = 1, BorderSizePixel = 0, Text = "", AutoButtonColor = false, LayoutOrder = i}, tabsHolder)
		corner(btn, 8)
		local bar = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -12, 0.5, 0), Size = UDim2.fromOffset(3, 22),
			BackgroundColor3 = P.accent, BorderSizePixel = 0, Visible = false}, btn)
		local lbl = label(btn, t.name, 14, P.sub, Enum.Font.GothamMedium, UDim2.fromOffset(16, 0), UDim2.new(1, -20, 1, 0))
		tabBtns[t.id] = {btn = btn, bar = bar, lbl = lbl}
		btn.MouseButton1Click:Connect(function() selectTab(t.id) end)
	end

	------------------------------------------------------------------
	-- PAGINA: INICIO
	------------------------------------------------------------------
	local pHome = pages.home
	section(pHome, "Jogador")
	do
		local c = card(pHome, 96)
		local av = new("ImageLabel", {Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(64, 64), BackgroundColor3 = P.off,
			BorderSizePixel = 0, Image = ""}, c)
		corner(av, 32)
		stroke(av, P.accent, 2)
		task.spawn(function()
			local ok, img = pcall(function()
				return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			if ok and img and av.Parent then av.Image = img end
		end)
		label(c, LocalPlayer.DisplayName, 18, Color3.new(1, 1, 1), Enum.Font.GothamBold, UDim2.fromOffset(96, 12), UDim2.new(1, -112, 0, 24))
		label(c, "@" .. LocalPlayer.Name, 13, P.accent, Enum.Font.GothamMedium, UDim2.fromOffset(96, 36), UDim2.new(1, -112, 0, 18))
		label(c, "ID: " .. tostring(LocalPlayer.UserId), 12, P.sub, Enum.Font.Gotham, UDim2.fromOffset(96, 54), UDim2.new(1, -112, 0, 16))
		label(c, "Idade da conta: " .. tostring(LocalPlayer.AccountAge) .. " dias", 12, P.sub, Enum.Font.Gotham,
			UDim2.fromOffset(96, 70), UDim2.new(1, -112, 0, 16))
	end

	section(pHome, "Servidor")
	do
		local vals = infoCard(pHome, {
			{"Jogo", game.Name},
			{"Jogadores", "-", P.green},
			{"Place ID", tostring(game.PlaceId), P.accent},
			{"Job ID", (game.JobId ~= "" and game.JobId or "(local / Studio)"), P.sub},
		})
		uiRefs.players = vals[2]
		task.spawn(function()
			local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
			if ok and info and info.Name and vals[1].Parent then vals[1].Text = info.Name end
		end)
	end

	section(pHome, "Status")
	do
		local vals = infoCard(pHome, {
			{"Freecam", "Ativa", P.green},
			{"Foco", "-"},
			{"Seguir objeto", "-"},
			{"Inclinacao automatica", "-"},
		})
		uiRefs.hFocus, uiRefs.hFollow, uiRefs.hTilt = vals[2], vals[3], vals[4]
	end

	section(pHome, "Atalhos")
	noteCard(pHome, "F3: liga/desliga a freecam\nF2: mostra/oculta este menu\nO (segurar): mirar | soltar: travar | O de novo: destravar\nCtrl ao soltar O: travar no centro do objeto\nF4: inclinacao automatica | F5: efeito de celular\nG: informacoes | X: UI do jogo\nWASD / Q E: mover | botao direito: girar (com o menu aberto)", 128)

	section(pHome, "Sobre")
	do
		local c = card(pHome, 62)
		new("Frame", {Size = UDim2.new(0, 3, 1, -16), Position = UDim2.fromOffset(10, 8), BackgroundColor3 = P.accent, BorderSizePixel = 0}, c)
		label(c, "Freecam + Focus Lock", 14, P.text, Enum.Font.GothamMedium, UDim2.fromOffset(24, 8), UDim2.new(1, -40, 0, 22))
		label(c, "Baseado na freecam do Roblox | tudo local, so visual", 11, P.sub, Enum.Font.Gotham, UDim2.fromOffset(24, 32), UDim2.new(1, -40, 0, 20))
	end

	------------------------------------------------------------------
	-- PAGINA: FOCO
	------------------------------------------------------------------
	local pFocus = pages.focus
	section(pFocus, "Trava")
	do
		local c = card(pFocus, 66)
		statusLbl = label(c, "Status: LIVRE", 13, P.sub, Enum.Font.GothamBold, UDim2.fromOffset(16, 8), UDim2.new(1, -32, 0, 20))
		targetLbl = label(c, "Alvo: -", 12, P.text, Enum.Font.Gotham, UDim2.fromOffset(16, 28), UDim2.new(1, -32, 0, 32))
		targetLbl.TextYAlignment = Enum.TextYAlignment.Top
	end
	buttonCard(pFocus, {
		{label = "Travar no centro da tela", primary = true, fn = function()
			local cf = Camera.CFrame
			local t = pickTarget(cf.Position, cf.LookVector)
			if t then Focus.acquire(t, S.mode == "model") end
		end},
		{label = "Destravar", fn = function() Focus.unlock() end},
	})
	choiceCard(pFocus, "Modo de trava", {{label = "Ponto exato", value = "point"}, {label = "Centro do objeto", value = "model"}},
		G("mode"), Set("mode"))
	section(pFocus, "Enquadramento")
	sliderCard(pFocus, "Suavidade da trava", 0, 1, G("smooth"), Set("smooth"), pct)
	sliderCard(pFocus, "Posicao horizontal", -25, 25, G("offX"), Set("offX"), function(v) return string.format("%.0f graus", v) end)
	sliderCard(pFocus, "Posicao vertical", -25, 25, G("offY"), Set("offY"), function(v) return string.format("%.0f graus", v) end)
	sliderCard(pFocus, "Distancia do ponto livre", 10, 1000, G("freeDist"), Set("freeDist"), function(v) return string.format("%.0f studs", v) end)
	section(pFocus, "Alvos")
	toggleCard(pFocus, "Travar em ponto livre", "Ceu, vazio ou qualquer ponto do mundo", G("allowFree"), Set("allowFree"))
	toggleCard(pFocus, "Detectar veiculos", "Usa a caixa do modelo se o raycast atravessar o carro", G("useVehicleBox"), Set("useVehicleBox"))
	toggleCard(pFocus, "Permitir personagens", "Focar em avatares e NPCs", G("allowChars"), Set("allowChars"))

	------------------------------------------------------------------
	-- PAGINA: SEGUIR
	------------------------------------------------------------------
	local pFollow = pages.follow
	section(pFollow, "Seguir objeto")
	noteCard(pFollow, "Trave um alvo (segure O e solte) e ligue abaixo: a camera passa a acompanhar o objeto enquanto ele se move, mantendo a distancia. Voce ainda pode mover a camera livremente.", 66)
	toggleCard(pFollow, "Seguir objeto em movimento", "A camera anda junto com o alvo travado", G("follow"), Set("follow"),
		function() Follow.wantDist = nil end)
	toggleCard(pFollow, "Girar junto com o objeto", "Mantem o mesmo lado do objeto nas curvas", G("followRot"), Set("followRot"))
	sliderCard(pFollow, "Suavidade do seguimento", 0, 1, G("followSmooth"), Set("followSmooth"), pct)
	section(pFollow, "Distancia")
	sliderCard(pFollow, "Distancia do alvo", 2, 300, G("followDist"), Set("followDist"),
		function(v) return string.format("%.0f studs", v) end, function() Follow.wantDist = S.followDist end)
	buttonCard(pFollow, {
		{label = "Aproximar", fn = function() if Follow.dist > 0 then Follow.wantDist = math.max(2, Follow.dist * 0.8) end end},
		{label = "Afastar", fn = function() if Follow.dist > 0 then Follow.wantDist = math.min(300, Follow.dist * 1.25) end end},
	})
	do
		local vals = infoCard(pFollow, {{"Estado", "-"}, {"Distancia atual", "-", P.accent}})
		uiRefs.followLbl, uiRefs.distLbl = vals[1], vals[2]
	end

	------------------------------------------------------------------
	-- PAGINA: CAMERA
	------------------------------------------------------------------
	local pCam = pages.camera
	section(pCam, "Movimento")
	sliderCard(pCam, "Velocidade de movimento", 0.05, 4, function() return Input.getNavSpeed() end, function(v) Input.setNavSpeed(v) end,
		function(v) return string.format("%.2fx", v) end)
	sliderCard(pCam, "Campo de visao (FOV)", 5, 120, function() return cameraFov end, function(v) cameraFov = clamp(v, 1, 120) end,
		function(v) return string.format("%.0f", v) end)
	section(pCam, "Suavidade (menor = mais suave)")
	sliderCard(pCam, "Movimento", 0.05, 10, function() return VEL_STIFFNESS end, function(v) VEL_STIFFNESS = v end,
		function(v) return string.format("%.2f", v) end)
	sliderCard(pCam, "Rotacao", 0.05, 10, function() return PAN_STIFFNESS end, function(v) PAN_STIFFNESS = v end,
		function(v) return string.format("%.2f", v) end)
	sliderCard(pCam, "Zoom", 0.05, 10, function() return FOV_STIFFNESS end, function(v) FOV_STIFFNESS = v end,
		function(v) return string.format("%.2f", v) end)
	section(pCam, "Inclinacao automatica")
	toggleCard(pCam, "Ativar inclinacao automatica (F4)", "Inclina a camera conforme ela se move", G("autoTilt"), Set("autoTilt"))
	choiceCard(pCam, "Lado da inclinacao", {
		{label = "Seguir mov.", value = "follow"}, {label = "Esquerda", value = "left"}, {label = "Direita", value = "right"},
	}, G("autoTiltMode"), Set("autoTiltMode"))
	toggleCard(pCam, "Inverter sentido (modo seguir)", nil, G("autoTiltInvert"), Set("autoTiltInvert"))
	sliderCard(pCam, "Angulo maximo", 0, 45, G("autoTiltAngle"), Set("autoTiltAngle"), function(v) return string.format("%.0f graus", v) end)
	sliderCard(pCam, "Velocidade da inclinacao", 0.15, 5, G("autoTiltSpeed"), Set("autoTiltSpeed"), function(v) return string.format("%.2f", v) end)
	sliderCard(pCam, "Suavidade da inclinacao", 0, 1, G("autoTiltSmooth"), Set("autoTiltSmooth"), pct)

	------------------------------------------------------------------
	-- PAGINA: VISUAL
	------------------------------------------------------------------
	local pVis = pages.visual
	section(pVis, "Mira")
	toggleCard(pVis, "Mostrar mira", "Aparece enquanto voce mira (O pressionado)", G("showCross"), Set("showCross"))
	toggleCard(pVis, "Manter mira ao travar", "Por padrao a mira some depois do lock", G("showCrossLocked"), Set("showCrossLocked"))
	toggleCard(pVis, "Mostrar distancia", nil, G("showDist"), Set("showDist"))
	toggleCard(pVis, "Mostrar informacoes do alvo", nil, G("showInfo"), Set("showInfo"))
	section(pVis, "Informacoes")
	toggleCard(pVis, "Informacoes da camera (G)", "Velocidade, FOV, inclinacao, DoF e foco", function() return infoVisible end,
		function(v)
			infoVisible = v
			if infoLabel then infoLabel.Visible = v end
		end)

	------------------------------------------------------------------
	-- PAGINA: EFEITO (filtro de celular)
	------------------------------------------------------------------
	local pFx = pages.fx
	local fxApply = function() Phone.apply() end
	section(pFx, "Filtro de celular")
	noteCard(pFx, "Simula a tela de um celular filmando: interface da camera, tremida de mao e cores de celular. Atalho: F5.", 52)
	toggleCard(pFx, "Ativar efeito de celular (F5)", "Liga a interface e os efeitos abaixo", G("phoneFx"), Set("phoneFx"), fxApply)
	choiceCard(pFx, "Estilo da interface", {
		{label = "iOS Foto", value = "photo"}, {label = "iOS Video", value = "video"}, {label = "App Pro", value = "pro"},
	}, G("phoneStyle"), Set("phoneStyle"), fxApply)
	toggleCard(pFx, "Mostrar interface do celular", "Botoes, zoom, modos e disparador", G("phoneUI"), Set("phoneUI"), fxApply)
	toggleCard(pFx, "Faixa preta lateral", "Desligado = faixa translucida sobre a imagem", G("phoneBars"), Set("phoneBars"), fxApply)
	toggleCard(pFx, "Grade (regra dos tercos)", nil, G("phoneGrid"), Set("phoneGrid"), fxApply)
	toggleCard(pFx, "Quadrado de foco no alvo", "Amarelo + BLOQUEIO DE AE/AF quando o alvo esta travado", G("phoneFocus"), Set("phoneFocus"), fxApply)

	section(pFx, "Camera na mao")
	toggleCard(pFx, "Tremida de mao", "A tela balanca como se voce segurasse o celular", G("phoneShake"), Set("phoneShake"))
	sliderCard(pFx, "Intensidade da tremida", 0, 3, G("shakeAmount"), Set("shakeAmount"), function(v) return string.format("%.2fx", v) end)
	sliderCard(pFx, "Velocidade da tremida", 0.3, 3, G("shakeSpeed"), Set("shakeSpeed"), function(v) return string.format("%.2fx", v) end)
	toggleCard(pFx, "Respiracao do foco", "O zoom oscila de leve, como o autofoco do celular", G("phoneBreath"), Set("phoneBreath"))

	section(pFx, "Imagem")
	sliderCard(pFx, "Vinheta", 0, 1, G("phoneVignette"), Set("phoneVignette"), pct, fxApply)
	toggleCard(pFx, "Cores de celular (HDR)", "Mais saturacao e contraste", G("phoneColor"), Set("phoneColor"), fxApply)
	sliderCard(pFx, "Suavizar imagem", 0, 1, G("phoneSoft"), Set("phoneSoft"), pct, fxApply)

	------------------------------------------------------------------
	-- PAGINA: CONFIG
	------------------------------------------------------------------
	local pCfg = pages.config
	section(pCfg, "Interface")
	sliderCard(pCfg, "Escala da interface", 0.7, 1.4, G("uiScale"), function(v)
		S.uiScale = v
		scaleObj.Scale = v
	end, function(v) return string.format("%.2fx", v) end)
	section(pCfg, "Carregamento")
	toggleCard(pCfg, "Som do carregamento", nil, G("loadingSound"), Set("loadingSound"))
	sliderCard(pCfg, "Volume do som", 0, 1, G("loadingVolume"), Set("loadingVolume"), pct)
	buttonCard(pCfg, {{label = "Rever tela de carregamento", primary = true, fn = function() task.spawn(runLoading, true) end}})

	selectTab("home")
	for _, f in ipairs(uiRefreshers) do f() end

	------------------------------------------------------------------
	-- ARRASTAR A JANELA
	------------------------------------------------------------------
	local function makeDraggable(handle)
		local dragging, startMouse, startPos = false, Vector2.zero, UDim2.new()
		handle.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				startMouse = Vector2.new(input.Position.X, input.Position.Y)
				startPos = panel.Position
			end
		end)
		table.insert(guiConns, UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local d = Vector2.new(input.Position.X, input.Position.Y) - startMouse
				panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end))
		table.insert(guiConns, UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end))
	end
	makeDraggable(header)
	makeDraggable(titleLbl)
end

------------------------------------------------------------------------
-- EFEITO DE CELULAR
------------------------------------------------------------------------
local PHONE_STRIP = 132
local PH_YEL = Color3.fromRGB(255, 214, 10)

local function phoneBuild()
	if Phone.gui and Phone.gui.Parent then return end
	local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
	local DARK = Color3.fromRGB(44, 44, 47)
	local BLUE = Color3.fromRGB(10, 132, 255)
	local CENTER = Enum.HorizontalAlignment.Center

	local function corner(o, r) new("UICorner", {CornerRadius = UDim.new(0, r)}, o) end
	local function frame(parent, props)
		props.BorderSizePixel = 0
		return new("Frame", props, parent)
	end
	local function text(parent, str, size, color, props)
		local p = {BackgroundTransparency = 1, Text = str, TextSize = size, TextColor3 = color, Font = Enum.Font.GothamMedium}
		for k, v in pairs(props or {}) do p[k] = v end
		return new("TextLabel", p, parent)
	end
	local function disc(parent, d, props, fill)
		local p = {Size = UDim2.fromOffset(d, d), BackgroundColor3 = fill or DARK, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5)}
		for k, v in pairs(props or {}) do p[k] = v end
		local f = new("Frame", p, parent)
		new("UICorner", {CornerRadius = UDim.new(1, 0)}, f)
		return f
	end
	local function ring(parent, d, th, col, props)
		local f = disc(parent, d, props, BLACK)
		f.BackgroundTransparency = 1
		new("UIStroke", {Color = col, Thickness = th}, f)
		return f
	end

	local g = new("ScreenGui", {Name = "FreecamPhoneFx", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 998,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false}, nil)
	parentGui(g)
	Phone.gui = g

	-- vinheta (4 bordas com degrade)
	local vig = new("Frame", {Name = "Vignette", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1}, g)
	Phone.vigFrame = vig
	local function edge(pos, size, anchor, rot)
		local f = frame(vig, {AnchorPoint = anchor, Position = pos, Size = size, BackgroundColor3 = BLACK})
		Phone.vig[#Phone.vig + 1] = new("UIGradient", {Rotation = rot}, f)
	end
	edge(UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.3), Vector2.new(0, 0), 90)
	edge(UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.3), Vector2.new(0, 1), -90)
	edge(UDim2.fromScale(0, 0), UDim2.fromScale(0.22, 1), Vector2.new(0, 0), 0)
	edge(UDim2.fromScale(1, 0), UDim2.fromScale(0.22, 1), Vector2.new(1, 0), 180)

	-- grade
	local grid = new("Frame", {Name = "Grid", Size = UDim2.new(1, -PHONE_STRIP, 1, 0), BackgroundTransparency = 1}, g)
	Phone.grid = grid
	for _, f in ipairs({1 / 3, 2 / 3}) do
		frame(grid, {Position = UDim2.fromScale(f, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 0.65})
		frame(grid, {Position = UDim2.fromScale(0, f), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.65})
	end

	-- interface
	local ui = new("Frame", {Name = "UI", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1}, g)
	Phone.ui = ui

	local function newStyle(id)
		local s = new("Frame", {Name = id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false}, ui)
		Phone.styles[id] = s
		local strip = frame(s, {AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, PHONE_STRIP, 1, 0), BackgroundColor3 = BLACK})
		Phone.strips[#Phone.strips + 1] = strip
		return s, strip
	end

	local function zoomPills(parent, labels)
		local h = new("Frame", {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, -PHONE_STRIP / 2, 1, -26),
			Size = UDim2.fromOffset(#labels * 34 + 14, 40), BackgroundTransparency = 1}, parent)
		local bg = frame(h, {Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BackgroundTransparency = 0.55})
		corner(bg, 20)
		local row = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1}, h)
		new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = CENTER,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, row)
		for i, l in ipairs(labels) do
			local mid = (i == 2)
			local p = new("TextLabel", {LayoutOrder = i, Size = UDim2.fromOffset(mid and 34 or 28, mid and 34 or 28),
				BackgroundColor3 = BLACK, BackgroundTransparency = mid and 0.35 or 1, Text = l, Font = Enum.Font.GothamBold,
				TextSize = mid and 13 or 11, TextColor3 = mid and PH_YEL or WHITE, BorderSizePixel = 0}, row)
			corner(p, 17)
			if mid then Phone.zoomLbls[#Phone.zoomLbls + 1] = p end
		end
	end

	local function lockLabel(parent)
		local l = new("TextLabel", {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, -PHONE_STRIP / 2, 1, -76),
			Size = UDim2.fromOffset(150, 20), BackgroundColor3 = BLACK, BackgroundTransparency = 0.45, Text = "BLOQUEIO DE AE/AF",
			Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = PH_YEL, BorderSizePixel = 0, Visible = false}, parent)
		corner(l, 6)
		Phone.lockLbls[#Phone.lockLbls + 1] = l
	end

	local function shutter(strip, video)
		ring(strip, 78, 4, WHITE, {Position = UDim2.fromScale(0.5, 0.5)})
		disc(strip, 62, {Position = UDim2.fromScale(0.5, 0.5)}, video and Color3.fromRGB(255, 59, 48) or WHITE)
	end

	-- interface do iPhone (foto / video)
	local function iosStyle(id, video)
		local s, strip = newStyle(id)

		if video then
			local q = new("TextLabel", {Position = UDim2.fromOffset(18, 18), Size = UDim2.fromOffset(70, 26), BackgroundColor3 = BLACK,
				BackgroundTransparency = 0.5, Text = "4K  30", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = WHITE,
				BorderSizePixel = 0}, s)
			corner(q, 13)
			-- pilula vermelha com o tempo de gravacao
			local pillRec = frame(s, {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, -PHONE_STRIP / 2, 0, 16),
				Size = UDim2.fromOffset(78, 28), BackgroundColor3 = Color3.fromRGB(255, 59, 48)})
			corner(pillRec, 8)
			Phone.recLbl = text(pillRec, "0:00", 14, WHITE, {Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold})
		else
			local fl = disc(s, 30, {Position = UDim2.fromOffset(34, 34)}, BLACK)
			fl.BackgroundTransparency = 0.5
			text(fl, "A", 13, WHITE, {Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold})
		end
		-- "live"
		local live = ring(s, 28, 2, WHITE, {Position = UDim2.new(1, -PHONE_STRIP - 34, 0, 34)})
		disc(live, 8, {Position = UDim2.fromScale(0.5, 0.5)}, WHITE)

		-- miniatura da ultima foto
		local th = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(44, 44),
			BackgroundColor3 = WHITE, BorderSizePixel = 0}, strip)
		corner(th, 8)
		new("UIGradient", {Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(110, 170, 235), Color3.fromRGB(70, 120, 60))}, th)
		new("UIStroke", {Color = WHITE, Thickness = 1.5, Transparency = 0.3}, th)

		-- modos
		local list = new("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 78), Size = UDim2.new(1, 0, 0, 110),
			BackgroundTransparency = 1}, strip)
		new("UIListLayout", {HorizontalAlignment = CENTER, SortOrder = Enum.SortOrder.LayoutOrder}, list)
		for i, m in ipairs({"CINEMÁTICO", "VÍDEO", "FOTO", "RETRATO", "PANO"}) do
			local sel = (video and m == "VÍDEO") or ((not video) and m == "FOTO")
			text(list, m, 11, sel and PH_YEL or WHITE, {LayoutOrder = i, Size = UDim2.new(1, 0, 0, 22), Font = Enum.Font.GothamBold})
		end

		shutter(strip, video)

		-- trocar camera
		local flip = disc(strip, 44, {Position = UDim2.new(0.5, 0, 1, -44)}, Color3.fromRGB(50, 50, 52))
		ring(flip, 18, 2, WHITE, {Position = UDim2.fromScale(0.5, 0.5)})

		zoomPills(s, {".5", "1x", "3"})
		lockLabel(s)
	end

	iosStyle("photo", false)
	iosStyle("video", true)

	-- app de camera manual (estilo "pro")
	do
		local s, strip = newStyle("pro")

		local top = new("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, -PHONE_STRIP / 2, 0, 14),
			Size = UDim2.fromOffset(380, 32), BackgroundTransparency = 1}, s)
		new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = CENTER,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder}, top)
		local function pill(w, str, order)
			local p = new("TextLabel", {LayoutOrder = order, Size = UDim2.fromOffset(w, 26), BackgroundColor3 = Color3.fromRGB(28, 40, 60),
				BackgroundTransparency = 0.25, Text = str, Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = WHITE,
				BorderSizePixel = 0}, top)
			corner(p, 13)
			return p
		end
		pill(30, "A", 1)
		pill(88, "1/6400 s", 2)
		pill(40, "+/-", 3)
		Phone.isoLbl = pill(72, "ISO 80", 4)

		local function ruler(xOff, str)
			local r = frame(s, {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, xOff, 1, -78), Size = UDim2.fromOffset(250, 30),
				BackgroundColor3 = BLACK, BackgroundTransparency = 0.45})
			corner(r, 6)
			text(r, str, 10, Color3.fromRGB(190, 190, 195), {Size = UDim2.fromScale(1, 1), Font = Enum.Font.Gotham})
			frame(r, {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = BLUE})
		end
		ruler(-PHONE_STRIP / 2 - 135, "16000     8000     4000     2000     1000")
		ruler(-PHONE_STRIP / 2 + 135, "0     64     80     100     125")

		local function btn(str, y, anchorY, on)
			local b = disc(strip, 38, {Position = UDim2.new(0.5, 0, anchorY, y)}, on and BLUE or Color3.fromRGB(40, 44, 52))
			text(b, str, 11, WHITE, {Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold})
		end
		btn("BW", 36, 0) btn("RAW", 84, 0) btn("HDR", 132, 0, true)
		btn("M", -132, 1, true) btn("WB", -84, 1) btn("MF", -36, 1)

		shutter(strip, false)
		zoomPills(s, {".5", "1x", "4x"})
		lockLabel(s)
	end

	-- quadrado de foco (estilo iPhone)
	local fb = new("Frame", {Name = "FocusBox", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(80, 80),
		BackgroundTransparency = 1, Visible = false}, g)
	Phone.focusBox = fb
	Phone.focusStroke = new("UIStroke", {Color = PH_YEL, Thickness = 1.5}, fb)
	Phone.focusTicks = {}
	for _, d in ipairs({
		{Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), UDim2.fromOffset(2, 7)},
		{Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), UDim2.fromOffset(2, 7)},
		{Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5), UDim2.fromOffset(7, 2)},
		{Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), UDim2.fromOffset(7, 2)},
	}) do
		Phone.focusTicks[#Phone.focusTicks + 1] = frame(fb, {AnchorPoint = d[1], Position = d[2], Size = d[3], BackgroundColor3 = PH_YEL})
	end
end

-- liga/desliga e atualiza tudo (interface + efeitos de imagem)
Phone.apply = function()
	local show = Phone.active and S.phoneFx
	if show then
		phoneBuild()
		if not Phone.wasOn then Phone.t0 = os.clock() end
	end
	Phone.wasOn = show and true or false

	if Phone.gui then
		Phone.gui.Enabled = show and true or false
		Phone.ui.Visible = S.phoneUI
		Phone.grid.Visible = S.phoneGrid
		for id, f in pairs(Phone.styles) do f.Visible = (id == S.phoneStyle) end
		for _, st in ipairs(Phone.strips) do st.BackgroundTransparency = S.phoneBars and 0 or 0.45 end
		local v = S.phoneVignette * 0.8
		for _, gr in ipairs(Phone.vig) do
			gr.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1 - v), NumberSequenceKeypoint.new(1, 1)})
		end
		Phone.vigFrame.Visible = S.phoneVignette > 0.01
	end

	if show then
		if not (Phone.cc and Phone.cc.Parent) then
			Phone.cc = Instance.new("ColorCorrectionEffect")
			Phone.cc.Name = "FCF_PhoneCC"
			Phone.cc.Parent = Lighting
		end
		if not (Phone.blur and Phone.blur.Parent) then
			Phone.blur = Instance.new("BlurEffect")
			Phone.blur.Name = "FCF_PhoneBlur"
			Phone.blur.Size = 0
			Phone.blur.Parent = Lighting
		end
	end
	if Phone.cc and Phone.cc.Parent then
		Phone.cc.Enabled = show and S.phoneColor
		Phone.cc.Saturation = 0.16
		Phone.cc.Contrast = 0.09
		Phone.cc.Brightness = 0.01
		Phone.cc.TintColor = Color3.fromRGB(255, 250, 244)
	end
	if Phone.blur and Phone.blur.Parent then
		Phone.blur.Size = S.phoneSoft * 3
		Phone.blur.Enabled = show and S.phoneSoft > 0.01
	end
end

-- tremida de mao: so mexe no que e mostrado (nao altera a posicao/rotacao real da freecam)
Phone.shake = function(cf, fov, dt, vel)
	if not (Phone.active and S.phoneFx) then return cf, fov end
	local t = os.clock() * S.shakeSpeed
	local n = math.noise
	local outFov = fov
	local out = cf

	if S.phoneShake and S.shakeAmount > 0.001 then
		local navN = math.max(Input.getNavSpeed(), 0.05)
		local mv = clamp(vel.Magnitude / navN, 0, 1) -- andando = tremida mais forte
		local k = S.shakeAmount * (1 + 0.9 * mv)
		-- deriva lenta + tremor medio + microtremor
		local yaw   = n(t * 0.55, 11.3, 0) * 0.9 + n(t * 3.1, 5.7, 0) * 0.25 + n(t * 9.0, 2.1, 0) * 0.07
		local pitch = n(t * 0.50, 33.1, 0) * 0.7 + n(t * 2.8, 8.4, 0) * 0.22 + n(t * 8.3, 4.2, 0) * 0.06
		local roll  = n(t * 0.40, 71.9, 0) * 0.5 + n(t * 2.2, 1.3, 0) * 0.12
		local deg = rad(1.2) * k
		local pos = Vector3.new(n(t * 0.7, 3.3, 0), n(t * 0.6, 9.7, 0) * 0.7, 0) * 0.06 * k
		out = cf * CFrame.new(pos) * CFrame.Angles(pitch * deg, yaw * deg, roll * deg * 0.6)
	end

	if S.phoneBreath then
		outFov = clamp(fov + n(t * 0.35, 90.5, 0) * 1.2 * math.max(S.shakeAmount, 0.3), 1, 120)
	end
	return out, outFov
end

-- chamada todo quadro: zoom, tempo de gravacao, quadrado de foco
Phone.update = function(dt)
	if not (Phone.gui and Phone.gui.Enabled) then return end
	local now = os.clock()

	local z = 70 / math.max(cameraFov, 1)
	local zs = (abs(z - math.floor(z + 0.5)) < 0.05) and string.format("%dx", math.floor(z + 0.5)) or string.format("%.1fx", z)
	for _, l in ipairs(Phone.zoomLbls) do l.Text = zs end

	if Phone.recLbl then
		local e = math.floor(now - Phone.t0)
		Phone.recLbl.Text = string.format("%d:%02d", math.floor(e / 60), e % 60)
	end
	if Phone.isoLbl then
		Phone.isoLbl.Text = string.format("ISO %d", math.max(50, math.floor(80 + (z - 1) * 25 + 0.5)))
	end

	if Focus.locked and not Phone.wasLocked then Phone.pulse = now end
	Phone.wasLocked = Focus.locked

	local fb = Phone.focusBox
	local visible = false
	if S.phoneFocus and S.phoneUI and (Focus.locked or Focus.aiming) then
		local sp
		if Focus.locked then
			local v = Camera:WorldToViewportPoint(focusTargetPos())
			if v.Z > 0 then sp = Vector2.new(v.X, v.Y) end
		else
			local vp = Camera.ViewportSize
			sp = Vector2.new(vp.X / 2, vp.Y / 2)
		end
		if sp then
			visible = true
			local k = Phone.pulse and (now - Phone.pulse) or 9
			local size = 76 + 46 * clamp(1 - k / 0.25, 0, 1)
			fb.Size = UDim2.fromOffset(size, size)
			fb.Position = UDim2.fromOffset(sp.X, sp.Y)
			local col = Focus.locked and PH_YEL or Color3.new(1, 1, 1)
			Phone.focusStroke.Color = col
			for _, tk in ipairs(Phone.focusTicks) do tk.BackgroundColor3 = col end
		end
	end
	fb.Visible = visible
	for _, l in ipairs(Phone.lockLbls) do l.Visible = Focus.locked and S.phoneFocus and S.phoneUI end
end

local function updateHUD()
	if not cross then return end
	local show = S.showCross and (Focus.aiming or (Focus.locked and S.showCrossLocked))
	if not show then cross.Visible = false return end

	local vp = Camera.ViewportSize
	local pos = Vector2.new(vp.X / 2, vp.Y / 2)
	local dist, name = nil, nil

	if Focus.locked then
		local wp = focusTargetPos()
		local v = Camera:WorldToViewportPoint(wp)
		if v.Z <= 0 then cross.Visible = false return end
		pos = Vector2.new(v.X, v.Y)
		dist = (wp - Camera.CFrame.Position).Magnitude
		name = Focus.name
	elseif Focus.aimRes then
		dist = Focus.aimRes.dist
		name = Focus.aimRes.name
	end

	cross.Visible = true
	cross.Position = UDim2.fromOffset(pos.X, pos.Y)

	local parts = {}
	if S.showDist and dist then
		parts[#parts + 1] = string.format("%.1f st (%.1f m)", dist, dist * CFG.StudToMeter)
	end
	if S.showInfo and name then parts[#parts + 1] = "[" .. name .. "]" end
	topLbl.Text = table.concat(parts, "  ")
	botLbl.Text = Focus.locked and "LOCKED" or "AIMING..."
	botLbl.TextColor3 = Focus.locked and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 160, 60)
end

local function updatePanelText()
	if not (panelOpen and statusLbl and uiRefs.hFocus) then return end

	local camPos = Camera.CFrame.Position
	if Focus.locked then
		local d = (focusTargetPos() - camPos).Magnitude
		statusLbl.Text = "Status: TRAVADO"
		statusLbl.TextColor3 = Color3.fromRGB(110, 230, 140)
		targetLbl.Text = string.format("Alvo: %s\nDistancia: %.1f studs (%.1f m)", Focus.name, d, d * CFG.StudToMeter)
		uiRefs.hFocus.Text = Focus.name
	elseif Focus.aiming then
		statusLbl.Text = "Status: MIRANDO... (solte O para travar)"
		statusLbl.TextColor3 = Color3.fromRGB(255, 160, 60)
		if Focus.aimRes then
			targetLbl.Text = string.format("Alvo: %s\nDistancia: %.1f studs (%.1f m)", Focus.aimRes.name,
				Focus.aimRes.dist, Focus.aimRes.dist * CFG.StudToMeter)
			uiRefs.hFocus.Text = "Mirando: " .. Focus.aimRes.name
		else
			targetLbl.Text = "Alvo: nada na mira"
			uiRefs.hFocus.Text = "Mirando..."
		end
	else
		statusLbl.Text = "Status: LIVRE"
		statusLbl.TextColor3 = Color3.fromRGB(128, 122, 148)
		targetLbl.Text = "Alvo: -"
		uiRefs.hFocus.Text = "Livre"
	end

	uiRefs.hFollow.Text = S.follow and (Focus.locked and "Seguindo" or "Ligado (sem alvo)") or "Desligado"
	uiRefs.hTilt.Text = S.autoTilt and ("Ligada (" .. S.autoTiltMode .. ")") or "Desligada"

	if uiRefs.followLbl then
		if Focus.locked then
			uiRefs.followLbl.Text = S.follow and ("Seguindo: " .. Focus.name) or "Alvo travado (seguir desligado)"
			uiRefs.distLbl.Text = string.format("%.1f studs", Follow.dist)
		else
			uiRefs.followLbl.Text = "Sem alvo (segure O para mirar)"
			uiRefs.distLbl.Text = "-"
		end
	end

	if uiRefs.players then uiRefs.players.Text = #Players:GetPlayers() .. "/" .. Players.MaxPlayers end
	uiRefs.fps.Text = string.format("%d FPS", math.floor(fpsS + 0.5))
	local okp, ping = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
	uiRefs.ping.Text = okp and string.format("%dms", math.floor(ping + 0.5)) or "-- ms"
end

------------------------------------------------------------------------
-- ESTADO DO JOGADOR
------------------------------------------------------------------------
do
	local mouseBehavior
	local mouseIconEnabled
	local cameraType
	local cameraFocus
	local cameraCFrame
	local cameraFieldOfView
	local screenGuis = {}
	local coreGuis = {Backpack = true, Chat = true, Health = true, PlayerList = true}
	local setCores = {BadgesNotificationsActive = true, PointsNotificationsActive = true}

	function PlayerState.Push()
		for name in pairs(coreGuis) do
			pcall(function()
				coreGuis[name] = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType[name])
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType[name], false)
			end)
		end
		for name in pairs(setCores) do
			pcall(function()
				setCores[name] = StarterGui:GetCore(name)
				StarterGui:SetCore(name, false)
			end)
		end
		local playergui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if playergui then
			for _, g in pairs(playergui:GetChildren()) do
				if g:IsA("ScreenGui") and g.Enabled and g ~= focusGui then
					screenGuis[#screenGuis + 1] = g
					g.Enabled = false
				end
			end
			playerGuiConnection = playergui.ChildAdded:Connect(function(child)
				if child:IsA("ScreenGui") and child.Enabled and child ~= focusGui then
					screenGuis[#screenGuis + 1] = child
					child.Enabled = screenGuisEnabled
				end
			end)
		end

		cameraFieldOfView = Camera.FieldOfView
		Camera.FieldOfView = 70

		cameraType = Camera.CameraType
		Camera.CameraType = Enum.CameraType.Custom

		cameraCFrame = Camera.CFrame
		cameraFocus = Camera.Focus

		mouseIconEnabled = UserInputService.MouseIconEnabled
		UserInputService.MouseIconEnabled = false

		mouseBehavior = UserInputService.MouseBehavior
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end

	function PlayerState.Pop()
		for name, isEnabled in pairs(coreGuis) do
			pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType[name], isEnabled) end)
		end
		for name, isEnabled in pairs(setCores) do
			pcall(function() StarterGui:SetCore(name, isEnabled) end)
		end
		for _, g in pairs(screenGuis) do
			if g.Parent and g ~= focusGui then
				g.Enabled = true
			end
		end
		if playerGuiConnection then
			playerGuiConnection:Disconnect()
			playerGuiConnection = nil
		end
		screenGuis = {}

		Camera.FieldOfView = cameraFieldOfView
		Camera.CameraType = cameraType
		Camera.CFrame = cameraCFrame
		Camera.Focus = cameraFocus

		UserInputService.MouseIconEnabled = mouseIconEnabled
		UserInputService.MouseBehavior = mouseBehavior
	end

	function PlayerState.getScreenGuis()
		return screenGuis
	end
end

local function removePlayerFromList(player)
	for i, p in ipairs(playerList) do
		if p == player then
			table.remove(playerList, i)

			if currentTargetIndex == i and playerLockEnabled then
				playerLockEnabled = false
				currentTargetIndex = 1
			end

			if currentTargetIndex > i then
				currentTargetIndex = currentTargetIndex - 1
			end

			if currentTargetIndex > #playerList or currentTargetIndex < 1 then
				currentTargetIndex = 1
			end
			break
		end
	end
end

local function initializePlayerList()
	playerList = Players:GetPlayers()

	for i, p in ipairs(playerList) do
		if p == LocalPlayer then
			currentTargetIndex = i
			break
		end
	end

	playerAddedConnection = Players.PlayerAdded:Connect(function(player)
		table.insert(playerList, player)
	end)
	playerRemovingConnection = Players.PlayerRemoving:Connect(removePlayerFromList)
end

------------------------------------------------------------------------
-- LOOP DA FREECAM
------------------------------------------------------------------------
local uiT = 0

local function StepFreecam(dt)
	fpsS = fpsS + ((1 / math.max(dt, 1e-4)) - fpsS) * 0.05
	Input.SpringControl(dt)

	if FreecamDepthOfField and FreecamDepthOfField.Parent then
		Input.DoF(dt)
	end

	local vel = velSpring:Update(dt, Input.Vel(dt))
	local pan = panSpring:Update(dt, Input.Pan(dt))
	local fov = fovSpring:Update(dt, Input.Fov(dt))
	local roll = rollSpring:Update(dt, Input.Roll(dt))

	local zoomFactor = sqrt(tan(rad(70/2))/tan(rad(cameraFov/2)))

	cameraFov = clamp(cameraFov + fov*FOV_GAIN*(dt/zoomFactor), 1, 120)

	local panVector = pan*PAN_GAIN*(dt/zoomFactor)
	local rollDelta = roll*ROLL_GAIN*(dt/zoomFactor)
	cameraRot = cameraRot + Vector3.new(panVector.X, panVector.Y, rollDelta)
	cameraRot = Vector3.new(cameraRot.X%(2*pi), cameraRot.Y%(2*pi), cameraRot.Z%(2*pi))
	if Focus.locked then
		Focus.roll = Focus.roll + rollDelta -- a inclinacao (Z/C) continua funcionando com o foco travado
	end

	followApply(dt, vel)

	local cameraCFrame = CFrame.new(cameraPos)*CFrame.fromOrientation(cameraRot.X, cameraRot.Y, cameraRot.Z)*CFrame.new(vel*NAV_GAIN*dt)

	if playerLockEnabled and rootPart then
		local zoomDelta = vel.Z * NAV_GAIN.Z * dt
		local heightDelta = vel.Y * NAV_GAIN.Y * dt
		playerLockZoom = clamp(playerLockZoom + zoomDelta, PLAYER_LOCK_MIN_ZOOM, PLAYER_LOCK_MAX_ZOOM)
		playerLockHeight = clamp(playerLockHeight + heightDelta, -PLAYER_LOCK_HEIGHT_RANGE, PLAYER_LOCK_HEIGHT_RANGE)
		local targetCFrame = CFrame.new(rootPart.Position + Vector3.new(0, playerLockHeight, 0))
		local rotationCFrame = CFrame.fromOrientation(cameraRot.X, cameraRot.Y, cameraRot.Z)
		cameraCFrame = targetCFrame * rotationCFrame * CFrame.new(0, 0, playerLockZoom)
	end

	-- foco: mira (aiming) e trava (locked)
	if Focus.aiming and not Focus.locked then
		Focus.aimRes = pickTarget(cameraCFrame.Position, cameraCFrame.LookVector)
	elseif not Focus.aiming then
		Focus.aimRes = nil
	end
	cameraCFrame = focusApply(cameraCFrame, dt)

	-- inclinacao automatica (opcional): inclina a camera conforme ela se move
	-- (so soma ao CFrame final; nao mexe na inclinacao manual Z/C nem no estado da freecam)
	do
		local target = 0
		if S.autoTilt then
			local navN = math.max(Input.getNavSpeed(), 0.05)
			local latN = clamp(vel.X / navN, -1, 1)          -- + = andando para a direita
			local moveN = clamp(vel.Magnitude / navN, 0, 1)  -- 0 a 1: quanto a camera esta se movendo
			local yawN = 0
			if dt > 0 and not Focus.locked then
				yawN = clamp((panVector.Y / dt) / 1.5, -1, 1) -- + = girando para a esquerda
			end
			local maxA = rad(S.autoTiltAngle)
			if S.autoTiltMode == "left" then
				target = maxA * math.max(moveN, abs(yawN))
			elseif S.autoTiltMode == "right" then
				target = -maxA * math.max(moveN, abs(yawN))
			else
				local k = clamp(-latN + 0.8 * yawN, -1, 1)
				if S.autoTiltInvert then k = -k end
				target = maxA * k
			end
		end
		-- suavidade: filtra o alvo; velocidade: frequencia da mola
		local tau = S.autoTiltSmooth
		if tau > 0.01 and dt > 0 then
			autoTiltFiltered = autoTiltFiltered + (target - autoTiltFiltered) * (1 - exp(-dt / tau))
		else
			autoTiltFiltered = target
		end
		autoTiltSpring:SetFreq(S.autoTiltSpeed)
		local autoRoll = autoTiltSpring:Update(dt, autoTiltFiltered)
		if abs(autoRoll) > 1e-4 then
			cameraCFrame = cameraCFrame * CFrame.Angles(0, 0, autoRoll)
		end
	end

	if infoVisible and infoLabel then
		local lines = {}
		if dt > 0 then
			local velocity = (cameraCFrame.Position - cameraPos) / dt
			lines[#lines + 1] = string.format("Velocity: (%.1f, %.1f, %.1f)", velocity.X, velocity.Y, velocity.Z)
		end
		lines[#lines + 1] = string.format("FOV: %.1f", cameraFov)
		lines[#lines + 1] = string.format("Tilt: %.1f deg", math.deg(cameraRot.Z))
		lines[#lines + 1] = S.autoTilt and string.format("Auto Tilt: %s, max %.0f deg", S.autoTiltMode, S.autoTiltAngle) or "Auto Tilt: Off"
		lines[#lines + 1] = string.format("Stiffness (Vel/Pan/FOV/Roll): %.1f / %.1f / %.1f / %.1f", VEL_STIFFNESS, PAN_STIFFNESS, FOV_STIFFNESS, ROLL_STIFFNESS)
		lines[#lines + 1] = string.format("Speeds (Move/Zoom/Tilt): %.1f / %.1f / %.1f", Input.getNavSpeed(), Input.getFovSpeed(), Input.getRollSpeed())
		if FreecamDepthOfField and FreecamDepthOfField.Parent and FreecamDepthOfField.Enabled then
			lines[#lines + 1] = string.format("DoF: On (near %.1f, far %.1f, dist %.1f, radius %.1f)",
				FreecamDepthOfField.NearIntensity, FreecamDepthOfField.FarIntensity,
				FreecamDepthOfField.FocusDistance, FreecamDepthOfField.InFocusRadius)
		else
			lines[#lines + 1] = "DoF: Off"
		end
		if playerLockEnabled and #playerList > 0 then
			lines[#lines + 1] = string.format("Player Lock: %s", playerList[currentTargetIndex].Name)
		else
			lines[#lines + 1] = "Player Lock: Off"
		end
		lines[#lines + 1] = Focus.locked and ("Foco: " .. Focus.name) or "Foco: Off"
		infoLabel.Text = table.concat(lines, "\n")
	end

	cameraPos = cameraCFrame.Position

	-- efeito de celular: tremida so no que e mostrado (nao altera cameraPos/cameraRot)
	local shownCF, shownFov = Phone.shake(cameraCFrame, cameraFov, dt, vel)
	Camera.CFrame = shownCF
	Camera.Focus = shownCF
	Camera.FieldOfView = shownFov

	-- cursor: livre quando o painel esta aberto (gira a camera so com o botao direito)
	if panelOpen then
		UserInputService.MouseIconEnabled = not rmbDown
		UserInputService.MouseBehavior = rmbDown and Enum.MouseBehavior.LockCurrentPosition or Enum.MouseBehavior.Default
	end

	if panelOpen then
		uiT = uiT - dt
		if uiT <= 0 then
			uiT = 0.2
			if Focus.locked and not Follow.wantDist then
				S.followDist = clamp(Follow.dist, 2, 300) -- o controle de distancia mostra a distancia atual
			end
			refreshAllUI()
		end
	end

	Phone.update(dt)
	updateHUD()
	updatePanelText()
end

------------------------------------------------------------------------
-- LIGAR / DESLIGAR
------------------------------------------------------------------------
------------------------------------------------------------------------
-- TELA DE CARREGAMENTO (imagem com fade-in + audio, iniciados no mesmo instante)
------------------------------------------------------------------------
local ready = not CFG.ShowLoading
local loadingGui, loadingSnd = nil, nil
local loadingBusy = false

runLoading = function(isReplay)
	if loadingBusy then return end
	if not CFG.ShowLoading and not isReplay then
		ready = true
		return
	end
	loadingBusy = true

	local ok, err = pcall(function()
		local g = new("ScreenGui", {Name = "FreecamLoading", ResetOnSpawn = false, IgnoreGuiInset = true,
			DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
		parentGui(g)
		loadingGui = g

		-- imagem centralizada (nao ocupa a tela toda)
		local size = CFG.LoadingImageSize
		local holder = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(size, size + 46), BackgroundTransparency = 1}, g)
		local img = new("ImageLabel", {Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Image = CFG.LoadingImage,
			ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit}, holder)
		local barBack = new("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, size + 12),
			Size = UDim2.fromOffset(math.floor(size * 0.7), 4), BackgroundColor3 = Color3.fromRGB(45, 38, 62),
			BackgroundTransparency = 1, BorderSizePixel = 0}, holder)
		new("UICorner", {CornerRadius = UDim.new(1, 0)}, barBack)
		local barFill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = CFG.Accent, BackgroundTransparency = 1,
			BorderSizePixel = 0}, barBack)
		new("UICorner", {CornerRadius = UDim.new(1, 0)}, barFill)
		local txt = new("TextLabel", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, size + 22),
			Size = UDim2.fromOffset(size, 18), BackgroundTransparency = 1, Text = "Carregando...", Font = Enum.Font.GothamMedium,
			TextSize = 12, TextColor3 = Color3.fromRGB(190, 180, 215), TextTransparency = 1}, holder)

		local snd = new("Sound", {Name = "FreecamLoadingSound", SoundId = CFG.LoadingSound, Volume = S.loadingVolume,
			Looped = false}, SoundService)
		loadingSnd = snd

		-- pre-carrega imagem e som (com limite de tempo) para comecar os dois juntos
		local loaded = false
		task.spawn(function()
			pcall(function() ContentProvider:PreloadAsync({img, snd}) end)
			loaded = true
		end)
		local t0 = os.clock()
		while not loaded and os.clock() - t0 < 5 do task.wait() end
		local t1 = os.clock()
		while S.loadingSound and not snd.IsLoaded and os.clock() - t1 < 2 do task.wait() end

		local hasSound = S.loadingSound and snd.IsLoaded
		local length = (hasSound and snd.TimeLength > 0) and snd.TimeLength or 4
		local duration = clamp(length, CFG.LoadingMinTime, CFG.LoadingMaxTime)

		-- INICIO SINCRONIZADO: o som toca e o fade-in comeca no mesmo instante
		local fadeIn = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		if hasSound then snd:Play() end
		TweenService:Create(img, fadeIn, {ImageTransparency = 0}):Play()
		TweenService:Create(txt, fadeIn, {TextTransparency = 0}):Play()
		TweenService:Create(barBack, fadeIn, {BackgroundTransparency = 0}):Play()
		TweenService:Create(barFill, fadeIn, {BackgroundTransparency = 0}):Play()
		TweenService:Create(barFill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {Size = UDim2.fromScale(1, 1)}):Play()

		task.wait(duration)

		-- fade-out da imagem e do som
		local fadeOut = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(img, fadeOut, {ImageTransparency = 1}):Play()
		TweenService:Create(txt, fadeOut, {TextTransparency = 1}):Play()
		TweenService:Create(barBack, fadeOut, {BackgroundTransparency = 1}):Play()
		TweenService:Create(barFill, fadeOut, {BackgroundTransparency = 1}):Play()
		TweenService:Create(snd, fadeOut, {Volume = 0}):Play()
		task.wait(0.65)
	end)

	if loadingSnd then pcall(function() loadingSnd:Stop() loadingSnd:Destroy() end) loadingSnd = nil end
	if loadingGui then pcall(function() loadingGui:Destroy() end) loadingGui = nil end
	ready = true
	loadingBusy = false
end

local enabled = false

local function StartFreecam()
	initializePlayerList()
	scanSeats()
	buildGui()

	local cameraCFrame = Camera.CFrame
	cameraRot = Vector3.new(cameraCFrame:ToEulerAnglesYXZ())
	cameraPos = cameraCFrame.Position
	cameraFov = Camera.FieldOfView

	velSpring:Reset(Vector3.new())
	panSpring:Reset(Vector2.new())
	fovSpring:Reset(0)
	rollSpring:Reset(0)
	autoTiltSpring:Reset(0)
	autoTiltFiltered = 0
	followReset()

	Focus.aiming, Focus.aimRes = false, nil
	Focus.unlock()

	PlayerState.Push()

	if not FreecamDepthOfField or not FreecamDepthOfField.Parent then
		FreecamDepthOfField = Instance.new("DepthOfFieldEffect")
		FreecamDepthOfField.Enabled = false
		FreecamDepthOfField.Name = "FreecamDepthOfField"
		FreecamDepthOfField.Parent = Camera
	end

	focusGui.Enabled = true
	setPanel(CFG.PanelOpenOnStart)
	Phone.active = true
	Phone.apply()
	for _, f in ipairs(uiRefreshers) do f() end

	RunService:BindToRenderStep("FCF_Step", Enum.RenderPriority.Camera.Value + 1, StepFreecam)
	Input.StartCapture()
end

local function StopFreecam()
	if playerAddedConnection then playerAddedConnection:Disconnect() playerAddedConnection = nil end
	if playerRemovingConnection then playerRemovingConnection:Disconnect() playerRemovingConnection = nil end
	playerLockEnabled = false
	currentTargetIndex = 1
	playerList = {}

	if FreecamDepthOfField and FreecamDepthOfField.Parent then
		if FreecamDepthOfField.Enabled then
			for _, effect in ipairs(postEffects) do
				if effect.Parent then effect.Enabled = true end
			end
			if cameraConnection then cameraConnection:Disconnect() cameraConnection = nil end
			if lightingConnection then lightingConnection:Disconnect() lightingConnection = nil end
			postEffects = {}
		end
		FreecamDepthOfField.Enabled = false
	end

	Focus.aiming, Focus.aimRes = false, nil
	Focus.unlock()
	setPanel(false)
	Phone.active = false
	Phone.apply()
	if cross then cross.Visible = false end
	if focusGui then focusGui.Enabled = false end
	screenGuisEnabled = false
	leaderboardEnabled = false

	Input.StopCapture()
	RunService:UnbindFromRenderStep("FCF_Step")
	PlayerState.Pop()
end

local function ToggleFreecam()
	if not ready then return end -- aguarda a tela de carregamento terminar
	if enabled then
		StopFreecam()
	else
		StartFreecam()
	end
	enabled = not enabled
end

local function CheckMacro(macro)
	for i = 1, #macro - 1 do
		if not UserInputService:IsKeyDown(macro[i]) then
			return
		end
	end
	ToggleFreecam()
end

local function HandleActivationInput(action, state, input)
	if state == Enum.UserInputState.Begin then
		if input.KeyCode == FREECAM_MACRO_KB[#FREECAM_MACRO_KB] then
			CheckMacro(FREECAM_MACRO_KB)
		end
	end
	return Enum.ContextActionResult.Pass
end

ContextActionService:BindActionAtPriority("FCF_Toggle", HandleActivationInput, false, TOGGLE_INPUT_PRIORITY, FREECAM_MACRO_KB[#FREECAM_MACRO_KB])

-- botao direito: com o painel aberto, gira a camera enquanto estiver pressionado
table.insert(conns, UserInputService.InputBegan:Connect(function(input)
	if enabled and panelOpen and input.UserInputType == Enum.UserInputType.MouseButton2 and not overPanel() then
		rmbDown = true
	end
end))
table.insert(conns, UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		rmbDown = false
	end
end))

------------------------------------------------------------------------
-- LIMPEZA (reexecutar o script nao duplica nada)
------------------------------------------------------------------------
ENV.__FCF_CLEANUP = function()
	if enabled then
		pcall(StopFreecam)
		enabled = false
	end
	pcall(function() ContextActionService:UnbindAction("FCF_Toggle") end)
	for _, c in ipairs(conns) do c:Disconnect() end
	for _, c in ipairs(guiConns) do c:Disconnect() end
	if focusGui then focusGui:Destroy() end
	if FreecamDepthOfField then FreecamDepthOfField:Destroy() end
	if Phone.gui then pcall(function() Phone.gui:Destroy() end) end
	if Phone.cc then pcall(function() Phone.cc:Destroy() end) end
	if Phone.blur then pcall(function() Phone.blur:Destroy() end) end
	if loadingSnd then pcall(function() loadingSnd:Destroy() end) end
	if loadingGui then pcall(function() loadingGui:Destroy() end) end
	ENV.__FCF_CLEANUP = nil
end

-- inicia a tela de carregamento (imagem + audio sincronizados)
task.spawn(runLoading)

return {}

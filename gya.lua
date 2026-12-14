if not game:IsLoaded() then
	game.Loaded:Wait()
end

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil

local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env.__M1NT_GYA_CLEANUP) == "function" then
	pcall(env.__M1NT_GYA_CLEANUP)
end

local player = Players.LocalPlayer
local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 15)

local RENDER_STEP_NAME = "M1NT_GyaCamLock"
local CONNS = {}

local function bindConn(signal, fn)
	local c = signal:Connect(fn)
	table.insert(CONNS, c)
	return c
end

local function getCamera()
	return workspace.CurrentCamera
end

local oldGui = playerGui:FindFirstChild("StandaloneGyaHunterUI")
if oldGui then oldGui:Destroy() end

-- =========================================================================
-- TỌA ĐỘ CHUẨN ĐÃ ĐO THỰC TẾ
-- =========================================================================
local SPOTS = {
	BEN_1 = {
		Pos = Vector3.new(-400.95, 64.75, 186.64),
		Look = Vector3.new(-1.00, 0.00, -0.01).Unit,
		CamLook = Vector3.new(-1.00, 0.00, -0.01).Unit,
	},
	BEN_2 = {
		Pos = Vector3.new(-400.80, 64.75, 357.33),
		Look = Vector3.new(-1.00, 0.00, -0.01).Unit,
		CamLook = Vector3.new(-1.00, 0.00, -0.01).Unit,
	},
	CENTER_HEAD = {
		Pos = Vector3.new(-400.88, 64.75, 272.00),
		Look = Vector3.new(-1.00, 0.00, 0.00),
		CamLook = Vector3.new(-1.00, 0.00, 0.00),
	},
}

local KEY_MAP = {
	["0"] = Enum.KeyCode.Zero,
	["1"] = Enum.KeyCode.One,
	["2"] = Enum.KeyCode.Two,
	["3"] = Enum.KeyCode.Three,
	["4"] = Enum.KeyCode.Four,
	["5"] = Enum.KeyCode.Five,
	["6"] = Enum.KeyCode.Six,
	["7"] = Enum.KeyCode.Seven,
	["8"] = Enum.KeyCode.Eight,
	["9"] = Enum.KeyCode.Nine,
	["F"] = Enum.KeyCode.F,
	["E"] = Enum.KeyCode.E,
	["R"] = Enum.KeyCode.R,
	["C"] = Enum.KeyCode.C,
	["V"] = Enum.KeyCode.V,
	["X"] = Enum.KeyCode.X,
	["Z"] = Enum.KeyCode.Z,
	["M"] = Enum.KeyCode.M,
	["N"] = Enum.KeyCode.N,
	["B"] = Enum.KeyCode.B,
	["G"] = Enum.KeyCode.G,
	["T"] = Enum.KeyCode.T,
}

local function resolveKeyCode(keyStr, fallback)
	local clean = string.upper(tostring(keyStr or "")):gsub("%s+", "")
	return KEY_MAP[clean] or fallback
end

local S = {
	-- Bật sẵn toàn bộ tự động + Fix Lag đồ họa nhựa
	autoGyaEnabled = true,
	autoHopEnabled = true,
	autoSelectCCG = true,
	autoEquipEnabled = true,
	autoArataEnabled = true,
	holdFEnabled = true,
	fixLagEnabled = true,
	lockCamToTarget = true,

	-- Phím PC chuẩn Ro-Ghoul: 1 = Vũ khí, 0 = Arata, F = Giữ lì
	weaponKeyStr = "1",
	arataKeyStr = "0",
	holdKeyStr = "F",

	-- Ưu tiên Hop: 1 = Ping ổn (<=180ms) + Ít người | 2 = Ping thấp trước | 3 = Ít người trước
	hopPriority = 1,
	goodPingThreshold = 180,
	revisitMinutes = 12,
	historyFileName = "GyaVisitedServers_" .. tostring(game.PlaceId) .. ".json",

	-- Đánh Đầu Boss & Tốc độ bay chuẩn 250
	stayAtSpotForHead = true,
	lastUsedSpotPos = nil,
	flySpeed = 250,

	-- Trạng thái giữ lì F + Hồi F sau stun
	isHoldingF = false,
	isRepressingF = false,
	activeHeldKeyCode = nil,
	holdSessionId = 0,
	fPressTime = 0,
	arrivedAtSpotAt = nil,
	currentSpotTag = nil,
	firstCastRetryCount = 0,
	idleAnimIds = {},
	knownFAnimId = nil,
	activeFAnimId = nil,
	candidateTimers = {},
	fAnimSeenThisHold = false,
	fAnimLostAt = nil,
	stunSince = nil,
	wasStunned = false,
	stunRecoverAt = 0,
	prevWeaponEquipped = false,

	-- Rút vũ khí (1) & Bật Arata (0)
	weaponDoneThisLife = false,
	arataDoneThisLife = false,
	weaponReadyAt = 0,
	arataReadyAt = 0,
	lastEquipTry = 0,
	lastArataTry = 0,
	equipAttempts = 0,
	arataAttempts = 0,
	arataBaselineTaken = false,
	preArataVisibleParts = 0,
	preArataCharChildren = {},

	-- Dữ liệu khóa camera & đầu Gya trên RenderStepped
	camLock = {
		active = false,
		desiredPos = nil,
		camLookDir = nil,
		headPart = nil,
		lockRootYaw = false,
	},

	-- Cache quét workspace (chống lag 60Hz)
	cachedNpcSpawns = nil,
	cachedGyaSpawn = nil,
	lastSpawnScanAt = 0,
	cachedMainGya = nil,
	lastMainGyaScanAt = 0,

	-- Fix lag đồ họa nhựa
	fixLagHooked = false,
	fixLagRunning = false,

	-- Tự chọn phe CCG
	isInvokingTeam = false,
	lastTeamTry = 0,
	teamTryCount = 0,

	-- Hop Server + Watchdog
	inGameSince = nil,
	noGyaWaitSeconds = 2.5,
	postKillDelay = 2.2,
	gyaWasAlive = false,
	gyaDiedAt = 0,
	isHopping = false,
	hopWatchdogToken = 0,
	isFetchingServers = false,
	prefetchedAt = 0,
	nextHopRetryAt = 0,
	visitedMap = {},
	serverQueue = {},

	-- Noclip an toàn (khôi phục đúng CanCollide gốc)
	noclipActive = false,
	noclipSavedCollide = {},

	-- Cache UI text tránh redraw thừa
	lastRadarText = "",
	lastRadarBg = nil,
	lastStatusText = "",
	lastRadarUpdateAt = 0,
	unloaded = false,
}

-- =========================================================================
-- GIAO DIỆN XANH - TRẮNG (THU GỌN THÀNH NÚT TRÒN NỔI)
-- =========================================================================
local UI = {}

UI.gui = Instance.new("ScreenGui")
UI.gui.Name = "StandaloneGyaHunterUI"
UI.gui.ResetOnSpawn = false
UI.gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
UI.gui.IgnoreGuiInset = true
UI.gui.DisplayOrder = 80
UI.gui.Parent = playerGui

UI.miniBtn = Instance.new("TextButton")
UI.miniBtn.Name = "MiniGyaIcon"
UI.miniBtn.Size = UDim2.new(0, 44, 0, 44)
UI.miniBtn.Position = UDim2.new(0, 14, 0.36, 0)
UI.miniBtn.BackgroundColor3 = Color3.fromRGB(30, 110, 230)
UI.miniBtn.Text = "GYA"
UI.miniBtn.TextColor3 = Color3.new(1, 1, 1)
UI.miniBtn.Font = Enum.Font.GothamBold
UI.miniBtn.TextSize = 13
UI.miniBtn.Visible = false
UI.miniBtn.Active = true
UI.miniBtn.Parent = UI.gui
Instance.new("UICorner", UI.miniBtn).CornerRadius = UDim.new(1, 0)

local miniStroke = Instance.new("UIStroke")
miniStroke.Color = Color3.fromRGB(245, 248, 255)
miniStroke.Thickness = 2
miniStroke.Parent = UI.miniBtn

UI.panel = Instance.new("Frame")
UI.panel.Name = "GyaHunterPanel"
UI.panel.Size = UDim2.new(0, 314, 0, 323)
UI.panel.Position = UDim2.new(0, 14, 0.16, 0)
UI.panel.BackgroundColor3 = Color3.fromRGB(245, 248, 255)
UI.panel.BorderSizePixel = 0
UI.panel.Active = true
UI.panel.Parent = UI.gui
Instance.new("UICorner", UI.panel).CornerRadius = UDim.new(0, 10)

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(30, 110, 230)
panelStroke.Thickness = 1.5
panelStroke.Parent = UI.panel

UI.header = Instance.new("Frame")
UI.header.Size = UDim2.new(1, 0, 0, 30)
UI.header.BackgroundColor3 = Color3.fromRGB(30, 110, 230)
UI.header.BorderSizePixel = 0
UI.header.Active = true
UI.header.Parent = UI.panel
Instance.new("UICorner", UI.header).CornerRadius = UDim.new(0, 10)

local headerCover = Instance.new("Frame")
headerCover.Size = UDim2.new(1, 0, 0, 10)
headerCover.Position = UDim2.new(0, 0, 1, -10)
headerCover.BackgroundColor3 = Color3.fromRGB(30, 110, 230)
headerCover.BorderSizePixel = 0
headerCover.Parent = UI.header

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -44, 1, 0)
titleLbl.Position = UDim2.new(0, 10, 0, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "AUTO GYA v2 (ARATA + HEAD LOCK)"
titleLbl.TextColor3 = Color3.new(1, 1, 1)
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 11
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = UI.header

UI.minBtn = Instance.new("TextButton")
UI.minBtn.Size = UDim2.new(0, 24, 0, 20)
UI.minBtn.Position = UDim2.new(1, -30, 0, 5)
UI.minBtn.BackgroundColor3 = Color3.fromRGB(225, 235, 252)
UI.minBtn.Text = "—"
UI.minBtn.TextColor3 = Color3.fromRGB(25, 65, 150)
UI.minBtn.Font = Enum.Font.GothamBold
UI.minBtn.TextSize = 11
UI.minBtn.Parent = UI.header
Instance.new("UICorner", UI.minBtn).CornerRadius = UDim.new(0, 5)

UI.gyaRadarLbl = Instance.new("TextLabel")
UI.gyaRadarLbl.Size = UDim2.new(1, -16, 0, 22)
UI.gyaRadarLbl.Position = UDim2.new(0, 8, 0, 35)
UI.gyaRadarLbl.BackgroundColor3 = Color3.fromRGB(225, 235, 252)
UI.gyaRadarLbl.Text = "Radar Gya: Đang chờ vào map..."
UI.gyaRadarLbl.TextColor3 = Color3.fromRGB(25, 65, 150)
UI.gyaRadarLbl.Font = Enum.Font.GothamBold
UI.gyaRadarLbl.TextSize = 10
UI.gyaRadarLbl.Parent = UI.panel
Instance.new("UICorner", UI.gyaRadarLbl).CornerRadius = UDim.new(0, 6)

UI.statusLbl = Instance.new("TextLabel")
UI.statusLbl.Size = UDim2.new(1, -16, 0, 32)
UI.statusLbl.Position = UDim2.new(0, 8, 0, 61)
UI.statusLbl.BackgroundColor3 = Color3.fromRGB(235, 241, 252)
UI.statusLbl.Text = "Đang bật Fix Lag nhựa & kiểm tra phe CCG..."
UI.statusLbl.TextColor3 = Color3.fromRGB(25, 45, 95)
UI.statusLbl.Font = Enum.Font.GothamBold
UI.statusLbl.TextSize = 10
UI.statusLbl.TextWrapped = true
UI.statusLbl.Parent = UI.panel
Instance.new("UICorner", UI.statusLbl).CornerRadius = UDim.new(0, 6)

local function makeBtn(x, y, w, h, text, bgColor)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, w, 0, h)
	b.Position = UDim2.new(0, x, 0, y)
	b.BackgroundColor3 = bgColor
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 10
	b.Parent = UI.panel
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end

local function makeBox(x, y, w, h, defaultText)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0, w, 0, h)
	box.Position = UDim2.new(0, x, 0, y)
	box.BackgroundColor3 = Color3.new(1, 1, 1)
	box.Text = defaultText
	box.TextColor3 = Color3.fromRGB(20, 40, 80)
	box.Font = Enum.Font.GothamBold
	box.TextSize = 11
	box.ClearTextOnFocus = false
	box.Parent = UI.panel
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(180, 200, 235)
	s.Parent = box
	return box
end

local function makeMiniLabel(x, y, w, h, text)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(0, w, 0, h)
	l.Position = UDim2.new(0, x, 0, y)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = Color3.fromRGB(25, 35, 55)
	l.Font = Enum.Font.GothamMedium
	l.TextSize = 11
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = UI.panel
	return l
end

-- Hàng 1: Săn Gya | Auto Hop | Auto CCG
UI.huntBtn    = makeBtn(8,   99, 96, 26, "Săn Gya: ON",  Color3.fromRGB(20, 150, 110))
UI.autoHopBtn = makeBtn(109, 99, 96, 26, "Auto Hop: ON", Color3.fromRGB(210, 75, 55))
UI.ccgBtn     = makeBtn(210, 99, 96, 26, "Auto CCG: ON", Color3.fromRGB(30, 110, 230))

-- Hàng 2: Rút VK | Auto Arata | Giữ lì F
UI.equipToggleBtn = makeBtn(8,   131, 96, 26, "Rút VK: ON",   Color3.fromRGB(20, 150, 110))
UI.arataToggleBtn = makeBtn(109, 131, 96, 26, "Arata: ON",    Color3.fromRGB(20, 150, 110))
UI.holdFBtn       = makeBtn(210, 131, 96, 26, "Giữ lì F: ON", Color3.fromRGB(20, 150, 110))

-- Hàng 3: Phím PC (VK: 1 | Arata: 0 | Giữ lì: F)
makeMiniLabel(8, 163, 48, 24, "Phím VK:")
UI.weaponKeyBox = makeBox(58, 163, 38, 24, S.weaponKeyStr)

makeMiniLabel(104, 163, 40, 24, "Arata:")
UI.arataKeyBox = makeBox(144, 163, 38, 24, S.arataKeyStr)

makeMiniLabel(190, 163, 52, 24, "Giữ lì:")
UI.holdKeyBox = makeBox(242, 163, 64, 24, S.holdKeyStr)

-- Hàng 4: Ưu tiên Hop | Fix Lag Nhựa
UI.hopPrefBtn = makeBtn(8,   193, 146, 26, "Hop: Ping ổn + Ít", Color3.fromRGB(30, 110, 230))
UI.fixLagBtn  = makeBtn(160, 193, 146, 26, "Fix Lag Nhựa: ON",  Color3.fromRGB(20, 150, 110))

-- Hàng 5: Kiểu đánh đầu | Xóa lịch sử SV đã ghé
UI.headModeBtn     = makeBtn(8,   223, 146, 26, "Đầu: Đứng tại chỗ", Color3.fromRGB(20, 150, 110))
UI.clearHistoryBtn = makeBtn(160, 223, 146, 26, "Xóa Lịch Sử SV",    Color3.fromRGB(130, 145, 175))

-- Hàng 6: Tốc bay (250) | Thời gian quét (s) | Nhớ SV (phút)
makeMiniLabel(8, 253, 26, 26, "Bay:")
UI.speedBox = makeBox(35, 253, 44, 26, tostring(S.flySpeed))

makeMiniLabel(88, 253, 34, 26, "Quét:")
UI.waitBox = makeBox(123, 253, 40, 26, tostring(S.noGyaWaitSeconds))

makeMiniLabel(172, 253, 72, 26, "Nhớ SV(p):")
UI.revisitBox = makeBox(246, 253, 60, 26, tostring(S.revisitMinutes))

-- Hàng 7: Hop SV Ngay
UI.hopNowBtn = makeBtn(8, 285, 298, 30, "Hop Server Tìm Gya Ngay", Color3.fromRGB(210, 75, 55))

-- =========================================================================
-- HÀM LOGIC (BẢNG F)
-- =========================================================================
local F = {}

function F.setStatus(text)
	if S.lastStatusText ~= text and UI.statusLbl and UI.statusLbl.Parent then
		S.lastStatusText = text
		UI.statusLbl.Text = text
	end
end

function F.setRadar(text, bgColor, textColor)
	if not UI.gyaRadarLbl or not UI.gyaRadarLbl.Parent then return end
	if S.lastRadarText ~= text then
		S.lastRadarText = text
		UI.gyaRadarLbl.Text = text
	end
	if S.lastRadarBg ~= bgColor then
		S.lastRadarBg = bgColor
		UI.gyaRadarLbl.BackgroundColor3 = bgColor
		UI.gyaRadarLbl.TextColor3 = textColor
	end
end

-- =========================================================================
-- LƯU LỊCH SỬ SERVER ĐÃ GHÉ RA FILE (CHỐNG LẶP SV)
-- =========================================================================
function F.pruneVisitedMap()
	local nowSec = os.time()
	local ttl = S.revisitMinutes * 60
	for id, ts in pairs(S.visitedMap) do
		if type(ts) ~= "number" or (nowSec - ts) >= ttl then
			S.visitedMap[id] = nil
		end
	end
end

function F.countVisitedServers()
	local n = 0
	for _ in pairs(S.visitedMap) do
		n += 1
	end
	return n
end

function F.saveVisitedServers()
	F.pruneVisitedMap()
	if type(writefile) ~= "function" then return end
	pcall(function()
		writefile(S.historyFileName, HttpService:JSONEncode(S.visitedMap))
	end)
end

function F.loadVisitedServers()
	S.visitedMap = {}
	if type(isfile) == "function" and type(readfile) == "function" then
		local okExists, exists = pcall(isfile, S.historyFileName)
		if okExists and exists then
			local okRead, raw = pcall(readfile, S.historyFileName)
			if okRead and type(raw) == "string" and #raw > 0 then
				local okDec, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
				if okDec and type(decoded) == "table" then
					S.visitedMap = decoded
				end
			end
		end
	end
	F.pruneVisitedMap()
	if game.JobId and game.JobId ~= "" then
		S.visitedMap[tostring(game.JobId)] = os.time()
		F.saveVisitedServers()
	end
	UI.clearHistoryBtn.Text = string.format("Xóa LS SV (%d)", F.countVisitedServers())
end

function F.markServerVisited(jobId)
	if not jobId or jobId == "" then return end
	S.visitedMap[tostring(jobId)] = os.time()
	F.saveVisitedServers()
	UI.clearHistoryBtn.Text = string.format("Xóa LS SV (%d)", F.countVisitedServers())
end

-- =========================================================================
-- 0) FIX LAG ĐỒ HỌA NHỰA (CACHE NPCSPAWNS + NHƯỜNG CPU LÚC ĐÁP ĐẤT)
-- =========================================================================
function F.getNpcSpawnsCached()
	if S.cachedNpcSpawns and S.cachedNpcSpawns.Parent then
		return S.cachedNpcSpawns
	end
	S.cachedNpcSpawns = workspace:FindFirstChild("NPCSpawns")
	return S.cachedNpcSpawns
end

function F.isInsideAnyPlayerChar(inst)
	local curr = inst
	while curr and curr ~= workspace do
		if curr:IsA("Model") and Players:GetPlayerFromCharacter(curr) then
			return true
		end
		curr = curr.Parent
	end
	return false
end

function F.isInsideNpcSpawns(inst)
	local npcSpawns = F.getNpcSpawnsCached()
	return npcSpawns ~= nil and inst:IsDescendantOf(npcSpawns)
end

function F.optimizeObjectPlastic(obj)
	if not obj or not obj.Parent then return end

	if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
		pcall(function() obj.Enabled = false end)
		return
	end
	if obj:IsA("Explosion") then
		pcall(function() obj.Visible = false end)
		return
	end

	if F.isInsideAnyPlayerChar(obj) then
		return
	end

	if obj:IsA("BasePart") then
		pcall(function()
			obj.Material = Enum.Material.SmoothPlastic
			obj.Reflectance = 0
			obj.CastShadow = false
		end)
		if obj:IsA("MeshPart") and not F.isInsideNpcSpawns(obj) then
			pcall(function() obj.TextureID = "" end)
		end
	elseif (obj:IsA("Decal") or obj:IsA("Texture")) and not F.isInsideNpcSpawns(obj) then
		pcall(function() obj.Transparency = 1 end)
	elseif obj:IsA("SurfaceAppearance") and not F.isInsideNpcSpawns(obj) then
		pcall(function() obj:Destroy() end)
	end
end

function F.applyPlasticFixLag()
	if not S.fixLagEnabled or S.fixLagRunning or S.unloaded then return end
	S.fixLagRunning = true

	task.spawn(function()
		pcall(function()
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
		end)

		pcall(function()
			Lighting.GlobalShadows = false
			Lighting.FogEnd = 9e9
			Lighting.FogStart = 9e9
			Lighting.EnvironmentDiffuseScale = 0
			Lighting.EnvironmentSpecularScale = 0
		end)

		for _, eff in ipairs(Lighting:GetChildren()) do
			if eff:IsA("PostEffect") or eff:IsA("BlurEffect") or eff:IsA("SunRaysEffect")
				or eff:IsA("ColorCorrectionEffect") or eff:IsA("BloomEffect")
				or eff:IsA("DepthOfFieldEffect") then
				pcall(function() eff.Enabled = false end)
			elseif eff:IsA("Atmosphere") then
				pcall(function()
					eff.Density = 0
					eff.Glare = 0
					eff.Haze = 0
				end)
			end
		end

		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			pcall(function()
				terrain.WaterWaveSize = 0
				terrain.WaterWaveSpeed = 0
				terrain.WaterReflectance = 0
				terrain.WaterTransparency = 0
			end)
			if type(sethiddenproperty) == "function" then
				pcall(sethiddenproperty, terrain, "Decoration", false)
			end
			for _, c in ipairs(terrain:GetChildren()) do
				if c:IsA("Clouds") then
					pcall(function() c.Enabled = false end)
				end
			end
		end

		local list = workspace:GetDescendants()
		for i = 1, #list do
			if not S.fixLagEnabled or S.unloaded then break end
			if S.arrivedAtSpotAt and (os.clock() - S.arrivedAtSpotAt) < 2.0 then
				task.wait(0.25)
			end
			F.optimizeObjectPlastic(list[i])
			if (i % 120) == 0 then
				task.wait()
			end
		end

		if not S.fixLagHooked and not S.unloaded then
			S.fixLagHooked = true
			bindConn(workspace.DescendantAdded, function(desc)
				if S.fixLagEnabled and not S.unloaded then
					F.optimizeObjectPlastic(desc)
				end
			end)
		end

		S.fixLagRunning = false
	end)
end

function F.getLivePingMs()
	local ok, val = pcall(function()
		return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	return (ok and type(val) == "number") and math.floor(val) or 0
end

function F.isTypingInTextBox()
	local ok, tb = pcall(function()
		return UserInputService:GetFocusedTextBox()
	end)
	return ok and tb ~= nil
end

function F.pressPCKey(keyCode)
	if not keyCode or F.isTypingInTextBox() then return false end
	if VirtualInputManager then
		local ok = pcall(function()
			VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
			task.delay(0.06, function()
				pcall(function() VirtualInputManager:SendKeyEvent(false, keyCode, false, game) end)
			end)
		end)
		if ok then return true end
	end
	if type(keypress) == "function" then
		pcall(function()
			keypress(keyCode.Value)
			task.delay(0.06, function()
				if type(keyrelease) == "function" then pcall(keyrelease, keyCode.Value) end
			end)
		end)
		return true
	end
	return false
end

function F.holdPCKeyDown(keyCode)
	if not keyCode or F.isTypingInTextBox() then return false end
	if VirtualInputManager then
		local ok = pcall(function()
			VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
		end)
		if ok then return true end
	end
	if type(keypress) == "function" then
		pcall(keypress, keyCode.Value)
		return true
	end
	return false
end

function F.releasePCKeyUp(keyCode)
	if not keyCode then return end
	if VirtualInputManager then
		pcall(function()
			VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
		end)
	end
	if type(keyrelease) == "function" then
		pcall(keyrelease, keyCode.Value)
	end
end

-- =========================================================================
-- 1) AUTO CHỌN PHE CCG
-- =========================================================================
function F.isGuiReallyVisible(obj)
	if not obj or not obj.Parent then return false end
	local curr = obj
	while curr and curr ~= playerGui do
		if curr:IsA("ScreenGui") then
			if not curr.Enabled then return false end
		elseif curr:IsA("GuiObject") then
			if not curr.Visible then return false end
		end
		curr = curr.Parent
	end
	local sz = obj.AbsoluteSize
	return sz.X >= 14 and sz.Y >= 14
end

function F.getButtonTextLower(btn)
	local parts = { string.lower(btn.Name) }
	if btn:IsA("TextButton") and btn.Text ~= "" then
		table.insert(parts, string.lower(btn.Text))
	end
	for _, desc in ipairs(btn:GetDescendants()) do
		if desc:IsA("TextLabel") and desc.Text ~= "" then
			table.insert(parts, string.lower(desc.Text))
		end
	end
	return table.concat(parts, " ")
end

function F.clickUiButton(btn)
	if not btn or not F.isGuiReallyVisible(btn) then return end
	if type(firesignal) == "function" then
		for _, sName in ipairs({ "MouseButton1Down", "MouseButton1Click", "Activated", "TouchTap", "MouseButton1Up" }) do
			local ok, sig = pcall(function() return btn[sName] end)
			if ok and sig then pcall(firesignal, sig) end
		end
	end
	if type(getconnections) == "function" then
		for _, sName in ipairs({ "MouseButton1Click", "Activated", "TouchTap" }) do
			local ok, sig = pcall(function() return btn[sName] end)
			if ok and sig then
				for _, conn in ipairs(getconnections(sig)) do
					pcall(function() conn:Fire() end)
				end
			end
		end
	end
	if VirtualInputManager then
		local pos = btn.AbsolutePosition
		local sz = btn.AbsoluteSize
		local hostGui = btn:FindFirstAncestorWhichIsA("ScreenGui")
		local ox, oy = 0, 0
		if hostGui and not hostGui.IgnoreGuiInset then
			local inset = GuiService:GetGuiInset()
			ox, oy = inset.X, inset.Y
		end
		local cx, cy = pos.X + sz.X * 0.5 + ox, pos.Y + sz.Y * 0.5 + oy
		pcall(function()
			VirtualInputManager:SendTouchEvent(55, 0, cx, cy)
			task.delay(0.05, function()
				pcall(function() VirtualInputManager:SendTouchEvent(55, 2, cx, cy) end)
			end)
		end)
		pcall(function()
			VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
			task.delay(0.05, function()
				pcall(function() VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1) end)
			end)
		end)
	end
end

function F.findVisibleTeamMenuButton()
	local ccgBtnObj, playBtnObj = nil, nil
	for _, obj in ipairs(playerGui:GetDescendants()) do
		if obj:IsA("GuiButton") and not obj:IsDescendantOf(UI.gui) and F.isGuiReallyVisible(obj) then
			local hostGui = obj:FindFirstAncestorWhichIsA("ScreenGui")
			if not hostGui or hostGui.Name ~= "TouchGui" then
				local txt = F.getButtonTextLower(obj)
				if string.find(txt, "ccg", 1, true)
					or string.find(txt, "investigator", 1, true)
					or string.find(txt, "counter ghoul", 1, true) then
					ccgBtnObj = obj
				elseif txt == "play" or string.find(txt, "play", 1, true) or string.find(txt, "spawn", 1, true) then
					playBtnObj = obj
				end
			end
		end
	end
	return ccgBtnObj, playBtnObj
end

function F.hasChosenTeamInRoGhoul()
	local cam = getCamera()
	local char = player.Character
	local hasBody = char ~= nil and char:FindFirstChild("HumanoidRootPart") ~= nil
	local hasPlayerFolder = player:FindFirstChild("PlayerFolder") ~= nil

	if hasPlayerFolder and hasBody then
		if not cam or cam.CameraType ~= Enum.CameraType.Scriptable then
			return true
		end
	end
	if char and char:FindFirstChild("ClientControl") and hasBody then
		if not cam or cam.CameraType ~= Enum.CameraType.Scriptable then
			return true
		end
	end
	return false
end

function F.invokeCCGTeamRemoteAsync()
	if S.isInvokingTeam then return end
	S.isInvokingTeam = true

	task.spawn(function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local raceFolder = remotes and remotes:FindFirstChild("Race")
		local choseRemote = raceFolder and (raceFolder:FindFirstChild("Chose") or raceFolder:FindFirstChild("Choose") or raceFolder:FindFirstChild("ChoseTeam"))

		if not choseRemote and remotes then
			for _, desc in ipairs(remotes:GetDescendants()) do
				if desc:IsA("RemoteFunction") or desc:IsA("RemoteEvent") then
					local low = string.lower(desc.Name)
					if low == "chose" or low == "choseteam" or low == "chooseteam" or low == "selectteam" then
						choseRemote = desc
						break
					end
				end
			end
		end

		if choseRemote then
			pcall(function()
				if choseRemote:IsA("RemoteFunction") then
					choseRemote:InvokeServer("CCG")
				elseif choseRemote:IsA("RemoteEvent") then
					choseRemote:FireServer("CCG")
				end
			end)
		end

		task.wait(0.8)
		S.isInvokingTeam = false
	end)
end

function F.handleAutoSelectCCG()
	if F.hasChosenTeamInRoGhoul() then
		return false
	end

	if not S.autoSelectCCG then
		F.setStatus("Chưa chọn phe (Bật Auto CCG hoặc tự chọn CCG).")
		return true
	end

	local now = os.clock()
	if (now - S.lastTeamTry) >= 1.0 then
		S.lastTeamTry = now
		S.teamTryCount += 1

		F.invokeCCGTeamRemoteAsync()

		local ccgBtnObj, playBtnObj = F.findVisibleTeamMenuButton()
		if ccgBtnObj then
			F.clickUiButton(ccgBtnObj)
			F.setStatus(string.format("Auto CCG: Đang vào bên CCG (lần %d)...", S.teamTryCount))
		elseif playBtnObj then
			F.clickUiButton(playBtnObj)
			F.setStatus(string.format("Auto CCG: Đang bấm PLAY (lần %d)...", S.teamTryCount))
		else
			F.setStatus(string.format("Auto CCG: Gửi lệnh chọn CCG (lần %d)...", S.teamTryCount))
		end
	end
	return true
end

-- =========================================================================
-- 2) RÚT VŨ KHÍ (1) & BẬT ARATA (0) — CHỐNG DOUBLE-TOGGLE TẮT NHẦM
-- =========================================================================
function F.hasVisibleParts(container)
	if not container then return false end
	if container:IsA("BasePart") and container.Transparency < 0.92 then
		return true
	end
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.92 then
			return true
		end
	end
	return false
end

function F.isWeaponEquipped()
	local char = player.Character
	if not char then return false end

	for _, c in ipairs(char:GetChildren()) do
		local low = string.lower(c.Name)
		if (c:IsA("Model") or c:IsA("Folder")) and (string.find(low, "quinque", 1, true) or string.find(low, "kagune", 1, true)) then
			if F.hasVisibleParts(c) then return true end
		end
	end

	local caseObj = char:FindFirstChild("Case")
	if caseObj then
		local hasAnyCasePart = caseObj:FindFirstChildWhichIsA("BasePart", true) ~= nil
		if hasAnyCasePart and not F.hasVisibleParts(caseObj) then
			return true
		end
	end

	return false
end

function F.countNonWeaponVisibleParts(char)
	if not char then return 0 end
	local count = 0
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.92 then
			local skip = false
			local curr = d
			while curr and curr ~= char do
				local low = string.lower(curr.Name)
				if low == "case" or string.find(low, "quinque", 1, true) or string.find(low, "kagune", 1, true) then
					skip = true
					break
				end
				curr = curr.Parent
			end
			if not skip then
				count += 1
			end
		end
	end
	return count
end

function F.snapshotPreArataState(char)
	S.arataBaselineTaken = true
	S.preArataVisibleParts = F.countNonWeaponVisibleParts(char)
	S.preArataCharChildren = {}
	for _, c in ipairs(char:GetChildren()) do
		S.preArataCharChildren[c] = true
	end
end

function F.hasVisibleArataHudBar()
	for _, guiObj in ipairs(playerGui:GetChildren()) do
		if guiObj ~= UI.gui and guiObj:IsA("ScreenGui") and guiObj.Enabled then
			for _, desc in ipairs(guiObj:GetDescendants()) do
				if desc:IsA("GuiObject") then
					local low = string.lower(desc.Name)
					if string.find(low, "arata", 1, true) and F.isGuiReallyVisible(desc) then
						return true
					end
				end
			end
		end
	end
	return false
end

function F.isArataEquipped()
	local char = player.Character
	if not char then return false end

	-- 1) Kiểm tra BoolValue trạng thái bật Arata (không check StringValue tránh nhầm tên Arata đang sở hữu)
	for _, container in ipairs({ char, char:FindFirstChild("ServerControl"), char:FindFirstChild("PlayerFolder"), player:FindFirstChild("PlayerFolder") }) do
		if container then
			for _, val in ipairs(container:GetChildren()) do
				if val:IsA("BoolValue") then
					local low = string.lower(val.Name)
					if low == "arata" or low == "arataon" or low == "arataequipped" or low == "usingarata" then
						if val.Value == true then return true end
					end
				end
			end
		end
	end

	-- 2) Kiểm tra Model / Folder / Accessory tên chứa "arata" có part hiển thị trên người
	for _, c in ipairs(char:GetChildren()) do
		local low = string.lower(c.Name)
		if string.find(low, "arata", 1, true) and F.hasVisibleParts(c) then
			return true
		end
	end

	-- 3) Kiểm tra thanh Stamina Arata trên HUD
	if F.hasVisibleArataHudBar() then
		return true
	end

	-- 4) So sánh diff hình học sau khi đã bấm phím Arata
	if S.arataBaselineTaken and S.arataAttempts >= 1 and (os.clock() - S.lastArataTry) >= 0.40 then
		if F.countNonWeaponVisibleParts(char) > S.preArataVisibleParts then
			return true
		end
		for _, c in ipairs(char:GetChildren()) do
			if not S.preArataCharChildren[c] then
				local low = string.lower(c.Name)
				if (c:IsA("Model") or c:IsA("Folder") or c:IsA("Accessory") or c:IsA("BasePart"))
					and not string.find(low, "quinque", 1, true)
					and not string.find(low, "kagune", 1, true)
					and F.hasVisibleParts(c) then
					return true
				end
			end
		end
	end

	return false
end

function F.ensureWeaponAndArataOncePerLife()
	local now = os.clock()
	local char = player.Character
	if not char or not S.inGameSince then return end
	if F.isTypingInTextBox() then return end

	local aliveTime = now - S.inGameSince
	local hasClientControl = char:FindFirstChild("ClientControl") ~= nil
	if aliveTime < 0.60 or (not hasClientControl and aliveTime < 1.8) then
		return
	end

	-- Bước A: Rút vũ khí (phím 1)
	if S.autoEquipEnabled and not S.weaponDoneThisLife then
		if F.isWeaponEquipped() then
			S.weaponDoneThisLife = true
			S.weaponReadyAt = now
			return
		end

		if not S.isHoldingF and not S.isRepressingF and (now - S.lastEquipTry) >= 1.15 then
			if S.equipAttempts >= 5 then
				S.weaponDoneThisLife = true
				S.weaponReadyAt = now
				return
			end
			S.lastEquipTry = now
			S.equipAttempts += 1
			F.pressPCKey(resolveKeyCode(S.weaponKeyStr, Enum.KeyCode.One))
		end
		return
	end

	-- Bước B: Bật Arata (phím 0) — không bao giờ bấm khi đang giữ F
	if S.autoArataEnabled and not S.arataDoneThisLife then
		local waitRef = math.max(S.lastEquipTry, S.weaponReadyAt)
		if (now - waitRef) < 0.55 then return end

		if F.isArataEquipped() then
			S.arataDoneThisLife = true
			S.arataReadyAt = now
			return
		end

		if S.isHoldingF or S.isRepressingF then
			return
		end

		if (now - S.lastArataTry) >= 1.35 then
			if S.arataAttempts >= 3 then
				S.arataDoneThisLife = true
				S.arataReadyAt = now
				return
			end
			if S.arataAttempts == 0 then
				F.snapshotPreArataState(char)
			end
			S.lastArataTry = now
			S.arataAttempts += 1
			F.pressPCKey(resolveKeyCode(S.arataKeyStr, Enum.KeyCode.Zero))
		end
	end
end

-- =========================================================================
-- 3) GIỮ LÌ F + BẮT STUN ĐA TẦNG + HỒI F TỨC THÌ SAU STUN
-- =========================================================================
function F.isIgnoredBaseAnim(track, nameLow)
	if string.find(nameLow, "idle", 1, true)
		or string.find(nameLow, "walk", 1, true)
		or string.find(nameLow, "run", 1, true)
		or string.find(nameLow, "fall", 1, true)
		or string.find(nameLow, "jump", 1, true)
		or string.find(nameLow, "climb", 1, true)
		or string.find(nameLow, "swim", 1, true)
		or string.find(nameLow, "toolnone", 1, true) then
		return true
	end
	local okP, prio = pcall(function() return track.Priority end)
	if okP and (prio == Enum.AnimationPriority.Core
		or prio == Enum.AnimationPriority.Idle
		or prio == Enum.AnimationPriority.Movement) then
		return true
	end
	return false
end

function F.getPlayingAnimIds(hum, skillOnly)
	local ids = {}
	if not hum then return ids end
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then return ids end
	local ok, tracks = pcall(function() return animator:GetPlayingAnimationTracks() end)
	if not ok or not tracks then return ids end

	for _, track in ipairs(tracks) do
		if track.IsPlaying and track.Animation and track.Animation.AnimationId ~= "" then
			local nameLow = string.lower(track.Name or "")
			if not skillOnly or not F.isIgnoredBaseAnim(track, nameLow) then
				ids[track.Animation.AnimationId] = nameLow
			end
		end
	end
	return ids
end

function F.isLikelyStunAnimName(nameLow)
	return string.find(nameLow, "stun", 1, true) ~= nil
		or string.find(nameLow, "hit", 1, true) ~= nil
		or string.find(nameLow, "hurt", 1, true) ~= nil
		or string.find(nameLow, "ragdoll", 1, true) ~= nil
		or string.find(nameLow, "knock", 1, true) ~= nil
		or string.find(nameLow, "flinch", 1, true) ~= nil
		or string.find(nameLow, "stagger", 1, true) ~= nil
		or string.find(nameLow, "roar", 1, true) ~= nil
end

function F.isCharacterStunned(char, hum, playingAnims)
	if not char or not hum or hum.Health <= 0 then
		return true
	end
	if hum.PlatformStand or hum.Sit then
		return true
	end

	local state = hum:GetState()
	if state == Enum.HumanoidStateType.Ragdoll
		or state == Enum.HumanoidStateType.FallingDown
		or state == Enum.HumanoidStateType.Physics
		or state == Enum.HumanoidStateType.Dead then
		return true
	end

	-- Kiểm tra Attribute / BoolValue stun thực sự (tránh WalkSpeed==0 khi đang tự gồng chiêu)
	for _, attrName in ipairs({ "Stun", "Stunned", "Ragdoll", "Knocked", "Knockback", "Flinch" }) do
		local v = char:GetAttribute(attrName)
		if v == true or (type(v) == "number" and v > 0) then
			return true
		end
	end

	local sc = char:FindFirstChild("ServerControl")
	for _, container in ipairs({ char, sc }) do
		if container then
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("BoolValue") and child.Value == true then
					local low = string.lower(child.Name)
					if low == "stun" or low == "stunned" or low == "ragdoll" or low == "knocked" or low == "flinch" then
						return true
					end
				end
			end
		end
	end

	-- Kiểm tra animation stun đang chạy (trừ chính animation chiêu F)
	if playingAnims then
		for animId, nameLow in pairs(playingAnims) do
			if animId ~= S.knownFAnimId and animId ~= S.activeFAnimId and F.isLikelyStunAnimName(nameLow) then
				return true
			end
		end
	end

	return false
end

function F.startHoldingF(hum)
	if S.isHoldingF or S.isRepressingF or S.unloaded then return end
	if F.isTypingInTextBox() then return end

	if hum then
		S.idleAnimIds = F.getPlayingAnimIds(hum, false)
	end
	local keyCode = resolveKeyCode(S.holdKeyStr, Enum.KeyCode.F)
	if F.holdPCKeyDown(keyCode) then
		S.isHoldingF = true
		S.activeHeldKeyCode = keyCode
		S.fPressTime = os.clock()
		S.activeFAnimId = nil
		S.candidateTimers = {}
		S.fAnimSeenThisHold = false
		S.fAnimLostAt = nil
	end
end

function F.stopHoldingF()
	S.holdSessionId += 1
	S.isRepressingF = false
	S.firstCastRetryCount = 0

	local keyToRelease = S.activeHeldKeyCode or resolveKeyCode(S.holdKeyStr, Enum.KeyCode.F)
	if S.isHoldingF then
		S.isHoldingF = false
		S.activeHeldKeyCode = nil
		S.activeFAnimId = nil
		S.candidateTimers = {}
		S.fAnimSeenThisHold = false
		S.fAnimLostAt = nil
		F.releasePCKeyUp(keyToRelease)
	end
end

function F.repressHoldF(hum)
	if S.isRepressingF or S.unloaded then return end
	S.holdSessionId += 1
	local token = S.holdSessionId
	S.isRepressingF = true

	if S.isHoldingF then
		local keyToRelease = S.activeHeldKeyCode or resolveKeyCode(S.holdKeyStr, Enum.KeyCode.F)
		S.isHoldingF = false
		S.activeHeldKeyCode = nil
		S.activeFAnimId = nil
		S.candidateTimers = {}
		S.fAnimSeenThisHold = false
		S.fAnimLostAt = nil
		F.releasePCKeyUp(keyToRelease)
	end

	task.delay(0.08, function()
		if S.unloaded or token ~= S.holdSessionId then return end
		S.isRepressingF = false

		local char = player.Character
		local curHum = char and char:FindFirstChildOfClass("Humanoid")
		if S.autoGyaEnabled
			and S.holdFEnabled
			and not S.isHopping
			and S.arrivedAtSpotAt ~= nil
			and curHum and curHum == hum and curHum.Health > 0
			and not F.isCharacterStunned(char, curHum, F.getPlayingAnimIds(curHum, true)) then
			F.startHoldingF(curHum)
		end
	end)
end

function F.maintainHoldF(char, hum)
	local now = os.clock()

	if not S.holdFEnabled then
		F.stopHoldingF()
		return
	end
	if S.isRepressingF then return end

	-- Đợi 0.12s sau khi đáp xuống để server xác nhận trạng thái đứng yên
	if not S.isHoldingF and S.arrivedAtSpotAt and (now - S.arrivedAtSpotAt) < 0.12 then
		return
	end

	-- Nhường nhẹ nhịp đầu cho Rút VK (1) & Bật Arata (0) nếu chưa kịp bấm khi spawn sát boss
	local weaponOut = F.isWeaponEquipped()
	if not S.isHoldingF and S.arrivedAtSpotAt then
		local landedFor = now - S.arrivedAtSpotAt
		if S.autoEquipEnabled and not S.weaponDoneThisLife and not weaponOut and S.equipAttempts == 0 and landedFor < 0.60 then
			return
		end
		if S.autoArataEnabled and not S.arataDoneThisLife and not F.isArataEquipped() and S.arataAttempts == 0 and landedFor < 0.85 then
			return
		end
	end

	-- Nếu vũ khí vừa rút xong trong lúc đang giữ F -> nhấp giữ lại ngay
	if weaponOut and not S.prevWeaponEquipped and S.isHoldingF then
		S.prevWeaponEquipped = true
		F.repressHoldF(hum)
		return
	end
	S.prevWeaponEquipped = weaponOut

	local playing = F.getPlayingAnimIds(hum, true)

	-- Kiểm tra STUN (Ragdoll / State / Flag / Stun Anim) -> nhả ngay, chờ hết stun rồi giữ lì lại
	if F.isCharacterStunned(char, hum, playing) then
		if not S.stunSince then
			S.stunSince = now
		elseif (now - S.stunSince) >= 0.08 then
			S.wasStunned = true
			S.stunRecoverAt = 0
			if S.isHoldingF then
				F.stopHoldingF()
			end
		end
		return
	end

	S.stunSince = nil

	if S.wasStunned then
		if S.stunRecoverAt == 0 then
			S.stunRecoverAt = now + 0.14
			return
		end
		if now < S.stunRecoverAt then
			return
		end
		S.wasStunned = false
		S.stunRecoverAt = 0
		S.firstCastRetryCount = 0
		F.startHoldingF(hum)
		return
	end

	if not S.isHoldingF then
		F.startHoldingF(hum)
		return
	end

	-- Quét animation chiêu F (sửa lỗi pairs() nhảy lung tung bằng bảng candidateTimers)
	local fIsAnimating = false

	if S.knownFAnimId and playing[S.knownFAnimId] then
		fIsAnimating = true
		S.activeFAnimId = S.knownFAnimId
		S.fAnimSeenThisHold = true
		S.firstCastRetryCount = 0
	elseif S.activeFAnimId and playing[S.activeFAnimId] then
		fIsAnimating = true
		S.fAnimSeenThisHold = true
		S.firstCastRetryCount = 0
	else
		-- Dọn các anim đã dừng khỏi bảng candidateTimers
		for animId in pairs(S.candidateTimers) do
			if not playing[animId] then
				S.candidateTimers[animId] = nil
			end
		end

		for animId, nameLow in pairs(playing) do
			if not S.idleAnimIds[animId] and not F.isLikelyStunAnimName(nameLow) then
				local started = S.candidateTimers[animId]
				if not started then
					S.candidateTimers[animId] = now
				elseif (now - started) >= 0.16 then
					S.activeFAnimId = animId
					S.knownFAnimId = animId
					S.fAnimSeenThisHold = true
					S.firstCastRetryCount = 0
					fIsAnimating = true
					break
				end
			end
		end
	end

	if fIsAnimating then
		S.fAnimLostAt = nil
		return
	end

	-- Trường hợp 1: Chiêu F đang chạy nhưng bị phun từ mồm / CC mềm ngắt hẳn >= 0.45s -> hồi F ngay
	if S.fAnimSeenThisHold then
		if not S.fAnimLostAt then
			S.fAnimLostAt = now
		elseif (now - S.fAnimLostAt) >= 0.45 then
			F.repressHoldF(hum)
		end
		return
	end

	-- Trường hợp 2: Nhịp nhấn F đầu bị nuốt -> tự nhả & giữ lại theo ping
	local firstCastTimeout = math.clamp(0.60 + (F.getLivePingMs() / 1000), 0.68, 1.25)
	if (now - S.fPressTime) >= firstCastTimeout then
		if S.knownFAnimId or S.firstCastRetryCount < 5 then
			S.firstCastRetryCount += 1
			F.repressHoldF(hum)
		end
	end
end

-- =========================================================================
-- 4) QUÉT GYA (CÓ CACHE CHỐNG LAG 60HZ) & ĐIỀU PHỐI BEN_1 -> BEN_2 -> ĐẦU BOSS
-- =========================================================================
function F.getTargetPart(model)
	if not model then return nil end
	return model:FindFirstChild("HumanoidRootPart")
		or model.PrimaryPart
		or model:FindFirstChild("UpperTorso")
		or model:FindFirstChild("Head")
		or model:FindFirstChildWhichIsA("BasePart")
end

function F.getLiveHumanoid(model)
	if not model then return nil end
	local statue = model:FindFirstChild("Statue")
	if statue and statue:IsA("Humanoid") and statue.Health > 0 then
		return statue
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and hum.MaxHealth < 1e8 then
		return hum
	end
	return nil
end

function F.findGyakusatsuContainer()
	if S.cachedGyaSpawn and S.cachedGyaSpawn.Parent then
		return S.cachedGyaSpawn
	end

	local npcSpawns = F.getNpcSpawnsCached()
	if npcSpawns then
		local direct = npcSpawns:FindFirstChild("GyakusatsuSpawn")
		if direct then
			S.cachedGyaSpawn = direct
			return direct
		end
	end

	local now = os.clock()
	if (now - S.lastSpawnScanAt) < 1.5 then
		return nil
	end
	S.lastSpawnScanAt = now

	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj.Name == "GyakusatsuSpawn" then
			S.cachedGyaSpawn = obj
			return obj
		end
	end
	return nil
end

function F.getAliveSac(gyaSpawn, sacName)
	local sac = gyaSpawn and gyaSpawn:FindFirstChild(sacName)
	if sac and sac:IsA("Model") and not string.find(string.lower(sac.Name), "corpse", 1, true) then
		local hum = F.getLiveHumanoid(sac)
		if hum then
			return { name = sacName, hp = hum.Health, maxHp = hum.MaxHealth }
		end
	end
	return nil
end

function F.getAliveMainGya(gyaSpawn)
	if S.cachedMainGya and S.cachedMainGya.Parent then
		local low = string.lower(S.cachedMainGya.Name)
		if not string.find(low, "corpse", 1, true) then
			local hum = F.getLiveHumanoid(S.cachedMainGya)
			local head = S.cachedMainGya:FindFirstChild("Head") or F.getTargetPart(S.cachedMainGya)
			if hum and head then
				return S.cachedMainGya, hum, head
			end
		end
		S.cachedMainGya = nil
	end

	if gyaSpawn then
		for _, child in ipairs(gyaSpawn:GetChildren()) do
			if child:IsA("Model") then
				local low = string.lower(child.Name)
				if string.find(low, "gyakusatsu", 1, true) and not string.find(low, "corpse", 1, true) then
					local hum = F.getLiveHumanoid(child)
					local head = child:FindFirstChild("Head") or F.getTargetPart(child)
					if hum and head then
						S.cachedMainGya = child
						return child, hum, head
					end
				end
			end
		end
	end

	-- Giới hạn quét toàn map tối đa 1.5s/lần (vá triệt để lỗi lag 60Hz khi SV không có Gya)
	local now = os.clock()
	if (now - S.lastMainGyaScanAt) < 1.5 then
		return nil, nil, nil
	end
	S.lastMainGyaScanAt = now

	for _, inst in ipairs(workspace:GetDescendants()) do
		if inst:IsA("Model") then
			local low = string.lower(inst.Name)
			if string.find(low, "gyakusatsu", 1, true) and not string.find(low, "corpse", 1, true) then
				local hum = F.getLiveHumanoid(inst)
				local head = inst:FindFirstChild("Head") or F.getTargetPart(inst)
				if hum and head then
					S.cachedMainGya = inst
					return inst, hum, head
				end
			end
		end
	end
	return nil, nil, nil
end

function F.computeCombatPlan(myPos)
	local gyaSpawn = F.findGyakusatsuContainer()

	local fr = F.getAliveSac(gyaSpawn, "FR")
	local br = F.getAliveSac(gyaSpawn, "BR")
	local fl = F.getAliveSac(gyaSpawn, "FL")
	local bl = F.getAliveSac(gyaSpawn, "BL")
	local mainGya, mainHum, mainHead = F.getAliveMainGya(gyaSpawn)

	local aliveList = {}
	if fr then table.insert(aliveList, "FR") end
	if br then table.insert(aliveList, "BR") end
	if fl then table.insert(aliveList, "FL") end
	if bl then table.insert(aliveList, "BL") end
	if mainGya then table.insert(aliveList, "Đầu") end

	local now = os.clock()
	if (now - S.lastRadarUpdateAt) >= 0.15 or (#aliveList > 0) ~= (S.lastRadarBg == Color3.fromRGB(215, 248, 232)) then
		S.lastRadarUpdateAt = now
		local pingStr = string.format("%dms|%d/%d", F.getLivePingMs(), #Players:GetPlayers(), Players.MaxPlayers)
		if #aliveList > 0 then
			F.setRadar(
				string.format("Gya [%s]: CÓ (%s)", pingStr, table.concat(aliveList, ",")),
				Color3.fromRGB(215, 248, 232),
				Color3.fromRGB(15, 115, 75)
			)
		else
			F.setRadar(
				string.format("Gya [%s]: KHÔNG CÓ", pingStr),
				Color3.fromRGB(245, 228, 228),
				Color3.fromRGB(175, 45, 45)
			)
		end
	end

	if #aliveList == 0 then
		return nil
	end

	-- 1) Bên 1 -> Cặp FR + BR
	if fr or br then
		S.lastUsedSpotPos = SPOTS.BEN_1.Pos
		local label = (fr and br)
			and string.format("Bên 1 [FR+BR] (%.0f | %.0f)", fr.hp, br.hp)
			or string.format("Bên 1 [%s] (%.0f/%.0f)", (fr or br).name, (fr or br).hp, (fr or br).maxHp)

		return {
			spotTag = "BEN_1",
			label = label,
			desiredPos = SPOTS.BEN_1.Pos,
			lookDir = SPOTS.BEN_1.Look,
			camLookDir = SPOTS.BEN_1.CamLook,
			headPart = nil,
		}
	end

	-- 2) Bên 2 -> Cặp FL + BL
	if fl or bl then
		S.lastUsedSpotPos = SPOTS.BEN_2.Pos
		local label = (fl and bl)
			and string.format("Bên 2 [FL+BL] (%.0f | %.0f)", fl.hp, bl.hp)
			or string.format("Bên 2 [%s] (%.0f/%.0f)", (fl or bl).name, (fl or bl).hp, (fl or bl).maxHp)

		return {
			spotTag = "BEN_2",
			label = label,
			desiredPos = SPOTS.BEN_2.Pos,
			lookDir = SPOTS.BEN_2.Look,
			camLookDir = SPOTS.BEN_2.CamLook,
			headPart = nil,
		}
	end

	-- 3) Đánh Đầu Boss sau cùng (truyền trực tiếp mainHead để RenderStepped khóa sống)
	if mainGya and mainHum and mainHead then
		local standPos
		if S.stayAtSpotForHead then
			if S.lastUsedSpotPos then
				standPos = S.lastUsedSpotPos
			elseif myPos then
				local d1 = (SPOTS.BEN_1.Pos - myPos).Magnitude
				local d2 = (SPOTS.BEN_2.Pos - myPos).Magnitude
				standPos = (d1 <= d2) and SPOTS.BEN_1.Pos or SPOTS.BEN_2.Pos
			else
				standPos = SPOTS.BEN_2.Pos
			end
		else
			standPos = SPOTS.CENTER_HEAD.Pos
		end

		local headPos = mainHead.Position
		local toHead = Vector3.new(headPos.X - standPos.X, 0, headPos.Z - standPos.Z)
		local flatDir = (toHead.Magnitude > 0.1) and toHead.Unit or Vector3.new(-1, 0, 0)

		return {
			spotTag = "HEAD",
			label = string.format("Đầu Boss Gya (%.0f/%.0f)", mainHum.Health, mainHum.MaxHealth),
			desiredPos = standPos,
			lookDir = flatDir,
			camLookDir = flatDir,
			headPart = mainHead,
		}
	end

	return nil
end

-- =========================================================================
-- 5) SMART HOP SERVER (NHỚ SV + WATCHDOG CHỐNG TREO TELEPORT)
-- =========================================================================
function F.httpGetJson(url)
	local reqFunc = (syn and syn.request) or (http and http.request) or http_request or (fluxus and fluxus.request) or request
	local body = nil
	if type(reqFunc) == "function" then
		local ok, res = pcall(function() return reqFunc({ Url = url, Method = "GET" }) end)
		if ok and res and (res.StatusCode == 200 or res.Success) and res.Body then
			body = res.Body
		end
	end
	if not body then
		local ok, raw = pcall(function() return game:HttpGet(url) end)
		if ok and type(raw) == "string" and #raw > 0 then
			body = raw
		end
	end
	if not body then return nil end
	local okDec, data = pcall(function() return HttpService:JSONDecode(body) end)
	return okDec and data or nil
end

function F.sortServerList(list)
	F.pruneVisitedMap()

	for _, sv in ipairs(list) do
		sv.lastVisited = S.visitedMap[sv.id] or 0
	end

	table.sort(list, function(a, b)
		local aNew = (a.lastVisited == 0)
		local bNew = (b.lastVisited == 0)

		if aNew ~= bNew then
			return aNew
		end

		if not aNew and not bNew then
			if a.lastVisited ~= b.lastVisited then
				return a.lastVisited < b.lastVisited
			end
			return a.ping < b.ping
		end

		if S.hopPriority == 2 then
			if a.ping ~= b.ping then return a.ping < b.ping end
			return a.playing < b.playing
		elseif S.hopPriority == 3 then
			if a.playing ~= b.playing then return a.playing < b.playing end
			return a.ping < b.ping
		else
			local aGood = (a.ping <= S.goodPingThreshold)
			local bGood = (b.ping <= S.goodPingThreshold)
			if aGood ~= bGood then
				return aGood
			end
			if a.playing ~= b.playing then
				return a.playing < b.playing
			end
			return a.ping < b.ping
		end
	end)
end

function F.prefetchServersAsync(forceRefresh)
	local now = os.clock()
	if S.isFetchingServers or S.unloaded then return end
	if not forceRefresh and #S.serverQueue > 0 and (now - S.prefetchedAt) < 25 then
		return
	end

	S.isFetchingServers = true
	task.spawn(function()
		F.pruneVisitedMap()
		local collected = {}
		local seenIds = { [tostring(game.JobId)] = true }
		local unvisitedCount = 0
		local cursor = ""

		for _ = 1, 4 do
			if S.unloaded then break end
			local url = string.format(
				"https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true",
				game.PlaceId
			)
			if cursor ~= "" then
				url = url .. "&cursor=" .. HttpService:UrlEncode(cursor)
			end

			local data = F.httpGetJson(url)
			if not data or type(data.data) ~= "table" then break end

			for _, sv in ipairs(data.data) do
				local id = sv.id and tostring(sv.id) or nil
				local playing = tonumber(sv.playing) or 0
				local maxP = tonumber(sv.maxPlayers) or 0
				local rawPing = tonumber(sv.ping)
				local ping = (rawPing and rawPing > 0) and math.floor(rawPing) or 999

				if id and not seenIds[id] and playing > 0 and playing < maxP then
					seenIds[id] = true
					local lastVis = S.visitedMap[id] or 0
					if lastVis == 0 then
						unvisitedCount += 1
					end
					table.insert(collected, {
						id = id,
						playing = playing,
						maxPlayers = maxP,
						ping = ping,
						lastVisited = lastVis,
					})
				end
			end

			if unvisitedCount >= 25 or not data.nextPageCursor or data.nextPageCursor == "" then
				break
			end

			cursor = data.nextPageCursor
			task.wait(0.08)
		end

		if #collected > 0 then
			F.sortServerList(collected)
			S.serverQueue = collected
			S.prefetchedAt = os.clock()
		end
		S.isFetchingServers = false
	end)
end

function F.tryTeleportNext()
	if S.unloaded then return end

	local nextSv = table.remove(S.serverQueue, 1)
	if not nextSv then
		S.isHopping = false
		S.nextHopRetryAt = os.clock() + 2.0
		F.setStatus("Hết DS server, quét lại sau 2s...")
		return
	end

	local prevVisited = S.visitedMap[nextSv.id] or 0
	F.markServerVisited(nextSv.id)

	local pLabel = (nextSv.ping < 999) and (tostring(nextSv.ping) .. "ms") or "?ms"
	if prevVisited == 0 then
		F.setStatus(string.format("Vào SV mới: %s | %d/%d người...", pLabel, nextSv.playing, nextSv.maxPlayers))
	else
		local minsAgo = math.max(1, math.floor((os.time() - prevVisited) / 60))
		F.setStatus(string.format("Quay vòng SV (%dp trước): %s | %d/%d...", minsAgo, pLabel, nextSv.playing, nextSv.maxPlayers))
	end

	S.hopWatchdogToken += 1
	local watchToken = S.hopWatchdogToken

	local ok = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, nextSv.id, player)
	end)
	if not ok then
		task.delay(0.30, function()
			if not S.unloaded and S.isHopping and watchToken == S.hopWatchdogToken then
				F.tryTeleportNext()
			end
		end)
		return
	end

	-- Watchdog 8s: tránh treo im mãi nếu Roblox drop teleport mà không bắn TeleportInitFailed
	task.delay(8.0, function()
		if not S.unloaded and S.isHopping and watchToken == S.hopWatchdogToken then
			F.setStatus("Teleport quá hạn 8s, chuyển SV kế tiếp...")
			F.tryTeleportNext()
		end
	end)
end

bindConn(TeleportService.TeleportInitFailed, function(plr)
	if S.unloaded or plr ~= player or not S.isHopping then return end
	S.hopWatchdogToken += 1
	local token = S.hopWatchdogToken
	F.setStatus("SV đầy/lỗi, đổi nhanh SV kế tiếp...")
	task.delay(0.30, function()
		if not S.unloaded and S.isHopping and token == S.hopWatchdogToken then
			F.tryTeleportNext()
		end
	end)
end)

function F.startServerHop(isManual)
	local now = os.clock()
	if S.isHopping or S.unloaded then return end
	if not isManual and now < S.nextHopRetryAt then return end

	S.isHopping = true
	S.camLock.active = false
	F.stopHoldingF()

	if #S.serverQueue > 0 and (now - S.prefetchedAt) < 35 then
		F.sortServerList(S.serverQueue)
		F.tryTeleportNext()
		return
	end

	F.setStatus("Đang quét danh sách server...")
	task.spawn(function()
		if not S.isFetchingServers then
			F.prefetchServersAsync(true)
		end

		local waitStart = os.clock()
		while S.isFetchingServers and not S.unloaded and (os.clock() - waitStart) < 5.0 do
			task.wait(0.05)
		end

		if S.unloaded then return end

		if #S.serverQueue == 0 then
			S.isHopping = false
			S.nextHopRetryAt = os.clock() + 2.5
			F.setStatus("API rate-limit / chưa thấy SV, thử lại sau 2.5s...")
			return
		end

		F.sortServerList(S.serverQueue)
		F.tryTeleportNext()
	end)
end

-- =========================================================================
-- 6) NOCLIP AN TOÀN, KHÓA CAMERA RENDERSTEPPED & VÒNG LẶP CHÍNH
-- =========================================================================
function F.setCharacterNoclip(enable)
	local char = player.Character
	if enable then
		if not char then return end
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				if S.noclipSavedCollide[part] == nil then
					S.noclipSavedCollide[part] = part.CanCollide
				end
				part.CanCollide = false
			end
		end
	else
		for part, origCollide in pairs(S.noclipSavedCollide) do
			if part and part.Parent then
				pcall(function() part.CanCollide = origCollide end)
			end
		end
		S.noclipSavedCollide = {}
	end
end

function F.restoreAutoRotate()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.AutoRotate = true
	end
end

function F.clearCamLock()
	S.camLock.active = false
	S.camLock.desiredPos = nil
	S.camLock.camLookDir = nil
	S.camLock.headPart = nil
	S.camLock.lockRootYaw = false
end

function F.resetLifeGearFlags()
	F.stopHoldingF()
	F.clearCamLock()
	if S.noclipActive then
		S.noclipActive = false
		F.setCharacterNoclip(false)
	end
	S.weaponDoneThisLife = false
	S.arataDoneThisLife = false
	S.weaponReadyAt = 0
	S.arataReadyAt = 0
	S.lastEquipTry = 0
	S.lastArataTry = 0
	S.equipAttempts = 0
	S.arataAttempts = 0
	S.arataBaselineTaken = false
	S.preArataVisibleParts = 0
	S.preArataCharChildren = {}
	S.inGameSince = nil
	S.arrivedAtSpotAt = nil
	S.currentSpotTag = nil
	S.firstCastRetryCount = 0
	S.stunSince = nil
	S.wasStunned = false
	S.stunRecoverAt = 0
	S.prevWeaponEquipped = false
end

bindConn(player.CharacterAdded, F.resetLifeGearFlags)

-- KHÓA CAMERA & ĐẦU GYA MƯỢT TRÊN RENDERSTEPPED (ƯU TIÊN SAU CAMERA CONTROLLER)
RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, function()
	if S.unloaded or not S.autoGyaEnabled or not S.lockCamToTarget or not S.camLock.active then
		return
	end

	local cam = getCamera()
	if not cam then return end

	local char = player.Character
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not myRoot or not hum or hum.Health <= 0 then
		return
	end

	local anchorPos = S.camLock.desiredPos or myRoot.Position
	local headPart = S.camLock.headPart

	if headPart and headPart.Parent then
		-- Đọc vị trí đầu Boss trực tiếp ở RenderStepped để bám tuyệt đối không trễ khung hình
		local headPos = headPart.Position
		local toHeadFlat = Vector3.new(headPos.X - anchorPos.X, 0, headPos.Z - anchorPos.Z)
		local camDir = (toHeadFlat.Magnitude > 0.1) and toHeadFlat.Unit or Vector3.new(-1, 0, 0)

		local camPos = anchorPos - camDir * 14 + Vector3.new(0, 5.5, 0)
		local focusPos = Vector3.new(headPos.X, headPos.Y + 1.5, headPos.Z)
		cam.CFrame = CFrame.lookAt(camPos, focusPos)

		if S.camLock.lockRootYaw then
			myRoot.CFrame = CFrame.lookAt(anchorPos, anchorPos + camDir)
		end
	else
		local camDir = S.camLock.camLookDir or Vector3.new(-1, 0, 0)
		local camPos = anchorPos - camDir * 14 + Vector3.new(0, 5.5, 0)
		local focusPos = anchorPos + camDir * 120 + Vector3.new(0, 1.5, 0)
		cam.CFrame = CFrame.lookAt(camPos, focusPos)
	end
end)

function F.stepMainLoop(dt)
	local now = os.clock()

	-- Bước 1: Tự chọn phe CCG
	if F.handleAutoSelectCCG() then
		S.inGameSince = nil
		F.clearCamLock()
		F.stopHoldingF()
		return
	end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")

	if not char or not hum or not myRoot or hum.Health <= 0 then
		if S.arataDoneThisLife or S.weaponDoneThisLife or S.isHoldingF or S.camLock.active then
			F.resetLifeGearFlags()
		end
		if S.autoGyaEnabled then
			F.setStatus("Đang chờ nhân vật hồi sinh...")
		end
		return
	end

	if not S.inGameSince then
		S.inGameSince = now
		if S.autoHopEnabled then
			F.prefetchServersAsync(false)
		end
	end

	local plan = F.computeCombatPlan(myRoot.Position)

	-- Bước 2: Rút vũ khí (1) -> Bật Arata (0)
	F.ensureWeaponAndArataOncePerLife()

	if not S.autoGyaEnabled then
		F.clearCamLock()
		F.stopHoldingF()
		if S.noclipActive then
			S.noclipActive = false
			F.setCharacterNoclip(false)
		end
		F.restoreAutoRotate()
		return
	end

	-- Bước 3: Bay tốc độ 250 tới BEN_1 -> BEN_2 -> Đầu Boss & giữ lì F
	if plan then
		S.gyaWasAlive = true
		S.gyaDiedAt = 0

		local desiredPos = plan.desiredPos
		local lookDir = plan.lookDir
		local toGoal = desiredPos - myRoot.Position
		local dist = toGoal.Magnitude

		local stunTag = (S.wasStunned or S.stunSince ~= nil) and " [Hồi Stun]" or ""
		local tags = (F.isWeaponEquipped() and " [VK]" or "")
			.. ((S.arataDoneThisLife or F.isArataEquipped()) and " [Arata]" or "")
			.. (S.isHoldingF and (" [Giữ " .. S.holdKeyStr .. "]") or "")
			.. stunTag

		if dist > 20 then
			F.clearCamLock()
			F.stopHoldingF()
			S.arrivedAtSpotAt = nil
			S.currentSpotTag = nil
			S.noclipActive = true
			F.setCharacterNoclip(true)
			myRoot.AssemblyLinearVelocity = Vector3.zero
			myRoot.AssemblyAngularVelocity = Vector3.zero
			hum.AutoRotate = false

			local step = math.min(dist, S.flySpeed * dt)
			local nextPos = myRoot.Position + (toGoal.Unit * step)
			myRoot.CFrame = CFrame.lookAt(nextPos, nextPos + lookDir)
			F.setStatus(string.format("Bay tới %s (%.0fm)%s", plan.label, dist, tags))
		elseif dist > 5.5 then
			F.clearCamLock()
			S.noclipActive = true
			F.setCharacterNoclip(true)
			myRoot.AssemblyLinearVelocity = Vector3.zero
			myRoot.AssemblyAngularVelocity = Vector3.zero
			hum.AutoRotate = false

			local step = math.min(dist, S.flySpeed * dt)
			local nextPos = myRoot.Position + (toGoal.Unit * step)
			myRoot.CFrame = CFrame.lookAt(nextPos, nextPos + lookDir)
			F.setStatus(string.format("Vào vị trí %s%s", plan.label, tags))
			if S.isHoldingF then
				F.maintainHoldF(char, hum)
			end
		else
			-- Đáp gọn xuống tọa độ chuẩn & đẩy mục tiêu cho RenderStepped khóa
			if not S.arrivedAtSpotAt or S.currentSpotTag ~= plan.spotTag then
				S.arrivedAtSpotAt = now
				S.currentSpotTag = plan.spotTag
				S.firstCastRetryCount = 0
			end
			if S.noclipActive then
				S.noclipActive = false
				F.setCharacterNoclip(false)
			end

			myRoot.AssemblyLinearVelocity = Vector3.zero
			myRoot.AssemblyAngularVelocity = Vector3.zero
			hum.AutoRotate = false
			myRoot.CFrame = CFrame.lookAt(desiredPos, desiredPos + lookDir)

			local st = hum:GetState()
			if st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Flying then
				pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end)
			end

			S.camLock.active = true
			S.camLock.desiredPos = desiredPos
			S.camLock.camLookDir = plan.camLookDir
			S.camLock.headPart = plan.headPart
			S.camLock.lockRootYaw = (plan.headPart ~= nil)

			F.setStatus(string.format("%s%s", plan.label, tags))
			F.maintainHoldF(char, hum)
		end
	else
		F.clearCamLock()
		F.stopHoldingF()
		S.arrivedAtSpotAt = nil
		S.currentSpotTag = nil
		if S.noclipActive then
			S.noclipActive = false
			F.setCharacterNoclip(false)
		end
		F.restoreAutoRotate()

		if S.gyaWasAlive then
			if S.gyaDiedAt == 0 then
				S.gyaDiedAt = now
				if S.autoHopEnabled then
					F.prefetchServersAsync(true)
				end
			end
			local waitLeft = S.postKillDelay - (now - S.gyaDiedAt)
			if waitLeft > 0 then
				F.setStatus(string.format("Đã hạ Gya! Nhận thưởng & Hop (%.1fs)...", waitLeft))
				return
			elseif S.autoHopEnabled then
				F.startServerHop(false)
				return
			else
				F.setStatus("Gya đã chết. Bật Auto Hop để đổi SV.")
			end
		else
			local elapsed = now - S.inGameSince
			if elapsed < S.noGyaWaitSeconds then
				F.setStatus(string.format("Quét nhanh Gya trong SV (%.1fs)...", S.noGyaWaitSeconds - elapsed))
			elseif S.autoHopEnabled then
				F.startServerHop(false)
			else
				F.setStatus("SV không có Gya (Bật Auto Hop để đổi SV).")
			end
		end
	end
end

bindConn(RunService.Heartbeat, function(dt)
	if S.unloaded then return end
	local ok, err = pcall(F.stepMainLoop, dt)
	if not ok then
		F.setStatus("Lỗi: " .. string.sub(tostring(err), 1, 90))
	end
end)

-- =========================================================================
-- SỰ KIỆN GIAO DIỆN & KÉO THẢ (GẮN QUA bindConn ĐỂ DỌN SẠCH KHI RELOAD)
-- =========================================================================
local function makeDraggable(handle, targetFrame, onClick)
	local dragging, dragInput, dragStart, startPos, moved = false, nil, nil, nil, false
	bindConn(handle.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragInput = input
			dragStart = input.Position
			startPos = targetFrame.Position
			moved = false
		end
	end)
	bindConn(UserInputService.InputChanged, function(input)
		if dragging and input == dragInput and dragStart then
			local delta = input.Position - dragStart
			if delta.Magnitude > 6 then moved = true end
			targetFrame.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
	bindConn(UserInputService.InputEnded, function(input)
		if dragging and (input == dragInput or input.UserInputState == Enum.UserInputState.Cancel) then
			dragging = false
			dragInput = nil
			dragStart = nil
			if not moved and onClick then onClick() end
		end
	end)
end

makeDraggable(UI.header, UI.panel, nil)
makeDraggable(UI.miniBtn, UI.miniBtn, function()
	UI.panel.Visible = true
	UI.miniBtn.Visible = false
end)

bindConn(UI.minBtn.MouseButton1Click, function()
	UI.panel.Visible = false
	UI.miniBtn.Visible = true
end)

bindConn(UI.huntBtn.MouseButton1Click, function()
	S.autoGyaEnabled = not S.autoGyaEnabled
	UI.huntBtn.Text = S.autoGyaEnabled and "Săn Gya: ON" or "Săn Gya: OFF"
	UI.huntBtn.BackgroundColor3 = S.autoGyaEnabled and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(130, 145, 175)
	if not S.autoGyaEnabled then
		F.clearCamLock()
		F.stopHoldingF()
		if S.noclipActive then
			S.noclipActive = false
			F.setCharacterNoclip(false)
		end
		F.restoreAutoRotate()
		F.setStatus("Trạng thái: Đã dừng")
	end
end)

bindConn(UI.autoHopBtn.MouseButton1Click, function()
	S.autoHopEnabled = not S.autoHopEnabled
	UI.autoHopBtn.Text = S.autoHopEnabled and "Auto Hop: ON" or "Auto Hop: OFF"
	UI.autoHopBtn.BackgroundColor3 = S.autoHopEnabled and Color3.fromRGB(210, 75, 55) or Color3.fromRGB(130, 145, 175)
	if S.autoHopEnabled then
		F.prefetchServersAsync(false)
	end
end)

bindConn(UI.ccgBtn.MouseButton1Click, function()
	S.autoSelectCCG = not S.autoSelectCCG
	UI.ccgBtn.Text = S.autoSelectCCG and "Auto CCG: ON" or "Auto CCG: OFF"
	UI.ccgBtn.BackgroundColor3 = S.autoSelectCCG and Color3.fromRGB(30, 110, 230) or Color3.fromRGB(130, 145, 175)
end)

bindConn(UI.equipToggleBtn.MouseButton1Click, function()
	S.autoEquipEnabled = not S.autoEquipEnabled
	UI.equipToggleBtn.Text = S.autoEquipEnabled and "Rút VK: ON" or "Rút VK: OFF"
	UI.equipToggleBtn.BackgroundColor3 = S.autoEquipEnabled and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(130, 145, 175)
	if S.autoEquipEnabled then
		S.weaponDoneThisLife = false
		S.equipAttempts = 0
		S.lastEquipTry = 0
	end
end)

bindConn(UI.arataToggleBtn.MouseButton1Click, function()
	S.autoArataEnabled = not S.autoArataEnabled
	UI.arataToggleBtn.Text = S.autoArataEnabled and "Arata: ON" or "Arata: OFF"
	UI.arataToggleBtn.BackgroundColor3 = S.autoArataEnabled and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(130, 145, 175)
	if S.autoArataEnabled then
		S.arataDoneThisLife = false
		S.arataAttempts = 0
		S.lastArataTry = 0
		S.arataBaselineTaken = false
	end
end)

bindConn(UI.holdFBtn.MouseButton1Click, function()
	S.holdFEnabled = not S.holdFEnabled
	UI.holdFBtn.Text = S.holdFEnabled and ("Giữ lì " .. S.holdKeyStr .. ": ON") or ("Giữ lì " .. S.holdKeyStr .. ": OFF")
	UI.holdFBtn.BackgroundColor3 = S.holdFEnabled and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(130, 145, 175)
	if not S.holdFEnabled then F.stopHoldingF() end
end)

bindConn(UI.weaponKeyBox.FocusLost, function()
	local k = string.upper(UI.weaponKeyBox.Text):gsub("%s+", "")
	S.weaponKeyStr = KEY_MAP[k] and k or "1"
	UI.weaponKeyBox.Text = S.weaponKeyStr
	S.weaponDoneThisLife = false
	S.equipAttempts = 0
	S.lastEquipTry = 0
end)

bindConn(UI.arataKeyBox.FocusLost, function()
	local k = string.upper(UI.arataKeyBox.Text):gsub("%s+", "")
	S.arataKeyStr = KEY_MAP[k] and k or "0"
	UI.arataKeyBox.Text = S.arataKeyStr
	S.arataDoneThisLife = false
	S.arataAttempts = 0
	S.lastArataTry = 0
	S.arataBaselineTaken = false
end)

bindConn(UI.holdKeyBox.FocusLost, function()
	F.stopHoldingF()
	S.knownFAnimId = nil
	local k = string.upper(UI.holdKeyBox.Text):gsub("%s+", "")
	S.holdKeyStr = KEY_MAP[k] and k or "F"
	UI.holdKeyBox.Text = S.holdKeyStr
	UI.holdFBtn.Text = S.holdFEnabled and ("Giữ lì " .. S.holdKeyStr .. ": ON") or ("Giữ lì " .. S.holdKeyStr .. ": OFF")
end)

do
	local hopLabels = {
		[1] = "Hop: Ping ổn + Ít",
		[2] = "Hop: Ping thấp trước",
		[3] = "Hop: Ít người trước",
	}
	local hopColors = {
		[1] = Color3.fromRGB(30, 110, 230),
		[2] = Color3.fromRGB(20, 150, 110),
		[3] = Color3.fromRGB(210, 95, 45),
	}
	bindConn(UI.hopPrefBtn.MouseButton1Click, function()
		S.hopPriority = (S.hopPriority % 3) + 1
		UI.hopPrefBtn.Text = hopLabels[S.hopPriority]
		UI.hopPrefBtn.BackgroundColor3 = hopColors[S.hopPriority]
		if #S.serverQueue > 0 then
			F.sortServerList(S.serverQueue)
		end
	end)
end

bindConn(UI.fixLagBtn.MouseButton1Click, function()
	S.fixLagEnabled = not S.fixLagEnabled
	UI.fixLagBtn.Text = S.fixLagEnabled and "Fix Lag Nhựa: ON" or "Fix Lag Nhựa: OFF"
	UI.fixLagBtn.BackgroundColor3 = S.fixLagEnabled and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(130, 145, 175)
	if S.fixLagEnabled then
		F.applyPlasticFixLag()
	end
end)

bindConn(UI.headModeBtn.MouseButton1Click, function()
	S.stayAtSpotForHead = not S.stayAtSpotForHead
	UI.headModeBtn.Text = S.stayAtSpotForHead and "Đầu: Đứng tại chỗ" or "Đầu: Trượt ra giữa"
	UI.headModeBtn.BackgroundColor3 = S.stayAtSpotForHead and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(30, 110, 230)
end)

bindConn(UI.clearHistoryBtn.MouseButton1Click, function()
	S.visitedMap = { [tostring(game.JobId)] = os.time() }
	F.saveVisitedServers()
	UI.clearHistoryBtn.Text = "Xóa LS SV (1)"
	F.setStatus("Đã xóa lịch sử SV đã ghé.")
	if S.autoHopEnabled then
		F.prefetchServersAsync(true)
	end
end)

bindConn(UI.speedBox.FocusLost, function()
	S.flySpeed = math.clamp(tonumber(UI.speedBox.Text) or 250, 60, 600)
	UI.speedBox.Text = tostring(S.flySpeed)
end)

bindConn(UI.waitBox.FocusLost, function()
	S.noGyaWaitSeconds = math.clamp(tonumber(UI.waitBox.Text) or 2.5, 1.0, 15.0)
	UI.waitBox.Text = tostring(S.noGyaWaitSeconds)
end)

bindConn(UI.revisitBox.FocusLost, function()
	S.revisitMinutes = math.clamp(math.floor(tonumber(UI.revisitBox.Text) or 12), 1, 60)
	UI.revisitBox.Text = tostring(S.revisitMinutes)
	F.saveVisitedServers()
	UI.clearHistoryBtn.Text = string.format("Xóa LS SV (%d)", F.countVisitedServers())
	if #S.serverQueue > 0 then
		F.sortServerList(S.serverQueue)
	end
end)

bindConn(UI.hopNowBtn.MouseButton1Click, function()
	F.startServerHop(true)
end)

-- =========================================================================
-- ĐĂNG KÝ CLEANUP TOÀN CỤC (CHẠY LẠI SCRIPT KHÔNG BỊ CHỒNG LOOP)
-- =========================================================================
env.__M1NT_GYA_CLEANUP = function()
	S.unloaded = true
	pcall(F.clearCamLock)
	pcall(F.stopHoldingF)
	pcall(function() RunService:UnbindFromRenderStep(RENDER_STEP_NAME) end)
	pcall(function() F.setCharacterNoclip(false) end)
	pcall(F.restoreAutoRotate)
	for _, c in ipairs(CONNS) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(CONNS)
	if UI.gui and UI.gui.Parent then
		pcall(function() UI.gui:Destroy() end)
	end
end

-- Khởi chạy
F.loadVisitedServers()
if S.fixLagEnabled then
	F.applyPlasticFixLag()
end
if S.autoHopEnabled then
	F.prefetchServersAsync(true)
end

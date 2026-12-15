local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)

for _, oldName in ipairs({ "RoGhoulHeartExchangeUI", "CG_TimTool_UI", "CG_RemoteTim_UI" }) do
	local oldGui = playerGui:FindFirstChild(oldName)
	if oldGui then oldGui:Destroy() end
end

local clipFunc = setclipboard or toclipboard or set_clipboard or (Clipboard and Clipboard.set)
local unpackArgs = table.unpack or unpack

local NOISY_REMOTES = {
	UpdateCharData = true,
	MousePos = true,
	UpdateMouse = true,
	LookDir = true,
	CameraUpdate = true,
	Ping = true,
	Heartbeat = true,
	SayMessageRequest = true,
}

local MODES = {
	YEN = {
		key = "YEN",
		name = "Yên",
		cost = 4,
		rewardPerTrade = 1000000,
	},
	RC = {
		key = "RC",
		name = "RC",
		cost = 8,
		rewardPerTrade = 200000,
	},
}

local S = {
	cacheFile = "CG_HeartRemoteCache_" .. tostring(game.PlaceId) .. ".json",
	activeRow = "YEN",
	yenHearts = 400,
	rcHearts = 600,
	tradeDelay = 0.15,

	isRunning = false,
	runningMode = nil,
	runToken = 0,
	tradesDone = 0,
	heartsSpent = 0,
	rewardGained = 0,
	noChangeStreak = 0,

	-- Dữ liệu Remote đã học / nạp từ file: { path = {...}, method = "FireServer"|"InvokeServer", args = {...}, argCount = n }
	learned = {
		YEN = nil,
		RC = nil,
	},

	-- Hàng đợi bắt Remote (an toàn, không đụng UI trong __namecall)
	hookReady = false,
	rawQueue = {},
	recentCalls = {},

	-- Tham chiếu chỉ số thực tế trong PlayerFolder
	statObjs = { YEN = nil, RC = nil, HEARTS = nil },
	lastStats = { YEN = nil, RC = nil, HEARTS = nil },
	lastStatScan = 0,
}

-- =========================================================================
-- GIAO DIỆN XANH - TRẮNG (THU GỌN THÀNH NÚT TRÒN NỔI)
-- =========================================================================
local UI = {}

UI.gui = Instance.new("ScreenGui")
UI.gui.Name = "CG_RemoteTim_UI"
UI.gui.ResetOnSpawn = false
UI.gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
UI.gui.IgnoreGuiInset = true
UI.gui.DisplayOrder = 120
UI.gui.Parent = playerGui

UI.miniBtn = Instance.new("TextButton")
UI.miniBtn.Name = "CG_MiniBtn"
UI.miniBtn.Size = UDim2.new(0, 44, 0, 44)
UI.miniBtn.Position = UDim2.new(1, -60, 0.22, 0)
UI.miniBtn.BackgroundColor3 = Color3.fromRGB(30, 110, 230)
UI.miniBtn.Text = "TIM"
UI.miniBtn.TextColor3 = Color3.new(1, 1, 1)
UI.miniBtn.Font = Enum.Font.GothamBold
UI.miniBtn.TextSize = 13
UI.miniBtn.Visible = false
UI.miniBtn.Active = true
UI.miniBtn.ZIndex = 10
UI.miniBtn.Parent = UI.gui
Instance.new("UICorner", UI.miniBtn).CornerRadius = UDim.new(1, 0)

local miniStroke = Instance.new("UIStroke")
miniStroke.Color = Color3.fromRGB(245, 248, 255)
miniStroke.Thickness = 2
miniStroke.Parent = UI.miniBtn

UI.panel = Instance.new("Frame")
UI.panel.Name = "CG_MainPanel"
UI.panel.Size = UDim2.new(0, 336, 0, 256)
UI.panel.Position = UDim2.new(1, -348, 0.04, 0)
UI.panel.BackgroundColor3 = Color3.fromRGB(245, 248, 255)
UI.panel.BorderSizePixel = 0
UI.panel.Active = true
UI.panel.ZIndex = 10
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
UI.header.ZIndex = 11
UI.header.Parent = UI.panel
Instance.new("UICorner", UI.header).CornerRadius = UDim.new(0, 10)

local headerCover = Instance.new("Frame")
headerCover.Size = UDim2.new(1, 0, 0, 10)
headerCover.Position = UDim2.new(0, 0, 1, -10)
headerCover.BackgroundColor3 = Color3.fromRGB(30, 110, 230)
headerCover.BorderSizePixel = 0
headerCover.ZIndex = 11
headerCover.Parent = UI.header

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -68, 1, 0)
titleLbl.Position = UDim2.new(0, 10, 0, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "ĐỔI TIM TỪ XA (KHÔNG BAY - REMOTE)"
titleLbl.TextColor3 = Color3.new(1, 1, 1)
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 11
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.ZIndex = 12
titleLbl.Parent = UI.header

UI.minBtn = Instance.new("TextButton")
UI.minBtn.Size = UDim2.new(0, 24, 0, 20)
UI.minBtn.Position = UDim2.new(1, -56, 0, 5)
UI.minBtn.BackgroundColor3 = Color3.fromRGB(225, 235, 252)
UI.minBtn.Text = "—"
UI.minBtn.TextColor3 = Color3.fromRGB(25, 65, 150)
UI.minBtn.Font = Enum.Font.GothamBold
UI.minBtn.TextSize = 11
UI.minBtn.ZIndex = 12
UI.minBtn.Parent = UI.header
Instance.new("UICorner", UI.minBtn).CornerRadius = UDim.new(0, 5)

UI.closeBtn = Instance.new("TextButton")
UI.closeBtn.Size = UDim2.new(0, 24, 0, 20)
UI.closeBtn.Position = UDim2.new(1, -28, 0, 5)
UI.closeBtn.BackgroundColor3 = Color3.fromRGB(220, 75, 65)
UI.closeBtn.Text = "X"
UI.closeBtn.TextColor3 = Color3.new(1, 1, 1)
UI.closeBtn.Font = Enum.Font.GothamBold
UI.closeBtn.TextSize = 10
UI.closeBtn.ZIndex = 12
UI.closeBtn.Parent = UI.header
Instance.new("UICorner", UI.closeBtn).CornerRadius = UDim.new(0, 5)

-- Thanh hiển thị chỉ số thật (Tim | Yên | RC)
UI.statsLbl = Instance.new("TextLabel")
UI.statsLbl.Size = UDim2.new(1, -16, 0, 20)
UI.statsLbl.Position = UDim2.new(0, 8, 0, 35)
UI.statsLbl.BackgroundColor3 = Color3.fromRGB(225, 236, 253)
UI.statsLbl.Text = "Tim: ? | Yên: ? | RC: ?"
UI.statsLbl.TextColor3 = Color3.fromRGB(20, 60, 145)
UI.statsLbl.Font = Enum.Font.GothamBold
UI.statsLbl.TextSize = 10
UI.statsLbl.ZIndex = 11
UI.statsLbl.Parent = UI.panel
Instance.new("UICorner", UI.statsLbl).CornerRadius = UDim.new(0, 5)

-- Thanh trạng thái Remote & tiến độ đổi
UI.statusLbl = Instance.new("TextLabel")
UI.statusLbl.Size = UDim2.new(1, -16, 0, 28)
UI.statusLbl.Position = UDim2.new(0, 8, 0, 59)
UI.statusLbl.BackgroundColor3 = Color3.fromRGB(235, 242, 255)
UI.statusLbl.Text = "Đang kiểm tra Remote đã lưu..."
UI.statusLbl.TextColor3 = Color3.fromRGB(25, 45, 95)
UI.statusLbl.Font = Enum.Font.GothamBold
UI.statusLbl.TextSize = 10
UI.statusLbl.TextWrapped = true
UI.statusLbl.ZIndex = 11
UI.statusLbl.Parent = UI.panel
Instance.new("UICorner", UI.statusLbl).CornerRadius = UDim.new(0, 6)

local function makeSmallBtn(x, y, w, h, text, bgColor)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, w, 0, h)
	b.Position = UDim2.new(0, x, 0, y)
	b.BackgroundColor3 = bgColor
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 10
	b.ZIndex = 11
	b.Parent = UI.panel
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end

-- Tạo thẻ nhập số Tim & xem ngay số Yên / RC nhận được bên cạnh
local function createExchangeRow(yPos, modeKey, badgeText, defaultHearts)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -16, 0, 44)
	card.Position = UDim2.new(0, 8, 0, yPos)
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	card.BorderSizePixel = 0
	card.ZIndex = 11
	card.Parent = UI.panel
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(190, 210, 240)
	stroke.Thickness = 1.4
	stroke.Parent = card

	local selectBtn = Instance.new("TextButton")
	selectBtn.Size = UDim2.new(0, 38, 0, 28)
	selectBtn.Position = UDim2.new(0, 6, 0, 8)
	selectBtn.BackgroundColor3 = Color3.fromRGB(30, 110, 230)
	selectBtn.Text = badgeText
	selectBtn.TextColor3 = Color3.new(1, 1, 1)
	selectBtn.Font = Enum.Font.GothamBold
	selectBtn.TextSize = 10
	selectBtn.ZIndex = 12
	selectBtn.Parent = card
	Instance.new("UICorner", selectBtn).CornerRadius = UDim.new(0, 6)

	local inputBox = Instance.new("TextBox")
	inputBox.Size = UDim2.new(0, 62, 0, 28)
	inputBox.Position = UDim2.new(0, 48, 0, 8)
	inputBox.BackgroundColor3 = Color3.fromRGB(242, 246, 255)
	inputBox.Text = tostring(defaultHearts)
	inputBox.PlaceholderText = "Số Tim"
	inputBox.TextColor3 = Color3.fromRGB(20, 40, 80)
	inputBox.Font = Enum.Font.GothamBold
	inputBox.TextSize = 11
	inputBox.ClearTextOnFocus = false
	inputBox.ZIndex = 12
	inputBox.Parent = card
	Instance.new("UICorner", inputBox).CornerRadius = UDim.new(0, 6)
	local boxStroke = Instance.new("UIStroke")
	boxStroke.Color = Color3.fromRGB(175, 198, 235)
	boxStroke.Parent = inputBox

	local timTag = Instance.new("TextLabel")
	timTag.Size = UDim2.new(0, 24, 0, 28)
	timTag.Position = UDim2.new(0, 112, 0, 8)
	timTag.BackgroundTransparency = 1
	timTag.Text = "Tim"
	timTag.TextColor3 = Color3.fromRGB(90, 105, 135)
	timTag.Font = Enum.Font.GothamBold
	timTag.TextSize = 10
	timTag.TextXAlignment = Enum.TextXAlignment.Left
	timTag.ZIndex = 12
	timTag.Parent = card

	local resultLbl = Instance.new("TextLabel")
	resultLbl.Size = UDim2.new(0, 114, 0, 34)
	resultLbl.Position = UDim2.new(0, 136, 0, 5)
	resultLbl.BackgroundTransparency = 1
	resultLbl.Text = "→ +0"
	resultLbl.TextColor3 = Color3.fromRGB(15, 135, 90)
	resultLbl.Font = Enum.Font.GothamBold
	resultLbl.TextSize = 11
	resultLbl.TextXAlignment = Enum.TextXAlignment.Left
	resultLbl.TextWrapped = true
	resultLbl.ZIndex = 12
	resultLbl.Parent = card

	local goBtn = Instance.new("TextButton")
	goBtn.Size = UDim2.new(0, 62, 0, 28)
	goBtn.Position = UDim2.new(1, -68, 0, 8)
	goBtn.BackgroundColor3 = Color3.fromRGB(210, 115, 35)
	goBtn.Text = "Chờ học"
	goBtn.TextColor3 = Color3.new(1, 1, 1)
	goBtn.Font = Enum.Font.GothamBold
	goBtn.TextSize = 10
	goBtn.ZIndex = 12
	goBtn.Parent = card
	Instance.new("UICorner", goBtn).CornerRadius = UDim.new(0, 6)

	return {
		modeKey = modeKey,
		card = card,
		stroke = stroke,
		selectBtn = selectBtn,
		inputBox = inputBox,
		resultLbl = resultLbl,
		goBtn = goBtn,
	}
end

UI.yenRow = createExchangeRow(92,  "YEN", "YÊN", S.yenHearts)
UI.rcRow  = createExchangeRow(142, "RC",  "RC",  S.rcHearts)

-- Hàng điền nhanh số Tim
UI.quickLbl = Instance.new("TextLabel")
UI.quickLbl.Size = UDim2.new(0, 62, 0, 24)
UI.quickLbl.Position = UDim2.new(0, 8, 0, 192)
UI.quickLbl.BackgroundTransparency = 1
UI.quickLbl.Text = "Điền (Yên):"
UI.quickLbl.TextColor3 = Color3.fromRGB(35, 55, 95)
UI.quickLbl.Font = Enum.Font.GothamBold
UI.quickLbl.TextSize = 10
UI.quickLbl.TextXAlignment = Enum.TextXAlignment.Left
UI.quickLbl.ZIndex = 11
UI.quickLbl.Parent = UI.panel

UI.q100Btn  = makeSmallBtn(72,  192, 44, 24, "100",    Color3.fromRGB(30, 110, 230))
UI.q400Btn  = makeSmallBtn(120, 192, 44, 24, "400",    Color3.fromRGB(30, 110, 230))
UI.q800Btn  = makeSmallBtn(168, 192, 44, 24, "800",    Color3.fromRGB(30, 110, 230))
UI.q1000Btn = makeSmallBtn(216, 192, 48, 24, "1000",   Color3.fromRGB(30, 110, 230))
UI.qAllBtn  = makeSmallBtn(268, 192, 60, 24, "Tất cả", Color3.fromRGB(210, 115, 35))

-- Hàng dưới: Thử 1 Lần | Học Lại | Copy Remote | Tốc độ
UI.testBtn  = makeSmallBtn(8,   222, 74, 26, "Thử 1 Lần", Color3.fromRGB(30, 110, 230))
UI.resetBtn = makeSmallBtn(86,  222, 62, 26, "Học Lại",   Color3.fromRGB(165, 90, 45))
UI.copyBtn  = makeSmallBtn(152, 222, 78, 26, "Copy Rem",  Color3.fromRGB(95, 115, 160))

local spdLbl = Instance.new("TextLabel")
spdLbl.Size = UDim2.new(0, 44, 0, 26)
spdLbl.Position = UDim2.new(0, 234, 0, 222)
spdLbl.BackgroundTransparency = 1
spdLbl.Text = "Tốc(s):"
spdLbl.TextColor3 = Color3.fromRGB(35, 55, 95)
spdLbl.Font = Enum.Font.GothamMedium
spdLbl.TextSize = 10
spdLbl.TextXAlignment = Enum.TextXAlignment.Left
spdLbl.ZIndex = 11
spdLbl.Parent = UI.panel

UI.delayBox = Instance.new("TextBox")
UI.delayBox.Size = UDim2.new(0, 50, 0, 26)
UI.delayBox.Position = UDim2.new(0, 278, 0, 222)
UI.delayBox.BackgroundColor3 = Color3.new(1, 1, 1)
UI.delayBox.Text = string.format("%.2f", S.tradeDelay)
UI.delayBox.TextColor3 = Color3.fromRGB(20, 40, 80)
UI.delayBox.Font = Enum.Font.GothamBold
UI.delayBox.TextSize = 11
UI.delayBox.ClearTextOnFocus = false
UI.delayBox.ZIndex = 11
UI.delayBox.Parent = UI.panel
Instance.new("UICorner", UI.delayBox).CornerRadius = UDim.new(0, 6)
local dStroke = Instance.new("UIStroke")
dStroke.Color = Color3.fromRGB(180, 200, 235)
dStroke.Parent = UI.delayBox

-- =========================================================================
-- HÀM LOGIC (BẢNG F)
-- =========================================================================
local F = {}

function F.formatReward(n)
	n = math.floor(tonumber(n) or 0)
	if n >= 1000000000 then
		return string.format("%.2fB", n / 1000000000):gsub("%.00B", "B")
	elseif n >= 1000000 then
		local m = n / 1000000
		if math.abs(m - math.floor(m)) < 0.005 then
			return string.format("%dM", math.floor(m))
		end
		return string.format("%.1fM", m)
	elseif n >= 1000 then
		return string.format("%dk", math.floor(n / 1000))
	end
	return tostring(n)
end

function F.formatComma(n)
	local s = tostring(math.floor(tonumber(n) or 0))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return out
end

-- =========================================================================
-- 1) ĐỌC CHỈ SỐ THẬT (TIM, YÊN, RC) TỪ PLAYERFOLDER Ở BẤT CỨ ĐÂU
-- =========================================================================
function F.readNumericValueObj(obj)
	if not obj or not obj.Parent then return nil end
	local ok, raw = pcall(function() return obj.Value end)
	if not ok or raw == nil then return nil end
	if type(raw) == "number" then return raw end
	local cleaned = tostring(raw):gsub("[^%d%.%-]", "")
	return tonumber(cleaned)
end

function F.locatePlayerStatObjects()
	local pf = player:FindFirstChild("PlayerFolder")
	if not pf then return end

	local statsFolder = pf:FindFirstChild("Stats")
	if statsFolder then
		if not S.statObjs.YEN or not S.statObjs.YEN.Parent then
			S.statObjs.YEN = statsFolder:FindFirstChild("Yen")
		end
		if not S.statObjs.RC or not S.statObjs.RC.Parent then
			S.statObjs.RC = statsFolder:FindFirstChild("RC")
		end
		if not S.statObjs.HEARTS or not S.statObjs.HEARTS.Parent then
			S.statObjs.HEARTS = statsFolder:FindFirstChild("Hearts") or statsFolder:FindFirstChild("Heart")
		end
	end

	-- Quét mở rộng trong toàn bộ PlayerFolder nếu Hearts nằm ở nhánh Currency/Misc
	if not S.statObjs.YEN or not S.statObjs.RC or not S.statObjs.HEARTS then
		for _, d in ipairs(pf:GetDescendants()) do
			if d:IsA("ValueBase") then
				local low = string.lower(d.Name)
				if not S.statObjs.YEN and low == "yen" then
					S.statObjs.YEN = d
				elseif not S.statObjs.RC and (low == "rc" or low == "rccells") then
					S.statObjs.RC = d
				elseif not S.statObjs.HEARTS and (low == "hearts" or low == "heart") then
					S.statObjs.HEARTS = d
				end
			end
		end
	end
end

function F.getLiveStats()
	if not S.statObjs.YEN or not S.statObjs.RC or not S.statObjs.HEARTS then
		if (os.clock() - S.lastStatScan) >= 1.5 then
			S.lastStatScan = os.clock()
			F.locatePlayerStatObjects()
		end
	end
	return {
		YEN = F.readNumericValueObj(S.statObjs.YEN),
		RC = F.readNumericValueObj(S.statObjs.RC),
		HEARTS = F.readNumericValueObj(S.statObjs.HEARTS),
	}
end

-- =========================================================================
-- 2) CHUYỂN ĐỔI ĐƯỜNG DẪN REMOTE & THAM SỐ ĐỂ LƯU FILE DÙNG MÃI MÃI
-- =========================================================================
function F.getInstancePathSegments(inst)
	if typeof(inst) ~= "Instance" then return nil end
	local segs = {}
	local curr = inst
	while curr and curr ~= game do
		table.insert(segs, 1, curr.Name)
		curr = curr.Parent
	end
	return (#segs > 0) and segs or nil
end

function F.resolvePathSegments(segs)
	if type(segs) ~= "table" or #segs == 0 then return nil end
	local okS, curr = pcall(function() return game:GetService(segs[1]) end)
	if not okS or not curr then
		curr = game:FindFirstChild(segs[1])
	end
	if not curr then return nil end

	for i = 2, #segs do
		curr = curr:FindFirstChild(segs[i])
		if not curr then return nil end
	end
	return curr
end

function F.encodeArg(v, depth)
	depth = depth or 0
	local t = typeof(v)
	if t == "string" or t == "number" or t == "boolean" then
		return { t = t, v = v }
	elseif t == "nil" then
		return { t = "nil" }
	elseif t == "Instance" then
		return { t = "Instance", path = F.getInstancePathSegments(v) }
	elseif t == "table" and depth < 3 then
		local out = {}
		for k, val in pairs(v) do
			if type(k) == "string" or type(k) == "number" then
				out[tostring(k)] = F.encodeArg(val, depth + 1)
			end
		end
		return { t = "table", v = out }
	end
	return { t = "nil" }
end

function F.decodeArg(node)
	if type(node) ~= "table" then return node end
	if node.t == "string" or node.t == "number" or node.t == "boolean" then
		return node.v
	elseif node.t == "Instance" then
		return F.resolvePathSegments(node.path)
	elseif node.t == "table" and type(node.v) == "table" then
		local out = {}
		for k, val in pairs(node.v) do
			local numK = tonumber(k)
			out[numK or k] = F.decodeArg(val)
		end
		return out
	end
	return nil
end

function F.encodeArgsList(args, count)
	local out = {}
	for i = 1, count do
		out[i] = F.encodeArg(args[i], 0)
	end
	return out
end

function F.decodeArgsList(encodedList, count)
	local out = {}
	for i = 1, (count or #encodedList) do
		out[i] = F.decodeArg(encodedList[i])
	end
	return out
end

function F.saveCacheToFile()
	if type(writefile) ~= "function" then return end
	local payload = {
		YEN = S.learned.YEN,
		RC = S.learned.RC,
		yenReward = MODES.YEN.rewardPerTrade,
		rcReward = MODES.RC.rewardPerTrade,
	}
	pcall(function()
		writefile(S.cacheFile, HttpService:JSONEncode(payload))
	end)
end

function F.loadCacheFromFile()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
	local okE, exists = pcall(isfile, S.cacheFile)
	if not okE or not exists then return end
	local okR, raw = pcall(readfile, S.cacheFile)
	if not okR or type(raw) ~= "string" or #raw == 0 then return end
	local okD, data = pcall(function() return HttpService:JSONDecode(raw) end)
	if not okD or type(data) ~= "table" then return end

	if type(data.YEN) == "table" and type(data.YEN.path) == "table" then
		S.learned.YEN = data.YEN
	end
	if type(data.RC) == "table" and type(data.RC.path) == "table" then
		S.learned.RC = data.RC
	end
	if tonumber(data.yenReward) and tonumber(data.yenReward) >= 10000 then
		MODES.YEN.rewardPerTrade = tonumber(data.yenReward)
	end
	if tonumber(data.rcReward) and tonumber(data.rcReward) >= 10000 then
		MODES.RC.rewardPerTrade = tonumber(data.rcReward)
	end
end

-- =========================================================================
-- 3) HOOK __namecall AN TOÀN ĐỂ TỰ HỌC ĐÚNG REMOTE KHI ĐỔI 1 LẦN
-- =========================================================================
if hookmetamethod and getnamecallmethod then
	local okHook = pcall(function()
		local oldNamecall
		oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
			if typeof(self) == "Instance" then
				local method = getnamecallmethod()
				if method == "FireServer" or method == "InvokeServer" then
					local isFromExploit = checkcaller and checkcaller() or false
					if not isFromExploit and not NOISY_REMOTES[self.Name] then
						if not S.learned.YEN or not S.learned.RC then
							table.insert(S.rawQueue, {
								inst = self,
								method = method,
								args = { ... },
								argCount = select("#", ...),
								t = os.clock(),
							})
						end
					end
				end
			end
			return oldNamecall(self, ...)
		end)
	end)
	S.hookReady = okHook
end

function F.pickBestRecentCall(now)
	-- Ưu tiên Remote nằm trong ReplicatedStorage gần thời điểm chỉ số tăng nhất (trong vòng 2.0s)
	for i = #S.recentCalls, 1, -1 do
		local c = S.recentCalls[i]
		if (now - c.t) <= 2.0 and c.inst and c.inst.Parent then
			if c.inst:IsDescendantOf(ReplicatedStorage) then
				return c
			end
		end
	end
	for i = #S.recentCalls, 1, -1 do
		local c = S.recentCalls[i]
		if (now - c.t) <= 2.0 and c.inst and c.inst.Parent then
			return c
		end
	end
	return nil
end

function F.tryLearnRemoteFromStatDelta(now, curStats)
	-- Xử lý hàng đợi cuộc gọi Remote vừa bắt được
	while #S.rawQueue > 0 do
		local item = table.remove(S.rawQueue, 1)
		table.insert(S.recentCalls, item)
		if #S.recentCalls > 25 then
			table.remove(S.recentCalls, 1)
		end
	end

	-- Xóa các cuộc gọi cũ quá 3 giây
	while #S.recentCalls > 0 and (now - S.recentCalls[1].t) > 3.0 do
		table.remove(S.recentCalls, 1)
	end

	-- 1) Phát hiện Yên vừa tăng mạnh (>= 500,000 Yên) -> Lưu ngay làm Remote YÊN
	if not S.learned.YEN and S.lastStats.YEN and curStats.YEN then
		local yenGain = curStats.YEN - S.lastStats.YEN
		if yenGain >= 500000 then
			local call = F.pickBestRecentCall(now)
			if call then
				local segs = F.getInstancePathSegments(call.inst)
				if segs then
					S.learned.YEN = {
						path = segs,
						method = call.method,
						args = F.encodeArgsList(call.args, call.argCount),
						argCount = call.argCount,
					}
					MODES.YEN.rewardPerTrade = yenGain
					F.saveCacheToFile()
					F.refreshGoButtons()
					F.refreshAllPreviews()
					UI.statusLbl.Text = "Đã tự học xong Remote YÊN! Từ giờ đổi ở bất cứ đâu!"
				end
			end
		end
	end

	-- 2) Phát hiện RC vừa tăng mạnh (>= 50,000 RC) -> Lưu ngay làm Remote RC
	if not S.learned.RC and S.lastStats.RC and curStats.RC then
		local rcGain = curStats.RC - S.lastStats.RC
		if rcGain >= 50000 then
			local call = F.pickBestRecentCall(now)
			if call then
				local segs = F.getInstancePathSegments(call.inst)
				if segs then
					S.learned.RC = {
						path = segs,
						method = call.method,
						args = F.encodeArgsList(call.args, call.argCount),
						argCount = call.argCount,
					}
					MODES.RC.rewardPerTrade = rcGain
					F.saveCacheToFile()
					F.refreshGoButtons()
					F.refreshAllPreviews()
					UI.statusLbl.Text = "Đã tự học xong Remote RC! Từ giờ đổi ở bất cứ đâu!"
				end
			end
		end
	end
end

-- =========================================================================
-- 4) GỌI THẲNG REMOTE ĐỔI TIM TỪ BẤT CỨ ĐÂU (KHÔNG BAY, KHÔNG CLICK UI)
-- =========================================================================
function F.invokeLearnedRemote(modeKey)
	local rec = S.learned[modeKey]
	if not rec then return false, "Chưa học Remote" end

	local remote = F.resolvePathSegments(rec.path)
	if not remote then
		return false, "Không tìm thấy Remote trong game"
	end

	local decoded = F.decodeArgsList(rec.args, rec.argCount)
	local ok, err = pcall(function()
		if rec.method == "InvokeServer" and remote:IsA("RemoteFunction") then
			remote:InvokeServer(unpackArgs(decoded, 1, rec.argCount))
		elseif remote:IsA("RemoteEvent") then
			remote:FireServer(unpackArgs(decoded, 1, rec.argCount))
		elseif remote:IsA("RemoteFunction") then
			remote:InvokeServer(unpackArgs(decoded, 1, rec.argCount))
		end
	end)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

-- =========================================================================
-- 5) CẬP NHẬT GIAO DIỆN PREVIEW & CHẠY / DỪNG ĐỔI
-- =========================================================================
function F.updateRowPreview(rowUi, modeKey, inputHearts)
	local m = MODES[modeKey]
	local hearts = math.max(0, math.floor(tonumber(inputHearts) or 0))
	local trades = math.floor(hearts / m.cost)
	local actualHearts = trades * m.cost
	local totalReward = trades * m.rewardPerTrade

	if trades <= 0 then
		rowUi.resultLbl.Text = string.format("Cần ≥ %d Tim", m.cost)
		rowUi.resultLbl.TextColor3 = Color3.fromRGB(190, 95, 35)
	elseif actualHearts < hearts then
		rowUi.resultLbl.Text = string.format("→ +%s %s\n(dùng %d Tim)", F.formatReward(totalReward), m.name, actualHearts)
		rowUi.resultLbl.TextColor3 = Color3.fromRGB(15, 135, 90)
	else
		rowUi.resultLbl.Text = string.format("→ +%s %s\n(%d lần)", F.formatReward(totalReward), m.name, trades)
		rowUi.resultLbl.TextColor3 = Color3.fromRGB(15, 135, 90)
	end
end

function F.refreshGoButtons()
	local function styleRowBtn(rowUi, modeKey)
		if S.isRunning and S.runningMode == modeKey then
			rowUi.goBtn.Text = "Dừng"
			rowUi.goBtn.BackgroundColor3 = Color3.fromRGB(210, 65, 55)
		elseif S.learned[modeKey] then
			rowUi.goBtn.Text = "Đổi"
			rowUi.goBtn.BackgroundColor3 = Color3.fromRGB(20, 150, 110)
		else
			rowUi.goBtn.Text = "Chờ học"
			rowUi.goBtn.BackgroundColor3 = Color3.fromRGB(210, 115, 35)
		end
	end
	styleRowBtn(UI.yenRow, "YEN")
	styleRowBtn(UI.rcRow, "RC")
end

function F.refreshAllPreviews()
	F.updateRowPreview(UI.yenRow, "YEN", S.yenHearts)
	F.updateRowPreview(UI.rcRow, "RC", S.rcHearts)

	UI.yenRow.stroke.Color = (S.activeRow == "YEN") and Color3.fromRGB(30, 110, 230) or Color3.fromRGB(205, 218, 240)
	UI.rcRow.stroke.Color = (S.activeRow == "RC") and Color3.fromRGB(30, 110, 230) or Color3.fromRGB(205, 218, 240)
	UI.yenRow.selectBtn.BackgroundColor3 = (S.activeRow == "YEN") and Color3.fromRGB(30, 110, 230) or Color3.fromRGB(130, 145, 175)
	UI.rcRow.selectBtn.BackgroundColor3 = (S.activeRow == "RC") and Color3.fromRGB(30, 110, 230) or Color3.fromRGB(130, 145, 175)
	UI.quickLbl.Text = (S.activeRow == "YEN") and "Điền (Yên):" or "Điền (RC):"
end

function F.setRowHearts(modeKey, heartsVal)
	local clean = math.clamp(math.floor(tonumber(heartsVal) or 0), 0, 9999999)
	if modeKey == "YEN" then
		S.yenHearts = clean
		UI.yenRow.inputBox.Text = tostring(clean)
	else
		S.rcHearts = clean
		UI.rcRow.inputBox.Text = tostring(clean)
	end
	F.refreshAllPreviews()
end

function F.stopExchange(reasonMsg)
	S.isRunning = false
	S.runningMode = nil
	S.runToken += 1
	F.refreshGoButtons()
	if reasonMsg then
		UI.statusLbl.Text = reasonMsg
	end
end

function F.startExchange(modeKey, singleTest)
	if S.isRunning then
		local wasSame = (S.runningMode == modeKey)
		F.stopExchange("Đã dừng đổi.")
		if wasSame then return end
	end

	S.activeRow = modeKey
	F.refreshAllPreviews()

	local m = MODES[modeKey]
	if not S.learned[modeKey] then
		UI.statusLbl.Text = string.format(
			"Chưa học Remote %s -> Hãy tự nhấp đúp đổi %s 1 lần ở bảng game để lưu vĩnh viễn!",
			m.name, m.name
		)
		return
	end

	local desiredHearts = singleTest and m.cost or ((modeKey == "YEN") and S.yenHearts or S.rcHearts)
	local goalTrades = math.floor(desiredHearts / m.cost)
	local goalHearts = goalTrades * m.cost

	if goalTrades <= 0 then
		UI.statusLbl.Text = string.format("Cần nhập ít nhất %d Tim để đổi %s!", m.cost, m.name)
		return
	end

	local stNow = F.getLiveStats()
	if stNow.HEARTS and stNow.HEARTS < m.cost then
		UI.statusLbl.Text = string.format("Không đủ Tim (hiện có %s Tim)!", F.formatComma(stNow.HEARTS))
		return
	end

	S.isRunning = true
	S.runningMode = modeKey
	S.runToken += 1
	local myToken = S.runToken
	S.tradesDone = 0
	S.heartsSpent = 0
	S.rewardGained = 0
	S.noChangeStreak = 0
	F.refreshGoButtons()

	task.spawn(function()
		while S.isRunning and S.runToken == myToken do
			local before = F.getLiveStats()
			if before.HEARTS and before.HEARTS < m.cost then
				F.stopExchange(string.format(
					"Hết Tim! Đã đổi %s Tim → +%s %s",
					F.formatComma(S.heartsSpent), F.formatReward(S.rewardGained), m.name
				))
				return
			end

			local okCall, errMsg = F.invokeLearnedRemote(modeKey)
			if not okCall then
				F.stopExchange("Lỗi gọi Remote: " .. string.sub(tostring(errMsg), 1, 60))
				return
			end

			task.wait(S.tradeDelay)
			if not S.isRunning or S.runToken ~= myToken then return end

			local after = F.getLiveStats()
			local rewardDelta = 0
			if modeKey == "YEN" and before.YEN and after.YEN then
				rewardDelta = math.max(0, after.YEN - before.YEN)
			elseif modeKey == "RC" and before.RC and after.RC then
				rewardDelta = math.max(0, after.RC - before.RC)
			end

			local heartDelta = (before.HEARTS and after.HEARTS) and math.max(0, before.HEARTS - after.HEARTS) or 0

			if rewardDelta > 0 or heartDelta > 0 then
				S.noChangeStreak = 0
				local counted = (heartDelta > 0) and math.max(1, math.floor(heartDelta / m.cost + 0.5)) or 1
				S.tradesDone += counted
				S.heartsSpent += (heartDelta > 0) and heartDelta or m.cost
				S.rewardGained += (rewardDelta > 0) and rewardDelta or m.rewardPerTrade
			else
				S.noChangeStreak += 1
				if S.noChangeStreak >= 6 then
					F.stopExchange(string.format(
						"Tự dừng (chỉ số không đổi sau 6 nhịp - có thể hết Tim/lag) | +%s %s",
						F.formatReward(S.rewardGained), m.name
					))
					return
				end
			end

			local hShow = after.HEARTS and F.formatComma(after.HEARTS) or "?"
			UI.statusLbl.Text = string.format(
				"Đổi %s (Remote): %s/%s Tim (+%s) | Còn: %s",
				m.name, F.formatComma(S.heartsSpent), F.formatComma(goalHearts),
				F.formatReward(S.rewardGained), hShow
			)

			if S.tradesDone >= goalTrades or S.heartsSpent >= goalHearts then
				F.stopExchange(string.format(
					"Xong! Đổi %s Tim → +%s %s | Còn: %s Tim",
					F.formatComma(S.heartsSpent), F.formatReward(S.rewardGained), m.name, hShow
				))
				return
			end
		end
	end)
end

-- =========================================================================
-- 6) COPY REMOTE ĐÃ HỌC / QUÉT REMOTE TRONG REPLICATEDSTORAGE
-- =========================================================================
function F.copyRemoteInfo()
	local lines = {
		"=== REMOTE ĐỔI TIM RO-GHOUL ===",
		"Hook Ready: " .. tostring(S.hookReady),
		"YEN: " .. (S.learned.YEN and HttpService:JSONEncode(S.learned.YEN) or "CHUA_HOC"),
		"RC: " .. (S.learned.RC and HttpService:JSONEncode(S.learned.RC) or "CHUA_HOC"),
	}

	local remFound = {}
	for _, d in ipairs(ReplicatedStorage:GetDescendants()) do
		if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
			local low = string.lower(d:GetFullName())
			if string.find(low, "heart", 1, true) or string.find(low, "exchange", 1, true)
				or string.find(low, "trade", 1, true) or string.find(low, "shop", 1, true)
				or string.find(low, "yen", 1, true) or string.find(low, "rc", 1, true) then
				table.insert(remFound, d.ClassName .. ": " .. d:GetFullName())
			end
		end
	end
	if #remFound > 0 then
		table.insert(lines, "--- Remotes liên quan ---")
		for i = 1, math.min(#remFound, 15) do
			table.insert(lines, "  " .. remFound[i])
		end
	end

	local report = table.concat(lines, "\n")
	if clipFunc and pcall(clipFunc, report) then
		UI.statusLbl.Text = "Đã copy thông tin Remote vào Clipboard!"
	else
		UI.statusLbl.Text = "Executor thiếu hàm setclipboard!"
	end
end

-- =========================================================================
-- 7) VÒNG LẶP CẬP NHẬT CHỈ SỐ & TỰ HỌC REMOTE
-- =========================================================================
local lastUiRefresh = 0

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local cur = F.getLiveStats()

	if not S.isRunning then
		F.tryLearnRemoteFromStatDelta(now, cur)
	end

	S.lastStats.YEN = cur.YEN
	S.lastStats.RC = cur.RC
	S.lastStats.HEARTS = cur.HEARTS

	if (now - lastUiRefresh) >= 0.35 then
		lastUiRefresh = now
		local hTxt = cur.HEARTS and F.formatComma(cur.HEARTS) or "?"
		local yTxt = cur.YEN and F.formatReward(cur.YEN) or "?"
		local rTxt = cur.RC and F.formatReward(cur.RC) or "?"
		UI.statsLbl.Text = string.format("Tim: %s  |  Yên: %s  |  RC: %s", hTxt, yTxt, rTxt)

		if not S.isRunning then
			local hasY = S.learned.YEN ~= nil
			local hasR = S.learned.RC ~= nil
			if hasY and hasR then
				if string.find(UI.statusLbl.Text, "Đang kiểm tra", 1, true) then
					UI.statusLbl.Text = "Sẵn sàng! Đổi Yên & RC từ bất cứ đâu (không cần bay)."
				end
			elseif not S.hookReady then
				UI.statusLbl.Text = "Executor thiếu hookmetamethod -> Bấm [Copy Rem] gửi tôi!"
			elseif string.find(UI.statusLbl.Text, "Đang kiểm tra", 1, true) then
				UI.statusLbl.Text = "Chưa có Remote -> Nhấp đúp đổi tay 1 lần Yên & 1 lần RC để tự lưu!"
			end
		end
	end
end)

-- =========================================================================
-- 8) SỰ KIỆN NHẬP LIỆU, NÚT & KÉO THẢ
-- =========================================================================
local function makeDraggable(handle, targetFrame, onClick)
	local dragging, dragInput, dragStart, startPos, moved = false, nil, nil, nil, false
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragInput = input
			dragStart = input.Position
			startPos = targetFrame.Position
			moved = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput and dragStart then
			local delta = input.Position - dragStart
			if delta.Magnitude > 6 then moved = true end
			targetFrame.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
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

UI.minBtn.MouseButton1Click:Connect(function()
	UI.panel.Visible = false
	UI.miniBtn.Visible = true
end)

UI.closeBtn.MouseButton1Click:Connect(function()
	F.stopExchange(nil)
	UI.gui:Destroy()
end)

local function bindRowEvents(rowUi, modeKey)
	rowUi.selectBtn.MouseButton1Click:Connect(function()
		S.activeRow = modeKey
		F.refreshAllPreviews()
	end)

	rowUi.inputBox.Focused:Connect(function()
		S.activeRow = modeKey
		F.refreshAllPreviews()
	end)

	rowUi.inputBox:GetPropertyChangedSignal("Text"):Connect(function()
		local digits = (rowUi.inputBox.Text or ""):gsub("[^%d]", "")
		local val = tonumber(digits) or 0
		if modeKey == "YEN" then
			S.yenHearts = val
		else
			S.rcHearts = val
		end
		F.updateRowPreview(rowUi, modeKey, val)
	end)

	rowUi.inputBox.FocusLost:Connect(function()
		local digits = (rowUi.inputBox.Text or ""):gsub("[^%d]", "")
		F.setRowHearts(modeKey, tonumber(digits) or 0)
	end)

	rowUi.goBtn.MouseButton1Click:Connect(function()
		F.startExchange(modeKey, false)
	end)
end

bindRowEvents(UI.yenRow, "YEN")
bindRowEvents(UI.rcRow, "RC")

UI.q100Btn.MouseButton1Click:Connect(function() F.setRowHearts(S.activeRow, 100) end)
UI.q400Btn.MouseButton1Click:Connect(function() F.setRowHearts(S.activeRow, 400) end)
UI.q800Btn.MouseButton1Click:Connect(function() F.setRowHearts(S.activeRow, 800) end)
UI.q1000Btn.MouseButton1Click:Connect(function() F.setRowHearts(S.activeRow, 1000) end)

UI.qAllBtn.MouseButton1Click:Connect(function()
	local st = F.getLiveStats()
	if not st.HEARTS then
		UI.statusLbl.Text = "Chưa đọc được số Tim trong PlayerFolder, hãy nhập tay!"
		return
	end
	local cost = MODES[S.activeRow].cost
	local usable = math.floor(st.HEARTS / cost) * cost
	F.setRowHearts(S.activeRow, usable)
end)

UI.testBtn.MouseButton1Click:Connect(function()
	F.startExchange(S.activeRow, true)
end)

UI.resetBtn.MouseButton1Click:Connect(function()
	F.stopExchange(nil)
	S.learned[S.activeRow] = nil
	F.saveCacheToFile()
	F.refreshGoButtons()
	UI.statusLbl.Text = "Đã xóa Remote " .. MODES[S.activeRow].name .. " -> Hãy đổi tay 1 lần để học lại."
end)

UI.copyBtn.MouseButton1Click:Connect(function()
	F.copyRemoteInfo()
end)

UI.delayBox.FocusLost:Connect(function()
	S.tradeDelay = math.clamp(tonumber(UI.delayBox.Text) or 0.15, 0.05, 2.0)
	UI.delayBox.Text = string.format("%.2f", S.tradeDelay)
end)

F.loadCacheFromFile()
F.locatePlayerStatObjects()
F.refreshGoButtons()
F.refreshAllPreviews()
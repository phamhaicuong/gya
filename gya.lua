if not game:IsLoaded() then
	game.Loaded:Wait()
end

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil

local player = Players.LocalPlayer
local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 15)
local camera = workspace.CurrentCamera

local oldGui = playerGui:FindFirstChild("StandaloneGyaHunterUI")
if oldGui then oldGui:Destroy() end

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
	-- Bật sẵn toàn bộ tự động (Chế độ PC)
	autoGyaEnabled = true,
	autoHopEnabled = true,
	autoSelectCCG = true,
	autoEquipEnabled = true,
	autoMaskEnabled = true,
	holdFEnabled = true,
	lockCamToTarget = true,

	-- Phím PC chuẩn Ro-Ghoul: 1 = Vũ khí, M = Mặt nạ, F = Giữ lì
	weaponKeyStr = "1",
	maskKeyStr = "M",
	holdKeyStr = "F",

	-- Vị trí đứng trên đường thẳng 2 cục thịt + Xịch sang ngang
	pairMode = 1,          -- 1 = (FL-BL) rồi (FR-BR) | 2 = (FL-FR) rồi (BL-BR)
	sidePref = 2,          -- 2 = Mặt Sau (BL/BR) [Mặc định] | 3 = Mặt Trước (FL/FR)
	standDist = 95,        -- Khoảng đứng xa lùi ra trên đường thẳng (25 -> 260 stud)
	sideOffset = 0,        -- Độ xịch sang ngang vuông góc đường thẳng (-80 -> +80 stud)
	stayAtSpotForHead = true, -- Đứng yên vị trí cặp cuối để đánh đầu Boss (hoặc trượt vào tâm)
	flySpeed = 280,

	lastKnownSacPos = {},
	cachedLineSpots = {},
	lastPairSpot = nil,
	lastPairDirOut = Vector3.new(1, 0, 0),

	-- Trạng thái giữ lì F (không ngắt khi chồi dưới đất, chỉ giữ lại khi phun mồm làm ngắt chiêu)
	isHoldingF = false,
	isRepressingF = false,
	fPressTime = 0,
	arrivedAtSpotAt = nil,
	idleAnimIds = {},
	knownFAnimId = nil,
	activeFAnimId = nil,
	candidateFAnimId = nil,
	candidateFAnimSince = nil,
	fAnimSeenThisHold = false,
	fAnimLostAt = nil,
	heavyStunSince = nil,
	wasHeavyStunned = false,
	heavyStunRecoverAt = 0,
	prevWeaponEquipped = false,

	-- Rút vũ khí & Đeo mặt nạ (cùng cơ chế thử lại có kiểm tra trạng thái, xong là khóa đến khi chết)
	weaponDoneThisLife = false,
	maskDoneThisLife = false,
	lastEquipTry = 0,
	lastMaskTry = 0,
	equipAttempts = 0,
	maskAttempts = 0,
	maskBaselineTaken = false,
	preMaskHeadParts = 0,
	preMaskBillboardText = "",
	preMaskCharChildren = {},

	-- Chọn phe CCG
	isInvokingTeam = false,
	lastTeamTry = 0,
	teamTryCount = 0,

	-- Thời gian chờ & Hop Server
	inGameSince = nil,
	noGyaWaitSeconds = 6.0,
	postKillDelay = 3.5,
	gyaWasAlive = false,
	gyaDiedAt = 0,
	isHopping = false,
	nextHopRetryAt = 0,
	visitedJobs = { [game.JobId] = true },
	serverQueue = {},

	noclipActive = false,
}

-- =========================================================================
-- GIAO DIỆN XANH - TRẮNG (THU GỌN THÀNH NÚT TRÒN NỔI)
-- =========================================================================
local gui = Instance.new("ScreenGui")
gui.Name = "StandaloneGyaHunterUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.IgnoreGuiInset = true
gui.DisplayOrder = 80
gui.Parent = playerGui

local miniBtn = Instance.new("TextButton")
miniBtn.Name = "MiniGyaIcon"
miniBtn.Size = UDim2.new(0, 44, 0, 44)
miniBtn.Position = UDim2.new(0, 14, 0.36, 0)
miniBtn.BackgroundColor3 = Color3.fromRGB(30, 110, 230)
miniBtn.Text = "GYA"
miniBtn.TextColor3 = Color3.new(1, 1, 1)
miniBtn.Font = Enum.Font.GothamBold
miniBtn.TextSize = 13
miniBtn.Visible = false
miniBtn.Active = true
miniBtn.Parent = gui
Instance.new("UICorner", miniBtn).CornerRadius = UDim.new(1, 0)

local miniStroke = Instance.new("UIStroke")
miniStroke.Color = Color3.fromRGB(245, 248, 255)
miniStroke.Thickness = 2
miniStroke.Parent = miniBtn

local panel = Instance.new("Frame")
panel.Name = "GyaHunterPanel"
panel.Size = UDim2.new(0, 318, 0, 297)
panel.Position = UDim2.new(0, 14, 0.18, 0)
panel.BackgroundColor3 = Color3.fromRGB(245, 248, 255)
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(30, 110, 230)
panelStroke.Thickness = 1.5
panelStroke.Parent = panel

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 30)
header.BackgroundColor3 = Color3.fromRGB(30, 110, 230)
header.BorderSizePixel = 0
header.Active = true
header.Parent = panel
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

local headerCover = Instance.new("Frame")
headerCover.Size = UDim2.new(1, 0, 0, 10)
headerCover.Position = UDim2.new(0, 0, 1, -10)
headerCover.BackgroundColor3 = Color3.fromRGB(30, 110, 230)
headerCover.BorderSizePixel = 0
headerCover.Parent = header

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -44, 1, 0)
titleLbl.Position = UDim2.new(0, 10, 0, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "AUTO GYA PC (XA + XỊCH NGANG + MASK)"
titleLbl.TextColor3 = Color3.new(1, 1, 1)
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 11
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = header

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.new(0, 24, 0, 20)
minBtn.Position = UDim2.new(1, -30, 0, 5)
minBtn.BackgroundColor3 = Color3.fromRGB(225, 235, 252)
minBtn.Text = "—"
minBtn.TextColor3 = Color3.fromRGB(25, 65, 150)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 11
minBtn.Parent = header
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 5)

local gyaRadarLbl = Instance.new("TextLabel")
gyaRadarLbl.Size = UDim2.new(1, -16, 0, 22)
gyaRadarLbl.Position = UDim2.new(0, 8, 0, 35)
gyaRadarLbl.BackgroundColor3 = Color3.fromRGB(225, 235, 252)
gyaRadarLbl.Text = "Radar Gya: Đang chờ vào map..."
gyaRadarLbl.TextColor3 = Color3.fromRGB(25, 65, 150)
gyaRadarLbl.Font = Enum.Font.GothamBold
gyaRadarLbl.TextSize = 10
gyaRadarLbl.Parent = panel
Instance.new("UICorner", gyaRadarLbl).CornerRadius = UDim.new(0, 6)

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(1, -16, 0, 32)
statusLbl.Position = UDim2.new(0, 8, 0, 61)
statusLbl.BackgroundColor3 = Color3.fromRGB(235, 241, 252)
statusLbl.Text = "Đang kiểm tra phe CCG..."
statusLbl.TextColor3 = Color3.fromRGB(25, 45, 95)
statusLbl.Font = Enum.Font.GothamBold
statusLbl.TextSize = 10
statusLbl.TextWrapped = true
statusLbl.Parent = panel
Instance.new("UICorner", statusLbl).CornerRadius = UDim.new(0, 6)

local function makeBtn(x, y, w, h, text, bgColor, textColor)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, w, 0, h)
	b.Position = UDim2.new(0, x, 0, y)
	b.BackgroundColor3 = bgColor
	b.Text = text
	b.TextColor3 = textColor or Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 10
	b.Parent = panel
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
	box.Parent = panel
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
	l.Parent = panel
	return l
end

-- Hàng 1: Săn Gya | Auto Hop | Auto CCG
local huntBtn    = makeBtn(8,   99, 98, 26, "Săn Gya: ON",  Color3.fromRGB(20, 150, 110))
local autoHopBtn = makeBtn(110, 99, 98, 26, "Auto Hop: ON", Color3.fromRGB(210, 75, 55))
local ccgBtn     = makeBtn(212, 99, 98, 26, "Auto CCG: ON", Color3.fromRGB(30, 110, 230))

-- Hàng 2: Rút VK | Auto Mask | Giữ lì F
local equipToggleBtn = makeBtn(8,   131, 98, 26, "Rút VK: ON",   Color3.fromRGB(20, 150, 110))
local maskToggleBtn  = makeBtn(110, 131, 98, 26, "Mask: ON",     Color3.fromRGB(20, 150, 110))
local holdFBtn       = makeBtn(212, 131, 98, 26, "Giữ lì F: ON", Color3.fromRGB(20, 150, 110))

-- Hàng 3: Phím PC (VK: 1 | Mask: M | Giữ lì: F)
makeMiniLabel(8, 163, 48, 24, "Phím VK:")
local weaponKeyBox = makeBox(58, 163, 38, 24, S.weaponKeyStr)

makeMiniLabel(104, 163, 40, 24, "Mask:")
local maskKeyBox = makeBox(144, 163, 38, 24, S.maskKeyStr)

makeMiniLabel(192, 163, 52, 24, "Giữ lì:")
local holdKeyBox = makeBox(244, 163, 66, 24, S.holdKeyStr)

-- Hàng 4: Cặp 2 cục | Mặt đứng (Mặc định Mặt Sau)
local pairModeBtn = makeBtn(8,   193, 148, 26, "Cặp: FL-BL | FR-BR", Color3.fromRGB(30, 110, 230))
local sidePrefBtn = makeBtn(162, 193, 148, 26, "Mặt: Sau (BL/BR)",   Color3.fromRGB(20, 150, 110))

-- Hàng 5: Đứng Xa trên đường thẳng & Xịch sang ngang (◄ / ►)
makeMiniLabel(8, 225, 24, 26, "Xa:")
local distMinusBtn = makeBtn(33, 225, 22, 26, "-", Color3.fromRGB(30, 110, 230))
local distBox      = makeBox(57, 225, 40, 26, tostring(S.standDist))
local distPlusBtn  = makeBtn(99, 225, 22, 26, "+", Color3.fromRGB(30, 110, 230))

makeMiniLabel(130, 225, 42, 26, "Ngang:")
local sideLeftBtn  = makeBtn(174, 225, 26, 26, "◄", Color3.fromRGB(30, 110, 230))
local sideBox      = makeBox(202, 225, 44, 26, tostring(S.sideOffset))
local sideRightBtn = makeBtn(248, 225, 26, 26, "►", Color3.fromRGB(30, 110, 230))
local sideZeroBtn  = makeBtn(278, 225, 32, 26, "0", Color3.fromRGB(130, 145, 175))

-- Hàng 6: Kiểu đánh đầu | Tốc bay | Hop SV Ngay
local headModeBtn = makeBtn(8, 257, 108, 30, "Đầu: Đứng yên", Color3.fromRGB(20, 150, 110))
makeMiniLabel(122, 257, 28, 30, "Bay:")
local speedBox    = makeBox(150, 257, 48, 30, tostring(S.flySpeed))
local hopNowBtn   = makeBtn(204, 257, 106, 30, "Hop SV Ngay", Color3.fromRGB(210, 75, 55))

-- =========================================================================
-- HÀM GỬI PHÍM PC
-- =========================================================================
local function pressPCKey(keyCode)
	if not keyCode then return false end
	if VirtualInputManager then
		local ok = pcall(function()
			VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
			task.delay(0.08, function()
				pcall(function() VirtualInputManager:SendKeyEvent(false, keyCode, false, game) end)
			end)
		end)
		if ok then return true end
	end
	if keypress then
		pcall(function()
			keypress(keyCode.Value)
			task.delay(0.08, function()
				if keyrelease then pcall(keyrelease, keyCode.Value) end
			end)
		end)
		return true
	end
	return false
end

local function holdPCKeyDown(keyCode)
	if not keyCode then return false end
	if VirtualInputManager then
		local ok = pcall(function()
			VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
		end)
		if ok then return true end
	end
	if keypress then
		pcall(keypress, keyCode.Value)
		return true
	end
	return false
end

local function releasePCKeyUp(keyCode)
	if not keyCode then return end
	if VirtualInputManager then
		pcall(function()
			VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
		end)
	end
	if keyrelease then
		pcall(keyrelease, keyCode.Value)
	end
end

-- =========================================================================
-- AUTO CHỌN PHE CCG CHUẨN RO-GHOUL
-- =========================================================================
local function isGuiReallyVisible(obj)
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

local function getButtonTextLower(btn)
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

local function clickUiButton(btn)
	if not btn or not isGuiReallyVisible(btn) then return end
	if firesignal then
		for _, sName in ipairs({ "MouseButton1Down", "MouseButton1Click", "Activated", "TouchTap", "MouseButton1Up" }) do
			local ok, sig = pcall(function() return btn[sName] end)
			if ok and sig then pcall(firesignal, sig) end
		end
	end
	if getconnections then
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

local function hasChosenTeamInRoGhoul()
	if player:FindFirstChild("PlayerFolder") ~= nil then
		return true
	end
	local char = player.Character
	if char and char:FindFirstChild("ClientControl") and char:FindFirstChild("HumanoidRootPart") then
		if not camera or camera.CameraType ~= Enum.CameraType.Scriptable then
			return true
		end
	end
	return false
end

local function invokeCCGTeamRemoteAsync()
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

		task.wait(1.0)
		S.isInvokingTeam = false
	end)
end

local function findVisibleTeamMenuButton()
	local ccgBtnObj = nil
	local playBtnObj = nil

	for _, obj in ipairs(playerGui:GetDescendants()) do
		if obj:IsA("GuiButton") and not obj:IsDescendantOf(gui) and isGuiReallyVisible(obj) then
			local hostGui = obj:FindFirstAncestorWhichIsA("ScreenGui")
			if not hostGui or hostGui.Name ~= "TouchGui" then
				local txt = getButtonTextLower(obj)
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

local function handleAutoSelectCCG()
	if hasChosenTeamInRoGhoul() then
		return false
	end

	if not S.autoSelectCCG then
		statusLbl.Text = "Chưa chọn phe (Bật Auto CCG hoặc tự chọn CCG)."
		return true
	end

	local now = os.clock()
	if (now - S.lastTeamTry) >= 1.6 then
		S.lastTeamTry = now
		S.teamTryCount += 1

		invokeCCGTeamRemoteAsync()

		local ccgBtnObj, playBtnObj = findVisibleTeamMenuButton()
		if ccgBtnObj then
			clickUiButton(ccgBtnObj)
			statusLbl.Text = string.format("Auto CCG: Đang vào bên CCG (lần %d)...", S.teamTryCount)
		elseif playBtnObj then
			clickUiButton(playBtnObj)
			statusLbl.Text = string.format("Auto CCG: Đang bấm PLAY (lần %d)...", S.teamTryCount)
		else
			statusLbl.Text = string.format("Auto CCG: Gửi lệnh chọn CCG (lần %d)...", S.teamTryCount)
		end
	end

	return true
end

-- =========================================================================
-- RÚT VŨ KHÍ (1) & ĐEO MẶT NẠ (M) CÙNG CƠ CHẾ XÁC NHẬN, KHÓA ĐẾN KHI CHẾT
-- =========================================================================
local function hasVisibleParts(container)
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

local function isWeaponEquipped()
	local char = player.Character
	if not char then return false end

	local caseObj = char:FindFirstChild("Case")
	if caseObj then
		return not hasVisibleParts(caseObj)
	end

	for _, c in ipairs(char:GetChildren()) do
		local low = string.lower(c.Name)
		if (c:IsA("Model") or c:IsA("Folder")) and (string.find(low, "quinque", 1, true) or string.find(low, "kagune", 1, true)) then
			if hasVisibleParts(c) then return true end
		end
	end
	return false
end

local function countVisiblePartsInHead(char)
	local head = char and char:FindFirstChild("Head")
	if not head then return 0 end
	local count = 0
	for _, d in ipairs(head:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.92 then
			count += 1
		end
	end
	return count
end

local function getOverheadBillboardText(char)
	if not char then return "" end
	local texts = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BillboardGui") then
			for _, lbl in ipairs(d:GetDescendants()) do
				if lbl:IsA("TextLabel") and lbl.Text ~= "" then
					table.insert(texts, lbl.Text)
				end
			end
		end
	end
	return table.concat(texts, "|")
end

local function snapshotPreMaskState(char)
	S.maskBaselineTaken = true
	S.preMaskHeadParts = countVisiblePartsInHead(char)
	S.preMaskBillboardText = getOverheadBillboardText(char)
	S.preMaskCharChildren = {}
	for _, c in ipairs(char:GetChildren()) do
		S.preMaskCharChildren[c] = true
	end
end

local function isMaskEquipped()
	local char = player.Character
	if not char then return false end

	-- 1) Kiểm tra BoolValue/Attribute trạng thái Mask nếu game cung cấp
	for _, container in ipairs({ char, char:FindFirstChild("ServerControl"), char:FindFirstChild("PlayerFolder"), player:FindFirstChild("PlayerFolder") }) do
		if container then
			for _, val in ipairs(container:GetChildren()) do
				if val:IsA("BoolValue") then
					local low = string.lower(val.Name)
					if low == "mask" or low == "maskon" or low == "masked" or low == "wearingmask" then
						if val.Value == true then return true end
					end
				end
			end
		end
	end

	-- 2) Kiểm tra đối tượng Mask hiện hữu (hoặc mới xuất hiện sau khi bấm M)
	if S.maskBaselineTaken then
		if countVisiblePartsInHead(char) > S.preMaskHeadParts then
			return true
		end
		local nowBillboard = getOverheadBillboardText(char)
		if S.preMaskBillboardText ~= "" and nowBillboard ~= S.preMaskBillboardText then
			return true
		end
		for _, c in ipairs(char:GetChildren()) do
			if not S.preMaskCharChildren[c] then
				local low = string.lower(c.Name)
				if (c:IsA("Model") or c:IsA("Accessory") or c:IsA("BasePart"))
					and not string.find(low, "quinque", 1, true)
					and not string.find(low, "kagune", 1, true)
					and hasVisibleParts(c) then
					return true
				end
			end
		end
	end

	-- 3) Kiểm tra tên trực tiếp "Mask" / "CustomMask" (chỉ tính nếu có phần nhìn thấy)
	for _, name in ipairs({ "Mask", "CustomMask", "MaskModel" }) do
		local m = char:FindFirstChild(name) or (char:FindFirstChild("Head") and char.Head:FindFirstChild(name))
		if m and hasVisibleParts(m) then
			return true
		end
	end

	return false
end

local function ensureWeaponAndMaskOncePerLife()
	local now = os.clock()
	local char = player.Character
	if not char or not S.inGameSince then return end

	local aliveTime = now - S.inGameSince
	if aliveTime < 1.0 then return end

	-- Bước A: Rút vũ khí (phím 1) trước
	if S.autoEquipEnabled and not S.weaponDoneThisLife then
		if isWeaponEquipped() then
			S.weaponDoneThisLife = true
		elseif (now - S.lastEquipTry) >= 2.1 then
			S.lastEquipTry = now
			S.equipAttempts += 1
			pressPCKey(resolveKeyCode(S.weaponKeyStr, Enum.KeyCode.One))
			local hasCase = char:FindFirstChild("Case") ~= nil
			if (not hasCase and S.equipAttempts >= 1) or S.equipAttempts >= 3 then
				S.weaponDoneThisLife = true
			end
		end
		return -- Đợi hoàn tất rút vũ khí trước để phím M không bị nuốt bởi hoạt ảnh rút vũ khí
	end

	-- Bước B: Đeo mặt nạ (phím M) — giống hệt cơ chế vũ khí (chờ xong rút VK + 1.6s, thử tối đa 3 lần, đeo xong khóa cứng)
	if S.autoMaskEnabled and not S.maskDoneThisLife then
		if (now - S.lastEquipTry) < 1.6 then return end

		if not S.maskBaselineTaken then
			snapshotPreMaskState(char)
		end

		if isMaskEquipped() then
			S.maskDoneThisLife = true
			return
		end

		if (now - S.lastMaskTry) >= 2.2 then
			if S.maskAttempts >= 3 then
				S.maskDoneThisLife = true
				return
			end
			S.lastMaskTry = now
			S.maskAttempts += 1
			pressPCKey(resolveKeyCode(S.maskKeyStr, Enum.KeyCode.M))
		end
	end
end

-- =========================================================================
-- GIỮ LÌ F: BỎ QUA CHỒI DƯỚI ĐẤT, CHỈ NHẢ & GIỮ LẠI KHI PHUN TỪ MỒM NGẮT CHIÊU
-- =========================================================================
local function getPlayingAnimIds(hum)
	local ids = {}
	if not hum then return ids end
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then return ids end
	local ok, tracks = pcall(function() return animator:GetPlayingAnimationTracks() end)
	if not ok or not tracks then return ids end

	for _, track in ipairs(tracks) do
		if track.IsPlaying and track.Animation and track.Animation.AnimationId ~= "" then
			ids[track.Animation.AnimationId] = string.lower(track.Name or "")
		end
	end
	return ids
end

local function isLikelyStunAnimName(nameLow)
	return string.find(nameLow, "stun", 1, true) ~= nil
		or string.find(nameLow, "hit", 1, true) ~= nil
		or string.find(nameLow, "hurt", 1, true) ~= nil
		or string.find(nameLow, "ragdoll", 1, true) ~= nil
		or string.find(nameLow, "knock", 1, true) ~= nil
		or string.find(nameLow, "flinch", 1, true) ~= nil
end

local function isHeavyStunned(hum)
	if not hum or hum.Health <= 0 then return true end
	if hum.PlatformStand or hum.Sit then return true end
	local state = hum:GetState()
	return state == Enum.HumanoidStateType.Ragdoll
		or state == Enum.HumanoidStateType.FallingDown
		or state == Enum.HumanoidStateType.Physics
		or state == Enum.HumanoidStateType.Dead
end

local function startHoldingF(hum)
	if S.isHoldingF or S.isRepressingF then return end
	if hum then
		S.idleAnimIds = getPlayingAnimIds(hum)
	end
	if holdPCKeyDown(resolveKeyCode(S.holdKeyStr, Enum.KeyCode.F)) then
		S.isHoldingF = true
		S.fPressTime = os.clock()
		S.activeFAnimId = nil
		S.candidateFAnimId = nil
		S.candidateFAnimSince = nil
		S.fAnimSeenThisHold = false
		S.fAnimLostAt = nil
	end
end

local function stopHoldingF()
	S.isRepressingF = false
	if not S.isHoldingF then return end
	S.isHoldingF = false
	S.activeFAnimId = nil
	S.candidateFAnimId = nil
	S.candidateFAnimSince = nil
	S.fAnimSeenThisHold = false
	S.fAnimLostAt = nil
	releasePCKeyUp(resolveKeyCode(S.holdKeyStr, Enum.KeyCode.F))
end

local function repressHoldF(hum)
	if S.isRepressingF then return end
	S.isRepressingF = true
	if S.isHoldingF then
		S.isHoldingF = false
		releasePCKeyUp(resolveKeyCode(S.holdKeyStr, Enum.KeyCode.F))
	end
	task.delay(0.12, function()
		S.isRepressingF = false
		if S.autoGyaEnabled and S.holdFEnabled and hum and hum.Health > 0 and not isHeavyStunned(hum) then
			startHoldingF(hum)
		end
	end)
end

local function maintainHoldF(hum)
	local now = os.clock()

	if not S.holdFEnabled then
		stopHoldingF()
		return
	end
	if S.isRepressingF then return end

	-- Đợi rút vũ khí xong (hoặc tối đa 2.2s sau khi tới điểm đứng) mới bấm giữ F lần đầu
	local weaponOut = isWeaponEquipped()
	if not S.isHoldingF and not weaponOut and S.arrivedAtSpotAt and (now - S.arrivedAtSpotAt) < 2.2 then
		return
	end

	-- Nếu vũ khí vừa mới rút ra sau khi lỡ giữ F tay không -> nhấn giữ lại 1 nhịp duy nhất
	if weaponOut and not S.prevWeaponEquipped and S.isHoldingF then
		S.prevWeaponEquipped = true
		repressHoldF(hum)
		return
	end
	S.prevWeaponEquipped = weaponOut

	-- 1) Chỉ ngắt giữ F khi bị STUN NẶNG / NGÃ (chiêu phun từ mồm) kéo dài >= 0.30s
	if isHeavyStunned(hum) then
		if not S.heavyStunSince then
			S.heavyStunSince = now
		elseif (now - S.heavyStunSince) >= 0.30 then
			S.wasHeavyStunned = true
			if S.isHoldingF then
				stopHoldingF()
			end
		end
		return
	end

	S.heavyStunSince = nil

	if S.wasHeavyStunned then
		if S.heavyStunRecoverAt == 0 then
			S.heavyStunRecoverAt = now + 0.25
			return
		end
		if now < S.heavyStunRecoverAt then
			return
		end
		S.wasHeavyStunned = false
		S.heavyStunRecoverAt = 0
		startHoldingF(hum)
		return
	end

	if not S.isHoldingF then
		startHoldingF(hum)
		return
	end

	-- 2) Giám sát hoạt ảnh giữ chiêu F:
	-- Chiêu chồi từ dưới đất lên KHÔNG làm tắt hoạt ảnh F -> giữ lì liên tục, tuyệt đối không nhả
	-- Chiêu phun từ mồm làm tắt hẳn hoạt ảnh F (>= 0.90s liên tục) -> tự nhả & nhấn giữ lì lại F
	local playing = getPlayingAnimIds(hum)
	local fIsAnimating = false

	if S.knownFAnimId and playing[S.knownFAnimId] then
		fIsAnimating = true
		S.activeFAnimId = S.knownFAnimId
		S.fAnimSeenThisHold = true
	elseif S.activeFAnimId and playing[S.activeFAnimId] then
		fIsAnimating = true
		S.fAnimSeenThisHold = true
	else
		for animId, nameLow in pairs(playing) do
			if not S.idleAnimIds[animId] and not isLikelyStunAnimName(nameLow) then
				if S.candidateFAnimId ~= animId then
					S.candidateFAnimId = animId
					S.candidateFAnimSince = now
				elseif (now - S.candidateFAnimSince) >= 0.45 then
					S.activeFAnimId = animId
					S.knownFAnimId = animId
					S.fAnimSeenThisHold = true
					fIsAnimating = true
				end
				break
			end
		end
	end

	if fIsAnimating then
		S.fAnimLostAt = nil
		return
	end

	-- Chỉ kích hoạt bấm giữ lại F nếu hoạt ảnh chiêu F đã mất hẳn >= 0.90s (tránh nhầm chiêu chồi đất)
	if S.fAnimSeenThisHold then
		if not S.fAnimLostAt then
			S.fAnimLostAt = now
		elseif (now - S.fAnimLostAt) >= 0.90 then
			repressHoldF(hum)
		end
		return
	end

	-- Nếu đã biết hoạt ảnh F từ trước nhưng lần giữ này quá 1.6s chưa lên chiêu (do bấm lúc đang bị phun/CD)
	if S.knownFAnimId and (now - S.fPressTime) >= 1.60 then
		repressHoldF(hum)
	end
end

-- =========================================================================
-- QUÉT GYA 2 LỚP + ĐỨNG XA TRÊN ĐƯỜNG THẲNG + TRƯỢT XỊCH SANG NGANG MƯỢT
-- =========================================================================
local function getTargetPart(model)
	if not model then return nil end
	return model:FindFirstChild("HumanoidRootPart")
		or model.PrimaryPart
		or model:FindFirstChild("UpperTorso")
		or model:FindFirstChild("Head")
		or model:FindFirstChildWhichIsA("BasePart")
end

local function getLiveHumanoid(model)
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

local function findGyakusatsuContainer()
	local npcSpawns = workspace:FindFirstChild("NPCSpawns")
	if npcSpawns then
		local direct = npcSpawns:FindFirstChild("GyakusatsuSpawn")
		if direct then return direct end
	end
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj.Name == "GyakusatsuSpawn" then
			return obj
		end
	end
	return nil
end

local function getAliveSacInfo(gyaSpawn, sacName)
	local sac = gyaSpawn:FindFirstChild(sacName)
	if sac and sac:IsA("Model") and not string.find(string.lower(sac.Name), "corpse", 1, true) then
		local hum = getLiveHumanoid(sac)
		local part = getTargetPart(sac)
		if part then
			S.lastKnownSacPos[sacName] = part.Position
		end
		if hum and part then
			return {
				name = sacName,
				model = sac,
				part = part,
				pos = part.Position,
				hp = hum.Health,
				maxHp = hum.MaxHealth,
			}
		end
	end
	return nil
end

local function getAliveMainGya(gyaSpawn)
	if gyaSpawn then
		for _, child in ipairs(gyaSpawn:GetChildren()) do
			if child:IsA("Model") then
				local low = string.lower(child.Name)
				if string.find(low, "gyakusatsu", 1, true) and not string.find(low, "corpse", 1, true) then
					local hum = getLiveHumanoid(child)
					local head = child:FindFirstChild("Head") or getTargetPart(child)
					if hum and head then
						return child, hum, head
					end
				end
			end
		end
	end
	for _, inst in ipairs(workspace:GetDescendants()) do
		if inst:IsA("Model") and string.find(string.lower(inst.Name), "gyakusatsu", 1, true) and not string.find(string.lower(inst.Name), "corpse", 1, true) then
			local hum = getLiveHumanoid(inst)
			local head = inst:FindFirstChild("Head") or getTargetPart(inst)
			if hum and head then
				return inst, hum, head
			end
		end
	end
	return nil, nil, nil
end

-- Đặt đứng đúng khoảng cách S.standDist + xịch ngang S.sideOffset; nếu đụng tường tự lùi thêm ra ngoài cho thoáng
local function findClearSpotAtDistance(anchorPos, dirOut, sideDir, baseDist, sideOffset, myChar, gyaSpawn)
	local excludeList = { myChar }
	if gyaSpawn then table.insert(excludeList, gyaSpawn) end

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = excludeList

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excludeList

	local sideShift = sideDir * sideOffset

	for extra = 0, 96, 3 do
		local d = baseDist + extra
		local fx = anchorPos.X + dirOut.X * d + sideShift.X
		local fz = anchorPos.Z + dirOut.Z * d + sideShift.Z

		local floorHit = workspace:Raycast(Vector3.new(fx, anchorPos.Y + 35, fz), Vector3.new(0, -70, 0), rayParams)
		local fy = floorHit and (floorHit.Position.Y + 3.1) or (anchorPos.Y + 1.5)

		local blocked = false
		for _, p in ipairs(workspace:GetPartBoundsInBox(CFrame.new(fx, fy + 2.2, fz), Vector3.new(3.2, 5.5, 3.2), overlapParams)) do
			if p.CanCollide and p.Transparency < 0.85 then
				local ancModel = p:FindFirstAncestorOfClass("Model")
				if not ancModel or not ancModel:FindFirstChildOfClass("Humanoid") then
					blocked = true
					break
				end
			end
		end

		if not blocked then
			-- Đảm bảo đứng ngoài trời (không bị kẹt trong ruột tòa nhà rỗng)
			local skyHit = workspace:Raycast(Vector3.new(fx, fy + 2.5, fz), Vector3.new(0, 90, 0), rayParams)
			if not skyHit then
				return Vector3.new(fx, fy, fz), d
			end
		end
	end

	local fx = anchorPos.X + dirOut.X * baseDist + sideShift.X
	local fz = anchorPos.Z + dirOut.Z * baseDist + sideShift.Z
	local floorHit = workspace:Raycast(Vector3.new(fx, anchorPos.Y + 35, fz), Vector3.new(0, -70, 0), rayParams)
	local fy = floorHit and (floorHit.Position.Y + 3.1) or (anchorPos.Y + 1.5)
	return Vector3.new(fx, fy, fz), baseDist
end

local function resolveLineSpot(pairKey, posFront, posBack, myChar, gyaSpawn)
	local cacheKey = string.format("%s_%d_%d_%d", pairKey, S.sidePref, S.standDist, S.sideOffset)
	if S.cachedLineSpots[cacheKey] then
		return S.cachedLineSpots[cacheKey]
	end

	-- Trục đường thẳng nối 2 cục thịt: posFront (FL/FR) <-> posBack (BL/BR)
	local lineVec = Vector3.new(posBack.X - posFront.X, 0, posBack.Z - posFront.Z)
	local dirBack = (lineVec.Magnitude > 1) and lineVec.Unit or Vector3.new(1, 0, 0) -- hướng Mặt Sau (+X)
	local dirOut = (S.sidePref == 3) and (-dirBack) or dirBack
	local anchor = (S.sidePref == 3) and posFront or posBack
	local farSac = (S.sidePref == 3) and posBack or posFront

	-- Vector vuông góc để xịch sang ngang (trái/phải nhìn từ vị trí đứng hướng về Boss)
	local lookForward = -dirOut
	local sideDir = Vector3.new(-lookForward.Z, 0, lookForward.X)

	local standPos, actualDist = findClearSpotAtDistance(anchor, dirOut, sideDir, S.standDist, S.sideOffset, myChar, gyaSpawn)

	-- Nhắm thẳng dọc trục 2 cục (giữ thẳng hàng xuyên qua 2 cục thịt)
	local aimPos = Vector3.new(
		farSac.X + sideDir.X * (S.sideOffset * 0.25),
		anchor.Y,
		farSac.Z + sideDir.Z * (S.sideOffset * 0.25)
	)

	local result = {
		pos = standPos,
		aim = aimPos,
		dirOut = dirOut,
		sideDir = sideDir,
		actualDist = actualDist,
	}
	S.cachedLineSpots[cacheKey] = result
	return result
end

local function computeBossCombatPlan(myChar, myRoot)
	local gyaSpawn = findGyakusatsuContainer()

	local sacs = {}
	if gyaSpawn then
		sacs.FL = getAliveSacInfo(gyaSpawn, "FL")
		sacs.FR = getAliveSacInfo(gyaSpawn, "FR")
		sacs.BL = getAliveSacInfo(gyaSpawn, "BL")
		sacs.BR = getAliveSacInfo(gyaSpawn, "BR")
	end

	local mainGya, mainHum, mainHead = getAliveMainGya(gyaSpawn)

	local aliveList = {}
	if sacs.FL then table.insert(aliveList, "FL") end
	if sacs.FR then table.insert(aliveList, "FR") end
	if sacs.BL then table.insert(aliveList, "BL") end
	if sacs.BR then table.insert(aliveList, "BR") end
	if mainGya then table.insert(aliveList, "Đầu") end

	if #aliveList > 0 then
		gyaRadarLbl.Text = "Radar Gya: CÓ [" .. table.concat(aliveList, ", ") .. "]"
		gyaRadarLbl.BackgroundColor3 = Color3.fromRGB(215, 248, 232)
		gyaRadarLbl.TextColor3 = Color3.fromRGB(15, 115, 75)
	else
		gyaRadarLbl.Text = "Radar Gya: KHÔNG CÓ TRONG SERVER NÀY"
		gyaRadarLbl.BackgroundColor3 = Color3.fromRGB(245, 228, 228)
		gyaRadarLbl.TextColor3 = Color3.fromRGB(175, 45, 45)
		return nil
	end

	local bossCenter = (mainHead and mainHead.Position) or Vector3.new(-575, 66, 272)

	local pairsToClear = (S.pairMode == 2)
		and { { "FL", "FR" }, { "BL", "BR" } }
		or  { { "FL", "BL" }, { "FR", "BR" } }

	-- 1) Đánh từng cặp 2 cục thịt thẳng hàng (mặc định Mặt Sau, đứng xa theo S.standDist + xịch ngang S.sideOffset)
	for _, pairNames in ipairs(pairsToClear) do
		local nFront, nBack = pairNames[1], pairNames[2]
		local sFront, sBack = sacs[nFront], sacs[nBack]

		if sFront or sBack then
			local defaultDelta = (S.pairMode == 2) and Vector3.new(0, 0, -140) or Vector3.new(115, 0, 0)
			local pFront = (sFront and sFront.pos) or S.lastKnownSacPos[nFront] or (sBack and (sBack.pos - defaultDelta))
			local pBack  = (sBack and sBack.pos)   or S.lastKnownSacPos[nBack]  or (sFront and (sFront.pos + defaultDelta))

			local pairKey = nFront .. "_" .. nBack
			local spotData = resolveLineSpot(pairKey, pFront, pBack, myChar, gyaSpawn)
			S.lastPairSpot = spotData.pos
			S.lastPairDirOut = spotData.dirOut

			local sideTag = (S.sidePref == 3) and "Trước" or "Sau"
			local label
			if sFront and sBack then
				label = string.format("%s [%s+%s] (%.0f | %.0f)", sideTag, nFront, nBack, sFront.hp, sBack.hp)
			else
				local aliveSac = sFront or sBack
				label = string.format("%s [%s] (%.0f/%.0f)", sideTag, aliveSac.name, aliveSac.hp, aliveSac.maxHp)
			end

			return {
				label = label,
				desiredPos = spotData.pos,
				aimPos = spotData.aim,
				dirOut = spotData.dirOut,
				bossCenter = bossCenter,
				isHead = false,
			}
		end
	end

	-- 2) Khi 4 cục thịt chết hết -> Đánh đầu Boss (Gyakusatsu) sau cùng
	if mainGya and mainHum and mainHead then
		local headPos = mainHead.Position
		local dirOut = (S.sidePref == 3) and Vector3.new(-1, 0, 0) or Vector3.new(1, 0, 0)
		local lookForward = -dirOut
		local sideDir = Vector3.new(-lookForward.Z, 0, lookForward.X)

		local standPos
		if S.stayAtSpotForHead and S.lastPairSpot then
			standPos = S.lastPairSpot
		else
			-- Trượt sang ngang vào đúng trục giữa đầu Boss ở khoảng cách xa S.standDist
			local headDist = math.max(S.standDist, 85)
			standPos = findClearSpotAtDistance(headPos, dirOut, sideDir, headDist, S.sideOffset, myChar, gyaSpawn)
			S.lastPairSpot = standPos
		end

		return {
			label = string.format("Đầu Boss Gya (%.0f/%.0f)", mainHum.Health, mainHum.MaxHealth),
			desiredPos = standPos,
			aimPos = headPos,
			dirOut = dirOut,
			bossCenter = headPos,
			isHead = true,
		}
	end

	return nil
end

-- =========================================================================
-- HOP SERVER TÌM GYAKUSATSU (CHỐNG RATE-LIMIT)
-- =========================================================================
local function httpGetJson(url)
	local reqFunc = (syn and syn.request) or (http and http.request) or http_request or (fluxus and fluxus.request) or request
	local body = nil
	if reqFunc then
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

local function tryTeleportNext()
	local nextId = table.remove(S.serverQueue, 1)
	if not nextId then
		S.isHopping = false
		S.nextHopRetryAt = os.clock() + 4.5
		statusLbl.Text = "Hết DS server, chờ 4.5s quét lại..."
		return
	end
	S.visitedJobs[nextId] = true
	statusLbl.Text = "Đang chuyển sang server mới..."
	local ok = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, nextId, player)
	end)
	if not ok then
		task.delay(0.8, tryTeleportNext)
	end
end

TeleportService.TeleportInitFailed:Connect(function(plr)
	if plr ~= player or not S.isHopping then return end
	statusLbl.Text = "SV đầy/lỗi, đổi SV kế tiếp..."
	task.delay(0.8, tryTeleportNext)
end)

local function startServerHop(isManual)
	local now = os.clock()
	if S.isHopping then return end
	if not isManual and now < S.nextHopRetryAt then return end

	S.isHopping = true
	S.serverQueue = {}
	stopHoldingF()
	statusLbl.Text = "Đang tải danh sách server..."

	task.spawn(function()
		local cursor = ""
		for page = 1, 3 do
			local url = string.format(
				"https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true",
				game.PlaceId
			)
			if cursor ~= "" then
				url = url .. "&cursor=" .. HttpService:UrlEncode(cursor)
			end
			local data = httpGetJson(url)
			if not data or type(data.data) ~= "table" then break end

			for _, sv in ipairs(data.data) do
				local id = sv.id
				local playing = tonumber(sv.playing) or 0
				local maxP = tonumber(sv.maxPlayers) or 0
				if id and id ~= game.JobId and not S.visitedJobs[id] and playing > 0 and playing < maxP then
					table.insert(S.serverQueue, id)
				end
			end

			if #S.serverQueue >= 15 or not data.nextPageCursor or data.nextPageCursor == "" then
				break
			end
			cursor = data.nextPageCursor
			task.wait(0.25)
		end

		if #S.serverQueue == 0 then
			S.visitedJobs = { [game.JobId] = true }
			S.isHopping = false
			S.nextHopRetryAt = os.clock() + 4.5
			statusLbl.Text = "API rate-limit / chưa thấy SV, thử lại sau 4.5s..."
			return
		end

		for i = #S.serverQueue, 2, -1 do
			local j = math.random(1, i)
			S.serverQueue[i], S.serverQueue[j] = S.serverQueue[j], S.serverQueue[i]
		end

		tryTeleportNext()
	end)
end

-- =========================================================================
-- VÒNG LẶP CHÍNH & RESET ĐÚNG 1 LẦN MỖI KHI CHẾT / HỒI SINH
-- =========================================================================
local function setCharacterNoclip(enable)
	local char = player.Character
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = not enable
		end
	end
end

local function resetLifeGearFlags()
	stopHoldingF()
	S.weaponDoneThisLife = false
	S.maskDoneThisLife = false
	S.equipAttempts = 0
	S.maskAttempts = 0
	S.maskBaselineTaken = false
	S.preMaskHeadParts = 0
	S.preMaskBillboardText = ""
	S.preMaskCharChildren = {}
	S.inGameSince = nil
	S.arrivedAtSpotAt = nil
	S.heavyStunSince = nil
	S.wasHeavyStunned = false
	S.heavyStunRecoverAt = 0
	S.prevWeaponEquipped = false
	S.noclipActive = false
end

player.CharacterAdded:Connect(resetLifeGearFlags)

-- Tính điểm di chuyển tiếp theo: ưu tiên trượt xịch sang ngang ngoài hành lang an toàn thay vì bay chéo đâm vào Boss
local function getSafeSlideWaypoint(myPos, desiredPos, dirOut, bossCenter)
	local myDepth = Vector3.new(myPos.X - bossCenter.X, 0, myPos.Z - bossCenter.Z):Dot(dirOut)
	local goalDepth = Vector3.new(desiredPos.X - bossCenter.X, 0, desiredPos.Z - bossCenter.Z):Dot(dirOut)

	local flatDelta = Vector3.new(desiredPos.X - myPos.X, 0, desiredPos.Z - myPos.Z)
	local depthDiff = math.abs(goalDepth - myDepth)
	local lateralVec = flatDelta - dirOut * (flatDelta:Dot(dirOut))
	local lateralDist = lateralVec.Magnitude

	-- Nếu đang ở gần khu vực boss và cần di chuyển ngang sang cặp kia -> lùi ra độ sâu an toàn trước rồi trượt ngang song song
	if lateralDist > 25 and myDepth < (goalDepth - 8) and myDepth > -20 then
		return myPos + dirOut * (goalDepth - myDepth)
	end
	if lateralDist > 25 and myDepth > (goalDepth + 8) and depthDiff > 10 then
		-- Giữ độ sâu ngoài cùng trong lúc trượt ngang sang cặp bên kia, tới đúng hàng ngang rồi mới tiến nhẹ vào
		return Vector3.new(
			desiredPos.X + dirOut.X * (myDepth - goalDepth),
			desiredPos.Y,
			desiredPos.Z + dirOut.Z * (myDepth - goalDepth)
		)
	end
	return desiredPos
end

local function stepMainLoop(dt)
	local now = os.clock()

	-- Bước 1: Tự chọn bên CCG vào game
	if handleAutoSelectCCG() then
		S.inGameSince = nil
		stopHoldingF()
		return
	end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")

	if not char or not hum or not myRoot or hum.Health <= 0 then
		if S.maskDoneThisLife or S.weaponDoneThisLife or S.isHoldingF then
			resetLifeGearFlags()
		end
		if S.autoGyaEnabled then
			statusLbl.Text = "Đang chờ nhân vật hồi sinh..."
		end
		return
	end

	if not S.inGameSince then
		S.inGameSince = now
	end

	-- Bước 2: Rút vũ khí (1) -> Đeo mặt nạ (M) (cùng cơ chế xác nhận, xong là khóa)
	ensureWeaponAndMaskOncePerLife()

	local plan = computeBossCombatPlan(char, myRoot)

	if not S.autoGyaEnabled then
		stopHoldingF()
		if S.noclipActive then
			S.noclipActive = false
			setCharacterNoclip(false)
		end
		return
	end

	-- Bước 3: Bay / Trượt xịch sang ngang trên đường thẳng xa -> Giữ lì F -> Auto Hop
	if plan then
		S.gyaWasAlive = true
		S.gyaDiedAt = 0

		local desiredPos = plan.desiredPos
		local aimPos = plan.aimPos
		local fullDist = (desiredPos - myRoot.Position).Magnitude

		local tags = (isWeaponEquipped() and " [VK]" or "")
			.. ((S.maskDoneThisLife or isMaskEquipped()) and " [Mask]" or "")
			.. (S.isHoldingF and (" [Giữ " .. S.holdKeyStr .. "]") or "")

		if fullDist > 32 then
			-- Đổi sang cặp bên kia hoặc bay từ xa tới -> tạm nhả F & trượt sang ngang an toàn
			stopHoldingF()
			S.arrivedAtSpotAt = nil
			S.noclipActive = true
			setCharacterNoclip(true)
			myRoot.AssemblyLinearVelocity = Vector3.zero
			myRoot.AssemblyAngularVelocity = Vector3.zero
			hum.AutoRotate = false

			local moveTarget = getSafeSlideWaypoint(myRoot.Position, desiredPos, plan.dirOut, plan.bossCenter)
			local toMove = moveTarget - myRoot.Position
			local step = math.min(toMove.Magnitude, S.flySpeed * dt)
			local nextPos = (toMove.Magnitude > 0.05) and (myRoot.Position + toMove.Unit * step) or desiredPos
			myRoot.CFrame = CFrame.lookAt(nextPos, Vector3.new(aimPos.X, nextPos.Y, aimPos.Z))
			statusLbl.Text = string.format("Xịch/Bay tới %s (%.0fm)%s", plan.label, fullDist, tags)
		elseif fullDist > 1.8 then
			-- Xịch sang ngang cự ly ngắn (bấm ◄/► hoặc bị đẩy nhẹ) -> trượt mượt KHÔNG NHẢ F
			S.noclipActive = true
			setCharacterNoclip(true)
			myRoot.AssemblyLinearVelocity = Vector3.zero
			myRoot.AssemblyAngularVelocity = Vector3.zero
			hum.AutoRotate = false

			local toGoal = desiredPos - myRoot.Position
			local step = math.min(fullDist, math.max(S.flySpeed * 0.65, 120) * dt)
			local nextPos = myRoot.Position + (toGoal.Unit * step)
			myRoot.CFrame = CFrame.lookAt(nextPos, Vector3.new(aimPos.X, nextPos.Y, aimPos.Z))
			statusLbl.Text = string.format("Xịch ngang %s%s", plan.label, tags)
			if S.isHoldingF then
				maintainHoldF(hum)
			end
		else
			-- Đã đứng chuẩn trên đường thẳng xa -> giữ lì F (không ngắt khi chồi đất)
			if not S.arrivedAtSpotAt then
				S.arrivedAtSpotAt = now
			end
			if S.noclipActive then
				S.noclipActive = false
				setCharacterNoclip(false)
			end
			myRoot.AssemblyLinearVelocity = Vector3.zero
			myRoot.AssemblyAngularVelocity = Vector3.zero
			hum.AutoRotate = false
			myRoot.CFrame = CFrame.lookAt(desiredPos, Vector3.new(aimPos.X, desiredPos.Y, aimPos.Z))

			if S.lockCamToTarget and camera then
				local flatDir = Vector3.new(aimPos.X - desiredPos.X, 0, aimPos.Z - desiredPos.Z)
				if flatDir.Magnitude > 0.1 then
					flatDir = flatDir.Unit
					local camPos = desiredPos - flatDir * 14 + Vector3.new(0, 6, 0)
					camera.CFrame = CFrame.lookAt(camPos, Vector3.new(aimPos.X, aimPos.Y + 1, aimPos.Z))
				end
			end

			statusLbl.Text = string.format("%s%s", plan.label, tags)
			maintainHoldF(hum)
		end
	else
		stopHoldingF()
		S.arrivedAtSpotAt = nil
		if S.noclipActive then
			S.noclipActive = false
			setCharacterNoclip(false)
			hum.AutoRotate = true
		end

		if S.gyaWasAlive then
			if S.gyaDiedAt == 0 then S.gyaDiedAt = now end
			local waitLeft = S.postKillDelay - (now - S.gyaDiedAt)
			if waitLeft > 0 then
				statusLbl.Text = string.format("Đã hạ Gya! Đợi nhận thưởng (%.1fs)...", waitLeft)
				return
			elseif S.autoHopEnabled then
				startServerHop(false)
				return
			else
				statusLbl.Text = "Gya đã chết. Bật Auto Hop để đổi SV."
			end
		else
			local elapsed = now - S.inGameSince
			if elapsed < S.noGyaWaitSeconds then
				statusLbl.Text = string.format("Đang quét Gya trong SV (%.1fs)...", S.noGyaWaitSeconds - elapsed)
			elseif S.autoHopEnabled then
				startServerHop(false)
			else
				statusLbl.Text = "SV không có Gya (Bật Auto Hop để đổi SV)."
			end
		end
	end
end

RunService.Heartbeat:Connect(function(dt)
	local ok, err = pcall(stepMainLoop, dt)
	if not ok then
		statusLbl.Text = "Lỗi: " .. string.sub(tostring(err), 1, 90)
	end
end)

-- =========================================================================
-- SỰ KIỆN GIAO DIỆN & KÉO THẢ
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

makeDraggable(header, panel, nil)
makeDraggable(miniBtn, miniBtn, function()
	panel.Visible = true
	miniBtn.Visible = false
end)

minBtn.MouseButton1Click:Connect(function()
	panel.Visible = false
	miniBtn.Visible = true
end)

huntBtn.MouseButton1Click:Connect(function()
	S.autoGyaEnabled = not S.autoGyaEnabled
	huntBtn.Text = S.autoGyaEnabled and "Săn Gya: ON" or "Săn Gya: OFF"
	huntBtn.BackgroundColor3 = S.autoGyaEnabled and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(130, 145, 175)
	if not S.autoGyaEnabled then
		stopHoldingF()
		statusLbl.Text = "Trạng thái: Đã dừng"
	end
end)

autoHopBtn.MouseButton1Click:Connect(function()
	S.autoHopEnabled = not S.autoHopEnabled
	autoHopBtn.Text = S.autoHopEnabled and "Auto Hop: ON" or "Auto Hop: OFF"
	autoHopBtn.BackgroundColor3 = S.autoHopEnabled and Color3.fromRGB(210, 75, 55) or Color3.fromRGB(130, 145, 175)
end)

ccgBtn.MouseButton1Click:Connect(function()
	S.autoSelectCCG = not S.autoSelectCCG
	ccgBtn.Text = S.autoSelectCCG and "Auto CCG: ON" or "Auto CCG: OFF"
	ccgBtn.BackgroundColor3 = S.autoSelectCCG and Color3.fromRGB(30, 110, 230) or Color3.fromRGB(130, 145, 175)
end)

equipToggleBtn.MouseButton1Click:Connect(function()
	S.autoEquipEnabled = not S.autoEquipEnabled
	equipToggleBtn.Text = S.autoEquipEnabled and "Rút VK: ON" or "Rút VK: OFF"
	equipToggleBtn.BackgroundColor3 = S.autoEquipEnabled and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(130, 145, 175)
	if S.autoEquipEnabled then
		S.weaponDoneThisLife = false
		S.equipAttempts = 0
	end
end)

maskToggleBtn.MouseButton1Click:Connect(function()
	S.autoMaskEnabled = not S.autoMaskEnabled
	maskToggleBtn.Text = S.autoMaskEnabled and "Mask: ON" or "Mask: OFF"
	maskToggleBtn.BackgroundColor3 = S.autoMaskEnabled and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(130, 145, 175)
	if S.autoMaskEnabled then
		S.maskDoneThisLife = false
		S.maskAttempts = 0
		S.maskBaselineTaken = false
	end
end)

holdFBtn.MouseButton1Click:Connect(function()
	S.holdFEnabled = not S.holdFEnabled
	holdFBtn.Text = S.holdFEnabled and ("Giữ lì " .. S.holdKeyStr .. ": ON") or ("Giữ lì " .. S.holdKeyStr .. ": OFF")
	holdFBtn.BackgroundColor3 = S.holdFEnabled and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(130, 145, 175)
	if not S.holdFEnabled then stopHoldingF() end
end)

weaponKeyBox.FocusLost:Connect(function()
	local k = string.upper(weaponKeyBox.Text):gsub("%s+", "")
	S.weaponKeyStr = KEY_MAP[k] and k or "1"
	weaponKeyBox.Text = S.weaponKeyStr
	S.weaponDoneThisLife = false
	S.equipAttempts = 0
end)

maskKeyBox.FocusLost:Connect(function()
	local k = string.upper(maskKeyBox.Text):gsub("%s+", "")
	S.maskKeyStr = KEY_MAP[k] and k or "M"
	maskKeyBox.Text = S.maskKeyStr
	S.maskDoneThisLife = false
	S.maskAttempts = 0
	S.maskBaselineTaken = false
end)

holdKeyBox.FocusLost:Connect(function()
	stopHoldingF()
	S.knownFAnimId = nil
	local k = string.upper(holdKeyBox.Text):gsub("%s+", "")
	S.holdKeyStr = KEY_MAP[k] and k or "F"
	holdKeyBox.Text = S.holdKeyStr
	holdFBtn.Text = S.holdFEnabled and ("Giữ lì " .. S.holdKeyStr .. ": ON") or ("Giữ lì " .. S.holdKeyStr .. ": OFF")
end)

pairModeBtn.MouseButton1Click:Connect(function()
	S.pairMode = (S.pairMode == 1) and 2 or 1
	S.cachedLineSpots = {}
	S.lastPairSpot = nil
	pairModeBtn.Text = (S.pairMode == 1) and "Cặp: FL-BL | FR-BR" or "Cặp: FL-FR | BL-BR"
end)

sidePrefBtn.MouseButton1Click:Connect(function()
	S.sidePref = (S.sidePref == 2) and 3 or 2
	S.cachedLineSpots = {}
	S.lastPairSpot = nil
	sidePrefBtn.Text = (S.sidePref == 2) and "Mặt: Sau (BL/BR)" or "Mặt: Trước (FL/FR)"
	sidePrefBtn.BackgroundColor3 = (S.sidePref == 2) and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(210, 95, 45)
end)

local function updateStandDist(val)
	S.standDist = math.clamp(math.floor(val + 0.5), 25, 260)
	distBox.Text = tostring(S.standDist)
	S.cachedLineSpots = {}
end

distMinusBtn.MouseButton1Click:Connect(function() updateStandDist(S.standDist - 10) end)
distPlusBtn.MouseButton1Click:Connect(function() updateStandDist(S.standDist + 10) end)
distBox.FocusLost:Connect(function() updateStandDist(tonumber(distBox.Text) or 95) end)

local function updateSideOffset(val)
	S.sideOffset = math.clamp(math.floor(val + 0.5), -80, 80)
	sideBox.Text = tostring(S.sideOffset)
	S.cachedLineSpots = {}
end

sideLeftBtn.MouseButton1Click:Connect(function() updateSideOffset(S.sideOffset - 8) end)
sideRightBtn.MouseButton1Click:Connect(function() updateSideOffset(S.sideOffset + 8) end)
sideZeroBtn.MouseButton1Click:Connect(function() updateSideOffset(0) end)
sideBox.FocusLost:Connect(function() updateSideOffset(tonumber(sideBox.Text) or 0) end)

headModeBtn.MouseButton1Click:Connect(function()
	S.stayAtSpotForHead = not S.stayAtSpotForHead
	headModeBtn.Text = S.stayAtSpotForHead and "Đầu: Đứng yên" or "Đầu: Thẳng tâm"
	headModeBtn.BackgroundColor3 = S.stayAtSpotForHead and Color3.fromRGB(20, 150, 110) or Color3.fromRGB(30, 110, 230)
end)

speedBox.FocusLost:Connect(function()
	S.flySpeed = math.clamp(tonumber(speedBox.Text) or 280, 60, 600)
	speedBox.Text = tostring(S.flySpeed)
end)

hopNowBtn.MouseButton1Click:Connect(function()
	startServerHop(true)
end)

--[[
============================================================
  ZAKA · BLOX FRUITS — ALL IN ONE
  Auto Farm Level · Auto Quest · Kaitun (AFK loop) · Auto Raid
  Auto Chest · ESP · Anti-ban · Chống AFK
  Dùng với executor (Delta / Codex / Solara / Fluxus ...)
  Phím F1: ẩn / hiện bảng điều khiển
============================================================
]]

--=================== 1. DỊCH VỤ ===================
local Players           = game:GetService("Players")
local Workspace         = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local VirtualUser       = game:GetService("VirtualUser")
local TeleportService   = game:GetService("TeleportService")
local HttpService       = game:GetService("HttpService")

local LP       = Players.LocalPlayer
local PLACE_ID = 2753915549
local rnd      = Random.new(math.floor(os.clock() * 7919) % 2147483646 + 1)

--=================== 2. CẤU HÌNH ===================
local Config = {
	AntiBan = {
		Enabled      = true,
		MinDelay     = 0.22,     -- delay ngẫu nhiên nhỏ nhất giữa 2 hành động (giây)
		MaxDelay     = 0.55,     -- delay ngẫu nhiên lớn nhất
		Jitter       = 0.7,      -- độ lệch toạ độ khi teleport (studs)
		SmoothTP     = true,     -- teleport mượt thay vì nhảy tức thời
		SmoothTPTime = 0.16,
		RestEvery    = 15 * 60,  -- cứ 15 phút nghỉ 1 nhịp
		RestTime     = 25,
	},
	Skills = {
		Enabled  = true,
		Keys     = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V},
		UseClick = true,         -- bấm chuột đánh thường kèm theo
	},
	Farm = {
		QuestTimeout = 75,       -- giây: đánh quá thời gian này thì đi trả / nhận lại quest
		AimOffset    = Vector3.new(0, 3, 5),
	},
	Kaitun = {
		HopEvery = 25 * 60,      -- giây: tự hop server sau 25 phút (0 = tắt)
	},
	Raid = {
		ChipNpcs   = {"Chip", "Raid Chip", "Chip Dealer", "Nguoi Ban Chip"},
		StartNames = {"Raid", "Raid Portal", "RaidPortal", "Cong Raid"},
		ChipCost   = 100000,
	},
	Chests = {
		Radius = 400,
		Every  = 2.5,
	},
	ESP = {
		Enemies = false,
		Chests  = false,
	},
}

--=================== 3. BẢNG QUEST ===================
-- (level, tên quest trong game, tên mob cần đánh)
-- Nếu game update đổi tên quest / tên mob thì sửa lại đúng ở đây là chạy tiếp.
local QuestTable = {
	{level = 1,   name = "MarineQuest",     mobs = {"Bandit"}},
	{level = 10,  name = "MarineQuest2",    mobs = {"Bandit", "Raider"}},
	{level = 20,  name = "JungleQuest",     mobs = {"Monkey", "Gorilla"}},
	{level = 30,  name = "JungleQuest2",    mobs = {"Gorilla", "Pirate"}},
	{level = 40,  name = "PirateQuest",     mobs = {"Pirate", "Brute"}},
	{level = 55,  name = "DesertQuest",     mobs = {"Desert Bandit", "Mummy"}},
	{level = 70,  name = "DesertQuest2",    mobs = {"Mummy", "Scorpion"}},
	{level = 85,  name = "SnowQuest",       mobs = {"Snow Bandit", "Snowman"}},
	{level = 100, name = "MarineFordQuest", mobs = {"Marine", "Marine Captain"}},
	{level = 115, name = "SkyQuest",        mobs = {"Sky Bandit", "Sky Guard"}},
	{level = 130, name = "ColosseumQuest",  mobs = {"Gladiator", "Brute"}},
	{level = 145, name = "PrisonQuest",     mobs = {"Pirate Prisoner", "Guard"}},
	{level = 160, name = "MagmaQuest",      mobs = {"Magma Ninja", "Lava Pirate"}},
	{level = 175, name = "UnderwaterQuest", mobs = {"Sea Soldier", "Fishman"}},
	{level = 190, name = "FountainQuest",   mobs = {"Galley Pirate", "Fishman"}},
}

--=================== 4. TRẠNG THÁI ===================
local State = {
	AutoFarm  = false,
	AutoQuest = false,
	Kaitun    = false,
	AutoRaid  = false,
	AutoChest = false,
	Noclip    = false,
	Resting   = false,
	HasQuest  = false,
	QuestName = nil,
	QuestSince = 0,
	LastRest  = os.clock(),
	LastHop   = os.clock(),
	LastChestScan = 0,
	ChestCache = {},
	Status    = "Chờ lệnh",
}

--=================== 5. HÀM TIỆN ÍCH ===================
local function char() return LP.Character end
local function root() local c = char(); return c and c:FindFirstChild("HumanoidRootPart") end
local function hum()  local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end

local function isAlive(model)
	if not model then return false end
	local h = model:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0
end

local function log(msg)
	State.Status = tostring(msg)
	if _G.ZAKA_BF_LOG then pcall(_G.ZAKA_BF_LOG, msg) end
	print("[Zaka BF] " .. tostring(msg))
end

local function microSleep(a, b)
	a = a or Config.AntiBan.MinDelay
	b = b or Config.AntiBan.MaxDelay
	local lo, hi = math.min(a, b), math.max(a, b)
	task.wait(rnd:NextNumber(lo, hi))
end

--=================== 6. CHỐNG BAN / DI CHUYỂN ===================
local function tp(pos)
	local r = root()
	if not r then return false end
	local cf = CFrame.new(pos)
	if Config.AntiBan.Enabled then
		local j = Config.AntiBan.Jitter
		cf = cf + Vector3.new(rnd:NextNumber(-j, j), 0, rnd:NextNumber(-j, j))
	end
	if Config.AntiBan.SmoothTP then
		local info = TweenInfo.new(Config.AntiBan.SmoothTPTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local t = TweenService:Create(r, info, {CFrame = cf})
		t:Play()
		task.wait(Config.AntiBan.SmoothTPTime + 0.03)
	else
		r.CFrame = cf
	end
	return true
end

local function pressKey(keyCode, hold)
	hold = hold or 0.05
	local ok = pcall(function()
		if type(keypress) == "function" then
			keypress(keyCode, hold)
		end
	end)
	if ok then return true end
	return pcall(function()
		VirtualUser:CaptureController()
		if VirtualUser.KeyPress then
			VirtualUser:KeyPress(keyCode)
		end
	end)
end

local function clickAttack()
	pcall(function()
		if type(mouse1click) == "function" then mouse1click() end
	end)
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton1(Vector2.new(0, 0))
	end)
end

local function firePrompt(prompt)
	if not prompt then return false end
	local ok = pcall(function()
		if type(fireproximityprompt) == "function" then
			fireproximityprompt(prompt)
		end
	end)
	if ok then return true end
	return pcall(function()
		prompt.HoldDuration = 0
		if prompt.InputHoldBegin then
			prompt:InputHoldBegin()
			task.wait(0.05)
			prompt:InputHoldEnd()
		end
	end)
end

local function clickButton(btn)
	if not btn then return false end
	local abs, size = btn.AbsolutePosition, btn.AbsoluteSize
	local ok = pcall(function()
		if type(firesignal) == "function" then
			firesignal(btn.MouseButton1Click)
		end
	end)
	if ok then return true end
	return pcall(function()
		VirtualUser:CaptureController()
		local p = Vector2.new(abs.X + size.X / 2, abs.Y + size.Y / 2)
		VirtualUser:MoveTo(p)
		VirtualUser:ClickButton1(p)
	end)
end

local function findButton(keywords)
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then return nil end
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("TextButton") and d.Visible and d.AbsoluteSize.X > 0 then
			local t = string.lower(d.Text or "")
			for _, kw in ipairs(keywords) do
				if string.find(t, string.lower(kw), 1, true) then
					return d
				end
			end
		end
	end
	return nil
end

--=================== 7. CHIẾN ĐẤU ===================
local function enemyList(filter)
	local out = {}
	local r = root()
	if not r then return out end
	local folder = Workspace:FindFirstChild("Enemies")
	if not folder then return out end
	for _, m in ipairs(folder:GetChildren()) do
		if isAlive(m) then
			local part = m:FindFirstChild("HumanoidRootPart")
			if part then
				local use = true
				if filter and #filter > 0 then
					use = false
					for _, n in ipairs(filter) do
						if m.Name == n or string.find(string.lower(m.Name), string.lower(n), 1, true) then
							use = true
							break
						end
					end
				end
				if use then
					table.insert(out, {model = m, part = part})
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return (a.part.Position - r.Position).Magnitude < (b.part.Position - r.Position).Magnitude
	end)
	return out
end

local function useSkills()
	if not Config.Skills.Enabled then return end
	local keys = {}
	for i = 1, #Config.Skills.Keys do
		keys[i] = Config.Skills.Keys[i]
	end
	-- xáo trộn thứ tự cho giống người
	for i = #keys, 2, -1 do
		local j = rnd:NextInteger(1, i)
		keys[i], keys[j] = keys[j], keys[i]
	end
	for _, k in ipairs(keys) do
		pressKey(k)
		task.wait(rnd:NextNumber(0.07, 0.2))
	end
end

local function fight(target)
	local t0 = os.clock()
	while target and target.model.Parent and isAlive(target.model) do
		if os.clock() - t0 > 10 then return end
		local r = root()
		if not r then return end
		local pos = target.part.Position
		local d = (pos - r.Position).Magnitude
		if d > 14 then
			tp(pos + Config.Farm.AimOffset)
		end
		local r2 = root()
		if r2 then
			r2.CFrame = CFrame.lookAt(r2.Position, Vector3.new(pos.X, r2.Position.Y, pos.Z))
		end
		useSkills()
		if Config.Skills.UseClick then clickAttack() end
		microSleep(0.1, 0.28)
	end
end

--=================== 8. QUEST ===================
local function currentLevel()
	local stats = LP:FindFirstChild("leaderstats")
	local lv = stats and stats:FindFirstChild("Level")
	if lv then return lv.Value end
	return 1
end

local function questForLevel(lvl)
	local pick = QuestTable[1]
	for _, q in ipairs(QuestTable) do
		if lvl >= q.level then pick = q end
	end
	return pick
end

local function commF()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	return remotes and remotes:FindFirstChild("CommF_")
end

local function startQuest(q)
	local cf = commF()
	if cf then
		local ok = pcall(function()
			cf:InvokeServer("StartQuest", q.name, q.level)
		end)
		if ok then return true end
	end
	-- dự phòng: mở hộp thoại NPC quest rồi bấm nút nhận
	local npcs = Workspace:FindFirstChild("NPCs")
	if npcs then
		local r = root()
		if r then
			for _, m in ipairs(npcs:GetChildren()) do
				local hit = false
				local prompt = m:FindFirstChildWhichIsA("ProximityPrompt", true)
				if prompt then
					local at = string.lower(prompt.ActionText or "")
					local n = string.lower(m.Name)
					if string.find(n, "quest", 1, true) or string.find(at, "quest", 1, true) then
						hit = true
					end
				end
				if hit and m:FindFirstChild("HumanoidRootPart") then
					tp(m.HumanoidRootPart.Position)
					task.wait(0.3)
					if prompt then firePrompt(prompt) end
					task.wait(0.4)
					local btn = findButton({"accept", "nhan", "nhận", "start", "begin"})
					if btn then clickButton(btn) end
					return true
				end
			end
		end
	end
	return false
end

local function completeQuest(q)
	local cf = commF()
	if cf then
		pcall(function()
			cf:InvokeServer("StartQuest", q.name, q.level)
		end)
		pcall(function()
			cf:InvokeServer("CompleteQuest")
		end)
	end
	local btn = findButton({"complete", "hoan thanh", "hoàn thành", "nhan thuong", "nhận thưởng", "turn in"})
	if btn then clickButton(btn) end
end

--=================== 9. FARM / KAITUN ===================
local function farmTick()
	local lvl = currentLevel()
	local q = questForLevel(lvl)

	if not State.HasQuest or State.QuestName ~= q.name then
		local ok = startQuest(q)
		if ok then
			State.HasQuest = true
			State.QuestName = q.name
			State.QuestSince = os.clock()
			log("Nhận quest: " .. tostring(q.name) .. " (Lv " .. tostring(lvl) .. ")")
		end
		microSleep(0.35, 0.8)
		return
	end

	local list = enemyList(q.mobs)
	if #list == 0 then
		list = enemyList(nil) -- không thấy mob trong bảng thì đánh enemy gần nhất
	end
	if #list > 0 then
		fight(list[1])
	else
		task.wait(0.6)
	end

	if os.clock() - State.QuestSince > Config.Farm.QuestTimeout then
		completeQuest(q)
		State.QuestSince = os.clock()
		State.HasQuest = false
		log("Trả quest xong, nhận vòng mới")
	end
end

local function serverHop()
	local ok, data = pcall(function()
		local raw = game:HttpGet("https://games.roblox.com/v1/games/" .. PLACE_ID .. "/servers/Public?sortOrder=Asc&limit=100")
		return HttpService:JSONDecode(raw)
	end)
	if not ok or not data or not data.data then return false end
	local ids = {}
	for _, s in ipairs(data.data) do
		if s.id ~= game.JobId and s.playing < s.maxPlayers then
			table.insert(ids, s.id)
		end
	end
	if #ids == 0 then return false end
	local job = ids[rnd:NextInteger(1, #ids)]
	pcall(function()
		TeleportService:TeleportToPlaceInstance(PLACE_ID, job, LP)
	end)
	return true
end

--=================== 10. CHEST ===================
local function chestList(radius)
	local out = {}
	local r = root()
	if not r then return out end
	local folders = {}
	local f = Workspace:FindFirstChild("Chests")
	if f then folders[1] = f else folders[1] = Workspace end
	for _, container in ipairs(folders) do
		for _, d in ipairs(container:GetDescendants()) do
			if d:IsA("BasePart") and (d.Name == "Chest" or string.find(string.lower(d.Name), "chest", 1, true)) then
				local dist = (d.Position - r.Position).Magnitude
				if dist <= radius then
					table.insert(out, {part = d, dist = dist})
				end
			end
		end
	end
	table.sort(out, function(a, b) return a.dist < b.dist end)
	return out
end

local function chestTick()
	if os.clock() - State.LastChestScan < Config.Chests.Every then return end
	State.LastChestScan = os.clock()
	local list = chestList(Config.Chests.Radius)
	for i = 1, math.min(#list, 6) do
		local c = list[i]
		if c.part:IsDescendantOf(Workspace) then
			tp(c.part.Position + Vector3.new(0, 2, 0))
			task.wait(0.15)
			local prompt = c.part:FindFirstChildWhichIsA("ProximityPrompt", true)
				or (c.part.Parent and c.part.Parent:FindFirstChildWhichIsA("ProximityPrompt", true))
			if prompt then firePrompt(prompt) end
			pcall(function()
				if type(firetouchinterest) == "function" and root() then
					firetouchinterest(root(), c.part, 0)
					task.wait(0.05)
					firetouchinterest(root(), c.part, 1)
				end
			end)
			microSleep(0.1, 0.25)
		end
	end
end

--=================== 11. RAID ===================
local RaidState = {Phase = "idle", Since = 0}

local function findNpcByNames(names)
	local folder = Workspace:FindFirstChild("NPCs")
	if not folder then return nil end
	for _, m in ipairs(folder:GetChildren()) do
		for _, n in ipairs(names) do
			if string.find(string.lower(m.Name), string.lower(n), 1, true) then
				return m
			end
		end
	end
	return nil
end

local function raidTick()
	local enemies = enemyList(nil)
	local now = os.clock()

	if RaidState.Phase == "idle" then
		if #enemies > 0 and RaidState.InRaid then
			RaidState.Phase = "clear"
			RaidState.Since = now
			return
		end
		-- 1) mua chip
		local chipNpc = findNpcByNames(Config.Raid.ChipNpcs)
		if chipNpc and chipNpc:FindFirstChild("HumanoidRootPart") then
			tp(chipNpc.HumanoidRootPart.Position + Vector3.new(0, 2, 4))
			task.wait(0.35)
			local prompt = chipNpc:FindFirstChildWhichIsA("ProximityPrompt", true)
			if prompt then firePrompt(prompt) end
			task.wait(0.35)
			for _, kw in ipairs({"chip", "mua", "buy", "raid"}) do
				local btn = findButton({kw})
				if btn then clickButton(btn) break end
			end
			do
				local cf = commF()
				if cf then pcall(function() cf:InvokeServer("Raids") end) end
			end
			RaidState.Phase = "gotoPortal"
			RaidState.Since = now
			log("Raid: mua chip xong")
		else
			log("Raid: chưa thấy NPC bán chip, đứng đợi")
			task.wait(1.2)
		end
		return
	end

	if RaidState.Phase == "gotoPortal" then
		local portal = nil
		for _, d in ipairs(Workspace:GetDescendants()) do
			if d:IsA("BasePart") then
				for _, n in ipairs(Config.Raid.StartNames) do
					if string.find(string.lower(d.Name), string.lower(n), 1, true) then
						portal = d
						break
					end
				end
			end
			if portal then break end
		end
		if portal then
			tp(portal.Position + Vector3.new(0, 3, 0))
			task.wait(0.4)
			local prompt = portal:FindFirstChildWhichIsA("ProximityPrompt", true)
				or Workspace:FindFirstChildWhichIsA("ProximityPrompt", true)
			if prompt then firePrompt(prompt) end
			local btn = findButton({"start", "bat dau", "bắt đầu", "raid", "enter"})
			if btn then clickButton(btn) end
			RaidState.InRaid = true
			RaidState.Phase = "clear"
			RaidState.Since = os.clock()
			log("Raid: đã vào cổng")
		else
			log("Raid: chưa thấy cổng raid")
			task.wait(1.2)
		end
		return
	end

	if RaidState.Phase == "clear" then
		if #enemies == 0 then
			if now - RaidState.Since > 6 then
				RaidState.Phase = "collect"
				RaidState.Since = now
			end
			task.wait(0.5)
			return
		end
		fight(enemies[1])
		return
	end

	if RaidState.Phase == "collect" then
		-- bấm nhận thưởng cuối raid / quay về idle sau ít giây
		local btn = findButton({"collect", "nhan thuong", "nhận thưởng", "complete", "exit", "roi khoi"})
		if btn then clickButton(btn) end
		if now - RaidState.Since > 8 then
			RaidState.Phase = "idle"
			RaidState.InRaid = false
			RaidState.Since = now
			log("Raid: xong vòng, chuẩn bị vòng mới")
		end
		task.wait(0.8)
		return
	end
end

--=================== 12. ESP ===================
local espObjects = {}

local function clearESP()
	for _, o in pairs(espObjects) do
		pcall(function() o:Remove() end)
	end
	espObjects = {}
end

local function drawLabel(text, pos)
	if type(Drawing) ~= "table" then return end
	local t = Drawing.new("Text")
	t.Size = 14
	t.Center = true
	t.Outline = true
	t.Color = Color3.fromRGB(255, 60, 60)
	t.Text = text
	t.Position = pos
	table.insert(espObjects, t)
end

local function espTick()
	if not Config.ESP.Enemies and not Config.ESP.Chests then
		if #espObjects > 0 then clearESP() end
		return
	end
	if os.clock() - (State.LastEspScan or 0) < 0.3 then return end
	State.LastEspScan = os.clock()
	if type(Drawing) ~= "table" then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	clearESP()
	local function project(pos)
		local sp, onScreen = cam:WorldToViewportPoint(pos)
		if onScreen then return Vector2.new(sp.X, sp.Y) end
		return nil
	end
	if Config.ESP.Enemies then
		local list = enemyList(nil)
		for _, e in ipairs(list) do
			local p = project(e.part.Position)
			if p then drawLabel(e.model.Name, p) end
		end
	end
	if Config.ESP.Chests then
		local list = chestList(Config.Chests.Radius + 200)
		for _, c in ipairs(list) do
			local p = project(c.part.Position)
			if p then drawLabel("Chest", p) end
		end
	end
end

--=================== 13. CHỐNG AFK + NOCLIP ===================
LP.Idled:Connect(function()
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new(0, 0))
	end)
end)

RunService.Stepped:Connect(function()
	if State.Noclip then
		local c = char()
		if c then
			for _, p in ipairs(c:GetDescendants()) do
				if p:IsA("BasePart") then p.CanCollide = false end
			end
		end
	end
end)

--=================== 14. GUI ===================
local gui = {}
local function buildGui()
	local screen = Instance.new("ScreenGui")
	screen.Name = "ZakaBF"
	screen.ResetOnSpawn = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = LP:WaitForChild("PlayerGui")

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 250, 0, 430)
	frame.Position = UDim2.new(0, 20, 0, 60)
	frame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = screen

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 34)
	title.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 15
	title.Text = "ZAKA · BLOX FRUITS"
	title.Parent = frame

	local status = Instance.new("TextLabel")
	status.Size = UDim2.new(1, -10, 0, 26)
	status.Position = UDim2.new(0, 5, 0, 38)
	status.BackgroundTransparency = 1
	status.TextColor3 = Color3.fromRGB(180, 220, 255)
	status.Font = Enum.Font.Gotham
	status.TextSize = 12
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.Text = "Chờ lệnh"
	status.Parent = frame

	_G.ZAKA_BF_LOG = function(msg)
		pcall(function()
			status.Text = tostring(msg)
		end)
	end

	local y = 70
	local function addButton(label, getter, setter)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -24, 0, 30)
		b.Position = UDim2.new(0, 12, 0, y)
		b.BackgroundColor3 = Color3.fromRGB(45, 45, 58)
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Enum.Font.GothamMedium
		b.TextSize = 13
		b.Text = label .. ": TAT"
		b.Parent = frame
		y = y + 36
		b.MouseButton1Click:Connect(function()
			setter(not getter())
			pcall(function()
				b.Text = label .. ": " .. (getter() and "BAT" or "TAT")
			end)
		end)
		return b
	end

	addButton("Auto Farm Level", function() return State.AutoFarm end, function(v) State.AutoFarm = v end)
	addButton("Auto Quest (kaitun)", function() return State.Kaitun end, function(v) State.Kaitun = v end)
	addButton("Auto Raid", function() return State.AutoRaid end, function(v) State.AutoRaid = v end)
	addButton("Auto Chest", function() return State.AutoChest end, function(v) State.AutoChest = v end)
	addButton("Noclip", function() return State.Noclip end, function(v) State.Noclip = v end)
	addButton("ESP Enemy", function() return Config.ESP.Enemies end, function(v) Config.ESP.Enemies = v end)
	addButton("ESP Chest", function() return Config.ESP.Chests end, function(v) Config.ESP.Chests = v end)
	addButton("Hop Server", function() return false end, function() serverHop() end)

	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.new(1, -20, 0, 40)
	hint.Position = UDim2.new(0, 10, 1, -46)
	hint.BackgroundTransparency = 1
	hint.TextColor3 = Color3.fromRGB(150, 150, 160)
	hint.Font = Enum.Font.Gotham
	hint.TextSize = 11
	hint.TextWrapped = true
	hint.Text = "F1: ẩn/hiện · Anti-ban đang BẬT"
	hint.Parent = frame

	gui.screen = screen
	gui.frame = frame
end

--=================== 15. VÒNG LẶP CHÍNH ===================
local function masterTick()
	-- nghỉ định kỳ chống ban
	if Config.AntiBan.Enabled and Config.AntiBan.RestEvery > 0 then
		if os.clock() - State.LastRest > Config.AntiBan.RestEvery then
			State.Resting = true
			State.Busy = false
			log("Nghỉ ngẫu nhiên " .. Config.AntiBan.RestTime .. "s (anti-ban)")
			task.wait(Config.AntiBan.RestTime)
			State.LastRest = os.clock()
			State.Resting = false
		end
	end

	if State.AutoFarm or State.Kaitun then
		if not State.Resting and not State.Busy then
			State.Busy = true
			pcall(farmTick)
			State.Busy = false
		end
	end

	if State.Kaitun then
		if Config.Kaitun.HopEvery > 0 and os.clock() - State.LastHop > Config.Kaitun.HopEvery then
			State.LastHop = os.clock()
			log("Kaitun: đổi server")
			serverHop()
			task.wait(5)
		end
	end

	if State.AutoChest then
		if not State.Resting then
			pcall(chestTick)
		end
	end

	if State.AutoRaid then
		if not State.Resting then
			pcall(raidTick)
		end
	end

	pcall(espTick)

	task.wait(0.12)
end

--=================== 16. KHỞI CHẠY ===================
pcall(buildGui)

local uis = game:GetService("UserInputService")
uis.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.F1 then
		if gui.frame then
			gui.frame.Visible = not gui.frame.Visible
		end
	end
end)

log("Zaka Blox Fruits đã chạy — bấm nút trong bảng để bật")

task.spawn(function()
	while true do
		local ok, err = pcall(masterTick)
		if not ok then
			log("Lỗi vòng lặp: " .. tostring(err))
			task.wait(1)
		end
	end
end)

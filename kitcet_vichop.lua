-- =====================================================================
-- KIT_CET Vic Scout – bản riêng, nhẹ, dành cho ACC PHỤ
-- Acc phụ nhảy server dò Vicious Bee. Thấy thì ghi vào file chung
-- (thư mục workspace/kitcet_vic) để acc chính chạy KIT_CET (vai trò Main)
-- tự nhảy vào đánh. Không cần Discord.
-- Yêu cầu: các acc chạy trên CÙNG MÁY, CÙNG EXECUTOR (chung thư mục workspace).
-- =====================================================================

if not game:IsLoaded() then game.Loaded:Wait() end
if _G.KitcetVicScoutRunning then return end
_G.KitcetVicScoutRunning = true

local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local lp = Players.LocalPlayer
while not lp do task.wait(0.5); lp = Players.LocalPlayer end

local URL = "https://raw.githubusercontent.com/baokhangle007/KIT_CET/main/kitcet_vichop.lua"
local DIR = "kitcet_vic"
local REPORT = DIR .. "/" .. lp.UserId .. ".json"   -- tin báo của acc này
local LAST = DIR .. "/last.json"                       -- tin báo mới nhất (cho executor không có listfiles)
local VISITED = DIR .. "/visited.json"                 -- server đã dò, các acc phụ dùng chung
local SELF = DIR .. "/scout_" .. lp.UserId .. ".json"  -- bật/tắt + thống kê của acc này
local SCAN_TIME = 12       -- giây dò mỗi server
local WAIT_MAX = 300       -- tối đa chờ Main đánh xong (giây)
local VISIT_EXPIRE = 1800  -- sau 30 phút mới dò lại server cũ

-- ---------- File ----------
local hasFs = writefile and readfile and isfile and true or false

local function ensureDir()
	if makefolder and isfolder then
		pcall(function() if not isfolder(DIR) then makefolder(DIR) end end)
	end
end

local function readJson(path)
	if not hasFs then return nil end
	local ok, data = pcall(function()
		if isfile(path) then return HttpService:JSONDecode(readfile(path)) end
	end)
	return ok and data or nil
end

local function writeJson(path, data)
	if not hasFs then return end
	pcall(function()
		ensureDir()
		writefile(path, HttpService:JSONEncode(data))
	end)
end

local me = readJson(SELF) or {}
if me.enabled == nil then me.enabled = true end
me.checked = me.checked or 0
me.found = me.found or 0
local function saveMe() writeJson(SELF, me) end

-- ---------- Giao diện (tông Kit Cét: đen + vàng cam) ----------
local gui = Instance.new("ScreenGui")
gui.Name = "KitcetVicScout"
gui.ResetOnSpawn = false
local parentOk = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not parentOk or not gui.Parent then gui.Parent = lp:WaitForChild("PlayerGui") end

local GOLD = Color3.fromRGB(255, 176, 46)
local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 240, 0, 118)
frame.Position = UDim2.new(0, 20, 0.5, -59)
frame.BackgroundColor3 = Color3.fromRGB(12, 10, 8)
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
local stroke = Instance.new("UIStroke", frame)
stroke.Color = GOLD
stroke.Thickness = 1.5

local function label(y, size, color, font)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.new(0, 10, 0, y)
	l.Size = UDim2.new(1, -20, 0, size + 4)
	l.Font = font or Enum.Font.Gotham
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Parent = frame
	return l
end

local title = label(6, 15, Color3.fromRGB(255, 214, 140), Enum.Font.GothamBold)
title.Text = "Kit Cét • Vic Scout"
local statusLabel = label(30, 13, Color3.fromRGB(230, 230, 230))
statusLabel.Size = UDim2.new(1, -20, 0, 32)
local statsLabel = label(62, 12, Color3.fromRGB(170, 160, 140))

local button = Instance.new("TextButton")
button.Position = UDim2.new(0, 10, 1, -30)
button.Size = UDim2.new(1, -20, 0, 22)
button.Font = Enum.Font.GothamBold
button.TextSize = 13
button.TextColor3 = Color3.fromRGB(20, 14, 6)
button.BorderSizePixel = 0
button.Parent = frame
Instance.new("UICorner", button).CornerRadius = UDim.new(0, 5)

local function setStatus(text) statusLabel.Text = text end
local function refresh()
	statsLabel.Text = string.format("Đã dò: %d server  •  Thấy: %d Vicious", me.checked, me.found)
	button.Text = me.enabled and "ĐANG DÒ – bấm để dừng" or "ĐÃ DỪNG – bấm để chạy"
	button.BackgroundColor3 = me.enabled and GOLD or Color3.fromRGB(110, 100, 90)
end
button.MouseButton1Click:Connect(function()
	me.enabled = not me.enabled
	saveMe()
	refresh()
	if not me.enabled then setStatus("Đã dừng. Bấm nút để chạy lại.") end
end)
refresh()

if not hasFs then
	setStatus("Executor không hỗ trợ writefile/readfile, không báo được cho Main!")
end

-- ---------- Dò Vicious ----------
local function fieldAt(pos)
	local zones = workspace:FindFirstChild("FlowerZones")
	if not zones then return nil end
	for _, z in ipairs(zones:GetChildren()) do
		if z:IsA("BasePart") then
			local rel = z.CFrame:PointToObjectSpace(pos)
			if math.abs(rel.X) <= z.Size.X / 2 + 8 and math.abs(rel.Z) <= z.Size.Z / 2 + 8 then
				return z.Name
			end
		end
	end
	return nil
end

local function findVicious()
	local monsters = workspace:FindFirstChild("Monsters")
	if not monsters then return nil end
	for _, m in ipairs(monsters:GetChildren()) do
		if string.find(m.Name, "Vicious", 1, true) then
			local root = m:FindFirstChild("HumanoidRootPart")
			if root then
				return m, tonumber(string.match(m.Name, "%d+")), string.find(m.Name, "Gifted", 1, true) ~= nil, fieldAt(root.Position)
			end
		end
	end
	return nil
end

local function report(model, level, gifted, field, alive)
	local data = {
		job = game.JobId, level = level, gifted = gifted, field = field,
		alive = alive, t = os.time(), by = lp.Name,
	}
	writeJson(REPORT, data)
	writeJson(LAST, data)
end

-- ---------- Nhảy server ----------
local function fetchServers()
	local list, cursor = {}, nil
	for _ = 1, 3 do
		local url = "https://games.roblox.com/v1/games/" .. game.PlaceId
			.. "/servers/Public?sortOrder=Desc&excludeFullGames=true&limit=100"
			.. (cursor and ("&cursor=" .. cursor) or "")
		local ok, body = pcall(game.HttpGet, game, url)
		if not ok then break end
		local ok2, data = pcall(HttpService.JSONDecode, HttpService, body)
		if not ok2 or type(data) ~= "table" or type(data.data) ~= "table" then break end
		for _, s in ipairs(data.data) do table.insert(list, s) end
		cursor = data.nextPageCursor
		if not cursor or cursor == "" then break end
	end
	return list
end

local function loadVisited()
	local v = readJson(VISITED)
	if type(v) ~= "table" then v = {} end
	local now = os.time()
	for id, t in pairs(v) do
		if type(t) ~= "number" or now - t > VISIT_EXPIRE then v[id] = nil end
	end
	return v
end

local function queueReload()
	local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
	if q then pcall(q, 'loadstring(game:HttpGet("' .. URL .. '"))()') end
end

local function hop()
	setStatus("Đang tìm server khác…")
	local servers = fetchServers()
	local visited = loadVisited()
	visited[game.JobId] = os.time()
	local candidates = {}
	for _, s in ipairs(servers) do
		-- chừa ít nhất 2 chỗ: 1 cho acc phụ, 1 cho acc chính
		if s.id and s.id ~= game.JobId and not visited[s.id] and (s.playing or 0) <= (s.maxPlayers or 6) - 2 then
			table.insert(candidates, s)
		end
	end
	queueReload()
	if #candidates > 0 then
		local pick = candidates[math.random(1, #candidates)]
		visited[pick.id] = os.time()
		writeJson(VISITED, visited)
		setStatus("Chuyển server (" .. tostring(pick.playing or "?") .. " người)…")
		pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, pick.id, lp)
	else
		writeJson(VISITED, visited)
		setStatus("Chuyển server ngẫu nhiên…")
		pcall(TeleportService.Teleport, TeleportService, game.PlaceId, lp)
	end
	-- còn ở đây sau 25s nghĩa là teleport hỏng (server đầy…), vòng lặp sẽ thử lại
	local t0 = os.clock()
	while os.clock() - t0 < 25 do task.wait(1) end
end

-- ---------- Vòng lặp chính ----------
local reportedHere = false

local function scanOnce()
	local char = lp.Character or lp.CharacterAdded:Wait()
	char:WaitForChild("HumanoidRootPart", 20)
	setStatus("Đang dò server này…")
	local model, level, gifted, field
	local deadline = os.clock() + SCAN_TIME
	repeat
		model, level, gifted, field = findVicious()
		if model then break end
		task.wait(1)
	until os.clock() > deadline or not me.enabled
	if not me.enabled then return end

	if not reportedHere then
		reportedHere = true
		me.checked += 1
	end

	if model then
		me.found += 1
		saveMe()
		refresh()
		local desc = (gifted and "GIFTED " or "") .. "Vicious lvl " .. tostring(level or "?") .. " ở " .. tostring(field or "?")
		setStatus("Thấy " .. desc .. ". Đã báo acc chính, đứng chờ (không đánh).")
		local waitUntil = os.clock() + WAIT_MAX
		while model.Parent and os.clock() < waitUntil and me.enabled do
			report(model, level, gifted, field, true) -- làm mới tin báo để Main biết vẫn còn
			task.wait(5)
		end
		report(model, level, gifted, field, false)
		if not me.enabled then return end
		setStatus(model.Parent and "Chờ quá 5 phút, đi tiếp." or "Vicious đã bị hạ, đi tiếp.")
		task.wait(1)
	else
		saveMe()
		refresh()
		setStatus("Không có Vicious, đi tiếp.")
	end
	hop()
end

task.spawn(function()
	task.wait(2)
	while gui.Parent do
		if me.enabled then
			local ok, err = pcall(scanOnce)
			if not ok then
				setStatus("Lỗi: " .. tostring(err):sub(1, 80))
				task.wait(3)
			end
		else
			task.wait(1)
		end
	end
end)

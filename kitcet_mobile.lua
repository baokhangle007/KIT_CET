-- KIT_CET cho điện thoại / tablet
-- Chạy KIT_CET bình thường. Nếu lúc khởi động bị lỗi: hiện lỗi lên màn hình và chép lỗi vào clipboard
-- (dán gửi cho người sửa script), khỏi phải mở /console.
local URL = "https://raw.githubusercontent.com/baokhangle007/KIT_CET/main/atlas_kitcet.lua"

local function notify(title, text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", { Title = title, Text = text, Duration = 30 })
	end)
end

local source
for i = 1, 5 do
	local ok, result = pcall(game.HttpGet, game, URL)
	if ok and type(result) == "string" and #result > 1000 then
		source = result
		break
	end
	task.wait(3 * i)
end
if not source then
	notify("KIT_CET", "Không tải được script (mạng). Thử chạy lại.")
	return
end

local fn, compileErr = loadstring(source)
if not fn then
	notify("KIT_CET lỗi", "Executor không chạy được script: " .. tostring(compileErr):sub(1, 150))
	pcall(setclipboard, "KIT_CET compile: " .. tostring(compileErr))
	return
end

local ok, err = xpcall(fn, function(e)
	local trace = ""
	pcall(function() trace = debug.traceback() end)
	return tostring(e) .. "\n" .. tostring(trace)
end)

if not ok then
	local exec = "?"
	pcall(function() exec = identifyexecutor and tostring(identifyexecutor()) or "?" end)
	local report = "KIT_CET lỗi khởi động (" .. exec .. ", " .. tostring(_G.KitcetVersion) .. " " .. tostring(_G.KitcetBuild) .. "):\n" .. tostring(err)
	warn(report)
	pcall(setclipboard, report)
	notify("KIT_CET lỗi", "Đã chép lỗi vào clipboard, dán gửi cho người sửa.\n" .. tostring(err):sub(1, 150))
end

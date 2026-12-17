-- RaidGuideTW 聖母攻略:團長開團攻略視窗(魔獸世界永恆 Interface 16001)
-- /guide 或 /攻略 開關視窗;點王看教學,一鍵分段貼團隊/隊伍頻道。

local ADDON = "RaidGuideTW"
local DATA = RaidGuideTW_Data or {}

RaidGuideTWDB = RaidGuideTWDB or {}

local frame, scrollText, scrollFrame
local raidButtons, bossButtons = {}, {}
local curRaid, curBoss = 1, 1
local sendQueue, sending = {}, false

local function Print(msg)
DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99[聖母攻略]|r ".. tostring(msg))
end

-- ---------- 貼頻道:佇列+延遲,避免刷屏 ----------
local function Channel()
if IsInRaid and IsInRaid() then return "RAID" end
if IsInGroup and IsInGroup() then return "PARTY" end
return nil
end

local function SplitLine(line, maxChars)
-- 依 UTF-8 字元數切段(預設 180 字內)
maxChars = maxChars or 180
local parts, buf, count = {}, "", 0
local i = 1
while i <= #line do
local b = string.byte(line, i)
local len = 1
if b >= 240 then len = 4 elseif b >= 224 then len = 3 elseif b >= 192 then len = 2 end
buf = buf.. string.sub(line, i, i + len - 1)
count = count + 1
i = i + len
if count >= maxChars then
table.insert(parts, buf); buf = ""; count = 0
end
end
if buf ~= "" then table.insert(parts, buf) end
return parts
end

local function PumpQueue()
if #sendQueue == 0 then sending = false; return end
sending = true
local item = table.remove(sendQueue, 1)
if item.channel then
SendChatMessage(item.text, item.channel)
else
Print(item.text)
end
if C_Timer and C_Timer.After then
C_Timer.After(0.7, PumpQueue)
else
-- 舊版 fallback:用 OnUpdate 計時
local t, f = 0, CreateFrame("Frame")
f:SetScript("OnUpdate", function(self, elapsed)
t = t + elapsed
if t >= 0.7 then self:SetScript("OnUpdate", nil); PumpQueue() end
end)
end
end

local function SendLines(lines, forceSelf)
local ch = forceSelf and nil or Channel()
for _, line in ipairs(lines) do
for _, part in ipairs(SplitLine(line)) do
table.insert(sendQueue, { text = part, channel = ch})
end
end
if not ch and not forceSelf then
Print("不在團隊/隊伍,以下只顯示給自己:")
end
if not sending then PumpQueue() end
end

local function CurBoss()
local raid = DATA[curRaid]
if not raid then return nil, nil end
return raid, raid.bosses[curBoss]
end

local function GuideLines()
local raid, boss = CurBoss()
if not boss then return {} end
local lines = { "".. boss.name}
for _, l in ipairs(boss.guide) do table.insert(lines, l) end
return lines
end

local function AssignLines()
local raid, boss = CurBoss()
if not boss then return {} end
local lines = { "".. boss.name}
for _, l in ipairs(boss.assign) do table.insert(lines, l) end
table.insert(lines, "標記:".. boss.marks)
return lines
end

-- ---------- 視窗 ----------
local function RefreshText()
local raid, boss = CurBoss()
if not raid then return end
local t = {}
table.insert(t, "|cffffd200".. raid.name.. "|r")
table.insert(t, raid.info)
table.insert(t, " ")
if boss then
table.insert(t, "|cffffd200".. boss.name.. "|r")
table.insert(t, "|cff66ccff— 機制/站位 —|r")
for _, l in ipairs(boss.guide) do table.insert(t, "・".. l) end
table.insert(t, " ")
table.insert(t, "|cff66ccff— 分工 —|r")
for _, l in ipairs(boss.assign) do table.insert(t, "・".. l) end
table.insert(t, " ")
table.insert(t, "|cff66ccff— 標記 —|r")
table.insert(t, boss.marks)
end
scrollText:SetText(table.concat(t, "\n"))
scrollText:SetHeight(scrollText:GetStringHeight() + 20)
if scrollFrame then scrollFrame:SetVerticalScroll(0) end
for i, b in ipairs(raidButtons) do
if i == curRaid then b:LockHighlight() else b:UnlockHighlight() end
end
for i, b in ipairs(bossButtons) do
if b:IsShown() then
if i == curBoss then b:LockHighlight() else b:UnlockHighlight() end
end
end
end

local function RefreshBossList()
local raid = DATA[curRaid]
for i, b in ipairs(bossButtons) do
local boss = raid and raid.bosses[i]
if boss then
b:SetText(boss.name)
b:Show()
else
b:Hide()
end
end
RefreshText()
end

local function SavePos()
if not frame then return end
local point, _, relPoint, x, y = frame:GetPoint()
RaidGuideTWDB.point, RaidGuideTWDB.relPoint = point, relPoint
RaidGuideTWDB.x, RaidGuideTWDB.y = x, y
RaidGuideTWDB.raid, RaidGuideTWDB.boss = curRaid, curBoss
end

local function MakeButton(parent, text, w, h, x, y, onClick)
local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
b:SetSize(w, h)
b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
b:SetText(text)
b:SetScript("OnClick", onClick)
return b
end

local function BuildFrame()
local ok, f = pcall(CreateFrame, "Frame", "RaidGuideTWFrame", UIParent, "BackdropTemplate")
if not ok or not f then f = CreateFrame("Frame", "RaidGuideTWFrame", UIParent) end
frame = f
frame:SetSize(680, 500)
if RaidGuideTWDB.point then
frame:SetPoint(RaidGuideTWDB.point, UIParent, RaidGuideTWDB.relPoint or RaidGuideTWDB.point,
RaidGuideTWDB.x or 0, RaidGuideTWDB.y or 0)
else
frame:SetPoint("CENTER")
end
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePos() end)
frame:SetClampedToScreen(true)
if frame.SetBackdrop then
frame:SetBackdrop({
bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
tile = true, tileSize = 32, edgeSize = 32,
insets = { left = 11, right = 12, top = 12, bottom = 11},
})
end

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", 0, -14)
title:SetText("聖母攻略 RaidGuideTW")

local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -6, -6)
close:SetScript("OnClick", function() frame:Hide(); SavePos() end)

-- 副本分頁
local x = 16
for i, raid in ipairs(DATA) do
local idx = i
local b = MakeButton(frame, raid.name, 150, 24, x, -44, function()
curRaid, curBoss = idx, 1
RefreshBossList(); SavePos()
end)
raidButtons[i] = b
x = x + 156
end

-- 左:王清單(最多 16)
for i = 1, 16 do
local idx = i
local b = MakeButton(frame, "", 170, 22, 16, -76 - (i - 1) * 24, function()
curBoss = idx
RefreshText(); SavePos()
end)
local fs = b:GetFontString()
if fs then fs:SetJustifyH("LEFT") end
bossButtons[i] = b
end

-- 右:內容捲動區
scrollFrame = CreateFrame("ScrollFrame", "RaidGuideTWScroll", frame, "UIPanelScrollFrameTemplate")
scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 200, -76)
scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -36, 96)
scrollText = scrollFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
scrollText:SetWidth(430)
scrollText:SetJustifyH("LEFT")
scrollText:SetJustifyV("TOP")
scrollFrame:SetScrollChild(scrollText)

-- 底部按鈕
MakeButton(frame, "貼教學到團隊", 130, 26, 16, -452, function() SendLines(GuideLines()) end)
MakeButton(frame, "貼分工到團隊", 130, 26, 152, -452, function() SendLines(AssignLines()) end)
MakeButton(frame, "貼標記說明", 110, 26, 288, -452, function()
local _, boss = CurBoss()
if boss then SendLines({ "".. boss.name.. ":".. boss.marks}) end
end)
MakeButton(frame, "只顯示給自己", 110, 26, 404, -452, function() SendLines(GuideLines(), true) end)

-- 標記當前目標(星1 圈2 菱3 三角4 月5 方6 叉7 骷髏8)
local markLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
markLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -424)
markLabel:SetText("標記目標:")
local markNames = { "星", "圈", "菱", "三角", "月", "方", "叉", "骷髏"}
local mx = 76
for i, name in ipairs(markNames) do
local idx = i
MakeButton(frame, name, 44, 20, mx, -420, function()
if UnitExists("target") then
SetRaidTarget("target", idx)
else
Print("先選一個目標再標記")
end
end)
mx = mx + 48
end

frame:Hide()
end

local function Toggle()
if not frame then BuildFrame() end
if frame:IsShown() then
frame:Hide(); SavePos()
else
curRaid = RaidGuideTWDB.raid or curRaid
curBoss = RaidGuideTWDB.boss or curBoss
if not DATA[curRaid] then curRaid = 1 end
if not DATA[curRaid].bosses[curBoss] then curBoss = 1 end
frame:Show()
RefreshBossList()
end
end

SLASH_RAIDGUIDETW1 = "/guide"
SLASH_RAIDGUIDETW2 = "/攻略"
SLASH_RAIDGUIDETW3 = "/rgtw"
SlashCmdList["RAIDGUIDETW"] = function(msg)
msg = string.lower(string.gsub(msg or "", "^%s*(.-)%s*$", "%1"))
if msg == "help" then
Print("/guide 或 /攻略 開關視窗;點王看教學;底部按鈕貼團隊頻道")
else
Toggle()
end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(_, _, name)
if name == ADDON then
Print("已載入,輸入 /guide 或 /攻略 開啟")
end
end)

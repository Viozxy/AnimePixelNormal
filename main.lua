-- Dentiny | Anime Pixel Legends | เวอร์ชันปกติ
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local UIS = game:GetService("UIS") or game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

local BRAND, GAME_NAME = "DENTINY", "ANIME PIXEL LEGENDS"
local SAVE_FILE = "Dentiny_APL_normal.json"
local NOISE = {"libmp", "mouse", "camera", "walk", "move", "position", "ping", "heartbeat", "analytics", "telemetry"}

local C = {
    White = Color3.new(1, 1, 1), Card = Color3.fromRGB(40, 34, 68), Field = Color3.fromRGB(22, 19, 40),
    Purple = Color3.fromRGB(139, 92, 246), Pink = Color3.fromRGB(236, 72, 153), Gold = Color3.fromRGB(251, 191, 36),
    Green = Color3.fromRGB(34, 197, 94), Red = Color3.fromRGB(239, 68, 68), Muted = Color3.fromRGB(160, 155, 190),
    Text = Color3.fromRGB(240, 238, 250),
}

-- ===== ตัวช่วย UI =====
local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end
local function corner(o, r) return mk("UICorner", {CornerRadius = UDim.new(0, r)}, o) end
local function stroke(o, color, t, tr)
    return mk("UIStroke", {Color = color, Thickness = t or 1, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, o)
end
local function gradient(o, c0, c1, rot) return mk("UIGradient", {Color = ColorSequence.new(c0, c1), Rotation = rot or 0}, o) end

local guiParent
pcall(function() guiParent = (gethui and gethui()) or game:GetService("CoreGui") end)
guiParent = guiParent or LP:WaitForChild("PlayerGui")

-- ===== ปิดตัวเก่าถ้ารันซ้ำ =====
local alive = true
local conns = {}
local function track(c) table.insert(conns, c) return c end
if getgenv().DentinyStop then pcall(getgenv().DentinyStop) end
getgenv().DentinyStop = function()
    alive = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    pcall(function() RunService:Set3dRenderingEnabled(true) end)
    for _, n in ipairs({"Dentiny_UI", "Dentiny_Load", "Dentiny_Dark"}) do
        local g = guiParent:FindFirstChild(n)
        if g then g:Destroy() end
    end
end

-- ===== สถานะ =====
local S = {
    Running = false, Webhook = getgenv().APL_Webhook or "",
    Delay = 0.03, Threads = 3, MaxRounds = 0, SummaryEvery = 10,
    NotifySummary = true, NotifyHit = true, NotifyRaid = true, RaidDebug = false,
    Rarities = {mythic = true, secret = true, exclusive = true}, WatchList = "",
    Dark = false, Rounds = 0, Chars = 0, Hits = 0, Raids = 0, StartTime = 0, Elapsed = 0,
    Remote = nil, Method = nil, Args = nil, LearnOn = false,
    PauseUntil = 0, Backoff = 0, FailStreak = 0, LastRaid = 0,
}

-- ===== บันทึก/โหลด =====
local function canFile() return writefile and readfile and isfile end
local function primitiveArgs(a)
    if not a then return nil end
    local list = {}
    for i = 1, a.n do
        local t = type(a[i])
        if t == "number" or t == "string" or t == "boolean" then list[i] = a[i] else return nil end
    end
    return {n = a.n, list = list}
end
local function save()
    if not canFile() then return end
    local d = {Webhook = S.Webhook, Delay = S.Delay, Threads = S.Threads, MaxRounds = S.MaxRounds, SummaryEvery = S.SummaryEvery,
        NotifySummary = S.NotifySummary, NotifyHit = S.NotifyHit, NotifyRaid = S.NotifyRaid, RaidDebug = S.RaidDebug,
        Rarities = S.Rarities, WatchList = S.WatchList,
        Path = S.Remote and S.Remote:GetFullName() or nil, Method = S.Method, Args = primitiveArgs(S.Args)}
    pcall(function() writefile(SAVE_FILE, HttpService:JSONEncode(d)) end)
end
local saveQueued = false
local function saveSoon()
    if saveQueued then return end
    saveQueued = true
    task.delay(1, function() saveQueued = false save() end)
end
local function findByPath(path)
    local obj = game
    for seg in path:gmatch("[^%.]+") do
        obj = obj and obj:FindFirstChild(seg)
        if not obj then return nil end
    end
    return obj
end
do
    if canFile() and isfile(SAVE_FILE) then
        local ok, d = pcall(function() return HttpService:JSONDecode(readfile(SAVE_FILE)) end)
        if ok and type(d) == "table" then
            for _, k in ipairs({"Webhook", "Delay", "Threads", "MaxRounds", "SummaryEvery", "NotifySummary", "NotifyHit", "NotifyRaid", "RaidDebug", "WatchList"}) do
                if d[k] ~= nil then S[k] = d[k] end
            end
            if type(d.Rarities) == "table" then for k, v in pairs(d.Rarities) do S.Rarities[k] = v end end
            if d.Path then
                local r = findByPath(d.Path)
                if r and (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) then
                    S.Remote = r
                    S.Method = d.Method or (r:IsA("RemoteFunction") and "InvokeServer" or "FireServer")
                    if type(d.Args) == "table" and type(d.Args.list) == "table" then
                        S.Args = table.pack(table.unpack(d.Args.list, 1, d.Args.n or #d.Args.list))
                    else
                        S.Args = table.pack()
                    end
                end
            end
        end
    end
    if getgenv().APL_Webhook and S.Webhook == "" then S.Webhook = getgenv().APL_Webhook end
    if not S.Remote then
        for _, v in ipairs(RS:GetDescendants()) do
            if v.Name == "Roll" and (v:IsA("RemoteEvent") or v:IsA("RemoteFunction")) then
                S.Remote, S.Args = v, table.pack(50)
                S.Method = v:IsA("RemoteFunction") and "InvokeServer" or "FireServer"
                break
            end
        end
    end
end

-- ===== Log / Refresh =====
local logs, logLabel = {}, nil
local function log(msg)
    table.insert(logs, os.date("%H:%M:%S ") .. msg)
    if #logs > 7 then table.remove(logs, 1) end
    if logLabel then logLabel.Text = table.concat(logs, "\n") end
    print("[" .. BRAND .. "] " .. msg)
end
local refreshers = {}
local function addRefresh(fn) table.insert(refreshers, fn) pcall(fn) end
local function refreshAll() for _, fn in ipairs(refreshers) do pcall(fn) end end

local function fmtTime(t) return string.format("%02d:%02d:%02d", math.floor(t / 3600), math.floor(t % 3600 / 60), math.floor(t % 60)) end
local function fmtNum(n)
    local s = tostring(math.floor(n))
    local r = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (r:gsub("^,", ""))
end
local function elapsed() return S.Elapsed + (S.Running and (os.clock() - S.StartTime) or 0) end

local function flatten(v, out, depth)
    out, depth = out or {}, depth or 0
    if depth > 5 then return out end
    if type(v) == "table" then
        for k, x in pairs(v) do flatten(k, out, depth + 1) flatten(x, out, depth + 1) end
    elseif v ~= nil then
        table.insert(out, tostring(v))
    end
    return out
end
local function hasAny(s, list)
    for _, w in ipairs(list) do if s:find(w, 1, true) then return true end end
    return false
end

-- ===== Discord (มีคิว กัน rate limit) =====
local function httpRequest(data)
    local fn = request or http_request or (syn and syn.request)
    if not fn then return nil end
    return fn(data)
end
local function mkEmbed(title, desc, color, fields)
    return {title = title, description = desc, color = color or 5793266, fields = fields,
        footer = {text = BRAND .. " • " .. GAME_NAME .. " • " .. LP.Name}, timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ")}
end
local function rawSend(embed)
    local ok, res = pcall(httpRequest, {Url = S.Webhook, Method = "POST", Headers = {["Content-Type"] = "application/json"},
        Body = HttpService:JSONEncode({embeds = {embed}})})
    if not ok or not res then return nil end
    return res.StatusCode or res.Status
end
local queue = {}
local function postEmbed(embed)
    if not S.Webhook:find("^https://") then return end
    if #queue >= 25 then table.remove(queue, 1) end
    table.insert(queue, embed)
end
task.spawn(function()
    local lastWarn = 0
    while alive do
        local e = table.remove(queue, 1)
        if e then
            local code = rawSend(e)
            if code == 429 then
                table.insert(queue, 1, e)
                task.wait(3)
            elseif code and (code < 200 or code >= 300) and os.clock() - lastWarn > 10 then
                lastWarn = os.clock()
                log("Discord ❌ ส่งไม่สำเร็จ (" .. tostring(code) .. ")")
            end
            task.wait(1.3)
        else
            task.wait(0.5)
        end
    end
end)

-- ===== อ่านผลสุ่ม =====
local dataIndex = nil
local function buildIndex()
    dataIndex = {}
    for _, m in ipairs(RS:GetDescendants()) do
        if m:IsA("ModuleScript") then
            local ok, data = pcall(require, m)
            if ok and type(data) == "table" then
                local function scan(t, depth)
                    if depth > 3 then return end
                    for k, v in pairs(t) do
                        if type(v) == "table" then
                            local r = v.Rarity or v.rarity or v.Tier or v.tier or v.Grade
                            if r ~= nil and type(k) == "string" and dataIndex[k:lower()] == nil then dataIndex[k:lower()] = tostring(r) end
                            scan(v, depth + 1)
                        end
                    end
                end
                pcall(scan, data, 1)
            end
        end
    end
end

local RANK = {{"exclusive", 4}, {"secret", 3}, {"mythic", 2}, {"legend", 1}}
local function rankOf(r)
    r = r:lower()
    for _, p in ipairs(RANK) do if r:find(p[1], 1, true) then return p[2] end end
    return 0
end
local function entriesOf(result)
    if type(result) ~= "table" then return nil end
    local list = result.results
    local holder = result
    if type(list) ~= "table" and type(result[1]) == "table" then holder = result[1] list = holder.results end
    if type(list) ~= "table" then return nil end
    local out = {}
    for _, e in ipairs(list) do
        if type(e) == "table" and (e.key or e.name or e.id) then table.insert(out, e) end
    end
    if #out == 0 then return nil end
    return out, holder.banner or holder.Banner or holder.box or holder.Box or holder.egg or holder.type
end
local function resolveRarity(e, key)
    local r = (dataIndex and dataIndex[key:lower()]) or e.rarity or e.Rarity or e.tier or e.Tier
    if r ~= nil then return tostring(r) end
    local lower = table.concat(flatten(e), "|"):lower()
    for _, p in ipairs(RANK) do
        if lower:find(p[1], 1, true) then return (p[1]:gsub("^%l", string.upper)) end
    end
    return ""
end
local function isHit(key, rar)
    local rl = rar:lower()
    for name, on in pairs(S.Rarities) do if on and rl:find(name, 1, true) then return true end end
    for w in S.WatchList:gmatch("[^,%s]+") do if key:lower() == w:lower() then return true end end
    return false
end

local tally, tallyBatches, tallyNew, tallyRefund, lastBanner = {}, 0, 0, 0, nil

local function flushSummary(reason)
    if tallyBatches == 0 then return end
    local arr, total = {}, 0
    for k, t in pairs(tally) do arr[#arr + 1] = {k = k, t = t} total = total + t.n end
    table.sort(arr, function(a, b)
        if a.t.rank ~= b.t.rank then return a.t.rank > b.t.rank end
        if a.t.n ~= b.t.n then return a.t.n > b.t.n end
        return a.k < b.k
    end)
    local lines = {}
    for i, a in ipairs(arr) do
        if i > 30 then lines[#lines + 1] = "… และอีก " .. (#arr - 30) .. " ตัว" break end
        local r = a.t.rarity ~= "" and a.t.rarity or (a.t.stars and (tostring(a.t.stars) .. "★") or "?")
        lines[#lines + 1] = string.format("%s **%s** ×%d — %s%s", a.t.rank >= 2 and "🔥" or "•", a.k, a.t.n, r, a.t.new and " (ใหม่)" or "")
    end
    local title = "🎰 สรุปตู้ที่สุ่ม" .. (lastBanner and (" | " .. tostring(lastBanner)) or "")
    local fields = {
        {name = "รอบ (x50)", value = tostring(tallyBatches), inline = true},
        {name = "ตัวทั้งหมด", value = tostring(total), inline = true},
        {name = "ตัวใหม่", value = tostring(tallyNew), inline = true},
    }
    if tallyRefund > 0 then fields[#fields + 1] = {name = "คืนรวม", value = fmtNum(tallyRefund), inline = true} end
    postEmbed(mkEmbed(title, table.concat(lines, "\n"):sub(1, 3800), 5793266, fields))
    tally, tallyBatches, tallyNew, tallyRefund = {}, 0, 0, 0
end

local function handleSummon(entries, banner)
    if not dataIndex then buildIndex() end
    lastBanner = banner or lastBanner
    S.Chars = S.Chars + #entries
    local hits, known = {}, 0
    for _, e in ipairs(entries) do
        local key = tostring(e.key or e.name or e.id)
        local rar = resolveRarity(e, key)
        if rar ~= "" then known = known + 1 end
        local t = tally[key]
        if not t then t = {n = 0, rarity = rar, rank = rankOf(rar), stars = e.stars, new = false} tally[key] = t end
        t.n = t.n + 1
        if e.new then t.new = true tallyNew = tallyNew + 1 end
        if type(e.refund) == "number" then tallyRefund = tallyRefund + e.refund end
        if isHit(key, rar) then
            S.Hits = S.Hits + 1
            hits[key] = hits[key] or {n = 0, rar = rar, new = false}
            hits[key].n = hits[key].n + 1
            if e.new then hits[key].new = true end
        end
    end
    if S.NotifyHit then
        local lines = {}
        for k, h in pairs(hits) do
            lines[#lines + 1] = string.format("🔥 **%s** ×%d — %s%s", k, h.n, h.rar ~= "" and h.rar or "ตามรายชื่อ", h.new and " (ใหม่)" or "")
        end
        if #lines > 0 then
            table.sort(lines)
            postEmbed(mkEmbed("🎉 " .. BRAND .. " | ได้ตัวละครหายาก!", table.concat(lines, "\n"):sub(1, 3800), 16711680))
        end
    end
    tallyBatches = tallyBatches + 1
    if known == 0 and tallyBatches == 1 and next(tally) then
        log("อ่านความหายากไม่ได้ → ใส่ชื่อตัวในช่อง 'ชื่อตัวที่ต้องแจ้ง'")
    end
    if S.NotifySummary and tallyBatches >= math.max(1, S.SummaryEvery) then flushSummary("ครบรอบ") end
end
-- ===== จบเรด =====
local CUR_KW = {"gem", "diamond", "crystal", "gold", "coin", "cash", "เพชร"}
local function readCurrencies()
    local t = {}
    local function consider(name, v)
        if type(v) ~= "number" then return end
        local ln = name:lower()
        for _, k in ipairs(CUR_KW) do if ln:find(k, 1, true) then t[name] = v return end end
    end
    for _, c in ipairs(LP:GetChildren()) do
        if c.Name ~= "PlayerGui" then
            if c:IsA("NumberValue") or c:IsA("IntValue") then consider(c.Name, c.Value) end
            for _, d in ipairs(c:GetDescendants()) do
                if d:IsA("NumberValue") or d:IsA("IntValue") then consider(d.Name, d.Value) end
            end
        end
    end
    for k, v in pairs(LP:GetAttributes()) do consider(k, v) end
    return t
end
local history = {}
task.spawn(function()
    while alive do
        if S.NotifyRaid then
            table.insert(history, readCurrencies())
            if #history > 5 then table.remove(history, 1) end
        end
        task.wait(2)
    end
end)

local LOOT_NUM = {"gem", "diamond", "crystal", "gold", "coin", "cash", "exp", "amount", "count"}
local LOOT_STR = {"gear", "item", "equip", "weapon", "armor", "relic", "reward", "drop", "name", "key", "id"}
local function lootLines(v, out, keyName, depth)
    if depth > 5 or #out >= 20 then return out end
    if type(v) == "table" then
        for k, x in pairs(v) do lootLines(x, out, type(k) == "string" and k or keyName, depth + 1) end
    elseif keyName then
        local kn = keyName:lower()
        if type(v) == "number" and hasAny(kn, LOOT_NUM) then out[#out + 1] = "• " .. keyName .. ": " .. fmtNum(v)
        elseif type(v) == "string" and hasAny(kn, LOOT_STR) then out[#out + 1] = "• " .. keyName .. ": " .. v end
    end
    return out
end

local function onRaidEnd(source, args, text)
    if os.clock() - S.LastRaid < 20 then return end
    S.LastRaid = os.clock()
    S.Raids = S.Raids + 1
    task.spawn(function()
        local before = history[1] or {}
        S.PauseUntil = os.clock() + 4
        task.wait(4)
        local after = readCurrencies()
        local gain = {}
        for n, v in pairs(after) do
            local b = before[n]
            if b and v - b > 0 then gain[#gain + 1] = "• " .. n .. ": +" .. fmtNum(v - b) end
        end
        table.sort(gain)
        local loot = args and lootLines(args, {}, nil, 0) or {}
        local fields = {}
        if #loot > 0 then fields[#fields + 1] = {name = "ของที่เกมแจ้ง", value = table.concat(loot, "\n"):sub(1, 1000)} end
        if #gain > 0 then fields[#fields + 1] = {name = "เพิ่มขึ้นในกระเป๋า", value = table.concat(gain, "\n"):sub(1, 1000)} end
        local desc = "จบเรดแล้ว (ตรวจจับจาก: " .. source .. ")"
        if #loot == 0 and #gain == 0 then desc = desc .. "\n```" .. tostring(text or ""):sub(1, 700) .. "```" end
        postEmbed(mkEmbed("🏆 " .. BRAND .. " | จบเรด", desc, 15844367, fields))
        log("แจ้งจบเรดแล้ว (" .. source .. ")")
    end)
end

local RAID_W = {"raid", "boss"}
local REWARD_W = {"reward", "loot", "drop", "victory", "complete", "clear", "finish", "result", "settle"}
local raidDump, seenRaidNames = {}, {}
local function checkRaid(name, args)
    local text = table.concat(flatten(args), "|")
    local low = (name .. " " .. text):lower()
    if not hasAny(low, RAID_W) then return end
    if S.RaidDebug then
        table.insert(raidDump, {name = name, text = text:sub(1, 300)})
        if #raidDump > 6 then table.remove(raidDump, 1) end
        if not seenRaidNames[name] then seenRaidNames[name] = true log("เห็นอีเวนต์เรด: " .. name) end
    end
    if S.NotifyRaid and hasAny(low, REWARD_W) then onRaidEnd("อีเวนต์ " .. name, args, text) end
end

local function onEvent(name, ...)
    if not alive then return end
    local args = {...}
    local entries, banner = entriesOf(args)
    if entries then handleSummon(entries, banner) return end
    if S.NotifyRaid or S.RaidDebug then checkRaid(name, args) end
end
local function watch(inst)
    if inst:IsA("RemoteEvent") then
        pcall(function() track(inst.OnClientEvent:Connect(function(...) pcall(onEvent, inst.Name, ...) end)) end)
    end
end
for _, v in ipairs(RS:GetDescendants()) do watch(v) end
track(RS.DescendantAdded:Connect(watch))

-- ตรวจหน้าจอผลเรด (สำรองถ้าเกมไม่ส่งอีเวนต์)
local GUI_REWARD_W = {"รางวัล", "reward", "victory", "ชนะ", "สำเร็จ", "complete"}
local GUI_RAID_W = {"raid", "บุกรุก", "บอส", "boss", "เรด"}
local function isShown(o)
    local cur = o
    while cur and cur ~= game do
        if cur:IsA("GuiObject") and not cur.Visible then return false end
        if cur:IsA("ScreenGui") and not cur.Enabled then return false end
        cur = cur.Parent
    end
    return true
end
task.spawn(function()
    local prev = {}
    while alive do
        task.wait(2)
        if S.NotifyRaid then
            local pg = LP:FindFirstChildOfClass("PlayerGui")
            if pg then
                local cur = {}
                for _, d in ipairs(pg:GetDescendants()) do
                    if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and hasAny(d.Text:lower(), GUI_REWARD_W) and isShown(d) then
                        local sg = d:FindFirstAncestorOfClass("ScreenGui")
                        if not (sg and (sg.Name == "Dentiny_UI" or sg.Name == "Dentiny_Dark")) then
                            local root = d
                            for _ = 1, 4 do if root.Parent and root.Parent:IsA("GuiObject") then root = root.Parent end end
                            local texts = {}
                            for _, t in ipairs(root:GetDescendants()) do
                                if t:IsA("TextLabel") and t.Text ~= "" and isShown(t) then
                                    texts[#texts + 1] = t.Text
                                    if #texts >= 40 then break end
                                end
                            end
                            local block = table.concat(texts, " | ")
                            if hasAny(block:lower(), GUI_RAID_W) then
                                local sig = block:sub(1, 120)
                                cur[sig] = true
                                if not prev[sig] then onRaidEnd("หน้าจอ", nil, block) end
                            end
                        end
                    end
                end
                prev = cur
            end
        end
    end
end)

-- ===== จับ Remote จากการกดในเกม =====
local function handler(self, method, ...)
    if not alive or not S.LearnOn then return end
    if method ~= "FireServer" and method ~= "InvokeServer" then return end
    if checkcaller and checkcaller() then return end
    if typeof(self) ~= "Instance" then return end
    local ok, name = pcall(function() return self.Name end)
    if not ok then return end
    local n = name:lower()
    for _, b in ipairs(NOISE) do if n:find(b, 1, true) then return end end
    S.LearnOn = false
    local args = table.pack(...)
    task.defer(function()
        S.Remote, S.Method, S.Args = self, method, args
        log("จับได้: " .. self.Name .. " (" .. method .. ")")
        saveSoon()
        refreshAll()
    end)
end
local hooked = false
if hookmetamethod and getnamecallmethod then
    local oldNC
    hooked = pcall(function()
        oldNC = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            pcall(handler, self, method, ...)
            return oldNC(self, ...)
        end)
    end)
end
if not hooked and getrawmetatable and getnamecallmethod then
    hooked = pcall(function()
        local mt = getrawmetatable(game)
        local oldNC = mt.__namecall
        if setreadonly then setreadonly(mt, false) elseif make_writeable then make_writeable(mt) end
        local function h(self, ...)
            local method = getnamecallmethod()
            pcall(handler, self, method, ...)
            return oldNC(self, ...)
        end
        mt.__namecall = newcclosure and newcclosure(h) or h
    end)
end
-- ===== เครื่องยนต์สุ่ม x50 =====
local function setRunning(on)
    if on and not S.Remote then log("ยังไม่มี Remote → กด 'จับ Remote ใหม่' แล้วกดสุ่ม x50 ในเกม") return end
    if on == S.Running then return end
    S.Running = on
    if on then
        S.Rounds, S.Chars, S.Hits, S.StartTime, S.FailStreak, S.Backoff = 0, 0, 0, os.clock(), 0, 0
    else
        S.Elapsed = S.Elapsed + (os.clock() - S.StartTime)
        task.spawn(function() flushSummary("หยุดสุ่ม") end)
    end
    log(on and "เริ่มสุ่ม x50" or "หยุดสุ่มแล้ว")
    refreshAll()
end

local pending = 0
task.spawn(function()
    while alive do
        if S.Running and S.Remote and os.clock() >= S.PauseUntil and pending < S.Threads then
            pending = pending + 1
            task.spawn(function()
                local a = S.Args or table.pack()
                local ok, res = pcall(function()
                    if S.Method == "InvokeServer" then return S.Remote:InvokeServer(table.unpack(a, 1, a.n)) end
                    S.Remote:FireServer(table.unpack(a, 1, a.n))
                end)
                pending = pending - 1
                local good = ok and not (type(res) == "table" and res.ok == false)
                if good then
                    S.Rounds = S.Rounds + 1
                    S.FailStreak = 0
                    S.Backoff = math.max(0, S.Backoff - 0.01)
                    if type(res) == "table" then
                        local entries, banner = entriesOf(res)
                        if entries then pcall(handleSummon, entries, banner) end
                    end
                    if S.MaxRounds > 0 and S.Rounds >= S.MaxRounds then
                        log("สุ่มครบ " .. S.MaxRounds .. " รอบแล้ว")
                        setRunning(false)
                    end
                else
                    S.FailStreak = S.FailStreak + 1
                    if S.FailStreak % 5 == 0 then
                        S.Backoff = math.min(1, S.Backoff * 2 + 0.05)
                        log("เซิร์ฟเวอร์ปฏิเสธ → หน่วงเพิ่มเป็น " .. string.format("%.2f", S.Delay + S.Backoff) .. " วิ")
                    end
                    if S.FailStreak >= 30 then
                        log("สุ่มไม่สำเร็จต่อเนื่อง → หยุดอัตโนมัติ (เพชรอาจหมด)")
                        postEmbed(mkEmbed("⛔ " .. BRAND .. " | หยุดสุ่มอัตโนมัติ", "สุ่มไม่สำเร็จต่อเนื่อง 30 ครั้ง (เพชรอาจหมด)", 15548997))
                        setRunning(false)
                    end
                end
            end)
        end
        task.wait(S.Delay + S.Backoff)
    end
end)

-- ===== Anti-AFK =====
track(LP.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end))

-- ===== โหมดมืด =====
local oldUi = guiParent:FindFirstChild("Dentiny_UI")
if oldUi then oldUi:Destroy() end
local oldDark = guiParent:FindFirstChild("Dentiny_Dark")
if oldDark then oldDark:Destroy() end

local darkGui = mk("ScreenGui", {Name = "Dentiny_Dark", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 900, Enabled = false}, guiParent)
local darkBg = mk("Frame", {Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(5, 4, 10), BorderSizePixel = 0, Active = true}, darkGui)
mk("TextLabel", {Position = UDim2.new(0.5, -150, 0.5, -70), Size = UDim2.new(0, 300, 0, 40), BackgroundTransparency = 1,
    Text = "✦ " .. BRAND, TextColor3 = C.Gold, Font = Enum.Font.GothamBlack, TextSize = 30}, darkBg)
local darkStats = mk("TextLabel", {Position = UDim2.new(0.5, -150, 0.5, -26), Size = UDim2.new(0, 300, 0, 70), BackgroundTransparency = 1,
    Text = "", TextColor3 = C.Muted, Font = Enum.Font.GothamMedium, TextSize = 14}, darkBg)
local darkClose = mk("TextButton", {Position = UDim2.new(0.5, -100, 0.5, 54), Size = UDim2.new(0, 200, 0, 40), BackgroundColor3 = C.Purple,
    Text = "🌕  ปิดโหมดมืด", TextColor3 = C.White, Font = Enum.Font.GothamBold, TextSize = 15}, darkBg)
corner(darkClose, 12)
local function setDark(on)
    S.Dark = on
    darkGui.Enabled = on
    pcall(function() RunService:Set3dRenderingEnabled(not on) end)
    refreshAll()
end
darkClose.MouseButton1Click:Connect(function() setDark(false) end)

-- ===== UI หลัก =====
local gui = mk("ScreenGui", {Name = "Dentiny_UI", ResetOnSpawn = false, DisplayOrder = 800}, guiParent)
local vh = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y) or 600
local H = math.clamp(vh - 30, 260, 470)
local main = mk("Frame", {Size = UDim2.new(0, 330, 0, H), Position = UDim2.new(0, 64, 0, 15), BackgroundColor3 = C.White,
    BorderSizePixel = 0, ClipsDescendants = true}, gui)
corner(main, 16)
gradient(main, Color3.fromRGB(34, 27, 66), Color3.fromRGB(14, 12, 28), 90)
stroke(main, C.Purple, 2, 0.15)

local header = mk("Frame", {Size = UDim2.new(1, 0, 0, 54), BackgroundTransparency = 1, Active = true}, main)
local brandLbl = mk("TextLabel", {Position = UDim2.new(0, 16, 0, 6), Size = UDim2.new(1, -70, 0, 26), BackgroundTransparency = 1,
    Text = "✦ " .. BRAND, TextColor3 = C.White, Font = Enum.Font.GothamBlack, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left}, header)
gradient(brandLbl, C.Gold, C.Pink, 0)
mk("TextLabel", {Position = UDim2.new(0, 16, 0, 33), Size = UDim2.new(1, -70, 0, 14), BackgroundTransparency = 1, Text = GAME_NAME,
    TextColor3 = C.Muted, Font = Enum.Font.GothamMedium, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left}, header)
local closeBtn = mk("TextButton", {Position = UDim2.new(1, -44, 0, 11), Size = UDim2.new(0, 30, 0, 30), BackgroundColor3 = C.Card,
    Text = "–", TextColor3 = C.White, Font = Enum.Font.GothamBold, TextSize = 18}, header)
corner(closeBtn, 10)

do
    local dragging, ds, sp
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging, ds, sp = true, i.Position, main.Position
            i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then dragging = false end end)
        end
    end)
    track(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement) then
            local d = i.Position - ds
            main.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end))
end

local logo = mk("TextButton", {Size = UDim2.new(0, 46, 0, 46), Position = UDim2.new(0, 8, 0, 80), BackgroundColor3 = C.Purple,
    Text = "D", TextColor3 = C.White, Font = Enum.Font.GothamBlack, TextSize = 22}, gui)
corner(logo, 23)
stroke(logo, C.Gold, 2, 0)
do
    local dragging, moved, ds, sp = false, false, nil, nil
    logo.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging, moved, ds, sp = true, false, i.Position, logo.Position
            i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then dragging = false end end)
        end
    end)
    track(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement) then
            local d = i.Position - ds
            if d.Magnitude > 8 then moved = true end
            if moved then logo.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y) end
        end
    end))
    logo.MouseButton1Click:Connect(function() if not moved then main.Visible = not main.Visible end end)
    closeBtn.MouseButton1Click:Connect(function() main.Visible = false end)
end

local body = mk("ScrollingFrame", {Position = UDim2.new(0, 0, 0, 56), Size = UDim2.new(1, 0, 1, -56), BackgroundTransparency = 1,
    BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.Purple, CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y}, main)
mk("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center}, body)
mk("UIPadding", {PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)}, body)

local LO = 0
local function lo() LO = LO + 1 return LO end
local function section(text)
    return mk("TextLabel", {Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = text, TextColor3 = C.Gold,
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = lo()}, body)
end
local function makeSwitch(parent, pos, get, set)
    local sw = mk("TextButton", {Position = pos, Size = UDim2.new(0, 46, 0, 24), Text = "", BackgroundColor3 = C.Field, AutoButtonColor = false}, parent)
    corner(sw, 12)
    local knob = mk("Frame", {Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(0, 3, 0, 3), BackgroundColor3 = C.White, BorderSizePixel = 0}, sw)
    corner(knob, 9)
    addRefresh(function()
        local on = get()
        sw.BackgroundColor3 = on and C.Green or C.Field
        knob.Position = on and UDim2.new(1, -21, 0, 3) or UDim2.new(0, 3, 0, 3)
    end)
    sw.MouseButton1Click:Connect(function() set(not get()) saveSoon() refreshAll() end)
end
local function toggleRow(label, get, set)
    local f = mk("Frame", {Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = C.Card, LayoutOrder = lo()}, body)
    corner(f, 10)
    mk("TextLabel", {Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -76, 1, 0), BackgroundTransparency = 1, Text = label,
        TextColor3 = C.Text, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true}, f)
    makeSwitch(f, UDim2.new(1, -58, 0.5, -12), get, set)
end
local function numRow(label, get, set)
    local f = mk("Frame", {Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = C.Card, LayoutOrder = lo()}, body)
    corner(f, 10)
    mk("TextLabel", {Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -110, 1, 0), BackgroundTransparency = 1, Text = label,
        TextColor3 = C.Text, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true}, f)
    local box = mk("TextBox", {Position = UDim2.new(1, -92, 0.5, -14), Size = UDim2.new(0, 82, 0, 28), BackgroundColor3 = C.Field,
        TextColor3 = C.Text, Font = Enum.Font.GothamBold, TextSize = 13, ClearTextOnFocus = false, Text = ""}, f)
    corner(box, 8)
    stroke(box, C.Purple, 1, 0.5)
    addRefresh(function() box.Text = tostring(get()) end)
    box.FocusLost:Connect(function()
        local v = tonumber(box.Text)
        if v and v >= 0 then set(v) saveSoon() end
        box.Text = tostring(get())
    end)
end
local function textRow(placeholder, get, set)
    local box = mk("TextBox", {Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C.Field, TextColor3 = C.Text, PlaceholderText = placeholder,
        PlaceholderColor3 = C.Muted, Text = "", Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = lo()}, body)
    corner(box, 10)
    stroke(box, C.Purple, 1, 0.5)
    mk("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, box)
    addRefresh(function() box.Text = get() end)
    box.FocusLost:Connect(function() set(box.Text) saveSoon() end)
    return box
end
local function button(text, color, cb, h)
    local b = mk("TextButton", {Size = UDim2.new(1, 0, 0, h or 36), BackgroundColor3 = color, Text = text, TextColor3 = C.White,
        Font = Enum.Font.GothamBold, TextSize = 13, LayoutOrder = lo()}, body)
    corner(b, 10)
    b.MouseButton1Click:Connect(cb)
    return b
end

-- สถานะ
local statusPill = mk("Frame", {Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C.Card, LayoutOrder = lo()}, body)
corner(statusPill, 15)
local dot = mk("Frame", {Position = UDim2.new(0, 12, 0.5, -5), Size = UDim2.new(0, 10, 0, 10), BackgroundColor3 = C.Muted, BorderSizePixel = 0}, statusPill)
corner(dot, 5)
local statusText = mk("TextLabel", {Position = UDim2.new(0, 30, 0, 0), Size = UDim2.new(1, -40, 1, 0), BackgroundTransparency = 1,
    Text = "หยุดอยู่", TextColor3 = C.Text, Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left}, statusPill)

local grid = mk("Frame", {Size = UDim2.new(1, 0, 0, 120), BackgroundTransparency = 1, LayoutOrder = lo()}, body)
mk("UIGridLayout", {CellSize = UDim2.new(0.5, -4, 0, 56), CellPadding = UDim2.new(0, 8, 0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, grid)
local function statCard(caption, accent, idx)
    local f = mk("Frame", {BackgroundColor3 = C.Card, LayoutOrder = idx}, grid)
    corner(f, 12)
    stroke(f, accent, 1, 0.6)
    local v = mk("TextLabel", {Position = UDim2.new(0, 10, 0, 6), Size = UDim2.new(1, -20, 0, 28), BackgroundTransparency = 1, Text = "0",
        TextColor3 = accent, Font = Enum.Font.GothamBold, TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left}, f)
    mk("TextLabel", {Position = UDim2.new(0, 10, 0, 34), Size = UDim2.new(1, -20, 0, 16), BackgroundTransparency = 1, Text = caption,
        TextColor3 = C.Muted, Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left}, f)
    return v
end
local vRounds = statCard("รอบสุ่ม (x50)", C.Purple, 1)
local vChars = statCard("ตัวที่ได้", C.Gold, 2)
local vHits = statCard("Mythic ขึ้นไป", C.Pink, 3)
local vRaids = statCard("เรดที่จบ", C.Green, 4)

local startBtn = button("▶  เริ่มสุ่ม x50", C.Green, function() setRunning(not S.Running) end, 46)
startBtn.TextSize = 17
gradient(startBtn, C.White, Color3.fromRGB(180, 180, 180), 90)
addRefresh(function()
    startBtn.Text = S.Running and "⏹  หยุดสุ่ม" or "▶  เริ่มสุ่ม x50"
    startBtn.BackgroundColor3 = S.Running and C.Red or C.Green
    dot.BackgroundColor3 = S.Running and C.Green or C.Muted
end)
-- ตั้งค่าสุ่ม
section("การสุ่ม")
local remoteLbl = mk("TextLabel", {Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = "", TextColor3 = C.Muted,
    Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = lo()}, body)
addRefresh(function()
    if S.LearnOn then remoteLbl.Text = "⏳ กดสุ่ม x50 ในเกมหนึ่งครั้ง..."
    elseif S.Remote then
        local a = S.Args or table.pack()
        local t = {}
        for i = 1, a.n do t[i] = type(a[i]) == "table" and "{..}" or tostring(a[i]) end
        remoteLbl.Text = "Remote: " .. S.Remote.Name .. " (" .. (a.n > 0 and table.concat(t, ", "):sub(1, 30) or "ไม่มีค่า") .. ")"
    else remoteLbl.Text = "ยังไม่ได้เลือก Remote" end
end)
numRow("หน่วงต่อรอบ (วิ)", function() return S.Delay end, function(v) S.Delay = v end)
numRow("ยิงพร้อมกันกี่เส้น (1-8)", function() return S.Threads end, function(v) S.Threads = math.clamp(math.floor(v), 1, 8) end)
numRow("หยุดหลังกี่รอบ (0=ไม่จำกัด)", function() return S.MaxRounds end, function(v) S.MaxRounds = math.floor(v) end)
button("🎯  จับ Remote/ตู้ใหม่ (แล้วกดสุ่ม x50 ในตู้ที่ต้องการ)", C.Card, function()
    if not hooked then log("executor นี้ดักไม่ได้ → ใช้ Roll เริ่มต้น") return end
    S.LearnOn = not S.LearnOn
    refreshAll()
end, 34)

-- Discord
section("DISCORD")
local hookBox = mk("TextBox", {Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C.Field, TextColor3 = C.Text, PlaceholderText = "วางลิงก์ webhook ตรงนี้",
    PlaceholderColor3 = C.Muted, Text = S.Webhook, Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = lo()}, body)
corner(hookBox, 10)
stroke(hookBox, C.Purple, 1, 0.5)
mk("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, hookBox)
hookBox.FocusLost:Connect(function() S.Webhook = (hookBox.Text:gsub("%s+", "")) saveSoon() end)
button("💾  บันทึก + ทดสอบ Discord", C.Purple, function()
    S.Webhook = (hookBox.Text:gsub("%s+", ""))
    save()
    task.spawn(function()
        if not S.Webhook:find("^https://") then log("ยังไม่ได้ใส่ลิงก์ webhook") return end
        local code = rawSend(mkEmbed("✅ " .. BRAND .. " | ทดสอบ webhook", "เชื่อมต่อสำเร็จ", 5763719))
        log((code and code >= 200 and code < 300) and "Discord ✅ ส่งสำเร็จ" or ("Discord ❌ ส่งไม่สำเร็จ (" .. tostring(code) .. ")"))
    end)
end)
toggleRow("แจ้งสรุปตู้ (รายชื่อตัวที่ได้)", function() return S.NotifySummary end, function(v) S.NotifySummary = v end)
numRow("สรุปทุกกี่รอบ", function() return S.SummaryEvery end, function(v) S.SummaryEvery = math.max(1, math.floor(v)) end)
toggleRow("แจ้งทันทีเมื่อได้ตัวหายาก", function() return S.NotifyHit end, function(v) S.NotifyHit = v end)
local pillRow = mk("Frame", {Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, LayoutOrder = lo()}, body)
mk("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, pillRow)
local pillColors = {mythic = C.Pink, secret = C.Gold, exclusive = C.Purple}
for i, name in ipairs({"mythic", "secret", "exclusive"}) do
    local b = mk("TextButton", {Size = UDim2.new(1 / 3, -4, 1, 0), BackgroundColor3 = pillColors[name], Text = name:upper(), TextColor3 = C.White,
        Font = Enum.Font.GothamBold, TextSize = 11, LayoutOrder = i}, pillRow)
    corner(b, 16)
    addRefresh(function()
        b.BackgroundColor3 = S.Rarities[name] and pillColors[name] or C.Field
        b.TextColor3 = S.Rarities[name] and C.White or C.Muted
    end)
    b.MouseButton1Click:Connect(function() S.Rarities[name] = not S.Rarities[name] saveSoon() refreshAll() end)
end
textRow("ชื่อตัวที่ต้องแจ้งเพิ่ม เช่น sunblade, namek", function() return S.WatchList end, function(v) S.WatchList = v end)

-- เรด
section("เรด")
toggleRow("แจ้งเมื่อจบเรด + ของที่ได้", function() return S.NotifyRaid end, function(v) S.NotifyRaid = v end)
toggleRow("โหมดดีบักเรด (จดอีเวนต์ลง Log)", function() return S.RaidDebug end, function(v) S.RaidDebug = v end)
button("🏆  ส่งทดสอบแจ้งเรด", C.Card, function()
    S.LastRaid = 0
    onRaidEnd("ทดสอบ", {gems = 100, gear = "ตัวอย่างเกียร์"}, "ทดสอบ")
end, 32)
button("🔍  ส่งอีเวนต์เรดล่าสุดไป Discord", C.Card, function()
    if #raidDump == 0 then log("ยังไม่มีอีเวนต์เรด → เปิดดีบักแล้วเล่นเรดก่อน") return end
    local lines = {}
    for _, d in ipairs(raidDump) do lines[#lines + 1] = d.name .. ": " .. d.text end
    postEmbed(mkEmbed("🔍 " .. BRAND .. " | อีเวนต์เรดล่าสุด", "```" .. table.concat(lines, "\n"):sub(1, 1800) .. "```", 9807270))
end, 32)

-- โหมดมืด
section("โหมดมืด")
toggleRow("🌑 โหมดมืด (ประหยัดแบต)", function() return S.Dark end, function(v) setDark(v) end)

section("LOG")
logLabel = mk("TextLabel", {Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = C.Field, TextColor3 = C.Muted, Font = Enum.Font.Code,
    TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true,
    Text = "", LayoutOrder = lo()}, body)
corner(logLabel, 10)
mk("UIPadding", {PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, logLabel)

addRefresh(function()
    statusText.Text = S.Running and ("กำลังสุ่ม • " .. fmtTime(elapsed())) or "หยุดอยู่"
end)
task.spawn(function()
    while alive do
        local t = elapsed()
        vRounds.Text = tostring(S.Rounds)
        vChars.Text = tostring(S.Chars)
        vHits.Text = tostring(S.Hits)
        vRaids.Text = tostring(S.Raids)
        statusText.Text = S.Running and ("กำลังสุ่ม • " .. fmtTime(t)) or "หยุดอยู่"
        if S.Dark then
            darkStats.Text = string.format("สุ่ม %d รอบ • ได้ %d ตัว\nMythic ขึ้นไป %d • เรดจบ %d\n%s",
                S.Rounds, S.Chars, S.Hits, S.Raids, S.Running and ("กำลังสุ่ม • " .. fmtTime(t)) or "หยุดอยู่")
        end
        task.wait(0.5)
    end
end)

refreshAll()
log(hooked and "พร้อมแล้ว → วาง webhook แล้วกดเริ่มสุ่ม" or "พร้อมแล้ว (executor นี้จับ Remote ใหม่ไม่ได้ ใช้ Roll เริ่มต้น)")

-- ==========================================================================
-- ANIME PIXEL LEGENDS - RAID-ONLY KAITUN (v9.4.5: CONSOLIDATED + OVERLAY)
-- PlayerGui-first KaitunOverlay • Explicit diagnostics • Webhook/Gear/Raid
-- ==========================================================================

getgenv().KaitunConfig = getgenv().KaitunConfig or {
    Raid = {
        BossId = "raid_gun",
        BossList = { "raid_gun", "rb_golem", "rb_owl" },
        BossLabels = {
            raid_gun = "Arsenal Horror",
            rb_golem = "Siege Golem",
            rb_owl   = "Owl Empress",
        },
        BossDrops = {
            raid_gun = { "eq_rd_gun", "eq_rd_maw", "pet_hound", "md_crimsonhound", "sp_crimsonhound" },
            rb_golem = { "eq_gl_shroud", "eq_gl_tome" },
            rb_owl   = { "eq_tw_scythe", "eq_ew_scythe", "pet_twintail", "crest_twin" },
        },
        BossDifficulties = {
            raid_gun = {
                [1] = { name = "NORMAL",    lv = 60,  recPower = 30000,  gems = 200,  xp = "2 MEDIUM", stones = 1 },
                [2] = { name = "NIGHTMARE", lv = 93,  recPower = 69000,  gems = 600,  xp = "2 LARGE",  stones = 2 },
                [3] = { name = "ABYSS",     lv = 107, recPower = 135000, gems = 1500, xp = "4 LARGE",  stones = 3 },
            },
            rb_golem = {
                [1] = { name = "NORMAL",    lv = 60,  recPower = 37000,  gems = 200,  xp = "2 MEDIUM", stones = 1 },
                [2] = { name = "NIGHTMARE", lv = 93,  recPower = 86000,  gems = 600,  xp = "2 LARGE",  stones = 2 },
                [3] = { name = "ABYSS",     lv = 107, recPower = 168000, gems = 1500, xp = "4 LARGE",  stones = 3 },
            },
            rb_owl = {
                [1] = { name = "NORMAL",    lv = 60,  recPower = 57000,  gems = 200,  xp = "2 MEDIUM", stones = 1 },
                [2] = { name = "NIGHTMARE", lv = 93,  recPower = 132000, gems = 600,  xp = "2 LARGE",  stones = 2 },
                [3] = { name = "ABYSS",     lv = 107, recPower = 258000, gems = 1500, xp = "4 LARGE",  stones = 3 },
            },
        },
        StartDiff = 1,
        TransferToHigherDiff = true,
        AutoEnableRaidFight = true,
        FailCooldownSeconds = 3600,
    },
    Summon = {
        AutoSummon = true,
        AutoOpenBanner = true,
        AutoSummonTick = 1.5,
        BannerPage = "LimitedPage",
        LimitedFocus = "MASK_REAPERS",
        TargetKeywords = { "mask", "reaper", "reapers", "scythemaster" },
        BatchSize = 50,
        ForceBatchOnUnlock = 50,
        MinGemsToSummon = 1000000,
        WaitForGemTarget = true,
        StopOnlyWhenCantAffordBatch = true,
        SummonInterval = 8,
        SkipAnimation = true,
        MaxSkipWaitSeconds = 6,
        StallTimeoutSeconds = 3,
        SkipButtonPath = "",
        AutoSellPets = true,
        SellMaxRarity = "Legendary",
        EstimateSpentWhenNoHudGems = false,
        BatchGemCost = { [1] = 1000, [10] = 10000, [50] = 50000 },
    },
    Gear = {
        SalvageMaxRarity = "Mythic",
        AutoEquipBestGear = true,
        AutoUpgradeGearToPlus5 = true,
        MaxGearUpgradeLevel = 5,
        GearMaintInterval = 15,
    },
    Render = {
        Disable3DRendering = false,
        BlankVoid = false,
        DisableAnimations = true,
    },
    Reconnect = {
        AutoReconnect = true,
        AutoExecute = true,
        ScriptUrl = "",
    },
    Webhook = {
        Enabled = true,
        Url = "",
        CooldownSec = 10,
        BossMilestoneEvery = 25,
    },
    UI = {
        ShowStatsOverlay = true,
        GemLabelPath = "RollBrawl.HUD.Gems.BlueGems.Label",
        LockGemPath = true,
    },
}

local Config = getgenv().KaitunConfig
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil
local LocalPlayer = Players.LocalPlayer

local State = getgenv().KaitunState or {
    Running = true,
    Paused = false,
    CurrentMode = "RaidIdle",
    ActiveRaidBoss = Config.Raid.BossId,
    ActiveRaidDiff = Config.Raid.StartDiff,
    RaidRetryAt = 0,
    RaidProbeRetryAt = 0,
    LastGearMaintAt = 0,
    LastStatusLogAt = 0,

    Gems = nil,
    GemsSpent = 0,
    LastObservedGems = nil,
    Secrets = 0,
    Divines = 0,
    BossesDefeated = 0,
    DefeatedByBoss = {},
    LastDefeatText = "None yet",
    ClearLatch = false,

    GearEquips = 0,
    GearUpgrades = 0,
    LastGearStatus = "Idle",

    SummonBusy = false,
    SummonBusySince = 0,
    SummonAttempts = 0,
    SummonSuccesses = 0,
    LastSummonStatus = "Idle",
    MatchedLimitedTab = "LimitedPage",
}
State.Running = true
getgenv().KaitunState = State

local RemotesRoot = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage:WaitForChild("Remotes", 15)
if not RemotesRoot then
    warn("[Kaitun] ReplicatedStorage.Remotes not found after 15s.")
    return
end

local function resolveHttpRequest()
    local env = (getfenv and getfenv()) or {}
    for _, name in ipairs({ "http_request", "request" }) do
        if type(env[name]) == "function" then return env[name] end
    end
    if type(env.syn) == "table" and type(env.syn.request) == "function" then
        return env.syn.request
    end
    return nil
end

local Webhook = {
    FormatMetrics = function(gems, spent, secrets, divines, bosses)
        return {
            { name = "Gems", value = tostring(gems or "N/A"), inline = true },
            { name = "Spent", value = tostring(spent or 0), inline = true },
            { name = "Bosses", value = tostring(bosses or 0), inline = true },
            { name = "Secrets", value = tostring(secrets or 0), inline = true },
            { name = "Divines", value = tostring(divines or 0), inline = true },
        }
    end,
    Send = function(url, kind, title, description, fields)
        if type(url) ~= "string" or url == "" then return false, "missing_webhook_url" end
        local body = {
            username = "Moon Hub Kaitun",
            embeds = {{
                title = title,
                description = description,
                color = 0x3B82F6,
                fields = fields or {},
                footer = { text = "Anime Pixel Legends • v9.4.5" },
            }},
        }
        local okEnc, encoded = pcall(function() return HttpService:JSONEncode(body) end)
        if not okEnc then return false, "json_encode_failed" end
        local reqFn = resolveHttpRequest()
        if reqFn then
            local ok, res = pcall(function()
                return reqFn({ Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = encoded })
            end)
            if not ok then return false, tostring(res) end
            return true, nil
        end
        local okHttp, errHttp = pcall(function()
            HttpService:PostAsync(url, encoded, Enum.HttpContentType.ApplicationJson, false)
        end)
        return okHttp, errHttp
    end,
}

local WebhookTracker = { LastSentByKey = {}, GemMilestoneSent = false, BossMilestoneBucket = 0, StopSent = false }

local function getRemote(name)
    return RemotesRoot:FindFirstChild(name)
end

local function safeFire(name, ...)
    local r = getRemote(name)
    if not r or not r:IsA("RemoteEvent") then return false, "missing_event" end
    return pcall(r.FireServer, r, ...)
end

local function fireGuiClick(inst)
    if not inst then return false end
    local target = inst:IsA("GuiButton") and inst or (inst:FindFirstAncestorWhichIsA("GuiButton") or inst.Parent)
    if not target then return false end
    local fired = false
    for _, sigName in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down" }) do
        local ok, sig = pcall(function() return target[sigName] end)
        if ok and sig and typeof(sig) == "RBXScriptSignal" and getconnections then
            local okConn, conns = pcall(getconnections, sig)
            if okConn and type(conns) == "table" then
                for _, conn in ipairs(conns) do
                    if conn.Function then
                        pcall(conn.Function)
                        fired = true
                    end
                end
            end
        end
    end
    return fired
end

local function tapAt(x, y)
    if not VirtualInputManager then return false end
    return pcall(function()
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait(0.05)
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
end

local function formatDefeatedBreakdown()
    local parts = {}
    for id, count in pairs(State.DefeatedByBoss) do
        table.insert(parts, string.format("%s:%d", id, count))
    end
    table.sort(parts)
    return #parts > 0 and table.concat(parts, ", ") or "none"
end

local function dispatchWebhook(kind, title, description, fields, dedupeKey, cooldownSec)
    local wCfg = Config.Webhook
    if not wCfg or wCfg.Enabled == false or type(wCfg.Url) ~= "string" or wCfg.Url == "" then return end
    local now = os.clock()
    local key = dedupeKey or kind
    local cd = cooldownSec or wCfg.CooldownSec or 10
    if cd > 0 and (now - (WebhookTracker.LastSentByKey[key] or 0)) < cd then return end
    WebhookTracker.LastSentByKey[key] = now
    task.spawn(function() pcall(Webhook.Send, wCfg.Url, kind, title, description, fields) end)
end

local function setMode(nextMode)
    if State.CurrentMode == nextMode then return end
    local prev = State.CurrentMode
    State.CurrentMode = nextMode
    dispatchWebhook("mode_switch", "Mode Switched", string.format("`%s` -> `%s`", prev, nextMode), nil, "mode:" .. nextMode, 15)
end

local function checkMilestones()
    local minGems = (Config.Summon and Config.Summon.MinGemsToSummon) or 1000000
    if type(State.Gems) == "number" and State.Gems >= minGems and not WebhookTracker.GemMilestoneSent then
        WebhookTracker.GemMilestoneSent = true
        dispatchWebhook("milestone", "Gem Gate Reached", string.format("Reached **%d** gems.", State.Gems), Webhook.FormatMetrics(State.Gems, State.GemsSpent, State.Secrets, State.Divines, State.BossesDefeated), "milestone:gems", 60)
    end
    local every = (Config.Webhook and Config.Webhook.BossMilestoneEvery) or 25
    local bucket = math.floor((State.BossesDefeated or 0) / math.max(1, every))
    if bucket > WebhookTracker.BossMilestoneBucket then
        WebhookTracker.BossMilestoneBucket = bucket
        dispatchWebhook("milestone", "Raid Clear Milestone", string.format("Defeated **%d** bosses (`%s`).", State.BossesDefeated, formatDefeatedBreakdown()), Webhook.FormatMetrics(State.Gems, State.GemsSpent, State.Secrets, State.Divines, State.BossesDefeated), "milestone:boss:" .. tostring(bucket), 30)
    end
end

local function syncGemDelta(currentGems)
    if type(currentGems) ~= "number" then return end
    if State.LastObservedGems ~= nil and currentGems < State.LastObservedGems then
        State.GemsSpent += (State.LastObservedGems - currentGems)
    end
    State.Gems = currentGems
    State.LastObservedGems = currentGems
    checkMilestones()
end

local function recordBossDefeated(bossId, diff)
    local id = tostring(bossId or Config.Raid.BossId)
    State.BossesDefeated += 1
    State.DefeatedByBoss[id] = (State.DefeatedByBoss[id] or 0) + 1
    State.LastDefeatText = string.format("%s (D%d) #%d", id, tonumber(diff) or 1, State.DefeatedByBoss[id])
    checkMilestones()
end

local function getHud()
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    local rb = pg and pg:FindFirstChild("RollBrawl")
    return rb and rb:FindFirstChild("HUD")
end

local function resolveByDotPath(root, dotPath)
    if not root or type(dotPath) ~= "string" or dotPath == "" then return nil end
    local clean = dotPath:gsub("^Players%.[^%.]+%.PlayerGui%.", ""):gsub("^PlayerGui%.", "")
    local cur = root
    for seg in string.gmatch(clean, "[^%.]+") do
        cur = cur and cur:FindFirstChild(seg)
        if not cur then return nil end
    end
    return cur
end

local function parseNumberText(str)
    if type(str) ~= "string" then return nil end
    local cleaned = str:gsub(",", ""):gsub("%s+", "")
    local numPart, suffix = cleaned:match("^([%d%.]+)([KkMmBbTt]?)$")
    local base = tonumber(numPart)
    if base then
        local mult = { K = 1e3, M = 1e6, B = 1e9, T = 1e12 }
        return base * (mult[string.upper(suffix or "")] or 1)
    end
    return tonumber(str:gsub("[^%d]", ""))
end

local function isGuiVisibleChain(inst)
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    local cur = inst
    while cur and cur ~= pg do
        if cur:IsA("GuiObject") and not cur.Visible then return false end
        cur = cur.Parent
    end
    return true
end

local function getDiffMeta(bossId, diff)
    local byBoss = Config.Raid.BossDifficulties and Config.Raid.BossDifficulties[bossId]
    local meta = byBoss and byBoss[diff]
    if meta then return meta end
    local fallbackRec = ({ [1] = 30000, [2] = 69000, [3] = 135000 })[diff] or math.huge
    local fallbackName = ({ [1] = "NORMAL", [2] = "NIGHTMARE", [3] = "ABYSS" })[diff] or ("D" .. tostring(diff))
    return { name = fallbackName, recPower = fallbackRec }
end

local LiveGem = { BoundObj = nil, BoundConn = nil }
local function bindLockedGemLabel()
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    local path = (Config.UI and Config.UI.GemLabelPath) or "RollBrawl.HUD.Gems.BlueGems.Label"
    local obj = resolveByDotPath(pg, path)
    if not obj or not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then return false end
    if LiveGem.BoundObj == obj then return true end
    if LiveGem.BoundConn then pcall(function() LiveGem.BoundConn:Disconnect() end) end
    LiveGem.BoundObj = obj
    local function onChanged()
        local num = parseNumberText(obj.Text or "")
        if num then syncGemDelta(num) end
    end
    onChanged()
    LiveGem.BoundConn = obj:GetPropertyChangedSignal("Text"):Connect(onChanged)
    return true
end

local Hooks
local function callHook(name, ...)
    local fn = Hooks and Hooks[name]
    return type(fn) == "function" and fn(...) or nil
end

local function resolveUiParent()
    -- Prefer PlayerGui first so executor gethui() dimming/veils do not wash out KaitunOverlay
    local pg = LocalPlayer and (LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5))
    if pg then return pg end
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    return nil
end

Hooks = {
    GetTeamPower = function()
        local attr = LocalPlayer and (LocalPlayer:GetAttribute("Power") or LocalPlayer:GetAttribute("TeamPower"))
        if type(attr) == "number" and attr > 0 then return attr end
        local hud = getHud()
        local pLbl = hud and hud:FindFirstChild("panel") and hud.panel:FindFirstChild("TeamPower") and hud.panel.TeamPower:FindFirstChild("Label")
        return (pLbl and pLbl:IsA("TextLabel") and parseNumberText(pLbl.Text or "")) or 0
    end,
    GetGems = function()
        if bindLockedGemLabel() and LiveGem.BoundObj then
            return parseNumberText(LiveGem.BoundObj.Text or "")
        end
        return nil
    end,
    IsRaidClearedVisible = function()
        local hud = getHud()
        local ribbon = hud and hud:FindFirstChild("RaidResult") and hud.RaidResult:FindFirstChild("panel") and hud.RaidResult.panel:FindFirstChild("ribbon") and hud.RaidResult.panel.ribbon:FindFirstChild("Label")
        return ribbon and ribbon:IsA("TextLabel") and isGuiVisibleChain(ribbon) and string.find(string.upper(ribbon.Text), "CLEARED", 1, true) ~= nil
    end,
    EnsureAutoRaid = function()
        if not Config.Raid.AutoEnableRaidFight then return end
        local hud = getHud()
        local lbl = hud and hud:FindFirstChild("RaidAutoFight") and hud.RaidAutoFight:FindFirstChild("Label")
        if lbl and lbl:IsA("TextLabel") and string.find(string.upper(lbl.Text), "OFF", 1, true) then
            fireGuiClick(lbl)
        end
    end,
    StartRaid = function(bossId, diff)
        State.ActiveRaidBoss = bossId
        State.ActiveRaidDiff = diff
        setMode("Raid")
        local now = os.clock()
        local probeCooldown = math.min(Config.Raid.FailCooldownSeconds or 3600, 15)

        local candidates = {}
        for _, inst in ipairs(RemotesRoot:GetDescendants()) do
            if inst:IsA("RemoteFunction") or inst:IsA("RemoteEvent") then
                local lower = string.lower(inst.Name)
                if string.find(lower, "raid", 1, true) or string.find(lower, "boss", 1, true) or string.find(lower, "dungeon", 1, true) then
                    table.insert(candidates, inst)
                end
            end
        end

        local hit = false
        if now >= (State.RaidProbeRetryAt or 0) then
            for _, rem in ipairs(candidates) do
                if rem:IsA("RemoteFunction") then
                    for _, args in ipairs({
                        { "Start", bossId, diff },
                        { "Create", bossId, diff },
                        { "Enter", bossId, diff },
                        { bossId, diff },
                    }) do
                        local ok, res = pcall(rem.InvokeServer, rem, table.unpack(args))
                        if ok and res ~= nil then hit = true; break end
                    end
                elseif rem:IsA("RemoteEvent") then
                    for _, args in ipairs({
                        { "Start", bossId, diff },
                        { "Create", bossId, diff },
                        { bossId, diff },
                    }) do
                        local ok = pcall(rem.FireServer, rem, table.unpack(args))
                        if ok then hit = true; break end
                    end
                end
                if hit then break end
            end

            if not hit then
                State.RaidProbeRetryAt = now + probeCooldown
                State.RaidRetryAt = now + probeCooldown
                setMode("RaidIdle")
                local names = {}
                for _, c in ipairs(candidates) do table.insert(names, c.Name .. ":" .. c.ClassName) end
                State.LastSummonStatus = "Raid remotes: " .. (#names > 0 and table.concat(names, ",") or "none")
                warn("[Kaitun] StartRaid miss. Candidates:", State.LastSummonStatus)
            end
        end
        safeFire("Ready")
    end,
    SummonBatch = function()
        if State.SummonBusy then return end
        State.SummonBusy = true
        State.SummonAttempts += 1
        local batch = Config.Summon.BatchSize or 50
        local pageName = (Config.Summon.LimitedFocus == "FEATURED") and "FeaturedPage" or "LimitedPage"
        local hud = getHud()
        local rollPanel = hud and hud:FindFirstChild("Roll") and hud.Roll:FindFirstChild("panel")
        local pageNode = rollPanel and rollPanel:FindFirstChild(pageName, true)
        local pullBtn = pageNode and pageNode:FindFirstChild("Pull" .. tostring(batch), true)
        if pullBtn then
            local fired = fireGuiClick(pullBtn)
            if not fired and pullBtn.AbsoluteSize.Magnitude > 0 then
                local pos = pullBtn.AbsolutePosition + (pullBtn.AbsoluteSize * 0.5)
                fired = tapAt(pos.X, pos.Y)
            end
            if fired then
                State.SummonSuccesses += 1
                State.LastSummonStatus = string.format("Clicked x%d", batch)
                State.SummonBusy = false
                return
            end
        end
        local r = getRemote("Roll")
        if r and r:IsA("RemoteFunction") then
            local ok, res = pcall(r.InvokeServer, r, pageName, batch)
            if ok then State.SummonSuccesses += 1; State.LastSummonStatus = "RF OK (" .. tostring(res) .. ")" end
        elseif r and r:IsA("RemoteEvent") then
            local ok = pcall(r.FireServer, r, pageName, batch)
            if ok then State.SummonSuccesses += 1; State.LastSummonStatus = "RE OK" end
        end
        State.SummonBusy = false
    end,
}

-- ==========================================================================
-- KAITUN OVERLAY UI (Consolidated + Responsive Bottom Bar + 3D Lock Guard)
-- ==========================================================================
local OverlayApi = { Refresh = function() end, Destroy = function() end }

local function mountKaitunOverlay()
    local parent = resolveUiParent()
    if not parent then return end

    for _, name in ipairs({ "OverlayHUDGui", "KaitunRenderBackdrop", "AplHud", "AplToast", "KaitunOverlay", "KaitunOverlayErr" }) do
        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        if pg and pg:FindFirstChild(name) then pcall(function() pg[name]:Destroy() end) end
        if gethui then
            local ok, h = pcall(gethui)
            if ok and h and h:FindFirstChild(name) then pcall(function() h[name]:Destroy() end) end
        end
    end

    -- Clear any stray full-screen veil frames that could cause the washed-out fog
    for _, container in ipairs({ LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui"), resolveUiParent() }) do
        if container then
            for _, gui in ipairs(container:GetChildren()) do
                if gui:IsA("ScreenGui") and gui.Name ~= "KaitunOverlay" then
                    for _, child in ipairs(gui:GetDescendants()) do
                        if child:IsA("Frame") and child.Size == UDim2.new(1, 0, 1, 0) and child.BackgroundTransparency < 0.95 then
                            pcall(function() child.Visible = false end)
                        end
                    end
                end
            end
        end
    end

    local sg = Instance.new("ScreenGui")
    sg.Name = "KaitunOverlay"
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 2147483647
    sg.IgnoreGuiInset = true
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = parent

    local backdrop = Instance.new("Frame")
    backdrop.Name = "Backdrop"
    backdrop.Visible = false
    backdrop.Size = UDim2.new(1, 0, 1, 0)
    backdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    backdrop.BackgroundTransparency = 0
    backdrop.BorderSizePixel = 0
    backdrop.ZIndex = 1
    backdrop.Parent = sg

    local root = Instance.new("Frame")
    root.Name = "Root"
    root.Size = UDim2.new(1, 0, 1, 0)
    root.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
    root.BackgroundTransparency = 0
    root.BorderSizePixel = 0
    root.ZIndex = 5
    root.Parent = sg

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 44)
    header.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
    header.BackgroundTransparency = 0
    header.BorderSizePixel = 0
    header.ZIndex = 6
    header.Parent = root

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(1, -290, 1, 0)
    titleLbl.Position = UDim2.new(0, 16, 0, 0)
    titleLbl.BackgroundTransparency = 1
    titleLbl.TextTransparency = 0
    titleLbl.TextColor3 = Color3.fromRGB(241, 245, 249)
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 15
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Text = "APL v9.4.5 | Booting..."
    titleLbl.ZIndex = 7
    titleLbl.Parent = header

    local function makeHeaderBtn(text, offsetX, width)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, width, 0, 32)
        btn.Position = UDim2.new(1, offsetX, 0.5, -16)
        btn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
        btn.BackgroundTransparency = 0
        btn.BorderSizePixel = 0
        btn.TextTransparency = 0
        btn.TextColor3 = Color3.fromRGB(248, 250, 252)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 12
        btn.Text = text
        btn.ZIndex = 7
        btn.Parent = header
        return btn
    end

    local uisBtn   = makeHeaderBtn("UIS",   -268, 54)
    local minBtn   = makeHeaderBtn("-",     -206, 42)
    local pauseBtn = makeHeaderBtn("PAUSE", -156, 142)

    local bodyFrame = Instance.new("Frame")
    bodyFrame.Size = UDim2.new(1, -32, 1, -124)
    bodyFrame.Position = UDim2.new(0, 16, 0, 56)
    bodyFrame.BackgroundTransparency = 1
    bodyFrame.ZIndex = 6
    bodyFrame.Parent = root

    local statsLbl = Instance.new("TextLabel")
    statsLbl.Size = UDim2.new(1, 0, 1, 0)
    statsLbl.BackgroundTransparency = 1
    statsLbl.TextTransparency = 0
    statsLbl.TextColor3 = Color3.fromRGB(226, 232, 240)
    statsLbl.Font = Enum.Font.Code
    statsLbl.TextSize = 15
    statsLbl.TextXAlignment = Enum.TextXAlignment.Left
    statsLbl.TextYAlignment = Enum.TextYAlignment.Top
    statsLbl.TextWrapped = true
    statsLbl.ZIndex = 7
    statsLbl.Parent = bodyFrame

    local bottomBar = Instance.new("ScrollingFrame")
    bottomBar.Size = UDim2.new(1, -24, 0, 48)
    bottomBar.Position = UDim2.new(0, 12, 1, -58)
    bottomBar.BackgroundTransparency = 1
    bottomBar.BorderSizePixel = 0
    bottomBar.ScrollBarThickness = 3
    bottomBar.ScrollingDirection = Enum.ScrollingDirection.X
    bottomBar.AutomaticCanvasSize = Enum.AutomaticSize.X
    bottomBar.CanvasSize = UDim2.new(0, 0, 0, 0)
    bottomBar.ZIndex = 6
    bottomBar.Parent = root

    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.Padding = UDim.new(0, 6)
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Parent = bottomBar

    local function makeActionBtn(label, w)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, w or 72, 0, 38)
        b.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
        b.BackgroundTransparency = 0
        b.BorderSizePixel = 0
        b.TextTransparency = 0
        b.TextColor3 = Color3.fromRGB(241, 245, 249)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 11
        b.Text = label
        b.ZIndex = 7
        b.Parent = bottomBar
        return b
    end

    local bossBtn  = makeActionBtn("BOSS", 68)
    local diffBtn  = makeActionBtn("D" .. tostring(Config.Raid.StartDiff or 1), 52)
    local focusBtn = makeActionBtn("LIM-MR", 74)
    local batchBtn = makeActionBtn("x" .. tostring(Config.Summon.BatchSize or 50), 54)
    local sumBtn   = makeActionBtn("SUM: ON", 82)
    local d3Btn    = makeActionBtn("3D: ON", 96)
    local bgBtn    = makeActionBtn("BG: OFF", 76)
    local dropsBtn = makeActionBtn("DROPS", 74)
    local rollBtn  = makeActionBtn("ROLL", 66)
    local rstBtn   = makeActionBtn("RST", 58)

    local miniPill = Instance.new("TextButton")
    miniPill.Visible = false
    miniPill.Size = UDim2.new(0, 260, 0, 32)
    miniPill.Position = UDim2.new(0.5, -130, 0, 8)
    miniPill.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
    miniPill.BackgroundTransparency = 0
    miniPill.BorderSizePixel = 0
    miniPill.TextTransparency = 0
    miniPill.TextColor3 = Color3.fromRGB(241, 245, 249)
    miniPill.Font = Enum.Font.GothamBold
    miniPill.TextSize = 12
    miniPill.Text = "APL v9.4.5 (Tap to Expand)"
    miniPill.ZIndex = 10
    miniPill.Parent = sg

    local showDrops = false
    local bgCover = false
    local d3Label = "3D: ON"

    local function syncBackdrop()
        backdrop.Visible = (not root.Visible) and bgCover
        bgBtn.Text = bgCover and "BG: ON" or "BG: OFF"
    end

    local function apply3dToggle()
        local disable3d = Config.Render.Disable3DRendering == true
        local ok = pcall(function() RunService:Set3dRenderingEnabled(not disable3d) end)
        if not disable3d then
            d3Label = "3D: ON"
        elseif ok then
            d3Label = "3D: OFF"
        else
            d3Label = "3D: LOCKED"
        end
        d3Btn.Text = d3Label
    end

    uisBtn.MouseButton1Click:Connect(function()
        Config.UI.ShowStatsOverlay = not (Config.UI.ShowStatsOverlay ~= false)
        bodyFrame.Visible = Config.UI.ShowStatsOverlay ~= false
    end)
    minBtn.MouseButton1Click:Connect(function()
        root.Visible = false
        miniPill.Visible = true
        syncBackdrop()
    end)
    miniPill.MouseButton1Click:Connect(function()
        root.Visible = true
        miniPill.Visible = false
        syncBackdrop()
    end)
    pauseBtn.MouseButton1Click:Connect(function()
        State.Paused = not State.Paused
        pauseBtn.Text = State.Paused and "RESUME" or "PAUSE"
    end)
    bossBtn.MouseButton1Click:Connect(function()
        local list = Config.Raid.BossList
        local idx = 1
        for i, id in ipairs(list) do
            if id == State.ActiveRaidBoss then idx = (i % #list) + 1; break end
        end
        State.ActiveRaidBoss = list[idx]
        Config.Raid.BossId = State.ActiveRaidBoss
        task.spawn(Hooks.StartRaid, State.ActiveRaidBoss, State.ActiveRaidDiff)
    end)
    diffBtn.MouseButton1Click:Connect(function()
        State.ActiveRaidDiff = (tonumber(State.ActiveRaidDiff) or 1) % 3 + 1
        Config.Raid.StartDiff = State.ActiveRaidDiff
        task.spawn(Hooks.StartRaid, State.ActiveRaidBoss, State.ActiveRaidDiff)
    end)
    focusBtn.MouseButton1Click:Connect(function()
        if Config.Summon.LimitedFocus == "MASK_REAPERS" then
            Config.Summon.LimitedFocus = "FEATURED"
            focusBtn.Text = "FEAT"
        else
            Config.Summon.LimitedFocus = "MASK_REAPERS"
            focusBtn.Text = "LIM-MR"
        end
    end)
    batchBtn.MouseButton1Click:Connect(function()
        local order = { 1, 10, 50 }
        local cur = tonumber(Config.Summon.BatchSize) or 50
        local nextVal = order[1]
        for i, v in ipairs(order) do
            if v == cur then nextVal = order[(i % #order) + 1]; break end
        end
        Config.Summon.BatchSize = nextVal
        batchBtn.Text = "x" .. tostring(nextVal)
    end)
    sumBtn.MouseButton1Click:Connect(function()
        Config.Summon.AutoSummon = not (Config.Summon.AutoSummon ~= false)
        sumBtn.Text = Config.Summon.AutoSummon and "SUM: ON" or "SUM: OFF"
    end)
    d3Btn.MouseButton1Click:Connect(function()
        Config.Render.Disable3DRendering = not (Config.Render.Disable3DRendering == true)
        apply3dToggle()
    end)
    bgBtn.MouseButton1Click:Connect(function()
        bgCover = not bgCover
        syncBackdrop()
    end)
    dropsBtn.MouseButton1Click:Connect(function() showDrops = not showDrops end)
    rollBtn.MouseButton1Click:Connect(function() task.spawn(Hooks.SummonBatch) end)
    rstBtn.MouseButton1Click:Connect(function()
        State.GemsSpent, State.Secrets, State.Divines, State.BossesDefeated = 0, 0, 0, 0
        State.DefeatedByBoss, State.LastDefeatText = {}, "None yet"
        State.RaidProbeRetryAt, State.RaidRetryAt = 0, 0
    end)

    OverlayApi.Refresh = function()
        if not sg or not sg.Parent then return end
        local bossId = State.ActiveRaidBoss or Config.Raid.BossId
        local bossLabel = (Config.Raid.BossLabels and Config.Raid.BossLabels[bossId]) or bossId
        local diff = tonumber(State.ActiveRaidDiff) or 1
        local meta = getDiffMeta(bossId, diff)
        local liveGems = callHook("GetGems") or State.Gems
        local power = callHook("GetTeamPower") or 0
        local lv = LocalPlayer and (LocalPlayer:GetAttribute("Level") or LocalPlayer:GetAttribute("Lv")) or "?"
        local retryRem = math.max(0, math.ceil((State.RaidRetryAt or 0) - os.clock()))
        local gemText = type(liveGems) == "number" and tostring(liveGems) or "N/A"
        local drops = (Config.Raid.BossDrops and Config.Raid.BossDrops[bossId]) or {}

        titleLbl.Text = string.format("APL v9.4.5 | %s | Gems:%s", tostring(bossLabel), gemText)
        pauseBtn.Text = State.Paused and "RESUME" or "PAUSE"
        diffBtn.Text = "D" .. tostring(diff)
        batchBtn.Text = "x" .. tostring(Config.Summon.BatchSize or 50)
        sumBtn.Text = (Config.Summon.AutoSummon ~= false) and "SUM: ON" or "SUM: OFF"
        d3Btn.Text = d3Label
        bgBtn.Text = bgCover and "BG: ON" or "BG: OFF"

        statsLbl.Text = table.concat({
            string.format("Lv: %s | Power: %s | Mode: %s", tostring(lv), tostring(power), tostring(State.CurrentMode)),
            string.format("Boss: %s (%s) | Diff: %s (Rec %s)", tostring(bossLabel), tostring(bossId), tostring(meta.name), tostring(meta.recPower)),
            string.format("Focus: %s (x%s) | Tab: %s", tostring(Config.Summon.LimitedFocus), tostring(Config.Summon.BatchSize), tostring(State.MatchedLimitedTab)),
            string.format("Gems: %s%s | Spent: %s", gemText, LiveGem.BoundObj and " [LOCKED]" or "", tostring(State.GemsSpent or 0)),
            string.format("Secrets: %s | Divines: %s", tostring(State.Secrets or 0), tostring(State.Divines or 0)),
            string.format("Bosses Defeated: %s | Retry: %ds", tostring(State.BossesDefeated or 0), retryRem),
            string.format("Last Clear: %s", tostring(State.LastDefeatText or "None yet")),
            string.format("Breakdown: %s", formatDefeatedBreakdown()),
            showDrops and ("Drops: " .. table.concat(drops, ", ")) or ("Drops (" .. tostring(#drops) .. " items) -> tap DROPS"),
            string.format("Summon: %s (%d/%d)", tostring(State.LastSummonStatus), State.SummonSuccesses or 0, State.SummonAttempts or 0),
            string.format("GemPath: %s", tostring(Config.UI.GemLabelPath)),
        }, "\n")
    end

    OverlayApi.Destroy = function() if sg and sg.Parent then sg:Destroy() end end
    syncBackdrop()
    OverlayApi.Refresh()
end

local okMount, mountErr = pcall(mountKaitunOverlay)
if not okMount then
    warn("[KaitunOverlay] mount failed:", tostring(mountErr))
end

task.spawn(function()
    while State.Running do
        if not State.Paused then
            local g = callHook("GetGems")
            if type(g) == "number" then syncGemDelta(g) end
            if callHook("IsRaidClearedVisible") then
                recordBossDefeated(State.ActiveRaidBoss, State.ActiveRaidDiff)
            end
            callHook("EnsureAutoRaid")
            if Config.Summon.AutoSummon then
                local minGems = Config.Summon.MinGemsToSummon or 0
                if not Config.Summon.WaitForGemTarget or (type(State.Gems) == "number" and State.Gems >= minGems) then
                    callHook("SummonBatch")
                end
            end
        end
        pcall(OverlayApi.Refresh)
        task.wait(Config.Summon.AutoSummonTick or 1.5)
    end
end)

-- ==========================================================================
-- ANIME PIXEL LEGENDS - RAID-ONLY KAITUN (v9.4.5: GEAR +5 + 1M X50 GATE)
-- Full update: Adapter + Webhook.Send() + Hardened OverlayHUD + Fallback HUD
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
        BlankVoid = true,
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
        Width = 680,
        Height = 416,
        MinWidth = 320,
        MinHeight = 200,
        MaxWidth = 760,
        MaxHeight = 540,
        UseLegacyDraggable = false,
        GemLabelPath = "RollBrawl.HUD.Gems.BlueGems.Label",
        LockGemPath = true,
    },
}

local Config = getgenv().KaitunConfig
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil
local LocalPlayer = Players.LocalPlayer

local RemotesRoot = ReplicatedStorage:WaitForChild("Remotes", 15)
if not RemotesRoot then
    warn("[Kaitun] ReplicatedStorage.Remotes not found.")
    return
end

-- ==========================================================================
-- MODULE RESOLUTION (OVERLAY_HUD, WEBHOOK, ADAPTER)
-- ==========================================================================
local function loadModule(name)
    local env = (getfenv and getfenv()) or {}
    if type(env.require) == "function" and script and script.Parent then
        local child = script.Parent:FindFirstChild(name)
        if child and child:IsA("ModuleScript") then
            local ok, mod = pcall(require, child)
            if ok and type(mod) == "table" then
                return mod
            end
        end
    end
    return nil
end

local OverlayHUD = loadModule("OverlayHUD") or loadModule("overlay_hud")
local Webhook = loadModule("webhook") or {
    FormatMetrics = function(gems, spent, secrets, divines, bosses)
        return {
            { name = "Gems", value = tostring(gems or "N/A"), inline = true },
            { name = "Spent", value = tostring(spent or 0), inline = true },
            { name = "Bosses", value = tostring(bosses or 0), inline = true },
            { name = "Secrets", value = tostring(secrets or 0), inline = true },
            { name = "Divines", value = tostring(divines or 0), inline = true },
        }
    end,
    Send = function(adapter, url, kind, title, description, fields)
        if type(url) ~= "string" or url == "" then
            return false, "missing_webhook_url"
        end
        local colors = {
            session_start  = 0x3B82F6,
            mode_switch    = 0x6366F1,
            rare_drop      = 0xEC4899,
            milestone      = 0x10B981,
            threshold_stop = 0xF59E0B,
        }
        local body = {
            username = "Moon Hub Kaitun",
            embeds = {{
                title = title,
                description = description,
                color = colors[kind] or 0x64748B,
                fields = fields or {},
                footer = { text = "Anime Pixel Legends • v9.4.5" },
            }},
        }
        local okEnc, encoded = pcall(function() return HttpService:JSONEncode(body) end)
        if not okEnc then return false, "json_encode_failed" end
        return adapter.postWebhook(url, encoded)
    end,
}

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

local Adapter = {
    postWebhook = function(url, jsonBody)
        local reqFn = resolveHttpRequest()
        if reqFn then
            local ok, res = pcall(function()
                return reqFn({
                    Url = url,
                    Method = "POST",
                    Headers = { ["Content-Type"] = "application/json" },
                    Body = jsonBody,
                })
            end)
            if not ok then return false, tostring(res) end
            local code = (type(res) == "table" and (res.StatusCode or res.Status or 200)) or 200
            if type(code) == "number" and (code < 200 or code >= 300) then
                return false, "http_" .. tostring(code)
            end
            return true, nil
        end
        local okHttp, errHttp = pcall(function()
            HttpService:PostAsync(url, jsonBody, Enum.HttpContentType.ApplicationJson, false)
        end)
        if not okHttp then return false, tostring(errHttp) end
        return true, nil
    end,
}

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
    local target = inst
    if not target:IsA("GuiButton") then
        target = inst:FindFirstAncestorWhichIsA("GuiButton") or inst.Parent
    end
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

local function tapScreenCenter()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    return tapAt(math.floor(vp.X * 0.5), math.floor(vp.Y * 0.88))
end

-- ==========================================================================
-- STATE & WEBHOOK DISPATCH
-- ==========================================================================
local State = {
    Running = true,
    Paused = true,
    CurrentMode = "Paused",
    ActiveRaidBoss = Config.Raid.BossId,
    ActiveRaidDiff = Config.Raid.StartDiff,
    RaidRetryAt = 0,
    RaidProbeRetryAt = 0,
    LastGearMaintAt = 0,
    BackdropRef = nil,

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
    WebhookStatus = "Idle",
    WebhookKind = "idle",
}

local WebhookTracker = {
    LastSentByKey = {},
    GemMilestoneSent = false,
    BossMilestoneBucket = 0,
    StopSent = false,
}

local HudInstance = nil
local Hooks -- Forward-declared

local function callHook(name, ...)
    local fn = Hooks and Hooks[name]
    if type(fn) == "function" then
        return fn(...)
    end
    return nil
end

local function formatDefeatedBreakdown()
    local parts = {}
    for id, count in pairs(State.DefeatedByBoss) do
        table.insert(parts, string.format("%s:%d", id, count))
    end
    table.sort(parts)
    return #parts > 0 and table.concat(parts, ", ") or "none"
end

local function pushHudState()
    if not HudInstance or type(HudInstance.Update) ~= "function" then return end
    local label = (Config.Raid.BossLabels and Config.Raid.BossLabels[State.ActiveRaidBoss]) or State.ActiveRaidBoss
    local diffMeta = (Config.Raid.BossDifficulties
        and Config.Raid.BossDifficulties[State.ActiveRaidBoss]
        and Config.Raid.BossDifficulties[State.ActiveRaidBoss][State.ActiveRaidDiff])
        or { name = "NORMAL", recPower = 30000 }

    pcall(function()
        HudInstance:Update({
            mode = State.CurrentMode,
            bossProgress = string.format("%s D%d (%s)", label, State.ActiveRaidDiff, diffMeta.name),
            gems = State.Gems or 0,
            summons = State.SummonSuccesses,
            isRunning = State.Running and not State.Paused,
            renderSaver = Config.Render and Config.Render.Disable3DRendering == true,
            autoSummon = Config.Summon and Config.Summon.AutoSummon == true,
            webhookUrl = Config.Webhook and Config.Webhook.Url or "",
            webhookStatus = State.WebhookStatus,
            webhookKind = State.WebhookKind,
        })
    end)
end

local function dispatchWebhook(kind, title, description, fields, dedupeKey, cooldownSec, onResult)
    local wCfg = Config.Webhook
    if not wCfg or wCfg.Enabled == false then
        if onResult then onResult(false, "disabled") end
        return
    end
    local url = wCfg.Url
    if type(url) ~= "string" or url == "" then
        if onResult then onResult(false, "missing_url") end
        return
    end

    local now = os.clock()
    local key = dedupeKey or kind
    local cd = cooldownSec or wCfg.CooldownSec or 10
    if cd > 0 and (now - (WebhookTracker.LastSentByKey[key] or 0)) < cd then
        if onResult then onResult(false, "cooldown") end
        return
    end
    WebhookTracker.LastSentByKey[key] = now

    State.WebhookKind = "sending"
    State.WebhookStatus = "Sending..."
    pushHudState()

    task.spawn(function()
        local ok, err = pcall(function()
            return Webhook.Send(Adapter, url, kind, title, description, fields)
        end)
        if not ok then
            State.WebhookKind = "error"
            State.WebhookStatus = "Error: " .. tostring(err)
            warn("[Webhook] pcall error: " .. tostring(err))
            pushHudState()
            if onResult then onResult(false, tostring(err)) end
        elseif err then
            State.WebhookKind = "error"
            State.WebhookStatus = "Rejected: " .. tostring(err)
            warn("[Webhook] send failed: " .. tostring(err))
            pushHudState()
            if onResult then onResult(false, tostring(err)) end
        else
            State.WebhookKind = "ok"
            State.WebhookStatus = "Sent (OK)"
            pushHudState()
            if onResult then onResult(true, nil) end
        end
    end)
end

local function notifySessionStart()
    dispatchWebhook(
        "session_start",
        "Kaitun Session Started",
        string.format("Boss: `%s` (D%d) | Min Gems Gate: `%s`", State.ActiveRaidBoss, State.ActiveRaidDiff, tostring(Config.Summon.MinGemsToSummon)),
        Webhook.FormatMetrics(State.Gems, State.GemsSpent, State.Secrets, State.Divines, State.BossesDefeated),
        "session_start",
        0
    )
end

local function setMode(nextMode)
    if State.CurrentMode == nextMode then return end
    local prev = State.CurrentMode
    State.CurrentMode = nextMode
    pushHudState()
    dispatchWebhook(
        "mode_switch",
        "Mode Switched",
        string.format("`%s` -> `%s`", prev, nextMode),
        {
            { name = "Boss", value = string.format("%s (D%d)", State.ActiveRaidBoss, State.ActiveRaidDiff), inline = true },
            { name = "Gems", value = tostring(State.Gems or "N/A"), inline = true },
        },
        "mode:" .. nextMode,
        15
    )
end

local function checkMilestones()
    local minGems = (Config.Summon and Config.Summon.MinGemsToSummon) or 1000000
    if type(State.Gems) == "number" and State.Gems >= minGems and not WebhookTracker.GemMilestoneSent then
        WebhookTracker.GemMilestoneSent = true
        dispatchWebhook(
            "milestone",
            "Gem Gate Milestone Reached",
            string.format("Reached **%d** gems (gate: %d).", State.Gems, minGems),
            Webhook.FormatMetrics(State.Gems, State.GemsSpent, State.Secrets, State.Divines, State.BossesDefeated),
            "milestone:gems",
            60
        )
    end

    local every = (Config.Webhook and Config.Webhook.BossMilestoneEvery) or 25
    local bucket = math.floor((State.BossesDefeated or 0) / math.max(1, every))
    if bucket > WebhookTracker.BossMilestoneBucket then
        WebhookTracker.BossMilestoneBucket = bucket
        dispatchWebhook(
            "milestone",
            "Raid Clear Milestone",
            string.format("Defeated **%d** bosses (`%s`).", State.BossesDefeated, formatDefeatedBreakdown()),
            Webhook.FormatMetrics(State.Gems, State.GemsSpent, State.Secrets, State.Divines, State.BossesDefeated),
            "milestone:boss:" .. tostring(bucket),
            30
        )
    end
end

local function stopForThreshold(reason)
    if not State.Running then return end
    State.Running = false
    State.Paused = true
    setMode("Stopped")
    if not WebhookTracker.StopSent then
        WebhookTracker.StopSent = true
        dispatchWebhook(
            "threshold_stop",
            "Kaitun Stopped (Threshold Reached)",
            tostring(reason or "Threshold condition met."),
            Webhook.FormatMetrics(State.Gems, State.GemsSpent, State.Secrets, State.Divines, State.BossesDefeated),
            "threshold_stop",
            0
        )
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

-- ==========================================================================
-- SNAPSHOT-WIRED HOOKS, SUMMON REVEAL SKIPPER & GEAR +5 OPTIMIZER
-- ==========================================================================
local GEM_BLOCKLIST = {
    "tiermenu", "price", "pity", "moonkaitunoverlay",
    "battlestatspanel", "headdps", "dps", "damage", "dmg", "wave", "timer", "hp", "health", "kill"
}

local function isBlockedGemPath(fullLower)
    for _, pat in ipairs(GEM_BLOCKLIST) do
        if string.find(fullLower, pat, 1, true) then return true end
    end
    return false
end

local function getHud()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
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
    if string.find(str, "x1", 1, true) and string.find(str, "x10", 1, true) then return nil end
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
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local cur = inst
    while cur and cur ~= pg do
        if cur:IsA("GuiObject") and not cur.Visible then return false end
        cur = cur.Parent
    end
    return true
end

local function resolveBannerPage()
    local focus = Config.Summon.LimitedFocus or "MASK_REAPERS"
    if focus == "FEATURED" then
        Config.Summon.BannerPage = "FeaturedPage"
        return "FeaturedPage"
    end
    Config.Summon.BannerPage = "LimitedPage"
    return "LimitedPage"
end

local function selectMaskOrReaperSubTab(rollPanel, limitedPage)
    if Config.Summon.LimitedFocus ~= "MASK_REAPERS" then
        State.MatchedLimitedTab = "LimitedPage"
        return limitedPage
    end
    local keywords = Config.Summon.TargetKeywords or { "mask", "reaper", "reapers", "scythemaster" }
    for _, root in ipairs({ limitedPage, rollPanel }) do
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("TextButton") or d:IsA("TextLabel") then
                    local txt = string.lower(d.Name .. " " .. d.Text)
                    for _, kw in ipairs(keywords) do
                        if string.find(txt, kw, 1, true) then
                            fireGuiClick(d)
                            State.MatchedLimitedTab = d.Name
                            local pageCandidate = d:FindFirstAncestorWhichIsA("Frame")
                            if pageCandidate and pageCandidate:FindFirstChild("Pull10") then
                                return pageCandidate
                            end
                        end
                    end
                end
            end
        end
    end
    State.MatchedLimitedTab = "LimitedPage"
    return limitedPage
end

local function isSummonRevealActive()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return false, nil end
    for _, d in ipairs(pg:GetDescendants()) do
        if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible and isGuiVisibleChain(d) then
            local full = string.lower(d:GetFullName())
            if not full:find("moonkaitunoverlay") and not full:find("overlayhudgui") and not full:find("roll.panel") then
                local t = string.lower(d.Text or "")
                if t:find("tap for next", 1, true)
                    or t:find("tap to close", 1, true)
                    or t:find("new fighter", 1, true) then
                    return true, d
                end
            end
        end
    end
    return false, nil
end

local function stepSkipSummonPrompt(promptObj)
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local skipPath = Config.Summon and Config.Summon.SkipButtonPath
    if pg and type(skipPath) == "string" and skipPath ~= "" then
        local node = resolveByDotPath(pg, skipPath)
        if node and node:IsA("GuiObject") and node.Visible and isGuiVisibleChain(node) and fireGuiClick(node) then
            return true
        end
    end
    if pg then
        for _, d in ipairs(pg:GetDescendants()) do
            if (d:IsA("TextButton") or d:IsA("ImageButton")) and d.Visible and isGuiVisibleChain(d) then
                local full = string.lower(d:GetFullName())
                if not full:find("moonkaitunoverlay") and not full:find("overlayhudgui") and not full:find("roll.panel") then
                    local n = string.lower(d.Name)
                    local t = d:IsA("TextButton") and string.lower(d.Text or "") or ""
                    if n:find("skip") or t:find("skip") or t:find("tap to close") or t:find("tap for next") then
                        if fireGuiClick(d) then return true end
                    end
                end
            end
        end
    end
    if promptObj and fireGuiClick(promptObj) then return true end
    return tapScreenCenter()
end

local function waitForSummonFinish()
    local start = os.clock()
    local deadline = start + (Config.Summon.MaxSkipWaitSeconds or 6)
    local stallLimit = Config.Summon.StallTimeoutSeconds or 3
    local lastPromptText = nil
    local lastChangeAt = start
    task.wait(0.5)
    while os.clock() < deadline do
        local active, promptObj = isSummonRevealActive()
        if not active then return true end
        local curText = promptObj and (promptObj.Text or "") or ""
        if curText ~= lastPromptText then
            lastPromptText = curText
            lastChangeAt = os.clock()
        elseif (os.clock() - lastChangeAt) >= stallLimit then
            return false
        end
        State.LastSummonStatus = "Skipping reveal..."
        if Config.Summon.SkipAnimation ~= false then
            stepSkipSummonPrompt(promptObj)
        end
        task.wait(0.35)
    end
    return false
end

local function findPullButton(pageNode, batch)
    if not pageNode then return nil end
    local pullName = "Pull" .. tostring(batch)
    local pullNode = pageNode:FindFirstChild(pullName, true)
    if pullNode then
        if pullNode:IsA("GuiButton") then return pullNode end
        local btn = pullNode:FindFirstChildWhichIsA("GuiButton", true)
        if btn then return btn end
        local anc = pullNode:FindFirstAncestorWhichIsA("GuiButton")
        if anc then return anc end
    end
    for _, d in ipairs(pageNode:GetDescendants()) do
        if d:IsA("GuiButton") and d.Visible then
            local n = string.lower(d.Name)
            if n == string.lower(pullName) or n:find("pull" .. tostring(batch), 1, true) then
                return d
            end
        end
    end
    return nil
end

local LiveGem = { BoundObj = nil, BoundConn = nil }

local function bindLockedGemLabel()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local path = (Config.UI and Config.UI.GemLabelPath) or "RollBrawl.HUD.Gems.BlueGems.Label"
    local obj = resolveByDotPath(pg, path)
    if not obj or not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then return false end
    if isBlockedGemPath(string.lower(obj:GetFullName())) then return false end
    if LiveGem.BoundObj == obj then return true end
    if LiveGem.BoundConn then
        pcall(function() LiveGem.BoundConn:Disconnect() end)
        LiveGem.BoundConn = nil
    end
    LiveGem.BoundObj = obj
    local function onChanged()
        local num = parseNumberText(obj.Text or "")
        if num then syncGemDelta(num) end
    end
    onChanged()
    LiveGem.BoundConn = obj:GetPropertyChangedSignal("Text"):Connect(onChanged)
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

local function getEquippedUnitIds()
    local ids, seen = {}, {}
    local function push(val)
        if val == nil then return end
        local key = tostring(val)
        if key ~= "" and not seen[key] then
            seen[key] = true
            table.insert(ids, val)
        end
    end
    for _, attrName in ipairs({ "EquippedUnits", "TeamUnits", "ActiveTeam", "SelectedUnits" }) do
        local attr = LocalPlayer:GetAttribute(attrName)
        if type(attr) == "string" then
            for part in string.gmatch(attr, "[^,;%|]+") do
                push(part:match("^%s*(.-)%s*$"))
            end
        elseif type(attr) == "table" then
            for _, v in ipairs(attr) do push(v) end
        end
    end
    local hud = getHud()
    local roots = {
        hud and hud:FindFirstChild("Team"),
        hud and hud:FindFirstChild("Units"),
        hud and hud:FindFirstChild("panel") and hud.panel:FindFirstChild("Team"),
    }
    for _, root in ipairs(roots) do
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                local uid = d:GetAttribute("UnitId") or d:GetAttribute("UUID") or d:GetAttribute("Guid") or d:GetAttribute("Slot")
                if uid ~= nil then push(uid) end
            end
        end
    end
    return ids
end

local function invokeGearAction(actions, ...)
    local gearRf = getRemote("Gear")
    if gearRf and gearRf:IsA("RemoteFunction") then
        for _, act in ipairs(actions) do
            local ok, res = pcall(gearRf.InvokeServer, gearRf, act, ...)
            if ok and res ~= false then return true, act, res end
        end
    end
    local gearRe = getRemote("GearAbility")
    if gearRe and gearRe:IsA("RemoteEvent") then
        for _, act in ipairs(actions) do
            local ok = pcall(gearRe.FireServer, gearRe, act, ...)
            if ok then return true, act, nil end
        end
    end
    return false, nil, nil
end

Hooks = {
    GetTeamPower = function()
        local attr = LocalPlayer:GetAttribute("Power") or LocalPlayer:GetAttribute("TeamPower")
        if type(attr) == "number" and attr > 0 then return attr end
        local hud = getHud()
        local pLbl = hud and hud:FindFirstChild("panel") and hud.panel:FindFirstChild("TeamPower") and hud.panel.TeamPower:FindFirstChild("Label")
        if pLbl and pLbl:IsA("TextLabel") then return parseNumberText(pLbl.Text or "") or 0 end
        return 0
    end,

    GetGems = function()
        if bindLockedGemLabel() and LiveGem.BoundObj then
            local num = parseNumberText(LiveGem.BoundObj.Text or "")
            if num then return num end
        end
        return nil
    end,

    IsRaidClearedVisible = function()
        local hud = getHud()
        local ribbon = hud and hud:FindFirstChild("RaidResult") and hud.RaidResult:FindFirstChild("panel") and hud.RaidResult.panel:FindFirstChild("ribbon") and hud.RaidResult.panel.ribbon:FindFirstChild("Label")
        if not ribbon or not ribbon:IsA("TextLabel") then return false end
        return isGuiVisibleChain(ribbon) and string.find(string.upper(ribbon.Text), "CLEARED", 1, true) ~= nil
    end,

    IsInRaid = function()
        local hud = getHud()
        local leaveLbl = hud and hud:FindFirstChild("LeaveRaid") and hud.LeaveRaid:FindFirstChild("Label")
        if leaveLbl and leaveLbl:IsA("TextLabel") and isGuiVisibleChain(leaveLbl) then return true end
        return LocalPlayer:GetAttribute("InRaid") == true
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
        local probeHit = false

        if now >= (State.RaidProbeRetryAt or 0) then
            local raidFn = getRemote("Raid")
            if raidFn and raidFn:IsA("RemoteFunction") then
                local payloads = {
                    { "Start", bossId, diff },
                    { "Create", bossId, diff },
                    { "Enter", bossId, diff },
                    { { Action = "Start", BossId = bossId, Difficulty = diff } },
                    { { Type = "Start", Boss = bossId, Diff = diff } },
                    { bossId, diff },
                }
                for _, args in ipairs(payloads) do
                    local ok, res = pcall(raidFn.InvokeServer, raidFn, table.unpack(args))
                    if ok and res ~= nil then
                        probeHit = true
                        State.RaidProbeRetryAt = 0
                        State.RaidRetryAt = 0
                        break
                    end
                end
            end

            if not probeHit then
                State.RaidProbeRetryAt = now + probeCooldown
                State.RaidRetryAt = now + probeCooldown
                setMode("RaidIdle")
                State.LastSummonStatus = string.format("RaidProbe miss (backoff %.0fs)", probeCooldown)
            end
        else
            setMode("RaidIdle")
        end

        safeFire("Ready")
    end,

    SummonBatch = function()
        if State.SummonBusy then
            if (os.clock() - State.SummonBusySince) > 8 then
                State.SummonBusy = false
            else
                return
            end
        end

        State.SummonBusy = true
        State.SummonBusySince = os.clock()

        local okRun, errRun = pcall(function()
            if isSummonRevealActive() then
                local cleared = waitForSummonFinish()
                State.LastSummonStatus = cleared and "Cleared reveal" or "Reveal stalled"
                return
            end

            State.SummonAttempts += 1
            local batch = Config.Summon.BatchSize or 50
            local pageName = resolveBannerPage()
            local hud = getHud()
            local rollPanel = hud and hud:FindFirstChild("Roll") and hud.Roll:FindFirstChild("panel")
            local pageNode = rollPanel and rollPanel:FindFirstChild(pageName, true)

            if pageName == "LimitedPage" and pageNode then
                pageNode = selectMaskOrReaperSubTab(rollPanel, pageNode)
            end

            local pullBtn = findPullButton(pageNode or rollPanel, batch)
            local beforeGems = callHook("GetGems")

            if pullBtn then
                local fired = fireGuiClick(pullBtn)
                if not fired and pullBtn.AbsoluteSize.Magnitude > 0 then
                    local pos = pullBtn.AbsolutePosition + (pullBtn.AbsoluteSize * 0.5)
                    fired = tapAt(pos.X, pos.Y)
                end
                if fired then
                    State.SummonSuccesses += 1
                    State.LastSummonStatus = string.format("Clicked %s (x%d)", pullBtn.Name, batch)
                    local finished = waitForSummonFinish()
                    local afterGems = callHook("GetGems")
                    if type(beforeGems) == "number" and type(afterGems) == "number" and afterGems < beforeGems then
                        syncGemDelta(afterGems)
                    end
                    State.LastSummonStatus = finished and string.format("Done x%d", batch) or ("Done/NoReveal x" .. tostring(batch))
                    return
                end
            end

            local r = getRemote("Roll")
            if r and r:IsA("RemoteFunction") then
                local ok, res = pcall(r.InvokeServer, r, pageName, batch)
                if ok then
                    State.SummonSuccesses += 1
                    State.LastSummonStatus = "RF OK (" .. tostring(res) .. ")"
                    waitForSummonFinish()
                    return
                end
            elseif r and r:IsA("RemoteEvent") then
                local ok = pcall(r.FireServer, r, pageName, batch)
                if ok then
                    State.SummonSuccesses += 1
                    State.LastSummonStatus = "RE Fired"
                    waitForSummonFinish()
                    return
                end
            end

            State.LastSummonStatus = "x" .. tostring(batch) .. " button not found"
        end)

        State.SummonBusy = false
        if not okRun then
            State.LastSummonStatus = "Err: " .. tostring(errRun)
        end
    end,

    EquipBestGearForActiveUnits = function()
        local gCfg = Config.Gear or {}
        if gCfg.AutoEquipBestGear == false then return end
        local units = getEquippedUnitIds()
        local okAny = false
        if #units > 0 then
            for _, uid in ipairs(units) do
                if invokeGearAction({ "EquipBest", "AutoEquipBest", "EquipOptimal" }, uid) then okAny = true end
            end
        elseif invokeGearAction({ "EquipBest", "AutoEquipBest", "EquipTeamBest" }) then
            okAny = true
        end
        if okAny then
            State.GearEquips += 1
            State.LastGearStatus = string.format("Equipped best (%d)", math.max(1, #units))
        end
    end,

    UpgradeEquippedGearToPlus5 = function()
        local gCfg = Config.Gear or {}
        if gCfg.AutoUpgradeGearToPlus5 == false then return end
        local maxLv = tonumber(gCfg.MaxGearUpgradeLevel) or 5
        local units = getEquippedUnitIds()
        local upgraded = false
        if #units > 0 then
            for _, uid in ipairs(units) do
                for step = 1, maxLv do
                    if invokeGearAction({ "UpgradeToMax", "Upgrade", "Enhance", "LevelUp" }, uid, step) then
                        upgraded = true
                        State.GearUpgrades += 1
                    else
                        break
                    end
                end
            end
        else
            for step = 1, maxLv do
                if invokeGearAction({ "UpgradeToMax", "Upgrade", "Enhance", "LevelUp" }, nil, step) then
                    upgraded = true
                    State.GearUpgrades += 1
                else
                    break
                end
            end
        end
        State.LastGearStatus = upgraded and string.format("Upgraded <= +%d", maxLv) or "No eligible gear"
    end,
}

local function ensureBackdrop()
    if State.BackdropRef and State.BackdropRef.Parent then
        return State.BackdropRef
    end
    local targets = {}
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then table.insert(targets, h) end
    end
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then table.insert(targets, pg) end

    for _, parentGui in ipairs(targets) do
        local ok, gui = pcall(function()
            local existing = parentGui:FindFirstChild("KaitunRenderBackdrop")
            if existing then existing:Destroy() end
            local sg = Instance.new("ScreenGui")
            sg.Name = "KaitunRenderBackdrop"
            sg.ResetOnSpawn = false
            sg.IgnoreGuiInset = true
            sg.DisplayOrder = 9990
            sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
            sg.Parent = parentGui

            local bg = Instance.new("Frame")
            bg.Name = "Void"
            bg.Size = UDim2.fromScale(1, 1)
            bg.BackgroundColor3 = Color3.fromHex("#05070C")
            bg.BorderSizePixel = 0
            bg.Active = false
            bg.Parent = sg
            return sg
        end)
        if ok and gui then
            State.BackdropRef = gui
            return gui
        end
    end
    return nil
end

local function applyRenderMode()
    local rCfg = Config.Render or {}
    local disabled = rCfg.Disable3DRendering == true
    if type(setfpscap) == "function" then
        pcall(setfpscap, disabled and 15 or 60)
    end
    pcall(function()
        if RunService.Set3dRenderingEnabled then
            RunService:Set3dRenderingEnabled(not disabled)
        end
    end)
    local backdrop = ensureBackdrop()
    if backdrop then
        backdrop.Enabled = disabled and (rCfg.BlankVoid ~= false)
    end
end

-- ==========================================================================
-- FALLBACK HUD + MOUNT OVERLAY_HUD & BOOT
-- ==========================================================================
local function createFallbackHud(parentGui, callbacks)
    local existing = parentGui:FindFirstChild("OverlayHUDGui")
    if existing then existing:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "OverlayHUDGui"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 9999
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = parentGui

    local frame = Instance.new("Frame")
    frame.Name = "FallbackHUD"
    frame.AnchorPoint = Vector2.new(0.5, 0)
    frame.Position = UDim2.new(0.5, 0, 0, 14)
    frame.Size = UDim2.new(0, 420, 0, 168)
    frame.BackgroundColor3 = Color3.fromHex("#0E1117")
    frame.BorderSizePixel = 0
    frame.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = frame

    local scale = Instance.new("UIScale")
    scale.Name = "ResponsiveScale"
    scale.Parent = frame

    local function syncScale()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(720, 1280)
        local isPortrait = vp.X < 640 or (vp.X / math.max(1, vp.Y)) < 1.15
        frame.Size = isPortrait and UDim2.new(0, 360, 0, 196) or UDim2.new(0, 520, 0, 152)
        local sx = (vp.X * 0.92) / frame.Size.X.Offset
        local sy = (vp.Y * 0.45) / frame.Size.Y.Offset
        scale.Scale = math.clamp(math.min(sx, sy, 1.15), 0.55, 1.15)
    end
    syncScale()

    local cam = workspace.CurrentCamera
    if cam then
        cam:GetPropertyChangedSignal("ViewportSize"):Connect(syncScale)
    end

    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, -16, 0, 44)
    status.Position = UDim2.new(0, 8, 0, 8)
    status.BackgroundTransparency = 1
    status.Font = Enum.Font.GothamBold
    status.TextSize = 12
    status.TextColor3 = Color3.fromHex("#F3F4F6")
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.TextWrapped = true
    status.Text = "APL v9.4.5 (Fallback HUD) • Initializing..."
    status.Parent = frame

    local urlBox = Instance.new("TextBox")
    urlBox.Size = UDim2.new(1, -104, 0, 30)
    urlBox.Position = UDim2.new(0, 8, 0, 58)
    urlBox.BackgroundColor3 = Color3.fromHex("#161B26")
    urlBox.TextColor3 = Color3.fromHex("#F3F4F6")
    urlBox.PlaceholderText = "Paste Discord Webhook URL..."
    urlBox.Text = ""
    urlBox.TextSize = 11
    urlBox.ClearTextOnFocus = false
    urlBox.Parent = frame

    local testBtn = Instance.new("TextButton")
    testBtn.Size = UDim2.new(0, 82, 0, 30)
    testBtn.Position = UDim2.new(1, -90, 0, 58)
    testBtn.BackgroundColor3 = Color3.fromHex("#3B82F6")
    testBtn.TextColor3 = Color3.fromHex("#FFFFFF")
    testBtn.Font = Enum.Font.GothamBold
    testBtn.TextSize = 11
    testBtn.Text = "TEST HOOK"
    testBtn.Parent = frame

    local running = false
    local renderSaver = Config.Render and Config.Render.Disable3DRendering == true
    local autoSummon = Config.Summon and Config.Summon.AutoSummon == true

    local function makeBtn(label, xScale, xOff, onClick)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.32, -6, 0, 34)
        b.Position = UDim2.new(xScale, xOff, 0, 98)
        b.BackgroundColor3 = Color3.fromHex("#1E2534")
        b.TextColor3 = Color3.fromHex("#F3F4F6")
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = 11
        b.Text = label
        b.Parent = frame
        b.Activated:Connect(function() onClick(b) end)
        return b
    end

    local startBtn = makeBtn("Start", 0, 8, function(b)
        running = not running
        b.Text = running and "Pause" or "Start"
        if callbacks.onToggleStartStop then callbacks.onToggleStartStop(running) end
    end)

    local renderBtn = makeBtn(renderSaver and "Render: OFF" or "Render: ON", 0.33, 6, function(b)
        renderSaver = not renderSaver
        b.Text = renderSaver and "Render: OFF" or "Render: ON"
        if callbacks.onToggleRenderSaver then callbacks.onToggleRenderSaver(renderSaver) end
    end)

    local summonBtn = makeBtn(autoSummon and "Summon: ON" or "Summon: OFF", 0.66, 4, function(b)
        autoSummon = not autoSummon
        b.Text = autoSummon and "Summon: ON" or "Summon: OFF"
        if callbacks.onToggleAutoSummon then callbacks.onToggleAutoSummon(autoSummon) end
    end)

    testBtn.Activated:Connect(function()
        local url = (urlBox.Text or ""):match("^%s*(.-)%s*$") or ""
        if callbacks.onSaveUrl then callbacks.onSaveUrl(url) end
        if callbacks.onTestWebhook then callbacks.onTestWebhook(url) end
    end)

    return {
        Update = function(_, s)
            if type(s) ~= "table" then return end
            if s.webhookUrl and s.webhookUrl ~= "" and urlBox.Text == "" then
                urlBox.Text = s.webhookUrl
            end
            status.Text = string.format(
                "Mode: %s | %s | Gems: %s | Hook: %s",
                tostring(s.mode or "Idle"),
                tostring(s.bossProgress or ""),
                tostring(s.gems or 0),
                tostring(s.webhookStatus or "Idle")
            )
            if s.isRunning ~= nil then
                running = s.isRunning == true
                startBtn.Text = running and "Pause" or "Start"
            end
            if s.renderSaver ~= nil then
                renderSaver = s.renderSaver == true
                renderBtn.Text = renderSaver and "Render: OFF" or "Render: ON"
            end
            if s.autoSummon ~= nil then
                autoSummon = s.autoSummon == true
                summonBtn.Text = autoSummon and "Summon: ON" or "Summon: OFF"
            end
        end,
    }
end

local function mountHud()
    local callbacks = {
        onToggleStartStop = function(isRunning)
            State.Running = true
            State.Paused = not isRunning
            setMode(State.Paused and "Paused" or "RaidIdle")
            pushHudState()
        end,
        onToggleRenderSaver = function(isEnabled)
            Config.Render.Disable3DRendering = isEnabled
            applyRenderMode()
            pushHudState()
        end,
        onToggleAutoSummon = function(isEnabled)
            Config.Summon.AutoSummon = isEnabled
            pushHudState()
        end,
        onSaveUrl = function(url)
            Config.Webhook = Config.Webhook or {}
            Config.Webhook.Enabled = true
            Config.Webhook.Url = url
            State.WebhookKind = url ~= "" and "saved" or "idle"
            State.WebhookStatus = url ~= "" and "URL saved" or "URL cleared"
            pushHudState()
        end,
        onTestWebhook = function(url)
            Config.Webhook = Config.Webhook or {}
            Config.Webhook.Enabled = true
            Config.Webhook.Url = url
            dispatchWebhook(
                "session_start",
                "Webhook Test Ping",
                "Manual test from APL v9.4.5 HUD.",
                Webhook.FormatMetrics(State.Gems, State.GemsSpent, State.Secrets, State.Divines, State.BossesDefeated),
                "test_ping",
                0
            )
        end,
    }

    local targets = {}
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then table.insert(targets, h) end
    end
    local pg = LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 10)
    if pg then table.insert(targets, pg) end

    if OverlayHUD and type(OverlayHUD.Mount) == "function" then
        for _, parentGui in ipairs(targets) do
            local ok, inst = pcall(OverlayHUD.Mount, parentGui, callbacks)
            if ok and inst then
                HudInstance = inst
                pushHudState()
                return
            end
        end
    end

    for _, parentGui in ipairs(targets) do
        local ok, inst = pcall(createFallbackHud, parentGui, callbacks)
        if ok and inst then
            HudInstance = inst
            pushHudState()
            return
        end
    end
end

applyRenderMode()
mountHud()
notifySessionStart()

task.spawn(function()
    while State.Running do
        if not State.Paused then
            local now = os.clock()

            if (now - State.LastGearMaintAt) >= (Config.Gear.GearMaintInterval or 15) then
                State.LastGearMaintAt = now
                pcall(Hooks.EquipBestGearForActiveUnits)
                pcall(Hooks.UpgradeEquippedGearToPlus5)
            end

            local okClear, cleared = pcall(Hooks.IsRaidClearedVisible)
            if okClear and cleared and not State.ClearLatch then
                State.ClearLatch = true
                recordBossDefeated(State.ActiveRaidBoss, State.ActiveRaidDiff)
            elseif okClear and not cleared then
                State.ClearLatch = false
            end

            local okRaid, inRaid = pcall(Hooks.IsInRaid)
            if okRaid and inRaid then
                pcall(Hooks.EnsureAutoRaid)
                setMode("Raid")
            elseif now >= (State.RaidRetryAt or 0) then
                local power = pcall(Hooks.GetTeamPower) and Hooks.GetTeamPower() or 0
                local rec = getDiffMeta(State.ActiveRaidBoss, State.ActiveRaidDiff).recPower or math.huge
                if power >= rec and Config.Raid.TransferToHigherDiff and State.ActiveRaidDiff < 3 then
                    State.ActiveRaidDiff += 1
                end
                pcall(Hooks.StartRaid, State.ActiveRaidBoss, State.ActiveRaidDiff)
            end

            local gems = pcall(Hooks.GetGems) and Hooks.GetGems() or State.Gems
            if type(gems) == "number" then
                syncGemDelta(gems)
                local batchCost = (Config.Summon.BatchGemCost and Config.Summon.BatchGemCost[Config.Summon.BatchSize]) or 50000
                local meetsGate = (not Config.Summon.WaitForGemTarget) or (gems >= (Config.Summon.MinGemsToSummon or 1000000))
                local canAfford = gems >= batchCost

                if not Config.Summon.StopOnlyWhenCantAffordBatch and not canAfford then
                    stopForThreshold(string.format("Gems (%d) below batch cost (%d).", gems, batchCost))
                elseif Config.Summon.AutoSummon and meetsGate and canAfford then
                    pcall(Hooks.SummonBatch)
                end
            end

            pushHudState()
        end
        task.wait(Config.Summon.AutoSummonTick or 1.5)
    end
end)

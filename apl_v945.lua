-- ==========================================================================
-- ANIME PIXEL LEGENDS - RAID-ONLY KAITUN (v9.4.5: CONSOLIDATED + OVERLAY)
-- PlayerGui-first KaitunOverlay • Blackout below UI • UNLOCK SHAPE + Badge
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
        AutoStartRaid = true,
        AutoRejoinRaid = true,
        AutoStartInterval = 8,
        PayloadShape = "auto",
        CustomPayload = nil,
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
Config.Raid.AutoStartRaid = (Config.Raid.AutoStartRaid ~= false)
if Config.Raid.AutoRejoinRaid == nil then
    Config.Raid.AutoRejoinRaid = Config.Raid.AutoStartRaid
end
Config.Raid.AutoStartInterval = tonumber(Config.Raid.AutoStartInterval) or 8

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil
local LocalPlayer = Players.LocalPlayer

local State = getgenv().KaitunState or {
    Running = true,
    Paused = false,
    AutoStartRaid = Config.Raid.AutoStartRaid,
    AutoRejoinRaid = Config.Raid.AutoRejoinRaid,
    CurrentMode = "RaidIdle",
    ActiveRaidBoss = Config.Raid.BossId,
    ActiveRaidDiff = Config.Raid.StartDiff,
    WinningRaidPayloadIndex = nil,
    ProbeBusy = false,
    RaidRetryAt = 0,
    RaidProbeRetryAt = 0,
    LastAutoRaidAt = 0,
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
State.ProbeBusy = false
if State.AutoRejoinRaid == nil then
    State.AutoRejoinRaid = (Config.Raid.AutoRejoinRaid ~= false)
end
State.AutoStartRaid = State.AutoRejoinRaid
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

local function scanGearRemotes()
    local found = {}
    for _, inst in ipairs(RemotesRoot:GetDescendants()) do
        if inst:IsA("RemoteFunction") or inst:IsA("RemoteEvent") then
            local lower = string.lower(inst.Name)
            if string.find(lower, "gear", 1, true)
                or string.find(lower, "equip", 1, true)
                or string.find(lower, "upgrade", 1, true)
                or string.find(lower, "salvage", 1, true)
            then
                table.insert(found, inst)
            end
        end
    end
    return found
end

local function getScanTargets()
    local targets = { remotes = {}, buttons = {} }
    local preferredRemotes = {
        "ReplicatedStorage.Remotes.Raid",
        "ReplicatedStorage.Remotes.Dungeon",
        "ReplicatedStorage.Remotes.WorldBoss",
        "ReplicatedStorage.Remotes.DungeonParty",
        "ReplicatedStorage.Remotes.Party",
    }
    local preferredButtons = {
        "RollBrawl.HUD.Menu.Tab_play",
        "RollBrawl.HUD.RaidAutoFight",
    }

    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    for _, path in ipairs(preferredRemotes) do
        local inst = resolveByDotPath(game, path)
        if inst and (inst:IsA("RemoteFunction") or inst:IsA("RemoteEvent")) then
            table.insert(targets.remotes, inst)
        end
    end
    for _, path in ipairs(preferredButtons) do
        local inst = pg and resolveByDotPath(pg, path)
        if inst and inst:IsA("GuiButton") then
            table.insert(targets.buttons, inst)
        end
    end

    local overlay = pg and pg:FindFirstChild("KaitunOverlay")
    local raw = getgenv().KaitunScanData
    if type(raw) == "table" then
        for _, path in ipairs(raw.remotes or {}) do
            local inst = resolveByDotPath(game, path)
            if inst and (inst:IsA("RemoteFunction") or inst:IsA("RemoteEvent")) then
                table.insert(targets.remotes, inst)
            end
        end
        for _, path in ipairs(raw.buttons or {}) do
            local inst = resolveByDotPath(game, path)
            if inst and inst:IsA("GuiButton") and not (overlay and inst:IsDescendantOf(overlay)) then
                table.insert(targets.buttons, inst)
            end
        end
    end
    return targets
end

local function isRaidResponseHit(res)
    if res == nil or res == false then return false end
    if typeof(res) == "table" then
        if res.error ~= nil or res.err ~= nil or res.success == false or res.ok == false then
            return false
        end
    end
    return true
end

local function buildRaidPayloads(bossId, diff)
    return {
        { "Start", bossId, diff },
        { "Create", bossId, diff },
        { "Enter", bossId, diff },
        { "Join", bossId, diff },
        { "Queue", bossId, diff },
        { "StartRaid", bossId, diff },
        { bossId, diff },
        { bossId },
        { { action = "Start", bossId = bossId, diff = diff, difficulty = diff } },
        { { bossId = bossId, diff = diff, difficulty = diff } },
    }
end

local function dumpTable(tbl, indent, seen)
    indent = indent or 0
    seen = seen or {}
    if seen[tbl] then
        print(string.rep("  ", indent) .. "<cycle>")
        return
    end
    seen[tbl] = true
    local count = 0
    for k, v in pairs(tbl) do
        count += 1
        local pad = string.rep("  ", indent)
        if typeof(v) == "table" then
            print(string.format("%s[%s] = table", pad, tostring(k)))
            dumpTable(v, indent + 1, seen)
        else
            print(string.format("%s[%s] = %s (%s)", pad, tostring(k), tostring(v), typeof(v)))
        end
    end
    if count == 0 then
        print(string.rep("  ", indent) .. "<empty table>")
    end
end

local function formatArgs(args)
    local out = {}
    for _, v in ipairs(args) do
        table.insert(out, typeof(v) == "table" and "{table}" or tostring(v))
    end
    return table.concat(out, ", ")
end

local BlackoutGui = nil
local HiddenGuis = {}

local function setGameGuisHidden(hidden)
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return end
    if hidden then
        HiddenGuis = {}
        for _, gui in ipairs(pg:GetChildren()) do
            if gui:IsA("ScreenGui") and gui.Name ~= "KaitunOverlay" and gui.Name ~= "KaitunBlackout" and gui.Enabled then
                HiddenGuis[gui] = true
                pcall(function() gui.Enabled = false end)
            end
        end
    else
        for gui, _ in pairs(HiddenGuis) do
            if gui and gui.Parent then
                pcall(function() gui.Enabled = true end)
            end
        end
        HiddenGuis = {}
    end
end

local function setFullBlackout(enabled)
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return end

    if enabled then
        if not BlackoutGui or not BlackoutGui.Parent then
            local sg = Instance.new("ScreenGui")
            sg.Name = "KaitunBlackout"
            sg.ResetOnSpawn = false
            sg.IgnoreGuiInset = true
            sg.DisplayOrder = 1
            sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
            sg.Parent = pg

            local frame = Instance.new("Frame")
            frame.Name = "BlackoutFrame"
            frame.Size = UDim2.new(1, 0, 1, 0)
            frame.Position = UDim2.new(0, 0, 0, 0)
            frame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
            frame.BackgroundTransparency = 0
            frame.BorderSizePixel = 0
            frame.Active = false
            frame.Parent = sg

            BlackoutGui = sg
        end
        BlackoutGui.Enabled = true
        setGameGuisHidden(true)
        pcall(function() RunService:Set3dRenderingEnabled(false) end)
    else
        if BlackoutGui then
            BlackoutGui.Enabled = false
        end
        setGameGuisHidden(false)
        pcall(function() RunService:Set3dRenderingEnabled(true) end)
    end
end

local Hooks
local function callHook(name, ...)
    local fn = Hooks and Hooks[name]
    return type(fn) == "function" and fn(...) or nil
end

local function resolveUiParent()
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
    MaintainGear = function()
        local gCfg = Config.Gear
        if not gCfg then return end
        if not (gCfg.AutoEquipBestGear or gCfg.AutoUpgradeGearToPlus5) then return end

        local remotes = scanGearRemotes()
        if #remotes == 0 then
            State.LastGearStatus = "No gear remotes"
            return
        end

        local maxLv = tonumber(gCfg.MaxGearUpgradeLevel) or 5
        local actions = 0

        for _, rem in ipairs(remotes) do
            local lower = string.lower(rem.Name)
            if gCfg.AutoEquipBestGear and (string.find(lower, "equip", 1, true) or string.find(lower, "best", 1, true)) then
                local ok = false
                if rem:IsA("RemoteFunction") then
                    ok = pcall(rem.InvokeServer, rem, "EquipBest") or pcall(rem.InvokeServer, rem)
                elseif rem:IsA("RemoteEvent") then
                    ok = pcall(rem.FireServer, rem, "EquipBest") or pcall(rem.FireServer, rem)
                end
                if ok then
                    State.GearEquips = (State.GearEquips or 0) + 1
                    actions += 1
                end
            end

            if gCfg.AutoUpgradeGearToPlus5 and (string.find(lower, "upgrade", 1, true) or string.find(lower, "gear", 1, true)) then
                local ok = false
                if rem:IsA("RemoteFunction") then
                    ok = pcall(rem.InvokeServer, rem, "UpgradeMax", maxLv) or pcall(rem.InvokeServer, rem, maxLv)
                elseif rem:IsA("RemoteEvent") then
                    ok = pcall(rem.FireServer, rem, "UpgradeMax", maxLv) or pcall(rem.FireServer, rem)
                end
                if ok then
                    State.GearUpgrades = (State.GearUpgrades or 0) + 1
                    actions += 1
                end
            end
        end

        State.LastGearStatus = actions > 0 and string.format("OK (%d)", actions) or "Probe miss"
    end,
    ProbeRaidRemotes = function(bossId, diff)
        if State.ProbeBusy then return end
        State.ProbeBusy = true
        bossId = bossId or State.ActiveRaidBoss or Config.Raid.BossId
        diff = tonumber(diff or State.ActiveRaidDiff or Config.Raid.StartDiff) or 1

        local raidRF = getRemote("Raid")
        if not raidRF or not raidRF:IsA("RemoteFunction") then
            State.LastSummonStatus = "Probe: Remotes.Raid missing"
            warn("[Kaitun] ProbeRaidRemotes: Remotes.Raid RemoteFunction not found")
            State.ProbeBusy = false
            return
        end

        local shapes = buildRaidPayloads(bossId, diff)
        local winner = nil
        State.LastSummonStatus = "Probing Raid shapes..."
        print(string.format("[Kaitun] Probing Remotes.Raid (%s, D%d)...", tostring(bossId), diff))

        for i, args in ipairs(shapes) do
            local ok, res = pcall(raidRF.InvokeServer, raidRF, table.unpack(args))
            print(string.format("[Probe %d] ok=%s res=%s (%s) args=(%s)",
                i, tostring(ok), tostring(res), typeof(res), formatArgs(args)))
            if ok and typeof(res) == "table" then
                dumpTable(res, 1, {})
            end
            if ok and isRaidResponseHit(res) then
                winner = i
                State.WinningRaidPayloadIndex = i
                State.LastSummonStatus = string.format("Probe WIN #%d", i)
                warn("[Kaitun] Probe WINNER on shape #" .. tostring(i))
                break
            end
            task.wait(0.35)
        end

        if not winner then
            State.LastSummonStatus = "Probe: no hit"
            warn("[Kaitun] Probe finished with no hit.")
        end
        State.ProbeBusy = false
    end,
    StartRaid = function(bossId, diff)
        bossId = bossId or State.ActiveRaidBoss or Config.Raid.BossId
        diff = tonumber(diff or State.ActiveRaidDiff or Config.Raid.StartDiff) or 1
        State.ActiveRaidBoss = bossId
        State.ActiveRaidDiff = diff
        Config.Raid.BossId = bossId
        Config.Raid.StartDiff = diff
        setMode("Raid")

        local scanned = getScanTargets()
        local candidates = {}
        local seen = {}

        for _, rem in ipairs(scanned.remotes) do
            if not seen[rem] then
                seen[rem] = true
                table.insert(candidates, rem)
            end
        end
        for _, inst in ipairs(RemotesRoot:GetDescendants()) do
            if not seen[inst] and (inst:IsA("RemoteFunction") or inst:IsA("RemoteEvent")) then
                local lower = string.lower(inst.Name)
                if string.find(lower, "raid", 1, true)
                    or string.find(lower, "boss", 1, true)
                    or string.find(lower, "dungeon", 1, true)
                    or string.find(lower, "party", 1, true)
                then
                    seen[inst] = true
                    table.insert(candidates, inst)
                end
            end
        end

        local hit = false
        local payloads = buildRaidPayloads(bossId, diff)
        local customArgs = nil
        if Config.Raid.PayloadShape == "custom" and Config.Raid.CustomPayload ~= nil then
            if type(Config.Raid.CustomPayload) == "function" then
                local okFn, built = pcall(Config.Raid.CustomPayload, bossId, diff)
                if okFn and type(built) == "table" then customArgs = built end
            elseif type(Config.Raid.CustomPayload) == "table" then
                customArgs = Config.Raid.CustomPayload
            end
        end

        if os.clock() >= (State.RaidProbeRetryAt or 0) then
            local primaryRaid = getRemote("Raid")
            if primaryRaid and primaryRaid:IsA("RemoteFunction") and customArgs then
                local ok, res = pcall(primaryRaid.InvokeServer, primaryRaid, table.unpack(customArgs))
                if ok and isRaidResponseHit(res) then
                    hit = true
                    State.LastSummonStatus = "Raid RF custom hit"
                end
            end

            if not hit and primaryRaid and primaryRaid:IsA("RemoteFunction") and State.WinningRaidPayloadIndex then
                local locked = payloads[State.WinningRaidPayloadIndex]
                if locked then
                    local ok, res = pcall(primaryRaid.InvokeServer, primaryRaid, table.unpack(locked))
                    if ok and isRaidResponseHit(res) then
                        hit = true
                        State.LastSummonStatus = string.format("Raid RF #%d", State.WinningRaidPayloadIndex)
                    end
                end
            end

            if not hit then
                for _, rem in ipairs(candidates) do
                    if rem:IsA("RemoteFunction") then
                        for idx, args in ipairs(payloads) do
                            local ok, res = pcall(rem.InvokeServer, rem, table.unpack(args))
                            if ok and isRaidResponseHit(res) then
                                hit = true
                                if rem == primaryRaid then
                                    State.WinningRaidPayloadIndex = idx
                                end
                                State.LastSummonStatus = string.format("Raid RF %s #%d", rem.Name, idx)
                                break
                            end
                        end
                    elseif rem:IsA("RemoteEvent") then
                        for _, args in ipairs(payloads) do
                            local ok = pcall(rem.FireServer, rem, table.unpack(args))
                            if ok then
                                hit = true
                                State.LastSummonStatus = "Raid RE: " .. rem.Name
                                break
                            end
                        end
                    end
                    if hit then break end
                end
            end

            if not hit then
                for _, btn in ipairs(scanned.buttons) do
                    if btn.Visible and fireGuiClick(btn) then
                        hit = true
                        State.LastSummonStatus = "Scan UI: " .. btn.Name
                        break
                    end
                end
            end

            if not hit then
                local probeCooldown = math.min(Config.Raid.FailCooldownSeconds or 3600, 15)
                State.RaidProbeRetryAt = os.clock() + probeCooldown
                State.RaidRetryAt = os.clock() + 5
                setMode("RaidIdle")
                local names = {}
                for i = 1, math.min(#candidates, 6) do
                    table.insert(names, candidates[i].Name .. ":" .. candidates[i].ClassName)
                end
                State.LastSummonStatus = "No raid trigger (" .. (#names > 0 and table.concat(names, ",") or "0 remotes") .. ")"
                warn("[Kaitun] StartRaid miss:", State.LastSummonStatus)
            else
                State.RaidRetryAt = 0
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
-- KAITUN OVERLAY UI (Compact + Draggable + Minimizable + Blackout Below UI)
-- ==========================================================================
local OverlayApi = { Refresh = function() end, Destroy = function() end }

local function attachDrag(handle, target, onTap)
    local dragging = false
    local dragStart = Vector2.zero
    local startPos = UDim2.new()
    local moved = false

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            dragStart = Vector2.new(input.Position.X, input.Position.Y)
            startPos = target.Position
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
            if delta.Magnitude > 6 then
                moved = true
            end
            target.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if dragging and not moved and type(onTap) == "function" then
                onTap()
            end
            dragging = false
        end
    end)
end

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

    local sg = Instance.new("ScreenGui")
    sg.Name = "KaitunOverlay"
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 2147483647
    sg.IgnoreGuiInset = true
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = parent

    local root = Instance.new("Frame")
    root.Name = "Root"
    root.Size = UDim2.new(0, 440, 0, 248)
    root.Position = UDim2.new(0, 14, 0, 56)
    root.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
    root.BackgroundTransparency = 0
    root.BorderSizePixel = 0
    root.ZIndex = 20
    root.Parent = sg

    local rootCorner = Instance.new("UICorner")
    rootCorner.CornerRadius = UDim.new(0, 8)
    rootCorner.Parent = root

    local rootScale = Instance.new("UIScale")
    local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
    rootScale.Scale = math.clamp(math.min(vp.X / 520, vp.Y / 340), 0.72, 1.0)
    rootScale.Parent = root

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 34)
    header.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
    header.BackgroundTransparency = 0
    header.BorderSizePixel = 0
    header.ZIndex = 21
    header.Parent = root

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(1, -268, 1, 0)
    titleLbl.Position = UDim2.new(0, 10, 0, 0)
    titleLbl.BackgroundTransparency = 1
    titleLbl.TextColor3 = Color3.fromRGB(241, 245, 249)
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 12
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
    titleLbl.Text = "APL v9.4.5 | Booting..."
    titleLbl.ZIndex = 22
    titleLbl.Parent = header

    local rejoinBadge = Instance.new("TextLabel")
    rejoinBadge.Name = "RejoinPausedBadge"
    rejoinBadge.Visible = false
    rejoinBadge.Size = UDim2.new(0, 92, 0, 22)
    rejoinBadge.Position = UDim2.new(1, -258, 0.5, -11)
    rejoinBadge.BackgroundColor3 = Color3.fromRGB(127, 29, 29)
    rejoinBadge.BorderSizePixel = 0
    rejoinBadge.TextColor3 = Color3.fromRGB(254, 226, 226)
    rejoinBadge.Font = Enum.Font.GothamBold
    rejoinBadge.TextSize = 10
    rejoinBadge.Text = "REJOIN PAUSED"
    rejoinBadge.ZIndex = 22
    rejoinBadge.Parent = header

    local badgeCorner = Instance.new("UICorner")
    badgeCorner.CornerRadius = UDim.new(0, 4)
    badgeCorner.Parent = rejoinBadge

    local function makeHeaderBtn(text, offsetX, width)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, width, 0, 24)
        btn.Position = UDim2.new(1, offsetX, 0.5, -12)
        btn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
        btn.BorderSizePixel = 0
        btn.TextColor3 = Color3.fromRGB(248, 250, 252)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.Text = text
        btn.ZIndex = 22
        btn.Parent = header
        return btn
    end

    local uisBtn   = makeHeaderBtn("UIS",   -162, 38)
    local minBtn   = makeHeaderBtn("-",     -120, 30)
    local pauseBtn = makeHeaderBtn("PAUSE", -86,  80)

    local bodyFrame = Instance.new("ScrollingFrame")
    bodyFrame.Size = UDim2.new(1, -16, 1, -86)
    bodyFrame.Position = UDim2.new(0, 8, 0, 40)
    bodyFrame.BackgroundTransparency = 1
    bodyFrame.BorderSizePixel = 0
    bodyFrame.ScrollBarThickness = 2
    bodyFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    bodyFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
    bodyFrame.ZIndex = 21
    bodyFrame.Parent = root

    local statsLbl = Instance.new("TextLabel")
    statsLbl.Size = UDim2.new(1, -6, 0, 0)
    statsLbl.AutomaticSize = Enum.AutomaticSize.Y
    statsLbl.BackgroundTransparency = 1
    statsLbl.TextColor3 = Color3.fromRGB(226, 232, 240)
    statsLbl.Font = Enum.Font.Code
    statsLbl.TextSize = 11
    statsLbl.TextXAlignment = Enum.TextXAlignment.Left
    statsLbl.TextYAlignment = Enum.TextYAlignment.Top
    statsLbl.TextWrapped = true
    statsLbl.ZIndex = 22
    statsLbl.Parent = bodyFrame

    local bottomBar = Instance.new("ScrollingFrame")
    bottomBar.Size = UDim2.new(1, -16, 0, 38)
    bottomBar.Position = UDim2.new(0, 8, 1, -44)
    bottomBar.BackgroundTransparency = 1
    bottomBar.BorderSizePixel = 0
    bottomBar.ScrollBarThickness = 2
    bottomBar.ScrollingDirection = Enum.ScrollingDirection.X
    bottomBar.AutomaticCanvasSize = Enum.AutomaticSize.X
    bottomBar.CanvasSize = UDim2.new(0, 0, 0, 0)
    bottomBar.ZIndex = 21
    bottomBar.Parent = root

    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.Padding = UDim.new(0, 5)
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Parent = bottomBar

    local function makeActionBtn(label, w)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, w or 58, 0, 30)
        b.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
        b.BorderSizePixel = 0
        b.TextColor3 = Color3.fromRGB(241, 245, 249)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 10
        b.Text = label
        b.ZIndex = 22
        b.Parent = bottomBar
        return b
    end

    local bossBtn      = makeActionBtn("BOSS", 52)
    local diffBtn      = makeActionBtn("D" .. tostring(Config.Raid.StartDiff or 1), 38)
    local raidStartBtn = makeActionBtn("RAID START", 84)
    local rejoinBtn    = makeActionBtn(State.AutoRejoinRaid and "REJOIN: ON" or "REJOIN: OFF", 86)
    local probeBtn     = makeActionBtn("PROBE", 58)
    local unlockBtn    = makeActionBtn("UNLOCK SHAPE", 88)
    local focusBtn     = makeActionBtn("LIM-MR", 58)
    local batchBtn     = makeActionBtn("x" .. tostring(Config.Summon.BatchSize or 50), 42)
    local sumBtn       = makeActionBtn("SUM: ON", 64)
    local d3Btn        = makeActionBtn("3D: ON", 74)
    local dropsBtn     = makeActionBtn("DROPS", 56)
    local rollBtn      = makeActionBtn("ROLL", 50)
    local rstBtn       = makeActionBtn("RST", 44)

    local miniPill = Instance.new("TextButton")
    miniPill.Visible = false
    miniPill.Size = UDim2.new(0, 176, 0, 30)
    miniPill.Position = UDim2.new(0, 14, 0, 12)
    miniPill.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
    miniPill.BorderSizePixel = 0
    miniPill.TextColor3 = Color3.fromRGB(241, 245, 249)
    miniPill.Font = Enum.Font.GothamBold
    miniPill.TextSize = 11
    miniPill.Text = "APL 9.4.5 (Drag/Tap)"
    miniPill.ZIndex = 30
    miniPill.Parent = sg

    local miniCorner = Instance.new("UICorner")
    miniCorner.CornerRadius = UDim.new(0, 6)
    miniCorner.Parent = miniPill

    local showDrops = false
    local d3Label = "3D: ON"

    local function apply3dToggle()
        local disable3d = Config.Render.Disable3DRendering == true
        setFullBlackout(disable3d)
        d3Label = disable3d and "3D: BLACK" or "3D: ON"
        d3Btn.Text = d3Label
    end

    local function triggerManualRaid()
        State.RaidProbeRetryAt = 0
        State.RaidRetryAt = 0
        State.LastAutoRaidAt = os.clock()
        task.spawn(Hooks.StartRaid, State.ActiveRaidBoss, State.ActiveRaidDiff)
    end

    attachDrag(header, root)
    attachDrag(miniPill, miniPill, function()
        root.Visible = true
        miniPill.Visible = false
    end)

    uisBtn.MouseButton1Click:Connect(function()
        Config.UI.ShowStatsOverlay = not (Config.UI.ShowStatsOverlay ~= false)
        bodyFrame.Visible = Config.UI.ShowStatsOverlay ~= false
    end)
    minBtn.MouseButton1Click:Connect(function()
        root.Visible = false
        miniPill.Visible = true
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
        if State.AutoRejoinRaid then
            triggerManualRaid()
        end
    end)
    diffBtn.MouseButton1Click:Connect(function()
        State.ActiveRaidDiff = (tonumber(State.ActiveRaidDiff) or 1) % 3 + 1
        Config.Raid.StartDiff = State.ActiveRaidDiff
        if State.AutoRejoinRaid then
            triggerManualRaid()
        end
    end)
    raidStartBtn.MouseButton1Click:Connect(function()
        triggerManualRaid()
    end)
    rejoinBtn.MouseButton1Click:Connect(function()
        local nextVal = not (State.AutoRejoinRaid ~= false)
        State.AutoRejoinRaid = nextVal
        State.AutoStartRaid = nextVal
        Config.Raid.AutoRejoinRaid = nextVal
        Config.Raid.AutoStartRaid = nextVal
        rejoinBtn.Text = nextVal and "REJOIN: ON" or "REJOIN: OFF"
        rejoinBadge.Visible = not nextVal
        if nextVal and not State.Paused then
            triggerManualRaid()
        end
    end)
    probeBtn.MouseButton1Click:Connect(function()
        probeBtn.Text = "PROBING"
        task.spawn(function()
            Hooks.ProbeRaidRemotes(State.ActiveRaidBoss, State.ActiveRaidDiff)
            if probeBtn and probeBtn.Parent then
                probeBtn.Text = "PROBE"
            end
        end)
    end)
    unlockBtn.MouseButton1Click:Connect(function()
        State.WinningRaidPayloadIndex = nil
        State.RaidProbeRetryAt = 0
        State.RaidRetryAt = 0
        State.LastAutoRaidAt = 0
        State.LastSummonStatus = "Shape unlocked"
        pcall(OverlayApi.Refresh)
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
    dropsBtn.MouseButton1Click:Connect(function() showDrops = not showDrops end)
    rollBtn.MouseButton1Click:Connect(function() task.spawn(Hooks.SummonBatch) end)
    rstBtn.MouseButton1Click:Connect(function()
        State.GemsSpent, State.Secrets, State.Divines, State.BossesDefeated = 0, 0, 0, 0
        State.DefeatedByBoss, State.LastDefeatText = {}, "None yet"
        State.RaidProbeRetryAt, State.RaidRetryAt, State.WinningRaidPayloadIndex = 0, 0, nil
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
        local rejoinOn = (State.AutoRejoinRaid ~= false)

        rejoinBadge.Visible = not rejoinOn
        titleLbl.Text = string.format("APL v9.4.5 | %s | Gems:%s", tostring(bossLabel), gemText)
        pauseBtn.Text = State.Paused and "RESUME" or "PAUSE"
        diffBtn.Text = "D" .. tostring(diff)
        raidStartBtn.Text = "RAID START"
        rejoinBtn.Text = rejoinOn and "REJOIN: ON" or "REJOIN: OFF"
        if not State.ProbeBusy then probeBtn.Text = "PROBE" end
        batchBtn.Text = "x" .. tostring(Config.Summon.BatchSize or 50)
        sumBtn.Text = (Config.Summon.AutoSummon ~= false) and "SUM: ON" or "SUM: OFF"
        d3Btn.Text = d3Label

        statsLbl.Text = table.concat({
            string.format("Lv: %s | Power: %s | Mode: %s", tostring(lv), tostring(power), tostring(State.CurrentMode)),
            string.format("Boss: %s (%s) | Diff: %s (Rec %s)", tostring(bossLabel), tostring(bossId), tostring(meta.name), tostring(meta.recPower)),
            string.format("Rejoin: %s (%.0fs) | Retry: %ds | Shape: %s", rejoinOn and "ON" or "OFF", tonumber(Config.Raid.AutoStartInterval) or 8, retryRem, tostring(State.WinningRaidPayloadIndex or Config.Raid.PayloadShape)),
            string.format("Focus: %s (x%s) | Tab: %s", tostring(Config.Summon.LimitedFocus), tostring(Config.Summon.BatchSize), tostring(State.MatchedLimitedTab)),
            string.format("Gems: %s%s | Spent: %s", gemText, LiveGem.BoundObj and " [LOCKED]" or "", tostring(State.GemsSpent or 0)),
            string.format("Secrets: %s | Divines: %s", tostring(State.Secrets or 0), tostring(State.Divines or 0)),
            string.format("Bosses Defeated: %s", tostring(State.BossesDefeated or 0)),
            string.format("Last Clear: %s", tostring(State.LastDefeatText or "None yet")),
            string.format("Breakdown: %s", formatDefeatedBreakdown()),
            showDrops and ("Drops: " .. table.concat(drops, ", ")) or ("Drops (" .. tostring(#drops) .. " items) -> tap DROPS"),
            string.format("Summon: %s (%d/%d)", tostring(State.LastSummonStatus), State.SummonSuccesses or 0, State.SummonAttempts or 0),
            string.format("Gear: %s (eq:%d upg:%d)", tostring(State.LastGearStatus), State.GearEquips or 0, State.GearUpgrades or 0),
            string.format("GemPath: %s", tostring(Config.UI.GemLabelPath)),
        }, "\n")
    end

    OverlayApi.Destroy = function()
        setGameGuisHidden(false)
        if BlackoutGui and BlackoutGui.Parent then BlackoutGui:Destroy() end
        if sg and sg.Parent then sg:Destroy() end
    end

    apply3dToggle()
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
                State.RaidProbeRetryAt = 0
                State.RaidRetryAt = 0
                setMode("RaidIdle")
            end
            callHook("EnsureAutoRaid")

            local rejoinOn = (State.AutoRejoinRaid ~= false)
            local raidInterval = tonumber(Config.Raid.AutoStartInterval) or 8
            if rejoinOn
                and State.CurrentMode ~= "Raid"
                and os.clock() >= (State.RaidRetryAt or 0)
                and (os.clock() - (State.LastAutoRaidAt or 0)) >= raidInterval
            then
                State.LastAutoRaidAt = os.clock()
                callHook("StartRaid", State.ActiveRaidBoss, State.ActiveRaidDiff)
            end

            local gearInterval = (Config.Gear and Config.Gear.GearMaintInterval) or 15
            if (os.clock() - (State.LastGearMaintAt or 0)) >= gearInterval then
                State.LastGearMaintAt = os.clock()
                callHook("MaintainGear")
            end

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

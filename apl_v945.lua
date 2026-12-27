-- ==========================================================================
-- ANIME PIXEL LEGENDS - RAID-ONLY KAITUN (v9.4.5: GEAR +5 + 1M X50 GATE)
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
        Disable3DRendering = true,
        BlankVoid = true,
        DisableAnimations = true,
    },
    Reconnect = {
        AutoReconnect = true,
        AutoExecute = true,
        ScriptUrl = "",
    },
    UI = {
        ShowStatsOverlay = true,
        Width = 600,
        Height = 400,
        MinWidth = 260,
        MinHeight = 160,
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
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil
local LocalPlayer = Players.LocalPlayer

local RemotesRoot = ReplicatedStorage:WaitForChild("Remotes", 15)
if not RemotesRoot then
    warn("[Kaitun] ReplicatedStorage.Remotes not found.")
    return
end

local function getRemote(name)
    return RemotesRoot:FindFirstChild(name)
end

local function safeFire(name, ...)
    local r = getRemote(name)
    if not r or not r:IsA("RemoteEvent") then return false, "missing_event" end
    return pcall(r.FireServer, r, ...)
end

local function safeInvoke(name, ...)
    local r = getRemote(name)
    if not r or not r:IsA("RemoteFunction") then return false, "missing_func" end
    return pcall(r.InvokeServer, r, ...)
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

local function tapScreenCenter()
    if not VirtualInputManager then return false end
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local x, y = math.floor(vp.X * 0.5), math.floor(vp.Y * 0.88)
    return pcall(function()
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait(0.05)
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
end

-- ==========================================================================
-- STATE & COUNTERS
-- ==========================================================================
local State = {
    Running = true,
    Paused = false,
    Minimized = false,
    CurrentMode = "RaidIdle",
    ActiveRaidBoss = Config.Raid.BossId,
    ActiveRaidDiff = Config.Raid.StartDiff,
    RaidRetryAt = 0,
    RaidProbeRetryAt = 0,
    CurrentRaidDiff = Config.Raid.StartDiff,
    LastMaintAt = 0,
    LastGearMaintAt = 0,
    BackdropRef = nil,

    Gems = nil,
    GemsSpent = 0,
    SpentIsEstimate = false,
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
    SummonGateUnlocked = false,
    SummonAttempts = 0,
    SummonSuccesses = 0,
    LastSummonStatus = "Idle",
    MatchedLimitedTab = "LimitedPage",
}

local Hooks -- Forward-declared for callHook safety

local function callHook(name, ...)
    local fn = Hooks and Hooks[name]
    if type(fn) == "function" then
        return fn(...)
    end
    return nil
end

local function syncGemDelta(currentGems)
    if type(currentGems) ~= "number" then return end
    if State.LastObservedGems ~= nil and currentGems < State.LastObservedGems then
        State.GemsSpent += (State.LastObservedGems - currentGems)
        State.SpentIsEstimate = false
    end
    State.Gems = currentGems
    State.LastObservedGems = currentGems
end

local function recordDropRarity(rarity)
    if type(rarity) ~= "string" then return end
    local lower = string.lower(rarity)
    if lower == "secret" then
        State.Secrets += 1
    elseif lower == "divine" then
        State.Divines += 1
    end
end

local function recordBossDefeated(bossId, diff)
    local id = tostring(bossId or Config.Raid.BossId)
    State.BossesDefeated += 1
    State.DefeatedByBoss[id] = (State.DefeatedByBoss[id] or 0) + 1
    State.LastDefeatText = string.format("%s (D%d) #%d", id, tonumber(diff) or 1, State.DefeatedByBoss[id])
end

local function formatDefeatedBreakdown()
    local parts = {}
    for id, count in pairs(State.DefeatedByBoss) do
        table.insert(parts, string.format("%s:%d", id, count))
    end
    table.sort(parts)
    return #parts > 0 and table.concat(parts, ", ") or "none"
end

local function stopLocalAnimations()
    local char = LocalPlayer.Character
    if not char then return end
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if animator then
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            pcall(function() track:Stop(0) end)
        end
    end
end

local function applyRenderMode()
    local rCfg = Config.Render or {}
    if type(setfpscap) == "function" then
        pcall(setfpscap, rCfg.Disable3DRendering and 15 or 60)
    end
    pcall(function()
        if RunService.Set3dRenderingEnabled then
            RunService:Set3dRenderingEnabled(not rCfg.Disable3DRendering)
        end
    end)
    if State.BackdropRef then
        State.BackdropRef.Visible = (rCfg.BlankVoid == true)
    end
    if rCfg.DisableAnimations then
        stopLocalAnimations()
    end
end

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.5)
    if Config.Render and Config.Render.DisableAnimations then
        stopLocalAnimations()
    end
end)

-- ==========================================================================
-- SNAPSHOT-WIRED HOOKS
-- ==========================================================================
local GEM_BLOCKLIST = {
    "tiermenu", "price", "pity", "moonkaitunoverlay",
    "battlestatspanel", "headdps", "dps", "damage", "dmg", "wave", "timer", "hp", "health", "kill"
}

local function isBlockedGemPath(fullLower)
    for _, pat in ipairs(GEM_BLOCKLIST) do
        if string.find(fullLower, pat, 1, true) then
            return true
        end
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
    if string.find(str, "x1", 1, true) and string.find(str, "x10", 1, true) then
        return nil
    end
    local cleaned = str:gsub(",", ""):gsub("%s+", "")
    local numPart, suffix = cleaned:match("^([%d%.]+)([KkMmBbTt]?)$")
    local base = tonumber(numPart)
    if base then
        local mult = { K = 1e3, M = 1e6, B = 1e9, T = 1e12 }
        return base * (mult[string.upper(suffix or "")] or 1)
    end
    local digits = str:gsub("[^%d]", "")
    return tonumber(digits)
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

-- ==========================================================================
-- SUMMON ANIMATION SKIP & COMPLETION WAIT (UNSTICK-GUARDED)
-- ==========================================================================
local function isGuiVisibleChain(inst)
    local cur = inst
    while cur and cur ~= LocalPlayer:FindFirstChild("PlayerGui") do
        if cur:IsA("GuiObject") and not cur.Visible then
            return false
        end
        cur = cur.Parent
    end
    return true
end

local function isSummonRevealActive()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return false, nil end
    for _, d in ipairs(pg:GetDescendants()) do
        if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible and isGuiVisibleChain(d) then
            local full = string.lower(d:GetFullName())
            if not full:find("moonkaitunoverlay") and not full:find("roll.panel") then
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

local function resolveSkipButton()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local skipPath = Config.Summon and Config.Summon.SkipButtonPath
    if pg and type(skipPath) == "string" and skipPath ~= "" then
        local node = resolveByDotPath(pg, skipPath)
        if node and node:IsA("GuiObject") and node.Visible and isGuiVisibleChain(node) then
            return node
        end
    end
    return nil
end

local function stepSkipSummonPrompt(promptObj)
    local customSkip = resolveSkipButton()
    if customSkip and fireGuiClick(customSkip) then
        return true
    end

    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then
        for _, d in ipairs(pg:GetDescendants()) do
            if (d:IsA("TextButton") or d:IsA("ImageButton")) and d.Visible and isGuiVisibleChain(d) then
                local full = string.lower(d:GetFullName())
                if not full:find("moonkaitunoverlay") and not full:find("roll.panel") then
                    local n = string.lower(d.Name)
                    local t = d:IsA("TextButton") and string.lower(d.Text or "") or ""
                    if n:find("skip") or t:find("skip") or t:find("tap to close") or t:find("tap for next") then
                        if fireGuiClick(d) then return true end
                    end
                end
            end
        end
    end

    if promptObj and fireGuiClick(promptObj) then
        return true
    end

    if VirtualInputManager then
        return tapScreenCenter()
    end

    return false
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
        if not active then
            return true
        end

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

-- ==========================================================================
-- LOCKED BLUEGEMS LISTENER
-- ==========================================================================
local LiveGem = {
    BoundObj = nil,
    BoundConn = nil,
}

local function bindLockedGemLabel()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local path = (Config.UI and Config.UI.GemLabelPath) or "RollBrawl.HUD.Gems.BlueGems.Label"
    local obj = resolveByDotPath(pg, path)
    if not obj or not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then
        return false
    end
    if isBlockedGemPath(string.lower(obj:GetFullName())) then
        return false
    end
    if LiveGem.BoundObj == obj then return true end

    if LiveGem.BoundConn then
        pcall(function() LiveGem.BoundConn:Disconnect() end)
        LiveGem.BoundConn = nil
    end

    LiveGem.BoundObj = obj
    local function onChanged()
        local num = parseNumberText(obj.Text or "")
        if num then
            syncGemDelta(num)
        end
    end
    onChanged()
    LiveGem.BoundConn = obj:GetPropertyChangedSignal("Text"):Connect(onChanged)
    return true
end

local function scanBossDropAssets(bossId)
    local images = ReplicatedStorage:FindFirstChild("Images")
    if not images then return {} end
    local drops = (Config.Raid.BossDrops and Config.Raid.BossDrops[bossId]) or {}
    local found = {}
    for _, name in ipairs(drops) do
        if images:FindFirstChild(name) then
            table.insert(found, name)
        end
    end
    return found
end

local function getDiffMeta(bossId, diff)
    local byBoss = Config.Raid.BossDifficulties and Config.Raid.BossDifficulties[bossId]
    local meta = byBoss and byBoss[diff]
    if meta then return meta end
    local fallbackRec = ({ [1] = 30000, [2] = 69000, [3] = 135000 })[diff] or math.huge
    local fallbackName = ({ [1] = "NORMAL", [2] = "NIGHTMARE", [3] = "ABYSS" })[diff] or ("D" .. tostring(diff))
    return { name = fallbackName, recPower = fallbackRec }
end

-- ==========================================================================
-- GEAR OPTIMIZER HELPERS (ACTIVE UNITS + +5 CAP)
-- ==========================================================================
local function getEquippedUnitIds()
    local ids = {}
    local seen = {}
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
                if uid ~= nil then
                    push(uid)
                end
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
            if ok and res ~= false then
                return true, act, res
            end
        end
    end
    local gearRe = getRemote("GearAbility")
    if gearRe and gearRe:IsA("RemoteEvent") then
        for _, act in ipairs(actions) do
            local ok = pcall(gearRe.FireServer, gearRe, act, ...)
            if ok then
                return true, act, nil
            end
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
        if pLbl and pLbl:IsA("TextLabel") then
            return parseNumberText(pLbl.Text or "") or 0
        end
        return 0
    end,

    GetGems = function()
        if bindLockedGemLabel() and LiveGem.BoundObj then
            local num = parseNumberText(LiveGem.BoundObj.Text or "")
            if num then return num end
        end
        return nil
    end,

    GetRecommendedRaidPower = function(bossId, diff)
        return getDiffMeta(bossId, diff).recPower or math.huge
    end,

    IsRaidClearedVisible = function()
        local hud = getHud()
        local ribbon = hud
            and hud:FindFirstChild("RaidResult")
            and hud.RaidResult:FindFirstChild("panel")
            and hud.RaidResult.panel:FindFirstChild("ribbon")
            and hud.RaidResult.panel.ribbon:FindFirstChild("Label")
        if not ribbon or not ribbon:IsA("TextLabel") then return false end
        return isGuiVisibleChain(ribbon) and string.find(string.upper(ribbon.Text), "CLEARED", 1, true) ~= nil
    end,

    IsInRaid = function()
        local hud = getHud()
        local leaveLbl = hud and hud:FindFirstChild("LeaveRaid") and hud.LeaveRaid:FindFirstChild("Label")
        if leaveLbl and leaveLbl:IsA("TextLabel") and isGuiVisibleChain(leaveLbl) then
            return true
        end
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

    -- v9.4.5: Raid RemoteFunction probe + cooldown backoff + UI fallback
    StartRaid = function(bossId, diff)
        State.ActiveRaidBoss = bossId
        State.ActiveRaidDiff = diff
        State.CurrentMode = "Raid"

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
                for i, args in ipairs(payloads) do
                    local ok, res = pcall(raidFn.InvokeServer, raidFn, table.unpack(args))
                    if ok and res ~= nil then
                        probeHit = true
                        State.RaidProbeRetryAt = 0
                        State.RaidRetryAt = 0
                        warn(string.format("[RaidProbe] Hit #%d -> %s", i, tostring(res)))
                        break
                    end
                end
            end

            if not probeHit then
                State.RaidProbeRetryAt = now + probeCooldown
                State.RaidRetryAt = now + probeCooldown
                State.CurrentMode = "RaidIdle"
                State.LastSummonStatus = string.format("RaidProbe miss (backoff %.0fs)", probeCooldown)
            end
        else
            State.CurrentMode = "RaidIdle"
        end

        safeFire("Ready")

        -- Fallback: open/click Raid HUD button if present
        local hud = getHud()
        local raidUi = hud and (hud:FindFirstChild("Raid") or hud:FindFirstChild("Raids"))
        if raidUi then
            fireGuiClick(raidUi)
            for _, d in ipairs(raidUi:GetDescendants()) do
                if d:IsA("TextButton") or d:IsA("ImageButton") then
                    local key = string.lower(d.Name .. " " .. (d:IsA("TextButton") and d.Text or ""))
                    if key:find("solo") or key:find("start") or key:find("enter") or key:find("play") or key:find("fight") then
                        fireGuiClick(d)
                    end
                end
            end
        end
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
                if not fired and VirtualInputManager and pullBtn.AbsoluteSize.Magnitude > 0 then
                    local pos = pullBtn.AbsolutePosition + (pullBtn.AbsoluteSize * 0.5)
                    pcall(function()
                        VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1)
                        task.wait(0.05)
                        VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1)
                    end)
                    fired = true
                end

                if fired then
                    State.SummonSuccesses += 1
                    State.LastSummonStatus = string.format("Clicked %s (x%d)", pullBtn.Name, batch)
                    local finished = waitForSummonFinish()
                    local afterGems = callHook("GetGems")
                    if type(beforeGems) == "number" and type(afterGems) == "number" and afterGems < beforeGems then
                        syncGemDelta(afterGems)
                    end
                    State.LastSummonStatus = finished and string.format("Done x%d", batch) or "Done/NoReveal x" .. tostring(batch)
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

            State.LastSummonStatus = "x50 button not found"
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
            for _, unitId in ipairs(units) do
                local ok = invokeGearAction({ "EquipBest", "AutoEquipBest", "EquipOptimal" }, unitId)
                if ok then okAny = true end
            end
        else
            local ok = invokeGearAction({ "EquipBest", "AutoEquipBest", "EquipTeamBest" })
            if ok then okAny = true end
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
            for _, unitId in ipairs(units) do
                for step = 1, maxLv do
                    local ok = invokeGearAction({ "UpgradeToMax", "Upgrade", "Enhance", "LevelUp" }, unitId, step)
                    if ok then
                        upgraded = true
                        State.GearUpgrades += 1
                    else
                        break
                    end
                end
            end
        else
            for step = 1, maxLv do
                local ok = invokeGearAction({ "UpgradeToMax", "Upgrade", "Enhance", "LevelUp" }, nil, step)
                if ok then
                    upgraded = true
                    State.GearUpgrades += 1
                else
                    break
                end
            end
        end

        if upgraded then
            State.LastGearStatus = string.format("Upgraded <= +%d", maxLv)
        end
    end,

    SellWeakPets = function(maxRarity)
        safeInvoke("Pet", "AutoSell", maxRarity)
    end,

    SalvageGear = function(maxRarity)
        safeInvoke("Gear", "Salvage", maxRarity)
    end,
}

bindLockedGemLabel()

local secretTold = getRemote("SecretTold")
if secretTold and secretTold:IsA("RemoteEvent") then
    secretTold.OnClientEvent:Connect(function(payload)
        if type(payload) == "table" and type(payload.Rarity) == "string" then
            recordDropRarity(payload.Rarity)
        elseif type(payload) == "string" then
            recordDropRarity(payload)
        else
            State.Secrets += 1
        end
    end)
end

-- ==========================================================================
-- GUI OVERLAY (DRAGGABLE, MINIMIZABLE, RESIZABLE + DRV + GATE TOGGLE)
-- ==========================================================================
local function mountKaitunUI()
    local uiCfg = Config.UI or {}
    if uiCfg.ShowStatsOverlay == false then return end

    local okGui, hui = pcall(function() return gethui() end)
    local parentGui = (okGui and hui)
        or game:GetService("CoreGui")
        or LocalPlayer:WaitForChild("PlayerGui")

    local old = parentGui:FindFirstChild("MoonKaitunOverlay")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "MoonKaitunOverlay"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 999999
    gui.Parent = parentGui

    local backdrop = Instance.new("Frame")
    backdrop.Name = "BlankBackdrop"
    backdrop.Size = UDim2.fromScale(1, 1)
    backdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    backdrop.BorderSizePixel = 0
    backdrop.Visible = (Config.Render and Config.Render.BlankVoid) == true
    backdrop.ZIndex = 1
    backdrop.Parent = gui
    State.BackdropRef = backdrop

    local width = uiCfg.Width or 600
    local height = uiCfg.Height or 400
    local minW = uiCfg.MinWidth or 260
    local minH = uiCfg.MinHeight or 160
    local maxW = uiCfg.MaxWidth or 760
    local maxH = uiCfg.MaxHeight or 540

    local frame = Instance.new("Frame")
    frame.Name = "Panel"
    frame.Size = UDim2.fromOffset(width, height)
    frame.Position = UDim2.new(0.5, -math.floor(width / 2), 0.12, 0)
    frame.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.ZIndex = 5
    frame.Parent = gui

    local header = Instance.new("Frame")
    header.Name = "Header"
    header.Size = UDim2.new(1, 0, 0, 36)
    header.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
    header.BorderSizePixel = 0
    header.Active = true
    header.ZIndex = 6
    header.Parent = frame

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -182, 1, 0)
    title.Position = UDim2.fromOffset(8, 0)
    title.BackgroundTransparency = 1
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Font = Enum.Font.GothamBold
    title.TextSize = 12
    title.TextTruncate = Enum.TextTruncate.AtEnd
    title.TextColor3 = Color3.fromRGB(240, 244, 255)
    title.Text = "APL v9.4.5"
    title.ZIndex = 7
    title.Parent = header

    local useLegacyDrag = (uiCfg.UseLegacyDraggable == true)

    local dragBtn = Instance.new("TextButton")
    dragBtn.Size = UDim2.fromOffset(44, 24)
    dragBtn.Position = UDim2.new(1, -172, 0, 6)
    dragBtn.BackgroundColor3 = Color3.fromRGB(52, 62, 84)
    dragBtn.BorderSizePixel = 0
    dragBtn.Font = Enum.Font.GothamBold
    dragBtn.TextSize = 10
    dragBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    dragBtn.Text = useLegacyDrag and "DRV" or "UIS"
    dragBtn.ZIndex = 7
    dragBtn.Parent = header

    local minBtn = Instance.new("TextButton")
    minBtn.Size = UDim2.fromOffset(28, 24)
    minBtn.Position = UDim2.new(1, -124, 0, 6)
    minBtn.BackgroundColor3 = Color3.fromRGB(58, 66, 86)
    minBtn.BorderSizePixel = 0
    minBtn.Font = Enum.Font.GothamBold
    minBtn.TextSize = 14
    minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    minBtn.Text = "-"
    minBtn.ZIndex = 7
    minBtn.Parent = header

    local pauseBtn = Instance.new("TextButton")
    pauseBtn.Size = UDim2.fromOffset(86, 24)
    pauseBtn.Position = UDim2.new(1, -92, 0, 6)
    pauseBtn.BackgroundColor3 = Color3.fromRGB(45, 52, 68)
    pauseBtn.BorderSizePixel = 0
    pauseBtn.Font = Enum.Font.GothamBold
    pauseBtn.TextSize = 11
    pauseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    pauseBtn.Text = "PAUSE"
    pauseBtn.ZIndex = 7
    pauseBtn.Parent = header

    pauseBtn.MouseButton1Click:Connect(function()
        State.Paused = not State.Paused
        pauseBtn.Text = State.Paused and "RESUME" or "PAUSE"
    end)

    local body = Instance.new("Frame")
    body.Name = "Body"
    body.Size = UDim2.new(1, 0, 1, -36)
    body.Position = UDim2.fromOffset(0, 36)
    body.BackgroundTransparency = 1
    body.ZIndex = 6
    body.Parent = frame

    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, -16, 1, -48)
    status.Position = UDim2.fromOffset(8, 4)
    status.BackgroundTransparency = 1
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.TextYAlignment = Enum.TextYAlignment.Top
    status.Font = Enum.Font.Code
    status.TextSize = 11
    status.TextColor3 = Color3.fromRGB(185, 200, 225)
    status.TextWrapped = true
    status.ZIndex = 7
    status.Parent = body

    local btnBar = Instance.new("Frame")
    btnBar.Name = "BtnBar"
    btnBar.Size = UDim2.new(1, -36, 0, 30)
    btnBar.Position = UDim2.fromOffset(8, math.max(4, height - 74))
    btnBar.BackgroundTransparency = 1
    btnBar.ZIndex = 7
    btnBar.Parent = body

    local function makeBtn(text)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(60, 28)
        b.BackgroundColor3 = Color3.fromRGB(32, 38, 52)
        b.BorderSizePixel = 0
        b.Font = Enum.Font.GothamBold
        b.TextSize = 10
        b.TextColor3 = Color3.fromRGB(235, 242, 255)
        b.Text = text
        b.ZIndex = 8
        b.Parent = btnBar
        return b
    end

    local bossBtn = makeBtn("BOSS")
    local diffBtn = makeBtn("D" .. tostring(Config.Raid.StartDiff))
    local focusBtn = makeBtn("LIM-MR")
    local batchBtn = makeBtn("x" .. tostring(Config.Summon.BatchSize))
    local summonBtn = makeBtn("SUM: ON")
    local gateBtn = makeBtn((Config.Summon.WaitForGemTarget ~= false) and "GATE: ON" or "GATE: OFF")
    local blankBtn = makeBtn("3D: ON")
    local dropsBtn = makeBtn("DROPS")
    local testBtn = makeBtn("ROLL")
    local resetBtn = makeBtn("RST")

    local allBtns = { bossBtn, diffBtn, focusBtn, batchBtn, summonBtn, gateBtn, blankBtn, dropsBtn, testBtn, resetBtn }

    local resizeHandle = Instance.new("TextButton")
    resizeHandle.Name = "ResizeHandle"
    resizeHandle.Size = UDim2.fromOffset(22, 22)
    resizeHandle.Position = UDim2.new(1, -22, 1, -22)
    resizeHandle.BackgroundColor3 = Color3.fromRGB(68, 80, 108)
    resizeHandle.BorderSizePixel = 0
    resizeHandle.Font = Enum.Font.GothamBold
    resizeHandle.TextSize = 11
    resizeHandle.TextColor3 = Color3.fromRGB(255, 255, 255)
    resizeHandle.Text = "[]"
    resizeHandle.ZIndex = 9
    resizeHandle.Parent = body

    local function layoutButtons()
        local barW = math.max(180, width - 38)
        local n = #allBtns
        local gap = 4
        local btnW = math.max(36, math.floor((barW - gap * (n - 1)) / n))
        for i, b in ipairs(allBtns) do
            b.Size = UDim2.fromOffset(btnW, 28)
            b.Position = UDim2.fromOffset((i - 1) * (btnW + gap), 0)
        end
        btnBar.Size = UDim2.fromOffset(barW, 30)
        btnBar.Position = UDim2.fromOffset(8, math.max(4, height - 74))
        status.Size = UDim2.new(1, -16, 1, -80)
    end
    layoutButtons()

    minBtn.MouseButton1Click:Connect(function()
        State.Minimized = not State.Minimized
        body.Visible = not State.Minimized
        minBtn.Text = State.Minimized and "+" or "-"
        frame.Size = UDim2.fromOffset(width, State.Minimized and 36 or height)
    end)

    -- Reliable pointer drag & resize + DRV fallback toggle
    local dragging, resizing = false, false
    local dragOffset = Vector2.zero
    local resizeStart, sizeStart = Vector2.zero, Vector2.zero

    local function applyDragMode()
        useLegacyDrag = (Config.UI.UseLegacyDraggable == true)
        dragging = false
        resizing = false
        frame.Active = true
        frame.Draggable = useLegacyDrag
        dragBtn.Text = useLegacyDrag and "DRV" or "UIS"
        dragBtn.BackgroundColor3 = useLegacyDrag
            and Color3.fromRGB(88, 68, 34)
            or Color3.fromRGB(52, 62, 84)
    end
    applyDragMode()

    dragBtn.MouseButton1Click:Connect(function()
        Config.UI.UseLegacyDraggable = not (Config.UI.UseLegacyDraggable == true)
        applyDragMode()
    end)

    local function isPointerInput(input)
        return input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
    end

    header.InputBegan:Connect(function(input)
        if useLegacyDrag or not isPointerInput(input) then return end
        dragging = true
        resizing = false
        dragOffset = Vector2.new(
            input.Position.X - frame.Position.X.Offset,
            input.Position.Y - frame.Position.Y.Offset
        )
    end)

    resizeHandle.InputBegan:Connect(function(input)
        if useLegacyDrag or not isPointerInput(input) or State.Minimized then return end
        resizing = true
        dragging = false
        resizeStart = Vector2.new(input.Position.X, input.Position.Y)
        sizeStart = Vector2.new(width, height)
    end)

    UserInputService.InputChanged:Connect(function(input)
        if useLegacyDrag then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement
            and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        local pos = Vector2.new(input.Position.X, input.Position.Y)
        if dragging then
            frame.Position = UDim2.fromOffset(
                math.floor(pos.X - dragOffset.X),
                math.floor(pos.Y - dragOffset.Y)
            )
        elseif resizing and not State.Minimized then
            width = math.clamp(sizeStart.X + (pos.X - resizeStart.X), minW, maxW)
            height = math.clamp(sizeStart.Y + (pos.Y - resizeStart.Y), minH, maxH)
            Config.UI.Width = width
            Config.UI.Height = height
            frame.Size = UDim2.fromOffset(width, height)
            layoutButtons()
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if isPointerInput(input) then
            dragging = false
            resizing = false
        end
    end)

    -- Instant boss cycle + backoff reset + immediate raid entry
    bossBtn.MouseButton1Click:Connect(function()
        local list = Config.Raid.BossList
        local idx = 1
        for i, id in ipairs(list) do
            if id == Config.Raid.BossId then
                idx = (i % #list) + 1
                break
            end
        end
        Config.Raid.BossId = list[idx]
        State.ActiveRaidBoss = list[idx]
        State.CurrentRaidDiff = Config.Raid.StartDiff or 1
        State.RaidRetryAt = 0
        State.RaidProbeRetryAt = 0
        State.ClearLatch = false

        local label = (Config.Raid.BossLabels and Config.Raid.BossLabels[list[idx]]) or list[idx]
        bossBtn.Text = string.sub(label, 1, 6)
        State.LastSummonStatus = "Switching boss -> " .. label

        task.spawn(function()
            pcall(callHook, "StartRaid", Config.Raid.BossId, State.CurrentRaidDiff)
        end)
    end)

    diffBtn.MouseButton1Click:Connect(function()
        local nextDiff = (Config.Raid.StartDiff % 3) + 1
        Config.Raid.StartDiff = nextDiff
        State.CurrentRaidDiff = nextDiff
        diffBtn.Text = "D" .. tostring(nextDiff)
    end)

    focusBtn.MouseButton1Click:Connect(function()
        local order = { "MASK_REAPERS", "LIMITED_ALL", "FEATURED" }
        local nextFocus = "MASK_REAPERS"
        for i, v in ipairs(order) do
            if v == Config.Summon.LimitedFocus then
                nextFocus = order[(i % #order) + 1]
                break
            end
        end
        Config.Summon.LimitedFocus = nextFocus
        resolveBannerPage()
        focusBtn.Text = nextFocus == "MASK_REAPERS" and "LIM-MR" or (nextFocus == "LIMITED_ALL" and "LIM-ALL" or "FEAT")
    end)

    batchBtn.MouseButton1Click:Connect(function()
        local order = { 1, 10, 50 }
        local nextBatch = 1
        for i, v in ipairs(order) do
            if v == Config.Summon.BatchSize then
                nextBatch = order[(i % #order) + 1]
                break
            end
        end
        Config.Summon.BatchSize = nextBatch
        batchBtn.Text = "x" .. tostring(nextBatch)
    end)

    summonBtn.MouseButton1Click:Connect(function()
        Config.Summon.AutoSummon = not Config.Summon.AutoSummon
        summonBtn.Text = Config.Summon.AutoSummon and "SUM: ON" or "SUM: OFF"
    end)

    gateBtn.MouseButton1Click:Connect(function()
        local nextGate = not (Config.Summon.WaitForGemTarget ~= false)
        Config.Summon.WaitForGemTarget = nextGate
        if nextGate then
            State.SummonGateUnlocked = false
            State.LastSummonStatus = "Gate ON (wait 1M)"
        else
            State.LastSummonStatus = "Gate OFF (x50 bypass)"
        end
        gateBtn.Text = nextGate and "GATE: ON" or "GATE: OFF"
    end)

    blankBtn.MouseButton1Click:Connect(function()
        local nextState = not (Config.Render.Disable3DRendering or Config.Render.BlankVoid)
        Config.Render.Disable3DRendering = nextState
        Config.Render.BlankVoid = nextState
        Config.Render.DisableAnimations = nextState
        blankBtn.Text = nextState and "3D: ON" or "3D: OFF"
        applyRenderMode()
    end)

    dropsBtn.MouseButton1Click:Connect(function()
        local drops = scanBossDropAssets(Config.Raid.BossId)
        warn(string.format("[Drops:%s] %s", Config.Raid.BossId, #drops > 0 and table.concat(drops, ", ") or "none found"))
    end)

    testBtn.MouseButton1Click:Connect(function()
        State.SummonBusy = false
        task.spawn(function() pcall(callHook, "SummonBatch") end)
    end)

    resetBtn.MouseButton1Click:Connect(function()
        State.SummonBusy = false
        State.SummonGateUnlocked = false
        State.RaidRetryAt = 0
        State.RaidProbeRetryAt = 0
        State.GemsSpent = 0
        State.SpentIsEstimate = false
        State.Secrets = 0
        State.Divines = 0
        State.BossesDefeated = 0
        State.DefeatedByBoss = {}
        State.LastDefeatText = "None yet"
        State.GearEquips = 0
        State.GearUpgrades = 0
        State.LastGearStatus = "Reset"
        State.SummonAttempts = 0
        State.SummonSuccesses = 0
        State.LastSummonStatus = "Reset"
        State.LastObservedGems = callHook("GetGems")
    end)

    task.spawn(function()
        while State.Running and gui.Parent do
            syncGemDelta(callHook("GetGems"))
            local gemText = State.Gems ~= nil and tostring(State.Gems) or "N/A"
            local spentTag = State.SpentIsEstimate and " (est)" or ""
            local bossId = tostring(Config.Raid.BossId)
            local bossLabel = (Config.Raid.BossLabels and Config.Raid.BossLabels[bossId]) or bossId
            local diffMeta = getDiffMeta(bossId, State.CurrentRaidDiff)
            local drops = table.concat((Config.Raid.BossDrops and Config.Raid.BossDrops[bossId]) or {}, ", ")
            batchBtn.Text = "x" .. tostring(Config.Summon.BatchSize or 50)
            gateBtn.Text = (Config.Summon.WaitForGemTarget ~= false) and "GATE: ON" or "GATE: OFF"
            title.Text = string.format("APL v9.4.5 | %s | Gems:%s", bossLabel, gemText)
            status.Text = string.format(
                "Lv: %s | Power: %s | Mode: %s\nBoss: %s (%s) | Diff: %s (Rec %d)\nFocus: %s (x%d) | Tab: %s\nGems: %s [LOCKED] | Spent: %d%s\nSecrets: %d | Divines: %d\nBosses Defeated: %d | Retry: %.0fs\nLast Clear: %s\nBreakdown: %s\nGear: %s (eq:%d, up:%d)\nDrops: %s\nSummon: %s (%d/%d)\nGemPath: %s",
                tostring(LocalPlayer:GetAttribute("Level") or "?"),
                tostring(callHook("GetTeamPower") or 0),
                State.CurrentMode,
                bossLabel,
                bossId,
                tostring(diffMeta.name),
                tonumber(diffMeta.recPower) or 0,
                tostring(Config.Summon.LimitedFocus),
                tonumber(Config.Summon.BatchSize) or 50,
                tostring(State.MatchedLimitedTab),
                gemText,
                State.GemsSpent,
                spentTag,
                State.Secrets,
                State.Divines,
                State.BossesDefeated,
                math.max(0, State.RaidRetryAt - os.clock()),
                State.LastDefeatText,
                formatDefeatedBreakdown(),
                State.LastGearStatus,
                State.GearEquips,
                State.GearUpgrades,
                drops,
                State.LastSummonStatus,
                State.SummonSuccesses,
                State.SummonAttempts,
                Config.UI.GemLabelPath
            )
            task.wait(1)
        end
    end)
end

mountKaitunUI()
applyRenderMode()

-- ==========================================================================
-- AUTO-RECONNECT & RAID-ONLY LOOP
-- ==========================================================================
if Config.Reconnect.AutoReconnect then
    GuiService.ErrorMessageChanged:Connect(function(msg)
        if msg == "" then return end
        if Config.Reconnect.AutoExecute and Config.Reconnect.ScriptUrl ~= "" and queue_on_teleport then
            queue_on_teleport(('loadstring(game:HttpGet("%s", true))()'):format(Config.Reconnect.ScriptUrl))
        end
        task.wait(3)
        TeleportService:Teleport(game.PlaceId, LocalPlayer)
    end)
end

local function stepRaid(now)
    if Config.Raid.TransferToHigherDiff then
        local power = callHook("GetTeamPower") or 0
        for diff = 3, Config.Raid.StartDiff, -1 do
            if power >= (callHook("GetRecommendedRaidPower", Config.Raid.BossId, diff) or math.huge) then
                State.CurrentRaidDiff = diff
                break
            end
        end
    end
    State.CurrentMode = "Raid"
    callHook("StartRaid", Config.Raid.BossId, State.CurrentRaidDiff)
end

task.spawn(function()
    while State.Running do
        local now = os.clock()

        if not State.Paused then
            syncGemDelta(callHook("GetGems"))

            if callHook("IsRaidClearedVisible") then
                if not State.ClearLatch then
                    State.ClearLatch = true
                    recordBossDefeated(State.ActiveRaidBoss, State.ActiveRaidDiff)
                end
            else
                State.ClearLatch = false
            end

            local inRaid = callHook("IsInRaid")
            if inRaid then
                State.CurrentMode = "Raid"
                pcall(callHook, "EnsureAutoRaid")
            else
                State.CurrentMode = "RaidIdle"
                if now >= State.RaidRetryAt then
                    pcall(stepRaid, now)
                end
            end

            local interval = Config.Summon.SummonInterval or 8
            if not State.SummonBusy and (now - State.LastMaintAt) >= interval then
                State.LastMaintAt = now
                if Config.Summon.AutoSellPets then pcall(callHook, "SellWeakPets", Config.Summon.SellMaxRarity) end
                pcall(callHook, "SalvageGear", Config.Gear.SalvageMaxRarity)
                if Config.Render.DisableAnimations then pcall(stopLocalAnimations) end
            end

            local gearInterval = Config.Gear.GearMaintInterval or 15
            if not State.SummonBusy and (now - State.LastGearMaintAt) >= gearInterval then
                State.LastGearMaintAt = now
                pcall(callHook, "EquipBestGearForActiveUnits")
                pcall(callHook, "UpgradeEquippedGearToPlus5")
            end
        end

        task.wait(2.5)
    end
end)

-- ==========================================================================
-- HANDS-OFF AUTO-SUMMON DRIVER (1M UNLOCK + FORCED x50 + LATCHED DRAIN)
-- ==========================================================================
Config.Summon.AutoSummon = true
Config.Summon.AutoOpenBanner = (Config.Summon.AutoOpenBanner ~= false)
Config.Summon.AutoSummonTick = Config.Summon.AutoSummonTick or 1.5

local function ensureRollBannerOpen()
    if not Config.Summon.AutoOpenBanner then return false end
    local hud = getHud()
    local roll = hud and hud:FindFirstChild("Roll")
    local panel = roll and roll:FindFirstChild("panel")
    if panel and isGuiVisibleChain(panel) then
        return true
    end
    if roll then
        fireGuiClick(roll)
        task.wait(0.35)
    end
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then
        for _, d in ipairs(pg:GetDescendants()) do
            if (d:IsA("TextButton") or d:IsA("ImageButton")) and d.Visible and isGuiVisibleChain(d) then
                if not d:GetFullName():lower():find("moonkaitunoverlay") then
                    local key = string.lower(d.Name .. " " .. (d:IsA("TextButton") and d.Text or ""))
                    if key:find("summon") or key:find("roll") then
                        fireGuiClick(d)
                        task.wait(0.35)
                        return true
                    end
                end
            end
        end
    end
    return false
end

task.spawn(function()
    while State.Running do
        local tick = tonumber(Config.Summon.AutoSummonTick) or 1.5
        if not State.Paused and Config.Summon.AutoSummon and not State.SummonBusy then
            local targetBatch = tonumber(Config.Summon.ForceBatchOnUnlock) or 50
            local cost = (Config.Summon.BatchGemCost and Config.Summon.BatchGemCost[targetBatch]) or 50000
            local gems = callHook("GetGems")
            local minGems = tonumber(Config.Summon.MinGemsToSummon) or 1000000
            local waitForTarget = (Config.Summon.WaitForGemTarget ~= false)

            if type(gems) == "number" and gems >= minGems then
                State.SummonGateUnlocked = true
            end

            local canAffordBatch = (type(gems) == "number" and gems >= cost)
            local shouldSummon = (not waitForTarget) or (State.SummonGateUnlocked and canAffordBatch)

            if not shouldSummon then
                if State.SummonGateUnlocked and not canAffordBatch then
                    State.SummonGateUnlocked = false
                    State.LastSummonStatus = string.format("Stopped: can't afford x%d (%s/%d)", targetBatch, tostring(gems or "N/A"), cost)
                elseif waitForTarget then
                    State.LastSummonStatus = string.format("Wait %d gems (%s)", minGems, tostring(gems or "N/A"))
                end
            else
                Config.Summon.BatchSize = targetBatch
                if isSummonRevealActive() then
                    pcall(waitForSummonFinish)
                else
                    ensureRollBannerOpen()
                    pcall(callHook, "SummonBatch")
                end
            end
        end
        task.wait(tick)
    end
end)

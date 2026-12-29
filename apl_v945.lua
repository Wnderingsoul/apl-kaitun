-- =========================================================
-- Moon Hub / KaitunOverlay - APL v945 (GitHub-Ready Core)
-- =========================================================

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = LocalPlayer or Players.LocalPlayer
local Env = (type(getgenv) == "function" and getgenv()) or _G
local unpackFn = unpack or table.unpack

-- Guard against accidental rapid re-execution
Env._APL_V945_LOAD_LOCK = Env._APL_V945_LOAD_LOCK or { lastRun = 0 }
local nowClock = os.clock()
if (nowClock - (Env._APL_V945_LOAD_LOCK.lastRun or 0)) < 3 and Env.APL_v945 then
    local existingApi = Env.OverlayApi or OverlayApi
    if existingApi and type(existingApi.Refresh) == "function" then
        pcall(existingApi.Refresh)
    end
    return Env.APL_v945
end
Env._APL_V945_LOAD_LOCK.lastRun = nowClock

Config = Config or {}
Config.Raid = Config.Raid or {}
Config.Raid.BossId = Config.Raid.BossId or "raid_gun"
Config.Raid.StartDiff = Config.Raid.StartDiff or 1
Config.Raid.TapCooldown = Config.Raid.TapCooldown or 6

Config.Summon = Config.Summon or {}
Config.Summon.AutoStart = (Config.Summon.AutoStart ~= false)
Config.Summon.AutoEnable3DRender = (Config.Summon.AutoEnable3DRender ~= false)
Config.Summon.AutoCloseBanner = (Config.Summon.AutoCloseBanner ~= false)
Config.Summon.BannerCloseDelay = Config.Summon.BannerCloseDelay or 0.6
Config.Summon.AllowHeadlessRemote = (Config.Summon.AllowHeadlessRemote ~= false)
Config.Summon.AllowGuiFallbackWhenOpen = (Config.Summon.AllowGuiFallbackWhenOpen ~= false)
Config.Summon.MissBackoffSeconds = Config.Summon.MissBackoffSeconds or 15
Config.Summon.MinGemsToSummon = Config.Summon.MinGemsToSummon or 0 -- 0 = spend-budget mode (no 1M wait)
Config.Summon.GemsToUse = Config.Summon.GemsToUse or 250000         -- 0 = unlimited
Config.Summon.TrackSessionSpend = (Config.Summon.TrackSessionSpend ~= false)
Config.Summon.UnitRollCost = Config.Summon.UnitRollCost or 1000
Config.Summon.DefaultPackSize = Config.Summon.DefaultPackSize or 1
Config.Summon.DeltaSettleDelay = Config.Summon.DeltaSettleDelay or 0.25
Config.Summon.DeltaSettleRetries = Config.Summon.DeltaSettleRetries or 3
Config.Summon.PollInterval = Config.Summon.PollInterval or 3
Config.Summon.SkipAnimDuration = Config.Summon.SkipAnimDuration or 1.2

State = State or {}
State.ActiveRaidBoss = State.ActiveRaidBoss or Config.Raid.BossId
State.ActiveRaidDiff = State.ActiveRaidDiff or Config.Raid.StartDiff
State.RaidProbeRetryAt = State.RaidProbeRetryAt or 0
State.RaidRetryAt = State.RaidRetryAt or 0
State.RaidTapCooldownUntil = State.RaidTapCooldownUntil or 0
State.RaidStarting = false
State.SummonGemsSpent = State.SummonGemsSpent or 0
State.LastSummonStatus = State.LastSummonStatus or "Idle"
State.LastGemsDetected = State.LastGemsDetected or 0
State.LastGemSource = State.LastGemSource or "none"
State.SummonLoopRunning = false
State.SummonLoopGen = (State.SummonLoopGen or 0) + 1
State.OverlayGen = (State.OverlayGen or 0) + 1
State.OverlayMinimized = (State.OverlayMinimized == true)
State.SummonMissBackoffUntil = State.SummonMissBackoffUntil or 0
State.CachedSummonRemote = State.CachedSummonRemote or nil
State.SummonUsedGuiFallback = false
State.SkipAnimActive = false
State.SkipAnimUntil = 0

local PACK_ORDER = { 1, 10, 50 }
local PACK_COLORS = {
    [1]  = Color3.fromRGB(58, 72, 118),  -- slate-blue
    [10] = Color3.fromRGB(64, 118, 86),  -- green
    [50] = Color3.fromRGB(148, 82, 52),  -- amber-orange
}

local function normalizePackSize(v)
    local n = tonumber(v)
    if n == 50 then return 50 end
    if n == 10 then return 10 end
    return 1
end

local function getNextPackSize(cur)
    cur = normalizePackSize(cur)
    for i, v in ipairs(PACK_ORDER) do
        if v == cur then
            return PACK_ORDER[(i % #PACK_ORDER) + 1]
        end
    end
    return PACK_ORDER[1]
end

local function getOverlayApi()
    return OverlayApi or Env.OverlayApi
end

local function refreshOverlay()
    local api = getOverlayApi()
    if api and type(api.Refresh) == "function" then
        pcall(api.Refresh)
    end
end

local function setStatusIfChanged(nextStatus)
    if State.LastSummonStatus ~= nextStatus then
        State.LastSummonStatus = nextStatus
        refreshOverlay()
    end
end

-- -------------------------
-- 3D Render & Camera Helper
-- -------------------------
local function set3DRenderingEnabled(enabled)
    return pcall(function()
        RunService:Set3dRenderingEnabled(enabled == true)
    end)
end

local function restoreBossCamera()
    pcall(function()
        local cam = workspace.CurrentCamera
        local lp = LocalPlayer or Players.LocalPlayer
        local char = lp and lp.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if cam then
            if hum and cam.CameraSubject ~= hum then
                cam.CameraSubject = hum
            end
            if cam.CameraType == Enum.CameraType.Scriptable then
                cam.CameraType = Enum.CameraType.Custom
            end
        end
    end)
end

if Config.Summon.AutoEnable3DRender then
    set3DRenderingEnabled(true)
end

-- -------------------------
-- UI & VIM Tap Helpers
-- -------------------------
local function isGuiVisibleChain(gui)
    local cur = gui
    while cur and cur:IsA("GuiObject") do
        if not cur.Visible then
            return false
        end
        cur = cur.Parent
    end
    return true
end

local function findButtonByName(root, targetName, classFilter)
    if not root then return nil end
    for _, d in ipairs(root:GetDescendants()) do
        if d.Name == targetName and (not classFilter or d:IsA(classFilter)) then
            return d
        end
    end
    return nil
end

local function vimTapButton(btn)
    if not VirtualInputManager or not btn or not btn:IsA("GuiObject") then return false end
    local size = btn.AbsoluteSize
    if size.X <= 1 or size.Y <= 1 then return false end

    local inset = GuiService:GetGuiInset()
    local pos = btn.AbsolutePosition
    local x = pos.X + (size.X * 0.5)
    local y = pos.Y + (size.Y * 0.5) + (btn.IgnoreGuiInset and 0 or inset.Y)

    local ok = pcall(function()
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait(0.05)
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
    return ok
end

local function triggerButton(btn)
    if not btn then return false end
    local target = btn:FindFirstChild("TouchPad")
    if target and target:IsA("GuiButton") then
        btn = target
    end

    if type(firesignal) == "function" then
        for _, sigName in ipairs({ "Activated", "MouseButton1Down", "MouseButton1Click", "MouseButton1Up" }) do
            local sig = btn[sigName]
            if sig then
                pcall(firesignal, sig)
            end
        end
    end

    if type(getconnections) == "function" then
        for _, sigName in ipairs({ "Activated", "MouseButton1Down", "MouseButton1Click" }) do
            local sig = btn[sigName]
            if sig then
                local ok, conns = pcall(getconnections, sig)
                if ok and conns then
                    for _, c in ipairs(conns) do
                        pcall(function() c:Fire() end)
                    end
                end
            end
        end
    end

    if type(fireGuiClick) == "function" then
        pcall(fireGuiClick, btn)
    end

    return vimTapButton(btn)
end

local function getRollBrawlGui()
    local lp = LocalPlayer or Players.LocalPlayer
    local pg = lp and lp:FindFirstChild("PlayerGui")
    return pg and pg:FindFirstChild("RollBrawl") or nil
end

local function isSummonBannerOpen()
    local lp = LocalPlayer or Players.LocalPlayer
    local pg = lp and lp:FindFirstChild("PlayerGui")
    if not pg then return false end

    for _, root in ipairs({ getRollBrawlGui(), pg }) do
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                if (d:IsA("Frame") or d:IsA("CanvasGroup")) and isGuiVisibleChain(d) then
                    local low = string.lower(d.Name)
                    local sz = d.AbsoluteSize
                    if sz.X > 320 and sz.Y > 220
                        and (low:find("summon") or low:find("banner") or low:find("roll") or low:find("gacha"))
                        and not low:find("hud") and not low:find("hotbar") then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function closeSummonBanner()
    if not Config.Summon.AutoCloseBanner then return false end

    local lp = LocalPlayer or Players.LocalPlayer
    local pg = lp and lp:FindFirstChild("PlayerGui")
    if not pg then return false end

    local cam = workspace.CurrentCamera
    local vw = cam and cam.ViewportSize.X or 1280
    local vh = cam and cam.ViewportSize.Y or 720

    local bestBtn, bestScore = nil, -1
    local bannerContainers = {}

    for _, root in ipairs({ getRollBrawlGui(), pg }) do
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                if (d:IsA("Frame") or d:IsA("CanvasGroup")) and isGuiVisibleChain(d) then
                    local lowName = string.lower(d.Name)
                    local sz = d.AbsoluteSize
                    if sz.X > 320 and sz.Y > 220
                        and (lowName:find("summon") or lowName:find("banner") or lowName:find("roll") or lowName:find("gacha"))
                        and not lowName:find("hud") and not lowName:find("hotbar") then
                        table.insert(bannerContainers, d)
                    end
                end

                local btn = (d.Name == "TouchPad" and d.Parent and d.Parent:IsA("GuiButton") and d.Parent)
                    or (d:IsA("GuiButton") and d or nil)

                if btn and isGuiVisibleChain(btn) then
                    local lbl = btn:FindFirstChildWhichIsA("TextLabel", true)
                    local txt = lbl and tostring(lbl.Text) or (btn:IsA("TextButton") and tostring(btn.Text) or "")
                    local low = string.lower(btn.Name .. " " .. txt)
                    local ancLow = string.lower(btn:GetFullName())
                    local sz = btn.AbsoluteSize
                    local pos = btn.AbsolutePosition

                    local inBannerTree = ancLow:find("summon") or ancLow:find("banner") or ancLow:find("roll") or ancLow:find("gacha")
                    local isCornerSquare = (sz.X >= 20 and sz.X <= 110 and sz.Y >= 20 and sz.Y <= 110)
                    local inTopRight = (pos.Y < vh * 0.25) and (pos.X > vw * 0.58)
                    local explicitClose = low:find("close") or low:find("exit") or low == "x" or low:find("back")

                    if (explicitClose or (isCornerSquare and inTopRight)) and (inBannerTree or inTopRight) then
                        local score = 0
                        if explicitClose then score = score + 40 end
                        if inBannerTree then score = score + 30 end
                        if isCornerSquare and inTopRight then score = score + 25 end
                        if score > bestScore then
                            bestScore = score
                            bestBtn = btn
                        end
                    end
                end
            end
        end
    end

    local closedAny = false
    if bestBtn and triggerButton(bestBtn) then
        closedAny = true
        task.wait(0.2)
    end

    for _, container in ipairs(bannerContainers) do
        if container and container.Parent and container.Visible then
            container.Visible = false
            closedAny = true
        end
    end

    restoreBossCamera()
    return closedAny
end

-- -------------------------
-- Skippable Roll Visual
-- -------------------------
local function triggerSkipVisual(packSize)
    State.SkipAnimActive = true
    State.SkipAnimUntil = os.clock() + (tonumber(Config.Summon.SkipAnimDuration) or 1.2)
    local api = getOverlayApi()
    if api and api.SkipButton and not State.OverlayMinimized then
        api.SkipButton.Visible = true
    end
    setStatusIfChanged(string.format("x%d rolling... (Skip)", normalizePackSize(packSize)))
end

local function skipSummonVisual()
    State.SkipAnimActive = false
    State.SkipAnimUntil = 0
    local api = getOverlayApi()
    if api and api.SkipButton then
        api.SkipButton.Visible = false
    end
    if State.SummonUsedGuiFallback then
        pcall(closeSummonBanner)
    end
    setStatusIfChanged("Skipped anim")
end

local function tryOpenRaidMenu()
    local rb = getRollBrawlGui()
    if not rb then return nil, "RollBrawl missing" end

    local tileRaids = findButtonByName(rb, "Tile_raids", "GuiButton")
    if not tileRaids or not isGuiVisibleChain(tileRaids) then
        local tabPlay = findButtonByName(rb, "Tab_play", "GuiButton")
        if tabPlay then
            triggerButton(tabPlay)
            task.wait(0.4)
            tileRaids = findButtonByName(rb, "Tile_raids", "GuiButton")
        end
    end

    if tileRaids then
        triggerButton(tileRaids)
        task.wait(0.3)
        local parent = tileRaids.Parent
        local goBtn = parent and findButtonByName(parent, "Go", "GuiButton")
        if goBtn then return goBtn, "Tile_raids -> Go" end
    end

    local fallback = findButtonByName(rb, "Raid", "TextButton")
    return fallback, fallback and "Fallback Raid TextButton" or "No raid target found"
end

local function isAlreadyInRaid()
    local rb = getRollBrawlGui()
    if not rb then return false end

    local raidResult = findButtonByName(rb, "RaidResult", "Frame")
    if raidResult and isGuiVisibleChain(raidResult) then
        return false
    end

    local leaveRaid = findButtonByName(rb, "LeaveRaid", "GuiButton")
    if leaveRaid and isGuiVisibleChain(leaveRaid) then
        return true
    end

    local raidAutoFight = findButtonByName(rb, "RaidAutoFight", "GuiButton")
    if raidAutoFight and isGuiVisibleChain(raidAutoFight) then
        return true
    end

    return false
end

-- -------------------------
-- Gem Gate, Delta & Budget
-- -------------------------
local function parseNumericSuffix(raw)
    if not raw then return nil end
    local cleaned = tostring(raw):gsub("[,%s]", "")
    local suffixes = { K = 1e3, M = 1e6, B = 1e9, T = 1e12 }
    local num, suf = cleaned:match("^([%d%.]+)([KMBT]?)$")
    if not num then return nil end
    local mult = suf and suffixes[string.upper(suf)] or 1
    return (tonumber(num) or 0) * mult
end

local function isHudNoiseText(low)
    return low:find("wave")
        or low:find("best")
        or low:find("boss")
        or low:find("players")
        or low:find("pixelmas")
        or low:find("rewards")
        or low:find("left")
        or low:match("%blv%.?%s*%d+")
end

local function scanGuiGems()
    local lp = LocalPlayer or Players.LocalPlayer
    local pg = lp and lp:FindFirstChild("PlayerGui")
    if not pg then return nil, "no_pg" end

    local bestVal, bestSource = 0, "none"
    local roots = { getRollBrawlGui(), pg }

    for _, root in ipairs(roots) do
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("TextLabel") and isGuiVisibleChain(d) then
                    local raw = tostring(d.Text or "")
                    local low = string.lower(d.Name .. " " .. raw)
                    if not isHudNoiseText(low) then
                        local amt = raw:match("([%d%,%.]+%s*[KMBT]?)")
                        local parsed = parseNumericSuffix(amt)
                        if parsed and parsed >= 1000 then
                            local bonus = (low:find("gem") or low:find("diamond") or low:find("crystal")) and 1e9 or 0
                            local score = parsed + bonus
                            if score > (bestVal + ((bestSource ~= "none" and bestSource:find("gem")) and 1e9 or 0)) then
                                bestVal = parsed
                                bestSource = d.Name
                            end
                        end
                    end
                end
            end
            if bestVal > 0 then
                break
            end
        end
    end

    if bestVal > 0 then
        return bestVal, "gui:" .. bestSource
    end
    return nil, "none"
end

local function getCurrentGems()
    local lp = LocalPlayer or Players.LocalPlayer
    if not lp then
        State.LastGemsDetected = 0
        State.LastGemSource = "no_lp"
        return 0
    end

    local ls = lp:FindFirstChild("leaderstats")
    if ls then
        for _, name in ipairs({ "Gems", "Gem", "Diamonds", "Crystals" }) do
            local v = ls:FindFirstChild(name)
            if v and (v:IsA("IntValue") or v:IsA("NumberValue")) then
                local val = tonumber(v.Value) or 0
                if val > 0 then
                    State.LastGemsDetected = val
                    State.LastGemSource = "ls:" .. name
                    return val
                end
            end
        end
    end

    local rb = getRollBrawlGui()
    if rb then
        local hud = rb:FindFirstChild("HUD", true)
        local gemsFrame = hud and hud:FindFirstChild("Gems", true)
        local lbl = gemsFrame and gemsFrame:FindFirstChildWhichIsA("TextLabel", true)
        if lbl then
            local parsed = parseNumericSuffix(lbl.Text)
            if parsed and parsed > 0 then
                State.LastGemsDetected = parsed
                State.LastGemSource = "hud:Gems"
                return parsed
            end
        end
    end

    local guiVal, guiSrc = scanGuiGems()
    if guiVal then
        State.LastGemsDetected = guiVal
        State.LastGemSource = guiSrc
        return guiVal
    end

    State.LastGemsDetected = 0
    State.LastGemSource = "none"
    return 0
end

local function formatGemCount(n)
    n = tonumber(n) or 0
    local absN = math.abs(n)
    if absN >= 1e9 then
        return string.format("%.2fB", n / 1e9)
    elseif absN >= 1e6 then
        return string.format("%.2fM", n / 1e6)
    elseif absN >= 1e3 then
        return string.format("%.1fK", n / 1e3)
    end
    return tostring(math.floor(n))
end

local function getSummonGemSummary()
    local minGems = tonumber(Config.Summon.MinGemsToSummon) or 0
    local budget = tonumber(Config.Summon.GemsToUse) or 0
    local spent = tonumber(State.SummonGemsSpent) or 0
    local budgetText = budget > 0 and (formatGemCount(spent) .. "/" .. formatGemCount(budget)) or "Inf"
    local packTag = "x" .. tostring(normalizePackSize(Config.Summon.DefaultPackSize))
    if minGems > 0 then
        return string.format("%s | Min:%s | %s", packTag, formatGemCount(minGems), budgetText)
    end
    return string.format("%s | %s", packTag, budgetText)
end

local function formatKaitunSummonLine()
    local raidTag = isAlreadyInRaid() and "Raid" or "Lobby"
    if State.OverlayMinimized then
        return string.format("%s | %s", raidTag, formatGemCount(State.LastGemsDetected or 0))
    end
    return string.format(
        "%s | %s\nGems:%s | %s",
        raidTag,
        tostring(State.LastSummonStatus or "Idle"),
        formatGemCount(State.LastGemsDetected or 0),
        getSummonGemSummary()
    )
end

local function resetSummonGemSpend(statusMsg)
    State.SummonGemsSpent = 0
    State.SummonMissBackoffUntil = 0
    State.LastSummonStatus = statusMsg or "Spend reset"
    refreshOverlay()
end

local function setSummonSpendBudget(gemsToSpend, resetCounter)
    Config.Summon.MinGemsToSummon = 0
    Config.Summon.GemsToUse = math.max(0, tonumber(gemsToSpend) or 0)
    if resetCounter ~= false then
        resetSummonGemSpend("Budget " .. formatGemCount(Config.Summon.GemsToUse))
    else
        State.SummonMissBackoffUntil = 0
        refreshOverlay()
    end
end

local function canSummonWithGems()
    local minGems = tonumber(Config.Summon.MinGemsToSummon) or 0
    local budget = tonumber(Config.Summon.GemsToUse) or 0
    local current = getCurrentGems()
    local spent = tonumber(State.SummonGemsSpent) or 0

    if current <= 0 then
        setStatusIfChanged("Gems 0 (wait)")
        return false, 0
    end

    if minGems > 0 and current < minGems then
        setStatusIfChanged(string.format("Gems %s/%s", formatGemCount(current), formatGemCount(minGems)))
        return false, 0
    end

    if budget > 0 then
        local remaining = budget - spent
        if remaining <= 0 then
            setStatusIfChanged(string.format("Budget done (%s)", formatGemCount(budget)))
            return false, 0
        end
        return true, math.min(current, remaining)
    end

    return true, current
end

local function recordSummonGemSpend(cost)
    cost = tonumber(cost) or 0
    if not Config.Summon.TrackSessionSpend or cost <= 0 then return end
    State.SummonGemsSpent = (tonumber(State.SummonGemsSpent) or 0) + cost
    local budget = tonumber(Config.Summon.GemsToUse) or 0
    if budget > 0 and State.SummonGemsSpent >= budget then
        setStatusIfChanged("Budget reached")
    end
end

local function detectSummonCost(packSize)
    local count = normalizePackSize(packSize)
    local rb = getRollBrawlGui()

    if rb then
        local candidates = {}
        for _, d in ipairs(rb:GetDescendants()) do
            if (d:IsA("TextLabel") or d:IsA("TextButton")) and isGuiVisibleChain(d) then
                local low = string.lower(d.Name .. " " .. tostring(d.Text))
                if not isHudNoiseText(low) and (low:find("summon") or low:find("roll") or low:find("cost") or low:find("x50") or low:find("x10") or low:find("x1")) then
                    local txt = tostring(d.Text)
                    if count == 50 and (txt:find("50") or low:find("x50") or low:find("50x")) then
                        table.insert(candidates, 1, txt)
                    elseif count == 10 and (txt:find("10") or low:find("x10") or low:find("10x")) then
                        table.insert(candidates, 1, txt)
                    elseif count == 1 and (txt:find("1") or low:find("x1") or low:find("1x")) then
                        table.insert(candidates, 1, txt)
                    else
                        table.insert(candidates, txt)
                    end
                end
            end
        end

        for _, txt in ipairs(candidates) do
            local amt = txt:match("([%d%,%.]+%s*[KMBT]?)")
            local parsed = parseNumericSuffix(amt)
            if parsed and parsed >= 10 then
                return parsed, count
            end
        end
    end

    local unitCost = tonumber(Config.Summon.UnitRollCost) or 1000
    return unitCost * count, count
end

local function waitForGemDelta(beforeGems, fallbackCost)
    local delaySec = tonumber(Config.Summon.DeltaSettleDelay) or 0.25
    local retries = tonumber(Config.Summon.DeltaSettleRetries) or 3

    for _ = 1, retries do
        task.wait(delaySec)
        local afterGems = getCurrentGems()
        local delta = beforeGems - afterGems
        if delta > 0 then
            return delta, afterGems, true
        end
    end

    return fallbackCost, getCurrentGems(), false
end

-- -------------------------
-- Headless Summon Probe
-- -------------------------
local function findSummonRemote()
    if State.CachedSummonRemote and State.CachedSummonRemote.Parent then
        return State.CachedSummonRemote
    end
    if not ReplicatedStorage then return nil end

    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local low = string.lower(obj:GetFullName())
            local isSummon = low:find("summon") or low:find("roll") or low:find("gacha") or low:find("pull")
            local isBlocked = low:find("auto") or low:find("skip") or low:find("equip") or low:find("trade") or low:find("raid")
            if isSummon and not isBlocked then
                State.CachedSummonRemote = obj
                return obj
            end
        end
    end
    return nil
end

local function tryHeadlessSummon(packSize, beforeGems)
    if not Config.Summon.AllowHeadlessRemote then return false end
    local remote = findSummonRemote()
    if not remote then return false end

    local count = normalizePackSize(packSize)
    local payloads = {
        { count },
        { "Standard", count },
        { "Banner", count },
        { "x" .. tostring(count) },
        { Pack = count },
    }

    for _, args in ipairs(payloads) do
        local ok = pcall(function()
            if remote:IsA("RemoteEvent") then
                remote:FireServer(unpackFn(args))
            elseif remote:IsA("RemoteFunction") then
                remote:InvokeServer(unpackFn(args))
            end
        end)
        if ok then
            local _, _, observedDelta = waitForGemDelta(beforeGems, 0)
            if observedDelta then
                return true
            end
        end
    end

    State.CachedSummonRemote = nil
    return false
end

local function runSummonCycle(rollOnceFn, opts)
    opts = opts or {}
    local packSize = normalizePackSize(opts.packSize or Config.Summon.DefaultPackSize)
    local fallbackUnitCost = tonumber(opts.unitCost) or tonumber(Config.Summon.UnitRollCost) or 1000
    local useFallbackOnNoDelta = (opts.useFallbackOnNoDelta == true)
    local rolledAny = false
    State.SummonUsedGuiFallback = false

    while true do
        if isAlreadyInRaid() then
            setStatusIfChanged("Paused (in raid)")
            break
        end

        local allowed, remainingBudget = canSummonWithGems()
        if not allowed then
            break
        end

        local detectedCost, activePack = detectSummonCost(packSize)
        local estimatedCost = tonumber(detectedCost) or (fallbackUnitCost * activePack)

        if (tonumber(Config.Summon.GemsToUse) or 0) > 0 and estimatedCost > remainingBudget then
            if opts.allowSingleFallback ~= false then
                local fallbackOrder = (activePack == 50) and { 10, 1 } or ((activePack == 10) and { 1 } or {})
                local chosen = nil
                for _, smaller in ipairs(fallbackOrder) do
                    local c = detectSummonCost(smaller)
                    if c and c <= remainingBudget then
                        chosen = { smaller, c }
                        break
                    end
                end
                if chosen then
                    activePack, estimatedCost = chosen[1], chosen[2]
                else
                    setStatusIfChanged("Budget reached")
                    break
                end
            else
                setStatusIfChanged("Budget reached")
                break
            end
        end

        local beforeGems = getCurrentGems()
        local ok, rollResult = pcall(rollOnceFn, activePack, estimatedCost)
        if not ok or not rollResult then
            State.SummonMissBackoffUntil = os.clock() + (tonumber(Config.Summon.MissBackoffSeconds) or 15)
            setStatusIfChanged("No remote/btn (backoff)")
            break
        end

        rolledAny = true
        State.SummonMissBackoffUntil = 0
        triggerSkipVisual(activePack)

        local explicitSpend = (type(rollResult) == "number" and rollResult > 0) and rollResult or estimatedCost
        local spent, _, observedDelta = waitForGemDelta(beforeGems, explicitSpend)

        if observedDelta then
            recordSummonGemSpend(spent)
            setStatusIfChanged(string.format("%dx roll (-%s)", activePack, formatGemCount(spent)))
        elseif useFallbackOnNoDelta then
            recordSummonGemSpend(explicitSpend)
            setStatusIfChanged(string.format("%dx roll (~%s)", activePack, formatGemCount(explicitSpend)))
        else
            setStatusIfChanged(string.format("%dx roll (no delta)", activePack))
        end

        task.wait(0.25)
    end

    if rolledAny and State.SummonUsedGuiFallback and Config.Summon.AutoCloseBanner then
        task.wait(tonumber(Config.Summon.BannerCloseDelay) or 0.6)
        closeSummonBanner()
    end
end

-- -------------------------
-- Hooks.StartRaid
-- -------------------------
Hooks = Hooks or {}
Hooks.StartRaid = function(bossId, diff)
    bossId = bossId or State.ActiveRaidBoss or Config.Raid.BossId
    diff = tonumber(diff or State.ActiveRaidDiff or Config.Raid.StartDiff) or 1
    State.ActiveRaidBoss = bossId
    State.ActiveRaidDiff = diff
    Config.Raid.BossId = bossId
    Config.Raid.StartDiff = diff

    local now = os.clock()
    local cooldownSec = tonumber(Config.Raid.TapCooldown) or 6

    if isAlreadyInRaid() then
        if type(setMode) == "function" then setMode("RaidActive") end
        State.RaidRetryAt = 0
        setStatusIfChanged("In Raid")
        return true
    end

    local rb = getRollBrawlGui()
    local raidResult = rb and findButtonByName(rb, "RaidResult", "Frame")
    if raidResult and isGuiVisibleChain(raidResult) then
        State.RaidTapCooldownUntil = 0
        now = os.clock()
    end

    if State.RaidStarting then
        setStatusIfChanged("Raid starting...")
        return false
    end

    if now < (State.RaidTapCooldownUntil or 0) then
        local rem = math.ceil((State.RaidTapCooldownUntil or now) - now)
        setStatusIfChanged("Raid CD (" .. tostring(rem) .. "s)")
        return false
    end

    State.RaidStarting = true
    State.RaidTapCooldownUntil = now + cooldownSec
    if type(setMode) == "function" then setMode("Raid") end

    local hit = false
    local primaryRaid = (type(getRemote) == "function") and getRemote("Raid") or nil

    if now >= (State.RaidProbeRetryAt or 0) and primaryRaid and primaryRaid:IsA("RemoteFunction") and type(buildRaidPayloads) == "function" then
        local payloads = buildRaidPayloads(bossId, diff)
        local lockedIdx = State.WinningRaidPayloadIndex
        if lockedIdx and payloads[lockedIdx] then
            local ok, res = pcall(primaryRaid.InvokeServer, primaryRaid, unpackFn(payloads[lockedIdx]))
            if ok and type(isRaidResponseHit) == "function" and isRaidResponseHit(res) then
                hit = true
                setStatusIfChanged("Raid RF #" .. tostring(lockedIdx))
            end
        end
        if not hit then
            for idx, args in ipairs(payloads) do
                local ok, res = pcall(primaryRaid.InvokeServer, primaryRaid, unpackFn(args))
                if ok and type(isRaidResponseHit) == "function" and isRaidResponseHit(res) then
                    State.WinningRaidPayloadIndex = idx
                    hit = true
                    setStatusIfChanged("Raid RF #" .. tostring(idx))
                    break
                end
            end
        end
    end

    if not hit then
        local goBtn, reason = tryOpenRaidMenu()
        if goBtn and triggerButton(goBtn) then
            hit = true
            setStatusIfChanged("VIM Raid: " .. tostring(reason or goBtn.Name))
        end
    end

    if not hit and type(getScanTargets) == "function" then
        local scanned = getScanTargets()
        for _, btn in ipairs(scanned.buttons or {}) do
            if btn.Visible and triggerButton(btn) then
                hit = true
                setStatusIfChanged("Scan VIM: " .. btn.Name)
                break
            end
        end
    end

    if type(safeFire) == "function" then safeFire("Ready") end

    if not hit then
        State.RaidProbeRetryAt = os.clock() + 15
        State.RaidRetryAt = os.clock() + 5
        if type(setMode) == "function" then setMode("RaidIdle") end
        setStatusIfChanged("Raid miss")
    else
        State.RaidRetryAt = 0
    end

    State.RaidStarting = false
    restoreBossCamera()
    refreshOverlay()
    return hit
end

-- -------------------------
-- Compact Minimizable KaitunOverlay UI
-- -------------------------
local function makeDraggable(frame)
    local dragging = false
    local dragInput = nil
    local dragStart = nil
    local startPos = nil

    frame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    frame.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end

local function parseBudgetInput(raw)
    local s = tostring(raw or ""):gsub("[%s,]", ""):upper()
    if s == "" then return nil end
    if s == "INF" or s == "UNLIMITED" then return 0 end
    local num, suf = s:match("^([%d%.]+)([KMBT]?)$")
    if not num then return nil end
    local mult = ({ K = 1e3, M = 1e6, B = 1e9, T = 1e12 })[suf] or 1
    return math.floor((tonumber(num) or 0) * mult)
end

local function mountKaitunOverlay()
    local parent = nil
    local okCore = pcall(function()
        local test = Instance.new("Folder")
        test.Parent = CoreGui
        test:Destroy()
        parent = CoreGui
    end)
    if not okCore or not parent then
        local lp = LocalPlayer or Players.LocalPlayer
        parent = lp and (lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 5))
    end
    if not parent then return nil end

    local existing = parent:FindFirstChild("MoonHub_KaitunOverlay")
    if existing then
        existing:Destroy()
    end

    local gen = State.OverlayGen

    local gui = Instance.new("ScreenGui")
    gui.Name = "MoonHub_KaitunOverlay"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 999
    gui.Parent = parent

    local frame = Instance.new("Frame")
    frame.Name = "KaitunOverlay"
    frame.Size = UDim2.fromOffset(416, 36)
    frame.Position = UDim2.new(0.5, -208, 0, 50)
    frame.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
    frame.BackgroundTransparency = 0.14
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Parent = gui
    makeDraggable(frame)

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 7)
    corner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(90, 130, 255)
    stroke.Thickness = 1
    stroke.Transparency = 0.35
    stroke.Parent = frame

    local label = Instance.new("TextLabel")
    label.Name = "StatusLabel"
    label.Size = UDim2.new(1, -214, 1, -4)
    label.Position = UDim2.fromOffset(8, 2)
    label.BackgroundTransparency = 1
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextWrapped = true
    label.TextTruncate = Enum.TextTruncate.None
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 9
    label.TextColor3 = Color3.fromRGB(235, 240, 255)
    label.Text = formatKaitunSummonLine()
    label.Parent = frame

    local budgetBox = Instance.new("TextBox")
    budgetBox.Name = "BudgetBox"
    budgetBox.Size = UDim2.fromOffset(52, 22)
    budgetBox.Position = UDim2.new(1, -198, 0.5, -11)
    budgetBox.BackgroundColor3 = Color3.fromRGB(30, 36, 56)
    budgetBox.BorderSizePixel = 0
    budgetBox.ClearTextOnFocus = false
    budgetBox.Font = Enum.Font.GothamMedium
    budgetBox.TextSize = 9
    budgetBox.TextColor3 = Color3.fromRGB(255, 255, 255)
    budgetBox.PlaceholderText = "250K"
    budgetBox.Text = ((tonumber(Config.Summon.GemsToUse) or 0) > 0) and formatGemCount(Config.Summon.GemsToUse) or "0"
    budgetBox.Parent = frame

    local boxCorner = Instance.new("UICorner")
    boxCorner.CornerRadius = UDim.new(0, 5)
    boxCorner.Parent = budgetBox

    budgetBox.FocusLost:Connect(function()
        local parsed = parseBudgetInput(budgetBox.Text)
        if parsed ~= nil then
            setSummonSpendBudget(parsed, true)
            budgetBox.Text = (parsed > 0) and formatGemCount(parsed) or "0"
        else
            local cur = tonumber(Config.Summon.GemsToUse) or 0
            budgetBox.Text = (cur > 0) and formatGemCount(cur) or "0"
        end
    end)

    local packBtn = Instance.new("TextButton")
    packBtn.Name = "PackToggleButton"
    packBtn.Size = UDim2.fromOffset(36, 22)
    packBtn.Position = UDim2.new(1, -142, 0.5, -11)
    packBtn.BorderSizePixel = 0
    packBtn.Font = Enum.Font.GothamBold
    packBtn.TextSize = 9
    packBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    packBtn.Parent = frame

    local packCorner = Instance.new("UICorner")
    packCorner.CornerRadius = UDim.new(0, 5)
    packCorner.Parent = packBtn

    local skipBtn = Instance.new("TextButton")
    skipBtn.Name = "SkipAnimButton"
    skipBtn.Size = UDim2.fromOffset(36, 22)
    skipBtn.Position = UDim2.new(1, -102, 0.5, -11)
    skipBtn.BackgroundColor3 = Color3.fromRGB(142, 92, 38)
    skipBtn.BorderSizePixel = 0
    skipBtn.Font = Enum.Font.GothamBold
    skipBtn.TextSize = 9
    skipBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    skipBtn.Text = "Skip"
    skipBtn.Visible = false
    skipBtn.Parent = frame

    local skipCorner = Instance.new("UICorner")
    skipCorner.CornerRadius = UDim.new(0, 5)
    skipCorner.Parent = skipBtn

    skipBtn.MouseButton1Click:Connect(function()
        skipSummonVisual()
    end)

    local resetBtn = Instance.new("TextButton")
    resetBtn.Name = "ResetSpendButton"
    resetBtn.Size = UDim2.fromOffset(36, 22)
    resetBtn.Position = UDim2.new(1, -62, 0.5, -11)
    resetBtn.BackgroundColor3 = Color3.fromRGB(48, 62, 108)
    resetBtn.BorderSizePixel = 0
    resetBtn.Font = Enum.Font.GothamBold
    resetBtn.TextSize = 9
    resetBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    resetBtn.Text = "Rst"
    resetBtn.Parent = frame

    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(0, 5)
    btnCorner.Parent = resetBtn

    resetBtn.MouseButton1Click:Connect(function()
        resetSummonGemSpend("Spend reset")
    end)

    local minBtn = Instance.new("TextButton")
    minBtn.Name = "MinimizeButton"
    minBtn.Size = UDim2.fromOffset(20, 22)
    minBtn.Position = UDim2.new(1, -24, 0.5, -11)
    minBtn.BackgroundColor3 = Color3.fromRGB(38, 44, 62)
    minBtn.BorderSizePixel = 0
    minBtn.Font = Enum.Font.GothamBold
    minBtn.TextSize = 11
    minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    minBtn.Text = "-"
    minBtn.Parent = frame

    local minCorner = Instance.new("UICorner")
    minCorner.CornerRadius = UDim.new(0, 5)
    minCorner.Parent = minBtn

    local function updatePackButtonVisual()
        local cur = normalizePackSize(Config.Summon.DefaultPackSize)
        Config.Summon.DefaultPackSize = cur
        packBtn.Text = "x" .. tostring(cur)
        packBtn.BackgroundColor3 = PACK_COLORS[cur] or PACK_COLORS[1]
    end

    local function applyMinimizedState()
        if State.OverlayMinimized then
            frame.Size = UDim2.fromOffset(132, 26)
            label.Size = UDim2.new(1, -30, 1, -2)
            budgetBox.Visible = false
            packBtn.Visible = false
            skipBtn.Visible = false
            resetBtn.Visible = false
            minBtn.Text = "+"
        else
            frame.Size = UDim2.fromOffset(416, 36)
            label.Size = UDim2.new(1, -214, 1, -4)
            budgetBox.Visible = true
            packBtn.Visible = true
            skipBtn.Visible = (State.SkipAnimActive and os.clock() < (State.SkipAnimUntil or 0))
            resetBtn.Visible = true
            minBtn.Text = "-"
        end
        label.Text = formatKaitunSummonLine()
    end

    updatePackButtonVisual()
    applyMinimizedState()

    packBtn.MouseButton1Click:Connect(function()
        local nextSize = getNextPackSize(Config.Summon.DefaultPackSize)
        Config.Summon.DefaultPackSize = nextSize
        State.SummonMissBackoffUntil = 0
        State.LastSummonStatus = "Pack x" .. tostring(nextSize)
        updatePackButtonVisual()
        refreshOverlay()
    end)

    minBtn.MouseButton1Click:Connect(function()
        State.OverlayMinimized = not State.OverlayMinimized
        applyMinimizedState()
    end)

    OverlayApi = OverlayApi or {}
    OverlayApi.Gui = gui
    OverlayApi.Frame = frame
    OverlayApi.Label = label
    OverlayApi.BudgetBox = budgetBox
    OverlayApi.PackToggleButton = packBtn
    OverlayApi.SkipButton = skipBtn
    OverlayApi.ResetButton = resetBtn
    OverlayApi.MinimizeButton = minBtn
    OverlayApi.Refresh = function()
        if State.OverlayGen == gen and label and label.Parent then
            if State.SkipAnimActive and os.clock() >= (State.SkipAnimUntil or 0) then
                State.SkipAnimActive = false
                skipBtn.Visible = false
            end
            updatePackButtonVisual()
            label.Text = formatKaitunSummonLine()
        end
    end
    Env.OverlayApi = OverlayApi

    task.spawn(function()
        while State.OverlayGen == gen and gui.Parent do
            getCurrentGems()
            OverlayApi.Refresh()
            task.wait(1)
        end
    end)

    return OverlayApi
end

local function bindKaitunResetButton(resetBtn)
    if resetBtn and resetBtn:IsA("GuiButton") then
        resetBtn.MouseButton1Click:Connect(function()
            resetSummonGemSpend("Spend reset")
        end)
    end
end

-- -------------------------
-- Auto Summon Runner
-- -------------------------
local function findSummonButton(packSize)
    local lp = LocalPlayer or Players.LocalPlayer
    local pg = lp and lp:FindFirstChild("PlayerGui")
    local roots = { getRollBrawlGui(), pg }
    local want = normalizePackSize(packSize)

    local bestBtn, bestScore = nil, -1
    for _, root in ipairs(roots) do
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                local btn = (d.Name == "TouchPad" and d.Parent and d.Parent:IsA("GuiButton") and d.Parent)
                    or (d:IsA("GuiButton") and d or nil)
                if btn and isGuiVisibleChain(btn) then
                    local parts = { tostring(btn.Name) }
                    if btn:IsA("TextButton") then table.insert(parts, tostring(btn.Text)) end
                    for _, lbl in ipairs(btn:GetDescendants()) do
                        if lbl:IsA("TextLabel") and lbl.Visible then
                            table.insert(parts, tostring(lbl.Text))
                        end
                    end
                    local low = string.lower(table.concat(parts, " "))

                    local blocked = low:find("auto summon") or low:find("skip") or low:find("close")
                        or low:find("index") or low:find("exit") or low:find("odds") or low:find("shop")

                    local hasX1  = low:find("x1")  or low:find("1x")  or low:match("%f[%d]1%.000%f[%D]")
                    local hasX10 = low:find("x10") or low:find("10x") or low:match("%f[%d]10%.000%f[%D]")
                    local hasX50 = low:find("x50") or low:find("50x") or low:match("%f[%d]50%.000%f[%D]")

                    if not blocked and (hasX1 or hasX10 or hasX50 or low:find("summon") or low:find("roll")) then
                        local score = 10
                        if want == 50 and hasX50 then
                            score = score + 45
                        elseif want == 10 and hasX10 and not low:find("super") then
                            score = score + 35
                        elseif want == 1 and hasX1 and not hasX10 and not hasX50 then
                            score = score + 30
                        end
                        if low:find("summon") or low:find("roll") then score = score + 10 end
                        if score > bestScore then
                            bestScore = score
                            bestBtn = btn
                        end
                    end
                end
            end
        end
    end
    return bestBtn
end

local function canAttemptSummonTick()
    if os.clock() < (State.SummonMissBackoffUntil or 0) then
        local rem = math.ceil((State.SummonMissBackoffUntil or 0) - os.clock())
        setStatusIfChanged("Backoff (" .. tostring(rem) .. "s)")
        return false
    end
    return true
end

local function startAutoSummonLoop()
    local gen = State.SummonLoopGen
    if State.SummonLoopRunning then return end
    State.SummonLoopRunning = true

    task.spawn(function()
        task.wait(1)
        while State.SummonLoopGen == gen do
            if Config.Summon.AutoEnable3DRender then
                set3DRenderingEnabled(true)
            end

            if canAttemptSummonTick() then
                local ok, err = pcall(function()
                    runSummonCycle(function(packSize, expectedCost)
                        if type(Hooks) == "table" and type(Hooks.Summon) == "function" then
                            return Hooks.Summon(packSize, expectedCost)
                        end

                        local beforeGems = getCurrentGems()
                        if tryHeadlessSummon(packSize, beforeGems) then
                            return expectedCost or true
                        end

                        -- Never auto-open the banner; only tap if already visible
                        if Config.Summon.AllowGuiFallbackWhenOpen and isSummonBannerOpen() then
                            local btn = findSummonButton(packSize) or findSummonButton(1)
                            if btn and triggerButton(btn) then
                                State.SummonUsedGuiFallback = true
                                return expectedCost or true
                            end
                        end

                        return false
                    end, {
                        packSize = Config.Summon.DefaultPackSize,
                        allowSingleFallback = true
                    })
                end)

                if not ok and warn then
                    warn("[APL AutoSummon]", err)
                end
            end

            task.wait(tonumber(Config.Summon.PollInterval) or 3)
        end
        State.SummonLoopRunning = false
    end)
end

mountKaitunOverlay()
canSummonWithGems()
refreshOverlay()

Env.APL_v945 = {
    Config = Config,
    State = State,
    Hooks = Hooks,
    set3DRenderingEnabled = set3DRenderingEnabled,
    restoreBossCamera = restoreBossCamera,
    closeSummonBanner = closeSummonBanner,
    isSummonBannerOpen = isSummonBannerOpen,
    skipSummonVisual = skipSummonVisual,
    isAlreadyInRaid = isAlreadyInRaid,
    getCurrentGems = getCurrentGems,
    canSummonWithGems = canSummonWithGems,
    recordSummonGemSpend = recordSummonGemSpend,
    resetSummonGemSpend = resetSummonGemSpend,
    setSummonSpendBudget = setSummonSpendBudget,
    detectSummonCost = detectSummonCost,
    runSummonCycle = runSummonCycle,
    formatKaitunSummonLine = formatKaitunSummonLine,
    bindKaitunResetButton = bindKaitunResetButton,
    startAutoSummonLoop = startAutoSummonLoop
}

if Config.Summon.AutoStart then
    startAutoSummonLoop()
end

return Env.APL_v945

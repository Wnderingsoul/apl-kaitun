-- =========================================================
-- Moon Hub / KaitunOverlay - APL v945 (GitHub-Ready Core)
-- =========================================================

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")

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
Config.Summon.MinGemsToSummon = Config.Summon.MinGemsToSummon or 1000000 -- 1M gate
Config.Summon.GemsToUse = Config.Summon.GemsToUse or 250000               -- 0 = unlimited
Config.Summon.TrackSessionSpend = (Config.Summon.TrackSessionSpend ~= false)
Config.Summon.UnitRollCost = Config.Summon.UnitRollCost or 1000
Config.Summon.DefaultPackSize = Config.Summon.DefaultPackSize or 1
Config.Summon.DeltaSettleDelay = Config.Summon.DeltaSettleDelay or 0.25
Config.Summon.DeltaSettleRetries = Config.Summon.DeltaSettleRetries or 3
Config.Summon.PollInterval = Config.Summon.PollInterval or 3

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

local function closeSummonBanner()
    if not Config.Summon.AutoCloseBanner then return false end

    local lp = LocalPlayer or Players.LocalPlayer
    local pg = lp and lp:FindFirstChild("PlayerGui")
    if not pg then return false end

    local closedAny = false
    local bannerNames = { "Banner", "Summon", "SummonFrame", "SummonGui", "RollGui", "Gacha", "Pull" }

    -- 1. Try clicking visible close/exit buttons inside open summon/banner containers
    for _, root in ipairs({ getRollBrawlGui(), pg }) do
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                local btn = (d.Name == "TouchPad" and d.Parent and d.Parent:IsA("GuiButton") and d.Parent) or (d:IsA("GuiButton") and d or nil)
                if btn and isGuiVisibleChain(btn) then
                    local lbl = btn:FindFirstChildWhichIsA("TextLabel", true)
                    local txt = lbl and tostring(lbl.Text) or (btn:IsA("TextButton") and tostring(btn.Text) or "")
                    local low = string.lower(btn.Name .. " " .. txt)
                    local ancLow = string.lower(btn:GetFullName())
                    if (low:find("close") or low:find("exit") or low == "x")
                        and (ancLow:find("summon") or ancLow:find("banner") or ancLow:find("roll") or ancLow:find("gacha")) then
                        if triggerButton(btn) then
                            closedAny = true
                        end
                    end
                end
            end
        end
    end

    -- 2. Hide full-screen banner frames/ScreenGuis if still occluding the 3D scene
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiObject") and d.Visible then
            local low = string.lower(d.Name)
            for _, key in ipairs(bannerNames) do
                if low:find(string.lower(key)) and d.AbsoluteSize.X > 260 and d.AbsoluteSize.Y > 180 then
                    if not low:find("hud") and not low:find("hotbar") then
                        d.Visible = false
                        closedAny = true
                    end
                end
            end
        end
    end

    restoreBossCamera()
    return closedAny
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

-- Allow re-queuing when RaidResult is open after a finished run.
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
    local minGems = tonumber(Config.Summon.MinGemsToSummon) or 1000000
    local budget = tonumber(Config.Summon.GemsToUse) or 0
    local spent = tonumber(State.SummonGemsSpent) or 0
    local budgetText = budget > 0 and (formatGemCount(spent) .. "/" .. formatGemCount(budget)) or "Unlimited"
    return string.format("Min:%s | Use:%s", formatGemCount(minGems), budgetText)
end

local function formatKaitunSummonLine()
    local raidTag = isAlreadyInRaid() and "Raid" or "Lobby"
    return string.format(
        "%s | %s\nRead:%s (%s) | %s",
        raidTag,
        tostring(State.LastSummonStatus or "Idle"),
        formatGemCount(State.LastGemsDetected or 0),
        tostring(State.LastGemSource or "none"),
        getSummonGemSummary()
    )
end

local function resetSummonGemSpend(statusMsg)
    State.SummonGemsSpent = 0
    State.LastSummonStatus = statusMsg or "Summon spend reset"
    refreshOverlay()
end

local function canSummonWithGems()
    local minGems = tonumber(Config.Summon.MinGemsToSummon) or 1000000
    local budget = tonumber(Config.Summon.GemsToUse) or 0
    local current = getCurrentGems()

    if current < minGems then
        setStatusIfChanged(string.format("Gems %s / %s (waiting)", formatGemCount(current), formatGemCount(minGems)))
        return false, 0
    end

    if budget > 0 then
        local remaining = budget - (tonumber(State.SummonGemsSpent) or 0)
        if remaining <= 0 then
            setStatusIfChanged(string.format("Summon budget reached (%s)", formatGemCount(budget)))
            return false, 0
        end
        return true, remaining
    end

    return true, math.huge
end

local function recordSummonGemSpend(cost)
    cost = tonumber(cost) or 0
    if not Config.Summon.TrackSessionSpend or cost <= 0 then return end
    State.SummonGemsSpent = (tonumber(State.SummonGemsSpent) or 0) + cost
    local budget = tonumber(Config.Summon.GemsToUse) or 0
    if budget > 0 and State.SummonGemsSpent >= budget then
        setStatusIfChanged("Gem budget spent; pausing rolls")
    end
end

local function detectSummonCost(packSize)
    local count = (tonumber(packSize) == 10) and 10 or 1
    local rb = getRollBrawlGui()

    if rb then
        local candidates = {}
        for _, d in ipairs(rb:GetDescendants()) do
            if (d:IsA("TextLabel") or d:IsA("TextButton")) and isGuiVisibleChain(d) then
                local low = string.lower(d.Name .. " " .. tostring(d.Text))
                if not isHudNoiseText(low) and (low:find("summon") or low:find("roll") or low:find("cost")) then
                    local txt = tostring(d.Text)
                    if count == 10 and (txt:find("10") or low:find("x10") or low:find("10x")) then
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

local function runSummonCycle(rollOnceFn, opts)
    opts = opts or {}
    local packSize = (tonumber(opts.packSize) == 10) and 10 or (tonumber(Config.Summon.DefaultPackSize) or 1)
    local fallbackUnitCost = tonumber(opts.unitCost) or tonumber(Config.Summon.UnitRollCost) or 1000
    local useFallbackOnNoDelta = (opts.useFallbackOnNoDelta == true)
    local rolledAny = false

    while true do
        if isAlreadyInRaid() then
            setStatusIfChanged("Summon paused (in raid)")
            break
        end

        local allowed, remainingBudget = canSummonWithGems()
        if not allowed then
            break
        end

        local detectedCost, activePack = detectSummonCost(packSize)
        local estimatedCost = tonumber(detectedCost) or (fallbackUnitCost * activePack)

        if (tonumber(Config.Summon.GemsToUse) or 0) > 0 and estimatedCost > remainingBudget then
            if activePack == 10 and opts.allowSingleFallback ~= false then
                local singleCost = detectSummonCost(1)
                if singleCost and singleCost <= remainingBudget then
                    activePack = 1
                    estimatedCost = singleCost
                else
                    setStatusIfChanged("Gem budget spent; pausing rolls")
                    break
                end
            else
                setStatusIfChanged("Gem budget spent; pausing rolls")
                break
            end
        end

        local beforeGems = getCurrentGems()
        local ok, rollResult = pcall(rollOnceFn, activePack, estimatedCost)
        if not ok or not rollResult then
            setStatusIfChanged("Summon attempt failed")
            break
        end

        rolledAny = true
        local explicitSpend = (type(rollResult) == "number" and rollResult > 0) and rollResult or estimatedCost
        local spent, _, observedDelta = waitForGemDelta(beforeGems, explicitSpend)

        if observedDelta then
            recordSummonGemSpend(spent)
            setStatusIfChanged(string.format("%dx roll (-%s gems)", activePack, formatGemCount(spent)))
        elseif useFallbackOnNoDelta then
            recordSummonGemSpend(explicitSpend)
            setStatusIfChanged(string.format("%dx roll (~%s est.)", activePack, formatGemCount(explicitSpend)))
        else
            setStatusIfChanged(string.format("%dx roll (no gem delta)", activePack))
        end

        task.wait(0.25)
    end

    if rolledAny and Config.Summon.AutoCloseBanner then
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
        setStatusIfChanged("In Raid (guard active)")
        return true
    end

    local rb = getRollBrawlGui()
    local raidResult = rb and findButtonByName(rb, "RaidResult", "Frame")
    if raidResult and isGuiVisibleChain(raidResult) then
        State.RaidTapCooldownUntil = 0
        now = os.clock()
    end

    if State.RaidStarting then
        setStatusIfChanged("Raid start in progress")
        return false
    end

    if now < (State.RaidTapCooldownUntil or 0) then
        local rem = math.ceil((State.RaidTapCooldownUntil or now) - now)
        setStatusIfChanged("Raid cooldown (" .. tostring(rem) .. "s)")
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
        setStatusIfChanged("VIM Raid miss (check overlay)")
    else
        State.RaidRetryAt = 0
    end

    State.RaidStarting = false
    restoreBossCamera()
    refreshOverlay()
    return hit
end

-- -------------------------
-- Built-in KaitunOverlay UI
-- -------------------------
local function makeDraggable(frame)
    local dragging = false
    local dragInput = nil
    local dragStart = nil
    local startPos = nil

    frame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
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
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch then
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
    frame.Size = UDim2.fromOffset(440, 46)
    frame.Position = UDim2.new(0.5, -220, 0, 54)
    frame.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
    frame.BackgroundTransparency = 0.12
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Parent = gui
    makeDraggable(frame)

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(90, 130, 255)
    stroke.Thickness = 1
    stroke.Transparency = 0.35
    stroke.Parent = frame

    local label = Instance.new("TextLabel")
    label.Name = "StatusLabel"
    label.Size = UDim2.new(1, -82, 1, -6)
    label.Position = UDim2.fromOffset(10, 3)
    label.BackgroundTransparency = 1
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextWrapped = true
    label.TextTruncate = Enum.TextTruncate.None
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 10
    label.TextColor3 = Color3.fromRGB(235, 240, 255)
    label.Text = formatKaitunSummonLine()
    label.Parent = frame

    local resetBtn = Instance.new("TextButton")
    resetBtn.Name = "ResetSpendButton"
    resetBtn.Size = UDim2.fromOffset(58, 24)
    resetBtn.Position = UDim2.new(1, -66, 0.5, -12)
    resetBtn.BackgroundColor3 = Color3.fromRGB(48, 62, 108)
    resetBtn.BorderSizePixel = 0
    resetBtn.Font = Enum.Font.GothamBold
    resetBtn.TextSize = 11
    resetBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    resetBtn.Text = "Reset"
    resetBtn.Parent = frame

    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(0, 6)
    btnCorner.Parent = resetBtn

    resetBtn.MouseButton1Click:Connect(function()
        resetSummonGemSpend("Spend reset (manual)")
    end)

    OverlayApi = OverlayApi or {}
    OverlayApi.Gui = gui
    OverlayApi.Frame = frame
    OverlayApi.Label = label
    OverlayApi.ResetButton = resetBtn
    OverlayApi.Refresh = function()
        if State.OverlayGen == gen and label and label.Parent then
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
            resetSummonGemSpend("Spend reset (manual)")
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
    local wantTen = (tonumber(packSize) == 10)

    local bestBtn, bestScore = nil, -1
    for _, root in ipairs(roots) do
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                local isBtn = d:IsA("GuiButton") or (d.Name == "TouchPad" and d.Parent and d.Parent:IsA("GuiButton"))
                local btn = (d.Name == "TouchPad" and d.Parent) or d
                if isBtn and btn:IsA("GuiButton") and isGuiVisibleChain(btn) then
                    local lbl = btn:FindFirstChildWhichIsA("TextLabel", true)
                    local txt = lbl and tostring(lbl.Text) or (btn:IsA("TextButton") and tostring(btn.Text) or "")
                    local low = string.lower(btn.Name .. " " .. txt)

                    local blocked = low:find("auto") or low:find("skip") or low:find("close") or low:find("index") or low:find("exit")
                    if not blocked and (low:find("summon") or low:find("roll") or low:find("x10") or low:find("10x") or low:find("x1") or low:find("1x")) then
                        local score = 10
                        if wantTen and (low:find("10") or low:find("x10")) then score = score + 25 end
                        if (not wantTen) and (low:find("1") or low:find("x1")) and not low:find("10") then score = score + 20 end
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

            local ok, err = pcall(function()
                runSummonCycle(function(packSize, expectedCost)
                    if type(Hooks) == "table" and type(Hooks.Summon) == "function" then
                        return Hooks.Summon(packSize, expectedCost)
                    end
                    local btn = findSummonButton(packSize)
                    if btn and triggerButton(btn) then
                        return expectedCost or true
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
    isAlreadyInRaid = isAlreadyInRaid,
    getCurrentGems = getCurrentGems,
    canSummonWithGems = canSummonWithGems,
    recordSummonGemSpend = recordSummonGemSpend,
    resetSummonGemSpend = resetSummonGemSpend,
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

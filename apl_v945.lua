-- =========================================================
-- Moon Hub / KaitunOverlay - APL v945 Full Script + Loader
-- =========================================================

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = LocalPlayer or Players.LocalPlayer
local Env = (type(getgenv) == "function" and getgenv()) or _G

local APL_URL = "https://raw.githubusercontent.com/Wnderingsoul/apl-kaitun/refs/heads/main/apl_v945.lua"

-- Deduplicate loader toasts/re-runs across a short cooldown window
Env._APL_V945_LOAD_LOCK = Env._APL_V945_LOAD_LOCK or { lastRun = 0 }
local nowClock = os.clock()
if (nowClock - (Env._APL_V945_LOAD_LOCK.lastRun or 0)) < 5 and Env.APL_v945 then
    if Env.OverlayApi and type(Env.OverlayApi.Refresh) == "function" then
        pcall(Env.OverlayApi.Refresh)
    end
    return
end
Env._APL_V945_LOAD_LOCK.lastRun = nowClock

local function notify(msg)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "APL v945",
            Text = tostring(msg),
            Duration = 4
        })
    end)
end

local function set3DRenderingEnabled(enabled)
    return pcall(function()
        RunService:Set3dRenderingEnabled(enabled == true)
    end)
end

-- Force 3D rendering ON immediately on launch
set3DRenderingEnabled(true)

local function runAplCore()
    Config = Config or {}
    Config.Raid = Config.Raid or {}
    Config.Raid.BossId = Config.Raid.BossId or "raid_gun"
    Config.Raid.StartDiff = Config.Raid.StartDiff or 1
    Config.Raid.TapCooldown = Config.Raid.TapCooldown or 6

    Config.Summon = Config.Summon or {}
    Config.Summon.AutoStart = (Config.Summon.AutoStart ~= false)
    Config.Summon.AutoEnable3DRender = (Config.Summon.AutoEnable3DRender ~= false)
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
    State.SummonLoopRunning = State.SummonLoopRunning or false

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

    local function tryOpenRaidMenu()
        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        local rb = pg and pg:FindFirstChild("RollBrawl")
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
        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        local rb = pg and pg:FindFirstChild("RollBrawl")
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

    local function getCurrentGems()
        local lp = LocalPlayer
        if not lp then return 0 end

        local ls = lp:FindFirstChild("leaderstats")
        if ls then
            for _, name in ipairs({ "Gems", "Gem", "Diamonds", "Crystals" }) do
                local v = ls:FindFirstChild(name)
                if v and (v:IsA("IntValue") or v:IsA("NumberValue")) then
                    return tonumber(v.Value) or 0
                end
            end
        end

        local pg = lp:FindFirstChild("PlayerGui")
        local rb = pg and pg:FindFirstChild("RollBrawl")
        if rb then
            local hud = rb:FindFirstChild("HUD", true)
            local gemsFrame = hud and hud:FindFirstChild("Gems", true)
            local lbl = gemsFrame and gemsFrame:FindFirstChildWhichIsA("TextLabel", true)
            if lbl then
                local parsed = parseNumericSuffix(lbl.Text)
                if parsed then return parsed end
            end
        end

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
        return string.format(
            "Summon: %s (%s)",
            tostring(State.LastSummonStatus or "Idle"),
            getSummonGemSummary()
        )
    end

    local function refreshOverlay()
        if OverlayApi and type(OverlayApi.Refresh) == "function" then
            pcall(OverlayApi.Refresh)
        end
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
            State.LastSummonStatus = string.format("Gems %s / %s (waiting)", formatGemCount(current), formatGemCount(minGems))
            return false, 0
        end

        if budget > 0 then
            local remaining = budget - (tonumber(State.SummonGemsSpent) or 0)
            if remaining <= 0 then
                State.LastSummonStatus = string.format("Summon budget reached (%s)", formatGemCount(budget))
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
            State.LastSummonStatus = "Gem budget spent; pausing rolls"
        end
    end

    local function detectSummonCost(packSize)
        local count = (tonumber(packSize) == 10) and 10 or 1
        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        local rb = pg and pg:FindFirstChild("RollBrawl")

        if rb then
            local candidates = {}
            for _, d in ipairs(rb:GetDescendants()) do
                if d:IsA("TextLabel") or d:IsA("TextButton") then
                    local low = string.lower(d.Name .. " " .. tostring(d.Text))
                    if low:find("summon") or low:find("roll") or low:find("cost") or low:find("gem") then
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

        while true do
            if isAlreadyInRaid() then
                State.LastSummonStatus = "Summon paused (in raid)"
                refreshOverlay()
                break
            end

            local allowed, remainingBudget = canSummonWithGems()
            if not allowed then
                refreshOverlay()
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
                        State.LastSummonStatus = "Gem budget spent; pausing rolls"
                        refreshOverlay()
                        break
                    end
                else
                    State.LastSummonStatus = "Gem budget spent; pausing rolls"
                    refreshOverlay()
                    break
                end
            end

            local beforeGems = getCurrentGems()
            local ok, rollResult = pcall(rollOnceFn, activePack, estimatedCost)
            if not ok or not rollResult then
                State.LastSummonStatus = "Summon attempt failed"
                refreshOverlay()
                break
            end

            local explicitSpend = (type(rollResult) == "number" and rollResult > 0) and rollResult or estimatedCost
            local spent, _, observedDelta = waitForGemDelta(beforeGems, explicitSpend)

            if observedDelta then
                recordSummonGemSpend(spent)
                State.LastSummonStatus = string.format("%dx roll (-%s gems)", activePack, formatGemCount(spent))
            elseif useFallbackOnNoDelta then
                recordSummonGemSpend(explicitSpend)
                State.LastSummonStatus = string.format("%dx roll (~%s est.)", activePack, formatGemCount(explicitSpend))
            else
                State.LastSummonStatus = string.format("%dx roll (no gem delta)", activePack)
            end

            refreshOverlay()
            task.wait(0.25)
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
            State.LastSummonStatus = "In Raid (guard active)"
            refreshOverlay()
            return true
        end

        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        local rb = pg and pg:FindFirstChild("RollBrawl")
        local raidResult = rb and findButtonByName(rb, "RaidResult", "Frame")
        if raidResult and isGuiVisibleChain(raidResult) then
            State.RaidTapCooldownUntil = 0
            now = os.clock()
        end

        if State.RaidStarting then
            State.LastSummonStatus = "Raid start in progress"
            refreshOverlay()
            return false
        end

        if now < (State.RaidTapCooldownUntil or 0) then
            local rem = math.ceil((State.RaidTapCooldownUntil or now) - now)
            State.LastSummonStatus = "Raid cooldown (" .. tostring(rem) .. "s)"
            refreshOverlay()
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
                local ok, res = pcall(primaryRaid.InvokeServer, primaryRaid, table.unpack(payloads[lockedIdx]))
                if ok and type(isRaidResponseHit) == "function" and isRaidResponseHit(res) then
                    hit = true
                    State.LastSummonStatus = "Raid RF #" .. tostring(lockedIdx)
                end
            end
            if not hit then
                for idx, args in ipairs(payloads) do
                    local ok, res = pcall(primaryRaid.InvokeServer, primaryRaid, table.unpack(args))
                    if ok and type(isRaidResponseHit) == "function" and isRaidResponseHit(res) then
                        State.WinningRaidPayloadIndex = idx
                        hit = true
                        State.LastSummonStatus = "Raid RF #" .. tostring(idx)
                        break
                    end
                end
            end
        end

        if not hit then
            local goBtn, reason = tryOpenRaidMenu()
            if goBtn and triggerButton(goBtn) then
                hit = true
                State.LastSummonStatus = "VIM Raid: " .. tostring(reason or goBtn.Name)
            end
        end

        if not hit and type(getScanTargets) == "function" then
            local scanned = getScanTargets()
            for _, btn in ipairs(scanned.buttons or {}) do
                if btn.Visible and triggerButton(btn) then
                    hit = true
                    State.LastSummonStatus = "Scan VIM: " .. btn.Name
                    break
                end
            end
        end

        if type(safeFire) == "function" then safeFire("Ready") end

        if not hit then
            State.RaidProbeRetryAt = os.clock() + 15
            State.RaidRetryAt = os.clock() + 5
            if type(setMode) == "function" then setMode("RaidIdle") end
            State.LastSummonStatus = "VIM Raid miss (check overlay)"
        else
            State.RaidRetryAt = 0
        end

        State.RaidStarting = false
        refreshOverlay()
        return hit
    end

    -- -------------------------
    -- Built-in KaitunOverlay UI
    -- -------------------------
    local function mountKaitunOverlay()
        local parent = nil
        local okCore = pcall(function()
            local test = Instance.new("Folder")
            test.Parent = CoreGui
            test:Destroy()
            parent = CoreGui
        end)
        if not okCore or not parent then
            local pg = LocalPlayer and (LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5))
            parent = pg
        end
        if not parent then return nil end

        local existing = parent:FindFirstChild("MoonHub_KaitunOverlay")
        if existing then
            existing:Destroy()
        end

        local gui = Instance.new("ScreenGui")
        gui.Name = "MoonHub_KaitunOverlay"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        gui.DisplayOrder = 999
        gui.Parent = parent

        -- Compact top-center-left pill tucked clear of bottom fighter cards & right HUD
        local frame = Instance.new("Frame")
        frame.Name = "KaitunOverlay"
        frame.Size = UDim2.fromOffset(330, 34)
        frame.Position = UDim2.new(0.5, -165, 0, 54)
        frame.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
        frame.BackgroundTransparency = 0.12
        frame.BorderSizePixel = 0
        frame.Active = true
        frame.Draggable = true
        frame.Parent = gui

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
        label.Size = UDim2.new(1, -76, 1, 0)
        label.Position = UDim2.fromOffset(10, 0)
        label.BackgroundTransparency = 1
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextTruncate = Enum.TextTruncate.AtEnd
        label.Font = Enum.Font.GothamMedium
        label.TextSize = 11
        label.TextColor3 = Color3.fromRGB(235, 240, 255)
        label.Text = formatKaitunSummonLine()
        label.Parent = frame

        local resetBtn = Instance.new("TextButton")
        resetBtn.Name = "ResetSpendButton"
        resetBtn.Size = UDim2.fromOffset(58, 22)
        resetBtn.Position = UDim2.new(1, -66, 0.5, -11)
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
            if label and label.Parent then
                label.Text = formatKaitunSummonLine()
            end
        end
        Env.OverlayApi = OverlayApi

        task.spawn(function()
            while gui.Parent do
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
    local function findSummonButton()
        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        local rb = pg and pg:FindFirstChild("RollBrawl")
        local roots = { rb, pg }

        for _, root in ipairs(roots) do
            if root then
                for _, name in ipairs({ "Summon", "Roll", "SummonButton", "RollButton" }) do
                    local btn = findButtonByName(root, name, "GuiButton")
                    if btn and isGuiVisibleChain(btn) then
                        return btn
                    end
                end
            end
        end
        return nil
    end

    local function startAutoSummonLoop()
        if State.SummonLoopRunning then return end
        State.SummonLoopRunning = true

        task.spawn(function()
            task.wait(1)
            while true do
                if Config.Summon.AutoEnable3DRender then
                    set3DRenderingEnabled(true)
                end

                local ok, err = pcall(function()
                    runSummonCycle(function(packSize, expectedCost)
                        if type(Hooks) == "table" and type(Hooks.Summon) == "function" then
                            return Hooks.Summon(packSize, expectedCost)
                        end
                        local btn = findSummonButton()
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
end

-- Try remote loadstring first; fall back to local runAplCore() when HTTP is blocked/silent
local loader = (type(loadstring) == "function" and loadstring) or load
local loadedRemote = false

if type(loader) == "function" and type(game.HttpGet) == "function" then
    local ok, body = pcall(game.HttpGet, game, APL_URL, true)
    if ok and type(body) == "string" and #body > 0 and not body:find("^%s*<!DOCTYPE") then
        local fn, compileErr = loader(body, "@apl_v945_remote.lua")
        if fn then
            local runOk, runErr = pcall(fn)
            if runOk then
                loadedRemote = true
                notify("3D ON | Remote OK")
            else
                notify("Remote runtime err: " .. tostring(runErr))
            end
        else
            notify("Remote compile err: " .. tostring(compileErr))
        end
    end
end

if not loadedRemote then
    local ok, err = pcall(runAplCore)
    if ok then
        notify("3D ON | Local OK")
    else
        notify("Local err: " .. tostring(err))
    end
end

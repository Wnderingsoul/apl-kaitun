-- ==========================================================================
-- KAITUN OVERLAY UI (v9.4.5 Consolidated + Responsive Bottom Bar + 3D Guard)
-- ==========================================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local env = (getgenv and getgenv()) or _G
local LocalPlayer = LocalPlayer or Players.LocalPlayer
local Config = Config or env.KaitunConfig
local State = State or env.KaitunState

local OverlayApi = {
    Refresh = function() end,
    Destroy = function() end,
}

local function resolveUiParent()
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    return LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
end

local function set3dRenderingSafe(enabled)
    local ok, err = pcall(function()
        RunService:Set3dRenderingEnabled(enabled)
    end)
    if ok then
        return true, enabled and "3D: ON" or "3D: OFF"
    end
    return false, "3D: ERR"
end

local function mountKaitunOverlay()
    local parent = resolveUiParent()
    if not parent or not Config or not State then return end

    for _, containerName in ipairs({ "OverlayHUDGui", "KaitunRenderBackdrop", "AplHud", "AplToast", "KaitunOverlay", "KaitunOverlayErr" }) do
        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        if pg and pg:FindFirstChild(containerName) then
            pcall(function() pg[containerName]:Destroy() end)
        end
        if gethui then
            local ok, h = pcall(gethui)
            if ok and h and h:FindFirstChild(containerName) then
                pcall(function() h[containerName]:Destroy() end)
            end
        end
    end

    local sg = Instance.new("ScreenGui")
    sg.Name = "KaitunOverlay"
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 10000
    sg.IgnoreGuiInset = true
    sg.Parent = parent

    local root = Instance.new("Frame")
    root.Name = "Root"
    root.Size = UDim2.new(1, 0, 1, 0)
    root.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
    root.BackgroundTransparency = 0.04
    root.BorderSizePixel = 0
    root.Parent = sg

    -- Top Header Bar
    local header = Instance.new("Frame")
    header.Name = "Header"
    header.Size = UDim2.new(1, 0, 0, 44)
    header.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
    header.BorderSizePixel = 0
    header.Parent = root

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(1, -290, 1, 0)
    titleLbl.Position = UDim2.new(0, 16, 0, 0)
    titleLbl.BackgroundTransparency = 1
    titleLbl.TextColor3 = Color3.fromRGB(241, 245, 249)
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 15
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Text = "APL v9.4.5 | Booting..."
    titleLbl.Parent = header

    local function makeHeaderBtn(text, offsetX, width, bg)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, width, 0, 32)
        btn.Position = UDim2.new(1, offsetX, 0.5, -16)
        btn.BackgroundColor3 = bg or Color3.fromRGB(45, 55, 72)
        btn.BorderSizePixel = 0
        btn.TextColor3 = Color3.fromRGB(248, 250, 252)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 12
        btn.Text = text
        btn.Parent = header
        return btn
    end

    local uisBtn   = makeHeaderBtn("UIS",   -268, 54, Color3.fromRGB(51, 65, 85))
    local minBtn   = makeHeaderBtn("-",     -206, 42, Color3.fromRGB(51, 65, 85))
    local pauseBtn = makeHeaderBtn("PAUSE", -156, 142, Color3.fromRGB(51, 65, 85))

    -- Telemetry Body
    local bodyFrame = Instance.new("Frame")
    bodyFrame.Name = "Body"
    bodyFrame.Size = UDim2.new(1, -32, 1, -124)
    bodyFrame.Position = UDim2.new(0, 16, 0, 56)
    bodyFrame.BackgroundTransparency = 1
    bodyFrame.Parent = root

    local statsLbl = Instance.new("TextLabel")
    statsLbl.Size = UDim2.new(1, 0, 1, 0)
    statsLbl.BackgroundTransparency = 1
    statsLbl.TextColor3 = Color3.fromRGB(226, 232, 240)
    statsLbl.Font = Enum.Font.Code
    statsLbl.TextSize = 15
    statsLbl.TextXAlignment = Enum.TextXAlignment.Left
    statsLbl.TextYAlignment = Enum.TextYAlignment.Top
    statsLbl.TextWrapped = true
    statsLbl.Parent = bodyFrame

    -- Responsive Bottom Action Strip (no right-edge clipping)
    local bottomBar = Instance.new("ScrollingFrame")
    bottomBar.Name = "BottomBar"
    bottomBar.Size = UDim2.new(1, -24, 0, 48)
    bottomBar.Position = UDim2.new(0, 12, 1, -58)
    bottomBar.BackgroundTransparency = 1
    bottomBar.BorderSizePixel = 0
    bottomBar.ScrollBarThickness = 3
    bottomBar.ScrollingDirection = Enum.ScrollingDirection.X
    bottomBar.AutomaticCanvasSize = Enum.AutomaticSize.X
    bottomBar.CanvasSize = UDim2.new(0, 0, 0, 0)
    bottomBar.Parent = root

    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Padding = UDim.new(0, 6)
    layout.Parent = bottomBar

    local function makeActionBtn(label, w)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, w or 78, 0, 38)
        b.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
        b.BorderSizePixel = 0
        b.TextColor3 = Color3.fromRGB(241, 245, 249)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 11
        b.Text = label
        b.Parent = bottomBar
        return b
    end

    local bossBtn  = makeActionBtn("BOSS", 72)
    local diffBtn  = makeActionBtn("D" .. tostring(Config.Raid.StartDiff or 1), 54)
    local focusBtn = makeActionBtn("LIM-MR", 76)
    local batchBtn = makeActionBtn("x" .. tostring(Config.Summon.BatchSize or 50), 56)
    local sumBtn   = makeActionBtn("SUM: ON", 84)
    local d3Btn    = makeActionBtn("3D: ON", 74)
    local dropsBtn = makeActionBtn("DROPS", 76)
    local rollBtn  = makeActionBtn("ROLL", 68)
    local rstBtn   = makeActionBtn("RST", 60)

    local miniPill = Instance.new("TextButton")
    miniPill.Name = "MiniPill"
    miniPill.Visible = false
    miniPill.Size = UDim2.new(0, 260, 0, 32)
    miniPill.Position = UDim2.new(0.5, -130, 0, 8)
    miniPill.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
    miniPill.BorderSizePixel = 0
    miniPill.TextColor3 = Color3.fromRGB(241, 245, 249)
    miniPill.Font = Enum.Font.GothamBold
    miniPill.TextSize = 12
    miniPill.Text = "APL v9.4.5 (Tap to Expand)"
    miniPill.Parent = sg

    local showDrops = false
    local collapsed = false
    local last3dStatus = nil

    local function sync3dState()
        Config.Render = Config.Render or {}
        local disable3d = Config.Render.Disable3DRendering == true
        local ok, label = set3dRenderingSafe(not disable3d)
        last3dStatus = ok and label or "3D: ERR"
        d3Btn.Text = last3dStatus
    end

    local function cycleBoss()
        local list = (Config.Raid and Config.Raid.BossList) or { "raid_gun", "rb_golem", "rb_owl" }
        local idx = 1
        for i, id in ipairs(list) do
            if id == State.ActiveRaidBoss then
                idx = (i % #list) + 1
                break
            end
        end
        State.ActiveRaidBoss = list[idx]
        Config.Raid.BossId = State.ActiveRaidBoss
    end

    local function cycleDiff()
        State.ActiveRaidDiff = (tonumber(State.ActiveRaidDiff) or 1) % 3 + 1
        Config.Raid.StartDiff = State.ActiveRaidDiff
        diffBtn.Text = "D" .. tostring(State.ActiveRaidDiff)
    end

    local function cycleBatch()
        local order = { 1, 10, 50 }
        local cur = tonumber(Config.Summon.BatchSize) or 50
        local nextVal = order[1]
        for i, v in ipairs(order) do
            if v == cur then
                nextVal = order[(i % #order) + 1]
                break
            end
        end
        Config.Summon.BatchSize = nextVal
        batchBtn.Text = "x" .. tostring(nextVal)
    end

    uisBtn.MouseButton1Click:Connect(function()
        Config.UI = Config.UI or {}
        Config.UI.ShowStatsOverlay = not (Config.UI.ShowStatsOverlay ~= false)
        bodyFrame.Visible = Config.UI.ShowStatsOverlay ~= false
    end)

    minBtn.MouseButton1Click:Connect(function()
        collapsed = not collapsed
        root.Visible = not collapsed
        miniPill.Visible = collapsed
    end)

    miniPill.MouseButton1Click:Connect(function()
        collapsed = false
        root.Visible = true
        miniPill.Visible = false
    end)

    pauseBtn.MouseButton1Click:Connect(function()
        State.Paused = not State.Paused
        pauseBtn.Text = State.Paused and "RESUME" or "PAUSE"
    end)

    bossBtn.MouseButton1Click:Connect(function()
        cycleBoss()
        if Hooks and Hooks.StartRaid then
            task.spawn(Hooks.StartRaid, State.ActiveRaidBoss, State.ActiveRaidDiff)
        end
    end)

    diffBtn.MouseButton1Click:Connect(function()
        cycleDiff()
        if Hooks and Hooks.StartRaid then
            task.spawn(Hooks.StartRaid, State.ActiveRaidBoss, State.ActiveRaidDiff)
        end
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

    batchBtn.MouseButton1Click:Connect(cycleBatch)

    sumBtn.MouseButton1Click:Connect(function()
        Config.Summon.AutoSummon = not (Config.Summon.AutoSummon ~= false)
        sumBtn.Text = Config.Summon.AutoSummon and "SUM: ON" or "SUM: OFF"
    end)

    d3Btn.MouseButton1Click:Connect(function()
        Config.Render = Config.Render or {}
        Config.Render.Disable3DRendering = not (Config.Render.Disable3DRendering == true)
        sync3dState()
    end)

    dropsBtn.MouseButton1Click:Connect(function()
        showDrops = not showDrops
    end)

    rollBtn.MouseButton1Click:Connect(function()
        if Hooks and Hooks.SummonBatch then
            task.spawn(Hooks.SummonBatch)
        else
            State.LastSummonStatus = "No SummonBatch hook"
        end
    end)

    rstBtn.MouseButton1Click:Connect(function()
        State.GemsSpent = 0
        State.Secrets = 0
        State.Divines = 0
        State.BossesDefeated = 0
        State.DefeatedByBoss = {}
        State.LastDefeatText = "None yet"
        State.RaidProbeRetryAt = 0
        State.RaidRetryAt = 0
    end)

    OverlayApi.Refresh = function()
        if not sg or not sg.Parent then return end
        local bossId = State.ActiveRaidBoss or (Config.Raid and Config.Raid.BossId) or "raid_gun"
        local bossLabel = (Config.Raid and Config.Raid.BossLabels and Config.Raid.BossLabels[bossId]) or bossId
        local diff = tonumber(State.ActiveRaidDiff) or 1
        local meta = (type(getDiffMeta) == "function" and getDiffMeta(bossId, diff)) or { name = "NORMAL", recPower = 30000 }
        local liveGems = (type(callHook) == "function" and callHook("GetGems")) or State.Gems
        local power = (type(callHook) == "function" and callHook("GetTeamPower")) or 0
        local lv = LocalPlayer and (LocalPlayer:GetAttribute("Level") or LocalPlayer:GetAttribute("Lv")) or "?"
        local retryRem = math.max(0, math.ceil((State.RaidRetryAt or 0) - os.clock()))
        local gemText = type(liveGems) == "number" and tostring(liveGems) or "N/A"
        local lockTag = (LiveGem and LiveGem.BoundObj) and " [LOCKED]" or ""
        local drops = (Config.Raid and Config.Raid.BossDrops and Config.Raid.BossDrops[bossId]) or {}
        local breakdownText = (type(formatDefeatedBreakdown) == "function" and formatDefeatedBreakdown()) or "none"

        titleLbl.Text = string.format("APL v9.4.5 | %s | Gems:%s", tostring(bossLabel), gemText)
        pauseBtn.Text = State.Paused and "RESUME" or "PAUSE"
        diffBtn.Text = "D" .. tostring(diff)
        batchBtn.Text = "x" .. tostring(Config.Summon and Config.Summon.BatchSize or 50)
        sumBtn.Text = (Config.Summon and Config.Summon.AutoSummon ~= false) and "SUM: ON" or "SUM: OFF"
        if last3dStatus then
            d3Btn.Text = last3dStatus
        else
            d3Btn.Text = (Config.Render and Config.Render.Disable3DRendering) and "3D: OFF" or "3D: ON"
        end

        local lines = {
            string.format("Lv: %s | Power: %s | Mode: %s", tostring(lv), tostring(power), tostring(State.CurrentMode)),
            string.format("Boss: %s (%s) | Diff: %s (Rec %s)", tostring(bossLabel), tostring(bossId), tostring(meta.name), tostring(meta.recPower)),
            string.format("Focus: %s (x%s) | Tab: %s", tostring(Config.Summon.LimitedFocus), tostring(Config.Summon.BatchSize), tostring(State.MatchedLimitedTab)),
            string.format("Gems: %s%s | Spent: %s", gemText, lockTag, tostring(State.GemsSpent or 0)),
            string.format("Secrets: %s | Divines: %s", tostring(State.Secrets or 0), tostring(State.Divines or 0)),
            string.format("Bosses Defeated: %s | Retry: %ds", tostring(State.BossesDefeated or 0), retryRem),
            string.format("Last Clear: %s", tostring(State.LastDefeatText or "None yet")),
            string.format("Breakdown: %s", breakdownText),
            showDrops and ("Drops: " .. table.concat(drops, ", ")) or ("Drops (" .. tostring(#drops) .. " items) -> tap DROPS"),
            string.format("Summon: %s (%d/%d)", tostring(State.LastSummonStatus), State.SummonSuccesses or 0, State.SummonAttempts or 0),
            string.format("GemPath: %s", tostring(Config.UI and Config.UI.GemLabelPath or "RollBrawl.HUD.Gems.BlueGems.Label")),
        }
        statsLbl.Text = table.concat(lines, "\n")
    end

    OverlayApi.Destroy = function()
        if sg and sg.Parent then sg:Destroy() end
    end

    OverlayApi.Refresh()
end

local function safeMountOverlay()
    local ok, err = pcall(mountKaitunOverlay)
    if not ok then
        warn("[KaitunOverlay] mount failed:", tostring(err))
        local parent = resolveUiParent()
        if parent then
            local errGui = Instance.new("ScreenGui")
            errGui.Name = "KaitunOverlayErr"
            errGui.ResetOnSpawn = false
            errGui.DisplayOrder = 10001
            errGui.Parent = parent

            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(0, 420, 0, 32)
            lbl.Position = UDim2.new(0.5, -210, 0, 8)
            lbl.BackgroundColor3 = Color3.fromRGB(127, 29, 29)
            lbl.TextColor3 = Color3.fromRGB(254, 226, 226)
            lbl.Font = Enum.Font.Code
            lbl.TextSize = 12
            lbl.TextWrapped = true
            lbl.Text = "UI ERR: " .. tostring(err)
            lbl.Parent = errGui
        end
    end
end

safeMountOverlay()

task.spawn(function()
    while State and State.Running do
        pcall(function()
            if OverlayApi and OverlayApi.Refresh then
                OverlayApi.Refresh()
            end
        end)
        task.wait(1)
    end
end)

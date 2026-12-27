-- APL v9.4.5 (Host at ScriptUrl for Redfinger loadstring)
getgenv().KaitunConfig = getgenv().KaitunConfig or {}
local C = getgenv().KaitunConfig
C.Raid = C.Raid or { BossId="raid_gun", BossList={"raid_gun","rb_golem","rb_owl"}, BossLabels={raid_gun="Arsenal Horror",rb_golem="Siege Golem",rb_owl="Owl Empress"}, StartDiff=1, TransferToHigherDiff=true, AutoEnableRaidFight=true, FailCooldownSeconds=3600 }
C.Summon = C.Summon or { AutoSummon=true, AutoOpenBanner=true, AutoSummonTick=1.5, BannerPage="LimitedPage", LimitedFocus="MASK_REAPERS", TargetKeywords={"mask","reaper","reapers","scythemaster"}, BatchSize=50, ForceBatchOnUnlock=50, MinGemsToSummon=1e6, WaitForGemTarget=true, SummonInterval=8, SkipAnimation=true, MaxSkipWaitSeconds=6, StallTimeoutSeconds=3, AutoSellPets=true, SellMaxRarity="Legendary", BatchGemCost={[1]=1000,[10]=10000,[50]=50000} }
C.Gear = C.Gear or { SalvageMaxRarity="Mythic", AutoEquipBestGear=true, AutoUpgradeGearToPlus5=true, MaxGearUpgradeLevel=5, GearMaintInterval=15 }
C.Render = C.Render or { Disable3DRendering=true, BlankVoid=true, DisableAnimations=true }
C.Reconnect = C.Reconnect or { AutoReconnect=true, AutoExecute=true, ScriptUrl="" }
C.UI = C.UI or { ShowStatsOverlay=true, Width=620, Height=400, MinWidth=260, MinHeight=160, MaxWidth=780, MaxHeight=540, UseLegacyDraggable=false, GemLabelPath="RollBrawl.HUD.Gems.BlueGems.Label" }

local Players,RS,RunS,TPS,GS,UIS = game:GetService("Players"),game:GetService("ReplicatedStorage"),game:GetService("RunService"),game:GetService("TeleportService"),game:GetService("GuiService"),game:GetService("UserInputService")
local VIM = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil
local LP = Players.LocalPlayer
local Remotes = RS:WaitForChild("Remotes", 15); if not Remotes then return end

local GEAR_UI_PATHS = { EquipBest = "", Upgrade = "" }

local S = {
    Running=true, Paused=false, Minimized=false, CurrentMode="RaidIdle",
    ActiveRaidBoss=C.Raid.BossId, ActiveRaidDiff=C.Raid.StartDiff or 1, CurrentRaidDiff=C.Raid.StartDiff or 1,
    RaidRetryAt=0, RaidProbeRetryAt=0, LastMaintAt=0, LastGearMaintAt=0, BackdropRef=nil,
    Gems=nil, GemsSpent=0, LastObservedGems=nil, Secrets=0, Divines=0, BossesDefeated=0, DefeatedByBoss={},
    LastDefeatText="None yet", ClearLatch=false, GearEquips=0, GearUpgrades=0, LastGearStatus="Idle",
    SummonBusy=false, SummonBusySince=0, SummonGateUnlocked=false, SummonAttempts=0, SummonSuccesses=0,
    LastSummonStatus="Idle", MatchedLimitedTab="LimitedPage"
}

local function getHud() local pg=LP:FindFirstChild("PlayerGui"); local rb=pg and pg:FindFirstChild("RollBrawl"); return rb and rb:FindFirstChild("HUD") end
local function resolvePath(root,p) if not root or type(p)~="string" or p=="" then return end local cur=root for seg in (p:gsub("^PlayerGui%.",""):gmatch("[^%.]+")) do cur=cur and cur:FindFirstChild(seg); if not cur then return end end return cur end
local function visChain(inst) local cur=inst local pg=LP:FindFirstChild("PlayerGui") while cur and cur~=pg do if cur:IsA("GuiObject") and not cur.Visible then return false end cur=cur.Parent end return true end
local function parseNum(s) if type(s)~="string" then return end local cl=s:gsub(",",""):gsub("%s+","") local n,k=cl:match("^([%d%.]+)([KkMmBbTt]?)$") local b=tonumber(n) if b then local m={K=1e3,M=1e6,B=1e9,T=1e12}; return b*(m[(k or ""):upper()] or 1) end return tonumber(s:gsub("[^%d]","")) end
local function fireBtn(inst)
    if not inst then return false end
    local t = inst:IsA("GuiButton") and inst or (inst:FindFirstAncestorWhichIsA("GuiButton") or inst.Parent)
    if not t then return false end
    local okHit=false
    for _,sigName in ipairs({"Activated","MouseButton1Click","MouseButton1Down"}) do
        local ok,sig=pcall(function() return t[sigName] end)
        if ok and sig and getconnections then
            for _,c in ipairs(getconnections(sig)) do if c.Function then pcall(c.Function); okHit=true end end
        end
    end
    return okHit
end
local function syncGems(g) if type(g)~="number" then return end if S.LastObservedGems and g<S.LastObservedGems then S.GemsSpent+=(S.LastObservedGems-g) end S.Gems,S.LastObservedGems=g,g end

local LiveGem = { Obj=nil, Conn=nil }
local function getGems()
    local pg=LP:FindFirstChild("PlayerGui"); local obj=resolvePath(pg, C.UI.GemLabelPath)
    if obj and (obj:IsA("TextLabel") or obj:IsA("TextButton")) then
        if LiveGem.Obj~=obj then
            if LiveGem.Conn then pcall(function() LiveGem.Conn:Disconnect() end) end
            LiveGem.Obj=obj
            LiveGem.Conn=obj:GetPropertyChangedSignal("Text"):Connect(function() syncGems(parseNum(obj.Text or "")) end)
        end
        local n=parseNum(obj.Text or ""); if n then syncGems(n); return n end
    end
    return S.Gems
end

local function invokeGear(actions, ...)
    local rf=Remotes:FindFirstChild("Gear")
    if rf and rf:IsA("RemoteFunction") then for _,a in ipairs(actions) do local ok,res=pcall(rf.InvokeServer,rf,a,...); if ok and res~=false then return true end end end
    local re=Remotes:FindFirstChild("GearAbility")
    if re and re:IsA("RemoteEvent") then for _,a in ipairs(actions) do if pcall(re.FireServer,re,a,...) then return true end end end
    return false
end

local function clickGearUi(path, kws)
    local pg=LP:FindFirstChild("PlayerGui"); if not pg then return false end
    if path~="" then local b=resolvePath(pg,path); if b and visChain(b) and fireBtn(b) then return true end end
    local hud=getHud()
    for _,root in ipairs({hud and hud:FindFirstChild("Gear"), hud and hud:FindFirstChild("Units"), pg}) do
        if root then for _,d in ipairs(root:GetDescendants()) do
            if (d:IsA("TextButton") or d:IsA("ImageButton")) and d.Visible and visChain(d) and not d:GetFullName():lower():find("moonkaitunoverlay") then
                local key=(d.Name.." "..(d:IsA("TextButton") and (d.Text or "") or "")):lower()
                for _,kw in ipairs(kws) do if key:find(kw,1,true) and fireBtn(d) then return true end end
            end
        end end
    end
    return false
end

local Hooks
Hooks = {
    GetTeamPower=function() local a=LP:GetAttribute("Power") or LP:GetAttribute("TeamPower"); return type(a)=="number" and a or 0 end,
    GetGems=getGems,
    GetRecommendedRaidPower=function(_,d) return ({[1]=30000,[2]=69000,[3]=135000})[d] or math.huge end,
    IsInRaid=function() local h=getHud(); local l=h and h:FindFirstChild("LeaveRaid") and h.LeaveRaid:FindFirstChild("Label"); return (l and l:IsA("TextLabel") and visChain(l)) or LP:GetAttribute("InRaid")==true end,
    IsRaidClearedVisible=function() local h=getHud(); local r=h and h:FindFirstChild("RaidResult") and h.RaidResult:FindFirstChild("panel") and h.RaidResult.panel:FindFirstChild("ribbon") and h.RaidResult.panel.ribbon:FindFirstChild("Label"); return r and r:IsA("TextLabel") and visChain(r) and r.Text:upper():find("CLEARED",1,true)~=nil end,
    EnsureAutoRaid=function() local h=getHud(); local l=h and h:FindFirstChild("RaidAutoFight") and h.RaidAutoFight:FindFirstChild("Label"); if l and l:IsA("TextLabel") and l.Text:upper():find("OFF",1,true) then fireBtn(l) end end,
    StartRaid=function(bossId,diff)
        S.ActiveRaidBoss,S.ActiveRaidDiff,S.CurrentMode=bossId,diff,"Raid"
        local now=os.clock(); local cd=math.min(C.Raid.FailCooldownSeconds or 3600,15); local hit=false
        if now>=(S.RaidProbeRetryAt or 0) then
            local rf=Remotes:FindFirstChild("Raid")
            if rf and rf:IsA("RemoteFunction") then
                local payloads={{"Start",bossId,diff},{"Create",bossId,diff},{"Enter",bossId,diff},{{Action="Start",BossId=bossId,Difficulty=diff}},{{Type="Start",Boss=bossId,Diff=diff}},{bossId,diff}}
                for i,args in ipairs(payloads) do
                    local ok,res=pcall(rf.InvokeServer,rf,table.unpack(args))
                    if ok and res~=nil then hit=true; S.RaidProbeRetryAt=0; S.RaidRetryAt=0; warn(("[RaidProbe] Hit #%d"):format(i)); break end
                end
            end
            if not hit then S.RaidProbeRetryAt=now+cd; S.RaidRetryAt=now+cd; S.CurrentMode="RaidIdle"; S.LastSummonStatus=("RaidProbe miss (%.0fs)"):format(cd) end
        else S.CurrentMode="RaidIdle" end
        local ready=Remotes:FindFirstChild("Ready"); if ready and ready:IsA("RemoteEvent") then pcall(ready.FireServer,ready) end
        local h=getHud(); local ui=h and (h:FindFirstChild("Raid") or h:FindFirstChild("Raids"))
        if ui then fireBtn(ui); for _,d in ipairs(ui:GetDescendants()) do if d:IsA("GuiButton") and (d.Name.." "..(d:IsA("TextButton") and d.Text or "")):lower():match("solo|start|enter|play|fight") then fireBtn(d) end end end
    end,
    EquipBestGearForActiveUnits=function()
        if C.Gear.AutoEquipBestGear==false then return end
        local ok=invokeGear({"EquipBest","AutoEquipBest","EquipTeamBest"}) or clickGearUi(GEAR_UI_PATHS.EquipBest,{"equip best","equipbest","best","auto equip"})
        if ok then S.GearEquips+=1; S.LastGearStatus="Equipped best" end
    end,
    UpgradeEquippedGearToPlus5=function()
        if C.Gear.AutoUpgradeGearToPlus5==false then return end
        local maxLv=tonumber(C.Gear.MaxGearUpgradeLevel) or 5; local up=false
        for step=1,maxLv do
            if invokeGear({"UpgradeToMax","Upgrade","Enhance","LevelUp"},nil,step) or clickGearUi(GEAR_UI_PATHS.Upgrade,{"upgrade","enhance","level up","+5"}) then
                up=true; S.GearUpgrades+=1; task.wait(0.1)
            else break end
        end
        if up then S.LastGearStatus=("Upgraded <= +%d"):format(maxLv) end
    end,
    SellWeakPets=function(r) local rf=Remotes:FindFirstChild("Pet"); if rf and rf:IsA("RemoteFunction") then pcall(rf.InvokeServer,rf,"AutoSell",r) end end,
    SalvageGear=function(r) local rf=Remotes:FindFirstChild("Gear"); if rf and rf:IsA("RemoteFunction") then pcall(rf.InvokeServer,rf,"Salvage",r) end end,
    SummonBatch=function()
        if S.SummonBusy then return end; S.SummonBusy=true; S.SummonBusySince=os.clock()
        pcall(function()
            S.SummonAttempts+=1; local batch=C.Summon.BatchSize or 50; local h=getHud()
            local panel=h and h:FindFirstChild("Roll") and h.Roll:FindFirstChild("panel")
            local page=panel and panel:FindFirstChild(C.Summon.BannerPage or "LimitedPage",true)
            local btn=page and page:FindFirstChild("Pull"..tostring(batch),true)
            if btn and fireBtn(btn) then S.SummonSuccesses+=1; S.LastSummonStatus="Clicked Pull"..batch
            else
                local r=Remotes:FindFirstChild("Roll")
                if r and r:IsA("RemoteFunction") then pcall(r.InvokeServer,r,C.Summon.BannerPage or "LimitedPage",batch); S.SummonSuccesses+=1
                elseif r and r:IsA("RemoteEvent") then pcall(r.FireServer,r,C.Summon.BannerPage or "LimitedPage",batch); S.SummonSuccesses+=1 end
            end
        end)
        S.SummonBusy=false
    end,
}

local function mountUI()
    local parent=(pcall(function() return gethui() end) and gethui()) or game:GetService("CoreGui") or LP:WaitForChild("PlayerGui")
    local old=parent:FindFirstChild("MoonKaitunOverlay"); if old then old:Destroy() end
    local sg=Instance.new("ScreenGui"); sg.Name="MoonKaitunOverlay"; sg.ResetOnSpawn=false; sg.IgnoreGuiInset=true; sg.DisplayOrder=999999; sg.Parent=parent
    local bg=Instance.new("Frame"); bg.Size=UDim2.fromScale(1,1); bg.BackgroundColor3=Color3.new(0,0,0); bg.Visible=C.Render.BlankVoid==true; bg.Parent=sg; S.BackdropRef=bg
    local f=Instance.new("Frame"); f.Size=UDim2.fromOffset(C.UI.Width,C.UI.Height); f.Position=UDim2.new(0.5,-310,0.12,0); f.BackgroundColor3=Color3.fromRGB(16,18,24); f.Active=true; f.Parent=sg
    local hdr=Instance.new("Frame"); hdr.Size=UDim2.new(1,0,0,34); hdr.BackgroundColor3=Color3.fromRGB(24,28,38); hdr.Active=true; hdr.Parent=f
    local title=Instance.new("TextLabel"); title.Size=UDim2.new(1,-120,1,0); title.Position=UDim2.fromOffset(8,0); title.BackgroundTransparency=1; title.TextColor3=Color3.new(1,1,1); title.Font=Enum.Font.GothamBold; title.TextSize=12; title.TextXAlignment=Enum.TextXAlignment.Left; title.Text="APL v9.4.5"; title.Parent=hdr
    local pauseBtn=Instance.new("TextButton"); pauseBtn.Size=UDim2.fromOffset(80,24); pauseBtn.Position=UDim2.new(1,-86,0,5); pauseBtn.BackgroundColor3=Color3.fromRGB(45,52,68); pauseBtn.TextColor3=Color3.new(1,1,1); pauseBtn.Font=Enum.Font.GothamBold; pauseBtn.TextSize=11; pauseBtn.Text="PAUSE"; pauseBtn.Parent=hdr
    pauseBtn.MouseButton1Click:Connect(function() S.Paused=not S.Paused; pauseBtn.Text=S.Paused and "RESUME" or "PAUSE" end)
    local lbl=Instance.new("TextLabel"); lbl.Size=UDim2.new(1,-16,1,-80); lbl.Position=UDim2.fromOffset(8,40); lbl.BackgroundTransparency=1; lbl.TextColor3=Color3.fromRGB(190,210,235); lbl.Font=Enum.Font.Code; lbl.TextSize=11; lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.TextYAlignment=Enum.TextYAlignment.Top; lbl.TextWrapped=true; lbl.Parent=f
    local bar=Instance.new("Frame"); bar.Size=UDim2.new(1,-16,0,30); bar.Position=UDim2.new(0,8,1,-36); bar.BackgroundTransparency=1; bar.Parent=f
    local function mk(t) local b=Instance.new("TextButton"); b.BackgroundColor3=Color3.fromRGB(32,38,52); b.TextColor3=Color3.new(1,1,1); b.Font=Enum.Font.GothamBold; b.TextSize=10; b.Text=t; b.Parent=bar; return b end
    local bossBtn,gateBtn,gearBtn,sumBtn,blankBtn,rstBtn=mk("BOSS"),mk("GATE:ON"),mk("GEAR"),mk("SUM:ON"),mk("3D:ON"),mk("RST")
    local btns={bossBtn,gateBtn,gearBtn,sumBtn,blankBtn,rstBtn}
    local bw=math.floor((C.UI.Width-16-(#btns-1)*4)/#btns)
    for i,b in ipairs(btns) do b.Size=UDim2.fromOffset(bw,28); b.Position=UDim2.fromOffset((i-1)*(bw+4),0) end

    local drag,off=false,Vector2.zero
    hdr.InputBegan:Connect(function(inp) if inp.UserInputType==Enum.UserInputType.MouseButton1 or inp.UserInputType==Enum.UserInputType.Touch then drag=true; off=Vector2.new(inp.Position.X-f.Position.X.Offset,inp.Position.Y-f.Position.Y.Offset) end end)
    UIS.InputChanged:Connect(function(inp) if drag and (inp.UserInputType==Enum.UserInputType.MouseMovement or inp.UserInputType==Enum.UserInputType.Touch) then f.Position=UDim2.fromOffset(inp.Position.X-off.X,inp.Position.Y-off.Y) end end)
    UIS.InputEnded:Connect(function(inp) if inp.UserInputType==Enum.UserInputType.MouseButton1 or inp.UserInputType==Enum.UserInputType.Touch then drag=false end end)

    bossBtn.MouseButton1Click:Connect(function()
        local list=C.Raid.BossList; local idx=1; for i,id in ipairs(list) do if id==C.Raid.BossId then idx=(i%#list)+1; break end end
        C.Raid.BossId,S.ActiveRaidBoss,S.RaidRetryAt,S.RaidProbeRetryAt,S.ClearLatch=list[idx],list[idx],0,0,false
        task.spawn(function() pcall(Hooks.StartRaid,C.Raid.BossId,S.CurrentRaidDiff) end)
    end)
    gateBtn.MouseButton1Click:Connect(function() C.Summon.WaitForGemTarget=not (C.Summon.WaitForGemTarget~=false); if C.Summon.WaitForGemTarget then S.SummonGateUnlocked=false end; gateBtn.Text=C.Summon.WaitForGemTarget and "GATE:ON" or "GATE:OFF" end)
    gearBtn.MouseButton1Click:Connect(function() S.LastGearStatus="Running..."; task.spawn(function() pcall(Hooks.EquipBestGearForActiveUnits); pcall(Hooks.UpgradeEquippedGearToPlus5) end) end)
    sumBtn.MouseButton1Click:Connect(function() C.Summon.AutoSummon=not C.Summon.AutoSummon; sumBtn.Text=C.Summon.AutoSummon and "SUM:ON" or "SUM:OFF" end)
    blankBtn.MouseButton1Click:Connect(function() local v=not C.Render.BlankVoid; C.Render.BlankVoid,C.Render.Disable3DRendering=v,v; bg.Visible=v; pcall(function() RunS:Set3dRenderingEnabled(not v) end); blankBtn.Text=v and "3D:ON" or "3D:OFF" end)
    rstBtn.MouseButton1Click:Connect(function() S.SummonGateUnlocked,S.RaidRetryAt,S.RaidProbeRetryAt,S.GemsSpent,S.GearEquips,S.GearUpgrades=false,0,0,0,0,0; S.LastGearStatus,S.LastSummonStatus="Reset","Reset" end)

    task.spawn(function()
        while S.Running and sg.Parent do
            local g=Hooks.GetGems(); local bLabel=C.Raid.BossLabels[C.Raid.BossId] or C.Raid.BossId
            title.Text=("APL v9.4.5 | %s | Gems:%s"):format(bLabel, tostring(g or "N/A"))
            lbl.Text=("Mode: %s | Boss: %s | Retry: %.0fs\nGems: %s | Spent: %d | Gate: %s (Unlocked:%s)\nGear: %s (eq:%d, up:%d)\nSummon: %s (%d/%d)"):format(
                S.CurrentMode,bLabel,math.max(0,S.RaidRetryAt-os.clock()),tostring(g or "N/A"),S.GemsSpent,
                tostring(C.Summon.WaitForGemTarget~=false),tostring(S.SummonGateUnlocked),S.LastGearStatus,S.GearEquips,S.GearUpgrades,S.LastSummonStatus,S.SummonSuccesses,S.SummonAttempts)
            task.wait(1)
        end
    end)
end

mountUI()
pcall(function() RunS:Set3dRenderingEnabled(not C.Render.Disable3DRendering); if setfpscap then setfpscap(C.Render.Disable3DRendering and 15 or 60) end end)

if C.Reconnect.AutoReconnect then
    GS.ErrorMessageChanged:Connect(function(msg)
        if msg=="" then return end
        if C.Reconnect.AutoExecute and C.Reconnect.ScriptUrl~="" and queue_on_teleport then
            queue_on_teleport(('loadstring(game:HttpGet("%s",true))()'):format(C.Reconnect.ScriptUrl))
        end
        task.wait(3); TPS:Teleport(game.PlaceId, LP)
    end)
end

task.spawn(function()
    while S.Running do
        local now=os.clock()
        if not S.Paused then
            if Hooks.IsRaidClearedVisible() then if not S.ClearLatch then S.ClearLatch=true; S.BossesDefeated+=1 end else S.ClearLatch=false end
            if Hooks.IsInRaid() then S.CurrentMode="Raid"; pcall(Hooks.EnsureAutoRaid)
            else S.CurrentMode="RaidIdle"; if now>=S.RaidRetryAt then pcall(Hooks.StartRaid,C.Raid.BossId,S.CurrentRaidDiff) end end
            if now-S.LastMaintAt>=(C.Summon.SummonInterval or 8) then S.LastMaintAt=now; if C.Summon.AutoSellPets then pcall(Hooks.SellWeakPets,C.Summon.SellMaxRarity) end; pcall(Hooks.SalvageGear,C.Gear.SalvageMaxRarity) end
            if now-S.LastGearMaintAt>=(C.Gear.GearMaintInterval or 15) then S.LastGearMaintAt=now; pcall(Hooks.EquipBestGearForActiveUnits); pcall(Hooks.UpgradeEquippedGearToPlus5) end
        end
        task.wait(2.5)
    end
end)

task.spawn(function()
    while S.Running do
        if not S.Paused and C.Summon.AutoSummon and not S.SummonBusy then
            local batch=C.Summon.ForceBatchOnUnlock or 50; local cost=(C.Summon.BatchGemCost and C.Summon.BatchGemCost[batch]) or 50000
            local g=Hooks.GetGems(); local minG=C.Summon.MinGemsToSummon or 1e6; local waitG=(C.Summon.WaitForGemTarget~=false)
            if type(g)=="number" and g>=minG then S.SummonGateUnlocked=true end
            local canAfford=(type(g)=="number" and g>=cost)
            if not waitG or (S.SummonGateUnlocked and canAfford) then C.Summon.BatchSize=batch; pcall(Hooks.SummonBatch)
            elseif S.SummonGateUnlocked and not canAfford then S.SummonGateUnlocked=false; S.LastSummonStatus=("Stopped: <x%d"):format(batch)
            else S.LastSummonStatus=("Wait %d (%s)"):format(minG,tostring(g or "N/A")) end
        end
        task.wait(C.Summon.AutoSummonTick or 1.5)
    end
end)

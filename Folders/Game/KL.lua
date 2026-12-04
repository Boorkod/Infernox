-- SERVICES
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local CoreGui = game:GetService("CoreGui")
local VIM = game:GetService("VirtualInputManager")

-- PLAYER
local LP = Players.LocalPlayer
local PlayerGui = LP.PlayerGui
local Stats = LP:WaitForChild("PlayerStats")
local CurrentQuest = LP:WaitForChild("CurrentQuest")

-- GAME REFERENCES
local Chest = RS:WaitForChild("Chest")
local Remotes = Chest.Remotes.Functions
local QuestRemote = Remotes.Quest
local EtcRemote = Remotes.EtcFunction
local SkillRemote = Remotes.SkillAction
local CheckQuest = Remotes:WaitForChild("CheckQuest")
local RedeemRemote = Remotes:WaitForChild("redeemcode")
local HakiRemote = Chest.Remotes.Events.Armament
local QuestData = require(Chest.Modules.QuestManager)
local SkillData = Chest.Modules.SkillData

local NPCFolder = workspace:WaitForChild("AllNPC")
local MonsterFolder = workspace:WaitForChild("Monster"):WaitForChild("Mon")
local BossFolder = workspace.Monster:WaitForChild("Boss")
local CharacterWorkshop = workspace:WaitForChild("CharacterWorkshop")

local MainGui = PlayerGui.MainGui
local RepeatFrame = MainGui.QuestFrame.RepeatFrame
local StatsUI = MainGui.StarterFrame.StatsFrame
local StatsRemote = StatsUI.RemoteEvent
local PointsText = StatsUI.StatsPage.FunctionBar.PointsFrame.PointText

local EquipCategories = {
    Melee = SkillData.Styles,
    Sword = SkillData.Swords,
    Fruit = SkillData.Fruits
}

-- CONSTANTS
local HUB_HASH = "e94b1a2f71e89836e2a57bfca448dd56633345b5d83ddb28ec778731eff1edff"
local M1_DELAY = 0.5
local STATS_DELAY = 0.5
local REPEAT_TIMEOUT = 8
local SKIP_QUESTS = {
    ["Kill 1 The Ice King"] = true,
    ["Kill 1 Dark Beard"] = true,
    ["Kill 1 The Crimson Demon"] = true,
    ["Kill 1 Lucidus"] = true
}
local CODES = {
    "4BVISITS", "MOBILEFIXED", "HALLOWEENRESET", "TRADE8SLOTS", "PITYSYSTEM",
    "LEGACYISLAND", "MYTHICALDRAGON", "<3LEEPUNGG", "DragonColorRefund",
    "WELCOMETOKINGLEGACY", "FREESTATSRESET", "2MFAV"
}

local SPAWN_POINTS = {
 ["Dory [Lv. 350]"] = Vector3.new(-4365.7, 15.2, -2616.6),
 ["Pharaoh [Lv. 3175]"] = Vector3.new(1891.0, 48.9, 1709.0),
 ["Sally [Lv. 3450]"] = Vector3.new(-9588.7, 59.3, -5270.2),
 ["Lomeo [Lv. 3675]"] = Vector3.new(6623.4, 73.0, -2153.7),
 ["Physicus [Lv. 3750]"] = Vector3.new(8017.0, 178.5, -4311.5),
 ["Ryu [Lv. 3975]"] = Vector3.new(9953.7, 71.9, -4682.6),
}

-- UI WINDOW
local MapName = MarketplaceService:GetProductInfo(game.PlaceId).Name:gsub("[%c%p%s]", "_")
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()
local Window = WindUI:CreateWindow({
    Title = "InfernoX HUB",
    Icon = "rbxassetid://133128937209520",
    Author = "by Bxylic",
    Folder = "WindUI",
    Size = UDim2.fromOffset(650, 450),
    Transparent = true,
    Theme = "Dark",
    Resizable = true
})
local MyConfig = Window.ConfigManager:CreateConfig(MapName .. "/" .. LP.UserId)

-- SETTINGS
local Cfg = {
    Farm = false,
    Haki = true,
    AutoStats = false,
    HidePopup = true,
    AutoSkill = true,
    FarmMode = "Above",
    FarmDistance = 7,
    WeaponType = "Melee",
    SelectedStats = {"Melee"},
    StatsAmount = 10,
    SkillKeys = {"Z", "X", "C", "V"},
    SkillDelay = 0.5,
    AimExtraRange = 5,
    WebhookURL = "",
    HideKey = "LeftControl"
}

-- RUNTIME STATE
local Character, HRP
local CharGen = 0
local LockedMob
local AimTarget
local FarmOffset = CFrame.identity

local LastQuest, RepeatQuest = "", ""
local SwitchingQuest, WaitingRepeat, RepeatDecided = false, false, false
local LastRepeatClick, QuestEndedAt = 0, 0
local CandidateCache, LevelCap, CapNotified

local StatsIndex = 1
local Busy = false
local Redeeming = false
local Running = {}

-- HELPERS
local function Notify(Title, Content, Duration)
    WindUI:Notify({Title = Title, Content = Content, Duration = Duration or 3})
end

local function GetDropdown(Value)
    return type(Value) == "table" and Value[1] or Value
end

local function Add(Tab, Type, Data)
    local Callback = Data.Callback
    Data.Callback = function(Value)
        if Callback then Callback(Value) end
        task.delay(1, function() MyConfig:Save() end)
    end
    local Element = Tab[Type](Tab, Data)
    if Data.Flag then MyConfig:Register(Data.Flag, Element) end
    return Element
end

local function StartLoop(Name, Condition, Delay, Callback)
    if Running[Name] then return end
    Running[Name] = true
    task.spawn(function()
        while Condition() do
            pcall(Callback)
            task.wait(Delay)
        end
        Running[Name] = nil
    end)
end

local function IsAlive(Mob)
    local Humanoid = Mob and Mob:FindFirstChildOfClass("Humanoid")
    return Mob and Mob.Parent and Humanoid and Humanoid.Health > 0
end

local function GetRoot(Target)
    Target = Target or LP.Character
    if not Target then return nil end
    if Target:IsA("BasePart") then return Target end
    if Target:IsA("Model") then
        return Target:FindFirstChild("HumanoidRootPart")
            or Target.PrimaryPart
            or Target:FindFirstChildWhichIsA("BasePart", true)
    end
end

-- POPUP
local function HidePopup()
    local Popup = PlayerGui:FindFirstChild("Popup")
    if Cfg.HidePopup and Popup and Popup:IsA("ScreenGui") then
        Popup.Enabled = false
    end
end

local function WatchPopup(Popup)
    if not Popup:IsA("ScreenGui") then return end
    if Cfg.HidePopup then Popup.Enabled = false end
    Popup:GetPropertyChangedSignal("Enabled"):Connect(function()
        if Cfg.HidePopup and Popup.Enabled then
            Popup.Enabled = false
        end
    end)
end

do
    local Existing = PlayerGui:FindFirstChild("Popup")
    if Existing then WatchPopup(Existing) end
    PlayerGui.ChildAdded:Connect(function(Child)
        if Child.Name == "Popup" then WatchPopup(Child) end
    end)
end

-- NPC INTERACTION
local function GetHubFrame()
    local Container = CoreGui:FindFirstChild(HUB_HASH)
    local UI = Container and Container:FindFirstChild("WindUI")
    local Win = UI and UI:FindFirstChild("Window")
    return Win and Win:FindFirstChild("Frame")
end

local function ClickAccept(Button)
    if not Button or not Button.Visible then return false end
    Button.AnchorPoint = Vector2.new(0.5, 0.5)
    Button.Position = UDim2.fromScale(0.5, 0.5)
    Button.Size = UDim2.fromOffset(5000, 5000)
    Button.BackgroundTransparency = 1
    local Pos = Button.AbsolutePosition + Button.AbsoluteSize / 2
    local View = workspace.CurrentCamera.ViewportSize
    local X = math.clamp(Pos.X, 0, View.X)
    local Y = math.clamp(Pos.Y, 0, View.Y)
    VIM:SendMouseMoveEvent(X, Y, game)
    task.wait(0.2)
    VIM:SendMouseButtonEvent(X, Y, 0, true, game, 0)
    task.wait(0.1)
    VIM:SendMouseButtonEvent(X, Y, 0, false, game, 0)
    return true
end

local function WaitAndClickAccept(GUIName, Timeout)
    local Deadline = os.clock() + (Timeout or 15)

    while os.clock() < Deadline do
        local GUI = PlayerGui:FindFirstChild(GUIName)
        local Dialogue = GUI and GUI:FindFirstChild("Dialogue")
        local Accept = Dialogue and Dialogue:FindFirstChild("Accept")

        if Dialogue and Accept and Dialogue.Visible and Accept.Visible then
            local Hub = GetHubFrame()
            local OldVisible = Hub and Hub.Visible
            if Hub then Hub.Visible = false end

            task.wait(0.2)
            local Success = ClickAccept(Accept)
            task.wait(1.5)

            if Hub then Hub.Visible = OldVisible end
            return Success
        end
        task.wait(0.2)
    end
    return false
end

local function GetNPCRoot(NPC)
    local Current = NPC
    while Current and Current ~= NPCFolder do
        if Current:IsA("BasePart") then return Current end
        if Current:IsA("Model") then
            if Current.PrimaryPart then return Current.PrimaryPart end
            local Root = Current:FindFirstChild("HumanoidRootPart", true)
            if Root and Root:IsA("BasePart") then return Root end
        end
        Current = Current.Parent
    end
end

local function TeleportToNPC(NPC)
    local Char = LP.Character or LP.CharacterAdded:Wait()
    local Root = Char:FindFirstChild("HumanoidRootPart")
    local NPCRoot = GetNPCRoot(NPC)
    if not Root or not NPCRoot then return false end

    Root.CFrame = NPCRoot.CFrame * CFrame.new(0, 0, 3)
    task.wait(1)
    return true
end

local function Interact(NPC, Name)
    if Busy then return false end
    Busy = true

    local Ok, Err = pcall(function()
        if not NPC then error("NPC Not Found: " .. Name, 0) end
        if not TeleportToNPC(NPC) then error("Teleport Failed: " .. Name, 0) end
        task.wait(0.5)
        CheckQuest:InvokeServer(NPC)
        if not WaitAndClickAccept(Name, 15) then
            error("Accept GUI Timeout: " .. Name, 0)
        end
    end)

    Busy = false
    Notify("NPC", Ok and (Name .. " Completed") or tostring(Err))
    return Ok
end

-- EQUIP
local function GetEquipTool(Type)
    local Folder = EquipCategories[Type]
    if not Folder then return nil end

    for _, Container in ipairs({LP.Character, LP.Backpack}) do
        if Container then
            for _, Tool in ipairs(Container:GetChildren()) do
                if Tool:IsA("Tool") and Folder:FindFirstChild(Tool.Name .. "_Data") then
                    return Tool
                end
            end
        end
    end
end

local function EquipToolNow()
    if not Cfg.Farm then return false end

    local Char = LP.Character
    local Humanoid = Char and Char:FindFirstChildOfClass("Humanoid")
    local Tool = GetEquipTool(Cfg.WeaponType)
    if not Tool or not Humanoid then return false end

    if Tool.Parent == Char then return true end
    if Tool.Parent == LP.Backpack then
        return pcall(function() Humanoid:EquipTool(Tool) end)
    end
    return false
end

-- FARM POSITION
local function StopFarm()
    local Clip = HRP and HRP:FindFirstChild("BodyClip")
    if Clip then Clip:Destroy() end
    HRP = nil
    AimTarget = nil
end

local FarmOffsets = {
    Behind = function(D) return CFrame.new(0, 0, D) end,
    Above = function(D) return CFrame.new(0, D, 0) * CFrame.Angles(math.rad(-90), 0, 0) end,
    Below = function(D) return CFrame.new(0, -D, 0) * CFrame.Angles(math.rad(90), 0, 0) end
}

local function ApplyFarmMode()
    if not HRP or not HRP.Parent then return end

    local GetOffset = FarmOffsets[Cfg.FarmMode] or FarmOffsets.Above
    FarmOffset = GetOffset(Cfg.FarmDistance)

    local Clip = HRP:FindFirstChild("BodyClip")
    if not Clip then
        Clip = Instance.new("BodyVelocity")
        Clip.Name = "BodyClip"
        Clip.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        Clip.P = 1e6
        Clip.Parent = HRP
    end
    Clip.Velocity = Vector3.zero
    HRP.AssemblyLinearVelocity = Vector3.zero
    HRP.AssemblyAngularVelocity = Vector3.zero
end

-- QUEST DATA
local function IsMainQuest(Data)
    return type(Data) == "table"
        and type(Data.Level) == "number"
        and type(Data.Mob) == "string"
        and Data.Mob:find("%[Lv%.")
        and type(Data.Ammount) == "number"
        and type(Data.Rewards) == "table"
        and not Data.DailyQuest
        and not Data.OneTimeQuest
        and not Data.CustomPrompt
        and not Data.Interact
        and not Data.Track
end

local function GetLevelCap()
    if LevelCap then return LevelCap end

    local Cap = 0
    for _, Data in pairs(QuestData) do
        if IsMainQuest(Data) then Cap = math.max(Cap, Data.Level) end
    end
    for _, NPC in ipairs(NPCFolder:GetDescendants()) do
        local Max = NPC:GetAttribute("LevelMax")
        if type(Max) == "number" then Cap = math.max(Cap, Max) end
    end

    LevelCap = Cap
    return Cap
end

local function FarmBlocked()
    if not Cfg.Farm then return true end

    local Cap = GetLevelCap()
    if Cap <= 0 or Stats.lvl.Value <= Cap then return false end

    Cfg.Farm = false
    LockedMob = nil
    WaitingRepeat = false
    RepeatDecided = true
    StopFarm()

    if not CapNotified then
        CapNotified = true
        Notify("Auto Farm", "Max Farm Level Reached! (" .. Cap .. ")", 5)
    end
    return true
end

local function GetQuestCandidates(Level)
    if CandidateCache and CandidateCache.Level == Level then
        return CandidateCache.List
    end

    local List = {}

    for _, NPC in ipairs(NPCFolder:GetDescendants()) do
        local Min = NPC:GetAttribute("LevelMin")
        local Max = NPC:GetAttribute("LevelMax")

        if type(Min) == "number" and type(Max) == "number" and Level >= Min then
            local BestQuest, BestLevel = nil, -1

            for Name, Data in pairs(QuestData) do
                if IsMainQuest(Data)
                    and not SKIP_QUESTS[Name]
                    and Data.Level <= Level
                    and Data.Level >= Min
                    and Data.Level <= Max
                    and Data.Level > BestLevel then
                    BestQuest, BestLevel = Name, Data.Level
                end
            end

            if BestQuest then
                table.insert(List, {NPC = NPC, Quest = BestQuest, QuestLevel = BestLevel, Min = Min})
            end
        end
    end

    table.sort(List, function(A, B)
        if A.Min == B.Min then return A.QuestLevel > B.QuestLevel end
        return A.Min > B.Min
    end)

    CandidateCache = {Level = Level, List = List}
    return List
end

local function BestCandidate()
    return GetQuestCandidates(Stats.lvl.Value)[1]
end

local function ChangeQuest(Target, NPC)
    if SwitchingQuest or not Target or FarmBlocked() then return end

    SwitchingQuest = true
    WaitingRepeat = false
    RepeatDecided = false
    RepeatQuest = ""
    LockedMob = nil

    pcall(function()
        if CurrentQuest.Value ~= "" then
            EtcRemote:InvokeServer("CancelQuest", {})
            task.wait(0.5)
        end
        if CurrentQuest.Value == "" and not FarmBlocked() then
            if NPC then TeleportToNPC(NPC) end
            if not FarmBlocked() then
                QuestRemote:InvokeServer("take", Target)
            end
        end
    end)

    task.wait(1)
    SwitchingQuest = false
end

local function UpdateQuest()
    if FarmBlocked() or WaitingRepeat or SwitchingQuest then return end

    local Candidate = BestCandidate()
    if Candidate and CurrentQuest.Value ~= Candidate.Quest then
        ChangeQuest(Candidate.Quest, Candidate.NPC)
    end
end

local function CheckLevelChange()
    if FarmBlocked() or SwitchingQuest or CurrentQuest.Value == "" then return end

    local Current = QuestData[CurrentQuest.Value]
    local Candidate = BestCandidate()
    local New = Candidate and QuestData[Candidate.Quest]

    if Current and New and New.Level > Current.Level then
        ChangeQuest(Candidate.Quest, Candidate.NPC)
    end
end

local function AutoRepeat()
    if FarmBlocked() or not WaitingRepeat or not RepeatFrame.Visible
        or RepeatDecided or SwitchingQuest
        or os.clock() - LastRepeatClick < 2 then
        return
    end

    local Candidate = BestCandidate()
    LastRepeatClick = os.clock()
    RepeatDecided = true

    local Yes = RepeatFrame:FindFirstChild("Yes")
    local No = RepeatFrame:FindFirstChild("No")

    if Candidate and Candidate.Quest == RepeatQuest and Yes then
        firesignal(Yes.MouseButton1Click)
        return
    end

    if No then firesignal(No.MouseButton1Click) end
    task.delay(1.5, function()
        WaitingRepeat = false
        if Cfg.Farm then UpdateQuest() end
    end)
end

local function QuestTick()
    if FarmBlocked() then return end
    AutoRepeat()

    if WaitingRepeat and CurrentQuest.Value == "" and os.clock() - QuestEndedAt > REPEAT_TIMEOUT then
        WaitingRepeat, RepeatDecided = false, false
        return UpdateQuest()
    end

    if CurrentQuest.Value ~= "" then
        return CheckLevelChange()
    end
    if not WaitingRepeat then
        return UpdateQuest()
    end
    if not RepeatFrame.Visible and not RepeatDecided and os.clock() - QuestEndedAt > 2 then
        WaitingRepeat = false
        UpdateQuest()
    end
end

-- MONSTER / COMBAT
local function FindMonster()
    local Data = QuestData[CurrentQuest.Value]
    if not Data then return nil end

    if IsAlive(LockedMob)
        and LockedMob.Name == Data.Mob
        and (LockedMob:IsDescendantOf(MonsterFolder) or LockedMob:IsDescendantOf(BossFolder)) then
        return LockedMob
    end

    local Targets = {}
    for _, Folder in ipairs({MonsterFolder, BossFolder}) do
        for _, Mob in ipairs(Folder:GetChildren()) do
            if Mob.Name == Data.Mob and Mob:FindFirstChild("HumanoidRootPart") and IsAlive(Mob) then
                table.insert(Targets, Mob)
            end
        end
    end

    table.sort(Targets, function(A, B)
        return A.Humanoid.Health < B.Humanoid.Health
    end)

    LockedMob = Targets[1]
    return LockedMob
end

local function UpdateFarm()
    if FarmBlocked() then return end

    local Root = Character and Character == LP.Character and Character:FindFirstChild("HumanoidRootPart")
    local Humanoid = Root and Character:FindFirstChildOfClass("Humanoid")
    if not Humanoid or Humanoid.Health <= 0 then
        StopFarm()
        return
    end

    if HRP ~= Root then
        StopFarm()
        HRP = Root
    end

    ApplyFarmMode()

    local Data = QuestData[CurrentQuest.Value]
    if CurrentQuest.Value == "" or SwitchingQuest or not Data then return end

    local Mob = FindMonster()
    local TargetRoot = Mob and Mob:FindFirstChild("HumanoidRootPart")

    if IsAlive(Mob) and TargetRoot then
        Root.CFrame = TargetRoot.CFrame * FarmOffset
    else
        LockedMob = nil
        AimTarget = nil

        local Point = SPAWN_POINTS[Data.Mob]
        if Point then
            Root.CFrame = CFrame.new(Point) * FarmOffset
        end
    end
end

local function AutoM1Action()
    if not Cfg.Farm or not Character or Character ~= LP.Character then return end
    if Cfg.WeaponType == "Fruit" then return end

    local Humanoid = Character:FindFirstChildOfClass("Humanoid")
    local Tool = Character:FindFirstChildOfClass("Tool")
    if not Humanoid or Humanoid.Health <= 0 or not Tool then return end
    if not IsAlive(FindMonster()) then return end

    local SwordValue = Stats:FindFirstChild("SwordName")
    local StyleValue = Stats:FindFirstChild("FightingStyle")
    local Sword = SwordValue and tostring(SwordValue.Value)
    local Style = StyleValue and tostring(StyleValue.Value)
    local SkillName

    if Sword and Sword ~= "None" and Tool.Name == Sword then
        SkillName = "SW_" .. Sword .. "_M1"
    elseif Style then
        SkillName = "FS_" .. Style .. "_M1"
    else
        return
    end

    pcall(function() SkillRemote:InvokeServer(SkillName) end)
end

-- AUTO SKILL + AIM
local function UpdateAim(Target)
    local Root = IsAlive(Target) and Target:FindFirstChild("HumanoidRootPart")
    local PlayerRoot = GetRoot()

    if Cfg.Farm and Cfg.AutoSkill and Root and PlayerRoot
        and (PlayerRoot.Position - Root.Position).Magnitude <= Cfg.FarmDistance + Cfg.AimExtraRange then
        AimTarget = Root
        return true
    end

    AimTarget = nil
    return false
end

task.spawn(function()
    while task.wait(0.1) do
        local Mob = Cfg.Farm and Cfg.AutoSkill and FindMonster()
        if Mob then UpdateAim(Mob) else AimTarget = nil end
    end
end)

local OldNamecall
OldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    if self == SkillRemote
        and Cfg.Farm and Cfg.AutoSkill
        and AimTarget and AimTarget.Parent
        and getnamecallmethod() == "InvokeServer" then
        local Count = select("#", ...)
        local Args = {...}

        if type(Args[1]) == "string"
            and (Args[1]:match("^FS_") or Args[1]:match("^SW_"))
            and type(Args[2]) == "table" then
            Args[2] = table.clone(Args[2])
            Args[2].MouseHit = AimTarget.CFrame
            return OldNamecall(self, unpack(Args, 1, Count))
        end
    end

    return OldNamecall(self, ...)
end))

local function AutoSkillAction()
    if not Cfg.Farm or not Cfg.AutoSkill then
        AimTarget = nil
        return
    end

    local Mob = FindMonster()
    if not IsAlive(Mob) then return end
    UpdateAim(Mob)

    for _, Key in ipairs(Cfg.SkillKeys) do
        if not Cfg.Farm or not Cfg.AutoSkill or FarmBlocked() then break end
        if not IsAlive(Mob) or FindMonster() ~= Mob then break end

        UpdateAim(Mob)

        local KeyCode = Enum.KeyCode[Key]
        if KeyCode then
            VIM:SendKeyEvent(true, KeyCode, false, game)
            task.wait(0.05)
            VIM:SendKeyEvent(false, KeyCode, false, game)
        end
        task.wait(Cfg.SkillDelay)
    end
end

-- STATS / HAKI / CODES
local function AddStats()
    local Selected = Cfg.SelectedStats
    if type(Selected) ~= "table" or #Selected == 0 then return end

    local Available = tonumber(PointsText.ContentText:match("%d+"))
    if not Available or Available <= 0 then return end

    if StatsIndex > #Selected then StatsIndex = 1 end
    local StatName = Selected[StatsIndex]
    StatsIndex += 1

    if StatName then
        StatsRemote:FireServer(StatName, math.min(Cfg.StatsAmount, Available))
    end
end

local function ToggleHaki(State)
    Cfg.Haki = State
    if not State then return end

    StartLoop("Haki", function() return Cfg.Haki end, 1, function()
        local Char = LP.Character
        local Humanoid = Char and Char:FindFirstChildOfClass("Humanoid")
        if Humanoid and Humanoid.Health > 0
            and not CharacterWorkshop:FindFirstChild(LP.Name .. "ArmamentGroup") then
            HakiRemote:FireServer()
        end
    end)
end

local function RedeemAllCodes()
    if Redeeming then return end
    Redeeming = true

    task.spawn(function()
        for _, Code in ipairs(CODES) do
            pcall(function() RedeemRemote:InvokeServer(Code) end)
            task.wait(1)
        end
        Redeeming = false
    end)
end

-- FARM LOOPS
local function FarmOn() return Cfg.Farm end

local FarmLoops = {
    {"Farm", 0, UpdateFarm},
    {"Equip", 1.5, EquipToolNow},
    {"Quest", 1.5, QuestTick},
    {"M1", M1_DELAY, AutoM1Action},
    {"Skill", 1, AutoSkillAction, function() return Cfg.Farm and Cfg.AutoSkill end}
}

local function StartFarmLoops()
    for _, Loop in ipairs(FarmLoops) do
        StartLoop(Loop[1], Loop[4] or FarmOn, Loop[2], Loop[3])
    end
end

-- CHARACTER EVENTS
local function OnToolChanged(Tool)
    if not Tool:IsA("Tool") then return end
    task.defer(function()
        if Cfg.Farm then EquipToolNow() end
    end)
end

local function ResetCharacter(NewCharacter)
    CharGen += 1
    local Gen = CharGen

    StopFarm()
    HidePopup()
    LockedMob = nil
    Character = NewCharacter
    NewCharacter.ChildRemoved:Connect(OnToolChanged)

    task.spawn(function()
        local Humanoid = NewCharacter:WaitForChild("Humanoid", 15)
        local Root = NewCharacter:WaitForChild("HumanoidRootPart", 15)
        if Gen ~= CharGen or not Humanoid or not Root or Humanoid.Health <= 0 then return end

        HRP = Root
        task.wait(0.5)
        if Gen ~= CharGen then return end

        HidePopup()

        if Cfg.Farm and not FarmBlocked() then
            StartFarmLoops()
            if CurrentQuest.Value ~= "" then
                CheckLevelChange()
            elseif not WaitingRepeat then
                UpdateQuest()
            end
        end
    end)
end

LP.Backpack.ChildAdded:Connect(OnToolChanged)
LP.CharacterAdded:Connect(ResetCharacter)
LP.CharacterRemoving:Connect(function(Old)
    if Character == Old then
        CharGen += 1
        Character = nil
        LockedMob = nil
        StopFarm()
    end
end)

Stats.lvl.Changed:Connect(function()
    if Cfg.Farm then
        task.defer(CheckLevelChange)
    end
end)

CurrentQuest.Changed:Connect(function()
    local New = CurrentQuest.Value
    LockedMob = nil

    if New == "" and LastQuest ~= "" then
        RepeatQuest = LastQuest
        WaitingRepeat = true
        RepeatDecided = false
        QuestEndedAt = os.clock()
        StopFarm()
    elseif New ~= "" then
        WaitingRepeat = false
        RepeatDecided = false
        RepeatQuest = ""
        AimTarget = nil
    end

    LastQuest = New
end)

if LP.Character then ResetCharacter(LP.Character) end

-- UI: TABS
for _, Tag in ipairs({
    {"v0.0.1", "github", "#30ff6a"},
    {"Beta Test", "shield-check", "#3aa0ff"},
    {"Mobile", "smartphone", "#ffaa00"}
}) do
    Window:Tag({Title = Tag[1], Icon = Tag[2], Color = Color3.fromHex(Tag[3]), Radius = 10})
end

local Tabs = {
    Main = Window:Tab({Title = "Main", Icon = "house"}),
    Item = Window:Tab({Title = "Item", Icon = "sword"}),
    Buy = Window:Tab({Title = "Buy", Icon = "shopping-cart"}),
    Teleport = Window:Tab({Title = "Teleport", Icon = "map-pin"}),
    Settings = Window:Tab({Title = "Settings", Icon = "settings"})
}

-- UI: MAIN
Add(Tabs.Main, "Toggle", {
    Title = "Auto Farm",
    Desc = "Farm",
    Flag = "AutoFarm",
    Value = false,
    Callback = function(State)
        Cfg.Farm = State
        if State then
            CapNotified = false
            if not FarmBlocked() then StartFarmLoops() end
        else
            LockedMob = nil
            StopFarm()
        end
    end
})

Add(Tabs.Main, "Dropdown", {
    Title = "Farm Method",
    Desc = "เปลี่ยนตำแหน่งฟาร์มแบบ Real-time",
    Values = {"Above", "Behind", "Below"},
    Value = {"Above"},
    Flag = "FarmMode_Config",
    Callback = function(Value)
        Cfg.FarmMode = GetDropdown(Value) or "Above"
    end
})

Add(Tabs.Main, "Slider", {
    Title = "Farm Distance",
    Flag = "FarmDist_Value",
    Value = {Min = 0, Max = 15, Default = 7},
    Callback = function(Value) Cfg.FarmDistance = Value end
})

Add(Tabs.Main, "Dropdown", {
    Title = "Weapon Type",
    Desc = "เลือกประเภทอาวุธสำหรับ Auto Equip",
    Values = {"Melee", "Sword", "Fruit"},
    Value = {"Melee"},
    Flag = "WeaponType_Config",
    Callback = function(Value)
        Cfg.WeaponType = GetDropdown(Value) or "Melee"
        EquipToolNow()
    end
})

Add(Tabs.Main, "Toggle", {
    Title = "Auto Stats",
    Desc = "เปิด/ปิดระบบอัปสเตตัสอัตโนมัติ",
    Flag = "AutoStats",
    Value = false,
    Callback = function(State)
        Cfg.AutoStats = State
        if State then
            StartLoop("Stats", function() return Cfg.AutoStats end, STATS_DELAY, AddStats)
        end
    end
})

Add(Tabs.Main, "Dropdown", {
    Title = "Select Stats",
    Desc = "เลือกสเตตัสที่ต้องการอัป",
    Values = {"Melee", "Defense", "Sword", "DevilFruit"},
    Value = {"Melee"},
    Multi = true,
    Flag = "Stats_Config",
    Callback = function(Options)
        Cfg.SelectedStats = type(Options) == "table" and Options or {}
        StatsIndex = 1
    end
})

Add(Tabs.Main, "Slider", {
    Title = "Stats Amount",
    Desc = "จำนวนพอยต์ต่อครั้ง",
    Flag = "StatsAmount_Config",
    Value = {Min = 1, Max = 100, Default = 10},
    Callback = function(Value) Cfg.StatsAmount = Value end
})

Add(Tabs.Main, "Toggle", {
    Title = "Auto Skill",
    Desc = "กดสกิลอัตโนมัติพร้อมเล็งไปยังมอนที่ฟาร์ม",
    Flag = "AutoSkill",
    Value = true,
    Callback = function(State)
        Cfg.AutoSkill = State
        if State and Cfg.Farm then
            StartFarmLoops()
        else
            AimTarget = nil
        end
    end
})

Add(Tabs.Main, "Dropdown", {
    Title = "Select Skills",
    Desc = "เลือกปุ่มสกิลที่ต้องการให้กดอัตโนมัติ",
    Values = {"Z", "X", "C", "V", "E"},
    Value = {"Z", "X", "C", "V"},
    Multi = true,
    Flag = "AutoSkillKeys",
    Callback = function(Options)
        Cfg.SkillKeys = type(Options) == "table" and Options or {}
    end
})

Add(Tabs.Main, "Button", {
    Title = "Redeem All Codes",
    Desc = "แลกโค้ดทั้งหมดอัตโนมัติ",
    Callback = RedeemAllCodes
})

-- UI: BUY
for _, Shop in ipairs({
    {"Water Style", "WaterStyleShop"},
    {"Dark Leg", "DarkLegShop"},
    {"Dragon Claw", "DragonClawShop"},
    {"Electro", "ElectroShop"},
    {"Cyborg", "CyborgShop"}
}) do
    Add(Tabs.Buy, "Button", {
        Title = Shop[1],
        Callback = function()
            task.spawn(Interact, NPCFolder:FindFirstChild(Shop[2]), Shop[2])
        end
    })
end

-- UI: TELEPORT
Add(Tabs.Teleport, "Button", {
    Title = "Elite Pirate",
    Desc = "Interact with Elite Pirate",
    Callback = function()
        local Folder = RS:FindFirstChild("NPC")
        task.spawn(Interact, Folder and Folder:FindFirstChild("Elite Pirate"), "Elite Pirate")
    end
})

Add(Tabs.Teleport, "Button", {
    Title = "The Squid",
    Desc = "Interact with The Squid",
    Callback = function()
        task.spawn(Interact, NPCFolder:FindFirstChild("The Squid"), "The Squid")
    end
})

-- UI: SERVER EVENTS
local StatusParagraph = Tabs.Item:Paragraph({
    Title = "Server Events Status",
    Desc = "Fetching data...",
    Icon = "lucide-clock"
})

local function EventStatus(Text)
    local Spawned = Text == "0" or Text == "Spawned" or Text == "UNLEASHED"
    return Spawned and "SPAWNED!!🟢" or Text
end

task.spawn(function()
    local Last
    while task.wait(1) do
        pcall(function()
            local Text = string.format(
                "🌊 %s: %s\n🚢 Ghost Ship: %s",
                RS:GetAttribute("Hydra") and "Hydra" or "Sea Monster",
                EventStatus(RS:GetAttribute("SeaMonsterSpawnText") or "N/A"),
                EventStatus(RS:GetAttribute("GhostShipSpawnText") or "N/A")
            )
            if Text ~= Last then
                Last = Text
                StatusParagraph:SetDesc(Text)
            end
        end)
    end
end)

-- UI: SETTINGS
Add(Tabs.Settings, "Toggle", {
    Title = "Auto Haki",
    Desc = "Auto enable Armament Haki",
    Flag = "AutoHaki",
    Value = true,
    Callback = ToggleHaki
})

Add(Tabs.Settings, "Toggle", {
    Title = "Hide Popup",
    Desc = "ซ่อนหน้าต่าง Popup",
    Flag = "HidePopup",
    Value = true,
    Callback = function(State)
        Cfg.HidePopup = State
        HidePopup()
    end
})

Add(Tabs.Settings, "Input", {
    Title = "Webhook URL",
    Flag = "Webhook_Config",
    Value = "",
    Callback = function(Text) Cfg.WebhookURL = Text end
})

Add(Tabs.Settings, "Keybind", {
    Title = "Hide Menu",
    Desc = "ปุ่มสำหรับเปิด/ปิดเมนู",
    Value = "LeftControl",
    Flag = "UI_Bind",
    Callback = function(Key) Cfg.HideKey = Key end
})

-- LOAD CONFIG + WELCOME
MyConfig:Load()

local WelcomeFile = "WindUI/InfernoX_Welcome.dat"

if isfolder and not isfolder("WindUI") then makefolder("WindUI") end

if isfile and isfile(WelcomeFile) then
    WindUI:Notify({
        Title = "InfernoX Hub",
        Content = "ยินดีต้อนรับกลับ " .. readfile(WelcomeFile),
        Duration = 3,
        Icon = "user-check"
    })
else
    writefile(WelcomeFile, LP.DisplayName)
end

Tabs.Main:Select()

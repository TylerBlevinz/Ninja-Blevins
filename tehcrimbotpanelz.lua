local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui") or nil
local Camera = workspace.CurrentCamera

local Theme = {
    Bg = Color3.fromRGB(30, 8, 18),
    Panel = Color3.fromRGB(58, 18, 36),
    PanelSoft = Color3.fromRGB(78, 24, 46),
    Accent = Color3.fromRGB(255, 110, 180),
    AccentSoft = Color3.fromRGB(255, 176, 220),
    Text = Color3.fromRGB(255, 245, 250),
    SubText = Color3.fromRGB(242, 206, 226),
    ToggleOn = Color3.fromRGB(255, 130, 190),
    ToggleOff = Color3.fromRGB(82, 34, 56),
    HighlightFill = Color3.fromRGB(255, 180, 230),
    HighlightOutline = Color3.fromRGB(255, 110, 190),
    WhitelistFill = Color3.fromRGB(255, 210, 90),
    WhitelistOutline = Color3.fromRGB(220, 170, 40),
}

local BodyParts = {
    "Head",
    "Torso",
    "Left Arm",
    "Right Arm",
    "Left Leg",
    "Right Leg",
    "HumanoidRootPart",
}

local selectedBodyPartIndex = 1
local selectedBodyPart = BodyParts[selectedBodyPartIndex]
local autoAimEnabled = false
local aimHolding = false
local highlightEnabled = false
local dealerEspEnabled = false
local safeAutofarmEnabled = false
local tweenSpeed = 1.0
local tweenSpeedMin = 0.4
local tweenSpeedMax = 2.5
local safeAutofarmLoop = nil
local backpackEnabled = false
local fullbrightEnabled = false
local targetPlayer = nil
local lastKiller = nil
local originalLighting = {}
local highlightCache = {}
local whitelistHighlightCache = {}
local dealerHighlightCache = {}
local gangHighlightCache = {}
local whitelistedUserIds = {}
local crowbarWarningShown = false
local killerHighlightCache = {}
local gangEnabled = false
local gangClusterStartTimes = {}
local gangDetectedPlayers = {}
local GANG_CLUSTER_RADIUS = 18
local GANG_CLUSTER_DURATION = 60
local gangPalette = {
    Color3.fromRGB(255, 110, 180),
    Color3.fromRGB(140, 255, 190),
    Color3.fromRGB(255, 210, 120),
    Color3.fromRGB(140, 200, 255),
    Color3.fromRGB(255, 150, 210),
}
local backpackBillboards = {}

local function create(className, properties)
    local instance = Instance.new(className)
    for property, value in pairs(properties) do
        if property == "Parent" then
            instance.Parent = value
        else
            instance[property] = value
        end
    end
    return instance
end

local function getMousePosition()
    local mouseLocation = UserInputService:GetMouseLocation()
    local inset = select(1, GuiService:GetGuiInset())
    return Vector2.new(mouseLocation.X, mouseLocation.Y) - inset
end

local function isPlayerWhitelisted(player)
    return player and player.UserId and whitelistedUserIds[player.UserId]
end

local function getCharacterRoot(character)
    return character and (character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso") or character.PrimaryPart)
end

local function findPlayerCharacter(player)
    if not player then
        return nil
    end

    if player.Character and player.Character.Parent then
        return player.Character
    end

    local charactersFolder = workspace:FindFirstChild("Characters")
    if charactersFolder then
        local candidate = charactersFolder:FindFirstChild(player.Name)
        if candidate and candidate.Parent then
            return candidate
        end
    end

    local candidate = workspace:FindFirstChild(player.Name)
    if candidate and candidate:IsA("Model") and candidate.Parent then
        return candidate
    end

    for _, model in ipairs(workspace:GetChildren()) do
        if model ~= charactersFolder and model:IsA("Model") and model.Name == player.Name and model.Parent then
            return model
        end
    end

    return nil
end

local function getPlayerHumanoid(player)
    local character = findPlayerCharacter(player)
    return character and character:FindFirstChildOfClass("Humanoid")
end

local function getPlayerUnderCursor(ignoreWhitelist)
    if not Camera then
        return nil
    end

    local mousePos = getMousePosition()

    local closestPlayer = nil
    local closestDistance = math.huge

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            if not ignoreWhitelist and isPlayerWhitelisted(player) then
                continue
            end

            local character = findPlayerCharacter(player)
            if not character or not character.Parent then
                continue
            end

            local root = getCharacterRoot(character)
            if root then
                local screenPos, visible = Camera:WorldToViewportPoint(root.Position)
                if visible then
                    local distance = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                    if distance < closestDistance then
                        closestDistance = distance
                        closestPlayer = player
                    end
                end
            end
        end
    end

    if closestDistance <= 150 then
        return closestPlayer
    end

    return nil
end

-- EASY_VC_INSPECTOR START
local easyVcEnabled = false
local easyVcBillboards = {}
local easyVcLoop = nil

local function createVcBillboard(player, emoji)
    if not player then return end
    local character = findPlayerCharacter(player)
    if not character or not character.Parent then return end
    local head = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
    if not head then return end

    local entry = easyVcBillboards[player]
    if entry then
        if entry.Label and entry.Label.Parent then
            entry.Label.Text = emoji
            return
        end

        if entry.Gui then
            pcall(function()
                if entry.Gui.Parent then
                    entry.Gui:Destroy()
                end
            end)
        end
        easyVcBillboards[player] = nil
    end

    local bg = create("BillboardGui", {
        Name = "EasyVCInspector_Billboard", -- EASY_VC_INSPECTOR MARKER
        Parent = head,
        Adornee = head,
        Size = UDim2.new(0, 48, 0, 28), -- fixed pixel size (does not scale)
        StudsOffset = Vector3.new(0, (head.Size and head.Size.Y or 2) + 0.5, 0),
        AlwaysOnTop = true,
        MaxDistance = 80,
    })

    local lbl = create("TextLabel", {
        Parent = bg,
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = emoji,
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 20,
        TextScaled = false,
        ZIndex = 10,
    })

    easyVcBillboards[player] = {Gui = bg, Label = lbl}
end

local function removeVcBillboard(player)
    local entry = easyVcBillboards[player]
    if entry and entry.Gui then
        pcall(function() entry.Gui:Destroy() end)
    end
    easyVcBillboards[player] = nil
end

local function updateAllVcBillboards()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local character = findPlayerCharacter(plr)
            if character and character.Parent then
                local hasVoice = false
                pcall(function()
                    hasVoice = plr:FindFirstChildWhichIsA("AudioDeviceInput") ~= nil
                end)
                if not hasVoice then
                    pcall(function()
                        hasVoice = game:GetService("VoiceChatService"):IsVoiceEnabledForUserIdAsync(plr.UserId)
                    end)
                end
                if not hasVoice then
                    pcall(function()
                        hasVoice = character:FindFirstChildWhichIsA("AudioDeviceInput") ~= nil
                    end)
                end
                local emoji = hasVoice and "🔊" or "🔇"
                createVcBillboard(plr, emoji)
            end
        end
    end
end

local function setEasyVcEnabled(enabled)
    easyVcEnabled = enabled
    if not enabled then
        for plr, _ in pairs(easyVcBillboards) do
            removeVcBillboard(plr)
        end
        easyVcBillboards = {}
        if easyVcLoop then
            task.cancel(easyVcLoop)
            easyVcLoop = nil
        end
        return
    end

    -- create initial billboards and start periodic updater
    updateAllVcBillboards()
    easyVcLoop = task.spawn(function()
        while easyVcEnabled do
            pcall(updateAllVcBillboards)
            task.wait(1)
        end
        easyVcLoop = nil
    end)
end

-- cleanup on player leave
Players.PlayerRemoving:Connect(function(plr)
    removeVcBillboard(plr)
end)

Players.PlayerAdded:Connect(function(plr)
    plr.CharacterAdded:Connect(function()
        if easyVcEnabled then
            task.wait(0.15)
            pcall(updateAllVcBillboards)
        end
    end)
end)
-- EASY_VC_INSPECTOR END

local function makeDraggable(frame, handle)
    local dragging = false
    local dragStart = Vector2.zero
    local startPos = frame.Position

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = getMousePosition()
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local currentPos = getMousePosition()
            local delta = currentPos - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end

local function updateTargetLabel(label)
    if label and label.Parent then
        local targetChar = findPlayerCharacter(targetPlayer)
        if targetPlayer and targetChar and targetChar.Parent then
            label.Text = "Target: " .. targetPlayer.Name
        else
            targetPlayer = nil
            label.Text = "Target: None"
        end
    end
end

local function updateBodyPartLabel(label)
    if label and label.Parent then
        label.Text = "Body Part: " .. selectedBodyPart
    end
end

local function getNearestPlayerToLocal()
    local localChar = findPlayerCharacter(LocalPlayer)
    if not LocalPlayer or not localChar or not localChar.Parent then
        return nil
    end

    local rootPart = getCharacterRoot(localChar)
    if not rootPart then
        return nil
    end

    local nearest = nil
    local nearestDistance = math.huge

    local players = Players:GetPlayers()
    if not players then
        return nil
    end

    for _, player in ipairs(players) do
        if player and player ~= LocalPlayer then
            local playerChar = findPlayerCharacter(player)
            if playerChar and playerChar.Parent then
                local playerRoot = getCharacterRoot(playerChar)
                if playerRoot and playerRoot.Position then
                    local distance = (playerRoot.Position - rootPart.Position).Magnitude
                    if distance < nearestDistance then
                        nearestDistance = distance
                        nearest = player
                    end
                end
            end
        end
    end

    return nearest
end

local function setFullbright(enabled)
    fullbrightEnabled = enabled

    if enabled then
        originalLighting = {
            Brightness = Lighting.Brightness,
            Ambient = Lighting.Ambient,
            ColorShift_Bottom = Lighting.ColorShift_Bottom,
            ColorShift_Top = Lighting.ColorShift_Top,
            OutdoorAmbient = Lighting.OutdoorAmbient,
            ExposureCompensation = Lighting.ExposureCompensation,
            FogColor = Lighting.FogColor,
            FogEnd = Lighting.FogEnd,
            FogStart = Lighting.FogStart,
        }

        Lighting.Brightness = 2.2
        Lighting.Ambient = Color3.fromRGB(255, 255, 255)
        Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
        Lighting.ColorShift_Top = Color3.fromRGB(0, 0, 0)
        Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
        Lighting.ExposureCompensation = 0.35
        Lighting.FogColor = Color3.fromRGB(255, 255, 255)
        Lighting.FogEnd = 10000
        Lighting.FogStart = 0
    else
        Lighting.Brightness = originalLighting.Brightness or Lighting.Brightness
        Lighting.Ambient = originalLighting.Ambient or Lighting.Ambient
        Lighting.ColorShift_Bottom = originalLighting.ColorShift_Bottom or Lighting.ColorShift_Bottom
        Lighting.ColorShift_Top = originalLighting.ColorShift_Top or Lighting.ColorShift_Top
        Lighting.OutdoorAmbient = originalLighting.OutdoorAmbient or Lighting.OutdoorAmbient
        Lighting.ExposureCompensation = originalLighting.ExposureCompensation or Lighting.ExposureCompensation
        Lighting.FogColor = originalLighting.FogColor or Lighting.FogColor
        Lighting.FogEnd = originalLighting.FogEnd or Lighting.FogEnd
        Lighting.FogStart = originalLighting.FogStart or Lighting.FogStart
    end
end

local function getTargetPart()
    if not targetPlayer then
        return nil
    end

    local targetChar = findPlayerCharacter(targetPlayer)
    if not targetChar or not targetChar.Parent then
        return nil
    end

    return targetChar:FindFirstChild(selectedBodyPart)
end

local function getPlayerTextColor(player)
    if not player then
        return Theme.Text
    end

    if player.Team and player.TeamColor then
        return player.TeamColor.Color
    end

    return Theme.Text
end

local function formatBackpackToolName(toolName)
    if typeof(toolName) ~= "string" then
        toolName = tostring(toolName or "")
    end

    local lowerName = toolName:lower()
    local isSellable = lowerName:find("val_") ~= nil
    local displayName = toolName:gsub("[Vv][Aa][Ll]_", "")
    return displayName, isSellable
end

local function makeBackpackTextLine(name, isSellable, isEquipped)
    local label = name
    if isSellable then
        label = label .. " (Sellable)"
    end
    if isEquipped then
        label = label .. " (Equipped)"
    end

    if isSellable then
        return string.format('<font color="#FFD95B">%s</font>', label)
    end

    return label
end

local function getSafeFolder()
    local map = workspace:FindFirstChild("Map")
    if not map then
        return nil
    end
    return map:FindFirstChild("BredMakurz")
end

local function getSafeCenter(safe)
    local primary = safe and safe:FindFirstChild("PrimaryPart") or safe and safe.PrimaryPart
    if not primary then
        return nil
    end

    local size = primary.Size
    return primary.Position + Vector3.new(0, size.Y / 2 + 2, 0)
end

local function isSafeOccupied(safe)
    local primary = safe and (safe:FindFirstChild("PrimaryPart") or safe.PrimaryPart)
    if not primary then
        return false
    end

    local safePos = primary.Position
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local playerChar = findPlayerCharacter(player)
            if playerChar and playerChar.Parent then
                local root = getCharacterRoot(playerChar)
                if root and (root.Position - safePos).Magnitude <= 5 then
                    return true
                end
            end
        end
    end
    return false
end

local function moveToPosition(position, speed)
    local character = findPlayerCharacter(LocalPlayer)
    if not character or not character.Parent then
        return
    end

    local root = getCharacterRoot(character)
    if not root then
        warn("No root part found")
        return
    end

    local target = Vector3.new(position.X, position.Y, position.Z)

    local distance = (target - root.Position).Magnitude
    local studsPerSecond = math.max(1, speed or (tweenSpeed * 20))
    local duration = distance / studsPerSecond

    local tween = TweenService:Create(
        root,
        TweenInfo.new(duration, Enum.EasingStyle.Linear),
        {
            CFrame = CFrame.new(target)
        }
    )

    tween:Play()
    tween.Completed:Wait()
end

local function pressKey(keyCode, count)
    local function sendPress()
        VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
        task.wait(0.05)
        VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
    end

    for _ = 1, math.max(1, count or 1) do
        sendPress()
        task.wait(0.08)
    end
end

local function getCrowbar()
    local character = findPlayerCharacter(LocalPlayer)
    if not character or not character.Parent then
        return nil
    end

    local tool = character:FindFirstChildWhichIsA("Tool")
    if tool and tool.Name:lower():find("crowbar") then
        return tool
    end

    local backpack = LocalPlayer.Backpack
    if backpack then
        for _, item in ipairs(backpack:GetChildren()) do
            if item:IsA("Tool") and item.Name:lower():find("crowbar") then
                return item
            end
        end
    end

    return nil
end

local function equipCrowbar()
    local crowbar = getCrowbar()
    if not crowbar then
        return false
    end

    local localChar = findPlayerCharacter(LocalPlayer)
    if crowbar.Parent ~= localChar then
        if crowbar.Parent == LocalPlayer.Backpack then
            local humanoid = localChar and localChar:FindFirstChildOfClass("Humanoid")
            if humanoid then
                humanoid:EquipTool(crowbar)
            end
        end
    end
    return true
end

local function breakSafe(safe)
    if not safe or not safe.Parent then
        return
    end

    local localChar = findPlayerCharacter(LocalPlayer)
    local root = getCharacterRoot(localChar)
    if not root then
        return
    end

    local safePrimary = safe:FindFirstChild("PrimaryPart") or safe.PrimaryPart
    if not safePrimary then
        return
    end

    local originalLevel = Vector3.new(root.Position.X, root.Position.Y - 8, root.Position.Z)
    local safeCenter = getSafeCenter(safe) or safePrimary.Position

    local moveSpeed = tweenSpeed * 20
    local xAlignedPoint = Vector3.new(safeCenter.X, originalLevel.Y, root.Position.Z)
    local zAlignedPoint = Vector3.new(safeCenter.X, originalLevel.Y, safeCenter.Z)

    moveToPosition(originalLevel, moveSpeed)
    moveToPosition(xAlignedPoint, moveSpeed)
    moveToPosition(zAlignedPoint, moveSpeed)
    moveToPosition(safeCenter, moveSpeed)

    if equipCrowbar() then
        pressKey(Enum.KeyCode.F, 2)
        task.wait(20)
    end

    moveToPosition(originalLevel, moveSpeed)
end

local function startSafeAutofarm()
    if safeAutofarmLoop then
        return
    end

    safeAutofarmLoop = task.spawn(function()
        while safeAutofarmEnabled do
            local safeFolder = getSafeFolder()
            if safeFolder then
                local safes = {}
                for _, obj in ipairs(safeFolder:GetDescendants()) do
                    if obj:IsA("Model") and obj.Name:lower():find("safe") then
                        table.insert(safes, obj)
                    end
                end

                for _, safe in ipairs(safes) do
                    if not safeAutofarmEnabled then
                        break
                    end
                    if isSafeOccupied(safe) then
                        continue
                    end
                    if not getCrowbar() then
                        if not crowbarWarningShown then
                            crowbarWarningShown = true
                            showCrowbarWarning()
                        end
                        task.wait(0.25)
                        continue
                    end

                    crowbarWarningShown = false
                    breakSafe(safe)
                end
            end
            task.wait(0.5)
        end
        safeAutofarmLoop = nil
    end)
end

local function stopSafeAutofarm()
    safeAutofarmEnabled = false
    if safeAutofarmLoop then
        task.cancel(safeAutofarmLoop)
        safeAutofarmLoop = nil
    end
end

local function getLookAtPlayer()
    if not Camera then return nil end

    local hoveredPlayer = getPlayerUnderCursor()
    if hoveredPlayer then
        return hoveredPlayer
    end

    local cameraPos = Camera.CFrame.Position
    local cameraLook = Camera.CFrame.LookVector

    local bestPlayer = nil
    local bestDot = 0.75 -- more permissive for live switching while holding the trigger

    local localChar = findPlayerCharacter(LocalPlayer)
    local localFilter = localChar and {localChar} or {}

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and not isPlayerWhitelisted(player) then
            local playerChar = findPlayerCharacter(player)
            if playerChar and playerChar.Parent then
                local root = getCharacterRoot(playerChar)
                if root then
                    local direction = (root.Position - cameraPos).Unit
                    local dot = cameraLook:Dot(direction)

                    if dot > bestDot then
                        -- extra check: ignore players behind walls
                        local rayParams = RaycastParams.new()
                        rayParams.FilterDescendantsInstances = localFilter
                        rayParams.FilterType = Enum.RaycastFilterType.Blacklist

                        local result = workspace:Raycast(cameraPos, direction * 500, rayParams)
                        if result and result.Instance and result.Instance:IsDescendantOf(playerChar) then
                            bestPlayer = player
                            bestDot = dot
                        end
                    end
                end
            end
        end
    end

    return bestPlayer
end

local function selectTarget(label)
    local player = getPlayerUnderCursor()
    if player then
        targetPlayer = player
        updateTargetLabel(label)
        return
    end

    local nearest
    local nearestDistance = math.huge
    local localChar = findPlayerCharacter(LocalPlayer)
    local rootPart = getCharacterRoot(localChar)
    if rootPart then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and not isPlayerWhitelisted(player) then
                local playerChar = findPlayerCharacter(player)
                if playerChar and playerChar.Parent then
                    local playerRoot = getCharacterRoot(playerChar)
                    if playerRoot then
                        local distance = (playerRoot.Position - rootPart.Position).Magnitude
                        if distance < nearestDistance then
                            nearestDistance = distance
                            nearest = player
                        end
                    end
                end
            end
        end
    end

    targetPlayer = nearest
    updateTargetLabel(label)
end

local function updateAutoAimTarget()
    if not autoAimEnabled or not aimHolding then
        return
    end

    if targetPlayer and isPlayerWhitelisted(targetPlayer) then
        targetPlayer = nil
        if ui and ui.TargetLabel then
            updateTargetLabel(ui.TargetLabel)
        end
    end

    local player = getPlayerUnderCursor()

    if player and player ~= targetPlayer then
        targetPlayer = player

        if ui and ui.TargetLabel then
            updateTargetLabel(ui.TargetLabel)
        end
    end
end

local function addPlayerToWhitelist(player)
    if not player or not player.UserId then
        return
    end
    whitelistedUserIds[player.UserId] = true
    local character = findPlayerCharacter(player)
    if character and character.Parent then
        local highlight = whitelistHighlightCache[player]
        if not highlight or not highlight.Parent or highlight.Adornee ~= character then
            if highlight then
                highlight:Destroy()
            end
            highlight = Instance.new("Highlight")
            highlight.Name = "WhitelistHighlight"
            highlight.FillColor = Theme.WhitelistFill
            highlight.OutlineColor = Theme.WhitelistOutline
            highlight.FillTransparency = 0.75
            highlight.OutlineTransparency = 0.15
            highlight.Adornee = character
            highlight.Parent = character
            whitelistHighlightCache[player] = highlight
        end
    end
end

local function removePlayerFromWhitelist(player)
    if not player or not player.UserId then
        return
    end
    whitelistedUserIds[player.UserId] = nil
    if targetPlayer == player then
        targetPlayer = nil
        if ui and ui.TargetLabel then
            updateTargetLabel(ui.TargetLabel)
        end
    end
    local highlight = whitelistHighlightCache[player]
    if highlight then
        highlight:Destroy()
        whitelistHighlightCache[player] = nil
    end
end

local function clearAllWhitelistedPlayers()
    for player, highlight in pairs(whitelistHighlightCache) do
        if highlight then
            highlight:Destroy()
        end
    end
    whitelistHighlightCache = {}
    whitelistedUserIds = {}
    if targetPlayer and isPlayerWhitelisted(targetPlayer) then
        targetPlayer = nil
        if ui and ui.TargetLabel then
            updateTargetLabel(ui.TargetLabel)
        end
    end
end

local function addPlayersInArea(radius)
    local rootPart = getCharacterRoot(findPlayerCharacter(LocalPlayer))
    if not rootPart or not tonumber(radius) or radius <= 0 then
        return
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local character = findPlayerCharacter(player)
            if character and character.Parent then
                local playerRoot = getCharacterRoot(character)
                if playerRoot and (playerRoot.Position - rootPart.Position).Magnitude <= radius then
                    addPlayerToWhitelist(player)
                end
            end
        end
    end
end

local function updateWhitelistCountLabel(label)
    if label and label.Parent then
        local count = 0
        for _ in pairs(whitelistedUserIds) do
            count = count + 1
        end
        label.Text = "Whitelisted: " .. count
    end
end

local function refreshWhitelistHighlight(player)
    local character = findPlayerCharacter(player)
    if player and character and character.Parent and isPlayerWhitelisted(player) then
        addPlayerToWhitelist(player)
    end
end

local function updateLastKillerHighlight()
    if killerHighlightCache[lastKiller] then
        killerHighlightCache[lastKiller]:Destroy()
        killerHighlightCache[lastKiller] = nil
    end
end

local function applyHighlightToPlayer(player)
    if player == LocalPlayer then return end

    local character = findPlayerCharacter(player)
    if not character then return end

    local highlight = highlightCache[player]

    -- always recreate if missing OR parent is wrong
    if not highlight or not highlight.Parent or highlight.Adornee ~= character then
        if highlight then
            highlight:Destroy()
        end

        highlight = Instance.new("Highlight")
        highlight.Name = "PinkAimHighlight"
        highlight.FillColor = Theme.HighlightFill
        highlight.OutlineColor = Theme.HighlightOutline
        highlight.FillTransparency = 0.75
        highlight.OutlineTransparency = 0.2
        highlight.Adornee = character
        highlight.Parent = character

        highlightCache[player] = highlight
        return
    end

    -- update binding if character changed
    if highlight.Adornee ~= character then
        highlight.Adornee = character
        highlight.Parent = character
    end
end

local function setHighlightsEnabled(enabled)
    highlightEnabled = enabled
    for _, player in ipairs(Players:GetPlayers()) do
        if enabled then
            applyHighlightToPlayer(player)
        else
            local highlight = highlightCache[player]
            if highlight then
                highlight:Destroy()
                highlightCache[player] = nil
            end
        end
    end
end

local function findDescendantByName(parent, name)
    if not parent then
        return nil
    end
    local lowerName = name:lower()
    for _, descendant in ipairs(parent:GetDescendants()) do
        local descendantName = descendant.Name:lower()
        if descendantName == lowerName or descendantName:find(lowerName, 1, true) then
            return descendant
        end
    end
    return nil
end

local function findChildByNames(parent, names)
    if not parent then
        return nil
    end

    for _, child in ipairs(parent:GetChildren()) do
        local childName = child.Name:lower()
        for _, name in ipairs(names) do
            local lowerName = name:lower()
            if childName == lowerName or childName:find(lowerName, 1, true) then
                return child
            end
        end
    end
    return nil
end

local function getDealerFolder()
    local map = workspace:FindFirstChild("Map") or findDescendantByName(workspace, "Map")
    if map then
        local shopz = findChildByNames(map, {"Shopz", "ShopZ", "shopz", "Shops", "shops", "Shop"})
        if shopz then
            return shopz
        end
    end

    local directShopz = findChildByNames(workspace, {"Shopz", "ShopZ", "shopz", "Shops", "shops", "Shop"})
    if directShopz then
        return directShopz
    end

    return findDescendantByName(workspace, "Shopz") or findDescendantByName(workspace, "Shop")
end

local function isDealerModel(model)
    if not model or not model:IsA("Model") then
        return false
    end

    local lower = model.Name:lower()
    return lower:find("dealer")
        or lower:find("vendor")
        or lower:find("shop")
        or lower:find("merchant")
        or lower:find("stall")
end

local function getDealerModels()
    local models = {}
    local seen = {}

    for _, descendant in ipairs(workspace:GetDescendants()) do
        if descendant:IsA("Model") and isDealerModel(descendant) and not seen[descendant] then
            seen[descendant] = true
            table.insert(models, descendant)
        end
    end

    return models
end

local function setDealerEspEnabled(enabled)
    for _, instance in ipairs(dealerHighlightCache) do
        if instance and instance.Parent then
            instance:Destroy()
        end
    end
    dealerHighlightCache = {}

    if not enabled then
        return
    end

    local function addDealerHighlight(model)
        if not model or not model:IsA("Model") then
            return
        end

        local root = model:FindFirstChild("HumanoidRootPart")
            or model:FindFirstChild("Torso")
            or model.PrimaryPart
            or model:FindFirstChildWhichIsA("BasePart", true)
        if not root then
            return
        end

        -- remove any existing DealerESP highlights on this model to avoid stacking
        for _, existing in ipairs(model:GetChildren()) do
            if existing:IsA("Highlight") and existing.Name == "DealerESP" then
                existing:Destroy()
            end
        end

        local palette = {
            Color3.fromRGB(95, 255, 135),   -- green
            Color3.fromRGB(100, 160, 255),  -- blue
            Color3.fromRGB(255, 90, 90),    -- red
            Color3.fromRGB(200, 120, 255),  -- purple
            Color3.fromRGB(255, 200, 90),   -- yellow
        }
        local fillColor = palette[1]
        local outlineColor = palette[1]

        local highlight = Instance.new("Highlight")
        highlight.Name = "DealerESP"
        highlight.Adornee = model
        highlight.FillColor = model.Name == "RebelDealer" and Color3.fromRGB(255, 70, 70) or fillColor
        highlight.OutlineColor = model.Name == "RebelDealer" and Color3.fromRGB(255, 0, 0) or outlineColor
        highlight.FillTransparency = 0.35
        highlight.OutlineTransparency = 0.0
        highlight.Parent = root

        table.insert(dealerHighlightCache, highlight)
    end

    local dealerModels = getDealerModels()
    for _, model in ipairs(dealerModels) do
        addDealerHighlight(model)
    end
end

-- Format seconds into "M:SS" if >= 60, otherwise just seconds as integer (no decimals).
local function formatTime(seconds)
    seconds = math.floor(tonumber(seconds) or 0)
    if seconds >= 60 then
        local m = math.floor(seconds / 60)
        local s = seconds % 60
        return string.format("%d:%02d", m, s)
    end
    return tostring(seconds)
end

local function getPlayerRoot(player)
    if not player then
        return nil
    end
    local character = findPlayerCharacter(player)
    return getCharacterRoot(character)
end

local function getGangGroups()
    local players = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local playerChar = findPlayerCharacter(player)
            if playerChar and playerChar.Parent then
                local root = getPlayerRoot(player)
                if root then
                    table.insert(players, {Player = player, Root = root})
                end
            end
        end
    end

    if #players < 3 then
        return {}
    end

    local visited = {}
    local groups = {}

    for i = 1, #players do
        if not visited[i] then
            local stack = {players[i]}
            visited[i] = true
            local cluster = {players[i]}

            while #stack > 0 do
                local current = table.remove(stack)
                for j = 1, #players do
                    if not visited[j] then
                        local distance = (current.Root.Position - players[j].Root.Position).Magnitude
                        if distance <= GANG_CLUSTER_RADIUS then
                            visited[j] = true
                            table.insert(stack, players[j])
                            table.insert(cluster, players[j])
                        end
                    end
                end
            end

            if #cluster >= 3 then
                table.insert(groups, cluster)
            end
        end
    end

    local readyGroups = {}
    local now = os.clock()

    for _, group in ipairs(groups) do
        local members = {}
        for _, entry in ipairs(group) do
            members[entry.Player] = true
        end

        local signature = {}
        for player in pairs(members) do
            table.insert(signature, tostring(player.UserId))
        end
        table.sort(signature)
        local groupKey = table.concat(signature, ",")

        local startTime = gangClusterStartTimes[groupKey]
        if not startTime then
            gangClusterStartTimes[groupKey] = now
        elseif now - startTime >= GANG_CLUSTER_DURATION then
            local result = {}
            for _, entry in ipairs(group) do
                table.insert(result, entry.Player)
            end
            table.insert(readyGroups, {Key = groupKey, Players = result})
        end
    end

    return readyGroups
end

local function updateGangHighlights()
    for _, highlight in ipairs(gangHighlightCache) do
        if highlight and highlight.Parent then
            highlight:Destroy()
        end
    end
    gangHighlightCache = {}

    if not gangEnabled then
        return
    end

    local gangGroups = getGangGroups()
    if #gangGroups == 0 then
        return
    end

    for index, group in ipairs(gangGroups) do
        local color = gangPalette[(index - 1) % #gangPalette + 1]
        for _, player in ipairs(group.Players) do
            local playerChar = findPlayerCharacter(player)
            if player and playerChar and playerChar.Parent then
                local highlight = Instance.new("Highlight")
                highlight.Name = "GangESP"
                highlight.Adornee = playerChar
                highlight.FillColor = color
                highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
                highlight.FillTransparency = 0.35
                highlight.OutlineTransparency = 0.08
                highlight.Parent = playerChar
                table.insert(gangHighlightCache, highlight)
            end
        end
    end
end


local function makeBackpackBillboard(player)
    if backpackBillboards[player] then
        if backpackBillboards[player].Gui then
            backpackBillboards[player].Gui:Destroy()
        end
        backpackBillboards[player] = nil
    end

    local character = findPlayerCharacter(player)
    if not character or not character.Parent then
        return nil
    end

    local head = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
    if not head then
        return nil
    end

    local billboard = create("BillboardGui", {
        Name = "PinkAimBackpackGui",
        Parent = head,
        Adornee = head,
        Size = UDim2.new(0, 180, 0, 72),
        StudsOffset = Vector3.new(0, 2.5, 0),
        AlwaysOnTop = true,
        MaxDistance = 140,
    })
    create("UICorner", {Parent = billboard, CornerRadius = UDim.new(0, 12)})

    local label = create("TextLabel", {
        Parent = billboard,
        Size = UDim2.new(1, 1, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        TextColor3 = Theme.Text,
        RichText = true,
        TextStrokeTransparency = 0.75,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        Text = "",
    })

    backpackBillboards[player] = {Gui = billboard, Label = label}
    return label
end

local function updateBackpackBillboards()
    if not backpackEnabled then
        for _, entry in pairs(backpackBillboards) do
            if entry.Gui then
                entry.Gui:Destroy()
            end
        end
        backpackBillboards = {}
        return
    end

    local localChar = findPlayerCharacter(LocalPlayer)
    local rootPart = getCharacterRoot(localChar)
    if not rootPart then
        return
    end

    local players = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local character = findPlayerCharacter(player)
            if character and character.Parent then
                local playerRoot = getCharacterRoot(character)
                if playerRoot then
                    table.insert(players, player)
                end
            end
        end
    end

    table.sort(players, function(a, b)
        local aChar = findPlayerCharacter(a)
        local bChar = findPlayerCharacter(b)

        local aRoot = aChar and getCharacterRoot(aChar)
        local bRoot = bChar and getCharacterRoot(bChar)

        if not aRoot or not bRoot then
            return false
        end

        return (aRoot.Position - rootPart.Position).Magnitude <
               (bRoot.Position - rootPart.Position).Magnitude
    end)

    for index, player in ipairs(players) do
        local entry = backpackBillboards[player]
        local label = entry and entry.Label or makeBackpackBillboard(player)
        if not label then
            if backpackBillboards[player] then
                backpackBillboards[player].Gui:Destroy()
                backpackBillboards[player] = nil
            end
            continue
        end

        local lines = {"Backpack:"}
        local addedTools = {}

        local character = findPlayerCharacter(player)
        if character and character.Parent then
            local equipped = character:FindFirstChildOfClass("Tool")
            if equipped then
                local displayName, isSellable = formatBackpackToolName(equipped.Name)
                table.insert(lines, string.format("1. %s", makeBackpackTextLine(displayName, isSellable, true)))
                addedTools[equipped] = true
            end
        end

        local toolIndex = #lines
        if player.Backpack then
            for _, item in ipairs(player.Backpack:GetChildren()) do
                if item:IsA("Tool") and not addedTools[item] then
                    toolIndex = toolIndex + 1
                    local displayName, isSellable = formatBackpackToolName(item.Name)
                    table.insert(lines, string.format("%d. %s", toolIndex, makeBackpackTextLine(displayName, isSellable, false)))
                end
            end
        end

        if #lines == 1 then
            label.Text = "Backpack:\nNone"
        else
            label.Text = table.concat(lines, "\n")
        end

        label.TextColor3 = Theme.Text
    end
end

local function createGui()
    if not PlayerGui then
        warn("[PinkAim] PlayerGui was not available when creating the UI.")
        return nil
    end

    local screenGui = create("ScreenGui", {
        Name = "PinkAimClientGui",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
        Parent = PlayerGui,
    })

    local mainFrame = create("Frame", {
        Name = "MainFrame",
        Parent = screenGui,
        Size = UDim2.new(0, 340, 0, 420),
        Position = UDim2.new(0.5, -170, 0.08, 0),
        BackgroundColor3 = Theme.Bg,
        BorderSizePixel = 0,
    })
    create("UICorner", {Parent = mainFrame, CornerRadius = UDim.new(0, 18)})
    create("UIGradient", {
        Parent = mainFrame,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Theme.Bg),
            ColorSequenceKeypoint.new(1, Theme.PanelSoft),
        }),
        Rotation = 90,
    })

    local topBar = create("Frame", {
        Name = "TopBar",
        Parent = mainFrame,
        Size = UDim2.new(1, 0, 0, 48),
        BackgroundColor3 = Theme.Panel,
        BorderSizePixel = 0,
    })
    create("UICorner", {Parent = topBar, CornerRadius = UDim.new(0, 18)})
    create("UIGradient", {
        Parent = topBar,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Theme.Accent),
            ColorSequenceKeypoint.new(1, Theme.Panel),
        }),
        Rotation = 90,
    })

    local titleLabel = create("TextLabel", {
        Name = "TitleLabel",
        Parent = topBar,
        Size = UDim2.new(1, -20, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = "Teh Crimbot Panelz",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 18,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    local titleGradient = create("UIGradient", {
        Name = "TitleGradient",
        Parent = titleLabel,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 237, 247)),
            ColorSequenceKeypoint.new(0.6, Theme.AccentSoft),
            ColorSequenceKeypoint.new(1, Theme.Accent),
        }),
        Rotation = 0,
    })

    create("TextLabel", {
        Parent = topBar,
        Size = UDim2.new(0, 110, 0, 18),
        Position = UDim2.new(1, -118, 0, 12),
        BackgroundTransparency = 1,
        Text = "skill issue fixer. aka nigger killer",
        TextColor3 = Theme.SubText,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Right,
    })

    local content = create("Frame", {
        Parent = mainFrame,
        Size = UDim2.new(1, -20, 1, -58),
        Position = UDim2.new(0, 10, 0, 50),
        BackgroundTransparency = 1,
    })

    local scroll = create("ScrollingFrame", {
        Parent = content,
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollBarImageColor3 = Theme.Accent,
        BottomImage = "rbxassetid://",
        MidImage = "rbxassetid://",
        TopImage = "rbxassetid://",
    })

    create("UIListLayout", {
        Parent = scroll,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 8),
        VerticalAlignment = Enum.VerticalAlignment.Top,
    })

    create("UIPadding", {
        Parent = scroll,
        PaddingTop = UDim.new(0, 6),
        PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
    })

    local function makeLabel(text)
        local label = create("TextLabel", {
            Parent = scroll,
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Text = text,
            TextColor3 = Theme.SubText,
            Font = Enum.Font.Gotham,
            TextSize = 13,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
        })
        return label
    end

    local function makeButton(text)
        local button = create("TextButton", {
            Parent = scroll,
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundColor3 = Theme.Panel,
            BorderSizePixel = 0,
            Text = text,
            TextColor3 = Theme.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 14,
        })
        create("UICorner", {Parent = button, CornerRadius = UDim.new(0, 10)})
        return button
    end

    local function makeSmallButton(parent, text)
        local button = create("TextButton", {
            Parent = parent,
            Size = UDim2.new(0, 108, 0, 34),
            BackgroundColor3 = Theme.Panel,
            BorderSizePixel = 0,
            Text = text,
            TextColor3 = Theme.Text,
            Font = Enum.Font.GothamSemibold,
            TextSize = 14,
        })
        create("UICorner", {Parent = button, CornerRadius = UDim.new(0, 10)})
        return button
    end

    makeLabel("PINK = Player | GREEN = Dealers | RED = Rebel Dealer | YELLOW = Whitelisted")
    local targetLabel = makeLabel("Target: None")
    local bodyPartLabel = makeLabel("Body Part: " .. selectedBodyPart)

    local bodyPartDropdown = create("TextButton", {
        Parent = scroll,
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = Theme.Panel,
        BorderSizePixel = 0,
        Text = "Body Part: " .. selectedBodyPart,
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    create("UICorner", {Parent = bodyPartDropdown, CornerRadius = UDim.new(0, 10)})

    local bodyPartMenu = create("Frame", {
        Parent = mainFrame,
        Size = UDim2.new(0, 148, 0, 144),
        Position = UDim2.new(1, 8, 0, 72),
        BackgroundColor3 = Theme.Panel,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 10,
    })
    create("UICorner", {Parent = bodyPartMenu, CornerRadius = UDim.new(0, 12)})
    create("UIGradient", {
        Parent = bodyPartMenu,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Theme.Panel),
            ColorSequenceKeypoint.new(1, Theme.PanelSoft),
        }),
        Rotation = 90,
    })

    local bodyPartList = create("UIListLayout", {
        Parent = bodyPartMenu,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
    })
    create("UIPadding", {
        Parent = bodyPartMenu,
        PaddingTop = UDim.new(0, 6),
        PaddingBottom = UDim.new(0, 6),
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
    })

    -- Dealer stock menu removed; dealer ESP preserved

    local function createBodyPartOption(name)
        local option = create("TextButton", {
            Parent = bodyPartMenu,
            Size = UDim2.new(1, 0, 0, 28),
            BackgroundColor3 = Theme.PanelSoft,
            BorderSizePixel = 0,
            Text = name,
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 13,
        })
        create("UICorner", {Parent = option, CornerRadius = UDim.new(0, 8)})
        option.MouseButton1Click:Connect(function()
            selectedBodyPartIndex = table.find(BodyParts, name) or 1
            selectedBodyPart = name
            updateBodyPartLabel(bodyPartLabel)
            bodyPartDropdown.Text = "Body Part: " .. selectedBodyPart
            bodyPartMenu.Visible = false
        end)
        return option
    end

    for _, name in ipairs(BodyParts) do
        createBodyPartOption(name)
    end
    local autoAimButton = makeButton("Auto Aim")
    local highlightButton = makeButton("Highlight ESP")
    local backpackButton = makeButton("Backpack ESP")
    local fullbrightButton = makeButton("Fullbright")
    local dealerEspButton = makeButton("Dealer ESP")

    local smallButtonRow = create("Frame", {
        Parent = scroll,
        Size = UDim2.new(1, 0, 0, 40),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    })
    local smallButtonLayout = create("UIListLayout", {
        Parent = smallButtonRow,
        SortOrder = Enum.SortOrder.LayoutOrder,
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Left,
        Padding = UDim.new(0, 8),
    })
    local easyVcButton = makeSmallButton(smallButtonRow, "Easy VC")
    local gangCheckerButton = makeSmallButton(smallButtonRow, "Gang Checker")
    local safeAutofarmButton = makeSmallButton(smallButtonRow, "Safe Autofarm")

    -- Inline dealer list removed (stock display disabled)

    local tweenSpeedLabel = create("TextLabel", {
        Parent = scroll,
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "Tween Speed: 1.0",
        TextColor3 = Theme.SubText,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    })

    local tweenSliderBg = create("Frame", {
        Parent = scroll,
        Size = UDim2.new(1, 0, 0, 10),
        BackgroundColor3 = Theme.ToggleOff,
        BorderSizePixel = 0,
    })
    create("UICorner", {Parent = tweenSliderBg, CornerRadius = UDim.new(0, 6)})
    local tweenSliderFill = create("Frame", {
        Parent = tweenSliderBg,
        Size = UDim2.new(0.25, 0, 1, 0),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
    })
    create("UICorner", {Parent = tweenSliderFill, CornerRadius = UDim.new(0, 6)})
    local tweenSliderHandle = create("TextButton", {
        Parent = tweenSliderBg,
        Size = UDim2.new(0, 14, 0, 14),
        Position = UDim2.new(0.25, -7, 0.5, -7),
        BackgroundColor3 = Theme.Text,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 2,
    })
    create("UICorner", {Parent = tweenSliderHandle, CornerRadius = UDim.new(1, 0)})

    local function updateTweenSpeedDisplay(value)
        tweenSpeed = math.clamp(value, tweenSpeedMin, tweenSpeedMax)
        local percent = (tweenSpeed - tweenSpeedMin) / (tweenSpeedMax - tweenSpeedMin)
        tweenSpeedLabel.Text = string.format("Tween Speed: %.1f", tweenSpeed)
        tweenSliderFill.Size = UDim2.new(percent, 0, 1, 0)
        tweenSliderHandle.Position = UDim2.new(percent, -7, 0.5, -7)
    end

    local function setTweenSpeedFromMouse()
        local absPos = tweenSliderBg.AbsolutePosition
        local absSize = tweenSliderBg.AbsoluteSize
        local mouseX = UserInputService:GetMouseLocation().X - absPos.X
        local percent = math.clamp(mouseX / math.max(absSize.X, 1), 0, 1)
        updateTweenSpeedDisplay(tweenSpeedMin + percent * (tweenSpeedMax - tweenSpeedMin))
    end

    tweenSliderBg.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            setTweenSpeedFromMouse()
            local connection
            connection = UserInputService.InputChanged:Connect(function(change)
                if change.UserInputType == Enum.UserInputType.MouseMovement then
                    setTweenSpeedFromMouse()
                end
            end)
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    connection:Disconnect()
                end
            end)
        end
    end)

    updateTweenSpeedDisplay(tweenSpeed)

    bodyPartDropdown.MouseButton1Click:Connect(function()
        bodyPartMenu.Visible = not bodyPartMenu.Visible
    end)

    autoAimButton.MouseButton1Click:Connect(function()
        autoAimEnabled = not autoAimEnabled
        autoAimButton.BackgroundColor3 = autoAimEnabled and Theme.ToggleOn or Theme.Panel
    end)

    highlightButton.MouseButton1Click:Connect(function()
        local enabled = not highlightEnabled
        highlightButton.BackgroundColor3 = enabled and Theme.ToggleOn or Theme.Panel
        setHighlightsEnabled(enabled)
    end)

    backpackButton.MouseButton1Click:Connect(function()
        backpackEnabled = not backpackEnabled
        backpackButton.BackgroundColor3 = backpackEnabled and Theme.ToggleOn or Theme.Panel
        if not backpackEnabled then
            updateBackpackBillboards()
        end
    end)

    fullbrightButton.MouseButton1Click:Connect(function()
        local enabled = not fullbrightEnabled
        fullbrightButton.BackgroundColor3 = enabled and Theme.ToggleOn or Theme.Panel
        setFullbright(enabled)
    end)

    dealerEspButton.MouseButton1Click:Connect(function()
        local enabled = not dealerEspEnabled
        dealerEspEnabled = enabled
        dealerEspButton.BackgroundColor3 = enabled and Theme.ToggleOn or Theme.Panel
        setDealerEspEnabled(enabled)
    end)

    easyVcButton.MouseButton1Click:Connect(function()
        local enabled = not easyVcEnabled
        easyVcButton.BackgroundColor3 = enabled and Theme.ToggleOn or Theme.Panel
        setEasyVcEnabled(enabled)
    end)

    local whitelistLabel = makeLabel("Area Whitelist Radius")
    local whitelistTextBox = create("TextBox", {
        Parent = scroll,
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = Theme.PanelSoft,
        BorderSizePixel = 0,
        Text = "12",
        PlaceholderText = "Radius in studs",
        TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
    })
    create("UICorner", {Parent = whitelistTextBox, CornerRadius = UDim.new(0, 10)})

    local whitelistCountLabel = makeLabel("Whitelisted: 0")
    local whitelistActions = create("Frame", {
        Parent = scroll,
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    })
    local whitelistLayout = create("UIListLayout", {
        Parent = whitelistActions,
        SortOrder = Enum.SortOrder.LayoutOrder,
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Left,
        Padding = UDim.new(0, 6),
    })
    local whitelistAddButton = create("TextButton", {
        Parent = whitelistActions,
        Size = UDim2.new(0.5, -3, 1, 0),
        BackgroundColor3 = Theme.Panel,
        BorderSizePixel = 0,
        Text = "Whitelist Nearby",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 14,
    })
    local whitelistRemoveButton = create("TextButton", {
        Parent = whitelistActions,
        Size = UDim2.new(0.5, -3, 1, 0),
        BackgroundColor3 = Theme.Panel,
        BorderSizePixel = 0,
        Text = "Clear Whitelist",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 14,
    })
    create("UICorner", {Parent = whitelistAddButton, CornerRadius = UDim.new(0, 10)})
    create("UICorner", {Parent = whitelistRemoveButton, CornerRadius = UDim.new(0, 10)})

    local function getWhitelistRadius()
        local radius = tonumber(whitelistTextBox.Text)
        if radius and radius > 0 then
            return radius
        end
        return 12
    end

    whitelistAddButton.MouseButton1Click:Connect(function()
        local radius = getWhitelistRadius()
        addPlayersInArea(radius)
        updateWhitelistCountLabel(whitelistCountLabel)
    end)

    whitelistRemoveButton.MouseButton1Click:Connect(function()
        clearAllWhitelistedPlayers()
        updateWhitelistCountLabel(whitelistCountLabel)
    end)

    whitelistTextBox.FocusLost:Connect(function(enterPressed)
        if enterPressed then
            local radius = getWhitelistRadius()
            addPlayersInArea(radius)
            updateWhitelistCountLabel(whitelistCountLabel)
        end
    end)

    -- Dealer list button removed (stock listing disabled)

    gangCheckerButton.MouseButton1Click:Connect(function()
        gangEnabled = not gangEnabled
        gangCheckerButton.BackgroundColor3 = gangEnabled and Theme.ToggleOn or Theme.Panel
        updateGangHighlights()
    end)

    safeAutofarmButton.MouseButton1Click:Connect(function()
        safeAutofarmEnabled = not safeAutofarmEnabled
        safeAutofarmButton.BackgroundColor3 = safeAutofarmEnabled and Theme.ToggleOn or Theme.Panel
        if safeAutofarmEnabled then
            startSafeAutofarm()
        else
            stopSafeAutofarm()
        end
    end)

    local topNotice = create("Frame", {
        Parent = screenGui,
        Name = "CrowbarNotice",
        Size = UDim2.new(0, 260, 0, 44),
        Position = UDim2.new(0.5, -130, 0, -70),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 20,
    })
    create("UICorner", {Parent = topNotice, CornerRadius = UDim.new(0, 12)})
    local topNoticeLabel = create("TextLabel", {
        Parent = topNotice,
        Name = "Label",
        Size = UDim2.new(1, -16, 1, -8),
        Position = UDim2.new(0, 8, 0, 4),
        BackgroundTransparency = 1,
        Text = "Buy a Crowbar first",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
        ZIndex = 21,
    })
    local topNoticeSound = create("Sound", {
        Parent = screenGui,
        Name = "CrowbarWarningSound",
        SoundId = "rbxassetid://9118379794",
        Volume = 0.45,
        Pitch = 1,
    })

    -- Dealer hover stock tooltip removed

    local toggleButton = create("ImageButton", {
        Parent = screenGui,
        Name = "ToggleButton",
        Size = UDim2.new(0, 52, 0, 52),
        Position = UDim2.new(1, -140, 0, 10),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.02,
        BorderSizePixel = 0,
        Image = "rbxassetid://87758267633396",
        ScaleType = Enum.ScaleType.Fit,
        AutoButtonColor = false,
        ZIndex = 10,
        Visible = true,
    })
    create("UICorner", {Parent = toggleButton, CornerRadius = UDim.new(0, 14)})

    local isOpen = true
    local function setPanelVisible(visible)
        isOpen = visible
        mainFrame.Visible = visible
        toggleButton.Image = "rbxassetid://87758267633396"
    end

    toggleButton.MouseButton1Click:Connect(function()
        setPanelVisible(not isOpen)
    end)

    create("LocalScript", {
        Name = "TitlePulseScript",
        Parent = screenGui,
        Source = [[
            local TweenService = game:GetService("TweenService")
            local screenGui = script.Parent
            local mainFrame = screenGui:WaitForChild("MainFrame")
            local titleLabel = mainFrame:WaitForChild("TopBar"):WaitForChild("TitleLabel")
            local titleGradient = titleLabel:WaitForChild("TitleGradient")

            local tween = TweenService:Create(titleGradient, TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
                Rotation = 360,
            })
            tween:Play()
        ]],
    })

    makeDraggable(mainFrame, topBar)
    setPanelVisible(true)
    return {
        Gui = screenGui,
        TargetLabel = targetLabel,
        ToggleButton = toggleButton,
        SetPanelVisible = setPanelVisible,
        CrowbarNotice = topNotice,
        CrowbarNoticeLabel = topNoticeLabel,
        CrowbarWarningSound = topNoticeSound,
    }
end

local ui = nil
local success, guiError = pcall(function()
    ui = createGui()
end)

if not success or not ui then
    warn("[PinkAim] UI failed to load:", guiError)
    local fallbackGui = create("ScreenGui", {
        Name = "PinkAimFallbackGui",
        ResetOnSpawn = false,
        Parent = PlayerGui,
    })
    create("TextLabel", {
        Parent = fallbackGui,
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Theme.Bg,
        Text = "Pink Aimbot UI loaded",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 18,
    })
    local fallbackNotice = create("Frame", {
        Parent = fallbackGui,
        Name = "CrowbarNotice",
        Size = UDim2.new(0, 260, 0, 44),
        Position = UDim2.new(0.5, -130, 0, -70),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 20,
    })
    create("UICorner", {Parent = fallbackNotice, CornerRadius = UDim.new(0, 12)})
    local fallbackNoticeLabel = create("TextLabel", {
        Parent = fallbackNotice,
        Name = "Label",
        Size = UDim2.new(1, -16, 1, -8),
        Position = UDim2.new(0, 8, 0, 4),
        BackgroundTransparency = 1,
        Text = "Buy a Crowbar first",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
        ZIndex = 21,
    })
    local fallbackWarningSound = create("Sound", {
        Parent = fallbackGui,
        Name = "CrowbarWarningSound",
        SoundId = "rbxassetid://9118379794",
        Volume = 0.45,
        Pitch = 1,
    })

    ui = {
        Gui = fallbackGui,
        TargetLabel = nil,
        CrowbarNotice = fallbackNotice,
        CrowbarNoticeLabel = fallbackNoticeLabel,
        CrowbarWarningSound = fallbackWarningSound,
    }
end

local function showCrowbarWarning()
    if not ui or not ui.CrowbarNotice or not ui.CrowbarNoticeLabel or not ui.CrowbarWarningSound then
        return
    end

    local notice = ui.CrowbarNotice
    local label = ui.CrowbarNoticeLabel
    local sound = ui.CrowbarWarningSound

    notice.Visible = true
    label.TextTransparency = 0
    notice.Position = UDim2.new(0.5, -130, 0, -70)
    notice.BackgroundTransparency = 0.08

    sound:Play()

    local tweenIn = TweenService:Create(notice, TweenInfo.new(0.25, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), {
        Position = UDim2.new(0.5, -130, 0, 12),
        BackgroundTransparency = 0.08,
    })
    tweenIn:Play()

    task.delay(1.35, function()
        if not notice or not notice.Parent then
            return
        end
        local tweenOut = TweenService:Create(notice, TweenInfo.new(0.35, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), {
            Position = UDim2.new(0.5, -130, 0, -70),
            BackgroundTransparency = 1,
        })
        tweenOut:Play()
        tweenOut.Completed:Connect(function()
            if notice and notice.Parent then
                notice.Visible = false
            end
        end)
    end)
end

local backpackTimer = 0

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        aimHolding = true
        if autoAimEnabled then
            selectTarget(ui.TargetLabel)
        end
    end
end)

UserInputService.InputEnded:Connect(function(input, gameProcessed)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        aimHolding = false
    end
end)

RunService.RenderStepped:Connect(function(dt)
    local killerChar = findPlayerCharacter(lastKiller)
    if lastKiller and killerChar and killerChar.Parent then
        updateLastKillerHighlight()
    end

    if gangEnabled then
        updateGangHighlights()
    end

    if autoAimEnabled and aimHolding then
        updateAutoAimTarget()
        local targetPart = getTargetPart()
        if targetPart and Camera then
            Camera.CFrame = CFrame.new(Camera.CFrame.Position, targetPart.Position)
        end
    end

    if backpackEnabled then
        backpackTimer = backpackTimer + dt
        if backpackTimer >= 0.75 then
            updateBackpackBillboards()
            backpackTimer = 0
        end
    end
end)

Players.PlayerAdded:Connect(function(player)
    if highlightEnabled then
        task.defer(function()
            applyHighlightToPlayer(player)
        end)
    end

    player.CharacterAdded:Connect(function(character)
        task.wait(0.15)

        if highlightEnabled then
            local playerChar = findPlayerCharacter(player)
            if player and playerChar and playerChar.Parent then
                applyHighlightToPlayer(player)
            end
        end

        if easyVcEnabled then
            pcall(updateAllVcBillboards)
        end

        if backpackEnabled then
            updateBackpackBillboards()
        end
    end)

    local existingChar = findPlayerCharacter(player)
    if existingChar and existingChar.Parent then
        task.wait(0.1)
        if highlightEnabled then
            applyHighlightToPlayer(player)
        end
        if backpackEnabled then
            updateBackpackBillboards()
        end
    end
end)

LocalPlayer.CharacterAdded:Connect(function(character)
    local humanoid = character and character:WaitForChild("Humanoid", 5)
    if not humanoid then
        return
    end

    local previousHealth = humanoid.Health or 0

    humanoid.HealthChanged:Connect(function(newHealth)
        if typeof(newHealth) ~= "number" or typeof(previousHealth) ~= "number" then
            return
        end

        if newHealth < previousHealth then
            local success, attacker = pcall(getNearestPlayerToLocal)
            if success and attacker and attacker ~= LocalPlayer then
                lastKiller = attacker
                updateLastKillerHighlight()
            end
        end
        previousHealth = newHealth
    end)

    humanoid.Died:Connect(function()
        if lastKiller then
            updateLastKillerHighlight()
        end
    end)
end)

Players.PlayerRemoving:Connect(function(player)
    if highlightCache[player] then
        highlightCache[player]:Destroy()
        highlightCache[player] = nil
    end
    if killerHighlightCache[player] then
        killerHighlightCache[player]:Destroy()
        killerHighlightCache[player] = nil
    end
    if backpackBillboards[player] then
        backpackBillboards[player].Gui:Destroy()
        backpackBillboards[player] = nil
    end
end)

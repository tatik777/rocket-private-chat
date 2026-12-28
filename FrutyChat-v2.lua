-- MOBILE CHAT
-- Firebase networking + compact mobile UI
-- Classic Roblox bubble animations

-- CONFIGURATION

local ROOM_NAME = "fruty_private_777"
local DB_URL = "https://frutychat-default-rtdb.firebaseio.com"

local UPDATE_INTERVAL = 1.5
local MESSAGE_COOLDOWN = 0.5
local MAX_MESSAGE_LENGTH = 180
local BUBBLE_DURATION = 8
local MAX_BUBBLE_DISTANCE = 100

-- SERVICES

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local roomURL = DB_URL .. "/" .. ROOM_NAME .. ".json"
local httpRequest = request or http_request or (syn and syn.request)

-- COLORS

local WHITE = Color3.fromRGB(250,250,250)
local BLACK = Color3.fromRGB(0,0,0)

local BUTTON_GREY = Color3.fromRGB(48,50,53)
local INPUT_GREY = Color3.fromRGB(82,84,88)
local MUTED = Color3.fromRGB(205,207,210)
local BLUE = Color3.fromRGB(0,120,255)

-- STATE

local shownKeys = {}
local pendingLocal = {}
local bubbleByUser = {}

local lastSend = 0
local sending = false
local panelOpen = false
local initialHistoryLoaded = false

-- CLEANUP

local old = playerGui:FindFirstChild("MobileChatUI")

if old then
    old:Destroy()
end

-- HELPERS

local function make(className,parent,props)
    local obj = Instance.new(className)

    for k,v in pairs(props or {}) do
        obj[k] = v
    end

    obj.Parent = parent
    return obj
end

local function corner(obj,radius)
    make("UICorner",obj,{
        CornerRadius = UDim.new(0,radius)
    })
end

-- GUI ROOT

local gui = make("ScreenGui",playerGui,{
    Name = "MobileChatUI",
    ResetOnSpawn = false,
    IgnoreGuiInset = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 100
})

-- CIRCLE BUTTON

local launcher = make("TextButton",gui,{
    Name = "ChatLauncher",
    Position = UDim2.new(0,12,0,68),
    Size = UDim2.fromOffset(48,48),
    BackgroundColor3 = BUTTON_GREY,
    BackgroundTransparency = 0.03,
    BorderSizePixel = 0,
    Text = "",
    AutoButtonColor = false,
    ZIndex = 30
})

corner(launcher,24)

make("UIStroke",launcher,{
    Color = WHITE,
    Transparency = 0.55,
    Thickness = 1
})

-- VECTOR SPEECH ICON

local outline = make("Frame",launcher,{
    Position = UDim2.fromOffset(10,9),
    Size = UDim2.fromOffset(28,25),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 31
})

corner(outline,5)

make("UIStroke",outline,{
    Color = WHITE,
    Thickness = 2.2
})

make("Frame",launcher,{
    Position = UDim2.fromOffset(17,29),
    Size = UDim2.fromOffset(14,5),
    BackgroundColor3 = BUTTON_GREY,
    BackgroundTransparency = 0.03,
    BorderSizePixel = 0,
    ZIndex = 32
})

make("Frame",launcher,{
    Position = UDim2.fromOffset(17,29),
    Size = UDim2.fromOffset(13,2.4),
    Rotation = 42,
    BackgroundColor3 = WHITE,
    BorderSizePixel = 0,
    ZIndex = 33
})

make("Frame",launcher,{
    Position = UDim2.fromOffset(27,29),
    Size = UDim2.fromOffset(13,2.4),
    Rotation = -42,
    BackgroundColor3 = WHITE,
    BorderSizePixel = 0,
    ZIndex = 33
})

make("Frame",outline,{
    Position = UDim2.fromOffset(6,8),
    Size = UDim2.fromOffset(16,2.5),
    BackgroundColor3 = WHITE,
    BorderSizePixel = 0,
    ZIndex = 33
})

make("Frame",outline,{
    Position = UDim2.fromOffset(9,15),
    Size = UDim2.fromOffset(10,2.5),
    BackgroundColor3 = WHITE,
    BorderSizePixel = 0,
    ZIndex = 33
})

-- CHAT PANEL

local panel = make("Frame",gui,{
    Name = "ChatPanel",
    Position = UDim2.new(0,12,0,4),
    Size = UDim2.fromOffset(282,165),
    BackgroundColor3 = BLACK,
    BackgroundTransparency = 0.20,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 10
})

corner(panel,9)

-- MESSAGES

local messages = make("ScrollingFrame",panel,{
    Name = "Messages",
    Position = UDim2.fromOffset(8,8),
    Size = UDim2.new(1,-16,1,-57),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = Color3.fromRGB(170,170,170),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(0,0,0,0),
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ZIndex = 11
})

make("UIPadding",messages,{
    PaddingTop = UDim.new(0,3),
    PaddingBottom = UDim.new(0,3),
    PaddingLeft = UDim.new(0,3),
    PaddingRight = UDim.new(0,5)
})

make("UIListLayout",messages,{
    Padding = UDim.new(0,3),
    SortOrder = Enum.SortOrder.LayoutOrder
})

-- INPUT

local input = make("TextBox",panel,{
    Name = "MessageInput",
    Position = UDim2.new(0,8,1,-41),
    Size = UDim2.new(1,-49,0,33),
    BackgroundColor3 = INPUT_GREY,
    BackgroundTransparency = 0.04,
    BorderSizePixel = 0,
    Text = "",
    PlaceholderText = "Tap here to chat",
    PlaceholderColor3 = MUTED,
    TextColor3 = WHITE,
    TextSize = 14,
    Font = Enum.Font.Gotham,
    ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 12
})

corner(input,7)

make("UIPadding",input,{
    PaddingLeft = UDim.new(0,9),
    PaddingRight = UDim.new(0,6)
})

-- SEND BUTTON

local sendButton = make("TextButton",panel,{
    Name = "SendButton",
    Position = UDim2.new(1,-37,1,-41),
    Size = UDim2.fromOffset(29,33),
    BackgroundColor3 = BLUE,
    BackgroundTransparency = 0,
    BorderSizePixel = 0,
    Text = "",
    AutoButtonColor = true,
    ZIndex = 12
})

corner(sendButton,7)

-- SCROLL

local function scrollToBottom()
    task.defer(function()
        task.wait()

        local y = math.max(
            0,
            messages.AbsoluteCanvasSize.Y - messages.AbsoluteSize.Y
        )

        messages.CanvasPosition = Vector2.new(0,y)
    end)
end

-- ADD MESSAGE

local function addMessage(key,data,localPreview)

    if shownKeys[key] or type(data) ~= "table" then
        return
    end

    shownKeys[key] = true

    local username = tostring(data.user or "Unknown")
    local message = tostring(data.text or "")

    local signature = message .. "_" .. tostring(data.time)

    if not localPreview
    and username == player.Name
    and pendingLocal[signature] then

        pendingLocal[signature] = nil
        return
    end

    make("TextLabel",messages,{
        Name = "Message_" .. key,
        Size = UDim2.new(1,-3,0,0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = username .. ": " .. message,
        TextColor3 = WHITE,
        TextSize = 14,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        RichText = false,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        LayoutOrder = tonumber(data.time) or os.time(),
        ZIndex = 12
    })

    scrollToBottom()
end

-- SORT KEYS

local function sortedKeys(data)

    local keys = {}

    for key,value in pairs(data) do
        if type(key) == "string"
        and type(value) == "table" then
            table.insert(keys,key)
        end
    end

    table.sort(keys)

    return keys
end

-- CLASSIC OLD CHAT BUBBLES WITH ANIMATIONS

local function reorganizeBubbles(sender)

    local list = bubbleByUser[sender]
    if not list then return end

    for i,entry in ipairs(list) do

        local billboard = entry.gui

        if billboard and billboard.Parent then

            local offset = 1.83 + ((#list-i)*0.83)

            TweenService:Create(
                billboard,
                TweenInfo.new(
                    0.15,
                    Enum.EasingStyle.Quad,
                    Enum.EasingDirection.Out
                ),
                {
                    StudsOffsetWorldSpace = Vector3.new(0,offset,0)
                }
            ):Play()

            local bubble = billboard:FindFirstChild("Bubble")
            local tail = bubble and bubble:FindFirstChild("Tail")

            if tail then
                tail.Visible = (i == #list)
            end
        end
    end
end

local function removeBubble(sender,entry)

    local list = bubbleByUser[sender]
    if not list then return end

    for i,item in ipairs(list) do
        if item == entry then
            table.remove(list,i)
            break
        end
    end

    if entry.gui then
        entry.gui:Destroy()
    end

    if #list == 0 then
        bubbleByUser[sender] = nil
    else
        reorganizeBubbles(sender)
    end
end

local function fadeBubble(sender,entry)

    if entry.fading then return end
    entry.fading = true

    local billboard = entry.gui
    local bubble = billboard and billboard:FindFirstChild("Bubble")

    if not bubble then
        removeBubble(sender,entry)
        return
    end

    local fadeInfo = TweenInfo.new(
        0.22,
        Enum.EasingStyle.Quad,
        Enum.EasingDirection.Out
    )

    TweenService:Create(
        bubble,
        fadeInfo,
        {BackgroundTransparency = 1}
    ):Play()

    local label = bubble:FindFirstChildOfClass("TextLabel")

    if label then
        TweenService:Create(
            label,
            fadeInfo,
            {TextTransparency = 1}
        ):Play()
    end

    local tail = bubble:FindFirstChild("Tail")

    if tail then
        TweenService:Create(
            tail,
            fadeInfo,
            {BackgroundTransparency = 1}
        ):Play()
    end

    task.delay(0.24,function()
        removeBubble(sender,entry)
    end)
end

local function showOverhead(data)

    local sender = tostring(data.user or "")
    local message = tostring(data.text or "")

    if sender == "" or message == "" then return end

    local target

    for _,candidate in ipairs(Players:GetPlayers()) do
        if candidate.Name == sender then
            target = candidate
            break
        end
    end

    if not target then return end

    local character = target.Character
    local head = character and character:FindFirstChild("Head")

    if not head then return end

    bubbleByUser[sender] = bubbleByUser[sender] or {}

    local list = bubbleByUser[sender]

    while #list >= 4 do
        local oldest = table.remove(list,1)

        if oldest.gui then
            oldest.gui:Destroy()
        end
    end

    local bounds = TextService:GetTextSize(
        message,
        20,
        Enum.Font.SourceSans,
        Vector2.new(220,1000)
    )

    local width = math.clamp(bounds.X+16,36,240)
    local height = math.clamp(bounds.Y+8,30,120)

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "BalaoChatClassico"
    billboard.Adornee = head
    billboard.Size = UDim2.fromOffset(0,0)
    billboard.StudsOffsetWorldSpace = Vector3.new(0,1.83,0)
    billboard.MaxDistance = MAX_BUBBLE_DISTANCE
    billboard.AlwaysOnTop = false
    billboard.Parent = head

    local bubble = Instance.new("Frame")
    bubble.Name = "Bubble"
    bubble.AnchorPoint = Vector2.new(0.5,0)
    bubble.Position = UDim2.new(0.5,0,0,0)
    bubble.Size = UDim2.fromOffset(width,height)
    bubble.BackgroundColor3 = Color3.fromRGB(255,255,255)
    bubble.BorderSizePixel = 0
    bubble.ZIndex = 2
    bubble.Parent = billboard

    corner(bubble,4)

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(1,-8,1,0)
    label.Position = UDim2.fromOffset(4,0)
    label.Text = message
    label.TextColor3 = Color3.fromRGB(57,68,76)
    label.TextSize = 20
    label.Font = Enum.Font.SourceSans
    label.TextWrapped = true
    label.ZIndex = 5
    label.Parent = bubble

    local tail = Instance.new("Frame")
    tail.Name = "Tail"
    tail.AnchorPoint = Vector2.new(0.5,0.5)
    tail.Position = UDim2.new(0.5,0,1,0)
    tail.Size = UDim2.fromOffset(16,14)
    tail.Rotation = 45
    tail.BackgroundColor3 = Color3.fromRGB(255,255,255)
    tail.BorderSizePixel = 0
    tail.ZIndex = 1
    tail.Parent = bubble

    local entry = {
        gui = billboard,
        head = head,
        fading = false
    }

    table.insert(list,entry)
    reorganizeBubbles(sender)

    -- ELASTIC APPEAR ANIMATION

    TweenService:Create(
        billboard,
        TweenInfo.new(
            0.18,
            Enum.EasingStyle.Elastic,
            Enum.EasingDirection.Out
        ),
        {
            Size = UDim2.fromOffset(width,height+12)
        }
    ):Play()

    task.delay(BUBBLE_DURATION,function()
        fadeBubble(sender,entry)
    end)
end

-- VISIBILITY AND WALL CHECK

local function updateBubbleVisibility()

    local camera = workspace.CurrentCamera
    if not camera then return end

    local origin = camera.CFrame.Position

    for sender,list in pairs(bubbleByUser) do

        for _,entry in ipairs(list) do

            local head = entry.head
            local billboard = entry.gui

            if not head or not head.Parent
            or not billboard or not billboard.Parent then

                removeBubble(sender,entry)

            else

                local position =
                    head.Position + Vector3.new(0,1.83,0)

                local screenPoint,onScreen =
                    camera:WorldToViewportPoint(position)

                local distance = (head.Position-origin).Magnitude

                local visible = onScreen
                    and screenPoint.Z > 0
                    and distance <= MAX_BUBBLE_DISTANCE

                if visible then

                    local params = RaycastParams.new()

                    params.FilterType =
                        Enum.RaycastFilterType.Exclude

                    params.FilterDescendantsInstances = {
                        player.Character,
                        head.Parent
                    }

                    params.IgnoreWater = true

                    local hit = workspace:Raycast(
                        origin,
                        position-origin,
                        params
                    )

                    visible = hit == nil
                end

                billboard.Enabled = visible
            end
        end
    end
end

RunService.RenderStepped:Connect(updateBubbleVisibility)

-- FIREBASE FETCH

local function fetchMessages()

    local url = roomURL
        .. '?orderBy="$key"&limitToLast=40&nocache='
        .. tostring(math.floor(os.clock()*1000))

    local ok,response = pcall(function()
        return game:HttpGet(url)
    end)

    if not ok or not response then
        return
    end

    if response == "null" then

        if next(shownKeys) then

            for _,child in ipairs(messages:GetChildren()) do
                if child:IsA("TextLabel") then
                    child:Destroy()
                end
            end

            table.clear(shownKeys)
            table.clear(pendingLocal)
        end

        initialHistoryLoaded = true
        return
    end

    local decoded,data = pcall(function()
        return HttpService:JSONDecode(response)
    end)

    if not decoded or type(data) ~= "table" then
        return
    end

    local isInitialHistory = not initialHistoryLoaded

    for _,key in ipairs(sortedKeys(data)) do

        if not shownKeys[key] then

            local item = data[key]

            local username = tostring(item.user or "")
            local messageText = tostring(item.text or "")
            local signature = messageText .. "_" .. tostring(item.time)

            local isOwnPendingEcho =
                username == player.Name
                and pendingLocal[signature] == true

            addMessage(key,item,false)

            if not isInitialHistory and not isOwnPendingEcho then
                showOverhead(item)
            end
        end
    end

    initialHistoryLoaded = true
end

-- SEND MESSAGE

local function sendMessage()

    if sending or not httpRequest then
        return
    end

    local message = input.Text:gsub("^%s+",""):gsub("%s+$","")

    if message == "" or #message > MAX_MESSAGE_LENGTH then
        return
    end

    if os.clock()-lastSend < MESSAGE_COOLDOWN then
        return
    end

    lastSend = os.clock()
    sending = true

    input.Text = ""

    local timestamp = os.time()

    local payload = {
        user = player.Name,
        display = player.DisplayName,
        text = message,
        time = timestamp
    }

    local signature = message .. "_" .. tostring(timestamp)

    pendingLocal[signature] = true

    local localKey = "local_" .. tostring(os.clock())

    addMessage(localKey,payload,true)
    showOverhead(payload)

    task.spawn(function()

        local ok,err = pcall(function()

            httpRequest({
                Url = roomURL,
                Method = "POST",

                Headers = {
                    ["Content-Type"] = "application/json"
                },

                Body = HttpService:JSONEncode(payload)
            })

        end)

        if not ok then
            warn("[MobileChat] Send failed: " .. tostring(err))
            pendingLocal[signature] = nil
        end

        task.wait(0.3)

        fetchMessages()

        sending = false
    end)
end

-- OPEN / CLOSE

local function togglePanel()

    panelOpen = not panelOpen

    panel.Visible = panelOpen
    launcher.Visible = true

    if panelOpen then
        scrollToBottom()
    end
end

-- DRAG BUTTON

local dragging = false
local dragInput
local dragStart
local startPosition
local wasDragged = false

launcher.InputBegan:Connect(function(inputObject)

    if inputObject.UserInputType == Enum.UserInputType.MouseButton1
    or inputObject.UserInputType == Enum.UserInputType.Touch then

        dragging = true
        wasDragged = false

        dragInput = inputObject
        dragStart = inputObject.Position
        startPosition = launcher.Position

        inputObject.Changed:Connect(function()

            if inputObject.UserInputState == Enum.UserInputState.End then

                dragging = false
                dragInput = nil

                task.delay(0.08,function()
                    wasDragged = false
                end)
            end
        end)
    end
end)

UserInputService.InputChanged:Connect(function(inputObject)

    if not dragging then
        return
    end

    local isMove =
        inputObject.UserInputType == Enum.UserInputType.MouseMovement
        or inputObject.UserInputType == Enum.UserInputType.Touch

    if not isMove then
        return
    end

    if dragInput
    and dragInput.UserInputType == Enum.UserInputType.Touch
    and inputObject ~= dragInput then

        return
    end

    local delta = inputObject.Position-dragStart

    if math.abs(delta.X)+math.abs(delta.Y) > 5 then
        wasDragged = true
    end

    local camera = workspace.CurrentCamera

    local viewport = camera and camera.ViewportSize
        or Vector2.new(400,800)

    local x = math.clamp(
        startPosition.X.Offset+delta.X,
        0,
        viewport.X-48
    )

    local y = math.clamp(
        startPosition.Y.Offset+delta.Y,
        0,
        viewport.Y-48
    )

    launcher.Position = UDim2.new(0,x,0,y)
end)

launcher.Activated:Connect(function()

    if wasDragged then
        return
    end

    togglePanel()
end)

-- EVENTS

sendButton.Activated:Connect(sendMessage)

input.FocusLost:Connect(function(enterPressed)

    if enterPressed then
        sendMessage()
    end
end)

-- POLLING

task.spawn(function()

    while gui.Parent do

        fetchMessages()

        task.wait(UPDATE_INTERVAL)
    end
end)

print("[MobileChat] Initialized successfully!")

-- CONFIGURATION
local ROOM_NAME = "fruty_private_777"
local DB_URL = ("https://frutychat-default-rtdb.firebaseio.com"):gsub("/+$", "")

local UPDATE_INTERVAL = 1.5
local MESSAGE_COOLDOWN = 0.5
local MAX_MESSAGE_LENGTH = 500

-- SERVICES
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local roomURL = DB_URL .. "/" .. ROOM_NAME .. ".json"
local httpRequest = request or http_request or (syn and syn.request)

-- COLORS
local ORANGE = Color3.fromRGB(255, 140, 0)
local NAME_COLOR = Color3.fromRGB(255, 155, 40)
local BACKGROUND = Color3.fromRGB(16, 12, 12)
local PANEL = Color3.fromRGB(25, 20, 20)
local WHITE = Color3.new(1, 1, 1)

-- STATE
local shownKeys = {}
local pendingLocal = {}
local minimized = false
local sending = false
local lastSend = 0

-- CLEANUP PREVIOUS GUI
local oldGui = playerGui:FindFirstChild("FrutyChat")
if oldGui then
    oldGui:Destroy()
end

-- GUI ROOT
local gui = Instance.new("ScreenGui")
gui.Name = "FrutyChat"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true -- весь экран, без невидимой стены сверху
pcall(function() gui.ScreenInsets = Enum.ScreenInsets.None end) -- и по бокам у чёлки
gui.DisplayOrder = 50
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- MAIN WINDOW
local main = Instance.new("Frame")
main.Name = "Main"
main.Size = UDim2.fromOffset(280, 320)
main.Position = UDim2.new(0.5, -140, 0.5, -160)
main.BackgroundColor3 = BACKGROUND
main.BorderSizePixel = 0
main.Parent = gui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 9)
mainCorner.Parent = main

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = ORANGE
mainStroke.Thickness = 1.5
mainStroke.Parent = main

-- DRAG FUNCTION
local function makeDraggable(object, target)
    local dragging = false
    local dragStart
    local startPosition
    local activeInput
    local moved = false

    object.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then

            dragging = true
            moved = false
            dragStart = input.Position
            startPosition = target.Position
            activeInput = input

            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (
            input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch
        ) then
            if activeInput and activeInput.UserInputType == Enum.UserInputType.Touch
                and input ~= activeInput then
                return
            end

            local delta = input.Position - dragStart
            if delta.Magnitude > 8 then
                moved = true
            end

            -- держим центр так, чтобы объект не улетел за экран
            local screen, size, anchor = gui.AbsoluteSize, target.AbsoluteSize, target.AnchorPoint
            local x = startPosition.X.Scale * screen.X + startPosition.X.Offset + delta.X
            local y = startPosition.Y.Scale * screen.Y + startPosition.Y.Offset + delta.Y
            x = math.clamp(x, size.X * anchor.X, screen.X - size.X * (1 - anchor.X))
            y = math.clamp(y, size.Y * anchor.Y, screen.Y - size.Y * (1 - anchor.Y))
            target.Position = UDim2.fromOffset(x, y)
        end
    end)

    return function() return moved end
end

-- HEADER
local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 38)
header.BackgroundColor3 = PANEL
header.BorderSizePixel = 0
header.Parent = main

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 9)
headerCorner.Parent = header

local title = Instance.new("TextLabel")
title.Size = UDim2.new(0, 145, 1, 0)
title.Position = UDim2.fromOffset(10, 0)
title.BackgroundTransparency = 1
title.Text = "FrutyChat"
title.TextColor3 = ORANGE
title.TextSize = 17
title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header

local clearButton = Instance.new("TextButton")
clearButton.Size = UDim2.fromOffset(48, 25)
clearButton.Position = UDim2.new(1, -88, 0, 6)
clearButton.BackgroundColor3 = Color3.fromRGB(55, 30, 15)
clearButton.Text = "Clear"
clearButton.TextColor3 = ORANGE
clearButton.TextSize = 12
clearButton.Font = Enum.Font.GothamBold
clearButton.Parent = header

local clearCorner = Instance.new("UICorner")
clearCorner.CornerRadius = UDim.new(0, 5)
clearCorner.Parent = clearButton

local minimizeButton = Instance.new("TextButton")
minimizeButton.Size = UDim2.fromOffset(25, 25)
minimizeButton.Position = UDim2.new(1, -32, 0, 6)
minimizeButton.BackgroundColor3 = Color3.fromRGB(55, 30, 15)
minimizeButton.Text = "-"
minimizeButton.TextColor3 = ORANGE
minimizeButton.TextSize = 18
minimizeButton.Font = Enum.Font.GothamBold
minimizeButton.Parent = header

local minimizeCorner = Instance.new("UICorner")
minimizeCorner.CornerRadius = UDim.new(0, 5)
minimizeCorner.Parent = minimizeButton

makeDraggable(header, main)

-- MESSAGE SCROLLING FRAME
local messages = Instance.new("ScrollingFrame")
messages.Name = "Messages"
messages.Size = UDim2.new(1, -16, 1, -92)
messages.Position = UDim2.fromOffset(8, 44)
messages.BackgroundColor3 = Color3.fromRGB(20, 16, 16)
messages.BorderSizePixel = 0
messages.ScrollBarThickness = 3
messages.ScrollBarImageColor3 = ORANGE
messages.AutomaticCanvasSize = Enum.AutomaticSize.Y
messages.CanvasSize = UDim2.new(0, 0, 0, 0)
messages.ScrollingDirection = Enum.ScrollingDirection.Y
messages.Parent = main

local scrollCorner = Instance.new("UICorner")
scrollCorner.CornerRadius = UDim.new(0, 6)
scrollCorner.Parent = messages

local messageLayout = Instance.new("UIListLayout")
messageLayout.Padding = UDim.new(0, 5)
messageLayout.SortOrder = Enum.SortOrder.LayoutOrder
messageLayout.Parent = messages

local messagePadding = Instance.new("UIPadding")
messagePadding.PaddingTop = UDim.new(0, 6)
messagePadding.PaddingBottom = UDim.new(0, 6)
messagePadding.PaddingLeft = UDim.new(0, 6)
messagePadding.PaddingRight = UDim.new(0, 6)
messagePadding.Parent = messages

-- INPUT BOX
local inputBox = Instance.new("TextBox")
inputBox.Name = "MessageInput"
inputBox.Size = UDim2.new(1, -52, 0, 34)
inputBox.Position = UDim2.new(0, 8, 1, -42)
inputBox.BackgroundColor3 = PANEL
inputBox.TextColor3 = WHITE
inputBox.PlaceholderColor3 = Color3.fromRGB(145, 130, 120)
inputBox.PlaceholderText = "Написать сообщение..."
inputBox.Text = ""
inputBox.TextSize = 13
inputBox.Font = Enum.Font.Gotham
inputBox.ClearTextOnFocus = false
inputBox.TextXAlignment = Enum.TextXAlignment.Left
inputBox.Parent = main

local inputCorner = Instance.new("UICorner")
inputCorner.CornerRadius = UDim.new(0, 6)
inputCorner.Parent = inputBox

local inputPadding = Instance.new("UIPadding")
inputPadding.PaddingLeft = UDim.new(0, 8)
inputPadding.PaddingRight = UDim.new(0, 5)
inputPadding.Parent = inputBox

-- SEND BUTTON
local sendButton = Instance.new("TextButton")
sendButton.Name = "Send"
sendButton.Size = UDim2.fromOffset(36, 34)
sendButton.Position = UDim2.new(1, -44, 1, -42)
sendButton.BackgroundColor3 = ORANGE
sendButton.Text = ">"
sendButton.TextColor3 = BACKGROUND
sendButton.TextSize = 20
sendButton.Font = Enum.Font.GothamBold
sendButton.Parent = main

local sendCorner = Instance.new("UICorner")
sendCorner.CornerRadius = UDim.new(0, 6)
sendCorner.Parent = sendButton

-- MINIMIZED BUTTON (как кнопка чата в Roblox)
local DARK = Color3.fromRGB(18, 18, 21)

local miniButton = Instance.new("TextButton")
miniButton.Name = "ChatButton"
miniButton.Size = UDim2.fromOffset(44, 44)
miniButton.Position = UDim2.fromOffset(110, 8)
miniButton.BackgroundColor3 = DARK
miniButton.BackgroundTransparency = 0.22
miniButton.BorderSizePixel = 0
miniButton.AutoButtonColor = false
miniButton.Text = ""
miniButton.Visible = false
miniButton.Parent = gui

local miniCorner = Instance.new("UICorner")
miniCorner.CornerRadius = UDim.new(1, 0)
miniCorner.Parent = miniButton

-- векторная иконка: облачко с двумя строчками
local icon = Instance.new("Frame")
icon.Size = UDim2.fromOffset(24, 24)
icon.Position = UDim2.fromOffset(10, 10)
icon.BackgroundTransparency = 1
icon.Parent = miniButton

local function shape(w, h)
    local part = Instance.new("Frame")
    part.Size = UDim2.fromOffset(w, h)
    part.BackgroundColor3 = WHITE
    part.BorderSizePixel = 0
    part.Parent = icon
    return part
end

local function round(part, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = radius
    corner.Parent = part
end

local function line(x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    local part = shape(math.sqrt(dx * dx + dy * dy) + 2, 2)
    part.AnchorPoint = Vector2.new(0.5, 0.5)
    part.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
    part.Rotation = math.deg(math.atan2(dy, dx))
    round(part, UDim.new(1, 0))
end

-- контур облачка с хвостиком, по часовой стрелке
local points = {{8, 18}}
local function corner(cx, cy, from) -- скруглённый угол
    for step = 0, 4 do
        local angle = math.rad(from + step * 22.5)
        table.insert(points, {cx + math.cos(angle) * 4, cy + math.sin(angle) * 4})
    end
end
corner(6, 14, 90)
corner(6, 7, 180)
corner(18, 7, 270)
corner(18, 14, 0)
table.insert(points, {16, 18})
table.insert(points, {12, 22})
table.insert(points, {8, 18})
for i = 1, #points - 1 do
    line(points[i][1], points[i][2], points[i + 1][1], points[i + 1][2])
end

line(8, 8, 16, 8)
line(9.5, 13, 14.5, 13) -- нижняя полоска по центру

local unreadIndicator = Instance.new("Frame")
unreadIndicator.Size = UDim2.fromOffset(9, 9)
unreadIndicator.Position = UDim2.new(1, -11, 0, 3)
unreadIndicator.BackgroundColor3 = ORANGE
unreadIndicator.BorderSizePixel = 0
unreadIndicator.Visible = false
unreadIndicator.Parent = miniButton
round(unreadIndicator, UDim.new(1, 0))

local wasDragged = makeDraggable(miniButton, miniButton)

-- HELPERS
local function scrollToBottom()
    task.defer(function()
        task.wait()
        local targetY = math.max(0, messages.AbsoluteCanvasSize.Y - messages.AbsoluteSize.Y)
        TweenService:Create(
            messages,
            TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { CanvasPosition = Vector2.new(0, targetY) }
        ):Play()
    end)
end

local function sortedKeys(data)
    local keys = {}
    for key, value in pairs(data) do
        if type(key) == "string" and type(value) == "table" then
            table.insert(keys, key)
        end
    end
    table.sort(keys)
    return keys
end

local function addMessage(key, data, isLocalPreview)
    if shownKeys[key] or type(data) ~= "table" then
        return
    end
    shownKeys[key] = true

    if not isLocalPreview and data.user == player.Name then
        local sig = tostring(data.text) .. "_" .. tostring(data.time)
        if pendingLocal[sig] then
            pendingLocal[sig] = nil
            return
        end
    end

    local item = Instance.new("Frame")
    item.Name = "Message_" .. key
    item.Size = UDim2.new(1, -4, 0, 0)
    item.AutomaticSize = Enum.AutomaticSize.Y
    item.BackgroundColor3 = Color3.fromRGB(29, 23, 23)
    item.BorderSizePixel = 0
    item.Parent = messages

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 5)
    corner.Parent = item

    local padding = Instance.new("UIPadding")
    padding.PaddingTop = UDim.new(0, 5)
    padding.PaddingBottom = UDim.new(0, 5)
    padding.PaddingLeft = UDim.new(0, 7)
    padding.PaddingRight = UDim.new(0, 7)
    padding.Parent = item

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 2)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = item

    local nickname = Instance.new("TextLabel")
    nickname.Name = "Nickname"
    nickname.Size = UDim2.new(1, 0, 0, 16)
    nickname.BackgroundTransparency = 1
    nickname.Text = tostring(data.display or data.user or "Unknown")
    nickname.TextColor3 = NAME_COLOR
    nickname.TextSize = 12
    nickname.Font = Enum.Font.GothamBold
    nickname.TextXAlignment = Enum.TextXAlignment.Left
    nickname.LayoutOrder = 1
    nickname.Parent = item

    local body = Instance.new("TextLabel")
    body.Name = "MessageText"
    body.Size = UDim2.new(1, 0, 0, 0)
    body.AutomaticSize = Enum.AutomaticSize.Y
    body.BackgroundTransparency = 1
    body.Text = tostring(data.text or "")
    body.TextColor3 = WHITE
    body.TextSize = 12
    body.Font = Enum.Font.Gotham
    body.TextWrapped = true
    body.TextXAlignment = Enum.TextXAlignment.Left
    body.LayoutOrder = 2
    body.Parent = item

    if minimized and not isLocalPreview then
        unreadIndicator.Visible = true
    end
    scrollToBottom()
end

local function clearLocalMessages()
    for _, child in ipairs(messages:GetChildren()) do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end
    table.clear(shownKeys)
    table.clear(pendingLocal)
    messages.CanvasPosition = Vector2.zero
    unreadIndicator.Visible = false
end

-- FIREBASE NETWORKING
local function fetchMessages()
    local url = DB_URL .. "/" .. ROOM_NAME .. '.json?orderBy="$key"&limitToLast=30&nocache=' .. tostring(math.floor(os.clock() * 1000))
    local success, response = pcall(function()
        return game:HttpGet(url)
    end)

    if not success or not response then
        return
    end

    if response == "null" then
        if next(shownKeys) ~= nil then
            clearLocalMessages()
        end
        return
    end

    local decodeSuccess, data = pcall(function()
        return HttpService:JSONDecode(response)
    end)

    if not decodeSuccess or type(data) ~= "table" then
        return
    end

    for _, key in ipairs(sortedKeys(data)) do
        if not shownKeys[key] then
            addMessage(key, data[key], false)
        end
    end
end

local function sendMessage()
    if sending or not httpRequest then
        return
    end

    local messageText = inputBox.Text:gsub("^%s+", ""):gsub("%s+$", "")
    if messageText == "" or #messageText > MAX_MESSAGE_LENGTH then
        return
    end

    if os.clock() - lastSend < MESSAGE_COOLDOWN then
        return
    end

    lastSend = os.clock()
    sending = true
    inputBox.Text = ""

    local ts = os.time()
    local payload = {
        user = player.Name,
        display = player.DisplayName,
        text = messageText,
        time = ts
    }

    local localKey = "local_" .. tostring(os.clock())
    pendingLocal[messageText .. "_" .. tostring(ts)] = true
    addMessage(localKey, payload, true)

    task.spawn(function()
        pcall(function()
            httpRequest({
                Url = roomURL,
                Method = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = HttpService:JSONEncode(payload)
            })
        end)
        task.wait(0.3)
        fetchMessages()
        sending = false
    end)
end

-- BUTTON EVENTS
sendButton.Activated:Connect(sendMessage)

inputBox.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        sendMessage()
    end
end)

clearButton.Activated:Connect(function()
    if not httpRequest then
        return
    end
    clearButton.Text = "..."
    task.spawn(function()
        pcall(function()
            httpRequest({
                Url = roomURL,
                Method = "DELETE"
            })
        end)
        clearLocalMessages()
        if clearButton.Parent then
            clearButton.Text = "Clear"
        end
    end)
end)

minimizeButton.Activated:Connect(function()
    minimized = true
    main.Visible = false
    miniButton.Visible = true
end)

miniButton.Activated:Connect(function()
    if wasDragged() then
        return
    end
    minimized = false
    main.Visible = true
    miniButton.Visible = false
    unreadIndicator.Visible = false
    scrollToBottom()
end)

-- POLLING LOOP
task.spawn(function()
    while gui.Parent do
        fetchMessages()
        task.wait(UPDATE_INTERVAL)
    end
end)

print("[FrutyChat] Client initialized successfully!")

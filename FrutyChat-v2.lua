-- FrutyChat | FrutyHub-style UI + Firebase room chat + overhead message bubbles
-- Client-side version. For a public Roblox experience, relay messages through a
-- server Script and Roblox TextService filtering before displaying user text.

local ROOM_NAME = "fruty_private_777"
local DB_URL = "https://frutychat-default-rtdb.firebaseio.com"
local UPDATE_INTERVAL = 1.5
local MESSAGE_COOLDOWN = 0.5
local MAX_MESSAGE_LENGTH = 500
local BUBBLE_DURATION = 5

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Orange = Color3.fromRGB(255, 140, 0)
local NameOrange = Color3.fromRGB(255, 155, 40)
local Background = Color3.fromRGB(10, 4, 4)
local Panel = Color3.fromRGB(20, 14, 14)
local Card = Color3.fromRGB(29, 23, 23)
local White = Color3.new(1, 1, 1)
local roomURL = DB_URL:gsub("/+$", "") .. "/" .. ROOM_NAME .. ".json"
local httpRequest = request or http_request or (syn and syn.request)

local shownKeys = {}
local pendingLocal = {}
local lastSend = 0
local sending = false
local menuOpen = false
local minimized = false
local bubbleTokens = {}

local old = playerGui:FindFirstChild("FrutyChat")
if old then old:Destroy() end

local function New(class, parent, props)
    local obj = Instance.new(class)
    for k, v in pairs(props or {}) do obj[k] = v end
    obj.Parent = parent
    return obj
end

local function Corner(obj, radius)
    New("UICorner", obj, {CornerRadius = UDim.new(0, radius)})
end

local function Tween(obj, duration, props, style, direction)
    local t = TweenService:Create(obj, TweenInfo.new(
        duration, style or Enum.EasingStyle.Quart,
        direction or Enum.EasingDirection.Out
    ), props)
    t:Play()
    return t
end

local function Drag(target, handle)
    local active, start, origin, activeInput
    handle.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then return end
        active, start, origin, activeInput = true, input.Position, target.Position, input
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then active = false end
        end)
    end)
    UserInputService.InputChanged:Connect(function(input)
        if not active then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
            if activeInput and activeInput.UserInputType == Enum.UserInputType.Touch
            and input ~= activeInput then return end
            local delta = input.Position - start
            target.Position = UDim2.new(
                origin.X.Scale, origin.X.Offset + delta.X,
                origin.Y.Scale, origin.Y.Offset + delta.Y
            )
        end
    end)
end

local Gui = New("ScreenGui", playerGui, {
    Name = "FrutyChat", ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 2147483646
})

-- Floating opening button, matching the FrutyHub pill style.
local Open = New("TextButton", Gui, {
    Name = "OpenButton", AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(180, 44),
    BackgroundColor3 = Panel, BackgroundTransparency = 0.08,
    BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 50
})
Corner(Open, 30)
New("UIStroke", Open, {Color = Orange, Thickness = 2.35})
local moveHandle = New("TextButton", Open, {
    Size = UDim2.fromOffset(44, 44), BackgroundTransparency = 1,
    Text = "", AutoButtonColor = false, ZIndex = 51
})
-- Simple four-way move icon.
for _, spec in ipairs({
    {UDim2.fromOffset(21, 12), UDim2.fromOffset(2, 1), 0},
    {UDim2.fromOffset(21, 12), UDim2.fromOffset(2, 1), 90}
}) do
    New("Frame", moveHandle, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(22, 22),
        Size = spec[1], BackgroundColor3 = Orange, BorderSizePixel = 0,
        Rotation = spec[3], ZIndex = 52
    })
end
New("TextLabel", Open, {
    Position = UDim2.fromOffset(55, 0), Size = UDim2.new(1, -65, 1, 0),
    BackgroundTransparency = 1, Text = "FrutyChat", TextColor3 = White,
    TextSize = 17, Font = Enum.Font.GothamMedium, ZIndex = 51
})
Drag(Open, moveHandle)

-- Main window.
local Menu = New("Frame", Gui, {
    Name = "MainMenu", AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(598, 470),
    BackgroundColor3 = Background, BackgroundTransparency = 0.03,
    BorderSizePixel = 0, Visible = false, ClipsDescendants = true
})
Corner(Menu, 18)
New("UIStroke", Menu, {Color = Orange, Thickness = 2})
local Scale = New("UIScale", Menu, {Scale = 1})

local Header = New("Frame", Menu, {
    Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = Panel,
    BackgroundTransparency = 0.12, BorderSizePixel = 0
})
New("TextLabel", Header, {
    Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -130, 1, 0),
    BackgroundTransparency = 1, Text = "FrutyChat", TextColor3 = Orange,
    TextSize = 19, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left
})
local roomLabel = New("TextLabel", Header, {
    Position = UDim2.new(1, -180, 0, 0), Size = UDim2.fromOffset(112, 48),
    BackgroundTransparency = 1, Text = "ROOM • " .. ROOM_NAME,
    TextColor3 = Color3.fromRGB(170, 150, 140), TextSize = 10,
    Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Right
})
local Minimize = New("TextButton", Header, {
    Position = UDim2.new(1, -52, 0, 9), Size = UDim2.fromOffset(34, 30),
    BackgroundColor3 = Color3.fromRGB(55, 30, 15), Text = "—",
    TextColor3 = Orange, TextSize = 17, Font = Enum.Font.GothamBold,
    BorderSizePixel = 0, AutoButtonColor = false
})
Corner(Minimize, 8)
local Clear = New("TextButton", Header, {
    Position = UDim2.new(1, -94, 0, 9), Size = UDim2.fromOffset(36, 30),
    BackgroundColor3 = Color3.fromRGB(55, 30, 15), Text = "CLR",
    TextColor3 = Orange, TextSize = 10, Font = Enum.Font.GothamBold,
    BorderSizePixel = 0, AutoButtonColor = false
})
Corner(Clear, 8)

local Messages = New("ScrollingFrame", Menu, {
    Name = "Messages", Position = UDim2.fromOffset(12, 60),
    Size = UDim2.new(1, -24, 1, -122), BackgroundColor3 = Color3.fromRGB(16, 11, 11),
    BorderSizePixel = 0, ScrollBarThickness = 4,
    ScrollBarImageColor3 = Orange, AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(0, 0, 0, 0), ScrollingDirection = Enum.ScrollingDirection.Y
})
Corner(Messages, 10)
New("UIPadding", Messages, {
    PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
    PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9)
})
local List = New("UIListLayout", Messages, {
    Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder
})

local Input = New("TextBox", Menu, {
    Name = "MessageInput", Position = UDim2.new(0, 12, 1, -50),
    Size = UDim2.new(1, -68, 0, 38), BackgroundColor3 = Panel,
    BorderSizePixel = 0, Text = "", PlaceholderText = "Написать сообщение...",
    PlaceholderColor3 = Color3.fromRGB(145, 130, 120), TextColor3 = White,
    TextSize = 13, Font = Enum.Font.Gotham, ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left
})
Corner(Input, 8)
New("UIPadding", Input, {PaddingLeft = UDim.new(0, 11), PaddingRight = UDim.new(0, 8)})
local Send = New("TextButton", Menu, {
    Name = "Send", Position = UDim2.new(1, -48, 1, -50),
    Size = UDim2.fromOffset(36, 38), BackgroundColor3 = Orange,
    BorderSizePixel = 0, Text = "➤", TextColor3 = Background,
    TextSize = 17, Font = Enum.Font.GothamBold, AutoButtonColor = true
})
Corner(Send, 8)

local function FitScale()
    local view = workspace.CurrentCamera.ViewportSize
    return math.min(view.X * 0.92 / 598, view.Y * 0.86 / 470, 1)
end
Scale.Scale = FitScale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
    Scale.Scale = FitScale()
end)

local function ScrollBottom()
    task.defer(function()
        task.wait()
        local y = math.max(0, Messages.AbsoluteCanvasSize.Y - Messages.AbsoluteSize.Y)
        Tween(Messages, 0.2, {CanvasPosition = Vector2.new(0, y)})
    end)
end

-- Chat rows: own messages on the LEFT, everyone else's on the RIGHT.
local function AddMessage(key, data, localPreview)
    if shownKeys[key] or type(data) ~= "table" then return end
    shownKeys[key] = true

    local isMine = tostring(data.user or "") == player.Name
    if not localPreview and isMine then
        local sig = tostring(data.text) .. "_" .. tostring(data.time)
        if pendingLocal[sig] then
            pendingLocal[sig] = nil
            return
        end
    end

    local row = New("Frame", Messages, {
        Name = "Message_" .. key, Size = UDim2.new(1, -4, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        BorderSizePixel = 0, LayoutOrder = tonumber(data.time) or os.time()
    })
    local bubble = New("Frame", row, {
        AnchorPoint = Vector2.new(isMine and 0 or 1, 0),
        Position = UDim2.new(isMine and 0 or 1, 0, 0, 0),
        Size = UDim2.new(0.78, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = isMine and Color3.fromRGB(55, 31, 13) or Card,
        BorderSizePixel = 0
    })
    Corner(bubble, 10)
    New("UIStroke", bubble, {
        Color = isMine and Orange or Color3.fromRGB(85, 62, 48),
        Thickness = isMine and 1.1 or 0.7, Transparency = isMine and 0.15 or 0.35
    })
    New("UIPadding", bubble, {
        PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7),
        PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)
    })
    local inner = New("Frame", bubble, {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1
    })
    New("UIListLayout", inner, {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder})
    New("TextLabel", inner, {
        Size = UDim2.new(1, 0, 0, 15), BackgroundTransparency = 1,
        Text = tostring(data.display or data.user or "Unknown"),
        TextColor3 = isMine and Orange or NameOrange, TextSize = 11,
        Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = 1
    })
    New("TextLabel", inner, {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, Text = tostring(data.text or ""),
        TextColor3 = White, TextSize = 13, Font = Enum.Font.Gotham,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = 2
    })
    ScrollBottom()
end

local function ClearLocal()
    for _, child in ipairs(Messages:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    table.clear(shownKeys)
    table.clear(pendingLocal)
    Messages.CanvasPosition = Vector2.zero
end

-- One short-lived BillboardGui per sender; new messages replace that sender's bubble.
local function ShowOverhead(data)
    local sender = tostring(data.user or "")
    local text = tostring(data.text or "")
    if sender == "" or text == "" then return end

    local target
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Name == sender then target = plr break end
    end
    if not target then return end

    local character = target.Character
    local head = character and character:FindFirstChild("Head")
    if not head then return end

    local oldBubble = head:FindFirstChild("FrutyChatBubble")
    if oldBubble then oldBubble:Destroy() end

    local billboard = New("BillboardGui", head, {
        Name = "FrutyChatBubble", Adornee = head,
        Size = UDim2.fromOffset(240, 76), StudsOffset = Vector3.new(0, 2.7, 0),
        AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 90
    })
    local frame = New("Frame", billboard, {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = Panel,
        BackgroundTransparency = 0.06, BorderSizePixel = 0
    })
    Corner(frame, 12)
    New("UIStroke", frame, {Color = Orange, Thickness = 1.5})
    New("UIPadding", frame, {
        PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
        PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9)
    })
    New("TextLabel", frame, {
        Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1,
        Text = tostring(data.display or sender), TextColor3 = Orange,
        TextSize = 11, Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    })
    New("TextLabel", frame, {
        Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 1, -18),
        BackgroundTransparency = 1, Text = text, TextColor3 = White,
        TextSize = 12, Font = Enum.Font.Gotham, TextWrapped = true,
        TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top
    })

    local token = (bubbleTokens[sender] or 0) + 1
    bubbleTokens[sender] = token
    task.delay(BUBBLE_DURATION, function()
        if bubbleTokens[sender] == token and billboard.Parent then
            Tween(frame, 0.25, {BackgroundTransparency = 1})
            for _, item in ipairs(frame:GetDescendants()) do
                if item:IsA("TextLabel") then Tween(item, 0.25, {TextTransparency = 1}) end
                if item:IsA("UIStroke") then Tween(item, 0.25, {Transparency = 1}) end
            end
            task.wait(0.28)
            if billboard.Parent then billboard:Destroy() end
        end
    end)
end

local function SortedKeys(data)
    local keys = {}
    for key, value in pairs(data) do
        if type(key) == "string" and type(value) == "table" then
            table.insert(keys, key)
        end
    end
    table.sort(keys)
    return keys
end

local function FetchMessages()
    local url = roomURL .. '?orderBy="$key"&limitToLast=30&nocache=' .. tostring(math.floor(os.clock() * 1000))
    local ok, response = pcall(function() return game:HttpGet(url) end)
    if not ok or not response then return end
    if response == "null" then
        if next(shownKeys) then ClearLocal() end
        return
    end
    local decoded, data = pcall(function() return HttpService:JSONDecode(response) end)
    if not decoded or type(data) ~= "table" then return end

    for _, key in ipairs(SortedKeys(data)) do
        if not shownKeys[key] then
            AddMessage(key, data[key], false)
            ShowOverhead(data[key])
        end
    end
end

local function SendMessage()
    if sending or not httpRequest then return end
    local message = Input.Text:gsub("^%s+", ""):gsub("%s+$", "")
    if message == "" or #message > MAX_MESSAGE_LENGTH then return end
    if os.clock() - lastSend < MESSAGE_COOLDOWN then return end

    lastSend, sending = os.clock(), true
    Input.Text = ""
    local timestamp = os.time()
    local payload = {
        user = player.Name, display = player.DisplayName,
        text = message, time = timestamp
    }
    pendingLocal[message .. "_" .. tostring(timestamp)] = true
    AddMessage("local_" .. tostring(os.clock()), payload, true)
    ShowOverhead(payload)

    task.spawn(function()
        local ok = pcall(function()
            httpRequest({
                Url = roomURL, Method = "POST",
                Headers = {["Content-Type"] = "application/json"},
                Body = HttpService:JSONEncode(payload)
            })
        end)
        if not ok then
            warn("[FrutyChat] Message send failed")
        end
        task.wait(0.3)
        FetchMessages()
        sending = false
    end)
end

local function ShowMenu()
    if menuOpen then return end
    menuOpen, minimized = true, false
    Open.Visible = false
    Menu.Visible = true
    Menu.Position = UDim2.new(0.5, 0, 0.5, 35)
    Scale.Scale = FitScale() * 0.92
    Tween(Menu, 0.28, {Position = UDim2.fromScale(0.5, 0.5)})
    Tween(Scale, 0.28, {Scale = FitScale()}, Enum.EasingStyle.Back)
    ScrollBottom()
end

local function HideMenu()
    if not menuOpen then return end
    menuOpen, minimized = false, true
    Tween(Menu, 0.22, {Position = UDim2.new(0.5, 0, 0.5, 25)})
    Tween(Scale, 0.22, {Scale = FitScale() * 0.92})
    task.delay(0.23, function()
        if not menuOpen then Menu.Visible = false Open.Visible = true end
    end)
end

Open.Activated:Connect(function()
    if menuOpen then HideMenu() else ShowMenu() end
end)
Minimize.Activated:Connect(HideMenu)
Send.Activated:Connect(SendMessage)
Input.FocusLost:Connect(function(enterPressed)
    if enterPressed then SendMessage() end
end)

Clear.Activated:Connect(function()
    if not httpRequest then return end
    Clear.Text = "..."
    task.spawn(function()
        local ok, err = pcall(function()
            httpRequest({Url = roomURL, Method = "DELETE"})
        end)
        if ok then
            ClearLocal()
        else
            warn("[FrutyChat] Clear failed: " .. tostring(err))
        end
        if Clear.Parent then Clear.Text = "CLR" end
    end)
end)

task.spawn(function()
    while Gui.Parent do
        FetchMessages()
        task.wait(UPDATE_INTERVAL)
    end
end)

print("[FrutyChat] Initialized")

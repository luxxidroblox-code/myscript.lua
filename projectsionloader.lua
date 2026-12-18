local Players          = game:GetService("Players")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService       = game:GetService("RunService")
local HttpService      = game:GetService("HttpService")
local Workspace        = game:GetService("Workspace")

local LP   = Players.LocalPlayer
local genv = (type(getgenv) == "function" and getgenv()) or _G

if type(genv.__ProjectsionUI) == "table" and type(genv.__ProjectsionUI.Destroy) == "function" then
    pcall(function() genv.__ProjectsionUI:Destroy() end)
end

local Library = { Version = "1.0.0", _conns = {}, _windows = {}, _toastOrder = 0 }
genv.__ProjectsionUI = Library

local Theme = {
    Accent   = Color3.fromRGB(190, 36, 70),
    AccentHi = Color3.fromRGB(255, 104, 136),
    AccentLo = Color3.fromRGB(112, 14, 38),
    BgDeep   = Color3.fromRGB(20, 4, 10),
    Panel    = Color3.fromRGB(74, 16, 34),
    Off      = Color3.fromRGB(100, 46, 60),
    Text     = Color3.fromRGB(252, 238, 242),
    Muted    = Color3.fromRGB(206, 160, 172),
    Faint    = Color3.fromRGB(152, 106, 118),
    Good     = Color3.fromRGB(96, 226, 150),
    Bad      = Color3.fromRGB(255, 102, 114),
    Warn     = Color3.fromRGB(255, 198, 100),
}
Library.Theme = Theme

local QUINT, BACK, QUAD, LINEAR = Enum.EasingStyle.Quint, Enum.EasingStyle.Back, Enum.EasingStyle.Quad, Enum.EasingStyle.Linear
local OUT, IN = Enum.EasingDirection.Out, Enum.EasingDirection.In
local FONT, FONT_B = Enum.Font.GothamMedium, Enum.Font.GothamBold
local LEFT, RIGHT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center
local WHITE = Color3.new(1, 1, 1)
local PRESS = { [Enum.UserInputType.MouseButton1] = true, [Enum.UserInputType.Touch] = true }

local function connect(signal, fn)
    local c = signal:Connect(fn)
    Library._conns[#Library._conns + 1] = c
    return c
end

local function create(class, props, parent)
    local inst = Instance.new(class)
    if props then
        for k, v in pairs(props) do inst[k] = v end
    end
    if parent then inst.Parent = parent end
    return inst
end

local function tween(inst, time, goal, style, dir)
    local t = TweenService:Create(inst, TweenInfo.new(time, style or QUINT, dir or OUT), goal)
    t:Play()
    return t
end

local function corner(parent, r)
    return create("UICorner", { CornerRadius = UDim.new(0, r or 8) }, parent)
end

local function stroke(parent, color, transparency, thickness)
    return create("UIStroke", {
        Color = color or WHITE,
        Transparency = transparency or 0,
        Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function pad(parent, t, r, b, l)
    return create("UIPadding", {
        PaddingTop = UDim.new(0, t or 0),
        PaddingRight = UDim.new(0, r or 0),
        PaddingBottom = UDim.new(0, b or 0),
        PaddingLeft = UDim.new(0, l or 0),
    }, parent)
end

local function label(parent, props)
    local d = {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Font = FONT,
        Text = "",
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = LEFT,
        TextYAlignment = Enum.TextYAlignment.Center,
    }
    for k, v in pairs(props) do d[k] = v end
    return create("TextLabel", d, parent)
end

local function safeCall(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, err = pcall(fn, ...)
    if not ok then warn("[ProjectsionUI] callback error: " .. tostring(err)) end
end

local function randomName()
    local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local out = {}
    for i = 1, math.random(10, 18) do
        local k = math.random(1, #chars)
        out[i] = chars:sub(k, k)
    end
    return table.concat(out)
end

local function viewport()
    local cam = Workspace.CurrentCamera
    return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

local function short(v)
    v = tonumber(v) or 0
    local a = math.abs(v)
    if a >= 1e9 then return string.format("%.1fB", v / 1e9) end
    if a >= 1e6 then return string.format("%.1fM", v / 1e6) end
    if a >= 1e3 then return string.format("%.1fk", v / 1e3) end
    return string.format("%d", math.floor(v + 0.5))
end

local ICONS = {}
local ICON_ALIAS = {
    ["bar-chart-2"] = "chart",
    ["bar-chart"] = "chart",
    stats = "chart",
    link = "send",
    webhook = "send",
    settings = "gear",
    cog = "gear",
}

local function circlePts(cx, cy, r, n)
    local pts = {}
    for i = 0, n do
        local a = (i / n) * math.pi * 2
        pts[#pts + 1] = { cx + math.cos(a) * r, cy + math.sin(a) * r }
    end
    return pts
end

local function gearPts()
    local pts = {}
    local teeth = 8
    local step = (math.pi * 2) / teeth
    local profile = { { -0.32, 6.6 }, { -0.16, 9.2 }, { 0.16, 9.2 }, { 0.32, 6.6 } }
    for k = 0, teeth - 1 do
        local base = k * step
        for _, o in ipairs(profile) do
            local a = base + o[1] * step
            pts[#pts + 1] = { 12 + math.cos(a) * o[2], 12 + math.sin(a) * o[2] }
        end
    end
    pts[#pts + 1] = pts[1]
    return pts
end

ICONS.package = {
    { { 12, 3 }, { 20, 7.5 }, { 12, 12 }, { 4, 7.5 }, { 12, 3 } },
    { { 4, 7.5 }, { 4, 16.5 }, { 12, 21 }, { 20, 16.5 }, { 20, 7.5 } },
    { { 12, 12 }, { 12, 21 } },
}
ICONS.coffee = {
    { { 5, 9 }, { 5, 15 }, { 7, 19 }, { 15, 19 }, { 17, 15 }, { 17, 9 }, { 5, 9 } },
    { { 17, 10 }, { 20, 10 }, { 20, 14 }, { 17, 14 } },
    { { 9, 3 }, { 9, 6 } },
    { { 13, 3 }, { 13, 6 } },
}
ICONS.shield = {
    { { 12, 3 }, { 19, 6 }, { 19, 12 }, { 16.5, 17 }, { 12, 21 }, { 7.5, 17 }, { 5, 12 }, { 5, 6 }, { 12, 3 } },
}
ICONS.car = {
    { { 3, 15 }, { 4.5, 10 }, { 8, 7 }, { 16, 7 }, { 19.5, 10 }, { 21, 15 }, { 21, 18 }, { 3, 18 }, { 3, 15 } },
    { { 7, 10.5 }, { 17, 10.5 } },
    circlePts(7.5, 18, 2.2, 12),
    circlePts(16.5, 18, 2.2, 12),
}
ICONS.send = {
    { { 21, 3 }, { 3, 10.5 }, { 10, 13.5 }, { 13.5, 21 }, { 21, 3 } },
    { { 10, 13.5 }, { 21, 3 } },
}
ICONS.gear = { gearPts(), circlePts(12, 12, 3, 12) }
ICONS.chart = {
    { { 3, 3 }, { 3, 21 }, { 21, 21 } },
    { { 7, 16 }, { 11, 11 }, { 14.5, 14 }, { 20, 7 } },
}
ICONS.save = {
    { { 5, 3 }, { 16, 3 }, { 20, 7 }, { 20, 21 }, { 5, 21 }, { 5, 3 } },
    { { 8, 3 }, { 8, 8 }, { 15, 8 }, { 15, 3 } },
    { { 8, 21 }, { 8, 14 }, { 17, 14 }, { 17, 21 } },
}
ICONS.zap = {
    { { 13, 2 }, { 4, 14 }, { 11, 14 }, { 10, 22 }, { 20, 9 }, { 13, 9 }, { 13, 2 } },
}
ICONS.minus = { { { 6, 12 }, { 18, 12 } } }
ICONS.x = { { { 6, 6 }, { 18, 18 } }, { { 18, 6 }, { 6, 18 } } }
ICONS["chevron-down"] = { { { 6, 9 }, { 12, 15 }, { 18, 9 } } }
ICONS["chevron-up"] = { { { 6, 15 }, { 12, 9 }, { 18, 15 } } }
ICONS["arrow-up"] = { { { 12, 19 }, { 12, 5 } }, { { 6, 11 }, { 12, 5 }, { 18, 11 } } }
ICONS["arrow-down"] = { { { 12, 5 }, { 12, 19 } }, { { 6, 13 }, { 12, 19 }, { 18, 13 } } }
ICONS.check = { { { 5, 12 }, { 10, 17 }, { 19, 7 } } }
ICONS.play = { { { 8, 4.5 }, { 19.5, 12 }, { 8, 19.5 }, { 8, 4.5 } } }
ICONS.user = {
    circlePts(12, 8, 3.6, 12),
    { { 4.5, 21 }, { 5.5, 17 }, { 9, 14.5 }, { 15, 14.5 }, { 18.5, 17 }, { 19.5, 21 } },
}
ICONS["trending-up"] = {
    { { 3, 17 }, { 9, 11 }, { 13, 15 }, { 21, 7 } },
    { { 15, 7 }, { 21, 7 }, { 21, 13 } },
}
ICONS.eye = {
    { { 2, 12 }, { 5, 8.5 }, { 8.5, 6 }, { 12, 5 }, { 15.5, 6 }, { 19, 8.5 }, { 22, 12 }, { 19, 15.5 }, { 15.5, 18 }, { 12, 19 }, { 8.5, 18 }, { 5, 15.5 }, { 2, 12 } },
    circlePts(12, 12, 3.2, 12),
}
ICONS["eye-off"] = {
    { { 3, 10 }, { 6, 13.5 }, { 9, 15.8 }, { 12, 16.6 }, { 15, 15.8 }, { 18, 13.5 }, { 21, 10 } },
    { { 6, 13.5 }, { 4.2, 16.5 } },
    { { 12, 16.6 }, { 12, 19.8 } },
    { { 18, 13.5 }, { 19.8, 16.5 } },
}
ICONS.dot = { circlePts(12, 12, 4, 10) }

local function makeIcon(parent, name, size, color)
    name = ICON_ALIAS[name] or name
    local def = ICONS[name] or ICONS.dot
    local scale = size / 24
    local thick = math.max(1.5, 2 * scale)
    local root = create("Frame", {
        Size = UDim2.fromOffset(size, size),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, parent)
    local segs = {}
    for _, poly in ipairs(def) do
        for i = 1, #poly - 1 do
            local a, b = poly[i], poly[i + 1]
            local dx, dy = (b[1] - a[1]) * scale, (b[2] - a[2]) * scale
            local len = math.sqrt(dx * dx + dy * dy)
            if len > 0.05 then
                local s = create("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromOffset((a[1] + b[1]) * 0.5 * scale, (a[2] + b[2]) * 0.5 * scale),
                    Size = UDim2.fromOffset(len + thick * 0.25, thick),
                    Rotation = math.deg(math.atan2(dy, dx)),
                    BackgroundColor3 = color,
                    BorderSizePixel = 0,
                }, root)
                create("UICorner", { CornerRadius = UDim.new(0.5, 0) }, s)
                segs[#segs + 1] = s
            end
        end
    end
    local icon = { Root = root }
    function icon:SetColor(c)
        for _, s in ipairs(segs) do s.BackgroundColor3 = c end
    end
    function icon:Tween(c, t)
        for _, s in ipairs(segs) do tween(s, t or 0.2, { BackgroundColor3 = c }) end
    end
    return icon
end

local DragState = { fn = nil, endFn = nil, token = nil }
local dragToken = 0

local function finishDrag(token)
    if DragState.token ~= token then return end
    local e = DragState.endFn
    DragState.fn, DragState.endFn, DragState.token = nil, nil, nil
    if e then pcall(e) end
end

local function beginDrag(moveFn, input, endFn)
    dragToken = dragToken + 1
    local token = dragToken
    DragState.fn, DragState.endFn, DragState.token = moveFn, endFn, token
    local c
    c = input.Changed:Connect(function()
        if input.UserInputState == Enum.UserInputState.End then
            if c then c:Disconnect() end
            finishDrag(token)
        end
    end)
end

connect(UserInputService.InputChanged, function(input)
    local fn = DragState.fn
    if fn and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        fn(input)
    end
end)

connect(UserInputService.InputEnded, function(input)
    if PRESS[input.UserInputType] and DragState.token then finishDrag(DragState.token) end
end)

local function ensureGui()
    if Library._gui and Library._gui.Parent then return Library._gui end
    local gui = create("ScreenGui", {
        Name = randomName(),
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 9999,
    })
    if type(syn) == "table" and type(syn.protect_gui) == "function" then pcall(syn.protect_gui, gui) end
    local mounted = false
    if type(gethui) == "function" then
        mounted = pcall(function() gui.Parent = gethui() end) and gui.Parent ~= nil
    end
    if not mounted then
        mounted = pcall(function() gui.Parent = game:GetService("CoreGui") end) and gui.Parent ~= nil
    end
    if not mounted then gui.Parent = LP:WaitForChild("PlayerGui") end
    Library._gui = gui
    return gui
end

local function ensureToasts()
    local gui = ensureGui()
    if Library._toasts and Library._toasts.Parent then return Library._toasts end
    local holder = create("Frame", {
        Name = "Toasts",
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 16, 1, -16),
        Size = UDim2.new(0, 290, 1, -32),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 100,
    }, gui)
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Bottom,
        Padding = UDim.new(0, 8),
    }, holder)
    Library._toasts = holder
    return holder
end

function Library:Notify(cfg)
    if type(cfg) ~= "table" then cfg = { Title = tostring(cfg) } end
    local holder = ensureToasts()
    local kinds = { success = Theme.Good, error = Theme.Bad, warning = Theme.Warn, info = Theme.AccentHi }
    local color = kinds[cfg.Type or "info"] or Theme.AccentHi
    local duration = tonumber(cfg.Duration) or 4
    Library._toastOrder = Library._toastOrder + 1

    local wrap = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        LayoutOrder = Library._toastOrder,
    }, holder)

    local toast = create("CanvasGroup", {
        Position = UDim2.new(-1.15, 0, 0, 0),
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.BgDeep,
        BackgroundTransparency = 0.1,
        BorderSizePixel = 0,
        GroupTransparency = 1,
    }, wrap)
    corner(toast, 12)
    stroke(toast, color, 0.7, 1)

    local dot = create("Frame", {
        Position = UDim2.fromOffset(12, 15),
        Size = UDim2.fromOffset(8, 8),
        BackgroundColor3 = color,
        BorderSizePixel = 0,
    }, toast)
    corner(dot, 4)

    local inner = create("Frame", {
        Position = UDim2.fromOffset(28, 0),
        Size = UDim2.new(1, -28, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, toast)
    pad(inner, 10, 12, 8, 0)
    create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, inner)
    label(inner, { Text = tostring(cfg.Title or "Notice"), Font = FONT_B, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 1 })
    if cfg.Content and cfg.Content ~= "" then
        label(inner, {
            Text = tostring(cfg.Content),
            TextSize = 12,
            TextColor3 = Theme.Muted,
            TextWrapped = true,
            TextYAlignment = Enum.TextYAlignment.Top,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = 2,
        })
    end
    local track = create("Frame", {
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = color,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        LayoutOrder = 3,
    }, inner)

    tween(toast, 0.45, { Position = UDim2.new(0, 0, 0, 0), GroupTransparency = 0 }, QUINT, OUT)
    tween(track, duration, { Size = UDim2.new(0, 0, 0, 2) }, LINEAR, OUT)
    task.delay(duration, function()
        if not toast.Parent then return end
        tween(toast, 0.35, { Position = UDim2.new(-1.15, 0, 0, 0), GroupTransparency = 1 }, QUINT, IN)
        task.delay(0.4, function()
            if wrap.Parent then wrap:Destroy() end
        end)
    end)
end

local ConfigManager = {}
ConfigManager.__index = ConfigManager

local function fsReady()
    return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
end

local function ensureFolder(path)
    if type(isfolder) == "function" and type(makefolder) == "function" then
        if not isfolder(path) then makefolder(path) end
    end
end

local function cleanName(name)
    return (tostring(name):gsub("[^%w_%-]", "_"))
end

function ConfigManager.new(folder)
    return setmetatable({ Folder = folder, Known = {} }, ConfigManager)
end

function ConfigManager:_dir()
    return self.Folder .. "/config"
end

function ConfigManager:_path(name)
    return self:_dir() .. "/" .. cleanName(name) .. ".json"
end

function ConfigManager:CreateConfig(name)
    local manager = self
    local cfg = { Name = cleanName(name), Elements = {} }
    manager.Known[cfg.Name] = true

    function cfg:Register(flag, element)
        self.Elements[flag] = element
        return element
    end

    function cfg:Exists()
        return fsReady() and isfile(manager:_path(self.Name)) or false
    end

    function cfg:Save()
        if not fsReady() then error("filesystem functions are not available in this executor", 0) end
        local data = {}
        for flag, el in pairs(self.Elements) do
            local ok, v = pcall(function() return el:Get() end)
            if ok and v ~= nil then data[flag] = v end
        end
        ensureFolder(manager.Folder)
        ensureFolder(manager:_dir())
        writefile(manager:_path(self.Name), HttpService:JSONEncode(data))
        return true
    end

    function cfg:Load()
        if not fsReady() then error("filesystem functions are not available in this executor", 0) end
        local path = manager:_path(self.Name)
        if not isfile(path) then error("config file not found", 0) end
        local data = HttpService:JSONDecode(readfile(path))
        for flag, v in pairs(data) do
            local el = self.Elements[flag]
            if el then pcall(function() el:Set(v) end) end
        end
        return true
    end

    return cfg
end

function ConfigManager:AllConfigs()
    local names, seen = {}, {}
    if type(listfiles) == "function" then
        local ok, files = pcall(listfiles, self:_dir())
        if ok and type(files) == "table" then
            for _, f in ipairs(files) do
                local n = tostring(f):match("([^/\\]+)%.json$")
                if n and not seen[n] then
                    seen[n] = true
                    names[#names + 1] = n
                end
            end
        end
    end
    if fsReady() then
        for n in pairs(self.Known) do
            if not seen[n] and isfile(self:_path(n)) then
                seen[n] = true
                names[#names + 1] = n
            end
        end
    end
    return names
end

local TabMethods = {}

local function addCard(tab, height)
    tab._order = tab._order + 1
    local card = create("Frame", {
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
        LayoutOrder = tab._order,
    }, tab.Page)
    corner(card, 10)
    local st = stroke(card, WHITE, 0.93, 1)
    return card, st
end

local function hoverable(hit, card, st)
    hit.MouseEnter:Connect(function()
        tween(card, 0.18, { BackgroundTransparency = 0.3 })
        tween(st, 0.18, { Transparency = 0.78 })
    end)
    hit.MouseLeave:Connect(function()
        tween(card, 0.18, { BackgroundTransparency = 0.45 })
        tween(st, 0.18, { Transparency = 0.93 })
    end)
end

local function hitButton(parent, props)
    local d = {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 3,
    }
    if props then
        for k, v in pairs(props) do d[k] = v end
    end
    return create("TextButton", d, parent)
end

function TabMethods:Toggle(cfg)
    cfg = cfg or {}
    local value = (cfg.Default == true) or (cfg.Value == true)
    local hasDesc = cfg.Desc ~= nil and cfg.Desc ~= ""
    local card, st = addCard(self, hasDesc and 58 or 44)
    label(card, {
        Text = tostring(cfg.Title or "Toggle"),
        Position = UDim2.fromOffset(14, hasDesc and 9 or 0),
        Size = UDim2.new(1, -80, 0, hasDesc and 20 or 44),
    })
    if hasDesc then
        label(card, {
            Text = tostring(cfg.Desc),
            Position = UDim2.fromOffset(14, 29),
            Size = UDim2.new(1, -80, 0, 16),
            TextSize = 11,
            TextColor3 = Theme.Faint,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
    end
    local track = create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.fromOffset(42, 22),
        BackgroundColor3 = Theme.Off,
        BorderSizePixel = 0,
    }, card)
    corner(track, 11)
    local knob = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 3, 0.5, 0),
        Size = UDim2.fromOffset(16, 16),
        BackgroundColor3 = WHITE,
        BorderSizePixel = 0,
    }, track)
    corner(knob, 8)
    local hit = hitButton(card)
    hoverable(hit, card, st)

    local element = { Type = "Toggle" }
    local function render(animate)
        local color = value and Theme.Accent or Theme.Off
        local pos = value and UDim2.new(0, 23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
        if animate then
            tween(track, 0.22, { BackgroundColor3 = color })
            tween(knob, 0.28, { Position = pos }, BACK, OUT)
        else
            track.BackgroundColor3 = color
            knob.Position = pos
        end
    end
    function element:Set(v, silent)
        v = v and true or false
        if v == value then return end
        value = v
        render(true)
        if not silent then safeCall(cfg.Callback, value) end
    end
    function element:Get() return value end
    hit.Activated:Connect(function() element:Set(not value) end)
    render(false)
    return element
end

function TabMethods:Slider(cfg)
    cfg = cfg or {}
    local vc = type(cfg.Value) == "table" and cfg.Value or {}
    local min = vc.Min or cfg.Min or 0
    local max = vc.Max or cfg.Max or 100
    local inc = cfg.Increment or 1
    if inc <= 0 then inc = 1 end
    local dec = 0
    local frac = tostring(inc):match("%.(%d+)")
    if frac then dec = #frac end
    local function fmt(v)
        if dec > 0 then return string.format("%." .. dec .. "f", v) end
        return tostring(math.floor(v + 0.5))
    end
    local function snap(v)
        v = min + math.floor((v - min) / inc + 0.5) * inc
        v = math.clamp(v, min, max)
        return tonumber(string.format("%." .. dec .. "f", v))
    end
    local value = snap(vc.Default or cfg.Default or min)

    local card, st = addCard(self, 58)
    label(card, {
        Text = tostring(cfg.Title or "Slider"),
        Position = UDim2.fromOffset(14, 8),
        Size = UDim2.new(1, -100, 0, 18),
    })
    local valueLbl = label(card, {
        Text = fmt(value),
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -14, 0, 8),
        Size = UDim2.fromOffset(80, 18),
        TextXAlignment = RIGHT,
        Font = FONT_B,
        TextColor3 = Theme.AccentHi,
    })
    local track = create("Frame", {
        Position = UDim2.new(0, 14, 0, 39),
        Size = UDim2.new(1, -28, 0, 6),
        BackgroundColor3 = Theme.Off,
        BorderSizePixel = 0,
    }, card)
    corner(track, 3)
    local fill = create("Frame", {
        Size = UDim2.fromScale(0, 1),
        BackgroundColor3 = WHITE,
        BorderSizePixel = 0,
    }, track)
    corner(fill, 3)
    create("UIGradient", { Color = ColorSequence.new(Theme.AccentLo, Theme.AccentHi) }, fill)
    local knob = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = WHITE,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, track)
    corner(knob, 7)
    stroke(knob, Theme.Accent, 0, 2)
    local hit = hitButton(card, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 1, -24) })

    local element = { Type = "Slider" }
    local function render(animate)
        local alpha = (max > min) and ((value - min) / (max - min)) or 0
        valueLbl.Text = fmt(value)
        if animate then
            tween(fill, 0.08, { Size = UDim2.fromScale(alpha, 1) }, LINEAR, OUT)
            tween(knob, 0.08, { Position = UDim2.new(alpha, 0, 0.5, 0) }, LINEAR, OUT)
        else
            fill.Size = UDim2.fromScale(alpha, 1)
            knob.Position = UDim2.new(alpha, 0, 0.5, 0)
        end
    end
    function element:Set(v, silent)
        v = snap(tonumber(v) or min)
        if v == value then return end
        value = v
        render(true)
        if not silent then safeCall(cfg.Callback, value) end
    end
    function element:Get() return value end

    local function fromX(x)
        local w = track.AbsoluteSize.X
        if w <= 0 then return end
        local alpha = math.clamp((x - track.AbsolutePosition.X) / w, 0, 1)
        element:Set(min + (max - min) * alpha)
    end
    hit.InputBegan:Connect(function(input)
        if PRESS[input.UserInputType] then
            self.Page.ScrollingEnabled = false
            fromX(input.Position.X)
            beginDrag(function(i) fromX(i.Position.X) end, input, function()
                self.Page.ScrollingEnabled = true
            end)
        end
    end)
    hit.MouseEnter:Connect(function() tween(st, 0.18, { Transparency = 0.78 }) end)
    hit.MouseLeave:Connect(function() tween(st, 0.18, { Transparency = 0.93 }) end)
    render(false)
    return element
end

function TabMethods:Dropdown(cfg)
    cfg = cfg or {}
    local values = cfg.Values or {}
    local value = cfg.Default
    if value == nil then value = values[1] end
    local HEAD, ROW = 44, 30
    local open, listH = false, 0
    local element = { Type = "Dropdown" }

    local card, st = addCard(self, HEAD)
    card.ClipsDescendants = true
    label(card, {
        Text = tostring(cfg.Title or "Dropdown"),
        Position = UDim2.fromOffset(14, 0),
        Size = UDim2.new(0.5, -14, 0, HEAD),
    })
    local current = label(card, {
        Text = tostring(value == nil and "-" or value),
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -40, 0, 0),
        Size = UDim2.new(0.5, -40, 0, HEAD),
        TextXAlignment = RIGHT,
        TextColor3 = Theme.AccentHi,
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local chevron = makeIcon(card, "chevron-down", 14, Theme.Muted)
    chevron.Root.AnchorPoint = Vector2.new(0.5, 0.5)
    chevron.Root.Position = UDim2.new(1, -22, 0, HEAD / 2)
    local hit = hitButton(card, { Size = UDim2.new(1, 0, 0, HEAD) })
    hoverable(hit, card, st)

    local listFrame = create("ScrollingFrame", {
        Position = UDim2.fromOffset(8, HEAD),
        Size = UDim2.new(1, -16, 0, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Theme.AccentHi,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ZIndex = 2,
    }, card)
    create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, listFrame)

    local items = {}
    local function paint()
        for v, b in pairs(items) do
            local sel = (v == value)
            b.BackgroundTransparency = sel and 0.55 or 1
            b.TextColor3 = sel and Theme.Text or Theme.Muted
        end
    end
    local function setOpen(state)
        open = state
        tween(card, 0.32, { Size = UDim2.new(1, 0, 0, state and (HEAD + listH + 10) or HEAD) }, QUINT, OUT)
        tween(chevron.Root, 0.32, { Rotation = state and 180 or 0 }, QUINT, OUT)
    end
    local function rebuild()
        for _, b in pairs(items) do b:Destroy() end
        items = {}
        for i, v in ipairs(values) do
            local b = create("TextButton", {
                Size = UDim2.new(1, 0, 0, ROW),
                BackgroundColor3 = Theme.Accent,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = tostring(v),
                Font = FONT,
                TextSize = 12,
                TextColor3 = Theme.Muted,
                TextXAlignment = LEFT,
                AutoButtonColor = false,
                LayoutOrder = i,
            }, listFrame)
            corner(b, 8)
            pad(b, 0, 8, 0, 10)
            b.Activated:Connect(function()
                element:Set(v)
                setOpen(false)
            end)
            items[v] = b
        end
        listH = math.min(#values, 5) * (ROW + 2)
        listFrame.Size = UDim2.new(1, -16, 0, listH)
        paint()
        if open then card.Size = UDim2.new(1, 0, 0, HEAD + listH + 10) end
    end

    function element:Set(v, silent)
        local found = false
        for _, x in ipairs(values) do
            if x == v then found = true break end
        end
        if not found then return end
        value = v
        current.Text = tostring(v)
        paint()
        if not silent then safeCall(cfg.Callback, value) end
    end
    function element:Get() return value end
    function element:Refresh(newValues, default)
        values = newValues or {}
        local keep = false
        for _, x in ipairs(values) do
            if x == value then keep = true break end
        end
        if default ~= nil then
            value = default
        elseif not keep then
            value = values[1]
        end
        current.Text = tostring(value == nil and "-" or value)
        rebuild()
    end
    function element:Close() setOpen(false) end

    hit.Activated:Connect(function() setOpen(not open) end)
    rebuild()
    return element
end

function TabMethods:Input(cfg)
    cfg = cfg or {}
    local value = tostring(cfg.Default or cfg.Value or "")
    local card = addCard(self, 44)
    label(card, {
        Text = tostring(cfg.Title or "Input"),
        Position = UDim2.fromOffset(14, 0),
        Size = UDim2.new(0.38, -14, 1, 0),
    })
    local box = create("TextBox", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.new(0.62, -14, 0, 28),
        BackgroundColor3 = Theme.BgDeep,
        BackgroundTransparency = 0.3,
        BorderSizePixel = 0,
        Text = value,
        PlaceholderText = tostring(cfg.Placeholder or "type here"),
        PlaceholderColor3 = Theme.Faint,
        TextColor3 = Theme.Text,
        Font = FONT,
        TextSize = 12,
        TextXAlignment = LEFT,
        ClearTextOnFocus = false,
        ClipsDescendants = true,
        ZIndex = 3,
    }, card)
    corner(box, 7)
    pad(box, 0, 8, 0, 8)
    local bst = stroke(box, WHITE, 0.9, 1)
    box.Focused:Connect(function()
        tween(bst, 0.15, { Transparency = 0.2, Color = Theme.AccentHi })
    end)
    box.FocusLost:Connect(function()
        tween(bst, 0.15, { Transparency = 0.9, Color = WHITE })
        if box.Text ~= value then
            value = box.Text
            safeCall(cfg.Callback, value)
        end
    end)
    local element = { Type = "Input" }
    function element:Set(v, silent)
        v = tostring(v or "")
        box.Text = v
        if v ~= value then
            value = v
            if not silent then safeCall(cfg.Callback, value) end
        end
    end
    function element:Get() return value end
    return element
end

function TabMethods:Button(cfg)
    cfg = cfg or {}
    local card, st = addCard(self, 42)
    local title = label(card, {
        Text = tostring(cfg.Title or "Button"),
        Position = UDim2.fromOffset(14, 0),
        Size = UDim2.new(1, -56, 1, 0),
    })
    local icon = makeIcon(card, cfg.Icon or "play", 14, Theme.AccentHi)
    icon.Root.AnchorPoint = Vector2.new(1, 0.5)
    icon.Root.Position = UDim2.new(1, -16, 0.5, 0)
    local hit = hitButton(card)
    hoverable(hit, card, st)
    hit.Activated:Connect(function()
        tween(card, 0.08, { BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.2 })
        task.delay(0.12, function()
            tween(card, 0.35, { BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.45 })
        end)
        task.spawn(safeCall, cfg.Callback)
    end)
    local element = { Type = "Button" }
    function element:SetTitle(t) title.Text = tostring(t) end
    return element
end

function TabMethods:Paragraph(cfg)
    cfg = cfg or {}
    local card = addCard(self, 0)
    card.Size = UDim2.new(1, 0, 0, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    pad(card, 10, 14, 12, 14)
    create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, card)
    local titleLbl = label(card, {
        Text = tostring(cfg.Title or ""),
        Font = FONT_B,
        Size = UDim2.new(1, 0, 0, 18),
        LayoutOrder = 1,
    })
    local hasDesc = cfg.Desc ~= nil and cfg.Desc ~= ""
    local descLbl = label(card, {
        Text = tostring(cfg.Desc or ""),
        TextSize = 12,
        TextColor3 = Theme.Muted,
        TextWrapped = true,
        TextYAlignment = Enum.TextYAlignment.Top,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 2,
        Visible = hasDesc,
    })
    local element = { Type = "Paragraph" }
    function element:SetTitle(t) titleLbl.Text = tostring(t) end
    function element:SetDesc(t)
        t = tostring(t or "")
        descLbl.Text = t
        descLbl.Visible = (t ~= "")
    end
    function element:Get() return descLbl.Text end
    return element
end

function TabMethods:Label(cfg)
    if type(cfg) ~= "table" then cfg = { Title = tostring(cfg) } end
    return self:Paragraph({ Title = cfg.Title, Desc = cfg.Desc })
end

function TabMethods:Section(cfg)
    local title = type(cfg) == "table" and tostring(cfg.Title or "") or tostring(cfg or "")
    self._order = self._order + 1
    local holder = create("Frame", {
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        LayoutOrder = self._order,
    }, self.Page)
    local text = label(holder, {
        Text = title,
        Font = FONT_B,
        TextSize = 12,
        TextColor3 = Theme.AccentHi,
        Position = UDim2.fromOffset(4, 0),
        Size = UDim2.new(1, -8, 0, 20),
    })
    local line = create("Frame", {
        Position = UDim2.fromOffset(4, 23),
        Size = UDim2.new(1, -8, 0, 1),
        BackgroundColor3 = WHITE,
        BorderSizePixel = 0,
    }, holder)
    create("UIGradient", {
        Color = ColorSequence.new(Theme.AccentHi, Theme.AccentLo),
        Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
    }, line)
    local element = { Type = "Section" }
    function element:SetTitle(t) text.Text = tostring(t) end
    return element
end

function TabMethods:Chart(cfg)
    cfg = cfg or {}
    local maxPoints = math.max(8, tonumber(cfg.MaxPoints) or 36)
    local plotH = tonumber(cfg.Height) or 150
    local fmt = cfg.Format or short
    local axisFmt = cfg.AxisFormat or short
    local padTop, padBot = 10, 8
    local usableH = plotH - padTop - padBot

    local data = {}
    local targetMax, dispMax, shiftSteps = 1, 1, 0
    local refValue = nil
    local anim = nil

    local card = addCard(self, 62 + plotH + 10)
    label(card, {
        Text = tostring(cfg.Title or "Chart"),
        Position = UDim2.fromOffset(14, 10),
        Size = UDim2.new(0.6, 0, 0, 14),
        TextSize = 11,
        TextColor3 = Theme.Muted,
    })
    local valueLbl = label(card, {
        Text = "—",
        Font = FONT_B,
        TextSize = 21,
        Position = UDim2.fromOffset(14, 26),
        Size = UDim2.new(0.64, 0, 0, 28),
    })

    local pill = create("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -14, 0, 14),
        Size = UDim2.fromOffset(0, 24),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Muted,
        BackgroundTransparency = 0.85,
        BorderSizePixel = 0,
        Visible = false,
    }, card)
    corner(pill, 12)
    pad(pill, 0, 10, 0, 8)
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
    }, pill)
    local iconUp = makeIcon(pill, "arrow-up", 12, Theme.Good)
    local iconDown = makeIcon(pill, "arrow-down", 12, Theme.Bad)
    local iconFlat = makeIcon(pill, "minus", 12, Theme.Muted)
    iconUp.Root.LayoutOrder, iconDown.Root.LayoutOrder, iconFlat.Root.LayoutOrder = 1, 1, 1
    local pctLbl = label(pill, {
        Text = "+0.0%",
        Font = FONT_B,
        TextSize = 12,
        Size = UDim2.fromOffset(0, 24),
        AutomaticSize = Enum.AutomaticSize.X,
        LayoutOrder = 2,
    })

    local plotWrap = create("Frame", {
        Position = UDim2.fromOffset(14, 62),
        Size = UDim2.new(1, -28, 0, plotH),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, card)
    local axis = {}
    for i = 1, 3 do
        local y = padTop + usableH * ((i - 1) / 2)
        axis[i] = label(plotWrap, {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.fromOffset(0, y),
            Size = UDim2.fromOffset(40, 12),
            TextSize = 10,
            TextColor3 = Theme.Faint,
        })
    end
    local plot = create("Frame", {
        Position = UDim2.fromOffset(44, 0),
        Size = UDim2.new(1, -44, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, plotWrap)
    for i = 1, 3 do
        local y = padTop + usableH * ((i - 1) / 2)
        create("Frame", {
            Position = UDim2.fromOffset(0, math.floor(y)),
            Size = UDim2.new(1, 0, 0, 1),
            BackgroundColor3 = WHITE,
            BackgroundTransparency = 0.93,
            BorderSizePixel = 0,
        }, plot)
    end
    local emptyLbl = label(plot, {
        Text = "Collecting data...",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, 0, 0, 16),
        TextSize = 12,
        TextColor3 = Theme.Faint,
        TextXAlignment = CENTER,
    })
    local refLine = create("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Warn,
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
        ZIndex = 2,
        Visible = false,
    }, plot)
    local refTag = label(plot, {
        AnchorPoint = Vector2.new(1, 0),
        Size = UDim2.fromOffset(90, 12),
        TextSize = 10,
        TextColor3 = Theme.Warn,
        TextXAlignment = RIGHT,
        ZIndex = 6,
        Visible = false,
    })
    local halo = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(9, 9),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 4,
        Visible = false,
    }, plot)
    corner(halo, 20)
    local haloStroke = stroke(halo, Theme.AccentHi, 0.3, 2)
    local dot = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(9, 9),
        BackgroundColor3 = Theme.AccentHi,
        BorderSizePixel = 0,
        ZIndex = 5,
        Visible = false,
    }, plot)
    corner(dot, 5)
    stroke(dot, WHITE, 0.2, 1.5)
    TweenService:Create(halo, TweenInfo.new(1.4, QUAD, OUT, -1, false, 0), { Size = UDim2.fromOffset(28, 28) }):Play()
    TweenService:Create(haloStroke, TweenInfo.new(1.4, QUAD, OUT, -1, false, 0), { Transparency = 1 }):Play()

    local lineSegs, bars = {}, {}
    local function seg(i)
        local s = lineSegs[i]
        if not s then
            s = create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                BorderSizePixel = 0,
                ZIndex = 3,
            }, plot)
            corner(s, 2)
            lineSegs[i] = s
        end
        return s
    end
    local function bar(i)
        local b = bars[i]
        if not b then
            b = create("Frame", {
                BackgroundColor3 = Theme.AccentHi,
                BorderSizePixel = 0,
                ZIndex = 2,
            }, plot)
            create("UIGradient", {
                Rotation = 90,
                Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(1, 1) }),
            }, b)
            bars[i] = b
        end
        return b
    end

    local function render()
        local W = plot.AbsoluteSize.X
        if W < 20 then return end
        local n = #data
        emptyLbl.Visible = n < 2
        if n == 0 then
            for _, s in ipairs(lineSegs) do s.Visible = false end
            for _, b in ipairs(bars) do b.Visible = false end
            dot.Visible, halo.Visible, refLine.Visible, refTag.Visible = false, false, false, false
            return
        end
        local step = (W - 14) / (maxPoints - 1)
        local top = math.max(dispMax, 1e-9)
        local S = (n <= 24 and 3) or (n <= 40 and 2) or 1
        local pts = {}
        for i = 1, n do
            local x = (W - 8) - (n - i) * step + shiftSteps * step
            local frac = math.clamp(data[i] / top, 0, 1)
            pts[i] = { x, padTop + usableH * (1 - frac) }
        end
        local sub = {}
        if n == 1 then
            sub[1] = { pts[1][1], pts[1][2], 0 }
        else
            for i = 1, n - 1 do
                local a, b = pts[i], pts[i + 1]
                local dirv = (data[i + 1] > data[i] and 1) or (data[i + 1] < data[i] and -1) or 0
                for k = 0, S - 1 do
                    local t = k / S
                    local e = (1 - math.cos(t * math.pi)) * 0.5
                    sub[#sub + 1] = { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * e, dirv }
                end
            end
            sub[#sub + 1] = { pts[n][1], pts[n][2], 0 }
        end
        local count = #sub
        for j = 1, count - 1 do
            local p, q = sub[j], sub[j + 1]
            local dx, dy = q[1] - p[1], q[2] - p[2]
            local s = seg(j)
            s.Visible = true
            s.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 1.5, 2.5)
            s.Position = UDim2.fromOffset((p[1] + q[1]) * 0.5, (p[2] + q[2]) * 0.5)
            s.Rotation = math.deg(math.atan2(dy, dx))
            s.BackgroundColor3 = (p[3] > 0 and Theme.Good) or (p[3] < 0 and Theme.Bad) or Theme.AccentHi
        end
        for j = count, #lineSegs do lineSegs[j].Visible = false end
        local bw = math.max(2, step / S + 1)
        for j = 1, count do
            local p = sub[j]
            local b = bar(j)
            b.Visible = true
            b.Position = UDim2.fromOffset(p[1] - bw * 0.5, p[2])
            b.Size = UDim2.fromOffset(bw, math.max(1, plotH - p[2]))
        end
        for j = count + 1, #bars do bars[j].Visible = false end

        local last = pts[n]
        local lastDir = 0
        if n >= 2 then
            lastDir = (data[n] > data[n - 1] and 1) or (data[n] < data[n - 1] and -1) or 0
        end
        local c = (lastDir > 0 and Theme.Good) or (lastDir < 0 and Theme.Bad) or Theme.AccentHi
        dot.Visible, halo.Visible = true, true
        dot.Position = UDim2.fromOffset(last[1], last[2])
        halo.Position = dot.Position
        dot.BackgroundColor3 = c
        haloStroke.Color = c

        if refValue then
            local ry = padTop + usableH * (1 - math.clamp(refValue / top, 0, 1))
            refLine.Visible, refTag.Visible = true, true
            refLine.Position = UDim2.fromOffset(0, math.floor(ry))
            refTag.Position = UDim2.new(1, -4, 0, math.floor(ry) - 13)
            refTag.Text = "avg " .. axisFmt(refValue)
        else
            refLine.Visible, refTag.Visible = false, false
        end
    end

    local function updateAxis()
        axis[1].Text = axisFmt(targetMax)
        axis[2].Text = axisFmt(targetMax / 2)
        axis[3].Text = axisFmt(0)
    end

    local function updateHeader()
        local n = #data
        local cur = data[n]
        valueLbl.Text = cur and fmt(cur) or "—"
        local pct, state = 0, 0
        if n >= 2 then
            local prev = data[n - 1]
            if prev > 0 then
                pct = (cur - prev) / prev * 100
            elseif cur > 0 then
                pct = 100
            end
            if pct > 0.05 then state = 1 elseif pct < -0.05 then state = -1 end
        end
        local col = (state > 0 and Theme.Good) or (state < 0 and Theme.Bad) or Theme.Muted
        pill.Visible = n >= 2
        iconUp.Root.Visible = state > 0
        iconDown.Root.Visible = state < 0
        iconFlat.Root.Visible = state == 0
        pctLbl.Text = string.format("%s%.1f%%", pct >= 0 and "+" or "", pct)
        pctLbl.TextColor3 = col
        tween(pill, 0.3, { BackgroundColor3 = col })
    end

    local function startAnim()
        if anim then return end
        local acc = 0
        anim = RunService.RenderStepped:Connect(function(dt)
            acc = acc + dt
            if acc < 1 / 30 then return end
            local d = acc
            acc = 0
            shiftSteps = shiftSteps * math.max(0, 1 - d * 8)
            dispMax = dispMax + (targetMax - dispMax) * math.min(1, d * 6)
            local done = shiftSteps < 0.01 and math.abs(dispMax - targetMax) <= targetMax * 0.004
            if done then
                shiftSteps = 0
                dispMax = targetMax
            end
            render()
            if done and anim then
                anim:Disconnect()
                anim = nil
            end
        end)
    end

    local function retarget()
        local m = 0
        for _, x in ipairs(data) do
            if x > m then m = x end
        end
        local nm = math.max(m * 1.25, 1)
        if refValue and refValue * 1.1 > nm then nm = refValue * 1.1 end
        targetMax = nm
    end

    local chart = { Type = "Chart" }
    function chart:Push(v)
        v = tonumber(v) or 0
        if v < 0 then v = 0 end
        data[#data + 1] = v
        if #data > maxPoints then table.remove(data, 1) end
        retarget()
        if #data == 1 then dispMax = targetMax end
        if #data > 1 then shiftSteps = 1 end
        updateHeader()
        updateAxis()
        startAnim()
    end
    function chart:SetReference(v)
        refValue = tonumber(v)
        retarget()
        updateAxis()
        startAnim()
    end
    function chart:Clear()
        data = {}
        targetMax, dispMax, shiftSteps = 1, 1, 0
        updateHeader()
        updateAxis()
        render()
    end
    function chart:Get() return data[#data] end

    plot:GetPropertyChangedSignal("AbsoluteSize"):Connect(render)
    updateAxis()
    updateHeader()
    task.defer(render)
    return chart
end

function Library:CreateWindow(cfg)
    cfg = cfg or {}
    local gui = ensureGui()
    local vp = viewport()

    local reqW, reqH = 640, 420
    if typeof(cfg.Size) == "UDim2" then
        if cfg.Size.X.Offset > 0 then reqW = cfg.Size.X.Offset end
        if cfg.Size.Y.Offset > 0 then reqH = cfg.Size.Y.Offset end
    end
    local W = math.floor(math.max(300, math.min(reqW, vp.X - 24)))
    local H = math.floor(math.max(240, math.min(reqH, vp.Y - 24)))
    local compact = W < 520
    local SIDE_W = compact and 58 or 158
    local HEADER_H, TAB_H, TAB_GAP, FOOT_H = 46, 34, 3, 52
    local glass = math.clamp(tonumber(cfg.Transparency) or 0.22, 0, 0.9)
    local toggleKey = cfg.ToggleKey or Enum.KeyCode.RightShift
    local BALL = 48

    local Window = { Tabs = {}, Library = Library, _open = false, _anim = 0, _token = 0, _current = nil, _conns = {} }
    local function wconnect(signal, fn)
        local c = connect(signal, fn)
        Window._conns[#Window._conns + 1] = c
        return c
    end

    local root = create("Frame", {
        Name = randomName(),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.fromOffset(W, H),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, gui)
    local scale = create("UIScale", { Scale = 0.92 }, root)

    local glows = {}
    for i, g in ipairs({ { 14, 0.9, 24 }, { 32, 0.94, 36 }, { 56, 0.97, 50 } }) do
        local f = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(1, g[1], 1, g[1]),
            BackgroundColor3 = Theme.Accent,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ZIndex = 0,
        }, root)
        corner(f, g[3])
        glows[i] = { frame = f, alpha = g[2] }
    end

    local body = create("CanvasGroup", {
        Name = "Body",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        GroupTransparency = 1,
        ZIndex = 1,
    }, root)
    corner(body, 16)
    local bg = create("Frame", {
        Name = "Bg",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = WHITE,
        BackgroundTransparency = glass,
        BorderSizePixel = 0,
        ZIndex = 0,
    }, body)
    create("UIGradient", {
        Rotation = 125,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 18, 42)),
            ColorSequenceKeypoint.new(0.55, Color3.fromRGB(48, 9, 21)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(22, 4, 10)),
        }),
    }, bg)

    local border = create("Frame", {
        Size = UDim2.new(1, -2, 1, -2),
        Position = UDim2.fromOffset(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 60,
    }, body)
    corner(border, 15)
    local borderGrad = create("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Theme.AccentHi),
            ColorSequenceKeypoint.new(0.35, Theme.AccentLo),
            ColorSequenceKeypoint.new(0.65, Theme.AccentLo),
            ColorSequenceKeypoint.new(1, Theme.AccentHi),
        }),
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.1),
            NumberSequenceKeypoint.new(0.5, 0.78),
            NumberSequenceKeypoint.new(1, 0.1),
        }),
    }, stroke(border, WHITE, 0, 1.5))

    local header = create("Frame", {
        Size = UDim2.new(1, 0, 0, HEADER_H),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 5,
    }, body)
    local dragHandle = hitButton(header, { ZIndex = 5 })
    local mark = create("Frame", {
        Position = UDim2.fromOffset(14, 9),
        Size = UDim2.fromOffset(28, 28),
        BackgroundColor3 = WHITE,
        BorderSizePixel = 0,
        ZIndex = 6,
    }, header)
    corner(mark, 9)
    create("UIGradient", { Rotation = 45, Color = ColorSequence.new(Theme.AccentHi, Theme.AccentLo) }, mark)
    label(mark, {
        Text = "P",
        Font = Enum.Font.GothamBlack,
        TextSize = 19,
        Size = UDim2.fromScale(1, 1),
        TextXAlignment = CENTER,
        ZIndex = 7,
    })
    label(header, {
        Text = tostring(cfg.Title or "Projectsion"),
        Font = FONT_B,
        TextSize = 15,
        Position = UDim2.fromOffset(52, 7),
        Size = UDim2.new(1, -130, 0, 18),
        ZIndex = 6,
    })
    label(header, {
        Text = tostring(cfg.SubTitle or ""),
        TextSize = 11,
        TextColor3 = Theme.Faint,
        Position = UDim2.fromOffset(52, 25),
        Size = UDim2.new(1, -130, 0, 14),
        ZIndex = 6,
    })
    local minBtn = hitButton(header, {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.fromOffset(32, 32),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.5,
        ZIndex = 8,
    })
    corner(minBtn, 10)
    stroke(minBtn, WHITE, 0.9, 1)
    local minIcon = makeIcon(minBtn, "minus", 14, Theme.Muted)
    minIcon.Root.AnchorPoint = Vector2.new(0.5, 0.5)
    minIcon.Root.Position = UDim2.fromScale(0.5, 0.5)
    minBtn.MouseEnter:Connect(function()
        tween(minBtn, 0.18, { BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.2 })
        minIcon:Tween(WHITE, 0.18)
    end)
    minBtn.MouseLeave:Connect(function()
        tween(minBtn, 0.18, { BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.5 })
        minIcon:Tween(Theme.Muted, 0.18)
    end)
    create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = WHITE,
        BackgroundTransparency = 0.92,
        BorderSizePixel = 0,
        ZIndex = 5,
    }, header)

    local sidebar = create("Frame", {
        Position = UDim2.fromOffset(0, HEADER_H),
        Size = UDim2.new(0, SIDE_W, 1, -HEADER_H),
        BackgroundColor3 = Theme.BgDeep,
        BackgroundTransparency = 0.55,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, body)
    create("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0, 1, 1, 0),
        BackgroundColor3 = WHITE,
        BackgroundTransparency = 0.93,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, sidebar)
    local tabList = create("ScrollingFrame", {
        Size = UDim2.new(1, -1, 1, -FOOT_H),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 0,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ZIndex = 3,
    }, sidebar)
    local indicator = create("Frame", {
        Position = UDim2.fromOffset(6, 4),
        Size = UDim2.new(1, -12, 0, TAB_H),
        BackgroundColor3 = WHITE,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, tabList)
    corner(indicator, 10)
    create("UIGradient", { Color = ColorSequence.new(Theme.Accent, Theme.AccentLo) }, indicator)
    stroke(indicator, Theme.AccentHi, 0.55, 1)
    local accentBar = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(3, 16),
        BackgroundColor3 = Theme.AccentHi,
        BorderSizePixel = 0,
    }, indicator)
    corner(accentBar, 2)

    local foot = create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, -1, 0, FOOT_H),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, sidebar)
    local chip = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, -12, 0, 38),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
    }, foot)
    corner(chip, 10)
    local avatar = create("Frame", {
        AnchorPoint = compact and Vector2.new(0.5, 0.5) or Vector2.new(0, 0.5),
        Position = compact and UDim2.fromScale(0.5, 0.5) or UDim2.new(0, 6, 0.5, 0),
        Size = UDim2.fromOffset(30, 30),
        BackgroundColor3 = WHITE,
        BorderSizePixel = 0,
    }, chip)
    corner(avatar, 15)
    create("UIGradient", { Rotation = 45, Color = ColorSequence.new(Theme.AccentHi, Theme.AccentLo) }, avatar)
    stroke(avatar, WHITE, 0.55, 1.5)
    local avatarImg = create("ImageLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LP.UserId) .. "&w=150&h=150",
        ScaleType = Enum.ScaleType.Crop,
        ZIndex = 2,
    }, avatar)
    corner(avatarImg, 15)
    task.spawn(function()
        local ok, content, ready = pcall(function()
            return Players:GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
        end)
        if ok and ready and content and avatarImg.Parent then avatarImg.Image = content end
    end)
    local userIcon = makeIcon(avatar, "user", 18, WHITE)
    userIcon.Root.AnchorPoint = Vector2.new(0.5, 0.5)
    userIcon.Root.Position = UDim2.fromScale(0.5, 0.5)
    userIcon.Root.Visible = false

    local EYE_W = 26
    local nameLbl, eyeBtn, eyeOpen, eyeClosed
    if not compact then
        nameLbl = label(chip, {
            Text = LP.DisplayName,
            Position = UDim2.fromOffset(44, 4),
            Size = UDim2.new(1, -(44 + EYE_W + 12), 0, 16),
            TextSize = 12,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local live = create("Frame", {
            Position = UDim2.fromOffset(44, 24),
            Size = UDim2.fromOffset(6, 6),
            BackgroundColor3 = Theme.Good,
            BorderSizePixel = 0,
        }, chip)
        corner(live, 3)
        label(chip, {
            Text = "Running",
            Position = UDim2.fromOffset(56, 19),
            Size = UDim2.new(1, -(56 + EYE_W + 8), 0, 16),
            TextSize = 11,
            TextColor3 = Theme.Faint,
        })
        eyeBtn = hitButton(chip, {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -6, 0.5, 0),
            Size = UDim2.fromOffset(EYE_W, EYE_W),
            BackgroundColor3 = Theme.BgDeep,
            BackgroundTransparency = 0.45,
            ZIndex = 4,
        })
        corner(eyeBtn, 8)
        stroke(eyeBtn, WHITE, 0.9, 1)
        eyeOpen = makeIcon(eyeBtn, "eye", 15, Theme.Muted)
        eyeClosed = makeIcon(eyeBtn, "eye-off", 15, Theme.AccentHi)
        for _, ic in ipairs({ eyeOpen, eyeClosed }) do
            ic.Root.AnchorPoint = Vector2.new(0.5, 0.5)
            ic.Root.Position = UDim2.fromScale(0.5, 0.5)
        end
        eyeClosed.Root.Visible = false
    end

    local censorText = string.rep("•", math.clamp(#LP.DisplayName, 4, 10))
    Window._censored = false
    local function applyCensor(animate)
        local c = Window._censored
        if nameLbl then nameLbl.Text = c and censorText or LP.DisplayName end
        if eyeOpen then
            eyeOpen.Root.Visible = not c
            eyeClosed.Root.Visible = c
        end
        if animate then
            if c then
                userIcon.Root.Visible = true
                tween(avatarImg, 0.2, { ImageTransparency = 1 })
            else
                userIcon.Root.Visible = false
                tween(avatarImg, 0.2, { ImageTransparency = 0 })
            end
        else
            avatarImg.ImageTransparency = c and 1 or 0
            userIcon.Root.Visible = c
        end
    end
    function Window:SetCensored(v)
        self._censored = v and true or false
        applyCensor(true)
    end
    function Window:IsCensored()
        return self._censored
    end
    Window.Censor = {
        Type = "Toggle",
        Get = function() return Window._censored end,
        Set = function(_, v)
            Window._censored = v and true or false
            applyCensor(true)
        end,
    }
    if eyeBtn then
        eyeBtn.Activated:Connect(function() Window:SetCensored(not Window._censored) end)
        eyeBtn.MouseEnter:Connect(function()
            tween(eyeBtn, 0.18, { BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.25 })
        end)
        eyeBtn.MouseLeave:Connect(function()
            tween(eyeBtn, 0.18, { BackgroundColor3 = Theme.BgDeep, BackgroundTransparency = 0.45 })
        end)
    else
        local avatarHit = hitButton(avatar, { ZIndex = 5 })
        avatarHit.Activated:Connect(function() Window:SetCensored(not Window._censored) end)
    end

    local content = create("Frame", {
        Position = UDim2.fromOffset(SIDE_W, HEADER_H),
        Size = UDim2.new(1, -SIDE_W, 1, -HEADER_H),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = 2,
    }, body)

    local ball = create("Frame", {
        Name = randomName(),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(BALL, BALL),
        BackgroundColor3 = WHITE,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 300,
    }, gui)
    corner(ball, BALL / 2)
    create("UIGradient", { Rotation = 135, Color = ColorSequence.new(Theme.AccentHi, Theme.AccentLo) }, ball)
    stroke(ball, WHITE, 0.6, 1.5)
    local ballScale = create("UIScale", { Scale = 0.01 }, ball)
    local ring = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(BALL, BALL),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 299,
    }, ball)
    corner(ring, 60)
    local ringStroke = stroke(ring, Theme.AccentHi, 0.3, 2)
    label(ball, {
        Text = "P",
        Font = Enum.Font.GothamBlack,
        TextSize = 28,
        Size = UDim2.fromScale(1, 1),
        TextXAlignment = CENTER,
        ZIndex = 301,
    })

    local ballPos = Vector2.new(vp.X - BALL / 2 - 6, math.floor(vp.Y * 0.42))
    ball.Position = UDim2.fromOffset(ballPos.X, ballPos.Y)
    local pulseA, pulseB

    local function clampBall(p)
        local v = viewport()
        local r = BALL / 2 + 6
        return Vector2.new(math.clamp(p.X, r, math.max(r, v.X - r)), math.clamp(p.Y, r, math.max(r, v.Y - r)))
    end
    local function dockedPos(y)
        local v = viewport()
        return Vector2.new(v.X - BALL / 2 - 6, y)
    end
    local function stopPulse()
        if pulseA then pulseA:Cancel() pulseA = nil end
        if pulseB then pulseB:Cancel() pulseB = nil end
    end
    local function startPulse()
        stopPulse()
        ring.Size = UDim2.fromOffset(BALL, BALL)
        ringStroke.Transparency = 0.3
        pulseA = TweenService:Create(ring, TweenInfo.new(1.7, QUAD, OUT, -1, false, 0.2), { Size = UDim2.fromOffset(BALL + 38, BALL + 38) })
        pulseB = TweenService:Create(ringStroke, TweenInfo.new(1.7, QUAD, OUT, -1, false, 0.2), { Transparency = 1 })
        pulseA:Play()
        pulseB:Play()
    end
    local function showBall()
        ballPos = clampBall(dockedPos(ballPos.Y))
        ball.Position = UDim2.fromOffset(ballPos.X, ballPos.Y)
        ball.Visible = true
        tween(ballScale, 0.5, { Scale = 1 }, BACK, OUT)
        startPulse()
    end
    local function hideBall()
        stopPulse()
        tween(ballScale, 0.22, { Scale = 0.01 }, QUAD, IN)
        task.delay(0.24, function()
            if Window._open then ball.Visible = false end
        end)
    end

    local function clampOffset(ox, oy)
        local v = viewport()
        local left = math.clamp(v.X / 2 + ox - W / 2, 90 - W, math.max(90 - W, v.X - 90))
        local top = math.clamp(v.Y / 2 + oy - H / 2, 0, math.max(0, v.Y - 48))
        return left - v.X / 2 + W / 2, top - v.Y / 2 + H / 2
    end

    function Window:Open()
        if self._open then return end
        self._open = true
        self._anim = self._anim + 1
        root.Visible = true
        hideBall()
        tween(scale, 0.5, { Scale = 1 }, BACK, OUT)
        tween(body, 0.35, { GroupTransparency = 0 }, QUINT, OUT)
        for _, g in ipairs(glows) do tween(g.frame, 0.5, { BackgroundTransparency = g.alpha }, QUINT, OUT) end
    end

    function Window:Close()
        if not self._open then return end
        self._open = false
        self._anim = self._anim + 1
        local token = self._anim
        tween(scale, 0.3, { Scale = 0.9 }, QUINT, IN)
        tween(body, 0.25, { GroupTransparency = 1 }, QUAD, IN)
        for _, g in ipairs(glows) do tween(g.frame, 0.25, { BackgroundTransparency = 1 }, QUAD, IN) end
        showBall()
        task.delay(0.32, function()
            if self._anim == token and not self._open then root.Visible = false end
        end)
    end

    function Window:Toggle()
        if self._open then self:Close() else self:Open() end
    end

    function Window:SetTransparency(v)
        glass = math.clamp(tonumber(v) or glass, 0, 0.9)
        tween(bg, 0.2, { BackgroundTransparency = glass })
    end

    function Window:Notify(c)
        Library:Notify(c)
    end

    function Window:Destroy()
        for _, c in ipairs(self._conns) do pcall(function() c:Disconnect() end) end
        self._conns = {}
        stopPulse()
        pcall(function() root:Destroy() end)
        pcall(function() ball:Destroy() end)
    end

    function Window:SelectTab(which, instant)
        local idx
        if type(which) == "number" then
            idx = which
        else
            for i, t in ipairs(self.Tabs) do
                if t.Title == which then idx = i break end
            end
        end
        if not idx or not self.Tabs[idx] then return end
        if self._current == idx and not instant then return end
        local old = self._current
        self._current = idx
        self._token = self._token + 1
        local token = self._token
        for i, t in ipairs(self.Tabs) do
            local goal = UDim2.new(0, 0, i - idx, 0)
            if instant then
                t.Page.Position = goal
                t.Page.Visible = (i == idx)
            else
                t.Page.Visible = true
                tween(t.Page, 0.6, { Position = goal }, QUINT, OUT)
            end
            if instant or i == idx or i == old then
                local col = (i == idx) and Theme.Text or Theme.Muted
                if instant then
                    t._text.TextColor3 = col
                    t._icon:SetColor(col)
                else
                    tween(t._text, 0.25, { TextColor3 = col })
                    t._icon:Tween(col, 0.25)
                end
            end
        end
        local iy = 4 + (idx - 1) * (TAB_H + TAB_GAP)
        if instant then
            indicator.Position = UDim2.fromOffset(6, iy)
        else
            tween(indicator, 0.45, { Position = UDim2.fromOffset(6, iy) }, QUINT, OUT)
            task.delay(0.65, function()
                if self._token == token then
                    for i, t in ipairs(self.Tabs) do t.Page.Visible = (i == idx) end
                end
            end)
        end
    end

    function Window:Tab(tcfg)
        tcfg = tcfg or {}
        local index = #self.Tabs + 1
        local title = tostring(tcfg.Title or ("Tab " .. index))
        local y = 4 + (index - 1) * (TAB_H + TAB_GAP)

        local btn = create("TextButton", {
            Position = UDim2.fromOffset(6, y),
            Size = UDim2.new(1, -12, 0, TAB_H),
            BackgroundColor3 = WHITE,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 4,
        }, tabList)
        corner(btn, 10)
        local icon = makeIcon(btn, tcfg.Icon or "dot", 16, Theme.Muted)
        if compact then
            icon.Root.AnchorPoint = Vector2.new(0.5, 0.5)
            icon.Root.Position = UDim2.fromScale(0.5, 0.5)
        else
            icon.Root.AnchorPoint = Vector2.new(0, 0.5)
            icon.Root.Position = UDim2.new(0, 12, 0.5, 0)
        end
        local text = label(btn, {
            Text = title,
            Position = UDim2.fromOffset(38, 0),
            Size = UDim2.new(1, -44, 1, 0),
            TextColor3 = Theme.Muted,
            Visible = not compact,
            ZIndex = 4,
        })

        local page = create("ScrollingFrame", {
            Name = title,
            Size = UDim2.fromScale(1, 1),
            Position = UDim2.new(0, 0, index - (self._current or 1), 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = Theme.AccentHi,
            ScrollBarImageTransparency = 0.4,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            Visible = false,
        }, content)
        create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, page)
        pad(page, 12, 14, 14, 12)

        local Tab = setmetatable({
            Title = title,
            Index = index,
            Page = page,
            Window = self,
            _order = 0,
            _text = text,
            _icon = icon,
        }, { __index = TabMethods })
        self.Tabs[index] = Tab
        tabList.CanvasSize = UDim2.fromOffset(0, 8 + index * (TAB_H + TAB_GAP))

        btn.Activated:Connect(function() self:SelectTab(index) end)
        btn.MouseEnter:Connect(function()
            if self._current ~= index then tween(btn, 0.2, { BackgroundTransparency = 0.88 }) end
        end)
        btn.MouseLeave:Connect(function()
            tween(btn, 0.2, { BackgroundTransparency = 1 })
        end)

        if not self._current then self:SelectTab(index, true) end
        return Tab
    end

    dragHandle.InputBegan:Connect(function(input)
        if PRESS[input.UserInputType] then
            local startIn = input.Position
            local startPos = root.Position
            beginDrag(function(i)
                local d = i.Position - startIn
                local ox, oy = clampOffset(startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
                root.Position = UDim2.new(0.5, ox, 0.5, oy)
            end, input)
        end
    end)

    minBtn.Activated:Connect(function() Window:Close() end)

    ball.InputBegan:Connect(function(input)
        if PRESS[input.UserInputType] then
            local startIn = input.Position
            local startPos = ballPos
            local moved = false
            beginDrag(function(i)
                local d = i.Position - startIn
                if not moved and d.Magnitude > 8 then moved = true end
                if moved then
                    ballPos = clampBall(Vector2.new(startPos.X + d.X, startPos.Y + d.Y))
                    ball.Position = UDim2.fromOffset(ballPos.X, ballPos.Y)
                end
            end, input, function()
                if moved then
                    ballPos = clampBall(dockedPos(ballPos.Y))
                    tween(ball, 0.35, { Position = UDim2.fromOffset(ballPos.X, ballPos.Y) }, QUINT, OUT)
                else
                    Window:Open()
                end
            end)
        end
    end)

    wconnect(UserInputService.InputBegan, function(input, processed)
        if processed then return end
        if input.KeyCode == toggleKey then Window:Toggle() end
    end)

    wconnect(RunService.RenderStepped, function(dt)
        if Window._open then borderGrad.Rotation = (borderGrad.Rotation + dt * 50) % 360 end
    end)

    local cam = Workspace.CurrentCamera
    if cam then
        wconnect(cam:GetPropertyChangedSignal("ViewportSize"), function()
            ballPos = clampBall(dockedPos(ballPos.Y))
            ball.Position = UDim2.fromOffset(ballPos.X, ballPos.Y)
            local ox, oy = clampOffset(root.Position.X.Offset, root.Position.Y.Offset)
            root.Position = UDim2.new(0.5, ox, 0.5, oy)
        end)
    end

    Window.ConfigManager = ConfigManager.new(tostring(cfg.Folder or "ProjectsionUI"))
    Library._windows[#Library._windows + 1] = Window
    Window:Open()
    return Window
end

function Library:Destroy()
    for _, c in ipairs(self._conns) do pcall(function() c:Disconnect() end) end
    self._conns = {}
    if self._gui then pcall(function() self._gui:Destroy() end) end
    self._gui, self._toasts = nil, nil
    if genv.__ProjectsionUI == self then genv.__ProjectsionUI = nil end
end

return Library

local __mod_Utilities_Create = (function()
    local Create = {}
    Create.Registry = setmetatable({}, { __mode = "k" })
    local ThemeRef = nil
    function Create.SetThemeTable(themeTable)
        ThemeRef = themeTable
    end
    function Create.GetTheme()
        return ThemeRef
    end
    local ThemeKeyMarker = {}
    function Create.Theme(themeKey)
        return setmetatable({ key = themeKey }, ThemeKeyMarker)
    end
    local function isThemeMarker(v)
        return typeof(v) == "table" and getmetatable(v) == ThemeKeyMarker
    end
    local function setFontProperty(inst, value)
        if typeof(value) == "Font" then
            inst.FontFace = value
        else
            inst.Font = value
        end
    end
    function Create.New(className, props)
        local inst = Instance.new(className)
        local themeProps = nil
        if props then
            for key, value in props do
                if key == "Children" then
                    continue
                elseif key == "Parent" then
                    continue
                elseif isThemeMarker(value) then
                    themeProps = themeProps or {}
                    themeProps[key] = value.key
                    local resolved = ThemeRef and ThemeRef[value.key] or value.key
                    if key == "Font" then
                        setFontProperty(inst, resolved)
                    else
                        inst[key] = resolved
                    end
                elseif key == "Font" then
                    setFontProperty(inst, value)
                else
                    inst[key] = value
                end
            end
            if props.Children then
                for _, child in props.Children do
                    child.Parent = inst
                end
            end
            if props.Parent then
                inst.Parent = props.Parent
            end
        end
        if themeProps then
            Create.Registry[inst] = themeProps
        end
        return inst
    end
    function Create.RefreshTheme()
        if not ThemeRef then
            return
        end
        for inst, themeProps in Create.Registry do
            if not inst.Parent and inst.Parent ~= game then
            end
            for prop, key in themeProps do
                local ok = pcall(function()
                    if prop == "Font" then
                        setFontProperty(inst, ThemeRef[key])
                    else
                        inst[prop] = ThemeRef[key]
                    end
                end)
                if not ok then
                    Create.Registry[inst] = nil
                    break
                end
            end
        end
    end
    function Create.Untrack(inst)
        Create.Registry[inst] = nil
    end
    return Create
end)()
local __mod_Utilities_Draggable = (function()
    local cloneref = (cloneref or clonereference or function(inst) return inst end)
    local UserInputService = cloneref(game:GetService("UserInputService"))
    local Draggable = {}
    local function isDragInput(input)
        return input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
    end
    local function clampPositionToScreen(target, currentPos)
        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
        local absSize = target.AbsoluteSize
        local anchor = target.AnchorPoint
        local minLeft, maxLeft = 0, viewport.X - absSize.X
        local minTop, maxTop = 0, viewport.Y - absSize.Y
        local anchorOffsetX = anchor.X * absSize.X
        local anchorOffsetY = anchor.Y * absSize.Y
        local scaleX, scaleY = currentPos.X.Scale, currentPos.Y.Scale
        local absScaleX = scaleX * viewport.X
        local absScaleY = scaleY * viewport.Y
        local minX = minLeft - absScaleX + anchorOffsetX
        local maxX = maxLeft - absScaleX + anchorOffsetX
        local minY = minTop - absScaleY + anchorOffsetY
        local maxY = maxTop - absScaleY + anchorOffsetY
        local clampedX = math.clamp(currentPos.X.Offset, minX, maxX)
        local clampedY = math.clamp(currentPos.Y.Offset, minY, maxY)
        return UDim2.new(scaleX, clampedX, scaleY, clampedY)
    end
    function Draggable.ClampToScreen(target)
        target.Position = clampPositionToScreen(target, target.Position)
    end
    function Draggable.Enable(target, handle, options)
        options = options or {}
        local clamp = options.ClampToScreen ~= false
        local dragging = false
        local dragStart = nil
        local startPos = nil
        local inputChangedConn = nil
        local function update(input)
            local delta = input.Position - dragStart
            local newX = startPos.X.Offset + delta.X
            local newY = startPos.Y.Offset + delta.Y
            local candidate = UDim2.new(startPos.X.Scale, newX, startPos.Y.Scale, newY)
            if clamp then
                candidate = clampPositionToScreen(target, candidate)
            end
            target.Position = candidate
        end
        local inputBeganConn = handle.InputBegan:Connect(function(input)
            if not isDragInput(input) then
                return
            end
            dragging = true
            dragStart = input.Position
            startPos = target.Position
            local changedConn
            changedConn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
                    dragging = false
                    if changedConn then
                        changedConn:Disconnect()
                        changedConn = nil
                    end
                end
            end)
        end)
        inputChangedConn = UserInputService.InputChanged:Connect(function(input)
            if not dragging then
                return
            end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                update(input)
            end
        end)
        local inputEndedConn = UserInputService.InputEnded:Connect(function(input)
            if isDragInput(input) then
                dragging = false
            end
        end)
        local function cleanup()
            dragging = false
            if inputBeganConn then
                inputBeganConn:Disconnect()
                inputBeganConn = nil
            end
            if inputChangedConn then
                inputChangedConn:Disconnect()
                inputChangedConn = nil
            end
            if inputEndedConn then
                inputEndedConn:Disconnect()
                inputEndedConn = nil
            end
        end
        local ancestryConn
        ancestryConn = target.AncestryChanged:Connect(function(_, newParent)
            if not newParent then
                if ancestryConn then
                    ancestryConn:Disconnect()
                    ancestryConn = nil
                end
                cleanup()
            end
        end)
        return {
            Disconnect = cleanup,
        }
    end
    return Draggable
end)()
local __mod_Utilities_Tween = (function()
    local cloneref = (cloneref or clonereference or function(inst) return inst end)
    local TweenService = cloneref(game:GetService("TweenService"))
    local Tween = {}
    function Tween.Play(instance, tweenInfo, props)
        local tw = TweenService:Create(instance, tweenInfo, props)
        tw:Play()
        return tw
    end
    function Tween.ApplyHoverPress(guiObject, colors, theme)
        local tweenInfo = theme and theme.TweenFast or TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        guiObject.MouseEnter:Connect(function()
            Tween.Play(guiObject, tweenInfo, { BackgroundColor3 = colors.Hover })
        end)
        guiObject.MouseLeave:Connect(function()
            Tween.Play(guiObject, tweenInfo, { BackgroundColor3 = colors.Normal })
        end)
        if guiObject:IsA("GuiButton") then
            guiObject.MouseButton1Down:Connect(function()
                Tween.Play(guiObject, tweenInfo, { BackgroundColor3 = colors.Press or colors.Hover })
            end)
            guiObject.MouseButton1Up:Connect(function()
                Tween.Play(guiObject, tweenInfo, { BackgroundColor3 = colors.Hover })
            end)
        end
    end
    function Tween.PressScale(guiObject, uiScale, theme)
        local fast = theme and theme.TweenFast or TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        guiObject.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                Tween.Play(uiScale, fast, { Scale = 0.97 })
            end
        end)
        guiObject.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                Tween.Play(uiScale, fast, { Scale = 1 })
            end
        end)
    end
    return Tween
end)()
local __mod_Components_FloatingBubble = (function()
    local Create = __mod_Utilities_Create
    local Draggable = __mod_Utilities_Draggable
    local Tween = __mod_Utilities_Tween
    local Theme_ = Create.Theme
    local FloatingBubble = {}
    function FloatingBubble.Create(opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local Bubble = Create.New("Frame", {
            Name = "FloatingBubble",
            BackgroundColor3 = Theme_("Surface"),
            AnchorPoint = Vector2.new(0, 0),
            Position = opts.Position or UDim2.fromOffset(16, 120),
            Size = UDim2.fromOffset(48, 48),
            Parent = opts.Parent,
            Children = {
                Create.New("UICorner", { CornerRadius = UDim.new(1, 0) }),
                Create.New("UIStroke", { Color = Theme_("BorderStrong"), Thickness = 1 }),
            },
        })
        if opts.Icon and opts.Icon ~= "" then
            Create.New("ImageLabel", {
                Name = "Icon",
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(24, 24),
                Image = opts.Icon,
                ImageColor3 = opts.IconColor or Color3.fromRGB(255, 255, 255),
                Parent = Bubble,
            })
        else
            Create.New("TextLabel", {
                Name = "Glyph",
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = theme.FontBold,
                Text = opts.Glyph or "B",
                TextColor3 = Theme_("Text"),
                TextSize = 18,
                Parent = Bubble,
            })
        end
        local HitButton = Create.New("TextButton", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Text = "",
            Parent = Bubble,
        })
        local dragHandle = Draggable.Enable(Bubble, Bubble, { ClampToScreen = true })
        local pressStart = nil
        HitButton.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                pressStart = input.Position
            end
        end)
        HitButton.InputEnded:Connect(function(input)
            if not pressStart then
                return
            end
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                local moved = (input.Position - pressStart).Magnitude
                if moved < 8 and opts.OnClick then
                    Tween.Play(Bubble, theme.TweenFast, { Size = UDim2.fromOffset(42, 42) })
                    task.delay(0.1, function()
                        Tween.Play(Bubble, theme.TweenFast, { Size = UDim2.fromOffset(48, 48) })
                    end)
                    opts.OnClick()
                end
                pressStart = nil
            end
        end)
        return {
            Instance = Bubble,
            Destroy = function()
                if dragHandle then
                    dragHandle.Disconnect()
                end
                Bubble:Destroy()
            end,
        }
    end
    return FloatingBubble
end)()
local __mod_Components_LoadingScreen = (function()
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Theme_ = Create.Theme
    local LoadingScreen = {}
    function LoadingScreen.Create(Black, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local fullscreen = opts.Fullscreen == true
        local size = opts.Size or UDim2.fromOffset(280, 280)
        local Shadow
        if not fullscreen then
            Shadow = Create.New("ImageLabel", {
                Name = "LoadingShadow",
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = size + UDim2.fromOffset(56, 56),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ZIndex = 0,
                Image = theme.ShadowImage,
                ImageColor3 = Color3.fromRGB(0, 0, 0),
                ImageTransparency = 0.45,
                ScaleType = Enum.ScaleType.Slice,
                SliceCenter = Rect.new(49, 49, 450, 450),
                Parent = Black.ScreenGui,
            })
        end
        local Card = Create.New("Frame", {
            Name = "LoadingCard",
            BackgroundColor3 = Theme_("Background"),
            Position = fullscreen and UDim2.fromScale(0, 0) or UDim2.fromScale(0.5, 0.5),
            AnchorPoint = fullscreen and Vector2.new(0, 0) or Vector2.new(0.5, 0.5),
            Size = fullscreen and UDim2.fromScale(1, 1) or size,
            ClipsDescendants = true,
            ZIndex = 1,
            Parent = fullscreen and Black.ScreenGui or Shadow,
            Children = fullscreen and {} or {
                Create.New("UICorner", { CornerRadius = theme.CornerRadius }),
                Create.New("UIStroke", { Color = Theme_("BorderStrong"), Thickness = 1, Transparency = 0.2 }),
            },
        })
        Create.New("ImageLabel", {
            Name = "Pattern",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 0,
            Image = theme.PatternImage,
            ImageTransparency = theme.PatternTransparency,
            ScaleType = Enum.ScaleType.Tile,
            TileSize = UDim2.fromOffset(250, 250),
            Parent = Card,
        })
        local Content = Create.New("Frame", {
            Name = "Content",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(1, -32, 1, -72),
            Parent = Card,
            Children = {
                Create.New("UIListLayout", {
                    FillDirection = Enum.FillDirection.Vertical,
                    HorizontalAlignment = Enum.HorizontalAlignment.Center,
                    VerticalAlignment = Enum.VerticalAlignment.Center,
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 8),
                }),
            },
        })
        if opts.Image and opts.Image ~= "" then
            Create.New("ImageLabel", {
                Name = "Image",
                BackgroundTransparency = 1,
                Size = opts.ImageSize or UDim2.fromOffset(72, 72),
                Image = opts.Image,
                ImageColor3 = opts.ImageColor or Color3.fromRGB(255, 255, 255),
                LayoutOrder = 1,
                Parent = Content,
            })
        end
        local TitleLabel
        if opts.Title and opts.Title ~= "" then
            TitleLabel = Create.New("TextLabel", {
                Name = "Title",
                BackgroundTransparency = 1,
                AutomaticSize = Enum.AutomaticSize.Y,
                Size = UDim2.new(1, 0, 0, 0),
                Font = theme.FontSemibold,
                Text = opts.Title,
                TextColor3 = theme.Text,
                TextSize = 18,
                TextWrapped = true,
                LayoutOrder = 2,
                Parent = Content,
            })
        end
        local StatusLabel = Create.New("TextLabel", {
            Name = "Status",
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Font = theme.Font,
            Text = opts.Subtitle or "",
            TextColor3 = theme.TextSecondary,
            TextSize = 13,
            TextWrapped = true,
            LayoutOrder = 3,
            Parent = Content,
        })
        local BarWidth = fullscreen and 320 or (size.X.Offset - 64)
        local BarHeight = 6
        local Track = Create.New("Frame", {
            Name = "ProgressTrack",
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.new(0.5, 0, 1, -24),
            Size = UDim2.fromOffset(BarWidth, BarHeight),
            BackgroundColor3 = Theme_("SurfaceElevated"),
            Parent = Card,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1, Transparency = 0.4 }),
            },
        })
        local Fill = Create.New("Frame", {
            Name = "Fill",
            Size = UDim2.new(0, 0, 1, 0),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            Parent = Track,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
                Create.New("UIStroke", {
                    Color = Color3.fromRGB(255, 255, 255),
                    Thickness = 2.5,
                    Transparency = 0.5,
                    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
                }),
            },
        })
        local api = {
            Instance = Card,
            Progress = 0,
            Finished = false,
        }
        local indeterminateThread = nil
        local indeterminateTween = nil
        local function stopIndeterminate()
            if indeterminateThread then
                task.cancel(indeterminateThread)
                indeterminateThread = nil
            end
            if indeterminateTween then
                indeterminateTween:Cancel()
                indeterminateTween = nil
            end
        end
        local function startIndeterminate()
            stopIndeterminate()
            indeterminateThread = task.spawn(function()
                local segmentWidth = BarWidth * 0.35
                while true do
                    Fill.Position = UDim2.fromOffset(0, 0)
                    Fill.Size = UDim2.fromOffset(segmentWidth, BarHeight)
                    indeterminateTween = Tween.Play(Fill, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                        Position = UDim2.fromOffset(BarWidth - segmentWidth, 0),
                    })
                    task.wait(0.95)
                end
            end)
        end
        startIndeterminate()
        function api:SetProgress(alpha)
            stopIndeterminate()
            alpha = math.clamp(alpha, 0, 1)
            self.Progress = alpha
            Fill.Position = UDim2.fromOffset(0, 0)
            Tween.Play(Fill, theme.TweenFast, { Size = UDim2.fromOffset(BarWidth * alpha, BarHeight) })
        end
        function api:SetStatus(text)
            StatusLabel.Text = text or ""
        end
        function api:SetTitle(text)
            if TitleLabel then
                TitleLabel.Text = text or ""
            end
        end
        function api:Finish(onComplete)
            if self.Finished then
                return
            end
            self.Finished = true
            stopIndeterminate()
            local fadeInfo = theme.TweenNormal
            Tween.Play(Card, fadeInfo, { BackgroundTransparency = 1 })
            if Shadow then
                Tween.Play(Shadow, fadeInfo, { ImageTransparency = 1 })
            end
            for _, descendant in Card:GetDescendants() do
                if descendant:IsA("TextLabel") then
                    Tween.Play(descendant, fadeInfo, { TextTransparency = 1 })
                elseif descendant:IsA("Frame") or descendant:IsA("ImageLabel") then
                    local prop = descendant:IsA("ImageLabel") and "ImageTransparency" or "BackgroundTransparency"
                    Tween.Play(descendant, fadeInfo, { [prop] = 1 })
                end
            end
            task.delay(fadeInfo.Time + 0.05, function()
                Card:Destroy()
                if Shadow then
                    Shadow:Destroy()
                end
                if onComplete then
                    onComplete()
                end
            end)
        end
        return api
    end
    return LoadingScreen
end)()
local __mod_Utilities_Platform = (function()
    local cloneref = (cloneref or clonereference or function(inst) return inst end)
    local UserInputService = cloneref(game:GetService("UserInputService"))
    local RunService = cloneref(game:GetService("RunService"))
    local Platform = {}
    local function DetectMobile()
        if RunService:IsStudio() then
            return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
        end
        local ok, platform = pcall(function()
            return UserInputService:GetPlatform()
        end)
        if ok then
            return platform == Enum.Platform.Android or platform == Enum.Platform.IOS
        end
        return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
    end
    Platform.IsMobile = DetectMobile()
    Platform.IsTouch = UserInputService.TouchEnabled
    function Platform.Scale(pcValue, mobileValue)
        if Platform.IsMobile then
            return mobileValue
        end
        return pcValue
    end
    Platform.MinTouchTarget = Platform.IsMobile and 40 or 30
    UserInputService.LastInputTypeChanged:Connect(function(inputType)
        if inputType == Enum.UserInputType.Touch then
            Platform.IsTouch = true
        elseif inputType == Enum.UserInputType.MouseMovement or inputType == Enum.UserInputType.MouseButton1 then
            Platform.IsTouch = false
        end
    end)
    return Platform
end)()
local __mod_Components_MobileToggle = (function()
    local Platform = __mod_Utilities_Platform
    local FloatingBubble = __mod_Components_FloatingBubble
    local MobileToggle = {}
    function MobileToggle.Create(Black, window)
        if not Platform.IsMobile then
            return nil
        end
        return FloatingBubble.Create({
            Parent = Black.ScreenGui,
            Position = UDim2.fromOffset(16, 120),
            OnClick = function()
                window:SetVisible(not window.Toggled)
            end,
        })
    end
    return MobileToggle
end)()
local __mod_Components_Notification = (function()
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Theme_ = Create.Theme
    local Notification = {}
    local TypeColors = {
        Info = "Accent",
        Success = "Success",
        Warning = "Warning",
        Error = "Error",
    }
    function Notification.Init(Black)
        local theme = Create.GetTheme()
        local Area = Create.New("Frame", {
            Name = "NotificationArea",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -16, 1, -16),
            Size = UDim2.fromOffset(300, 1),
            AutomaticSize = Enum.AutomaticSize.Y,
            Parent = Black.ScreenGui,
            Children = {
                Create.New("UIListLayout", {
                    VerticalAlignment = Enum.VerticalAlignment.Bottom,
                    HorizontalAlignment = Enum.HorizontalAlignment.Right,
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 8),
                }),
            },
        })
        local toastCounter = 0
        function Black:Notify(opts)
            opts = opts or {}
            local duration = opts.Duration or opts.Time or 3
            local typeKey = TypeColors[opts.Type or "Info"] or "Accent"
            toastCounter = toastCounter + 1
            local Toast = Create.New("Frame", {
                Name = "Toast",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = toastCounter,
                ClipsDescendants = true,
                Parent = Area,
            })
            local Slider = Create.New("Frame", {
                Name = "Slider",
                BackgroundColor3 = Theme_("Surface"),
                Position = UDim2.fromOffset(40, 0),
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                Parent = Toast,
                Children = {
                    Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                    Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1 }),
                },
            })
            Create.New("Frame", {
                Name = "AccentBar",
                BackgroundColor3 = Theme_(typeKey),
                Size = UDim2.new(0, 3, 1, 0),
                Parent = Slider,
                Children = {
                    Create.New("UICorner", { CornerRadius = UDim.new(1, 0) }),
                },
            })
            local TextHolder = Create.New("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                Parent = Slider,
                Children = {
                    Create.New("UIListLayout", {
                        SortOrder = Enum.SortOrder.LayoutOrder,
                        Padding = UDim.new(0, 2),
                    }),
                    Create.New("UIPadding", {
                        PaddingLeft = UDim.new(0, 14),
                        PaddingRight = UDim.new(0, 10),
                        PaddingTop = UDim.new(0, 10),
                        PaddingBottom = UDim.new(0, 10),
                    }),
                },
            })
            if opts.Title then
                Create.New("TextLabel", {
                    BackgroundTransparency = 1,
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Size = UDim2.new(1, 0, 0, 0),
                    Font = theme.FontSemibold,
                    Text = opts.Title,
                    TextColor3 = theme.Text,
                    TextSize = 14,
                    TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = TextHolder,
                })
            end
            if opts.Description then
                Create.New("TextLabel", {
                    BackgroundTransparency = 1,
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Size = UDim2.new(1, 0, 0, 0),
                    Font = theme.Font,
                    Text = opts.Description,
                    TextColor3 = theme.TextSecondary,
                    TextSize = 12,
                    TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = TextHolder,
                })
            end
            Create.New("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 8),
                LayoutOrder = 98,
                Parent = TextHolder,
            })
            local ProgressTrack = Create.New("Frame", {
                Name = "ProgressTrack",
                Size = UDim2.new(1, 0, 0, 2),
                LayoutOrder = 99,
                BackgroundColor3 = Theme_("Border"),
                Parent = TextHolder,
            })
            local ProgressFill = Create.New("Frame", {
                Size = UDim2.new(1, 0, 1, 0),
                BackgroundColor3 = Theme_(typeKey),
                Parent = ProgressTrack,
            })
            for _, descendant in Slider:GetDescendants() do
                if descendant:IsA("GuiObject") then
                    if descendant:IsA("TextLabel") then
                        descendant.TextTransparency = 1
                    else
                        descendant.BackgroundTransparency = (descendant.BackgroundTransparency or 0)
                    end
                end
            end
            Slider.BackgroundTransparency = 1
            Tween.Play(Slider, theme.TweenNormal, { Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 0 })
            for _, descendant in Slider:GetDescendants() do
                if descendant:IsA("TextLabel") then
                    Tween.Play(descendant, theme.TweenNormal, { TextTransparency = 0 })
                end
            end
            Tween.Play(ProgressFill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
                Size = UDim2.new(0, 0, 1, 0),
            })
            local function dismiss()
                Tween.Play(Slider, theme.TweenFast, { Position = UDim2.fromOffset(40, 0), BackgroundTransparency = 1 })
                for _, descendant in Slider:GetDescendants() do
                    if descendant:IsA("TextLabel") then
                        Tween.Play(descendant, theme.TweenFast, { TextTransparency = 1 })
                    elseif descendant:IsA("Frame") or descendant:IsA("UICorner") then
                        if descendant:IsA("Frame") then
                            Tween.Play(descendant, theme.TweenFast, { BackgroundTransparency = 1 })
                        end
                    end
                end
                task.delay(0.15, function()
                    Toast:Destroy()
                end)
            end
            task.delay(duration, dismiss)
            return {
                Instance = Toast,
                Dismiss = dismiss,
            }
        end
    end
    return Notification
end)()
local __mod_Tab = (function()
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Theme_ = Create.Theme
    local Tab = {}
    Tab.__index = Tab
    function Tab.new(window, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local self = setmetatable({}, Tab)
        self.Window = window
        self.Name = opts.Name or "Tab"
        self.Elements = {}
        self.Button = Create.New("TextButton", {
            Name = self.Name .. "Button",
            BackgroundColor3 = Theme_("Surface"),
            AutoButtonColor = false,
            Size = UDim2.new(1, 0, 0, 34),
            Text = "",
            Parent = window.TabList,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
            },
        })
        self.ButtonLabel = Create.New("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(10, 0),
            Size = UDim2.new(1, -20, 1, 0),
            Font = theme.Font,
            Text = self.Name,
            TextColor3 = theme.TextSecondary,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = self.Button,
        })
        self.Button.MouseEnter:Connect(function()
            if window.ActiveTab ~= self then
                Tween.Play(self.Button, theme.TweenFast, { BackgroundColor3 = theme.SurfaceElevated })
            end
        end)
        self.Button.MouseLeave:Connect(function()
            if window.ActiveTab ~= self then
                Tween.Play(self.Button, theme.TweenFast, { BackgroundColor3 = theme.Surface })
            end
        end)
        self.Button.MouseButton1Click:Connect(function()
            window:SelectTab(self)
        end)
        self.Page = Create.New("ScrollingFrame", {
            Name = self.Name .. "Page",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            CanvasSize = UDim2.fromOffset(0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = theme.Border,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            Visible = false,
            Parent = window.Content,
            Children = {
                Create.New("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 8),
                }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 16),
                    PaddingRight = UDim.new(0, 16),
                    PaddingTop = UDim.new(0, 16),
                    PaddingBottom = UDim.new(0, 16),
                }),
            },
        })
        return self
    end
    function Tab.RegisterElement(name, factoryFn)
        Tab[name] = function(self, opts)
            local element = factoryFn(self, opts)
            table.insert(self.Elements, element)
            if element and element.Instance then
                element.Instance.LayoutOrder = #self.Elements
            end
            return element
        end
    end
    return Tab
end)()
local __mod_Components_ProfileCard = (function()
    local cloneref = (cloneref or clonereference or function(inst) return inst end)
    local Players = cloneref(game:GetService("Players"))
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Tab = __mod_Tab
    local Theme_ = Create.Theme
    local DEVELOPER_CREDIT = "Discord: @falsocrime"
    Tab.RegisterElement("CreateProfileCard", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local localPlayer = Players.LocalPlayer
        local hideAvatar = opts.HideAvatar == true
        local hideUsername = opts.HideUsername == true
        local showCredit = opts.ShowCredit == true or opts.Credit ~= nil
        local Holder = Create.New("Frame", {
            Name = "ProfileCard",
            BackgroundColor3 = Theme_("Surface"),
            Size = UDim2.new(1, 0, 0, 96),
            Parent = tab.Page,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("BorderStrong"), Thickness = 1, Transparency = 0.4 }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 12),
                    PaddingTop = UDim.new(0, 12),
                    PaddingBottom = UDim.new(0, 12),
                    PaddingRight = UDim.new(0, 12),
                }),
            },
        })
        local Avatar = Create.New("ImageLabel", {
            Name = "Avatar",
            BackgroundColor3 = Theme_("SurfaceElevated"),
            Size = UDim2.fromOffset(72, 72),
            Image = "",
            Parent = Holder,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("BorderStrong"), Thickness = 1, Transparency = 0.3 }),
            },
        })
        local function loadAvatar()
            if hideAvatar then
                Avatar.Image = ""
                return
            end
            task.spawn(function()
                local ok, content = pcall(function()
                    return Players:GetUserThumbnailAsync(
                        localPlayer.UserId,
                        Enum.ThumbnailType.AvatarBust,
                        Enum.ThumbnailSize.Size420x420
                    )
                end)
                Avatar.Image = (ok and content) or "rbxasset://textures/ui/GuiImagePlaceholder.png"
            end)
        end
        loadAvatar()
        local TextHolder = Create.New("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(84, 0),
            Size = UDim2.new(1, -84, 1, 0),
            Parent = Holder,
        })
        local Greeting = Create.New("TextLabel", {
            Name = "Greeting",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 4),
            Size = UDim2.new(1, 0, 0, 20),
            Font = theme.FontSemibold,
            Text = hideUsername and "Hey, [hidden] !" or ("Hey, " .. localPlayer.DisplayName .. " !"),
            TextColor3 = theme.Text,
            TextSize = 15,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = TextHolder,
        })
        Create.New("TextLabel", {
            Name = "UserId",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 26),
            Size = UDim2.new(1, 0, 0, 16),
            Font = theme.Font,
            Text = "@" .. localPlayer.Name,
            TextColor3 = theme.TextSecondary,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = TextHolder,
        })
        if showCredit then
            Create.New("TextLabel", {
                Name = "DeveloperCredit",
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0, 1),
                Position = UDim2.new(0, 0, 1, 0),
                Size = UDim2.new(1, 0, 0, 16),
                Font = theme.Font,
                Text = opts.Credit or DEVELOPER_CREDIT,
                TextColor3 = theme.TextDisabled,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = TextHolder,
            })
        end
        local api = {
            Instance = Holder,
            SetHideAvatar = function(_, value)
                hideAvatar = value
                loadAvatar()
            end,
            SetHideUsername = function(_, value)
                hideUsername = value
                Greeting.Text = hideUsername and "Hey, [hidden] !" or ("Hey, " .. localPlayer.DisplayName .. " !")
            end,
        }
        return api
    end)
    Tab.RegisterElement("CreateCredit", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local Label = Create.New("TextLabel", {
            Name = "Credit",
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Font = theme.Font,
            Text = opts.Text or DEVELOPER_CREDIT,
            TextColor3 = Theme_("TextDisabled"),
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Center,
            Parent = tab.Page,
        })
        return { Instance = Label }
    end)
end)()
local __mod_Utilities_HelpButton = (function()
    local cloneref = (cloneref or clonereference or function(inst) return inst end)
    local GuiService = cloneref(game:GetService("GuiService"))
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Theme_ = Create.Theme
    local HelpButton = {}
    local TOOLTIP_WIDTH = 220
    local TOOLTIP_GAP = 6
    function HelpButton.Attach(parent, helpText, position)
        if not helpText or helpText == "" then
            return nil
        end
        local theme = Create.GetTheme()
        local Button = Create.New("TextButton", {
            Name = "Help",
            BackgroundColor3 = Theme_("SurfaceElevated"),
            AutoButtonColor = false,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = position or UDim2.new(1, -6, 0.5, 0),
            Size = UDim2.fromOffset(18, 18),
            Font = theme.FontBold,
            Text = "?",
            TextColor3 = theme.TextSecondary,
            TextSize = 11,
            ZIndex = 6,
            Parent = parent,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
            },
        })
        Tween.ApplyHoverPress(Button, {
            Normal = theme.SurfaceElevated,
            Hover = theme.SurfaceHover,
        }, theme)
        local Tooltip = nil
        local function ensureTooltip()
            if Tooltip then
                return Tooltip
            end
            local screenGui = Button:FindFirstAncestorOfClass("ScreenGui")
            if not screenGui then
                return nil
            end
            Tooltip = Create.New("TextLabel", {
                Name = "HelpTooltip",
                BackgroundColor3 = Theme_("SurfaceElevated"),
                AnchorPoint = Vector2.new(1, 0),
                Size = UDim2.fromOffset(TOOLTIP_WIDTH, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                Font = theme.Font,
                Text = helpText,
                TextColor3 = theme.Text,
                TextSize = 12,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
                Visible = false,
                ZIndex = 500,
                Parent = screenGui,
                Children = {
                    Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                    Create.New("UIStroke", { Color = Theme_("BorderStrong"), Thickness = 1, Transparency = 0.2 }),
                    Create.New("UIPadding", {
                        PaddingLeft = UDim.new(0, 10),
                        PaddingRight = UDim.new(0, 10),
                        PaddingTop = UDim.new(0, 8),
                        PaddingBottom = UDim.new(0, 8),
                    }),
                },
            })
            return Tooltip
        end
        local function reposition()
            if not Tooltip then
                return
            end
            local insetTop = select(1, GuiService:GetGuiInset()).Y
            local buttonAbs = Button.AbsolutePosition
            local buttonSize = Button.AbsoluteSize
            local camera = workspace.CurrentCamera
            local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
            local targetRight = buttonAbs.X + buttonSize.X
            local targetTop = buttonAbs.Y + buttonSize.Y + TOOLTIP_GAP + insetTop
            targetRight = math.clamp(targetRight, TOOLTIP_WIDTH + 8, viewport.X - 8)
            Tooltip.Position = UDim2.fromOffset(targetRight, targetTop)
        end
        local visible = false
        local hideTask = nil
        local function show()
            if hideTask then
                task.cancel(hideTask)
                hideTask = nil
            end
            if not ensureTooltip() then
                return
            end
            visible = true
            reposition()
            Tooltip.Visible = true
        end
        local function hide()
            visible = false
            hideTask = task.delay(0.1, function()
                if not visible and Tooltip then
                    Tooltip.Visible = false
                end
            end)
        end
        Button.MouseButton1Click:Connect(function()
            if visible then
                hide()
            else
                show()
            end
        end)
        Button.MouseLeave:Connect(function()
            task.delay(1.5, function()
                if visible then
                    hide()
                end
            end)
        end)
        Button:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
            if visible then
                reposition()
            end
        end)
        task.spawn(function()
            while Button.Parent do
                if visible and Button.AbsoluteSize.X == 0 then
                    visible = false
                    if Tooltip then
                        Tooltip.Visible = false
                    end
                end
                task.wait(0.25)
            end
        end)
        Button.AncestryChanged:Connect(function(_, newParent)
            if not newParent and Tooltip then
                Tooltip:Destroy()
                Tooltip = nil
                visible = false
            end
        end)
        return Button
    end
    return HelpButton
end)()
local __mod_Elements_Button = (function()
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local HelpButton = __mod_Utilities_HelpButton
    local Tab = __mod_Tab
    local Theme_ = Create.Theme
    Tab.RegisterElement("CreateButton", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local hasDescription = opts.Description ~= nil and opts.Description ~= ""
        local hasHelp = opts.Help ~= nil and opts.Help ~= ""
        local rightMargin = hasHelp and 46 or 20
        local Holder = Create.New("TextButton", {
            Name = "Button_" .. (opts.Name or "Button"),
            BackgroundColor3 = Theme_("Surface"),
            AutoButtonColor = false,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Text = "",
            Parent = tab.Page,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1, Transparency = 0.5 }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 12),
                    PaddingRight = UDim.new(0, 12),
                    PaddingTop = UDim.new(0, hasDescription and 8 or 10),
                    PaddingBottom = UDim.new(0, hasDescription and 8 or 10),
                }),
            },
        })
        local TextHolder = Create.New("Frame", {
            Name = "TextHolder",
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = Holder,
            Children = {
                Create.New("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 2),
                }),
            },
        })
        local NameLabel = Create.New("TextLabel", {
            Name = "NameLabel",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -rightMargin, 0, 18),
            Font = theme.FontSemibold,
            Text = opts.Name or "Button",
            TextColor3 = theme.Text,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Center,
            LayoutOrder = 1,
            Parent = TextHolder,
        })
        if hasDescription then
            Create.New("TextLabel", {
                Name = "DescriptionLabel",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, -rightMargin, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                Font = theme.Font,
                Text = opts.Description,
                TextColor3 = theme.TextSecondary,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
                TextWrapped = true,
                LayoutOrder = 2,
                Parent = TextHolder,
            })
        end
        Tween.ApplyHoverPress(Holder, {
            Normal = theme.Surface,
            Hover = theme.SurfaceElevated,
            Press = theme.SurfaceHover,
        }, theme)
        HelpButton.Attach(Holder, opts.Help)
        Holder.MouseButton1Click:Connect(function()
            if opts.Callback then
                task.spawn(opts.Callback)
            end
        end)
        local api = {
            Instance = Holder,
            SetName = function(_, name)
                NameLabel.Text = name
            end,
        }
        return api
    end)
end)()
local __mod_Utilities_Signal = (function()
    local Signal = {}
    Signal.__index = Signal
    function Signal.new()
        return setmetatable({
            _handlers = {},
        }, Signal)
    end
    function Signal:Connect(fn)
        local handler = { fn = fn }
        table.insert(self._handlers, handler)
        local signal = self
        local connection = {}
        function connection:Disconnect()
            local idx = table.find(signal._handlers, handler)
            if idx then
                table.remove(signal._handlers, idx)
            end
        end
        setmetatable(connection, { __index = function(_, k)
            if k == "Disconnect" then
                return connection.Disconnect
            end
        end })
        return connection
    end
    function Signal:Fire(...)
        local handlers = table.clone(self._handlers)
        for _, handler in handlers do
            task.spawn(handler.fn, ...)
        end
    end
    function Signal:DisconnectAll()
        table.clear(self._handlers)
    end
    return Signal
end)()
local __mod_Elements_ColorPicker = (function()
    local cloneref = (cloneref or clonereference or function(inst) return inst end)
    local UserInputService = cloneref(game:GetService("UserInputService"))
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Signal = __mod_Utilities_Signal
    local HelpButton = __mod_Utilities_HelpButton
    local Tab = __mod_Tab
    local Theme_ = Create.Theme
    Tab.RegisterElement("CreateColorPicker", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local color = opts.Default or Color3.new(1, 1, 1)
        local h, s, v = color:ToHSV()
        local isOpen = false
        local Holder = Create.New("Frame", {
            Name = "ColorPicker_" .. (opts.Name or "ColorPicker"),
            BackgroundColor3 = Theme_("Surface"),
            Size = UDim2.new(1, 0, 0, 42),
            ZIndex = 5,
            ClipsDescendants = false,
            Parent = tab.Page,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1, Transparency = 0.5 }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 12),
                    PaddingRight = UDim.new(0, 12),
                }),
            },
        })
        local hasHelp = opts.Help ~= nil and opts.Help ~= ""
        local previewOffset = hasHelp and -26 or 0
        Create.New("TextLabel", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(1, -50, 1, 0),
            Font = theme.FontSemibold,
            Text = opts.Name or "Color",
            TextColor3 = theme.Text,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = Holder,
        })
        HelpButton.Attach(Holder, opts.Help)
        local Preview = Create.New("TextButton", {
            Name = "Preview",
            AutoButtonColor = false,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, previewOffset, 0.5, 0),
            Size = UDim2.fromOffset(28, 28),
            BackgroundColor3 = color,
            Text = "",
            Parent = Holder,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1 }),
            },
        })
        local Popup = Create.New("Frame", {
            Name = "Popup",
            BackgroundColor3 = Theme_("SurfaceElevated"),
            Position = UDim2.new(1, 0, 1, 6),
            AnchorPoint = Vector2.new(1, 0),
            Size = UDim2.fromOffset(180, 0),
            ClipsDescendants = true,
            Visible = false,
            ZIndex = 20,
            Parent = Holder,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1 }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 10),
                    PaddingRight = UDim.new(0, 10),
                    PaddingTop = UDim.new(0, 10),
                    PaddingBottom = UDim.new(0, 10),
                }),
            },
        })
        local SVBox = Create.New("Frame", {
            Name = "SVBox",
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.new(1, 0, 0, 100),
            BackgroundColor3 = Color3.fromHSV(h, 1, 1),
            ClipsDescendants = true,
            Parent = Popup,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
            },
        })
        Create.New("UIGradient", {
            Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(1, 1, 1)),
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0),
                NumberSequenceKeypoint.new(1, 1),
            }),
            Parent = SVBox,
        })
        local BlackOverlay = Create.New("Frame", {
            Name = "BlackOverlay",
            BackgroundColor3 = Color3.new(0, 0, 0),
            Size = UDim2.fromScale(1, 1),
            Parent = SVBox,
            Children = {
                Create.New("UIGradient", {
                    Rotation = 90,
                    Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.new(0, 0, 0)),
                    Transparency = NumberSequence.new({
                        NumberSequenceKeypoint.new(0, 1),
                        NumberSequenceKeypoint.new(1, 0),
                    }),
                }),
            },
        })
        local SVCursor = Create.New("Frame", {
            Name = "Cursor",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(10, 10),
            BackgroundColor3 = Color3.new(1, 1, 1),
            ZIndex = 21,
            Parent = SVBox,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
                Create.New("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5 }),
            },
        })
        local HueTrack = Create.New("Frame", {
            Name = "HueTrack",
            Position = UDim2.fromOffset(0, 112),
            Size = UDim2.new(1, 0, 0, 14),
            Parent = Popup,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
                Create.New("UIGradient", {
                    Color = ColorSequence.new({
                        ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
                        ColorSequenceKeypoint.new(1/6, Color3.fromHSV(1/6, 1, 1)),
                        ColorSequenceKeypoint.new(2/6, Color3.fromHSV(2/6, 1, 1)),
                        ColorSequenceKeypoint.new(3/6, Color3.fromHSV(3/6, 1, 1)),
                        ColorSequenceKeypoint.new(4/6, Color3.fromHSV(4/6, 1, 1)),
                        ColorSequenceKeypoint.new(5/6, Color3.fromHSV(5/6, 1, 1)),
                        ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
                    }),
                }),
            },
        })
        local HueCursor = Create.New("Frame", {
            Name = "HueCursor",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(h, 0, 0.5, 0),
            Size = UDim2.fromOffset(6, 18),
            BackgroundColor3 = Color3.new(1, 1, 1),
            Parent = HueTrack,
            Children = {
                Create.New("UICorner", { CornerRadius = UDim.new(0, 3) }),
                Create.New("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1 }),
            },
        })
        local changedSignal = Signal.new()
        local function updateColor(fire)
            color = Color3.fromHSV(h, s, v)
            Preview.BackgroundColor3 = color
            SVBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
            if fire ~= false then
                if opts.Callback then
                    task.spawn(opts.Callback, color)
                end
                changedSignal:Fire(color)
            end
        end
        local function positionCursors()
            SVCursor.Position = UDim2.new(s, 0, 1 - v, 0)
            HueCursor.Position = UDim2.new(h, 0, 0.5, 0)
        end
        positionCursors()
        local api = {
            Instance = Holder,
            Value = color,
            OnChanged = function(_, fn)
                return changedSignal:Connect(fn)
            end,
        }
        api.SetValue = function(_, newColor)
            color = newColor
            h, s, v = color:ToHSV()
            positionCursors()
            updateColor(false)
        end
        Preview.MouseButton1Click:Connect(function()
            isOpen = not isOpen
            Popup.Visible = true
            Tween.Play(Popup, theme.TweenNormal, { Size = isOpen and UDim2.fromOffset(180, 140) or UDim2.fromOffset(180, 0) })
            if not isOpen then
                task.delay(0.2, function()
                    if not isOpen then
                        Popup.Visible = false
                    end
                end)
            end
        end)
        local draggingSV, draggingHue = false, false
        local function isPointerInput(input)
            return input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
        end
        local function updateSVFromInput(pos)
            local absPos, absSize = SVBox.AbsolutePosition, SVBox.AbsoluteSize
            s = math.clamp((pos.X - absPos.X) / absSize.X, 0, 1)
            v = 1 - math.clamp((pos.Y - absPos.Y) / absSize.Y, 0, 1)
            positionCursors()
            updateColor(true)
        end
        local function updateHueFromInput(pos)
            local absPos, absSize = HueTrack.AbsolutePosition, HueTrack.AbsoluteSize
            h = math.clamp((pos.X - absPos.X) / absSize.X, 0, 1)
            positionCursors()
            updateColor(true)
        end
        SVBox.InputBegan:Connect(function(input)
            if not isPointerInput(input) then return end
            draggingSV = true
            updateSVFromInput(input.Position)
        end)
        HueTrack.InputBegan:Connect(function(input)
            if not isPointerInput(input) then return end
            draggingHue = true
            updateHueFromInput(input.Position)
        end)
        local dragChangedConn = UserInputService.InputChanged:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
                return
            end
            if draggingSV then
                updateSVFromInput(input.Position)
            elseif draggingHue then
                updateHueFromInput(input.Position)
            end
        end)
        local dragEndedConn = UserInputService.InputEnded:Connect(function(input)
            if isPointerInput(input) then
                draggingSV = false
                draggingHue = false
            end
        end)
        Holder.AncestryChanged:Connect(function(_, newParent)
            if not newParent then
                draggingSV = false
                draggingHue = false
                if dragChangedConn then
                    dragChangedConn:Disconnect()
                    dragChangedConn = nil
                end
                if dragEndedConn then
                    dragEndedConn:Disconnect()
                    dragEndedConn = nil
                end
            end
        end)
        return api
    end)
end)()
local __mod_Elements_Dropdown = (function()
    local cloneref = (cloneref or clonereference or function(inst) return inst end)
    local UserInputService = cloneref(game:GetService("UserInputService"))
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Signal = __mod_Utilities_Signal
    local HelpButton = __mod_Utilities_HelpButton
    local Tab = __mod_Tab
    local Theme_ = Create.Theme
    local OpenDropdown = nil
    Tab.RegisterElement("CreateDropdown", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local values = opts.Options or opts.Values or {}
        local multi = opts.Multi == true
        local isOpen = false
        local hasHelp = opts.Help ~= nil and opts.Help ~= ""
        local labelRightMargin = hasHelp and 44 or 24
        local selected = {}
        if multi then
            if typeof(opts.Default) == "table" then
                for _, v in opts.Default do
                    selected[v] = true
                end
            end
        else
            selected.single = opts.Default or values[1]
        end
        local function displayText()
            if multi then
                local names = {}
                for _, v in values do
                    if selected[v] then
                        table.insert(names, v)
                    end
                end
                if #names == 0 then
                    return opts.Placeholder or "None selected"
                end
                return table.concat(names, ", ")
            end
            return selected.single or opts.Placeholder or "Select..."
        end
        local Holder = Create.New("Frame", {
            Name = "Dropdown_" .. (opts.Name or "Dropdown"),
            BackgroundColor3 = Theme_("Surface"),
            Size = UDim2.new(1, 0, 0, 42),
            ClipsDescendants = false,
            ZIndex = 5,
            Parent = tab.Page,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1, Transparency = 0.5 }),
            },
        })
        Create.New("TextLabel", {
            Name = "NameLabel",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 4),
            Size = UDim2.new(1, -24, 0, 14),
            Font = theme.Font,
            Text = opts.Name or "Dropdown",
            TextColor3 = theme.TextSecondary,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = Holder,
        })
        local SelectedLabel = Create.New("TextLabel", {
            Name = "SelectedLabel",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 18),
            Size = UDim2.new(1, -(labelRightMargin + 10), 0, 18),
            Font = theme.FontSemibold,
            Text = displayText(),
            TextColor3 = theme.Text,
            TextSize = 13,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = Holder,
        })
        local Chevron = Create.New("TextLabel", {
            Name = "Chevron",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -labelRightMargin, 0.5, 0),
            Size = UDim2.fromOffset(14, 14),
            Font = theme.FontBold,
            Text = "v",
            TextColor3 = theme.TextSecondary,
            TextSize = 11,
            Parent = Holder,
        })
        HelpButton.Attach(Holder, opts.Help, UDim2.new(1, -6, 0, 12))
        local HitArea = Create.New("TextButton", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Text = "",
            ZIndex = 4,
            Parent = Holder,
        })
        local itemHeight = 30
        local maxVisible = opts.MaxVisibleItems or 6
        local listHeight = math.min(#values, maxVisible) * itemHeight
        local List = Create.New("ScrollingFrame", {
            Name = "List",
            BackgroundColor3 = Theme_("SurfaceElevated"),
            Position = UDim2.new(0, 0, 1, 4),
            Size = UDim2.new(1, 0, 0, 0),
            ClipsDescendants = true,
            CanvasSize = UDim2.fromOffset(0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = theme.Border,
            Visible = false,
            ZIndex = 10,
            Parent = Holder,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1 }),
                Create.New("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
            },
        })
        local changedSignal = Signal.new()
        local itemButtons = {}
        local function refreshItemVisuals()
            for value, btn in itemButtons do
                local isSelected = multi and selected[value] or (not multi and selected.single == value)
                btn.BackgroundColor3 = isSelected and theme.SurfaceHover or theme.SurfaceElevated
                local check = btn:FindFirstChild("Check")
                if check then
                    check.Visible = isSelected
                end
            end
        end
        local function fireChange()
            local value
            if multi then
                value = table.clone(selected)
            else
                value = selected.single
            end
            if opts.Callback then
                task.spawn(opts.Callback, value)
            end
            changedSignal:Fire(value)
        end
        local function selectValue(value)
            if multi then
                if selected[value] then
                    selected[value] = nil
                else
                    selected[value] = true
                end
            else
                selected.single = value
            end
            SelectedLabel.Text = displayText()
            refreshItemVisuals()
            fireChange()
        end
        local function buildItems(newValues)
            values = newValues or {}
            for _, child in List:GetChildren() do
                if child:IsA("GuiObject") then
                    child:Destroy()
                end
            end
            itemButtons = {}
            listHeight = math.min(#values, maxVisible) * itemHeight
            for index, value in values do
                local Item = Create.New("TextButton", {
                    Name = "Item",
                    LayoutOrder = index,
                    BackgroundColor3 = Theme_("SurfaceElevated"),
                    AutoButtonColor = false,
                    Size = UDim2.new(1, 0, 0, itemHeight),
                    Text = "",
                    ZIndex = 11,
                    Parent = List,
                })
                Create.New("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(10, 0),
                    Size = UDim2.new(1, -30, 1, 0),
                    Font = theme.Font,
                    Text = tostring(value),
                    TextColor3 = theme.Text,
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Parent = Item,
                })
                Create.New("TextLabel", {
                    Name = "Check",
                    BackgroundTransparency = 1,
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -8, 0.5, 0),
                    Size = UDim2.fromOffset(16, 16),
                    Font = theme.FontBold,
                    Text = "✓",
                    TextColor3 = theme.Accent,
                    TextSize = 13,
                    Visible = false,
                    Parent = Item,
                })
                Tween.ApplyHoverPress(Item, {
                    Normal = theme.SurfaceElevated,
                    Hover = theme.SurfaceHover,
                }, theme)
                Item.MouseButton1Click:Connect(function()
                    selectValue(value)
                    if not multi then
                        close()
                    end
                end)
                itemButtons[value] = Item
            end
            refreshItemVisuals()
        end
        buildItems(values)
        local open, close
        function close()
            isOpen = false
            Tween.Play(List, theme.TweenFast, { Size = UDim2.new(1, 0, 0, 0) })
            Tween.Play(Chevron, theme.TweenFast, { Rotation = 0 })
            task.delay(0.15, function()
                if not isOpen then
                    List.Visible = false
                end
            end)
            OpenDropdown = nil
        end
        function open()
            if OpenDropdown then
                OpenDropdown()
            end
            isOpen = true
            List.Visible = true
            Tween.Play(List, theme.TweenNormal, { Size = UDim2.new(1, 0, 0, listHeight) })
            Tween.Play(Chevron, theme.TweenFast, { Rotation = 180 })
            OpenDropdown = close
        end
        HitArea.MouseButton1Click:Connect(function()
            if isOpen then
                close()
            else
                open()
            end
        end)
        local function getBasePlayerGui()
            local ancestor = Holder:FindFirstAncestorWhichIsA("BasePlayerGui")
            if ancestor then
                return ancestor
            end
            return cloneref(game:GetService("Players")).LocalPlayer:FindFirstChildOfClass("PlayerGui")
        end
        local outsideInputConn = UserInputService.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
                return
            end
            if not isOpen then
                return
            end
            task.defer(function()
                if not isOpen then
                    return
                end
                local basePlayerGui = getBasePlayerGui()
                local mousePos = UserInputService:GetMouseLocation()
                local hitObjects = basePlayerGui and basePlayerGui:GetGuiObjectsAtPosition(mousePos.X, mousePos.Y) or {}
                local overDropdown = false
                for _, obj in hitObjects do
                    if obj == HitArea or obj:IsDescendantOf(List) then
                        overDropdown = true
                        break
                    end
                end
                if not overDropdown then
                    close()
                end
            end)
        end)
        Holder.AncestryChanged:Connect(function(_, newParent)
            if not newParent then
                if outsideInputConn then
                    outsideInputConn:Disconnect()
                    outsideInputConn = nil
                end
            end
        end)
        local api = {
            Instance = Holder,
            OnChanged = function(_, fn)
                return changedSignal:Connect(fn)
            end,
        }
        api.SetOptions = function(_, newOptions)
            buildItems(newOptions)
            SelectedLabel.Text = displayText()
        end
        api.Refresh = api.SetOptions
        api.SetValue = function(_, value)
            if multi and typeof(value) == "table" then
                selected = {}
                for _, v in value do
                    selected[v] = true
                end
            else
                selected.single = value
            end
            SelectedLabel.Text = displayText()
            refreshItemVisuals()
        end
        api.GetValue = function()
            if multi then
                return table.clone(selected)
            end
            return selected.single
        end
        return api
    end)
end)()
local __mod_Elements_Input = (function()
    local Create = __mod_Utilities_Create
    local Signal = __mod_Utilities_Signal
    local HelpButton = __mod_Utilities_HelpButton
    local Tab = __mod_Tab
    local Theme_ = Create.Theme
    Tab.RegisterElement("CreateInput", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local Holder = Create.New("Frame", {
            Name = "Input_" .. (opts.Name or "Input"),
            BackgroundColor3 = Theme_("Surface"),
            Size = UDim2.new(1, 0, 0, 42),
            Parent = tab.Page,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1, Transparency = 0.5 }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 12),
                    PaddingRight = UDim.new(0, 12),
                }),
            },
        })
        HelpButton.Attach(Holder, opts.Help)
        Create.New("TextLabel", {
            Name = "NameLabel",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(0.4, 0, 1, 0),
            Font = theme.FontSemibold,
            Text = opts.Name or "Input",
            TextColor3 = theme.Text,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = Holder,
        })
        local hasHelp = opts.Help ~= nil and opts.Help ~= ""
        local boxWidthScale = hasHelp and 0.47 or 0.55
        local boxOffset = hasHelp and -26 or 0
        local Box = Create.New("TextBox", {
            Name = "Box",
            BackgroundColor3 = Theme_("SurfaceElevated"),
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, boxOffset, 0.5, 0),
            Size = UDim2.new(boxWidthScale, 0, 0, 28),
            Font = theme.Font,
            Text = tostring(opts.Default or ""),
            PlaceholderText = opts.Placeholder or "",
            PlaceholderColor3 = theme.TextDisabled,
            TextColor3 = theme.Text,
            TextSize = 13,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ClearTextOnFocus = opts.ClearTextOnFocus == true,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = Holder,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
            },
        })
        local changedSignal = Signal.new()
        if opts.Numeric then
            Box:GetPropertyChangedSignal("Text"):Connect(function()
                local filtered = Box.Text:gsub("[^%d%.%-]", "")
                if filtered ~= Box.Text then
                    Box.Text = filtered
                end
            end)
        end
        local api = {
            Instance = Holder,
            Value = opts.Default or "",
            OnChanged = function(_, fn)
                return changedSignal:Connect(fn)
            end,
        }
        local function commit()
            local text = Box.Text
            if text == "" and opts.AllowEmpty == false then
                text = tostring(opts.Default or "")
                Box.Text = text
            end
            if opts.Numeric and text ~= "" then
                local num = tonumber(text)
                if num then
                    if opts.Min then
                        num = math.max(num, opts.Min)
                    end
                    if opts.Max then
                        num = math.min(num, opts.Max)
                    end
                    text = tostring(num)
                    Box.Text = text
                elseif opts.AllowEmpty == false or opts.Default ~= nil then
                    text = tostring(opts.Default or 0)
                    Box.Text = text
                end
            end
            api.Value = text
            if opts.Callback then
                task.spawn(opts.Callback, text)
            end
            changedSignal:Fire(text)
        end
        Box.FocusLost:Connect(function(enterPressed)
            if opts.Finished and not enterPressed then
                return
            end
            commit()
        end)
        api.SetValue = function(_, text)
            Box.Text = tostring(text)
            commit()
        end
        return api
    end)
end)()
local __mod_Elements_KeyBind = (function()
    local cloneref = (cloneref or clonereference or function(inst) return inst end)
    local UserInputService = cloneref(game:GetService("UserInputService"))
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Signal = __mod_Utilities_Signal
    local HelpButton = __mod_Utilities_HelpButton
    local Tab = __mod_Tab
    local Theme_ = Create.Theme
    local MouseButtonNames = {
        [Enum.UserInputType.MouseButton1] = "MB1",
        [Enum.UserInputType.MouseButton2] = "MB2",
        [Enum.UserInputType.MouseButton3] = "MB3",
    }
    local function inputToLabel(input)
        if MouseButtonNames[input.UserInputType] then
            return MouseButtonNames[input.UserInputType]
        elseif input.UserInputType == Enum.UserInputType.Keyboard then
            return input.KeyCode.Name
        end
        return nil
    end
    Tab.RegisterElement("CreateKeyBind", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local currentKey = opts.Default or "None"
        local listening = false
        local Holder = Create.New("Frame", {
            Name = "KeyBind_" .. (opts.Name or "KeyBind"),
            BackgroundColor3 = Theme_("Surface"),
            Size = UDim2.new(1, 0, 0, 42),
            Parent = tab.Page,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1, Transparency = 0.5 }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 12),
                    PaddingRight = UDim.new(0, 12),
                }),
            },
        })
        local hasHelp = opts.Help ~= nil and opts.Help ~= ""
        local keyButtonOffset = hasHelp and -26 or 0
        Create.New("TextLabel", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(0.5, 0, 1, 0),
            Font = theme.FontSemibold,
            Text = opts.Name or "KeyBind",
            TextColor3 = theme.Text,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = Holder,
        })
        HelpButton.Attach(Holder, opts.Help)
        local KeyButton = Create.New("TextButton", {
            Name = "KeyButton",
            BackgroundColor3 = Theme_("SurfaceElevated"),
            AutoButtonColor = false,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, keyButtonOffset, 0.5, 0),
            Size = UDim2.fromOffset(90, 28),
            Font = theme.Font,
            Text = tostring(currentKey),
            TextColor3 = theme.Text,
            TextSize = 12,
            Parent = Holder,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
            },
        })
        Tween.ApplyHoverPress(KeyButton, {
            Normal = theme.SurfaceElevated,
            Hover = theme.SurfaceHover,
        }, theme)
        local changedSignal = Signal.new()
        local api = {
            Instance = Holder,
            Value = currentKey,
            OnChanged = function(_, fn)
                return changedSignal:Connect(fn)
            end,
        }
        local function setKey(newKey, fire)
            currentKey = newKey
            api.Value = newKey
            KeyButton.Text = tostring(newKey)
            if fire ~= false then
                if opts.Callback then
                    task.spawn(opts.Callback, newKey)
                end
                changedSignal:Fire(newKey)
            end
        end
        api.SetValue = function(_, newKey)
            setKey(newKey, true)
        end
        local inputConn = nil
        local function startListening()
            listening = true
            KeyButton.Text = "..."
            KeyButton.TextColor3 = theme.Accent
            inputConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
                if input.UserInputType ~= Enum.UserInputType.Keyboard
                    and not MouseButtonNames[input.UserInputType] then
                    return
                end
                local label = inputToLabel(input)
                if not label then
                    return
                end
                listening = false
                KeyButton.TextColor3 = theme.Text
                setKey(label, true)
                if inputConn then
                    inputConn:Disconnect()
                    inputConn = nil
                end
            end)
        end
        local triggerConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
            if gameProcessed or listening or currentKey == "None" or currentKey == "" then
                return
            end
            local label = inputToLabel(input)
            if label and label == currentKey then
                if opts.Callback then
                    task.spawn(opts.Callback, currentKey)
                end
            end
        end)
        Holder.AncestryChanged:Connect(function(_, newParent)
            if not newParent then
                if triggerConn then
                    triggerConn:Disconnect()
                    triggerConn = nil
                end
                if inputConn then
                    inputConn:Disconnect()
                    inputConn = nil
                end
            end
        end)
        KeyButton.MouseButton1Click:Connect(function()
            if listening then
                return
            end
            startListening()
        end)
        return api
    end)
end)()
local __mod_Elements_Label = (function()
    local Create = __mod_Utilities_Create
    local Tab = __mod_Tab
    local Theme_ = Create.Theme
    Tab.RegisterElement("CreateLabel", function(tab, opts)
        if typeof(opts) == "string" then
            opts = { Text = opts }
        end
        opts = opts or {}
        local theme = Create.GetTheme()
        local Label = Create.New("TextLabel", {
            Name = "Label",
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Font = theme.Font,
            Text = opts.Text or "",
            TextColor3 = Theme_("TextSecondary"),
            TextSize = 13,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = tab.Page,
        })
        return {
            Instance = Label,
            SetText = function(_, text)
                Label.Text = text
            end,
        }
    end)
    Tab.RegisterElement("CreateParagraph", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local Holder = Create.New("Frame", {
            Name = "Paragraph_" .. (opts.Title or "Paragraph"),
            BackgroundColor3 = Theme_("Surface"),
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = tab.Page,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1, Transparency = 0.5 }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 12),
                    PaddingRight = UDim.new(0, 12),
                    PaddingTop = UDim.new(0, 10),
                    PaddingBottom = UDim.new(0, 10),
                }),
                Create.New("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 4),
                }),
            },
        })
        if opts.Title then
            Create.New("TextLabel", {
                BackgroundTransparency = 1,
                AutomaticSize = Enum.AutomaticSize.Y,
                Size = UDim2.new(1, 0, 0, 0),
                Font = theme.FontSemibold,
                Text = opts.Title,
                TextColor3 = theme.Text,
                TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextWrapped = true,
                LayoutOrder = 1,
                Parent = Holder,
            })
        end
        local BodyLabel = Create.New("TextLabel", {
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Font = theme.Font,
            Text = opts.Text or "",
            TextColor3 = theme.TextSecondary,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextWrapped = true,
            LayoutOrder = 2,
            Parent = Holder,
        })
        return {
            Instance = Holder,
            SetText = function(_, text)
                BodyLabel.Text = text
            end,
        }
    end)
    Tab.RegisterElement("CreateDivider", function(tab, _opts)
        local theme = Create.GetTheme()
        local Divider = Create.New("Frame", {
            Name = "Divider",
            BackgroundColor3 = Theme_("Border"),
            Size = UDim2.new(1, 0, 0, 1),
            Parent = tab.Page,
        })
        return { Instance = Divider }
    end)
    Tab.RegisterElement("CreateSection", function(tab, opts)
        if typeof(opts) == "string" then
            opts = { Name = opts }
        end
        opts = opts or {}
        local theme = Create.GetTheme()
        local Holder = Create.New("Frame", {
            Name = "Section_" .. (opts.Name or "Section"),
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = tab.Page,
        })
        Create.New("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 20),
            Font = theme.FontSemibold,
            Text = (opts.Name or "Section"):upper(),
            TextColor3 = Theme_("TextSecondary"),
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = Holder,
        })
        return { Instance = Holder }
    end)
    Tab.RegisterElement("CreateTitledDivider", function(tab, opts)
        if typeof(opts) == "string" then
            opts = { Text = opts }
        end
        opts = opts or {}
        local theme = Create.GetTheme()
        local Holder = Create.New("Frame", {
            Name = "TitledDivider_" .. (opts.Text or "Divider"),
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 20),
            Parent = tab.Page,
            Children = {
                Create.New("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal,
                    VerticalAlignment = Enum.VerticalAlignment.Center,
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 10),
                }),
            },
        })
        local function makeLine(order)
            return Create.New("Frame", {
                Name = "Line",
                BackgroundColor3 = Theme_("Border"),
                BorderSizePixel = 0,
                Size = UDim2.new(0, 0, 0, 1),
                LayoutOrder = order,
                Parent = Holder,
                Children = {
                    Create.New("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
                },
            })
        end
        makeLine(1)
        local TextLabel = Create.New("TextLabel", {
            Name = "Text",
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.new(0, 0, 1, 0),
            Font = theme.FontSemibold,
            Text = opts.Text or "",
            TextColor3 = Theme_("TextSecondary"),
            TextSize = 11,
            LayoutOrder = 2,
            Parent = Holder,
        })
        makeLine(3)
        return {
            Instance = Holder,
            SetText = function(_, text)
                TextLabel.Text = text or ""
            end,
        }
    end)
end)()
local __mod_Elements_ListItem = (function()
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Tab = __mod_Tab
    local Theme_ = Create.Theme
    local ACTION_SIZE = 30
    local ACTION_GAP = 6
    Tab.RegisterElement("CreateListItem", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local hasAccent = opts.AccentColor ~= nil
        local hasBadge = opts.Badge ~= nil and tostring(opts.Badge) ~= ""
        local actions = opts.Actions or {}
        local actionsWidth = (#actions > 0) and (#actions * ACTION_SIZE + math.max(0, #actions - 1) * ACTION_GAP) or 0
        local rightReserved = actionsWidth
        if hasBadge then
            rightReserved += 34
        end
        if rightReserved > 0 then
            rightReserved += 12
        end
        local Holder = Create.New("Frame", {
            Name = "ListItem_" .. (opts.Title or "Item"),
            BackgroundColor3 = Theme_("Surface"),
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = tab.Page,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1, Transparency = 0.5 }),
            },
        })
        if hasAccent then
            Create.New("Frame", {
                Name = "Accent",
                BackgroundColor3 = opts.AccentColor,
                Size = UDim2.new(0, 3, 1, -12),
                Position = UDim2.fromOffset(0, 6),
                Parent = Holder,
                Children = {
                    Create.New("UICorner", { CornerRadius = UDim.new(1, 0) }),
                },
            })
        end
        local textLeftOffset = hasAccent and 16 or 12
        local TextHolder = Create.New("Frame", {
            Name = "TextHolder",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(textLeftOffset, 0),
            Size = UDim2.new(1, -(textLeftOffset + 12 + rightReserved), 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            Parent = Holder,
            Children = {
                Create.New("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 2),
                }),
                Create.New("UIPadding", {
                    PaddingTop = UDim.new(0, 10),
                    PaddingBottom = UDim.new(0, 10),
                }),
            },
        })
        local TitleLabel = Create.New("TextLabel", {
            Name = "Title",
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Font = theme.FontSemibold,
            Text = opts.Title or "",
            TextColor3 = theme.Text,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextWrapped = true,
            LayoutOrder = 1,
            Parent = TextHolder,
        })
        local SubtitleLabel = nil
        if opts.Subtitle and opts.Subtitle ~= "" then
            SubtitleLabel = Create.New("TextLabel", {
                Name = "Subtitle",
                BackgroundTransparency = 1,
                AutomaticSize = Enum.AutomaticSize.Y,
                Size = UDim2.new(1, 0, 0, 0),
                Font = theme.Font,
                Text = opts.Subtitle,
                TextColor3 = theme.TextSecondary,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextWrapped = true,
                LayoutOrder = 2,
                Parent = TextHolder,
            })
        end
        local BadgeHolder = nil
        if hasBadge then
            BadgeHolder = Create.New("Frame", {
                Name = "Badge",
                BackgroundColor3 = Theme_("SurfaceElevated"),
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -(actionsWidth + (actionsWidth > 0 and ACTION_GAP or 0) + 10), 0, 10),
                Size = UDim2.fromOffset(0, 22),
                AutomaticSize = Enum.AutomaticSize.X,
                Parent = Holder,
                Children = {
                    Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
                    Create.New("UIStroke", { Color = Theme_("BorderStrong"), Thickness = 1, Transparency = 0.4 }),
                    Create.New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
                },
            })
            Create.New("TextLabel", {
                Name = "BadgeLabel",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 1, 0),
                Font = theme.FontSemibold,
                Text = tostring(opts.Badge),
                TextColor3 = theme.TextSecondary,
                TextSize = 12,
                Parent = BadgeHolder,
            })
        end
        local actionButtons = {}
        if #actions > 0 then
            local ActionsHolder = Create.New("Frame", {
                Name = "Actions",
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -10, 0.5, 0),
                Size = UDim2.fromOffset(actionsWidth, ACTION_SIZE),
                Parent = Holder,
                Children = {
                    Create.New("UIListLayout", {
                        FillDirection = Enum.FillDirection.Horizontal,
                        VerticalAlignment = Enum.VerticalAlignment.Center,
                        SortOrder = Enum.SortOrder.LayoutOrder,
                        Padding = UDim.new(0, ACTION_GAP),
                    }),
                },
            })
            for index, action in ipairs(actions) do
                local isDanger = action.Style == "Danger"
                local normalColor = theme.SurfaceElevated
                local hoverColor = isDanger and theme.Error or theme.SurfaceHover
                local ActionButton = Create.New("TextButton", {
                    Name = "Action_" .. index,
                    BackgroundColor3 = normalColor,
                    AutoButtonColor = false,
                    Size = UDim2.fromOffset(ACTION_SIZE, ACTION_SIZE),
                    LayoutOrder = index,
                    Font = theme.FontSemibold,
                    Text = action.Icon or "•",
                    TextColor3 = isDanger and theme.Text or theme.TextSecondary,
                    TextSize = 14,
                    Parent = ActionsHolder,
                    Children = {
                        Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                    },
                })
                Tween.ApplyHoverPress(ActionButton, {
                    Normal = normalColor,
                    Hover = hoverColor,
                }, theme)
                if action.Callback then
                    ActionButton.MouseButton1Click:Connect(function()
                        task.spawn(action.Callback)
                    end)
                end
                table.insert(actionButtons, ActionButton)
            end
        end
        Tween.ApplyHoverPress(Holder, {
            Normal = theme.Surface,
            Hover = theme.Surface,
        }, theme)
        local api = {
            Instance = Holder,
            SetTitle = function(_, text)
                TitleLabel.Text = text or ""
            end,
            SetSubtitle = function(_, text)
                if SubtitleLabel then
                    SubtitleLabel.Text = text or ""
                end
            end,
            SetBadge = function(_, value)
                if BadgeHolder then
                    local label = BadgeHolder:FindFirstChild("BadgeLabel")
                    if label then
                        label.Text = tostring(value)
                    end
                end
            end,
            Destroy = function()
                Holder:Destroy()
            end,
        }
        return api
    end)
end)()
local __mod_Elements_Slider = (function()
    local cloneref = (cloneref or clonereference or function(inst) return inst end)
    local UserInputService = cloneref(game:GetService("UserInputService"))
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Signal = __mod_Utilities_Signal
    local HelpButton = __mod_Utilities_HelpButton
    local Tab = __mod_Tab
    local Theme_ = Create.Theme
    Tab.RegisterElement("CreateSlider", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local min = opts.Min or 0
        local max = opts.Max or 100
        local rounding = opts.Rounding or 0
        local suffix = opts.Suffix or ""
        local value = math.clamp(opts.Default or min, min, max)
        local function fmt(v)
            if rounding <= 0 then
                v = math.floor(v + 0.5)
            else
                v = tonumber(string.format("%." .. rounding .. "f", v))
            end
            return v
        end
        value = fmt(value)
        local Holder = Create.New("Frame", {
            Name = "Slider_" .. (opts.Name or "Slider"),
            BackgroundColor3 = Theme_("Surface"),
            Size = UDim2.new(1, 0, 0, 56),
            Parent = tab.Page,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1, Transparency = 0.5 }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 12),
                    PaddingRight = UDim.new(0, 12),
                }),
            },
        })
        Create.New("TextLabel", {
            Name = "NameLabel",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 8),
            Size = UDim2.new(1, -60, 0, 16),
            Font = theme.FontSemibold,
            Text = opts.Name or "Slider",
            TextColor3 = theme.Text,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = Holder,
        })
        HelpButton.Attach(Holder, opts.Help, UDim2.new(1, -6, 0, 16))
        local hasHelp = opts.Help ~= nil and opts.Help ~= ""
        local valueRightOffset = hasHelp and -26 or 0
        local ValueBox = Create.New("TextBox", {
            Name = "ValueBox",
            BackgroundColor3 = Theme_("SurfaceElevated"),
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, valueRightOffset, 0, 6),
            Size = UDim2.fromOffset(52, 18),
            Font = theme.Font,
            Text = tostring(value) .. suffix,
            TextColor3 = theme.TextSecondary,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Center,
            ClearTextOnFocus = false,
            Parent = Holder,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
            },
        })
        local Track = Create.New("Frame", {
            Name = "Track",
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, 0, 1, -12),
            Size = UDim2.new(1, 0, 0, 4),
            BackgroundColor3 = Theme_("SurfaceElevated"),
            Parent = Holder,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
            },
        })
        local Fill = Create.New("Frame", {
            Name = "Fill",
            Size = UDim2.new(0, 0, 1, 0),
            BackgroundColor3 = Theme_("Accent"),
            Parent = Track,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
            },
        })
        local Thumb = Create.New("Frame", {
            Name = "Thumb",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.fromOffset(14, 14),
            BackgroundColor3 = Theme_("Accent"),
            ZIndex = 2,
            Parent = Track,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
                Create.New("UIStroke", { Color = Theme_("Background"), Thickness = 2 }),
            },
        })
        local HitArea = Create.New("TextButton", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(1, 0, 0, 24),
            Text = "",
            Parent = Track,
        })
        local changedSignal = Signal.new()
        local function updateVisual(v, animate)
            local alpha = (v - min) / (max - min)
            alpha = math.clamp(alpha, 0, 1)
            local tweenInfo = animate and theme.TweenFast or TweenInfo.new(0)
            if animate then
                Tween.Play(Fill, tweenInfo, { Size = UDim2.new(alpha, 0, 1, 0) })
                Tween.Play(Thumb, tweenInfo, { Position = UDim2.new(alpha, 0, 0.5, 0) })
            else
                Fill.Size = UDim2.new(alpha, 0, 1, 0)
                Thumb.Position = UDim2.new(alpha, 0, 0.5, 0)
            end
            ValueBox.Text = tostring(v) .. suffix
        end
        updateVisual(value, false)
        local api = {
            Instance = Holder,
            Value = value,
            Min = min,
            Max = max,
            OnChanged = function(_, fn)
                return changedSignal:Connect(fn)
            end,
        }
        local function setValue(newValue, fireCallback, animate)
            newValue = fmt(math.clamp(newValue, min, max))
            if newValue == value and fireCallback == false then
                return
            end
            value = newValue
            api.Value = value
            updateVisual(value, animate ~= false)
            if fireCallback ~= false then
                if opts.Callback then
                    task.spawn(opts.Callback, value)
                end
                changedSignal:Fire(value)
            end
        end
        api.SetValue = function(_, newValue)
            setValue(newValue, true, true)
        end
        local escapedSuffix = suffix:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
        ValueBox.FocusLost:Connect(function()
            local parsed = tonumber((ValueBox.Text:gsub(escapedSuffix, ""):gsub("%s", "")))
            if parsed then
                setValue(parsed, true, true)
            else
                updateVisual(value, false)
            end
        end)
        local dragging = false
        local function inputToValue(inputPosition)
            local trackAbsPos = Track.AbsolutePosition.X
            local trackAbsSize = Track.AbsoluteSize.X
            local alpha = math.clamp((inputPosition - trackAbsPos) / trackAbsSize, 0, 1)
            return min + (max - min) * alpha
        end
        local function isPointerInput(input)
            return input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
        end
        HitArea.InputBegan:Connect(function(input)
            if not isPointerInput(input) then
                return
            end
            dragging = true
            setValue(inputToValue(input.Position.X), true, false)
        end)
        local dragChangedConn = UserInputService.InputChanged:Connect(function(input)
            if not dragging then
                return
            end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                setValue(inputToValue(input.Position.X), true, false)
            end
        end)
        local dragEndedConn = UserInputService.InputEnded:Connect(function(input)
            if isPointerInput(input) then
                dragging = false
            end
        end)
        Holder.AncestryChanged:Connect(function(_, newParent)
            if not newParent then
                dragging = false
                if dragChangedConn then
                    dragChangedConn:Disconnect()
                    dragChangedConn = nil
                end
                if dragEndedConn then
                    dragEndedConn:Disconnect()
                    dragEndedConn = nil
                end
            end
        end)
        return api
    end)
end)()
local __mod_Elements_Toggle = (function()
    local Create = __mod_Utilities_Create
    local Tween = __mod_Utilities_Tween
    local Signal = __mod_Utilities_Signal
    local HelpButton = __mod_Utilities_HelpButton
    local Tab = __mod_Tab
    local Theme_ = Create.Theme
    Tab.RegisterElement("CreateToggle", function(tab, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local state = opts.Default == true
        local hasHelp = opts.Help ~= nil and opts.Help ~= ""
        local rightMargin = hasHelp and 66 or 40
        local Holder = Create.New("Frame", {
            Name = "Toggle_" .. (opts.Name or "Toggle"),
            BackgroundColor3 = Theme_("Surface"),
            Size = UDim2.new(1, 0, 0, 42),
            Parent = tab.Page,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                Create.New("UIStroke", { Color = Theme_("Border"), Thickness = 1, Transparency = 0.5 }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 12),
                    PaddingRight = UDim.new(0, 12),
                }),
            },
        })
        Create.New("TextLabel", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(1, -rightMargin, 1, 0),
            Font = theme.FontSemibold,
            Text = opts.Name or "Toggle",
            TextColor3 = theme.Text,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = Holder,
        })
        HelpButton.Attach(Holder, opts.Help)
        local OutsideRing = Create.New("Frame", {
            Name = "OutsideRing",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, hasHelp and -26 or 0, 0.5, 0),
            Size = UDim2.fromOffset(18, 18),
            BackgroundTransparency = 1,
            Parent = Holder,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
                Create.New("UIStroke", {
                    Color = Theme_("BorderStrong"),
                    Thickness = 1.7,
                    Transparency = 0,
                }),
            },
        })
        local InsideDot = Create.New("Frame", {
            Name = "InsideDot",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(12, 12),
            BackgroundColor3 = Theme_("Accent"),
            BackgroundTransparency = state and 0 or 1,
            Parent = OutsideRing,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
            },
        })
        local HitArea = Create.New("TextButton", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Text = "",
            Parent = Holder,
        })
        local changedSignal = Signal.new()
        local function render(newState, animate)
            if animate then
                Tween.Play(InsideDot, theme.TweenFast, {
                    BackgroundTransparency = newState and 0 or 1,
                })
            else
                InsideDot.BackgroundTransparency = newState and 0 or 1
            end
        end
        local api = {
            Instance = Holder,
            Value = state,
            OnChanged = function(_, fn)
                return changedSignal:Connect(fn)
            end,
        }
        local function setValue(newState, fireCallback)
            state = newState
            api.Value = state
            render(state, true)
            if fireCallback ~= false then
                if opts.Callback then
                    task.spawn(opts.Callback, state)
                end
                changedSignal:Fire(state)
            end
        end
        api.SetValue = function(_, newState)
            setValue(newState, true)
        end
        HitArea.MouseButton1Click:Connect(function()
            setValue(not state, true)
        end)
        return api
    end)
end)()
local __mod_Utilities_Theme = (function()
    local Theme = {}
    Theme.Default = {
        Background       = Color3.fromRGB(0, 0, 0),
        Surface          = Color3.fromRGB(12, 12, 12),
        SurfaceElevated  = Color3.fromRGB(18, 18, 18),
        SurfaceHover     = Color3.fromRGB(26, 26, 26),
        Border           = Color3.fromRGB(24, 24, 24),
        BorderStrong     = Color3.fromRGB(36, 36, 36),
        Text             = Color3.fromRGB(245, 245, 245),
        TextSecondary    = Color3.fromRGB(140, 140, 140),
        TextDisabled     = Color3.fromRGB(75, 75, 75),
        Accent           = Color3.fromRGB(255, 255, 255),
        AccentText       = Color3.fromRGB(0, 0, 0),
        Success          = Color3.fromRGB(80, 220, 130),
        Warning          = Color3.fromRGB(230, 190, 80),
        Error            = Color3.fromRGB(230, 90, 90),
        Font             = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium),
        FontBold         = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold),
        FontSemibold     = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
        CornerRadius         = UDim.new(0, 6),
        CornerRadiusSmall    = UDim.new(0, 4),
        CornerRadiusPill     = UDim.new(1, 0),
        PatternImage         = "rbxassetid://2151741365",
        PatternTransparency   = 0.94,
        ShadowImage          = "rbxassetid://6014261993",
        TweenFast     = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        TweenNormal   = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        TweenSlow     = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        TweenSpring   = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
    }
    Theme.Light = {
        Background       = Color3.fromRGB(250, 250, 250),
        Surface          = Color3.fromRGB(255, 255, 255),
        SurfaceElevated  = Color3.fromRGB(240, 240, 240),
        SurfaceHover     = Color3.fromRGB(228, 228, 228),
        Border           = Color3.fromRGB(230, 230, 230),
        BorderStrong     = Color3.fromRGB(210, 210, 210),
        Text             = Color3.fromRGB(15, 15, 15),
        TextSecondary    = Color3.fromRGB(110, 110, 110),
        TextDisabled     = Color3.fromRGB(180, 180, 180),
        Accent           = Color3.fromRGB(10, 10, 10),
        AccentText       = Color3.fromRGB(255, 255, 255),
        Success          = Color3.fromRGB(50, 170, 90),
        Warning          = Color3.fromRGB(190, 140, 20),
        Error            = Color3.fromRGB(200, 60, 60),
        Font             = Theme.Default.Font,
        FontBold         = Theme.Default.FontBold,
        FontSemibold     = Theme.Default.FontSemibold,
        CornerRadius         = UDim.new(0, 6),
        CornerRadiusSmall    = UDim.new(0, 4),
        CornerRadiusPill     = UDim.new(1, 0),
        PatternImage         = Theme.Default.PatternImage,
        PatternTransparency  = 0.96,
        ShadowImage          = Theme.Default.ShadowImage,
        TweenFast     = Theme.Default.TweenFast,
        TweenNormal   = Theme.Default.TweenNormal,
        TweenSlow     = Theme.Default.TweenSlow,
        TweenSpring   = Theme.Default.TweenSpring,
    }
    return Theme
end)()
local __mod_Window = (function()
    local cloneref = (cloneref or clonereference or function(inst) return inst end)
    local UserInputService = cloneref(game:GetService("UserInputService"))
    local Create = __mod_Utilities_Create
    local Draggable = __mod_Utilities_Draggable
    local Tween = __mod_Utilities_Tween
    local Platform = __mod_Utilities_Platform
    local Signal = __mod_Utilities_Signal
    local FloatingBubble = __mod_Components_FloatingBubble
    local Theme_ = Create.Theme
    local Window = {}
    Window.__index = Window
    local SIDEBAR_WIDTH = Platform.Scale(150, 130)
    local TOPBAR_HEIGHT = Platform.Scale(44, 52)
    local DEFAULT_TOPBAR_ICON_X = 220
    function Window.new(Black, opts)
        opts = opts or {}
        local theme = Create.GetTheme()
        local self = setmetatable({}, Window)
        self.Black = Black
        self.Name = opts.Name or "Black UI"
        self.SubTitle = opts.SubTitle
        self.Tabs = {}
        self.TabButtons = {}
        self.ActiveTab = nil
        self.Toggled = true
        if opts.ToggleKeybind == false then
            self.MinimizeKey = nil
        else
            self.MinimizeKey = opts.ToggleKeybind or Enum.KeyCode.RightControl
        end
        self.Minimized = false
        self.MinimizeStyle = opts.MinimizeStyle or "Compact"
        self.Destroying = Signal.new()
        local size = opts.Size or UDim2.fromOffset(Platform.Scale(560, 340), Platform.Scale(420, 440))
        self.Shadow = Create.New("ImageLabel", {
            Name = "WindowShadow",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = size + UDim2.fromOffset(56, 56),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ZIndex = 0,
            Image = theme.ShadowImage,
            ImageColor3 = Color3.fromRGB(0, 0, 0),
            ImageTransparency = 0.45,
            ScaleType = Enum.ScaleType.Slice,
            SliceCenter = Rect.new(49, 49, 450, 450),
            Parent = Black.ScreenGui,
        })
        self.Root = Create.New("Frame", {
            Name = "Window",
            BackgroundColor3 = Theme_("Background"),
            Position = UDim2.fromScale(0.5, 0.5),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = size,
            ClipsDescendants = true,
            ZIndex = 1,
            Parent = self.Shadow,
            Children = {
                Create.New("UICorner", { CornerRadius = theme.CornerRadius }),
                Create.New("UIStroke", {
                    Color = Theme_("BorderStrong"),
                    Thickness = 1,
                    Transparency = 0.2,
                }),
            },
        })
        Create.New("ImageLabel", {
            Name = "Pattern",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 0,
            Image = theme.PatternImage,
            ImageTransparency = theme.PatternTransparency,
            ScaleType = Enum.ScaleType.Tile,
            TileSize = UDim2.fromOffset(250, 250),
            Parent = self.Root,
        })
        self.Topbar = Create.New("Frame", {
            Name = "Topbar",
            BackgroundColor3 = Theme_("Surface"),
            Size = UDim2.new(1, 0, 0, TOPBAR_HEIGHT),
            Parent = self.Root,
        })
        Create.New("UICorner", { CornerRadius = theme.CornerRadius, Parent = self.Topbar })
        self.TopbarDivider = Create.New("Frame", {
            Name = "Divider",
            BackgroundColor3 = Theme_("BorderStrong"),
            BorderSizePixel = 0,
            Position = UDim2.new(0, 0, 0, TOPBAR_HEIGHT),
            Size = UDim2.new(1, 0, 0, 1),
            ZIndex = 2,
            Parent = self.Root,
            Children = {
                Create.New("UIStroke", {
                    Color = Theme_("BorderStrong"),
                    Thickness = 0.5,
                    Transparency = 0.2,
                    LineJoinMode = Enum.LineJoinMode.Bevel,
                }),
            },
        })
        local titleVersion = (Black.Version and Black.Version ~= "" and (" v" .. Black.Version)) or ""
        local hasIcon = opts.Icon ~= nil and opts.Icon ~= ""
        local titleLeftOffset = hasIcon and 42 or 16
        if hasIcon then
            Create.New("ImageLabel", {
                Name = "Icon",
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.fromOffset(14, TOPBAR_HEIGHT / 2),
                Size = UDim2.fromOffset(20, 20),
                Image = opts.Icon,
                ImageColor3 = opts.IconColor or Color3.fromRGB(255, 255, 255),
                Parent = self.Topbar,
            })
        end
        local hasSubTitle = self.SubTitle ~= nil and self.SubTitle ~= ""
        local TitleLabel = Create.New("TextLabel", {
            Name = "Title",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(titleLeftOffset, hasSubTitle and 6 or 0),
            Size = UDim2.new(1, -(titleLeftOffset + 84), hasSubTitle and 0 or 1, hasSubTitle and 16 or 0),
            Font = Theme_("FontSemibold"),
            Text = self.Name .. titleVersion,
            TextColor3 = Theme_("Text"),
            TextSize = 14,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = hasSubTitle and Enum.TextYAlignment.Center or Enum.TextYAlignment.Center,
            Parent = self.Topbar,
        })
        if hasSubTitle then
            Create.New("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(titleLeftOffset, 23),
                Size = UDim2.new(1, -(titleLeftOffset + 84), 0, 14),
                Font = Theme_("Font"),
                Text = self.SubTitle,
                TextColor3 = Theme_("TextSecondary"),
                TextSize = 11,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
                Parent = self.Topbar,
            })
        end
        local Controls = Create.New("Frame", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(64, 28),
            Parent = self.Topbar,
            Children = {
                Create.New("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal,
                    HorizontalAlignment = Enum.HorizontalAlignment.Right,
                    VerticalAlignment = Enum.VerticalAlignment.Center,
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 6),
                }),
            },
        })
        local function makeControlButton(glyph, order)
            local btn = Create.New("TextButton", {
                BackgroundColor3 = Theme_("SurfaceElevated"),
                Size = UDim2.fromOffset(26, 26),
                LayoutOrder = order,
                AutoButtonColor = false,
                Font = Theme_("FontBold"),
                Text = glyph,
                TextColor3 = Theme_("TextSecondary"),
                TextSize = 13,
                Parent = Controls,
                Children = {
                    Create.New("UICorner", { CornerRadius = theme.CornerRadiusSmall }),
                },
            })
            Tween.ApplyHoverPress(btn, {
                Normal = theme.SurfaceElevated,
                Hover = theme.SurfaceHover,
            }, theme)
            return btn
        end
        local MinimizeBtn = makeControlButton("–", 1)
        local CloseBtn = makeControlButton("×", 2)
        self.Body = Create.New("Frame", {
            Name = "Body",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, TOPBAR_HEIGHT),
            Size = UDim2.new(1, 0, 1, -TOPBAR_HEIGHT),
            Parent = self.Root,
        })
        self.Sidebar = Create.New("Frame", {
            Name = "Sidebar",
            BackgroundColor3 = Theme_("Surface"),
            Size = UDim2.new(0, SIDEBAR_WIDTH, 1, 0),
            Parent = self.Body,
            Children = {
                Create.New("Frame", {
                    Name = "Divider",
                    BackgroundColor3 = Theme_("BorderStrong"),
                    AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.new(1, 0, 0, 0),
                    Size = UDim2.new(0, 1, 1, 0),
                    BorderSizePixel = 0,
                    Children = {
                        Create.New("UIStroke", {
                            Color = Theme_("BorderStrong"),
                            Thickness = 0.5,
                            Transparency = 0.2,
                            LineJoinMode = Enum.LineJoinMode.Bevel,
                        }),
                    },
                }),
            },
        })
        self.TabList = Create.New("ScrollingFrame", {
            Name = "TabList",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 8),
            Size = UDim2.new(1, 0, 1, -16),
            CanvasSize = UDim2.fromOffset(0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = theme.Border,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            Parent = self.Sidebar,
            Children = {
                Create.New("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 4),
                }),
                Create.New("UIPadding", {
                    PaddingLeft = UDim.new(0, 8),
                    PaddingRight = UDim.new(0, 8),
                }),
            },
        })
        self.Content = Create.New("Frame", {
            Name = "Content",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(SIDEBAR_WIDTH, 0),
            Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, 0),
            ClipsDescendants = true,
            Parent = self.Body,
        })
        self._dragConn = Draggable.Enable(self.Shadow, self.Topbar, { ClampToScreen = true })
        local camera = workspace.CurrentCamera
        if camera then
            self._viewportConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
                Draggable.ClampToScreen(self.Shadow)
            end)
        end
        if self.MinimizeStyle == "TopbarIcon" then
            local GuiService = cloneref(game:GetService("GuiService"))
            local nativeInsetTop = select(1, GuiService:GetGuiInset()).Y
            local iconSize = 32
            local iconY = math.max(4, (nativeInsetTop - iconSize) / 2)
            self.TopbarIconButton = Create.New("TextButton", {
                Name = "TopbarIconRestore",
                BackgroundColor3 = Theme_("SurfaceElevated"),
                AnchorPoint = Vector2.new(0, 0),
                Position = opts.TopbarIconPosition or UDim2.fromOffset(DEFAULT_TOPBAR_ICON_X, iconY),
                Size = UDim2.fromOffset(iconSize, iconSize),
                AutoButtonColor = false,
                Visible = false,
                Text = "",
                ZIndex = 50,
                Parent = Black.ScreenGui,
                Children = {
                    Create.New("UICorner", { CornerRadius = theme.CornerRadiusPill }),
                    Create.New("UIStroke", { Color = Theme_("BorderStrong"), Thickness = 1, Transparency = 0.3 }),
                },
            })
            if hasIcon then
                Create.New("ImageLabel", {
                    Name = "Icon",
                    BackgroundTransparency = 1,
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(0.5, 0.5),
                    Size = UDim2.fromOffset(16, 16),
                    Image = opts.Icon,
                    ImageColor3 = opts.IconColor or Color3.fromRGB(255, 255, 255),
                    ZIndex = 51,
                    Parent = self.TopbarIconButton,
                })
            else
                Create.New("TextLabel", {
                    Name = "Glyph",
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    Font = Theme_("FontBold"),
                    Text = string.sub(self.Name, 1, 1):upper(),
                    TextColor3 = Theme_("Text"),
                    TextSize = 14,
                    ZIndex = 51,
                    Parent = self.TopbarIconButton,
                })
            end
            Tween.ApplyHoverPress(self.TopbarIconButton, {
                Normal = theme.SurfaceElevated,
                Hover = theme.SurfaceHover,
            }, theme)
            self.TopbarIconButton.MouseButton1Click:Connect(function()
                self:ToggleMinimize()
            end)
        elseif self.MinimizeStyle == "Bubble" then
            self.Bubble = FloatingBubble.Create({
                Parent = Black.ScreenGui,
                Position = opts.BubblePosition or UDim2.fromOffset(16, 120),
                Icon = opts.Icon,
                IconColor = opts.IconColor,
                Glyph = string.sub(self.Name, 1, 1):upper(),
                OnClick = function()
                    self:ToggleMinimize()
                end,
            })
            self.Bubble.Instance.Visible = false
        end
        local expandedSize = size
        local shadowPadding = UDim2.fromOffset(56, 56)
        MinimizeBtn.MouseButton1Click:Connect(function()
            self:ToggleMinimize()
        end)
        CloseBtn.MouseButton1Click:Connect(function()
            self:SetVisible(false)
        end)
        if self.MinimizeKey then
            self._inputConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
                if gameProcessed then
                    return
                end
                if input.KeyCode == self.MinimizeKey then
                    self:SetVisible(not self.Toggled)
                end
            end)
        end
        self._expandedSize = expandedSize
        self._minimizedSize = UDim2.fromOffset(220, TOPBAR_HEIGHT)
        self._shadowPadding = shadowPadding
        self.Root.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                self:ToFront()
            end
        end)
        return self
    end
    function Window:ToggleMinimize()
        local theme = Create.GetTheme()
        self.Minimized = not self.Minimized
        if self.MinimizeStyle == "TopbarIcon" then
            if self.Minimized then
                self.Shadow.Visible = false
                self.TopbarIconButton.Visible = true
            else
                self.Shadow.Visible = true
                self.TopbarIconButton.Visible = false
                task.delay(0, function()
                    Draggable.ClampToScreen(self.Shadow)
                end)
            end
            return
        elseif self.MinimizeStyle == "Bubble" then
            if self.Minimized then
                self.Shadow.Visible = false
                self.Bubble.Instance.Visible = true
            else
                self.Shadow.Visible = true
                self.Bubble.Instance.Visible = false
                task.delay(0, function()
                    Draggable.ClampToScreen(self.Shadow)
                end)
            end
            return
        end
        if self.Minimized then
            self.Body.Visible = false
            Tween.Play(self.Root, theme.TweenNormal, { Size = self._minimizedSize })
            Tween.Play(self.Shadow, theme.TweenNormal, { Size = self._minimizedSize + self._shadowPadding })
        else
            self.Body.Visible = true
            Tween.Play(self.Root, theme.TweenNormal, { Size = self._expandedSize })
            Tween.Play(self.Shadow, theme.TweenNormal, { Size = self._expandedSize + self._shadowPadding })
        end
        task.delay(theme.TweenNormal.Time + 0.02, function()
            Draggable.ClampToScreen(self.Shadow)
        end)
    end
    function Window:ToFront()
        if self.Shadow and self.Shadow.Parent then
            self.Shadow.Parent = self.Black.ScreenGui
        end
    end
    function Window:SetVisible(visible)
        self.Toggled = visible
        if visible then
            self:ToFront()
        end
        if self.Minimized then
            if self.MinimizeStyle == "TopbarIcon" then
                self.TopbarIconButton.Visible = visible
                return
            elseif self.MinimizeStyle == "Bubble" then
                self.Bubble.Instance.Visible = visible
                return
            end
        end
        self.Shadow.Visible = visible
    end
    function Window:CreateTab(opts)
        local Tab = __mod_Tab
        local tab = Tab.new(self, opts)
        table.insert(self.Tabs, tab)
        tab.Button.LayoutOrder = #self.Tabs
        if #self.Tabs == 1 then
            self:SelectTab(tab)
        end
        return tab
    end
    function Window:SelectTab(tab)
        local theme = Create.GetTheme()
        if self.ActiveTab then
            self.ActiveTab.Page.Visible = false
            Tween.Play(self.ActiveTab.Button, theme.TweenFast, {
                BackgroundColor3 = theme.Surface,
            })
            self.ActiveTab.ButtonLabel.TextColor3 = theme.TextSecondary
        end
        self.ActiveTab = tab
        tab.Page.Visible = true
        Tween.Play(tab.Button, theme.TweenFast, {
            BackgroundColor3 = theme.SurfaceElevated,
        })
        tab.ButtonLabel.TextColor3 = theme.Text
    end
    function Window:Destroy()
        self.Destroying:Fire()
        if self._inputConn then
            self._inputConn:Disconnect()
            self._inputConn = nil
        end
        if self._dragConn then
            self._dragConn:Disconnect()
            self._dragConn = nil
        end
        if self._viewportConn then
            self._viewportConn:Disconnect()
            self._viewportConn = nil
        end
        if self.TopbarIconButton then
            self.TopbarIconButton:Destroy()
            self.TopbarIconButton = nil
        end
        if self.MobileToggle and self.MobileToggle.Destroy then
            self.MobileToggle.Destroy()
            self.MobileToggle = nil
        end
        if self.Bubble and self.Bubble.Destroy then
            self.Bubble.Destroy()
            self.Bubble = nil
        end
        self.Shadow:Destroy()
    end
    return Window
end)()
local __mod_init = (function()
    local cloneref = (cloneref or clonereference or function(instance)
        return instance
    end)
    local CoreGui = cloneref(game:GetService("CoreGui"))
    local Players = cloneref(game:GetService("Players"))
    local HttpService = cloneref(game:GetService("HttpService"))
    local protectgui = protectgui or (syn and syn.protect_gui) or function() end
    local gethui = gethui or function()
        return CoreGui
    end
    local getgenv = getgenv or function()
        return shared
    end
    do
        local env = getgenv()
        local previous = env.__BlackUIActiveInstance
        if previous then
            pcall(function()
                previous:Destroy()
            end)
            env.__BlackUIActiveInstance = nil
        end
    end
    local Create = __mod_Utilities_Create
    local Theme = __mod_Utilities_Theme
    local Window = __mod_Window
    local Notification = __mod_Components_Notification
    local MobileToggle = __mod_Components_MobileToggle
    local LoadingScreen = __mod_Components_LoadingScreen
    local Black = {
        _VERSION = "1.0.0",
        Version = nil,
        Windows = {},
    }
    local CurrentTheme = table.clone(Theme.Default)
    Create.SetThemeTable(CurrentTheme)
    Black.Theme = CurrentTheme
    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "RobloxGui_" .. string.sub(HttpService:GenerateGUID(false), 1, 8)
    ScreenGui.DisplayOrder = 999
    ScreenGui.ResetOnSpawn = false
    ScreenGui.IgnoreGuiInset = true
    ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    do
        local localPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
        local ok = pcall(function()
            protectgui(ScreenGui)
            ScreenGui.Parent = gethui()
        end)
        if not ok or not ScreenGui.Parent then
            local playerGui = localPlayer:WaitForChild("PlayerGui", 10)
            if playerGui then
                ScreenGui.Parent = playerGui
            else
                ScreenGui.Parent = CoreGui
            end
        end
    end
    Black.ScreenGui = ScreenGui
    do
        local env = getgenv()
        env.__BlackUIActiveInstance = Black
    end
    function Black:CreateWindow(opts)
        opts = opts or {}
        if opts.Version then
            self.Version = opts.Version
        end
        local window = Window.new(self, opts)
        table.insert(self.Windows, window)
        window.MobileToggle = MobileToggle.Create(self, window)
        return window
    end
    Notification.Init(Black)
    function Black:CreateLoadingScreen(opts)
        return LoadingScreen.Create(self, opts)
    end
    function Black:SetTheme(themeTable)
        for key, value in themeTable do
            CurrentTheme[key] = value
        end
        Create.RefreshTheme()
    end
    function Black:GetTheme()
        return CurrentTheme
    end
    function Black:Destroy()
        for _, window in self.Windows do
            window:Destroy()
        end
        self.Windows = {}
        if ScreenGui then
            ScreenGui:Destroy()
        end
    end
    return Black
end)()
return __mod_init

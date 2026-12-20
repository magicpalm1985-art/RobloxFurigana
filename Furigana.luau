local TextService = game and game:GetService("TextService")
local Ruby = {}

local function isKanji(codepoint)
    return codepoint == 0x3005 or (codepoint >= 0x3400 and codepoint <= 0x9FFF)
end

local function authoredReadings(text)
    local explicit, plain = {}, {}
    local offset, previous, search = 0, 1, 1
    while search <= #text do
        local full = text:find("（", search, true)
        local half = text:find("(", search, true)
        if not full and not half then break end
        local wide = full ~= nil and (not half or full < half)
        local opening = if wide then full else half
        local delimiterLength = if wide then #"（" else 1
        search = opening + delimiterLength
        local closing, ending = text:find(if wide then "）" else ")", search, true)
        if not closing or opening == previous then continue end
        local reading = text:sub(search, closing - 1)
        local kana = reading ~= ""
        for _, cp in utf8.codes(reading) do
            if cp < 0x3041 or cp > 0x3096 then kana = false; break end
        end
        if not kana then continue end

        local baseStart = opening
        while baseStart > previous do
            local prior = utf8.offset(text, -1, baseStart)
            if not prior or not isKanji(utf8.codepoint(text, prior)) then break end
            baseStart = prior
        end
        if baseStart == opening then continue end
        local prefix = text:sub(previous, opening - 1)
        explicit[offset + baseStart - previous + 1] = {text:sub(baseStart, opening - 1), reading}
        table.insert(plain, prefix)
        offset += #prefix
        previous, search = ending + 1, ending + 1
    end
    table.insert(plain, text:sub(previous))
    return table.concat(plain), explicit
end

local function segments(text)
    local explicit
    text, explicit = authoredReadings(text)
    local out, cursor, annotated = {}, 1, false
    local function add(base, ruby)
        if base == "" then return end
        if ruby then annotated = true end
        local prior = out[#out]
        if not ruby and prior and not prior.ruby then prior.base ..= base
        else table.insert(out, {base = base, ruby = ruby}) end
    end
    while cursor <= #text do
        local source, base, ruby
        local authored = explicit[cursor]
        if authored then
            base, ruby = table.unpack(authored)
            source = base
        end
        if source then
            add(base, ruby)
            cursor += #base
        else
            local nextByte = utf8.offset(text, 2, cursor) or #text + 1
            add(text:sub(cursor, nextByte - 1))
            cursor = nextByte
        end
    end
    return out, annotated
end

local bound = setmetatable({}, {__mode = "k"})
local metricCache, cachedCount = {}, 0
local unwrapped = Vector2 and Vector2.new(65535, 4096)

local function measure(text, size, label)
    local face = label.FontFace
    local key = face.Family .. ":" .. face.Weight.Name .. ":" .. face.Style.Name .. ":" .. size .. ":" .. text
    local cached = metricCache[key]
    if cached then return cached end

    local font = label.Font
    local bounds
    if font ~= Enum.Font.Unknown then
        bounds = TextService:GetTextSize(text, size, font, unwrapped)
    else
        local params = Instance.new("GetTextBoundsParams")
        params.Font, params.Text, params.Size, params.Width = face, text, size, unwrapped.X
        local ok, result = pcall(TextService.GetTextBoundsAsync, TextService, params)
        params:Destroy()
        bounds = if ok then result else TextService:GetTextSize(text, size, Enum.Font.Gotham, unwrapped)
    end
    if cachedCount >= 4096 then table.clear(metricCache); cachedCount = 0 end
    metricCache[key] = bounds
    cachedCount += 1
    return bounds
end

-- AbsoluteSize includes any UIScale on the label or its ancestors. Glyph
-- positions and font metrics are measured in the label's unscaled units.
local function unitsPerPixel(label)
    local scale = 1
    local current = label
    while current and current:IsA("GuiBase2d") do
        local uiScale = current:FindFirstChildOfClass("UIScale")
        if uiScale then scale *= uiScale.Scale end
        current = current.Parent
    end
    return 1 / math.max(.001, scale)
end

function Ruby.bind(label, multiline, compact)
    assert(label:IsA("TextLabel") or label:IsA("TextButton"), "Expected TextLabel or TextButton")
    assert(not label.RichText, "Disable RichText before binding")
    if bound[label] or label:GetAttribute("ReadingRubyDisabled") then return end
    bound[label] = true
    -- A cloned label can bring a stale overlay, but its event connections
    -- remain on the template. Rebuild it and keep the native text for readers.
    local copy = label:FindFirstChild("ReadingRuby")
    local nativeLimit = label.MaxVisibleGraphemes
    if copy and not (copy:IsA("Frame") and copy:GetAttribute("OriginalGraphemes") ~= nil) then error("ReadingRuby child name is reserved") end
    if copy then
        nativeLimit = copy:GetAttribute("OriginalGraphemes") or -1
        copy:Destroy()
    end
    local overlay = Instance.new("Frame")
    overlay.Name, overlay.BackgroundTransparency = "ReadingRuby", 1
    overlay.BorderSizePixel, overlay.ClipsDescendants = 0, true
    overlay.Size, overlay.ZIndex = UDim2.fromScale(1, 1), label.ZIndex + 1
    overlay:SetAttribute("OriginalGraphemes", nativeLimit)
    overlay.Parent = label

    local lastText, tokens, annotated
    local lastWrap
    local function render()
        local wrap = multiline or label.TextWrapped
        if label.Text ~= lastText or wrap ~= lastWrap then
            lastText, lastWrap = label.Text, wrap
            tokens, annotated = {}, false
            for i, paragraph in ipairs(string.split(lastText, "\n")) do
                if i > 1 then table.insert(tokens, {breakLine = true}) end
                local parts, hasRuby = segments(paragraph)
                annotated = annotated or hasRuby
                for _, part in ipairs(parts) do
                    if wrap and not part.ruby then
                        for a, b in utf8.graphemes(part.base) do
                            table.insert(tokens, {base = part.base:sub(a, b)})
                        end
                    else
                        table.insert(tokens, part)
                    end
                end
            end
        end
        local autoY = label.AutomaticSize == Enum.AutomaticSize.Y or label.AutomaticSize == Enum.AutomaticSize.XY
        if not annotated or label.RichText and string.find(lastText, "<[^>]+>") then
            overlay:ClearAllChildren()
            overlay.Visible = false
            label.MaxVisibleGraphemes = nativeLimit
            if autoY then overlay.Size = UDim2.new(1, 0, 0, 0) end
            return
        end
        overlay.Visible = true
        if not autoY then overlay.Size = UDim2.fromScale(1, 1) end
        local unit = unitsPerPixel(label)
        local inset = if label:GetAttribute("ReadingRubyRoomy") then 3 else 1
        local width = overlay.AbsoluteSize.X * unit - inset * 2
        local height = overlay.AbsoluteSize.Y * unit - inset * 2
        if width < 1 or (not autoY and height < 1) then return end
        local constraint = label:FindFirstChildOfClass("UITextSizeConstraint")
        local maxSize = if label.TextScaled then (if constraint then constraint.MaxTextSize else 22) else label.TextSize
        local bodySize = math.max(1, math.floor(if autoY then maxSize else math.min(maxSize, height)))
        local minimum = math.min(bodySize, if compact then 9 else 10)
        local rows, blockHeight, widest, readingSize
        local gap = (if compact then 1 else 2) + inset
        local rowGap = (if compact then 2 else 3) + inset
        repeat
            -- Measure small Japanese glyphs at twice their display size. This
            -- keeps fallback fonts' minimum pixel heights from inflating kana.
            readingSize = math.max(1, math.floor(bodySize * .45 + .5))
            local row = {width = 0, baseHeight = bodySize, rubyHeight = 0}
            rows = {row}
            for _, part in ipairs(tokens) do
                if part.breakLine then
                    row = {width = 0, baseHeight = bodySize, rubyHeight = 0}
                    table.insert(rows, row)
                else
                    local base = measure(part.base, bodySize, label)
                    local small = if part.ruby then measure(part.ruby, 2 * readingSize, label) * .5 else Vector2.zero
                    part.width = math.ceil(math.max(base.X, small.X)) + (if part.ruby then 3 else 0) + (if part.ruby then inset * 2 elseif part.base:find("[A-Za-z0-9%% ]") or part.base=="｜" then 2 else 0)
                    if wrap and row.width > 0 and row.width + part.width > width then
                        row = {width = 0, baseHeight = bodySize, rubyHeight = 0}
                        table.insert(rows, row)
                    end
                    table.insert(row, part)
                    row.width += part.width
                    row.baseHeight = math.max(row.baseHeight, math.ceil(base.Y))
                    if part.ruby then row.rubyHeight = math.max(row.rubyHeight, math.ceil(small.Y), readingSize) end
                end
            end
            blockHeight, widest = 0, 0
            for i, line in ipairs(rows) do
                line.height = line.baseHeight + (if line.rubyHeight > 0 then line.rubyHeight + gap else 0)
                if i > 1 then blockHeight += rowGap end
                blockHeight += line.height
                widest = math.max(widest, line.width)
            end
            if (autoY or blockHeight <= height) and widest <= width or bodySize <= minimum then break end
            bodySize -= 1
        until false

        local fit = math.min(1, width / math.max(1, widest))
        if autoY then
            height = math.ceil(blockHeight * fit)
            overlay.Size = UDim2.new(1, 0, 0, height + inset * 2)
        else
            fit = math.min(fit, height / blockHeight)
        end
        overlay:ClearAllChildren()
        overlay.ZIndex = label.ZIndex + 1
        label.MaxVisibleGraphemes = 0
        local function glyph(name, text, fontSize, x, y, w, h, glyphScale)
            local item = Instance.new("TextLabel")
            item.Name, item.AutoLocalize = name, false
            item.BackgroundTransparency, item.BorderSizePixel = 1, 0
            item.FontFace, item.TextSize, item.Text = label.FontFace, fontSize, text
            item.TextColor3, item.TextTransparency = label.TextColor3, label.TextTransparency
            item.TextStrokeColor3, item.TextStrokeTransparency = label.TextStrokeColor3, label.TextStrokeTransparency
            item.ZIndex = overlay.ZIndex
            -- Keep the ink centred. Allow for fractional UI scaling and font fallback.
            local pad = if name == "Reading" then 2 elseif text:find("[A-Za-z0-9]") then 4 else 1
            item.Position = UDim2.fromOffset(x-pad, y-1)
            item.Size = UDim2.fromOffset((w+2*pad) / glyphScale, (h+2) / glyphScale)
            if glyphScale ~= 1 then
                local uiScale = Instance.new("UIScale")
                uiScale.Scale, uiScale.Parent = glyphScale, item
            end
            item.Parent = overlay
        end
        local leftoverY = math.max(0, height - fit * blockHeight)
        local y = inset + (if label.TextYAlignment == Enum.TextYAlignment.Top then 0
            elseif label.TextYAlignment == Enum.TextYAlignment.Bottom then leftoverY else leftoverY / 2)
        for _, row in ipairs(rows) do
            local leftoverX = math.max(0, width - fit * row.width)
            local x = inset + (if label.TextXAlignment == Enum.TextXAlignment.Left then 0
                elseif label.TextXAlignment == Enum.TextXAlignment.Right then leftoverX else leftoverX / 2)
            local baseY = y + fit * (row.height - row.baseHeight)
            for _, part in ipairs(row) do
                local w = fit * part.width
                if part.ruby then
                    glyph("Reading", part.ruby, 2 * readingSize, x, y, w, fit * row.rubyHeight, .5 * fit)
                end
                glyph("Base", part.base, bodySize, x, baseY, w, fit * row.baseHeight, fit)
                x += w
            end
            y += fit * (row.height + rowGap)
        end
    end

    -- Consolidate simultaneous text/size changes. Custom FontFace measurement
    -- may yield while a font loads; a newer request must run after that draw.
    local drawing, dirty = false, false
    local function redraw()
        dirty = true
        if drawing then return end
        drawing = true
        task.defer(function()
            repeat
                dirty = false
                if overlay.Parent == label then render() end
            until not dirty
            drawing = false
        end)
    end
    for _, prop in ipairs({"Text", "TextSize", "FontFace", "TextScaled", "TextWrapped", "RichText",
        "TextXAlignment", "TextYAlignment", "AutomaticSize", "ZIndex"}) do
        label:GetPropertyChangedSignal(prop):Connect(redraw)
    end
    for _, prop in ipairs({"TextColor3", "TextTransparency", "TextStrokeColor3", "TextStrokeTransparency"}) do
        label:GetPropertyChangedSignal(prop):Connect(function()
            for _, item in ipairs(overlay:GetChildren()) do item[prop] = label[prop] end
        end)
    end
    overlay:GetPropertyChangedSignal("AbsoluteSize"):Connect(redraw)
    redraw()
end

Ruby.parse = segments
return Ruby

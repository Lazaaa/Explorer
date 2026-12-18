-- Explorer by Kharon (Emberveil / WoW 1.12)
-- Shows the exploration areas (sub-zones) of the zone on the world map, each
-- in its own colour with its name, so you can see where the not yet
-- discovered ones are and where their borders run.
--
-- On the world map: the "Explorer" switch at the bottom right.
-- /explorer            on / off
-- /explorer explored   also show the areas you have discovered (faint)
-- /explorer names      area names on / off
-- /explorer alpha 60   strength of the colours (10-90 %)
-- /explorer border     sharp edge with a thin dark line / soft edge
-- /explorer debug      list the areas the game reports as discovered

ExplorerDB = ExplorerDB or {}

local getn = table.getn
local FLAT = "Interface\\Tooltips\\UI-Tooltip-Background"
local MAP_W, MAP_H = 1002, 668

-- clearly different colours, next areas never share one
local PALETTE = {
    { 1.00, 0.25, 0.25 }, { 0.25, 0.85, 0.25 }, { 0.30, 0.55, 1.00 }, { 1.00, 0.85, 0.15 },
    { 0.85, 0.30, 1.00 }, { 0.15, 0.90, 0.90 }, { 1.00, 0.55, 0.10 }, { 0.60, 1.00, 0.30 },
    { 1.00, 0.40, 0.75 }, { 0.55, 0.45, 1.00 }, { 0.20, 0.75, 0.55 }, { 0.95, 0.95, 0.55 },
}

local TEXT = {
    en = {
        SWITCH = "Explorer", ON = "on", OFF = "off",
        STATE = "areas on the map: %s", EXPLORED = "discovered areas too: %s", NAMES = "area names: %s",
        ALPHA = "colour strength: %d%%", UNEXPLORED = "%d of %d areas not discovered yet",
        ALL = "every area discovered", HELP = "/explorer [explored | names | border | alpha 10-90]",
        BORDER = "area borders: %s",
    },
    zh = {
        SWITCH = "探索", ON = "开", OFF = "关",
        STATE = "地图上的区域: %s", EXPLORED = "同时显示已发现的区域: %s", NAMES = "区域名称: %s",
        ALPHA = "颜色强度: %d%%", UNEXPLORED = "%d / %d 个区域尚未发现",
        ALL = "所有区域都已发现", HELP = "/explorer [explored | names | border | alpha 10-90]",
        BORDER = "区域边框: %s",
    },
}
local function L(key, a, b)
    local t = TEXT[(GetLocale and GetLocale() == "zhCN") and "zh" or "en"]
    local s = t[key] or TEXT.en[key] or key
    if a ~= nil then return string.format(s, a, b) end
    return s
end
local function msg(t) DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffExplorer:|r " .. t) end

local function db()
    local d = ExplorerDB
    if d.enabled == nil then d.enabled = true end
    if d.names == nil then d.names = true end
    if d.explored == nil then d.explored = false end
    if not d.alpha then d.alpha = 60 end
    if not d.v101 then d.v101 = true; if d.alpha < 60 then d.alpha = 60 end end
    if d.border == nil then d.border = true end
    return d
end

local function prettyName(key)
    if ExplorerNames and ExplorerNames[key] then return ExplorerNames[key] end
    local s = string.lower(key)
    return string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)
end

local function pow2(n)
    local p = 16
    while p < n do p = p * 2 end
    return p
end

----------------------------------------------------------------------
-- drawing
----------------------------------------------------------------------
local holder, textures, labels, edges = nil, {}, {}, {}

local function detail()
    return WorldMapDetailFrame or WorldMapButton
end

local function ensureHolder()
    if holder then return holder end
    local parent = detail()
    if not parent then return nil end
    holder = CreateFrame("Frame", "ExplorerOverlay", parent)
    holder:SetWidth(MAP_W)
    holder:SetHeight(MAP_H)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    holder:SetFrameLevel(parent:GetFrameLevel() + 1)
    holder:EnableMouse(false)
    return holder
end

local function hideAll()
    local i
    for i = 1, getn(textures) do textures[i]:Hide() end
    for i = 1, getn(labels) do labels[i]:Hide() end
    for i = 1, getn(edges) do edges[i]:Hide() end
end

local function texture(n)
    local t = textures[n]
    if not t then
        t = holder:CreateTexture(nil, "ARTWORK")
        t:SetBlendMode("BLEND")
        textures[n] = t
    end
    return t
end

-- dark copies of the area art, shifted a little in every direction and drawn
-- under the colours: they leave a dark line around each area
local function edge(n)
    local t = edges[n]
    if not t then
        t = holder:CreateTexture(nil, "BORDER")
        t:SetBlendMode("BLEND")
        edges[n] = t
    end
    return t
end
local SHIFT = { { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 } }

local function label(n)
    local l = labels[n]
    if not l then
        l = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        l:SetShadowColor(0, 0, 0, 1)
        l:SetShadowOffset(1, -1)
        labels[n] = l
    end
    return l
end

-- discovered areas of the shown map (texture names, upper case)
local function discovered()
    local known = {}
    local n = GetNumMapOverlays and GetNumMapOverlays() or 0
    local i
    for i = 1, n do
        local name = GetMapOverlayInfo(i)
        if name then
            local _, _, last = string.find(name, "([^\\]+)$")
            if last then known[string.upper(last)] = true end
        end
    end
    return known
end

local lastInfo
function Explorer_Refresh()
    local d = db()
    if not WorldMapFrame or not WorldMapFrame:IsVisible() then return end
    if not ensureHolder() then return end
    hideAll()
    if not d.enabled then lastInfo = nil return end

    local mapFile = GetMapInfo and GetMapInfo()
    local areas = mapFile and ExplorerData and ExplorerData[mapFile]
    if not areas then lastInfo = nil return end

    local parent = detail()
    local scale = (parent:GetWidth() or MAP_W) / MAP_W
    if scale <= 0 then scale = 1 end
    holder:SetWidth(MAP_W * scale)
    holder:SetHeight(MAP_H * scale)

    local known = discovered()
    local prefix = "Interface\\WorldMap\\" .. mapFile .. "\\"
    local alpha = d.alpha / 100
    local tn, ln, en, missing = 0, 0, 0, 0
    local i
    for i = 1, getn(areas) do
        local a = areas[i]
        local key, w, h, ox, oy = a[1], a[2], a[3], a[4], a[5]
        local isKnown = known[key]
        if not isKnown then missing = missing + 1 end
        if not isKnown or d.explored then
            local c = PALETTE[i - math.floor((i - 1) / getn(PALETTE)) * getn(PALETTE)]
            local r, g, b, al = c[1], c[2], c[3], alpha
            if isKnown then r, g, b, al = 0.8, 0.8, 0.8, alpha * 0.45 end
            -- the area art comes in tiles of up to 256 x 256 pixels
            local wide = math.ceil(w / 256)
            local tall = math.ceil(h / 256)
            local row, col
            for row = 1, tall do
                local ph = 256
                if row == tall then ph = h - 256 * (tall - 1) end
                for col = 1, wide do
                    local pw = 256
                    if col == wide then pw = w - 256 * (wide - 1) end
                    tn = tn + 1
                    local t = texture(tn)
                    t:SetTexture(prefix .. key .. ((row - 1) * wide + col))
                    -- the files are padded to a power of two with empty space,
                    -- so the whole file is drawn (no SetTexCoord on this client)
                    t:SetWidth(pow2(pw) * scale)
                    t:SetHeight(pow2(ph) * scale)
                    t:ClearAllPoints()
                    t:SetPoint("TOPLEFT", holder, "TOPLEFT", (ox + 256 * (col - 1)) * scale, -(oy + 256 * (row - 1)) * scale)
                    if d.border then
                        -- alpha test: the soft rim of the art is cut off, the
                        -- area gets a sharp edge; the art stays visible tinted
                        t:SetBlendMode("ALPHAKEY")
                        local k = al
                        t:SetVertexColor(1 - k * (1 - r), 1 - k * (1 - g), 1 - k * (1 - b), 1)
                    else
                        t:SetBlendMode("BLEND")
                        t:SetVertexColor(r, g, b, al)
                    end
                    t:Show()
                    if d.border then
                        local s
                        for s = 1, getn(SHIFT) do
                            en = en + 1
                            local e = edge(en)
                            e:SetTexture(prefix .. key .. ((row - 1) * wide + col))
                            e:SetWidth(pow2(pw) * scale)
                            e:SetHeight(pow2(ph) * scale)
                            e:ClearAllPoints()
                            e:SetPoint("TOPLEFT", holder, "TOPLEFT",
                                (ox + 256 * (col - 1)) * scale + SHIFT[s][1],
                                -(oy + 256 * (row - 1)) * scale + SHIFT[s][2])
                            e:SetBlendMode("ALPHAKEY")
                            e:SetVertexColor(0, 0, 0, 1)
                            e:Show()
                        end
                    end
                end
            end
            if d.names then
                ln = ln + 1
                local l = label(ln)
                l:SetText(prettyName(key))
                if isKnown then l:SetTextColor(0.75, 0.75, 0.75) else l:SetTextColor(1, 1, 1) end
                l:ClearAllPoints()
                l:SetPoint("CENTER", holder, "TOPLEFT", (ox + w / 2) * scale, -(oy + h / 2) * scale)
                l:Show()
            end
        end
    end
    lastInfo = { missing = missing, total = getn(areas) }
    if ExplorerSwitch then ExplorerSwitch:UpdateText() end
end

----------------------------------------------------------------------
-- switch on the world map
----------------------------------------------------------------------
local function makeSwitch()
    if ExplorerSwitch or not detail() then return end
    local b = CreateFrame("Button", "ExplorerSwitch", detail())
    b:SetWidth(150)
    b:SetHeight(20)
    b:SetPoint("BOTTOMRIGHT", detail(), "BOTTOMRIGHT", -8, 8)
    b:SetFrameLevel(detail():GetFrameLevel() + 6)
    b:SetBackdrop({ bgFile = FLAT, tile = true, tileSize = 16, insets = { left = 0, right = 0, top = 0, bottom = 0 } })
    b:SetBackdropColor(0, 0, 0, 0.75)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    function b:UpdateText()
        local d = db()
        local s = L("SWITCH") .. ": " .. (d.enabled and ("|cff40ff40" .. L("ON") .. "|r") or ("|cffff6060" .. L("OFF") .. "|r"))
        if d.enabled and lastInfo then
            s = s .. "  |cffffffff" .. (lastInfo.total - lastInfo.missing) .. "/" .. lastInfo.total .. "|r"
        end
        self.text:SetText(s)
    end
    b:SetScript("OnClick", function()
        local d = db()
        d.enabled = not d.enabled
        Explorer_Refresh()
        this:UpdateText()
    end)
    b:SetScript("OnEnter", function()
        local t = WorldMapTooltip or GameTooltip
        t:SetOwner(this, "ANCHOR_TOPRIGHT")
        t:SetText(L("SWITCH"), 0.4, 0.8, 1)
        if lastInfo then
            if lastInfo.missing > 0 then t:AddLine(L("UNEXPLORED", lastInfo.missing, lastInfo.total), 1, 1, 1)
            else t:AddLine(L("ALL"), 0.4, 1, 0.4) end
        end
        t:AddLine(L("HELP"), 0.7, 0.7, 0.7)
        t:Show()
    end)
    b:SetScript("OnLeave", function() (WorldMapTooltip or GameTooltip):Hide() end)
    b:UpdateText()
end

----------------------------------------------------------------------
-- events: redraw on the next frame after the map changed
----------------------------------------------------------------------
local dirty = false
local tick = 0
local wasOpen = false
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("WORLD_MAP_UPDATE")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
f:RegisterEvent("ZONE_CHANGED")
f:RegisterEvent("PLAYER_XP_UPDATE")
f:SetScript("OnEvent", function()
    if event == "PLAYER_LOGIN" then
        db()
        makeSwitch()
    end
    dirty = true
end)
f:SetScript("OnUpdate", function()
    local open = WorldMapFrame and WorldMapFrame:IsVisible()
    if open and not wasOpen then dirty = true end
    wasOpen = open
    if open then
        tick = tick + (arg1 or 0)
        if tick > 1 then tick = 0; dirty = true end
    end
    if dirty and open then
        dirty = false
        makeSwitch()
        Explorer_Refresh()
    end
end)

SLASH_EXPLORER1 = "/explorer"
SlashCmdList["EXPLORER"] = function(text)
    local d = db()
    text = string.lower(text or "")
    local _, _, cmd, rest = string.find(text, "^%s*(%S*)%s*(.-)%s*$")
    if cmd == "explored" then
        d.explored = not d.explored
        msg(L("EXPLORED", d.explored and L("ON") or L("OFF")))
    elseif cmd == "names" then
        d.names = not d.names
        msg(L("NAMES", d.names and L("ON") or L("OFF")))
    elseif cmd == "debug" then
        local n = GetNumMapOverlays and GetNumMapOverlays() or 0
        msg("map: " .. tostring(GetMapInfo and GetMapInfo()) .. ", discovered: " .. n)
        local i
        for i = 1, n do
            local name = GetMapOverlayInfo(i)
            msg("  " .. tostring(name))
        end
    elseif cmd == "border" then
        d.border = not d.border
        msg(L("BORDER", d.border and L("ON") or L("OFF")))
    elseif cmd == "alpha" and tonumber(rest) then
        local a = math.floor(tonumber(rest))
        if a < 10 then a = 10 elseif a > 90 then a = 90 end
        d.alpha = a
        msg(L("ALPHA", a))
    elseif cmd == "" or cmd == "on" or cmd == "off" or cmd == "toggle" then
        if cmd == "on" then d.enabled = true elseif cmd == "off" then d.enabled = false else d.enabled = not d.enabled end
        msg(L("STATE", d.enabled and L("ON") or L("OFF")))
    else
        msg(L("HELP"))
    end
    dirty = true
    if ExplorerSwitch then ExplorerSwitch:UpdateText() end
end

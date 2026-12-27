local SLOT_DEFS = {
	{ key = "HEADSLOT", label = "头部" },
	{ key = "SHOULDERSLOT", label = "肩部" },
	{ key = "BACKSLOT", label = "背部" },
	{ key = "CHESTSLOT", label = "胸部" },
	{ key = "WRISTSLOT", label = "手腕" },
	{ key = "HANDSSLOT", label = "手部" },
	{ key = "WAISTSLOT", label = "腰部" },
	{ key = "LEGSLOT", label = "腿部" },
	{ key = "FEETSLOT", label = "脚部" },
	{ key = "MAINHANDSLOT", label = "主手" },
	{ key = "OFFHANDSLOT", label = "副手" },
	{ key = "TABARDSLOT", label = "战袍" },
	{ key = "SHIRTSLOT", label = "衬衣" },
}
local KEEP_SLOTS = { FEETSLOT = true, HANDSSLOT = true, WAISTSLOT = true }
local EXTRA_SEP = "~"
local CARD_W = 300
local CARD_H = 525
local TEXT_AREA_H = 90
-- 拖动换算：每逻辑像素对应的模型单位 / 弧度。
-- 先用 0.01 保持原手感；再按实际客户端校准（见 README）。
local PAN_UNITS_PER_PIXEL = 0.01
local ROT_RADIANS_PER_PIXEL = 0.01
local GOLD_R, GOLD_G, GOLD_B = 1, 0.95, 0.6
local NORMAL_BG_R, NORMAL_BG_G, NORMAL_BG_B = 0.1, 0.2, 0.3
local NORMAL_BD_R, NORMAL_BD_G, NORMAL_BD_B = 0.5, 0.8, 1
local function KillTree(f)
	if not f then
		return
	end
	for _, c in ipairs({ f:GetChildren() }) do
		KillTree(c)
	end
	f:Hide()
	f:SetParent(nil)
end
local function SanitizeName(s)
	if type(s) ~= "string" then
		return ""
	end
	return (s:gsub("|", "｜"):gsub(":", "："):gsub(";", "；"):gsub("\n", " "):gsub("~", "～"):gsub("%%", "％"))
end
local function SerializeModels(models)
	local parts = {}
	table.insert(parts, tostring(#models))
	for _, m in ipairs(models) do
		table.insert(parts, tostring(m.creatureID or 0))
		table.insert(parts, tostring(m.animID or 0))
		table.insert(parts, tostring(m.scale or 1))
		table.insert(parts, tostring(m.facing or 0))
		table.insert(parts, tostring(m.posZ or 0))
		table.insert(parts, tostring(m.posX or 0))
		table.insert(parts, tostring(m.posY or 0))
		table.insert(parts, tostring(m.size or CARD_H))
		table.insert(parts, m.isPlayer and "1" or "0")
		table.insert(parts, SanitizeName(m.playerName or ""))
		table.insert(parts, SanitizeName(m.customName or ""))
		table.insert(parts, m.hidden and "1" or "0")
		for _, def in ipairs(SLOT_DEFS) do
			local slots = m.slots or {}
			table.insert(parts, tostring(slots[def.key] or 0))
		end
		table.insert(parts, tostring(m.rotX or 0))
		table.insert(parts, tostring(m.rotY or 0))
		table.insert(parts, tostring(m.rotZ or 0))
	end
	return table.concat(parts, "|")
end
local function SplitPreserveEmpty(str, sep)
	local parts = {}
	local pos = 1
	while true do
		local s, e = string.find(str, sep, pos, true)
		if not s then
			table.insert(parts, string.sub(str, pos))
			break
		end
		table.insert(parts, string.sub(str, pos, s - 1))
		pos = e + 1
	end
	return parts
end
local function DeserializeModels(str)
	if not str or str == "" or str == "nil" then
		return nil
	end
	local parts = SplitPreserveEmpty(str, "|")
	local idx = 1
	local count = tonumber(parts[idx]) or 0
	idx = idx + 1
	if count <= 0 then
		return nil
	end
	local models = {}
	for _ = 1, count do
		local m = {}
		m.creatureID = tonumber(parts[idx]) or 0
		idx = idx + 1
		m.animID = tonumber(parts[idx]) or 0
		idx = idx + 1
		m.scale = tonumber(parts[idx]) or 1
		idx = idx + 1
		m.facing = tonumber(parts[idx]) or 0
		idx = idx + 1
		m.posZ = tonumber(parts[idx]) or 0
		idx = idx + 1
		m.posX = tonumber(parts[idx]) or 0
		idx = idx + 1
		m.posY = tonumber(parts[idx]) or 0
		idx = idx + 1
		m.size = tonumber(parts[idx]) or 0
		if m.size < 50 then
			m.size = CARD_H
		end
		idx = idx + 1
		m.isPlayer = (parts[idx] == "1")
		idx = idx + 1
		m.playerName = parts[idx] or ""
		idx = idx + 1
		m.customName = parts[idx] or ""
		idx = idx + 1
		m.hidden = (parts[idx] == "1")
		idx = idx + 1
		m.slots = {}
		for _, def in ipairs(SLOT_DEFS) do
			m.slots[def.key] = tonumber(parts[idx]) or 0
			idx = idx + 1
		end
		m.rotX = tonumber(parts[idx]) or 0
		idx = idx + 1
		m.rotY = tonumber(parts[idx]) or 0
		idx = idx + 1
		m.rotZ = tonumber(parts[idx]) or 0
		idx = idx + 1
		table.insert(models, m)
	end
	return models
end
local function SerializeCardExtra(card)
	local bg = SanitizeName(card.bgTexture or "")
	local fltR = tostring(math.floor((card.filterR or 1) * 255))
	local fltG = tostring(math.floor((card.filterG or 1) * 255))
	local fltB = tostring(math.floor((card.filterB or 1) * 255))
	local fltA = tostring(math.floor((card.filterA or 0) * 100))
	local title = SanitizeName(card.titleText or "")
	local desc = SanitizeName(card.descText or "")
	local txtR = tostring(math.floor((card.textR or 1) * 255))
	local txtG = tostring(math.floor((card.textG or 1) * 255))
	local txtB = tostring(math.floor((card.textB or 1) * 255))
	local tbR = tostring(math.floor((card.textBgR or 0.12) * 255))
	local tbG = tostring(math.floor((card.textBgG or 0.12) * 255))
	local tbB = tostring(math.floor((card.textBgB or 0.12) * 255))
	local bdR = tostring(math.floor((card.frameBorderR or 0.75) * 255))
	local bdG = tostring(math.floor((card.frameBorderG or 0.75) * 255))
	local bdB = tostring(math.floor((card.frameBorderB or 0.75) * 255))
	local bgS = tostring(card.bgScale or 1)
	local bgOX = tostring(card.bgOffsetX or 0)
	local bgOY = tostring(card.bgOffsetY or 0)
	local bgAsp = tostring(card.bgAspect or 1.5)
	return table.concat(
		{
			bg,
			fltR,
			fltG,
			fltB,
			fltA,
			title,
			desc,
			txtR,
			txtG,
			txtB,
			tbR,
			tbG,
			tbB,
			bdR,
			bdG,
			bdB,
			bgS,
			bgOX,
			bgOY,
			bgAsp,
		},
		EXTRA_SEP
	)
end
local function DeserializeCardExtra(str)
	local out = {}
	if not str or str == "" then
		return out
	end
	local p = SplitPreserveEmpty(str, EXTRA_SEP)
	out.bgTexture = p[1] or ""
	out.filterR = (tonumber(p[2]) or 255) / 255
	out.filterG = (tonumber(p[3]) or 255) / 255
	out.filterB = (tonumber(p[4]) or 255) / 255
	out.filterA = (tonumber(p[5]) or 0) / 100
	out.titleText = p[6] or ""
	out.descText = p[7] or ""
	out.textR = (tonumber(p[8]) or 255) / 255
	out.textG = (tonumber(p[9]) or 255) / 255
	out.textB = (tonumber(p[10]) or 255) / 255
	out.textBgR = (tonumber(p[11]) or 30) / 255
	out.textBgG = (tonumber(p[12]) or 30) / 255
	out.textBgB = (tonumber(p[13]) or 30) / 255
	out.frameBorderR = (tonumber(p[14]) or 192) / 255
	out.frameBorderG = (tonumber(p[15]) or 192) / 255
	out.frameBorderB = (tonumber(p[16]) or 192) / 255
	out.bgScale = tonumber(p[17]) or 1
	out.bgOffsetX = tonumber(p[18]) or 0
	out.bgOffsetY = tonumber(p[19]) or 0
	out.bgAspect = tonumber(p[20]) or 1.5
	return out
end
local function SerializeCards(cards)
	local pieces = {}
	for _, card in ipairs(cards) do
		local name = SanitizeName(card.name or "")
		local modelStr = SerializeModels(card.models or {})
		local extraStr = SerializeCardExtra(card)
		table.insert(pieces, name .. "\1" .. modelStr .. "\4" .. extraStr)
	end
	return table.concat(pieces, "\2")
end
local function DeserializeCards(str)
	local cards = {}
	if not str or str == "" or str == "nil" then
		return cards
	end
	local cardSegs = SplitPreserveEmpty(str, "\2")
	for _, seg in ipairs(cardSegs) do
		local p1 = string.find(seg, "\1", 1, true)
		if p1 then
			local name = string.sub(seg, 1, p1 - 1)
			local rest = string.sub(seg, p1 + 1)
			local p4 = string.find(rest, "\4", 1, true)
			local modelStr, extraStr
			if p4 then
				modelStr = string.sub(rest, 1, p4 - 1)
				extraStr = string.sub(rest, p4 + 1)
			else
				modelStr = rest
				extraStr = ""
			end
			local models = DeserializeModels(modelStr) or {}
			local extra = DeserializeCardExtra(extraStr)
			local card = { name = name, models = models }
			for k, v in pairs(extra) do
				card[k] = v
			end
			table.insert(cards, card)
		end
	end
	return cards
end
local function GetDisplayName(m, index)
	local namePart = (m.customName and m.customName ~= "") and m.customName or ("模型" .. index)
	local idPart
	if m.isPlayer and m.playerName and m.playerName ~= "" then
		idPart = m.playerName
	else
		idPart = tostring(m.creatureID or 0)
	end
	return namePart .. "：" .. idPart
end
local function ApplyRotation(frame, rx, ry, rz)
	if not frame then
		return
	end
	-- 编辑器的拖动只用了 SetFacing，这里也用同一个 API，
	-- 避免 SetRotation + SetFacing 把 yaw 应用两次。
	if frame.SetFacing then
		frame:SetFacing(rx)
	elseif frame.SetRotation then
		frame:SetRotation(rx)
	end
	if frame.SetPitch then
		frame:SetPitch(ry)
	end
	if frame.SetRoll then
		frame:SetRoll(rz)
	end
end
-- 只负责“摆姿势”，不负责 SetCreature / TryOn。
-- 位置必须最后设：SetCreature、Undress、TryOn 之后位置/朝向可能被客户端重置。
local function ApplyModelPose(frame, m)
	if not frame then
		return
	end
	frame:SetModelScale(m.scale or 1)
	frame:SetAnimation(m.animID or 0)
	ApplyRotation(frame, m.facing or 0, m.rotY or 0, m.rotZ or 0)
	frame:SetPosition(m.posZ or 0, m.posX or 0, m.posY or 0)
end
local function ApplyModelEquipment(frame, m)
	if not frame then
		return
	end
	local keepItems = {}
	local slots = m.slots or {}
	for _, def in ipairs(SLOT_DEFS) do
		if KEEP_SLOTS[def.key] then
			local iv = slots[def.key] or 0
			if iv > 0 then
				keepItems[#keepItems + 1] = { key = def.key, id = iv }
			end
		end
	end
	frame:Undress()
	for _, it in ipairs(keepItems) do
		frame:TryOn("item:" .. it.id, it.key)
	end
	for _, def in ipairs(SLOT_DEFS) do
		if not KEEP_SLOTS[def.key] then
			local itemID = slots[def.key] or 0
			if itemID > 0 then
				frame:TryOn("item:" .. itemID, def.key)
			end
		end
	end
	-- 穿完装备后再摆姿势/位置
	ApplyModelPose(frame, m)
end
local function ApplyModelSettings(frame, m)
	ApplyModelEquipment(frame, m)
end
local function ApplyGoldVisual(btn, on)
	if on then
		btn:SetBackdropColor(GOLD_R, GOLD_G, GOLD_B, 0.35)
		btn:SetBackdropBorderColor(GOLD_R, GOLD_G, GOLD_B, 1)
		if btn._label then
			btn._label:SetTextColor(GOLD_R, GOLD_G, GOLD_B, 1)
		end
	else
		btn:SetBackdropColor(NORMAL_BG_R, NORMAL_BG_G, NORMAL_BG_B, 0.95)
		btn:SetBackdropBorderColor(NORMAL_BD_R, NORMAL_BD_G, NORMAL_BD_B, 1)
		if btn._label then
			btn._label:SetTextColor(1, 1, 1, 1)
		end
	end
end
local function StyleGoldButton(btn)
	local fs = btn._label or btn:GetFontString()
	if fs then
		btn._label = fs
	end
	btn._selected = false
	btn:SetScript("OnEnter", function(self)
		ApplyGoldVisual(self, true)
	end)
	btn:SetScript("OnLeave", function(self)
		if self._selected then
			ApplyGoldVisual(self, true)
		else
			ApplyGoldVisual(self, false)
		end
	end)
end
local function SetButtonSelected(btn, selected)
	btn._selected = selected and true or false
	ApplyGoldVisual(btn, btn._selected)
end
local function StyleCardButton(btn, text)
	btn:SetBackdrop({
		bgFile = "Interface/Tooltips/UI-Tooltip-Background",
		edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 12,
		insets = { left = 2, right = 2, top = 2, bottom = 2 },
	})
	btn:SetBackdropColor(NORMAL_BG_R, NORMAL_BG_G, NORMAL_BG_B, 0.95)
	btn:SetBackdropBorderColor(NORMAL_BD_R, NORMAL_BD_G, NORMAL_BD_B, 1)
	local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	fs:SetPoint("CENTER", 0, 0)
	fs:SetFont(fs:GetFont(), 12)
	fs:SetText(text or "")
	fs:SetTextColor(1, 1, 1, 1)
	btn._label = fs
	StyleGoldButton(btn)
	return fs
end
local function GenerateStandaloneCode(modelsData, extra)
	local dataStr = SerializeModels(modelsData)
	local extraStr = SerializeCardExtra(extra or {})
	local dataLiteral = string.format("%q", dataStr)
	local extraLiteral = string.format("%q", extraStr)
	local tpl = [[
local G = (args and args._G) or _G
-- 如果上一张卡还开着，先关掉它，而不是静默 return；
-- 这样即使上次脚本中途出错，下一次打开也不会“没反应”。
if G.__CARD_CLOSE__ then
    G.pcall(G.__CARD_CLOSE__)
end
G.__CARD_OPEN_FLAG__ = true
do
    local closed = false
    local DATA = @DATA@
    local EXTRA = @EXTRA@
    local SLOT_KEYS = {"HEADSLOT","SHOULDERSLOT","BACKSLOT","CHESTSLOT","WRISTSLOT","HANDSSLOT","WAISTSLOT","LEGSSLOT","FEETSLOT","MAINHANDSLOT","OFFHANDSLOT","TABARDSLOT","SHIRTSLOT"}
    local KEEP_SLOTS = {FEETSLOT=true, HANDSSLOT=true, WAISTSLOT=true}
    local CARD_W, CARD_H = 300, 525
    local TEXT_AREA_H = 90

    local function Split(str, sep)
        local t = {}
        local pos = 1
        while true do
            local s, e = string.find(str, sep, pos, true)
            if not s then t[#t+1] = string.sub(str, pos); break end
            t[#t+1] = string.sub(str, pos, s-1)
            pos = e + 1
        end
        return t
    end

    local function Decode(s)
        if not s or s == "" or s == "nil" then return {} end
        local p = Split(s, "|")
        local i = 1
        local n = tonumber(p[i]) or 0; i = i + 1
        local out = {}
        for _ = 1, n do
            local m = {}
            m.cid = tonumber(p[i]) or 0; i = i + 1
            m.anim = tonumber(p[i]) or 0; i = i + 1
            m.scale = tonumber(p[i]) or 1; i = i + 1
            m.facing = tonumber(p[i]) or 0; i = i + 1
            m.pz = tonumber(p[i]) or 0; i = i + 1
            m.px = tonumber(p[i]) or 0; i = i + 1
            m.py = tonumber(p[i]) or 0; i = i + 1
            m.size = tonumber(p[i]) or 0; i = i + 1
            m.isPlayer = (p[i] == "1"); i = i + 1
            m.pname = p[i] or ""; i = i + 1
            m.cname = p[i] or ""; i = i + 1
            m.hidden = (p[i] == "1"); i = i + 1
            m.slots = {}
            for _, k in ipairs(SLOT_KEYS) do
                m.slots[k] = tonumber(p[i]) or 0; i = i + 1
            end
            m.rotX = tonumber(p[i]) or 0; i = i + 1
            m.rotY = tonumber(p[i]) or 0; i = i + 1
            m.rotZ = tonumber(p[i]) or 0; i = i + 1
            out[#out+1] = m
        end
        return out
    end

    local function DecodeExtra(s)
        local e = { bg="", fr=1, fg=1, fb=1, fa=0, title="", desc="", tr=1, tg=1, tb=1, tbr=0.12, tbg=0.12, tbb=0.12, br=0.75, bgc=0.75, bb=0.75, bgScale=1, bgOffsetX=0, bgOffsetY=0, bgAspect=1.5 }
        if not s or s == "" then return e end
        local p = Split(s, "~")
        e.bg = p[1] or ""
        e.fr = (tonumber(p[2]) or 255) / 255
        e.fg = (tonumber(p[3]) or 255) / 255
        e.fb = (tonumber(p[4]) or 255) / 255
        e.fa = (tonumber(p[5]) or 0) / 100
        e.title = p[6] or ""
        e.desc = p[7] or ""
        e.tr = (tonumber(p[8]) or 255) / 255
        e.tg = (tonumber(p[9]) or 255) / 255
        e.tb = (tonumber(p[10]) or 255) / 255
        e.tbr = (tonumber(p[11]) or 30) / 255
        e.tbg = (tonumber(p[12]) or 30) / 255
        e.tbb = (tonumber(p[13]) or 30) / 255
        e.br = (tonumber(p[14]) or 192) / 255
        e.bgc = (tonumber(p[15]) or 192) / 255
        e.bb = (tonumber(p[16]) or 192) / 255
        e.bgScale = tonumber(p[17]) or 1
        e.bgOffsetX = tonumber(p[18]) or 0
        e.bgOffsetY = tonumber(p[19]) or 0
        e.bgAspect = tonumber(p[20]) or 1.5
        return e
    end

    local function ApplyRotation(frame, rx, ry, rz)
        -- 编辑器拖动只用了 SetFacing，这里也保持同一个 API
        if frame.SetFacing then frame:SetFacing(rx)
        elseif frame.SetRotation then frame:SetRotation(rx) end
        if frame.SetPitch then frame:SetPitch(ry) end
        if frame.SetRoll then frame:SetRoll(rz) end
    end

    local function ApplyPose(frame, m)
        frame:SetModelScale(m.scale or 1)
        frame:SetAnimation(m.anim or 0)
        ApplyRotation(frame, m.facing or 0, m.rotY or 0, m.rotZ or 0)
        frame:SetPosition(m.pz or 0, m.px or 0, m.py or 0)
    end

    local function ModelReady(frame)
        if frame.IsLoaded then
            local ok, v = G.pcall(frame.IsLoaded, frame)
            if ok and v ~= nil then return v and true or false end
        end
        if frame.HasModel then
            local ok, v = G.pcall(frame.HasModel, frame)
            if ok and v ~= nil then return v and true or false end
        end
        return nil
    end

    local function LoadModel(frame, m, onReady)
        local size = tonumber(m.size) or CARD_H
        if size < 50 then size = CARD_H end
        frame:SetSize(size, size)
        frame:SetPoint("CENTER", frame:GetParent(), "CENTER", 0, 0)
        -- 用 0.01 而不是 0：alpha 0 的模型可能根本不产生几何，
        -- 等 1.5 秒再显示反而把加载时间浪费掉。
        frame:SetAlpha(0.01)
        frame:Show()

        G.pcall(function()
            frame:SetModelScale(1)
            frame:SetPosition(0, 0, 0)
            if frame.SetFacing then frame:SetFacing(0) end
            frame:SetAnimation(0)
            frame:SetCreature(m.cid)
        end)

        local started, tries, settled, readyHits = G.GetTime(), 0, false, 0

        local function finish()
            if closed or settled then return end
            settled = true
            G.pcall(function() frame:Undress() end)
            for _, k in ipairs(SLOT_KEYS) do
                local id = m.slots[k] or 0
                if id > 0 then
                    G.pcall(function() frame:TryOn("item:" .. id, k) end)
                end
            end
            ApplyPose(frame, m)
            -- 等装备合成完再补一次，然后才显示
            G.C_Timer.After(0.2, function()
                if closed then return end
                ApplyPose(frame, m)
                frame:SetAlpha(1)
                if onReady then onReady() end
            end)
        end

        local function retry()
            tries = tries + 1
            -- 只重发 SetCreature，不要 ClearModel：
            -- 如果模型其实正在加载，ClearModel 会让它从头再来。
            G.pcall(function() frame:SetCreature(m.cid) end)
        end

        local function late(n)
            if closed or n > 10 then return end
            ApplyPose(frame, m)
            G.C_Timer.After(0.6, function() late(n + 1) end)
        end

        local function poll()
            if closed then return end
            local now = G.GetTime()
            local ready = ModelReady(frame)
            if ready == false and tries < 3 and now - started > (tries + 1) * 0.5 then
                retry()
            end
            if ready == true then readyHits = readyHits + 1 else readyHits = 0 end
            if readyHits >= 2 or now - started > 8 then
                finish()
                return
            end
            if ready == nil and now - started > 2.0 then
                -- 客户端没有就绪 API：先显示，再在后台补位置
                finish()
                late(1)
                return
            end
            G.C_Timer.After(0.1, poll)
        end
        G.C_Timer.After(0.1, poll)
    end

    local models = Decode(DATA)
    local extra = DecodeExtra(EXTRA)
    local visible = {}
    for _, m in ipairs(models) do
        if not m.hidden then visible[#visible+1] = m end
    end
    if #visible == 0 then
        G.__CARD_OPEN_FLAG__ = false
        return
    end

    local holder = G.CreateFrame("Frame", nil, G.UIParent)
    holder:SetSize(CARD_W, CARD_H + 40)
    holder:SetPoint("CENTER")
    holder:SetFrameStrata("FULLSCREEN_DIALOG")
    holder:EnableMouse(true)
    holder:SetMovable(true)
    holder:RegisterForDrag("LeftButton")
    holder:SetScript("OnDragStart", holder.StartMoving)
    holder:SetScript("OnDragStop", holder.StopMovingOrSizing)
    -- 不要用 alpha 0 等 1.5 秒：那会阻止模型真正加载。
    -- 用黑幕遮住即可，holder 本身保持可见。
    holder:SetAlpha(1)

    local panel = G.CreateFrame("Frame", nil, holder)
    panel:SetSize(CARD_W, CARD_H)
    panel:SetPoint("TOP", holder, "TOP", 0, 0)
    panel:SetClipsChildren(true)
    panel:EnableMouse(true)
    panel:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then holder:StartMoving() end
    end)
    panel:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" then holder:StopMovingOrSizing() end
    end)

    local panelBg = panel:CreateTexture(nil, "BACKGROUND")
    panelBg:SetAllPoints(panel)
    panelBg:SetColorTexture(0, 0, 0, 1)

    local bgFrame = G.CreateFrame("Frame", nil, panel)
    bgFrame:SetAllPoints(panel)
    bgFrame:SetFrameLevel(panel:GetFrameLevel() + 1)
    bgFrame:EnableMouse(false)

    local modelLayer = G.CreateFrame("Frame", nil, panel)
    modelLayer:SetAllPoints(panel)
    modelLayer:SetFrameLevel(panel:GetFrameLevel() + 2)
    modelLayer:EnableMouse(false)
    modelLayer:SetClipsChildren(true)

    local filterLayer = G.CreateFrame("Frame", nil, panel)
    filterLayer:SetAllPoints(panel)
    filterLayer:SetFrameLevel(panel:GetFrameLevel() + 5)
    filterLayer:EnableMouse(false)
    filterLayer:SetClipsChildren(true)

    local overlayFrame = G.CreateFrame("Frame", nil, panel)
    overlayFrame:SetAllPoints(panel)
    overlayFrame:SetFrameLevel(panel:GetFrameLevel() + 10)
    overlayFrame:EnableMouse(false)

    local bgTex = bgFrame:CreateTexture(nil, "BACKGROUND")
    bgTex:SetColorTexture(0, 0, 0, 0)
    bgTex:SetSize(CARD_H * (extra.bgAspect or 1.5) * (extra.bgScale or 1), CARD_H * (extra.bgScale or 1))
    bgTex:SetPoint("CENTER", bgFrame, "CENTER", extra.bgOffsetX or 0, extra.bgOffsetY or 0)
    if extra.bg ~= "" then
        G.pcall(function()
            bgTex:SetTexture(extra.bg)
        end)
    end

    local borderFrame = G.CreateFrame("Frame", nil, holder, "BackdropTemplate")
    borderFrame:SetPoint("TOPLEFT", panel, "TOPLEFT", -14, 14)
    borderFrame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 14, -14)
    borderFrame:SetBackdrop({ bgFile = nil, edgeFile = "interface/lfgframe/lfgborder.blp", edgeSize = 48, insets = { left = 0, right = 0, top = 0, bottom = 0 } })
    borderFrame:SetBackdropBorderColor(extra.br, extra.bgc, extra.bb, 1)
    borderFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    borderFrame:SetFrameLevel(9000)
    borderFrame:EnableMouse(false)
    borderFrame:Show()

    local preloadMask = G.CreateFrame("Frame", nil, holder)
    preloadMask:SetAllPoints(holder)
    preloadMask:SetFrameStrata("FULLSCREEN_DIALOG")
    preloadMask:SetFrameLevel(8000)
    -- 不拦截鼠标：加载期间也可以点关闭按钮
    preloadMask:EnableMouse(false)
    local maskBg = preloadMask:CreateTexture(nil, "BACKGROUND")
    maskBg:SetAllPoints()
    maskBg:SetColorTexture(0, 0, 0, 1)
    local maskText = preloadMask:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    maskText:SetPoint("CENTER", preloadMask, "CENTER", 0, 0)
    maskText:SetText("绿宝石出品\n正在加载模型 0/" .. #visible)
    maskText:SetTextColor(0, 1, 0, 1)
    maskText:SetFont(maskText:GetFont(), 28, "OUTLINE")
    preloadMask:Show()

    local frames = {}
    local total = #visible
    local readyCount = 0
    local revealed = false

    local function Reveal()
        if closed or revealed then return end
        revealed = true
        if not preloadMask then
            holder:SetAlpha(1)
            return
        end
        local startT = G.GetTime()
        local fadeDur = 0.35
        local ticker
        ticker = G.C_Timer.NewTicker(0.02, function()
            if closed or not preloadMask then
                if ticker then ticker:Cancel() end
                return
            end
            local a = 1 - (G.GetTime() - startT) / fadeDur
            if a <= 0 then
                preloadMask:Hide()
                preloadMask:SetParent(nil)
                preloadMask = nil
                if ticker then ticker:Cancel() end
                return
            end
            preloadMask:SetAlpha(a)
        end)
    end

    local function OneReady()
        if closed then return end
        readyCount = readyCount + 1
        if preloadMask and maskText then
            maskText:SetText("绿宝石出品\n正在加载模型 " .. readyCount .. "/" .. total)
        end
        if readyCount >= total then
            Reveal()
        end
    end

    for _, m in ipairs(visible) do
        local f = G.CreateFrame("DressUpModel", nil, modelLayer)
        f:EnableMouse(false)
        -- 每个模型自己等待就绪，全部就绪后才淡出黑幕。
        LoadModel(f, m, OneReady)
        frames[#frames+1] = f
    end

    local filter = filterLayer:CreateTexture(nil, "ARTWORK")
    filter:SetAllPoints(filterLayer)
    filter:SetColorTexture(extra.fr, extra.fg, extra.fb, extra.fa)

    local textBg = overlayFrame:CreateTexture(nil, "ARTWORK")
    textBg:SetSize(CARD_W - 4, TEXT_AREA_H)
    textBg:SetPoint("BOTTOM", overlayFrame, "BOTTOM", 0, 2)
    textBg:SetColorTexture(extra.tbr, extra.tbg, extra.tbb, 1)

    local titleFs = overlayFrame:CreateFontString(nil, "OVERLAY")
    titleFs:SetPoint("TOPLEFT", textBg, "TOPLEFT", 12, -11)
    titleFs:SetSize(CARD_W - 20, 24)
    titleFs:SetJustifyH("LEFT")
    titleFs:SetFont(G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 16, "")
    titleFs:SetText(extra.title ~= "" and extra.title or "")
    titleFs:SetTextColor(extra.tr, extra.tg, extra.tb, 1)

    local descFs = overlayFrame:CreateFontString(nil, "OVERLAY")
    descFs:SetPoint("TOPLEFT", titleFs, "BOTTOMLEFT", 0, -5)
    descFs:SetSize(CARD_W - 20, TEXT_AREA_H - 40)
    descFs:SetJustifyH("LEFT")
    descFs:SetJustifyV("TOP")
    descFs:SetWordWrap(true)
    descFs:SetFont(G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
    descFs:SetText(extra.desc ~= "" and extra.desc or "")
    descFs:SetTextColor(extra.tr, extra.tg, extra.tb, 1)

    local closeBtn = G.CreateFrame("Button", nil, overlayFrame, "BackdropTemplate")
    closeBtn:SetSize(60, 20)
    closeBtn:SetPoint("BOTTOMRIGHT", textBg, "BOTTOMRIGHT", -6, 10)
    closeBtn:SetBackdrop({ bgFile = "Interface/Tooltips/UI-Tooltip-Background", edgeFile = "Interface/Tooltips/UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 12, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    closeBtn:SetBackdropColor(0.3, 0.3, 0.3, 1)
    closeBtn:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    local closeFs = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    closeFs:SetPoint("CENTER", 0, 2)
    closeFs:SetFont(closeFs:GetFont(), 12)
    closeFs:SetText("close")
    closeFs:SetTextColor(1, 1, 1, 1)
    local function Close()
        if closed then return end
        closed = true
        G.__CARD_OPEN_FLAG__ = false
        if G.__CARD_CLOSE__ == Close then
            G.__CARD_CLOSE__ = nil
        end
        for _, f in ipairs(frames) do
            G.pcall(function() f:ClearModel() end)
            f:Hide()
            f:SetParent(nil)
        end
        local function Kill(f)
            if not f then return end
            for _, c in ipairs({ f:GetChildren() }) do Kill(c) end
            f:Hide()
            f:SetParent(nil)
        end
        Kill(holder)
        G.pcall(function() effect("run_workflow", args, "o", "close", 0) end)
    end
    G.__CARD_CLOSE__ = Close
    holder:SetScript("OnHide", function()
        if not closed then Close() end
    end)
    closeBtn:SetScript("OnClick", Close)

    -- 超时兜底：即使客户端没有可靠的 IsLoaded/HasModel，也不能永远卡在黑幕。
    G.C_Timer.After(9.0, function()
        if closed or revealed then return end
        if maskText then
            maskText:SetText("部分模型加载超时\n关闭后重新打开可重试")
        end
        Reveal()
    end)
end
]]
	local s1 = string.find(tpl, "@DATA@", 1, true)
	local s2 = string.find(tpl, "@EXTRA@", 1, true)
	local out
	if s1 and s2 then
		local before = string.sub(tpl, 1, s1 - 1)
		local mid = string.sub(tpl, s1 + 6, s2 - 1)
		local after = string.sub(tpl, s2 + 7)
		out = before .. dataLiteral .. mid .. extraLiteral .. after
	else
		out = tpl
	end
	return out
end
local function CreateCardEditor()
	local G = (args and args._G) or _G
	local SAVE_KEY = "CARD_EDITOR_FINAL_V8"
	local EDIT_SAVE_KEY = "CARD_EDITOR_EDIT_V8"
	if G.CardEditorPanel then
		if G.CardEditorPanel.__closeModels then
			G.pcall(G.CardEditorPanel.__closeModels)
		end
		G.CardEditorPanel:Hide()
		G.CardEditorPanel:SetParent(nil)
		G.CardEditorPanel = nil
	end
	if G.CardDisplayPanel then
		G.CardDisplayPanel:Hide()
		G.CardDisplayPanel:SetParent(nil)
		G.CardDisplayPanel = nil
	end
	if G.CardPreloadScreen then
		G.CardPreloadScreen:Hide()
		G.CardPreloadScreen:SetParent(nil)
		G.CardPreloadScreen = nil
	end
	local savedEdit = getVar(args, "o", EDIT_SAVE_KEY)
	local cards = DeserializeCards(savedEdit)
	local function StartPreloadAndRun(callback)
		-- 旧版这里用 1x1、alpha 0 的模型做“预加载”，实际不会产生有效几何，
		-- 还会让编辑器延迟打开。现在直接打开编辑器，由每个模型自己的加载器负责。
		callback()
	end
	StartPreloadAndRun(function()
		if G.CardEditorPanel then
			return
		end
		local selectedCardIndex = nil
		local currentModels = {}
		local selectedIndex = nil
		local modelFrames = {}
		local cardRows = {}
		local modelRows = {}
		local currentCard = nil
		local bgSelected = false
		local bgOffsetX, bgOffsetY, bgScale = 0, 0, 1
		local bgAspect = 1.5
		local bgTex = nil
		local filterTex = nil
		local textBgTex = nil
		local titleFs = nil
		local descFs = nil
		local loadingFs = nil
		local ShowCard
		local RefreshCardList
		local RefreshModelList
		local RefreshSlotPanel
		local HideRightPanel
		local ShowRightPanel
		local ClearCardRows
		local ClearModelRows
		local ShowRenameCardDialog
		local ShowRenameModelDialog
		local ShowBgDialog
		local function AutoSave()
			local ok, err = G.pcall(setVar, args, "o", EDIT_SAVE_KEY, SerializeCards(cards))
			if not ok and G.print then
				G.print("[卡片编辑器] 保存失败: " .. tostring(err))
			end
		end
		local LEFT_PAD = 20
		local CARD_GAP = 20
		local EDIT_W = 380
		local SLOT_W = 260
		local SLOT_GAP = 10
		local RIGHT_PAD = 20
		local LIST_W = 200
		local LIST_GAP = 20
		local totalWidth = LEFT_PAD + LIST_W + LIST_GAP + CARD_W + CARD_GAP + EDIT_W + SLOT_GAP + SLOT_W + RIGHT_PAD
		local panel = G.CreateFrame("Frame", "CardEditorPanel", G.UIParent, "BackdropTemplate")
		panel:SetSize(totalWidth, CARD_H + 60)
		panel:SetPoint("CENTER")
		panel:SetFrameStrata("FULLSCREEN_DIALOG")
		panel:EnableMouse(true)
		panel:SetMovable(true)
		panel:RegisterForDrag("LeftButton")
		panel:SetScript("OnDragStart", panel.StartMoving)
		panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
		panel:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8x8",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true,
			tileSize = 32,
			edgeSize = 48,
			insets = { left = 11, right = 12, top = 12, bottom = 11 },
		})
		panel:SetBackdropColor(0, 0, 0, 1)
		panel:SetBackdropBorderColor(0.8, 0.6, 0.2, 1)
		local function CreateModalBlocker()
			local blocker = G.CreateFrame("Frame", nil, G.UIParent)
			blocker:SetAllPoints(G.UIParent)
			blocker:SetFrameStrata("FULLSCREEN_DIALOG")
			blocker:SetFrameLevel(4900)
			blocker:EnableMouse(true)
			blocker:SetScript("OnMouseDown", function() end)
			blocker:SetScript("OnMouseUp", function() end)
			blocker:SetScript("OnMouseWheel", function() end)
			blocker:Show()
			return blocker
		end
		local listPanel = G.CreateFrame("Frame", nil, panel, "BackdropTemplate")
		listPanel:SetSize(LIST_W, CARD_H)
		listPanel:SetPoint("LEFT", panel, "LEFT", LEFT_PAD, 0)
		listPanel:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8x8",
			edgeFile = "Interface\\Buttons\\WHITE8x8",
			tile = true,
			tileSize = 32,
			edgeSize = 3,
		})
		listPanel:SetBackdropColor(0.05, 0.05, 0.08, 1)
		listPanel:SetBackdropBorderColor(0.8, 0.6, 0.2, 1)
		local listTitle = listPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		listTitle:SetText("卡牌列表")
		listTitle:SetTextColor(0.8, 0.6, 0.2, 1)
		listTitle:SetPoint("TOP", listPanel, "TOP", 0, -10)
		local newBtn = G.CreateFrame("Button", nil, listPanel, "UIPanelButtonTemplate")
		newBtn:SetSize(80, 24)
		newBtn:SetPoint("TOPLEFT", listPanel, "TOPLEFT", 10, -40)
		newBtn:SetText("新建")
		local importBtn = G.CreateFrame("Button", nil, listPanel, "UIPanelButtonTemplate")
		importBtn:SetSize(80, 24)
		importBtn:SetPoint("LEFT", newBtn, "RIGHT", 5, 0)
		importBtn:SetText("导入")
		local CARD_SCROLLBAR_W = 22
		local CARD_SCROLL_W = LIST_W - 16 - CARD_SCROLLBAR_W
		local CARD_SCROLL_H = CARD_H - 120
		local cardScrollFrame = G.CreateFrame("ScrollFrame", nil, listPanel, "UIPanelScrollFrameTemplate")
		cardScrollFrame:SetSize(CARD_SCROLL_W, CARD_SCROLL_H)
		cardScrollFrame:SetPoint("TOPLEFT", listPanel, "TOPLEFT", 8, -70)
		local cardChild = G.CreateFrame("Frame", nil, cardScrollFrame)
		cardChild:SetSize(CARD_SCROLL_W, CARD_SCROLL_H)
		cardScrollFrame:SetScrollChild(cardChild)
		local cardArea = G.CreateFrame("Frame", nil, panel, "BackdropTemplate")
		cardArea:SetSize(CARD_W, CARD_H)
		cardArea:SetPoint("LEFT", listPanel, "RIGHT", LIST_GAP, 0)
		cardArea:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8x8",
			edgeFile = "Interface\\Buttons\\WHITE8x8",
			tile = true,
			tileSize = 32,
			edgeSize = 3,
		})
		cardArea:SetBackdropColor(0.05, 0.05, 0.08, 1)
		cardArea:SetBackdropBorderColor(0.8, 0.6, 0.2, 1)
		cardArea:EnableMouse(true)
		cardArea:EnableMouseWheel(true)
		cardArea:SetClipsChildren(true)
		local cardBorderFrame = G.CreateFrame("Frame", nil, panel, "BackdropTemplate")
		cardBorderFrame:SetPoint("TOPLEFT", cardArea, "TOPLEFT", -14, 14)
		cardBorderFrame:SetPoint("BOTTOMRIGHT", cardArea, "BOTTOMRIGHT", 14, -14)
		cardBorderFrame:SetBackdrop({
			bgFile = nil,
			edgeFile = "interface/lfgframe/lfgborder.blp",
			edgeSize = 48,
			insets = { left = 0, right = 0, top = 0, bottom = 0 },
		})
		cardBorderFrame:SetBackdropBorderColor(0.75, 0.75, 0.75, 1)
		cardBorderFrame:SetFrameStrata("FULLSCREEN_DIALOG")
		cardBorderFrame:SetFrameLevel(cardArea:GetFrameLevel() + 1)
		cardBorderFrame:EnableMouse(false)
		cardBorderFrame:Show()
		local baseLevel = cardArea:GetFrameLevel()
		local bgFrame = G.CreateFrame("Frame", nil, cardArea)
		bgFrame:SetAllPoints(cardArea)
		bgFrame:SetFrameLevel(baseLevel + 1)
		bgFrame:EnableMouse(false)
		local modelLayer = G.CreateFrame("Frame", nil, cardArea)
		modelLayer:SetAllPoints(cardArea)
		modelLayer:SetFrameLevel(baseLevel + 2)
		modelLayer:EnableMouse(false)
		modelLayer:SetClipsChildren(true)
		local filterLayer = G.CreateFrame("Frame", nil, cardArea)
		filterLayer:SetAllPoints(cardArea)
		filterLayer:SetFrameLevel(baseLevel + 3)
		filterLayer:EnableMouse(false)
		filterLayer:SetClipsChildren(true)
		local overlayFrame = G.CreateFrame("Frame", nil, cardArea)
		overlayFrame:SetAllPoints(cardArea)
		overlayFrame:SetFrameLevel(baseLevel + 10)
		overlayFrame:EnableMouse(false)
		bgTex = bgFrame:CreateTexture(nil, "BACKGROUND")
		bgTex:SetColorTexture(0, 0, 0, 0)
		bgTex:SetPoint("CENTER", bgFrame, "CENTER", 0, 0)
		bgTex:SetSize(CARD_H * bgAspect, CARD_H)
		textBgTex = overlayFrame:CreateTexture(nil, "ARTWORK")
		textBgTex:SetSize(CARD_W - 4, TEXT_AREA_H)
		textBgTex:SetPoint("BOTTOM", overlayFrame, "BOTTOM", 0, 2)
		textBgTex:SetColorTexture(0.12, 0.12, 0.12, 1)
		titleFs = overlayFrame:CreateFontString(nil, "OVERLAY")
		titleFs:SetPoint("TOPLEFT", textBgTex, "TOPLEFT", 12, -11)
		titleFs:SetSize(CARD_W - 20, 24)
		titleFs:SetJustifyH("LEFT")
		titleFs:SetFont(G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 16, "")
		titleFs:SetText("")
		titleFs:SetTextColor(1, 1, 1, 1)
		descFs = overlayFrame:CreateFontString(nil, "OVERLAY")
		descFs:SetPoint("TOPLEFT", titleFs, "BOTTOMLEFT", 0, -5)
		descFs:SetSize(CARD_W - 20, TEXT_AREA_H - 40)
		descFs:SetJustifyH("LEFT")
		descFs:SetJustifyV("TOP")
		descFs:SetWordWrap(true)
		descFs:SetFont(G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
		descFs:SetText("")
		descFs:SetTextColor(1, 1, 1, 1)
		loadingFs = overlayFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		loadingFs:SetPoint("CENTER", overlayFrame, "CENTER", 0, 80)
		loadingFs:SetText("")
		loadingFs:SetTextColor(0.85, 0.85, 0.85, 1)
		loadingFs:Hide()
		filterTex = filterLayer:CreateTexture(nil, "ARTWORK")
		filterTex:SetAllPoints(filterLayer)
		filterTex:SetColorTexture(1, 1, 1, 0)
		local editPanel = G.CreateFrame("Frame", nil, panel)
		editPanel:SetSize(EDIT_W, CARD_H)
		editPanel:SetPoint("LEFT", cardArea, "RIGHT", CARD_GAP, 0)
		local title = editPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		title:SetText("卡片编辑器")
		title:SetTextColor(0.8, 0.6, 0.2, 1)
		title:SetPoint("TOP", editPanel, "TOP", 0, -10)
		local idLabel = editPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		idLabel:SetText("模型ID:")
		idLabel:SetPoint("TOPLEFT", editPanel, "TOPLEFT", 10, -45)
		local idEdit = G.CreateFrame("EditBox", nil, editPanel, "InputBoxTemplate")
		idEdit:SetSize(100, 24)
		idEdit:SetPoint("LEFT", idLabel, "RIGHT", 10, 0)
		idEdit:SetAutoFocus(false)
		local addBtn = G.CreateFrame("Button", nil, editPanel, "UIPanelButtonTemplate")
		addBtn:SetSize(60, 24)
		addBtn:SetPoint("LEFT", idEdit, "RIGHT", 5, 0)
		addBtn:SetText("添加")
		local getBtn = G.CreateFrame("Button", nil, editPanel, "UIPanelButtonTemplate")
		getBtn:SetSize(60, 24)
		getBtn:SetPoint("LEFT", addBtn, "RIGHT", 5, 0)
		getBtn:SetText("获取")
		local textRow1 = G.CreateFrame("Frame", nil, editPanel)
		textRow1:SetSize(EDIT_W - 20, 24)
		textRow1:SetPoint("TOPLEFT", editPanel, "TOPLEFT", 10, -80)
		local titleLabel = textRow1:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		titleLabel:SetText("标题:")
		titleLabel:SetPoint("LEFT", textRow1, "LEFT", 0, 0)
		local titleEdit = G.CreateFrame("EditBox", nil, textRow1, "InputBoxTemplate")
		titleEdit:SetSize(EDIT_W - 70, 22)
		titleEdit:SetPoint("LEFT", titleLabel, "RIGHT", 5, 0)
		titleEdit:SetAutoFocus(false)
		titleEdit:SetText("")
		local textRow2 = G.CreateFrame("Frame", nil, editPanel)
		textRow2:SetSize(EDIT_W - 20, 24)
		textRow2:SetPoint("TOPLEFT", editPanel, "TOPLEFT", 10, -108)
		local descLabel = textRow2:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		descLabel:SetText("描述:")
		descLabel:SetPoint("LEFT", textRow2, "LEFT", 0, 0)
		local descEdit = G.CreateFrame("EditBox", nil, textRow2, "InputBoxTemplate")
		descEdit:SetSize(EDIT_W - 70, 22)
		descEdit:SetPoint("LEFT", descLabel, "RIGHT", 5, 0)
		descEdit:SetAutoFocus(false)
		descEdit:SetText("")
		local LABEL_W = 55
		local function CreateColorRow(parent, yOffset, labelText, defaults, hasAlpha)
			local row = G.CreateFrame("Frame", nil, parent)
			row:SetSize(EDIT_W - 20, 24)
			row:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, yOffset)
			local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			lbl:SetText(labelText)
			lbl:SetWidth(LABEL_W)
			lbl:SetJustifyH("LEFT")
			lbl:SetPoint("LEFT", row, "LEFT", 0, 0)
			local edits = {}
			for i = 1, (hasAlpha and 4 or 3) do
				local e = G.CreateFrame("EditBox", nil, row, "InputBoxTemplate")
				e:SetSize(40, 22)
				e:SetPoint("LEFT", row, "LEFT", LABEL_W + 5 + (i - 1) * 45, 1)
				e:SetAutoFocus(false)
				e:SetText(tostring(defaults[i] or 0))
				edits[i] = e
			end
			return row, lbl, edits
		end
		local colorRow, colorLabel, colorEdits = CreateColorRow(editPanel, -136, "字色:", { 255, 255, 255 }, false)
		local textR, textG, textB = colorEdits[1], colorEdits[2], colorEdits[3]
		local textBgRow, textBgLabel, textBgEdits = CreateColorRow(editPanel, -164, "底块:", { 30, 30, 30 }, false)
		local textBgR, textBgG, textBgB = textBgEdits[1], textBgEdits[2], textBgEdits[3]
		local borderRow, borderLabel, borderEdits = CreateColorRow(editPanel, -192, "边框:", { 192, 192, 192 }, false)
		local borderR, borderG, borderB = borderEdits[1], borderEdits[2], borderEdits[3]
		local filterRow, filterLabel, filterEdits =
			CreateColorRow(editPanel, -220, "滤镜:", { 255, 255, 255, 0 }, true)
		local filterR, filterG, filterB, filterA = filterEdits[1], filterEdits[2], filterEdits[3], filterEdits[4]
		local bgBtn = G.CreateFrame("Button", nil, editPanel, "BackdropTemplate")
		bgBtn:SetSize(EDIT_W - 20, 24)
		bgBtn:SetPoint("TOPLEFT", editPanel, "TOPLEFT", 10, -248)
		StyleCardButton(bgBtn, "卡牌背景图")
		bgBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		local FINAL_BTN_H = 32
		local FINAL_BTN_BOTTOM = 15
		local listScrollBottomY = FINAL_BTN_BOTTOM + FINAL_BTN_H + 10
		local listScrollTopY = -280
		local listScrollHeight = CARD_H + listScrollTopY - listScrollBottomY
		if listScrollHeight < 100 then
			listScrollHeight = 100
		end
		local listFrame = G.CreateFrame("Frame", nil, editPanel, "BackdropTemplate")
		listFrame:SetSize(EDIT_W - 20, listScrollHeight + 10)
		listFrame:SetPoint("TOPLEFT", editPanel, "TOPLEFT", 10, listScrollTopY + 5)
		listFrame:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8x8",
			edgeFile = "Interface\\Buttons\\WHITE8x8",
			tile = true,
			tileSize = 32,
			edgeSize = 3,
		})
		listFrame:SetBackdropColor(0.05, 0.05, 0.08, 1)
		listFrame:SetBackdropBorderColor(0.8, 0.6, 0.2, 1)
		local SCROLLBAR_W = 22
		local listScroll = G.CreateFrame("ScrollFrame", nil, listFrame, "UIPanelScrollFrameTemplate")
		listScroll:SetSize(EDIT_W - 20 - 16 - SCROLLBAR_W, listScrollHeight)
		listScroll:SetPoint("TOPLEFT", listFrame, "TOPLEFT", 8, -8)
		local listChild = G.CreateFrame("Frame", nil, listScroll)
		listChild:SetSize(EDIT_W - 20 - 16 - SCROLLBAR_W, listScrollHeight)
		listScroll:SetScrollChild(listChild)
		local finalBtn = G.CreateFrame("Button", nil, editPanel, "UIPanelButtonTemplate")
		finalBtn:SetSize(120, FINAL_BTN_H)
		finalBtn:SetPoint("BOTTOM", editPanel, "BOTTOM", 0, FINAL_BTN_BOTTOM)
		finalBtn:SetText("定稿")
		local slotPanel = G.CreateFrame("Frame", nil, panel, "BackdropTemplate")
		slotPanel:SetSize(SLOT_W, CARD_H)
		slotPanel:SetPoint("LEFT", editPanel, "RIGHT", SLOT_GAP, 0)
		slotPanel:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8x8",
			edgeFile = "Interface\\Buttons\\WHITE8x8",
			tile = true,
			tileSize = 32,
			edgeSize = 3,
		})
		slotPanel:SetBackdropColor(0.05, 0.05, 0.08, 1)
		slotPanel:SetBackdropBorderColor(0.8, 0.6, 0.2, 1)
		local slotTitle = slotPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		slotTitle:SetText("模型参数")
		slotTitle:SetTextColor(0.8, 0.6, 0.2, 1)
		slotTitle:SetPoint("TOP", slotPanel, "TOP", 0, -10)
		local slotRows = {}
		local SLOT_START_Y = -40
		local SLOT_LINE_H = 28
		local SLOT_ROW_H = 22
		local function CreateParamRow(parent, labelText, yOffset, initialValue)
			local row = G.CreateFrame("Frame", nil, parent)
			row:SetSize(SLOT_W - 30, SLOT_ROW_H)
			row:SetPoint("TOPLEFT", parent, "TOPLEFT", 15, yOffset)
			local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			lbl:SetText(labelText)
			lbl:SetSize(55, SLOT_ROW_H)
			lbl:SetJustifyH("LEFT")
			lbl:SetPoint("LEFT", row, "LEFT", 0, 0)
			local edit = G.CreateFrame("EditBox", nil, row, "InputBoxTemplate")
			edit:SetSize(80, 22)
			edit:SetPoint("LEFT", lbl, "RIGHT", 8, 0)
			edit:SetAutoFocus(false)
			edit:SetText(tostring(initialValue or 0))
			local applyBtn = G.CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
			applyBtn:SetSize(55, 22)
			applyBtn:SetPoint("LEFT", edit, "RIGHT", 8, 0)
			applyBtn:SetText("应用")
			return row, lbl, edit, applyBtn
		end
		for i, def in ipairs(SLOT_DEFS) do
			local y = SLOT_START_Y - (i - 1) * SLOT_LINE_H
			local row, lbl, edit, applyBtn = CreateParamRow(slotPanel, def.label, y, 0)
			slotRows[def.key] = { row = row, edit = edit, applyBtn = applyBtn, def = def }
		end
		local ANIM_ROW_Y = SLOT_START_Y - #SLOT_DEFS * SLOT_LINE_H
		local animRow, animLbl, animRowEdit, animRowApplyBtn = CreateParamRow(slotPanel, "动作", ANIM_ROW_Y, 0)
		slotRows["__ANIM__"] = { row = animRow, edit = animRowEdit, applyBtn = animRowApplyBtn }
		local SIZE_ROW_Y = ANIM_ROW_Y - SLOT_LINE_H
		local sizeRow, sizeLbl, sizeRowEdit, sizeRowApplyBtn = CreateParamRow(slotPanel, "尺寸", SIZE_ROW_Y, CARD_H)
		slotRows["__SIZE__"] = { row = sizeRow, edit = sizeRowEdit, applyBtn = sizeRowApplyBtn }
		local ZXY_ROW_Y = SIZE_ROW_Y - SLOT_LINE_H
		local zxyRow = G.CreateFrame("Frame", nil, slotPanel)
		zxyRow:SetSize(SLOT_W - 30, SLOT_ROW_H)
		zxyRow:SetPoint("TOPLEFT", slotPanel, "TOPLEFT", 15, ZXY_ROW_Y)
		local zxyLabel = zxyRow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		zxyLabel:SetText("ZXY")
		zxyLabel:SetSize(55, SLOT_ROW_H)
		zxyLabel:SetJustifyH("LEFT")
		zxyLabel:SetPoint("LEFT", zxyRow, "LEFT", 0, 0)
		local zxyZ = G.CreateFrame("EditBox", nil, zxyRow, "InputBoxTemplate")
		zxyZ:SetSize(48, 22)
		zxyZ:SetPoint("LEFT", zxyLabel, "RIGHT", 8, 0)
		zxyZ:SetAutoFocus(false)
		zxyZ:SetText("0")
		local zxyX = G.CreateFrame("EditBox", nil, zxyRow, "InputBoxTemplate")
		zxyX:SetSize(48, 22)
		zxyX:SetPoint("LEFT", zxyZ, "RIGHT", 4, 0)
		zxyX:SetAutoFocus(false)
		zxyX:SetText("0")
		local zxyY = G.CreateFrame("EditBox", nil, zxyRow, "InputBoxTemplate")
		zxyY:SetSize(48, 22)
		zxyY:SetPoint("LEFT", zxyX, "RIGHT", 4, 0)
		zxyY:SetAutoFocus(false)
		zxyY:SetText("0")
		slotRows["__ZXY__"] = { z = zxyZ, x = zxyX, y = zxyY }
		local ROT_ROW_Y = ZXY_ROW_Y - SLOT_LINE_H
		local rotRow = G.CreateFrame("Frame", nil, slotPanel)
		rotRow:SetSize(SLOT_W - 30, SLOT_ROW_H)
		rotRow:SetPoint("TOPLEFT", slotPanel, "TOPLEFT", 15, ROT_ROW_Y)
		local rotLabel = rotRow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		rotLabel:SetText("旋转")
		rotLabel:SetSize(55, SLOT_ROW_H)
		rotLabel:SetJustifyH("LEFT")
		rotLabel:SetPoint("LEFT", rotRow, "LEFT", 0, 0)
		local rotX = G.CreateFrame("EditBox", nil, rotRow, "InputBoxTemplate")
		rotX:SetSize(48, 22)
		rotX:SetPoint("LEFT", rotLabel, "RIGHT", 8, 0)
		rotX:SetAutoFocus(false)
		rotX:SetText("0")
		local rotY = G.CreateFrame("EditBox", nil, rotRow, "InputBoxTemplate")
		rotY:SetSize(48, 22)
		rotY:SetPoint("LEFT", rotX, "RIGHT", 4, 0)
		rotY:SetAutoFocus(false)
		rotY:SetText("0")
		local rotZ = G.CreateFrame("EditBox", nil, rotRow, "InputBoxTemplate")
		rotZ:SetSize(48, 22)
		rotZ:SetPoint("LEFT", rotY, "RIGHT", 4, 0)
		rotZ:SetAutoFocus(false)
		rotZ:SetText("0")
		slotRows["__ROT__"] = { x = rotX, y = rotY, z = rotZ }
		local isRotating = false
		local isPanning = false
		local isBgDragging = false
		local lastX, lastY = nil, nil
		local zSaveTimer = nil
		local inputLock = false
		local function SetEditText(edit, text)
			inputLock = true
			edit:SetText(text)
			inputLock = false
		end
		local function RefreshFilter()
			if not currentCard then
				return
			end
			filterTex:SetColorTexture(
				currentCard.filterR or 1,
				currentCard.filterG or 1,
				currentCard.filterB or 1,
				currentCard.filterA or 0
			)
		end
		local function RefreshBg()
			if not currentCard then
				return
			end
			if currentCard.bgTexture and currentCard.bgTexture ~= "" then
				G.pcall(function()
					bgTex:SetTexture(currentCard.bgTexture)
					bgTex:SetTexCoord(0, 1, 0, 1)
					bgTex:SetVertexColor(1, 1, 1, 1)
				end)
			else
				bgTex:SetTexture(nil)
				bgTex:SetColorTexture(0, 0, 0, 0)
			end
			bgTex:SetSize(CARD_H * (bgAspect or 1.5) * (bgScale or 1), CARD_H * (bgScale or 1))
			bgTex:SetPoint("CENTER", bgFrame, "CENTER", bgOffsetX or 0, bgOffsetY or 0)
		end
		local function RefreshText()
			if not currentCard then
				return
			end
			titleFs:SetText(currentCard.titleText or "")
			descFs:SetText(currentCard.descText or "")
			titleFs:SetTextColor(currentCard.textR or 1, currentCard.textG or 1, currentCard.textB or 1, 1)
			descFs:SetTextColor(currentCard.textR or 1, currentCard.textG or 1, currentCard.textB or 1, 1)
			textBgTex:SetColorTexture(
				currentCard.textBgR or 0.12,
				currentCard.textBgG or 0.12,
				currentCard.textBgB or 0.12,
				1
			)
			cardArea:SetBackdropBorderColor(
				currentCard.frameBorderR or 0.75,
				currentCard.frameBorderG or 0.75,
				currentCard.frameBorderB or 0.75,
				1
			)
			if cardBorderFrame then
				cardBorderFrame:SetBackdropBorderColor(
					currentCard.frameBorderR or 0.75,
					currentCard.frameBorderG or 0.75,
					currentCard.frameBorderB or 0.75,
					1
				)
			end
		end
		local function RefreshCardExtraUI()
			if not currentCard then
				return
			end
			titleEdit:SetText(currentCard.titleText or "")
			descEdit:SetText(currentCard.descText or "")
			textR:SetText(tostring(math.floor((currentCard.textR or 1) * 255)))
			textG:SetText(tostring(math.floor((currentCard.textG or 1) * 255)))
			textB:SetText(tostring(math.floor((currentCard.textB or 1) * 255)))
			textBgR:SetText(tostring(math.floor((currentCard.textBgR or 0.12) * 255)))
			textBgG:SetText(tostring(math.floor((currentCard.textBgG or 0.12) * 255)))
			textBgB:SetText(tostring(math.floor((currentCard.textBgB or 0.12) * 255)))
			borderR:SetText(tostring(math.floor((currentCard.frameBorderR or 0.75) * 255)))
			borderG:SetText(tostring(math.floor((currentCard.frameBorderG or 0.75) * 255)))
			borderB:SetText(tostring(math.floor((currentCard.frameBorderB or 0.75) * 255)))
			filterR:SetText(tostring(math.floor((currentCard.filterR or 1) * 255)))
			filterG:SetText(tostring(math.floor((currentCard.filterG or 1) * 255)))
			filterB:SetText(tostring(math.floor((currentCard.filterB or 1) * 255)))
			filterA:SetText(tostring(math.floor((currentCard.filterA or 0) * 100)))
		end
		local function RefreshZXY()
			local m = selectedIndex and currentModels[selectedIndex] or nil
			if m then
				SetEditText(zxyZ, tostring(m.posZ or 0))
				SetEditText(zxyX, tostring(m.posX or 0))
				SetEditText(zxyY, tostring(m.posY or 0))
			else
				SetEditText(zxyZ, "0")
				SetEditText(zxyX, "0")
				SetEditText(zxyY, "0")
			end
		end
		local function RefreshRot()
			local m = selectedIndex and currentModels[selectedIndex] or nil
			if m then
				SetEditText(rotX, tostring(m.facing or 0))
				SetEditText(rotY, tostring(m.rotY or 0))
				SetEditText(rotZ, tostring(m.rotZ or 0))
			else
				SetEditText(rotX, "0")
				SetEditText(rotY, "0")
				SetEditText(rotZ, "0")
			end
		end
		local function SyncZXYInputs()
			local m = selectedIndex and currentModels[selectedIndex] or nil
			if not m then
				return
			end
			SetEditText(zxyZ, tostring(m.posZ or 0))
			SetEditText(zxyX, tostring(m.posX or 0))
			SetEditText(zxyY, tostring(m.posY or 0))
		end
		local function SyncRotInputs()
			local m = selectedIndex and currentModels[selectedIndex] or nil
			if not m then
				return
			end
			SetEditText(rotX, tostring(m.facing or 0))
			SetEditText(rotY, tostring(m.rotY or 0))
			SetEditText(rotZ, tostring(m.rotZ or 0))
		end
		ClearCardRows = function()
			for _, row in ipairs(cardRows) do
				if row then
					row:Hide()
					row:SetParent(nil)
				end
			end
			cardRows = {}
		end
		ClearModelRows = function()
			for _, row in ipairs(modelRows) do
				if row then
					row:Hide()
					row:SetParent(nil)
				end
			end
			modelRows = {}
		end
		local loadingGeneration = 0
		local loadingLeft = 0
		local function OnCardModelReady(gen)
			if gen ~= loadingGeneration then
				return
			end
			if loadingLeft > 0 then
				loadingLeft = loadingLeft - 1
			end
			if loadingLeft <= 0 and loadingFs then
				loadingFs:Hide()
			end
		end
		local function ForgetModelFrame(f)
			if not f then
				return
			end
			f.__dead = true
			if not f.__ready and f.__gen == loadingGeneration and loadingLeft > 0 then
				loadingLeft = loadingLeft - 1
				if loadingLeft <= 0 and loadingFs then
					loadingFs:Hide()
				end
			end
			G.pcall(function()
				f:ClearModel()
			end)
			f:Hide()
			f:SetParent(nil)
		end
		local function DestroyAllModelFrames(list)
			if not list then
				return
			end
			for k, f in pairs(list) do
				ForgetModelFrame(f)
				list[k] = nil
			end
		end
		local function HideAllModelFrames(list)
			if not list then
				return
			end
			for k, f in pairs(list) do
				ForgetModelFrame(f)
				list[k] = nil
			end
		end
		local function ModelReady(frame)
			if frame.IsLoaded then
				local ok, v = G.pcall(frame.IsLoaded, frame)
				if ok and v ~= nil then
					return v and true or false
				end
			end
			if frame.HasModel then
				local ok, v = G.pcall(frame.HasModel, frame)
				if ok and v ~= nil then
					return v and true or false
				end
			end
			return nil
		end
		local function CreateModelFrame(m, gen)
			local modelFrame = G.CreateFrame("DressUpModel", nil, modelLayer)
			local size = tonumber(m.size) or CARD_H
			if size < 50 then
				size = CARD_H
			end
			modelFrame:SetSize(size, size)
			modelFrame:SetPoint("CENTER", modelLayer, "CENTER", 0, 0)
			modelFrame:EnableMouse(false)
			modelFrame:SetAlpha(0.01)
			modelFrame:Show()
			modelFrame.__gen = gen or loadingGeneration
			modelFrame.__ready = false
			modelFrame.__dead = false

			G.pcall(function()
				modelFrame:SetModelScale(1)
				modelFrame:SetPosition(0, 0, 0)
				if modelFrame.SetFacing then
					modelFrame:SetFacing(0)
				end
				modelFrame:SetAnimation(0)
				modelFrame:SetCreature(m.creatureID)
			end)

			local started, tries, settled, readyHits = G.GetTime(), 0, false, 0

			local function finish()
				if modelFrame.__dead or settled then
					return
				end
				settled = true
				G.pcall(ApplyModelEquipment, modelFrame, m)
				G.C_Timer.After(0.15, function()
					if modelFrame.__dead then
						return
					end
					-- TryOn 之后位置/朝向可能被重置，最后再补一次
					G.pcall(ApplyModelPose, modelFrame, m)
					modelFrame:SetAlpha(1)
					modelFrame.__ready = true
					OnCardModelReady(modelFrame.__gen)
				end)
			end

			local function retry()
				if modelFrame.__dead then
					return
				end
				tries = tries + 1
				-- 只重发 SetCreature，不要 ClearModel：
				-- 如果模型其实正在加载，ClearModel 会让它从头再来。
				G.pcall(function()
					modelFrame:SetCreature(m.creatureID)
				end)
			end

			local function late(n)
				if modelFrame.__dead or n > 10 then
					return
				end
				G.pcall(ApplyModelPose, modelFrame, m)
				G.C_Timer.After(0.6, function()
					late(n + 1)
				end)
			end

			local function poll()
				if modelFrame.__dead then
					return
				end
				local now = G.GetTime()
				local ready = ModelReady(modelFrame)
				if ready == false and tries < 3 and now - started > (tries + 1) * 0.5 then
					retry()
				end
				if ready == true then
					readyHits = readyHits + 1
				else
					readyHits = 0
				end
				if readyHits >= 2 or now - started > 8 then
					finish()
					return
				end
				if ready == nil and now - started > 2.0 then
					-- 没有就绪 API：先显示，再在后台补位置
					finish()
					late(1)
					return
				end
				G.C_Timer.After(0.1, poll)
			end
			G.C_Timer.After(0.1, poll)
			return modelFrame
		end
		HideRightPanel = function()
			HideAllModelFrames(modelFrames)
			if loadingFs then
				loadingFs:Hide()
			end
			selectedIndex = nil
			ClearModelRows()
			if idEdit then
				idEdit:Hide()
			end
			if idLabel then
				idLabel:Hide()
			end
			if addBtn then
				addBtn:Hide()
			end
			if getBtn then
				getBtn:Hide()
			end
			if listFrame then
				listFrame:Hide()
			end
			if listScroll then
				listScroll:Hide()
			end
			if finalBtn then
				finalBtn:Hide()
			end
			if slotPanel then
				slotPanel:Hide()
			end
		end
		ShowRightPanel = function()
			if idEdit then
				idEdit:Show()
			end
			if idLabel then
				idLabel:Show()
			end
			if addBtn then
				addBtn:Show()
			end
			if getBtn then
				getBtn:Show()
			end
			if listFrame then
				listFrame:Show()
			end
			if listScroll then
				listScroll:Show()
			end
			if finalBtn then
				finalBtn:Show()
			end
		end
		ShowCard = function(cardIndex)
			HideAllModelFrames(modelFrames)
			modelFrames = {}
			selectedIndex = nil
			bgSelected = false
			SetButtonSelected(bgBtn, false)
			selectedCardIndex = cardIndex
			currentCard = cards[cardIndex]
			currentModels = currentCard.models or {}
			currentCard.models = currentModels
			if currentCard.bgTexture == nil then
				currentCard.bgTexture = ""
			end
			if currentCard.filterR == nil then
				currentCard.filterR = 1
			end
			if currentCard.filterG == nil then
				currentCard.filterG = 1
			end
			if currentCard.filterB == nil then
				currentCard.filterB = 1
			end
			if currentCard.filterA == nil then
				currentCard.filterA = 0
			end
			if currentCard.titleText == nil then
				currentCard.titleText = ""
			end
			if currentCard.descText == nil then
				currentCard.descText = ""
			end
			if currentCard.textR == nil then
				currentCard.textR = 1
			end
			if currentCard.textG == nil then
				currentCard.textG = 1
			end
			if currentCard.textB == nil then
				currentCard.textB = 1
			end
			if currentCard.textBgR == nil then
				currentCard.textBgR = 0.12
			end
			if currentCard.textBgG == nil then
				currentCard.textBgG = 0.12
			end
			if currentCard.textBgB == nil then
				currentCard.textBgB = 0.12
			end
			if currentCard.frameBorderR == nil then
				currentCard.frameBorderR = 0.75
			end
			if currentCard.frameBorderG == nil then
				currentCard.frameBorderG = 0.75
			end
			if currentCard.frameBorderB == nil then
				currentCard.frameBorderB = 0.75
			end
			if currentCard.bgScale == nil then
				currentCard.bgScale = 1
			end
			if currentCard.bgOffsetX == nil then
				currentCard.bgOffsetX = 0
			end
			if currentCard.bgOffsetY == nil then
				currentCard.bgOffsetY = 0
			end
			if currentCard.bgAspect == nil then
				currentCard.bgAspect = 1.5
			end
			bgScale = currentCard.bgScale
			bgOffsetX = currentCard.bgOffsetX
			bgOffsetY = currentCard.bgOffsetY
			bgAspect = currentCard.bgAspect or 1.5
			RefreshBg()
			RefreshFilter()
			RefreshText()
			RefreshCardExtraUI()
			RefreshZXY()
			RefreshRot()
			local visibleModels = 0
			for _, m in ipairs(currentModels) do
				if not m.hidden then
					visibleModels = visibleModels + 1
				end
			end
			loadingGeneration = loadingGeneration + 1
			loadingLeft = visibleModels
			if loadingFs then
				if visibleModels > 0 then
					loadingFs:SetText("模型加载中…")
					loadingFs:Show()
				else
					loadingFs:Hide()
				end
			end
			local gen = loadingGeneration
			for i, m in ipairs(currentModels) do
				if not m.hidden then
					modelFrames[i] = CreateModelFrame(m, gen)
				end
			end
			RefreshModelList()
			RefreshSlotPanel()
			ShowRightPanel()
			RefreshCardList()
		end
		ShowRenameCardDialog = function(cardIndex)
			local card = cards[cardIndex]
			if not card then
				return
			end
			local blocker = CreateModalBlocker()
			local dialog = G.CreateFrame("Frame", nil, G.UIParent, "BackdropTemplate")
			dialog:SetSize(320, 170)
			dialog:SetPoint("CENTER")
			dialog:SetFrameStrata("FULLSCREEN_DIALOG")
			dialog:SetFrameLevel(5000)
			dialog:SetBackdrop({
				bgFile = "Interface\\Buttons\\WHITE8x8",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true,
				tileSize = 32,
				edgeSize = 48,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
			dialog:SetBackdropColor(0, 0, 0, 1)
			dialog:SetBackdropBorderColor(0.8, 0.6, 0.2, 1)
			local t = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
			t:SetPoint("TOP", dialog, "TOP", 0, -20)
			t:SetText("修改卡牌名称")
			t:SetTextColor(0.8, 0.6, 0.2, 1)
			local edit = G.CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
			edit:SetSize(240, 28)
			edit:SetPoint("TOP", t, "BOTTOM", 0, -20)
			edit:SetAutoFocus(true)
			edit:SetText(card.name or ("卡牌" .. cardIndex))
			local okBtn = G.CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
			okBtn:SetSize(90, 28)
			okBtn:SetPoint("BOTTOMLEFT", dialog, "BOTTOMLEFT", 50, 20)
			okBtn:SetText("确定")
			okBtn:SetFrameLevel(5001)
			local cancelBtn = G.CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
			cancelBtn:SetSize(90, 28)
			cancelBtn:SetPoint("BOTTOMRIGHT", dialog, "BOTTOMRIGHT", -50, 20)
			cancelBtn:SetText("取消")
			cancelBtn:SetFrameLevel(5001)
			local function closeDialog()
				dialog:Hide()
				dialog:SetParent(nil)
				blocker:Hide()
				blocker:SetParent(nil)
			end
			okBtn:SetScript("OnClick", function()
				local nn = edit:GetText() or ""
				if nn == "" then
					nn = "卡牌" .. cardIndex
				end
				card.name = nn
				closeDialog()
				RefreshCardList()
				AutoSave()
				G.PlaySound(822)
			end)
			cancelBtn:SetScript("OnClick", closeDialog)
			dialog:Show()
			edit:SetFocus()
		end
		ShowRenameModelDialog = function(modelIndex)
			local m = currentModels[modelIndex]
			if not m then
				return
			end
			local blocker = CreateModalBlocker()
			local dialog = G.CreateFrame("Frame", nil, G.UIParent, "BackdropTemplate")
			dialog:SetSize(360, 260)
			dialog:SetPoint("CENTER")
			dialog:SetFrameStrata("FULLSCREEN_DIALOG")
			dialog:SetFrameLevel(5000)
			dialog:SetBackdrop({
				bgFile = "Interface\\Buttons\\WHITE8x8",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true,
				tileSize = 32,
				edgeSize = 48,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
			dialog:SetBackdropColor(0, 0, 0, 1)
			dialog:SetBackdropBorderColor(0.8, 0.6, 0.2, 1)
			local t = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
			t:SetPoint("TOP", dialog, "TOP", 0, -20)
			t:SetText("修改模型")
			t:SetTextColor(0.8, 0.6, 0.2, 1)
			local nameLabel = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			nameLabel:SetPoint("TOPLEFT", dialog, "TOPLEFT", 30, -55)
			nameLabel:SetText("名称:")
			local nameEdit = G.CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
			nameEdit:SetSize(230, 28)
			nameEdit:SetPoint("LEFT", nameLabel, "RIGHT", 8, 0)
			nameEdit:SetAutoFocus(false)
			local initialName = m.customName
			if type(initialName) ~= "string" or initialName == "" then
				initialName = "模型" .. modelIndex
			end
			nameEdit:SetText(initialName)
			local idLabelD = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			idLabelD:SetPoint("TOPLEFT", dialog, "TOPLEFT", 30, -95)
			idLabelD:SetText("模型ID:")
			local idEditD = G.CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
			idEditD:SetSize(230, 28)
			idEditD:SetPoint("LEFT", idLabelD, "RIGHT", 8, 0)
			idEditD:SetAutoFocus(false)
			idEditD:SetText(tostring(m.creatureID or 0))
			local okBtn = G.CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
			okBtn:SetSize(90, 28)
			okBtn:SetPoint("BOTTOMLEFT", dialog, "BOTTOMLEFT", 60, 25)
			okBtn:SetText("确定")
			okBtn:SetFrameLevel(5001)
			local cancelBtn = G.CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
			cancelBtn:SetSize(90, 28)
			cancelBtn:SetPoint("BOTTOMRIGHT", dialog, "BOTTOMRIGHT", -60, 25)
			cancelBtn:SetText("取消")
			cancelBtn:SetFrameLevel(5001)
			local function closeDialog()
				dialog:Hide()
				dialog:SetParent(nil)
				blocker:Hide()
				blocker:SetParent(nil)
			end
			okBtn:SetScript("OnClick", function()
				local newName = nameEdit:GetText() or ""
				local newID = tonumber(idEditD:GetText())
				m.customName = newName
				if newID and newID > 0 and newID ~= m.creatureID then
					m.creatureID = newID
					m.isPlayer = false
					m.playerName = ""
					if modelFrames[modelIndex] then
						ForgetModelFrame(modelFrames[modelIndex])
						modelFrames[modelIndex] = nil
					end
					if not m.hidden then
						loadingLeft = loadingLeft + 1
						if loadingFs then
							loadingFs:SetText("模型加载中…")
							loadingFs:Show()
						end
						modelFrames[modelIndex] = CreateModelFrame(m, loadingGeneration)
					end
				end
				closeDialog()
				RefreshModelList()
				AutoSave()
				G.PlaySound(822)
			end)
			cancelBtn:SetScript("OnClick", closeDialog)
			dialog:Show()
			nameEdit:SetFocus()
		end
		ShowBgDialog = function()
			if not currentCard then
				return
			end
			local blocker = CreateModalBlocker()
			local dialog = G.CreateFrame("Frame", nil, G.UIParent, "BackdropTemplate")
			dialog:SetSize(420, 220)
			dialog:SetPoint("CENTER")
			dialog:SetFrameStrata("FULLSCREEN_DIALOG")
			dialog:SetFrameLevel(5000)
			dialog:SetBackdrop({
				bgFile = "Interface\\Buttons\\WHITE8x8",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true,
				tileSize = 32,
				edgeSize = 48,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
			dialog:SetBackdropColor(0, 0, 0, 1)
			dialog:SetBackdropBorderColor(0.8, 0.6, 0.2, 1)
			local t = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
			t:SetPoint("TOP", dialog, "TOP", 0, -20)
			t:SetText("卡牌背景图片")
			t:SetTextColor(0.8, 0.6, 0.2, 1)
			local pathLabel = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			pathLabel:SetPoint("TOPLEFT", dialog, "TOPLEFT", 30, -55)
			pathLabel:SetText("路径:")
			local edit = G.CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
			edit:SetSize(330, 28)
			edit:SetPoint("LEFT", pathLabel, "RIGHT", 8, 0)
			edit:SetAutoFocus(true)
			edit:SetText(currentCard.bgTexture or "")
			local aspectLabel = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			aspectLabel:SetPoint("TOPLEFT", dialog, "TOPLEFT", 30, -95)
			aspectLabel:SetText("宽高比:")
			local aspectEdit = G.CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
			aspectEdit:SetSize(80, 28)
			aspectEdit:SetPoint("LEFT", aspectLabel, "RIGHT", 8, 0)
			aspectEdit:SetAutoFocus(false)
			aspectEdit:SetText(tostring(bgAspect or 1.5))
			local aspectHint = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			aspectHint:SetPoint("LEFT", aspectEdit, "RIGHT", 8, 0)
			aspectHint:SetText("宽/高，默认 1.5")
			local okBtn = G.CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
			okBtn:SetSize(90, 28)
			okBtn:SetPoint("BOTTOMLEFT", dialog, "BOTTOMLEFT", 80, 25)
			okBtn:SetText("确定")
			okBtn:SetFrameLevel(5001)
			local cancelBtn = G.CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
			cancelBtn:SetSize(90, 28)
			cancelBtn:SetPoint("BOTTOMRIGHT", dialog, "BOTTOMRIGHT", -80, 25)
			cancelBtn:SetText("取消")
			cancelBtn:SetFrameLevel(5001)
			local function closeDialog()
				dialog:Hide()
				dialog:SetParent(nil)
				blocker:Hide()
				blocker:SetParent(nil)
			end
			okBtn:SetScript("OnClick", function()
				currentCard.bgTexture = edit:GetText() or ""
				local na = tonumber(aspectEdit:GetText())
				if na and na > 0.1 and na < 20 then
					bgAspect = na
				end
				bgScale = 1
				bgOffsetX, bgOffsetY = 0, 0
				if currentCard then
					currentCard.bgScale = 1
					currentCard.bgOffsetX = 0
					currentCard.bgOffsetY = 0
					currentCard.bgAspect = bgAspect
				end
				RefreshBg()
				closeDialog()
				AutoSave()
				G.PlaySound(822)
			end)
			cancelBtn:SetScript("OnClick", closeDialog)
			dialog:Show()
			edit:SetFocus()
		end
		RefreshSlotPanel = function()
			local m = selectedIndex and currentModels[selectedIndex] or nil
			if not m then
				if slotPanel then
					slotPanel:Hide()
				end
				return
			end
			if slotPanel then
				slotPanel:Show()
			end
			for _, def in ipairs(SLOT_DEFS) do
				local row = slotRows[def.key]
				if row then
					local val = 0
					if m.slots then
						val = m.slots[def.key] or 0
					end
					row.edit:SetText(tostring(val))
				end
			end
			local animRowData = slotRows["__ANIM__"]
			if animRowData then
				animRowData.edit:SetText(tostring(m.animID or 0))
			end
			local sizeRowData = slotRows["__SIZE__"]
			if sizeRowData then
				sizeRowData.edit:SetText(tostring(m.size or CARD_H))
			end
			RefreshZXY()
			RefreshRot()
		end
		RefreshCardList = function()
			ClearCardRows()
			local y = -5
			for i, card in ipairs(cards) do
				local row = G.CreateFrame("Frame", nil, cardChild)
				row:SetSize(CARD_SCROLL_W, 30)
				row:SetPoint("TOPLEFT", cardChild, "TOPLEFT", 0, y)
				local selBtn = G.CreateFrame("Button", nil, row, "BackdropTemplate")
				selBtn:SetSize(CARD_SCROLL_W - 50, 26)
				selBtn:SetPoint("LEFT", row, "LEFT", 0, 0)
				StyleCardButton(selBtn, card.name or ("卡牌" .. i))
				selBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
				selBtn:SetScript("OnClick", function(self, button)
					if button == "RightButton" then
						ShowRenameCardDialog(i)
					else
						ShowCard(i)
						G.PlaySound(822)
					end
				end)
				if selectedCardIndex == i then
					SetButtonSelected(selBtn, true)
				else
					SetButtonSelected(selBtn, false)
				end
				local delBtn = G.CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
				delBtn:SetSize(40, 26)
				delBtn:SetPoint("LEFT", selBtn, "RIGHT", 5, 0)
				delBtn:SetText("删")
				delBtn:SetScript("OnClick", function()
					local blocker = CreateModalBlocker()
					local confirm = G.CreateFrame("Frame", nil, G.UIParent, "BackdropTemplate")
					confirm:SetSize(300, 160)
					confirm:SetPoint("CENTER")
					confirm:SetFrameStrata("FULLSCREEN_DIALOG")
					confirm:SetFrameLevel(5000)
					confirm:SetBackdrop({
						bgFile = "Interface\\Buttons\\WHITE8x8",
						edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
						tile = true,
						tileSize = 32,
						edgeSize = 48,
						insets = { left = 11, right = 12, top = 12, bottom = 11 },
					})
					confirm:SetBackdropColor(0, 0, 0, 1)
					confirm:SetBackdropBorderColor(1, 0.3, 0.3, 1)
					local txt = confirm:CreateFontString(nil, "OVERLAY", "GameFontNormal")
					txt:SetPoint("TOP", confirm, "TOP", 0, -40)
					txt:SetText("确定删除卡牌 " .. i .. " 吗？")
					local yesBtn = G.CreateFrame("Button", nil, confirm, "UIPanelButtonTemplate")
					yesBtn:SetSize(80, 28)
					yesBtn:SetPoint("BOTTOMLEFT", confirm, "BOTTOMLEFT", 40, 30)
					yesBtn:SetText("删除")
					yesBtn:SetFrameLevel(5001)
					local noBtn = G.CreateFrame("Button", nil, confirm, "UIPanelButtonTemplate")
					noBtn:SetSize(80, 28)
					noBtn:SetPoint("BOTTOMRIGHT", confirm, "BOTTOMRIGHT", -40, 30)
					noBtn:SetText("取消")
					noBtn:SetFrameLevel(5001)
					yesBtn:SetScript("OnClick", function()
						HideAllModelFrames(modelFrames)
						modelFrames = {}
						table.remove(cards, i)
						if selectedCardIndex == i then
							selectedCardIndex = nil
							currentModels = {}
							currentCard = nil
							HideRightPanel()
						elseif selectedCardIndex and selectedCardIndex > i then
							selectedCardIndex = selectedCardIndex - 1
						end
						confirm:Hide()
						confirm:SetParent(nil)
						blocker:Hide()
						blocker:SetParent(nil)
						RefreshCardList()
						AutoSave()
						G.PlaySound(822)
					end)
					noBtn:SetScript("OnClick", function()
						confirm:Hide()
						confirm:SetParent(nil)
						blocker:Hide()
						blocker:SetParent(nil)
					end)
					confirm:Show()
				end)
				table.insert(cardRows, row)
				y = y - 34
			end
			if #cards > 0 then
				cardChild:SetSize(CARD_SCROLL_W, math.max(CARD_SCROLL_H, #cards * 34 + 10))
			else
				cardChild:SetSize(CARD_SCROLL_W, CARD_SCROLL_H)
			end
		end
		RefreshModelList = function()
			ClearModelRows()
			if not selectedCardIndex then
				return
			end
			local y = -5
			for i, m in ipairs(currentModels) do
				local row = G.CreateFrame("Frame", nil, listChild)
				row:SetSize(listScroll:GetWidth(), 30)
				row:SetPoint("TOPLEFT", listChild, "TOPLEFT", 0, y)
				local selectBtn = G.CreateFrame("Button", nil, row, "BackdropTemplate")
				selectBtn:SetSize(listScroll:GetWidth() - 100, 26)
				selectBtn:SetPoint("LEFT", row, "LEFT", 0, 0)
				StyleCardButton(selectBtn, GetDisplayName(m, i))
				selectBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
				selectBtn:SetScript("OnClick", function(self, button)
					if button == "RightButton" then
						ShowRenameModelDialog(i)
					else
						selectedIndex = i
						bgSelected = false
						SetButtonSelected(bgBtn, false)
						RefreshModelList()
						RefreshSlotPanel()
						G.PlaySound(822)
					end
				end)
				if selectedIndex == i then
					SetButtonSelected(selectBtn, true)
				else
					SetButtonSelected(selectBtn, false)
				end
				local toggleBtn = G.CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
				toggleBtn:SetSize(30, 26)
				toggleBtn:SetPoint("LEFT", selectBtn, "RIGHT", 5, 0)
				toggleBtn:SetText(m.hidden and "隐" or "显")
				toggleBtn:SetScript("OnClick", function()
					m.hidden = not m.hidden
					cards[selectedCardIndex].models = currentModels
					if m.hidden then
						if modelFrames[i] then
							ForgetModelFrame(modelFrames[i])
							modelFrames[i] = nil
						end
					else
						if not modelFrames[i] then
							loadingLeft = loadingLeft + 1
							if loadingFs then
								loadingFs:SetText("模型加载中…")
								loadingFs:Show()
							end
							modelFrames[i] = CreateModelFrame(m, loadingGeneration)
						end
					end
					AutoSave()
					RefreshModelList()
					RefreshSlotPanel()
					G.PlaySound(822)
				end)
				local delBtn = G.CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
				delBtn:SetSize(30, 26)
				delBtn:SetPoint("LEFT", toggleBtn, "RIGHT", 5, 0)
				delBtn:SetText("删")
				delBtn:SetScript("OnClick", function()
					local blocker = CreateModalBlocker()
					local confirm = G.CreateFrame("Frame", nil, G.UIParent, "BackdropTemplate")
					confirm:SetSize(300, 160)
					confirm:SetPoint("CENTER")
					confirm:SetFrameStrata("FULLSCREEN_DIALOG")
					confirm:SetFrameLevel(5000)
					confirm:SetBackdrop({
						bgFile = "Interface\\Buttons\\WHITE8x8",
						edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
						tile = true,
						tileSize = 32,
						edgeSize = 48,
						insets = { left = 11, right = 12, top = 12, bottom = 11 },
					})
					confirm:SetBackdropColor(0, 0, 0, 1)
					confirm:SetBackdropBorderColor(1, 0.3, 0.3, 1)
					local txt = confirm:CreateFontString(nil, "OVERLAY", "GameFontNormal")
					txt:SetPoint("TOP", confirm, "TOP", 0, -40)
					txt:SetText("确定删除模型 " .. i .. " 吗？")
					local yesBtn = G.CreateFrame("Button", nil, confirm, "UIPanelButtonTemplate")
					yesBtn:SetSize(80, 28)
					yesBtn:SetPoint("BOTTOMLEFT", confirm, "BOTTOMLEFT", 40, 30)
					yesBtn:SetText("删除")
					yesBtn:SetFrameLevel(5001)
					local noBtn = G.CreateFrame("Button", nil, confirm, "UIPanelButtonTemplate")
					noBtn:SetSize(80, 28)
					noBtn:SetPoint("BOTTOMRIGHT", confirm, "BOTTOMRIGHT", -40, 30)
					noBtn:SetText("取消")
					noBtn:SetFrameLevel(5001)
					yesBtn:SetScript("OnClick", function()
						HideAllModelFrames(modelFrames)
						modelFrames = {}
						table.remove(currentModels, i)
						cards[selectedCardIndex].models = currentModels
						if selectedIndex == i then
							selectedIndex = nil
						elseif selectedIndex and selectedIndex > i then
							selectedIndex = selectedIndex - 1
						end
						confirm:Hide()
						confirm:SetParent(nil)
						blocker:Hide()
						blocker:SetParent(nil)
						loadingGeneration = loadingGeneration + 1
						loadingLeft = 0
						local gen = loadingGeneration
						for j, mm in ipairs(currentModels) do
							if not mm.hidden then
								loadingLeft = loadingLeft + 1
								modelFrames[j] = CreateModelFrame(mm, gen)
							end
						end
						if loadingFs then
							if loadingLeft > 0 then
								loadingFs:SetText("模型加载中…")
								loadingFs:Show()
							else
								loadingFs:Hide()
							end
						end
						RefreshModelList()
						RefreshSlotPanel()
						AutoSave()
						G.PlaySound(822)
					end)
					noBtn:SetScript("OnClick", function()
						confirm:Hide()
						confirm:SetParent(nil)
						blocker:Hide()
						blocker:SetParent(nil)
					end)
					confirm:Show()
				end)
				table.insert(modelRows, row)
				y = y - 34
			end
			if #currentModels > 0 then
				listChild:SetSize(listScroll:GetWidth(), math.max(listScrollHeight, #currentModels * 34 + 10))
			else
				listChild:SetSize(listScroll:GetWidth(), listScrollHeight)
			end
		end
		newBtn:SetScript("OnClick", function()
			local n = #cards + 1
			local card = { name = "卡牌" .. n, models = {} }
			table.insert(cards, card)
			ShowCard(#cards)
			AutoSave()
			G.PlaySound(822)
		end)
		importBtn:SetScript("OnClick", function()
			local blocker = CreateModalBlocker()
			local dlg = G.CreateFrame("Frame", nil, G.UIParent, "BackdropTemplate")
			dlg:SetSize(600, 400)
			dlg:SetPoint("CENTER")
			dlg:SetFrameStrata("FULLSCREEN_DIALOG")
			dlg:SetFrameLevel(5000)
			dlg:SetBackdrop({
				bgFile = "Interface\\Buttons\\WHITE8x8",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true,
				tileSize = 32,
				edgeSize = 48,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
			dlg:SetBackdropColor(0, 0, 0, 1)
			dlg:SetBackdropBorderColor(0.8, 0.6, 0.2, 1)
			local dlgTitle = dlg:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
			dlgTitle:SetPoint("TOP", dlg, "TOP", 0, -20)
			dlgTitle:SetText("粘贴定稿代码以导入卡牌")
			dlgTitle:SetTextColor(0.8, 0.6, 0.2, 1)
			local scroll = G.CreateFrame("ScrollFrame", nil, dlg, "UIPanelScrollFrameTemplate")
			scroll:SetSize(540, 280)
			scroll:SetPoint("TOPLEFT", dlg, "TOPLEFT", 25, -55)
			local edit = G.CreateFrame("EditBox", nil, scroll)
			edit:SetMultiLine(true)
			edit:SetFontObject("ChatFontNormal")
			edit:SetWidth(520)
			edit:SetHeight(280)
			edit:SetAutoFocus(true)
			edit:SetScript("OnEscapePressed", function(self)
				self:ClearFocus()
			end)
			scroll:SetScrollChild(edit)
			local importOk = G.CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
			importOk:SetSize(100, 30)
			importOk:SetPoint("BOTTOM", dlg, "BOTTOM", -60, 20)
			importOk:SetText("导入")
			importOk:SetFrameLevel(5001)
			local importCancel = G.CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
			importCancel:SetSize(100, 30)
			importCancel:SetPoint("BOTTOM", dlg, "BOTTOM", 60, 20)
			importCancel:SetText("取消")
			importCancel:SetFrameLevel(5001)
			local function closeDlg()
				dlg:Hide()
				dlg:SetParent(nil)
				blocker:Hide()
				blocker:SetParent(nil)
			end
			importCancel:SetScript("OnClick", closeDlg)
			importOk:SetScript("OnClick", function()
				local txt = edit:GetText() or ""
				local rhs = txt:match("local DATA%s*=%s*([^\n]+)")
				local dataStr = nil
				if rhs then
					local fn = G.loadstring("return " .. rhs)
					if fn then
						local ok, res = G.pcall(fn)
						if ok then
							dataStr = res
						end
					end
				end
				if not dataStr then
					local blocker2 = CreateModalBlocker()
					local msg = G.CreateFrame("Frame", nil, G.UIParent, "BackdropTemplate")
					msg:SetSize(300, 120)
					msg:SetPoint("CENTER")
					msg:SetFrameStrata("FULLSCREEN_DIALOG")
					msg:SetFrameLevel(6000)
					msg:SetBackdrop({
						bgFile = "Interface\\Buttons\\WHITE8x8",
						edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
						tile = true,
						tileSize = 32,
						edgeSize = 48,
						insets = { left = 11, right = 12, top = 12, bottom = 11 },
					})
					msg:SetBackdropColor(0, 0, 0, 1)
					msg:SetBackdropBorderColor(1, 0.3, 0.3, 1)
					local t = msg:CreateFontString(nil, "OVERLAY", "GameFontNormal")
					t:SetPoint("CENTER", msg, "CENTER", 0, 10)
					t:SetText("无法识别代码中的 DATA")
					local closeM = G.CreateFrame("Button", nil, msg, "UIPanelButtonTemplate")
					closeM:SetSize(80, 26)
					closeM:SetPoint("BOTTOM", msg, "BOTTOM", 0, 15)
					closeM:SetText("好的")
					closeM:SetFrameLevel(6001)
					closeM:SetScript("OnClick", function()
						msg:Hide()
						msg:SetParent(nil)
						blocker2:Hide()
						blocker2:SetParent(nil)
					end)
					msg:Show()
					return
				end
				local extraStr = nil
				local extraRhs = txt:match("local EXTRA%s*=%s*([^\n]+)")
				if extraRhs then
					local fn2 = G.loadstring("return " .. extraRhs)
					if fn2 then
						local ok2, res2 = G.pcall(fn2)
						if ok2 then
							extraStr = res2
						end
					end
				end
				local models = DeserializeModels(dataStr) or {}
				local extra = DeserializeCardExtra(extraStr or "")
				local n = #cards + 1
				local card = { name = "导入卡牌" .. n, models = models }
				for k, v in pairs(extra) do
					card[k] = v
				end
				table.insert(cards, card)
				ShowCard(#cards)
				AutoSave()
				closeDlg()
				G.PlaySound(822)
			end)
			dlg:Show()
			edit:SetFocus()
		end)
		for _, def in ipairs(SLOT_DEFS) do
			local row = slotRows[def.key]
			row.applyBtn:SetScript("OnClick", function()
				local m = selectedIndex and currentModels[selectedIndex] or nil
				local frame = selectedIndex and modelFrames[selectedIndex] or nil
				if not m or not frame then
					return
				end
				local id = tonumber(row.edit:GetText()) or 0
				if id < 0 then
					id = 0
				end
				if not m.slots then
					m.slots = {}
				end
				m.slots[def.key] = id
				G.pcall(ApplyModelEquipment, frame, m)
				G.pcall(ApplyModelPose, frame, m)
				AutoSave()
				G.PlaySound(822)
			end)
		end
		do
			local animRowData = slotRows["__ANIM__"]
			animRowData.applyBtn:SetScript("OnClick", function()
				local m = selectedIndex and currentModels[selectedIndex] or nil
				local frame = selectedIndex and modelFrames[selectedIndex] or nil
				if not m or not frame then
					return
				end
				local aid = tonumber(animRowData.edit:GetText()) or 0
				if aid < 0 then
					aid = 0
				end
				m.animID = aid
				ApplyModelPose(frame, m)
				AutoSave()
				G.PlaySound(822)
			end)
		end
		do
			local sizeRowData = slotRows["__SIZE__"]
			sizeRowData.applyBtn:SetScript("OnClick", function()
				local m = selectedIndex and currentModels[selectedIndex] or nil
				local frame = selectedIndex and modelFrames[selectedIndex] or nil
				if not m or not frame then
					return
				end
				local sv = tonumber(sizeRowData.edit:GetText()) or CARD_H
				if sv < 50 then
					sv = 50
				end
				m.size = sv
				frame:SetSize(sv, sv)
				frame:SetPoint("CENTER", modelLayer, "CENTER", 0, 0)
				ApplyModelPose(frame, m)
				AutoSave()
				G.PlaySound(822)
			end)
		end
		local function ApplyZXY()
			if inputLock then
				return
			end
			local m = selectedIndex and currentModels[selectedIndex] or nil
			local frame = selectedIndex and modelFrames[selectedIndex] or nil
			if not m or not frame then
				return
			end
			local z = tonumber(zxyZ:GetText()) or 0
			local x = tonumber(zxyX:GetText()) or 0
			local y = tonumber(zxyY:GetText()) or 0
			m.posZ, m.posX, m.posY = z, x, y
			frame:SetPosition(z, x, y)
			if zSaveTimer then
				zSaveTimer:Cancel()
			end
			zSaveTimer = G.C_Timer.After(0.3, function()
				AutoSave()
				zSaveTimer = nil
			end)
		end
		zxyZ:SetScript("OnTextChanged", ApplyZXY)
		zxyX:SetScript("OnTextChanged", ApplyZXY)
		zxyY:SetScript("OnTextChanged", ApplyZXY)
		local function ApplyRot()
			if inputLock then
				return
			end
			local m = selectedIndex and currentModels[selectedIndex] or nil
			local frame = selectedIndex and modelFrames[selectedIndex] or nil
			if not m or not frame then
				return
			end
			local rx = tonumber(rotX:GetText()) or 0
			local ry = tonumber(rotY:GetText()) or 0
			local rz = tonumber(rotZ:GetText()) or 0
			m.facing, m.rotY, m.rotZ = rx, ry, rz
			ApplyRotation(frame, rx, ry, rz)
			if zSaveTimer then
				zSaveTimer:Cancel()
			end
			zSaveTimer = G.C_Timer.After(0.3, function()
				AutoSave()
				zSaveTimer = nil
			end)
		end
		rotX:SetScript("OnTextChanged", ApplyRot)
		rotY:SetScript("OnTextChanged", ApplyRot)
		rotZ:SetScript("OnTextChanged", ApplyRot)
		addBtn:SetScript("OnClick", function()
			if not selectedCardIndex then
				return
			end
			local cid = tonumber(idEdit:GetText())
			if not cid or cid <= 0 then
				return
			end
			local m = {
				creatureID = cid,
				animID = 0,
				scale = 1,
				facing = 0,
				posZ = 0,
				posX = 0,
				posY = 0,
				size = CARD_H,
				isPlayer = false,
				playerName = "",
				slots = {},
				customName = "",
				hidden = false,
				rotX = 0,
				rotY = 0,
				rotZ = 0,
			}
			table.insert(currentModels, m)
			cards[selectedCardIndex].models = currentModels
			local idx = #currentModels
			if not m.hidden then
				loadingLeft = loadingLeft + 1
				if loadingFs then
					loadingFs:SetText("模型加载中…")
					loadingFs:Show()
				end
				modelFrames[idx] = CreateModelFrame(m, loadingGeneration)
			end
			RefreshModelList()
			RefreshSlotPanel()
			AutoSave()
			G.PlaySound(822)
		end)
		getBtn:SetScript("OnClick", function()
			if not selectedCardIndex then
				return
			end
			local card = cards[selectedCardIndex]
			if not card or not card.name or card.name == "" then
				return
			end
			local wfName = card.name
			G.pcall(function()
				effect("run_workflow", args, "o", wfName, 0)
			end)
			G.pcall(function()
				effect("run_workflow", args, "o", "click", 0)
			end)
			G.PlaySound(822)
		end)
		bgBtn:SetScript("OnClick", function(self, button)
			if button == "RightButton" then
				ShowBgDialog()
			else
				bgSelected = true
				selectedIndex = nil
				SetButtonSelected(bgBtn, true)
				RefreshModelList()
				RefreshSlotPanel()
				G.PlaySound(822)
			end
		end)
		titleEdit:SetScript("OnTextChanged", function(self)
			if not currentCard then
				return
			end
			currentCard.titleText = self:GetText() or ""
			titleFs:SetText(currentCard.titleText)
			AutoSave()
		end)
		descEdit:SetScript("OnTextChanged", function(self)
			if not currentCard then
				return
			end
			currentCard.descText = self:GetText() or ""
			descFs:SetText(currentCard.descText)
			AutoSave()
		end)
		local function ApplyTextColor()
			if not currentCard then
				return
			end
			local r = (tonumber(textR:GetText()) or 255) / 255
			local g = (tonumber(textG:GetText()) or 255) / 255
			local b = (tonumber(textB:GetText()) or 255) / 255
			currentCard.textR, currentCard.textG, currentCard.textB = r, g, b
			titleFs:SetTextColor(r, g, b, 1)
			descFs:SetTextColor(r, g, b, 1)
			AutoSave()
		end
		textR:SetScript("OnTextChanged", ApplyTextColor)
		textG:SetScript("OnTextChanged", ApplyTextColor)
		textB:SetScript("OnTextChanged", ApplyTextColor)
		local function ApplyTextBgColor()
			if not currentCard then
				return
			end
			local r = (tonumber(textBgR:GetText()) or 30) / 255
			local g = (tonumber(textBgG:GetText()) or 30) / 255
			local b = (tonumber(textBgB:GetText()) or 30) / 255
			currentCard.textBgR, currentCard.textBgG, currentCard.textBgB = r, g, b
			textBgTex:SetColorTexture(r, g, b, 1)
			AutoSave()
		end
		textBgR:SetScript("OnTextChanged", ApplyTextBgColor)
		textBgG:SetScript("OnTextChanged", ApplyTextBgColor)
		textBgB:SetScript("OnTextChanged", ApplyTextBgColor)
		local function ApplyBorderColor()
			if not currentCard then
				return
			end
			local r = (tonumber(borderR:GetText()) or 192) / 255
			local g = (tonumber(borderG:GetText()) or 192) / 255
			local b = (tonumber(borderB:GetText()) or 192) / 255
			currentCard.frameBorderR, currentCard.frameBorderG, currentCard.frameBorderB = r, g, b
			cardArea:SetBackdropBorderColor(r, g, b, 1)
			if cardBorderFrame then
				cardBorderFrame:SetBackdropBorderColor(r, g, b, 1)
			end
			AutoSave()
		end
		borderR:SetScript("OnTextChanged", ApplyBorderColor)
		borderG:SetScript("OnTextChanged", ApplyBorderColor)
		borderB:SetScript("OnTextChanged", ApplyBorderColor)
		local function ApplyFilter()
			if not currentCard then
				return
			end
			local r = (tonumber(filterR:GetText()) or 255) / 255
			local g = (tonumber(filterG:GetText()) or 255) / 255
			local b = (tonumber(filterB:GetText()) or 255) / 255
			local a = (tonumber(filterA:GetText()) or 0) / 100
			currentCard.filterR, currentCard.filterG, currentCard.filterB, currentCard.filterA = r, g, b, a
			filterTex:SetColorTexture(r, g, b, a)
			AutoSave()
		end
		filterR:SetScript("OnTextChanged", ApplyFilter)
		filterG:SetScript("OnTextChanged", ApplyFilter)
		filterB:SetScript("OnTextChanged", ApplyFilter)
		filterA:SetScript("OnTextChanged", ApplyFilter)
		cardArea:SetScript("OnMouseDown", function(self, button)
			if bgSelected then
				if button == "LeftButton" then
					isBgDragging = true
					lastX, lastY = G.GetCursorPosition()
				end
				return
			end
			if not selectedIndex or not modelFrames[selectedIndex] then
				return
			end
			if button == "LeftButton" then
				isRotating = true
				lastX = G.GetCursorPosition()
			elseif button == "RightButton" then
				isPanning = true
				lastX, lastY = G.GetCursorPosition()
			end
		end)
		cardArea:SetScript("OnMouseUp", function(self, button)
			if bgSelected then
				if button == "LeftButton" then
					isBgDragging = false
					lastX, lastY = nil, nil
					if currentCard then
						currentCard.bgOffsetX = bgOffsetX
						currentCard.bgOffsetY = bgOffsetY
						AutoSave()
					end
				end
				return
			end
			if button == "LeftButton" then
				isRotating = false
				lastX = nil
				SyncZXYInputs()
				SyncRotInputs()
				AutoSave()
			elseif button == "RightButton" then
				isPanning = false
				lastX, lastY = nil, nil
				SyncZXYInputs()
				AutoSave()
			end
		end)
		cardArea:SetScript("OnUpdate", function(self)
			if bgSelected then
				if isBgDragging then
					local currentX, currentY = G.GetCursorPosition()
					if lastX and lastY then
						local dx = (currentX - lastX)
						local dy = (currentY - lastY)
						bgOffsetX = bgOffsetX + dx
						bgOffsetY = bgOffsetY + dy
						bgTex:SetPoint("CENTER", bgFrame, "CENTER", bgOffsetX, bgOffsetY)
					end
					lastX, lastY = currentX, currentY
				end
				return
			end
			local m = selectedIndex and currentModels[selectedIndex] or nil
			local frame = selectedIndex and modelFrames[selectedIndex] or nil
			if not m or not frame then
				return
			end
			if isRotating then
				local currentX = G.GetCursorPosition()
				if lastX then
					local delta = (currentX - lastX) * ROT_RADIANS_PER_PIXEL
					if delta ~= 0 then
						m.facing = (m.facing or 0) + delta
						if frame.SetFacing then
							frame:SetFacing(m.facing)
						elseif frame.SetRotation then
							frame:SetRotation(m.facing)
						end
						frame:SetPosition(m.posZ or 0, m.posX or 0, m.posY or 0)
						SetEditText(rotX, tostring(m.facing))
					end
				end
				lastX = currentX
			elseif isPanning then
				local currentX, currentY = G.GetCursorPosition()
				if lastX and lastY then
					-- GetCursorPosition 是屏幕/UIParent 坐标；先换成逻辑像素，
					-- 再乘模型单位/像素。不要从模型反读位置。
					local scale = cardArea:GetEffectiveScale()
					if not scale or scale <= 0 then
						scale = 1
					end
					local dx = (currentX - lastX) / scale * PAN_UNITS_PER_PIXEL
					local dy = (currentY - lastY) / scale * PAN_UNITS_PER_PIXEL
					m.posX = (m.posX or 0) + dx
					m.posY = (m.posY or 0) + dy
					frame:SetPosition(m.posZ or 0, m.posX, m.posY)
					SetEditText(zxyZ, tostring(m.posZ or 0))
					SetEditText(zxyX, tostring(m.posX))
					SetEditText(zxyY, tostring(m.posY))
				end
				lastX, lastY = currentX, currentY
			end
		end)
		cardArea:SetScript("OnMouseWheel", function(self, delta)
			if bgSelected then
				bgScale = bgScale + delta * 0.05
				if bgScale < 0.1 then
					bgScale = 0.1
				end
				if bgScale > 5 then
					bgScale = 5
				end
				bgTex:SetSize(CARD_H * (bgAspect or 1.5) * bgScale, CARD_H * bgScale)
				if currentCard then
					currentCard.bgScale = bgScale
					AutoSave()
				end
				return
			end
			local m = selectedIndex and currentModels[selectedIndex] or nil
			local frame = selectedIndex and modelFrames[selectedIndex] or nil
			if not m or not frame then
				return
			end
			m.posZ = (m.posZ or 0) + delta * 0.1
			frame:SetPosition(m.posZ, m.posX or 0, m.posY or 0)
			SetEditText(zxyZ, tostring(m.posZ))
			SetEditText(zxyX, tostring(m.posX or 0))
			SetEditText(zxyY, tostring(m.posY or 0))
			if zSaveTimer then
				zSaveTimer:Cancel()
			end
			zSaveTimer = G.C_Timer.After(0.3, function()
				AutoSave()
				zSaveTimer = nil
			end)
		end)
		finalBtn:SetScript("OnClick", function()
			if not selectedCardIndex then
				return
			end
			if #currentModels == 0 then
				return
			end
			-- 位置/朝向以 m 里的值为准，不要从模型反读。
			AutoSave()
			local code = GenerateStandaloneCode(currentModels, currentCard or {})
			local blocker = CreateModalBlocker()
			local out = G.CreateFrame("Frame", nil, G.UIParent, "BackdropTemplate")
			out:SetSize(700, 560)
			out:SetPoint("CENTER")
			out:SetFrameStrata("FULLSCREEN_DIALOG")
			out:SetFrameLevel(5000)
			out:SetBackdrop({
				bgFile = "Interface\\Buttons\\WHITE8x8",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true,
				tileSize = 32,
				edgeSize = 48,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
			out:SetBackdropColor(0, 0, 0, 1)
			out:SetBackdropBorderColor(0.8, 0.6, 0.2, 1)
			local outTitle = out:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
			outTitle:SetPoint("TOP", out, "TOP", 0, -20)
			outTitle:SetText("只读展示代码（Ctrl+A 全选，Ctrl+C 复制）")
			outTitle:SetTextColor(0.8, 0.6, 0.2, 1)
			local scroll = G.CreateFrame("ScrollFrame", nil, out, "UIPanelScrollFrameTemplate")
			scroll:SetSize(640, 440)
			scroll:SetPoint("TOPLEFT", out, "TOPLEFT", 25, -55)
			local edit = G.CreateFrame("EditBox", nil, scroll)
			edit:SetMultiLine(true)
			edit:SetFontObject("ChatFontNormal")
			edit:SetWidth(620)
			local lines = 1
			for _ in string.gmatch(code, "\n") do
				lines = lines + 1
			end
			edit:SetHeight(math.max(440, lines * 16))
			edit:SetAutoFocus(false)
			edit:SetScript("OnEscapePressed", function(self)
				self:ClearFocus()
			end)
			scroll:SetScrollChild(edit)
			edit:SetText(code)
			local copyBtn = G.CreateFrame("Button", nil, out, "UIPanelButtonTemplate")
			copyBtn:SetSize(120, 30)
			copyBtn:SetPoint("BOTTOM", out, "BOTTOM", -70, 18)
			copyBtn:SetText("一键复制")
			copyBtn:SetScript("OnClick", function()
				edit:SetFocus()
				edit:HighlightText()
				copyBtn:SetText("已全选，Ctrl+C")
				G.PlaySound(822)
			end)
			local closeOutBtn = G.CreateFrame("Button", nil, out, "UIPanelButtonTemplate")
			closeOutBtn:SetSize(100, 30)
			closeOutBtn:SetPoint("BOTTOM", out, "BOTTOM", 70, 18)
			closeOutBtn:SetText("关闭")
			closeOutBtn:SetScript("OnClick", function()
				KillTree(out)
				blocker:Hide()
				blocker:SetParent(nil)
			end)
			local outClose = G.CreateFrame("Button", nil, out, "UIPanelCloseButton")
			outClose:SetSize(24, 24)
			outClose:SetPoint("TOPRIGHT", -15, -15)
			outClose:SetScript("OnClick", function()
				KillTree(out)
				blocker:Hide()
				blocker:SetParent(nil)
			end)
			out:Show()
			G.PlaySound(822)
		end)
		local closeBtn = G.CreateFrame("Button", nil, panel, "UIPanelCloseButton")
		closeBtn:SetSize(24, 24)
		closeBtn:SetPoint("TOPRIGHT", -15, -15)
		closeBtn:SetScript("OnClick", function()
			-- 位置/朝向以 m 里的值为准，不要从模型反读。
			AutoSave()
			DestroyAllModelFrames(modelFrames)
			modelFrames = {}
			ClearCardRows()
			ClearModelRows()
			cardRows = {}
			modelRows = {}
			if cardBorderFrame then
				cardBorderFrame:Hide()
				cardBorderFrame:SetParent(nil)
				cardBorderFrame = nil
			end
			KillTree(panel)
			G.CardEditorPanel = nil
			G.PlaySound(822)
		end)
		RefreshCardList()
		HideRightPanel()
		panel:Show()
		panel.__closeModels = function()
			DestroyAllModelFrames(modelFrames)
		end
		G.CardEditorPanel = panel
		if selectedCardIndex and cards[selectedCardIndex] then
			ShowCard(selectedCardIndex)
		end
	end)
end
CreateCardEditor()


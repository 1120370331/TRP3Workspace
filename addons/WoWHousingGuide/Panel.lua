local _, Guide = ...
local frame, current, index
local progress

-- Plan coordinates only. The game does not supply world-space targets for a design.
local function makeLocator(parent)
    local map = CreateFrame("Frame",nil,parent)
    map:SetPoint("TOPLEFT",parent,"TOPRIGHT",6,0)
    map:SetSize(198,232)
    local function dot(layer,size,r,g,b,a)
        local t=map:CreateTexture(nil,layer)
        t:SetSize(size,size)
        t:SetColorTexture(r,g,b,a)
        return t
    end
    local function position(t,x,y)
        t:ClearAllPoints()
        t:SetPoint("CENTER",map,"TOPLEFT",99+x,-115+y)
    end
    local bg=dot("BACKGROUND",1,.04,.09,.13,.89)
    bg:SetAllPoints(map)
    local x=dot("BORDER",1,.55,.77,.85,.4)
    local y=dot("BORDER",1,.55,.77,.85,.4)
    x:SetWidth(180); y:SetHeight(180)
    position(x,0,0); position(y,0,0)
    local label=map:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    label:SetPoint("TOP",map,"TOP",0,-6)
    label:SetText("房间俯视参考    ↑ +Y    → +X")
    local legend=map:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    legend:SetPoint("BOTTOM",map,"BOTTOM",0,8)
    legend:SetText("金色为本件，短线为局部 X 轴")
    local pin=dot("OVERLAY",10,1,.73,.18,1)
    local tip=dot("OVERLAY",4,1,.89,.58,1)
    local dots, lastPlan, lastRoom, scale = {}
    local function update(data,at)
        if not data then map:Hide();return end
        local step=data.steps[at]
        if lastPlan~=data or lastRoom~=step.room then
            local half=1
            for _,s in ipairs(data.steps) do
                if s.room==step.room then half=math.max(half,math.abs(s.x),math.abs(s.y)) end
            end
            scale=78/half
            local cells,n={},0
            for _,s in ipairs(data.steps) do
                if s.room==step.room then
                    local key=math.floor(s.x*scale/6)*100+math.floor(s.y*scale/6)
                    if not cells[key] then
                        cells[key]=true
                        n=n+1
                        dots[n]=dots[n] or dot("ARTWORK",4,.78,.92,.94,.80)
                        position(dots[n],s.x*scale,s.y*scale)
                        dots[n]:Show()
                    end
                end
            end
            for i=n+1,#dots do dots[i]:Hide() end
            lastPlan,lastRoom=data,step.room
        end
        local z=math.rad(step.rz)
        position(pin,step.x*scale,step.y*scale)
        position(tip,step.x*scale+10*math.cos(z),step.y*scale+10*math.sin(z))
        map:Show()
    end
    map:Hide()
    return map,update
end

local function build()
    frame = CreateFrame("Frame", "WoWHousingGuidePanel", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(428, 563)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame.TitleText:SetText("家宅手记    /    Blender 复刻指引")
    tinsert(UISpecialFrames, "WoWHousingGuidePanel")

    local function line(x, y, font, width)
        local label = frame:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
        label:SetPoint("TOPLEFT", x, -y)
        label:SetWidth(width or 385)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        return label
    end
    local function button(x, y, w, title, fn)
        local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        b:SetSize(w, 26)
        b:SetPoint("TOPLEFT", x, -y)
        b:SetText(title)
        b:SetScript("OnClick", fn)
        return b
    end
    line(20, 40, "GameFontNormal"):SetText("粘贴 WHP1 摆放指引或 WHN1 收集导航码。")
    local input = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    input:SetPoint("TOPLEFT", 25, -63)
    input:SetSize(275, 26)
    input:SetMaxLetters(2097152)
    input:SetAutoFocus(false)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:SetScript("OnEditFocusGained", input.HighlightText)
    local status = line(20, 101, "GameFontNormalSmall")
    local room = line(20, 130, "GameFontNormal")
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(54, 54)
    icon:SetPoint("TOPLEFT", 20, -154)
    local title = line(84, 159, "GameFontHighlightLarge", 320)
    local count = line(84, 185, "GameFontHighlight", 320)
    local pos = line(20, 224)
    local rot = line(20, 249)
    local dye = line(20, 274)
    local scale = line(20, 299)
    local map, updateMap = makeLocator(frame)
    local wantMap = true
    local prev, nextPiece, scan, take, batch, pause, turn, loadButton, budget
    local runner

    local function controls()
        local busy = runner.active
        local enabled = not busy and not not current
        prev:SetEnabled(enabled and index > 1)
        nextPiece:SetEnabled(enabled and index < #current.steps)
        scan:SetEnabled(enabled)
        take:SetEnabled(enabled and not progress.finished)
        batch:SetEnabled(enabled)
        batch:SetText(current and progress.finished and "回到第一件" or "连续拿取")
        pause:SetEnabled(busy)
        loadButton:SetEnabled(not busy)
        budget:SetEnabled(not busy)
        turn:SetEnabled(not busy)
    end

    local function showStep()
        local s = current.steps[index]
        progress.step = index
        Guide.activeGuide = current
        room:SetText(("%d / %d    房间 %d · %s"):format(index, #current.steps, s.room, s.label))
        local entry, stock = Guide.Lookup(s.id)
        icon:SetTexture(entry and entry.iconTexture or 134400)
        title:SetText((entry and entry.name or s.name) .. "  #" .. s.id)
        local needed = current.counts[s.id]
        count:SetText(("指引需要 %d    当前可用 %s"):format(needed, stock or "未知"))
        pos:SetText(("局部位置    X %.3f    Y %.3f    Z %.3f"):format(s.x, s.y, s.z))
        rot:SetText(("旋转角度    X %.2f°    Y %.2f°    Z %.2f°"):format(s.rx, s.ry, s.rz))
        dye:SetText("染色槽    " .. s.dyes)
        local allowed = ""
        if entry then
            if not entry.isAllowedIndoors then allowed = allowed .. "  室内受限" end
            if not entry.isAllowedOutdoors then allowed = allowed .. "  室外受限" end
        end
        scale:SetText(("缩放 %.2f%%    %s"):format(100 * s.scale, allowed))
        if wantMap then updateMap(current,index) end
        controls()
    end
    local function loadPlan()
        if runner.active then return end
        local raw = input:GetText()
        if raw:match("^%s*WHN1;") then
            Guide.OpenNavigation(raw)
            return
        end
        local plan = Guide.Parse(raw)
        if not plan then
            status:SetText("格式不符。请从 Blender 复制 WHP1 指引，原进度已保留。")
            return
        end
        WoWHousingGuideDB = {text=raw, step=1}
        progress = WoWHousingGuideDB
        current, index = plan, 1
        input:SetText("")
        input:ClearFocus()
        status:SetText("已读取指引。前后翻页保存进度，库存建议在动工前导出。")
        showStep()
    end
    loadButton = button(314, 63, 93, "读取", loadPlan)
    input:SetScript("OnEnterPressed", loadPlan)
    local function navigate(at)
        progress.finished = false
        index = at
        status:SetText("已切换步骤，按需拿取。")
        showStep()
    end
    prev = button(20, 333, 95, "上一件", function() navigate(index-1) end)
    nextPiece = button(122, 333, 95, "下一件", function() navigate(index+1) end)
    scan = button(224, 333, 183, "核对并复制库存", function()
        local selected = current
        status:SetText("正在查询本方案中的家具…")
        Guide.Scan(selected, function(text, missing, unknown)
            if current ~= selected or runner.active or not frame:IsShown() then return end
            if unknown == #selected.order then
                status:SetText("目录尚不可用，请打开游戏家宅目录后重试。")
                return
            end
            status:SetText(("已知缺 %d 件，未知 %d 种。按 Ctrl+C 回 Blender 粘贴库存。"):format(missing, unknown))
            input:SetText(text)
            input:SetFocus()
            input:HighlightText()
        end)
    end)
    budget = button(20, 366, 126, "读取家宅上限", function()
        local code = Guide.Budgets()
        if not code then
            status:SetText("未取得全部上限，请在自己的家宅内重试。")
            return
        end
        input:SetText(code)
        input:SetFocus()
        input:HighlightText()
        status:SetText("按 Ctrl+C 回 Blender 粘贴家宅上限 WHB1。")
    end)
    button(152, 366, 128, "收集导航", function() Guide.OpenNavigation() end)
    button(288, 366, 119, "俯视图开关", function()
        wantMap = not wantMap
        if wantMap then updateMap(current,index) else map:Hide() end
    end)
    line(20, 405, "GameFontDisableSmall"):SetText("可用 = 储藏 + 待领取，含染色变体，不含已经摆放的家具。")
    runner = Guide.NewPlacement(function(at, message, active, finished)
        if current then
            index = at
            progress.finished = finished or false
            showStep()
            status:SetText(message)
        end
    end)
    take = button(20, 429, 115, "拿取本件", function()
        runner:Start(current, index, false, turn:GetChecked())
    end)
    batch = button(142, 429, 139, "连续拿取", function()
        if progress.finished then navigate(1); return end
        runner:Start(current, index, true, turn:GetChecked())
    end)
    pause = button(288, 429, 119, "暂停", function()
        runner:Stop("已暂停。按 Esc 可取消手上的预览。")
    end)
    turn = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    turn:SetPoint("TOPLEFT", 17, -461)
    turn:SetChecked(false)
    line(51, 469, "GameFontHighlightSmall", 350):SetText("按 Z 角相对转向（请关闭 ADT 自动旋转，墙面需核对）")
    line(20, 496, "GameFontDisableSmall"):SetText("自行点击落点。换房、缺货或失败会暂停。高度与缩放手调。")
    button(20, 522, 387, "静潮礼拜堂 · 房型与分区施工", function() Guide.ShowChapel() end)
    function Guide.LoadSection(data, saved)
        if runner.active then runner:Stop() end
        current, progress = data, saved
        index = math.max(1, math.min(#data.steps, math.floor(tonumber(saved.step) or 1)))
        input:SetText("")
        input:ClearFocus()
        showStep()
        status:SetText("已读取礼拜堂分区。先进入目标房间，再点拿取。")
    end
    for _, event in ipairs({"HOUSING_DECOR_PLACE_SUCCESS","HOUSING_DECOR_PLACE_FAILURE",
        "HOUSING_BASIC_MODE_SELECTED_TARGET_CHANGED","HOUSE_EDITOR_MODE_CHANGED",
        "PLAYER_LEAVING_WORLD","PLAYER_REGEN_DISABLED"}) do
        frame:RegisterEvent(event)
    end
    frame:SetScript("OnEvent", function(_, event, ...) runner:Event(event, ...) end)
    frame:SetScript("OnHide", function()
        if runner.active then runner:Stop("已暂停。按 Esc 可取消手上的预览。") end
    end)
    local db = WoWHousingGuideDB
    progress = db
    current = type(db) == "table" and Guide.Parse(db.text)
    if current then
        index = math.max(1, math.min(#current.steps, math.floor(tonumber(db.step) or 1)))
        showStep()
    end
    controls()
    frame:SetScript("OnShow", function() if current then showStep() end end)
end

function Guide.ShowPlacement()
    if WoWHousingGuideChapel then WoWHousingGuideChapel:Hide() end
    if WoWHousingGuideNavigation then WoWHousingGuideNavigation:Hide() end
    if not frame then build() end
    frame:Show()
end

SLASH_WOWHOUSINGGUIDE1 = "/wplan"
SlashCmdList.WOWHOUSINGGUIDE = function(message)
    local command = (message or ""):lower():match("^%s*(%S*)")
    if command == "nav" then Guide.OpenNavigation()
    elseif command == "chapel" then Guide.ShowChapel()
    elseif command == "stop" then Guide.StopNavigation()
    else Guide.ShowPlacement() end
end

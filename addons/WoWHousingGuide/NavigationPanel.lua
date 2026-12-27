local _, Guide = ...
local window, openList, stopNavigation

local function build()
    local f = CreateFrame("Frame","WoWHousingGuideNavigation",UIParent,"BasicFrameTemplateWithInset")
    window = f
    f:SetSize(438,482)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",f.StartMoving)
    f:SetScript("OnDragStop",f.StopMovingOrSizing)
    f.TitleText:SetText("家宅手记    /    收集导航")
    tinsert(UISpecialFrames,"WoWHousingGuideNavigation")

    local function label(x,y,w,h,font)
        local line=f:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
        line:SetPoint("TOPLEFT",x,-y)
        line:SetSize(w,h)
        line:SetJustifyH("LEFT")
        line:SetJustifyV("TOP")
        line:SetWordWrap(true)
        return line
    end
    local function button(x,y,w,title,fn)
        local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
        b:SetPoint("TOPLEFT",x,-y)
        b:SetSize(w,26)
        b:SetText(title)
        b:SetScript("OnClick",fn)
        return b
    end
    label(20,39,400,18,"GameFontNormal"):SetText("粘贴 WHN1 导航码，或直接读取游戏内清单。")
    local input=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    input:SetPoint("TOPLEFT",25,-62)
    input:SetSize(287,26)
    input:SetMaxLetters(131072)
    input:SetAutoFocus(false)
    input:SetScript("OnEscapePressed",input.ClearFocus)
    local heading=label(20,141,397,20,"GameFontNormal")
    local icon=f:CreateTexture(nil,"ARTWORK")
    icon:SetSize(52,52)
    icon:SetPoint("TOPLEFT",20,-165)
    local title=label(84,165,330,23,"GameFontHighlightLarge")
    local count=label(84,191,330,38)
    local source=label(20,232,396,66,"GameFontHighlightSmall")
    local status=label(20,302,396,45,"GameFontNormal")
    local useArrow=CreateFrame("CheckButton",nil,f,"UICheckButtonTemplate")
    useArrow:SetPoint("TOPLEFT",16,-347)
    useArrow:SetChecked(TomTom and TomTom.AddWaypoint~=nil or false)
    label(50,355,290,20,"GameFontHighlightSmall"):SetText("同时显示 TomTom 箭头（需已启用）")
    local items, index, mode, revision = nil, 1, "", 0
    local navigator
    local prev, nextItem, start, advance, map
    local function report(message)
        status:SetText(message)
        map:SetEnabled(navigator.map~=nil)
    end
    navigator=Guide.NewNavigation(report)
    local function refresh()
        if not items then return end
        local item=items[index]
        local entry, stock=Guide.Lookup(item.id)
        heading:SetText(("%s    %d / %d"):format(mode,index,#items))
        icon:SetTexture(entry and entry.iconTexture or 134400)
        title:SetText((entry and entry.name or "家具").."  #"..item.id)
        if item.planned then
            count:SetText(("临时板计划 %d   可用 %s（分开统计）"):format(item.planned,stock or "未知"))
        else
            local need=stock and math.max(0,item.goal-stock)
            local web=item.short and ("   网页缺 "..item.short) or ""
            count:SetText(("需 %d   可用 %s   还缺 %s%s"):format(item.goal,stock or "未知",need or "未知",web))
        end
        local hint=entry and entry.sourceText
        source:SetText(hint and hint~="" and hint or "目录没有来源说明。可尝试收藏追踪，或查看网页中的商人。")
        prev:SetEnabled(index>1)
        nextItem:SetEnabled(index<#items)
        advance:SetEnabled(#items>1)
        advance:SetText(item.planned and "下一项并导航" or "下一缺件并导航")
        start:Enable()
    end

    local function stop()
        revision=revision+1
        navigator:Stop()
    end
    openList=function(list,sourceName)
        if not list or #list==0 then
            report("未找到有效的"..sourceName.."，原清单已保留。")
            return
        end
        stop()
        items,index,mode=list,1,sourceName
        input:SetText("")
        input:ClearFocus()
        refresh()
        report("已读取。点「导航本件」后才会开始追踪。")
    end
    local function read()openList(Guide.ParseNavigation(input:GetText()),"网页清单")end
    input:SetScript("OnEnterPressed",read)
    button(320,62,96,"读取",read)
    button(20,99,126,"读 ADT 临时板",function()openList(Guide.NavigationFromADT(),"ADT 临时板")end)
    button(154,99,126,"读当前蓝图",function()openList(Guide.NavigationFromPlan(),"摆放指引")end)
    button(288,99,128,"返回摆放",function()f:Hide();Guide.ShowPlacement()end)

    local function selectItem(at,track)
        stop()
        index=at
        refresh()
        if track then
            local row=items[index]
            local entry=Guide.Lookup(row.id)
            navigator:Start(row.id,entry and entry.name or "家具",useArrow:GetChecked())
        else
            report("点击「导航本件」开始追踪。")
        end
    end

    -- Read live inventory in small batches. An ADT clipboard is a plan, not stock.
    local function nextMissing()
        revision=revision+1
        local ticket,offset=revision,1
        local function check()
            if ticket~=revision or not f:IsShown() then return end
            for i=1,16 do
                if offset>=#items then
                    refresh()
                    report("没有其他待补家具。当前导航未改变。")
                    return
                end
                local at=(index+offset-1)%#items+1
                local row=items[at]
                local _,stock=Guide.Lookup(row.id)
                if row.planned or not stock or stock<row.goal then
                    selectItem(at,true)
                    return
                end
                offset=offset+1
            end
            C_Timer.After(.05,check)
        end
        check()
    end
    map=button(319,349,97,"打开地图",function()
        if navigator.map and OpenWorldMap then OpenWorldMap(navigator.map) end
    end)
    prev=button(20,385,90,"上一种",function()selectItem(index-1,false)end)
    nextItem=button(117,385,90,"下一种",function()selectItem(index+1,false)end)
    start=button(214,385,98,"导航本件",function()selectItem(index,true)end)
    stopNavigation=function()stop();report("已停止本插件的导航。")end
    button(319,385,97,"停止导航",stopNavigation)
    advance=button(20,419,396,"下一缺件并导航",nextMissing)
    label(20,453,400,18,"GameFontDisableSmall"):SetText("关闭面板保留路线。输入 /wplan stop 可停止。")
    for _,b in ipairs({prev,nextItem,start,advance,map}) do b:Disable() end
    f:SetScript("OnHide",function()revision=revision+1 end)
    f:SetScript("OnShow",refresh)
    for _,event in ipairs({"CONTENT_TRACKING_UPDATE","ZONE_CHANGED_NEW_AREA","PLAYER_ENTERING_WORLD",
        "HOUSING_STORAGE_UPDATED","HOUSING_STORAGE_ENTRY_UPDATED","HOUSE_DECOR_ADDED_TO_CHEST"}) do
        f:RegisterEvent(event)
    end
    f:SetScript("OnEvent",function(_,event,...)
        if event:find("STORAGE") or event=="HOUSE_DECOR_ADDED_TO_CHEST" then
            if f:IsShown() then refresh() end
        else
            navigator:Event(event,...)
        end
    end)
end

function Guide.OpenNavigation(code)
    if WoWHousingGuideChapel then WoWHousingGuideChapel:Hide() end
    if WoWHousingGuidePanel then WoWHousingGuidePanel:Hide() end
    if not window then build() end
    window:Show()
    if code then openList(Guide.ParseNavigation(code),"网页清单") end
end

function Guide.StopNavigation()
    if stopNavigation then stopNavigation() end
end

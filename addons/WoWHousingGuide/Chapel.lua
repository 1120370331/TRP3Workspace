-- Native room selection and single-component customization. No commits on login or on opening the guide.
local _, Guide = ...
local design = Guide.Chapel
local panel, refresh, db
local directions = {
    "从南门面向讲台，+X 向右、+Y 向前。房间中心是原点。",
    "沿用现有住宅入口。", "从主殿进入，+X 指向主殿，+Y 指向楼梯。",
    "从主殿进入，-X 指向主殿，+Y 指向楼梯。",
    "楼梯下层门在局部 -X。", "楼梯下层门在局部 -X。",
    "入口在北墙，+Y 朝门。", "入口在北墙，+Y 朝门。"
}
local function query(fn, ...)
    if type(fn)=="function" then
        local ok,value=pcall(fn,...)
        if ok then return value end
    end
end

function Guide.ChapelSelectRoom(room)
    if room.id==46 then return "保留现有入口，无需放置。" end
    local l,h=C_HousingLayout,C_HouseEditor
    if not l or not h or not query(h.IsHouseEditorModeActive,Enum.HouseEditorMode.Layout) then
        return "请先进入家宅编辑器的楼层平面图模式。"
    end
    local base,shown=query(l.GetBaseRoomFloor),query(l.GetViewedFloor)
    if base and shown and shown~=base+room.floor-1 then
        return "请先切到第 "..room.floor.." 层，再选取房型。"
    end
    local used,limit=query(l.GetSpentPlacementBudget),query(l.GetRoomPlacementBudget)
    if used and limit and used+room.cost>limit then return "房间预算不足，请先调整布局。" end
    local existing=query(l.GetSelectedFloorplan)
    if existing and existing~=room.id then return "请先取消手上的其他房型，再试一次。" end
    if not existing then
        local ok=pcall(l.SelectFloorplan,room.id)
        if not ok then return "游戏未允许选取，请在房型列表手动选择。" end
    end
    if query(l.GetSelectedFloorplan)~=room.id then return "请核对房型是否解锁，按提示手动选择。" end
    return "已选中"..room.kind.."。请在指定连接点点击放置。"
end

local surfaceNames={floor="石板",wall="粗犷岩石",roof="贝拉梅斯木板"}
local function suitable(component)
    local c=C_HousingCustomizeMode
    if not c or not C_HouseEditor or not query(C_HouseEditor.IsHouseEditorModeActive,Enum.HouseEditorMode.Customize) then
        return nil,"请进入自定义模式并选中房间部件。"
    end
    local selected=query(c.GetSelectedRoomComponentInfo)
    if not selected or selected.type~=component or not selected.canBeCustomized then
        return nil,"选中的部件类型不符或不可自定义。"
    end
    local here=query(C_HousingLayout and C_HousingLayout.GetRoomPlayerIsIn)
    if here and here~=selected.roomGUID then return nil,"请站到选中部件所在的房间内。" end
    return selected
end

-- Only a click on the specific surface button can change the selected component.
function Guide.ChapelApply(action)
    local types=Enum and Enum.HousingRoomComponentType
    if not types then return "此客户端缺少原生房间自定义接口。" end
    local expected=({floor=types.Floor,wall=types.Wall,roof=types.Ceiling,vault=types.Ceiling})[action]
    if not expected then return "不支持的部件。" end
    local selected,err=suitable(expected)
    if not selected then return err end
    local c=C_HousingCustomizeMode
    if action=="vault" then
        local id=Enum.HousingRoomComponentCeilingType.Vaulted
        if selected.ceilingType==id then return "当前已是拱顶。" end
        if not query(c.RoomComponentSupportsVariant,selected.componentID,id) then return "所选天花板不支持拱顶。" end
        if not pcall(c.SetRoomComponentCeilingType,selected.roomGUID,selected.componentID,id) then
            return "请求失败，请在自定义界面手动选择拱顶。"
        end
    else
        local id=({floor=3,wall=24,roof=61})[action]
        local choice
        for _,v in ipairs(query(c.GetWallpapersForRoomComponentType,expected) or {}) do
            if v.roomComponentTextureRecID==id then choice=v;break end
        end
        if not choice then return "游戏未列出"..surfaceNames[action].."，请核对可用材质。" end
        if selected.currentRoomComponentTextureRecID==id then return "已使用"..surfaceNames[action].."。" end
        if not pcall(c.ApplyWallpaperToSelectedRoomComponent,id) then return "游戏未接受请求，请手动选择材质。" end
    end
    return "已请求更改所选部件，请在游戏内核对结果。"
end

local function sectionData(i)
    local complete=assert(Guide.Parse(design.guide))
    if i==0 then return complete end
    local indices=i==-2 and design.refit
    local section=i==-1 and design.additions or design.sections[i]
    local chunk={steps={},counts={},order={}}
    for n=1,indices and #indices or section.count do
        local s=complete.steps[indices and indices[n] or section.first+n-1]
        chunk.steps[#chunk.steps+1]=s
        if not chunk.counts[s.id] then chunk.order[#chunk.order+1]=s.id end
        chunk.counts[s.id]=(chunk.counts[s.id] or 0)+1
    end
    return chunk
end
Guide.ChapelSection=sectionData

local function build()
    local f=CreateFrame("Frame","WoWHousingGuideChapel",UIParent,"BasicFrameTemplateWithInset")
    panel=f
    f:SetSize(468,565);f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG");f:SetMovable(true);f:SetClampedToScreen(true)
    f:EnableMouse(true);f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",f.StartMoving);f:SetScript("OnDragStop",f.StopMovingOrSizing)
    f.TitleText:SetText("海贤教团 · 静潮礼拜堂   /   12 级住宅施工")
    tinsert(UISpecialFrames,"WoWHousingGuideChapel")
    local function label(x,y,w,h,style)
        local l=f:CreateFontString(nil,"OVERLAY",style or "GameFontHighlight")
        l:SetPoint("TOPLEFT",x,-y);l:SetSize(w,h);l:SetJustifyH("LEFT");l:SetJustifyV("TOP")
        l:SetWordWrap(true)
        return l
    end
    local function button(x,y,w,txt,action)
        local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
        b:SetPoint("TOPLEFT",x,-y);b:SetSize(w,26);b:SetText(txt);b:SetScript("OnClick",action)
        return b
    end
    local budget=label(20,37,428,38)
    local status=label(20,515,428,40,"GameFontNormal")
    local head=label(20,83,428,24,"GameFontNormalLarge")
    local position=label(20,112,428,39)
    local detail=label(20,151,428,38,"GameFontHighlightSmall")
    local section=label(20,329,428,23,"GameFontNormalLarge")
    local hint=label(20,360,428,37,"GameFontHighlightSmall")
    local function pick(delta)
        db.room=(db.room+delta-1)%#design.rooms+1
        status:SetText("");refresh()
    end
    button(20,190,100,"上一步",function()pick(-1)end)
    button(128,190,100,"下一步",function()pick(1)end)
    local selectRoom=button(236,190,210,"选取本步房型",function()
        status:SetText(Guide.ChapelSelectRoom(design.rooms[db.room]))
    end)
    label(20,231,428,38,"GameFontNormalSmall"):SetText("自定义模式 · 手动选中目标部件后点击，立即仅修改该部件")
    for i,entry in ipairs({{"floor","铺石板地面"},{"wall","墙换粗犷岩石"},{"vault","设为拱顶"},{"roof","顶换暗木板"}}) do
        local action=entry[1]
        button(20+(i-1)*108,261,102,entry[2],function()status:SetText(Guide.ChapelApply(action))end)
    end
    label(20,298,428,24,"GameFontNormal"):SetText("家具施工   /   切回基础装饰模式后按分区拿取")
    local function choose(delta)
        db.area=(db.area+delta-1)%#design.sections+1
        status:SetText("");refresh()
    end
    local function load(i)
        local data=sectionData(i)
        db.progress[i]=db.progress[i] or {}
        f:Hide(); Guide.ShowPlacement(); Guide.LoadSection(data,db.progress[i])
    end
    button(20,398,100,"上一区",function()choose(-1)end)
    button(128,398,100,"下一区",function()choose(1)end)
    button(236,398,210,"进入本区摆放",function()load(db.area)end)
    button(20,433,134,"读取整宅家具",function()load(0)end)
    button(161,433,144,"仅增补 "..design.additions.count.." 件",function()load(-1)end)
    button(312,433,134,"整宅收集导航",function()
        f:Hide();Guide.OpenNavigation(design.navigation)
    end)
    button(20,470,206,"海贤改装 "..#design.refit.." 件",function()load(-2)end)
    button(234,470,212,"核对本宅实时预算",function()refresh();status:SetText("上方显示可用余额。室内预算请在屋内核对。")end)
    refresh=function()
        local r=design.rooms[db.room]
        local layout,decor=C_HousingLayout,C_HousingDecor
        local function remaining(api,maxName)
            local cap=query(api and api[maxName])
            local spent=query(api and api.GetSpentPlacementBudget)
            if not cap or not spent then return "未知" end
            return tostring(cap-spent)
        end
        local inside=query(C_Housing and C_Housing.IsInsideHouse)
        budget:SetText(("方案用量    房间 %d / 134    室内 %d / 5975\n本宅剩余    房间 %s    室内 %s"):format(
            design.roomCost,design.decor,remaining(layout,"GetRoomPlacementBudget"),
            inside and remaining(decor,"GetMaxPlacementBudget") or "未知"))
        head:SetText(("%d / %d    %dF    %s"):format(db.room,#design.rooms,r.floor,r.name))
        position:SetText(r.kind.."  ·  "..r.cost.." 点    "..r.location)
        detail:SetText(r.note)
        selectRoom:SetEnabled(r.id~=46)
        local group=design.sections[db.area]
        local progress=db.progress[db.area]
        local nextStep=progress and progress.step or 1
        section:SetText(("%d / %d   %s   ·   %d 件"):format(db.area,#design.sections,group.name,group.count))
        hint:SetText("第 "..nextStep.." 件   "..directions[group.room])
    end
end

function Guide.ShowChapel()
    if WoWHousingGuidePanel then WoWHousingGuidePanel:Hide() end
    if WoWHousingGuideNavigation then WoWHousingGuideNavigation:Hide() end
    if not panel then build() end
    if not WoWHousingGuideChapelDB or WoWHousingGuideChapelDB.version~=design.version then
        WoWHousingGuideChapelDB={version=design.version,room=1,area=1,progress={}}
    end
    db=WoWHousingGuideChapelDB
    -- Continue the original whole-house queue at the first new placement.
    -- Section lengths and indices are stable. The refit uses its own progress.
    local all=db.progress[0]
    if all and all.finished and all.step==design.additions.first-1 then
        all.step=design.additions.first
        all.finished=false
    end
    refresh();panel:Show()
end

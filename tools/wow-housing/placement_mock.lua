-- Lua 5.1 test double. No live house or persistent settings.
queue, picks, data = {}, {}, Guide.Parse(raw)
ctrl, room, stock, budget, preview = false, "Hall", 3, 10, false
Enum = {HouseEditorMode={BasicDecor=1},HousingCatalogEntryType={Decor=1}}
C_Timer.After=function(_,fn)table.insert(queue,fn)end
function drain()
    while #queue>0 do table.remove(queue,1)() end
end
IsControlKeyDown=function()return ctrl end
C_HouseEditor={IsHouseEditorModeActive=function(mode)return mode==1 end}
C_HousingLayout={GetRoomPlayerIsIn=function()return room end}
C_Housing={IsInsideHouse=function()return true end}
C_HousingDecor={
    IsPreviewState=function()return preview end,
    GetSpentPlacementBudget=function()return 3 end,
    GetMaxPlacementBudget=function()return budget end,
    HasMaxPlacementBudget=function()return true end,
    GetDecorInstanceInfoForGUID=function()return {decorID=placed}end,
}
C_HousingCatalog={
    GetCatalogEntryInfoByRecordID=function(kind,id)
        return {recordID=id,totalNumStored=stock,remainingRedeemable=0,
                placementCost=2,isAllowedIndoors=true}
    end,
    GetCatalogEntryVariantInfo=function(id)
        assert(id.variantIdentifier==0)
        return {entryVariantID=id,numStored=stock}
    end,
    GetAllVariantInfosForEntry=function(id)return {} end,
}
C_HousingBasicMode={
    StartPlacingNewDecor=function(id)
        assert(not selected and id.entryType==1)
        selected=id.recordID
        table.insert(picks,id)
    end,
    IsPlacingNewDecor=function()return selected~=nil end,
    GetSelectedDecorInfo=function()return {decorID=selected}end,
    RotateDecor=function(angle)rotation=angle end,
}
runner=Guide.NewPlacement(function(n,msg,busy,finished)
    at,last,active,done=n,msg,busy,finished
end)
function placedEvent(id,guid)
    placed,selected=id,nil
    runner:Event("HOUSING_BASIC_MODE_SELECTED_TARGET_CHANGED",false,0,false)
    runner:Event("HOUSING_DECOR_PLACE_SUCCESS",guid,0,true,false)
end

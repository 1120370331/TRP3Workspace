-- Labelled WoW API double. No requests reach Blizzard; data is illustrative.
Mock.housing={requests={},catalogReads=0,mutations=0,feature=0,catalog={
    [101]={asset=198115},[102]={asset=197284},[103]={name="No UI model"}}}
Enum=Enum or {};Enum.HousingResult={Success=0};Enum.HousingCatalogEntryType={Decor=1}
C_HousingBlueprint={
    GetFeatureAvailability=function()return Mock.housing.feature end,
    IsShareCodeValid=function(code)return #code==24 and code:match("^%w+$")~=nil end,
    UpdateBlueprintStringFromInput=function(code)return code end,
    RequestBlueprintContents=function(code)Mock.housing.requests[#Mock.housing.requests+1]=code end,
}
C_HousingCatalog={GetCatalogEntryInfoByRecordID=function(kind,id)
    assert(kind==Enum.HousingCatalogEntryType.Decor,"blueprint content type must not be used as catalog entry type")
    Mock.housing.catalogReads=Mock.housing.catalogReads+1
    return Mock.housing.catalog[id]
end}
local function write()Mock.housing.mutations=Mock.housing.mutations+1;error("native housing write forbidden in read-only bridge")end
C_HousingBlueprint.ImportBlueprint=write;C_HousingBlueprint.ExportBlueprint=write;C_HousingBlueprint.DeleteBlueprint=write
C_HousingDecor={GetAllPlacedDecor=write,RemoveSelectedDecor=write,CommitDecorMovement=write}
function Mock.blueprintPayload(code)
    return {shareCode=code,contentGroups={
        {contentType=2,entries={{contentType=2,recordID=1,name="方形小房间",total=1,numMissing=0}}},
        {contentType=3,entries={{contentType=3,recordID=101,name="测试木椅",total=2,numMissing=1},
            {contentType=3,recordID=102,name="测试书架",total=4,numMissing=0},
            {contentType=3,recordID=103,name="不支持预览的装饰",total=1,numMissing=0}}}},
        budgetInfo={interiorBudgets={[0]={cost=1,max=36},[1]={cost=17,max=1745}},exteriorBudgets={}},unmetRequirementFlags=8,blockingRequirementFlags=0}
end
function Mock.housingEvent(event,...)
    for _,f in ipairs(Mock.frames)do if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f,event,...)end end
end

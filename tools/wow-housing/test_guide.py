"""Exercise the shipped clipboard protocols through Lua 5.1 with a catalog double."""
import importlib.util
import sys
from pathlib import Path
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / ".local-tools/python"))
from lupa.lua51 import LuaRuntime

spec = importlib.util.spec_from_file_location("plan", Path(__file__).parent / "wow_housing/plan.py")
plan = importlib.util.module_from_spec(spec)
spec.loader.exec_module(plan)


def example():
    return plan.validate(dict(format=plan.FORMAT,
                              rooms=[dict(id=7, pos=[0]*3, rot=[0]*3, name="茶室")],
                              objects=[dict(id=k, room=0, pos=[1, -2, .3], rot=[3, 5, 90],
                                            scale=.9, dyes=[3, 7, 0]) for k in (494, 497, 494)]))


class ClipboardTest(unittest.TestCase):
    def setUp(self):
        self.lua = LuaRuntime()
        self.lua.execute("Guide={}; SlashCmdList={}; C_Timer={After=function(_, cb) cb() end}")
        for name in ("Plan.lua", "Placement.lua", "Navigation.lua", "NavigationPanel.lua", "Panel.lua",
                     "ChapelData.lua", "Chapel.lua"):
            src = ROOT / "addons/WoWHousingGuide" / name
            self.lua.execute(src.read_text("utf-8"), "WoWHousingGuide", self.lua.globals().Guide)
        self.lua.globals().raw = plan.guide_text(example())

    def setup_placement(self):
        self.lua.execute(Path(__file__).with_name("placement_mock.lua").read_text("utf-8"))

    def test_navigation_sources_and_quantities(self):
        self.lua.execute("""
            local list=assert(Guide.ParseNavigation("WHN1;494,5,2;497,3,?"))
            assert(list[1].id==494 and list[1].goal==5 and list[1].short==2)
            assert(list[2].goal==3 and list[2].short==nil)
            WoWHousingGuideDB={text=raw,step=2}
            local p=Guide.NavigationFromPlan()
            assert(#p==2 and p[1].goal==2 and WoWHousingGuideDB.step==2)
            ADT_DB={ExtraClipboard={{decorID=494,count=1},{decorID=494,count=2},{decorID=497}}}
            local a=Guide.NavigationFromADT()
            assert(#a==2 and a[1].planned==3 and a[2].planned==1 and a[1].goal==nil)
            assert(#ADT_DB.ExtraClipboard==3 and ADT_DB.ExtraClipboard[1].count==1)
        """)
        for bad in ["WHN1;", "WHN1;494,3,4", "WHN1;494,3,0", "WHN1;494,3,?;494,1,1",
                    "WHN1;494,3,?;lua", "WHN1;1,2,3|t", "WHN1;1,1,1;", "WHI1;494,5"]:
            self.assertIsNone(self.lua.globals().Guide.ParseNavigation(bad))

    def test_route_ownership_pending_and_missing_coordinates(self):
        self.lua.execute("""
            local pending,tracked,stopped,removed,arrows={}, {[497]=true}, {}, {}, {}
            local delayed, focus, bad, status=true, nil, false
            C_Timer.After=function(_,cb) table.insert(pending,cb) end
            Enum={ContentTrackingType={Decor=3},ContentTrackingResult={Success=0},
                  ContentTrackingStopType={Manual=2},ContentTrackingError={MaxTracked=1}}
            C_Map={GetBestMapForUnit=function()return 2351 end}
            C_ContentTracking={
                IsTracking=function(k,id) return tracked[id] or false end,
                IsTrackable=function(k,id)return id~=499 end,
                StartTracking=function(k,id)
                    assert(k==3)
                    if id==500 then return 1 end
                    tracked[id]=true
                end,
                StopTracking=function(k,id,reason)assert(reason==2);stopped[id]=true;tracked[id]=nil end,
                GetNextWaypointForTrackable=function(k,id,mapID)
                    if delayed then return 1 end
                    return 0,{trackableType=k,trackableID=id,x=bad and 25 or .4,y=.9,waypointText="test"}
                end
            }
            C_SuperTrack={
                SetSuperTrackedContent=function(k,id)focus=id end,
                GetSuperTrackedContent=function()return 3,focus end,
                ClearSuperTrackedContent=function()focus=nil end
            }
            TomTom={
                AddWaypoint=function(_,map,x,y,opts)
                    assert(x==.4 and y==.9 and map==2351 and opts.persistent==false)
                    table.insert(arrows,opts)
                    return opts
                end,
                RemoveWaypoint=function(_,uid)table.insert(removed,uid)end
            }
            local nav=Guide.NewNavigation(function(msg)status=msg end)
            nav:Start(494,"A",true)
            assert(focus==494 and #pending==1 and #arrows==0)
            delayed=false
            nav:Start(497,"B",true)
            table.remove(pending,1)()
            assert(#arrows==1 and stopped[494] and focus==497 and nav.map==2351)
            focus=998;nav:Stop()
            assert(#removed==1 and not stopped[497] and tracked[497] and focus==998)
            nav:Start(500,"full",true);assert(status:find("已满") and #arrows==1)
            nav:Start(499,"untrackable",true);assert(not tracked[499])
            bad=true
            nav:Start(501,"bad",true)
            while #pending>0 do table.remove(pending,1)() end
            assert(#arrows==1 and not nav.map)
            bad=false;TomTom=nil
            nav:Start(502,"no TomTom",true)
            assert(nav.map==2351 and status:find("游戏追踪"))
        """)

    def setup_panel(self):
        self.lua.execute((ROOT / "tests/support/mock-wow.lua").read_text("utf-8"))
        self.setup_placement()
        self.lua.execute("""
            UISpecialFrames={}; tinsert=table.insert
            local f=getmetatable(UIParent)
            function f:SetEnabled(v)self.enabled=v end
            function f:SetChecked(v)self.checked=v end
            function f:GetChecked()return self.checked end
            function f:SetWordWrap()end
            function f:SetJustifyV()end
            function f:Disable() self.enabled=false end
            function f:Enable() self.enabled=true end
            local create=CreateFrame
            function CreateFrame(k,n,p,t)
                local obj=create(k,n,p,t)
                if n then _G[n]=obj end
                if t=="BasicFrameTemplateWithInset" then panel=obj; obj.TitleText=obj:CreateFontString() end
                if k=="EditBox" then input=obj end
                return obj
            end
            assert(not WoWHousingGuideDB)
        """)

    def test_first_open_and_panel_queue(self):
        self.setup_panel()
        self.lua.execute("""
            SlashCmdList.WOWHOUSINGGUIDE()
            input:SetText(raw);Mock.click("读取")
            assert(WoWHousingGuideDB.step==1)
            Mock.click("连续拿取");drain()
            assert(selected==494)
            selected=nil;placed=494
            panel.scripts.OnEvent(panel,"HOUSING_DECOR_PLACE_SUCCESS","one",0,true,false)
            Mock.click("暂停");drain()
            assert(WoWHousingGuideDB.step==2 and #picks==1)
            Mock.click("连续拿取");drain()
            assert(selected==497)
            selected=nil;placed=497
            panel.scripts.OnEvent(panel,"HOUSING_DECOR_PLACE_SUCCESS","two",0,true,false)
            panel:Hide();drain()
            assert(#picks==2 and WoWHousingGuideDB.step==3)
            SlashCmdList.WOWHOUSINGGUIDE()
            input:SetText("WHN1;494,5,2;497,2,?;498,5,2"); Mock.click("读取")
            assert(WoWHousingGuideNavigation:IsShown() and not WoWHousingGuidePanel:IsShown())
            Mock.click("导航本件")
            Enum.ContentTrackingType={Decor=3}; Enum.ContentTrackingResult={Success=0}
            Enum.ContentTrackingStopType={Manual=2}
            C_ContentTracking={IsTracking=function()return true end}
            C_SuperTrack={SetSuperTrackedContent=function(_,id) focus=id end}
            Mock.click("下一缺件并导航");drain()
            assert(focus==498)
            SlashCmdList.WOWHOUSINGGUIDE("stop")
            Mock.click("返回摆放")
            assert(WoWHousingGuideDB.step==3 and WoWHousingGuidePanel:IsShown())
            SlashCmdList.WOWHOUSINGGUIDE("nav")
            ADT_DB={ExtraClipboard={{decorID=494,count=2}}}
            Mock.click("读 ADT 临时板"); Mock.click("导航本件");drain()
            assert(focus==494 and ADT_DB.ExtraClipboard[1].count==2)
        """)

    def test_chapel_additions_preserve_original_progress(self):
        self.setup_panel()
        self.lua.execute("""
            WoWHousingGuideChapelDB={version=1,room=1,area=1,
                progress={[0]={step=296,finished=true},[2]={step=5}}}
            SlashCmdList.WOWHOUSINGGUIDE("chapel")
            local progress=WoWHousingGuideChapelDB.progress
            assert(progress[0].step==297 and not progress[0].finished)
            local full=Guide.ChapelSection(0)
            for _,id in ipairs({7571,7572,7573,7575,7576}) do assert(not full.counts[id]) end
            for _,row in ipairs(Guide.ParseNavigation(Guide.Chapel.navigation))do
                assert(row.id~=7572)
            end
            Mock.click("仅增补 122 件")
            local added=Guide.activeGuide.steps
            assert(#added==122 and #full.steps==296+#added)
            for i,step in ipairs(added)do
                local expected=full.steps[296+i]
                assert(step.id==expected.id and step.room==expected.room and step.x==expected.x and step.y==expected.y)
            end
            Mock.click("下一件")
            assert(progress[-1].step==2 and progress[0].step==297 and progress[2].step==5)
            SlashCmdList.WOWHOUSINGGUIDE("chapel")
            Mock.click("海贤改装 84 件")
            local refit=Guide.activeGuide
            assert(#refit.steps==84 and refit.counts[1880]==2 and refit.counts[26485]==5)
            for i,index in ipairs(Guide.Chapel.refit)do
                assert(refit.steps[i].id==full.steps[index].id)
            end
            Mock.click("下一件")
            assert(progress[-2].step==2 and progress[-1].step==2 and progress[0].step==297)
        """)

    def test_chapel_entry_selection_and_native_surface(self):
        self.setup_panel()
        self.lua.execute("""
            local catalog=Guide.Chapel
            local all=assert(Guide.ChapelSection(0))
            local total=0
            for i,group in ipairs(catalog.sections) do
                local s=Guide.ChapelSection(i)
                assert(#s.steps==group.count)
                for _,step in ipairs(s.steps)do
                    total=total+1
                    assert(step.room==group.room and step.id==all.steps[total].id)
                end
            end
            assert(total==#all.steps and #Guide.ParseNavigation(catalog.navigation)==#all.order)
            assert(catalog.roomCost<=134 and catalog.decor<=5975)
            Enum.HouseEditorMode.Layout=3;Enum.HouseEditorMode.Customize=4
            Enum.HousingRoomComponentType={Wall=1,Floor=2,Ceiling=3}
            Enum.HousingRoomComponentCeilingType={Vaulted=1}
            local mode,chosen,material,ceiling=3,nil,nil,nil
            C_HouseEditor.IsHouseEditorModeActive=function(m)return m==mode end
            local viewed=0
            C_HousingLayout.GetViewedFloor=function()return viewed end
            C_HousingLayout.GetBaseRoomFloor=function()return 0 end
            C_HousingLayout.SelectFloorplan=function(id)chosen=id end
            C_HousingLayout.GetSelectedFloorplan=function()return chosen end
            local selected={roomGUID="Hall",type=2,canBeCustomized=true,componentID=35}
            C_HousingCustomizeMode={
                GetSelectedRoomComponentInfo=function()return selected end,
                GetWallpapersForRoomComponentType=function()return {{roomComponentTextureRecID=3}}end,
                ApplyWallpaperToSelectedRoomComponent=function(id)material=id end,
                RoomComponentSupportsVariant=function()return true end,
                SetRoomComponentCeilingType=function(guid,id,which)ceiling=which end,
            }
            WoWHousingGuideDB={text=raw,step=2}
            SlashCmdList.WOWHOUSINGGUIDE("chapel")
            assert(not chosen and not material and not ceiling and #picks==0)
            Mock.click("下一步");Mock.click("选取本步房型")
            assert(chosen==12)
            chosen=nil
            Guide.ChapelSelectRoom(catalog.rooms[7]);assert(chosen==nil)
            viewed=1;Guide.ChapelSelectRoom(catalog.rooms[7]);assert(chosen==7)
            Mock.click("铺石板地面");assert(not material)
            mode=4;Mock.click("墙换粗犷岩石");assert(not material)
            Mock.click("铺石板地面");assert(material==3)
            Mock.click("设为拱顶");assert(not ceiling)
            selected.type=3;Mock.click("设为拱顶");assert(ceiling==1)
            Mock.click("下一区");Mock.click("进入本区摆放")
            assert(Guide.activeGuide.steps[1].id==all.steps[catalog.sections[2].first].id)
            assert(WoWHousingGuideDB.text==raw and WoWHousingGuideDB.step==2)
            Mock.click("下一件");assert(WoWHousingGuideChapelDB.progress[2].step==2)
            SlashCmdList.WOWHOUSINGGUIDE("chapel");Mock.click("读取整宅家具")
            assert(#Guide.activeGuide.steps==total and #picks==0)
            SlashCmdList.WOWHOUSINGGUIDE("chapel");Mock.click("整宅收集导航")
            assert(WoWHousingGuideNavigation:IsShown())
        """)

    def test_dyed_stock_only_uses_matching_variant(self):
        self.setup_placement()
        self.lua.execute("""
            local slots={{channel=0,dyeColorID=3,dyeColorName="A"},{channel=1,dyeColorID=7,dyeColorName="B"}}
            C_HousingCatalog.GetCatalogEntryVariantInfo=function()return nil end
            C_HousingCatalog.GetAllVariantInfosForEntry=function(id)
                return {{numStored=2,dyeSlots=slots,
                    entryVariantID={recordID=id.recordID,entryType=1,variantIdentifier=65}}}
            end
            data.steps[1].dyes="1·A 2·C"
            runner:Start(data,1,true,false);drain()
            assert(not active and #picks==0)
            data.steps[1].dyes="1·A 2·B"
            runner:Start(data,1,true,false);drain()
            assert(picks[1].variantIdentifier==65)
        """)

    def test_confirmed_placements_switch_items_and_stop_at_room(self):
        self.setup_placement()
        self.lua.execute("""
            data.steps[3].room=2
            runner:Start(data,1,true,true);drain()
            assert(at==1 and selected==494 and #picks==1 and rotation==90)
            runner:Event("HOUSING_DECOR_PLACE_SUCCESS","a",0,false,false)
            runner:Event("HOUSING_DECOR_PLACE_SUCCESS","a",0,true,true)
            assert(at==1 and #picks==1)
            placedEvent(494,"a");drain()
            assert(at==2 and selected==497 and #picks==2)
            runner:Event("HOUSING_DECOR_PLACE_SUCCESS","a",0,true,false)
            assert(at==2 and active)
            placedEvent(497,"b");drain()
            assert(at==3 and not active and #picks==2)
            runner:Start(data,3,true,false);drain()
            placedEvent(494,"c");drain()
            assert(at==3 and #picks==3 and done and not active)
        """)

    def test_cancel_failure_changed_room_and_guards(self):
        self.setup_placement()
        self.lua.execute("""
            local function blocked()
                runner:Start(data,1,true,false);drain()
                assert(not active and #picks==0)
            end
            ctrl=true;blocked();ctrl=false
            preview=true;blocked();preview=false
            stock=0;blocked();stock=1
            budget=4;blocked();budget=10
            runner:Start(data,1,true,false);runner:Stop("paused");drain()
            assert(not active and #picks==0)
            runner:Start(data,1,true,false);drain()
            runner:Event("HOUSING_DECOR_PLACE_FAILURE",5)
            assert(at==1 and not active)
            selected=nil;runner:Start(data,1,true,false);drain()
            placedEvent(497,"wrong");drain()
            assert(at==1 and not active)
            runner:Start(data,1,true,false);drain()
            placedEvent(494,"a");room="Other";drain()
            assert(not active and at==2 and #picks==3)
            runner:Start(data,2,true,false);drain()
            selected=nil;runner:Event("HOUSING_BASIC_MODE_SELECTED_TARGET_CHANGED",false,0,false);drain()
            assert(not active and at==2)
        """)

    def test_stock_with_incomplete_catalog(self):
        self.lua.execute("""
            local s=assert(Guide.Parse(raw))
            assert(s.counts[494]==2 and #s.steps==3 and s.steps[2].rz==90)
            C_HousingCatalog={GetCatalogEntryInfoByRecordID=function(kind,id)
                assert(kind==1)
                if id==494 then return {recordID=id,totalNumStored=0,remainingRedeemable=1,totalNumPlaced=10} end
            end}
            Guide.Scan(s,function(text,missing,unknown)
                assert(unknown==1 and missing==1)
                stock=text
            end)
        """)
        inv = plan.inventory_from_text(self.lua.globals().stock)
        self.assertEqual(inv, {494: 1})
        rows = plan.counts(example(), inv)
        self.assertEqual([r["missing"] for r in rows], [1, None])

    def test_invalid_steps_and_inventory(self):
        parse = self.lua.globals().Guide.Parse
        for raw in ("WHP1;", "ADT:x", "WHP1;1,2,3", self.lua.globals().raw + "|cffeeddcc",
                    self.lua.globals().raw.replace(",0.9,", ",-1,")):
            self.assertIsNone(parse(raw))
        for value in ("WHI1;494,1;494,0", "WHI1;494,-1", "WHP1;494,1"):
            with self.assertRaises(ValueError):
                plan.inventory_from_text(value)

    def test_adt_v2(self):
        code = plan.adt_text(plan.counts(example(), {}))
        alphabet = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789()"
        self.assertTrue(code.startswith("ADT:"))
        number = sum(alphabet.index(c) << (6*i) for i, c in enumerate(code[4:]))
        payload = zlib.decompress(number.to_bytes((len(code)-4)*6//8, "little"), -15)
        self.assertRegex(payload, rb"^v=2\|t=clipboard\|ts=\d+\|e=494,2;497,1$")

    def test_budget_clipboard_separates_pools(self):
        self.assertIsNone(self.lua.globals().Guide.Budgets())
        self.lua.execute("""
            Enum={HousingBudgetType={RoomPlacement=0,DecorPlacement=1,PetDecor=2}}
            C_HousingDecor={GetAllMaxPlacementBudgets=function()
                return {[1]=500,[2]=12}, {[1]=150,[2]=3}
            end}
            C_HousingLayout={GetRoomPlacementBudget=function() return 20 end}
        """)
        self.assertEqual(plan.budget_text(self.lua.globals().Guide.Budgets()), [500,150,20])
        self.lua.execute("C_HousingDecor.GetAllMaxPlacementBudgets=function() return nil,nil end")
        self.assertIsNone(self.lua.globals().Guide.Budgets())
        for value in ("WHI1;499,1", "WHB1;1;-5;8", "WHB1;0;3;4", "WHB1;4;3"):
            with self.assertRaises(ValueError):
                plan.budget_text(value)


if __name__ == "__main__":
    unittest.main()

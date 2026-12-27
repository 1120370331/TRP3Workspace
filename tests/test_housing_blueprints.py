"""Real Lua 5.1; housing calls/events are explicit doubles, never live evidence."""
from pathlib import Path
import importlib.util
import unittest

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('engine',ROOT/'tools/test-engine.py')
engine=importlib.util.module_from_spec(spec);spec.loader.exec_module(engine)


class HousingBlueprintTests(unittest.TestCase):
    item_dir='performance-lab'
    setUpEngine=engine.EngineTests.setUp
    start=engine.EngineTests.start
    advance=engine.EngineTests.advance

    def setUp(self):
        self.setUpEngine()
        self.lua.execute((ROOT/'framework/item-game/housing-blueprints.lua').read_text('utf-8'))(self.E,self.lua.globals())
        self.lua.execute((ROOT/'tests/support/mock-housing.lua').read_text('utf-8'))
        self.start()
        self.lua.execute('bp=session.ctx.housingBlueprints;code="AgAAAAAAAAAAAAAAAAAAAAAA";other="AgBBBBBBBBBBBBBBBBBBBBBB"')

    def test_manifest_and_preview_assets_are_read_only_and_not_spatial(self):
        self.lua.execute('''
assert(bp.request("  "..code.."  "))
assert(bp.snapshot().phase=="requesting" and #Mock.housing.requests==1)
Mock.housingEvent("HOUSING_BLUEPRINT_CONTENTS_RECEIVED",Mock.blueprintPayload(code))
assert(bp.snapshot().phase=="resolving")
''')
        self.advance(.1)
        self.lua.execute('''
local s=bp.snapshot();assert(s.phase=="ready" and #s.entries==4 and s.previewable==2)
assert(s.decorQuantity==7 and s.missingDecor==1 and #s.budgets==2)
assert(not s.entries[1].source and not s.entries[4].source)
assert(s.entries[2].source.kind=="fileID" and s.entries[2].source.id==198115)
assert(s.entries[2].position==nil and s.entries[2].rotation==nil)
s.entries[2].source.id=0;assert(bp.snapshot().entries[2].source.id==198115)
assert(Mock.housing.mutations==0 and Mock.housing.catalogReads==3)
for _,f in ipairs(Mock.frames)do if f.events.HOUSING_BLUEPRINT_CONTENTS_RECEIVED then assert(not f:GetScript("OnUpdate"))end end
''')

    def test_stale_responses_cancel_and_disposal_do_not_cross_requests(self):
        self.lua.execute('assert(bp.request(code));bp.cancel()')
        self.advance(1.01)
        self.lua.execute('''
assert(bp.request(other))
Mock.housingEvent("HOUSING_BLUEPRINT_CONTENTS_RECEIVED",Mock.blueprintPayload(code))
Mock.housingEvent("HOUSING_BLUEPRINT_CONTENTS_FAILURE",code,99)
assert(bp.snapshot().phase=="requesting")
local callback
for _,f in ipairs(Mock.frames)do if f.events.HOUSING_BLUEPRINT_CONTENTS_RECEIVED then callback=f:GetScript("OnEvent")end end
session.stop("close")
callback(nil,"HOUSING_BLUEPRINT_CONTENTS_RECEIVED",Mock.blueprintPayload(other))
assert(not bp.request(code))
for _,f in ipairs(Mock.frames)do assert(not f.events.HOUSING_BLUEPRINT_CONTENTS_RECEIVED)end
assert(Mock.housing.catalogReads==0 and Mock.housing.mutations==0)
''')

    def test_timeout_unavailable_and_request_exception_are_recoverable(self):
        self.lua.execute('assert(bp.request(code))')
        self.advance(20.2,step=.2)
        self.lua.execute('''
assert(bp.snapshot().reason=="timeout" and not session.stopping)
C_HousingBlueprint=nil;assert(not bp.request(code));assert(bp.snapshot().reason=="unavailable")
''')
        self.lua.execute((ROOT/'tests/support/mock-housing.lua').read_text('utf-8'))
        self.lua.execute('''
C_HousingBlueprint.RequestBlueprintContents=function()error("blocked")end
assert(not bp.request(code));assert(bp.snapshot().reason=="request_failed" and not session.stopping)
''')

    def test_invalid_input_payload_and_late_failure_never_produce_models(self):
        self.lua.execute('''
assert(not bp.request("bad"));assert(#Mock.housing.requests==0)
assert(bp.request(code));assert(not bp.request(other));assert(#Mock.housing.requests==1)
local payload=Mock.blueprintPayload(code);payload.contentGroups[2].entries[1].total=0/0
Mock.housingEvent("HOUSING_BLUEPRINT_CONTENTS_RECEIVED",payload)
assert(bp.snapshot().reason=="invalid_contents" and #bp.snapshot().entries==0)
Mock.housingEvent("HOUSING_BLUEPRINT_CONTENTS_FAILURE",code,99)
assert(bp.snapshot().reason=="invalid_contents")
assert(not session.stopping and Mock.housing.mutations==0)
''')

    def test_catalog_is_batched_retried_and_never_guesses_file_ids(self):
        self.lua.execute('''
assert(bp.request(code));local p=Mock.blueprintPayload(code);p.contentGroups={p.contentGroups[2]}
p.contentGroups[1].entries={}
for i=1,20 do p.contentGroups[1].entries[i]={recordID=100+i,total=1,numMissing=0,name="条目"..i};Mock.housing.catalog[100+i]={asset=200+i}end
Mock.housing.catalog[101]=nil;Mock.housing.catalog[102]={asset="path/not-a-file-id"}
Mock.housingEvent("HOUSING_BLUEPRINT_CONTENTS_RECEIVED",p)
''')
        self.advance(.01)
        self.lua.execute('assert(Mock.housing.catalogReads<=16)')
        self.advance(.1)
        self.lua.execute('Mock.housing.catalog[101]={asset=99111}')
        self.advance(.6)
        self.lua.execute('''
local s=bp.snapshot();assert(s.phase=="ready" and s.previewable==19)
assert(s.entries[1].source.id==99111 and not s.entries[2].source)
assert(Mock.housing.mutations==0)
''')

    def test_oversized_manifest_is_rejected_without_partial_result(self):
        self.lua.execute('''
assert(bp.request(code));local p=Mock.blueprintPayload(code)
p.contentGroups[2].entries={}
for i=1,4097 do p.contentGroups[2].entries[i]={recordID=i,total=1,name="item"}end
Mock.housingEvent("HOUSING_BLUEPRINT_CONTENTS_RECEIVED",p)
assert(bp.snapshot().reason=="invalid_contents" and Mock.housing.catalogReads==0)
''')


if __name__=='__main__':unittest.main(verbosity=2)

"""Offline extraction prototype: labelled synthetic protocol text, never a live sniff."""
from pathlib import Path
import importlib.util
import math
import unittest

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('extractor',ROOT/'tools/extract-housing-layout.py')
x=importlib.util.module_from_spec(spec);spec.loader.exec_module(x)
FIXTURE=(ROOT/'tests/fixtures/housing/synthetic-parent-chain.wpp.txt').read_text('utf-8')


class ExtractionTests(unittest.TestCase):
    def convert(self,text=FIXTURE,**kwargs):
        return x.convert(text,69214,'synthetic-fixture',**kwargs)

    def test_preserves_parent_rotation_scale_and_relative_positions(self):
        doc,report=self.convert();self.assertEqual(report['status'],'candidate')
        self.assertFalse(report['liveVerified']);self.assertFalse(doc['completeHouse'])
        models=doc['scene']['models']
        for model,position,scale in zip(models,[(10,20,3),(10,24,5),(8,24,5)],[2,1,.75]):
            for k,n in zip('xyz',position):self.assertAlmostEqual(model['position'][k],n)
            self.assertAlmostEqual(model['scale'],scale)
            self.assertAlmostEqual(model['rotation']['z'],math.pi/2)
        self.assertAlmostEqual(models[2]['rotation']['x'],math.pi/2)
        # Model ID is read from FileDataID; no decor-ID guessing.
        self.assertEqual([m['source']['id'] for m in models],[198115,197284,198115])

    def test_common_origin_only_translates_every_instance(self):
        doc,_=self.convert(origin=(10,20,3))
        for m,p in zip(doc['scene']['models'],[(0,0,0),(0,4,2),(-2,4,2)]):
            for k,n in zip('xyz',p):self.assertAlmostEqual(m['position'][k],n)

    def test_missing_parent_transform_bad_quaternion_or_wmo_blocks_whole_export(self):
        for text in [FIXTURE.replace('[1] ScaleLocalSpace: 0.5',''),
                     FIXTURE.replace('[0] AttachParentGUID: 0x0','[0] AttachParentGUID: 0x99'),
                     FIXTURE.replace('[0] AttachParentGUID: 0x0','[0] AttachParentGUID: 0x3'),
                     FIXTURE.replace('[0] IsWMO: False','[0] IsWMO: True'),
                     FIXTURE.replace('[0] AttachmentFlags: 0','[0] AttachmentFlags: 1'),
                     FIXTURE.replace('Z: 0 W: 1','Z: 0 W: 0'),
                     FIXTURE.replace('[0] FileDataID: 198115',''),
                     FIXTURE.replace('ScaleLocalSpace: 0.75','ScaleLocalSpace: NaN')]:
            with self.subTest(text=text[-100:]):
                doc,report=self.convert(text);self.assertIsNone(doc);self.assertEqual(report['status'],'blocked')

    def test_move_requests_and_parse_errors_do_not_become_a_scene(self):
        for text in ['AgAAAAAAAAAAAAAAAAAAAAAA','ClientToServer: CMSG_HOUSING_DECOR_MOVE (0x0)\nPosition: X: 1 Y: 2 Z: 3',
                     FIXTURE+'\nUpdatefields not fully read! Current position: 1 Length: 2']:
            doc,report=self.convert(text);self.assertIsNone(doc);self.assertTrue(report['errors'])

    def test_later_partial_updates_block_stale_positions(self):
        doc,report=self.convert(FIXTURE+'\n[3] UpdateType: Values\n[3] Object Guid: Full: 0x1\n[3] ScaleLocalSpace: 7\n')
        self.assertIsNone(doc);self.assertTrue(any('incremental' in err for err in report['errors']))

    def test_destroyed_parent_is_missing_and_mixed_maps_are_rejected(self):
        header='\nServerToClient: SMSG_UPDATE_OBJECT (0x0) Length: 0 ConnIdx: 0 Time: 10/15/2026 00:00:01.000 Number: 2\nMapID: 9999\n'
        doc,report=self.convert(FIXTURE+header+'(Destroyed) [0] ObjectGUID: 0x1\n')
        self.assertIsNone(doc);self.assertTrue(any('missing parent' in err for err in report['errors']))
        # A different map's re-create of just one instance must not mix coordinate spaces.
        block=FIXTURE.split('[2] UpdateType: CreateObject2',1)[1]
        doc,report=self.convert(FIXTURE+header.replace('9999','8888')+'[2] UpdateType: CreateObject2'+block)
        self.assertIsNone(doc);self.assertTrue(any('map' in err for err in report['errors']))

    def test_unverified_build_and_conflicting_transform_are_rejected(self):
        doc,report=x.convert(FIXTURE,70340);self.assertIsNone(doc)
        doc,report=self.convert(FIXTURE+'\n[2] (PositionData) PositionLocalSpace: X: 99 Y: 2 Z: 0\n')
        self.assertIsNone(doc);self.assertTrue(any('conflicting' in err for err in report['errors']))


if __name__=='__main__':unittest.main(verbosity=2)

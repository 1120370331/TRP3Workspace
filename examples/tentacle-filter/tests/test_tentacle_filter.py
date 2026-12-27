"""Offline behavior checks for the tentacle-filter TRP3 item.

The item runs inside a mock WoW/TRP3 host (tests/mock-host.lua). This proves the
Lua 5.1 control flow, payload parsing, clamping, model-scene setup/fallback and
UI build order; it is not a client rendering or addon-message acceptance test.
"""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / '.local-tools/python'))
try:
    from lupa.lua51 import LuaRuntime
except ImportError:  # pragma: no cover - environment setup
    raise SystemExit('Install test runtime: python -m pip install --target .local-tools/python -r tools/requirements-test.txt')

ITEM = ROOT / 'examples' / 'tentacle-filter'
ITEM_CODE = (ITEM / 'dist' / 'item.generated.lua').read_text('utf-8')
MOCK_HOST = (ITEM / 'tests' / 'mock-host.lua').read_text('utf-8')


class FilterTests(unittest.TestCase):
    def setUp(self):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.host = self.lua.execute(MOCK_HOST)
        self.host.run(ITEM_CODE)

    # -- helpers ---------------------------------------------------------
    def chat(self):
        return [str(value) for value in self.host.chat().values()]

    def state(self):
        return self.host.state()

    def signal(self, payload, sender='Other-Realm'):
        self.host.signal('TTFL', payload, sender)

    def advance(self, seconds):
        self.host.advance(seconds)

    def filter_state(self):
        return self.state().filter

    def scene_state(self):
        return self.state().scene

    def drawn_overlay(self):
        return self.filter_state().root

    def assertChatContains(self, fragment):
        messages = self.chat()
        self.assertTrue(any(fragment in message for message in messages), f'{fragment!r} not in {messages[-4:]}')

    # -- boot / defaults -------------------------------------------------
    def test_boot_opens_console_and_arms_receiver(self):
        self.assertIsNotNone(self.host.named('TRP3TentacleFilterPanel'))
        self.assertEqual(self.host.signalCount(), 1)
        self.assertEqual(self.host.prefixCount(), 1)
        self.assertChatContains('控制台已打开')
        config = self.state().cfg
        self.assertEqual(config.mode, 1, 'real models are the default')
        self.assertEqual(config.duration, 0, 'default duration is until closed')

    # -- real-model path -------------------------------------------------
    def test_model_mode_creates_scene_actors(self):
        textures_before = self.host.count('textures')
        self.host.slash('on')
        self.assertGreaterEqual(self.host.actorCount(), 1)
        ids = [int(value) for value in self.host.modelIDs().values()]
        self.assertIn(3197070, ids, 'default pack should use the N\'Zoth tentacle model')
        self.advance(0.5)
        self.assertGreater(self.scene_state().alpha, 0.2)
        # Model mode must not build the drawn ribbon overlay.
        self.assertLess(self.host.count('textures') - textures_before, 60)

    def test_model_mode_duration_until_closed_stays_active(self):
        self.host.slash('on')
        self.advance(30.0)
        self.assertEqual(self.state().cfg.duration, 0)
        self.assertTrue(self.scene_state().active)
        self.assertNotEqual(int(self.scene_state().target or 0), 0)

    def test_model_failure_falls_back_to_drawn(self):
        self.host.failModels(True)
        self.host.slash('on')
        self.advance(5.0)
        self.assertGreater(self.host.count('textures'), 200, 'drawn fallback should appear')
        self.assertChatContains('回退自绘')
        self.assertTrue(self.filter_state().active)

    # -- drawn path ------------------------------------------------------
    def test_drawn_mode_creates_overlay(self):
        self.host.slash('mode drawn')
        self.assertEqual(self.state().cfg.mode, 0)
        textures_before = self.host.count('textures')
        self.host.slash('on')
        self.assertTrue(self.filter_state().active)
        self.assertGreater(self.host.count('textures') - textures_before, 200)
        self.advance(0.4)
        self.assertGreater(self.drawn_overlay().alpha, 0.2)
        self.host.slash('off')
        self.advance(4.0)
        self.assertFalse(self.drawn_overlay().shown)

    # -- remote ----------------------------------------------------------
    def test_remote_signal_starts_and_stops_drawn_overlay(self):
        self.signal('v1 on i=2 d=10 n=3 k=0 m=0')
        self.assertTrue(self.filter_state().active)
        self.advance(0.5)
        self.assertGreater(self.drawn_overlay().alpha, 0.3)
        self.signal('v1 off')
        self.advance(4.0)
        self.assertFalse(self.drawn_overlay().shown)
        self.assertFalse(self.filter_state().active)

    def test_remote_signal_can_request_model_mode(self):
        self.signal('v1 on i=2 d=0 n=3 k=0 m=1 g=2')
        self.advance(0.5)
        config = self.state().cfg
        self.assertEqual(config.mode, 1)
        self.assertEqual(config.pack, 2)
        self.assertEqual(config.duration, 0)
        self.assertGreaterEqual(self.host.actorCount(), 1)

    def test_payload_is_clamped_and_garbage_is_ignored(self):
        self.signal('v1 on i=99 d=-4 n=99 k=0 m=0', 'Sender-Realm')
        config = self.state().cfg
        self.assertEqual(config.intensity, 3)
        self.assertEqual(config.count, 6)
        self.assertEqual(config.duration, 0)
        self.signal('this is not a payload')
        self.signal('v1 bogus i=2')
        self.assertTrue(self.filter_state().active)
        self.advance(0.2)

    def test_rate_limit_ignores_immediate_second_command(self):
        self.signal('v1 on i=1 d=10 n=2 k=0 m=0', 'Sender-A')
        self.signal('v1 on i=3 d=10 n=6 k=0 m=0', 'Sender-B')
        self.assertEqual(self.state().cfg.intensity, 1, 'a second command inside the hold-off window must not apply')

    def test_off_is_never_rate_limited(self):
        self.signal('v1 on i=1 d=10 n=2 k=0 m=0')
        self.signal('v1 off')
        self.advance(5.0)
        self.assertFalse(self.filter_state().active, 'stop must always go through')

    def test_duration_expires_and_fades_out(self):
        self.signal('v1 on i=1 d=2 n=2 k=0 m=0')
        self.advance(4.5)
        self.assertFalse(self.filter_state().active)
        self.assertFalse(self.drawn_overlay().shown)

    def test_send_to_target_uses_channel_and_native_signal(self):
        self.host.target('Other', 'Other-Realm', True)
        self.host.slash('send')
        sent = list(self.host.sent().values())
        kinds = [str(entry.kind) for entry in sent]
        self.assertIn('object', kinds)
        self.assertIn('signal', kinds)
        signal = [entry for entry in sent if str(entry.kind) == 'signal'][0]
        self.assertEqual(str(signal.id), 'TTFL')
        self.assertTrue(str(signal.value).startswith('v1 on'))
        self.assertIn('m=', str(signal.value))
        object_message = [entry for entry in sent if str(entry.kind) == 'object'][0]
        self.assertEqual(str(object_message.prefix), 'TTFL')
        self.assertEqual(str(object_message.target), 'Other-Realm')
        self.assertChatContains('已发送')

    def test_ack_clears_pending_notice(self):
        self.host.target('Other', 'Other-Realm', True)
        self.host.slash('send')
        self.host.ack('Other-Realm')
        self.assertChatContains('目标已响应')

    def test_missing_or_self_target_is_handled(self):
        self.host.slash('send')
        self.assertChatContains('请先选中一个玩家')
        self.host.target('Tester', 'Tester-Realm', True, True)
        self.host.slash('send')
        self.assertTrue(self.host.actorCount() >= 1 or self.filter_state().active, 'self-target should apply locally')

    # -- reuse / commands -------------------------------------------------
    def test_reuse_does_not_duplicate_frames_or_listeners(self):
        self.host.slash('on')
        self.advance(0.4)
        frames = self.host.count('frames')
        actors = self.host.actorCount()
        self.host.run(ITEM_CODE)
        self.assertEqual(self.host.count('frames'), frames)
        self.assertEqual(self.host.actorCount(), actors)
        self.assertEqual(self.host.signalCount(), 1)
        self.assertEqual(self.host.prefixCount(), 1)

    def test_ring_pack_centres_the_model(self):
        self.host.slash('on')
        self.advance(0.5)
        actor = self.scene_state().actors[1].actor
        self.assertAlmostEqual(float(actor.x), 0.0, places=3)
        self.assertAlmostEqual(float(actor.y), 0.0, places=3)
        self.assertAlmostEqual(float(actor.z), 0.0, places=3)
        self.assertAlmostEqual(float(actor.scale), 2.0, places=3)

    def test_directional_pack_places_models_around_lower_edges(self):
        self.host.slash('pack 2')
        self.host.slash('on')
        self.advance(0.5)
        actors = list(self.scene_state().actors.values())
        self.assertEqual(len(actors), 4)
        positions = [(float(a.actor.x), float(a.actor.y), float(a.actor.z)) for a in actors]
        self.assertTrue(all(abs(x) > 1 for x, _, _ in positions), 'models must sit away from the camera')
        self.assertTrue(any(y < -1 or y > 1 for _, y, _ in positions), 'left/right slots must offset sideways')
        self.assertTrue(all(abs(float(a.actor.yaw)) < 0.2 for a in actors), 'no Euler placement rotation')
        self.assertEqual(len(set(positions)), len(positions), 'each slot must have its own position')

    def test_switch_mode_while_active(self):
        self.host.slash('on')
        self.advance(0.3)
        self.assertTrue(self.scene_state().active)
        self.host.slash('mode drawn')
        self.advance(0.3)
        self.assertFalse(self.scene_state().active, 'model scene should stop when switching to drawn')
        self.assertTrue(self.filter_state().active)
        self.host.slash('mode model')
        self.advance(0.3)
        self.assertFalse(self.filter_state().active, 'drawn overlay should stop when switching back')
        self.assertTrue(self.scene_state().active)

    def test_pack_command_cycles_models(self):
        self.host.slash('pack 2')
        self.assertEqual(self.state().cfg.pack, 2)
        self.host.slash('on')
        ids = [int(value) for value in self.host.modelIDs().values()]
        self.assertIn(2972530, ids, 'pack 2 is the void-grasp model')

    def test_original_visual_probe_then_fallback(self):
        self.host.slash('mode drawn')
        self.host.installNativeProbe()
        self.host.slash('kit 4321')
        self.host.slash('original on')
        self.host.slash('on')
        native = self.host.native()
        self.assertIsNotNone(native, 'PlaySpellVisualKit should be called when available')
        self.assertEqual(int(native[1]), 4321)
        self.assertFalse(self.filter_state().active, 'native path should not stack the drawn overlay')
        self.host.slash('original off')
        self.host.slash('on')
        self.assertTrue(self.filter_state().active)

    def test_kit_command_persists_to_item_vars(self):
        args = self.state().args
        self.host.slash('kit 777')
        stored = str(args.object.vars['TTFL_CFG'])
        self.assertIn('k=777', stored)

    def test_status_and_reset_commands(self):
        self.host.slash('status')
        self.host.slash('reset')
        config = self.state().cfg
        self.assertEqual(config.intensity, 2)
        self.assertEqual(config.duration, 0)
        self.assertEqual(config.count, 4)
        self.assertEqual(config.mode, 1)
        self.assertChatContains('参数已重置')

    def test_panel_is_registered_for_escape(self):
        special = self.host.host().UISpecialFrames
        names = [str(value) for value in special.values()]
        self.assertIn('TRP3TentacleFilterPanel', names)


if __name__ == '__main__':
    unittest.main(verbosity=2)

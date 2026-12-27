from pathlib import Path
import sys
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'tests/support'))
from item_game_harness import ItemGameHarness
class CubeHarness(ItemGameHarness):
    item_dir='arcane-cube'

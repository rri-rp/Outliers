import copy
import json
import math
from pathlib import Path
import unittest
from mission_preflight import validate


class MissionPreflight(unittest.TestCase):
    def setUp(self):
        self.baseline = json.loads((Path(__file__).resolve().parents[1] / "content/rooms.json").read_text())

    def check(self, update, expected):
        data = copy.deepcopy(self.baseline)
        update(data["rooms"])
        errors, _ = validate(data)
        self.assertTrue(any(expected in e for e in errors), errors)

    def test_baseline(self):
        self.assertEqual(validate(self.baseline)[0], [])

    def test_short_or_untyped_root(self):
        for data in (None, [], {"rooms": [1]}, {"rooms": "entry"}):
            self.assertTrue(validate(data)[0])

    def test_ids_not_display_titles(self):
        self.check(lambda rooms: rooms[0].update(id="clear"), "stable id")

    def test_caps_slots_and_rejects_duplicate_spawns(self):
        self.check(lambda rooms: rooms[0].update(sentries=[[745, 310]]*3), "at most two")
        self.check(lambda rooms: rooms[0].update(sentries=[[745, 310]]*2), "share one coordinate")

    def test_room_coordinates_fail_closed(self):
        self.check(lambda rooms: rooms[1].update(socket=[9999, 330]), "outside")
        self.check(lambda rooms: rooms[1].update(core=[True, 370]), "finite")
        self.check(lambda rooms: rooms[2].update(walk_width=math.inf), "walk_width")

    def test_empty_elimination(self):
        self.check(lambda rooms: rooms[0].update(sentries=[]), "at least one")

    def test_blocked_spawn(self):
        self.check(lambda rooms: rooms[0].update(obstacles=[[150, 330, 90, 115]]), "player spawn")

    def test_divided_room(self):
        self.check(lambda rooms: rooms[1].update(obstacles=[[580, 260, 20, 350]],breakables=[]), "relay socket")

    def test_breakable_divider_can_open_route(self):
        data = copy.deepcopy(self.baseline)
        room = data["rooms"][1]
        room.update(obstacles=[[580,260,20,125], [580,445,20,165]], breakables=[[580,385,20,60,2]])
        errors, info = validate(data)
        self.assertEqual(errors, [])
        self.assertIn("1/1 reachable breakables", info[1])

    def test_invalid_hp(self):
        self.check(lambda rooms: rooms[1].update(breakables=[[550,370,30,30,0]]), "positive integer HP")


if __name__ == "__main__":
    unittest.main()

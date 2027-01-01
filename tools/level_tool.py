"""GLOWMEND level tool — light-beam puzzles.

Run from the project root:   python3 tools/level_tool.py   (add -v to print solutions)
It proves every level is solvable, works out the move goal (the true minimum),
rejects levels that are too easy, and writes data/level_data.gd.

TILES (one character each; rows top = far side of the island)
  #  sky (no tile; light still passes over it)
  .  floor            S  Lumi's start (floor)      P  portal (floor)
  H  hidden shard: a floor tile whose shard only appears once the beam has touched it
  T  tree, R  rock:  block walking AND light
  >  <  ^  v         light source shining in that direction (blocks walking)
  /  \\              mirror (blocks walking). Tap it, from anywhere, to turn it
                     90 degrees (/ <-> \\). Each turn is one move.
  A  B               crystal that stays awake once light reaches it
  a  b               crystal that is only awake while light is on it
  1  2               light bridge: walkable while crystal A/a (1) or B/b (2) is awake
  !  @               stone pillar: rises while crystal A/a (!) or B/b (@) is awake,
                     blocking walking and light; otherwise it's floor
RULES
  Lumi blocks light. The portal opens the moment every crystal is awake at the
  same time, and then stays open. Walk into the open portal to finish.
  Moves = steps + mirror turns.  Stars: finish / moves <= goal / collect the shard.
"""
from collections import deque
import json
import math
import os

DIRS = {">": (1, 0), "<": (-1, 0), "^": (0, -1), "v": (0, 1)}
STEP = [(1, 0), (-1, 0), (0, 1), (0, -1)]
# The exit door has a front: Lumi can only step onto (or off) the exit tile
# through the tile in front of it. "S" faces down the grid (toward the start
# rows), the usual case. The tool picks each level's side (see pick_exit).
EXITS = {"S": (0, 1), "N": (0, -1), "E": (1, 0), "W": (-1, 0)}
FLIP_EXIT = {"E": "W", "W": "E", "S": "S", "N": "N"}

WORLD1 = [
    {"name": "First Light", "tutorial": "beam", "rows": [
        "#P.#",
        "#1A#",
        ">.\\#",
        "#S.#",
    ]},
    {"name": "Sleepy Path", "tutorial": "turn", "rows": [
        "#P.A#",
        "#1###",
        ">..\\.",
        "#S...",
    ]},
    {"name": "Firefly Hollow", "tutorial": "block", "rows": [
        "##P##",
        "##1##",
        ">.SHA",
        "#...#",
    ]},
    {"name": "Mossy Steps", "rows": [
        "A..T..",
        "..PR..",
        "##1###",
        "H.....",
        "/.../.",
        "#\\.S^.",
    ]},
    {"name": "Root Bridge", "rows": [
        "....#",
        "P....",
        "#1###",
        "A../H",
        "/....",
        "#/S/<",
    ]},
    {"name": "Lantern Glade", "rows": [
        "..P.#",
        "....A",
        "##1##",
        "\\\\.H\\",
        ".....",
        "#^..S",
    ]},
    {"name": "Twin Stones", "rows": [
        "#....",
        ".P...",
        "1####",
        "..\\.<",
        "H.\\./",
        "#..SA",
    ]},
    {"name": "Whisper Well", "rows": [
        "..P..A",
        "......",
        "###1##",
        ".\\..H\\",
        "#^.S\\#",
    ]},
    {"name": "Owl's Crossing", "rows": [
        "#...#",
        "P...H",
        "##1##",
        "T\\../",
        "...A/",
        "#^S\\.",
    ]},
    {"name": "Glowcap Grove", "rows": [
        "#...P",
        ".R...",
        "#12##",
        "B.../",
        "A.\\H/",
        "..^S#",
    ]},
    {"name": "Old Oak Gate", "rows": [
        "#P..HR",
        "......",
        "2#1###",
        "A\\..//",
        ">\\S.B#",
    ]},
    {"name": "Heart of the Forest", "rows": [
        "A.P.#",
        "...b.",
        "##2#1",
        "H.../",
        "//./.",
        "#^.S#",
    ]},
]

# Worlds 2-5: picked from tool-generated puzzles, easiest first (see check()).
WORLD2 = [
    {"name": "Glimmer Gate", "rows": [
        "..PH.",
        ".....",
        "##1##",
        ".\\./.",
        ".....",
        "#^SA/",
    ]},
    {"name": "Echo Pool", "rows": [
        "..A..",
        "T...P",
        "###1#",
        ">/...",
        ".\\\\..",
        "\\.HS#",
    ]},
    {"name": "Quartz Steps", "rows": [
        "#...#",
        "P.H..",
        "#1###",
        "/./..",
        "/...<",
        ".SAR#",
    ]},
    {"name": "Lantern Moss", "rows": [
        "#\\...",
        ".P.H.",
        "##1##",
        ".\\./.",
        "....\\",
        "S^.A.",
    ]},
    {"name": "Prism Hollow", "rows": [
        "#.H..T",
        "P....T",
        "###1##",
        "\\././.",
        "#A\\S^#",
    ]},
    {"name": "Dripstone Bend", "rows": [
        ".....R",
        "...P..",
        "#1####",
        ">./\\..",
        "..H./.",
        "SA\\..#",
    ]},
    {"name": "Amethyst Arch", "rows": [
        "#...T",
        "..PH.",
        "1####",
        ".\\/\\.",
        ".....",
        "SA^..",
    ]},
    {"name": "Glowworm Run", "rows": [
        "...T#",
        ".T.P.",
        ".\\.A.",
        "##1##",
        ">\\...",
        "#/H\\S",
    ]},
    {"name": "Mirror Lake", "rows": [
        "...b#",
        ".....",
        ".P.H.",
        "##1##",
        ">/...",
        "A/./S",
    ]},
    {"name": "Shimmer Shelf", "rows": [
        "#.....",
        "..P...",
        "1#####",
        "......",
        "/.H.\\A",
        ">S..\\.",
    ]},
    {"name": "Geode Garden", "rows": [
        "P.H.#",
        ">.\\A.",
        ".....",
        "##1##",
        ".....",
        "#//\\S",
    ]},
    {"name": "Crystal Choir", "rows": [
        "P....",
        ".....",
        "##1##",
        ">\\..A",
        "\\/..\\",
        "#S..H",
    ]},
    {"name": "Deep Spark", "rows": [
        "#..H.",
        "..P..",
        "....R",
        "#1###",
        "\\....",
        "..\\//",
        "#S^A.",
    ]},
    {"name": "Opal Crossing", "rows": [
        "#A.P..",
        ".H.R..",
        "......",
        "###1##",
        ".\\../\\",
        ">...\\.",
        ".T.S.#",
    ]},
    {"name": "Heart of the Caverns", "rows": [
        "#P..R",
        ".R...",
        "##1##",
        "..H..",
        "A/\\.\\",
        "#/.S<",
    ]},
]

WORLD3 = [
    {"name": "Sunken Steps", "rows": [
        "#A..R.",
        "P.....",
        "##1###",
        "././/.",
        ".R....",
        "#\\.^HS",
    ]},
    {"name": "Broken Arch", "rows": [
        ".....#",
        "...P..",
        "12####",
        "B..\\.A",
        ">.\\/..",
        "...H.T",
        "S.^..#",
    ]},
    {"name": "Ivy Courtyard", "rows": [
        "..P!.",
        ".....",
        "###1#",
        "\\....",
        "A/H..",
        "\\/..<",
        "#..S#",
    ]},
    {"name": "Sundial Square", "rows": [
        "#A...#",
        ".....P",
        "##1###",
        "......",
        "/H..\\<",
        "./.S/\\",
    ]},
    {"name": "Moss Throne", "rows": [
        "....A.",
        "P.....",
        "###2#1",
        "../...",
        "B\\H.\\\\",
        ".^R.S#",
    ]},
    {"name": "Old Aqueduct", "rows": [
        "..R.R#",
        ".../.A",
        ".b..P.",
        "###21#",
        "./\\/..",
        ".!.H./",
        "S.^..#",
    ]},
    {"name": "Fallen Pillars", "rows": [
        "#\\.P<",
        ".H...",
        ">..B.",
        "1#2##",
        "....T",
        "/\\...",
        "\\S.A#",
    ]},
    {"name": "Lantern Hall", "rows": [
        "#A..P.",
        "......",
        "1#2###",
        ".\\..\\R",
        "B\\H\\..",
        "#..S^.",
    ]},
    {"name": "Golden Stair", "rows": [
        "#.....",
        "..B..P",
        "......",
        "###1##",
        "./H..\\",
        ".A//..",
        "..^^S.",
    ]},
    {"name": "Whispering Vault", "rows": [
        "#.A..",
        "....P",
        "/....",
        "#1###",
        "\\.//.",
        ".....",
        "#SH^#",
    ]},
    {"name": "Kings' Bridge", "rows": [
        "#TP..",
        ".....",
        "#1###",
        "\\.\\\\.",
        ".....",
        "/A.H\\",
        "#.^S#",
    ]},
    {"name": "Starlit Gallery", "rows": [
        ".....",
        ".....",
        ".P.H.",
        "1####",
        ".....",
        ".A./<",
        "S/.\\#",
    ]},
    {"name": "Hidden Library", "rows": [
        "....#",
        ".H..P",
        "##1##",
        ".\\.\\.",
        "A\\./<",
        "#T..S",
    ]},
    {"name": "Bell Tower", "rows": [
        ".R/P.",
        ">.b..",
        "##2#1",
        "A/./.",
        ">\\.H.",
        "..S.#",
    ]},
    {"name": "Heart of the Ruins", "rows": [
        "#..B<",
        "A...P",
        ".....",
        "#2##1",
        "//...",
        ".\\..<",
        "SH.\\#",
    ]},
]

WORLD4 = [
    {"name": "Cloud Dock", "rows": [
        "..P..#",
        "...A.T",
        "#1####",
        "T.....",
        "!H.//.",
        "#/S\\^#",
    ]},
    {"name": "Breeze Path", "rows": [
        "#..R.#",
        "...P..",
        "#1####",
        "....T.",
        "/.....",
        "\\bH./A",
        ">.S.\\.",
    ]},
    {"name": "Kite Hill", "rows": [
        "#...R#",
        "RP....",
        "#1####",
        ">../..",
        "/.....",
        "..H//.",
        "#.S.A.",
    ]},
    {"name": "Rainbow Ledge", "rows": [
        "...\\.",
        ".....",
        "P....",
        "##1##",
        ">.../",
        ".A.H\\",
        "#S./#",
    ]},
    {"name": "Feather Isle", "rows": [
        "#.B...",
        "...H.P",
        "2#1###",
        "/\\...<",
        "A\\./..",
        "#.^.S.",
    ]},
    {"name": "Sky Garden", "rows": [
        "#.....",
        ".P....",
        "1##2##",
        "....\\<",
        "...A.<",
        "b.H.\\/",
        "#.S.\\#",
    ]},
    {"name": "Windmill Rise", "rows": [
        ".....#",
        "...R.P",
        "##1###",
        ".\\./..",
        "\\..\\.<",
        "A/..H.",
        "#RS..#",
    ]},
    {"name": "Drifting Steps", "rows": [
        "#..P..",
        "......",
        "####1#",
        "...\\.A",
        ".../.<",
        "/.....",
        "#HS\\R#",
    ]},
    {"name": "Sunrise Pier", "rows": [
        "#..b#",
        ".....",
        ">../P",
        "##12#",
        ".\\.H.",
        "#./AS",
    ]},
    {"name": "Airship Yard", "rows": [
        "#.....",
        ".....P",
        "2##1##",
        "..\\B..",
        "AH././",
        "S.^^.#",
    ]},
    {"name": "Lighthouse Rock", "rows": [
        ".....#",
        ".AR.P.",
        "......",
        "####1#",
        "\\....<",
        ".H.../",
        "/\\S.T#",
    ]},
    {"name": "Comet Trail", "rows": [
        "....A.",
        "...B..",
        "..P.H.",
        "#2#1##",
        ".@....",
        "...\\.<",
        "#^S\\\\/",
    ]},
    {"name": "Gull's Lookout", "rows": [
        "#....#",
        ".T..P<",
        "####21",
        "\\..../",
        "...b..",
        ">../..",
        "ASH/.R",
    ]},
    {"name": "Floating Market", "rows": [
        ".....B",
        "......",
        "P.....",
        "1##2##",
        "A.\\..\\",
        "..../.",
        "#S^..H",
    ]},
    {"name": "High Meadow", "rows": [
        "#...A",
        "P....",
        "#1###",
        ">..\\.",
        "..\\\\.",
        "H././",
        "#..S#",
    ]},
    {"name": "Storm's Edge", "rows": [
        "...P.#",
        "......",
        "####1#",
        "......",
        "A\\.B/.",
        ".\\H./.",
        "#S..^#",
    ]},
    {"name": "Aurora Deck", "rows": [
        "..b.#",
        "..\\.<",
        "...P\\",
        "2###1",
        "..A..",
        "...\\<",
        "./SH#",
    ]},
    {"name": "Heart of the Sky", "rows": [
        "B....#",
        "..!...",
        "H...P.",
        "###1##",
        "./....",
        "/..\\.A",
        "#.^^S#",
    ]},
]

WORLD5 = [
    {"name": "First Star", "rows": [
        ">.\\.A#",
        "P.....",
        "##1##2",
        "....H.",
        "/.../<",
        "...\\b.",
        "S....#",
    ]},
    {"name": "Moonlit Path", "rows": [
        "#.....",
        "..P...",
        "###21#",
        ".\\.@.<",
        ".H....",
        "A/..\\B",
        "...S^.",
    ]},
    {"name": "Owl Lantern", "rows": [
        ".!...#",
        ">....P",
        ".....H",
        "#1##2#",
        ">../..",
        "/B.\\./",
        "....SA",
    ]},
    {"name": "Silver Brook", "rows": [
        "..R..#",
        ".P...A",
        "#1####",
        "...\\.\\",
        "..\\...",
        "......",
        "#S.^/H",
    ]},
    {"name": "Shadow Glade", "rows": [
        "..P..",
        ".....",
        "####1",
        ".b...",
        ".\\..<",
        "\\H...",
        ".\\SA#",
    ]},
    {"name": "Firefly Maze", "rows": [
        "#R..T.",
        ".AP.\\.",
        "##1###",
        "H/..\\.",
        "......",
        "../.\\b",
        "#^...S",
    ]},
    {"name": "Dream Bridge", "rows": [
        "#...<",
        "..AP!",
        "2##1#",
        ".....",
        ".\\//.",
        "..H./",
        "#SB^#",
    ]},
    {"name": "Lullaby Hill", "rows": [
        "#R\\bP#",
        ".....R",
        "#2#1##",
        ">./..\\",
        "..H...",
        "#SA...",
    ]},
    {"name": "Midnight Garden", "rows": [
        "#@P..<",
        ".A..B.",
        "###1#2",
        ">/..H.",
        "./..\\.",
        "#/..S#",
    ]},
    {"name": "Comet Well", "rows": [
        ".....P",
        "......",
        "......",
        "##1##2",
        ".H..\\<",
        "\\\\./..",
        "#BS^A#",
    ]},
    {"name": "Starfall Steps", "rows": [
        "..H.#",
        "P!.A.",
        "##1##",
        ">..\\\\",
        "\\.//.",
        "#Sb..",
    ]},
    {"name": "Moon Gate", "rows": [
        "..A.P#",
        "......",
        "1####2",
        "..//BH",
        ">....\\",
        "#.S\\./",
    ]},
    {"name": "Twilight Tower", "rows": [
        "#.....",
        ".H..P.",
        "1##2##",
        ">\\R...",
        "/...B.",
        "./A./<",
        "#@/.S#",
    ]},
    {"name": "Night Bloom", "rows": [
        "#P.\\Hb",
        "..R...",
        "....T.",
        "#1####",
        "...\\.<",
        "\\S.A^/",
    ]},
    {"name": "Silent Lake", "rows": [
        "....A#",
        "...P.T",
        "1#####",
        "....\\<",
        "..BH\\\\",
        ".S./..",
    ]},
    {"name": "Constellation", "rows": [
        "..H...",
        "..../.",
        ".....P",
        "1#####",
        ".....!",
        "..\\/..",
        "S.A^.#",
    ]},
    {"name": "Dark Crossing", "rows": [
        "....#",
        "P....",
        "####1",
        "\\....",
        "H.//.",
        ".../A",
        "#S^.!",
    ]},
    {"name": "Last Ember", "rows": [
        "..P..#",
        "......",
        "2####1",
        ".A.\\..",
        "\\.\\..<",
        "B.\\../",
        ".@.^SH",
    ]},
    {"name": "Dawn's Doorway", "rows": [
        "....R!",
        "P.R...",
        "###1##",
        ".H../.",
        ".\\../.",
        "/./.A.",
        "#^...S",
    ]},
    {"name": "Heart of the Night", "rows": [
        "bP..#",
        "HT.A.",
        "....T",
        "#1###",
        "....\\",
        "//./.",
        "#^.S@",
    ]},
]


class Level:
    def __init__(self, data):
        self.data = data
        rows = data["rows"]
        self.h = len(rows)
        self.w = max(len(r) for r in rows)
        self.grid = [list(r.ljust(self.w, "#")) for r in rows]
        self.mirrors = []          # (x, y)
        self.mirror0 = 0           # bitmask: 1 = "\\"
        self.crystals = {}         # (x, y) -> letter
        self.sources = []          # (x, y, dx, dy)
        self.start = self.portal = self.shard = None
        for y in range(self.h):
            for x in range(self.w):
                c = self.grid[y][x]
                if c in "/\\":
                    if c == "\\":
                        self.mirror0 |= 1 << len(self.mirrors)
                    self.mirrors.append((x, y))
                elif c in "AaBb":
                    self.crystals[(x, y)] = c
                elif c in DIRS:
                    self.sources.append((x, y) + DIRS[c])
                elif c == "S":
                    self.start = (x, y)
                elif c == "P":
                    self.portal = (x, y)
                elif c == "H":
                    self.shard = (x, y)
        self.mirror_index = {p: i for i, p in enumerate(self.mirrors)}
        assert self.start and self.portal, data["name"]
        e = data.get("exit")   # None = any side (only used to find the natural side)
        self.front = None if e is None else (self.portal[0] + EXITS[e][0], self.portal[1] + EXITS[e][1])
        assert self.crystals, data["name"] + ": needs a crystal"

    def tile(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.grid[y][x]
        return None

    @staticmethod
    def group(c):
        return 1 if c in "Aa1!" else 2

    # --- light -------------------------------------------------------------
    def trace(self, pos, mirrors, awake_groups):
        """Returns (lit crystal positions, cells the beam crossed)."""
        lit, seen, cells = set(), set(), set()
        for sx, sy, dx, dy in self.sources:
            x, y = sx, sy
            for _ in range(200):
                x, y = x + dx, y + dy
                t = self.tile(x, y)
                if t is None or (x, y, dx, dy) in seen:
                    break
                seen.add((x, y, dx, dy))
                if (x, y) == pos:
                    break
                if t in "TR<>^v":
                    break
                if (t == "!" and 1 in awake_groups) or (t == "@" and 2 in awake_groups):
                    break
                cells.add((x, y))
                if t in "AaBb":
                    lit.add((x, y))
                    break
                if (x, y) in self.mirror_index:
                    back = mirrors >> self.mirror_index[(x, y)] & 1
                    dx, dy = (dy, dx) if back else (-dy, -dx)
        return lit, cells

    def settle(self, pos, mirrors, latched):
        """Crystal states after light settles (pillars depend on crystals and vice versa)."""
        latched = frozenset(latched)
        awake_groups = {self.group(self.crystals[p]) for p in latched}
        awake, cells = set(latched), set()
        for _ in range(4):
            lit, cells = self.trace(pos, mirrors, awake_groups)
            new_latched = latched | {p for p in lit if self.crystals[p] in "AB"}
            awake = set(new_latched) | {p for p in lit if self.crystals[p] in "ab"}
            groups = {self.group(self.crystals[p]) for p in awake}
            stable = groups == awake_groups and new_latched == latched
            awake_groups, latched = groups, frozenset(new_latched)
            if stable:
                break
        return latched, awake, awake_groups, cells

    def walkable(self, x, y, groups):
        t = self.tile(x, y)
        if t is None:
            return False
        if t in ".SPH":
            return True
        if t == "1":
            return 1 in groups
        if t == "2":
            return 2 in groups
        if t == "!":
            return 1 not in groups
        if t == "@":
            return 2 not in groups
        return False

    def can_step(self, a, b, groups):
        """A walk from a to b (neighbours). The exit is entered and left only
        through its front tile."""
        if not self.walkable(b[0], b[1], groups):
            return False
        if self.front is not None:
            if b == self.portal and a != self.front:
                return False
            if a == self.portal and b != self.front:
                return False
        return True

    def actions(self, pos, mir, groups, adjacent_rule=False):
        out = []
        for dx, dy in STEP:
            n = (pos[0] + dx, pos[1] + dy)
            if self.can_step(pos, n, groups):
                out.append((n, mir, ("walk", n)))
        for i, (mx, my) in enumerate(self.mirrors):
            if not adjacent_rule or abs(mx - pos[0]) + abs(my - pos[1]) == 1:
                out.append((pos, mir ^ (1 << i), ("turn", (mx, my))))
        return out

    # --- solver ------------------------------------------------------------
    def solve(self, adjacent_rule=False):
        """BFS over (pos, mirrors, latched, portal_open). Returns (moves, plan) or (None, None)."""
        latched, awake, _, _ = self.settle(self.start, self.mirror0, frozenset())
        s0 = (self.start, self.mirror0, latched, len(awake) == len(self.crystals))
        prev = {s0: None}
        q = deque([s0])
        while q:
            s = q.popleft()
            pos, mir, lat, opened = s
            if opened and pos == self.portal:
                plan = []
                while prev[s]:
                    s, act = prev[s]
                    plan.append(act)
                return len(plan), plan[::-1]
            _, _, groups, _ = self.settle(pos, mir, lat)
            for npos, nmir, act in self.actions(pos, mir, groups, adjacent_rule):
                lat2, awake2, _, _ = self.settle(npos, nmir, lat)
                ns = (npos, nmir, lat2, opened or len(awake2) == len(self.crystals))
                if ns not in prev:
                    prev[ns] = (s, act)
                    q.append(ns)
        return None, None

    def shard_reachable(self):
        """Can the shard be revealed (beam touches it) and then collected?"""
        if not self.shard:
            return True
        latched, _, _, cells = self.settle(self.start, self.mirror0, frozenset())
        s0 = (self.start, self.mirror0, latched, self.shard in cells)
        seen = {s0}
        q = deque([s0])
        while q:
            pos, mir, lat, revealed = q.popleft()
            if revealed and pos == self.shard:
                return True
            _, _, groups, _ = self.settle(pos, mir, lat)
            for npos, nmir, _ in self.actions(pos, mir, groups):
                lat2, _, _, cells2 = self.settle(npos, nmir, lat)
                ns = (npos, nmir, lat2, revealed or self.shard in cells2)
                if ns not in seen:
                    seen.add(ns)
                    q.append(ns)
        return False

    def shard_moves(self):
        """Fewest moves to finish the level WITH the shard (None if impossible)."""
        if not self.shard:
            return None
        latched, awake, _, cells = self.settle(self.start, self.mirror0, frozenset())
        s0 = (self.start, self.mirror0, latched, len(awake) == len(self.crystals),
              self.shard in cells, False)
        dist = {s0: 0}
        q = deque([s0])
        while q:
            s = q.popleft()
            pos, mir, lat, opened, revealed, got = s
            if opened and got and pos == self.portal:
                return dist[s]
            _, _, groups, _ = self.settle(pos, mir, lat)
            for npos, nmir, _ in self.actions(pos, mir, groups):
                lat2, awake2, _, cells2 = self.settle(npos, nmir, lat)
                rev2 = revealed or self.shard in cells2
                ns = (npos, nmir, lat2, opened or len(awake2) == len(self.crystals),
                      rev2, got or (rev2 and npos == self.shard))
                if ns not in dist:
                    dist[ns] = dist[s] + 1
                    q.append(ns)
        return None


def mirror_rows(rows):
    swap = {"/": "\\", "\\": "/", ">": "<", "<": ">"}
    return ["".join(swap.get(c, c) for c in r[::-1]) for r in rows]


def check(lv, index, world=1):
    L = Level(lv)
    par, plan = L.solve()
    if par is None:
        return None, "UNSOLVABLE"
    turns = sum(1 for a in plan if a[0] == "turn")
    free, _ = L.solve(adjacent_rule=False)
    used = {a[1] for a in plan if a[0] == "turn"}
    decoys = len(L.mirrors) - len(used)
    info = dict(par=par, turns=turns, free=free, decoys=decoys, mirrors=len(L.mirrors),
                crystals=len(L.crystals), shard=L.shard_reachable(), plan=plan)
    problems = []
    if not info["shard"]:
        problems.append("shard can't be collected")
    if L.shard:
        lit0 = L.settle(L.start, L.mirror0, frozenset())[3]
        if L.shard in lit0:
            problems.append("shard is visible from the start")
        info["shard_moves"] = L.shard_moves()
    if lv.get("tutorial") and world != 1:
        problems.append("tutorials belong in World 1 only")
    if not lv.get("tutorial"):
        if turns < 2:
            problems.append("too easy: fewer than 2 mirror turns")
        want = 6
        if par < want:
            problems.append(f"too easy: {par} moves (want >= {want})")
        if par > 20:
            problems.append(f"too long: {par} moves (keep it under 20)")
        if decoys == 0 and (index >= 4 or world > 1):
            problems.append("no decoy mirror")
    mirror = Level(dict(lv, rows=mirror_rows(lv["rows"]), exit=FLIP_EXIT[lv["exit"]] if lv.get("exit") else None))
    mpar, _ = mirror.solve()
    if mpar != par:
        problems.append(f"mirrored version differs ({mpar})")
    # Light: twice the best route (Undo gives light back), and always enough to
    # fetch the shard on the same run.
    light = 2 * par
    if info.get("shard_moves"):
        light = max(light, info["shard_moves"] + 4)
    info["light"] = light
    return info, "; ".join(problems)


# Move goal (the 2nd star). It starts from the longer of the best route and
# the best route WITH the hidden coin, so all three stars can be earned in one
# run, then adds spare moves that shrink as the worlds get harder.
def spare_for(par, world, index):
    """Spare moves over the best route, growing with the level's size: short
    levels forgive 2 slips, medium 3, long ones 4. The first three levels of
    World 1 teach the game, so they allow one more."""
    spare = 2 if par <= 6 else 3 if par <= 12 else 4
    if world == 1 and index < 3:
        spare += 1
    return spare


def goal_for(info, world, index):
    """The move goal is the best route plus a few spare moves. It no longer
    includes the coin's detour: stars are kept between attempts, so the goal
    star and the coin star can be won on different tries."""
    par = info["par"]
    return par + spare_for(par, world, index)


def pick_exit(lv, index, world):
    """Which side the exit door faces. First choice: the side Lumi naturally
    arrives from on the best route, so the move goal stays the same; then
    S, E, W, N. Only sides with a tile in front are tried."""
    free = Level(dict(lv, exit=None))
    par, plan = free.solve()
    order = []
    if plan:
        walks = [a[1] for a in plan if a[0] == "walk"]
        before = walks[-2] if len(walks) >= 2 else free.start
        d = (before[0] - free.portal[0], before[1] - free.portal[1])
        order += [k for k, v in EXITS.items() if v == d]
    order += [k for k in "SEWN" if k not in order]
    fallback = None
    for k in order:
        fx, fy = free.portal[0] + EXITS[k][0], free.portal[1] + EXITS[k][1]
        if free.tile(fx, fy) in (None, "#", ""):
            continue
        info, problems = check(dict(lv, exit=k), index, world)
        if info is None or problems:
            continue
        if info["par"] == par:
            return k
        fallback = fallback or k
    return fallback or order[0]


def write_gd(worlds, path):
    out = ["class_name LevelData", "extends RefCounted",
           "## GENERATED by tools/level_tool.py: edit the levels there and re-run it.",
           "## Every level is proven solvable; \"goal\" is the move goal for the 2nd star (the best",
           "## route, with the hidden coin if there is one, plus spare moves per world) and",
           "## \"light\" the moves the player gets (see check() in the tool).", ""]
    for w in sorted(worlds):
        out.append(f"const WORLD_{w}: Array[Dictionary] = [")
        for lv in worlds[w]:
            entry = {"name": lv["name"], "tutorial": lv.get("tutorial", ""), "goal": lv["goal"],
                     "light": lv["light"], "mirrors": lv["mirrors"], "crystals": lv["crystals"],
                     "exit": lv["exit"], "rows": lv["rows"]}
            out.append("\t" + json.dumps(entry, ensure_ascii=False) + ",")
        out.append("]")
        out.append("")
    out.append("const WORLDS := {" + ", ".join(f"{w}: WORLD_{w}" for w in sorted(worlds)) + "}")
    out.append('''

## Level layout for any world (a copy, safe to change).
static func get_level(world: int, level: int) -> Dictionary:
	var list: Array = WORLDS.get(world, WORLD_1)
	return (list[clampi(level - 1, 0, list.size() - 1)] as Dictionary).duplicate(true)


static func level_count(world: int) -> int:
	return (WORLDS.get(world, []) as Array).size()


## Flips a layout left-right (mirrors and light sources flip with it).
static func mirror_rows(rows: Array) -> Array:
	var swap := {"/": "\\\\", "\\\\": "/", ">": "<", "<": ">"}
	var out: Array = []
	for r in rows:
		var s := String(r).reverse()
		var flipped := ""
		for ch in s:
			flipped += String(swap.get(ch, ch))
		out.append(flipped)
	return out


## 1 star for finishing, +1 for meeting the move goal, +1 for the hidden shard
## (pass shard = true for a level that has none). The game saves the goal and
## shard separately, so they can be earned on different attempts.
static func stars_for(moves: int, goal: int, shard: bool) -> int:
	return 1 + (1 if moves <= goal else 0) + (1 if shard else 0)
''')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write("\n".join(out))


WORLDS = {1: WORLD1, 2: WORLD2, 3: WORLD3, 4: WORLD4, 5: WORLD5}


if __name__ == "__main__":
    import sys
    ok = True
    for w, levels in WORLDS.items():
        print(f"--- World {w}: {len(levels)} levels")
        for i, lv in enumerate(levels):
            lv.setdefault("exit", pick_exit(lv, i, w))
            info, problems = check(lv, i, w)
            if info is None:
                print(f"{lv['name']:22s} {problems}")
                ok = False
                continue
            goal = goal_for(info, w, i)
            lv.update(goal=goal, light=max(info["light"], goal + 4), mirrors=info["mirrors"], crystals=info["crystals"])
            flag = f"  !! {problems}" if problems else ""
            print(f"{lv['name']:22s} best {info['par']:3d}  goal {goal:3d}  light {lv['light']:3d}  turns {info['turns']}  "
                  f"free {info['free']}  mirrors {info['mirrors']} decoys {info['decoys']}  "
                  f"crystals {info['crystals']}  shard {info.get('shard_moves', '-')}  exit {lv['exit']}{flag}")
            if "-v" in sys.argv:
                print("   ", " ".join(("T" if a[0] == "turn" else "") + f"{a[1][0]},{a[1][1]}" for a in info["plan"]))
            if problems:
                ok = False
    if ok:
        root = os.path.join(os.path.dirname(__file__), "..")
        write_gd(WORLDS, os.path.join(root, "data", "level_data.gd"))
        print("wrote data/level_data.gd")
    else:
        print("not written: fix the problems above")

local bc = require("blunkychunks")
local board = require("board")
local sim = require("sim")
local controls = require("controls")
local A = require("tests.assert")

local record T
end

local function fresh(): sim.State
   return sim.new(board.new(6, 5), 6, bc.seeded_random(3))
end

function T.a_human_seat_aims_a_legal_shot_on_its_heading()
   local s = fresh()
   for p = 1, 3 do
      local seat = controls.human(s, p, "keys")
      local shot = controls.shot(s, seat)
      A.truthy(shot, "aimed")
      A.eq(shot.player, p, "for its player")
      A.eq(shot.slot, 1, "from the first slot")
      A.truthy(sim.legal(s, p, shot.cells), "legal")
      A.eq(shot.heading, controls.heading(seat), "along its heading")
      A.truthy(sim.can_head(p, shot.heading), "one of the player's")
   end
end

function T.sliding_moves_along_the_wall_and_stops_at_its_ends()
   local s = fresh()
   local seat = controls.human(s, 1, "keys")
   local aim = seat.aim
   A.truthy(#aim.spots > 1, "room to slide")
   for _ = 1, #aim.spots do controls.act(s, seat, "left") end
   A.eq(aim.pick, 1, "at one end")
   controls.act(s, seat, "right")
   A.eq(aim.pick, 2, "one step along")
   A.truthy(sim.legal(s, 1, controls.shot(s, seat).cells), "still legal")
   for _ = 1, #aim.spots do controls.act(s, seat, "right") end
   A.eq(aim.pick, #aim.spots, "at the other end")
end

function T.a_human_never_aims_friendly_fire()
   local s = fresh()
   for p = 1, 3 do
      local seat = controls.human(s, p, "keys")
      local aim = seat.aim
      for turn = 0, 5 do
         aim.turn = turn
         controls.update(s, seat)
         for i = 1, #aim.spots do
            while aim.pick < i do controls.act(s, seat, "right") end
            for _ = 1, 4 do
               A.eq(sim.friendly(s, p, aim.cells, controls.heading(seat)), false, "not friendly")
               A.truthy(aim.ghost.look ~= "friendly", "nor its ghost")
               controls.act(s, seat, "heading_next")
            end
         end
         for _ = 1, #aim.spots do controls.act(s, seat, "left") end
      end
   end
end

function T.a_heading_set_aside_for_friendly_fire_comes_back()
   local s = fresh()
   local seat = controls.human(s, 1, "keys")
   local aim = seat.aim
   local function bad(n: integer): boolean
      return sim.friendly(s, 1, aim.cells, board.HEADINGS[1][n])
   end
   -- Find a side heading that is fine at one end of the wall but friendly
   -- somewhere along it.
   for _ = 1, #aim.spots do controls.act(s, seat, "left") end
   for _, n in ipairs({ 1, 3 }) do
      if not bad(n) then
         while aim.heading ~= n do controls.act(s, seat, "heading_next") end
         local start = aim.pick
         while aim.pick < #aim.spots do
            controls.act(s, seat, "right")
            if aim.prefer == n and aim.heading ~= n then
               A.eq(bad(n), true, "set aside only when friendly")
               while aim.pick > start do controls.act(s, seat, "left") end
               A.eq(aim.heading, n, "back on it at the start")
               return
            end
         end
      end
   end
   A.truthy(false, "no spot where a side heading is friendly")
end

function T.actions_pick_turn_and_head()
   local s = fresh()
   local seat = controls.human(s, 2, "pad")
   A.truthy(controls.act(s, seat, "slot3"), "slot3 handled")
   A.eq(seat.aim.slot, 3, "picked slot 3")
   controls.act(s, seat, "turn_ccw")
   A.eq(seat.aim.turn, 1, "turned counterclockwise")
   controls.act(s, seat, "turn_cw")
   controls.act(s, seat, "turn_cw")
   A.eq(seat.aim.turn, 5, "and back round clockwise")
   local first = seat.aim.heading
   for _ = 1, 3 do controls.act(s, seat, "heading_next") end
   A.eq(seat.aim.heading, first, "three headings round")
   controls.act(s, seat, "heading_next")
   controls.act(s, seat, "heading_prev")
   A.eq(seat.aim.heading, first, "prev undoes next")
   A.eq(controls.act(s, seat, "fire"), false, "fire is the game's")
end

function T.the_queue_cycles_round_the_bank()
   local s = fresh()
   local seat = controls.human(s, 1, "pad")
   A.truthy(controls.act(s, seat, "slot_next"), "slot_next handled")
   A.eq(seat.aim.slot, 2, "right takes the next")
   controls.act(s, seat, "slot_next")
   controls.act(s, seat, "slot_next")
   A.eq(seat.aim.slot, 1, "and wraps round")
   controls.act(s, seat, "slot_prev")
   A.eq(seat.aim.slot, sim.BANK, "left wraps back")
end

function T.out_players_ignore_actions()
   local s = fresh()
   local seat = controls.human(s, 1, "keys")
   s.players[1].alive = false
   A.eq(controls.act(s, seat, "slot2"), false, "not handled")
   A.eq(seat.aim.slot, 1, "aim unchanged")
end

function T.a_bot_seat_plans_and_replans_after_firing()
   local s = fresh()
   local seat = controls.bot(s, 3)
   A.truthy(seat.plan, "planned")
   local shot = controls.shot(s, seat)
   A.truthy(sim.legal(s, 3, shot.cells), "fires a legal shot")
   local r = sim.lock_in(s, 3, shot)
   controls.fired(s, seat, r)
   A.truthy(seat.plan and seat.plan ~= shot, "plans the next one")
   A.eq(seat.aim, nil, "no aim of its own")
end

function T.a_greedyclear_bot_seat_keeps_its_brain()
   local s = fresh()
   local seat = controls.bot(s, 2, "greedyclear")
   A.eq(seat.brain, "greedyclear", "greedyclear")
   A.truthy(sim.legal(s, 2, controls.shot(s, seat).cells), "fires a legal shot")
   A.eq(controls.bot(s, 1).brain, "random", "random by default")
end

function T.a_human_aims_the_next_chunk_from_where_the_last_fired()
   local s = fresh()
   local seat = controls.human(s, 1, "keys")
   controls.act(s, seat, "right")
   local shot = controls.shot(s, seat)
   local r = sim.lock_in(s, 1, shot)
   controls.fired(s, seat, r)
   controls.update(s, seat)
   A.truthy(controls.shot(s, seat), "aiming again")
end

function T.keys_and_buttons_map_to_the_same_actions()
   A.eq(controls.key_action("z"), controls.button_action("leftshoulder"), "queue left")
   A.eq(controls.key_action("c"), controls.button_action("rightshoulder"), "queue right")
   A.eq(controls.key_action("left"), controls.button_action("dpleft"), "slide")
   A.eq(controls.key_action("space"), controls.button_action("a"), "fire")
   A.eq(controls.key_action("r"), nil, "R is the game's")
   A.eq(controls.button_action("start"), "join", "Start joins")
end

function T.held_slides_and_turns_repeat_until_let_go()
   local s = fresh()
   local seat = controls.human(s, 2, "pad")
   controls.hold(seat, "turn_cw")
   controls.hold(seat, "heading_next")
   A.eq(#controls.repeats(seat, 0.2), 0, "a wait before repeating")
   local r = controls.repeats(seat, 0.1)
   A.eq(#r, 1, "then one repeat")
   A.eq(r[1], "turn_cw", "of the turn, not the heading")
   A.eq(#controls.repeats(seat, 0.33), 4, "then steadily")
   controls.release(seat, "turn_cw")
   A.eq(#controls.repeats(seat, 1), 0, "until let go")
end

function T.the_stick_acts_once_per_push_then_repeats_while_held()
   local s = fresh()
   local seat = controls.human(s, 2, "pad")
   A.eq(controls.axis_action(seat, "leftx", 0.2), nil, "a nudge is nothing")
   A.eq(controls.axis_action(seat, "leftx", -0.8), "left", "a push left")
   A.eq(controls.axis_action(seat, "leftx", -1.0), nil, "held, no second push")
   A.eq(controls.repeats(seat, 0.3)[1], "left", "but held over, it repeats")
   A.eq(controls.axis_action(seat, "leftx", -0.4), nil, "easing off isn't letting go")
   A.eq(controls.axis_action(seat, "leftx", 0.0), nil, "let go")
   A.eq(#controls.repeats(seat, 1), 0, "and the repeats stop")
   A.eq(controls.axis_action(seat, "leftx", 0.9), "right", "a push right")
   A.eq(controls.axis_action(seat, "lefty", -0.9), "heading_next", "up")
   A.eq(controls.axis_action(seat, "triggerleft", 1.0), nil, "triggers do nothing")
end

--- Move the left stick to (x, y) in small steps, as a real one moves, and
--- collect what it asked for.
local function move(s: sim.State, seat: controls.Seat, x: number, y: number): controls.Action
   local f = seat.flick
   local x0, y0 = f.x, f.y
   local out: controls.Action
   for i = 1, 20 do
      out = controls.flick_action(s, seat, "leftx", x0 + (x - x0) * i / 20) or out
      out = controls.flick_action(s, seat, "lefty", y0 + (y - y0) * i / 20) or out
   end
   return out
end

--- Push player p's left stick out to `r` (from the middle), `off` degrees
--- clockwise as seen from the way their corner points as drawn.
local function point(s: sim.State, seat: controls.Seat, off: number, r?: number): controls.Action
   r = r or 1
   local t = math.rad(60 * board.PLAYERS[seat.player].corner - 30 + off)
   move(s, seat, 0, 0)
   return move(s, seat, r * math.cos(t), r * math.sin(t))
end

local function let_go(s: sim.State, seat: controls.Seat): controls.Action
   return move(s, seat, 0, 0)
end

--- Swing player p's pushed-out left stick round the rim from `from` to `to`
--- degrees off their corner, a few degrees at a time.
local function swing(s: sim.State, seat: controls.Seat, from: number, to: number): controls.Action
   local c = 60 * board.PLAYERS[seat.player].corner - 30
   local step = to > from and 5 or -5
   local out: controls.Action
   for off = from + step, to, step do
      out = move(s, seat, math.cos(math.rad(c + off)), math.sin(math.rad(c + off))) or out
   end
   return out
end

--- Degrees clockwise as seen from player p's corner to the aim's centroid,
--- as drawn (a twelfth of a turn anticlockwise from board space).
local function drawn_off(s: sim.State, seat: controls.Seat): number
   local x, y = 0.0, 0.0
   for _, t in ipairs(seat.aim.cells) do
      local c = board.centroid(s.board.a[t.i], s.board.b[t.i], 1)
      x, y = x + c.x, y + c.y
   end
   local deg = math.deg(math.atan(y / x)) + (x < 0 and 180 or 0) - 30
   return (deg - (60 * board.PLAYERS[seat.player].corner - 30) + 180) % 360 - 180
end

function T.the_left_stick_places_the_chunk_round_the_home()
   local s = fresh()
   for p = 1, 3 do
      local seat = controls.human(s, p, "pad")
      local aim = seat.aim
      A.truthy(#aim.spots > 2, "room to place")
      A.eq(point(s, seat, 0), nil, "pointing at the home doesn't fire")
      A.eq(swing(s, seat, 0, 90), nil, "nor does swinging round it")
      A.eq(aim.pick, 1, "fully clockwise: the back wall's start")
      local start = drawn_off(s, seat)
      A.truthy(start > 0, "which is clockwise of the corner as drawn")
      swing(s, seat, 90, -90)
      A.eq(aim.pick, #aim.spots, "fully anticlockwise: its end")
      A.truthy(drawn_off(s, seat) < 0, "anticlockwise of the corner")
      point(s, seat, 0)
      A.eq(aim.pick, (#aim.spots + 1) // 2 + (#aim.spots % 2 == 0 and 1 or 0), "straight at the corner: the middle")
      local t = math.rad(60 * board.PLAYERS[p].corner - 30)
      move(s, seat, 0.45 * math.cos(t), 0.45 * math.sin(t))
      A.eq(aim.pick, (#aim.spots + 1) // 2 + (#aim.spots % 2 == 0 and 1 or 0), "eased off, nothing changes")
      point(s, seat, 90)
      local held = aim.pick
      A.eq(let_go(s, seat), nil, "letting go from the home isn't a flick")
      A.eq(aim.pick, held, "and the chunk stays put")
      A.eq(aim.along, nil, "no longer following the stick")
      A.truthy(sim.legal(s, p, controls.shot(s, seat).cells), "a legal shot")
   end
end

function T.with_your_home_drawn_at_the_bottom_the_stick_turns_with_it()
   -- Player 2 at the south, as when they joined a networked match: straight
   -- down is their home and straight up fires straight across.
   local s = fresh()
   local seat = controls.human(s, 2, "pad")
   local aim = seat.aim
   local function stick(x: number, y: number): controls.Action
      local out: controls.Action
      for i = 1, 20 do
         out = controls.flick_action(s, seat, "leftx", seat.flick.x + (x - seat.flick.x) * i / 20, 2) or out
         out = controls.flick_action(s, seat, "lefty", seat.flick.y + (y - seat.flick.y) * i / 20, 2) or out
      end
      return out
   end
   A.eq(stick(0, 1), nil, "down, at the home")
   A.eq(aim.pick, (#aim.spots + 1) // 2 + (#aim.spots % 2 == 0 and 1 or 0), "places in the middle")
   A.eq(stick(0, 0), nil, "let go")
   A.eq(stick(-0.3, -1), nil, "up and a little left")
   A.eq(aim.prefer, 2, "aims straight across")
   A.eq(stick(0, 0), "flick", "and flicks")
end

function T.once_placed_anywhere_across_the_board_aims()
   -- Placed at the right of Player 1's home, then flicked up and to the
   -- left, northwest: lower than the heading itself, but still across.
   local s = fresh()
   local seat = controls.human(s, 1, "pad")
   local aim = seat.aim
   point(s, seat, -60)
   local spot = aim.pick
   A.eq(let_go(s, seat), nil, "placed")
   A.eq(point(s, seat, 100), nil, "pointed up and to the left")
   A.eq(aim.pick, spot, "doesn't move the chunk to the west wall")
   A.eq(aim.prefer, 1, "picks northwest")
   A.eq(let_go(s, seat), "flick", "and flicks")
end

function T.back_towards_the_home_the_stick_places_again()
   local s = fresh()
   local seat = controls.human(s, 1, "pad")
   local aim = seat.aim
   point(s, seat, 0)
   local middle = aim.pick
   let_go(s, seat)
   point(s, seat, -150)
   A.eq(aim.pick, middle, "aiming leaves the chunk be")
   swing(s, seat, -150, -90)
   A.eq(aim.pick, #aim.spots, "back down at the home's edge: placing, at the wall's end")
   A.truthy(aim.pick ~= middle, "so it moved")
   A.eq(let_go(s, seat), nil, "and letting go there isn't a flick")
end

function T.the_left_stick_follows_its_angle_while_the_chunk_rotates()
   local s = fresh()
   local seat = controls.human(s, 1, "pad")
   point(s, seat, 0)
   swing(s, seat, 0, 90)
   for _ = 1, 6 do
      controls.act(s, seat, "turn_cw")
      if seat.aim.pick then A.eq(seat.aim.pick, 1, "still at the start") end
   end
end

function T.a_flick_across_the_board_picks_a_heading_and_fires_when_let_go()
   local s = fresh()
   for p = 1, 3 do
      local seat = controls.human(s, p, "pad")
      local aim = seat.aim
      point(s, seat, 0)
      local spot = aim.pick
      A.eq(let_go(s, seat), nil, "placed")
      for _, case in ipairs({ { 180, 2 }, { -155, 2 }, { 155, 2 }, { 140, 1 }, { 95, 1 }, { -140, 3 }, { -95, 3 } }) do
         A.eq(point(s, seat, case[1]), nil, "pointing across doesn't fire yet")
         A.eq(aim.prefer, case[2], ("%d degrees picks heading %d"):format(case[1], case[2]))
         A.eq(let_go(s, seat), "flick", "letting go is the flick")
         A.eq(aim.pick, spot, "the chunk stayed where it was placed")
      end
      point(s, seat, 180)
      swing(s, seat, 180, 0)
      A.eq(aim.pick, spot, "swung back to the corner: placing again")
      A.eq(let_go(s, seat), nil, "so letting go there isn't a flick")
      point(s, seat, 0)
      A.eq(swing(s, seat, 0, 140), nil, "a placing push swung across the board")
      A.eq(aim.prefer, 1, "aims from there")
      A.eq(let_go(s, seat), "flick", "and flicks when let go")
      A.eq(controls.flick_action(s, seat, "triggerleft", 1), nil, "triggers do nothing")
   end
end

--- Feed the right stick round to `deg` degrees (clockwise as seen) from
--- straight up, in small steps from `from`, and collect what it asked for.
local function dial_to(seat: controls.Seat, from: number, deg: number): {controls.Action}
   local out: {controls.Action} = {}
   local step = deg > from and 1 or -1
   for a = from + step, deg, step do
      local t = math.rad(a - 90)
      for _, axis in ipairs({ "rightx", "righty" }) do
         local v = axis == "rightx" and math.cos(t) or math.sin(t)
         for _, act in ipairs(controls.dial_actions(seat, axis, v)) do out[#out + 1] = act end
      end
   end
   return out
end

function T.the_right_stick_dials_rotations_from_where_it_is_pushed()
   local s = fresh()
   local seat = controls.human(s, 2, "pad")
   A.eq(#controls.dial_actions(seat, "righty", -1.0), 0, "pushed up: the anchor")
   A.eq(#dial_to(seat, 0, 9), 0, "9 degrees is nothing")
   local r = dial_to(seat, 9, 11)
   A.eq(#r, 1, "past 10 degrees, one rotation")
   A.eq(r[1], "turn_cw", "clockwise")
   A.eq(#dial_to(seat, 11, 89), 0, "still one at 89")
   A.eq(#dial_to(seat, 89, 91), 1, "two past 90")
   A.eq(#dial_to(seat, 91, 88), 0, "a wobble back under 90 keeps two")
   A.eq(#dial_to(seat, 88, 91), 0, "and nothing doubles going over again")
   A.eq(#dial_to(seat, 91, 86), 1, "back a few degrees past 90 is one")
   A.eq(#dial_to(seat, 86, 91), 1, "and over 90 again is two")
   A.eq(#dial_to(seat, 91, 400), 5, "seven round past a full turn")
   r = dial_to(seat, 400, 5)
   A.eq(#r, 7, "turning back undoes them all")
   A.eq(r[1], "turn_ccw", "counterclockwise")
   A.eq(#dial_to(seat, 5, 11), 1, "one again past 10")
   A.eq(#dial_to(seat, 11, 8), 0, "still one a little under 10")
   A.eq(#dial_to(seat, 8, 11), 0, "nothing more back over it")
   r = dial_to(seat, 11, -20)
   A.eq(#r, 2, "back through the anchor and one the other way")
   A.eq(r[1], "turn_ccw", "counterclockwise")
   controls.dial_actions(seat, "rightx", 0)
   controls.dial_actions(seat, "righty", 0)
   A.eq(#controls.dial_actions(seat, "rightx", 1.0), 0, "let go, then pushed right: a new anchor")
   A.eq(#dial_to(seat, 90, 70), 1, "so turning from there counts from there")
   A.eq(#controls.dial_actions(seat, "leftx", 1.0), 0, "the left stick doesn't dial")
end

--- How far a shot of `cells` on board heading `h` passes from `at`, in
--- triangle sides, measured in drawn space as an oracle for the lattice maths.
local function passes(B: board.Board, cells: {board.Tri}, h: integer, at: bc.XY): number
   local x, y = 0.0, 0.0
   for _, t in ipairs(cells) do
      local c = board.centroid(B.a[t.i], B.b[t.i], 1)
      x, y = x + c.x / #cells, y + c.y / #cells
   end
   local t = math.rad(60 * (h - 1))
   local dx, dy = at.x - x, at.y - y
   local ahead = dx * math.cos(t) + dy * math.sin(t)
   if ahead < 0 then return math.sqrt(dx * dx + dy * dy) end
   return math.abs(dx * math.sin(t) - dy * math.cos(t))
end

--- Can player p's aim, as rotated, pass within half a side of `at` on their heading `n`?
local function reachable(s: sim.State, seat: controls.Seat, n: integer, at: bc.XY): boolean
   local B, p = s.board, seat.player
   local h = board.HEADINGS[p][n]
   for _, spot in ipairs(sim.placements(s, p, seat.aim.shape)) do
      local cells = board.place(B, seat.aim.shape, spot.x, spot.y)
      if not sim.friendly(s, p, cells, h) and passes(B, cells, h, at) <= 0.5 + 1e-6 then return true end
   end
   return false
end

local function point_at(s: sim.State, seat: controls.Seat, at: bc.XY)
   controls.point_at(s, seat, board.lattice(at, 1))
end

--- The first middle triangle's centroid where `ok` holds for the seat, if any.
local function find_middle(s: sim.State, ok: function(bc.XY): boolean): bc.XY
   local B = s.board
   for _, i in ipairs(B.cells) do
      if B.kind[i] == board.MIDDLE then
         local at = board.centroid(B.a[i], B.b[i], 1)
         if ok(at) then return at end
      end
   end
   return nil
end

function T.the_cursor_keeps_the_heading_if_it_reaches_and_changes_it_if_not()
   local s = fresh()
   local B = s.board
   local kept, changed = 0, 0
   for p = 1, 3 do
      local seat = controls.human(s, p, "keys")
      local aim = seat.aim
      for turn = 0, 5 do
         for n = 1, 3 do
            for _, i in ipairs(B.cells) do
               if B.kind[i] == board.MIDDLE then
                  aim.turn, aim.prefer, aim.cursor = turn, n, nil
                  controls.update(s, seat)
                  local at = board.centroid(B.a[i], B.b[i], 1)
                  local can = { reachable(s, seat, 1, at), reachable(s, seat, 2, at), reachable(s, seat, 3, at) }
                  point_at(s, seat, at)
                  if can[n] then
                     A.eq(aim.heading, n, "kept the heading")
                     kept = kept + 1
                  elseif can[1] or can[2] or can[3] then
                     A.truthy(can[aim.heading], "changed to a heading that reaches")
                     changed = changed + 1
                  end
                  if can[1] or can[2] or can[3] then
                     A.truthy(passes(B, aim.cells, controls.heading(seat), at) <= 0.5 + 1e-6, "through the cursor")
                  end
                  A.truthy(sim.legal(s, p, controls.shot(s, seat).cells), "a legal shot")
                  A.eq(controls.shot(s, seat).heading, controls.heading(seat), "fires the heading shown")
               end
            end
         end
      end
   end
   A.truthy(kept > 0 and changed > 0, "both happened")
end

function T.rotating_keeps_the_aim_through_the_cursor()
   local s = fresh()
   local seat = controls.human(s, 1, "keys")
   local at = board.point(1, 0, 1) -- the board's centre
   point_at(s, seat, at)
   for _ = 1, 6 do
      controls.act(s, seat, controls.wheel_action(1))
      if reachable(s, seat, seat.aim.heading, at) then
         A.truthy(passes(s.board, seat.aim.cells, controls.heading(seat), at) <= 0.5 + 1e-6, "still through it")
      end
   end
   A.eq(seat.aim.turn, 0, "six notches is all the way round")
end

function T.the_wheel_rotates_left_forward_and_right_back()
   A.eq(controls.wheel_action(1), "turn_ccw", "forward")
   A.eq(controls.wheel_action(-1), "turn_cw", "back")
   A.eq(controls.wheel_action(3), "turn_ccw", "however hard")
   A.eq(controls.wheel_action(0), nil, "sideways does nothing")
end

function T.sliding_takes_over_from_the_cursor_until_it_moves()
   local s = fresh()
   local seat = controls.human(s, 1, "keys")
   local at = board.point(1, 0, 1)
   point_at(s, seat, at)
   local aimed = seat.aim.pick
   controls.act(s, seat, "right")
   controls.update(s, seat)
   A.eq(seat.aim.pick, aimed + 1, "slid, and stayed as the board moved")
   point_at(s, seat, at)
   A.truthy(passes(s.board, seat.aim.cells, controls.heading(seat), at) <= 0.5 + 1e-6, "back through the cursor")
end

function T.changing_heading_swings_round_the_cursor()
   local s = fresh()
   local seat = controls.human(s, 1, "keys")
   local at = find_middle(s, function(at: bc.XY): boolean
      return reachable(s, seat, 2, at) and reachable(s, seat, 3, at)
   end)
   A.truthy(at, "somewhere both headings reach")
   point_at(s, seat, at)
   A.eq(seat.aim.heading, 2, "straight across first")
   controls.act(s, seat, "heading_next")
   A.eq(seat.aim.heading, 3, "then the side heading")
   A.truthy(passes(s.board, seat.aim.cells, controls.heading(seat), at) <= 0.5 + 1e-6, "still through the cursor")
   point_at(s, seat, at)
   A.eq(seat.aim.heading, 3, "and it stays on it")
end

function T.your_own_shot_leaving_doesnt_knock_you_off_your_heading()
   -- Everywhere in the middle, firing and then moving the mouse there with
   -- your last chunk still in the way keeps any heading that will reach.
   local B = board.new(6, 5)
   local blocked = 0
   for _, i in ipairs(B.cells) do
      if B.kind[i] == board.MIDDLE then
         local s = sim.new(B, 6, bc.seeded_random(3))
         local seat = controls.human(s, 1, "keys")
         local at = board.centroid(B.a[i], B.b[i], 1)
         point_at(s, seat, at)
         local r = sim.lock_in(s, 1, controls.shot(s, seat))
         controls.fired(s, seat, r)
         seat.aim.cursor, seat.aim.prefer = nil, 2
         controls.update(s, seat)
         local empty = sim.new(B, 6, bc.seeded_random(3))
         empty.players[1].bank = s.players[1].bank
         if reachable(empty, seat, 2, at) then
            if not reachable(s, seat, 2, at) then blocked = blocked + 1 end
            point_at(s, seat, at)
            A.eq(seat.aim.prefer, 2, "held the heading")
            A.truthy(sim.legal(s, 1, controls.shot(s, seat).cells), "with a legal shot meanwhile")
         end
      end
   end
   A.truthy(blocked > 0, "the last chunk was in the way somewhere")
end

function T.lattice_undoes_point()
   for a = -5, 5 do
      for b = -5, 5 do
         local at = board.lattice(board.point(a, b, 17), 17)
         A.truthy(math.abs(at.a - a) < 1e-9 and math.abs(at.b - b) < 1e-9, "there and back")
      end
   end
end

function T.every_controller_has_a_legend()
   for _, kind in ipairs({ "keys", "pad" } as {controls.Kind}) do
      A.truthy(#controls.legend(kind) > 0, kind .. " legend")
      A.eq(#controls.queue_keys(kind), 2, kind .. " queue keys")
   end
   A.eq(controls.legend("bot"), nil, "bots need none")
end

function T.a_remote_seat_has_no_aim_and_hears_shots_quietly()
   local s = fresh()
   local seat = controls.remote(2, "Bo")
   A.eq(controls.label(seat), "Bo", "named")
   A.truthy(not controls.is_human(seat), "not one of ours to steer")
   local shot = sim.settle(s, 2, { slot = 1, turn = 0, prefer = 2 }).shot
   controls.fired(s, seat, sim.lock_in(s, 2, shot))
   controls.update(s, seat)
   A.eq(seat.aim, nil, "still no aim")
end

return T

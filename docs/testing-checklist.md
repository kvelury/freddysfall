# Testing checklist: things nobody has tried yet

Everything here passed its headless tests or was reported as unverified in a pull request. None of it has been confirmed by playing the real build, unless a line says who did. Do a round with `tools/build_web.sh` and `tools/serve.sh`, then http://localhost:8060. Tick a line when you have seen it work, or write down what broke.

"Headless" means a script drove the game with no window and no mouse. It proves the logic, not what a person sees or feels.

## Tried and working

Played in the browser and found good, so these are not listed line by line any more: Imprint in the browser (placing, the preview, the cross, the blink), saving and resuming, the solver and the "needs" lines, movement and doors, the whole world map of PR #17 (rooms 1 to 7, the exit rules, the tokens on the body, the 3TM and its feeding, and the spent machine), and the Imprint look of PR #18 (the dotted cursor, placed platforms drawn over it, the countdown lines, and the blink), and the map zoom of PR #20 (the three levels, the legend, the level kept across reloads, a new game starting fresh, and the marker staying in its room), and the 2.5 second Imprint of PR #21 (the time, the four lines, and the blink on the last line; the duration is now 1.5 s, see "Imprint lockout" below). On 2026-10-22 the release export was also smoke-tested in Chrome: it loaded without console errors, sustained keyboard movement and running jumps worked, and the map opened while held and closed on release. The cloud test executor could not reliably observe and steer a whole platforming route, so that smoke did not replace the earlier full progression playthroughs. A new problem in any of them goes back on this list. On 2026-12-01 the author played PR #118's lift fix in the served web build and found it good (riders are no longer thrown off up-and-down platforms).

## Saving, replaced whole

The save is now written to `save.json.tmp` and renamed into place (no gameplay change). Headless tests cover the desktop file system; IndexedDB in the browser has not been tried.

- [ ] **A reload keeps the save.** In the served build (not `?dev=1`), take a pickup or token, reload the page, and it is gone from the room and counted, and Continue resumes at the last save room.
- [ ] **A save room still saves.** Use a save machine, reload, and Continue starts inside it.

## Second 3TM tokens and room 12

Nobody has played these yet. `?dev=1&room=s3`, `?dev=1&room=10`, `?dev=1&room=s2`.

- [ ] **s3's token.** It sits on the middle platform (row 9). Take it on the way up to room 9, and the save machine still works with it there.
- [ ] **Room 10's corner token.** Drop to room 10's floor, take the token in the bottom right corner, and ride lift 1 back up.
- [ ] **Room 9's 3TM.** With room 8's, s3's and room 10's tokens it gives Tongue Lash, and room 9 has no token of its own any more.
- [ ] **s2's walled door.** Without Tongue Lash the left door cannot be reached (no jumping over the roof, which now runs over cols 0–7). With it (F2), two lashes from the floor break the wall (now at col 7, so lash from the machine's side) and the door leads to room 15. Coming back, the wall has grown back and is lashed again from the doorway.
- [ ] **s2's heart.** Enter from room 15 and walk to the heart between the door and the wall (col 5, two cells left of the wall): it adds a heart to the frame, and you can take it before leaving. From the machine's side the wall hides it until the wall is broken. Coming back later, the heart you took stays taken.

## Lash input leniency

Nobody has played this yet. `?dev=1&room=12`, then F2 for Tongue Lash, double jump and Tongue Climb. F7 slows the game if it helps to see it.

- [ ] **Up in the air shows.** Jump and hold Up or W: Freddy shows the up-lash picture in the air, before X. Let go and he shows the jump picture. On a wall hang he keeps the wall picture.
- [ ] **X a little before W.** Standing or in the air, press X and then W up to about 0.1 s later: the lash goes up. Press W well after X (a quarter second): it stays sideways.
- [ ] **Show lash input.** In F2 → Debug view, turn on Show lash input. Each X or C press says what happened (`Lash UP`, `Climb side`, `Lash kept (…)`, `Kept climb ran out`, `Lash dropped`, `Climb dropped`) and whether look-up was held. If a press goes sideways while you are holding Up, note what the line said.
- [ ] **Early presses.** Press X again just before a lash is back in: the next lash comes at once, with no second press. Mashing X lashes no faster than before.
- [ ] **Hang, jump, up-lash.** Climb a wall with C, hang, jump and press W+X straight away: the up-lash fires every time. Pressing W+X during the hang and then jumping does the same.
- [ ] **Ceiling drop.** Hang from a ceiling (W+C), jump to drop and press W+X: it lashes up again.
- [ ] **The tongue reads on the wall.** Hang from a wall, pressed to it and from a distance, and from a ceiling and a breakable wall, at 1x in the browser: the pink tongue always shows a little way into the wall or ceiling, and a plain lash looks as before.
- [ ] **The tongue snaps in.** Jumping off a hang, the tongue vanishes into the mouth; when a hang runs out it still eases back.
- [ ] **No stale lash.** Press X twice quickly (the second is kept), then at once enter a door, open the pause menu (Esc), the map (Tab) or the dev panel (F2), or die: nothing is lashed afterwards. Against a wall, X X on the beat lashes twice, not three times.

## Platforms that scrape (`scrape=true`)

- [ ] **A rider is scraped off.** Ride a `scrape=true` platform into the wall in its rider row (room 19's ferry into its column, once that room exists): Freddy stops at the wall's face, is not crushed, stays on the platform while it slides under the wall, and falls when it has gone. Both directions, and at the platform's ends.
- [ ] **A broken wall lets the ride through.** Break the column, then ride: carried straight past where it stood. Leave and come back: the column is back and scrapes again.

## Room 21 (between s4 and 18)

- [ ] **Walk it.** `?dev=1111&room=21` (or `?dev=1111&room=s4`, save, and take the left door at the lower corridor). From the right ledge, climb to the middle platform, then up to the ceiling and hang along it to the left platform and the door to 18. Is the practice fair, and is the ceiling within the tongue's 10 cells from the platform?
- [ ] **A fall is safe.** The floor has no spikes: after a miss you walk back to the right ledge.
- [ ] **Both doors.** The right door (rows 14–16) meets s4's lower-left door and the left door (rows 1–3) meets room 18's right door, which drops you onto its entry slab.
- [ ] **Back from 18.** Going back through 18's upper-right door needs a ceiling climb: can you reach it?

## Rooms 18, 16 and 19 (west of s4)

- [ ] **Into 18.** From room 21's left door (rows 1–3), walk through: a running entry lands on the slab under the door; a slow one drops by the wall, and holding C at the wall catches you.
- [ ] **The ferry.** From the wall hang, time a jump onto room 18's ferry, ride it left, and break the column by climbing onto it twice (or lash it twice from the ferry). Is the hang long enough to wait for the ferry?
- [ ] **The lift and the exit.** Past the column, drop onto the lift, ride up, and jump to the exit ledge. Is the jump from the lift's top fair?
- [ ] **Into 19 and across the cross.** Hang from the ceiling across the turning cross and drop onto the lift. Do the spiked leading edges read, and is the timing fair?
- [ ] **The bar.** From the pillar, wait for the bar's safe half and land on it; then hang under the spiked shelf and stick to the right wall's safe band.
- [ ] **Room 19 heart and changes.** The bar now turns anticlockwise (is the safe underside still fair to land on?); the left wall beside the ferry's end (rows 52–58) is plain wall, no spikes; ride the right lift to the top and jump to the item in the top-right corner, which is now a token (`r19_token`) and not a heart: one full jump from the lift's highest point reaches it. The new heart (`r19_health`, right of the pillar, row 41, col 54, over the shelf spikes) has no ledge near it: find out how it is reached (Tongue Climb up the pillar?) and whether it is fair.
- [ ] **Room 18 generator and tokens.** The generator on the right wall sends 8-wide platforms left every 3 s at 75 px/s (a little faster than the old ferry): they come straight out of the wall, with no machine sticking out. They break on the spiked stump at the left end of the track (solid cols 46–48, the column's width, spiked on its top and both faces), and a rider who stays on dies on its spikes. The breakable column now ends at row 22, right above the stump's top spikes: can you break it and clear the stump (a double jump or Tongue Climb past it) without touching a spike, and is jumping off the generator's platform to do it fair? The token (`r18_token`) past the exit ledge is reached from the ledge or the lift. Room 16's token (`r16_token`) behind the breakable wall is taken like the heart was. Room 20 stays empty.
- [ ] **The ferry and the column.** Ride the ferry left into the column: you are scraped off into the spikes. Break it (hang under the low spiked shelf and lash it, or climb onto it twice), then ride through to the exit ledge.

## Room 12: emitted platforms, a spinner and lash up

Nobody has played this yet. `?dev=1&room=12`, then F2 for Tongue Lash and double jump.

- [ ] **The ride.** A cracked platform comes out of the machine on the right every 3 s and runs left. It runs the whole way left over the spike floor (row 30, to col 2) and breaks in a burst of shards on the wall spikes, and a rider falls there, onto the spike floor unless they steer down the clear col 2. The tongue does not break it. Is 3 s the right gap, and 40 px/s the right speed?
- [ ] **The whole slab breaks from below.** The lower slab (row 26, cols 12–28, one breakable) takes an up-lash from the platform at any point along it, from the pillar's foot to the right end, and breaks as one piece in 2 hits.
- [ ] **The door to 14's safe strip.** The bottom-left door has clear floor at cols 1–3 (the lowest wall spike and the first floor spike are gone). Is it enough room to land and steady yourself?
- [ ] **The first plug.** Riding it, hold Up or W and press X twice: the lash breaks the plug in the slab over the track. Is there time to do it before the platform runs out, and is it fair that a jump off the platform leaves its speed behind?
- [ ] **The second plug.** From the ledge you reach, lash up again, then climb to the long ledge on top.
- [ ] **The spinner.** It turns counter-clockwise once every 8 s. Its bottom row and top-left half are spikes (they kill); the top-right half is safe and carries you. Can you land on the safe half, ride it up, and jump off to the upper-left ledge? Is 8 s right? It is one straight bar at every angle now, not steps: does the safe half read as a flat surface next to the teeth? Stand still on it for a full turn and walk along it up and down: nothing safe should ever kill you. Past 60° of tilt (and turned over) you should be pushed off and fall, not killed. Does a rider look right standing on a slope (the box rests on the uphill corner)? Is the spinner's frame time fine in the browser (`?dev=1&room=12`, F7 for slow motion)?
- [ ] **The doors.** The upper-left door leads to s4. The bottom-left door to room 14 can be reached from inside room 12: the solver finds the drop from the end of the platform down the clear col 2 to the door strip (it has not found the drop down the left wall from the upper-left shelf, so try that too). Room 14 is also reached by dropping through s4's floor door.
- [ ] **The long ride.** The platform now runs the whole way to the left end (col 2) over a spike floor with no island in it, and breaks on the wall spikes. Riding to the end and dropping to room 14's door (col 2 is clear) is allowed: is it too easy?
- [ ] **The pillar.** It is 2 cells further left and 3 higher at its top, so the slab and the token on it cannot be reached by a double jump from the platform: try it from the platform's whole track (F2 for double jump). Is the pillar's spiked face (beside the corridor) still readable, and is the corridor wide enough?
- [ ] **The two tokens.** One on the long ledge's left end, one on the shelf before the door to 13. (The token at the top right moved to room 15.)
- [ ] **Coming from room 15.** The door at the bottom right of room 12 comes in from room 15's left door.

## Room 15: the turning cross

Nobody has played this yet. `?dev=1&room=15`, then F2 for Tongue Lash and double jump. F7 slows the game if it helps to see it. The room is two screens tall (the cross is in the bottom screen, the top screen is empty for now).

- [ ] **The cross.** Four arms turn counter-clockwise once every 8 s about the middle of the room. The up arm (with the hub), the right arm and the left arm have one spiked side each (they kill); the down arm has a spiked left side and cracks. Can you tell the safe side from the spiked side, and are the teeth pointing out of the arm as it turns? Each arm is one straight bar at every angle (no steps): is the safe side now clearly a flat surface? Stand on each arm tip, the hub and the edges of the ledges for a full turn without moving, then walk along each arm: nothing safe should kill you, except being squeezed against a ledge or wall. The up arm's tip is exactly one cell under the high middle ledge, so a rider there is squeezed by the ledge when the arm tilts: is that fair, or should the ledge be raised?
- [ ] **The ride.** From the floor, ride the cross up to the left ledge, the right ledge (with the heart) and the high middle ledge (with the token). Are the jumps on and off fair with a double jump? Is 8 s right?
- [ ] **Breaking the down arm.** With Tongue Lash, lash the down arm twice while it is in front of you (it cracks, flashes, then every block shatters). It is gone for the rest of the visit and is back when you leave and come in again. Does a lash that misses (the arm has turned away) feel fair? Does Wall strength in F2 change the hits it takes?
- [ ] **The break is optional.** You can get the token and the heart with the arm standing (the user chose to leave it that way).
- [ ] **The doors.** Both doors (floor level, left and right) stay shut until the token and the heart are taken; the right one comes in from s2, the left one goes to room 12.

## Rooms 12 to 14: the Tongue Climb route

Nobody has played this yet. The real route: s2, room 15 (take the token), room 12 (take both tokens), the upper-left door into room 13 and its floor door down into room 14, the 3TM, up room 14's left wall to s4. For a shortcut `?dev=1&room=14`, F2, Tongue Lash, double jump and tokens 3.

- [ ] **Three tokens, one 3TM.** Take the token in room 15 and the two in room 12, drop into room 14 and use the 3TM. Does the Tongue Climb popup show, and are the tokens gone?
- [ ] **Leaving room 14.** With Tongue Climb, climb room 14's left wall with C and hop up it: climb, jump, double jump, climb again. Does the ceiling door at the top come up into s4's floor? Is the climb up the wall fair, or is the wall too long?
- [ ] **s4.** The save machine is on the middle platform (7 cells up, so a double jump): can you reach it? All three doors (to 12, 14 and 18) stay shut until you save, and open after.
- [ ] **Without enough tokens.** Drop into room 14 with fewer than three tokens: the spikes are the only way out. Dying sends you to s2 and the tokens you took stay taken.
- [ ] **Coming in from room 12.** The door in room 12's upper-left comes into s4 on a shelf; the bottom-left one into room 14 at the floor.

## Room 7 step, room 9 floor door and s3

Nobody has played these yet. `?dev=1&room=7` and `?dev=1&room=9`.

- [ ] **Room 7's step.** From the moving platform, the new stepped ledge under exit 1 makes the jump to the ledge easier.
- [ ] **Room 9's floor door.** The strip beside it has no spikes. Drop through the door into s3, enter its save machine, then climb its platforms back up to room 9.

## Freddy the frog

The new player picture from the user's sprite sheets (the frog PR). Headless tests prove the pictures are whole pixels inside the 10×10 box and that the right one is chosen; whether he looks right and feels right is for a person. `?dev=1&room=s1` (or any room), and F2 to set tokens and Imprint.

- [ ] **His colours.** Lime body and legs, white eyes, black pupils and marks, like option 1 of the colour sheet, in every pose, and the yellow patch on his front flank (columns 6 to 9, rows 4 to 7) as in the user's drawing, in every pose including the landing, mirrored when he faces left. The yellow should read as the drawing's yellow on a Mac screen. Does he read against white platforms and the save machine's lines?
- [ ] **Standing, both ways.** The frog reads as a frog at 1x: eyes, notched front, two feet. Turning mirrors him at once.
- [ ] **The walk.** Eight pictures at 6 px each: does it read as walking, not shimmering, at full speed and while speeding up and slowing? It starts from the first picture each time he stops.
- [ ] **The jump and the landing.** Legs thrown wide for the whole time he is in the air (including a fall off a ledge and an air jump), then the low picture for about an eighth of a second. Nothing draws outside the box.
- [ ] **No token marks in normal play.** Carry 1 to 3 tokens in a normal game (and in `?dev=1`): the body shows no marks for them, and no Imprint line either, with or without Imprint (his belly is solid down to the gap between his legs). In F2, Player tab, "Show token marks on Freddy" turns them on at once and off again; it survives a retry, and End playtest turns it off.
- [ ] **Token marks on him (switched on in F2).** 0 to 3 tokens, with and without Imprint, both ways. Two stack on the rear; the third sits in the middle of the body, level with the gap between them, and reads as a token, not part of the eye.
- [ ] **Landing with tokens.** With 3 tokens and the marks switched on, the low landing picture shows at most two token lines (the bottom one just above the rear foot), for about an eighth of a second, and the marks are back on the standing picture. Facing either way.
- [ ] **Nothing else changed.** He lands on and walks off the same edges, fits the same gaps and shatters on spikes as before.

## Room 11

The new room from the user's drawings. Start `?dev=1&room=11`, and in F2 turn Tongue Lash on and set Air jumps to 1 (or play from room 10).

- [ ] **The stairs** from room 10's door down to the floor read as steps, and climb back up.
- [ ] **`r11_lift`** rises to one cell under the ceiling spikes: does it feel fair, and is jumping off it at the top as dangerous as intended?
- [ ] **`r11_slider`** over the floor spikes: its timing at 60 px/s, and getting on and off it.
- [ ] **The pillar lift** above the pillar's top spikes: getting onto it from the slider, and its top, one column from the ceiling spikes.
- [ ] **The door wall.** Lash the L by the left door (two hits) and walk out into room 7's exit 2.
- [ ] **Without Tongue Lash.** From room 10's bottom left platform a double jump reaches the door back to room 9 (the user found this in play), so room 10's corner token gets back to room 9's 3TM.

## Tongue Climb

Nobody has played this yet. Room 14's 3TM gives it (see "Rooms 12 to 14"). `?dev=1&room=7` (or any room), F2, **Tongue Climb** section: turn Tongue Climb on (and Tongue Lash, and Air jumps 1), Apply. Use F7 for slow motion.

- [ ] **The stick.** Press C at a plain wall from a jump. He is pulled to it quickly, the tongue shortens as he goes and stays pink from his mouth to the wall with the pad on it. Does it read as stuck, and not as a teleport? Is 4 px of tongue enough to see at 1x?
- [ ] **The time and the wiggle.** He hangs about half a second, wiggles for the last fifth of it, then drops. Does the wiggle warn you in time without looking like a glitch? Try Hold, Wiggle and Pull speed in F2.
- [ ] **Jumps.** Jump off the wall: a full jump, steerable with left and right, and the double jump still works. Stick, jump, double jump, stick again higher.
- [ ] **Jumping as the hang ends.** Stick, and press jump right as the wiggle ends (and just after he lets go): it is a full jump and the double jump is still there. Press well after the drop and it is only the air jump, like walking off a ledge.
- [ ] **Sticking again.** Right after a drop you can climb back on with C. Switch on Land before re-stick: after a timer drop you cannot stick until you touch the ground; after a jump you still can.
- [ ] **Breakable walls.** Room 7's wall from the exit-2 ledge: the first climb (C) sticks and cracks it, the second sticks too and the wall breaks when you let go (key or jump) and you fall. A plain lash (X) on the last hit breaks it at once. Wall strength 1: one hang, then it breaks on release. Switch off Stick to breakable walls: it only takes the hit.
- [ ] **Ceilings.** Hold W or Up and press C under a ceiling within 60 px: he hangs from it. Jump drops him, and during the fall he has a full jump and then the double jump (also if the time runs out); landing resets it. Switch off Hang from ceilings: an ordinary up-lash.
- [ ] **Other surfaces.** An Imprint platform and a moving platform stop the tongue but he does not stick.
- [ ] **X attacks, C climbs.** Press or hold X at a wall: an ordinary lash, no pull. Press C: he is pulled to the wall at once, near or far. C at open air or a moving platform is a plain lash; at a breakable wall it hits it. Try it at a ceiling (W + C), in F7 slow motion and in the browser build, in a timing room such as 18 or 19. Without Tongue Climb, C does nothing.
- [ ] **Turning it off mid-climb.** Set Climb hold to 5 s, hang, open F2, turn Tongue Climb off and Apply, then Resume: he drops at once and the tongue goes back; the first jump is the air jump. The same for the ceilings and breakable-wall switches while hanging on those, and for Tongue Lash.
- [ ] **Platforms in the way.** Climb to a wall across a moving platform that is at body height but below the tongue: he is pulled up to it and drops, instead of being crushed. Try Climb pull speed at 2000.
- [ ] **Dangers.** A pull through spikes still kills him. Being pushed by a moving platform lets go. Leaving the room, dying and retry (F2) all clear the hang.
- [ ] **Loadouts and retry.** Save the settings in a named loadout and load them; a retry keeps them. Ending the playtest leaves the normal game without Tongue Climb.

## Climb up (V) and ceilings

Nobody has played this yet. `?dev=1&room=13` (or any room with a ceiling), F2, **Tongue Climb** section: turn on Tongue Lash and Tongue Climb, Apply.

- [ ] **Hold and tap V.** Hold V under a ceiling: he hangs. Let go: he bumps up and falls. Tap V: the same, quickly.
- [ ] **Swinging along.** Hold Right and tap V again and again: does he travel smoothly along the ceiling, and can he stop and turn?
- [ ] **Ceiling swing.** `?dev=1111&room=13` (or any room with a ceiling). Run toward a ceiling and tap V while running: does he swing forward on the tongue with no jump, and does the slanted tongue look right (whole pixels, pad on the ceiling)? Try a slow tap under a high ceiling (a long rope), where he should still be flung forward and up, and pump with and against the swing with the arrows. Is it of a piece with the vertical climb? Right under a ceiling (try it just after a swing launch in room 18), a hold must hang him and never fling him, and a quick tap must still swing him (it may catch briefly at the top first; `climb_tap_time` shortens that). In F2's Tongue Climb section, "Ceiling swing" off gives the old tap.
- [ ] **Hold still pulls up.** Run and hold V instead of tapping: does he swing a moment and then reel in to the hang, with no stutter? Stand still and tap V: the old tap (pulled up, dropped), not a swing.
- [ ] **Swing exits.** On a swing: pass the release angle (flung forward and up: the launch is his jump, so no spare jump, the air jump kept); press jump (a full jump, not a drop); swing into a wall (lets go, no speed into it); press and hold V again (reeled in to the hang; a quick second tap pulls him up and bumps him off, as any tap to a hang does); hold the arrow against the swing (it never stops, and still launches). Pump with the arrows. Running right, press Left and tap V: he swings left, the way he faces. Swing over spikes.
- [ ] **Edges and panels.** Let go right at a ceiling's edge: he bumps and falls. Hang, open F2 or pause, let go, resume: he drops with no jump.
- [ ] **Carry off.** Untick Keep sideways speed on ceilings and compare.
- [ ] **Settings and pad.** Controls lists Tongue climb up and it rebinds; on a controller L2 does it, also in the browser.

## Jump on release (Tongue Climb)

Nobody has played this yet. `?dev=1&room=13` (or 14), F2, **Tongue Climb** section: turn on Tongue Lash and Tongue Climb, Apply.

- [ ] **Tap, tap, tap.** Facing a tall wall, tap C again and again with no jump key: he climbs. Judge whether the cooldown or the pull makes the rhythm feel slow.
- [ ] **Hold then let go.** Hold C to hang, let go: he jumps. Holding a direction away from the wall steers the jump.
- [ ] **Height.** Compare Full release jump on and off.
- [ ] **Ceiling.** Let go of a ceiling hang: he bumps up and falls, with the air jump still there.
- [ ] **Switch off Jump on release.** Letting go drops him as before.

## Hang while held (the default hang)

Nobody has played this yet. `?dev=1&room=13` (or 14), F2, **Tongue Climb** section: turn on Tongue Lash and Tongue Climb, Apply. Hang while held is on by default; untick it to try the timed hang. Where an item below says letting go drops him, untick Jump on release first.

- [ ] **Hold to hang.** Hold C at a wall: he is pulled to it and hangs, with no drop and no wiggle, for as long as you hold. Let go: he drops. Press X while holding C: he stays on.
- [ ] **Let go early.** Tap C, or let go before he reaches the wall: he arrives and drops. Does that feel right, or should it cancel the pull?
- [ ] **Wall climbs.** With the switch on, climb room 14's left wall (hang, jump, double jump, hang). Is an unlimited hang too easy, so the wall needs no timing?
- [ ] **Ceilings.** Hold W or Up and C at a ceiling: he hangs until C is let go, then has the spare jump.
- [ ] **Re-stick.** With Land before re-stick on, a drop from letting go still lets him stick again in the air at once.
- [ ] **Loadouts.** Save a named loadout with the switch on, change it, load it: the switch comes back. Retry after death keeps it.

## Tongue Lash and breakable walls

Nobody has played these yet. Headless tests prove the rules, not the feel. Use `?dev=1&room=7`, open F2, turn Tongue Lash on and Apply (add Air jumps 1 if you want to climb), or play to room 9's 3TM, which gives it. This replaced the gun, so nothing here was tested as a tongue.

- [ ] **The tongue reads.** A pink line comes out of the notch at the front of the body, goes out at a steady 220 px/s and snaps back in, speeding up like a frog's tongue. Does it look like a tongue and not a laser? Is the snap crisp, and does the reach feel patient by comparison? Does it feel right after turning mid-air? Is one pixel high enough at 1x?
- [ ] **The frog tongue.** The tongue creeps (4 ticks, about 3 px), snaps out to the target, sticks for about 6 ticks with a slightly bigger pad at the tip, then comes back quickly and eases into the mouth. Does it read like a frog's at 1x, at full speed and in F7's slow motion? Does the stick read as grip, and not as lag? Does a wall in reach (room 7 from the exit-2 ledge, facing left) feel as quick to connect as before? Every number is in F2 (speed, snap, creep, creep reach, ramp, strike, return spring, stick time, sticky pad).
- [ ] **F7.** In a dev test with the panel shut, F7 runs the game at a quarter speed and says so on the toast line; again, and it is back. It does nothing with F2 open, the pause menu up, or in a normal game. In the web build (`?dev=1&room=7`) the browser doesn't take it (F7 can ask about caret browsing): if it does, say so and it moves. Slow motion is off again after a retry or End playtest, and is never saved.
- [ ] **Stick on a moving player.** Lash the wall and walk toward it at the same moment: the tip stays on the wall and the line shortens; it doesn't push into it.
- [ ] **The rate.** Mash X: nearly three lashes a second (the cooldown is 0.05 s), and no faster (the cooldown runs from the tongue being back in). Spammable enough, or too much? Tuning knobs in F2: Lash cooldown, Lash speed and Lash snap (the starting values are in `Abilities`). Raise Lash speed and the snap-back should feel faster too; set Lash snap to 1 and the return is as slow as the way out. A game saved before this change keeps 400 px/s: start a new game, or set Lash speed to 220 in F2, to feel the new base.
- [ ] **The length.** The tongue is 100 px from the first lash: room 7's wall (from the exit-2 ledge) and room 11's door wall can both be broken, with room to spare. In F2, set Tongue length to 10 and see the tongue stop short and the wall hold; 100 again and it breaks. Taking Tongue Climb (room 14) leaves it at 100, and a save from the 70 px days loads at 100.
- [ ] **Lash gates at 100 px.** The tongue now starts at 100 px (10 cells) from the first lash, not only after Tongue Climb, and every lash gate before room 14 was laid out for 60 to 70 px: room 12's `r12_column` and `r12_roof` up-lash (the slab and the token on it should still need the up-lash route from the platform, not be skipped), s2's breakable wall and room 16's `r16_heartwall`. Confirm a 10-cell lash skips none of the intended rides. A `tools/check.sh --solver` run at the next milestone covers it too.
- [ ] **Lashing while jumping.** Jump and lash to hit something higher. The tip stops at walls, moving platforms and Imprint platforms, and goes on past spikes. Turning round mid-lash pulls it in.
- [ ] **Landing.** The line comes from the mouth row of the squashed landing picture, a little lower. Does it look wrong for those few frames?
- [ ] **Old saves.** A save made with the gun still has the power (Tongue Lash) and the F2 loadouts made with Gun values come back with the same cooldown and speed.
- [ ] **Space jumps, X lashes, W and Up look up.** W and Up no longer jump and X does not jump. Is it comfortable with a direction held, and with the left hand on WASD and the right on Space and B?
- [ ] **Looking up.** Standing still, hold W or Up: Freddy looks up (pupils in the top row), with or without Tongue Lash. Walking, jumping and landing keep their pictures. The map still zooms on Up or W while it is held.
- [ ] **Looking up and down move the view after 1.15 s.** In room 7 (four screens tall), stand on a ledge and hold W or Up: the eyes change at once, and after 1.15 s the view glides up a quarter of a screen; let go and it glides back. S or Down does the same downward, with the lids lowered and the pupils half-height (one screen pixel tall, on the bottom of the eye). Tapping, walking, jumping or hanging from a tongue never moves the view, and it works on a moving platform (room 7's lift) and on a breakable. Both keys together do nothing. Room changes, death and the map or pause round trip show no sweep. A room one screen tall never scrolls.
- [ ] **Lashing up.** With Tongue Lash, hold Up or W and press X: the tongue goes straight up out of a notch on top of his head, and stops at a ceiling. A breakable wall overhead takes a hit. Turning round while it is out does not pull it in. X alone lashes the way he faces.
- [ ] **The cracks.** A wall looks cracked and breakable from across a room. Each hit flashes it and adds cracks, and the third shatters it cell by cell.
- [ ] **Standing on a wall.** An intact wall holds the player like any platform; once it breaks, they fall.
- [ ] **A wall grows back.** Leave room 7 and come back, die and respawn in it, and retry from F2: the wall is whole each time.
- [ ] **Room 7's pip.** Come in from room 11 (`?dev=1&room=11`), stand on the exit-2 ledge (the left two cells were removed), face left and lash the wall (two hits), then jump in for the pip. The roof is five rows higher than before, with the wall running floor to roof and the floor two rows lower than the original, flush with it. Walking off the ledge now drops past the box. The player cannot get in without the gun, by jumping or dropping.
- [ ] **Room 9's 3TM** gives Tongue Lash with the "NEW POWER" popup, "Tongue Lash" and the rows "Lash your tongue" and "Destroy breakable walls" (`?dev=1&room=9` with three tokens set in F2). Both rows are on the Controls page too.
- [ ] **Room 14's 3TM** gives Tongue Climb with the popup "Tongue Climb" and the rows "Stick to a wall (hold to hang)" (C) and "Hang from a ceiling" (W / Up + C), which are also on the Controls page once Tongue Climb is owned (`?dev=1&room=14` with three tokens set in F2).
- [ ] **F2.** Tongue Lash on/off, cooldown, speed and length apply and survive a retry and a named loadout. Wall strength (Player tab, below Classic Imprint): 1 breaks in one lash, 5 in five, takes effect at once, survives a retry, and End playtest resets it to 2.
- [ ] **The solver agrees (optional).** `tools/validate.sh` lists room 7's pip as needing Tongue Lash (via room 9's 3TM and its tokens) and passes. Nobody has played the whole route to the pip without dev tools.
- [ ] **Nothing odd:** lashing during a door slide, the map, the F2 panel or a save does nothing, and the tongue does not follow you into the next room.

## Double jump

Nobody has played this yet. Headless tests prove the rule (height, refill, priority), not the feel. Start `?dev=1&room=s1`, open F2, set Air jumps to 1 and Apply. Or play from a new game: the 3TM in room 4 gives it.

- [ ] **The feel at the top of a jump.** Hold jump, then press again near the apex: a second jump of the same size that rises about 10 cells in all. Does it feel natural, or floaty/snappy? Tuning knob: `air_jump_speed` in `movement.tres`.
- [ ] **Late in a fall.** Press jump well into a fall: it should still jump at once, from the falling speed.
- [ ] **Tap versus hold on the second jump.** Releasing early gives a short second hop.
- [ ] **A third press does nothing**, and a press just before landing still gives a jump on landing.
- [ ] **Refill.** Land on a floor, on a moving platform (room 7, 8, 10) and, with Imprint on in F2, on an Imprint platform: the air jump comes back each time. Spawning, respawning and warping also refill; crossing a door keeps what is left.
- [ ] **Walking off a ledge.** A press right after leaving is a normal jump and keeps the air jump; a press after a moment is the air jump.
- [ ] **Feedback.** The jump picture (legs thrown wide) from take-off to touch-down, the low landing picture for about an eighth of a second, and a puff of dust downward from the feet on an air jump.
- [ ] **F2 field.** Air jumps 0, 1 and 3, Apply, retry and a named loadout round trip. Lowering it mid-air takes the extra jumps away at once. Changing it does not clear placed Imprints.
- [ ] **Room 4's 3TM** gives double jump with the line "Double jump. Press jump again in the air.", and Imprint stays locked (no cursor platform).
- [ ] **Room 9's 3TM** (reached with `?dev=1&room=9` and three tokens set in F2) now gives Tongue Lash; see "Tongue Lash and breakable walls". No room gives a health pip from a 3TM any more.
- [ ] **Rooms 5 and 6 without Imprint.** Cross room 5's pit with double jump from the token platform (the left floor is a one-way landing, so you cannot cross back; both rooms are `trap: allowed`). Then try the rest of the world to room 10 and the 3TM in room 9 without Imprint: the validator says all 56 ledges are reachable, but nobody has played it.

## Fall presentation

The user confirmed the merged room 7 layout and the subsequent falling-performance fixes work in their browser playtest on 2026-10-25. The broader comparisons and edge cases below have not been individually confirmed.

- [ ] **The long fall with Imprint on and off.** Start `?dev=1&room=6`, enable Imprint to cross the wall, and release movement in the drop. The body stays steady while the room scrolls; moving the mouse does not hitch the fall. Compare on a high-refresh display if available.
- [ ] **Pause, retry and room changes.** Open/close F2 or the map during the fall, retry, die and respawn, and cross into s2. No camera sweep from an old position or drift during pause.
- [ ] **Cursor and placement.** Legal positions still show the dotted outline, blocked positions the cross; clicking while an Imprint stands does not replace it or restart its life. Try cooldown and shrinking in F2.

## Imprint lockout (legacy, dev tools only)

Nobody has played these yet. Headless tests prove the rule, not the feel. Use `?room=5` after the 3TM, or `?dev=1&room=5` with Imprint turned on in F2 (room 4's 3TM now gives double jump, not Imprint).

- [ ] **Clicking again and again.** While a platform stands, more clicks do nothing: it is not renewed and its clock does not restart.
- [ ] **The cross while locked out.** The cursor is the small × anywhere while a platform stands, and the dotted outline comes back once it has broken.
- [ ] **1.5 s is enough.** Room 5's pit both ways, and room 6's wall. The validator passes, but check the jump onto a platform and off it is not too tight in real play.
- [ ] **The clock at 1.5 s (Classic only).** The four dashes (one every 0.375 s) and the last-dash blink still read. Since the shrinking Imprint this is only in F2 with Classic Imprint on.
- [ ] **The cooldown at 0.2 s.** In F2 set the cooldown to 0.2 and Apply: after each break the × stays for about a fifth of a second. Does it feel fair, or should it stay at 0 (the default)? Also try 0.5.
- [ ] **Leaving a room or dying** with a cooldown running: the next room starts with no cooldown.

## Rooms 7 to 11 (the Imprint steps are legacy: dev tools only)

Start `?dev=1&room=6` with Imprint on in F2 (or later rooms directly with `room=<id>`).

- [ ] **Room 7's fall.** Steering hard right through room 6's hole: the wall keeps you on the left, and you land on the floor or the step, never in the first spike.
- [ ] **Room 7's climb.** Step, platform, then an Imprint while riding, to exit 1. Is the Imprint-from-the-platform jump fair?
- [ ] **Room 8 at 100 px/s.** Tricky but fair; the upper platform to the exit ledge needs the Imprint.
- [ ] **Room 9.** The lift, the Imprint across to the 3TM pillar, the Imprint up to the exit and the token.
- [ ] **Room 10's lifts.** Lift 1, 2, 3 timing at 60 px/s, then the Imprint to the shelf.
- [ ] **The loop.** 10 → 11 → 7's exit 2 → drop to the pip → exit 1 → 8 → 9, and feed the third token: Tongue Lash (and not Imprint 3 wide, as it was).

## Health pips

- [ ] **Room 7's pip.** Reached by dropping from exit 2, then lashing the wall that closes it in (see "Tongue Lash and breakable walls"). It reads as a plus that bobs, apart from tokens and pickups; taking it shows no line of text and it flies to the HUD, where the bar grows its first square. Then die on spikes: you come back on the last safe floor, not at s2, the square empties, and the next death goes to s2, which fills it again. In F2, set health and max pips, use +1 pip, Refill, Empty pips and Clear health, retry (the pip comes back), and round-trip it through a loadout.

## Half hearts

Nobody has played this yet. `?dev=1&room=7` or any room with spikes.

- [ ] **A death costs half.** Two full hearts take four deaths to Game Over. The right side of the heart in use blinks out, then the left; the half reads at 1x.
- [ ] **A pip and a save room.** A pip picked up while a heart is half fills the half and the new heart ends half. A save room fills every heart.
- [ ] **The switch.** F2, Tokens & hearts: "Half hearts" is on. Off, a death empties the whole heart (a half one too), and the pause line says "whole-heart hits". Retry keeps it, End playtest turns it back on.
- [ ] **Even-width hearts.** A half heart reads as exactly half, and the room pickup is the wider heart. A pip lands squarely on its heart, and a long row (Max hearts 28 or more) wraps inside the room's walls.
- [ ] **Old saves.** A save from before this change loads with the same hearts as it had. A named loadout from before it does too.

## The HUD

Nobody has played this yet. `?dev=1&room=2` (a token) or `?dev=1&room=7` (the pip; use F2 to give Tongue Lash), F2 to set tokens and hearts. A new game is two full hearts in a red rectangle with a small dark shadow up and left, and no tab or diamonds.

- [ ] **It stays put.** Top left, over every room, during door slides, deaths, a save, a 3TM feed and a title card; under the map, the pause menu and the dev panel. It reads over black space, and does not sit on a room's outer wall.
- [ ] **Tokens.** With no token there is no tab. The first token flies to a small red tab flush under the rectangle's bottom-left (with its own shadow, 4 tall, the diamonds right under the hearts' bar); the tab grows 4 pixels wider for each token (5, 9, 13 wide), and a diamond is drawn only for a token held. It is gold with no outline in the room, in flight and in the HUD, and flashes white then shows gold as it lands; the rectangle does not move. With one heart and three tokens the tab sticks out past the rectangle's right edge. With three, the next token stays in the room and nothing flies. Feeding a 3TM blinks the last diamond out, then the tab shrinks (and goes with the last token).
- [ ] **Hearts.** A health pip in a room is the same red heart as the HUD's. It flies to the frame, which grows a heart, then the heart flashes white and fills solid red. An empty heart is a red outline, black inside. A death empties half of the heart in use with a blink; on the last half it blinks out, Game Over shows, and the save room (s1, s2, s3) fills every heart left to right. Dying inside a save room does not.
- [ ] **Nothing fades and nothing is between pixels**, at 1280×720 and fullscreen. The flight is quick and reads as going *into* the HUD.
- [ ] **A reload, a retry or End playtest** shows the right counts at once with nothing flying.

## Imprint shrinking (legacy, dev tools only)

Nobody has played these yet. Headless tests prove the order, the timing and the solver, not the feel. Use `?dev=1&room=5` with Imprint turned on in F2 (or `?room=5` after the 3TM).

- [ ] **Rooms 5 and 6 with a 2-wide shrinking platform** (the new start; use `?new-game=1` or F2, since an old save keeps 3). Room 5's pit both ways and room 6's wall can be crossed. A block goes every 0.75 s, the one farthest from where you clicked first, and the one nearest you lasts to the end.
- [ ] **The blink warning.** The next block blinks in its last quarter second and the footing under you does not change while it does. It reads, and it is not annoying.
- [ ] **The dotted border.** A placed platform is a white block with a black dotted inner border, and it looks different from the white dotted cursor outline.
- [ ] **Per-block shards.** A shatter at every block going is not too busy.
- [ ] **The order follows where you stood.** Click from the left of a platform: it shrinks toward the left. From the right: toward the right. Standing right under its middle, the block you face lasts. Moving after the click changes nothing.
- [ ] **Freddy, the facing and the token lines.** The frog's notched front is the way you last went (right, left) and it mirrors at once; tokens as 2 x 1 lines, two stacked bottom to top opposite facing (one pixel inside the edge, one clear row apart) and the third in the middle beside them; all read at a glance and none clash (with "Show token marks on Freddy" on in F2; they are off otherwise). Check with 0 to 3 tokens (the Imprint line is never drawn). A respawn or warp faces right. Use F2 to set 0–3 tokens and remove them; turn both ways, retry, and round-trip the count through a named loadout.
- [ ] **Landing on a block that goes early feels fair.** The solver only counts the last block; in play the others help. Landing on one that is about to go should not feel like a trap.
- [ ] **Classic switches cleanly both ways.** In F2, Player tab: Classic on gives full-width platforms with dashes, off gives shrinking, and toggling clears the platforms. The pause menu's dev line says "classic imprint". End playtest turns it off.
- [ ] **Widths 1, 2 and 5 in F2.** Width 1 never shrinks; widths 2 and 5 keep the block nearest where you clicked from. The total time stays 1.5 s.

## Save rooms

Nobody has played these yet. Use `tools/build_web.sh`, `tools/serve.sh` and `?new-game=1` for the first.

- [ ] **Room s1 on a new game.** The door in the right wall is blocked and the machine stands open, a split sphere on the middle platform. Jump up to the platform: as soon as you are in front of it you hop into the middle, it closes and spins, a "Game saved" line shows, the blocks shatter, and you are popped out on the far side, in about 1.2 s. Check the hop, the spin and the pop read well, the time feels right, and the close horizontal lines read as a shaded ball and not like a door's halo.
- [ ] **Entering from the other side.** Leave by the door, come back in, and enter the zone from the right end of the platform: you pop out on the left.
- [ ] **Once per visit.** After a save, walking back and forth in front of the machine does nothing, and the sphere stays closed. Leave s1 and come back: it is open again and works once more.
- [ ] **Dying in room 5.** On your last half heart you come back in s1 inside the closed sphere, which spins as it does for a save, then opens and pops you out to the right, with no "Game Saved" text and the door open, after the Game Over screen below. The whole route to room 5 is walked again.
- [ ] **Reload** (a plain reload, not `?new-game=1`) after getting as far as room 5 or past the 3TM: you start inside the machine in s1 (it opens and pops you out to the right) with Imprint and the tokens you had, and rooms you took things in still have them gone.
- [ ] **An old save.** If you have a save from before this change, a plain reload carries it over: you start in s1 with the door open.
- [ ] **F4, `s`, `1`, Enter** warps to s1 when dev tools are available, and `?room=s1` starts there with the door blocked.

## Moving platforms

Nobody has played these yet. `?room=7` starts on room 7’s safe landing beside the platform (with no Imprint and no tokens; neither is needed here).

- [ ] **Getting on.** From the clear floor inside the door, jump onto the platform while it waits at the left. The platform's top is four cells above the floor, a full jump. Check the 0.2 s wait reads as a wait, and whether the jump is too easy or too hard (row 66, one cell higher, is as high as a full jump reaches).
- [ ] **Riding.** Stand still and ride it out to the wall and back. At 75 px/s each way takes about 1.47 s. Check it looks smooth (it moves on physics time, with interpolation), and that the player sits still on it and does not jitter or slide.
- [ ] **Walking on it** while it moves, both ways.
- [ ] **Jumping off it while it moves.** `inherit_platform_velocity` is off (it was on for one build, while lash up shared the jump key), so a jump or a step off the end keeps only your own speed: a jump straight up goes straight up and the platform goes on without you. Is it easy to land back on it, and to hop between the strip and the platform? Set it to true in `src/player/movement.tres` to compare (it was tried on and turned off).
- [ ] **Getting off.** Step off its left end onto the clear floor as it gets back. With a 0.2 s wait this needs you to be at its left end when it arrives. Too tight? Try a longer `pause=` in `data/rooms/7.txt`.
- [ ] **Its speed.** Try other `speed=` values in `data/rooms/7.txt` (it is 75 px/s now; the user first asked for a 1.5 s trip, 133 px/s).
- [ ] **Dying.** Fall off into the spikes: on your last half heart you go back to your save room (s2 if you saved there). Coming back, the platform has started over, waiting at the left.

## Respawn

The safe-floor respawns below happen when the player has a spare heart. Use `?dev=1`, set hearts to 2 or more in F2, and leave retry-on-death off to try these. `hazard_test` also covers them.

- [ ] **Dying right after a door.** The respawn spot may be in the previous room. Check that it feels right, and that you do not die twice.
- [ ] **A respawn that is not safe.** Make one by standing on an Imprint over spikes and then dying; you were shown this fixed. Also try standing half on a ledge and half on an Imprint.
- [ ] **Falling out of a room** through a hole in the floor that leads nowhere.
- [ ] **The step-back.** If you can make two deaths in a row, check that you end up on real floor and not in a loop.
- [ ] **Dying in a locked room** (room 2, before the token). You come back inside room 2, not in room 1.

## Resolution (640×360)

Not yet played by a person. `tools/pixel_check.sh` passes (the world is on the grid and equal to the 320×180 baseline), so these are about how it feels.

- [ ] **It looks the same.** At the default 1280×720 and fullscreen, the world is the same blocky picture it was: walls, the player, spikes, tokens, the save machine, halos. Nothing is smoother or thinner.
- [ ] **It moves the same.** Jump, land, run, ride room 7's lift, cross a door: the same stepping, with no shimmer in the player or the walls. Compare a door slide: it is steadier than before, which is intended.
- [ ] **The text is sharp.** The toast, "Game Saved", "Game over", F3, the F2 panel on each tab, and the map's room ids (in dev mode) are crisp pixel text in Pixel Operator 8, hard-edged with no blur at any window size, and nothing is clipped or overlapping.
- [ ] **The map.** Open and close it: the panel grows a little finer than before, and that is expected. Zoom through all three levels.
- [ ] **Imprint aims where the mouse is.** The cursor platform and the placed platform land on the cell under the pointer, at 1280×720 and fullscreen.
- [ ] **Window fit.** A maximized browser window on a 1080p screen shows the game at 1280×720 with wider borders, and not at 1600×900 as before. Fullscreen fills the screen. Say if a window size you use now feels too small.
- [ ] **Frame rate.** F3 stays at 60 FPS in the browser, including fullscreen on a large screen.

## Dev playtesting

Automated catalog/session/UI tests pass only after the full check gate. A native
panel render is a layout check, not a completed human browser playthrough.

- [ ] **Activation.** `?dev=1&room=7` in the release browser build and `--dev --room=7` natively; F2 and the pause menu's Dev tools item open/close, Escape cancels, F4 finds ordinary and save rooms. Without `dev=1`, release tools stay unavailable.
- [ ] **Launch codes.** In the release browser build: `?dev=1&room=7` has no powers; `?dev=11&room=7` has double jump (a second press in the air jumps, and F2 shows Air jumps 1); `?dev=111&room=7` adds Tongue Lash (X lashes); `?dev=1111&room=7` adds Tongue Climb (C sticks to a wall); none of them shows a "new power" popup. `?dev=1111&room=18&hp=4` starts in room 18 with all three powers and 4 full hearts in the HUD and the tongue at 100 px; die with auto retry on, or F2 Retry, and it comes back the same. `?room=7&hp=3` (no dev) gives 3 hearts and no powers; `?hp=3` alone is a normal game with the normal hearts, and `?dev=2&room=7` is not dev mode (no F2). A normal save is untouched by all of them.
- [ ] **Player tab sections.** F2: Tokens & hearts is open and the rest are folded. Click each title (Movement, Tongue Lash, Imprint, Debug view) to open and fold it; the arrow turns, the page scrolls only when needed, and nothing is cut off at the right edge. Change a value in a section, fold it, press Apply: the value still applies. Close and reopen F2: the sections you left open are still open. Wall strength is under Tongue Lash, Classic Imprint under Imprint.
- [ ] **Save isolation.** Start with a known normal save, cheat, collect, feed a 3TM, use a save machine, warp, die and retry. End playtest/reload normally: the original save remains. Test `dev=1&new-game=1` without losing it.
- [ ] **Powers.** Tokens add/fill/empty; hearts and max hearts (+1 heart, Refill, Empty hearts, Reset hearts; max hearts is at least 1), shown in the HUD at once; Imprint on/off, width, duration and active count up/down. Invalid fields do not partly apply. Bounce is explicitly unavailable.
- [ ] **The Tab map in dev mode.** Hold Tab: every room is drawn (all 12, with doors joined) with its id written in it, legible at each zoom level and over the grey current room, at all three zoom levels, even in a fresh test. Without dev tools (a release build with no `dev=1`), only visited rooms show.
- [ ] **Input and pause.** Edit while a platform moves or an Imprint ages: both stop. Close while holding movement/jump or clicking: no unintended input. Map and panel do not unpause each other. F2 during a save/3TM/door animation waits, and a second F2 cancels.
- [ ] **Retries.** Start in one room, collect/spend things and walk elsewhere, then retry: original room/progression return, tuned powers persist, health/tokens refill, moving platforms restart. Try with retry-on-death both on and off.
- [ ] **Door bypass.** Locked rooms 2 and s1 open without taking/saving. Switch off away from the doorway: requirements return. Switch off in the doorway: it refuses. No opening appears through a sealed wall.
- [ ] **Loadouts.** Create/update/select/rename/delete. Select stages values until Apply. Reload the browser: saved names persist separately from progression. Reuse one loadout in different rooms.
- [ ] **End playtest.** Normal save resumes at its usual save room; no-save case starts normally. Refreshing a URL still containing `dev=1` starts another fresh test.

## Debug tools

- [ ] **F4, a room number, Enter** in the protected room picker, in a real window. Digits, Escape, a room that does not exist.
- [ ] **A load-error overlay.** In a debug build, break a room file on purpose (a bad `exits:` line is a good one) and see the errors appear on screen. Never seen outside of tests.
- [ ] **`godot --path . -- --room=3`** on the desktop build. A room started this way uses no save, so tokens and the 3TM start empty.

## Rooms from drawings

- [ ] **The whole drawing-to-room routine on a real drawing.** Nobody has run the protocol in `AGENTS.md` on a real photo. Expect to change the instructions after the first try: how a drawing is read, how rounding is reported, what the key should look like.
- [ ] **A drawing with a token, a 3TM, a hazard and a locked room in it,** to try the legend lines and the cheat-sheet. The key for a 3TM and for "doors blocked until the pickups are taken" is new.
- [ ] **A room of two or more screens** and a room with a door that spans a screen boundary, drawn by hand.

## The solver

- [ ] **A room that the validator calls shut but that a person can open.** The search tries a fixed set of jumps (Imprint is not modelled). If you find a way across it did not try, we know which one to add. Room 5's pit is the best place to try: it might be crossable from the floor with two platforms in a row.
- [ ] **A room that the validator opens but a person cannot.** The search ignores the limit of three tokens, and does not treat a blocked doorway as a wall for a body falling through a chain of doors.
- [ ] **Validator time (optional; the solver is run only at milestones).** On 2026-10-22, `tools/validate.sh --no-cache` took 13.5 seconds for 7 rooms and a warm cached run took 1.5 seconds. Before the room merge, with 9 rooms and room 8's moving platform it took about 32 seconds cold and 8 warm (main was already at 28 and 8 before the platform). It keeps what it works out about each room in `build/solver-cache/`. Check the numbers again as the world grows. Edit one room and run it again: only that room should be redone (the `cache:` line says how many). If an answer ever looks stale, `tools/validate.sh --no-cache` or deleting `build/solver-cache` gives the answer from scratch.

## Movement and doors

- [ ] **Room 2 to room 3.** Cross both ways at different speeds. The floors and two-cell openings line up with no drop, and room 3's entrance still cannot skip the staircase to its token.
- [ ] **Room 7's shaft.** It is one screen wide and four tall. The opening and 7-shaped obstacle in room 6 are three cells farther right. Release movement during the fall: land on the clear left floor, then walk left into s2. Check the right-hand spikes and moving platform are in this same room, and the map has no separate room 8. Try `?dev=1&room=6` with Imprint enabled, then retry the fall.
- [ ] **The up-boost** of 180 px/s at ceiling doors: helps, or feels like a jump pad. The validator would still pass with a much weaker boost, because it only checks that some entry through the door lands.
- [ ] **Doors that are not level,** and a door with a wall right behind it.
- [ ] **Every way into a door,** not only the one the validator tried: slow, fast, from above, from the side.

## Menus, pause, popups and title cards

Nobody has played these. Headless tests prove the logic, not how they look or feel. Use `tools/build_web.sh` and `tools/serve.sh`, then http://localhost:8060 (and the published site after the merge).

- [ ] **The cursor.** It is visible everywhere: the main menu, the pause menu, the F2 panel and while playing (after Resume, after the panel closes, after a popup or Game Over). The game never reacts to the mouse in play: moving or clicking over the canvas does nothing.
- [ ] **The main menu.** It shows first, with "Freddy's Fall" and the items. Mouse hover selects (inverted box) and a click picks. Up / Down / W / S move and wrap, Enter and Space pick.
- [ ] **Start Game, Continue, New Game.** With no save: Start Game and Controls. With a save: Continue (resumes at the last save machine), New Game (asks first, No is selected, Esc answers No; Yes starts over) and Controls.
- [ ] **`?new-game=1`** erases the save and shows the menu with Start Game. `?room=7` and `?dev=1&room=4` skip the menu.
- [ ] **Controls and Back.** The page lists Move, Jump, Map, Map zoom and Pause as key pictures with what they do (arrows drawn as arrows). Does it read well at 1280×720 and fullscreen?
- [ ] **Pause.** Esc and P open the pause menu and close it; the game is frozen and dimmed behind it. Resume, then Space does not lash or jump. During a door slide or a death the pause waits for it to end. It does not open over the map or the F2 panel.
- [ ] **Pause, Controls.** The same page, plus a row for each power you own (double jump after room 4's 3TM, Lash after room 9's). Esc or P goes back to the pause list.
- [ ] **Pause, Main menu** then Continue: back at the last save machine with everything still collected.
- [ ] **The power popups.** Room 4's 3TM (double jump) and room 9's 3TM (Tongue Lash) pause the game on "NEW POWER" with the key picture and "Press any key to continue". Any key (a letter, Space, an arrow, Esc) dismisses it after a moment, and play resumes without that key also jumping or lashing. A mouse click and F2/F3 do not dismiss it. F2 edits show no popup.
- [ ] **The room 7 title card.** The first drop from room 6 shows "Freddy's Fall" as the slide starts and it is gone about as Freddy lands. It does not show again after a reload or a second drop. A new game shows it again. Does the timing feel right, including after a double jump?

## Published site

- [ ] **After the first deploy and after any change to the deploy workflow,** open https://kvelury.github.io/freddysfall/ on your own machine. The game loads, a door takes you to the next room, a reload keeps the save, and `?new-game=1` starts over.
- [ ] **A first visit on a fresh browser profile** loads in a reasonable time (the `.wasm` and `.pck` are about 10 to 15 MB compressed) and plays audio after the first click.

## Things that were never built, so there is nothing to test yet

Room 7's title card and its 3TM, gamepad and keyboard aiming, touch input, sound, the softer palettes, L-shaped rooms, the map panning, a second kind of token or a bigger pocket, and authored pickups/machines for Imprint numeric upgrades, plus bouncing. Width, duration, the cooldown and multiple active platforms already work and can be set through dev tools. Width and duration are read when a platform is placed, but no room gives either upgrade now (the width pickup went with the old room 5), so Imprint is the only upgrade you can get today.

## Game Over and Game Saved

Nobody has played these yet. Start a normal game (`http://localhost:8060`) for Game Saved, since test sessions hide it. For Game Over use `?dev=1&room=5`, or walk to room 5's spikes.

- [ ] **Game Saved.** Walk into the sphere in s1: "Game Saved" fades in at the middle of the screen as it closes, holds a moment and fades out, without stopping the spin. Is it readable over the platforms and the sphere? Does it feel too big or too small?
- [ ] **Game Over.** Touch room 5's spikes on your last half heart (the heart blinks out first): after the shatter the screen fades to black, "GAME OVER" and "Press any key to continue" come up. Does the fade feel too slow? Any letter, Space, an arrow or Esc continues after a moment; a mouse click and F2/F3 do not.
- [ ] **The keys.** Enter, Space, W, Up, Escape and a left click go on, as on the new power screen (Escape does not also open the pause menu); other keys do nothing. Mashing in the first moments does not skip it.
- [ ] **Coming back.** The save room fades in from black, the sphere spins and pops you out to the right. The HUD hearts are refilled.
- [ ] **With a spare heart.** Set two hearts in F2 and die: no screen, back on the safe floor with one. Die again: the screen.
- [ ] **Early deaths.** Before room 7's pip, every death in rooms 3 to 6 shows the screen. Is that too much?
- [ ] **Dev retry.** "Retry on death" in F2 skips the screen.

## Red HUD bar and bigger pickups

Not played by a person yet. Use `?dev=1&room=7` (F2 "Max hearts" for a long or wrapped bar).

- [ ] **How the bar reads.** Is a black outline (full) against solid black (empty) on the red bar easy to tell apart at a glance? Does a death's blink read, and does the save room's refill?
- [ ] **A pip landing.** The red bar grows a heart's width, then a white heart settles into a black outline.
- [ ] **Sizes in a room.** The health pip (12×9) and the token (11×12) look about the same size next to each other. Is the token too big beside a 3TM's openings or the upgrade pickup?

## Controller and Settings

Nobody has played these. Test with a real pad: an Xbox-style pad and a PlayStation pad if you have both, on Mac and on PC, in the desktop build and in the served release web build (`tools/build_web.sh`, `tools/serve.sh`, Chrome and Safari on Mac, Chrome or Edge on Windows). A browser sees a pad only after its first button press, so press a button first.

- [ ] **Move and jump.** The left stick and the D-pad run left and right; a light tilt runs as fast as a full one. The bottom face button jumps (hold for higher), and again in the air for double jump.
- [ ] **Lash and climb.** The left face button and R1 lash and never climb. With Tongue Climb on (F2), the top face button (Y / Triangle) and R2 climb; check R2 in the browser build. Stick up (firmly) with either goes up; running with the stick slanted a little up still goes sideways.
- [ ] **Map.** Holding L1 shows the map, letting go closes it; stick or D-pad up and down zoom while it is held.
- [ ] **Pause and menus.** Start pauses and resumes. The stick or D-pad moves in the main menu and pause menu, A picks, B goes back. The footer shows the pad's button names.
- [ ] **Popups.** A new power and Game Over say "Press any button to continue" after a pad was used, and "key" after a key; a button closes them, a stick push does not.
- [ ] **Button names.** The popups show the pad's own names (A / X on an Xbox pad; Cross / Square drawn as pictures on a PlayStation pad; L1 / R1 against LB / RB). Do the drawn face buttons read?
- [ ] **Select opens the dev tools.** With `?dev=1&room=<id>`, Select / Back opens the panel and again closes it. In a normal build with no dev, it does nothing.
- [ ] **Settings, keyboard.** Main menu Settings, then Controls: the Keyboard tab lists every action with two slots. Pick Jump, press Z: Jump is Z and Space no longer jumps. Pick Lash and press Z: they swap and the page says so. Esc cancels a capture. Reset to defaults restores the tab only.
- [ ] **Settings, controller.** The Controller tab does the same with buttons (Start and Back cancel; a short stick push is ignored). Rebind jump to Y and check it in play.
- [ ] **Saved.** Close and reopen the game (and reload the web page): the changes are still there. New Game does not reset them.
- [ ] **From the pause menu.** Pause, Settings, Controls, change something, Escape out, Resume: the game uses it at once and does not jump or lash from the key that was just bound.
- [ ] **Is the page readable?** Eleven rows fit on the 320 x 180 screen in the main menu and the pause menu. Is the selected slot easy to see?
- [ ] **A second pad.** Connect two pads (or a pad that is not the first one the system sees): both move, jump, lash and pause.
- [ ] **A and B in every menu.** A picks and B goes back on the main menu, Settings, Controls, and the pause menu (B on the pause list resumes). B in play does nothing.
- [ ] **Start stays Pause.** On the Controller tab, try to give Pause another button, and to give Start to another action: Start always pauses and never does anything else.
- [ ] **Rebound Enter and Space.** Bind Look up to Enter and Look down to Space: the menus (main, pause, Settings) still pick with them, and Up / Down still move.

## Up with C and X, and room 16

Nobody has played these yet. `?dev=1&room=16`.

- [ ] **Up in a jump.** With Tongue Lash, jump while holding Left or Right and Up and press X: the tongue goes straight up every time, and with Tongue Climb so does C. Without Up, both go sideways.
- [ ] **Holding Up + C hangs from a ceiling.** Freddy hangs while C is held; Up can be let go once the tongue is out.
- [ ] **R2 closes popups.** On the Tongue Climb popup and Game Over, pulling R2 (or L2) continues; one already held when it appears does not until let go and pulled again.
- [ ] **Rebinding and an old file.** C, Y / Triangle and R2 can be rebound under "Tongue climb" in Settings. A browser with controls saved before this change keeps them and never puts two actions on one key; if C or Y was already used, climb shows "-" until bound.

## Map door marks and hint popup

Nobody has played these yet. Normal play (no `?dev=1`).

- [ ] **Room 2's token shows a popup.** Taking it opens THE MAP with the map key (and the zoom keys) drawn, pauses the game, and any key closes it. No toast.
- [ ] **Doors are red until used.** Hold the map: each door of a visited room is a red gap in its outline.
- [ ] **Using a door turns it green.** Go through one: both its gap and the far room's gap are green, with a connector between them.
- [ ] **Zoom.** The red and green gaps stay visible at Out, Middle and In.
- [ ] **Dev mode** (`?dev=1`) shows the plain white map with every connector.
- [ ] **An old save** shows green doors between rooms it had visited.

## Zoomed-out rooms (16, 18 and 19) and Camera view

Nobody has played these yet. Release web build, in an ordinary browser window.

- [ ] **Walk 16 into 18.** The view widens over the door slide, then room 18 shows top to bottom and scrolls only sideways. Is the glide acceptable (uneven pixels for half a second)?
- [ ] **Room 18 into 19 and on.** Room 19 scrolls vertically; hold look down: the view moves a quarter of the view (90 px). Back out to 16: it zooms in again.
- [ ] **Is the zoomed room playable?** Freddy is half the size on screen. Can you read the jumps, spikes and platforms in 18 and 19 at your usual window size and fullscreen?
- [ ] **Die in 18 or 19**, and use the game over Continue: you come back at the zoomed view, no glide.
- [ ] **Camera view (dev).** `?dev=1&room=3`: F8 shows 1 screen, then 2 screens (room 3 centred with black around it), then the room's own again, each with a toast. F2, Debug view: the same three buttons. It does nothing with F2 open. Retry keeps it; End playtest clears it.
- [ ] **Resize the window while zoomed.** The picture still scales by whole numbers and stays sharp.

- [ ] **Every room is reachable and escapable in a fresh save.** The author plays each room (`?dev=1&room=<id>` for a quick look, then the real route); the solver is optional and does not stand in for this.

## West wing reroute (s4 → 18 → 16 → 19)

- [ ] **Walk it.** `?dev=1`?dev=1&room=s4`, save, take the left door into 18:room=s4`, save, take the left door into 21 and on into 18 (written before room 21 existed): you land on the entry slab with no gap beside the wall. Cross 18, take its lower-left door into room 16's top-right, cross 16, take its bottom-right door into 19 (now mirrored, spinners turn clockwise).
- [ ] **Room 18's lowered exit.** The exit ledge and door are 13 cells lower than before: is the lift ride to it still fair?
- [ ] **Room 19 mirrored.** Is every hazard on the side you expect (cross arms, bar, shelf spikes, ferry running right toward the column)?
- [ ] **Room 17 and 16's left door are gone.** The map shows no room above s4 and no door on 16's left wall.
- [ ] **Room 19 into 20.** From 19's exit ledge on the right wall, walk through the door into the empty room 20 and back.

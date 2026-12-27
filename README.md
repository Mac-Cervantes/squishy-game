# Squishy Carnival

A Roblox collecting game set at a night carnival: drop a coin in the capsule machine, pop the capsule,
collect cute squishies, and show them off in your own tent shop.

Design plan: https://claude.ai/artifact/Q1vkFMXrFyuQcEtehMRvQW

## What is built (step one: the opening two minutes)

- **The carnival.** A plaza with a big capsule machine, 8 striped tent shops in a ring, strings of
  coloured bulbs, a Ferris wheel and a big top. All built from code, at night, with music.
- **The capsule machine.** Coin flies into the slot, the crank turns, capsules rattle in the dome, one
  drops into the tray. Bulbs chase around the machine. Every step has its own sound.
- **The full-screen opening.** The capsule drops in front of a shiny background with turning light
  rays. Tap it three times: it shakes harder and light in the rarity's colour leaks from the seam. Then
  it pops with a party horn, bell and confetti, and the squishy bounces out. Rare or better adds a
  crowd, a fanfare and coloured spotlights. Legendary adds a drum roll, fireworks, a rainbow background
  and a message to the whole server.
- **The reveal card.** Name, rarity, set, NEW! or "You have 3", Dex count, what it earns on a shelf,
  how rare the pull was, and Open another / Done buttons. Hold the squishy to squish it.
- **A new player's first minutes.** One instruction at a time. Three free capsules (the first is always
  a Rare Bunny, Dragon or Whale), then a gold arrow and a line of light lead to their tent. Stocking the
  shelf starts Coins popping out, and the Dex opens once by itself.
- **18 squishies in 5 rarities (90 to collect).** Each has its own model, taken part for part from
  the approved pictures. Common is plain, Uncommon pastel two-tone, Rare sparkles, Epic has a glowing
  halo, Legendary is rainbow and bigger.
- **Shelves earn Coins.** Your tent shows your 8 best squishies and pays every 5 seconds. Tap a
  squishy on a shelf to squish it.
- **Basic capsule for 100 Coins** with a labelled Odds button listing every outcome and its exact
  chance, and a lucky streak: a Rare or better at least every 10 capsules, with the count on screen.
- **Squishy-dex.** Squishies you have not found show as dark shadows.
- **Saving** with DataStores: autosave every 60 seconds, and a failed load never overwrites a save.

- **Two free capsule rides** (`src/server/Rides.lua`), where you are the ball. Get on at a gate in the
  plaza. **Capsule Drop** (west): a spring shoots you up the side of a tall peg board; you fall through
  pegs and pinball bumpers, bumping other players, into seven slots. The middle slot wins one free
  capsule (at most once every `Config.RideGrandMinutes`);
  the slot each side of it is a cannon that fires you across the map onto a splat board, and you land
  back at the capsule machine. **Capsule Spin** (east): a round board with a launch rail, spinner
  wheels and catcher cups. No Coins or Robux in or out. Not yet seen in Roblox: bounce, speeds and
  timings are first guesses, marked "tune" in the file.

Not built yet (later steps of the plan): the store and Robux capsules, the claw machine, the other 22
squishies, selling, fusing, trading, watching a friend open, the emoji bar, the squishy pit.

Every price, chance and payout is a first guess in `src/shared/Config.lua`.

## Layout

- `src/shared` - `Config` (numbers to tune), `Squishies` (the catalogue), `SquishyParts` (generated
  model data), `SquishyBuilder` (builds and squashes a squishy)
- `src/server` - `Main` (capsule rules, tents, payouts), `World` (builds the carnival), `Data` (saving)
- `src/client` - `Main` (buttons, machine, shelves, guide arrow), `Opening` (the full-screen opening),
  `Panels` (Dex and Odds windows), `Audio` (every sound and where it came from), `Ui` (helpers)

## The one ladder (2026-12-26)

Rarity is now one roll on one ladder: Common, Uncommon, Rare, Gold, Rainbow, Glow (`Config.Rarities`, six
levels). Epic and Legendary are gone, and Gold, Rainbow and Glow are no longer a separate colour roll. Each
squishy has one home tier (`tier` in `Squishies.List`) and a capsule only gives it there or as its Gold, Rainbow
or Glow version. The dragons are the chase squishies, each with one level and a small `weight`. The Squish Press
stops at Rare. Old saves are carried over on joining (`migrate` in Main.server.lua, `data.ladder`). The Odds
list (`Panels.showOdds`) and the double-sided board by the machines (`World.lua`, `oddsBoard`) both read
`Squishies.odds`. Where older notes in this file say Epic, Legendary, `min` or a colour roll, this replaces them.

## Shelf spots and goals (2026-12-27)

A new player's shelf has three spots (`Config.StartSpots`); a green pad on the tent floor sells spots 4 to 8
(`Config.SpotPrices`, stepping on it buys; `buySpot` and `showSpots` in Main.server.lua, the pad and cubby tags
in `World.lua`). Players from before keep all eight. A "next goal" line under the Coin counter counts different
squishies toward `Config.Goals`; each goal's prize is collected on a card (`Panels.showGoal`, remote
`CollectGoal`).

## Build and publish

    rojo build -o SquishyCarnival.rbxl

Then publish the file to the place (Roblox Open Cloud place publishing, or open it in Studio).
Set the place's **Server Size to 16** in the Creator Dashboard: there are 16 tent shops per server.

## Check before publishing

    LUAU=/path/to/luau sh tools/check/run.sh

This plays the whole opening against a stand-in Roblox world: a new player joins, opens the three free
capsules, stocks the shelf, earns Coins, pays for a capsule, leaves and comes back. It also opens 3,000
capsules to check the odds. Every class, property, method and Enum the code touches is checked against
Roblox's public API list, including value types. A line starting `FAIL` means do not publish.

It cannot prove how things look or sound in Roblox. For a rough look without Roblox:

    (cd tools/render && npm i three)
    LUAU=/path/to/luau sh tools/render/run.sh

draws the carnival and each screen into `tools/out/`. These are stand-in drawings from the game's own
parts and layout numbers, not Roblox screenshots: no Roblox lighting, no text on signs, no particles.

## Adding squishies

The models come from `tools/samples.html`, the scene that drew the pictures Mac approved. Add a builder
there, run `node tools/gen-parts.js`, and add a line to `src/shared/Squishies.lua`.

## Added after the opening (2026-12-22)

- Gift Shop booth behind the machine: tent decorations for Coins, five Robux game passes (ids in `src/shared/Decor.lua`), and two earned ones (Trophy Case at 10 in the Dex, Champion Statue at 30). Decorations are for show only.
- Five-star rarity banner (`Ui.stars`) and a squish burst per rarity (`Ui.burst`), because young players cannot read rarity names.
- Capsule colour shows the set (`Config.SetColours`).
- Walking into your tent stocks the shelf (no button). The capsule button shows Coins so far out of 100.
- Buddy: your first squishy follows you; tap one in the Dex to change it.
- Emoji bar: six faces shown over your head.
- One-time Starter Decor Pack offer after 5 capsules.
- Mac's rules: nothing may make capsules easier to get, no new Coin sources without asking, new squishies need a picture approved first.

## Added 2026-12-23

- Gift shop vendor: a Roblox avatar (World.VendorLook) who waves when a player walks up.
- My Tent sign on each tent's front right post (owner only): ten free paint colours (Config.TentColours) and two
  Coin upgrades in Decor.List with `upgrade = true`: Grand Trophy Case (30,000) and Second Floor (50,000). Their
  display spots show squishies but earn no Coins. The earned Trophy Case now stands outside the tent.
- Emoji row: a dance button (Roblox's three dances). After a reveal the player cheers and the new squishy floats
  over their head for everyone (remote ShowOff, player attribute "ShowOff").
- Odds 80 / 17 / 2.7 / 0.27 / 0.03, lucky streak at 300, gift shop Coin prices ten times higher.
- Colours: `src/shared/SquishyLooks.lua` (generated by tools/gen-parts.js). Every capsule rolls a colour apart
  from rarity: Rainbow 0.2%, Gold 1%, else an everyday colour (Config). Saved in data.colours / data.look; the
  Dex has colour dots (remote SetLook). Rarity now shows as flair around the squishy (SquishyBuilder).
- Chase squishies: `min` in Squishies.List. The Dragon is Legendary only.

## Added 2026-12-25: the Squish Press

- A press machine on the east side of the plaza (`World.press`, model `SquishPress`). You keep one squishy; five extras of the same squishy at the same stars press into one at the next stars, up to 5 stars. The result is always the same (no chance), and it is never Gold, Rainbow or Glow. Fees in Coins by the stars put in: `Config.PressFee` (100, 500, 2,500, 10,000). Server rule: `PressSquishy` in `Main.server.lua`.
- The slam is played by every client near enough (remote `Pressed`): five small ones under the plate, a fast slam, steam, then the new one springs up with confetti and its stars. It also gets a line in the feed.
- The press screen (`Panels.showPress`) lists what you have extras of with a counter up to 5; the Dex shows the same counter on each card.
- The fee can be paid with Robux when the player is short of Coins: one Developer Product per level (`Config.PressProducts`). It pays the fee only; the five extras are still needed. A paid fee is kept in `data.pressPaid` until used.
- The four light poles beside the ride gate and the press stand further apart (Mac: "give the machine and ride some space").
- **The ride gate stands out** (Mac: "the ride entrance gets lost in the background tents"). It stands in a doorway
  between the two west tents (`tentAngle` in World.lua leaves the gap), with pillars 32 high, a lit name board above
  the tent roofs, 32 chasing bulbs and two sweeping searchlight beams (see-through rods, not real lights; run on
  each client), and a paver walk from the rug to the pad. Shop names and hammer signs show only within 45 studs
  (your own shop's name from anywhere). No string of bulbs crosses in front of the gate.

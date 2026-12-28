# The Bell Beneath

A standalone 2D gothic action-platformer prototype. The player descends into a
buried cathedral, learns its bell's checkpoint ritual, and faces the Bell-Warden.
The creative direction takes broad inspiration from classic gothic platformers,
Hollow Knight, the original Prince of Persia, Dark Souls, and Jump King:
readable attacks, deliberate movement, vertical exploration, and a tense
checkpoint loop.

This is a new project in its own folder and Git repository. It is not part of, or
based on, any earlier game project.

## First playable slice

- Move with **A/D** or the arrow keys; jump with **Space**, **W**, or **Up**.
- Dodge with **Shift**, guard with **Q**, and strike with **J**.
- On touchscreens, use the on-screen arrows to move, jump, and dodge; the
  left side is a D-pad and the right side is a PlayStation-style face-button
  diamond: **X** attacks, **Square** guards, **Circle** interacts, and
  **Triangle** cycles styles. The D-pad moves left/right, jumps up, and dodges
  down; no virtual joysticks are used.
  The larger controls sit in a translucent strip at the bottom of the screen.
  Their touch targets extend past the visible buttons, and player strikes have
  slightly wider hitboxes to make mobile combat more forgiving.
  On the Web version, tap the game to enter fullscreen and hide the browser
  bars; portrait mode also requests landscape orientation when supported.
  If the browser blocks either request, enter fullscreen or rotate the phone
  manually.
- Reach the brass bell and press **E** to attune it and awaken the Bell-Warden.
- Dodge or guard its telegraphed attacks, then strike during its recovery.
- Strikes and guards are exclusive actions. A guard must face the attacker;
  successful blocks still cost stamina and cause a small amount of damage.
- Change fighting style between actions: **1** for balanced Vanguard, **2** for
  fast Duelist, or **3** for heavy, guard-focused Bulwark.
  - Vanguard has the baseline reach, stamina recovery, movement, and a reliable
    balanced parry. Successful perfect guards refund stamina and keep pressure
    on the Warden after the riposte.
  - Duelist is faster, has a tighter blade and a three-step damage chain, recovers
    stamina fastest, dodges cheaper, and gains a small riposte bonus.
  - Bulwark is slower and commits to a wider, slower strike, but has stronger
    perfect guards, lower guard stamina cost, and the largest riposte bonus.
- Press **F3** to show the player and Warden collision capsules and active
  attack hitboxes while tuning combat; the guides are hidden during normal play.
- Press **Q** as an attack lands for a tight perfect-guard window. It negates
  damage, restores a defensive advantage, deals posture damage, and can stagger
  the Warden. The full-window normal guard still reduces damage.
- Spending stamina below 0 or to 0 locks attacks, dodges and guards until it
  regenerates to at least 50 stamina.
- Warden posture is shown on the boss bar. Heavy or repeated hits break it and
  create a recovery opening. Below half health, the Warden uses shorter
  telegraphs and faster strikes.
- Striking again near the end of an attack queues a combo. Duelist chains up to
  three escalating hits, Bulwark powers up a follow-up, and Vanguard restores
  stamina on a clean opening hit. Attacking in the air uses a lower, heavier
  strike hitbox.
- Combat timing now varies by style: Vanguard has the longest guard window,
  Duelist the shortest but fastest dodge, and Bulwark the longest committed dodge.
- The Warden cycles an overhead crush, a broad low sweep, and a narrow thrust.
  Each attack has its own wind-up, hitbox, and visual warning.
- Falling or losing all vitality returns you to the bell; the Warden recovers too.
- Defeating the Warden gives the player a held victory pose and a bell-resolve
  sound instead of leaving the fight in a neutral pose.
- At 50% health the Warden enters its second phase, shortening recovery,
  accelerating approach and allowing chained thrust follow-ups.
- Below 25% health the Warden enters a final red-aura phase with very short
  telegraphs, faster stagger recovery, and closing thrust sequences.
- Every boss wind-up has a separate ground and blade telegraph, so overhead,
  sweep and thrust attacks are readable before the hitbox activates.
- Warden attacks have separate impact layers: overhead uses a heavy bellblade
  slam, sweep uses a broad low-armored rush, and thrust uses a high-pitch line
  crack. Each wind-up also uses a distinct positional cue.
- The nave includes animated dust, suspended chains, a vertical bell shaft,
  and a boss intro so the first encounter has a stronger stage reveal.
- The opening cinematic frames a fairy-tale hill castle above a sharp
  switchback road, beneath clustered storm clouds and large rain.
- The level uses Jump King-inspired staged climbing: narrow ledges, intentional
  fall risk, clear sightlines, and a checkpoint bell that marks the ascent.
- After defeating the Warden, the right-hand gate opens and the player can
  continue by pressing **E** near it.
- The second level continues the fight with two simultaneous Wardens.
- If the player dies during the second-level fight, both Wardens return to
  their own starting positions with full health. Defeated bosses stay defeated
  if the player dies after winning.
- The second level has a dedicated player vitality/stamina HUD and one health
  bar for each Warden.
- After both Wardens fall, the right-hand gate unlocks and **E** enters the
  third level.
- Defeating the Choir Warden in the third level opens the right-hand gate;
  approach it and press **E** to enter the Ashen Citadel.
- Ten additional Ashen Citadel trials follow level four, covering levels five
  through fourteen. Every trial adds one skeleton and one zombie; later enemies
  gain health and damage. Enemies arrive in readable waves of up to four, each
  with its own HUD health bar. Skeletons alternate a fast thrust and broad
  cleave; zombies alternate a heavy ground slam and lunging grab. Each attack
  has its own wind-up pose and impact cue. Clearing a wave brings the next;
  clearing a trial opens its right-hand gate, and **E** enters the next trial.
  The player remains in control after a clear. Dying restarts that trial's
  roster.
- Skeletons and zombies use their own locally generated wind-up, attack, hit,
  and death audio. Rebuild the eight cues with:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\generate_undead_audio.ps1
```

The initial gameplay blockout used shapes drawn in Godot; the art pass below
replaces the backdrop and character silhouettes with editable PNG assets.

The first art direction is now an original, limited-palette pixel-art pass:
hand-built PNGs for the nave backdrop, Wanderer, Bell-Warden, and attunement
bell. [`art/first_bell_concept.png`](art/first_bell_concept.png) shows the
intended composition. The live scene uses the PNG sheets for idle, walk, and
six-frame attack animations; separate jump, fall, two-frame crouched-dodge,
guard, hit, and death poses; and the Warden's idle, walk, wind-up, strike,
recovery, and fallen-death animations. The Warden is a larger, heavily armoured
knight carrying an oversized bellblade, with different animations for all
three attacks. Its corpse remains visible but no longer blocks the player.
Warnings stay at floor level, aligned with the attack hitboxes, so they don't
obscure either fighter. Every generated frame is clipped to its own sheet cell
to prevent pixels leaking from adjacent poses. Regenerate the PNGs with:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\generate_art.ps1
```

This script overwrites the generated PNGs in `art/`; do not run it after manual
art edits unless you want to regenerate those files.

## Soundscape

The room uses an evolving wind-and-drone bed, distant bell tolls, and positional
sounds for stone steps, sword swings, dodges, guarding, impacts, and the Warden's
telegraphs. Weapon swings have distinct pitch and motion; hits and guards layer
sharp attacks over low impacts with short cavern reflections. Skeletons rattle
and crack while zombies have heavier, rougher attacks. All sounds are generated
locally; no external recordings are required. Rebuild the audio with:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\generate_audio.ps1
```

## Open and test

Open this folder's `project.godot` in Godot 4.8 or newer and press **F6** or
**F5**. To run the focused headless smoke test from PowerShell:

```powershell
godot --headless --path . --script res://tests/smoke.gd
godot --headless --path . --script res://tests/third_to_fourth_smoke.gd
godot --headless --path . --script res://tests/fourth_level_smoke.gd
godot --headless --path . --script res://tests/ashen_trials_smoke.gd
godot --headless --path . --script res://tests/mobile_controls_smoke.gd
```

## Download for Windows

Download the latest portable Windows build from
[GitHub Releases](https://github.com/romanhorcicka-maker/the-bell-beneath/releases/latest),
extract the ZIP, and run `TheBellBeneath.exe`. Godot does not need to be
installed.

## Editable source for graphics work

Download the [editable Godot project ZIP](https://github.com/romanhorcicka-maker/the-bell-beneath/releases/download/v0.1.0/TheBellBeneath-Editable-Source.zip),
extract it, and open `project.godot` in Godot 4.8 or newer. The project art is in
`art/`; the ZIP includes the source project and artwork but omits the generated
GitHub Pages build and large intermediate cutscene frame renders.

## Play in a browser

Open [The Bell Beneath on GitHub Pages](https://romanhorcicka-maker.github.io/the-bell-beneath/).
The game runs in the browser; keyboard controls are listed above.

## Shared AI-assisted development

This repository is the shared source of truth. Other contributors and AI
accounts cannot see this chat automatically, so keep durable design decisions
and requirements in this README and the relevant project files. Read
[`AGENTS.md`](AGENTS.md) before making AI-assisted changes. Share work between
separate copies with Git; account credits and private chat histories are not
shared.

# Border design

The shell is styled as a terminal, so every boxed surface uses the same border: a
thin square rule with brighter corner brackets, like box-drawing characters.

```
┌──                    ──┐
│                        │

│                        │
└──                    ──┘
```

The component is `components/Frame.qml`. Everything below describes it and the
places that use it.

## Anatomy

A `Frame` is two layers:

| Layer | Default | Property |
|---|---|---|
| Rule: a 1 px outline around the whole box | `Theme.border` (`color8`, `#444b6a`) | `border.color`, `border.width` |
| Corner brackets: an L at each corner, 7 px along each edge and 2 px thick | `Theme.highlight` (`color4`, `#8698df`) at 90 % opacity | `cornerColor`, `cornerLength`, `cornerWidth` |

Corners are square (`Theme.closedRadius` and `Theme.openRadius` are both `0`).
The brackets are drawn as straight rectangles, so they assume square corners.

Set `corners: false` to draw the rule only, or `border.width: 0` to draw the
brackets only.

### Why the border is a separate item

A pill does not draw its own border. It sets `border.width: 0` and places a
`Frame` inside itself with `anchors.fill: parent` and `z: 100`. The border then
sits above the pill's content, so edge fades, marquee masks, and backgrounds
drawn by a view can never cover or fade it.

Anything meant to sit on the border itself goes above the frame. For example,
`PerimeterProgress` (the media track progress and the page-load ring) uses
`z: 101`.

## The sweep animation

`frame.sweep(dir)` sends each bracket half a lap round the border, so it lands
on the opposite corner. `dir` is `1` for clockwise or `-1` for anticlockwise.
Because all four brackets move together, the frame looks the same at rest
before and after the sweep.

Each bracket moves like an inchworm:

1. **Stretch.** The leading end sets off first while the trailing end stays on
   its corner, so the bracket grows.
2. **Travel.** Both ends move together at the bracket's full stretched length.
3. **Shrink.** The leading end stops on the destination corner and the trailing
   end catches up, so the bracket settles back into an L.

On a corner, a moving bracket bends around it, because it is a segment of the
perimeter rather than a fixed shape.

### Timing

| Property | Default | Meaning |
|---|---|---|
| `sweepDuration` | `Theme.morphDuration + 350` (750 ms) | Length of one sweep |
| `sweepCorners` | `2` | Corners travelled per sweep (2 = half a lap) |
| `sweepReach` | `0.3` | Extra length during travel, as a share of the distance travelled |

The overall motion is eased in and out (quadratic), then split between the two
ends. With the default reach of 0.3:

- the trailing end waits for the first 23 % of the eased progress;
- the leading end arrives at 77 % of the eased progress.

During the middle stretch, each bracket is 0.3 × (width + height) longer than at
rest, plus its two 7 px arms.

### Restarts and reversals

- A sweep in the same direction while one is running is ignored; the current
  sweep keeps going.
- A sweep in the opposite direction stops the current one and starts over from
  the corners. A reversal mid-sweep therefore snaps the brackets back to the
  corners before they travel the other way.
- When a sweep finishes, `phase` resets to `0`, which is the rest position.

### How it is drawn

The frame uses 16 small `Rectangle`s: one for each bracket on each edge. For
each pair, `overlap()` works out how much of the bracket currently lies on that
edge, and the rectangle is sized to that span (or hidden when empty). This keeps
the brackets crisp, follows resizes, and handles brackets that wrap past the
top-left corner.

The animation is a single `NumberAnimation` on `phase` (0 to 1), and the
rectangle sizes are bindings on it. It only runs during a sweep, so a frame at
rest costs nothing per frame.

## Where frames are used and when they sweep

| Surface | File | Sweep |
|---|---|---|
| Island | `island/Island.qml` | Clockwise when it changes state (alert, address bar, media, prompt); anticlockwise when it returns to the clock |
| Menu pill | `menus/MenuWindow.qml` | Clockwise on open and on page switches (including editing the address and expanding the player); anticlockwise on close, timed to finish with the collapse (400 ms) |
| Lock screen card | `lock/LockScreen.qml` | Clockwise over 650 ms as the island grows into the dialog; anticlockwise over the 400 ms collapse, so the brackets are on the corners when the bar's island takes over |
| Notification card | `notifications/NotificationCard.qml` | Clockwise as it pops in; anticlockwise as it leaves, timed to the exit fade. Critical cards use a `Theme.danger` rule; brackets use the card's accent |
| Media chip, recording chip | `bar/MediaChip.qml`, `bar/RecordingChip.qml` | None (static frame) |
| Capture menu tiles and preview | `menus/CaptureMenu.qml` | None; the selected mode tile shows 10 px brackets in its tint, with no rule |
| Action tiles | `components/ActionTile.qml` | None; focus shows 10 px highlight brackets, with no rule |
| List and tile selection | `components/SelectionBox.qml` | None (see below) |

### Niri windows

Application windows get the same frame from the compositor (sortedcord niri fork), set in
`niri/config.kdl`. The rule is niri's `border` (1 px, `color8` on every window, `color1` when
urgent), and the brackets are `layout { corner-brackets }` (`color4` at 90 %, 14 px arms, 2 px
thick) on the focused window only. They sweep clockwise when a window opens or gains focus, and
anticlockwise over the 150 ms close animation, scaling and fading with the closing window.
Like the focus ring, they fade out with smart borders (`full-width-to-edges`) and are hidden on
maximized and fullscreen windows. Keep the colours and timing in step with `Frame.qml` by hand.

### Selection boxes

`SelectionBox` is the cursor for lists and tiles. It is a box tinted with its
accent at 12 % opacity, with a frame inset by 1 px: the rule is the accent at
35 % opacity and the brackets are the full accent with 8 px arms.

List highlights glide between rows that can sit on half pixels (46 px rows at
1.25 scale), where a 1 px rule would smear. So the selection box snaps each edge
of its frame to device pixels on its own, using `Theme.px()`.

## Adding a framed surface

1. Give the pill `border.width: 0` and `clip: true`.
2. Add a `Frame {}` inside it. Override `border.color` or `cornerColor` if the
   surface has its own accent.
3. If the surface appears, disappears, or changes state, call `sweep(1)` when it
   opens or changes and `sweep(-1)` when it closes. If the surface is handed over
   to another one at the end of a morph, set `sweepDuration` to the morph's
   duration first, so the brackets are back on the corners at the handover.
4. Put anything that belongs on the border itself at `z: 101` or higher.

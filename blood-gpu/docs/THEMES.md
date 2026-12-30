# Themes

A theme changes how everything looks: colors, sizes, fonts, how each part is painted, and how some controls are built. It is a folder with a `theme.conf`, and with fonts, icons, pointers and sounds if it brings its own. There is no code in it, so a theme from somebody else can’t do anything but look different.

The built-in ones are in [`themes`](../themes). `python3 scripts/themes.py` puts them into the apps. Mac isn’t there. It is what every other theme changes.

See all of them side by side under Themes in Pixelbook:

```bash
./b pixelbook themes
```

## Your own

Every folder in `~/Library/Application Support/Miso Themes` is a theme in all apps. One with the name of a theme that is there already takes its place.

While you write one, start an app with its folder. It is read again whenever you save, and what is wrong with it is said in the terminal, with the line:

```bash
./b pixelbook themes --theme ~/my-theme
```

A folder `icons` has pictures for symbols, named after SF Symbols, such as `trash.svg`. PDF and PNG work too. They are shapes in one color, and get the color of the words beside them. Symbols without a picture stay as they are.

## The file

```conf
name Paper
only light

[colors]
ink #2B2622
content #FBF7EF
accent #8A4B2A
on-accent #FFFFFF

[sizes]
radius-control 3
height-regular 26

[fonts]
regular Georgia
code Paper Mono.ttf

[build]
tabs folder

[button]
fade #FFFFFF #EDE4D3
line #B9A98C 1
words #2B2622

[button press]
fill #DCCFB8
line #8D7A58 1
```

A line that begins with `# ` is a comment. `only light` or `only dark` is for a theme with one look. A theme that says neither has both, and a heading can be for one of them: `[colors dark]`, `[button press light]`. What a theme doesn’t mention is as on the Mac.

| Heading | What it has |
| --- | --- |
| `[colors]` | `ink`, `content`, `window`, `under-page`, `field`, `tip`, `accent`, `on-accent`, `link`, `focus`, `red`, `orange`, `yellow`, `green`, `blue`, `pink`, `cyan`, `purple`, `glass`, `scrim`. `secondary` is how strong quiet words are, and `dims` how dark it gets behind a dialog, from 0 to 1. `hues` has 8 colors, `terminal` 16, and `code` 6: keyword, string, number, type, call and comment |
| `[sizes]` | `radius-` with `small`, `check`, `field`, `control`, `row`, `group`, `panel` or `pill`. `text-` with `large-title`, `title`, `title2`, `title3`, `large`, `body`, `callout`, `subheadline`, `caption`, `leading` or `code-line`. `height-` and `pad-` with `mini`, `small`, `regular`, `large` or `extra-large`. `title-bar`, `window-edge`, `window-button`, `window-button-height` and `radius-window`, for a window with a frame of its own. `form-row`, `menu-row`, `nav-row`, `list-row`, `toolbar-control`, `check-box`, `slider`, `badge`, `outline`, `ring`. As parts of the Mac’s: `fill`, `shadow`, `frost`, `rim`, `pace`, `bounce`. `off-contrast` is the least contrast of the words on a button that is off |
| `[fonts]` | `regular`, `medium`, `semibold`, `bold` and `code`: the name of a font, or a file beside `theme.conf` |
| `[cursors]` | `arrow`, `hand`, `text`, `sideways` or `updown`, then the point that points, from the top left, and a picture of at most 64 points: `arrow 2 2 arrow.svg` |
| `[sounds]` | `press`, `menu` and `alert`: the name of a sound of macOS, such as `Pop`, or a file. They are silent while the sound effects of macOS are off |
| `[build]` | how controls are built, below |
| a part | how it is painted, below |

## Painting a part

A part has layers, from the lowest up. At most 24.

| Layer | |
| --- | --- |
| `fill COLOR` | |
| `fade COLOR COLOR` | from the top down, or from the left with `across` |
| `glow COLOR` | strong in the middle and gone at the rim |
| `line COLOR WIDTH` | along the inside of the edge |
| `shadow COLOR DOWN BLUR` | around the part |
| `hollow COLOR DOWN BLUR` | a shadow on the inside of the edge |
| `rows COLOR COLOR WIDTH STEP`, `columns` | thin lines |
| `stripes COLOR COLOR WIDTH` | as on candy |
| `brushed COLOR`, `grain COLOR` | metal, and fine noise |
| `pool DEPTH RUNS` | what `decor blood` rains lies on the part up to `DEPTH`, spreads along its edges, runs down its sides and drips from below. A little runs over its front, as far as `RUNS`. `pool 0 0` is for a bar that the page scrolls under, and hides what lies on the page |
| `splash DROPS` | throws that many drops when the part comes or goes, such as `[switch-on]` when a switch is flicked. In a `press` state, such as `[primary press]` or `[thumb press]`, it does so when the part is let go. Without `decor blood` there are none |
| `drips COLOR LENGTH`, `snow COLOR HEIGHT` | hangs from the top edge, or lies on it |

After it come options, in any order. `at LEFT TOP RIGHT BOTTOM` puts a layer somewhere else than all over the part: `12`, `50%` or `100%-2`. `in N` moves all edges in. `radius N` and `corners top`, `bottom` or `none` change its corners.

A color is `#RGB`, `#RGBA`, `#RRGGBB` or `#RRGGBBAA`. `own` is the color that the part would have without a coat, such as the accent, and `own+#00000040` is that with another color over it.

Three more lines aren’t layers. `words COLOR` is for the text on the part. `emboss COLOR` puts a copy of the text a point under it, so that it looks pressed in. `like PART` begins with the layers of a part further up, or of one of its states: `like button press`.

A part has the states `hover`, `press`, `off` and `behind`, when its window isn’t the front one. One that the theme doesn’t mention looks as at rest, and `off` is then half as strong.

| Parts | |
| --- | --- |
| Buttons | `button`, `primary`, `danger`, `quiet`, `popup` |
| Fields | `field`, `search` |
| Choices | `check`, `checked`, `radio`, `chosen`, `switch`, `switch-on`, `knob` |
| Sliders and progress | `thumb`, `rail`, `rail-full`, `progress`, `progress-full` |
| One of several | `segments`, `segment`, `tabs`, `tab` |
| Panels | `menu`, `menu-row`, `panel`, `dialog`, `toast`, `tip` |
| Lists | `selection`, `hover`, `header`, `badge`, `card` |
| The window | `page`, `sidebar`, `toolbar`, `tool`, `tool-on`, `bar`, `title`, `frame`, `close`, `minimize`, `zoom` |
| Scroll bars | `scroll-rail`, `scroll-knob`, `scroll-button` |

## Building a control

| Choice | |
| --- | --- |
| `tabs` | `pill` or `folder`, where every title has a tab of its own |
| `switch` | `slide` or `box`, a check box |
| `scroll` | `float`, `track`, which is always there, or `arrows`, with a button at each end |
| `arrow` | `chevron` or `triangle`, on pop-up buttons |
| `check` | `check` or `cross` |
| `fold` | `chevron`, `triangle` or `plus-box`, on what opens and closes |
| `window` | `system`, or a title bar, edges and buttons drawn by the theme: `round` ones at the left, `wide` ones at the right. macOS still moves, resizes and zooms the window |
| `decor` | `none`, or any of `snow`, `lights`, `blood` and `embers`. It moves only in the front window, and rests when nobody has touched it for 45 seconds and with Reduce Motion |
| `menu-gutter` | `yes` keeps room for symbols before the rows of a menu |
| `lens` | `no` when a held thumb doesn’t become glass |

A theme that paints `menu` gets its menus and alerts drawn by the app, in small windows of their own. Otherwise they are the Mac’s.

## Rules

- Words need a contrast of 4.5 on what is painted under them, and a button that is off needs one of 3. `./b test pkg/kit/theme_tests.blood` measures the built-in themes and names what misses.
- Give a theme a name of its own, and draw everything yourself. Don’t copy icons, pictures or names from another system.

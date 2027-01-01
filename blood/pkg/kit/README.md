# Kit

Start with the name on the control. Its drawing, input handling and component tests live together. A plain folder groups related controls within the same Blood package. The caller still writes `kit.button` or `kit.range_slider`.

| Change | Open here | See it in Pixelbook |
| --- | --- | --- |
| Press, release or disable a button | [Buttons](controls/buttons/) | [Buttons](../../apps/pixelbook/sections/kit/controls/buttons.blood) |
| Drag a thumb or limit the distance between two thumbs | [Sliders](controls/sliders/) | [Sliders](../../apps/pixelbook/sections/kit/controls/sliders.blood) |
| Change keyboard or pointer behavior across segments and tabs | [Segments](controls/segments/) | [Segmented controls](../../apps/pixelbook/sections/kit/controls/segmented.blood) |
| Edit a field or clear a search | [Fields](controls/fields/) | [Text fields](../../apps/pixelbook/sections/kit/text_input/fields.blood) |
| Position a menu or display shortcuts | [Menus](overlays/menus/) | [Menus](../../apps/pixelbook/sections/kit/menus_and_overlays/menus.blood) |

[Control tests](controls/controls_tests.blood) exercise focus, VoiceOver and movement across controls. For a new control, start with one of its neighbors. Use the same rectangle for input and drawing. Take colors, type, spacing and motion from the kit. Keep per-frame layout free of heap allocations. Add a Pixelbook example that shows its states.

## Choosing a dependency

Use `kit` for the controls. Use [kit.cells](cells/) for source text geometry and highlighting. Keeping those in a child package lets a window use controls without pulling in the source parser. The upstream engine lives in [ui](../ui/). See [Design](../../docs/DESIGN.md) for the rendering rules and [Structure](../../docs/STRUCTURE.md) for dependencies between folders.

From the Blood workspace, run the local tests and the interaction tests together. Run the gallery to see the controls in a window.

```sh
./b test pkg/kit/controls/sliders pkg/kit/controls/controls_tests.blood
./b tree pkg/kit --users
./b pixelbook
```

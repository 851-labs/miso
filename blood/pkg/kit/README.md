# Kit

Start with the name on the control. Its drawing, input handling and component tests live together. A plain folder groups related controls within the same Blood package. The caller still writes `kit.button` or `kit.range_slider`.

| Change | Open here | See it in Pixelbook |
| --- | --- | --- |
| Press, release or disable a button | [Buttons](controls/buttons/) | [Buttons](../../apps/pixelbook/sections/kit/controls/buttons.blood) |
| Toggle a switch or change the mark of a checkbox | [Toggles](controls/toggles.blood), [interaction and focus](controls/control_style.blood) | [Toggles](../../apps/pixelbook/sections/kit/controls/toggles.blood) |
| Fit a label, detail and control on a form row | [Form layout](controls/fields/form.blood) | [Forms](../../apps/pixelbook/sections/kit/text_input/forms.blood) |
| Align actions and menu arrows in a toolbar | [Action placement](toolbar/groups.blood) | [Toolbar](../../apps/pixelbook/sections/kit/window/toolbar.blood) |
| Route wheel input between nested views | [Scrolling](scroll/scroll.blood), [wheel tests](scroll/wheel_tests.blood) | [Scrolling](../../apps/pixelbook/sections/kit/window/scrolling.blood) |
| Keep a popover beside its anchor | [Placement](overlays/placement.blood), [popover input](overlays/popover.blood) | [Popovers](../../apps/pixelbook/sections/kit/menus_and_overlays/popovers.blood) |
| Drag a thumb or limit the distance between two thumbs | [Sliders](controls/sliders/) | [Sliders](../../apps/pixelbook/sections/kit/controls/sliders.blood) |
| Change keyboard or pointer behavior across segments and tabs | [Segments](controls/segments/) | [Segmented controls](../../apps/pixelbook/sections/kit/controls/segmented.blood) |
| Edit a field or clear a search | [Fields](controls/fields/) | [Text fields](../../apps/pixelbook/sections/kit/text_input/fields.blood) |
| Pick a date or change the calendar | [Date picker](pickers/date_picker.blood), [Mac calendar](pickers/mac_calendar.blood) | [Dates](../../apps/pixelbook/sections/kit/controls/dates.blood) |
| Select and highlight a range of rows | [List selection](list/selection.blood), [row backgrounds](list/view.blood) | [Lists](../../apps/pixelbook/sections/kit/lists_and_boxes/lists.blood) |
| Open folders and select files | [Tree state](tree/state.blood), [keyboard and pointer input](tree/input.blood) | [Trees](../../apps/pixelbook/sections/kit/lists_and_boxes/trees.blood) |
| Rename a file or add a child | [Name field](tree/name_field.blood), [new items](tree/new_item.blood) | [Trees](../../apps/pixelbook/sections/kit/lists_and_boxes/trees.blood) |
| Resize a pane or fit tabs in a window | [Dividers](panes/divider.blood), [tab layout](tab_bar/layout.blood) | [Panes](../../apps/pixelbook/sections/kit/window/panes.blood), [tab bars](../../apps/pixelbook/sections/kit/window/tab_bars.blood) |
| Zoom or pan an image | [Zoom](viewer/zoom.blood) | [Viewer](../../apps/pixelbook/sections/kit/media/viewer.blood) |
| Bind a command to a sequence of keys | [Keymap](commands/keymap.blood), [key sequences](commands/key_sequences.blood) | [Commands](../../apps/pixelbook/sections/kit/menus_and_overlays/commands.blood) |
| Position a menu or display shortcuts | [Menu layout](overlays/menus/menu_layout.blood), [shortcut labels](overlays/menus/menu_shortcut.blood) | [Menus](../../apps/pixelbook/sections/kit/menus_and_overlays/menus.blood) |

For custom menus, start at [MenuState.on](overlays/menus/custom_menu.blood) for selection and keyboard navigation. The [view](overlays/menus/custom_menu_view.blood) turns input into messages and draws each panel. Its rows use the same measured title and shortcut for drawing and accessibility.

[Control tests](controls/controls_tests.blood) exercise focus, VoiceOver and movement across controls. For a new control, start with one of its neighbors. Use the same rectangle for input and drawing. Take colors, type, spacing and motion from the kit. Keep per-frame layout free of heap allocations. Add a Pixelbook example that shows its states.

## Tuning a control

Ask the palette for the state you want. A pressed button uses `p.control_fill(.Pressed)`. Its spring comes from `p.motion_token(.Press)`. Tune those values in [control styles](controls/control_style.blood) and [motion](motion.blood). The palette applies the theme and accessibility settings.

When a value changes often, [profile the edit](../../docs/TOOLS.md#profile-an-edit) before changing the API. In Blood 0.0.30 a change to a constant used by the program can force a full pass even if the constant is private. For control fills and motion, keeping the numbers in the function that selects the preset let Blood update one unit. Keep constants where they express a fixed rule or are needed at compile time.

## Choosing a dependency

Use `kit` for the controls. Use [kit.cells](cells/) for source text geometry and highlighting. Keeping those in a child package lets a window use controls without pulling in the source parser. The upstream engine lives in [ui](../upstream/ui/). See [Design](../../docs/DESIGN.md) for the rendering rules and [Structure](../../docs/STRUCTURE.md) for dependencies between folders.

Run these commands from the Blood workspace. The menu suite includes a live comparison against a native Mac menu. Pixelbook opens the gallery in a window.

```sh
./b test pkg/kit/controls/sliders pkg/kit/controls/controls_tests.blood
./b test pkg/kit/overlays/menus --all
./b pictures choices forms toolbar lists trees
./b tree pkg/kit --users
./b pixelbook
```

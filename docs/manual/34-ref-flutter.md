# GlUIFlutter.pbi

The optional curved Material-style UI kit (chapter 12 introduces it). Include it after `GlUIChrome.pbi`. Sizes given as logical numbers are multiplied by `Neon_UIScale` through `Neon_S`.

## Constants

| Constant | Value | Meaning |
|---|---|---|
| `#NEONF_CARD_ELEVATED`, `#NEONF_CARD_FILLED`, `#NEONF_CARD_OUTLINED` | 0, 1, 2 | the three surface styles of `NeonF_Card` and `NeonF_ListBegin` |
| `#NEONF_BTN_FILLED`, `#NEONF_BTN_TONAL`, `#NEONF_BTN_OUTLINED`, `#NEONF_BTN_TEXT`, `#NEONF_BTN_ELEVATED`, `#NEONF_BTN_DANGER` | 0 to 5 | the six button styles of `NeonF_Button` and `NeonF_IconButton` (`#NEONF_BTN_DANGER` uses the error colour role for destructive actions) |
| `#NEONF_BADGE_PRIMARY`, `#NEONF_BADGE_TONAL`, `#NEONF_BADGE_SUCCESS`, `#NEONF_BADGE_WARNING`, `#NEONF_BADGE_ERROR` | 0 to 4 | the colour roles of `NeonF_Badge` |
| `#NEONF_FIELD_OUTLINED`, `#NEONF_FIELD_FILLED` | 0, 1 | the two visual styles of `NeonF_TextField` |
| `#NEONF_TABS_PILL`, `#NEONF_TABS_UNDERLINE` | 0, 1 | the two indicator styles of `NeonF_TabBar` |
| `#NEONF_ICON_NONE`, `#NEONF_ICON_PLUS`, `#NEONF_ICON_CLOSE`, `#NEONF_ICON_CHECK`, `#NEONF_ICON_PLAY`, `#NEONF_ICON_EDIT`, `#NEONF_ICON_SEARCH`, `#NEONF_ICON_MENU`, `#NEONF_ICON_SETTINGS`, `#NEONF_ICON_CHEVRON_DOWN`, `#NEONF_ICON_CHEVRON_UP`, `#NEONF_ICON_CHEVRON_LEFT`, `#NEONF_ICON_CHEVRON_RIGHT`, `#NEONF_ICON_BACK`, `#NEONF_ICON_FORWARD`, `#NEONF_ICON_HOME`, `#NEONF_ICON_FOLDER`, `#NEONF_ICON_FILE`, `#NEONF_ICON_SAVE`, `#NEONF_ICON_TRASH`, `#NEONF_ICON_STAR`, `#NEONF_ICON_HEART`, `#NEONF_ICON_REFRESH`, `#NEONF_ICON_INFO`, `#NEONF_ICON_WARNING`, `#NEONF_ICON_LOCK`, `#NEONF_ICON_EYE`, `#NEONF_ICON_VOLUME`, `#NEONF_ICON_DOWNLOAD`, `#NEONF_ICON_UPLOAD`, `#NEONF_ICON_MORE_VERT`, `#NEONF_ICON_MINUS`, `#NEONF_ICON_COPY`, `#NEONF_ICON_PAUSE`, `#NEONF_ICON_POWER`, `#NEONF_ICON_SHIELD`, `#NEONF_ICON_LIST`, `#NEONF_ICON_GLOBE`, `#NEONF_ICON_PALETTE`, `#NEONF_ICON_WIFI`, `#NEONF_ICON_TUNE`, `#NEONF_ICON_BELL`, `#NEONF_ICON_EXPAND` | 0 to 42 | the 42 built-in SDF vector icons drawn by `NeonF_Icon`, `NeonF_Button`, `NeonF_FAB`, `NeonF_IconButton`, `NeonF_AppBar`, `NeonF_NavRail`, `NeonF_NavBar`, `NeonF_DrawerItem`, `NeonF_PopupItem` and `NeonF_SwitchTile` |
| `#NEONF_LOG_ROUNDRECT`, `#NEONF_LOG_BORDER`, `#NEONF_LOG_SHADOW`, `#NEONF_LOG_CIRCLE`, `#NEONF_LOG_RING`, `#NEONF_LOG_ARC`, `#NEONF_LOG_SEGMENT`, `#NEONF_LOG_RIPPLE` | 1 to 8 | the primitive kinds recorded in `NeonF_Log()` |
| `#NEONF_ALIGN_START`, `#NEONF_ALIGN_CENTER`, `#NEONF_ALIGN_END`, `#NEONF_ALIGN_SPACE_BETWEEN`, `#NEONF_ALIGN_SPACE_EVENLY` | 0 to 4 | the main-axis alignment modes of `NeonF_LayoutFlexBegin` |
| `#NEONF_TYPE_DISPLAY`, `#NEONF_TYPE_HEADLINE`, `#NEONF_TYPE_TITLE`, `#NEONF_TYPE_BODY`, `#NEONF_TYPE_LABEL` | 0 to 4 | the five Material 3 typography scale roles of `NeonF_FontOf` and `NeonF_Text` |
| `#NEONF_CURVE_LINEAR`, `#NEONF_CURVE_EASE_OUT_CUBIC`, `#NEONF_CURVE_EASE_IN_OUT`, `#NEONF_CURVE_EASE_OUT_BACK`, `#NEONF_CURVE_ELASTIC_OUT`, `#NEONF_CURVE_BOUNCE_OUT` | 0 to 5 | the easing curves evaluated by `NeonF_Ease` |

## Globals

| Global | Meaning |
|---|---|
| `NeonF_Theme` | the active `NeonFTheme` palette and corner-radius tokens; initialised to the dark theme on first use |
| `NeonF_KeyShift` | Shift is held for this frame's key or click. The keyboard is asked as well, so a host needs it only for a pad or a replay; set it after `Neon_ChromeBeginFrame`, as `Neon_KeyCtrl`. `NeonF_OverlayEnd` clears it |
| `NeonF_LogOn` | `#True` while curved primitives are being recorded into `NeonF_Log()` |
| `NeonF_Log()` | list of `NeonFLogEntry` records captured between `NeonF_LogStart` and `NeonF_LogStop` |
| `NeonF_DialogX`, `NeonF_DialogY`, `NeonF_DialogW`, `NeonF_DialogH` | the animated bounding rectangle of the dialog currently open inside `NeonF_DialogBegin` / `NeonF_DialogEnd`, in canvas units |
| `NeonF_SheetX`, `NeonF_SheetY`, `NeonF_SheetW`, `NeonF_SheetH` | the animated bounding rectangle of the bottom sheet currently open inside `NeonF_BottomSheetBegin` / `NeonF_BottomSheetEnd`, in canvas units |
| `NeonF_Split1X`, `NeonF_Split1Y`, `NeonF_Split1W`, `NeonF_Split1H` | the first pane rectangle computed by `NeonF_SplitView`, in canvas units |
| `NeonF_Split2X`, `NeonF_Split2Y`, `NeonF_Split2W`, `NeonF_Split2H` | the second pane rectangle computed by `NeonF_SplitView`, in canvas units |

## Structures

### Structure NeonFTheme

The tonal colour roles (primary, secondary, tertiary, five surface container levels, on-surface inks, outlines, error, success, warning, shadow and scrim alpha) and the four corner-radius tokens (`RadiusSmall`, `RadiusMedium`, `RadiusLarge`, `RadiusExtraLarge`) used by every `NeonF_` widget.

### Structure NeonFLogEntry

One curved primitive recorded when `NeonF_LogOn` is `#True`: `Kind` (`#NEONF_LOG_*`), bounding geometry (`X`, `Y`, `W`, `H`), up to four shape parameters (`P1` to `P4`, such as corner radii, elevation, thickness or arc angles), and RGBA colour (`R`, `G`, `B`, `A`).

## Lifecycle and diagnostics

### NeonF_Init

Compiles and links the GLSL 1.40 SDF shader program and allocates the module's VAO, VBO and persistent vertex staging buffer. Called automatically on the first curved draw. Returns `#True` on success; `#False` with the reason in `NeonF_Error()` when the OpenGL context is missing or shader compilation fails.

### NeonF_Shutdown

Releases the module's OpenGL program, VAO, VBO and staging buffer. Call before closing the owning OpenGL context. A subsequent `NeonF_Init` recreates them.

### NeonF_Reset

Clears all transient widget state (active ripples, slider/scrollbar drags, open dropdown, dialog blocking flags, list row counts and text-field scroll offsets) without changing the active theme or fonts.

### NeonF_Error

Returns the message from the last failed `NeonF_Init`, or `""` when none failed.

### NeonF_LogStart

Empties `NeonF_Log()` and enables recording of every `NeonF_` curved primitive drawn until `NeonF_LogStop`.

### NeonF_LogStop

Stops recording into `NeonF_Log()`, leaving the recorded entries available to inspect.

### NeonF_LogCount

Returns the number of `NeonFLogEntry` items currently stored in `NeonF_Log()`.

### NeonF_OverlayBlocksMouse

Returns `#True` when an open dropdown popup or modal dialog (or a `GlUIChrome` menu) owns pointer input, so underlying widgets and host panels do not react to clicks through it. Returns `#False` for controls drawn inside `NeonF_DialogBegin` / `NeonF_DialogEnd`.

### NeonF_OverlayEnd

Call once near the end of each frame (before `Neon_ChromeEndFrame`) to draw what lies on top of all other widgets - an open dropdown, suggestions, the snackbar, a tooltip, the focus halo -, handle its keys, scrolling and outside-click dismissal, and update overlay blocking flags for the next frame. It also ends what the frame began and left open: a clip, a layout container.

## Themes

### NeonF_ThemeFromSeed

Generates a harmonious Material 3-style tonal theme in `NeonF_Theme` from a seed colour (`SeedR`, `SeedG`, `SeedB`, each 0 to 1) for either dark mode (`Dark = #True`) or light mode (`Dark = #False`), deriving primary, secondary, tertiary, neutral surface containers, outlines and legible foreground inks.

### NeonF_ThemeDark

Sets `NeonF_Theme` to the default dark Material 3 preset.

### NeonF_ThemeLight

Sets `NeonF_Theme` to the light Material 3 preset.

### NeonF_ThemeSet

Copies `*Theme` into `NeonF_Theme` and marks the theme initialised.

### NeonF_ThemeGet

Copies the active `NeonF_Theme` (initialising the dark default first if needed) into `*Out`.

## Curved drawing primitives

### NeonF_RoundRect

Draws an analytically anti-aliased filled rounded rectangle at `X`, `Y` of size `W` by `H` with uniform corner radius `Radius` (clamped to half the shorter side).

### NeonF_RoundRect4

Draws a filled rounded rectangle with independent corner radii `RTL` (top-left), `RTR` (top-right), `RBR` (bottom-right) and `RBL` (bottom-left).

### NeonF_RoundRectGrad

Draws a rounded rectangle filled with a smooth linear gradient from `(R1, G1, B1, A1)` to `(R2, G2, B2, A2)`, vertically by default or left-to-right when `Horizontal` is `#True`.

### NeonF_RoundBorder

Draws a crisp anti-aliased inner border of `Thickness` canvas units along a rounded rectangle of radius `Radius`.

### NeonF_RoundBorder4

Draws an anti-aliased inner border with independent corner radii `RTL`, `RTR`, `RBR`, `RBL`.

### NeonF_Shadow

Draws a two-layer Material-style soft elevation shadow (ambient spread plus downward-offset key shadow) behind a rounded rectangle of size `W` by `H`, radius `Radius` and `Elevation` (0 to 6).

### NeonF_Circle

Draws an anti-aliased filled circle centred at `CX`, `CY` with radius `Radius`.

### NeonF_Ring

Draws an anti-aliased circular outline of outer radius `Radius` and stroke width `Thickness`.

### NeonF_Arc

Draws an anti-aliased circular arc with rounded endcaps, starting at `StartAngle` (radians, 0 at right, increasing clockwise) and spanning `SweepAngle` radians.

### NeonF_Segment

Draws an anti-aliased rounded-cap line segment from `(X1, Y1)` to `(X2, Y2)` with stroke width `Thickness`.

### NeonF_ClipRoundBegin

Pushes a rounded-rectangle clip region `(X, Y, W, H, Radius)` onto a stack of up to 8 nested levels. Applies smooth analytical SDF clipping to all `NeonF_` draws (even inside stencil-less render targets) and updates the hardware OpenGL stencil mask whenever stencil bits are available so text and sprites also clip cleanly to the curved corners. Pair every call with `NeonF_ClipRoundEnd`.

### NeonF_ClipRoundEnd

Pops the innermost rounded clip region pushed by `NeonF_ClipRoundBegin`, restoring the enclosing clip and scissor state.

### NeonF_Icon

Draws one of the built-in SDF vector icons (`#NEONF_ICON_*`) centred at `CX`, `CY` at diameter `Size`.

### NeonF_RippleTrigger

Starts a frame-rate-independent expanding ink ripple keyed by `Key`, originating at `(OriginX, OriginY)` and expanding to `MaxRadius`. Sets `Neon_AnimationActive`.

### NeonF_RippleDraw

Advances and renders any active ripples stored under `Key`, clipped analytically to the rounded rectangle `(X, Y, W, H, Radius)`.

## Surfaces and buttons

### NeonF_Card

Draws a curved Material card surface in `#NEONF_CARD_ELEVATED` (with soft `Elevation` shadow), `#NEONF_CARD_FILLED` or `#NEONF_CARD_OUTLINED`, with optional header `Title` and divider. A negative `Radius` uses `Neon_S(NeonF_Theme\RadiusLarge)`.

### NeonF_Divider

Draws a subtle rounded hairline divider of `Length` canvas units, horizontal by default or vertical when `Vertical` is `#True`.

### NeonF_Badge

Draws a pill badge at `X`, `Y` in one of the `#NEONF_BADGE_*` roles, or a small status dot when `Text` is empty.

### NeonF_Button

Draws a curved button (`#NEONF_BTN_FILLED`, `_TONAL`, `_OUTLINED`, `_TEXT`, `_ELEVATED` or `#NEONF_BTN_DANGER`) with hover state layer, clipped click ripple and optional leading SDF `Icon` (`#NEONF_ICON_*`), registering a hot zone for pointer and pad navigation. A negative `Radius` makes a full pill (`H / 2`). Returns `#True` on the frame clicked.

### NeonF_FAB

Draws a Material 3 Floating Action Button with `Icon` at `Size` by `Size` (or an extended pill when `Label` is non-empty), elevation shadow and click ripple. Returns `#True` on the frame clicked.

### NeonF_IconButton

Draws a circular icon button of diameter `Size` with `Icon`, optional `Selected` highlight, hover state layer and click ripple. Returns `#True` on the frame clicked.

## Selection, sliders and progress

### NeonF_Switch

Draws a Material 3 pill toggle switch with a smoothly animated sliding thumb and checkmark, toggling `*State\i` between 0 and 1 on click. Returns `#True` when toggled.

### NeonF_Checkbox

Draws a rounded checkbox with animated fill, vector checkmark and circular hover halo, toggling `*State\i` between 0 and 1 on click. Returns `#True` when toggled.

### NeonF_Radio

Draws a circular radio button with animated inner dot; clicking sets `*Selected\i = Value` and returns `#True` when the selection changed.

### NeonF_Slider

Draws a pill-track slider with a circular elevated thumb, optional `Label` and numeric value readout. Supports clicking anywhere on the track, continuous dragging even outside the track rectangle, mouse wheel nudges and pad/keyboard Left/Right steps. Updates `*Value\f` within `MinVal` to `MaxVal` and returns `#True` when changed.

### NeonF_Chip

Draws a rounded filter or input chip with optional selection checkmark and optional close icon (`Closable = #True`, reporting a close click in `*Closed\i`). Returns `#True` when the chip body is clicked.

### NeonF_Segmented

Draws a pill segmented button bar from `"|"`-separated `Options` with an animated sliding indicator pill and active checkmark. Returns the active segment index (0-based).

### NeonF_LinearProgress

Draws a pill-shaped linear progress bar. Pass `Value` between 0 and 1 for determinate progress, or a negative value for a smooth frame-rate-independent indeterminate bar.

### NeonF_CircularProgress

Draws an anti-aliased circular progress ring centred at `CX`, `CY`. Pass `Value` between 0 and 1 for a determinate arc starting at the top, or a negative value for a continuously rotating breathing spinner.

## Text fields, navigation, lists and dialogs

### NeonF_TextField

Draws a curved single-line text input in `#NEONF_FIELD_OUTLINED` (with focus ring and floating top label) or `#NEONF_FIELD_FILLED` (top-rounded fill and active bottom bar). It scrolls sideways to its caret, which a click places. Shift with the arrows, `Home` or `End`, Shift with a click, and dragging select a part of the text, `Ctrl+A` all of it; typing, `Backspace`, `Delete` and `Ctrl+V` replace what is selected. `Ctrl+X` cuts the selection, `Ctrl+C` copies it (the whole text when nothing is selected). `Ctrl+Z` takes back, `Ctrl+Y` or `Ctrl+Shift+Z` brings again: a run of typing is one step, up to 100 steps are kept for each input, and a text the program sets ends them. `Escape` leaves the field. `*CaretPos` is optional: with it the program reads and sets the caret. `ObscureText = #True` masks the displayed characters with bullets while the real text in `*Text\s` is edited, copies and cuts nothing, and keeps no undo history. `ID` has to be a number no other text input of the program uses. Returns `#True` when `Return` is pressed.

### NeonF_TabBar

Draws a horizontal tab bar from `"|"`-separated `Labels` with either a sliding elevated pill (`#NEONF_TABS_PILL`) or a rounded underline indicator (`#NEONF_TABS_UNDERLINE`). Returns the active tab index.

### NeonF_Dropdown

Draws a curved selector field showing the active item from `"|"`-separated `Options`. Clicking opens an elevated rounded popup rendered by `NeonF_OverlayEnd`, scrolled by the wheel when it is long. While it is open Up, Down, `Home` and `End` move the marked option, Return or Space takes it, and Escape or a click outside closes it. Updates `*Selected\i` and returns `#True` when the selection changes.

### NeonF_ScrollBarV

Draws a sleek vertical pill scrollbar thumb over `Total` rows of which `Visible` fit, updating `*Top\i` on track page, thumb drag or `Neon_NavPage`. Returns `#True` when `*Top\i` changed.

### NeonF_ScrollBarH

Draws a horizontal pill scrollbar thumb over `Total` units of which `Visible` fit, updating `*Left\i` on track page or thumb drag. Returns `#True` when `*Left\i` changed.

### NeonF_ListBegin

Starts a curved scrolling list pane inside a `NeonF_Card` of `CardStyle`, handling mouse wheel and `Neon_NavPage` scrolling on `*Top\i` and setting the clip rectangle for `NeonF_ListItem` calls.

### NeonF_ListItem

Emits one rounded row inside `NeonF_ListBegin` / `NeonF_ListEnd` with optional `Subtitle`, `Selected` tonal pill highlight and trailing pill `Badge`. Returns `#True` on the frame the row is clicked.

### NeonF_ListEnd

Closes the list clip, records the row count for next frame's scroll range and draws the vertical pill scrollbar.

### NeonF_DialogBegin

Draws a dimmed scrim blocking pointer events to underlying widgets and a centred Material 3 modal dialog card (`RadiusExtraLarge`, elevation 5) with `Title` and optional `Subtitle`. Sets `NeonF_DialogX`, `NeonF_DialogY`, `NeonF_DialogW` and `NeonF_DialogH` so the caller can position body text and action buttons inside before calling `NeonF_DialogEnd`.

### NeonF_DialogEnd

Ends the modal dialog scope started by `NeonF_DialogBegin`.

## App navigation, overlays and feedback

### NeonF_AppBar

Draws a top application bar with `Title`, optional `Subtitle`, optional leading icon button (`LeadIcon`, reporting clicks in `*LeadClicked\i`) and up to three trailing icon action buttons (`Action1` to `Action3`). Passing `CenterTitle = #True` centres `Title` and `Subtitle` horizontally across the full bar width; passing `Flat = #True` renders a flush zero-elevation surface with sharp corners and a subtle bottom hairline instead of a floating rounded card. Returns 1, 2 or 3 on the frame the matching action button is clicked, else 0.

### NeonF_NavRail

Draws a vertical Material 3 navigation rail from `"|"`-separated `Labels` and `Icons` (`#NEONF_ICON_*` numbers as text), compact or `Extended`, with an animated pill indicator. Returns the active destination index.

### NeonF_NavBar

Draws a horizontal bottom navigation bar from `"|"`-separated `Labels` and `Icons` with an animated pill indicator behind the selected icon. Returns the active destination index.

### NeonF_DrawerBegin

Slides a curved navigation drawer in from the left edge over a dimmed scrim while `*Open\i` is non-zero (clicking outside or pressing Escape sets `*Open\i` to 0). Returns `#True` while visible or animating so the caller can emit `NeonF_DrawerSection` / `NeonF_DrawerItem` rows and close with `NeonF_DrawerEnd`.

### NeonF_DrawerSection

Draws a subtle section heading inside an open `NeonF_DrawerBegin` / `NeonF_DrawerEnd` block.

### NeonF_DrawerItem

Draws a pill-highlighted navigation destination row with optional `Icon`, `Selected` state and trailing `Badge` inside a drawer. Returns `#True` on the frame clicked.

### NeonF_DrawerEnd

Ends the navigation drawer block started by `NeonF_DrawerBegin`.

### NeonF_PopupOpen

Opens the curved popup/context menu identified by `ID` at `(X, Y)` with width `Width`.

### NeonF_PopupClose

Closes any currently open `NeonF_Popup` menu.

### NeonF_PopupIsOpen

Returns `#True` if popup menu `ID` (or any popup when `ID < 0`) is open.

### NeonF_PopupBegin

Begins drawing the popup menu `ID` if open, clamping its elevated rounded card inside the canvas and dismissing on Escape or an outside click. Returns `#True` while open so the caller emits `NeonF_PopupItem` / `NeonF_PopupSeparator` calls and finishes with `NeonF_PopupEnd`.

### NeonF_PopupItem

Draws one selectable row inside an open popup menu with optional `Icon`, right-aligned `Shortcut` text, `Checked` mark and `Enabled` flag. Clicking closes the popup and returns `#True`.

### NeonF_PopupSeparator

Draws a horizontal divider line inside an open popup menu.

### NeonF_PopupEnd

Finishes the popup menu started by `NeonF_PopupBegin` and records its measured height for the next frame.

### NeonF_SearchBar

Draws a pill-shaped Material 3 search bar with a leading search icon, single-line editing on `*Query` (selection, undo and sideways scrolling as `NeonF_TextField`) and an automatic trailing clear button when non-empty. The optional `"|"`-separated `Suggestions` are filtered live in a floating popup rendered by `NeonF_OverlayEnd`: Up and Down mark one, Return or a click takes it, Escape closes the popup, and the wheel scrolls it past six. Returns `#True` when Return is pressed or a suggestion is taken.

### NeonF_Stepper

Draws a horizontal multi-step wizard bar from `"|"`-separated `Steps`, marking completed steps with checkmarks and highlighting `ActiveStep`. When `Clickable` is `#True`, clicking any step returns its index.

### NeonF_SnackBarShow

Queues a floating rounded notification banner with `Message`, optional `ActionLabel`, auto-dismiss `Duration` (seconds, driven by `Neon_DeltaTime`) and colour `Style` (`#NEONF_BADGE_*`), rendered by `NeonF_OverlayEnd`.

### NeonF_SnackBarAction

Returns `#True` once on the frame the user clicked the active snackbar's action button.

### NeonF_Tooltip

Tracks pointer hover dwell time over `(X, Y, W, H)` under `Key` using `Neon_DeltaTime`; once hovered for at least `DelaySec` seconds, queues a compact rounded tooltip displaying `Text` to be drawn on top by `NeonF_OverlayEnd`, clamped inside the canvas.

### NeonF_BottomSheetBegin

Slides a top-rounded sheet (`RadiusExtraLarge`) up from the bottom edge with a pill drag handle and optional `Title`. When `Modal` is `#True`, draws a dimmed scrim that blocks underlying controls and dismisses on Escape or an outside click. Populates `NeonF_SheetX`, `NeonF_SheetY`, `NeonF_SheetW` and `NeonF_SheetH`, and returns `#True` while visible or animating.

### NeonF_BottomSheetEnd

Ends the bottom sheet block started by `NeonF_BottomSheetBegin`.

### NeonF_Banner

Draws an inline curved alert banner in `Style` (`#NEONF_BADGE_*`) with a leading status icon, `Message`, optional `ActionLabel` button (returns `#True` when clicked) and optional close icon (`*Dismissed\i` set to `#True` when clicked).

## Advanced inputs, pickers, data and layout

### NeonF_RangeSlider

Draws a two-thumb curved slider updating `*Low\f` and `*High\f` within `MinVal` to `MaxVal` without crossing, dragging the nearer thumb smoothly even outside the track. Returns `#True` when either end changed. With the keyboard's or a pad's focus, Left and Right move one end and a press changes to the other.

### NeonF_TextArea

Draws a curved multi-line text input editing `#LF$`-separated lines in `*Text`. With `Wrap = #True` (the default) a line longer than the box goes on below it, broken at spaces; with `Wrap = #False` it stays one line and the view scrolls sideways to the caret. Up, Down, `Page Up` and `Page Down` keep the caret's column, `Home` and `End` go to the ends of the line as it is shown, with Ctrl to the ends of the text. Selection, the clipboard and undo are as in `NeonF_TextField`. The mouse wheel and the vertical pill scrollbar move the view and leave the caret where it is; the next key brings the view back to it. `*ScrollLine\i` is the first visible line, counting wrapped lines. Returns `#True` when text changed.

### NeonF_SpinBox

Draws a pill numeric stepper (`- [ value ] +`) updating `*Value\f` in steps of `StepVal` clamped to `MinVal`..`MaxVal` with `Decimals` displayed digits and mouse-wheel support. The number can be typed: a click on it selects it, Return or leaving it takes it, rounded to `Decimals` and brought into the range; Escape, or a text that is no number, keeps the old value. `ID` is shared with the text inputs, so it has to differ from theirs. Returns `#True` when changed.

### NeonF_DatePicker

Draws a curved Gregorian calendar card updating `*Year\i`, `*Month\i` and `*Day\i`, with previous/next month arrows, leap-year handling and circular day selection. Returns `#True` when the date changed.

### NeonF_TimePicker

Draws a curved Material 3 time picker with clickable hour/minute digital pills, AM/PM toggle (when `Use24H` is `#False`) and an interactive circular clock dial updating `*Hour\i` (0..23) and `*Minute\i` (0..59). With the keyboard's or a pad's focus on the dial, Left and Right turn it by one. Returns `#True` when the time changed.

### NeonF_ColorPicker

Draws a curved GPU-rendered HSV colour picker with a smooth 2D Saturation-Value square, a rainbow Hue bar, an optional checkerboard Alpha bar (when `*A` is non-zero), a live swatch and a hex readout. Updates `*R`, `*G`, `*B` (and `*A`) in 0..1 and returns `#True` when changed. With the keyboard's or a pad's focus, the arrows move along the part that has it.

### NeonF_ExpansionHeight

Returns the current animated total height (header plus expanded body) of the expansion tile identified by `ID`, for stacking consecutive accordions smoothly.

### NeonF_ExpansionBegin

Draws a curved collapsible accordion card with `Title`, optional `Subtitle` and rotating chevron, toggling `*Expanded\i` on header click and smoothly animating body height up to `ContentH` inside a `NeonF_ClipRoundBegin` clip. Returns `#True` while expanded or animating so the caller draws inner content before `NeonF_ExpansionEnd`.

### NeonF_ExpansionEnd

Closes the rounded clip and finishes the expansion tile started by `NeonF_ExpansionBegin`.

### NeonF_TableBegin

Begins a curved data table with `"|"`-separated `Columns`, clickable sortable column headers (`*SortCol\i`, `*SortAsc\i`), mouse-wheel vertical scrolling (`*ScrollTop\i`) and clipping for `NeonF_TableRow` calls. `Widths` gives the columns' relative widths, `"|"`-separated: `"3|1|1"` makes the first three times as wide as the others; without it they are equal. Returns `#True` when the user clicked a header to change sort order.

### NeonF_TableRow

Draws one row of `"|"`-separated `Cells` inside `NeonF_TableBegin` / `NeonF_TableEnd` with alternating shading, hover tint and `Selected` pill highlight. Returns `#True` on the frame clicked.

### NeonF_TableEnd

Closes the table clip, records the row count for next frame's scroll range and draws the vertical pill scrollbar.

### NeonF_Avatar

Draws a smooth circular avatar centred at `CX`, `CY` of radius `Radius`: samples OpenGL texture `TextureID` inside an anti-aliased circle when non-zero, otherwise draws a tonal circle with centred `Initials`, plus an optional status indicator dot (`StatusStyle` `#NEONF_BADGE_*`, or `-1` for none).

### NeonF_Carousel

Draws a clipped horizontal deck of smoothly sliding gradient cards from `"|"`-separated `Titles` and `Subtitles`, with optional previous/next buttons (`ShowArrows`) and clickable animated pill page-indicator dots updating `*ActivePage\i`. Returns `#True` when the active page changed.

### NeonF_LayoutRow

Pushes a left-to-right auto-layout container onto the layout stack (up to 16 nested levels) with item spacing `Gap` and inner padding `Pad`.

### NeonF_LayoutColumn

Pushes a top-to-bottom auto-layout container onto the layout stack with item spacing `Gap` and inner padding `Pad`.

### NeonF_LayoutWrap

Pushes a left-to-right wrapping auto-layout container onto the layout stack that automatically starts a new row when the next item would exceed `W - Pad * 2`.

### NeonF_LayoutNext

Computes the next item's canvas position `(*OutX\f, *OutY\f)` from the current layout container on top of the stack and advances the layout cursor by `ItemW`, `ItemH` and the container's gap. In a `NeonF_LayoutGrid` it gives the next cell's corner.

### NeonF_LayoutSpace

Advances the current layout container's cursor by `Amount` extra canvas units (horizontal in Row/Wrap, vertical in Column).

### NeonF_LayoutEnd

Pops the innermost layout container pushed by `NeonF_LayoutRow`, `NeonF_LayoutColumn`, `NeonF_LayoutWrap`, `NeonF_LayoutFlexBegin` or `NeonF_LayoutGrid`. All five nest in one another. `NeonF_OverlayEnd` drops a container that was never ended.

### NeonF_LayoutFlexBegin

Pushes a Flutter-style flex container onto the layout stack supporting `Align` (`#NEONF_ALIGN_START`, `_CENTER`, `_END`, `_SPACE_BETWEEN`, `_SPACE_EVENLY`), `Vertical`, `Gap` and `Pad`. The container cannot know its items beforehand: `TotalItems` is how many there will be, and `TotalFixed` the sum of the widths (heights when `Vertical`) of those that have a size of their own. Place these with `NeonF_LayoutNext`, and share out what is left with `NeonF_LayoutExpanded`, for which `Align` should be `#NEONF_ALIGN_START`. Close with `NeonF_LayoutEnd`.

### NeonF_LayoutExpanded

Allocates a proportional slice (`Weight / TotalWeight`) of the remaining axis inside a `NeonF_LayoutFlexBegin` container, writing its canvas rectangle to `(*OutX\f, *OutY\f, *OutW\f, *OutH\f)` and advancing the layout cursor.

### NeonF_LayoutGrid

Pushes a responsive multi-column grid container of `Columns` equal-width cells with gaps `GapX` / `GapY`, padding `Pad` and row height `RowH` (defaults to square cells when 0). Pair with `NeonF_LayoutGridNext` and close with `NeonF_LayoutEnd`.

### NeonF_LayoutGridNext

Computes the next cell's canvas rectangle `(*OutX\f, *OutY\f, *OutW\f, *OutH\f)` inside a `NeonF_LayoutGrid` container and advances to the following column or row.

## Scroll view, pro widgets, typography, physics and frosted glass

### NeonF_ScrollViewBegin

Opens a general scrollable viewport at `(X, Y, W, H)` over arbitrary child content of height `ContentH`, applying clipping, mouse-wheel scrolling on `*ScrollY\f` and an optional vertical pill scrollbar (`ShowBar`). When `DrawSurface` is `#True` (the default), draws a filled rounded container surface and border; pass `DrawSurface = #False` for a transparent clipping scroll viewport (defaulting to sharp corners unless a positive `Radius` is given). Position child widgets relative to `Y - NeonF_ScrollOffsetY()` and close with `NeonF_ScrollViewEnd`.

### NeonF_ScrollOffsetY

Returns the current clamped vertical scroll offset (in canvas units) of the active `NeonF_ScrollViewBegin` viewport.

### NeonF_ScrollViewEnd

Closes the rounded clip of the active `NeonF_ScrollViewBegin` viewport and draws its vertical pill scrollbar when content overflows.

### NeonF_FieldDecorate

Draws Material 3 helper text or red error text below a field rectangle `(X, Y, W, H)` and an optional right-aligned character counter (`CurLen / MaxLen`).

### NeonF_ValidatedField

Combines `NeonF_TextField` with live validation feedback: draws an error border when `ErrorText` is non-empty or the text is longer than `MaxLen` (when greater than 0; the text is not cut), optionally masks password characters (`ObscureText`), and renders helper/error captions and character count via `NeonF_FieldDecorate`. Returns `#True` when Return is pressed.

### NeonF_SwitchTile

Draws a list-tile toggle row with optional leading `Icon`, left-aligned `Title` and optional `Subtitle`, and a right-aligned animated Material 3 switch pill, optionally backed by a rounded surface card (`DrawSurface`). Clicking anywhere on the row toggles `*State\i` with a clipped ink ripple and returns `#True`.

### NeonF_TreeBegin

Begins a curved collapsible tree view inside a `NeonF_Card` of `CardStyle` with mouse-wheel vertical scrolling on `*Top\i` and row clipping for `NeonF_TreeNode` calls.

### NeonF_TreeNode

Draws one indented tree row at `Depth` with a clickable disclosure chevron when `HasChildren` is `#True` (toggling `*Expanded\i`), optional `Icon` (`#NEONF_ICON_*`) and `Selected` pill highlight. Returns `#True` on the frame the row body is clicked. With the keyboard's or a pad's focus, Right opens the branch and Left closes it.

### NeonF_TreeEnd

Closes the tree view clip, records the total visible row count for next frame's scroll range and draws the vertical pill scrollbar.

### NeonF_SplitView

Draws a draggable two-pane splitter across `(X, Y, W, H)` divided at `*Ratio\f` (clamped between `MinRatio` and `MaxRatio`), horizontal by default or top/bottom when `Vertical` is `#True`. Populates `NeonF_Split1X/Y/W/H` and `NeonF_Split2X/Y/W/H`, and returns `#True` while the divider is dragged. With the keyboard's or a pad's focus, the arrows move the divider.

### NeonF_ReorderBegin

Begins a drag-to-reorder curved list over `Count` rows of height `RowH` at `(X, Y, W, H)`. Rows that do not fit are scrolled to by the wheel, the scrollbar, or by holding the dragged row at the top or bottom edge. Emit each row with `NeonF_ReorderItem` and finish with `NeonF_ReorderEnd`.

### NeonF_ReorderItem

Draws one draggable row at `Index` with a leading grip handle, `Label` and optional `Subtitle`. Dropping the row onto a different slot writes the source and target indices to `*FromIdx\i` and `*ToIdx\i` and returns `#True`. With the keyboard's or a pad's focus, a press picks the row up, Up and Down move it one place at a time (each reported the same way), and a second press puts it down.

### NeonF_ReorderEnd

Ends the reorderable list started by `NeonF_ReorderBegin` and draws a live floating drag preview with a drop insertion line while a row is being moved.

### NeonF_DismissibleRow

Draws a curved list card that can be swiped horizontally (by dragging left or right) to reveal a coloured action pill (`ActionLabel`, `ActionStyle`), or snapped back smoothly with a spring on release. With the keyboard's or a pad's focus, a press reveals the action and a second one does it; Delete does it at once. Returns `#True` once when dragged past the dismiss threshold or done by key.

### NeonF_Shimmer

Draws a GPU-animated curved skeleton placeholder with a smooth diagonal highlight sweep driven by `Neon_DeltaTime`.

### NeonF_RatingBar

Draws a row of `MaxStars` interactive vector stars at `(X, Y)` of diameter `StarSize`, supporting click, drag and optional half-star precision (`AllowHalf`). Updates `*Rating\f` and returns `#True` when changed.

### NeonF_ComboBox

Draws an editable text field with a trailing chevron and a popup of the `"|"`-separated `Options`, rendered by `NeonF_OverlayEnd`. Typing opens it with the options that contain the text; the chevron or Down opens it with all of them. Up and Down mark an option, Return or a click takes it, Escape or the chevron closes the popup, and the wheel scrolls it past seven. Returns `#True` when Return is pressed or an option is taken; a clicked option is reported by the next call.

### NeonF_FocusHalo

Draws a rounded Material 3 focus ring around the currently keyboard- or pad-focused hot zone (`Neon_NavX`, `Neon_NavY`, `Neon_NavW`, `Neon_NavH`) whenever `Neon_NavOn` is `#True`.

### NeonF_KeyboardNav

Call once a frame after `Neon_ChromeBeginFrame`, and after setting `Neon_KeyCtrl`. `Tab` and `Shift+Tab` move the focus from control to control, wrapping round; Return or Space presses the control that has it, the arrows work sliders, the pickers, split bars and tree branches, and `NeonF_FocusHalo` shows where it is. A text input reached by `Tab` takes the keyboard, and Return and Space are its own while it has it. The focus stays until the mouse is moved or pressed. A frame the host drives itself with `Neon_ChromeBeginNav` is left alone.

### NeonF_HostFit

Makes one canvas unit one pixel, on Windows and on Linux, and makes the kit's fonts for that size, so that text is sharp. Call it once after `OpenGLWindow` and `Neon_UseFaceSet`, and again at every `#PB_Event_SizeWindow` and `#PB_Event_MoveWindow`, in place of `GL_HandleResize`; the OpenGL context has to be current.

- `NeonF_HostFit(Gadget)`: `Neon_UIScale` becomes the display's scale, and a bigger window shows more.
- `NeonF_HostFit(Gadget, DesignW, DesignH)`: `Neon_UIScale` becomes what makes a layout of `DesignW` by `DesignH` fill the window, centred.

Every measure of the program's own is then written as `Neon_S(Measure)`. It sets `Util_WinWidth` / `Util_WinHeight` (the toolkit's units), `Util_BaseWidth` / `Util_BaseHeight` and `GL_ViewportX` / `Y` / `W` / `H` (pixels), resizes the gadget and turns `UI_UseCRT` off. On Linux it reads the window's scale first (`GL_HostScaleRead`): there is no `/DPIAWARE` there. The pointer goes into `Neon_ChromeBeginFrame` as `WindowMouseX` and `WindowMouseY` give it on both systems; on Linux the engine multiplies it itself.

The first call makes the fonts (`NeonF_ChromeFonts` and `NeonF_FontsInit`) and returns `#True` when it could. Later ones return `#False`: the fonts follow at the end of a frame (`NeonF_OverlayEnd`), when the size has not changed for a moment, and `Neon_AnimationActive` asks for frames until then.

### NeonF_ChromeFonts

Makes the five fonts the widgets draw with, from the selected typefaces, in sizes that can be read: lines of 19 pixels for `*Neon_FontUI`, 17 for `*Neon_FontSmall`, 20 for `*Neon_FontBold`, 18 for `*Neon_FontMono` and 19 for `*Neon_FontItalic`, times `Scale`. (A line's height is about four thirds of the letters' size: 19 holds Flutter's body text of 14. `Neon_ChromeFonts` makes 14 and 12, letters of about 10 and 9.) The letters advance by whole pixels, so they stand evenly. The five it made the time before are freed; fonts the program made itself are not. Returns `#True` on success. `NeonF_HostFit` calls it.

### NeonF_FontsInit

Creates the five Material 3 typography scale fonts from the active `GlUIChrome` typeface selection, with lines of 44 (`Display`), 32 (`Headline`), 23 (`Title`), 19 (`Body`) and 17 (`Label`) pixels times `Scale`; all but `Body` are bold, and the letters advance by whole pixels. Returns `#True` on success. `NeonF_HostFit` calls it.

### NeonF_FontsFree

Releases all fonts previously made by `NeonF_FontsInit`. Called automatically by `NeonF_Shutdown`.

### NeonF_FontOf

Returns the `GLFont` pointer for typography `Role` (`#NEONF_TYPE_DISPLAY` to `#NEONF_TYPE_LABEL`), falling back cleanly to the standard `GlUIChrome` fonts if `NeonF_FontsInit` was not called.

### NeonF_Text

Draws `Text` at `(X, Y)` using the Material 3 typography `Role` (`#NEONF_TYPE_*`) and colour `(R, G, B, A)` (defaulting to `NeonF_Theme\OnSurface` when `R < 0`).

### NeonF_Ease

Evaluates a Flutter-inspired easing curve (`#NEONF_CURVE_LINEAR`, `_EASE_OUT_CUBIC`, `_EASE_IN_OUT`, `_EASE_OUT_BACK`, `_ELASTIC_OUT` or `_BOUNCE_OUT`) at normalised progress `T` (0 to 1).

### NeonF_Spring

Advances a frame-rate-independent, sub-stepped damped harmonic spring keyed by `Key` toward `Target` with spring `Stiffness` and `Damping`, returning the current position and setting `Neon_AnimationActive` while moving.

### NeonF_GlassCard

Draws a frosted-glass translucent curved surface at `(X, Y, W, H)` by capturing the live framebuffer pixels behind the rectangle and applying a multi-ring GPU Kawase blur with a tonal tint (`TintAlpha`) and crisp specular rim highlight.

### NeonF_MirrorRect

Captures the live framebuffer rectangle `(X, Y, W, H)` and blits it back flipped horizontally (`FlipX`) and/or vertically (`FlipY`) in a single GPU pass with blending disabled, for windshield HUD reflection or mirrored panes.

### NeonF_MirrorBegin

Begins a scoped mirrored drawing region at `(X, Y, W, H)` (defaulting to the full canvas when `W` or `H` is 0 or less), clipping child drawing until `NeonF_MirrorEnd` flips the region according to `FlipX` and `FlipY`.

### NeonF_MirrorEnd

Ends the mirrored region started by `NeonF_MirrorBegin`, clears its scissor and flips the rendered pixels horizontally and/or vertically via `NeonF_MirrorRect`.

### NeonF_TextMirrored

Draws `Text` at `(X, Y)` in canvas units using `*Font` with each glyph's position and texture coordinates flipped horizontally (`FlipX`) and/or vertically (`FlipY`), allowing mirrored HUD labels over an un-mirrored background.

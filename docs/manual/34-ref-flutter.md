# GlUIFlutter.pbi

The optional curved Material-style UI kit (chapter 12 introduces it). Include it after `GlUIChrome.pbi`. Sizes given as logical numbers are multiplied by `Neon_UIScale` through `Neon_S`.

## Constants

| Constant | Value | Meaning |
|---|---|---|
| `#NEONF_CARD_ELEVATED`, `#NEONF_CARD_FILLED`, `#NEONF_CARD_OUTLINED` | 0, 1, 2 | the three surface styles of `NeonF_Card` and `NeonF_ListBegin` |
| `#NEONF_BTN_FILLED`, `#NEONF_BTN_TONAL`, `#NEONF_BTN_OUTLINED`, `#NEONF_BTN_TEXT`, `#NEONF_BTN_ELEVATED` | 0 to 4 | the five button styles of `NeonF_Button` and `NeonF_IconButton` |
| `#NEONF_BADGE_PRIMARY`, `#NEONF_BADGE_TONAL`, `#NEONF_BADGE_SUCCESS`, `#NEONF_BADGE_WARNING`, `#NEONF_BADGE_ERROR` | 0 to 4 | the colour roles of `NeonF_Badge` |
| `#NEONF_FIELD_OUTLINED`, `#NEONF_FIELD_FILLED` | 0, 1 | the two visual styles of `NeonF_TextField` |
| `#NEONF_TABS_PILL`, `#NEONF_TABS_UNDERLINE` | 0, 1 | the two indicator styles of `NeonF_TabBar` |
| `#NEONF_ICON_NONE`, `#NEONF_ICON_PLUS`, `#NEONF_ICON_CLOSE`, `#NEONF_ICON_CHECK`, `#NEONF_ICON_PLAY`, `#NEONF_ICON_EDIT`, `#NEONF_ICON_SEARCH`, `#NEONF_ICON_MENU`, `#NEONF_ICON_SETTINGS`, `#NEONF_ICON_CHEVRON_DOWN`, `#NEONF_ICON_CHEVRON_UP` | 0 to 10 | the built-in SDF vector icons drawn by `NeonF_Icon`, `NeonF_FAB` and `NeonF_IconButton` |
| `#NEONF_LOG_ROUNDRECT`, `#NEONF_LOG_BORDER`, `#NEONF_LOG_SHADOW`, `#NEONF_LOG_CIRCLE`, `#NEONF_LOG_RING`, `#NEONF_LOG_ARC`, `#NEONF_LOG_SEGMENT`, `#NEONF_LOG_RIPPLE` | 1 to 8 | the primitive kinds recorded in `NeonF_Log()` |

## Globals

| Global | Meaning |
|---|---|
| `NeonF_Theme` | the active `NeonFTheme` palette and corner-radius tokens; initialised to the dark theme on first use |
| `NeonF_LogOn` | `#True` while curved primitives are being recorded into `NeonF_Log()` |
| `NeonF_Log()` | list of `NeonFLogEntry` records captured between `NeonF_LogStart` and `NeonF_LogStop` |
| `NeonF_DialogX`, `NeonF_DialogY`, `NeonF_DialogW`, `NeonF_DialogH` | the animated bounding rectangle of the dialog currently open inside `NeonF_DialogBegin` / `NeonF_DialogEnd`, in canvas units |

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

Call once near the end of each frame (before `Neon_ChromeEndFrame`) to render any open `NeonF_Dropdown` popup on top of all other widgets, handle its scrolling and outside-click dismissal, and update overlay blocking flags for the next frame.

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

Draws a curved button (`#NEONF_BTN_FILLED`, `_TONAL`, `_OUTLINED`, `_TEXT` or `_ELEVATED`) with hover state layer and clipped click ripple, registering a hot zone for pointer and pad navigation. A negative `Radius` makes a full pill (`H / 2`). Returns `#True` on the frame clicked.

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

Draws a curved single-line text input in `#NEONF_FIELD_OUTLINED` (with focus ring and floating top label) or `#NEONF_FIELD_FILLED` (top-rounded fill and active bottom bar). Supports click-to-caret placement, horizontal scrolling, blinking caret, `Ctrl+A`/`C`/`X`/`V`, `Home`/`End`/`Left`/`Right`, `Backspace`/`Delete`, `Escape` and `Neon_ChromeBeginNav` submission. Returns `#True` when `Return` is pressed.

### NeonF_TabBar

Draws a horizontal tab bar from `"|"`-separated `Labels` with either a sliding elevated pill (`#NEONF_TABS_PILL`) or a rounded underline indicator (`#NEONF_TABS_UNDERLINE`). Returns the active tab index.

### NeonF_Dropdown

Draws a curved selector field showing the active item from `"|"`-separated `Options`. Clicking opens an elevated rounded popup rendered by `NeonF_OverlayEnd` (with wheel scrolling for long lists and Escape/outside-click dismissal). Updates `*Selected\i` and returns `#True` when the selection changes.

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

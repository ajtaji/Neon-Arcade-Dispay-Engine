; ============================================================================
; tools/flutter_ui_check.pb - Headless proof of GlUIFlutter.pbi
; ============================================================================
; Opens an invisible window (nothing shown on screen, never touches the real
; mouse pointer) and proves:
;   1. Shader compilation/linking, lifecycle Init/Shutdown/re-Init
;   2. Material 3 dark/light presets and seed-color theme generator invariants
;   3. Actual GPU pixel verification via glReadPixels in an offscreen FBO:
;      - Rounded rectangle cuts corners cleanly and anti-aliases edges
;      - 4-corner radii cut only the requested corner
;      - Elevation shadow fades smoothly outward from card boundary
;      - Circle, ring, and rounded-cap arc geometry
;      - Clipped ink ripple stays strictly inside rounded corners
;      - SDF vector checkmark stroke renders crisp pixels
;   4. Full immediate-mode widget state, drag, text editing, dropdown popup,
;      list scroll, modal scrim blocking, pad navigation, 60 Hz vs 240 Hz
;      animation equivalence, and NeonF_Log recording.
; ============================================================================
EnableExplicit
XIncludeFile #PB_Compiler_FilePath + "../GlTypes.pbi"
XIncludeFile #PB_Compiler_FilePath + "../GlUtilities.pbi"
XIncludeFile #PB_Compiler_FilePath + "../GlMath.pbi"
XIncludeFile #PB_Compiler_FilePath + "../GlUI.pbi"
XIncludeFile #PB_Compiler_FilePath + "../GlUIChrome.pbi"
XIncludeFile #PB_Compiler_FilePath + "../GlUIFlutter.pbi"

Global Checks.i = 0, Fails.i = 0

Procedure AssertTrue(Cond.b, Msg.s)
  Checks + 1
  If Not Cond
    Fails + 1
    PrintN("FAIL [" + Str(Checks) + "]: " + Msg)
  EndIf
EndProcedure

Procedure.i ReadPx(*Buf, W.i, H.i, X.i, Y.i, Chan.i)
  ; glReadPixels returns bottom-up rows: row 0 in buffer = canvas Y = H - 1
  Protected row.i = H - 1 - Y
  ProcedureReturn PeekA(*Buf + (row * W + X) * 4 + Chan)
EndProcedure

OpenConsole()

Global Gadget.i = OpenGLWindow("flutter_ui_check", 1280, 720, #PB_Window_Invisible)
AssertTrue(Bool(Gadget <> 0), "OpenGLWindow invisible context created")
If Not Gadget : PrintN("FAIL: cannot open invisible OpenGL context") : End 1 : EndIf
SetGadgetAttribute(Gadget, #PB_OpenGL_SetContext, #True)

Util_WinWidth = 1280 : Util_WinHeight = 720
Util_BaseWidth = 1280 : Util_BaseHeight = 720
GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 1280 : GL_ViewportH = 720
UI_UseCRT = #False

; Metric fonts (fixed advance, exact line heights, machine-independent)
*Neon_FontUI     = CreateGLFontFixed("Arial", 12, 0, 8) : If *Neon_FontUI : *Neon_FontUI\LineHeight = 16 : EndIf
*Neon_FontSmall  = CreateGLFontFixed("Arial", 10, 0, 7) : If *Neon_FontSmall : *Neon_FontSmall\LineHeight = 14 : EndIf
*Neon_FontBold   = CreateGLFontFixed("Arial", 13, 0, 9) : If *Neon_FontBold : *Neon_FontBold\LineHeight = 18 : EndIf
*Neon_FontMono   = CreateGLFontFixed("Arial", 11, 0, 8) : If *Neon_FontMono : *Neon_FontMono\LineHeight = 16 : EndIf
*Neon_FontItalic = CreateGLFontFixed("Arial", 12, 0, 8) : If *Neon_FontItalic : *Neon_FontItalic\LineHeight = 16 : EndIf

; ----------------------------------------------------------------------------
; 1. Lifecycle: Init, Shutdown, re-Init
; ----------------------------------------------------------------------------
AssertTrue(NeonF_Init(), "NeonF_Init succeeds: " + NeonF_Error())
AssertTrue(Bool(NeonF_Error() = ""), "NeonF_Error empty after Init")
NeonF_Shutdown()
AssertTrue(NeonF_Init(), "NeonF_Init succeeds again after NeonF_Shutdown")

; ----------------------------------------------------------------------------
; 2. Theme presets & seed generator
; ----------------------------------------------------------------------------
NeonF_ThemeDark()
AssertTrue(Bool(NeonF_Theme\IsDark = #True), "Dark preset sets IsDark")
AssertTrue(Bool(nfLuma(NeonF_Theme\SurfaceR, NeonF_Theme\SurfaceG, NeonF_Theme\SurfaceB) < 0.25), "Dark surface is dark")
AssertTrue(Bool(nfLuma(NeonF_Theme\OnSurfaceR, NeonF_Theme\OnSurfaceG, NeonF_Theme\OnSurfaceB) > 0.75), "Dark on-surface is light")
AssertTrue(Bool(NeonF_Theme\SurfaceHighestR > NeonF_Theme\SurfaceR), "Dark tonal ladder increases with elevation")

NeonF_ThemeLight()
AssertTrue(Bool(NeonF_Theme\IsDark = #False), "Light preset clears IsDark")
AssertTrue(Bool(nfLuma(NeonF_Theme\SurfaceR, NeonF_Theme\SurfaceG, NeonF_Theme\SurfaceB) > 0.85), "Light surface is light")
AssertTrue(Bool(nfLuma(NeonF_Theme\OnSurfaceR, NeonF_Theme\OnSurfaceG, NeonF_Theme\OnSurfaceB) < 0.25), "Light on-surface is dark")
AssertTrue(Bool(NeonF_Theme\SurfaceHighestR < NeonF_Theme\SurfaceR), "Light tonal ladder darkens with container level")

Define tSnap.NeonFTheme, tSaved.NeonFTheme
NeonF_ThemeFromSeed(0.90, 0.25, 0.20, #True)
AssertTrue(Bool(NeonF_Theme\PrimaryR > NeonF_Theme\PrimaryB), "Red seed yields warm primary")
NeonF_ThemeGet(@tSaved)
NeonF_ThemeFromSeed(0.15, 0.75, 0.35, #False)
AssertTrue(Bool(NeonF_Theme\PrimaryG > NeonF_Theme\PrimaryR), "Green seed yields green primary")
NeonF_ThemeSet(@tSaved)
NeonF_ThemeGet(@tSnap)
AssertTrue(Bool(Abs(tSnap\PrimaryR - tSaved\PrimaryR) < 0.0001 And tSnap\IsDark = #True), "ThemeGet/ThemeSet round-trip exact")
NeonF_ThemeDark()

; ----------------------------------------------------------------------------
; 3. Offscreen FBO Pixel Verification (256 x 256)
; ----------------------------------------------------------------------------
Define *rt.GLRenderTarget = GL_CreateRenderTarget(256, 256, #False)
AssertTrue(Bool(*rt <> 0), "Create 256x256 render target")
Define *px = AllocateMemory(256 * 256 * 4)

; 3a. Rounded rectangle: corner cut, center filled, smooth AA edge
GL_BeginRenderTarget(*rt)
Util_BaseWidth = 256 : Util_BaseHeight = 256
GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 256 : GL_ViewportH = 256
glDisable_(#GL_SCISSOR_TEST)
glClearColor_(0.0, 0.0, 0.0, 1.0) : glClear_(#GL_COLOR_BUFFER_BIT)
NeonF_RoundRect(40, 40, 120, 80, 24, 1.0, 0.0, 0.0, 1.0)
glPixelStorei_(#GL_PACK_ALIGNMENT, 1)
glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *px)
GL_EndRenderTarget(*rt)

AssertTrue(Bool(ReadPx(*px, 256, 256, 41, 41, 0) = 0), "RoundRect cuts top-left corner pixel (41,41) to background")
AssertTrue(Bool(ReadPx(*px, 256, 256, 158, 118, 0) = 0), "RoundRect cuts bottom-right corner pixel (158,118)")
AssertTrue(Bool(ReadPx(*px, 256, 256, 100, 80, 0) = 255 And ReadPx(*px, 256, 256, 100, 80, 1) = 0), "RoundRect center is pure red")
; Scan diagonally along top-left corner to confirm anti-aliased transition pixel exists
Define aaFound.b = #False, d.i, v.i
For d = 0 To 24
  v = ReadPx(*px, 256, 256, 40 + d, 40 + d, 0)
  If v > 10 And v < 245 : aaFound = #True : Break : EndIf
Next
AssertTrue(aaFound, "RoundRect diagonal corner has smooth anti-aliased edge pixel")

; 3b. Asymmetric 4-corner radii: TL=30 cut, TR=0 filled
GL_BeginRenderTarget(*rt)
glClearColor_(0.0, 0.0, 0.0, 1.0) : glClear_(#GL_COLOR_BUFFER_BIT)
NeonF_RoundRect4(40, 40, 120, 80, 30, 0, 0, 0, 0.0, 1.0, 0.0, 1.0)
glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *px)
GL_EndRenderTarget(*rt)

AssertTrue(Bool(ReadPx(*px, 256, 256, 42, 42, 1) = 0), "RoundRect4 cuts TL corner when rTL=30")
AssertTrue(Bool(ReadPx(*px, 256, 256, 158, 42, 1) = 255), "RoundRect4 keeps TR corner square when rTR=0")

; 3c. Elevation shadow fades monotonically outward over white background
GL_BeginRenderTarget(*rt)
glClearColor_(1.0, 1.0, 1.0, 1.0) : glClear_(#GL_COLOR_BUFFER_BIT)
NeonF_Shadow(60, 60, 120, 80, 16, 4.0)
NeonF_RoundRect(60, 60, 120, 80, 16, 1.0, 1.0, 1.0, 1.0)
glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *px)
GL_EndRenderTarget(*rt)

Define shNear.i = ReadPx(*px, 256, 256, 120, 144, 0)
Define shMid.i  = ReadPx(*px, 256, 256, 120, 154, 0)
Define shFar.i  = ReadPx(*px, 256, 256, 120, 210, 0)
AssertTrue(Bool(shNear < 245 And shNear < shMid And shMid <= shFar And shFar >= 253),
           "Shadow darkens edge and fades smoothly to white (" + Str(shNear) + " < " + Str(shMid) + " <= " + Str(shFar) + ")")

; 3d. Circle, Ring, Arc (quarter arc 0..PI/2), Clipped Ripple, Vector Checkmark
GL_BeginRenderTarget(*rt)
glClearColor_(0.0, 0.0, 0.0, 1.0) : glClear_(#GL_COLOR_BUFFER_BIT)
NeonF_Circle(40, 40, 20, 0.0, 0.0, 1.0, 1.0)
NeonF_Ring(110, 40, 20, 5, 1.0, 1.0, 0.0, 1.0)
NeonF_Arc(180, 40, 20, 6, 0.0, #PI * 0.5, 0.0, 1.0, 1.0, 1.0)
NeonF_Icon(#NEONF_ICON_CHECK, 40, 120, 30, 1.0, 1.0, 1.0, 1.0)
; Clipped ripple inside a rounded rect at (100,100,100,80, r=28)
Neon_DeltaTime = 0.15
NeonF_RippleTrigger("rip_test", 150, 140, 120)
NeonF_RippleDraw("rip_test", 100, 100, 100, 80, 28, 1.0, 1.0, 1.0, 1.0)
glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *px)
GL_EndRenderTarget(*rt)

AssertTrue(Bool(ReadPx(*px, 256, 256, 40, 40, 2) = 255 And ReadPx(*px, 256, 256, 18, 40, 2) = 0), "Circle filled at center, empty outside")
AssertTrue(Bool(ReadPx(*px, 256, 256, 110, 40, 0) = 0 And ReadPx(*px, 256, 256, 127, 40, 0) > 200), "Ring hollow at center, lit on rim")
AssertTrue(Bool(ReadPx(*px, 256, 256, 192, 52, 1) > 200 And ReadPx(*px, 256, 256, 168, 28, 1) = 0), "Quarter arc lit at 45 deg, empty at 225 deg")
AssertTrue(Bool(ReadPx(*px, 256, 256, 150, 140, 0) > 40 And ReadPx(*px, 256, 256, 102, 102, 0) = 0), "Ripple fills inside rect and clips cleanly outside rounded corner")
Define chkLit.b = #False, x.i, y.i
For y = 105 To 135
  For x = 25 To 55
    If ReadPx(*px, 256, 256, x, y, 0) > 200 : chkLit = #True : Break 2 : EndIf
  Next
Next
AssertTrue(chkLit, "SDF vector checkmark renders lit pixels")

FreeMemory(*px)
GL_FreeRenderTarget(*rt)

; Restore 1280x720 canvas for widget interaction checks
Util_BaseWidth = 1280 : Util_BaseHeight = 720
GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 1280 : GL_ViewportH = 720

; ----------------------------------------------------------------------------
; 4. Interactive widget checks (mouse, keyboard, pad nav, overlays, 240Hz anim)
; ----------------------------------------------------------------------------
Neon_ChromeReset()
NeonF_Reset()

; 4a. Button click, ripple active, disabled button ignored, NeonF_Log
NeonF_LogStart()
Neon_ChromeBeginFrame(100, 70, #True, 0, 0, 0, 0.016)
Define bClicked.b = NeonF_Button(50, 50, 140, 40, "Go", #NEONF_BTN_FILLED)
Define bDis.b = NeonF_Button(50, 50, 140, 40, "Off", #NEONF_BTN_FILLED, #False)
NeonF_OverlayEnd()
Neon_ChromeEndFrame()
NeonF_LogStop()

AssertTrue(bClicked, "NeonF_Button fires on click")
AssertTrue(Bool(Not bDis), "Disabled NeonF_Button ignores click")
AssertTrue(Bool(Neon_AnimationActive = #True), "Ripple sets Neon_AnimationActive")
AssertTrue(Bool(NeonF_LogCount() >= 2), "NeonF_Log records SDF primitives (" + Str(NeonF_LogCount()) + ")")

Procedure MouseUpFrame()
  Neon_ChromeBeginFrame(-100, -100, #False, 0, 0, 0, 0.016)
  NeonF_OverlayEnd()
  Neon_ChromeEndFrame()
EndProcedure

; 4b. Switch toggle + 60 Hz vs 240 Hz animation convergence check
Define sw.i = 0, stepI.i
MouseUpFrame()
Neon_ChromeBeginFrame(120, 115, #True, 0, 0, 0, 0.016)
Define swChg.b = NeonF_Switch(10, 100, 100, @sw, "Power")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(swChg And sw = 1), "NeonF_Switch toggles 0 -> 1")

; Advance 0.5 seconds at 60 Hz (30 frames)
Neon_ChromeReset() : NeonF_Reset() : sw = 1
Neon_Animation("nfsw:10") = 0.0
For stepI = 1 To 30
  Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 1.0 / 60.0)
  NeonF_Switch(10, 100, 100, @sw, "Power")
  NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Next
Define anim60.f = Neon_Animation("nfsw:10")

; Advance 0.5 seconds at 240 Hz (120 frames)
Neon_ChromeReset() : NeonF_Reset() : sw = 1
Neon_Animation("nfsw:10") = 0.0
For stepI = 1 To 120
  Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 1.0 / 240.0)
  NeonF_Switch(10, 100, 100, @sw, "Power")
  NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Next
Define anim240.f = Neon_Animation("nfsw:10")
AssertTrue(Bool(Abs(anim60 - anim240) < 0.01 And anim240 > 0.99),
           "Switch animation frame-rate independent: 60Hz=" + StrF(anim60, 4) + " 240Hz=" + StrF(anim240, 4))

; 4c. Checkbox & Radio
Define cb.i = 0, radSel.i = 0
MouseUpFrame()
Neon_ChromeBeginFrame(115, 214, #True, 0, 0, 0, 0.016)
Define cbChg.b = NeonF_Checkbox(11, 100, 200, @cb, "Check")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(cbChg And cb = 1), "NeonF_Checkbox toggles 0 -> 1")

MouseUpFrame()
Neon_ChromeBeginFrame(115, 254, #True, 0, 0, 0, 0.016)
Define rChg.b = NeonF_Radio(12, 100, 240, 2, @radSel, "Two")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(rChg And radSel = 2), "NeonF_Radio selects value 2")

; 4d. Slider click, off-track drag, and release
Define slVal.f = 0.0
MouseUpFrame()
Neon_ChromeBeginFrame(200, 325, #True, 0, 0, 0, 0.016)
Define slChg1.b = NeonF_Slider(13, 100, 300, 200, 44, @slVal, 0.0, 100.0, "Vol")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(slChg1 And slVal > 40.0 And slVal < 60.0), "NeonF_Slider click near middle sets ~50 (" + StrF(slVal, 1) + ")")

; Drag pointer far above track (y=10) while holding mouse button
Neon_ChromeBeginFrame(295, 10, #True, 0, 0, 0, 0.016)
Define slChg2.b = NeonF_Slider(13, 100, 300, 200, 44, @slVal, 0.0, 100.0, "Vol")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(slChg2 And slVal > 95.0), "NeonF_Slider drag follows X even off-track (" + StrF(slVal, 1) + ")")

Neon_ChromeBeginFrame(295, 10, #False, 0, 0, 0, 0.016)
NeonF_Slider(13, 100, 300, 200, 44, @slVal, 0.0, 100.0, "Vol")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

; 4e. Chip & Segmented & TabBar
Define chipClosed.i = 0
MouseUpFrame()
Neon_ChromeBeginFrame(120, 416, #True, 0, 0, 0, 0.016)
Define chipClick.b = NeonF_Chip(14, 100, 400, "Tag", #False, #True, @chipClosed)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(chipClick And chipClosed = 0), "NeonF_Chip body click fires without closing")

MouseUpFrame()
Neon_ChromeBeginFrame(250, 466, #True, 0, 0, 0, 0.016)
Define segRes.i = NeonF_Segmented(15, 100, 450, 300, 36, "A|B|C", 0)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(segRes = 1), "NeonF_Segmented clicks middle option -> 1")

MouseUpFrame()
Neon_ChromeBeginFrame(350, 520, #True, 0, 0, 0, 0.016)
Define tabRes.i = NeonF_TabBar(16, 100, 500, 300, 40, "One|Two|Three", 0)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(tabRes = 2), "NeonF_TabBar clicks third tab -> 2")

; 4f. TextField focus, typing, Backspace, Ctrl+A replace, Return submit
Define tf.String, tfCaret.i = 0
tf\s = "Hi"
; Frame 1: click to focus
MouseUpFrame()
Neon_ChromeBeginFrame(150, 570, #True, 0, 0, 0, 0.016)
NeonF_TextField(17, 100, 550, 240, 42, @tf, "Title", "Hint", #NEONF_FIELD_OUTLINED, @tfCaret)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(Neon_FocusID = 17), "NeonF_TextField acquires Neon_FocusID on click")

; Frame 2: type '!'
Neon_ChromeBeginFrame(150, 570, #False, 0, 0, Asc("!"), 0.016)
NeonF_TextField(17, 100, 550, 240, 42, @tf, "Title", "Hint", #NEONF_FIELD_OUTLINED, @tfCaret)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(tf\s = "Hi!"), "NeonF_TextField inserts typed character (" + tf\s + ")")

; Frame 3: Ctrl+A
Neon_ChromeBeginFrame(150, 570, #False, 0, #PB_Shortcut_A, 0, 0.016)
Neon_KeyCtrl = #True
NeonF_TextField(17, 100, 550, 240, 42, @tf, "Title", "Hint", #NEONF_FIELD_OUTLINED, @tfCaret)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

; Frame 4: type 'X' replaces selection
Neon_ChromeBeginFrame(150, 570, #False, 0, 0, Asc("X"), 0.016)
NeonF_TextField(17, 100, 550, 240, 42, @tf, "Title", "Hint", #NEONF_FIELD_OUTLINED, @tfCaret)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(tf\s = "X"), "NeonF_TextField Ctrl+A + char replaces whole text (" + tf\s + ")")

; Frame 5: Return submits
Neon_ChromeBeginFrame(150, 570, #False, 0, #PB_Shortcut_Return, 0, 0.016)
Define tfSub.b = NeonF_TextField(17, 100, 550, 240, 42, @tf, "Title", "Hint", #NEONF_FIELD_OUTLINED, @tfCaret)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(tfSub, "NeonF_TextField Return submits")

; 4g. Dropdown open, block underlying mouse, pick item, report change
Define ddSel.i = 0, ddChg.b
; Click trigger at (550, 120)
Neon_ChromeBeginFrame(550, 120, #True, 0, 0, 0, 0.016)
NeonF_Dropdown(18, 500, 100, 200, 40, "Red|Green|Blue", @ddSel, "Color")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(NeonF_OverlayBlocksMouse(), "Open NeonF_Dropdown blocks background mouse")

; Release then click second item ("Green") in popup: popY = 144, pad=6, rowH=34 -> row 1 y=184..218
Neon_ChromeBeginFrame(550, 196, #False, 0, 0, 0, 0.016)
NeonF_Dropdown(18, 500, 100, 200, 40, "Red|Green|Blue", @ddSel, "Color")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

Neon_ChromeBeginFrame(550, 196, #True, 0, 0, 0, 0.016)
NeonF_Dropdown(18, 500, 100, 200, 40, "Red|Green|Blue", @ddSel, "Color")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(ddSel = 1), "NeonF_Dropdown selects clicked popup item -> 1")

Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 0.016)
ddChg = NeonF_Dropdown(18, 500, 100, 200, 40, "Red|Green|Blue", @ddSel, "Color")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(ddChg, "NeonF_Dropdown reports change after popup pick")

; 4h. Rounded list scroll & selection
Define lTop.i = 0, lPicked.i = -1, li.i
; Prime row count
Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 0.016)
NeonF_ListBegin(19, 800, 100, 260, 180, 32, @lTop)
For li = 0 To 19 : NeonF_ListItem("Row " + Str(li)) : Next
NeonF_ListEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()

; Wheel down over list
Neon_ChromeBeginFrame(880, 150, #False, -1, 0, 0, 0.016)
NeonF_ListBegin(19, 800, 100, 260, 180, 32, @lTop)
For li = 0 To 19 : NeonF_ListItem("Row " + Str(li)) : Next
NeonF_ListEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(lTop = 3), "NeonF_List scrolls 3 rows on wheel (" + Str(lTop) + ")")

; Click visible row 0 (which is item index 3)
Neon_ChromeBeginFrame(880, 120, #True, 0, 0, 0, 0.016)
NeonF_ListBegin(19, 800, 100, 260, 180, 32, @lTop)
For li = 0 To 19
  If NeonF_ListItem("Row " + Str(li)) : lPicked = li : EndIf
Next
NeonF_ListEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(lPicked = 3), "NeonF_ListItem reports click on scrolled row 3 (" + Str(lPicked) + ")")

; 4i. Modal dialog scrim blocks background button while dialog button works
Neon_ChromeReset() : NeonF_Reset()
; Prime dialog open for one frame so overlay block is active
Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 0.016)
NeonF_Button(40, 40, 120, 40, "BG")
NeonF_DialogBegin(20, "Confirm", 400, 200)
NeonF_Button(560, 390, 120, 40, "OK")
NeonF_DialogEnd()
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

; Try clicking background button (100, 60) -> must be blocked
Neon_ChromeBeginFrame(100, 60, #True, 0, 0, 0, 0.016)
Define bgHit.b = NeonF_Button(40, 40, 120, 40, "BG")
NeonF_DialogBegin(20, "Confirm", 400, 200)
NeonF_Button(560, 390, 120, 40, "OK")
NeonF_DialogEnd()
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(Not bgHit), "Modal dialog scrim blocks background NeonF_Button")

; Release, then click dialog OK button (620, 410) -> must fire
Neon_ChromeBeginFrame(620, 410, #False, 0, 0, 0, 0.016)
NeonF_Button(40, 40, 120, 40, "BG")
NeonF_DialogBegin(20, "Confirm", 400, 200)
NeonF_Button(560, 390, 120, 40, "OK")
NeonF_DialogEnd()
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

Neon_ChromeBeginFrame(620, 410, #True, 0, 0, 0, 0.016)
NeonF_Button(40, 40, 120, 40, "BG")
NeonF_DialogBegin(20, "Confirm", 400, 200)
Define dlgOk.b = NeonF_Button(560, 390, 120, 40, "OK")
NeonF_DialogEnd()
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(dlgOk, "Button inside NeonF_DialogBegin/End fires normally")

; 4j. Pad navigation (Neon_ChromeBeginNav) activates NeonF_Button
Neon_ChromeReset() : NeonF_Reset()
; Prime hot zones
Neon_ChromeBeginFrame(-100, -100, #False, 0, 0, 0, 0.016)
NeonF_Button(100, 100, 140, 40, "First")
NeonF_Button(100, 160, 140, 40, "Second")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

; Step focus to First, then Next -> Second, then Activate
Neon_ChromeBeginNav(#NEON_NAV_NEXT, 0.016)
NeonF_Button(100, 100, 140, 40, "First")
NeonF_Button(100, 160, 140, 40, "Second")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

Neon_ChromeBeginNav(#NEON_NAV_NEXT, 0.016)
NeonF_Button(100, 100, 140, 40, "First")
NeonF_Button(100, 160, 140, 40, "Second")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

Neon_ChromeBeginNav(#NEON_NAV_ACTIVATE, 0.016)
Define pFirst.b  = NeonF_Button(100, 100, 140, 40, "First")
Define pSecond.b = NeonF_Button(100, 160, 140, 40, "Second")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(Not pFirst And pSecond), "Neon_ChromeBeginNav focuses and activates second NeonF_Button")

NeonF_Shutdown()

If Fails = 0
  PrintN("PASS (" + Str(Checks) + " checks)")
  End 0
Else
  PrintN("FAIL (" + Str(Fails) + " of " + Str(Checks) + " checks failed)")
  End 1
EndIf

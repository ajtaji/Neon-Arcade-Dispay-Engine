; ============================================================================
; tools/flutter_ui_check.pb - Headless proof of GlUIFlutter.pbi (Waves 1 to 8)
; ============================================================================
; Opens an invisible window (nothing shown on screen, never touches the real
; mouse pointer) and proves shader lifecycle, themes, FBO pixels (rounded
; corners, 4-corner radii, shadows, circles/rings/arcs, clipped ripples,
; rounded clip, textured circular avatar, GPU HSV color picker, vector icons),
; and every widget's interaction, overlay blocking, pad nav, layout math, and
; 60 Hz vs 240 Hz frame-rate independence.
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
  Protected row.i = H - 1 - Y
  ProcedureReturn PeekA(*Buf + (row * W + X) * 4 + Chan)
EndProcedure

Procedure MouseUpFrame()
  Neon_ChromeBeginFrame(-100, -100, #False, 0, 0, 0, 0.016)
  NeonF_OverlayEnd()
  Neon_ChromeEndFrame()
EndProcedure

OpenConsole()
SetEnvironmentVariable("GTK_IM_MODULE", "gtk-im-context-simple")      ; Linux: GTK's own composing, whatever is set up here

Global Gadget.i = OpenGLWindow("flutter_ui_check", 1280, 720, #PB_Window_Invisible)
AssertTrue(Bool(Gadget <> 0), "OpenGLWindow invisible context created")
If Not Gadget : PrintN("FAIL: cannot open invisible OpenGL context") : End 1 : EndIf
SetGadgetAttribute(Gadget, #PB_OpenGL_SetContext, #True)

Util_WinWidth = 1280 : Util_WinHeight = 720
Util_BaseWidth = 1280 : Util_BaseHeight = 720
GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 1280 : GL_ViewportH = 720
UI_UseCRT = #False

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

AssertTrue(Bool(ReadPx(*px, 256, 256, 41, 41, 0) = 0), "RoundRect cuts top-left corner pixel")
AssertTrue(Bool(ReadPx(*px, 256, 256, 158, 118, 0) = 0), "RoundRect cuts bottom-right corner pixel")
AssertTrue(Bool(ReadPx(*px, 256, 256, 100, 80, 0) = 255 And ReadPx(*px, 256, 256, 100, 80, 1) = 0), "RoundRect center is pure red")
Define aaFound.b = #False, d.i, v.i
For d = 0 To 24
  v = ReadPx(*px, 256, 256, 40 + d, 40 + d, 0)
  If v > 10 And v < 245 : aaFound = #True : Break : EndIf
Next
AssertTrue(aaFound, "RoundRect diagonal corner has smooth anti-aliased edge pixel")

; 3b. Asymmetric 4-corner radii
GL_BeginRenderTarget(*rt)
glClearColor_(0.0, 0.0, 0.0, 1.0) : glClear_(#GL_COLOR_BUFFER_BIT)
NeonF_RoundRect4(40, 40, 120, 80, 30, 0, 0, 0, 0.0, 1.0, 0.0, 1.0)
glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *px)
GL_EndRenderTarget(*rt)
AssertTrue(Bool(ReadPx(*px, 256, 256, 42, 42, 1) = 0), "RoundRect4 cuts TL corner when rTL=30")
AssertTrue(Bool(ReadPx(*px, 256, 256, 158, 42, 1) = 255), "RoundRect4 keeps TR corner square when rTR=0")

; 3c. Soft elevation shadow monotonic falloff
GL_BeginRenderTarget(*rt)
glClearColor_(1.0, 1.0, 1.0, 1.0) : glClear_(#GL_COLOR_BUFFER_BIT)
NeonF_Shadow(60, 60, 120, 80, 16, 4.0)
NeonF_RoundRect(60, 60, 120, 80, 16, 1.0, 1.0, 1.0, 1.0)
glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *px)
GL_EndRenderTarget(*rt)
Define shNear.i = ReadPx(*px, 256, 256, 120, 144, 0)
Define shMid.i  = ReadPx(*px, 256, 256, 120, 154, 0)
Define shFar.i  = ReadPx(*px, 256, 256, 120, 210, 0)
AssertTrue(Bool(shNear < 245 And shNear < shMid And shMid <= shFar And shFar >= 253), "Shadow fades smoothly to white")

; 3d. Circle, Ring, Arc, Clipped Ripple, Vector Icons
GL_BeginRenderTarget(*rt)
glClearColor_(0.0, 0.0, 0.0, 1.0) : glClear_(#GL_COLOR_BUFFER_BIT)
NeonF_Circle(40, 40, 20, 0.0, 0.0, 1.0, 1.0)
NeonF_Ring(110, 40, 20, 5, 1.0, 1.0, 0.0, 1.0)
NeonF_Arc(180, 40, 20, 6, 0.0, #PI * 0.5, 0.0, 1.0, 1.0, 1.0)
NeonF_Icon(#NEONF_ICON_CHECK, 40, 120, 30, 1.0, 1.0, 1.0, 1.0)
NeonF_Icon(#NEONF_ICON_STAR, 40, 190, 30, 1.0, 0.8, 0.0, 1.0)
Neon_DeltaTime = 0.15
NeonF_RippleTrigger("rip_test", 150, 140, 120)
NeonF_RippleDraw("rip_test", 100, 100, 100, 80, 28, 1.0, 1.0, 1.0, 1.0)
glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *px)
GL_EndRenderTarget(*rt)

AssertTrue(Bool(ReadPx(*px, 256, 256, 40, 40, 2) = 255 And ReadPx(*px, 256, 256, 18, 40, 2) = 0), "Circle filled at center, empty outside")
AssertTrue(Bool(ReadPx(*px, 256, 256, 110, 40, 0) = 0 And ReadPx(*px, 256, 256, 127, 40, 0) > 200), "Ring hollow at center, lit on rim")
AssertTrue(Bool(ReadPx(*px, 256, 256, 192, 52, 1) > 200 And ReadPx(*px, 256, 256, 168, 28, 1) = 0), "Quarter arc lit at 45 deg, empty at 225 deg")
AssertTrue(Bool(ReadPx(*px, 256, 256, 150, 140, 0) > 40 And ReadPx(*px, 256, 256, 102, 102, 0) = 0), "Ripple clips strictly inside rounded corner")
Define chkLit.b = #False, starLit.b = #False, x.i, y.i
For y = 105 To 135
  For x = 25 To 55
    If ReadPx(*px, 256, 256, x, y, 0) > 200 : chkLit = #True : Break 2 : EndIf
  Next
Next
For y = 175 To 205
  For x = 25 To 55
    If ReadPx(*px, 256, 256, x, y, 0) > 200 : starLit = #True : Break 2 : EndIf
  Next
Next
AssertTrue(chkLit, "SDF vector checkmark renders lit pixels")
AssertTrue(starLit, "SDF vector star icon renders lit pixels")

; 3e. Wave 2 FBO proofs: NeonF_ClipRoundBegin/End, circular textured Avatar, GPU HSV ColorPicker
Define avTex.l = 0, *avBuf = AllocateMemory(16 * 16 * 4)
FillMemory(*avBuf, 16 * 16 * 4, $FF) ; pure white opaque texture
glGenTextures_(1, @avTex) : glBindTexture_(#GL_TEXTURE_2D, avTex)
glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MIN_FILTER, #GL_LINEAR)
glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MAG_FILTER, #GL_LINEAR)
glTexImage2D_(#GL_TEXTURE_2D, 0, #GL_RGBA, 16, 16, 0, #GL_RGBA, #GL_UNSIGNED_BYTE, *avBuf)
FreeMemory(*avBuf)

GL_BeginRenderTarget(*rt)
glClearColor_(0.0, 0.0, 0.0, 1.0) : glClear_(#GL_COLOR_BUFFER_BIT)
; Analytical rounded clip cuts square rect corners!
NeonF_ClipRoundBegin(20, 20, 80, 80, 28)
NeonF_RoundRect(0, 0, 120, 120, 0, 1.0, 0.0, 1.0, 1.0)
NeonF_ClipRoundEnd()
; Textured circular avatar at (180, 60, r=30)
NeonF_Avatar(180, 60, 30, "", avTex)
; GPU HSV SV-square at (20, 130, 100, 100) with Hue=0 (Red)
nfDrawHsvQuad(20, 130, 100, 100, 0.0, 0.0, 0.0)
glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *px)
GL_EndRenderTarget(*rt)
glDeleteTextures_(1, @avTex)

AssertTrue(Bool(ReadPx(*px, 256, 256, 60, 60, 0) = 255 And ReadPx(*px, 256, 256, 22, 22, 0) = 0),
           "NeonF_ClipRoundBegin clips square NeonF_RoundRect to rounded corners")
AssertTrue(Bool(ReadPx(*px, 256, 256, 180, 60, 0) = 255 And ReadPx(*px, 256, 256, 152, 32, 0) = 0),
           "NeonF_Avatar renders anti-aliased circular OpenGL texture")
AssertTrue(Bool(ReadPx(*px, 256, 256, 24, 134, 0) > 235 And ReadPx(*px, 256, 256, 24, 134, 1) > 220),
           "GPU HSV SV-square top-left is white")
AssertTrue(Bool(ReadPx(*px, 256, 256, 116, 134, 0) > 235 And ReadPx(*px, 256, 256, 116, 134, 1) < 20),
           "GPU HSV SV-square top-right is pure red for Hue=0")
AssertTrue(Bool(ReadPx(*px, 256, 256, 70, 226, 0) < 20),
           "GPU HSV SV-square bottom edge is black")

FreeMemory(*px)
GL_FreeRenderTarget(*rt)

; Restore 1280x720 canvas for widget interaction checks
Util_BaseWidth = 1280 : Util_BaseHeight = 720
GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 1280 : GL_ViewportH = 720

; ----------------------------------------------------------------------------
; 4. Wave 1 widget interaction checks
; ----------------------------------------------------------------------------
Neon_ChromeReset() : NeonF_Reset()

NeonF_LogStart()
Neon_ChromeBeginFrame(100, 70, #True, 0, 0, 0, 0.016)
Define bClicked.b = NeonF_Button(50, 50, 140, 40, "Go", #NEONF_BTN_FILLED)
Define bDis.b = NeonF_Button(50, 50, 140, 40, "Off", #NEONF_BTN_FILLED, #False)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
NeonF_LogStop()
AssertTrue(bClicked, "NeonF_Button fires on click")
AssertTrue(Bool(Not bDis), "Disabled NeonF_Button ignores click")
AssertTrue(Bool(Neon_AnimationActive = #True), "Ripple sets Neon_AnimationActive")
AssertTrue(Bool(NeonF_LogCount() >= 2), "NeonF_Log records SDF primitives")

Define sw.i = 0, stepI.i
MouseUpFrame()
Neon_ChromeBeginFrame(120, 115, #True, 0, 0, 0, 0.016)
Define swChg.b = NeonF_Switch(10, 100, 100, @sw, "Power")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(swChg And sw = 1), "NeonF_Switch toggles 0 -> 1")

Neon_ChromeReset() : NeonF_Reset() : sw = 1 : Neon_Animation("nfsw:10") = 0.0
For stepI = 1 To 30
  Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 1.0 / 60.0)
  NeonF_Switch(10, 100, 100, @sw, "Power")
  NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Next
Define anim60.f = Neon_Animation("nfsw:10")
Neon_ChromeReset() : NeonF_Reset() : sw = 1 : Neon_Animation("nfsw:10") = 0.0
For stepI = 1 To 120
  Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 1.0 / 240.0)
  NeonF_Switch(10, 100, 100, @sw, "Power")
  NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Next
Define anim240.f = Neon_Animation("nfsw:10")
AssertTrue(Bool(Abs(anim60 - anim240) < 0.01 And anim240 > 0.99), "Switch animation frame-rate independent (60Hz vs 240Hz)")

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

Define slVal.f = 0.0
MouseUpFrame()
Neon_ChromeBeginFrame(200, 325, #True, 0, 0, 0, 0.016)
Define slChg1.b = NeonF_Slider(13, 100, 300, 200, 44, @slVal, 0.0, 100.0, "Vol")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(slChg1 And slVal > 40.0 And slVal < 60.0), "NeonF_Slider click sets ~50")
Neon_ChromeBeginFrame(295, 10, #True, 0, 0, 0, 0.016)
Define slChg2.b = NeonF_Slider(13, 100, 300, 200, 44, @slVal, 0.0, 100.0, "Vol")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(slChg2 And slVal > 95.0), "NeonF_Slider drag follows X even off-track")
MouseUpFrame()

Define chipClosed.i = 0
Neon_ChromeBeginFrame(120, 416, #True, 0, 0, 0, 0.016)
Define chipClick.b = NeonF_Chip(14, 100, 400, "Tag", #False, #True, @chipClosed)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(chipClick And chipClosed = 0), "NeonF_Chip body click fires without closing")

MouseUpFrame()
Neon_ChromeBeginFrame(250, 466, #True, 0, 0, 0, 0.016)
AssertTrue(Bool(NeonF_Segmented(15, 100, 450, 300, 36, "A|B|C", 0) = 1), "NeonF_Segmented selects middle -> 1")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

MouseUpFrame()
Neon_ChromeBeginFrame(350, 520, #True, 0, 0, 0, 0.016)
AssertTrue(Bool(NeonF_TabBar(16, 100, 500, 300, 40, "One|Two|Three", 0) = 2), "NeonF_TabBar selects third -> 2")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

Define tf.String, tfCaret.i = 0 : tf\s = "Hi"
MouseUpFrame()
Neon_ChromeBeginFrame(150, 570, #True, 0, 0, 0, 0.016)
NeonF_TextField(17, 100, 550, 240, 42, @tf, "Title", "Hint", #NEONF_FIELD_OUTLINED, @tfCaret)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(Neon_FocusID = 17), "NeonF_TextField acquires focus")
Neon_ChromeBeginFrame(150, 570, #False, 0, 0, Asc("!"), 0.016)
NeonF_TextField(17, 100, 550, 240, 42, @tf, "Title", "Hint", #NEONF_FIELD_OUTLINED, @tfCaret)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(tf\s = "Hi!"), "NeonF_TextField inserts character")
Neon_ChromeBeginFrame(150, 570, #False, 0, #PB_Shortcut_Return, 0, 0.016)
Define tfSub.b = NeonF_TextField(17, 100, 550, 240, 42, @tf, "Title", "Hint", #NEONF_FIELD_OUTLINED, @tfCaret)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(tfSub, "NeonF_TextField Return submits")

; Dropdown
Define ddSel.i = 0
MouseUpFrame()
Neon_ChromeBeginFrame(550, 120, #True, 0, 0, 0, 0.016)
NeonF_Dropdown(18, 500, 100, 200, 40, "Red|Green|Blue", @ddSel, "Color")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(NeonF_OverlayBlocksMouse(), "Open NeonF_Dropdown blocks background mouse")
Neon_ChromeBeginFrame(550, 196, #False, 0, 0, 0, 0.016)
NeonF_Dropdown(18, 500, 100, 200, 40, "Red|Green|Blue", @ddSel, "Color")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(550, 196, #True, 0, 0, 0, 0.016)
NeonF_Dropdown(18, 500, 100, 200, 40, "Red|Green|Blue", @ddSel, "Color")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(ddSel = 1), "NeonF_Dropdown picks item -> 1")

; List scroll & select
Define lTop.i = 0, lPicked.i = -1, li.i
MouseUpFrame()
Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 0.016)
NeonF_ListBegin(19, 800, 100, 260, 180, 32, @lTop)
For li = 0 To 19 : NeonF_ListItem("Row " + Str(li)) : Next
NeonF_ListEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(880, 150, #False, -1, 0, 0, 0.016)
NeonF_ListBegin(19, 800, 100, 260, 180, 32, @lTop)
For li = 0 To 19 : NeonF_ListItem("Row " + Str(li)) : Next
NeonF_ListEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(lTop = 3), "NeonF_List scrolls 3 rows on wheel")

; Modal dialog scrim + pad nav
Neon_ChromeReset() : NeonF_Reset()
Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 0.016)
NeonF_Button(40, 40, 120, 40, "BG")
NeonF_DialogBegin(20, "Confirm", 400, 200) : NeonF_Button(560, 390, 120, 40, "OK") : NeonF_DialogEnd()
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(100, 60, #True, 0, 0, 0, 0.016)
Define bgHit.b = NeonF_Button(40, 40, 120, 40, "BG")
NeonF_DialogBegin(20, "Confirm", 400, 200) : NeonF_Button(560, 390, 120, 40, "OK") : NeonF_DialogEnd()
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(Not bgHit), "Modal dialog scrim blocks background NeonF_Button")

Neon_ChromeReset() : NeonF_Reset()
Neon_ChromeBeginFrame(-100, -100, #False, 0, 0, 0, 0.016)
NeonF_Button(100, 100, 140, 40, "First") : NeonF_Button(100, 160, 140, 40, "Second")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginNav(#NEON_NAV_NEXT, 0.016) : NeonF_Button(100, 100, 140, 40, "First") : NeonF_Button(100, 160, 140, 40, "Second") : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginNav(#NEON_NAV_NEXT, 0.016) : NeonF_Button(100, 100, 140, 40, "First") : NeonF_Button(100, 160, 140, 40, "Second") : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginNav(#NEON_NAV_ACTIVATE, 0.016)
Define pFirst.b = NeonF_Button(100, 100, 140, 40, "First")
Define pSecond.b = NeonF_Button(100, 160, 140, 40, "Second")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(Not pFirst And pSecond), "Neon_ChromeBeginNav activates second NeonF_Button")

; ----------------------------------------------------------------------------
; 5. Wave 2 widget checks (Nav, Overlays, Feedback, Pickers, Data, Layout)
; ----------------------------------------------------------------------------
Neon_ChromeReset() : NeonF_Reset()

; 5a. AppBar leading & trailing actions
Define leadHit.i = 0
Neon_ChromeBeginFrame(30, 26, #True, 0, 0, 0, 0.016)
NeonF_AppBar(0, 0, 800, 52, "App", #NEONF_ICON_MENU, @leadHit, "", #NEONF_ICON_SEARCH, #NEONF_ICON_SETTINGS)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(leadHit = #True), "NeonF_AppBar leading icon fires")

MouseUpFrame()
Neon_ChromeBeginFrame(770, 26, #True, 0, 0, 0, 0.016)
Define actHit.i = NeonF_AppBar(0, 0, 800, 52, "App", #NEONF_ICON_MENU, @leadHit, "", #NEONF_ICON_SEARCH, #NEONF_ICON_SETTINGS)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(actHit = 2), "NeonF_AppBar trailing action 2 fires (" + Str(actHit) + ")")

; 5b. NavRail & NavBar
MouseUpFrame()
Neon_ChromeBeginFrame(40, 160, #True, 0, 0, 0, 0.016)
Define railIdx.i = NeonF_NavRail(100, 10, 60, 80, 300, "Home|Files|Gear", "15|16|8", 0)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(railIdx = 1), "NeonF_NavRail selects second item -> 1")

MouseUpFrame()
Neon_ChromeBeginFrame(350, 650, #True, 0, 0, 0, 0.016)
Define barIdx.i = NeonF_NavBar(101, 100, 620, 300, 64, "A|B|C", "15|16|8", 0)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(barIdx = 2), "NeonF_NavBar selects third item -> 2")

; 5c. Drawer slide, scrim block, item click, Escape close
Define drwOpen.i = 1, drwPicked.b = #False
MouseUpFrame()
Neon_ChromeBeginFrame(100, 120, #False, 0, 0, 0, 0.016)
If NeonF_DrawerBegin(102, @drwOpen, 260, "Menu")
  NeonF_DrawerSection("MAIN")
  NeonF_DrawerItem("Item 1", #NEONF_ICON_HOME)
  NeonF_DrawerEnd()
EndIf
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(NeonF_OverlayBlocksMouse(), "Open NeonF_Drawer blocks background mouse")

Neon_ChromeBeginFrame(100, 120, #True, 0, 0, 0, 0.016)
If NeonF_DrawerBegin(102, @drwOpen, 260, "Menu")
  NeonF_DrawerSection("MAIN")
  drwPicked = NeonF_DrawerItem("Item 1", #NEONF_ICON_HOME)
  NeonF_DrawerEnd()
EndIf
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(drwPicked, "NeonF_DrawerItem clicks inside open drawer")

Neon_ChromeBeginFrame(0, 0, #False, 0, #PB_Shortcut_Escape, 0, 0.016)
If NeonF_DrawerBegin(102, @drwOpen, 260, "Menu") : NeonF_DrawerEnd() : EndIf
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(drwOpen = 0), "Escape dismisses NeonF_Drawer")

; 5d. PopupMenu open, item click, auto-close
Neon_ChromeReset() : NeonF_Reset()
NeonF_PopupOpen(103, 200, 200, 200)
AssertTrue(NeonF_PopupIsOpen(103), "NeonF_PopupIsOpen true after NeonF_PopupOpen")
Neon_ChromeBeginFrame(260, 220, #False, 0, 0, 0, 0.016)
If NeonF_PopupBegin(103) : NeonF_PopupItem("Copy", #NEONF_ICON_FILE) : NeonF_PopupSeparator() : NeonF_PopupEnd() : EndIf
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(260, 220, #True, 0, 0, 0, 0.016)
Define popClicked.b = #False
If NeonF_PopupBegin(103) : popClicked = NeonF_PopupItem("Copy", #NEONF_ICON_FILE) : NeonF_PopupEnd() : EndIf
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(popClicked And Not NeonF_PopupIsOpen(103)), "NeonF_PopupItem fires and closes popup")

; 5e. SearchBar typing & suggestion click
Define sq.String, sqCaret.i = 0
MouseUpFrame()
Neon_ChromeBeginFrame(180, 120, #True, 0, 0, 0, 0.016)
NeonF_SearchBar(104, 100, 100, 300, 40, @sq, "Find...", @sqCaret, "Alpha|Beta|Gamma")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(180, 120, #False, 0, 0, Asc("b"), 0.016)
NeonF_SearchBar(104, 100, 100, 300, 40, @sq, "Find...", @sqCaret, "Alpha|Beta|Gamma")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(sq\s = "b"), "NeonF_SearchBar captures typed character")
; Suggestion popup row 0 ("Beta") sits at y = 144 + 6 = 150..182
Neon_ChromeBeginFrame(180, 164, #True, 0, 0, 0, 0.016)
NeonF_SearchBar(104, 100, 100, 300, 40, @sq, "Find...", @sqCaret, "Alpha|Beta|Gamma")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(sq\s = "Beta"), "NeonF_SearchBar suggestion click fills query (" + sq\s + ")")

; 5f. Stepper, Banner, SnackBar auto-dismiss, Tooltip dwell, BottomSheet
MouseUpFrame()
Neon_ChromeBeginFrame(350, 220, #True, 0, 0, 0, 0.016)
AssertTrue(Bool(NeonF_Stepper(105, 100, 200, 300, 56, "One|Two|Three", 0) = 2), "NeonF_Stepper clicks step 2")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

Define banDis.i = 0
MouseUpFrame()
Neon_ChromeBeginFrame(480, 324, #True, 0, 0, 0, 0.016)
NeonF_Banner(100, 300, 400, 48, "Alert", #NEONF_BADGE_WARNING, "FIX", @banDis)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(banDis = #True), "NeonF_Banner close icon sets *Dismissed")

NeonF_SnackBarShow("Saved", "UNDO", 0.5)
For stepI = 1 To 15
  Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 0.04)
  NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Next
AssertTrue(Bool(Not nfSnack\Active), "NeonF_SnackBarShow auto-dismisses after duration")

; Tooltip dwell timer
For stepI = 1 To 15
  Neon_ChromeBeginFrame(150, 150, #False, 0, 0, 0, 0.04)
  NeonF_Tooltip("tt1", 100, 100, 100, 100, "Tip text", 0.4)
  AssertTrue(Bool(stepI < 11 Or nfTip\Pending), "Tooltip pending after dwell")
  NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Next

; BottomSheet modal scrim & Esc close
Define shOpen.i = 1
Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 0.016)
If NeonF_BottomSheetBegin(106, @shOpen, 220, "Sheet", #True) : NeonF_BottomSheetEnd() : EndIf
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(NeonF_OverlayBlocksMouse(), "Modal NeonF_BottomSheet blocks background mouse")
Neon_ChromeBeginFrame(0, 0, #False, 0, #PB_Shortcut_Escape, 0, 0.016)
If NeonF_BottomSheetBegin(106, @shOpen, 220, "Sheet", #True) : NeonF_BottomSheetEnd() : EndIf
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(shOpen = 0), "Escape dismisses NeonF_BottomSheet")

; 5g. RangeSlider, TextArea, SpinBox
Neon_ChromeReset() : NeonF_Reset()
Define rLo.f = 20.0, rHi.f = 80.0
Neon_ChromeBeginFrame(115, 128, #True, 0, 0, 0, 0.016)
Define rsChg.b = NeonF_RangeSlider(107, 100, 100, 200, 44, @rLo, @rHi, 0.0, 100.0, "R")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(rsChg And rLo < 15.0 And rLo <= rHi), "NeonF_RangeSlider moves lower thumb without crossing (" + StrF(rLo, 1) + ")")
MouseUpFrame()

Define ta.String, taScr.i = 0 : ta\s = "Line1"
Neon_ChromeBeginFrame(150, 220, #True, 0, 0, 0, 0.016)
NeonF_TextArea(108, 100, 200, 240, 100, @ta, "Notes", "", @taScr)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(150, 220, #False, 0, #PB_Shortcut_Return, 0, 0.016)
NeonF_TextArea(108, 100, 200, 240, 100, @ta, "Notes", "", @taScr)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(150, 220, #False, 0, 0, Asc("2"), 0.016)
NeonF_TextArea(108, 100, 200, 240, 100, @ta, "Notes", "", @taScr)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(ta\s = "Line1" + #LF$ + "2"), "NeonF_TextArea Return inserts newline and types on line 2")

Define spVal.f = 10.0
MouseUpFrame()
Neon_ChromeBeginFrame(280, 320, #True, 0, 0, 0, 0.016)
Define spChg.b = NeonF_SpinBox(109, 100, 300, 200, 40, @spVal, 0, 20, 5, 0)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(spChg And Abs(spVal - 15.0) < 0.01), "NeonF_SpinBox plus button steps 10 -> 15")

; 5h. DatePicker (Gregorian calendar math + click next month), TimePicker, ColorPicker
AssertTrue(Bool(nfDaysInMonth(2024, 2) = 29 And nfDaysInMonth(2026, 2) = 28), "Leap year calendar math exact")
AssertTrue(Bool(nfDayOfWeek(2026, 12, 14) = 1), "Dec 14, 2026 is Monday (1)")
Define dpY.i = 2026, dpM.i = 12, dpD.i = 14
MouseUpFrame()
Neon_ChromeBeginFrame(370, 124, #True, 0, 0, 0, 0.016)
Define dpChg.b = NeonF_DatePicker(110, 100, 100, 300, 300, @dpY, @dpM, @dpD)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(dpChg And dpY = 2027 And dpM = 1), "NeonF_DatePicker next month rolls Dec 2026 -> Jan 2027")

Define tpH.i = 10, tpM.i = 0
MouseUpFrame()
; Click 3 o'clock on clock dial (dcx=250, dcy=289 -> x=330, y=289)
Neon_ChromeBeginFrame(330, 289, #True, 0, 0, 0, 0.016)
Define tpChg.b = NeonF_TimePicker(111, 100, 100, 300, 320, @tpH, @tpM, #False)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(tpChg And tpH = 3), "NeonF_TimePicker dial click at 3 o'clock sets hour=3 (" + Str(tpH) + ")")

Define cpR.f = 0.0, cpG.f = 0.0, cpB.f = 0.0, cpA.f = 1.0
MouseUpFrame()
Neon_ChromeBeginFrame(360, 120, #True, 0, 0, 0, 0.016)
Define cpChg.b = NeonF_ColorPicker(112, 100, 100, 300, 300, @cpR, @cpG, @cpB, @cpA)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(cpChg And cpR > 0.7), "NeonF_ColorPicker SV drag updates RGB")

; 5i. ExpansionTile, DataTable sort & row click, Carousel, Layout helpers
Define expOn.i = 0
MouseUpFrame()
Neon_ChromeBeginFrame(150, 120, #True, 0, 0, 0, 0.016)
If NeonF_ExpansionBegin(113, 100, 100, 300, "Acc", @expOn, "", 100.0) : NeonF_ExpansionEnd() : EndIf
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(expOn = 1), "NeonF_ExpansionBegin toggles expanded on header click")

Define sCol.i = 0, sAsc.i = 1, tTop.i = 0, tRowHit.b = #False
MouseUpFrame()
Neon_ChromeBeginFrame(280, 118, #True, 0, 0, 0, 0.016)
Define sChg.b = NeonF_TableBegin(114, 100, 100, 300, 200, "Name|Size", @sCol, @sAsc, @tTop)
NeonF_TableRow("a.pb|12") : NeonF_TableRow("b.pb|34")
NeonF_TableEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(sChg And sCol = 1), "NeonF_TableBegin column header click changes SortCol -> 1")

MouseUpFrame()
Neon_ChromeBeginFrame(160, 155, #True, 0, 0, 0, 0.016)
NeonF_TableBegin(114, 100, 100, 300, 200, "Name|Size", @sCol, @sAsc, @tTop)
tRowHit = NeonF_TableRow("a.pb|12") : NeonF_TableRow("b.pb|34")
NeonF_TableEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(tRowHit, "NeonF_TableRow reports click on row 0")

Define carP.i = 0
MouseUpFrame()
Neon_ChromeBeginFrame(374, 180, #True, 0, 0, 0, 0.016)
Define carChg.b = NeonF_Carousel(115, 100, 100, 300, 180, "A|B|C", "1|2|3", @carP)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(carChg And carP = 1), "NeonF_Carousel next arrow advances page 0 -> 1")

; Flutter-style Layout helpers (Row, Column, Wrap, Space)
Define lx1.f, ly1.f, lx2.f, ly2.f, lx3.f, ly3.f
NeonF_LayoutRow(10, 20, 200, 50, 8, 4)
NeonF_LayoutNext(40, 20, @lx1, @ly1)
NeonF_LayoutSpace(12)
NeonF_LayoutNext(30, 20, @lx2, @ly2)
NeonF_LayoutEnd()
AssertTrue(Bool(Abs(lx1 - 14.0) < 0.01 And Abs(ly1 - 24.0) < 0.01 And Abs(lx2 - 74.0) < 0.01),
           "NeonF_LayoutRow + Space places items accurately")

NeonF_LayoutWrap(0, 0, 100, 200, 10, 10, 0)
NeonF_LayoutNext(60, 20, @lx1, @ly1)
NeonF_LayoutNext(60, 20, @lx2, @ly2) ; 60+10+60 > 100 -> wraps to row 2 (x=0, y=30)
NeonF_LayoutNext(30, 20, @lx3, @ly3) ; x=70, y=30
NeonF_LayoutEnd()
AssertTrue(Bool(Abs(lx2 - 0.0) < 0.01 And Abs(ly2 - 30.0) < 0.01 And Abs(lx3 - 70.0) < 0.01),
           "NeonF_LayoutWrap wraps cleanly onto next row")

; ----------------------------------------------------------------------------
; 6. Wave 3 checks: Drawer/BottomSheet opening-click regression + all 4 groups
; ----------------------------------------------------------------------------
Neon_ChromeReset() : NeonF_Reset()

; 6a. REGRESSION: Opening Drawer & BottomSheet from a button click in the SAME frame
;     after idle closed frames must NOT immediately dismiss them!
Define regDrw.i = 0, regSht.i = 0
; Idle frame while closed (animation initializes to 0.0)
Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 0.016)
NeonF_DrawerBegin(200, @regDrw, 280, "Menu")
NeonF_BottomSheetBegin(201, @regSht, 220, "Sheet", #True)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()

; Frame with click at (30, 30) that sets regDrw = 1 (like hamburger button!)
Neon_ChromeBeginFrame(30, 30, #True, 0, 0, 0, 0.004) ; 240 Hz dt!
regDrw = 1
If NeonF_DrawerBegin(200, @regDrw, 280, "Menu") : NeonF_DrawerEnd() : EndIf
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(regDrw = 1), "REGRESSION: Drawer stays open on opening click at 240Hz dt")

; Same regression for BottomSheet opened from a button at y=200
MouseUpFrame()
Neon_ChromeBeginFrame(400, 200, #True, 0, 0, 0, 0.004)
regSht = 1
If NeonF_BottomSheetBegin(201, @regSht, 220, "Sheet", #True) : NeonF_BottomSheetEnd() : EndIf
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(regSht = 1), "REGRESSION: BottomSheet stays open on opening click at 240Hz dt")

; 6b. FBO pixel proof: Shimmer & Frosted Glass Backdrop Blur
Define *rt3.GLRenderTarget = GL_CreateRenderTarget(256, 256, #False)
Define *px3 = AllocateMemory(256 * 256 * 4)
GL_BeginRenderTarget(*rt3)
Util_BaseWidth = 256 : Util_BaseHeight = 256
GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 256 : GL_ViewportH = 256
glDisable_(#GL_SCISSOR_TEST)
glClearColor_(0.0, 0.0, 0.0, 1.0) : glClear_(#GL_COLOR_BUFFER_BIT)
; Sharp red/blue vertical split at x = 128
NeonF_RoundRect(0, 0, 128, 128, 0, 1.0, 0.0, 0.0, 1.0)
NeonF_RoundRect(128, 0, 128, 128, 0, 0.0, 0.0, 1.0, 1.0)
; Frosted glass card over the split at (64, 20, 128, 88) blurs red and blue together at x=128!
NeonF_GlassCard(64, 20, 128, 88, 16, 2.0, 0.10)
; Shimmer bar at bottom
NeonF_Shimmer(20, 160, 200, 30, 12)
glPixelStorei_(#GL_PACK_ALIGNMENT, 1)
glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *px3)
GL_EndRenderTarget(*rt3)

; At seam (128, 64) under glass, both red and blue channels must be > 40 (blurred blend!)
Define gRed.i = ReadPx(*px3, 256, 256, 128, 64, 0)
Define gBlue.i = ReadPx(*px3, 256, 256, 128, 64, 2)
AssertTrue(Bool(gRed > 40 And gBlue > 40), "NeonF_GlassCard blurs sharp seam underneath (R=" + Str(gRed) + " B=" + Str(gBlue) + ")")
AssertTrue(Bool(ReadPx(*px3, 256, 256, 120, 175, 0) > 10), "NeonF_Shimmer renders lit rounded placeholder")
FreeMemory(*px3)
GL_FreeRenderTarget(*rt3)

Util_BaseWidth = 1280 : Util_BaseHeight = 720
GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 1280 : GL_ViewportH = 720
Neon_ChromeReset() : NeonF_Reset()

; 6c. ScrollView wheel scrolling & offset
Define svY.f = 0.0
Neon_ChromeBeginFrame(150, 150, #False, -1, 0, 0, 0.05)
NeonF_ScrollViewBegin(210, 100, 100, 200, 150, 500, @svY)
Define gotOff.f = NeonF_ScrollOffsetY()
NeonF_ScrollViewEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(svY > 1.0 And Abs(gotOff - svY) < 0.01), "NeonF_ScrollView scrolls smoothly on wheel")

; 6d. TreeView expand chevron toggle & node click
Define trTop.i = 0, trExp.i = 0
MouseUpFrame()
; Chevron is at rx + 6 = 100+6+6 = 112..130, y = 106 + 6 = 112..130
Neon_ChromeBeginFrame(120, 120, #True, 0, 0, 0, 0.016)
NeonF_TreeBegin(211, 100, 100, 260, 180, 30, @trTop)
NeonF_TreeNode("Root", 0, #True, @trExp)
NeonF_TreeEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(trExp = 1), "NeonF_TreeNode chevron click toggles expanded 0 -> 1")

; 6e. SplitView drag ratio update
Define spRat.f = 0.5
MouseUpFrame()
; Bar sits at x = 100 + (400 - 10) * 0.5 = 295..305
Neon_ChromeBeginFrame(300, 150, #True, 0, 0, 0, 0.016)
NeonF_SplitView(212, 100, 100, 400, 200, @spRat)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(200, 150, #True, 0, 0, 0, 0.016)
Define spChg.b = NeonF_SplitView(212, 100, 100, 400, 200, @spRat)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(spChg And spRat < 0.35 And NeonF_Split1W > 0 And NeonF_Split2W > 0), "NeonF_SplitView drag updates ratio & pane rects")

; 6f. ReorderableList drag row 0 -> row 2
Define rf.i = -1, rtI.i = -1, reoDone.b = #False
MouseUpFrame()
Neon_ChromeBeginFrame(150, 125, #True, 0, 0, 0, 0.016)
NeonF_ReorderBegin(213, 100, 100, 240, 160, 40, 3)
NeonF_ReorderItem(0, "A") : NeonF_ReorderItem(1, "B") : NeonF_ReorderItem(2, "C")
NeonF_ReorderEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(150, 205, #True, 0, 0, 0, 0.016)
NeonF_ReorderBegin(213, 100, 100, 240, 160, 40, 3)
NeonF_ReorderItem(0, "A") : NeonF_ReorderItem(1, "B") : NeonF_ReorderItem(2, "C")
NeonF_ReorderEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(150, 205, #False, 0, 0, 0, 0.016)
NeonF_ReorderBegin(213, 100, 100, 240, 160, 40, 3)
reoDone = NeonF_ReorderItem(0, "A", "", @rf, @rtI) : NeonF_ReorderItem(1, "B") : NeonF_ReorderItem(2, "C")
NeonF_ReorderEnd() : NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(reoDone And rf = 0 And rtI = 2), "NeonF_ReorderItem reports drag 0 -> 2")

; 6g. DismissibleRow drag > 38% width dismisses
MouseUpFrame()
Neon_ChromeBeginFrame(300, 120, #True, 0, 0, 0, 0.016)
NeonF_DismissibleRow(214, 100, 100, 300, 44, "Mail")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(140, 120, #True, 0, 0, 0, 0.016)
NeonF_DismissibleRow(214, 100, 100, 300, 44, "Mail")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
Neon_ChromeBeginFrame(140, 120, #False, 0, 0, 0, 0.016)
Define disRes.b = NeonF_DismissibleRow(214, 100, 100, 300, 44, "Mail")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(disRes, "NeonF_DismissibleRow dismisses after swipe > 38% width")

; 6h. RatingBar half-star click & ValidatedField & ComboBox
Define rate.f = 0.0
MouseUpFrame()
; Star 2 (0-based) starts at x = 100 + 2 * (30 + 6) = 172; left half x=178 -> 2.5 stars!
Neon_ChromeBeginFrame(178, 115, #True, 0, 0, 0, 0.016)
Define rateChg.b = NeonF_RatingBar(215, 100, 100, 30, @rate, 5, #True)
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(Bool(rateChg And Abs(rate - 2.5) < 0.01), "NeonF_RatingBar half-star click sets 2.5 (" + StrF(rate, 1) + ")")

Define vf.String : vf\s = "abc"
NeonF_ValidatedField(216, 100, 200, 220, 40, @vf, "User", "", "Too short", "", 10)
Define cbTxt.String : cbTxt\s = ""
MouseUpFrame()
; Click ComboBox chevron at right edge (300, 280)
Neon_ChromeBeginFrame(300, 280, #True, 0, 0, 0, 0.016)
NeonF_ComboBox(217, 100, 260, 220, 40, @cbTxt, "Vulkan|OpenGL|Metal", "API")
NeonF_OverlayEnd() : Neon_ChromeEndFrame()
AssertTrue(NeonF_OverlayBlocksMouse(), "NeonF_ComboBox chevron opens suggestions popup")

; 6i. Flex Alignment, Expanded, Grid, Typography, Curves & 60Hz vs 240Hz Spring Physics
Define fx1.f, fy1.f, fw1.f, fh1.f, fx2.f, fy2.f, fw2.f, fh2.f
NeonF_LayoutFlexBegin(0, 0, 320, 40, 2, #False, #NEONF_ALIGN_START, 20, 0, 0)
NeonF_LayoutExpanded(1.0, 3.0, @fx1, @fy1, @fw1, @fh1)
NeonF_LayoutExpanded(2.0, 3.0, @fx2, @fy2, @fw2, @fh2)
NeonF_LayoutEnd()
AssertTrue(Bool(Abs(fw1 - 100.0) < 0.1 And Abs(fw2 - 200.0) < 0.1 And Abs(fx2 - 120.0) < 0.1),
           "NeonF_LayoutFlex + Expanded splits 300px in 1:2 ratio")

NeonF_LayoutGrid(0, 0, 210, 200, 2, 10, 10, 0, 50)
NeonF_LayoutGridNext(@fx1, @fy1, @fw1, @fh1)
NeonF_LayoutGridNext(@fx2, @fy2, @fw2, @fh2)
NeonF_LayoutEnd()
AssertTrue(Bool(Abs(fw1 - 100.0) < 0.1 And Abs(fx2 - 110.0) < 0.1 And Abs(fh2 - 50.0) < 0.1),
           "NeonF_LayoutGrid computes 2-column geometry accurately")

AssertTrue(NeonF_FontsInit(1.0), "NeonF_FontsInit builds M3 typography scale")
AssertTrue(Bool(NeonF_FontOf(#NEONF_TYPE_DISPLAY) <> 0 And NeonF_FontOf(#NEONF_TYPE_BODY) <> 0), "NeonF_FontOf returns display & body fonts")
AssertTrue(Bool(NeonF_Ease(#NEONF_CURVE_EASE_OUT_BACK, 0.7) > 1.0), "EaseOutBack overshoots past 1.0")
AssertTrue(Bool(Abs(NeonF_Ease(#NEONF_CURVE_BOUNCE_OUT, 1.0) - 1.0) < 0.001), "BounceOut settles at 1.0")

; Spring physics 60 Hz vs 240 Hz equivalence over 0.4s
NeonF_Reset()
For stepI = 1 To 24
  Neon_DeltaTime = 1.0 / 60.0
  Define sp60.f = NeonF_Spring("sp_test", 100.0, 260.0, 18.0, 0.0)
Next
NeonF_Reset()
For stepI = 1 To 96
  Neon_DeltaTime = 1.0 / 240.0
  Define sp240.f = NeonF_Spring("sp_test", 100.0, 260.0, 18.0, 0.0)
Next
AssertTrue(Bool(Abs(sp60 - sp240) < 0.5 And sp240 > 85.0),
           "NeonF_Spring sub-stepped physics matches at 60Hz (" + StrF(sp60, 2) + ") and 240Hz (" + StrF(sp240, 2) + ")")

; The animation clock after days. The waiting ring turns 3.8 radians a second, in its first second and in a
; second a week or thirty years on. The clock was a single until 2026-12-26: past 73 hours the ring ran at
; nearly twice its speed, and past 6 days it stood still.
Procedure.f RingTurned(At.d)        ; how far the ring's start goes round in sixty frames of a sixtieth of a second, from a clock of At
  Protected i.i, first.f, last.f
  NeonF_Reset() : nfClock = At
  For i = 0 To 60
    Neon_ChromeBeginFrame(-100, -100, #False, 0, 0, 0, 1.0 / 60.0)
    NeonF_LogStart()
    NeonF_CircularProgress(60, 60, 30)
    NeonF_LogStop()
    NeonF_OverlayEnd() : Neon_ChromeEndFrame()
    ForEach NeonF_Log()
      If NeonF_Log()\Kind = #NEONF_LOG_ARC
        last = NeonF_Log()\P3 : If i = 0 : first = last : EndIf
        If last < 0.0 Or last >= 6.2832 : ProcedureReturn -1.0 : EndIf      ; the angle handed on is within one turn
      EndIf
    Next
  Next
  last - first : If last < 0.0 : last + 6.2831853 : EndIf
  ProcedureReturn last
EndProcedure
Define ring0.f = RingTurned(0.0), ringWeek.f = RingTurned(604800.0), ringYears.f = RingTurned(946080000.0)
AssertTrue(Bool(Abs(ring0 - 3.8) < 0.002), "The waiting ring turns 3.8 radians in its first second (" + StrF(ring0, 4) + ")")
AssertTrue(Bool(Abs(ringWeek - 3.8) < 0.002), "The waiting ring turns as far in a second after a week (" + StrF(ringWeek, 4) + ")")
AssertTrue(Bool(Abs(ringYears - 3.8) < 0.002), "The waiting ring turns as far in a second after thirty years (" + StrF(ringYears, 4) + ")")
NeonF_Reset() : nfClock = 604800.0
Define cyc0.f = nfClockCycle(0.72) : nfClock + 0.25
Define cyc1.f = nfClockCycle(0.72) - cyc0 : If cyc1 < 0.0 : cyc1 + 1.0 : EndIf
AssertTrue(Bool(Abs(cyc1 - 0.18) < 0.00001), "A quarter of a second after a week moves the waiting bar 0.18 of its cycle (" + StrF(cyc1, 6) + ")")
nfClock = 5.5 : Define half1.f = nfClockCycle(1.0) : nfClock = 4.5 : Define half2.f = nfClockCycle(1.0)
nfClock = 7.75 : Define part3.f = nfClockCycle(1.0) : nfClock = 7.25 : Define part4.f = nfClockCycle(1.0)
AssertTrue(Bool(half1 = 0.5 And half2 = 0.5 And part3 = 0.75 And part4 = 0.25), "A place in the cycle is what is left over a whole number, above a half and below it")
nfClock = 0.999999999999 : Define under1.f = nfClockCycle(1.0)
AssertTrue(Bool(under1 >= 0.0 And under1 < 1.0), "A place in the cycle just under one does not come out as one (" + StrF(under1, 6) + ")")
NeonF_Reset()

; ============================================================================
; 7. WAVE 4: TRANSPARENT SCROLLVIEW, FLAT/CENTERED APPBAR, DANGER+ICON BUTTON,
;    PASSWORD OBSCURETEXT, SWITCHTILE, HUD MIRROR & 11 EXTRA ICONS
; ============================================================================
NeonF_Reset()
NeonF_ThemeDark()

; 7a. Transparent NeonF_ScrollViewBegin (DrawSurface = #False) leaves background untouched
Define *rtW4 = GL_CreateRenderTarget(256, 256, #False)
AssertTrue(Bool(*rtW4 <> 0), "Create FBO for Wave 4 pixel proofs")
If *rtW4
  Define *pxW4 = AllocateMemory(256 * 256 * 4)
  GL_BeginRenderTarget(*rtW4)
  Util_BaseWidth = 256 : Util_BaseHeight = 256
  GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 256 : GL_ViewportH = 256
  glDisable_(#GL_SCISSOR_TEST)
  glClearColor_(0.0, 0.8, 0.2, 1.0)
  glClear_(#GL_COLOR_BUFFER_BIT)
  Define svTransY.f = 0.0
  Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 0.016)
  NeonF_ScrollViewBegin(301, 20, 20, 200, 180, 400, @svTransY, 0, #False, #False)
  NeonF_RoundRect(40, 40, 40, 40, 4, 1.0, 0.1, 0.1, 1.0) ; drawn inside viewport
  NeonF_RoundRect(40, 220, 40, 40, 4, 1.0, 1.0, 0.0, 1.0) ; below viewport -> clipped out!
  NeonF_ScrollViewEnd()
  Neon_ChromeEndFrame()
  glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *pxW4)
  ; Empty spot inside scroll view (150, 100) must still be green background (no filled card!)
  Define bgG.i = ReadPx(*pxW4, 256, 256, 150, 100, 1)
  Define bgR.i = ReadPx(*pxW4, 256, 256, 150, 100, 0)
  AssertTrue(Bool(bgG > 190 And bgR < 15), "Transparent ScrollView draws no card surface (G=" + Str(bgG) + ", R=" + Str(bgR) + ")")
  ; Child inside viewport (60, 60) is red
  AssertTrue(Bool(ReadPx(*pxW4, 256, 256, 60, 60, 0) > 220), "Transparent ScrollView renders child inside bounds")
  ; Child outside viewport (60, 230) is clipped back to green background
  AssertTrue(Bool(ReadPx(*pxW4, 256, 256, 60, 230, 0) < 15 And ReadPx(*pxW4, 256, 256, 60, 230, 1) > 190),
             "Transparent ScrollView clips child outside bounds")

  ; 7b. Flat centered AppBar draws flush corners (no shadow below, sharp top-left pixel filled)
  glClearColor_(0.0, 0.0, 0.0, 1.0)
  glClear_(#GL_COLOR_BUFFER_BIT)
  Define flatLead.i = 0
  Neon_ChromeBeginFrame(0, 0, #False, 0, 0, 0, 0.016)
  NeonF_AppBar(0, 0, 256, 48, "Centered", #NEONF_ICON_MENU, @flatLead, "", #NEONF_ICON_POWER, 0, 0, #True, #True)
  Neon_ChromeEndFrame()
  glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *pxW4)
  ; Sharp top-left corner (0, 0) must be SurfaceLow (non-black) rather than rounded transparent corner
  AssertTrue(Bool(ReadPx(*pxW4, 256, 256, 1, 1, 0) + ReadPx(*pxW4, 256, 256, 1, 1, 1) + ReadPx(*pxW4, 256, 256, 1, 1, 2) > 20),
             "Flat NeonF_AppBar fills sharp corner flush to edge")

  ; 7c. Danger Button + leading Icon renders error-red fill and triggers click
  glClearColor_(0.0, 0.0, 0.0, 1.0)
  glClear_(#GL_COLOR_BUFFER_BIT)
  MouseUpFrame()
  Neon_ChromeBeginFrame(90, 80, #True, 0, 0, 0, 0.016)
  Define dangerClk.b = NeonF_Button(20, 60, 160, 40, "STOP", #NEONF_BTN_DANGER, #True, -1, #NEONF_ICON_POWER)
  Neon_ChromeEndFrame()
  glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *pxW4)
  Define dngR.i = ReadPx(*pxW4, 256, 256, 36, 80, 0)
  Define dngB.i = ReadPx(*pxW4, 256, 256, 36, 80, 2)
  AssertTrue(Bool(dangerClk And dngR > 180 And dngR > dngB + 30), "NeonF_Button #NEONF_BTN_DANGER + icon fills error red and clicks")

  ; 7d. NeonF_MirrorBegin / End horizontally mirrors asymmetric red-left / blue-right panel
  glClearColor_(0.0, 0.0, 0.0, 1.0)
  glClear_(#GL_COLOR_BUFFER_BIT)
  NeonF_MirrorBegin(20, 20, 200, 100, #True, #False)
  NeonF_RoundRect(20, 20, 100, 100, 0, 1.0, 0.0, 0.0, 1.0)  ; left half = red
  NeonF_RoundRect(120, 20, 100, 100, 0, 0.0, 0.0, 1.0, 1.0) ; right half = blue
  NeonF_MirrorEnd()
  glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *pxW4)
  ; After horizontal mirror: left side (60, 70) must be BLUE, right side (180, 70) must be RED!
  AssertTrue(Bool(ReadPx(*pxW4, 256, 256, 60, 70, 2) > 220 And ReadPx(*pxW4, 256, 256, 60, 70, 0) < 20),
             "NeonF_MirrorBegin/End mirrors right blue to left")
  AssertTrue(Bool(ReadPx(*pxW4, 256, 256, 180, 70, 0) > 220 And ReadPx(*pxW4, 256, 256, 180, 70, 2) < 20),
             "NeonF_MirrorBegin/End mirrors left red to right")

  ; 7e. NeonF_TextMirrored flips glyph horizontally (asymmetric "L": stem moves from left half to right half)
  glClearColor_(0.0, 0.0, 0.0, 1.0)
  glClear_(#GL_COLOR_BUFFER_BIT)
  Define *mFont.GLFont = NeonF_FontOf(#NEONF_TYPE_DISPLAY)
  NeonF_TextMirrored(*mFont, 40, 40, "L", 1.0, 1.0, 1.0, 1.0, #True, #False)
  glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *pxW4)
  Define lW.i = Int(GetGLTextWidth(*mFont, "L"))
  Define lH.i = Int(*mFont\LineHeight)
  Define leftInk.i = 0, rightInk.i = 0, mx.i, my.i
  For my = 40 To 40 + lH / 2
    For mx = 40 To 40 + lW / 2 - 1
      If ReadPx(*pxW4, 256, 256, mx, my, 0) > 80 : leftInk + 1 : EndIf
    Next
    For mx = 40 + lW / 2 To 40 + lW
      If ReadPx(*pxW4, 256, 256, mx, my, 0) > 80 : rightInk + 1 : EndIf
    Next
  Next
  AssertTrue(Bool(rightInk > leftInk And rightInk > 5),
             "NeonF_TextMirrored flips 'L' vertical stem to right half (L=" + Str(leftInk) + ", R=" + Str(rightInk) + ")")

  ; 7f. All 11 new built-in icons (32..42) render visible SDF pixels
  Define iconI.i, allIconsOk.b = #True
  For iconI = #NEONF_ICON_COPY To #NEONF_ICON_EXPAND
    glClearColor_(0.0, 0.0, 0.0, 1.0)
    glClear_(#GL_COLOR_BUFFER_BIT)
    NeonF_Icon(iconI, 64, 64, 48, 1.0, 1.0, 1.0, 1.0)
    glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *pxW4)
    Define litPx.i = 0
    For my = 36 To 92
      For mx = 36 To 92
        If ReadPx(*pxW4, 256, 256, mx, my, 0) > 100 : litPx + 1 : EndIf
      Next
    Next
    If litPx < 10 : allIconsOk = #False : EndIf
  Next
  AssertTrue(allIconsOk, "All 11 new SDF icons (#NEONF_ICON_COPY..#NEONF_ICON_EXPAND) render pixels")

  GL_EndRenderTarget(*rtW4)
  GL_FreeRenderTarget(*rtW4)
  FreeMemory(*pxW4)
EndIf
Util_BaseWidth = 1280 : Util_BaseHeight = 720
GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 1280 : GL_ViewportH = 720

; 7g. Password ObscureText edits real text and blocks Ctrl+C clipboard leakage
Define pwTxt.String : pwTxt\s = "ab"
Define pwCar.i = 2
Define ClipWas.s = nbClipGet()      ; put back at the end
nbClipPut("SAFE_CLIP")
MouseUpFrame()
Neon_ChromeBeginFrame(150, 120, #True, 0, 0, 0, 0.016)
NeonF_TextField(310, 100, 100, 220, 40, @pwTxt, "Password", "", #NEONF_FIELD_OUTLINED, @pwCar, #True, #True)
Neon_ChromeEndFrame()
MouseUpFrame()
; Type 'z' -> real string becomes "abz"
Neon_ChromeBeginFrame(150, 120, #False, 0, 0, 'z', 0.016)
NeonF_TextField(310, 100, 100, 220, 40, @pwTxt, "Password", "", #NEONF_FIELD_OUTLINED, @pwCar, #True, #True)
Neon_ChromeEndFrame()
AssertTrue(Bool(pwTxt\s = "abz" And pwCar = 3), "ObscureText NeonF_TextField edits real string ('" + pwTxt\s + "')")
; Ctrl+C must NOT overwrite clipboard when ObscureText = #True
Neon_ChromeBeginFrame(150, 120, #False, 0, #PB_Shortcut_C, 0, 0.016)
Neon_KeyCtrl = #True
NeonF_TextField(310, 100, 100, 220, 40, @pwTxt, "Password", "", #NEONF_FIELD_OUTLINED, @pwCar, #True, #True)
Neon_ChromeEndFrame()
AssertTrue(Bool(nbClipGet() = "SAFE_CLIP"), "ObscureText blocks Ctrl+C clipboard copy")

; 7h. NeonF_SwitchTile toggles on left-title click AND right-switch click
Define swtVal.i = 0
MouseUpFrame()
Neon_ChromeBeginFrame(130, 125, #True, 0, 0, 0, 0.016)
Define swt1.b = NeonF_SwitchTile(311, 100, 100, 320, 50, "HUD Mirror", @swtVal, "Flip horizontally", #NEONF_ICON_GLOBE)
Neon_ChromeEndFrame()
AssertTrue(Bool(swt1 And swtVal = 1), "NeonF_SwitchTile toggles on left title click")
MouseUpFrame()
Neon_ChromeBeginFrame(390, 125, #True, 0, 0, 0, 0.016)
Define swt2.b = NeonF_SwitchTile(311, 100, 100, 320, 50, "HUD Mirror", @swtVal, "Flip horizontally", #NEONF_ICON_GLOBE)
Neon_ChromeEndFrame()
AssertTrue(Bool(swt2 And swtVal = 0), "NeonF_SwitchTile toggles on right switch click")

; ============================================================================
; 8. WAVE 5: FLEX PLACEMENT, NESTED CLIPS, TEXT EDITING, KEYS AND PADS, AND THE
;    WIDGETS NO CHECK HAD NAMED
; ============================================================================
Procedure FrameAt(MX.i, MY.i, Down.b = #False, Wheel.i = 0, Code.i = 0, Char.i = 0, Ctrl.b = #False, Shift.b = #False)
  Neon_ChromeBeginFrame(MX, MY, Down, Wheel, Code, Char, 0.016)
  Neon_KeyCtrl = Ctrl : NeonF_KeyShift = Shift
EndProcedure

Procedure KeyFrame(Code.i, Char.i = 0, Ctrl.b = #False, Shift.b = #False)
  FrameAt(5, 700, #False, 0, Code, Char, Ctrl, Shift)
EndProcedure

Procedure FrameDone()
  NeonF_OverlayEnd() : Neon_ChromeEndFrame()
EndProcedure

Procedure FreshStart()
  Neon_ChromeReset() : NeonF_Reset()
  FrameAt(5, 700) : FrameDone()
EndProcedure

Procedure.b Near(A.f, B.f, Tol.f = 0.1)
  ProcedureReturn Bool(Abs(A - B) <= Tol)
EndProcedure

; --- 8a. Flex places fixed items, and flex and grid nest ---
FreshStart()
Define ax.f, ay.f, bx.f, by.f, cw.f, ch.f
NeonF_LayoutFlexBegin(0, 0, 300, 40, 2, #False, #NEONF_ALIGN_CENTER, 10, 0, 100)
NeonF_LayoutNext(50, 20, @ax, @ay) : NeonF_LayoutNext(50, 20, @bx, @by) : NeonF_LayoutEnd()
AssertTrue(Bool(Near(ax, 95) And Near(bx, 155)), "Flex CENTER places fixed items (" + StrF(ax, 1) + ", " + StrF(bx, 1) + ")")
NeonF_LayoutFlexBegin(0, 0, 300, 40, 2, #False, #NEONF_ALIGN_END, 10, 0, 100)
NeonF_LayoutNext(50, 20, @ax, @ay) : NeonF_LayoutNext(50, 20, @bx, @by) : NeonF_LayoutEnd()
AssertTrue(Bool(Near(ax, 190) And Near(bx, 250)), "Flex END places fixed items")
NeonF_LayoutFlexBegin(0, 0, 300, 40, 2, #False, #NEONF_ALIGN_SPACE_BETWEEN, 10, 0, 100)
NeonF_LayoutNext(50, 20, @ax, @ay) : NeonF_LayoutNext(50, 20, @bx, @by) : NeonF_LayoutEnd()
AssertTrue(Bool(Near(ax, 0) And Near(bx, 250)), "Flex SPACE_BETWEEN places fixed items")
NeonF_LayoutFlexBegin(0, 0, 40, 300, 2, #True, #NEONF_ALIGN_SPACE_EVENLY, 10, 0, 100)
NeonF_LayoutNext(20, 50, @ax, @ay) : NeonF_LayoutNext(20, 50, @bx, @by) : NeonF_LayoutEnd()
AssertTrue(Bool(Near(ay, 66.67) And Near(by, 183.33)), "Vertical flex SPACE_EVENLY places fixed items")
NeonF_LayoutColumn(10, 10, 300, 300, 8)
NeonF_LayoutNext(300, 40, @ax, @ay)
NeonF_LayoutFlexBegin(ax, ay, 300, 40, 2, #False, #NEONF_ALIGN_START, 10, 0, 50)
NeonF_LayoutNext(50, 20, @bx, @by) : NeonF_LayoutExpanded(1, 1, @bx, @by, @cw, @ch)
NeonF_LayoutGrid(bx, by, cw, ch, 2, 10, 10, 0, 15)
NeonF_LayoutGridNext(@bx, @by, @cw, @ch) : NeonF_LayoutGridNext(@bx, @by, @cw, @ch)
NeonF_LayoutEnd() : NeonF_LayoutEnd()
AssertTrue(Bool(Near(cw, 115) And Near(bx, 195)), "A grid nests in a flex (" + StrF(bx, 1) + ", " + StrF(cw, 1) + ")")
NeonF_LayoutNext(300, 40, @bx, @by) : NeonF_LayoutEnd()
AssertTrue(Bool(Near(by, 58) And nfLayoutDepth = 0), "The column goes on after the nested flex")
NeonF_LayoutRow(0, 0, 10, 10) : FrameDone()
AssertTrue(Bool(nfLayoutDepth = 0), "A container never ended goes with its frame")

; --- 8b. Selection, undo and the clipboard in a text field ---
Procedure.b FieldFrame(*Txt.String)
  Protected r.b = NeonF_TextField(400, 100, 100, 240, 40, *Txt)
  FrameDone()
  ProcedureReturn r
EndProcedure
Define edText.String : edText\s = "abcd"
Define edW.f = GetGLTextWidth(*Neon_FontUI, "abcd")
FreshStart()
FrameAt(114 + edW + 20, 120, #True) : FieldFrame(@edText) : FrameAt(5, 700) : FieldFrame(@edText)
KeyFrame(#PB_Shortcut_Left, 0, #False, #True) : FieldFrame(@edText)
KeyFrame(#PB_Shortcut_Left, 0, #False, #True) : FieldFrame(@edText)
KeyFrame(0, 'X') : FieldFrame(@edText)
AssertTrue(Bool(edText\s = "abX"), "Shift+Left selects and typing replaces it (" + edText\s + ")")
KeyFrame(0, 'Y') : FieldFrame(@edText)
KeyFrame(#PB_Shortcut_Z, 0, #True) : FieldFrame(@edText)
AssertTrue(Bool(edText\s = "abcd"), "Ctrl+Z takes back one run of typing (" + edText\s + ")")
KeyFrame(#PB_Shortcut_Y, 0, #True) : FieldFrame(@edText)
AssertTrue(Bool(edText\s = "abXY"), "Ctrl+Y brings it again (" + edText\s + ")")
KeyFrame(#PB_Shortcut_Z, 0, #True) : FieldFrame(@edText)
KeyFrame(#PB_Shortcut_Z, 0, #True, #True) : FieldFrame(@edText)
AssertTrue(Bool(edText\s = "abXY"), "Ctrl+Shift+Z brings it again")
KeyFrame(#PB_Shortcut_Home) : FieldFrame(@edText) : KeyFrame(0, '>') : FieldFrame(@edText)
AssertTrue(Bool(edText\s = ">abXY"), "Home moves the caret of a field that has no *CaretPos")
edText\s = "program" : KeyFrame(0) : FieldFrame(@edText) : KeyFrame(#PB_Shortcut_Z, 0, #True) : FieldFrame(@edText)
AssertTrue(Bool(edText\s = "program"), "Text set by the program ends the undo history")
; drag over "rog"
Define dx1.f = 114 + GetGLTextWidth(*Neon_FontUI, "p"), dx2.f = 114 + GetGLTextWidth(*Neon_FontUI, "prog")
FrameAt(dx1, 120, #True) : FieldFrame(@edText) : FrameAt(dx2, 120, #True) : FieldFrame(@edText) : FrameAt(dx2, 120) : FieldFrame(@edText)
KeyFrame(#PB_Shortcut_X, 0, #True) : FieldFrame(@edText)
AssertTrue(Bool(edText\s = "pram" And nbClipGet() = "rog"), "Dragging selects and Ctrl+X cuts just that (" + edText\s + ")")
KeyFrame(#PB_Shortcut_V, 0, #True) : FieldFrame(@edText)
AssertTrue(Bool(edText\s = "program"), "Ctrl+V puts it back at the caret")
Define pwText.String : pwText\s = "pw"
FreshStart()
FrameAt(150, 220, #True) : NeonF_TextField(401, 100, 200, 240, 40, @pwText, "", "", 0, 0, #True, #True) : FrameDone()
KeyFrame(0, 'z') : NeonF_TextField(401, 100, 200, 240, 40, @pwText, "", "", 0, 0, #True, #True) : FrameDone()
FindMapElement(nfEdits(), "401")
AssertTrue(Bool(Len(pwText\s) = 3 And ListSize(nfEdits()\Undo()) = 0), "A password field keeps no undo history")

; --- 8c. Search bar and combo box suggestions ---
Procedure.b ComboFrame(*Txt.String, Options.s)
  Protected r.b = NeonF_ComboBox(402, 100, 260, 220, 40, *Txt, Options)
  FrameDone()
  ProcedureReturn r
EndProcedure
Define cbText.String, cbHit.b, cbOpts.s = "Vulkan|OpenGL|Metal"
FreshStart()
FrameAt(150, 280, #True) : ComboFrame(@cbText, cbOpts)
KeyFrame(0, 'n') : ComboFrame(@cbText, cbOpts)
AssertTrue(Bool(nfCombo\Open And ListSize(nfCombo\Rows()) = 2), "Typing opens the combo list filtered (" + Str(ListSize(nfCombo\Rows())) + ")")
FrameAt(150, 355, #True) : ComboFrame(@cbText, cbOpts)
FrameAt(150, 355) : cbHit = ComboFrame(@cbText, cbOpts)
AssertTrue(Bool(cbHit And cbText\s = "OpenGL"), "A clicked option is reported by the combo box (" + cbText\s + ")")
KeyFrame(0) : cbHit = ComboFrame(@cbText, cbOpts)
AssertTrue(Bool(Not cbHit), "and reported once")
KeyFrame(#PB_Shortcut_Down) : ComboFrame(@cbText, cbOpts)
KeyFrame(#PB_Shortcut_Down) : ComboFrame(@cbText, cbOpts)
KeyFrame(#PB_Shortcut_Return) : cbHit = ComboFrame(@cbText, cbOpts)
AssertTrue(Bool(cbHit And cbText\s = "Vulkan"), "Down opens and marks, Return takes the marked option (" + cbText\s + ")")
KeyFrame(#PB_Shortcut_Down) : ComboFrame(@cbText, "1|2|3|4|5|6|7|8|9|10")
FrameAt(150, 330, #False, -2) : ComboFrame(@cbText, "1|2|3|4|5|6|7|8|9|10")
AssertTrue(Bool(nfCombo\Scroll = 2), "The combo list scrolls (" + Str(nfCombo\Scroll) + ")")
KeyFrame(#PB_Shortcut_Escape) : ComboFrame(@cbText, "1|2|3")
AssertTrue(Bool(Not nfCombo\Open And Neon_FocusID = 402), "Escape closes the list and keeps the keyboard")

Define sbText.String, sbHit.b
FreshStart()
FrameAt(180, 120, #True) : NeonF_SearchBar(403, 100, 100, 300, 40, @sbText, "", 0, "Alpha|Beta|Gamma") : FrameDone()
KeyFrame(#PB_Shortcut_Down) : NeonF_SearchBar(403, 100, 100, 300, 40, @sbText, "", 0, "Alpha|Beta|Gamma") : FrameDone()
KeyFrame(#PB_Shortcut_Return) : sbHit = NeonF_SearchBar(403, 100, 100, 300, 40, @sbText, "", 0, "Alpha|Beta|Gamma") : FrameDone()
AssertTrue(Bool(sbHit And sbText\s = "Alpha"), "Search bar: Down and Return take a suggestion (" + sbText\s + ")")
sbText\s = "a long query that does not fit in the bar at all, not even nearly"
FrameAt(180, 120, #True) : NeonF_SearchBar(403, 100, 100, 200, 40, @sbText) : FrameDone()
KeyFrame(#PB_Shortcut_End) : NeonF_SearchBar(403, 100, 100, 200, 40, @sbText) : FrameDone()
FindMapElement(nfEdits(), "403")
AssertTrue(Bool(nfEdits()\ScrollX > 100), "A long query scrolls to its caret")

; --- 8d. Text area: wrap, keys, free scrolling ---
Procedure.b AreaFrame(*Txt.String, Wrap.b = #True)
  Protected r.b = NeonF_TextArea(404, 100, 200, 200, 100, *Txt, "", "", 0, #True, Wrap)
  FrameDone()
  ProcedureReturn r
EndProcedure
Define arText.String, li5.i, joined.s, fits.b = #True
arText\s = "aaaa bbbb cccc dddd eeee ffff gggg" + #LF$ + LSet("", 60, "w") + #LF$ + "end"
FreshStart()
FrameAt(110, 215, #True) : AreaFrame(@arText) : KeyFrame(0) : AreaFrame(@arText)
Define *es.nfEditState = 0
If FindMapElement(nfEdits(), "404") : *es = @nfEdits() : EndIf
For li5 = 0 To *es\LineCount - 1
  If GetGLTextWidth(*Neon_FontUI, RTrim(nfAreaText(*es, li5))) > 170.5 : fits = #False : EndIf
  joined + nfAreaText(*es, li5) : If Not *es\LineSoft(li5) : joined + #LF$ : EndIf
Next
AssertTrue(Bool(fits And *es\LineCount > 5), "Text area lines fit the box (" + Str(*es\LineCount) + " lines)")
AssertTrue(Bool(joined = arText\s + #LF$), "Wrapped lines hold the whole text, each character once")
KeyFrame(#PB_Shortcut_Home, 0, #True) : AreaFrame(@arText)
KeyFrame(#PB_Shortcut_Down) : AreaFrame(@arText)
AssertTrue(Bool(*es\Caret = *es\LineStart(1)), "Down goes to the next visible line (" + Str(*es\Caret) + ")")
KeyFrame(#PB_Shortcut_End) : AreaFrame(@arText) : KeyFrame(#PB_Shortcut_Home) : AreaFrame(@arText)
AssertTrue(Bool(*es\Caret = *es\LineStart(1)), "End and Home stay in the visible line")
KeyFrame(#PB_Shortcut_Up, 0, #False, #True) : AreaFrame(@arText) : KeyFrame(0, '!') : AreaFrame(@arText)
AssertTrue(Bool(Left(arText\s, 1) = "!" And FindString(arText\s, "aaaa") = 0), "Shift+Up selects a line")
arText\s = "" : For li5 = 1 To 30 : arText\s + "line " + Str(li5) + #LF$ : Next
KeyFrame(0) : AreaFrame(@arText) : KeyFrame(#PB_Shortcut_End, 0, #True) : AreaFrame(@arText)
Define arTop.i = *es\Top
FrameAt(150, 250, #False, 3) : AreaFrame(@arText) : FrameAt(150, 250) : AreaFrame(@arText) : FrameAt(150, 250) : AreaFrame(@arText)
AssertTrue(Bool(arTop > 20 And *es\Top = arTop - 6 And Neon_FocusID = 404), "The wheel scrolls away from the caret while typing (" + Str(arTop) + " -> " + Str(*es\Top) + ")")
KeyFrame(0, 'x') : AreaFrame(@arText)
AssertTrue(Bool(*es\Top = arTop), "and the next key brings the caret back")
KeyFrame(#PB_Shortcut_PageUp) : AreaFrame(@arText)
AssertTrue(Bool(nfAreaLine(*es) = 30 - 4), "Page Up moves a page (" + Str(nfAreaLine(*es)) + ")")
arText\s = LSet("", 80, "m") : KeyFrame(0) : AreaFrame(@arText, #False) : KeyFrame(#PB_Shortcut_Left) : AreaFrame(@arText, #False)
AssertTrue(Bool(*es\LineCount = 1 And *es\ScrollX > 100), "Without wrap a long line scrolls sideways")

; --- 8e. A spin box takes a typed number ---
Procedure.b SpinFrame(*V.Float)
  Protected r.b = NeonF_SpinBox(405, 100, 300, 200, 40, *V, 0, 20, 5, 0)
  FrameDone()
  ProcedureReturn r
EndProcedure
Define spinV.f = 10.0, svHit.b
FreshStart()
FrameAt(200, 320, #True) : SpinFrame(@spinV) : FrameAt(200, 320) : SpinFrame(@spinV)
KeyFrame(0, '7') : SpinFrame(@spinV) : KeyFrame(#PB_Shortcut_Return) : svHit = SpinFrame(@spinV)
AssertTrue(Bool(svHit And Near(spinV, 7)), "A typed number is taken by Return (" + StrF(spinV, 1) + ")")
FrameAt(200, 320, #True) : SpinFrame(@spinV) : KeyFrame(0, '9') : SpinFrame(@spinV) : KeyFrame(0, 'k') : SpinFrame(@spinV)
KeyFrame(0, '9') : SpinFrame(@spinV) : FrameAt(600, 600, #True) : SpinFrame(@spinV)
AssertTrue(Near(spinV, 20), "Leaving the box takes the number inside its range (" + StrF(spinV, 1) + ")")
FrameAt(5, 700) : SpinFrame(@spinV)
FrameAt(200, 320, #True) : SpinFrame(@spinV) : KeyFrame(0, '3') : SpinFrame(@spinV) : KeyFrame(#PB_Shortcut_Escape) : SpinFrame(@spinV)
FrameAt(200, 320, #True) : SpinFrame(@spinV) : KeyFrame(0, '-') : SpinFrame(@spinV) : KeyFrame(#PB_Shortcut_Return) : SpinFrame(@spinV)
AssertTrue(Near(spinV, 20), "Escape, and text that is no number, keep the old one (" + StrF(spinV, 1) + ")")

; --- 8f. Table column widths ---
Define colSel.i = 0, colAsc.i = 1
FreshStart()
FrameAt(330, 118, #True) : NeonF_TableBegin(406, 100, 100, 314, 200, "Name|Size", @colSel, @colAsc, 0, 36, "3|1") : NeonF_TableEnd() : FrameDone()
AssertTrue(Bool(Near(nfTblColX(1), 325) And Near(nfTblColX(2), 400) And colSel = 1), "Table columns take relative widths, and their headers the clicks")

; --- 8g. The reorder list scrolls, by wheel and under a dragged row ---
Define reoF.i = -1, reoT.i = -1
Procedure.b ReoFrame(*F.Integer, *To.Integer)
  Protected i.i, r.b
  NeonF_ReorderBegin(407, 100, 100, 240, 160, 40, 10)
  For i = 0 To 9 : If NeonF_ReorderItem(i, "Row " + Str(i), "", *F, *To) : r = #True : EndIf : Next
  NeonF_ReorderEnd() : FrameDone()
  ProcedureReturn r
EndProcedure
FreshStart()
FrameAt(150, 125, #False, -1) : ReoFrame(@reoF, @reoT)
AssertTrue(Near(nfReoScroll("407"), 40), "The reorder list scrolls by the wheel (" + StrF(nfReoScroll("407"), 1) + ")")
FrameAt(150, 125, #True) : ReoFrame(@reoF, @reoT)
AssertTrue(Bool(nfReoDragIdx = 1), "and the row under the pointer is the scrolled one")
Define reoI.i, reoHit.b
For reoI = 1 To 120 : FrameAt(150, 255, #True) : ReoFrame(@reoF, @reoT) : Next
FrameAt(150, 255) : reoHit = ReoFrame(@reoF, @reoT)
AssertTrue(Bool(reoHit And reoF = 1 And reoT = 9), "A row held at the edge scrolls the list to its end (" + Str(reoF) + " -> " + Str(reoT) + ")")

; --- 8h. The keyboard's focus ---
Procedure.i ButtonsFrame(*Txt.String)
  Protected r.i = 0
  If NeonF_Button(100, 100, 140, 40, "First") : r = 1 : EndIf
  NeonF_TextField(408, 100, 160, 240, 40, *Txt)
  If NeonF_Button(100, 220, 140, 40, "Last") : r = 2 : EndIf
  FrameDone()
  ProcedureReturn r
EndProcedure
Define keyText.String, kHit.i
FreshStart()
KeyFrame(0) : NeonF_KeyboardNav(0.016) : ButtonsFrame(@keyText)
KeyFrame(#PB_Shortcut_Tab) : NeonF_KeyboardNav(0.016) : ButtonsFrame(@keyText)
KeyFrame(0) : NeonF_KeyboardNav(0.016)
AssertTrue(Bool(Neon_NavOn And Near(Neon_NavY, 100)), "The focus stays after the frame of the Tab key")
ButtonsFrame(@keyText)
KeyFrame(#PB_Shortcut_Return) : NeonF_KeyboardNav(0.016) : kHit = ButtonsFrame(@keyText)
AssertTrue(Bool(kHit = 1), "Return presses the focused button")
KeyFrame(#PB_Shortcut_Tab) : NeonF_KeyboardNav(0.016) : ButtonsFrame(@keyText)
KeyFrame(#PB_Shortcut_Space, ' ') : NeonF_KeyboardNav(0.016) : ButtonsFrame(@keyText)
AssertTrue(Bool(Neon_FocusID = 408 And keyText\s = " "), "Tab gives a text field the keyboard, and Space is typed there")
KeyFrame(#PB_Shortcut_Tab) : NeonF_KeyboardNav(0.016) : ButtonsFrame(@keyText)
KeyFrame(#PB_Shortcut_Space, ' ') : NeonF_KeyboardNav(0.016) : kHit = ButtonsFrame(@keyText)
AssertTrue(Bool(kHit = 2 And Neon_FocusID = 0), "Tab leaves the field and Space presses the next button")
KeyFrame(#PB_Shortcut_Tab, 0, #False, #True) : NeonF_KeyboardNav(0.016) : ButtonsFrame(@keyText)
AssertTrue(Bool(Neon_FocusID = 408), "Shift+Tab goes back")
FrameAt(300, 600) : NeonF_KeyboardNav(0.016)
AssertTrue(Bool(Not Neon_NavOn), "Moving the mouse ends the keyboard's focus")
ButtonsFrame(@keyText)

Define dropV.i = 0, dkHit.b
FreshStart()
FrameAt(600, 120, #True) : NeonF_Dropdown(409, 500, 100, 200, 40, "Red|Green|Blue", @dropV) : FrameDone()
KeyFrame(#PB_Shortcut_Down) : NeonF_Dropdown(409, 500, 100, 200, 40, "Red|Green|Blue", @dropV) : FrameDone()
KeyFrame(#PB_Shortcut_Down) : NeonF_Dropdown(409, 500, 100, 200, 40, "Red|Green|Blue", @dropV) : FrameDone()
KeyFrame(#PB_Shortcut_Return) : NeonF_Dropdown(409, 500, 100, 200, 40, "Red|Green|Blue", @dropV) : FrameDone()
KeyFrame(0) : dkHit = NeonF_Dropdown(409, 500, 100, 200, 40, "Red|Green|Blue", @dropV) : FrameDone()
AssertTrue(Bool(dkHit And dropV = 1), "Dropdown: the arrows mark, Return takes (" + Str(dropV) + ")")

; --- 8i. What only the mouse reached, by a pad ---
Procedure PadFrame(Action.i)
  Neon_ChromeBeginNav(Action, 0.016)
EndProcedure
FreshStart()
KeyFrame(0) : ReoFrame(@reoF, @reoT)
PadFrame(#NEON_NAV_NEXT) : ReoFrame(@reoF, @reoT)
PadFrame(#NEON_NAV_ACTIVATE) : ReoFrame(@reoF, @reoT) : PadFrame(#NEON_NAV_NONE) : ReoFrame(@reoF, @reoT)
PadFrame(#NEON_NAV_DOWN) : reoHit = ReoFrame(@reoF, @reoT)
AssertTrue(Bool(reoHit And reoF = 0 And reoT = 1), "Pad: a picked-up row moves down")
PadFrame(#NEON_NAV_DOWN) : reoHit = ReoFrame(@reoF, @reoT)
AssertTrue(Bool(reoHit And reoF = 1 And reoT = 2), "and goes on moving (" + Str(reoF) + " -> " + Str(reoT) + ")")
PadFrame(#NEON_NAV_ACTIVATE) : ReoFrame(@reoF, @reoT) : PadFrame(#NEON_NAV_DOWN) : reoHit = ReoFrame(@reoF, @reoT)
AssertTrue(Bool(Not reoHit), "until it is put down")

Define disHit.b
FreshStart()
KeyFrame(0) : NeonF_DismissibleRow(410, 100, 100, 300, 44, "Mail") : FrameDone()
PadFrame(#NEON_NAV_ACTIVATE) : disHit = NeonF_DismissibleRow(410, 100, 100, 300, 44, "Mail") : FrameDone()
AssertTrue(Bool(Not disHit And nfDisShown), "Pad: the first press shows a row's action")
PadFrame(#NEON_NAV_NONE) : NeonF_DismissibleRow(410, 100, 100, 300, 44, "Mail") : FrameDone()
PadFrame(#NEON_NAV_ACTIVATE) : disHit = NeonF_DismissibleRow(410, 100, 100, 300, 44, "Mail") : FrameDone()
AssertTrue(disHit, "and the second does it")

FreshStart()
NeonF_SnackBarShow("Saved", "UNDO", 3.0)
KeyFrame(0) : FrameDone()
PadFrame(#NEON_NAV_ACTIVATE) : FrameDone()
AssertTrue(NeonF_SnackBarAction(), "Pad: the snackbar's action")
AssertTrue(Bool(Not NeonF_SnackBarAction()), "NeonF_SnackBarAction reports it once")

Define pkH.i = 9, pkM.i = 0, pkI.i
FreshStart()
KeyFrame(0) : NeonF_TimePicker(411, 100, 100, 300, 320, @pkH, @pkM) : FrameDone()
For pkI = 1 To 4 : PadFrame(#NEON_NAV_NEXT) : NeonF_TimePicker(411, 100, 100, 300, 320, @pkH, @pkM) : FrameDone() : Next
PadFrame(#NEON_NAV_ACTIVATE) : NeonF_TimePicker(411, 100, 100, 300, 320, @pkH, @pkM) : FrameDone()
AssertTrue(Bool(pkH = 21), "Pad: AM / PM of the time picker (" + Str(pkH) + ")")
PadFrame(#NEON_NAV_NEXT) : NeonF_TimePicker(411, 100, 100, 300, 320, @pkH, @pkM) : FrameDone()
PadFrame(#NEON_NAV_RIGHT) : NeonF_TimePicker(411, 100, 100, 300, 320, @pkH, @pkM) : FrameDone()
AssertTrue(Bool(pkH = 22), "Pad: Right turns the dial an hour (" + Str(pkH) + ")")

; --- 8j. Widgets that take the pointer, not checked by name before ---
FreshStart()
FrameAt(130, 130, #True) : AssertTrue(NeonF_FAB(100, 100, 56, #NEONF_ICON_PLUS), "NeonF_FAB clicks") : FrameDone()
FrameAt(5, 700) : FrameDone()
FrameAt(120, 120, #True) : AssertTrue(NeonF_IconButton(100, 100, 40, #NEONF_ICON_EDIT), "NeonF_IconButton clicks") : FrameDone()
Define sbTop.i = 0
FreshStart()
FrameAt(105, 110, #True) : NeonF_ScrollBarV(412, 100, 100, 10, 200, 100, 10, @sbTop) : FrameDone()
FrameAt(105, 199, #True) : NeonF_ScrollBarV(412, 100, 100, 10, 200, 100, 10, @sbTop) : FrameDone()
AssertTrue(Bool(sbTop > 40 And sbTop < 50), "NeonF_ScrollBarV drags its thumb (" + Str(sbTop) + ")")
sbTop = 0 : FreshStart()
FrameAt(290, 105, #True) : NeonF_ScrollBarH(413, 100, 100, 200, 10, 100, 10, @sbTop) : FrameDone()
AssertTrue(Bool(sbTop = 10), "NeonF_ScrollBarH pages from its track (" + Str(sbTop) + ")")
NeonF_LayoutColumn(10, 20, 100, 200, 6, 4)
NeonF_LayoutNext(50, 30, @ax, @ay) : NeonF_LayoutNext(50, 30, @bx, @by) : NeonF_LayoutEnd()
AssertTrue(Bool(Near(ax, 14) And Near(ay, 24) And Near(by, 60)), "NeonF_LayoutColumn stacks its items")

; --- 8k. Pixels: nested clips and the shapes not checked by name before ---
Procedure WipeTarget()
  glDisable_(#GL_SCISSOR_TEST)
  glClearColor_(0.0, 0.0, 0.0, 1.0)
  glClear_(#GL_COLOR_BUFFER_BIT)
EndProcedure
Macro Shot() : glReadPixels_(0, 0, 256, 256, #GL_RGBA, #GL_UNSIGNED_BYTE, *px5) : EndMacro
Procedure.i Lum(*Buf, X.i, Y.i)
  ProcedureReturn ReadPx(*Buf, 256, 256, X, Y, 0) + ReadPx(*Buf, 256, 256, X, Y, 1) + ReadPx(*Buf, 256, 256, X, Y, 2)
EndProcedure
Define *rt5 = GL_CreateRenderTarget(256, 256, #False), *px5 = AllocateMemory(256 * 256 * 4)
AssertTrue(Bool(*rt5 <> 0 And *px5 <> 0), "Create FBO for Wave 5 pixel proofs")
If *rt5 And *px5
  GL_BeginRenderTarget(*rt5)
  Util_BaseWidth = 256 : Util_BaseHeight = 256
  GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 256 : GL_ViewportH = 256
  FreshStart()
  NeonF_ThemeDark()
  Define *th.NeonFTheme = @NeonF_Theme

  WipeTarget() : FrameAt(0, 0)
  Define nestY.f = 0.0, nestT.String : nestT\s = "x"
  NeonF_ScrollViewBegin(414, 20, 20, 200, 100, 400, @nestY, 0, #False, #False)
  NeonF_TextField(415, 30, 30, 120, 30, @nestT)
  NeonF_RoundRect(40, 90, 40, 100, 0, 1.0, 1.0, 1.0)         ; begins inside the view, ends far below it
  NeonF_ScrollViewEnd()
  NeonF_RoundRect(200, 200, 20, 20, 0, 1.0, 1.0, 1.0)
  FrameDone() : Shot()
  AssertTrue(Bool(Lum(*px5, 60, 105) > 700 And Lum(*px5, 60, 150) = 0), "A text field in a scroll view leaves the view's clip in force")
  AssertTrue(Bool(Lum(*px5, 210, 210) > 700), "and the end of the view ends it")

  WipeTarget() : FrameAt(0, 0)
  NeonF_RoundRectGrad(20, 20, 200, 60, 0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0, #True)
  NeonF_RoundBorder(20, 100, 60, 60, 8, 3, 1.0, 1.0, 1.0)
  NeonF_RoundBorder4(100, 100, 60, 60, 8, 8, 0, 0, 3, 1.0, 1.0, 1.0)
  NeonF_Segment(180, 130, 230, 130, 6, 1.0, 1.0, 1.0)
  NeonF_Divider(20, 200, 200)
  FrameDone() : Shot()
  AssertTrue(Bool(ReadPx(*px5, 256, 256, 26, 50, 0) > 220 And ReadPx(*px5, 256, 256, 214, 50, 2) > 220), "NeonF_RoundRectGrad runs from the first colour to the second")
  AssertTrue(Bool(Lum(*px5, 21, 130) > 600 And Lum(*px5, 50, 130) = 0), "NeonF_RoundBorder is a line round an empty middle")
  AssertTrue(Bool(Lum(*px5, 101, 158) > 600 And Lum(*px5, 101, 101) < 300), "NeonF_RoundBorder4 rounds the corners it is told to")
  AssertTrue(Bool(Lum(*px5, 205, 130) > 700 And Lum(*px5, 205, 140) = 0), "NeonF_Segment draws its line")
  AssertTrue(Bool(Lum(*px5, 120, 200) > 20), "NeonF_Divider draws")

  WipeTarget() : FrameAt(0, 0)
  NeonF_Card(20, 20, 100, 60, "", #NEONF_CARD_FILLED, 0.0, 10)
  NeonF_Badge(140, 30, "9", #NEONF_BADGE_ERROR)
  NeonF_LinearProgress(20, 120, 200, 10, 0.5)
  NeonF_CircularProgress(60, 200, 30, 0.25, 8)
  NeonF_FieldDecorate(130, 170, 100, 40, "", "Wrong")
  FrameDone() : Shot()
  AssertTrue(Bool(Lum(*px5, 70, 50) > 40 And Lum(*px5, 20, 20) < 20), "NeonF_Card fills a rounded surface")
  Define bdg.i, bdX.i, bdY.i
  For bdY = 25 To 60 : For bdX = 136 To 180 : If ReadPx(*px5, 256, 256, bdX, bdY, 0) > 150 : bdg + 1 : EndIf : Next : Next
  AssertTrue(Bool(bdg > 40), "NeonF_Badge draws (" + Str(bdg) + ")")
  AssertTrue(Bool(Lum(*px5, 70, 125) > Lum(*px5, 190, 125) + 80), "NeonF_LinearProgress fills to its value")
  AssertTrue(Bool(Lum(*px5, 79, 181) > Lum(*px5, 41, 219) + 80), "NeonF_CircularProgress sweeps its first quarter")
  AssertTrue(Bool(ReadPx(*px5, 256, 256, 180, 171, 0) > 120 And Lum(*px5, 180, 190) = 0), "NeonF_FieldDecorate borders a field in error")

  WipeTarget() : FrameAt(0, 0)
  Define vfT.String : vfT\s = "ab"
  NeonF_ValidatedField(416, 20, 60, 200, 40, @vfT, "    ", "", "Too short")      ; a label of spaces leaves its gap to see
  FrameDone() : Shot()
  AssertTrue(Bool(ReadPx(*px5, 256, 256, 44, 60, 0) < 90 And ReadPx(*px5, 256, 256, 150, 60, 0) > 120), "NeonF_ValidatedField keeps its error border off the label")

  WipeTarget()
  FrameAt(0, 0) : NeonF_Button(60, 60, 100, 40, "B") : FrameDone()
  WipeTarget()
  Neon_ChromeBeginNav(#NEON_NAV_NEXT, 0.016) : NeonF_Button(60, 60, 100, 40, "B") : FrameDone() : Shot()
  AssertTrue(Bool(Lum(*px5, 110, 58) > 200), "NeonF_FocusHalo rings the focused control (" + Str(Lum(*px5, 110, 58)) + ")")

  WipeTarget() : FrameAt(0, 0) : NeonF_FontsInit(1.0)
  NeonF_Text(#NEONF_TYPE_DISPLAY, 20, 20, "MMM", 1.0, 1.0, 1.0) : FrameDone() : Shot()
  Define ink5.i
  For bdY = 20 To 60 : For bdX = 20 To 100 : If Lum(*px5, bdX, bdY) > 500 : ink5 + 1 : EndIf : Next : Next
  AssertTrue(Bool(ink5 > 100), "NeonF_Text draws in its role's font (" + Str(ink5) + ")")
  GL_EndRenderTarget(*rt5)
EndIf
If *rt5 : GL_FreeRenderTarget(*rt5) : EndIf
If *px5 : FreeMemory(*px5) : EndIf
nbClipPut(ClipWas)
Util_BaseWidth = 1280 : Util_BaseHeight = 720
GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 1280 : GL_ViewportH = 720

; ============================================================================
; 9. WAVE 6: SHARP, READABLE TEXT - ONE CANVAS UNIT IS ONE PIXEL (NeonF_HostFit)
; ============================================================================
FreshStart()
NeonF_ThemeDark()
Define hw.i, hh.i, lw6.i = WindowWidth(Util_MainWindowID, #PB_Window_InnerCoordinate)
GL_ClientPixels(Util_MainWindowID, @hw, @hh)
Define dsp.f = hw / lw6
AssertTrue(NeonF_HostFit(Gadget), "NeonF_HostFit makes the fonts the first time")
AssertTrue(Bool(Util_BaseWidth = hw And Util_BaseHeight = hh And GL_ViewportW = hw And GL_ViewportH = hh), "The canvas is the window's real pixels (" + Str(hw) + " x " + Str(hh) + ")")
AssertTrue(Bool(Near(Neon_UIScale, dsp, 0.001) And Util_WinWidth = lw6), "The scale is the display's, the window stays in its own units (" + StrF(dsp, 2) + ")")
AssertTrue(Bool(Near(*Neon_FontUI\LineHeight, 19.0 * dsp, 1.6) And Near(*Neon_FontSmall\LineHeight, 17.0 * dsp, 1.6)), "Lines of 19 and 17 at that scale (" + StrF(*Neon_FontUI\LineHeight, 0) + ", " + StrF(*Neon_FontSmall\LineHeight, 0) + ")")
Define fontRole.i, evenOk.b = #True, evenC.i, evenW.f
For fontRole = 0 To 4
  For evenC = 33 To 126
    evenW = GetGLTextWidth(NeonF_FontOf(fontRole), Chr(evenC))
    If evenW < 1.0 Or Abs(evenW - Round(evenW, #PB_Round_Nearest)) > 0.001 : evenOk = #False : EndIf
  Next
Next
evenW = GetGLTextWidth(*Neon_FontSmall, Chr($E9))         ; a letter made after the font was
If evenW < 1.0 Or Abs(evenW - Round(evenW, #PB_Round_Nearest)) > 0.001 : evenOk = #False : EndIf
AssertTrue(evenOk, "Every letter advances by whole pixels")
Define hostX.i = Neon_S(180), hostY.i = Neon_S(120)
CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  hostX / Linux_DPIScale : hostY / Linux_DPIScale          ; there the pointer comes in the toolkit's units
CompilerEndIf
FrameAt(hostX, hostY, #True)
AssertTrue(NeonF_Button(Neon_S(100), Neon_S(100), Neon_S(160), Neon_S(40), "Hit"), "The pointer meets what is drawn there")
FrameDone()
AssertTrue(Bool(Not NeonF_HostFit(Gadget, 640, 720)), "A later call leaves the fonts to the end of a frame")
AssertTrue(Bool(Near(Neon_UIScale, hh / 720.0, 0.001) And GL_ViewportX > 0 And Near(GL_ViewportX * 2 + GL_ViewportW, hw, 1.1)), "A design size fills the window's height, centred (" + StrF(Neon_UIScale, 3) + ")")
NeonF_HostFit(Gadget, 320, 180)
Define line6.f = *Neon_FontUI\LineHeight
FrameAt(5, 5) : FrameDone()
AssertTrue(Bool(*Neon_FontUI\LineHeight = line6 And Neon_AnimationActive), "While the size changes the fonts wait, and frames are asked for")
Delay(140) : FrameAt(5, 5) : FrameDone()
AssertTrue(Bool(*Neon_FontUI\LineHeight > line6 * 1.5), "At rest they are made for the new size (" + StrF(line6, 0) + " -> " + StrF(*Neon_FontUI\LineHeight, 0) + ")")

; ============================================================================
; 10. WAVE 7: THE BUGS OF THE LAST REVIEW, AND THE FEATURES IT FOUND MISSING
; ============================================================================
Neon_ChromeFonts(1.0) : NeonF_FontsInit(1.0)
Neon_UIScale = 1.0
Util_WinWidth = lw6 : Util_WinHeight = WindowHeight(Util_MainWindowID, #PB_Window_InnerCoordinate)
Util_BaseWidth = 1280 : Util_BaseHeight = 720
GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 1280 : GL_ViewportH = 720
nfHostWant = nfHostScale                                     ; the fonts above stay
NeonF_ThemeDark()

; --- 10a. What is scrolled out of sight, and lists whose widget is gone ---
Define hy.f = 0.0, w7Hit.b, w7Sel.i = 0, w7T.String
FreshStart()
FrameAt(150, 260, #True)
NeonF_ScrollViewBegin(700, 100, 100, 200, 100, 400, @hy) : w7Hit = NeonF_Button(110, 240, 100, 40, "hidden") : NeonF_ScrollViewEnd() : FrameDone()
AssertTrue(Bool(Not w7Hit), "A button scrolled out of its view is not pressed")
FreshStart()
FrameAt(150, 120, #True) : NeonF_Dropdown(701, 100, 100, 200, 40, "a|b|c", @w7Sel) : FrameDone()
AssertTrue(nfDrop\Open, "A dropdown opens")
FrameAt(5, 700) : FrameDone()
AssertTrue(Bool(Not nfDrop\Open And nfDrop\Selected = 0 And Not NeonF_OverlayBlocksMouse()), "and closes when it is no longer drawn")
FrameAt(285, 120, #True) : NeonF_ComboBox(702, 100, 100, 200, 40, @w7T, "a|b|c") : FrameDone()
FrameAt(5, 700) : FrameDone()
AssertTrue(Bool(Not nfCombo\Open And Not NeonF_OverlayBlocksMouse()), "A combo box's list does too")
NeonF_PopupOpen(703, 100, 100)
FrameAt(5, 700) : FrameDone() : FrameAt(5, 700) : FrameDone() : FrameAt(5, 700) : FrameDone()
AssertTrue(Bool(Not NeonF_PopupIsOpen(703) And Not NeonF_OverlayBlocksMouse()), "A menu nobody draws lets the pointer go")

; --- 10b. AltGr types, Ctrl commands ---
FreshStart()
w7T\s = "" : FrameAt(150, 120, #True) : FieldFrame(@w7T)
KeyFrame('Q', '@', #True) : FieldFrame(@w7T)
KeyFrame('A', $105, #True) : FieldFrame(@w7T)
AssertTrue(Bool(w7T\s = "@" + Chr($105)), "AltGr types its characters (" + w7T\s + ")")
KeyFrame('A', 1, #True) : FieldFrame(@w7T) : KeyFrame(0, 'x') : FieldFrame(@w7T)
AssertTrue(Bool(w7T\s = "x"), "and Ctrl+A is still select all")

; --- 10c. Sizes a widget chooses itself follow the scale ---
Neon_UIScale = 2.0 : FreshStart()
Define w7I.i, w7Open.i = 1
For w7I = 1 To 90
  FrameAt(5, 700) : NeonF_DialogBegin(704, "T") : NeonF_DialogEnd()
  If NeonF_BottomSheetBegin(705, @w7Open, -1.0, "S") : NeonF_BottomSheetEnd() : EndIf : FrameDone()
Next
AssertTrue(Bool(Near(NeonF_DialogW, 840, 2) And Near(NeonF_DialogH, 480, 2) And Near(NeonF_SheetH, 520, 1)), "Default sizes at scale 2 (" + StrF(NeonF_DialogW, 0) + ", " + StrF(NeonF_SheetH, 0) + ")")
Neon_UIScale = 1.0

; --- 10d. Round clips cut everything, and end cleanly (on the window: it has a stencil now) ---
Define stBits7.l, *px7 = AllocateMemory(1280 * 720 * 4), lost7.i, x7.i, y7.i
glBindFramebuffer(#GL_FRAMEBUFFER, 0) : glGetIntegerv_(#GL_STENCIL_BITS, @stBits7)
AssertTrue(Bool(stBits7 >= 8), "The window has a stencil (" + Str(stBits7) + " bits)")
; What is drawn in a window that is not shown is there to be read on Windows. X11 does not promise it, so there a target
; of the same kind takes the window's place: colour, depth and a stencil.
Global CheckTarget.l = 0
CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  PrototypeC GenOne_Type(n.l, *id) : PrototypeC BindOne_Type(what.l, id.l) : PrototypeC Storage_Type(what.l, format.l, w.l, h.l) : PrototypeC Attach_Type(what.l, at.l, kind.l, id.l)
  Define genFb7.GenOne_Type = GetGLProc("glGenFramebuffers"), genRb7.GenOne_Type = GetGLProc("glGenRenderbuffers"), bindRb7.BindOne_Type = GetGLProc("glBindRenderbuffer")
  Define store7.Storage_Type = GetGLProc("glRenderbufferStorage"), attach7.Attach_Type = GetGLProc("glFramebufferRenderbuffer"), rb7.l
  genFb7(1, @CheckTarget) : glBindFramebuffer(#GL_FRAMEBUFFER, CheckTarget)
  genRb7(1, @rb7) : bindRb7($8D41, rb7) : store7($8D41, $8058, 1280, 720) : attach7(#GL_FRAMEBUFFER, $8CE0, $8D41, rb7)       ; RGBA8
  genRb7(1, @rb7) : bindRb7($8D41, rb7) : store7($8D41, $88F0, 1280, 720) : attach7(#GL_FRAMEBUFFER, $821A, $8D41, rb7)       ; DEPTH24_STENCIL8
CompilerEndIf
glBindFramebuffer(#GL_FRAMEBUFFER, CheckTarget)
glDisable_(#GL_SCISSOR_TEST) : glViewport_(0, 0, 1280, 720) : glClearColor_(0, 0, 0, 1) : glClear_(#GL_COLOR_BUFFER_BIT)
FreshStart() : FrameAt(5, 700)
NeonF_ClipRoundBegin(100, 100, 200, 200, 60) : Neon_Box(100, 100, 200, 200, 1, 1, 1) : NeonF_ClipRoundEnd()
NeonF_ClipRoundBegin(400, 100, 200, 200, 0)
NeonF_ClipRoundBegin(500, 200, 200, 200, 40) : NeonF_ClipRoundEnd()
Neon_Box(400, 100, 200, 200, 1, 1, 1) : NeonF_ClipRoundEnd() : FrameDone()
glReadPixels_(0, 0, 1280, 720, #GL_RGBA, #GL_UNSIGNED_BYTE, *px7)
AssertTrue(Bool(ReadPx(*px7, 1280, 720, 104, 104, 0) < 20 And ReadPx(*px7, 1280, 720, 200, 200, 0) > 240), "A plain box is cut to the round corner")
For y7 = 102 To 297 : For x7 = 402 To 597 : If ReadPx(*px7, 1280, 720, x7, y7, 0) < 128 : lost7 + 1 : EndIf : Next : Next
AssertTrue(Bool(lost7 = 0), "A clip inside another leaves nothing behind (" + Str(lost7) + " pixels)")

; --- 10e. The standard kit's panel follows the scale ---
glClear_(#GL_COLOR_BUFFER_BIT) : Neon_UIScale = 2.0
FrameAt(5, 700) : Neon_Panel(100, 100, 400, 300, "TITLE", 1, 0, 0) : FrameDone() : Neon_UIScale = 1.0
glReadPixels_(0, 0, 1280, 720, #GL_RGBA, #GL_UNSIGNED_BYTE, *px7)
AssertTrue(Bool(ReadPx(*px7, 1280, 720, 104, 148, 0) > 200 And ReadPx(*px7, 1280, 720, 104, 160, 0) < 128), "Neon_Panel's title bar is 52 high at scale 2, its mark 6 wide")

; --- 10f. The pointer's shape ---
Procedure.i ShapeAt(MX.i, MY.i, *R.Float, *Txt.String)
  FrameAt(MX, MY) : NeonF_Button(100, 100, 100, 40, "B") : NeonF_TextField(706, 100, 160, 200, 40, *Txt)
  NeonF_SplitView(707, 400, 100, 400, 200, *R) : FrameDone()
  ProcedureReturn NeonF_CursorShape
EndProcedure
Define ratio7.f = 0.5
FreshStart()
AssertTrue(Bool(ShapeAt(120, 120, @ratio7, @w7T) = #PB_Cursor_Hand And ShapeAt(150, 180, @ratio7, @w7T) = #PB_Cursor_IBeam), "The pointer is a hand on a button and a bar in a text")
AssertTrue(Bool(ShapeAt(600, 180, @ratio7, @w7T) = #PB_Cursor_LeftRight And ShapeAt(5, 700, @ratio7, @w7T) = #PB_Cursor_Default), "arrows on a divider, itself elsewhere")

; --- 10g. Right click ---
FreshStart()
FrameAt(150, 120) : NeonF_RightClicked = #True : w7Hit = NeonF_RightClick(100, 100, 200, 100) : AssertTrue(Bool(w7Hit And Not NeonF_RightClick(100, 100, 200, 100)), "NeonF_RightClick reports it once") : FrameDone()
w7T\s = "one two" : FreshStart()
FrameAt(150, 120) : NeonF_RightClicked = #True : FieldFrame(@w7T)
AssertTrue(NeonF_PopupIsOpen(), "A right click in a text field opens its menu")
FrameAt(150, 120) : FieldFrame(@w7T)
; Cut, Copy, Paste (34 each), a line (9), Select all: below the pointer, 6 in
FrameAt(180, 120 + 6 + 34 * 3 + 9 + 17, #True) : FieldFrame(@w7T) : KeyFrame(0) : FieldFrame(@w7T)
FindMapElement(nfEdits(), "400")
AssertTrue(Bool(nfEdits()\Anchor = 0 And nfEdits()\Caret = 7 And Not NeonF_PopupIsOpen()), "and its last line selects everything")

; --- 10h. Words ---
FreshStart() : w7T\s = "alpha beta-gamma delta"
Define wordX.i = 114 + GetGLTextWidth(*Neon_FontUI, "alpha be")
FrameAt(wordX, 120, #True) : FieldFrame(@w7T) : FrameAt(wordX, 120) : FieldFrame(@w7T)
FrameAt(wordX, 120, #True) : FieldFrame(@w7T) : FrameAt(wordX, 120) : FieldFrame(@w7T)
KeyFrame(0, 'B') : FieldFrame(@w7T)
AssertTrue(Bool(w7T\s = "alpha B-gamma delta"), "A double click selects the word (" + w7T\s + ")")
KeyFrame(#PB_Shortcut_End) : FieldFrame(@w7T) : KeyFrame(#PB_Shortcut_Back, 0, #True) : FieldFrame(@w7T)
AssertTrue(Bool(w7T\s = "alpha B-gamma "), "Ctrl+Backspace takes a word (" + w7T\s + ")")
KeyFrame(#PB_Shortcut_Left, 0, #True) : FieldFrame(@w7T) : KeyFrame(0, '!') : FieldFrame(@w7T)
AssertTrue(Bool(w7T\s = "alpha B-!gamma "), "Ctrl+Left goes back by one (" + w7T\s + ")")
KeyFrame(#PB_Shortcut_Home) : FieldFrame(@w7T) : KeyFrame(#PB_Shortcut_Right, 0, #True, #True) : FieldFrame(@w7T) : KeyFrame(#PB_Shortcut_Delete) : FieldFrame(@w7T)
AssertTrue(Bool(w7T\s = "B-!gamma "), "Ctrl+Shift+Right selects one (" + w7T\s + ")")

; --- 10i. Tab goes to what is hidden ---
Procedure.i ViewFrame(*Y.Float)
  Protected i.i, r.i = -1
  NeonF_ScrollViewBegin(708, 100, 100, 300, 200, 600, *Y)
  For i = 0 To 9 : If NeonF_Button(110, 110 + i * 58 - NeonF_ScrollOffsetY(), 200, 40, "No " + Str(i)) : r = i : EndIf : Next
  NeonF_ScrollViewEnd() : FrameDone()
  ProcedureReturn r
EndProcedure
Define vy7.f = 0.0, vr7.i
FreshStart() : KeyFrame(0) : NeonF_KeyboardNav(0.016) : ViewFrame(@vy7)
For w7I = 1 To 8 : KeyFrame(#PB_Shortcut_Tab) : NeonF_KeyboardNav(0.016) : ViewFrame(@vy7) : Next
KeyFrame(#PB_Shortcut_Return) : NeonF_KeyboardNav(0.016) : vr7 = ViewFrame(@vy7)
AssertTrue(Bool(vr7 = 7 And vy7 > 200), "Tab scrolls a view to the eighth button and Return presses it (" + Str(vr7) + ", " + StrF(vy7, 0) + ")")
For w7I = 1 To 7 : KeyFrame(#PB_Shortcut_Tab, 0, #False, #True) : NeonF_KeyboardNav(0.016) : ViewFrame(@vy7) : Next
KeyFrame(#PB_Shortcut_Return) : NeonF_KeyboardNav(0.016) : vr7 = ViewFrame(@vy7)
AssertTrue(Bool(vr7 = 0 And vy7 < 12), "and Shift+Tab back to the first (" + Str(vr7) + ", " + StrF(vy7, 0) + ")")

; --- 10j. A list of a million rows ---
Global askedRows.i
Procedure.i LongFrame(*Top.Integer)
  Protected row.i, r.i = -1
  askedRows = 0
  NeonF_ListBegin(709, 500, 100, 300, 200, 32, *Top) : NeonF_ListRows(1000000)
  While NeonF_ListNext(@row) : askedRows + 1 : If NeonF_ListItem("Row " + Str(row)) : r = row : EndIf : Wend
  NeonF_ListEnd() : FrameDone()
  ProcedureReturn r
EndProcedure
Define lt7.i = 500000, lr7.i
FreshStart() : FrameAt(520, 122, #True) : lr7 = LongFrame(@lt7)
AssertTrue(Bool(lr7 = 500000 And askedRows <= 7 And lt7 = 500000), "A million rows: " + Str(askedRows) + " asked for, the right one clicked (" + Str(lr7) + ")")
FreshStart() : lt7 = 0 : KeyFrame(0) : NeonF_KeyboardNav(0.016) : LongFrame(@lt7)
For w7I = 1 To 20 : KeyFrame(#PB_Shortcut_Tab) : NeonF_KeyboardNav(0.016) : LongFrame(@lt7) : Next
KeyFrame(#PB_Shortcut_Return) : NeonF_KeyboardNav(0.016) : lr7 = LongFrame(@lt7)
AssertTrue(Bool(lr7 = 19 And lt7 > 10), "Tab walks down the list (" + Str(lr7) + ", first " + Str(lt7) + ")")
Define tt7.i = 0, tr7.i, tn7.i
FreshStart() : FrameAt(5, 700)
NeonF_TableBegin(710, 100, 100, 300, 240, "A|B", 0, 0, @tt7) : NeonF_TableRows(5000)
While NeonF_TableNext(@tr7) : NeonF_TableRow(Str(tr7) + "|x") : tn7 + 1 : Wend
NeonF_TableEnd() : FrameDone()
AssertTrue(Bool(tn7 > 3 And tn7 < 8 And nfTableCount("710") = 5000), "A long table asks for its visible rows (" + Str(tn7) + ")")

; --- 10k. The wheel goes to the innermost view ---
Procedure NestFrame(*Y.Float, *Top.Integer)
  Protected i.i
  NeonF_ScrollViewBegin(711, 100, 100, 400, 300, 900, *Y)
  NeonF_ListBegin(712, 120, 120 - NeonF_ScrollOffsetY(), 200, 160, 32, *Top)
  For i = 0 To 29 : NeonF_ListItem("Row " + Str(i)) : Next
  NeonF_ListEnd() : NeonF_ScrollViewEnd() : FrameDone()
EndProcedure
Define ny7.f = 0.0, nt7.i = 0
FreshStart() : FrameAt(200, 200) : NestFrame(@ny7, @nt7) : FrameAt(200, 200, #False, -1) : NestFrame(@ny7, @nt7)
AssertTrue(Bool(nt7 = 3 And ny7 < 0.5), "Over a list in a scroll view the wheel turns the list")
FrameAt(450, 200) : NestFrame(@ny7, @nt7) : FrameAt(450, 200, #False, -1) : NestFrame(@ny7, @nt7)
AssertTrue(Bool(nt7 = 3 And ny7 > 0.5), "and beside it the view")

; --- 10l. A finger: tap, swipe and glide, long press ---
Procedure TouchFrame(MX.i, MY.i, IsDown.b)
  Protected d.i = IsDown, r.i = 0, s.i = 0
  nfTouchStep(MX, MY, @d, @r, @s, 0.016)
  FrameAt(MX, MY, d) : If s : Neon_MX = nfTouchX : Neon_MY = nfTouchY : EndIf
  NeonF_RightClicked = r
EndProcedure
vy7 = 0.0 : FreshStart() : TouchFrame(150, 130, #False) : ViewFrame(@vy7)
TouchFrame(150, 130, #True) : vr7 = ViewFrame(@vy7)
AssertTrue(Bool(vr7 = -1), "A finger that comes down presses nothing yet")
TouchFrame(150, 130, #False) : vr7 = ViewFrame(@vy7)
AssertTrue(Bool(vr7 = 0), "lifted in place it presses the button")
TouchFrame(150, 130, #False) : ViewFrame(@vy7) : TouchFrame(150, 250, #True) : ViewFrame(@vy7)
Define pressed7.b = #False
For w7I = 1 To 8 : TouchFrame(150, 250 - w7I * 12, #True) : If ViewFrame(@vy7) >= 0 : pressed7 = #True : EndIf : Next
Define swiped7.f = vy7
AssertTrue(Bool(swiped7 > 80 And swiped7 < 100 And Not pressed7), "A finger that moves takes the view along (" + StrF(swiped7, 1) + ")")
For w7I = 1 To 20 : TouchFrame(150, 154, #False) : If ViewFrame(@vy7) >= 0 : pressed7 = #True : EndIf : Next
AssertTrue(Bool(vy7 > swiped7 + 60 And Not pressed7), "and it glides on (" + StrF(vy7, 1) + ")")
For w7I = 1 To 200 : TouchFrame(150, 154, #False) : ViewFrame(@vy7) : Next
swiped7 = vy7 : TouchFrame(150, 154, #False) : ViewFrame(@vy7)
AssertTrue(Bool(Near(swiped7, vy7, 0.01) And Not nfGlideOn), "until it comes to rest")
Define held7.b = #False
For w7I = 1 To 40 : TouchFrame(800, 600, #True) : If NeonF_RightClick(700, 500, 200, 200) : held7 = #True : EndIf : ViewFrame(@vy7) : Next
AssertTrue(held7, "A finger that rests is a right click")

; --- 10m. Sizes from content ---
Define mw7.f, mh7.f, mw8.f, mh8.f
NeonF_Measure(#NEONF_SIZE_TEXT, "one two three four five six", @mw7, @mh7) : NeonF_Measure(#NEONF_SIZE_TEXT, "one two three four five six", @mw8, @mh8, 0, mw7 * 0.6)
AssertTrue(Bool(mh8 > mh7 * 1.9 And mw8 <= mw7 * 0.6 + 0.5), "NeonF_Measure breaks a text into lines")
Procedure AutoFrame(*A.Float, *B.Float, *C.Float, *CW.Float)
  Protected y.f, h.f
  FrameAt(5, 700)
  NeonF_AutoBegin(713, 0, 0, 300, 40, #False, #NEONF_ALIGN_END, 10, 0, #NEONF_CROSS_CENTER)
  NeonF_LayoutNext(50, 20, *A, @y) : NeonF_LayoutNext(70, 40, *B, @h) : NeonF_LayoutEnd()
  *C\f = y
  NeonF_AutoBegin(714, 0, 100, 300, 40, #False, #NEONF_ALIGN_START, 10)
  NeonF_LayoutNext(50, 20, @y, @h) : NeonF_LayoutExpanded(1, 0, @y, @h, *CW, @h) : NeonF_LayoutExpanded(1, 0, @y, @h, *CW, @h) : NeonF_LayoutEnd() : FrameDone()
EndProcedure
FreshStart() : AutoFrame(@ax, @bx, @ay, @cw) : AutoFrame(@ax, @bx, @ay, @cw)
AssertTrue(Bool(Near(ax, 170) And Near(bx, 230) And Near(ay, 10)), "An auto row counts its own items (" + StrF(ax, 1) + ", " + StrF(bx, 1) + ", " + StrF(ay, 1) + ")")
AssertTrue(Bool(Near(cw, 115) And Near(NeonF_AutoWidth(713, #False, 10), 130) And Near(NeonF_AutoHeight(713), 40)), "and shares out what is left (" + StrF(cw, 1) + ")")

; --- 10n. From page to page ---
Global pageLog.s, pageHit.b
Procedure PageFrame(Page.i, Style.i)
  Protected d.i, m.f
  pageLog = ""
  While NeonF_PageNext(715, Page, 100, 100, 400, 300, @d, @m, Style)
    pageLog + Str(d) + "@" + StrF(m, 0) + " " : If NeonF_Button(120 + m, 120, 100, 40, "P" + Str(d)) : pageHit = #True : EndIf
  Wend
  FrameDone()
EndProcedure
FreshStart() : FrameAt(5, 700) : PageFrame(0, #NEONF_PAGE_SLIDE)
AssertTrue(Bool(pageLog = "0@0 "), "A page at rest is asked for once")
pageHit = #False
For w7I = 1 To 6 : FrameAt(150, 140, Bool(w7I = 3)) : PageFrame(1, #NEONF_PAGE_SLIDE) : Next
AssertTrue(Bool(CountString(pageLog, "@") = 2 And Left(pageLog, 3) = "0@-" And Not pageHit), "On the way both are drawn, and neither is pressed (" + pageLog + ")")
For w7I = 1 To 20 : FrameAt(5, 700) : PageFrame(1, #NEONF_PAGE_SLIDE) : Next
AssertTrue(Bool(pageLog = "1@0 " And Not NeonF_OverlayBlocksMouse()), "The new page comes to rest")
For w7I = 1 To 12 : FrameAt(5, 700) : PageFrame(0, #NEONF_PAGE_FADE) : Next
AssertTrue(Bool(CountString(pageLog, "@") = 1 And nfScissorDepth = 0), "A fade draws one page at a time")

; --- 10o. Text of several styles ---
Procedure.s RichFrame(Txt.s)
  Protected r.s = NeonF_RichText(716, 100, 100, 260, Txt)
  FrameDone()
  ProcedureReturn r
EndProcedure
Define rich7.s = "Plain <b>bold</b> and <c=FF0000>red</c>, <a=help>the link</a>." + #LF$ + "Second <x> line <lt>b> that is long enough to be broken into more than one."
FreshStart() : FrameAt(5, 700) : RichFrame(rich7)
Define *rs7.nfRichState = nfRichFor(716, rich7, 260)
AssertTrue(Bool(*rs7\Plain = "Plain bold and red, the link." + #LF$ + "Second <x> line <b> that is long enough to be broken into more than one."), "Tags are taken out, an unknown one stays (" + *rs7\Plain + ")")
Define wide7.b = #False, linkX.f, linkY.f
ForEach *rs7\Pieces()
  If *rs7\Pieces()\X + GetGLTextWidth(nfRichFont(*rs7\Pieces()\Style), RTrim(*rs7\Pieces()\Text)) > 260.5 : wide7 = #True : EndIf
  If *rs7\Pieces()\Link = "help" And linkX = 0.0 : linkX = 100 + *rs7\Pieces()\X + 6 : linkY = 100 + *rs7\LineY(*rs7\Pieces()\Line) + 8 : EndIf
Next
AssertTrue(Bool(Not wide7 And *rs7\LineCount >= 3 And Near(NeonF_RichHeight(716, 260, rich7), *rs7\Height)), "Its lines fit (" + Str(*rs7\LineCount) + " lines)")
FrameAt(linkX, linkY, #True) : Define linkName.s = RichFrame(rich7)
AssertTrue(Bool(linkName = "help"), "A link gives its name")
FrameAt(5, 700) : RichFrame(rich7)
FrameAt(103, 105, #True) : RichFrame(rich7) : FrameAt(103, 105) : RichFrame(rich7) : FrameAt(103, 105, #True) : RichFrame(rich7) : FrameAt(103, 105) : RichFrame(rich7)
KeyFrame('C', 0, #True) : RichFrame(rich7)
AssertTrue(Bool(nbClipGet() = "Plain"), "A double click and Ctrl+C copy a word (" + nbClipGet() + ")")
FrameAt(101, 108, #True) : RichFrame(rich7) : FrameAt(355, 100 + *rs7\Height - 6, #True) : RichFrame(rich7) : FrameAt(355, 100 + *rs7\Height - 6) : RichFrame(rich7)
KeyFrame('C', 0, #True) : RichFrame(rich7)
AssertTrue(Bool(nbClipGet() = *rs7\Plain), "A drag selects over lines and styles")

; --- 10p. Charts ---
AssertTrue(Bool(nfChartNumber(12500, 500) = "12,500" And nfChartNumber(250000, 50000) = "250K" And nfChartNumber(0.25, 0.05) = "0.25" And nfChartNumber(-1500000, 500000) = "-1.5M"), "Numbers of an axis are short and even")
AssertTrue(Bool(Near(nfNiceStep(97, 5), 20) And Near(nfNiceStep(0.9, 4), 0.25, 0.001) And Near(nfNiceStep(1.2, 4), 0.5, 0.001)), "Steps of an axis are round")
Dim cv7.f(3) : cv7(0) = 10 : cv7(1) = 20 : cv7(2) = 40 : cv7(3) = NaN()
Dim cl7.f(3) : cl7(0) = 5 : cl7(1) = 35 : cl7(2) = 15 : cl7(3) = 25
Procedure.i ChartFrame(*A, *B)
  NeonF_ChartBegin(717, 100, 100, 400, 300, "Title", "a|b|c|d")
  NeonF_ChartSeries("One", #NEONF_CHART_BAR, *A, 4) : NeonF_ChartSeries("Two", #NEONF_CHART_AREA, *B, 4)
  Protected r.i = NeonF_ChartEnd()
  FrameDone()
  ProcedureReturn r
EndProcedure
Define ch7.i, cr7.f, cg7.f, cb7.f, blue7.i, orange7.i
FreshStart() : glBindFramebuffer(#GL_FRAMEBUFFER, CheckTarget)
For w7I = 1 To 90 : FrameAt(5, 700) : ch7 = ChartFrame(@cv7(0), @cl7(0)) : Next
glDisable_(#GL_SCISSOR_TEST) : glClearColor_(0, 0, 0, 1) : glClear_(#GL_COLOR_BUFFER_BIT)
FrameAt(5, 700) : ChartFrame(@cv7(0), @cl7(0)) : glReadPixels_(0, 0, 1280, 720, #GL_RGBA, #GL_UNSIGNED_BYTE, *px7)
AssertTrue(Bool(ch7 = -1), "A chart nobody points at says -1")
For y7 = 150 To 380 : For x7 = 130 To 500
  If Abs(ReadPx(*px7, 1280, 720, x7, y7, 0) - $33) < 6 And Abs(ReadPx(*px7, 1280, 720, x7, y7, 2) - $ED) < 6 : blue7 + 1 : EndIf
  If Abs(ReadPx(*px7, 1280, 720, x7, y7, 0) - $E7) < 6 And Abs(ReadPx(*px7, 1280, 720, x7, y7, 2) - $24) < 6 : orange7 + 1 : EndIf
Next : Next
AssertTrue(Bool(blue7 > 3000 And orange7 > 150), "Bars and a line are drawn in their colours (" + Str(blue7) + ", " + Str(orange7) + ")")
FrameAt(330, 300) : ch7 = ChartFrame(@cv7(0), @cl7(0))
AssertTrue(Bool(ch7 = 2), "The pointer finds its place (" + Str(ch7) + ")")
Dim pv7.f(9) : For w7I = 0 To 9 : pv7(w7I) = 10 : Next
Define pie7.i
FreshStart()
For w7I = 1 To 90 : FrameAt(5, 700) : NeonF_PieChart(718, 100, 100, 400, 200, "", @pv7(0), 10, "a|b|c|d|e|f|g|h|i|j", #False) : FrameDone() : Next
glClear_(#GL_COLOR_BUFFER_BIT) : FrameAt(5, 700) : NeonF_PieChart(718, 100, 100, 400, 200, "", @pv7(0), 10, "a|b|c|d|e|f|g|h|i|j", #False) : FrameDone()
glReadPixels_(0, 0, 1280, 720, #GL_RGBA, #GL_UNSIGNED_BYTE, *px7)
AssertTrue(Bool(Abs(ReadPx(*px7, 1280, 720, 216, 150, 0) - $33) < 8 And ReadPx(*px7, 1280, 720, 320, 110, 0) < 10), "The first slice starts at the top, nothing is drawn outside")
FrameAt(170, 180) : pie7 = NeonF_PieChart(718, 100, 100, 400, 200, "", @pv7(0), 10, "a|b|c|d|e|f|g|h|i|j", #False) : FrameDone()
AssertTrue(Bool(pie7 = 7), "The eighth slice is the rest together (" + Str(pie7) + ")")

; --- 10q. Dragging ---
Procedure.b DragFrame(*Got.String)
  Protected r.b
  NeonF_DragSource(719, 100, 100, 100, 40, "card", "seven", "Card 7")
  r = NeonF_DropTarget(400, 100, 200, 200, "card|files", *Got)
  FrameDone()
  ProcedureReturn r
EndProcedure
Define got7.String, gotIt.b
FreshStart() : FrameAt(150, 120, #True) : DragFrame(@got7) : FrameAt(300, 150, #True) : DragFrame(@got7)
AssertTrue(NeonF_DragActive("card"), "A drag starts when the pointer has moved")
FrameAt(500, 200, #True) : DragFrame(@got7) : FrameAt(500, 200) : gotIt = DragFrame(@got7)
AssertTrue(Bool(gotIt And got7\s = "seven" And Not NeonF_DragActive()), "and arrives where it is let go")
FrameAt(150, 120, #True) : DragFrame(@got7) : FrameAt(300, 400, #True) : DragFrame(@got7) : FrameAt(300, 400) : gotIt = DragFrame(@got7)
AssertTrue(Bool(Not gotIt And Not NeonF_DragActive()), "beside every target it is given up")
nfSysType = "files" : nfSysData = "C:\a.txt" + #LF$ + "C:\b.txt" : FrameAt(500, 200) : gotIt = DragFrame(@got7)
AssertTrue(Bool(gotIt And CountString(got7\s, #LF$) = 1), "Files from the system come to the same place")

; --- 10r. Real window messages through NeonF_HostEvent (none of them touches the keyboard or the mouse) ---
CompilerIf #PB_Compiler_OS = #PB_OS_Windows
  Procedure PumpEvents()
    Protected ev.i
    Repeat : ev = WindowEvent() : If ev : NeonF_HostEvent(ev) : EndIf : Until ev = 0
  EndProcedure
  FreshStart() : PumpEvents() : nfResetHost()
  Define hwnd7.i = GadgetID(Gadget)
  PostMessage_(hwnd7, #WM_KEYDOWN, #VK_TAB, 0) : PumpEvents() : PostMessage_(hwnd7, #WM_KEYDOWN, 'H', 0) : PumpEvents()
  PostMessage_(hwnd7, #WM_KEYDOWN, 'I', 0) : PumpEvents()
  PostMessage_(hwnd7, #WM_RBUTTONDOWN, #MK_RBUTTON, 100 | (100 << 16)) : PostMessage_(hwnd7, #WM_RBUTTONUP, 0, 100 | (100 << 16))
  PostMessage_(hwnd7, #WM_LBUTTONDOWN, #MK_LBUTTON, 100 | (100 << 16)) : PostMessage_(hwnd7, #WM_LBUTTONUP, 0, 100 | (100 << 16))
  PumpEvents()
  Define keys7.s : ForEach nfKeys() : keys7 + Str(nfKeys()\Code) + " " : Next
  AssertTrue(Bool(keys7 = "9 72 73 "), "Three keys in one go are all kept, Tab among them (" + keys7 + ")")
  AssertTrue(Bool(nfHostRight And nfHostClick And Not nfHostDown), "A click shorter than a frame is kept, the right button too")
  NeonF_HostFrame(0.016, #False)
  AssertTrue(Bool(Neon_KeyCode = 9 And Neon_MouseClicked And NeonF_RightClicked And ListSize(nfKeys()) = 2), "NeonF_HostFrame gives a frame the first of them")
  FrameDone() : NeonF_HostFrame(0.016, #False)
  AssertTrue(Bool(Neon_KeyCode = 'H' And Not Neon_MouseDown And Not NeonF_RightClicked), "and the next one the next")
  FrameDone() : nfResetHost()
  ; Ctrl down as the message comes and up when its event is taken: only this thread's table of keys is touched
  Dim table7.a(255) : GetKeyboardState_(@table7(0)) : table7(#VK_CONTROL) = $80 : SetKeyboardState_(@table7(0))
  SendMessage_(hwnd7, #WM_KEYDOWN, 'A', 0) : table7(#VK_CONTROL) = 0 : SetKeyboardState_(@table7(0)) : PumpEvents()
  AssertTrue(Bool(FirstElement(nfKeys()) And nfKeys()\Code = 'A' And nfKeys()\Ctrl And Not nfKeys()\Shift And Not GL_KeyHeld(#GL_Key_Control)), "Ctrl let go before the event is taken still counts for its key")
  PostMessage_(hwnd7, #WM_KEYDOWN, 'B', 0) : PumpEvents() : LastElement(nfKeys())
  AssertTrue(Bool(nfKeys()\Code = 'B' And Not nfKeys()\Ctrl And ListSize(nfMods()) = 0), "and not for the next one") : nfResetHost()
CompilerEndIf
; ----------------------------------------------------------------------------
; 11. RIGHT TO LEFT, INPUT METHODS, SCREEN READERS (wave 8)
; ----------------------------------------------------------------------------
Procedure.s U8(Codes.s)
  Protected i.i, s.s
  If Codes = "" : ProcedureReturn "" : EndIf
  For i = 1 To CountString(Codes, " ") + 1 : s + Chr(Val("$" + StringField(Codes, i, " "))) : Next
  ProcedureReturn s
EndProcedure
Procedure.s H8(Text.s)
  Protected i.i, s.s
  For i = 1 To Len(Text) : s + Hex(Asc(Mid(Text, i, 1))) + " " : Next
  ProcedureReturn RTrim(s)
EndProcedure
Define px8 = AllocateMemory(1280 * 720 * 4), i8.i, j8.i, ok8.b, t8.s, x8.f

; --- 11a. The order a text is seen in, and its joined letters ---
AssertTrue(Bool(Neon_ShownText("Plain (text), 12.") = "Plain (text), 12."), "A text without such letters stays as it is")
AssertTrue(Bool(H8(Neon_ShownText(U8("5D0 5D1 5D2"))) = "5D2 5D1 5D0"), "Hebrew is turned round")
AssertTrue(Bool(H8(Neon_ShownText(U8("41 20 5D0 5D1 21"))) = "41 20 5D1 5D0 21"), "A Hebrew word in an English line is turned round in its place")
Define l8.nbLine : nbMake(U8("5D0 5D1 20 31 32"), 1, @l8)
AssertTrue(Bool(H8(l8\Shown) = "31 32 20 5D1 5D0"), "In a line from the right it stands to its left, its digits in order")
nbMake(U8("5D0 28 5D1 29"), 1, @l8) : AssertTrue(Bool(H8(l8\Shown) = "28 5D1 29 5D0"), "Brackets are turned with what is in them (" + H8(l8\Shown) + ")")
nbMake(U8("633 644 627 645"), 1, @l8)
AssertTrue(Bool(H8(l8\Shown) = "FEE1 FEFC FEB3" And l8\Half(2) = 1), "Arabic letters join, lam and alef in one sign (" + H8(l8\Shown) + ")")
nbMake(U8("628 64E 628"), 1, @l8) : AssertTrue(Bool(H8(l8\Shown) = "FE90 FE91" And l8\Count = 3), "A vowel mark does not part the letters around it (" + H8(l8\Shown) + ")")

; --- 11b. The caret in it ---
Define *f8.GLFont = *Neon_FontUI, w8.f
t8 = U8("5D0 5D1 5D2 5D3") : w8 = nfRowWidth(*f8, t8) : ok8 = #True
For i8 = 0 To 3 : If nfEditHit(*f8, t8, nfRowX(*f8, t8, i8) - 1.0) <> i8 : ok8 = #False : EndIf : Next
AssertTrue(Bool(Near(nfRowX(*f8, t8, 0), w8) And Near(nfRowX(*f8, t8, 4), 0) And ok8), "The caret goes from the right end to the left, and a click finds each place")
t8 = "ab" + U8("5D0 5D1") + "cd"
AssertTrue(Bool(Near(nfRowX(*f8, t8, 1), GetGLTextWidth(*f8, "a")) And Near(nfRowX(*f8, t8, 2), GetGLTextWidth(*f8, Left(t8, 4))) And Near(nfRowX(*f8, t8, 3), GetGLTextWidth(*f8, "ab" + U8("5D1"))) And Near(nfRowX(*f8, t8, 5), GetGLTextWidth(*f8, Left(t8, 5)))), "Among words of the other direction it goes there and back (" + StrF(nfRowX(*f8, t8, 1), 1) + " " + StrF(nfRowX(*f8, t8, 2), 1) + " " + StrF(nfRowX(*f8, t8, 3), 1) + " " + StrF(nfRowX(*f8, t8, 5), 1) + ")")
Global field8.String, caret8.i, sent8.b
Procedure Field8Frame(Password.b = #False)
  sent8 = NeonF_TextField(801, 100, 100, 300, 50, @field8, "Name", "", #NEONF_FIELD_OUTLINED, @caret8, #True, Password)
  FrameDone()
EndProcedure
FreshStart() : field8\s = "" : caret8 = 0 : FrameAt(150, 125, #True) : Field8Frame() : FrameAt(150, 125) : Field8Frame()
For i8 = 0 To 2 : KeyFrame(0, $5D0 + i8) : Field8Frame() : Next
AssertTrue(Bool(H8(field8\s) = "5D0 5D1 5D2" And caret8 = 3), "Hebrew can be typed")
KeyFrame(#PB_Shortcut_Right, 0) : Field8Frame() : KeyFrame(0, 'x') : Field8Frame()
AssertTrue(Bool(H8(field8\s) = "5D0 5D1 78 5D2"), "The right arrow goes back in it, towards its beginning (" + H8(field8\s) + ")")
KeyFrame(#PB_Shortcut_Home, 0) : Field8Frame() : KeyFrame(#PB_Shortcut_Left, 0) : Field8Frame()
AssertTrue(Bool(caret8 = 1), "and the left one on")

; --- 11c. The canvas turned round ---
Procedure.b MirrorFrame(*Seen.Integer)
  Protected r.b = NeonF_Button(100, 100, 200, 60, "Go", #NEONF_BTN_FILLED, #True, 0.0)
  NeonF_ClipRoundBegin(100, 300, 200, 100, 0.0)
  NeonF_RoundRect(0, 300, 1280, 100, 0.0, 1.0, 0.0, 0.0)
  NeonF_ClipRoundEnd()
  FrameDone()
  ProcedureReturn r
EndProcedure
Define hit8.b, was8.b
FreshStart() : glBindFramebuffer(#GL_FRAMEBUFFER, CheckTarget) : Neon_RightToLeft(#True)
FrameAt(5, 700) : MirrorFrame(0) : glDisable_(#GL_SCISSOR_TEST) : glClearColor_(0, 0, 0, 1) : glClear_(#GL_COLOR_BUFFER_BIT)
FrameAt(5, 700) : MirrorFrame(0) : glReadPixels_(0, 0, 1280, 720, #GL_RGBA, #GL_UNSIGNED_BYTE, px8)
AssertTrue(Bool(ReadPx(px8, 1280, 720, 1170, 110, 2) > 100 And ReadPx(px8, 1280, 720, 985, 110, 2) > 100 And ReadPx(px8, 1280, 720, 110, 110, 2) = 0), "A button is drawn on the other side")
AssertTrue(Bool(ReadPx(px8, 1280, 720, 1100, 350, 0) = 255 And ReadPx(px8, 1280, 720, 975, 350, 0) = 0 And ReadPx(px8, 1280, 720, 1185, 350, 0) = 0), "and so is a clip")
FrameAt(1080, 130, #True) : hit8 = MirrorFrame(0) : FrameAt(5, 700) : MirrorFrame(0) : FrameAt(200, 130, #True) : was8 = MirrorFrame(0) : FrameAt(5, 700) : MirrorFrame(0)
AssertTrue(Bool(hit8 And Not was8), "It is pressed where it is seen, and nowhere else")
Define sl8.f = 0.5
KeyFrame(#PB_Shortcut_Left, 0) : AssertTrue(Bool(Neon_KeyCode = #PB_Shortcut_Right), "The arrows change places with the sides") : FrameDone()
FrameAt(1280 - 109, 230, #True) : NeonF_Slider(803, 100, 200, 300, 40, @sl8, 0.0, 1.0, "", #False) : FrameDone()
AssertTrue(Bool(sl8 < 0.02), "A slider begins at the right (" + StrF(sl8, 2) + ")") : FrameAt(5, 700) : NeonF_Slider(803, 100, 200, 300, 40, @sl8, 0.0, 1.0, "", #False) : FrameDone()
Define hr8.i = 6, mi8.i = 30, dial8.f
For i8 = 1 To 3 : FrameAt(1280 - 250 + 90, 100 + 58 + 14 + 107, Bool(i8 > 1)) : NeonF_TimePicker(804, 100, 100, 300, 300, @hr8, @mi8, #True) : FrameDone() : Next
FrameAt(5, 700) : NeonF_TimePicker(804, 100, 100, 300, 300, @hr8, @mi8, #True) : FrameDone()
AssertTrue(Bool(hr8 = 3), "A clock still goes clockwise (" + Str(hr8) + ")")
field8\s = "abc" : caret8 = 3 : FrameAt(1280 - 110, 125, #True) : Field8Frame() : FrameAt(1280 - 110, 125) : Field8Frame()
AssertTrue(Bool(caret8 = 3 And Neon_FocusID = 801 And nbKeepDepth = 0), "A text input keeps its text's direction at the right side (" + Str(caret8) + ")")
Neon_RightToLeft(#False)

CompilerIf #PB_Compiler_OS = #PB_OS_Windows
; --- 11d. An input method, played by stand-ins: no such method has to be installed ---
Global comp8.s, done8.s, pos8.i, assoc8.i = -1, notify8.i, cand8.i
Procedure.i ImmGet8(hwnd.i) : ProcedureReturn 8 : EndProcedure
Procedure.l ImmRelease8(hwnd.i, himc.i) : ProcedureReturn 1 : EndProcedure
Procedure.l ImmString8(himc.i, index.l, *buf, bytes.l)
  Protected s.s
  If index = $80 : ProcedureReturn pos8 : EndIf
  s = comp8 : If index = $800 : s = done8 : EndIf
  If *buf : CopyMemory(@s, *buf, Len(s) * 2) : EndIf
  ProcedureReturn Len(s) * 2
EndProcedure
Procedure.l ImmAssociate8(hwnd.i, himc.i, flags.l) : assoc8 = flags : ProcedureReturn 1 : EndProcedure
Procedure.l ImmNotify8(himc.i, action.l, index.l, value.l)
  notify8 + 1 : done8 = comp8 : SendMessage_(nfHookWnd, $10F, 0, $800) : SendMessage_(nfHookWnd, $10E, 0, 0)
  ProcedureReturn 1
EndProcedure
Procedure.l ImmWindow8(himc.i, *form) : cand8 + 1 : ProcedureReturn 1 : EndProcedure
FreshStart() : FrameAt(5, 700) : FrameDone()
AssertTrue(Bool(nfHookWnd = GadgetID(Gadget)), "The kit listens to the OpenGL gadget's window")
nfImmGet = @ImmGet8() : nfImmRelease = @ImmRelease8() : nfImmString = @ImmString8() : nfImmAssociate = @ImmAssociate8() : nfImmNotify = @ImmNotify8()
nfImmCandidate = @ImmWindow8() : nfImmCompose = @ImmWindow8()
nfImeState = -1 : FrameAt(5, 700) : FrameDone()
AssertTrue(Bool(assoc8 = 0), "With no text input there is no input method: letters stay shortcuts")
field8\s = "ab" : caret8 = 1 : FrameAt(118, 125, #True) : Field8Frame() : FrameAt(118, 125) : Field8Frame() : KeyFrame(#PB_Shortcut_Home, 0) : Field8Frame() : KeyFrame(#PB_Shortcut_Right, 0) : Field8Frame()
AssertTrue(Bool(assoc8 = $10 And cand8 > 0 And caret8 = 1), "In a text field there is one, and it knows where the caret is")
SendMessage_(nfHookWnd, $10D, 0, 0) : comp8 = U8("304B 306A") : pos8 = 2 : SendMessage_(nfHookWnd, $10F, 0, $88)
FrameAt(118, 125) : Field8Frame()
AssertTrue(Bool(field8\s = "ab" And nfCompText = comp8 And nfEdText = "a" + comp8 + "b" And nfEdComp = 1), "What is being put together is shown in the text, and not yet in it")
done8 = U8("4EEE 540D") : comp8 = "" : SendMessage_(nfHookWnd, $10F, 0, $808) : SendMessage_(nfHookWnd, $10E, 0, 0) : FrameAt(118, 125) : Field8Frame()
AssertTrue(Bool(field8\s = "a" + done8 + "b" And caret8 = 3 And nfCompText = ""), "What is finished goes in at the caret (" + H8(field8\s) + ")")
KeyFrame('Z', 0, #True) : Field8Frame() : AssertTrue(Bool(field8\s = "ab"), "and one Ctrl+Z takes it back (" + H8(field8\s) + ")")
SendMessage_(nfHookWnd, $10D, 0, 0) : comp8 = U8("AC00") : pos8 = 1 : SendMessage_(nfHookWnd, $10F, 0, $88) : FrameAt(118, 125) : Field8Frame()
notify8 = 0 : SendMessage_(nfHookWnd, #WM_LBUTTONDOWN, #MK_LBUTTON, 5 | (700 << 16)) : SendMessage_(nfHookWnd, #WM_LBUTTONUP, 0, 5 | (700 << 16)) : FrameAt(5, 700, #True) : Field8Frame()
AssertTrue(Bool(notify8 = 1 And field8\s = "a" + U8("AC00") + "b" And Neon_FocusID = 0), "A click elsewhere takes it as it stands (" + H8(field8\s) + ")")
FrameAt(118, 125, #True) : Field8Frame(#True) : FrameAt(118, 125) : Field8Frame(#True)
AssertTrue(Bool(assoc8 = 0), "A password never goes through one")
Global area8.String
Procedure Area8Frame() : NeonF_TextArea(802, 100, 100, 300, 120, @area8, "Notes") : FrameDone() : EndProcedure
area8\s = "one" + #LF$ : FrameAt(130, 200, #True) : Area8Frame() : FrameAt(130, 200) : Area8Frame()
SendMessage_(nfHookWnd, $10D, 0, 0) : comp8 = U8("4F60") : pos8 = 1 : SendMessage_(nfHookWnd, $10F, 0, $88) : FrameAt(130, 200) : Area8Frame() : ok8 = Bool(area8\s = "one" + #LF$)
done8 = U8("4F60 597D") : SendMessage_(nfHookWnd, $10F, 0, $800) : SendMessage_(nfHookWnd, $10E, 0, 0) : FrameAt(130, 200) : Area8Frame()
AssertTrue(Bool(ok8 And area8\s = "one" + #LF$ + done8), "Several lines take it too (" + H8(area8\s) + ")")
nfResetHost() : PostMessage_(nfHookWnd, #WM_KEYDOWN, 229, 0) : PumpEvents() : AssertTrue(Bool(ListSize(nfKeys()) = 0), "A key the input method has used is not a key any more")
FreeLibrary_(LibraryID(nfImmLib)) : nfImmLib = 0 : nfImmAssociate = 0
CompilerEndIf

; --- 11e. What a screen reader is told ---
Global sw8.i, val8.f, list8.i, drop8.i, dlg8.b, pressed8.s, tree8.i, spin8.f
Procedure ReaderFrame()
  Protected c.i
  NeonF_Switch(810, 100, 20, @sw8, "Alarm")
  NeonF_Slider(811, 100, 60, 300, 40, @val8, 0.0, 10.0, "Volume")
  NeonF_TextField(801, 100, 120, 300, 50, @field8, "Name", "", #NEONF_FIELD_OUTLINED, @caret8)
  If NeonF_IconButton(420, 20, 40, #NEONF_ICON_TRASH) : pressed8 = "trash" : EndIf
  NeonF_NameNext("Send it") : If NeonF_IconButton(470, 20, 40, #NEONF_ICON_UPLOAD) : pressed8 = "send" : EndIf
  NeonF_Button(520, 20, 80, 40, "Off", #NEONF_BTN_FILLED, #False)
  NeonF_ListBegin(812, 100, 200, 300, 92, 40, @list8)
  For c = 1 To 6 : If NeonF_ListItem("Row " + Str(c)) : pressed8 = "row " + Str(c) : EndIf : Next
  NeonF_ListEnd()
  Neon_Text(*Neon_FontUI, 420, 200, "Just words", 1.0, 1.0, 1.0)
  Neon_Text(*Neon_FontUI, 640, 30, "My own", 1.0, 1.0, 1.0) : Neon_HotZone(630, 20, 90, 40, 77)
  NeonF_Dropdown(813, 420, 240, 200, 40, "Red|Green|Blue", @drop8, "Colour")
  NeonF_TreeBegin(814, 640, 200, 200, 120, 30, @tree8) : NeonF_TreeNode("Root", 0, #True, @tree8 + 0) : NeonF_TreeEnd()
  NeonF_SpinBox(815, 420, 320, 160, 40, @spin8, 0, 10, 1, 0, "Count")
  If dlg8 : NeonF_DialogBegin(816, "Sure?", 300, 160, "It cannot be undone") : If NeonF_Button(600, 380, 80, 30, "Yes") : dlg8 = #False : EndIf : NeonF_DialogEnd() : EndIf
  FrameDone()
EndProcedure
; Role:name of what is in the tree, with its state and value
Procedure.s Told8(Name.s)
  Protected i.i
  For i = 0 To nfAccCount - 1
    If nfAcc(i)\Name = Name : ProcedureReturn Str(nfAcc(i)\Role) + "/" + Str(nfAcc(i)\Flags & $FFF) + "/" + nfAcc(i)\Value + "/" + StrF(nfAcc(i)\Num, 1) : EndIf
  Next
  ProcedureReturn ""
EndProcedure
Procedure.i Zone8(Name.s)
  Protected i.i
  For i = 0 To nfAccCount - 1 : If nfAcc(i)\Name = Name : ProcedureReturn nfAcc(i)\Zone : EndIf : Next
  ProcedureReturn 0
EndProcedure
Procedure Ask8(What.i, Name.s, Text.s = "", Num.f = 0.0)
  nfAccAsk(What, Zone8(Name), Text, Num)
  FrameAt(5, 700) : NeonF_KeyboardNav(0.016) : ReaderFrame() : FrameAt(5, 700) : NeonF_KeyboardNav(0.016) : ReaderFrame()
EndProcedure
FreshStart() : field8\s = "Ann" : caret8 = 3 : sw8 = 0 : val8 = 4 : list8 = 1 : FrameAt(5, 700) : ReaderFrame()
AssertTrue(Bool(nfAccCount = 0), "Nobody listening: nothing is collected")
list8 = 1 : NeonF_Access() : FrameAt(5, 700) : ReaderFrame() : FrameAt(5, 700) : ReaderFrame()
AssertTrue(Bool(Told8("Alarm") = Str(#NEONF_ROLE_CHECK) + "/0//0.0" And Told8("Volume") = Str(#NEONF_ROLE_SLIDER) + "/0//4.0" And Told8("Name") = Str(#NEONF_ROLE_EDIT) + "/0/Ann/0.0"), "A switch, a slider and a field say what they are (" + Told8("Alarm") + " " + Told8("Volume") + " " + Told8("Name") + ")")
AssertTrue(Bool(Told8("Delete") <> "" And Told8("Send it") <> "" And Told8("Upload") = "" And Left(Told8("Off"), 3) = "1/1"), "An icon is called by its meaning or the name given; a disabled button says so")
AssertTrue(Bool(Told8("Just words") = "0/0//0.0" And Left(Told8("My own"), 2) = "1/" And Zone8("My own") = 77), "A program's own text is there, and a place of its own to press is called by the text in it")
AssertTrue(Bool(Told8("Row 2") <> "" And Told8("Row 1") <> "" And Told8("Row 4") <> "" And Told8("Row 6") = ""), "A list says its rows, and those next to them")
AssertTrue(Bool(Told8("Colour") = Str(#NEONF_ROLE_COMBO) + "/" + Str(#NEONF_IS_READONLY | #NEONF_IS_EXPANDABLE) + "/Red/0.0"), "A dropdown says its choice (" + Told8("Colour") + ")")
Ask8(#nfAskPress, "Alarm") : AssertTrue(Bool(sw8 = 1 And Left(Told8("Alarm"), 3) = "2/2"), "Asked to press, the switch is on")
Ask8(#nfAskNum, "Volume", "", 7.5) : AssertTrue(Bool(Near(val8, 7.5)), "A slider takes a number")
Ask8(#nfAskNum, "Count", "", 6) : AssertTrue(Bool(Near(spin8, 6)), "and a spin box (" + StrF(spin8, 1) + ")")
Ask8(#nfAskText, "Name", "Berta") : AssertTrue(Bool(field8\s = "Berta"), "A field takes a text")
Ask8(#nfAskFocus, "Name") : AssertTrue(Bool(Neon_FocusID = 801 And nfAccFind(nfAccFocusID) >= 0 And nfAcc(nfAccFind(nfAccFocusID))\Name = "Name"), "and the keyboard, and it is known who has it")
Ask8(#nfAskPress, "Send it") : AssertTrue(Bool(pressed8 = "send"), "A button is pressed")
Ask8(#nfAskPress, "Row 4") : AssertTrue(Bool(pressed8 = "row 4" And list8 = 2), "A row out of sight comes into view and is pressed (" + pressed8 + ", " + Str(list8) + ")")
nfAccAsk(#nfAskText, Zone8("Name"), "Cleo") : nfAccAsk(#nfAskFocus, Zone8("Alarm")) : For i8 = 1 To 3 : FrameAt(5, 700) : NeonF_KeyboardNav(0.016) : ReaderFrame() : Next
AssertTrue(Bool(field8\s = "Cleo" And nfAcc(nfAccFind(nfAccFocusID))\Name = "Alarm"), "Two things asked for at once are both done")
Procedure.s Letter8()                ; the letter a reader finds at the caret of the field "Name"
  Protected i.i, a.i, b.i
  For i = 0 To nfAccCount - 1 : If nfAcc(i)\Name = "Name" : Break : EndIf : Next
  nfAccPiece(i, nfAccTextOf(i), nfAcc(i)\Caret, 0, @a, @b)
  ProcedureReturn Mid(nfAccTextOf(i), a + 1, b - a)
EndProcedure
Ask8(#nfAskFocus, "Name") : KeyFrame(#PB_Shortcut_Home, 0) : NeonF_KeyboardNav(0.016) : ReaderFrame() : t8 = Letter8() : KeyFrame(#PB_Shortcut_Right, 0) : NeonF_KeyboardNav(0.016) : ReaderFrame()
AssertTrue(Bool(t8 = "C" And Letter8() = "l"), "A reader finds the letter the caret comes to (" + t8 + ", " + Letter8() + ")")
KeyFrame(#PB_Shortcut_Back, 0) : NeonF_KeyboardNav(0.016) : ReaderFrame() : AssertTrue(Bool(Letter8() = "l" And field8\s = "leo"), "and what is there after one is deleted")
nfAccAsk(#nfAskCaret, Zone8("Name"), "1", 3) : For i8 = 1 To 2 : FrameAt(5, 700) : NeonF_KeyboardNav(0.016) : ReaderFrame() : Next
AssertTrue(Bool(nfEdits("801")\Anchor = 1 And nfEdits("801")\Caret = 3), "It can select a piece")
Ask8(#nfAskPress, "Colour") : KeyFrame(#PB_Shortcut_Down, 0) : NeonF_KeyboardNav(0.016) : ReaderFrame()
AssertTrue(Bool(nfAccSaid = "Green" And Told8("Alarm") = ""), "In an open list the arrows say where they are, and what is behind it is silent (" + nfAccSaid + ")")
KeyFrame(#PB_Shortcut_Escape, 0) : NeonF_KeyboardNav(0.016) : ReaderFrame() : FrameAt(5, 700) : ReaderFrame()
dlg8 = #True : FrameAt(5, 700) : ReaderFrame() : FrameAt(5, 700) : ReaderFrame()
AssertTrue(Bool(nfAccSaid = "Sure?. It cannot be undone" And Told8("Yes") <> "" And nfAcc(nfAccFind(nfAcc(nfAccCount - 1)\ID))\Parent = 0 And Told8("Alarm") = ""), "A dialog is spoken when it comes up, and is all there is (" + nfAccSaid + "; " + Told8("Yes") + ", " + Str(nfAccCount) + ")")
Ask8(#nfAskPress, "Yes") : FrameAt(5, 700) : ReaderFrame() : AssertTrue(Bool(Not dlg8 And Told8("Alarm") <> ""), "and gone with its answer (" + Str(dlg8) + Told8("Alarm") + ")")
FrameAt(5, 700) : field8\s = "secret" : NeonF_TextField(801, 100, 120, 300, 50, @field8, "Name", "", #NEONF_FIELD_OUTLINED, @caret8, #True, #True) : FrameDone()
AssertTrue(Bool(Told8("Name") = Str(#NEONF_ROLE_EDIT) + "/" + Str(#NEONF_IS_PASSWORD) + "//0.0"), "A password is never told")

CompilerIf #PB_Compiler_OS = #PB_OS_Windows
; --- 11f. The objects Windows gets ---
FrameAt(5, 700) : ReaderFrame()
Prototype.i Vt3_Type(*This, a.i, b.i)
Prototype.i Vt1_Type(*This)
Prototype.i Vt2_Type(*This, a.i)
Procedure.i Vt8(*This, Slot.i) : ProcedureReturn PeekI(PeekI(*This) + Slot * 8) : EndProcedure
Define call3.Vt3_Type, call2.Vt2_Type, call1.Vt1_Type, *root8, *kid8, *old8, *inv8, live8.i = nfUiaLive, var8.VARIANT, names8.s, n8.i, back8.i
AssertTrue(Bool(SendMessage_(nfHookWnd, $3D, 0, -25) <> 0), "Asked for its object, the window has one")
live8 = nfUiaLive : *root8 = nfUiaMake(0)
call2 = 0 : call3 = Vt8(*root8 + 8, 3) : call3(*root8 + 8, 3, @*kid8)        ; Navigate: the first child
While *kid8 And n8 < 200
  n8 + 1 : call3 = Vt8(*kid8, 0) : *inv8 = 0
  call3(*kid8, ?nfIidFaces, @*inv8)                                          ; QueryInterface: IRawElementProviderSimple
  call3 = Vt8(*inv8, 5) : call3(*inv8, 30005, @var8) : names8 + PeekS(PeekI(@var8 + 8)) + "|" : SysFreeString_(PeekI(@var8 + 8))
  call1 = Vt8(*inv8, 2) : call1(*inv8)
  *old8 = *kid8 : *kid8 = 0 : call3 = Vt8(*old8, 3) : call3(*old8, 1, @*kid8) : call1 = Vt8(*old8, 2) : call1(*old8)
Wend
For i8 = 0 To nfAccCount - 1 : If nfAcc(i8)\Parent < 0 : back8 + 1 : EndIf : Next
AssertTrue(Bool(n8 = back8 And FindString(names8, "Alarm|Volume|Name|")), "Going from one to the next finds them all, in order (" + Str(n8) + " of " + Str(back8) + ")")
call1 = Vt8(*root8, 2) : call1(*root8)
AssertTrue(Bool(nfUiaLive = live8), "and every one that was made is given back (" + Str(nfUiaLive - live8) + ")")
; --- 11g. Reading in a text area, as a screen reader does ---
Procedure.s Got8(*range)            ; its words
  Protected call.Vt3_Type = Vt8(*range, 12), *b, s.s
  call(*range, -1, @*b) : If *b : s = PeekS(*b) : SysFreeString_(*b) : EndIf
  ProcedureReturn s
EndProcedure
Prototype.i Vt4_Type(*This, unit.l, count.l, *moved)
Define opt8.l, *n8, *t8, *r8, *q8, *sa8, move8.Vt4_Type, moved8.l, s8.s, rects8.nfUiaRect, *d8
nfUiaOptions(*root8, @opt8) : AssertTrue(Bool(opt8 & 2 And Not opt8 & 1), "The kit is a server side provider: Windows drops the events of any other")
area8\s = "Up and down" + #LF$ + "a second line that is too long for the box it stands in" : FreshStart() : FrameAt(130, 110, #True) : Area8Frame() : FrameAt(130, 110) : Area8Frame() : FrameAt(130, 110) : Area8Frame()
For i8 = 0 To nfAccCount - 1 : If nfAcc(i8)\Name = "Notes" : *n8 = nfUiaMake(nfAcc(i8)\ID) : Break : EndIf : Next
live8 = nfUiaLive : nfUiaAsked = #False           ; nobody outside is told anything meanwhile: they would keep objects for a while
nfUiaPattern(*n8, 10014, @*t8) : AssertTrue(Bool(*t8 <> 0), "A text area can be read place by place")
call2 = Vt8(*t8, 7) : call2(*t8, @*r8) : AssertTrue(Bool(Got8(*r8) = area8\s), "all of it")
call3 = Vt8(*r8, 5) : call3 = 0 : nfReadSetEnd(*r8, 1, 0)
call2 = Vt8(*r8, 6) : call2(*r8, 2) : s8 = Got8(*r8) : move8 = Vt8(*r8, 13) : move8(*r8, 2, 3, @moved8) : s8 + "|" + Str(moved8) + "|" + ReplaceString(Got8(*r8), #LF$, "/") : move8(*r8, 2, 2, @moved8) : s8 + "|" + Got8(*r8) : move8(*r8, 2, -1, @moved8) : s8 + "|" + Got8(*r8)
AssertTrue(Bool(s8 = "Up |3|/|second |a "), "word by word, there and back (" + s8 + ")")
nfReadSetEnd(*r8, 0, 0) : nfReadSetEnd(*r8, 1, 0) : call2(*r8, 3) : s8 = ReplaceString(Got8(*r8), #LF$, "/") : move8(*r8, 3, 1, @moved8) : t8 = Got8(*r8) : move8(*r8, 3, 1, @moved8)
AssertTrue(Bool(s8 = "Up and down/" And nfEdits("802")\LineCount >= 3 And t8 = Mid(area8\s, nfEdits("802")\LineStart(1) + 1, nfEdits("802")\LineLen(1)) And moved8 = 1), "line by line, as they are shown (" + s8 + ", " + t8 + ")")
nfReadRects(*r8, @*sa8) : *d8 = 0 : nfSafeData(*sa8, @*d8) : CopyMemory(*d8, @rects8, 32) : nfSafeUn(*sa8)
Define ax8.f, ay8.f, aw8.f, ah8.f, *u8.nfReadRange = *r8 : ok8 = nfLineSpot(802, area8\s, 2, *u8\From, *u8\Till, @ax8, @ay8, @aw8, @ah8)
AssertTrue(Bool(ok8 And ay8 > 100 + nfEdits("802")\DrawH * 1.9 And aw8 > 10 And Near(rects8\width, aw8, 1) And nfTextHit(802, area8\s, ax8 + 1, ay8 + 3) = *u8\From), "It is known where a line stands, and what stands at a place (" + StrF(ax8, 0) + ", " + StrF(ay8, 0) + ", " + StrF(aw8, 0) + ")")
Define what8.s = "SECOND" : nfReadSetEnd(*r8, 0, 0) : nfReadSetEnd(*r8, 1, 999) : nfReadFind(*r8, @what8, 0, 1, @*q8) : AssertTrue(Bool(*q8 And Got8(*q8) = "second"), "Words are found")
call1 = Vt8(*q8, 16) : call1(*q8) : FrameAt(130, 110) : Area8Frame() : FrameAt(130, 110) : Area8Frame() : nfReadRelease(*q8) : nfTextSelected(*t8, @*sa8)
AssertTrue(Bool(Mid(area8\s, nfEdits("802")\Anchor + 1, nfEdits("802")\Caret - nfEdits("802")\Anchor) = "second"), "and selected")
CallFunction(nfOleLib, "SafeArrayDestroy", *sa8) : nfReadRelease(*r8) : nfUiaRelease(*t8)
AssertTrue(Bool(nfUiaLive = live8), "Every piece is given back (" + Str(nfUiaLive - live8) + ")") : nfUiaRelease(*n8)
FrameAt(5, 700) : field8\s = "secret" : Field8Frame(#True) : For i8 = 0 To nfAccCount - 1 : If nfAcc(i8)\Name = "Name" : Break : EndIf : Next
AssertTrue(Bool(Not nfUiaReads(i8)), "A password is not read")
nfUiaAsked = #False
CompilerEndIf
CompilerIf #PB_Compiler_OS = #PB_OS_Linux
Define keys7.s
; --- 11h. GTK's input context, played with keys that nobody presses ---
ImportC ""
  ck_event.i(kind.l) As "gdk_event_new"
  ck_emit(*obj, name.p-utf8, *event, *result) As "g_signal_emit_by_name"
  ck_children.l(*obj) As "atk_object_get_n_accessible_children"
  ck_child.i(*obj, which.l) As "atk_object_ref_accessible_child"
  ck_name.i(*obj) As "atk_object_get_name"
  ck_act.l(*obj, which.l) As "atk_action_do_action"
  ck_string.i(*obj, offset.l, unit.l, *from, *till) As "atk_text_get_string_at_offset"
  ck_ref.i(*obj) As "g_object_ref"
EndImport
Procedure ck_send(Sym.l, State.l = 0)
  Protected *e = ck_event(8), done.l = 0
  PokeI(*e + 8, ck_ref(nlWindowOf(*nfImWidget))) : PokeL(*e + 24, State) : PokeL(*e + 28, Sym)
  ck_emit(*nfImTop, "key-press-event", *e, @done)
EndProcedure
Procedure Key8(Sym.l, State.l = 0)
  ck_send(Sym, State) : FrameAt(118, 125) : Field8Frame()
EndProcedure
Define *s8, a8.l
FreshStart() : field8\s = "" : caret8 = 0 : nfHostFrames = #False : nlGrab(*nfImWidget)
Key8('a') : AssertTrue(Bool(*nfIm And nfTextIn = "" And field8\s = ""), "With no text input a key is the program's own")
FrameAt(118, 125, #True) : Field8Frame() : FrameAt(118, 125) : Field8Frame()
Key8('a') : AssertTrue(Bool(nfImeState = 1 And nlFocusOf(*nfImTop) = *nfImWidget And field8\s = "a"), "In a text field it goes through GTK's input context (" + field8\s + ")")
Key8($55, 5) : Key8('3', 5) : Key8('0', 5) : ok8 = Bool(nfCompText <> "" And nfEdText = "a" + nfCompText And nfEdComp = 1) : t8 = nfCompText
AssertTrue(Bool(ok8 And FindString(t8, "30") And field8\s = "a"), "What is being put together is shown, and not yet in the text (" + t8 + ")")
Key8($FF1B) : Key8($FE51) : ok8 = Bool(nfCompText <> "" And field8\s = "a") : Key8('e')
AssertTrue(Bool(ok8 And H8(field8\s) = "61 E9" And nfCompText = "" And caret8 = 2), "A dead key and a letter go in as one when they are finished (" + H8(field8\s) + ")")
Key8($FE51) : t8 = nfCompText : ok8 = Bool(t8 <> "") : *s8 = ck_event(4) : PokeI(*s8 + 8, ck_ref(nlWindowOf(*nfImWidget))) : ck_emit(*nfImWidget, "event", *s8, @a8) : FrameAt(5, 700, #True) : Field8Frame()
AssertTrue(Bool(ok8 And field8\s = "a" + U8("E9") + t8 And Neon_FocusID = 0 And nfCompText = ""), "A click elsewhere takes it as it stands (" + H8(field8\s) + ")")
*s8 = UTF8(t8) : nlImCommit(0, *s8, 0) : ok8 = Bool(nfTextIn = "") : nlImCommit(0, *s8, 0) : ok8 = Bool(ok8 And nfTextIn = t8) : FreeMemory(*s8) : nfTextIn = ""
AssertTrue(ok8, "and once only, when the input method hands it over later as well")
field8\s = "a" + U8("E9") : FrameAt(5, 700) : Field8Frame() : FrameAt(118, 125, #True) : Field8Frame() : FrameAt(118, 125) : Field8Frame()
nfHostFrames = #True : nfResetHost() : ck_send($78) : ck_send($79) : keys7 = "" : ForEach nfKeys() : keys7 + Chr(nfKeys()\Char) : Next
AssertTrue(Bool(keys7 = "xy" And nfTextIn = ""), "With NeonF_HostFrame each letter is a key of its own (" + keys7 + ")") : nfResetHost()
Key8('a', 4) : nfHostKey('A', 0) : ok8 = Bool(FirstElement(nfKeys()) And nfKeys()\Ctrl And Not nfKeys()\Shift) : Key8('b') : nfHostKey('Q', 0) : LastElement(nfKeys())
AssertTrue(Bool(ok8 And Not nfKeys()\Ctrl), "Ctrl is the key's own as it was pressed, not as it is when its event is taken") : nfResetHost()
; --- 11i. The objects ATK gets ---
field8\s = "one two" : caret8 = 3 : NeonF_Access() : FrameAt(5, 700) : ReaderFrame() : FrameAt(5, 700) : ReaderFrame()
Define top8.i, names9.s, *k8, *found8 = 0, b8.l
For i8 = 0 To nfAccCount - 1 : If nfAcc(i8)\Parent < 0 : top8 + 1 : EndIf : Next
For i8 = 0 To ck_children(*nlRoot) - 1
  *k8 = ck_child(*nlRoot, i8) : names9 + PeekS(ck_name(*k8), -1, #PB_UTF8) + "|" : If PeekS(ck_name(*k8), -1, #PB_UTF8) = "Name" : *found8 = *k8 : EndIf
Next
AssertTrue(Bool(ck_children(*nlRoot) = top8 And FindString(names9, "Alarm|Volume|Name|")), "The gadget's own object has the tree below it (" + Str(top8) + ")")
*s8 = ck_string(*found8, 4, 1, @a8, @b8)
AssertTrue(Bool(PeekS(*s8, -1, #PB_UTF8) = "two" And a8 = 4 And b8 = 7), "A text input is read word by word (" + PeekS(*s8, -1, #PB_UTF8) + ")")
i8 = sw8 : *k8 = ck_child(*nlRoot, 0) : ck_act(*k8, 0) : FrameAt(5, 700) : NeonF_KeyboardNav(0.016) : ReaderFrame()
AssertTrue(Bool(sw8 <> i8), "and a switch pressed")
CompilerEndIf
NeonF_Access(#False) : FreeMemory(px8)

; ----------------------------------------------------------------------------
; 12. FONTS THAT ARE NOT HARDCODED
; ----------------------------------------------------------------------------
NewList faces12.s()
Define n12.i = Neon_FaceList(faces12()), mono12.i, was12.s, order12.b = #True, sys12.s = Neon_SystemFace()
Define now12.s
ForEach faces12() : now12 = faces12() : If was12 <> "" And CompareMemoryString(@was12, @now12, #PB_String_NoCase) > 0 : order12 = #False : EndIf : was12 = now12 : Next
mono12 = Neon_FaceList(faces12(), #True)
AssertTrue(Bool(n12 > 3 And mono12 > 0 And mono12 < n12 And order12), "The faces of the machine are listed in order, the monospaced ones by themselves (" + Str(n12) + ", " + Str(mono12) + ")")
AssertTrue(Bool(sys12 <> "" And Neon_FaceInstalled(sys12) And Neon_FaceInstalled(LCase(sys12)) And Not Neon_FaceInstalled("No Such Face 12")), "The user's interface font is known, and there (" + sys12 + ")")
AssertTrue(Bool(Neon_UseFaceSet(#NEON_FACES_SYSTEM) And Neon_FaceUI = sys12 And Neon_FaceMono <> ""), "The system set takes it (" + Neon_FaceMono + ")")
AssertTrue(Bool(nbFaceOf("Cantarell 11") = "Cantarell" And nbFaceOf("Noto Sans Bold 10.5") = "Noto Sans" And nbFaceOf("Ubuntu, 11") = "Ubuntu" And nbFaceOf("Sans") = "Sans"), "GTK's way of writing a font is read")
Define dir12.s = Neon_FontFolder("Lato-Regular.ttf", #PB_Compiler_FilePath + "../assets/fonts")
AssertTrue(Bool(FileSize(dir12 + "Lato-Regular.ttf") > 0 And Neon_FontFolder("nothing.ttf") = ""), "A font file is found, one that is nowhere is not (" + dir12 + ")")
Define was12f.i, lw12.f, area12.String, rows12.i
FreshStart() : NeonF_HostFit(Gadget)
Procedure Font12(*Txt.String) : NeonF_TextArea(901, 100, 100, 220, 200, *Txt, "") : FrameDone() : EndProcedure
area12\s = "Some words that are broken where the box ends, wherever that is in this font." : FrameAt(5, 700) : Font12(@area12)
was12f = *Neon_FontUI : lw12 = GetGLTextWidth(*Neon_FontUI, "Wide words")
AssertTrue(Neon_SetFaces("Lato", "Consolas", dir12 + "Lato-Regular.ttf"), "Lato is taken from its file")
FrameAt(5, 700) : Font12(@area12) : Define *type12.GLFont = nfTypeFonts(0)
AssertTrue(Bool(*Neon_FontUI <> was12f And *Neon_FontUI\FontName = "Lato" And *type12\FontName = "Lato" And Neon_FaceInstalled("Lato")), "Selecting a face changes every font of the window by itself")
AssertTrue(Bool(Abs(GetGLTextWidth(*Neon_FontUI, "Wide words") - lw12) > 0.5 And nfEdits("901")\LineCount = 0), "and lines are broken again for it")
was12f = *Neon_FontUI : FrameAt(5, 700) : Font12(@area12) : AssertTrue(Bool(*Neon_FontUI = was12f And nfEdits("901")\LineCount > 1), "once, not in every frame")
CompilerIf #PB_Compiler_OS = #PB_OS_Windows
  Define *k12.GLFont, *g12.GLGlyph, size12.i
  *g12 = GLF_Glyph(*Neon_FontUI, $D55C) : *k12 = *Neon_FontUI : size12 = *g12\Height
  AssertTrue(Bool(*k12\EastFont[1] > 0 And size12 >= *k12\LineHeight * 0.8 And size12 <= *k12\LineHeight * 1.7), "A Korean character is as large as the letters around it (" + Str(size12) + " beside " + StrF(*k12\LineHeight, 0) + ")")
  Define beh12.f = GetGLTextWidth(*Neon_FontUI, Chr($FE91)), segoe12.i = CreateGLFont("Segoe UI", *k12\PointSize)
  GLF_Glyph(*Neon_FontUI, $5D0)
  AssertTrue(Bool(*k12\EastFont[3] > 0 And Abs(beh12 - GetGLTextWidth(segoe12, Chr($FE91))) < 2.0), "Arabic a font has not is lent with joined letters, not far apart (" + StrF(beh12, 1) + " and " + StrF(GetGLTextWidth(segoe12, Chr($FE91)), 1) + ")")
  FreeGLFont(segoe12) : GL_HangulFace = "Gulim" : If Not Neon_FaceInstalled("Gulim") : GL_HangulFace = "Batang" : EndIf
  FrameAt(5, 700) : Font12(@area12)
  AssertTrue(Bool(*Neon_FontUI <> *k12), "Another face for it is taken up as well") : GL_HangulFace = ""
CompilerEndIf
Neon_UseFaceSet(#NEON_FACES_WINDOWS)

FreeMemory(*px7)
nbClipPut(ClipWas)

NeonF_Shutdown()

If Fails = 0
  PrintN("PASS (" + Str(Checks) + " checks)")
  End 0
Else
  PrintN("FAIL (" + Str(Fails) + " of " + Str(Checks) + " checks failed)")
  End 1
EndIf

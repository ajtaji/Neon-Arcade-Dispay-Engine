; ============================================================================
; FlutterGallery.pb - Interactive showcase for GlUIFlutter.pbi
; ============================================================================
; Demonstrates the optional curved Material-style UI module alongside the
; standard Neon Arcade UI kit:
;   Screen 0 (Controls)        Cards, 5 button styles with ink ripples, FAB,
;                              icon buttons, switch (Dark/Light toggle),
;                              checkboxes, radio seed-color selector, sliders,
;                              chips, segmented control, badges, progress bars
;   Screen 1 (Forms & Lists)   Outlined & filled text fields, scrollable
;                              dropdown menu, rounded list with subtitles and
;                              badges, horizontal scrollbar, modal dialog
;   Screen 2 (Curves & Mix)    Direct SDF primitives (4-corner radii, gradients,
;                              elevation shadows 0..5, circles/rings/arcs,
;                              vector icons) + side-by-side standard Neon UI
;
; Build (Windows, from this folder):
;   pbcompiler FlutterGallery.pb /EXE FlutterGallery.exe /THREAD /DPIAWARE
; ============================================================================
EnableExplicit
XIncludeFile #PB_Compiler_FilePath + "../GlTypes.pbi"
XIncludeFile #PB_Compiler_FilePath + "../GlUtilities.pbi"
XIncludeFile #PB_Compiler_FilePath + "../GlMath.pbi"
XIncludeFile #PB_Compiler_FilePath + "../GlUI.pbi"
XIncludeFile #PB_Compiler_FilePath + "../GlUIChrome.pbi"
XIncludeFile #PB_Compiler_FilePath + "../GlUIFlutter.pbi"

#FG_W = 1280
#FG_H = 720

Global FontDir.s = #PB_Compiler_FilePath + "../assets/fonts/"
Global Gadget.i, Quit.b = #False
Global ActiveScreen.i = 0
Global DarkMode.i = 1
Global SeedChoice.i = 0
Global LastDark.i = -1, LastSeed.i = -1

; Control states
Global SwNotify.i = 1, SwSound.i = 0
Global CbAuto.i = 1, CbSync.i = 0
Global SliderProg.f = 0.65, SliderRad.f = 16.0
Global SegMode.i = 1
Global ChipA.b = #True, ChipB.b = #False, ChipC.b = #True, ChipCAlive.b = #True
Global StatusMsg.s = "Click any control to see ripples, elevation, and animations."

; Forms & Lists states
Global NameField.String, EmailField.String, FilterField.String
NameField\s = "Arcade Studio" : EmailField\s = "" : FilterField\s = "Smooth curves"
Global Caret1.i = 13, Caret2.i = 0, Caret3.i = 13
Global DropSel.i = 1
Global DropOptions.s = "Material Dark|Ocean Blue|Emerald Mint|Royal Violet|Warm Coral|Solar Amber|Midnight Slate|Frost Silver|Crimson Glow"
Global ListTop.i = 0, ListSel.i = 2
Global HScrollLeft.i = 0
Global DialogVisible.b = #False
Global IconToggled.b = #True

Procedure ApplyTheme()
  If DarkMode = LastDark And SeedChoice = LastSeed : ProcedureReturn : EndIf
  LastDark = DarkMode : LastSeed = SeedChoice
  Select SeedChoice
    Case 0 : NeonF_ThemeFromSeed(0.24, 0.62, 0.94, Bool(DarkMode)) ; Ocean
    Case 1 : NeonF_ThemeFromSeed(0.18, 0.72, 0.48, Bool(DarkMode)) ; Emerald
    Case 2 : NeonF_ThemeFromSeed(0.56, 0.36, 0.92, Bool(DarkMode)) ; Violet
    Case 3 : NeonF_ThemeFromSeed(0.92, 0.38, 0.34, Bool(DarkMode)) ; Coral
    Case 4 : NeonF_ThemeFromSeed(0.92, 0.66, 0.18, Bool(DarkMode)) ; Amber
  EndSelect
EndProcedure

Procedure DrawControlsScreen()
  Protected *T.NeonFTheme = @NeonF_Theme
  Protected closed.i

  ; --- Left column: Buttons & Action controls ---
  NeonF_Card(24, 86, 400, 310, "Buttons & Ripples", #NEONF_CARD_ELEVATED, 2.0, SliderRad)
  If NeonF_Button(44, 146, 170, 40, "Filled Button", #NEONF_BTN_FILLED) : StatusMsg = "Clicked Filled Button" : EndIf
  If NeonF_Button(230, 146, 170, 40, "Tonal Button", #NEONF_BTN_TONAL) : StatusMsg = "Clicked Tonal Button" : EndIf
  If NeonF_Button(44, 200, 170, 40, "Outlined", #NEONF_BTN_OUTLINED) : StatusMsg = "Clicked Outlined Button" : EndIf
  If NeonF_Button(230, 200, 170, 40, "Elevated", #NEONF_BTN_ELEVATED) : StatusMsg = "Clicked Elevated Button" : EndIf
  If NeonF_Button(44, 254, 170, 40, "Text Action", #NEONF_BTN_TEXT) : StatusMsg = "Clicked Text Button" : EndIf
  NeonF_Button(230, 254, 170, 40, "Disabled", #NEONF_BTN_FILLED, #False)

  ; Icon buttons + FAB
  If NeonF_IconButton(44, 316, 42, #NEONF_ICON_SEARCH, #False, #NEONF_BTN_TONAL) : StatusMsg = "Clicked Search icon" : EndIf
  If NeonF_IconButton(98, 316, 42, #NEONF_ICON_SETTINGS, IconToggled, #NEONF_BTN_FILLED)
    IconToggled ! 1 : StatusMsg = "Toggled Settings icon"
  EndIf
  If NeonF_IconButton(152, 316, 42, #NEONF_ICON_PLAY, #False, #NEONF_BTN_OUTLINED) : StatusMsg = "Clicked Play icon" : EndIf
  If NeonF_FAB(220, 310, 52, #NEONF_ICON_PLUS, "Compose") : StatusMsg = "Clicked Extended FAB" : EndIf

  ; --- Bottom-left: Chips, Segmented & Badges ---
  NeonF_Card(24, 412, 400, 256, "Chips, Segmented & Badges", #NEONF_CARD_FILLED, 0.0, SliderRad)
  If NeonF_Chip(101, 44, 472, "Curves", ChipA) : ChipA ! 1 : StatusMsg = "Toggled Curves chip" : EndIf
  If NeonF_Chip(102, 146, 472, "Shadows", ChipB) : ChipB ! 1 : StatusMsg = "Toggled Shadows chip" : EndIf
  If ChipCAlive
    If NeonF_Chip(103, 256, 472, "Closable", ChipC, #True, @closed) : ChipC ! 1 : EndIf
    If closed : ChipCAlive = #False : StatusMsg = "Closed chip" : EndIf
  Else
    If NeonF_Button(256, 472, 108, 32, "Restore", #NEONF_BTN_TEXT) : ChipCAlive = #True : EndIf
  EndIf

  Protected newSeg.i = NeonF_Segmented(104, 44, 524, 360, 38, "Compact|Standard|Spacious", SegMode)
  If newSeg <> SegMode : SegMode = newSeg : StatusMsg = "Density: " + StringField("Compact|Standard|Spacious", SegMode + 1, "|") : EndIf

  NeonF_Badge(44, 586, "Primary", #NEONF_BADGE_PRIMARY)
  NeonF_Badge(126, 586, "Tonal", #NEONF_BADGE_TONAL)
  NeonF_Badge(194, 586, "Live", #NEONF_BADGE_SUCCESS)
  NeonF_Badge(252, 586, "Warn", #NEONF_BADGE_WARNING)
  NeonF_Badge(318, 586, "Error", #NEONF_BADGE_ERROR)

  ; --- Middle column: Switches, Checkboxes & Theme Seed ---
  NeonF_Card(444, 86, 396, 582, "Selection & Theme Seed", #NEONF_CARD_ELEVATED, 2.0, SliderRad)
  If NeonF_Switch(201, 464, 150, @DarkMode, "Dark Mode") : StatusMsg = "Switched theme brightness" : EndIf
  If NeonF_Switch(202, 464, 194, @SwNotify, "Smooth Animations") : StatusMsg = "Toggled Animations" : EndIf
  If NeonF_Switch(203, 464, 238, @SwSound, "Disabled Switch", #False) : EndIf

  NeonF_Divider(464, 286, 356)
  If NeonF_Checkbox(204, 464, 302, @CbAuto, "Enable hardware anti-aliasing") : StatusMsg = "Toggled AA checkbox" : EndIf
  If NeonF_Checkbox(205, 464, 338, @CbSync, "Sync theme across windows") : StatusMsg = "Toggled Sync checkbox" : EndIf

  NeonF_Divider(464, 380, 356)
  Neon_Text(*Neon_FontBold, 464, 396, "Seed Color (ColorScheme.fromSeed)", *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
  If NeonF_Radio(206, 464, 428, 0, @SeedChoice, "Ocean Blue") : StatusMsg = "Seed: Ocean Blue" : EndIf
  If NeonF_Radio(206, 464, 462, 1, @SeedChoice, "Emerald Mint") : StatusMsg = "Seed: Emerald Mint" : EndIf
  If NeonF_Radio(206, 464, 496, 2, @SeedChoice, "Royal Violet") : StatusMsg = "Seed: Royal Violet" : EndIf
  If NeonF_Radio(206, 464, 530, 3, @SeedChoice, "Warm Coral") : StatusMsg = "Seed: Warm Coral" : EndIf
  If NeonF_Radio(206, 464, 564, 4, @SeedChoice, "Solar Amber") : StatusMsg = "Seed: Solar Amber" : EndIf

  ; Swatch strip showing derived tonal roles
  NeonF_RoundRect(464, 610, 62, 34, 10, *T\PrimaryR, *T\PrimaryG, *T\PrimaryB)
  NeonF_RoundRect(534, 610, 62, 34, 10, *T\PrimaryContR, *T\PrimaryContG, *T\PrimaryContB)
  NeonF_RoundRect(604, 610, 62, 34, 10, *T\SecondaryContR, *T\SecondaryContG, *T\SecondaryContB)
  NeonF_RoundRect(674, 610, 62, 34, 10, *T\TertiaryR, *T\TertiaryG, *T\TertiaryB)
  NeonF_RoundRect(744, 610, 62, 34, 10, *T\SurfaceHighestR, *T\SurfaceHighestG, *T\SurfaceHighestB)

  ; --- Right column: Sliders & Progress ---
  NeonF_Card(860, 86, 396, 582, "Sliders & Progress", #NEONF_CARD_OUTLINED, 0.0, SliderRad)
  If NeonF_Slider(301, 882, 152, 352, 48, @SliderProg, 0.0, 1.0, "Completion") : StatusMsg = "Progress: " + StrF(SliderProg * 100.0, 0) + "%" : EndIf
  If NeonF_Slider(302, 882, 222, 352, 48, @SliderRad, 0.0, 28.0, "Card Corner Radius") : StatusMsg = "Radius: " + StrF(SliderRad, 0) + " px" : EndIf

  NeonF_Divider(882, 290, 352)
  Neon_Text(*Neon_FontSmall, 882, 308, "Determinate Linear Progress", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
  NeonF_LinearProgress(882, 332, 352, 8, SliderProg)

  Neon_Text(*Neon_FontSmall, 882, 360, "Indeterminate Linear Progress", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
  NeonF_LinearProgress(882, 384, 352, 8, -1.0)

  NeonF_Divider(882, 420, 352)
  Neon_Text(*Neon_FontSmall, 882, 438, "Determinate Ring", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
  NeonF_CircularProgress(956, 520, 44, SliderProg, 9.0)
  Neon_TextCentre(*Neon_FontBold, 912, 88, 511, StrF(SliderProg * 100.0, 0) + "%", *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)

  Neon_Text(*Neon_FontSmall, 1080, 438, "Indeterminate Spinner", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
  NeonF_CircularProgress(1148, 520, 44, -1.0, 9.0)

  If NeonF_Button(882, 604, 352, 42, "Open Material Modal Dialog", #NEONF_BTN_TONAL)
    DialogVisible = #True
    StatusMsg = "Opened modal dialog"
  EndIf
EndProcedure

Procedure DrawFormsScreen()
  Protected *T.NeonFTheme = @NeonF_Theme
  Protected i.i

  NeonF_Card(24, 86, 590, 340, "Text Fields & Dropdown", #NEONF_CARD_ELEVATED, 2.0, SliderRad)
  If NeonF_TextField(401, 46, 158, 546, 46, @NameField, "Project Name", "Enter name...", #NEONF_FIELD_OUTLINED, @Caret1)
    StatusMsg = "Submitted project: " + NameField\s
  EndIf
  If NeonF_TextField(402, 46, 224, 546, 52, @EmailField, "Contact", "name@example.com", #NEONF_FIELD_FILLED, @Caret2)
    StatusMsg = "Submitted contact: " + EmailField\s
  EndIf
  If NeonF_TextField(403, 46, 296, 260, 44, @FilterField, "Quick Filter", "Search...", #NEONF_FIELD_OUTLINED, @Caret3)
    StatusMsg = "Filtered: " + FilterField\s
  EndIf
  If NeonF_Dropdown(404, 326, 296, 266, 44, DropOptions, @DropSel, "Preset Palette")
    StatusMsg = "Selected dropdown: " + StringField(DropOptions, DropSel + 1, "|")
  EndIf

  If NeonF_Button(46, 364, 180, 40, "Open Modal Dialog", #NEONF_BTN_FILLED)
    DialogVisible = #True
  EndIf

  ; Horizontal scrollbar over curved cards
  NeonF_Card(24, 442, 590, 226, "Horizontal Scroller", #NEONF_CARD_OUTLINED, 0.0, SliderRad)
  Neon_ScissorSet(44, 496, 550, 126)
  For i = 0 To 9
    Protected cx.f = 48 + i * 140 - HScrollLeft * 40
    NeonF_RoundRect(cx, 504, 126, 108, 14, *T\SurfaceHighR, *T\SurfaceHighG, *T\SurfaceHighB)
    NeonF_Badge(cx + 12, 516, "#" + Str(i + 1), #NEONF_BADGE_PRIMARY)
    Neon_Text(*Neon_FontUI, cx + 12, 552, "Card " + Str(i + 1), *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
    Neon_Text(*Neon_FontSmall, cx + 12, 578, "Curved item", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
  Next
  Neon_ScissorClear()
  NeonF_ScrollBarH(405, 44, 636, 550, 12, 24, 10, @HScrollLeft)

  ; Right column: Rounded scrolling list
  NeonF_ListBegin(406, 638, 86, 618, 582, 54, @ListTop, #NEONF_CARD_ELEVATED)
  For i = 1 To 30
    Protected badge.s = "" : If i % 4 = 0 : badge = "NEW" : ElseIf i % 5 = 0 : badge = Str(i) : EndIf
    If NeonF_ListItem("Component Row " + Str(i), "Rounded Material list item with subtitle", Bool(ListSel = i), badge)
      ListSel = i : StatusMsg = "Selected list row " + Str(i)
    EndIf
  Next
  NeonF_ListEnd()
EndProcedure

Procedure DrawCurvesScreen()
  Protected *T.NeonFTheme = @NeonF_Theme
  Protected i.i

  ; Elevation ladder
  NeonF_Card(24, 86, 1232, 210, "SDF Elevation Shadows (0 to 5) & Gradients", #NEONF_CARD_FILLED, 0.0, SliderRad)
  For i = 0 To 5
    Protected bx.f = 48 + i * 198
    NeonF_Shadow(bx, 152, 170, 114, 18, i * 1.0)
    NeonF_RoundRect(bx, 152, 170, 114, 18, *T\SurfaceLowR, *T\SurfaceLowG, *T\SurfaceLowB)
    Neon_TextCentre(*Neon_FontBold, bx, 170, 188, "Elevation " + Str(i), *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
    Neon_TextCentre(*Neon_FontSmall, bx, 170, 214, "Soft SDF shadow", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
  Next

  ; Asymmetric corners, gradients, icons
  NeonF_Card(24, 314, 604, 354, "Asymmetric Radii, Gradients & SDF Vector Icons", #NEONF_CARD_ELEVATED, 2.0, SliderRad)
  NeonF_RoundRect4(48, 378, 170, 96, 36, 6, 36, 6, *T\PrimaryContR, *T\PrimaryContG, *T\PrimaryContB)
  Neon_TextCentre(*Neon_FontSmall, 48, 170, 418, "Leaf (36, 6, 36, 6)", *T\OnPrimaryContR, *T\OnPrimaryContG, *T\OnPrimaryContB)

  NeonF_RoundRectGrad(238, 378, 170, 96, 20, *T\PrimaryR, *T\PrimaryG, *T\PrimaryB, 1.0,
                      *T\TertiaryR, *T\TertiaryG, *T\TertiaryB, 1.0, #True)
  Neon_TextCentre(*Neon_FontSmall, 238, 170, 418, "Horizontal Gradient", *T\OnPrimaryR, *T\OnPrimaryG, *T\OnPrimaryB)

  NeonF_RoundRectGrad(428, 378, 176, 96, 20, *T\SecondaryContR, *T\SecondaryContG, *T\SecondaryContB, 1.0,
                      *T\PrimaryContR, *T\PrimaryContG, *T\PrimaryContB, 1.0, #False)
  NeonF_RoundBorder(428, 378, 176, 96, 20, 2.0, *T\PrimaryR, *T\PrimaryG, *T\PrimaryB, 0.9)
  Neon_TextCentre(*Neon_FontSmall, 428, 176, 418, "Gradient + Border", *T\OnPrimaryContR, *T\OnPrimaryContG, *T\OnPrimaryContB)

  ; Vector icons row
  For i = 1 To 10
    Protected ix.f = 56 + (i - 1) * 56
    NeonF_Circle(ix + 16, 540, 22, *T\SurfaceHighR, *T\SurfaceHighG, *T\SurfaceHighB)
    NeonF_Icon(i, ix + 16, 540, 20, *T\PrimaryR, *T\PrimaryG, *T\PrimaryB)
  Next
  Neon_Text(*Neon_FontSmall, 48, 586, "Every curve, arc, border, shadow, and icon is rendered analytically in GLSL 1.40.", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)

  ; Side-by-side comparison: Standard Neon UI vs Curved Flutter UI
  NeonF_Card(652, 314, 604, 354, "Coexistence: Standard Neon UI + Curved UI", #NEONF_CARD_OUTLINED, 0.0, SliderRad)
  Neon_Panel(676, 378, 266, 256, "Standard GlUIChrome", Neon_C_AccR, Neon_C_AccG, Neon_C_AccB)
  If Neon_Button(696, 428, 226, 36, "Standard Button", #False) : StatusMsg = "Clicked standard Neon_Button" : EndIf
  If Neon_Button(696, 478, 226, 36, "Standard Lit", #True) : StatusMsg = "Clicked standard lit button" : EndIf
  Neon_Text(*Neon_FontSmall, 696, 536, "Unchanged crisp square chrome", Neon_C_DimR, Neon_C_DimG, Neon_C_DimB)

  NeonF_Card(966, 378, 266, 256, "Curved GlUIFlutter", #NEONF_CARD_ELEVATED, 3.0, 20.0)
  If NeonF_Button(986, 444, 226, 40, "Curved Filled", #NEONF_BTN_FILLED) : StatusMsg = "Clicked curved NeonF_Button" : EndIf
  If NeonF_Button(986, 498, 226, 40, "Curved Tonal", #NEONF_BTN_TONAL) : StatusMsg = "Clicked curved tonal button" : EndIf
  Neon_Text(*Neon_FontSmall, 986, 558, "Smooth SDF curves & shadows", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
EndProcedure

; --- Window setup ---
GL_HostPrepare()
Gadget = OpenGLWindow("Neon Arcade - Flutter-Style UI Gallery", #FG_W, #FG_H,
                      #PB_Window_SystemMenu | #PB_Window_ScreenCentered | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget)
If Not Gadget : MessageRequester("FlutterGallery", "Could not open OpenGL window.") : End 1 : EndIf
Util_BaseWidth = #FG_W : Util_BaseHeight = #FG_H
UI_UseCRT = #False
GL_HandleResize(Gadget)

If Not Neon_UseFaceSet(#NEON_FACES_OPEN, FontDir)
  Neon_UseFaceSet(#NEON_FACES_WINDOWS)
EndIf
Neon_ChromeFonts(1.0)
NeonF_ThemeDark()
NeonF_Init()

Global LastUs.q = GL_Micros()
Global Ev.i, Wheel.i, KeyCode.i, KeyChar.i, MouseDown.b = #False

Repeat
  Wheel = 0 : KeyCode = 0 : KeyChar = 0
  Repeat
    Ev = WindowEvent()
    Select Ev
      Case #PB_Event_CloseWindow : Quit = #True
      Case #PB_Event_SizeWindow  : GL_HandleResize(Gadget)
      Case #PB_Event_Gadget
        If EventGadget() = Gadget
          Select EventType()
            Case #PB_EventType_LeftButtonDown : MouseDown = #True
            Case #PB_EventType_LeftButtonUp   : MouseDown = #False
            Case #PB_EventType_MouseWheel     : Wheel + GetGadgetAttribute(Gadget, #PB_OpenGL_WheelDelta)
            Case #PB_EventType_KeyDown        : KeyCode = GetGadgetAttribute(Gadget, #PB_OpenGL_Key)
            Case #PB_EventType_Input          : KeyChar = GetGadgetAttribute(Gadget, #PB_OpenGL_Input)
          EndSelect
        EndIf
    EndSelect
  Until Ev = 0

  Define nowUs.q = GL_Micros()
  Define dt.f = (nowUs - LastUs) / 1000000.0
  LastUs = nowUs
  If dt < 0.0001 : dt = 0.0001 : ElseIf dt > 0.05 : dt = 0.05 : EndIf

  ApplyTheme()

  SetGadgetAttribute(Gadget, #PB_OpenGL_SetContext, #True)
  glBindFramebuffer(#GL_FRAMEBUFFER, 0)
  glDisable_(#GL_SCISSOR_TEST)
  glViewport_(GL_ViewportX, GL_ViewportY, GL_ViewportW, GL_ViewportH)
  glClearColor_(NeonF_Theme\SurfaceR, NeonF_Theme\SurfaceG, NeonF_Theme\SurfaceB, 1.0)
  glClear_(#GL_COLOR_BUFFER_BIT)

  Neon_ChromeBeginFrame(WindowMouseX(Util_MainWindowID), WindowMouseY(Util_MainWindowID), MouseDown, Wheel, KeyCode, KeyChar, dt)
  If GL_KeyHeld(#GL_Key_Control) : Neon_KeyCtrl = #True : EndIf

  ; Top navigation bar
  NeonF_RoundRect(24, 16, 1232, 54, 27, NeonF_Theme\SurfaceLowR, NeonF_Theme\SurfaceLowG, NeonF_Theme\SurfaceLowB)
  Neon_Text(*Neon_FontBold, 48, 34, "NeonF Curved UI Gallery", NeonF_Theme\OnSurfaceR, NeonF_Theme\OnSurfaceG, NeonF_Theme\OnSurfaceB)
  ActiveScreen = NeonF_TabBar(1, 360, 23, 520, 40, "Controls & Theme|Forms & Lists|Curves & Side-by-Side", ActiveScreen, #NEONF_TABS_PILL)
  If NeonF_Button(1096, 25, 144, 36, StringField("Light Mode|Dark Mode", DarkMode + 1, "|"), #NEONF_BTN_TONAL)
    DarkMode ! 1
  EndIf

  Select ActiveScreen
    Case 0 : DrawControlsScreen()
    Case 1 : DrawFormsScreen()
    Case 2 : DrawCurvesScreen()
  EndSelect

  ; Bottom status pill
  NeonF_RoundRect(24, 680, 1232, 28, 14, NeonF_Theme\SurfaceContR, NeonF_Theme\SurfaceContG, NeonF_Theme\SurfaceContB)
  Neon_Text(*Neon_FontSmall, 40, 687, StatusMsg, NeonF_Theme\OnSurfaceVarR, NeonF_Theme\OnSurfaceVarG, NeonF_Theme\OnSurfaceVarB)

  ; Modal dialog (when open)
  If DialogVisible
    NeonF_DialogBegin(500, "Material Modal Dialog", 440, 220, "Background controls are blocked while this dialog is open.")
    Neon_Text(*Neon_FontUI, NeonF_DialogX + 24, NeonF_DialogY + 92,
              "Curved 28 px corners, elevation 5 shadow, dimmed scrim.",
              NeonF_Theme\OnSurfaceR, NeonF_Theme\OnSurfaceG, NeonF_Theme\OnSurfaceB)
    If NeonF_Button(NeonF_DialogX + NeonF_DialogW - 224, NeonF_DialogY + NeonF_DialogH - 58, 92, 38, "Cancel", #NEONF_BTN_TEXT)
      DialogVisible = #False : StatusMsg = "Dialog cancelled"
    EndIf
    If NeonF_Button(NeonF_DialogX + NeonF_DialogW - 120, NeonF_DialogY + NeonF_DialogH - 58, 96, 38, "Confirm", #NEONF_BTN_FILLED)
      DialogVisible = #False : StatusMsg = "Dialog confirmed"
    EndIf
    NeonF_DialogEnd()
  EndIf

  NeonF_OverlayEnd()
  Neon_ChromeEndFrame()
  SetGadgetAttribute(Gadget, #PB_OpenGL_FlipBuffers, #True)
  Delay(4)
Until Quit

NeonF_Shutdown()
End

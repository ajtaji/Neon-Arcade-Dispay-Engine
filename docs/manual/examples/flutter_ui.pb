; flutter_ui.pb - the optional curved Material-style UI kit (GlUIFlutter.pbi) with a seed theme,
; elevated cards, ripple buttons, switches, sliders, a dropdown and a modal dialog.
; Build:  pbcompiler flutter_ui.pb /EXE flutter_ui.exe /THREAD /DPIAWARE
EnableExplicit
#Engine$ = #PB_Compiler_FilePath + "../../../"
XIncludeFile #Engine$ + "GlTypes.pbi"
XIncludeFile #Engine$ + "GlUtilities.pbi"
XIncludeFile #Engine$ + "GlMath.pbi"
XIncludeFile #Engine$ + "GlUI.pbi"
XIncludeFile #Engine$ + "GlUIChrome.pbi"
XIncludeFile #Engine$ + "GlUIFlutter.pbi"

GL_HostPrepare()
#WinFlags = #PB_Window_SystemMenu | #PB_Window_ScreenCentered | #PB_Window_SizeGadget
Define Gadget.i = OpenGLWindow("Curved UI", 860, 520, #WinFlags)
If Gadget = 0 : End 1 : EndIf
Define Win.i = Util_MainWindowID
CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  If Not Neon_UseFaceSet(#NEON_FACES_OPEN, #Engine$ + "assets/fonts/") : End 1 : EndIf   ; Segoe UI is Windows' own
CompilerEndIf
NeonF_HostFit(Gadget, 860, 520)          ; sizes, scale and fonts; again whenever the window changes
NeonF_ThemeFromSeed(0.24, 0.62, 0.94, #True)
NeonF_Init()

Define Dark.i = 1, Level.f = 0.65, Preset.i = 0, Seg.i = 0, OpenDlg.b = #False
Define Name.String, Caret.i = 0, Event.i, Down.b, Wheel.i, Key.i, Char.i, Quit.i
Define Last.q = GL_Micros(), Now.q, Dt.f
Name\s = "Arcade"

Repeat
  Wheel = 0 : Key = 0 : Char = 0
  Repeat
    Event = WindowEvent()
    Select Event
      Case #PB_Event_CloseWindow : Quit = #True
      Case #PB_Event_SizeWindow, #PB_Event_MoveWindow : NeonF_HostFit(Gadget, 860, 520)
      Case #PB_Event_Gadget
        Select EventType()
          Case #PB_EventType_LeftButtonDown : Down = #True
          Case #PB_EventType_LeftButtonUp   : Down = #False
          Case #PB_EventType_MouseWheel     : Wheel + GetGadgetAttribute(Gadget, #PB_OpenGL_WheelDelta)
          Case #PB_EventType_KeyDown        : Key = GetGadgetAttribute(Gadget, #PB_OpenGL_Key)
          Case #PB_EventType_Input          : Char = GetGadgetAttribute(Gadget, #PB_OpenGL_Input)
        EndSelect
    EndSelect
  Until Event = 0
  Now = GL_Micros() : Dt = (Now - Last) / 1000000.0 : Last = Now

  SetGadgetAttribute(Gadget, #PB_OpenGL_SetContext, #True)
  glBindFramebuffer(#GL_FRAMEBUFFER, 0) : glDisable_(#GL_SCISSOR_TEST)
  glViewport_(GL_ViewportX, GL_ViewportY, GL_ViewportW, GL_ViewportH)
  glClearColor_(NeonF_Theme\SurfaceR, NeonF_Theme\SurfaceG, NeonF_Theme\SurfaceB, 1.0)
  glClear_(#GL_COLOR_BUFFER_BIT)

  Neon_ChromeBeginFrame(WindowMouseX(Win), WindowMouseY(Win), Down, Wheel, Key, Char, Dt)

  NeonF_Card(Neon_S(24), Neon_S(24), Neon_S(390), Neon_S(470), "Controls", #NEONF_CARD_ELEVATED, 2.0)
  If NeonF_Switch(1, Neon_S(44), Neon_S(86), @Dark, "Dark Theme")
    NeonF_ThemeFromSeed(0.24, 0.62, 0.94, Bool(Dark))
  EndIf
  NeonF_Slider(2, Neon_S(44), Neon_S(140), Neon_S(350), Neon_S(46), @Level, 0.0, 1.0, "Progress")
  NeonF_LinearProgress(Neon_S(44), Neon_S(206), Neon_S(350), Neon_S(8), Level)
  NeonF_CircularProgress(Neon_S(219), Neon_S(286), Neon_S(36), Level, Neon_S(8.0))
  Seg = NeonF_Segmented(3, Neon_S(44), Neon_S(350), Neon_S(350), Neon_S(38), "Low|Medium|High", Seg)
  If NeonF_Button(Neon_S(44), Neon_S(416), Neon_S(168), Neon_S(42), "Open Dialog", #NEONF_BTN_FILLED) : OpenDlg = #True : EndIf
  NeonF_Button(Neon_S(226), Neon_S(416), Neon_S(168), Neon_S(42), "Tonal", #NEONF_BTN_TONAL)

  NeonF_Card(Neon_S(438), Neon_S(24), Neon_S(398), Neon_S(470), "Form", #NEONF_CARD_OUTLINED, 0.0)
  NeonF_TextField(4, Neon_S(458), Neon_S(96), Neon_S(358), Neon_S(44), @Name, "Title", "Enter a title", #NEONF_FIELD_OUTLINED, @Caret)
  NeonF_Dropdown(5, Neon_S(458), Neon_S(166), Neon_S(358), Neon_S(44), "Ocean|Emerald|Violet|Coral", @Preset, "Palette")

  If OpenDlg
    NeonF_DialogBegin(6, "Curved Dialog", Neon_S(380), Neon_S(190), "Scrim blocks background controls.")
    If NeonF_Button(NeonF_DialogX + NeonF_DialogW - Neon_S(116), NeonF_DialogY + NeonF_DialogH - Neon_S(56), Neon_S(92), Neon_S(38),
                    "Close", #NEONF_BTN_FILLED)
      OpenDlg = #False
    EndIf
    NeonF_DialogEnd()
  EndIf

  NeonF_OverlayEnd()
  Neon_ChromeEndFrame()
  SetGadgetAttribute(Gadget, #PB_OpenGL_FlipBuffers, #True)
  Delay(4)
Until Quit
NeonF_Shutdown()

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
Util_BaseWidth = 860 : Util_BaseHeight = 520 : UI_UseCRT = #False
GL_HandleResize(Gadget)

If Not Neon_UseFaceSet(#NEON_FACES_OPEN, #Engine$ + "assets/fonts/")
  Neon_UseFaceSet(#NEON_FACES_WINDOWS)
EndIf
Neon_ChromeFonts(1.0)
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
      Case #PB_Event_SizeWindow  : GL_HandleResize(Gadget)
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

  NeonF_Card(24, 24, 390, 470, "Controls", #NEONF_CARD_ELEVATED, 2.0)
  If NeonF_Switch(1, 44, 86, @Dark, "Dark Theme")
    NeonF_ThemeFromSeed(0.24, 0.62, 0.94, Bool(Dark))
  EndIf
  NeonF_Slider(2, 44, 140, 350, 46, @Level, 0.0, 1.0, "Progress")
  NeonF_LinearProgress(44, 206, 350, 8, Level)
  NeonF_CircularProgress(219, 286, 36, Level, 8.0)
  Seg = NeonF_Segmented(3, 44, 350, 350, 38, "Low|Medium|High", Seg)
  If NeonF_Button(44, 416, 168, 42, "Open Dialog", #NEONF_BTN_FILLED) : OpenDlg = #True : EndIf
  NeonF_Button(226, 416, 168, 42, "Tonal", #NEONF_BTN_TONAL)

  NeonF_Card(438, 24, 398, 470, "Form", #NEONF_CARD_OUTLINED, 0.0)
  NeonF_TextField(4, 458, 96, 358, 44, @Name, "Title", "Enter a title", #NEONF_FIELD_OUTLINED, @Caret)
  NeonF_Dropdown(5, 458, 166, 358, 44, "Ocean|Emerald|Violet|Coral", @Preset, "Palette")

  If OpenDlg
    NeonF_DialogBegin(6, "Curved Dialog", 380, 190, "Scrim blocks background controls.")
    If NeonF_Button(NeonF_DialogX + NeonF_DialogW - 116, NeonF_DialogY + NeonF_DialogH - 56, 92, 38,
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

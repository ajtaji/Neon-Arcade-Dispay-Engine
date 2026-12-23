; ============================================================================
; FlutterGallery.pb - Complete Interactive Showcase for GlUIFlutter.pbi
; ============================================================================
; Demonstrates the entire optional curved Material 3 UI kit:
;   AppBar + NavigationRail + slide-in NavigationDrawer + PopupMenu + SnackBar
;   Screen 0 (Controls)        Cards, 5 button styles + ripples, FAB, icons,
;                              switches, checkboxes, seed radios, sliders,
;                              RangeSlider, SpinBox, chips, segmented, progress
;   Screen 1 (Forms & Data)    SearchBar with live suggestions, TextFields,
;                              multi-line TextArea, Dropdown, sortable DataTable,
;                              animated ExpansionTile accordions
;   Screen 2 (Pickers)         Calendar DatePicker, interactive clock TimePicker,
;                              GPU HSV+Alpha ColorPicker (apply live as seed!)
;   Screen 3 (Nav & Overlays)  Banners, Stepper, Carousel, CircleAvatars (with
;                              procedural circular texture + initials + status),
;                              NavigationBar, BottomSheet, Dialog, SnackBar
;   Screen 4 (Curves & Mix)    Elevation 0..5, true rounded clipping, all 31 SDF
;                              icons via LayoutWrap, and side-by-side standard
;                              GlUIChrome + curved GlUIFlutter coexistence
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
Global DrawerOpen.i = 0
Global SheetOpen.i = 0
Global DialogVisible.b = #False
Global CustomSeedR.f = 0.24, CustomSeedG.f = 0.62, CustomSeedB.f = 0.94
Global UseCustomSeed.b = #False
Global AvatarTex.l = 0

; Screen 0 states
Global SwNotify.i = 1, CbAuto.i = 1, CbSync.i = 0
Global SliderProg.f = 0.65, SliderRad.f = 16.0
Global RangeLo.f = 20.0, RangeHi.f = 75.0
Global SpinCount.f = 42.0
Global SegMode.i = 1
Global ChipA.b = #True, ChipB.b = #False, ChipC.b = #True, ChipCAlive.b = #True
Global IconToggled.b = #True
Global StatusMsg.s = "Explore all 5 screens from the left NavigationRail or open the Drawer (top-left)."

; Screen 1 states
Global SearchQ.String, SearchCaret.i = 0
Global NameField.String, NotesArea.String
NameField\s = "Curved Studio"
NotesArea\s = "Multi-line TextArea" + #LF$ + "A line longer than the box goes on below it, broken at the spaces, and Up and Down follow what is shown." + #LF$ + "Drag or Shift+arrows select, Ctrl+Z takes back, Ctrl+Y brings again."
Global NameCaret.i = 13, NotesScroll.i = 0
Global DropSel.i = 1
Global DropOptions.s = "Material Dark|Ocean Blue|Emerald Mint|Royal Violet|Warm Coral|Solar Amber|Midnight Slate"
Global SortCol.i = 0, SortAsc.i = 1, TblTop.i = 0, TblSel.i = 1
Global Exp1.i = 1, Exp2.i = 0

; Screen 2 states (Pickers)
Global PickYear.i = 2026, PickMonth.i = 12, PickDay.i = 14
Global PickHour.i = 14, PickMin.i = 30, Use24H.i = 0
Global CpR.f = 0.28, CpG.f = 0.68, CpB.f = 0.95, CpA.f = 1.0

; Screen 3 states (Nav & Overlays)
Global BannerAlive.b = #True
Global ActiveStep.i = 1
Global CarPage.i = 0
Global BottomBarIdx.i = 0

; Screen 5 states (Pro, Glass, ScrollView, Tree, Split, Reorder, Dismiss, Rating, Combo)
Global ScrollViewY.f = 0.0
Global SplitRatio.f = 0.45
Global TreeTop.i = 0, TreeExpA.i = 1, TreeExpB.i = 1, TreeSel.i = 2
Global Dim ReoItems.s(6)
ReoItems(0) = "1. Curved SDF Shaders" : ReoItems(1) = "2. Material 3 Tonal Themes"
ReoItems(2) = "3. Spring Physics & Glass" : ReoItems(3) = "4. Auto-Layout & ScrollView"
ReoItems(4) = "5. Selection & Undo" : ReoItems(5) = "6. Tab, Return & Arrows" : ReoItems(6) = "7. Scrolls while dragging"
Global DisAlive1.b = #True, DisAlive2.b = #True
Global StarRating.f = 4.5
Global ComboTxt.String, ComboCaret.i = 0 : ComboTxt\s = "OpenGL 3.3"
Global ValField.String, ValCaret.i = 0 : ValField\s = "Short"
Global PassField.String, PassCaret.i = 0 : PassField\s = "s3cr3t!"
Global PassObscure.b = #True
Global AppBarFlat.i = 0
Global HudMirror.i = 0
Global SwTileWifi.i = 1
Global SpringPop.b = #False

Procedure CreateProceduralAvatarTex()
  Protected *buf = AllocateMemory(64 * 64 * 4)
  Protected x.i, y.i, *p.Ascii
  If Not *buf : ProcedureReturn : EndIf
  *p = *buf
  For y = 0 To 63
    For x = 0 To 63
      Protected fx.f = x / 63.0, fy.f = y / 63.0
      Protected dx.f = fx - 0.5, dy.f = fy - 0.5
      Protected ring.f = 0.5 + 0.5 * Sin(Sqr(dx * dx + dy * dy) * 18.0)
      *p\a = Int((0.20 + 0.65 * fx) * 255) : *p + 1
      *p\a = Int((0.35 + 0.55 * fy) * 255) : *p + 1
      *p\a = Int((0.55 + 0.40 * ring) * 255) : *p + 1
      *p\a = 255 : *p + 1
    Next
  Next
  glGenTextures_(1, @AvatarTex)
  glBindTexture_(#GL_TEXTURE_2D, AvatarTex)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MIN_FILTER, #GL_LINEAR)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MAG_FILTER, #GL_LINEAR)
  glTexImage2D_(#GL_TEXTURE_2D, 0, #GL_RGBA, 64, 64, 0, #GL_RGBA, #GL_UNSIGNED_BYTE, *buf)
  FreeMemory(*buf)
EndProcedure

Procedure ApplyTheme()
  If DarkMode = LastDark And SeedChoice = LastSeed And Not UseCustomSeed : ProcedureReturn : EndIf
  LastDark = DarkMode : LastSeed = SeedChoice
  If UseCustomSeed
    NeonF_ThemeFromSeed(CustomSeedR, CustomSeedG, CustomSeedB, Bool(DarkMode))
    UseCustomSeed = #False
  Else
    Select SeedChoice
      Case 0 : NeonF_ThemeFromSeed(0.24, 0.62, 0.94, Bool(DarkMode))
      Case 1 : NeonF_ThemeFromSeed(0.18, 0.72, 0.48, Bool(DarkMode))
      Case 2 : NeonF_ThemeFromSeed(0.56, 0.36, 0.92, Bool(DarkMode))
      Case 3 : NeonF_ThemeFromSeed(0.92, 0.38, 0.34, Bool(DarkMode))
      Case 4 : NeonF_ThemeFromSeed(0.92, 0.66, 0.18, Bool(DarkMode))
    EndSelect
  EndIf
EndProcedure

Procedure DrawControlsScreen(ox.f, oy.f)
  Protected *T.NeonFTheme = @NeonF_Theme
  Protected closed.i

  ; Left column
  NeonF_Card(ox, oy, 376, 306, "Buttons, Ripples & Tooltips", #NEONF_CARD_ELEVATED, 2.0, SliderRad)
  If NeonF_Button(ox + 18, oy + 58, 162, 38, "Filled Button", #NEONF_BTN_FILLED) : StatusMsg = "Clicked Filled" : EndIf
  NeonF_Tooltip("tt_fill", ox + 18, oy + 58, 162, 38, "Primary filled pill with ripple")
  If NeonF_Button(ox + 194, oy + 58, 162, 38, "Tonal Button", #NEONF_BTN_TONAL) : StatusMsg = "Clicked Tonal" : EndIf
  If NeonF_Button(ox + 18, oy + 108, 162, 38, "Outlined", #NEONF_BTN_OUTLINED) : StatusMsg = "Clicked Outlined" : EndIf
  If NeonF_Button(ox + 194, oy + 108, 162, 38, "Elevated", #NEONF_BTN_ELEVATED) : StatusMsg = "Clicked Elevated" : EndIf
  If NeonF_Button(ox + 18, oy + 158, 162, 38, "Text Action", #NEONF_BTN_TEXT) : StatusMsg = "Clicked Text" : EndIf
  NeonF_Button(ox + 194, oy + 158, 162, 38, "Disabled", #NEONF_BTN_FILLED, #False)

  If NeonF_IconButton(ox + 18, oy + 220, 42, #NEONF_ICON_STAR, IconToggled, #NEONF_BTN_FILLED) : IconToggled ! 1 : EndIf
  NeonF_Tooltip("tt_star", ox + 18, oy + 220, 42, 42, "Toggle favorite")
  If NeonF_IconButton(ox + 70, oy + 220, 42, #NEONF_ICON_HEART, #False, #NEONF_BTN_TONAL) : NeonF_SnackBarShow("Added to favorites", "UNDO", 3.0) : EndIf
  If NeonF_IconButton(ox + 122, oy + 220, 42, #NEONF_ICON_DOWNLOAD, #False, #NEONF_BTN_OUTLINED) : StatusMsg = "Download clicked" : EndIf
  If NeonF_FAB(ox + 186, oy + 216, 48, #NEONF_ICON_PLUS, "Create") : NeonF_SnackBarShow("Created new item", "VIEW", 3.0, #NEONF_BADGE_SUCCESS) : EndIf

  ; Bottom-left
  NeonF_Card(ox, oy + 320, 376, 266, "Chips, Segmented & SpinBox", #NEONF_CARD_FILLED, 0.0, SliderRad)
  If NeonF_Chip(101, ox + 18, oy + 378, "Curves", ChipA) : ChipA ! 1 : EndIf
  If NeonF_Chip(102, ox + 114, oy + 378, "Shadows", ChipB) : ChipB ! 1 : EndIf
  If ChipCAlive
    If NeonF_Chip(103, ox + 220, oy + 378, "Closable", ChipC, #True, @closed) : ChipC ! 1 : EndIf
    If closed : ChipCAlive = #False : EndIf
  Else
    If NeonF_Button(ox + 220, oy + 378, 100, 32, "Restore", #NEONF_BTN_TEXT) : ChipCAlive = #True : EndIf
  EndIf
  SegMode = NeonF_Segmented(104, ox + 18, oy + 424, 340, 36, "Compact|Standard|Spacious", SegMode)
  If NeonF_SpinBox(105, ox + 18, oy + 492, 160, 38, @SpinCount, 0, 100, 1, 0, "Quantity")
    StatusMsg = "SpinBox = " + StrF(SpinCount, 0)
  EndIf
  NeonF_Badge(ox + 196, oy + 500, "Live", #NEONF_BADGE_SUCCESS)
  NeonF_Badge(ox + 252, oy + 500, "Warn", #NEONF_BADGE_WARNING)
  NeonF_Badge(ox + 314, oy + 500, "Err", #NEONF_BADGE_ERROR)

  ; Middle column
  NeonF_Card(ox + 392, oy, 366, 586, "Switches, Checks & Seed Theme", #NEONF_CARD_ELEVATED, 2.0, SliderRad)
  NeonF_Switch(201, ox + 412, oy + 62, @DarkMode, "Dark Mode")
  NeonF_Switch(202, ox + 412, oy + 104, @SwNotify, "Smooth Animations")
  NeonF_Divider(ox + 412, oy + 150, 326)
  NeonF_Checkbox(204, ox + 412, oy + 164, @CbAuto, "Hardware SDF anti-aliasing")
  NeonF_Checkbox(205, ox + 412, oy + 200, @CbSync, "Sync theme seed live")
  NeonF_Divider(ox + 412, oy + 240, 326)
  Neon_Text(*Neon_FontBold, ox + 412, oy + 256, "Seed Palette", *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
  NeonF_Radio(206, ox + 412, oy + 286, 0, @SeedChoice, "Ocean Blue")
  NeonF_Radio(206, ox + 412, oy + 318, 1, @SeedChoice, "Emerald Mint")
  NeonF_Radio(206, ox + 412, oy + 350, 2, @SeedChoice, "Royal Violet")
  NeonF_Radio(206, ox + 412, oy + 382, 3, @SeedChoice, "Warm Coral")
  NeonF_Radio(206, ox + 412, oy + 414, 4, @SeedChoice, "Solar Amber")

  NeonF_RoundRect(ox + 412, oy + 462, 58, 32, 10, *T\PrimaryR, *T\PrimaryG, *T\PrimaryB)
  NeonF_RoundRect(ox + 478, oy + 462, 58, 32, 10, *T\PrimaryContR, *T\PrimaryContG, *T\PrimaryContB)
  NeonF_RoundRect(ox + 544, oy + 462, 58, 32, 10, *T\SecondaryContR, *T\SecondaryContG, *T\SecondaryContB)
  NeonF_RoundRect(ox + 610, oy + 462, 58, 32, 10, *T\TertiaryR, *T\TertiaryG, *T\TertiaryB)
  NeonF_RoundRect(ox + 676, oy + 462, 58, 32, 10, *T\SurfaceHighestR, *T\SurfaceHighestG, *T\SurfaceHighestB)

  ; Right column
  NeonF_Card(ox + 774, oy, 376, 586, "Sliders, Range & Progress", #NEONF_CARD_OUTLINED, 0.0, SliderRad)
  NeonF_Slider(301, ox + 794, oy + 62, 336, 46, @SliderProg, 0.0, 1.0, "Completion")
  NeonF_Slider(302, ox + 794, oy + 124, 336, 46, @SliderRad, 0.0, 28.0, "Card Corner Radius")
  NeonF_RangeSlider(303, ox + 794, oy + 186, 336, 46, @RangeLo, @RangeHi, 0.0, 100.0, "Threshold Range")

  NeonF_Divider(ox + 794, oy + 248, 336)
  Neon_Text(*Neon_FontSmall, ox + 794, oy + 264, "Determinate & Indeterminate Progress", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
  NeonF_LinearProgress(ox + 794, oy + 290, 336, 8, SliderProg)
  NeonF_LinearProgress(ox + 794, oy + 314, 336, 8, -1.0)

  NeonF_CircularProgress(ox + 876, oy + 410, 44, SliderProg, 9.0)
  Neon_TextCentre(*Neon_FontBold, ox + 832, 88, oy + 401, StrF(SliderProg * 100.0, 0) + "%", *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
  NeonF_CircularProgress(ox + 1036, oy + 410, 44, -1.0, 9.0)

  If NeonF_Button(ox + 794, oy + 486, 336, 40, "Open Modal Dialog", #NEONF_BTN_TONAL) : DialogVisible = #True : EndIf
  If NeonF_Button(ox + 794, oy + 534, 336, 38, "Open Bottom Sheet", #NEONF_BTN_OUTLINED) : SheetOpen = 1 : EndIf
EndProcedure

Procedure DrawFormsScreen(ox.f, oy.f)
  Protected *T.NeonFTheme = @NeonF_Theme
  Protected i.i

  ; Top search bar
  If NeonF_SearchBar(400, ox, oy, 540, 42, @SearchQ, "Search widgets (try: card, slider, table, picker)...", @SearchCaret,
                     "NeonF_Card|NeonF_Slider|NeonF_RangeSlider|NeonF_TableBegin|NeonF_DatePicker|NeonF_ColorPicker|NeonF_TimePicker|NeonF_BottomSheetBegin")
    StatusMsg = "Searched: " + SearchQ\s
  EndIf

  ; Left column: TextField, TextArea, Dropdown
  NeonF_Card(ox, oy + 56, 540, 344, "Inputs & Multi-line TextArea", #NEONF_CARD_ELEVATED, 2.0, SliderRad)
  NeonF_TextField(401, ox + 18, oy + 122, 244, 42, @NameField, "Project", "Enter title...", #NEONF_FIELD_OUTLINED, @NameCaret)
  NeonF_Dropdown(404, ox + 276, oy + 122, 246, 42, DropOptions, @DropSel, "Theme Preset")
  NeonF_TextArea(402, ox + 18, oy + 188, 504, 192, @NotesArea, "Multi-line Notes", "Write notes...", @NotesScroll)

  ; Bottom-left: Animated ExpansionTile accordions
  Protected expY.f = oy + 414
  If NeonF_ExpansionBegin(410, ox, expY, 540, "Expansion Tile 1 - Shader Details", @Exp1, "Click header to smoothly collapse/expand", 72.0)
    Neon_Text(*Neon_FontSmall, ox + 18, expY + 68, "Single GLSL 1.40 SDF shader handles rounded boxes, soft shadows,", *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
    Neon_Text(*Neon_FontSmall, ox + 18, expY + 88, "arcs, clipped ripples, circular avatars, and HSV color pickers.", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
  EndIf
  NeonF_ExpansionEnd()
  Protected expY2.f = expY + NeonF_ExpansionHeight(410) + 10.0
  If expY2 + 52 < oy + 586
    If NeonF_ExpansionBegin(411, ox, expY2, 540, "Expansion Tile 2 - Animation Timing", @Exp2, "", 56.0)
      Neon_Text(*Neon_FontSmall, ox + 18, expY2 + 60, "All easing uses DeltaTime; identical at 60 Hz and 240 Hz.", *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
    EndIf
    NeonF_ExpansionEnd()
  EndIf

  ; Right column: Sortable DataTable
  If NeonF_TableBegin(420, ox + 558, oy, 592, 586, "Widget|Category|Mode|Status", @SortCol, @SortAsc, @TblTop, 36.0, "1.5|1|1.3|0.8")
    StatusMsg = "Sorted table by col " + Str(SortCol) + " asc=" + Str(SortAsc)
  EndIf
  For i = 1 To 22
    Protected rowIdx.i = i : If SortAsc = 0 : rowIdx = 23 - i : EndIf
    Protected rCat.s = StringField("Nav|Overlay|Input|Picker|Data|Layout", (rowIdx % 6) + 1, "|")
    Protected rMode.s = StringField("SDF|Stencil+SDF|HSV-GPU|Immediate", (rowIdx % 4) + 1, "|")
    If NeonF_TableRow("Component #" + RSet(Str(rowIdx), 2, "0") + "|" + rCat + "|" + rMode + "|Ready", Bool(TblSel = rowIdx))
      TblSel = rowIdx : StatusMsg = "Selected table row #" + Str(rowIdx)
    EndIf
  Next
  NeonF_TableEnd()
EndProcedure

Procedure DrawPickersScreen(ox.f, oy.f)
  Protected *T.NeonFTheme = @NeonF_Theme

  ; DatePicker
  Neon_Text(*Neon_FontBold, ox + 6, oy, "Material DatePicker (" + Str(PickYear) + "-" + RSet(Str(PickMonth), 2, "0") + "-" + RSet(Str(PickDay), 2, "0") + ")",
            *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
  If NeonF_DatePicker(501, ox, oy + 28, 366, 360, @PickYear, @PickMonth, @PickDay)
    StatusMsg = "Picked date: " + Str(PickYear) + "-" + RSet(Str(PickMonth), 2, "0") + "-" + RSet(Str(PickDay), 2, "0")
  EndIf

  ; TimePicker
  Neon_Text(*Neon_FontBold, ox + 392, oy, "Material TimePicker (" + RSet(Str(PickHour), 2, "0") + ":" + RSet(Str(PickMin), 2, "0") + ")",
            *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
  If NeonF_TimePicker(502, ox + 386, oy + 28, 366, 360, @PickHour, @PickMin, Bool(Use24H))
    StatusMsg = "Picked time: " + RSet(Str(PickHour), 2, "0") + ":" + RSet(Str(PickMin), 2, "0")
  EndIf
  NeonF_Switch(503, ox + 386, oy + 408, @Use24H, "24-Hour Clock Mode")

  ; ColorPicker + live Apply as Seed Theme!
  Neon_Text(*Neon_FontBold, ox + 778, oy, "GPU HSV + Alpha ColorPicker", *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
  If NeonF_ColorPicker(504, ox + 772, oy + 28, 378, 360, @CpR, @CpG, @CpB, @CpA)
    StatusMsg = "Color updated"
  EndIf
  If NeonF_Button(ox + 772, oy + 404, 378, 42, "Apply Picked Color as App Seed Theme!", #NEONF_BTN_FILLED)
    CustomSeedR = CpR : CustomSeedG = CpG : CustomSeedB = CpB : UseCustomSeed = #True
    NeonF_SnackBarShow("Applied custom seed color to entire UI!", "OK", 3.0, #NEONF_BADGE_SUCCESS)
  EndIf
EndProcedure

Procedure DrawOverlaysScreen(ox.f, oy.f)
  Protected *T.NeonFTheme = @NeonF_Theme
  Protected dis.i = 0

  If BannerAlive
    If NeonF_Banner(ox, oy, 1150, 48, "Inline curved Material Banner: supports info, success, warning, and error roles.", #NEONF_BADGE_PRIMARY, "SHOW TOAST", @dis)
      NeonF_SnackBarShow("Banner action triggered a SnackBar!", "UNDO", 3.5)
    EndIf
    If dis : BannerAlive = #False : EndIf
  Else
    If NeonF_Button(ox, oy + 4, 180, 38, "Restore Banner", #NEONF_BTN_TONAL) : BannerAlive = #True : EndIf
  EndIf

  ; Stepper
  NeonF_Card(ox, oy + 62, 560, 128, "Multi-Step Wizard Stepper", #NEONF_CARD_ELEVATED, 1.5, SliderRad)
  ActiveStep = NeonF_Stepper(601, ox + 16, oy + 120, 528, 60, "Design|Build|Verify|Ship", ActiveStep)

  ; CircleAvatars
  NeonF_Card(ox + 576, oy + 62, 574, 128, "CircleAvatars (Texture, Initials, Status Dots)", #NEONF_CARD_ELEVATED, 1.5, SliderRad)
  NeonF_Avatar(ox + 626, oy + 148, 28, "", AvatarTex, #NEONF_BADGE_SUCCESS)
  NeonF_Avatar(ox + 706, oy + 148, 28, "NA", 0, #NEONF_BADGE_PRIMARY)
  NeonF_Avatar(ox + 786, oy + 148, 28, "UI", 0, #NEONF_BADGE_WARNING)
  NeonF_Avatar(ox + 866, oy + 148, 28, "GL", 0, #NEONF_BADGE_ERROR)
  Neon_Text(*Neon_FontSmall, ox + 920, oy + 132, "GPU circular texture", *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
  Neon_Text(*Neon_FontSmall, ox + 920, oy + 152, "clipping + monograms", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)

  ; Carousel
  NeonF_Carousel(602, ox, oy + 206, 560, 210,
                 "Analytic SDF Curves|Material 3 Tonal Themes|Zero Changes to Core UI",
                 "Crisp anti-aliased geometry at any DPI scale|Dark, Light, and ColorScheme.fromSeed|Coexists seamlessly with GlUIChrome",
                 @CarPage)

  ; Overlay launchers
  NeonF_Card(ox + 576, oy + 206, 574, 210, "Overlays & Notifications", #NEONF_CARD_OUTLINED, 0.0, SliderRad)
  If NeonF_Button(ox + 596, oy + 266, 256, 40, "Slide-in Navigation Drawer", #NEONF_BTN_FILLED) : DrawerOpen = 1 : EndIf
  If NeonF_Button(ox + 872, oy + 266, 256, 40, "Slide-up Bottom Sheet", #NEONF_BTN_TONAL) : SheetOpen = 1 : EndIf
  If NeonF_Button(ox + 596, oy + 320, 256, 40, "Show SnackBar Toast", #NEONF_BTN_OUTLINED)
    NeonF_SnackBarShow("Saved workspace snapshot", "UNDO", 3.5)
  EndIf
  If NeonF_Button(ox + 872, oy + 320, 256, 40, "Open Context Popup Menu", #NEONF_BTN_ELEVATED)
    NeonF_PopupOpen(900, ox + 872, oy + 366, 220)
  EndIf

  ; Bottom NavigationBar preview
  Neon_Text(*Neon_FontSmall, ox + 6, oy + 438, "Bottom NavigationBar Widget:", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
  BottomBarIdx = NeonF_NavBar(603, ox, oy + 462, 620, 68, "Home|Files|Favorites|Settings",
                              Str(#NEONF_ICON_HOME) + "|" + Str(#NEONF_ICON_FOLDER) + "|" + Str(#NEONF_ICON_STAR) + "|" + Str(#NEONF_ICON_SETTINGS),
                              BottomBarIdx)
EndProcedure

Procedure DrawCurvesScreen(ox.f, oy.f)
  Protected *T.NeonFTheme = @NeonF_Theme
  Protected i.i, ix.f, iy.f

  ; True rounded clipping + Elevation ladder
  NeonF_Card(ox, oy, 560, 256, "True Rounded Clipping & Elevation Shadows", #NEONF_CARD_FILLED, 0.0, SliderRad)
  For i = 0 To 3
    Protected bx.f = ox + 20 + i * 134
    NeonF_Shadow(bx, oy + 62, 118, 72, 16, i * 1.4)
    NeonF_RoundRect(bx, oy + 62, 118, 72, 16, *T\SurfaceLowR, *T\SurfaceLowG, *T\SurfaceLowB)
    Neon_TextCentre(*Neon_FontSmall, bx, 118, oy + 90, "Elev " + Str(i), *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
  Next

  ; ClipRound demo: diagonal gradient + circles clipped to a 28px rounded pill
  NeonF_ClipRoundBegin(ox + 20, oy + 154, 520, 82, 28)
  NeonF_RoundRectGrad(ox + 10, oy + 144, 540, 102, 0, *T\PrimaryR, *T\PrimaryG, *T\PrimaryB, 1.0,
                      *T\TertiaryR, *T\TertiaryG, *T\TertiaryB, 1.0, #True)
  NeonF_Circle(ox + 42, oy + 162, 42, 1.0, 1.0, 1.0, 0.25)
  NeonF_Circle(ox + 518, oy + 228, 48, 1.0, 1.0, 1.0, 0.22)
  Neon_Text(*Neon_FontBold, ox + 44, oy + 186, "Clipped cleanly via NeonF_ClipRoundBegin / End", *T\OnPrimaryR, *T\OnPrimaryG, *T\OnPrimaryB)
  NeonF_ClipRoundEnd()
  NeonF_RoundBorder(ox + 20, oy + 154, 520, 82, 28, 1.5, *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB, 0.25)

  ; All 42 SDF vector icons laid out with NeonF_LayoutWrap!
  NeonF_Card(ox, oy + 272, 560, 314, "42 Built-in SDF Icons (laid out with NeonF_LayoutWrap)", #NEONF_CARD_ELEVATED, 2.0, SliderRad)
  NeonF_LayoutWrap(ox + 16, oy + 328, 528, 250, 8, 8, 4)
  For i = 1 To 42
    NeonF_LayoutNext(36, 36, @ix, @iy)
    NeonF_Circle(ix + 18, iy + 18, 17, *T\SurfaceHighR, *T\SurfaceHighG, *T\SurfaceHighB)
    NeonF_Icon(i, ix + 18, iy + 18, 16, *T\PrimaryR, *T\PrimaryG, *T\PrimaryB)
  Next
  NeonF_LayoutEnd()

  ; Right column: Side-by-side coexistence with standard GlUIChrome
  NeonF_Card(ox + 576, oy, 574, 586, "Coexistence: Standard GlUIChrome + Curved GlUIFlutter", #NEONF_CARD_OUTLINED, 0.0, SliderRad)
  Neon_Panel(ox + 598, oy + 62, 256, 496, "Standard GlUIChrome", Neon_C_AccR, Neon_C_AccG, Neon_C_AccB)
  If Neon_Button(ox + 616, oy + 112, 220, 36, "Standard Button", #False) : StatusMsg = "Standard Neon_Button" : EndIf
  If Neon_Button(ox + 616, oy + 160, 220, 36, "Standard Lit", #True) : StatusMsg = "Standard lit button" : EndIf
  Neon_Text(*Neon_FontSmall, ox + 616, oy + 220, "Unchanged crisp square", Neon_C_DimR, Neon_C_DimG, Neon_C_DimB)
  Neon_Text(*Neon_FontSmall, ox + 616, oy + 240, "application chrome.", Neon_C_DimR, Neon_C_DimG, Neon_C_DimB)

  NeonF_Card(ox + 872, oy + 62, 256, 496, "Curved GlUIFlutter", #NEONF_CARD_ELEVATED, 3.0, 20.0)
  If NeonF_Button(ox + 890, oy + 124, 220, 40, "Curved Filled", #NEONF_BTN_FILLED) : StatusMsg = "Curved NeonF_Button" : EndIf
  If NeonF_Button(ox + 890, oy + 178, 220, 40, "Curved Tonal", #NEONF_BTN_TONAL) : StatusMsg = "Curved tonal button" : EndIf
  NeonF_RoundRect4(ox + 890, oy + 236, 220, 74, 28, 6, 28, 6, *T\PrimaryContR, *T\PrimaryContG, *T\PrimaryContB)
  Neon_TextCentre(*Neon_FontSmall, ox + 890, 220, oy + 266, "Leaf shape (28, 6, 28, 6)", *T\OnPrimaryContR, *T\OnPrimaryContG, *T\OnPrimaryContB)
EndProcedure

Procedure DrawProScreen(ox.f, oy.f)
  Protected *T.NeonFTheme = @NeonF_Theme
  Protected i.i, fromI.i, toI.i

  ; Top-left: Frosted Glass Backdrop Blur + Material 3 Typography + Spring Bounce
  NeonF_Card(ox, oy, 566, 260, "Frosted Glass Blur, M3 Typography & Spring", #NEONF_CARD_FILLED, 0.0, SliderRad)
  ; Colorful backdrop circles behind the glass card
  NeonF_ClipRoundBegin(ox + 16, oy + 58, 534, 186, 16)
  NeonF_RoundRectGrad(ox + 16, oy + 58, 534, 186, 16, *T\PrimaryR, *T\PrimaryG, *T\PrimaryB, 0.9,
                      *T\TertiaryR, *T\TertiaryG, *T\TertiaryB, 0.9, #True)
  NeonF_Circle(ox + 110, oy + 120, 68, 1.0, 0.35, 0.55, 0.9)
  NeonF_Circle(ox + 340, oy + 185, 76, 0.25, 0.92, 0.72, 0.9)
  NeonF_Circle(ox + 490, oy + 100, 56, 1.0, 0.85, 0.25, 0.9)

  Protected spOff.f = NeonF_Spring("gal_sp", Bool(SpringPop) * 26.0, 320.0, 14.0, 0.0)
  NeonF_GlassCard(ox + 28 + spOff, oy + 76, 286, 148, 20, 1.6, 0.32)
  NeonF_Text(#NEONF_TYPE_HEADLINE, ox + 46 + spOff, oy + 90, "Frosted Glass")
  NeonF_Text(#NEONF_TYPE_BODY, ox + 46 + spOff, oy + 124, "GPU backdrop blur + M3 type")
  If NeonF_Button(ox + 46 + spOff, oy + 162, 164, 38, "Spring Bounce!", #NEONF_BTN_FILLED, #True, -1, #NEONF_ICON_EXPAND)
    SpringPop ! 1 : StatusMsg = "Triggered harmonic spring!"
  EndIf

  ; Mini Windshield HUD card demonstrating NeonF_MirrorBegin/End + NeonF_TextMirrored
  NeonF_MirrorBegin(ox + 356, oy + 76, 178, 148, Bool(HudMirror), #False)
  NeonF_RoundRect(ox + 356, oy + 76, 178, 148, 18, 0.06, 0.09, 0.14, 0.92)
  NeonF_RoundBorder(ox + 356, oy + 76, 178, 148, 18, 1.4, *T\PrimaryR, *T\PrimaryG, *T\PrimaryB, 0.65)
  NeonF_Text(#NEONF_TYPE_DISPLAY, ox + 394, oy + 96, "65", 0.30, 0.96, 0.62)
  NeonF_Text(#NEONF_TYPE_LABEL, ox + 394, oy + 144, "MPH  HUD", *T\PrimaryR, *T\PrimaryG, *T\PrimaryB)
  NeonF_Text(#NEONF_TYPE_LABEL, ox + 374, oy + 186, StringField("Normal View|Windshield Mirror", HudMirror + 1, "|"), 0.85, 0.90, 0.96)
  NeonF_MirrorEnd()
  NeonF_ClipRoundEnd()

  ; Bottom-left: Resizable SplitView (TreeView | Transparent ScrollView with SwitchTiles & Buttons)
  NeonF_SplitView(700, ox, oy + 276, 566, 310, @SplitRatio, #False, 0.28, 0.72)

  NeonF_TreeBegin(701, NeonF_Split1X, NeonF_Split1Y, NeonF_Split1W, NeonF_Split1H, 30, @TreeTop, #NEONF_CARD_ELEVATED)
  If NeonF_TreeNode("src", 0, #True, @TreeExpA, Bool(TreeSel = 0), #NEONF_ICON_FOLDER) : TreeSel = 0 : EndIf
  If TreeExpA
    If NeonF_TreeNode("GlUIFlutter.pbi", 1, #False, 0, Bool(TreeSel = 1), #NEONF_ICON_FILE) : TreeSel = 1 : EndIf
    If NeonF_TreeNode("GlUIFlutterPro.pbi", 1, #False, 0, Bool(TreeSel = 2), #NEONF_ICON_FILE) : TreeSel = 2 : EndIf
  EndIf
  If NeonF_TreeNode("examples", 0, #True, @TreeExpB, Bool(TreeSel = 3), #NEONF_ICON_FOLDER) : TreeSel = 3 : EndIf
  If TreeExpB
    If NeonF_TreeNode("FlutterGallery.pb", 1, #False, 0, Bool(TreeSel = 4), #NEONF_ICON_PLAY) : TreeSel = 4 : EndIf
  EndIf
  NeonF_TreeEnd()

  ; Transparent ScrollView (DrawSurface = #False: zero card-inside-card border!)
  NeonF_ScrollViewBegin(702, NeonF_Split2X, NeonF_Split2Y, NeonF_Split2W, NeonF_Split2H, 520, @ScrollViewY, 0, #True, #False)
  Protected svY.f = NeonF_Split2Y + 4 - NeonF_ScrollOffsetY()
  Protected svW.f = NeonF_Split2W - 18
  NeonF_Text(#NEONF_TYPE_TITLE, NeonF_Split2X + 6, svY, "Transparent ScrollView")
  NeonF_SwitchTile(710, NeonF_Split2X + 2, svY + 32, svW, 50, "Flat Centered AppBar", @AppBarFlat, "Flush top bar (elevation 0)", #NEONF_ICON_TUNE, #True, #True)
  NeonF_SwitchTile(711, NeonF_Split2X + 2, svY + 88, svW, 50, "HUD Mirror Mode", @HudMirror, "Reflect Speed HUD card", #NEONF_ICON_GLOBE, #True, #True)
  NeonF_SwitchTile(712, NeonF_Split2X + 2, svY + 144, svW, 50, "Wi-Fi Telemetry", @SwTileWifi, "Auto-reconnect NTRIP", #NEONF_ICON_WIFI, #True, #True)
  If NeonF_Button(NeonF_Split2X + 4, svY + 204, 118, 36, "STOP", #NEONF_BTN_DANGER, #True, -1, #NEONF_ICON_POWER)
    NeonF_SnackBarShow("Danger button with Power icon!", "OK", 2.5, #NEONF_BADGE_ERROR)
  EndIf
  If NeonF_Button(NeonF_Split2X + 130, svY + 204, 118, 36, "COPY", #NEONF_BTN_OUTLINED, #True, -1, #NEONF_ICON_COPY)
    NeonF_SnackBarShow("Copied via Outlined icon button", "", 2.0)
  EndIf
  NeonF_Shimmer(NeonF_Split2X + 4, svY + 252, svW - 8, 16, 8)
  NeonF_Text(#NEONF_TYPE_LABEL, NeonF_Split2X + 6, svY + 280, "Star Rating: " + StrF(StarRating, 1))
  If NeonF_RatingBar(703, NeonF_Split2X + 6, svY + 300, 24, @StarRating, 5, #True)
    StatusMsg = "Rated " + StrF(StarRating, 1) + " / 5"
  EndIf
  Protected gx.f, gy.f, gw.f, gh.f
  NeonF_LayoutGrid(NeonF_Split2X + 4, svY + 340, svW - 8, 160, 2, 10, 10, 0, 48)
  For i = 1 To 4
    NeonF_LayoutGridNext(@gx, @gy, @gw, @gh)
    NeonF_RoundRect(gx, gy, gw, gh, 12, *T\SurfaceHighR, *T\SurfaceHighG, *T\SurfaceHighB)
    Neon_TextCentre(*Neon_FontSmall, gx, gw, gy + 16, "Grid #" + Str(i), *T\OnSurfaceR, *T\OnSurfaceG, *T\OnSurfaceB)
  Next
  NeonF_LayoutEnd()
  NeonF_ScrollViewEnd()

  ; Right column: Validated Field, Password ObscureText, ComboBox, ReorderableList & Swipe-to-Dismiss
  NeonF_Card(ox + 584, oy, 566, 210, "Validation, Password Masking & ComboBox", #NEONF_CARD_ELEVATED, 2.0, SliderRad)
  Protected errMsg.s = ""
  If Len(ValField\s) < 6 : errMsg = "Must be at least 6 characters" : EndIf
  NeonF_ValidatedField(704, ox + 602, oy + 62, 256, 40, @ValField, "Username", "Type 6+ chars", errMsg, "Looks good!", 16, #NEONF_FIELD_OUTLINED, @ValCaret)
  NeonF_ComboBox(705, ox + 876, oy + 62, 256, 40, @ComboTxt, "OpenGL 3.3|OpenGL 4.6|Vulkan 1.3|Software SDF|Hardware Tile", "Renderer", "Pick or type...", @ComboCaret)
  NeonF_TextField(709, ox + 602, oy + 138, 216, 40, @PassField, "NTRIP Password", "Password...", #NEONF_FIELD_OUTLINED, @PassCaret, #True, PassObscure)
  If NeonF_IconButton(ox + 824, oy + 140, 36, #NEONF_ICON_EYE, Bool(Not PassObscure), #NEONF_BTN_TONAL)
    PassObscure ! 1
  EndIf
  Neon_Text(*Neon_FontSmall, ox + 876, oy + 142, "Real value: " + PassField\s, *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)
  Neon_Text(*Neon_FontSmall, ox + 876, oy + 162, "Tab / Shift+Tab -> Focus Halo", *T\OnSurfaceVarR, *T\OnSurfaceVarG, *T\OnSurfaceVarB)

  ; Reorderable list
  NeonF_ReorderBegin(706, ox + 584, oy + 224, 566, 186, 42, 7)
  For i = 0 To 6
    If NeonF_ReorderItem(i, ReoItems(i), "", @fromI, @toI)
      Protected tmpS.s = ReoItems(fromI)
      ReoItems(fromI) = ReoItems(toI) : ReoItems(toI) = tmpS
      StatusMsg = "Reordered row " + Str(fromI + 1) + " -> " + Str(toI + 1)
    EndIf
  Next
  NeonF_ReorderEnd()

  ; Swipe-to-dismiss rows
  NeonF_Card(ox + 584, oy + 424, 566, 162, "Swipe-to-Dismiss Rows (drag left or right)", #NEONF_CARD_OUTLINED, 0.0, SliderRad)
  If DisAlive1
    If NeonF_DismissibleRow(707, ox + 602, oy + 478, 530, 44, "Notification #1 - Drag me sideways", "Release past 38% to dismiss", "DELETE")
      DisAlive1 = #False : NeonF_SnackBarShow("Dismissed Notification #1", "UNDO", 3.0)
    EndIf
  EndIf
  If DisAlive2
    If NeonF_DismissibleRow(708, ox + 602, oy + 530, 530, 44, "Notification #2 - Smooth spring return", "Short drag springs right back", "ARCHIVE", #NEONF_BADGE_SUCCESS)
      DisAlive2 = #False : NeonF_SnackBarShow("Archived Notification #2", "UNDO", 3.0, #NEONF_BADGE_SUCCESS)
    EndIf
  EndIf
  If Not DisAlive1 And Not DisAlive2
    If NeonF_Button(ox + 602, oy + 492, 180, 40, "Restore Rows", #NEONF_BTN_TONAL) : DisAlive1 = #True : DisAlive2 = #True : EndIf
  EndIf
EndProcedure

; --- Window setup ---
GL_HostPrepare()
Gadget = OpenGLWindow("Neon Arcade - Complete Flutter-Style UI Gallery", #FG_W, #FG_H,
                      #PB_Window_SystemMenu | #PB_Window_ScreenCentered | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget)
If Not Gadget : MessageRequester("FlutterGallery", "Could not open OpenGL window.") : End 1 : EndIf
Util_BaseWidth = #FG_W : Util_BaseHeight = #FG_H
UI_UseCRT = #False
GL_HandleResize(Gadget)

If Not Neon_UseFaceSet(#NEON_FACES_OPEN, FontDir)
  Neon_UseFaceSet(#NEON_FACES_WINDOWS)
EndIf
Neon_ChromeFonts(1.0)
NeonF_FontsInit(1.0)
NeonF_ThemeDark()
NeonF_Init()
CreateProceduralAvatarTex()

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
  NeonF_KeyboardNav(dt)

  ; Top Material AppBar (floating rounded OR flush flat + centered title)
  Define leadClick.i = 0, barAct.i = 0
  If AppBarFlat
    barAct = NeonF_AppBar(0, 0, #FG_W, 54, "NeonF Complete Flutter-Style Gallery",
                          #NEONF_ICON_MENU, @leadClick, StatusMsg,
                          #NEONF_ICON_EYE, #NEONF_ICON_REFRESH, #NEONF_ICON_MORE_VERT, #True, #True)
  Else
    barAct = NeonF_AppBar(16, 12, 1248, 52, "NeonF Complete Flutter-Style Gallery",
                          #NEONF_ICON_MENU, @leadClick, StatusMsg,
                          #NEONF_ICON_EYE, #NEONF_ICON_REFRESH, #NEONF_ICON_MORE_VERT)
  EndIf
  If leadClick : DrawerOpen = 1 : EndIf
  If barAct = 1 : DarkMode ! 1 : EndIf
  If barAct = 2 : NeonF_SnackBarShow("Refreshed live preview", "UNDO", 3.0) : EndIf
  If barAct = 3 : NeonF_PopupOpen(900, 1044, 68, 220) : EndIf

  ; Left NavigationRail
  ActiveScreen = NeonF_NavRail(1, 16, 76, 86, 628, "Controls|Forms|Pickers|Overlays|Curves|Pro+Glass",
                               Str(#NEONF_ICON_SETTINGS) + "|" + Str(#NEONF_ICON_FILE) + "|" +
                               Str(#NEONF_ICON_STAR) + "|" + Str(#NEONF_ICON_HOME) + "|" + Str(#NEONF_ICON_EYE) + "|" + Str(#NEONF_ICON_PLAY),
                               ActiveScreen, #False)

  Select ActiveScreen
    Case 0 : DrawControlsScreen(114, 76)
    Case 1 : DrawFormsScreen(114, 76)
    Case 2 : DrawPickersScreen(114, 76)
    Case 3 : DrawOverlaysScreen(114, 76)
    Case 4 : DrawCurvesScreen(114, 76)
    Case 5 : DrawProScreen(114, 76)
  EndSelect

  ; Slide-in NavigationDrawer
  If NeonF_DrawerBegin(910, @DrawerOpen, 290, "NeonF Gallery", "Material 3 Curved Kit")
    NeonF_DrawerSection("SCREENS")
    If NeonF_DrawerItem("Controls & Theme", #NEONF_ICON_SETTINGS, Bool(ActiveScreen = 0)) : ActiveScreen = 0 : DrawerOpen = 0 : EndIf
    If NeonF_DrawerItem("Forms & DataTable", #NEONF_ICON_FILE, Bool(ActiveScreen = 1)) : ActiveScreen = 1 : DrawerOpen = 0 : EndIf
    If NeonF_DrawerItem("Date / Time / Color", #NEONF_ICON_STAR, Bool(ActiveScreen = 2)) : ActiveScreen = 2 : DrawerOpen = 0 : EndIf
    If NeonF_DrawerItem("Nav & Overlays", #NEONF_ICON_HOME, Bool(ActiveScreen = 3)) : ActiveScreen = 3 : DrawerOpen = 0 : EndIf
    If NeonF_DrawerItem("Curves & 42 Icons", #NEONF_ICON_EYE, Bool(ActiveScreen = 4)) : ActiveScreen = 4 : DrawerOpen = 0 : EndIf
    If NeonF_DrawerItem("Pro, Glass & Scroll", #NEONF_ICON_PLAY, Bool(ActiveScreen = 5), "NEW") : ActiveScreen = 5 : DrawerOpen = 0 : EndIf
    NeonF_DrawerSection("APPEARANCE")
    If NeonF_DrawerItem(StringField("Switch to Dark|Switch to Light", DarkMode + 1, "|"), #NEONF_ICON_REFRESH)
      DarkMode ! 1 : DrawerOpen = 0
    EndIf
    NeonF_DrawerEnd()
  EndIf

  ; Slide-up BottomSheet
  If NeonF_BottomSheetBegin(920, @SheetOpen, 220, "Material Bottom Sheet", #True)
    Neon_Text(*Neon_FontUI, NeonF_SheetX + 24, NeonF_SheetY + 64,
              "Slides smoothly from the bottom edge with a pill handle and modal scrim.",
              NeonF_Theme\OnSurfaceR, NeonF_Theme\OnSurfaceG, NeonF_Theme\OnSurfaceB)
    If NeonF_Button(NeonF_SheetX + 24, NeonF_SheetY + 124, 180, 40, "Trigger SnackBar", #NEONF_BTN_TONAL)
      NeonF_SnackBarShow("Action from Bottom Sheet!", "OK", 3.0, #NEONF_BADGE_SUCCESS)
      SheetOpen = 0
    EndIf
    If NeonF_Button(NeonF_SheetX + NeonF_SheetW - 130, NeonF_SheetY + 124, 106, 40, "Dismiss", #NEONF_BTN_FILLED)
      SheetOpen = 0
    EndIf
    NeonF_BottomSheetEnd()
  EndIf

  ; Modal Dialog
  If DialogVisible
    NeonF_DialogBegin(500, "Material Modal Dialog", 440, 210, "Scrim blocks underlying controls while open.")
    If NeonF_Button(NeonF_DialogX + NeonF_DialogW - 224, NeonF_DialogY + NeonF_DialogH - 56, 92, 38, "Cancel", #NEONF_BTN_TEXT)
      DialogVisible = #False
    EndIf
    If NeonF_Button(NeonF_DialogX + NeonF_DialogW - 120, NeonF_DialogY + NeonF_DialogH - 56, 96, 38, "Confirm", #NEONF_BTN_FILLED)
      DialogVisible = #False : NeonF_SnackBarShow("Dialog confirmed", "", 2.5, #NEONF_BADGE_SUCCESS)
    EndIf
    NeonF_DialogEnd()
  EndIf

  ; Overflow / Context PopupMenu
  If NeonF_PopupBegin(900)
    If NeonF_PopupItem("Toggle Dark / Light", #NEONF_ICON_EYE, "Ctrl+D", Bool(DarkMode)) : DarkMode ! 1 : EndIf
    If NeonF_PopupItem("Open Bottom Sheet", #NEONF_ICON_UPLOAD) : SheetOpen = 1 : EndIf
    If NeonF_PopupItem("Open Modal Dialog", #NEONF_ICON_INFO) : DialogVisible = #True : EndIf
    NeonF_PopupSeparator()
    If NeonF_PopupItem("Quit Gallery", #NEONF_ICON_CLOSE, "Alt+F4") : Quit = #True : EndIf
    NeonF_PopupEnd()
  EndIf

  If NeonF_SnackBarAction()
    StatusMsg = "SnackBar action button clicked!"
  EndIf

  NeonF_OverlayEnd()
  Neon_ChromeEndFrame()
  SetGadgetAttribute(Gadget, #PB_OpenGL_FlipBuffers, #True)
  Delay(4)
Until Quit

If AvatarTex : glDeleteTextures_(1, @AvatarTex) : EndIf
NeonF_Shutdown()
End

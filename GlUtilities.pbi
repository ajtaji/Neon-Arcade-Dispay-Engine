; ============================================================================
; DOT GOBBLER DELUXE ENGINE - CORE UTILITIES (V3)
; ============================================================================
; 
; --- ENGINE PHILOSOPHY & PIPELINE ---
; This framework decouples the "Game Resolution" from the "Window Resolution".
; 
; 1. VIRTUAL CANVAS (The FBO):
;    All game logic and drawing functions operate on a fixed internal resolution 
;    (Util_BaseWidth x Util_BaseHeight). The engine draws everything to an 
;    invisible texture in RAM (the FBO) first.
;
; 2. THE CAMERA:
;    The engine features a built-in 2D Camera (GL_CameraX, GL_CameraY, GL_CameraZoom).
;    Game world entities are automatically shifted by the camera. UI elements 
;    (Text, HUD) should use 'IgnoreCamera = #True' so they stick to the screen.
;
; 3. THE FINAL STAMP (Letterboxing & CRT):
;    Once the FBO is completely drawn, the engine slaps that texture onto the 
;    physical window. GL_HandleResize() automatically calculates the black 
;    letterbox bars to preserve the aspect ratio, no matter how the user 
;    stretches or maximizes the window.
;
; --- STANDARD MAIN LOOP PIPELINE ---
;   glBindFramebuffer(#GL_FRAMEBUFFER, Util_FBO)
;   glViewport_(0, 0, Util_BaseWidth, Util_BaseHeight)
;   ... DrawGame() ...
;   glBindFramebuffer(#GL_FRAMEBUFFER, 0)
;   glViewport_(GL_ViewportX, GL_ViewportY, GL_ViewportW, GL_ViewportH)
;   DrawRetroCRT() OR DrawPassthrough()
;
; ============================================================================
; HiDPI: THE FIVE THINGS, AND WHAT GOES WRONG IF YOU MISS ONE
; ============================================================================
; Written down here because it has now been solved twice from scratch -
; once in DotGobblerDeluxe.pb and again in ArduinoBasic/AvrEmuDebugger.pb -
; and every failure mode looks like a LAYOUT bug rather than a scaling one,
; so the search starts in the wrong place.
;
; 1. BUILD WITH /DPIAWARE  (IDE: "DPI aware"; CLI: pbcompiler ... /DPIAWARE)
;    Without it Windows scales the whole window by the desktop factor. A
;    1600x950 layout becomes 2000x1187 at 125%, overflows the monitor, and
;    the right-hand edge is silently cut off. Do NOT reach for
;    SetProcessDPIAware() from user32 instead: it is a Windows-only API
;    call in a codebase that also builds for Linux, and the flag already
;    does the job on both.
;
; 2. LINUX: SHIELD AND SCALE, BEFORE ANY INCLUDE
;      CompilerIf #PB_Compiler_OS = #PB_OS_Linux
;        SetEnvironmentVariable("GDK_BACKEND", "x11")
;        ImportC "" : gtk_widget_get_scale_factor(*widget) : EndImport
;      CompilerEndIf
;    then after the window exists:
;      Linux_DPIScale = gtk_widget_get_scale_factor(GadgetID(GLGadget))
;    GL_HandleResize() and MapPhysicalToVirtual() both read Linux_DPIScale;
;    leave it at its default and the viewport and the mouse disagree with
;    each other on any scaled desktop.
;
; 3. NEVER OPEN A WINDOW BIGGER THAN THE DESKTOP
;      ExamineDesktops() : TrueW = DesktopWidth(0) : TrueH = DesktopHeight(0)
;    and clamp the requested size to it, preserving aspect. A window larger
;    than the screen cannot be dragged back into view.
;
; 4. SET Util_BaseWidth/Height TO THE AUTHORED RESOLUTION
;    OpenGLWindow() sets them to the size it CREATED, which is only the
;    authored size by luck. Set them explicitly to the resolution the
;    layout was designed at, then call GL_HandleResize() once at startup
;    and again on #PB_Event_SizeWindow. That is what makes the letterbox
;    maths correct at every window size.
;
; 5. FONTS ARE SIZED IN CANVAS PIXELS, NOT POINTS
;    The one that bites hardest. In a DPI-aware app PureBasic scales font
;    point sizes by the desktop factor, but CreateGLFont() bakes its atlas
;    for a canvas that is a FIXED number of texels. Ask for 14 on a 200%
;    display and you get ~28 texels - every column then overlaps the one
;    beside it, and it reads as a layout mistake. Divide the request by the
;    same factor to cancel it:
;
;      Procedure.i VFontSize(CanvasPixels.i)
;        Protected sc.f = 1.0
;        CompilerIf #PB_Compiler_OS = #PB_OS_Windows
;          sc = DesktopResolutionX()
;        CompilerElse
;          sc = Linux_DPIScale
;        CompilerEndIf
;        If sc <= 0.0 : sc = 1.0 : EndIf
;        ProcedureReturn Round(CanvasPixels / sc, #PB_Round_Nearest)
;      EndProcedure
;
; AND FOR INPUT: put every mouse coordinate through MapPhysicalToVirtual()
; (GlUI.pbi) before hit-testing it. It undoes the letterbox offset, the
; scale, and - when UI_UseCRT is set - the barrel warp, so the click lands
; where the user seems to be pointing rather than where the pixel is.
;
; 6. Util_BaseWidth/Height, Util_WinWidth/Height AND GL_Viewport* ARE THREE
;    DIFFERENT UNITS. Util_Base* is the CANVAS (whatever units the layout is
;    written in), GL_Viewport* is the drawable in PHYSICAL pixels, and
;    Util_Win* is the window in LOGICAL/toolkit units - the units OpenWindow
;    took. Neon_PhysWinHeight() does DesktopScaledY(Util_WinHeight), so it
;    converts logical -> physical itself; store physical pixels in Util_Win*
;    and Neon_ScissorSet() scales twice and puts every scissor rectangle
;    off-screen. Nothing errors - anything drawn inside a scissor simply
;    disappears, so a tab strip keeps its background and loses its tabs.
;    The full application-hosting checklist is at the top of GlUIChrome.pbi.
; ============================================================================

XIncludeFile "opengl_constants.pbi"
XIncludeFile "opengl_extensions.pbi" 
XIncludeFile "opengl_prototypes.pbi" 
XIncludeFile "opengl_features.pbi"

Declare GL_HandleResize(GadgetID.i)

; ============================================================================
; THE GLYPH CACHE
; ============================================================================
; WHAT THIS REPLACED, AND WHY IT HAD TO GO.
;
; CreateGLFont used to bake exactly glyphs 32..126 into one fixed 1024x1024
; atlas, and DrawGLText carried
;
;     If Ascii >= 32 And Ascii <= 126
;
; with no Else. Anything outside that range - a smart quote pasted from a
; web page, an accented name, a degree sign, a box-drawing character, any
; CJK at all - was DROPPED. No error, no box, no gap: the character simply
; was not there, and the text either side closed up over the hole.
;
; GetGLTextWidth had the same range test, so a measured width agreed with a
; wrong picture and every alignment computed from it was confidently wrong.
; That is a SILENT WRONG ANSWER, which is the one failure class this project
; refuses outright. A read-only view of ASCII source survives it. An editor
; cannot.
;
; ----------------------------------------------------------------------------
; HOW IT WORKS NOW
; ----------------------------------------------------------------------------
; Glyphs are rasterised ON FIRST USE and kept in atlas PAGES.
;
;   * Lookup is a two-level table over the whole Unicode range: block =
;     cp >> 8 picks a 256-entry array, cp & 255 indexes it. Two loads and an
;     index - no map, no hashing, no search. The blocks are allocated only
;     when something in them is actually asked for, so a session that only
;     ever draws ASCII allocates exactly one block.
;
;   * PAGE 0 IS PINNED and carries the eager ASCII bake, exactly as before.
;     The common case is therefore resident before the first frame and can
;     never be evicted by a flood of rare glyphs. That is the whole reason
;     the fast path is not slower than it was.
;
;   * Pages beyond the first are allocated on demand up to a budget and then
;     recycled LRU. Eviction is BY PAGE, not by glyph: a shelf-packed atlas
;     cannot free an interior rectangle without fragmenting, and the honest
;     answer to "this page is full" is to clear the whole thing. Every glyph
;     records the page GENERATION it was minted under, so the glyphs that
;     lived on a recycled page are invalidated by a single counter bump
;     rather than by walking the table. A stale UV can therefore never be
;     drawn - the generation check fails first and the glyph is re-rasterised.
;
;   * A glyph the font cannot draw gets TOFU: a hollow box, visible, in the
;     text, where the character is. The test is not a guess about coverage,
;     it is direct - rasterise it and look at the bitmap. If nothing was
;     drawn, and the codepoint is not one that is LEGITIMATELY blank (space,
;     NBSP, the U+2000 space family, ZWSP...), it is a missing glyph and it
;     gets a box. Invisible is precisely the failure being removed here, so
;     "draw nothing" is never an outcome.
;
; ----------------------------------------------------------------------------
; ONE COORDINATE CONVENTION, NOT TWO
; ----------------------------------------------------------------------------
; The old bake uploaded a whole PureBasic image with glTexImage2D and then
; carried a CompilerIf that flipped V on Windows and not on Linux, because
; the Windows drawing buffer is bottom-up. Every glyph now goes through one
; packer that copies rows through DrawingBufferPitch() - which is negative on
; a bottom-up buffer, and walking it is the only thing that makes the row
; order a known quantity rather than a platform accident. The atlas is
; top-down on both systems and there is no V flip anywhere. One convention
; is one thing to get wrong instead of two.
; ============================================================================

#GLF_PAGE_W    = 1024
#GLF_PAGE_H    = 1024
#GLF_MAX_PAGES = 8              ; 8 MB of atlas at worst, and only if used
#GLF_PAD       = 2              ; texels between glyphs, as before
#GLF_BLOCKS    = 4352           ; 0x110000 / 256 - the whole Unicode range

; Glyph states. #GLF_BLANK exists so a space is not mistaken for a missing
; glyph: both rasterise to nothing, and only one of them is a fault.
#GLF_EMPTY    = 0               ; never asked for
#GLF_RESIDENT = 1               ; in the atlas, UVs good for this generation
#GLF_BLANK    = 2               ; legitimately empty - advance, draw nothing
#GLF_TOFU     = 3               ; could not be rasterised - draws the box

Structure GLGlyph
  u1.f : v1.f
  u2.f : v2.f
  Width.f
  Height.f
  Advance.f
  Page.l            ; which atlas page u1..v2 refer to
  Gen.l             ; the generation of that page when these UVs were minted
  State.l           ; #GLF_EMPTY / #GLF_RESIDENT / #GLF_BLANK / #GLF_TOFU
  Spare.l
EndStructure

Structure GLFontPage
  TextureID.l
  Gen.l             ; bumped on every recycle; invalidates every glyph on it
  ShelfX.l
  ShelfY.l
  ShelfH.l
  Live.l            ; glyphs currently packed here (diagnostics only)
  LastUse.q         ; LRU stamp, touched when the page is bound for a draw
  Pinned.b          ; page 0: holds the ASCII bake, never recycled
EndStructure

Structure GLFont
  ; TextureID STAYS THE FIRST FIELD and still means "the texture the ASCII
  ; lives on". Anything that reached in and read it before still reads the
  ; same thing.
  TextureID.l
  BaseSize.i
  LineHeight.f

  ; --- everything below is new; no existing caller reads any of it --------
  FontName.s
  Style.i
  PBFont.i          ; kept LOADED now: the rasteriser needs it after startup
  Ascent.f

  FixedAdvance.f    ; > 0.0 = every glyph advances by exactly this many px
  MeasuredAdvance.f ; what the face actually measures, unrounded, always set
  SnapToPixel.b     ; round each glyph's x to a whole pixel before drawing
  ShowControls.b    ; draw C0/C1 controls as tofu instead of skipping them

  PageBudget.i
  PageCount.i
  Pages.GLFontPage[#GLF_MAX_PAGES]

  Tofu.GLGlyph
  TofuReady.b

  Misses.i          ; glyphs rasterised since creation
  Evictions.i       ; pages recycled since creation

  Block.i[#GLF_BLOCKS]

  PointSize.i       ; as asked for: BaseSize may be set to 0 to have letters stand at their bare width
  EastFont.i[4]     ; the faces for Han, Hangul, kana, Arabic and Hebrew this one has not (Windows); -1 = there is none
  EastShift.i[4]    ; and how much lower they stand to share its baseline
EndStructure

; --- Global State ---
Global Util_WinWidth.f, Util_WinHeight.f
Global Util_BaseWidth.f, Util_BaseHeight.f 

Global Util_TextShader.l, Util_TextVAO.l, Util_TextVBO.l
Global Util_TextLoc_Tex.l, Util_TextLoc_Color.l

; ----------------------------------------------------------------------------
; INSTRUMENTATION. Three integer increments per draw call, always on.
;
; It is here because the question "how many draw calls is this screen?" was
; asked and could not be answered - the only way to find out was to guess
; from the source. A counter that is always compiled in is the difference
; between a measurement and an estimate, and it costs less than the call it
; is counting. Read them with GL_StatsReset() / GL_StatsDrawCalls().
; ----------------------------------------------------------------------------
Global GL_StatDrawCalls.q       ; EVERY glDrawArrays this engine issues
Global GL_StatTextDraws.q       ; ...of which are text batches
Global GL_StatTextCalls.q       ; DrawGLText calls made by the host
Global GL_StatGlyphs.q          ; glyph quads emitted
Global GL_StatBufferUploads.q   ; glBufferSubData calls

; The LRU clock. Bumped when a page is bound for drawing, not per glyph.
Global GLF_Clock.q

; The one staging buffer DrawGLText builds its quads in. See the note there.
Global GLF_QuadBuf.i

Global Util_ShapeShader.l, Util_ShapeVAO.l, Util_ShapeVBO.l
Global Util_ShapeLoc_Color.l

; --- FBO & CRT State ---
Prototype.i glGenFramebuffers_Type(n.l, *framebuffers)
Prototype.i glBindFramebuffer_Type(target.l, framebuffer.l)
Prototype.i glFramebufferTexture2D_Type(target.l, attachment.l, textarget.l, texture.l, level.l)
Prototype.i glCheckFramebufferStatus_Type(target.l)

Global glGenFramebuffers.glGenFramebuffers_Type
Global glBindFramebuffer.glBindFramebuffer_Type
Global glFramebufferTexture2D.glFramebufferTexture2D_Type
Global glCheckFramebufferStatus.glCheckFramebufferStatus_Type

Global Util_FBO.l, Util_FBOTex.l
Global Util_PostShader.l, Util_PostVAO.l, Util_PostVBO.l
Global Util_PostLoc_Tex.l, Util_PostLoc_Time.l
Global Util_PassShader.l

;2D Camera State
Global GL_CameraX.f = 0.0
Global GL_CameraY.f = 0.0
Global GL_CameraZoom.f = 1.0

; Window State Variables for Fullscreen Toggle
Global Util_OrigX.i, Util_OrigY.i, Util_OrigW.i, Util_OrigH.i
Global Util_OrigStyle.i
Global Util_IsFullscreen.b = #False
Global Util_MainWindowID.i
Global Util_MainGadgetID.i
Global Linux_DPIScale.d = 1.0 
Global GL_ViewportX.i = 0 
Global GL_ViewportY.i = 0
Global GL_ViewportW.i = 0
Global GL_ViewportH.i = 0

; ============================================================================
; TWO KINDS OF PROGRAM SHARE THIS ENGINE, AND THEY WANT OPPOSITE THINGS
; ============================================================================
; A GAME is authored at a fixed resolution and letterboxed: making the window
; bigger makes everything BIGGER, aspect is preserved, black bars appear.
;
; AN APPLICATION is not authored at a resolution at all. Making its window
; bigger must show MORE, not larger - and its text must be RE-RASTERISED at
; the new size rather than magnified, because a scaled glyph is a soft glyph
; and an editor full of soft glyphs is unusable. Ron, on the wave-1 IDE:
; "they are resizing the entire fbo like its a game, the ide is text and
; buttons. should act like an os."
;
; So the mode is EXPLICIT, and it defaults to the one that already shipped.
; Nothing that does not ask for #GL_VIEWPORT_NATIVE can be affected by it.
;
;   #GL_VIEWPORT_LETTERBOX (default) - unchanged. Util_BaseWidth/Height are
;       the authored canvas; GL_Viewport* is the aspect-correct rectangle the
;       canvas is stamped into.
;   #GL_VIEWPORT_NATIVE - canvas units ARE physical pixels. Util_BaseWidth/
;       Height follow the client area, the viewport is the whole client area
;       with no bars, and MapPhysicalToVirtual's scale falls out as 1.0
;       because it already derives the scale from these same globals.
;   #GL_VIEWPORT_STRETCH - a fixed authored application canvas fills the whole
;       client area. X and Y may scale independently. This is for dense fixed
;       dashboards such as the emulator, where hiding a control or reserving
;       dead bands is worse than a small aspect adjustment. Mouse mapping uses
;       those same independent scales, so hit testing remains exact.
;
; In NATIVE mode the HOST owns font sizing: nothing scales for it any more, so
; it must ask for a font in PIXELS (CreateGLFontPx) and re-ask when the DPI or
; the user's size preference changes. GLFontFor()/GLFontsPurgeUnused() below
; exist so that doing so does not leak an atlas per DPI change.
; ============================================================================
#GL_VIEWPORT_LETTERBOX = 0
#GL_VIEWPORT_NATIVE    = 1
#GL_VIEWPORT_STRETCH   = 2
Global GL_ViewportMode.i = #GL_VIEWPORT_LETTERBOX

; ============================================================================
; MULTIPLE OPENGL WINDOWS
; ============================================================================
; OpenGLWindow originally exposed one process-wide set of window, viewport and
; GPU-object globals. That is convenient for a one-window game, but it means a
; second OpenGLGadget replaces the shader/VAO/FBO names belonging to the first
; context. GLWindowContext keeps that legacy API intact while making ownership
; explicit: a host captures after constructing a window, then activates that
; context before handling its input, resize or draw work.
Structure GLWindowContext
  WindowID.i : GadgetID.i
  WinWidth.f : WinHeight.f : BaseWidth.f : BaseHeight.f
  TextShader.l : TextVAO.l : TextVBO.l : TextLocTex.l : TextLocColor.l
  ShapeShader.l : ShapeVAO.l : ShapeVBO.l : ShapeLocColor.l
  FBO.l : FBOTex.l : PostShader.l : PostVAO.l : PostVBO.l
  PostLocTex.l : PostLocTime.l : PassShader.l
  CameraX.f : CameraY.f : CameraZoom.f
  OrigX.i : OrigY.i : OrigW.i : OrigH.i : OrigStyle.i : IsFullscreen.b
  DpiScale.d
  ViewportX.i : ViewportY.i : ViewportW.i : ViewportH.i : ViewportMode.i
  Valid.b
EndStructure

Global *GL_CurrentContext.GLWindowContext

Procedure GL_ContextCapture(*Context.GLWindowContext)
  If Not *Context : ProcedureReturn : EndIf
  *Context\WindowID = Util_MainWindowID : *Context\GadgetID = Util_MainGadgetID
  *Context\WinWidth = Util_WinWidth : *Context\WinHeight = Util_WinHeight
  *Context\BaseWidth = Util_BaseWidth : *Context\BaseHeight = Util_BaseHeight
  *Context\TextShader = Util_TextShader : *Context\TextVAO = Util_TextVAO : *Context\TextVBO = Util_TextVBO
  *Context\TextLocTex = Util_TextLoc_Tex : *Context\TextLocColor = Util_TextLoc_Color
  *Context\ShapeShader = Util_ShapeShader : *Context\ShapeVAO = Util_ShapeVAO : *Context\ShapeVBO = Util_ShapeVBO
  *Context\ShapeLocColor = Util_ShapeLoc_Color
  *Context\FBO = Util_FBO : *Context\FBOTex = Util_FBOTex
  *Context\PostShader = Util_PostShader : *Context\PostVAO = Util_PostVAO : *Context\PostVBO = Util_PostVBO
  *Context\PostLocTex = Util_PostLoc_Tex : *Context\PostLocTime = Util_PostLoc_Time : *Context\PassShader = Util_PassShader
  *Context\CameraX = GL_CameraX : *Context\CameraY = GL_CameraY : *Context\CameraZoom = GL_CameraZoom
  *Context\OrigX = Util_OrigX : *Context\OrigY = Util_OrigY : *Context\OrigW = Util_OrigW : *Context\OrigH = Util_OrigH
  *Context\OrigStyle = Util_OrigStyle : *Context\IsFullscreen = Util_IsFullscreen
  *Context\DpiScale = Linux_DPIScale
  *Context\ViewportX = GL_ViewportX : *Context\ViewportY = GL_ViewportY
  *Context\ViewportW = GL_ViewportW : *Context\ViewportH = GL_ViewportH : *Context\ViewportMode = GL_ViewportMode
  *Context\Valid = Bool(Util_MainWindowID And Util_MainGadgetID)
  *GL_CurrentContext = *Context
EndProcedure

Procedure.i GL_ContextActivate(*Context.GLWindowContext)
  If Not *Context Or Not *Context\Valid : ProcedureReturn 0 : EndIf
  If Not IsWindow(*Context\WindowID) Or Not IsGadget(*Context\GadgetID) : ProcedureReturn 0 : EndIf
  SetGadgetAttribute(*Context\GadgetID, #PB_OpenGL_SetContext, #True)
  Util_MainWindowID = *Context\WindowID : Util_MainGadgetID = *Context\GadgetID
  Util_WinWidth = *Context\WinWidth : Util_WinHeight = *Context\WinHeight
  Util_BaseWidth = *Context\BaseWidth : Util_BaseHeight = *Context\BaseHeight
  Util_TextShader = *Context\TextShader : Util_TextVAO = *Context\TextVAO : Util_TextVBO = *Context\TextVBO
  Util_TextLoc_Tex = *Context\TextLocTex : Util_TextLoc_Color = *Context\TextLocColor
  Util_ShapeShader = *Context\ShapeShader : Util_ShapeVAO = *Context\ShapeVAO : Util_ShapeVBO = *Context\ShapeVBO
  Util_ShapeLoc_Color = *Context\ShapeLocColor
  Util_FBO = *Context\FBO : Util_FBOTex = *Context\FBOTex
  Util_PostShader = *Context\PostShader : Util_PostVAO = *Context\PostVAO : Util_PostVBO = *Context\PostVBO
  Util_PostLoc_Tex = *Context\PostLocTex : Util_PostLoc_Time = *Context\PostLocTime : Util_PassShader = *Context\PassShader
  GL_CameraX = *Context\CameraX : GL_CameraY = *Context\CameraY : GL_CameraZoom = *Context\CameraZoom
  Util_OrigX = *Context\OrigX : Util_OrigY = *Context\OrigY : Util_OrigW = *Context\OrigW : Util_OrigH = *Context\OrigH
  Util_OrigStyle = *Context\OrigStyle : Util_IsFullscreen = *Context\IsFullscreen
  Linux_DPIScale = *Context\DpiScale
  GL_ViewportX = *Context\ViewportX : GL_ViewportY = *Context\ViewportY
  GL_ViewportW = *Context\ViewportW : GL_ViewportH = *Context\ViewportH : GL_ViewportMode = *Context\ViewportMode
  *GL_CurrentContext = *Context
  ProcedureReturn 1
EndProcedure

Procedure GL_ContextForget(*Context.GLWindowContext)
  If Not *Context : ProcedureReturn : EndIf
  If *GL_CurrentContext = *Context : *GL_CurrentContext = 0 : EndIf
  ClearStructure(*Context, GLWindowContext)
EndProcedure

; A cheap liveness probe for a context that MAY have been lost across a display
; power-down / GPU reset (sleep + fast boot are the classic triggers). The
; caller MUST have made the context current first - see GL_ContextActivate. It
; asks the driver for a string only a live context can answer; a dead or
; not-yet-restored context returns a null pointer, exactly as GL_GetHardwareInfo
; already relies on. This never blocks, so it is safe to call from the same
; thread that pumps window messages.
Procedure.i GL_ContextIsAlive()
  If glGetString_(#GL_VERSION) = 0 : ProcedureReturn #False : EndIf
  ProcedureReturn #True
EndProcedure

Procedure GL_SetViewportMode(Mode.i)
  GL_ViewportMode = Mode
EndProcedure

; ============================================================================
; POINTER LOADER & ERROR CHECKING
; ============================================================================

; Core Pointers
Global glGenVertexArrays.glGenVertexArrays, glBindVertexArray.glBindVertexArray
Global glGenBuffers.glGenBuffers, glBindBuffer.glBindBuffer
Global glBufferData.glBufferData, glBufferSubData.glBufferSubData
Global glCreateShader.glCreateShader, glShaderSource.glShaderSource
Global glCompileShader.glCompileShader, glGetShaderiv.glGetShaderiv, glGetShaderInfoLog.glGetShaderInfoLog
Global glCreateProgram.glCreateProgram, glAttachShader.glAttachShader, glLinkProgram.glLinkProgram
Global glGetProgramiv.glGetProgramiv, glGetProgramInfoLog.glGetProgramInfoLog, glUseProgram.glUseProgram
Global glVertexAttribPointer.glVertexAttribPointer, glEnableVertexAttribArray.glEnableVertexAttribArray
Global glDeleteShader.glDeleteShader, glGetUniformLocation.glGetUniformLocation
Global glUniform1f.glUniform1f, glUniform4f.glUniform4f, glUniform1i.glUniform1i
Global glActiveTexture.glActiveTexture

; ============================================================================
; CROSS-PLATFORM OPENGL EXTENSION LOADER
; ============================================================================

CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  ImportC "-lGL"
    ; Pass a raw memory pointer instead of a PureBasic string type
    glXGetProcAddressARB(*name) 
  EndImport
CompilerEndIf

; A unified wrapper that automatically calls the right OS API
Procedure.i GetGLProc(Name.s)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    ProcedureReturn wglGetProcAddress_(Name)
    
  CompilerElseIf #PB_Compiler_OS = #PB_OS_Linux
    ; Explicitly allocate an ASCII byte array in memory for Linux GLX
    Define *AsciiName = Ascii(Name)
    Define Result = glXGetProcAddressARB(*AsciiName)
    FreeMemory(*AsciiName) ; Clean up to prevent memory leaks
    ProcedureReturn Result
  CompilerEndIf
EndProcedure

; Windows-Only VSync Pointers
CompilerIf #PB_Compiler_OS = #PB_OS_Windows
  Prototype.i wglSwapIntervalEXT(interval.i)
  Prototype.i wglGetSwapIntervalEXT()
  Global wglSwapIntervalEXT.wglSwapIntervalEXT
  Global wglGetSwapIntervalEXT.wglGetSwapIntervalEXT
CompilerEndIf

Prototype.i glDrawArraysInstanced_Type(mode.l, first.l, count.l, instancecount.l)
Prototype.i glVertexAttribDivisor_Type(index.l, divisor.l)
Prototype.i glUniform2f_Type(location.l, v0.f, v1.f)
Prototype.i glUniform3f_Type(location.l, v0.f, v1.f, v2.f)

Global glUniform2f.glUniform2f_Type
Global glUniform3f.glUniform3f_Type
Global glDrawArraysInstanced.glDrawArraysInstanced_Type
Global glVertexAttribDivisor.glVertexAttribDivisor_Type

Procedure LoadModernGL()
  glGenVertexArrays = GetGLProc("glGenVertexArrays")
  glBindVertexArray = GetGLProc("glBindVertexArray")
  glGenBuffers      = GetGLProc("glGenBuffers")
  glBindBuffer      = GetGLProc("glBindBuffer")
  glBufferData      = GetGLProc("glBufferData")
  glBufferSubData   = GetGLProc("glBufferSubData")
  glCreateShader    = GetGLProc("glCreateShader")
  glShaderSource    = GetGLProc("glShaderSource")
  glCompileShader   = GetGLProc("glCompileShader")
  glGetShaderiv     = GetGLProc("glGetShaderiv")
  glGetShaderInfoLog = GetGLProc("glGetShaderInfoLog")
  glCreateProgram   = GetGLProc("glCreateProgram")
  glAttachShader    = GetGLProc("glAttachShader")
  glLinkProgram     = GetGLProc("glLinkProgram")
  glGetProgramiv    = GetGLProc("glGetProgramiv")
  glGetProgramInfoLog = GetGLProc("glGetProgramInfoLog")
  glUseProgram      = GetGLProc("glUseProgram")
  glVertexAttribPointer = GetGLProc("glVertexAttribPointer")
  glEnableVertexAttribArray = GetGLProc("glEnableVertexAttribArray")
  glDeleteShader    = GetGLProc("glDeleteShader")
  glGetUniformLocation = GetGLProc("glGetUniformLocation")
  glUniform1f       = GetGLProc("glUniform1f")
  glUniform4f       = GetGLProc("glUniform4f")
  glUniform1i       = GetGLProc("glUniform1i")
  glActiveTexture   = GetGLProc("glActiveTexture")
  glGenFramebuffers = GetGLProc("glGenFramebuffers")
  glBindFramebuffer = GetGLProc("glBindFramebuffer")
  glFramebufferTexture2D = GetGLProc("glFramebufferTexture2D")
  glCheckFramebufferStatus = GetGLProc("glCheckFramebufferStatus")
  glDrawArraysInstanced = GetGLProc("glDrawArraysInstanced")
  glVertexAttribDivisor = GetGLProc("glVertexAttribDivisor")
  glUniform2f = GetGLProc("glUniform2f")
  glUniform3f = GetGLProc("glUniform3f")
  
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    wglSwapIntervalEXT = GetGLProc("wglSwapIntervalEXT")
    wglGetSwapIntervalEXT = GetGLProc("wglGetSwapIntervalEXT")
  CompilerEndIf
  
  If Not glCreateShader
    MessageRequester("Fatal Error", "Failed to load OpenGL 3.3+ pointers.")
    End
  EndIf
  
  ; ============================================================================
  ; HARDWARE CAPABILITIES CHECK
  ; ============================================================================
  Define MissingFeatures.s = ""
  
  ; Check the pointers. If they are 0 (#Null), the GPU doesn't support them!
  If Not glUseProgram          : MissingFeatures + "- GLSL Shaders" + #LF$ : EndIf
  If Not glGenVertexArrays     : MissingFeatures + "- Vertex Array Objects (VAO)" + #LF$ : EndIf
  If Not glGenFramebuffers     : MissingFeatures + "- Framebuffer Objects (FBO)" + #LF$ : EndIf
  If Not glDrawArraysInstanced : MissingFeatures + "- Hardware Instancing" + #LF$ : EndIf
  
  ; If any critical feature is missing, intercept the crash and warn the user
  If MissingFeatures <> ""
    ; Attempt to grab the hardware version string to help the user debug
    Define *VersionString = glGetString_(#GL_VERSION)
    Define Version.s = "Unknown"
    If *VersionString
      Version = PeekS(*VersionString, -1, #PB_UTF8)
    EndIf
    
    Define ErrorMsg.s = "Your graphics card or driver does not support the required OpenGL features to run this game." + #LF$ + #LF$
    ErrorMsg + "Detected OpenGL Version: " + Version + #LF$ + #LF$
    ErrorMsg + "Missing Capabilities:" + #LF$ + MissingFeatures + #LF$
    ErrorMsg + "Please try updating your graphics drivers."
    
    ; Display the clean OS error window
    MessageRequester("Dot Gobbler Deluxe - Hardware Error", ErrorMsg, #PB_MessageRequester_Error)
    
    ; Gracefully kill the application immediately to prevent the memory crash
    End 
  EndIf
EndProcedure


; --- Robust Internal Shader Compiler ---
Procedure.l Util_CompileProgram(VertSrc.s, FragSrc.s)
  ; 1. NULL POINTER CHECK
  ; Catch missing extensions instantly before they cause an IMA
  If glShaderSource = #Null
    MessageRequester("Fatal Error", "glShaderSource pointer failed to load! Your GPU may not support this.") 
    End
  EndIf

  Define Success.l, LogLen.l, *LogMap, ErrMsg.s
  
  ; ==========================================
  ; VERTEX SHADER COMPILATION
  ; ==========================================
  Define *VertStr = UTF8(VertSrc)
  Define VertShader.l = glCreateShader(#GL_VERTEX_SHADER)
  
  ; 2. ARRAY WRAPPER FIX (Vertex)
  ; Forces contiguous memory alignment for the PB C-Backend
  Dim *VertStringArray(0)
  *VertStringArray(0) = *VertStr
  glShaderSource(VertShader, 1, @*VertStringArray(), #Null)
  
  glCompileShader(VertShader)
  
  glGetShaderiv(VertShader, #GL_COMPILE_STATUS, @Success)
  If Success = 0
    glGetShaderiv(VertShader, #GL_INFO_LOG_LENGTH, @LogLen)
    *LogMap = AllocateMemory(LogLen)
    glGetShaderInfoLog(VertShader, LogLen, #Null, *LogMap)
    ErrMsg = PeekS(*LogMap, LogLen, #PB_UTF8) : FreeMemory(*LogMap)
    MessageRequester("Vertex Shader Error", ErrMsg) : End
  EndIf
  
  ; ==========================================
  ; FRAGMENT SHADER COMPILATION
  ; ==========================================
  Define *FragStr = UTF8(FragSrc)
  Define FragShader.l = glCreateShader(#GL_FRAGMENT_SHADER)
  
  ; 3. ARRAY WRAPPER FIX (Fragment)
  Dim *FragStringArray(0)
  *FragStringArray(0) = *FragStr
  glShaderSource(FragShader, 1, @*FragStringArray(), #Null)
  
  glCompileShader(FragShader)
  
  glGetShaderiv(FragShader, #GL_COMPILE_STATUS, @Success)
  If Success = 0
    glGetShaderiv(FragShader, #GL_INFO_LOG_LENGTH, @LogLen)
    *LogMap = AllocateMemory(LogLen)
    glGetShaderInfoLog(FragShader, LogLen, #Null, *LogMap)
    ErrMsg = PeekS(*LogMap, LogLen, #PB_UTF8) : FreeMemory(*LogMap)
    MessageRequester("Fragment Shader Error", ErrMsg) : End
  EndIf
  
  ; ==========================================
  ; PROGRAM LINKING
  ; ==========================================
  Define Prog.l = glCreateProgram()
  glAttachShader(Prog, VertShader)
  glAttachShader(Prog, FragShader)
  glLinkProgram(Prog)
  
  glGetProgramiv(Prog, #GL_LINK_STATUS, @Success)
  If Success = 0
    glGetProgramiv(Prog, #GL_INFO_LOG_LENGTH, @LogLen)
    *LogMap = AllocateMemory(LogLen)
    glGetProgramInfoLog(Prog, LogLen, #Null, *LogMap)
    ErrMsg = PeekS(*LogMap, LogLen, #PB_UTF8) : FreeMemory(*LogMap)
    MessageRequester("Program Link Error", ErrMsg) : End
  EndIf
  
  glDeleteShader(VertShader)
  glDeleteShader(FragShader)
  FreeMemory(*VertStr)
  FreeMemory(*FragStr)
  ProcedureReturn Prog
EndProcedure

; ============================================================================
; PUBLIC API
; ============================================================================

; ----------------------------------------------------------------------------
; OpenGLWindow()
; Description: Boots the physical OS window, initializes the OpenGL context, 
;              and compiles the core engine shaders.
; Parameters:
;   Title  - The text displayed in the OS window title bar.
;   Width  - The initial physical width of the window.
;   Height - The initial physical height of the window.
; Returns: The GadgetID of the OpenGL canvas (or 0 if failed).
; ----------------------------------------------------------------------------

Procedure OpenGLWindow(Title.s, Width.i, Height.i, Flags.i = #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
  ; Preserve the window we are leaving, then start with an empty set of
  ; context-owned object names. OpenGL numeric IDs are meaningful only in the
  ; context that created them; carrying an FBO or VAO into this new gadget is
  ; not sharing it, it is naming an unrelated (or nonexistent) object.
  If *GL_CurrentContext : GL_ContextCapture(*GL_CurrentContext) : EndIf
  Util_TextShader = 0 : Util_TextVAO = 0 : Util_TextVBO = 0
  Util_TextLoc_Tex = 0 : Util_TextLoc_Color = 0
  Util_ShapeShader = 0 : Util_ShapeVAO = 0 : Util_ShapeVBO = 0 : Util_ShapeLoc_Color = 0
  Util_FBO = 0 : Util_FBOTex = 0 : Util_PostShader = 0 : Util_PostVAO = 0 : Util_PostVBO = 0
  Util_PostLoc_Tex = 0 : Util_PostLoc_Time = 0 : Util_PassShader = 0
  GL_CameraX = 0.0 : GL_CameraY = 0.0 : GL_CameraZoom = 1.0
  Util_OrigX = 0 : Util_OrigY = 0 : Util_OrigW = 0 : Util_OrigH = 0 : Util_OrigStyle = 0
  Util_IsFullscreen = #False : Linux_DPIScale = 1.0
  GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = 0 : GL_ViewportH = 0
  GL_ViewportMode = #GL_VIEWPORT_LETTERBOX
  ExamineDesktops()
  Util_WinWidth = Width : Util_WinHeight = Height
  Util_BaseWidth = Width : Util_BaseHeight = Height
  
  ; ADDED: Min and Max gadgets
  ;Define Flags = #PB_Window_SystemMenu | #PB_Window_ScreenCentered | #PB_Window_SizeGadget | #PB_Window_MinimizeGadget | #PB_Window_MaximizeGadget
  
  Util_MainWindowID = OpenWindow(#PB_Any, 0, 0, Width, Height, Title, Flags) 
  If Util_MainWindowID
    Util_MainGadgetID = OpenGLGadget(#PB_Any, 0, 0, Width, Height, #PB_OpenGL_Keyboard | #PB_OpenGL_8BitStencilBuffer)
    
    ;  LINUX FIX: Force GTK3 to physically realize the window in memory
    CompilerIf #PB_Compiler_OS = #PB_OS_Linux
      While WindowEvent() : Wend
    CompilerEndIf
    
    SetGadgetAttribute(Util_MainGadgetID, #PB_OpenGL_SetContext, #True)
    LoadModernGL()
    
    ; Add a keyboard shortcut for the ESC key to trap it in the event loop
    AddKeyboardShortcut(Util_MainWindowID, #PB_Shortcut_Escape, 1001)
    
    ; --- Build Internal Shaders ---
    Define TextVert.s = "#version 140" + #LF$ + "#extension GL_ARB_explicit_attrib_location : enable" + #LF$ + "layout (location = 0) in vec4 vertex;" + #LF$ + "out vec2 TexCoords;" + #LF$ + "void main() { gl_Position = vec4(vertex.xy, 0.0, 1.0); TexCoords = vertex.zw; }"
    Define TextFrag.s = "#version 140" + #LF$ + "in vec2 TexCoords;" + #LF$ + "out vec4 color;" + #LF$ + "uniform sampler2D text;" + #LF$ + "uniform vec4 u_textColor;" + #LF$ + "void main() { color = texture(text, TexCoords) * u_textColor; }"
    Util_TextShader = Util_CompileProgram(TextVert, TextFrag)
    Define *TexName = UTF8("text") : Util_TextLoc_Tex = glGetUniformLocation(Util_TextShader, *TexName) : FreeMemory(*TexName)
    Define *ColName = UTF8("u_textColor") : Util_TextLoc_Color = glGetUniformLocation(Util_TextShader, *ColName) : FreeMemory(*ColName)
    
    glGenVertexArrays(1, @Util_TextVAO) : glGenBuffers(1, @Util_TextVBO)
    glBindVertexArray(Util_TextVAO) : glBindBuffer(#GL_ARRAY_BUFFER, Util_TextVBO)
    glBufferData(#GL_ARRAY_BUFFER, 24576, #Null, #GL_DYNAMIC_DRAW)
    glVertexAttribPointer(0, 4, #GL_FLOAT, #GL_FALSE, 4 * 4, #Null)
    glEnableVertexAttribArray(0)
    
    Define ShapeVert.s = "#version 140" + #LF$ + "#extension GL_ARB_explicit_attrib_location : enable" + #LF$ + "layout (location = 0) in vec2 vertex;" + #LF$ + "void main() { gl_Position = vec4(vertex.x, vertex.y, 0.0, 1.0); }"
    Define ShapeFrag.s = "#version 140" + #LF$ + "out vec4 color;" + #LF$ + "uniform vec4 u_shapecolor;" + #LF$ + "void main() { color = u_shapecolor; }"
    Util_ShapeShader = Util_CompileProgram(ShapeVert, ShapeFrag)
    Define *SColName = UTF8("u_shapecolor") : Util_ShapeLoc_Color = glGetUniformLocation(Util_ShapeShader, *SColName) : FreeMemory(*SColName)
    
    glGenVertexArrays(1, @Util_ShapeVAO) : glGenBuffers(1, @Util_ShapeVBO)
    glBindVertexArray(Util_ShapeVAO) : glBindBuffer(#GL_ARRAY_BUFFER, Util_ShapeVBO)
    glBufferData(#GL_ARRAY_BUFFER, 65536, #Null, #GL_DYNAMIC_DRAW) 
    glVertexAttribPointer(0, 2, #GL_FLOAT, #GL_FALSE, 2 * 4, #Null)
    glEnableVertexAttribArray(0)
    
    glEnable_(#GL_BLEND)
    glBlendFunc_(#GL_SRC_ALPHA, #GL_ONE_MINUS_SRC_ALPHA)
    
    ProcedureReturn Util_MainGadgetID
  EndIf
  ProcedureReturn 0
EndProcedure

; --- Window & Hardware Capabilities ---

Procedure GL_SetVSync(State.i)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    If wglSwapIntervalEXT
      wglSwapIntervalEXT(State) ; 1 = VSync On, 0 = VSync Off
    EndIf
  CompilerElseIf #PB_Compiler_OS = #PB_OS_Linux
    ; On Linux, VSync is usually enforced by the Desktop Compositor (Wayland/X11)
  CompilerEndIf
EndProcedure

Procedure.s GL_GetHardwareInfo()
  ; Safely grab the memory pointers first
  Define *Vendor = glGetString_(#GL_VENDOR)
  Define *Renderer = glGetString_(#GL_RENDERER)
  Define *Version = glGetString_(#GL_VERSION)
  
  ; LINUX FIX: Shield against Null Pointers if the context dropped
  If *Vendor = 0 Or *Renderer = 0 Or *Version = 0
    ProcedureReturn "ERROR: OpenGL Context is dead or not initialized!"
  EndIf
  
  Define Info.s = "Vendor: " + PeekS(*Vendor, -1, #PB_Ascii) + #CRLF$
  Info + "GPU: " + PeekS(*Renderer, -1, #PB_Ascii) + #CRLF$
  Info + "OpenGL: " + PeekS(*Version, -1, #PB_Ascii) + #CRLF$
  
  Define VSyncState = -1
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    If wglGetSwapIntervalEXT : VSyncState = wglGetSwapIntervalEXT() : EndIf
  CompilerEndIf
  
  Info + "VSync Status: " + Str(VSyncState)
  ProcedureReturn Info
EndProcedure

Procedure GL_ToggleFullscreen()
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Define WinID = WindowID(Util_MainWindowID)
    If Util_IsFullscreen
      SetWindowLongPtr_(WinID, #GWL_STYLE, Util_OrigStyle)
      ResizeWindow(Util_MainWindowID, Util_OrigX, Util_OrigY, Util_OrigW, Util_OrigH)
      Util_IsFullscreen = #False
    Else
      Util_OrigX = WindowX(Util_MainWindowID) : Util_OrigY = WindowY(Util_MainWindowID)
      Util_OrigW = WindowWidth(Util_MainWindowID) : Util_OrigH = WindowHeight(Util_MainWindowID)
      Util_OrigStyle = GetWindowLongPtr_(WinID, #GWL_STYLE)
      
      Define hDC = GetDC_(0)
      Define TrueW = GetDeviceCaps_(hDC, 118) : Define TrueH = GetDeviceCaps_(hDC, 117)
      ReleaseDC_(0, hDC)
      
      SetWindowLongPtr_(WinID, #GWL_STYLE, #WS_POPUP | #WS_VISIBLE)
      SetWindowPos_(WinID, #HWND_TOP, 0, 0, TrueW, TrueH, #SWP_FRAMECHANGED)
      Util_IsFullscreen = #True
    EndIf
    
  CompilerElseIf #PB_Compiler_OS = #PB_OS_Linux
    ; Native Linux Fullscreen Toggle
    If Util_IsFullscreen
      SetWindowState(Util_MainWindowID, #PB_Window_Normal)
      Util_IsFullscreen = #False
    Else
      SetWindowState(Util_MainWindowID, #PB_Window_Maximize)
      Util_IsFullscreen = #True
    EndIf
  CompilerEndIf
  
; Force the letterboxing math to update to the new fullscreen/windowed dimensions
  GL_HandleResize(Util_MainGadgetID)
EndProcedure

; ============================================================================
; --- Rendering Procedures : TEXT ---
; ============================================================================

; The pixel format the OS hands back from DrawingBuffer(). Unchanged from the
; original bake - only the place it is used has moved.
CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  #GLF_PIXELFORMAT = #GL_RGBA
CompilerElse
  #GLF_PIXELFORMAT = #GL_BGRA_EXT
CompilerEndIf

; ----------------------------------------------------------------------------
; Codepoints that are SUPPOSED to draw nothing.
;
; This list is the difference between a space and a hole. Every one of these
; rasterises to an empty bitmap, and so does a character the font has no
; glyph for - so without naming them, either every space becomes a tofu box
; or no missing glyph ever does. There is no third option that is honest.
; ----------------------------------------------------------------------------
Procedure.b GLF_IsBlankCodepoint(cp.i)
  Select cp
    Case $0020, $00A0, $1680, $180E, $202F, $205F, $3000, $FEFF, $2060
      ProcedureReturn #True
  EndSelect
  If cp >= $2000 And cp <= $200B : ProcedureReturn #True : EndIf   ; space family + ZWSP
  If cp >= $200C And cp <= $200F : ProcedureReturn #True : EndIf   ; ZWNJ/ZWJ/marks
  ProcedureReturn #False
EndProcedure

; ----------------------------------------------------------------------------
; The scratch surface every dynamic glyph is rasterised on. ONE of them, for
; the whole process: creating and destroying a PureBasic image per glyph was
; measured as the dominant cost of a cache miss, and a miss happens on a
; keystroke.
; ----------------------------------------------------------------------------
Global GLF_Scratch.i = 0
Global GLF_ScratchW.i = 0
Global GLF_ScratchH.i = 0

Procedure.i GLF_EnsureScratch(w.i, h.i)
  If w < 64 : w = 64 : EndIf
  If h < 64 : h = 64 : EndIf
  If GLF_Scratch And GLF_ScratchW >= w And GLF_ScratchH >= h
    ProcedureReturn GLF_Scratch
  EndIf
  If w < GLF_ScratchW : w = GLF_ScratchW : EndIf
  If h < GLF_ScratchH : h = GLF_ScratchH : EndIf
  If GLF_Scratch : FreeImage(GLF_Scratch) : GLF_Scratch = 0 : EndIf
  GLF_Scratch = CreateImage(#PB_Any, w, h, 32, #PB_Image_Transparent)
  If GLF_Scratch
    GLF_ScratchW = w : GLF_ScratchH = h
  Else
    GLF_ScratchW = 0 : GLF_ScratchH = 0
  EndIf
  ProcedureReturn GLF_Scratch
EndProcedure

; ----------------------------------------------------------------------------
; WHICH WAY UP IS THE DRAWING BUFFER? ASK IT, DO NOT ASSUME.
;
; The old code assumed, with a CompilerIf: flip V on Windows, do not on Linux.
; That is a guess about every platform nobody has run, and when it is wrong the
; symptom is upside-down text rather than a diagnostic.
;
; So this plots a pixel at the image's TOP-left and looks at where it landed.
; MEASURED ON THIS MACHINE (PureBasic 6.21, Windows x64): pitch is POSITIVE
; (+32 for an 8px-wide 32-bit image) and memory row 0 holds the image's BOTTOM
; row - the buffer is bottom-up and DrawingBuffer() points at the LAST image
; line, not the first. That is the opposite of the reading the documentation's
; wording invites, and it is why the answer is probed rather than argued.
; ----------------------------------------------------------------------------
Global GLF_BottomUp.i = -1        ; -1 = not probed yet, 0 = top-down, 1 = bottom-up

Procedure GLF_ProbeBufferOrder()
  If GLF_BottomUp >= 0 : ProcedureReturn : EndIf
  GLF_BottomUp = 0
  Protected img.i = CreateImage(#PB_Any, 4, 4, 32, #PB_Image_Transparent)
  If img = 0 : ProcedureReturn : EndIf
  If StartDrawing(ImageOutput(img))
    DrawingMode(#PB_2DDrawing_AllChannels)
    Box(0, 0, 4, 4, RGBA(0, 0, 0, 0))
    Plot(0, 0, RGBA(255, 255, 255, 255))          ; the image's TOP-left pixel
    Protected *b = DrawingBuffer()
    Protected pitch.i = DrawingBufferPitch()
    Protected *top.Long = *b
    Protected *bot.Long = *b + 3 * pitch
    If *top\l = 0 And *bot\l <> 0
      GLF_BottomUp = 1
    EndIf
    StopDrawing()
  EndIf
  FreeImage(img)
EndProcedure

; ----------------------------------------------------------------------------
; Copy a w*h rectangle out of the CURRENTLY OPEN drawing buffer into a packed,
; TOP-DOWN block, and say whether anything was actually drawn.
;
; Normalising here is what lets the atlas have ONE coordinate convention and no
; V flip anywhere - the flip used to live in the UV arithmetic, on one OS only.
;
; Returns the number of non-transparent pixels found. Zero means the font drew
; nothing at all, which - for a codepoint that is not in the blank list - is
; the definition of a missing glyph.
; ----------------------------------------------------------------------------
Procedure.i GLF_PackRect(sx.i, sy.i, w.i, h.i, *dest)
  Protected *base = DrawingBuffer()
  Protected pitch.i = DrawingBufferPitch()
  Protected ih.i = OutputHeight()
  If *base = 0 Or w <= 0 Or h <= 0 : ProcedureReturn 0 : EndIf
  Protected y.i, x.i, ink.i = 0, row.i
  Protected *src, *dst = *dest, *px.Ascii
  For y = 0 To h - 1
    If GLF_BottomUp = 1
      row = ih - 1 - (sy + y)
    Else
      row = sy + y
    EndIf
    If row < 0 Or row >= ih
      FillMemory(*dst, w * 4, 0)
      *dst + w * 4
      Continue
    EndIf
    *src = *base + row * pitch + sx * 4
    CopyMemory(*src, *dst, w * 4)
    ; The alpha byte is the 4th in both BGRA and RGBA, so this one scan is
    ; correct on both systems.
    *px = *dst + 3
    For x = 0 To w - 1
      If *px\a : ink + 1 : EndIf
      *px + 4
    Next
    *dst + w * 4
  Next
  ProcedureReturn ink
EndProcedure

; ----------------------------------------------------------------------------
; Page management.
; ----------------------------------------------------------------------------
Procedure GLF_NewPageTexture(*p.GLFontPage)
  glGenTextures_(1, @*p\TextureID)
  glBindTexture_(#GL_TEXTURE_2D, *p\TextureID)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MIN_FILTER, #GL_LINEAR)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MAG_FILTER, #GL_LINEAR)
  ; CLAMP_TO_EDGE, not the GL_REPEAT default. With LINEAR filtering a sample
  ; taken exactly on the atlas border wraps to the far side of the page and
  ; drags a sliver of an unrelated glyph into the quad. The old atlas got
  ; away with it because its 2-texel padding kept samples away from the
  ; edges; that is luck, not a guarantee, and a full page has glyphs ON the
  ; border.
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_WRAP_S, #GL_CLAMP_TO_EDGE)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_WRAP_T, #GL_CLAMP_TO_EDGE)
  ; ZEROED, not #Null. glTexImage2D with a null pointer allocates the page and
  ; leaves its contents UNDEFINED - whatever happened to be in that block of
  ; video memory. No glyph quad addresses those texels directly, but LINEAR
  ; filtering samples half a texel OUTSIDE the quad at its edges, so the fringe
  ; of every glyph on the outermost shelf is blended against undefined data.
  ; Measured here it was a one-LSB wobble; on a driver that does not happen to
  ; hand back zeros it is a coloured halo, and it would be blamed on the font.
  Protected *blank = AllocateMemory(#GLF_PAGE_W * #GLF_PAGE_H * 4)
  glTexImage2D_(#GL_TEXTURE_2D, 0, #GL_RGBA, #GLF_PAGE_W, #GLF_PAGE_H, 0,
                #GLF_PIXELFORMAT, #GL_UNSIGNED_BYTE, *blank)
  If *blank : FreeMemory(*blank) : EndIf
  *p\ShelfX = 0 : *p\ShelfY = 0 : *p\ShelfH = 0 : *p\Live = 0
EndProcedure

Procedure GLF_RecyclePage(*f.GLFont, idx.i)
  Protected *p.GLFontPage = @*f\Pages[idx]
  ; The generation bump IS the invalidation. Every glyph that pointed here
  ; still carries the old number, so the next lookup that reaches one fails
  ; its generation check and re-rasterises. Nothing has to be walked, and
  ; there is no window in which a stale UV can be drawn.
  *p\Gen + 1
  *p\ShelfX = 0 : *p\ShelfY = 0 : *p\ShelfH = 0 : *p\Live = 0
  *f\Evictions + 1
  ; And WIPE it. New glyphs overwrite the old ones where they land, but the
  ; 2-texel gaps between them do not get overwritten, so the ink of an evicted
  ; glyph would sit right beside a live one and bleed into its edge under
  ; LINEAR filtering. Four megabytes per eviction is the right trade against a
  ; smear that only appears after a long session and cannot be reproduced.
  Protected *blank = AllocateMemory(#GLF_PAGE_W * #GLF_PAGE_H * 4)
  If *blank
    glBindTexture_(#GL_TEXTURE_2D, *p\TextureID)
    glPixelStorei_(#GL_UNPACK_ALIGNMENT, 1)
    glTexSubImage2D_(#GL_TEXTURE_2D, 0, 0, 0, #GLF_PAGE_W, #GLF_PAGE_H,
                     #GLF_PIXELFORMAT, #GL_UNSIGNED_BYTE, *blank)
    FreeMemory(*blank)
  EndIf
EndProcedure

; Find room for a w*h glyph. Returns the page index, or -1 if the glyph is
; larger than a whole page (which no font size this engine can load produces,
; but a caller with a 900pt font would).
Procedure.i GLF_Place(*f.GLFont, w.i, h.i, *ox.Integer, *oy.Integer)
  Protected i.i, *p.GLFontPage
  Protected need.i = w + #GLF_PAD
  If w > #GLF_PAGE_W Or h > #GLF_PAGE_H : ProcedureReturn -1 : EndIf

  For i = 0 To *f\PageCount - 1
    *p = @*f\Pages[i]
    If *p\ShelfX + need > #GLF_PAGE_W
      ; close this shelf and start the next one
      If *p\ShelfH > 0
        *p\ShelfY + *p\ShelfH + #GLF_PAD
        *p\ShelfX = 0 : *p\ShelfH = 0
      EndIf
    EndIf
    If *p\ShelfY + h <= #GLF_PAGE_H And *p\ShelfX + need <= #GLF_PAGE_W
      *ox\i = *p\ShelfX
      *oy\i = *p\ShelfY
      *p\ShelfX + need
      If h > *p\ShelfH : *p\ShelfH = h : EndIf
      *p\Live + 1
      ProcedureReturn i
    EndIf
  Next

  ; Room for a fresh page?
  If *f\PageCount < *f\PageBudget
    i = *f\PageCount
    *f\PageCount + 1
    GLF_NewPageTexture(@*f\Pages[i])
    *f\Pages[i]\LastUse = GLF_Clock
    ProcedureReturn GLF_Place(*f, w, h, *ox, *oy)
  EndIf

  ; Everything is full. Recycle the least recently used UNPINNED page.
  Protected victim.i = -1
  Protected oldest.q = -1
  For i = 0 To *f\PageCount - 1
    If *f\Pages[i]\Pinned : Continue : EndIf
    If oldest < 0 Or *f\Pages[i]\LastUse < oldest
      oldest = *f\Pages[i]\LastUse
      victim = i
    EndIf
  Next
  If victim < 0 : ProcedureReturn -1 : EndIf
  GLF_RecyclePage(*f, victim)
  ProcedureReturn GLF_Place(*f, w, h, *ox, *oy)
EndProcedure

; ----------------------------------------------------------------------------
; The tofu box, built once per font. Drawn, not faked: it goes into the atlas
; like any other glyph so the draw path has exactly one case to handle.
; ----------------------------------------------------------------------------
Procedure GLF_BuildTofu(*f.GLFont)
  If *f\TofuReady : ProcedureReturn : EndIf
  ; Mark it ready FIRST. If any step below fails, the glyph stays zero-sized
  ; and the caller falls back to an advance-only blank - but we must never
  ; retry a failing build on every single missing character.
  *f\TofuReady = #True

  Protected h.i = *f\LineHeight - 2
  If h < 6 : h = 6 : EndIf
  Protected w.i = h * 0.62
  If w < 4 : w = 4 : EndIf

  Protected img.i = GLF_EnsureScratch(w + 4, h + 4)
  If img = 0 : ProcedureReturn : EndIf
  Protected *buf = AllocateMemory(w * h * 4)
  If *buf = 0 : ProcedureReturn : EndIf

  If StartDrawing(ImageOutput(img))
    DrawingMode(#PB_2DDrawing_AllChannels)
    Box(0, 0, w, h, RGBA(0, 0, 0, 0))
    Box(0, 0, w, h, RGBA(255, 255, 255, 255))
    If w > 2 And h > 2
      Box(1, 1, w - 2, h - 2, RGBA(0, 0, 0, 0))
    EndIf
    GLF_PackRect(0, 0, w, h, *buf)
    StopDrawing()
  Else
    FreeMemory(*buf) : ProcedureReturn
  EndIf

  Protected px.i, py.i
  Protected page.i = GLF_Place(*f, w, h, @px, @py)
  If page < 0 : FreeMemory(*buf) : ProcedureReturn : EndIf

  glBindTexture_(#GL_TEXTURE_2D, *f\Pages[page]\TextureID)
  glPixelStorei_(#GL_UNPACK_ALIGNMENT, 1)
  glTexSubImage2D_(#GL_TEXTURE_2D, 0, px, py, w, h, #GLF_PIXELFORMAT, #GL_UNSIGNED_BYTE, *buf)
  FreeMemory(*buf)

  *f\Tofu\u1 = px / (#GLF_PAGE_W * 1.0)
  *f\Tofu\u2 = (px + w) / (#GLF_PAGE_W * 1.0)
  *f\Tofu\v1 = py / (#GLF_PAGE_H * 1.0)
  *f\Tofu\v2 = (py + h) / (#GLF_PAGE_H * 1.0)
  *f\Tofu\Width  = w
  *f\Tofu\Height = h
  *f\Tofu\Advance = w + #GLF_PAD
  *f\Tofu\Page = page
  *f\Tofu\Gen  = *f\Pages[page]\Gen
  *f\Tofu\State = #GLF_TOFU
EndProcedure

; ----------------------------------------------------------------------------
; Rasterise one codepoint into the atlas. This is the cache MISS path; it is
; allowed to be slow, and everything above exists so that it is rare.
; ----------------------------------------------------------------------------
; The faces for the characters of China, Japan and Korea, and of Arabic and Hebrew, that a font lacks, on Windows (Linux
; finds them itself). "" takes
; the system's: for Han characters, which look different in each country, that of its language. A font asks once, for its
; first such character; NeonF_HostFit makes its fonts again when one of these changes.
Global GL_HanFace.s = "", GL_KanaFace.s = "", GL_HangulFace.s = "", GL_ArabicFace.s = ""

CompilerIf #PB_Compiler_OS = #PB_OS_Windows
; Chinese, Japanese and Korean on Windows. A face such as Segoe UI has none of their characters, and GDI then lends it
; bitmaps made for the screens of long ago, without smooth edges. The system's own modern faces are taken in their place.

Import "gdi32.lib"
  GLF_GlyphIndices(dc.i, *text, count.l, *out, flags.l) As "GetGlyphIndicesW"
EndImport
Import "kernel32.lib"
  GLF_UiLanguage() As "GetUserDefaultUILanguage"
EndImport

Procedure.b GLF_FaceHas(font.i, cp.i)
  Protected dc.i = GetDC_(0), was.i, s.s = Chr(cp), n.w = -1
  If dc
    was = SelectObject_(dc, FontID(font))
    GLF_GlyphIndices(dc, @s, 1, @n, 1)                 ; GGI_MARK_NONEXISTING_GLYPHS
    SelectObject_(dc, was) : ReleaseDC_(0, dc)
  EndIf
  ProcedureReturn Bool(n <> -1)
EndProcedure

Procedure.i GLF_FaceAscent(font.i)
  Protected dc.i = GetDC_(0), was.i, tm.TEXTMETRIC
  If dc : was = SelectObject_(dc, FontID(font)) : GetTextMetrics_(dc, @tm) : SelectObject_(dc, was) : ReleaseDC_(0, dc) : EndIf
  ProcedureReturn tm\tmAscent
EndProcedure

; Which of the four faces draws this character: 0 Han, 1 Hangul, 2 kana, 3 Arabic and Hebrew; -1 = the font itself
Procedure.i GLF_East(*f.GLFont, cp.i)
  Protected kind.i = -1, name.s, lang.i
  If cp < $590 Or cp > $FFFF Or *f\FixedAdvance > 0.0 : ProcedureReturn -1 : EndIf
  If cp <= $8FF Or (cp >= $FB1D And cp <= $FDFF) Or (cp >= $FE70 And cp <= $FEFE) : kind = 3
  ElseIf (cp >= $1100 And cp <= $11FF) Or (cp >= $3130 And cp <= $318F) Or (cp >= $A960 And cp <= $A97F) Or (cp >= $AC00 And cp <= $D7FF) : kind = 1
  ElseIf (cp >= $3040 And cp <= $30FF) Or (cp >= $31F0 And cp <= $31FF) Or (cp >= $FF65 And cp <= $FF9F) : kind = 2
  ElseIf (cp >= $2E80 And cp <= $9FFF) Or (cp >= $F900 And cp <= $FAFF) Or (cp >= $FE30 And cp <= $FE4F) Or (cp >= $FF00 And cp <= $FFEF) : kind = 0
  EndIf
  If kind < 0 : ProcedureReturn -1 : EndIf
  If *f\EastFont[kind] = 0
    lang = GLF_UiLanguage() & $FFFF
    Select kind
      Case 1 : name = GL_HangulFace : If name = "" : name = "Malgun Gothic" : EndIf
      Case 3 : name = GL_ArabicFace : If name = "" : name = "Segoe UI" : EndIf
      Case 2 : name = GL_KanaFace : If name = "" : name = "Yu Gothic UI" : EndIf
      Default
        name = GL_HanFace
        If name = ""
          Select lang & $3FF
            Case $11 : name = "Yu Gothic UI"
            Case $12 : name = "Malgun Gothic"
            Default  : name = "Microsoft YaHei UI" : If lang = $404 Or lang = $C04 Or lang = $1404 : name = "Microsoft JhengHei UI" : EndIf
          EndSelect
        EndIf
    EndSelect
    *f\EastFont[kind] = LoadFont(#PB_Any, name, *f\PointSize, *f\Style)
    If *f\EastFont[kind] = 0
      *f\EastFont[kind] = -1
    Else
      *f\EastShift[kind] = GLF_FaceAscent(*f\PBFont) - GLF_FaceAscent(*f\EastFont[kind])
    EndIf
  EndIf
  If *f\EastFont[kind] = -1 Or GLF_FaceHas(*f\PBFont, cp) Or Not GLF_FaceHas(*f\EastFont[kind], cp) : ProcedureReturn -1 : EndIf
  ProcedureReturn kind
EndProcedure
CompilerEndIf

Procedure GLF_Rasterise(*f.GLFont, cp.i, *g.GLGlyph)
  *f\Misses + 1

  ; Build the source string. Above the BMP that is a surrogate pair, which is
  ; also exactly what a PureBasic string holds, so the rasteriser is handed
  ; back the two units it would have had if we had never decoded them.
  Protected s.s
  If cp <= $FFFF
    s = Chr(cp)
  Else
    Protected v.i = cp - $10000
    s = Chr($D800 + (v >> 10)) + Chr($DC00 + (v & $3FF))
  EndIf

  Protected adv.f, w.i, h.i, ink.i = 0
  Protected img.i, *buf, px.i, py.i, page.i

  Protected face.i = *f\PBFont, shift.i = 0, kind.i = -1
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    If face : kind = GLF_East(*f, cp) : EndIf
    If kind >= 0 : face = *f\EastFont[kind] : shift = *f\EastShift[kind] : EndIf
  CompilerEndIf

  ; --- measure ------------------------------------------------------------
  img = GLF_EnsureScratch(64, 64)
  If img = 0 Or *f\PBFont = 0
    *g\State = #GLF_BLANK : *g\Advance = 0.0 : ProcedureReturn
  EndIf
  If StartDrawing(ImageOutput(img))
    DrawingFont(FontID(face))
    w = TextWidth(s)
    h = TextHeight(s) + shift
    StopDrawing()
  EndIf

  If GLF_IsBlankCodepoint(cp)
    *g\State = #GLF_BLANK
    *g\Width = 0 : *g\Height = 0
    If *f\FixedAdvance > 0.0
      *g\Advance = *f\FixedAdvance
    Else
      *g\Advance = w + (*f\BaseSize * 0.05)
    EndIf
    ProcedureReturn
  EndIf

  If w > 0 And h > 0
    img = GLF_EnsureScratch(w + 8, h + 8)
    If img
      *buf = AllocateMemory(w * h * 4)
      If *buf And StartDrawing(ImageOutput(img))
        DrawingMode(#PB_2DDrawing_AllChannels)
        Box(0, 0, w, h, RGBA(0, 0, 0, 0))
        DrawingMode(#PB_2DDrawing_AlphaBlend | #PB_2DDrawing_Transparent)
        DrawingFont(FontID(face))
        DrawText(0, shift, s, RGBA(255, 255, 255, 255))
        ink = GLF_PackRect(0, 0, w, h, *buf)
        StopDrawing()
      EndIf
    EndIf
  EndIf

  If *f\FixedAdvance > 0.0
    adv = *f\FixedAdvance
  Else
    adv = w + (*f\BaseSize * 0.05)
  EndIf

  ; --- nothing was drawn: this is a MISSING GLYPH, and it gets a box -------
  ; Not a gap. Not silence. The whole reason this file was rewritten.
  If ink = 0
    If *buf : FreeMemory(*buf) : EndIf
    GLF_BuildTofu(*f)
    If *f\Tofu\State = #GLF_TOFU
      Protected gen.l = *f\Pages[*f\Tofu\Page]\Gen
      If gen <> *f\Tofu\Gen
        ; the tofu's own page was recycled - rebuild it before handing it out
        *f\TofuReady = #False
        GLF_BuildTofu(*f)
      EndIf
      CopyMemory(@*f\Tofu, *g, SizeOf(GLGlyph))
      *g\State = #GLF_TOFU
      If adv > 0.0 : *g\Advance = adv : EndIf
    Else
      *g\State = #GLF_BLANK
      *g\Advance = adv
    EndIf
    ProcedureReturn
  EndIf

  page = GLF_Place(*f, w, h, @px, @py)
  If page < 0
    FreeMemory(*buf)
    *g\State = #GLF_BLANK : *g\Advance = adv
    ProcedureReturn
  EndIf

  glBindTexture_(#GL_TEXTURE_2D, *f\Pages[page]\TextureID)
  glPixelStorei_(#GL_UNPACK_ALIGNMENT, 1)
  glTexSubImage2D_(#GL_TEXTURE_2D, 0, px, py, w, h, #GLF_PIXELFORMAT, #GL_UNSIGNED_BYTE, *buf)
  FreeMemory(*buf)

  *g\u1 = px / (#GLF_PAGE_W * 1.0)
  *g\u2 = (px + w) / (#GLF_PAGE_W * 1.0)
  *g\v1 = py / (#GLF_PAGE_H * 1.0)
  *g\v2 = (py + h) / (#GLF_PAGE_H * 1.0)
  *g\Width  = w
  *g\Height = h
  *g\Advance = adv
  *g\Page = page
  *g\Gen  = *f\Pages[page]\Gen
  *g\State = #GLF_RESIDENT
EndProcedure

; ----------------------------------------------------------------------------
; GLF_Glyph() - THE HOT PATH. Everything else in this file exists to keep it
; to two loads and an index for a glyph that is already resident.
; ----------------------------------------------------------------------------
; GLF_Slot() - the table entry for a codepoint, WITHOUT rasterising it.
; Separate from GLF_Glyph because the eager ASCII bake runs inside an open
; StartDrawing session, and a nested StartDrawing is an error - so the bake
; must be able to reach a slot without any chance of the miss path firing.
Procedure.i GLF_Slot(*f.GLFont, cp.i)
  Protected blk.i = cp >> 8
  If blk < 0 Or blk >= #GLF_BLOCKS : ProcedureReturn 0 : EndIf
  Protected *b = *f\Block[blk]
  If *b = 0
    *b = AllocateMemory(256 * SizeOf(GLGlyph))
    If *b = 0 : ProcedureReturn 0 : EndIf
    *f\Block[blk] = *b
  EndIf
  ProcedureReturn *b + (cp & 255) * SizeOf(GLGlyph)
EndProcedure

Procedure.i GLF_Glyph(*f.GLFont, cp.i)
  Protected *g.GLGlyph = GLF_Slot(*f, cp)
  If *g = 0 : ProcedureReturn 0 : EndIf
  Select *g\State
    Case #GLF_RESIDENT, #GLF_TOFU
      ; The generation check is what makes eviction safe. A page that was
      ; recycled under this glyph's feet fails here and falls through to a
      ; fresh rasterisation, so a stale UV is unreachable by construction.
      If *f\Pages[*g\Page]\Gen = *g\Gen : ProcedureReturn *g : EndIf
    Case #GLF_BLANK
      ProcedureReturn *g
  EndSelect
  GLF_Rasterise(*f, cp, *g)
  ProcedureReturn *g
EndProcedure

; ----------------------------------------------------------------------------
; CreateGLFont()
; Description: Opens an OS font and prepares its glyph cache. ASCII 32..126 is
;              baked eagerly into the pinned first atlas page, exactly as this
;              procedure has always done; everything else is rasterised the
;              first time it is asked for.
; Parameters:
;   FontName - The system name of the font (e.g., "Arial" or "Consolas").
;   Size     - The point size of the font.
; Returns: A pointer to the generated *GLFont structure.
; ----------------------------------------------------------------------------
Procedure.i CreateGLFont(FontName.s, Size.i, Style.i = 0)
  GLF_ProbeBufferOrder()
  Protected *f.GLFont = AllocateStructure(GLFont)
  If *f = 0 : ProcedureReturn 0 : EndIf
  *f\BaseSize   = Size
  *f\PointSize  = Size
  *f\FontName   = FontName
  *f\Style      = Style
  *f\PageBudget = #GLF_MAX_PAGES
  ; The font handle is KEPT. It used to be freed at the end of this procedure,
  ; which was correct when nothing could ever be rasterised again and is the
  ; single thing that made an on-demand cache impossible.
  *f\PBFont = LoadFont(#PB_Any, FontName, Size, Style)

  ; --- page 0: pinned, and it carries the ASCII ---------------------------
  *f\PageCount = 1
  *f\Pages[0]\Pinned = #True
  GLF_NewPageTexture(@*f\Pages[0])
  *f\TextureID = *f\Pages[0]\TextureID

  If *f\PBFont = 0 : ProcedureReturn *f : EndIf

  ; Two passes inside ONE drawing session: measure the shelves first so the
  ; scratch image is exactly as tall as the bake needs. The old code always
  ; allocated 1024x1024 (4 MB) per font whatever the size was.
  Protected i.i, cw.i, ch.i, x.i, y.i, maxh.i, needH.i
  Protected img.i = GLF_EnsureScratch(#GLF_PAGE_W, 64)
  If img = 0 : ProcedureReturn *f : EndIf

  x = 0 : y = 0 : maxh = 0
  If StartDrawing(ImageOutput(img))
    DrawingFont(FontID(*f\PBFont))
    *f\LineHeight = TextHeight("A")
    ; The face's REAL advance, measured over ten cells so a per-call rounding
    ; error cannot masquerade as the answer. Always recorded, even for a
    ; proportional font, because it is what CreateGLFontFixed() reports.
    *f\MeasuredAdvance = TextWidth("0000000000") / 10.0
    For i = 32 To 126
      cw = TextWidth(Chr(i)) : ch = TextHeight(Chr(i))
      ; The wrap test is "x + cw", NOT "x + cw + pad", because that is what
      ; the original bake used - and the shelf a glyph lands on decides which
      ; texels sit next to it, which with LINEAR filtering decides its edge
      ; pixels to within one LSB. Matching it exactly is what makes the two
      ; emulator panels come out pixel-for-pixel identical instead of merely
      ; indistinguishable.
      If x + cw > #GLF_PAGE_W
        x = 0 : y + maxh + #GLF_PAD : maxh = 0
      EndIf
      If ch > maxh : maxh = ch : EndIf
      x + cw + #GLF_PAD
    Next
    StopDrawing()
  EndIf
  needH = y + maxh + #GLF_PAD
  If needH < 8 : needH = 8 : EndIf
  If needH > #GLF_PAGE_H : needH = #GLF_PAGE_H : EndIf

  img = GLF_EnsureScratch(#GLF_PAGE_W, needH)
  If img = 0 : ProcedureReturn *f : EndIf
  Protected *buf = AllocateMemory(#GLF_PAGE_W * needH * 4)
  If *buf = 0 : ProcedureReturn *f : EndIf

  Protected *g.GLGlyph
  x = 0 : y = 0 : maxh = 0
  If StartDrawing(ImageOutput(img))
    DrawingMode(#PB_2DDrawing_AllChannels)
    Box(0, 0, #GLF_PAGE_W, needH, RGBA(0, 0, 0, 0))
    DrawingMode(#PB_2DDrawing_AlphaBlend | #PB_2DDrawing_Transparent)
    DrawingFont(FontID(*f\PBFont))
    For i = 32 To 126
      cw = TextWidth(Chr(i)) : ch = TextHeight(Chr(i))
      ; The wrap test is "x + cw", NOT "x + cw + pad", because that is what
      ; the original bake used - and the shelf a glyph lands on decides which
      ; texels sit next to it, which with LINEAR filtering decides its edge
      ; pixels to within one LSB. Matching it exactly is what makes the two
      ; emulator panels come out pixel-for-pixel identical instead of merely
      ; indistinguishable.
      If x + cw > #GLF_PAGE_W
        x = 0 : y + maxh + #GLF_PAD : maxh = 0
      EndIf
      If ch > maxh : maxh = ch : EndIf
      If y + ch <= needH
        DrawText(x, y, Chr(i), RGBA(255, 255, 255, 255))
      EndIf
      ; GLF_Slot, not GLF_Glyph: we are inside StartDrawing and the miss path
      ; opens its own drawing session.
      *g = GLF_Slot(*f, i)
      If *g And GLF_IsBlankCodepoint(i)
        ; The space. It is inside the baked range, it rasterises to nothing,
        ; and the old code still gave it a fully transparent quad on every
        ; draw - six vertices per space, blended against the framebuffer to
        ; produce exactly no change. Marking it BLANK skips the quad. The
        ; picture cannot differ, because a transparent quad contributes
        ; nothing; the emulator panels are full of spaces and their
        ; screenshots are the check.
        *g\State   = #GLF_BLANK
        *g\Width   = 0
        *g\Height  = 0
        *g\Advance = cw + (Size * 0.05)
        *g\Page    = 0
        *g\Gen     = 0
      ElseIf *g
        *g\Width   = cw
        *g\Height  = ch
        ; Advance = width + Size*0.05, UNCHANGED. Every layout in the shipped
        ; product is measured against this number; changing it here would move
        ; every column in both emulator panels. A genuinely constant advance is
        ; opt-in, through CreateGLFontFixed / GLFontSetFixedAdvance.
        *g\Advance = cw + (Size * 0.05)
        *g\u1 = x / (#GLF_PAGE_W * 1.0)
        *g\u2 = (x + cw) / (#GLF_PAGE_W * 1.0)
        *g\v1 = y / (#GLF_PAGE_H * 1.0)
        *g\v2 = (y + ch) / (#GLF_PAGE_H * 1.0)
        *g\Page  = 0
        *g\Gen   = 0
        *g\State = #GLF_RESIDENT
      EndIf
      x + cw + #GLF_PAD
    Next
    GLF_PackRect(0, 0, #GLF_PAGE_W, needH, *buf)
    StopDrawing()
  EndIf

  ; Hand the shelves to the packer so on-demand glyphs continue where the
  ; bake stopped, on the SAME page - one texture for ASCII plus the handful
  ; of accents a real document adds, which keeps them in one draw call.
  *f\Pages[0]\ShelfX = x
  *f\Pages[0]\ShelfY = y
  *f\Pages[0]\ShelfH = maxh
  *f\Pages[0]\Live   = 95

  glBindTexture_(#GL_TEXTURE_2D, *f\Pages[0]\TextureID)
  glPixelStorei_(#GL_UNPACK_ALIGNMENT, 1)
  glTexSubImage2D_(#GL_TEXTURE_2D, 0, 0, 0, #GLF_PAGE_W, needH,
                   #GLF_PIXELFORMAT, #GL_UNSIGNED_BYTE, *buf)
  FreeMemory(*buf)
  ProcedureReturn *f
EndProcedure

; ----------------------------------------------------------------------------
; CreateGLFontFixed()
; Description: The same font, but with a genuinely CONSTANT advance, so that
;              column <-> x is a multiply instead of a prefix sum.
;
; WHY THIS EXISTS. CreateGLFont sets Advance = Width + Size*0.05 for every
; glyph, so even a monospaced face comes out with an advance that varies by a
; fraction of a pixel per character. Over an 80-column line that accumulates,
; and the caret lands between the glyph you clicked and its neighbour - a
; defect that looks perfectly fine in a screenshot and is only ever found by a
; person clicking in the wrong place all afternoon.
;
; Parameters:
;   AdvanceOverride - 0.0 (the default) measures the face itself over ten "0"
;                     cells and rounds to a whole pixel, which keeps glyph
;                     quads on pixel boundaries. Pass a number to force one.
; Returns: A *GLFont, or 0.
; ----------------------------------------------------------------------------
Procedure.i CreateGLFontFixed(FontName.s, Size.i, Style.i = 0, AdvanceOverride.f = 0.0)
  Protected *f.GLFont = CreateGLFont(FontName, Size, Style)
  If *f = 0 : ProcedureReturn 0 : EndIf
  Protected adv.f = AdvanceOverride
  If adv <= 0.0
    adv = *f\MeasuredAdvance
    ; Whole pixels on purpose. A fractional advance puts every quad on a
    ; fractional texel with LINEAR filtering, and an editor full of slightly
    ; blurred, slightly uneven glyphs is a worse trade than a sub-pixel of
    ; accumulated error - which rounding here removes entirely anyway.
    adv = Round(adv, #PB_Round_Nearest)
  EndIf
  If adv < 1.0 : adv = 1.0 : EndIf
  *f\FixedAdvance = adv
  *f\SnapToPixel  = #True

  ; Re-stamp the advance of everything already baked. Glyphs cached later
  ; pick it up in GLF_Rasterise.
  Protected i.i, *g.GLGlyph
  For i = 32 To 126
    *g = GLF_Slot(*f, i)
    If *g : *g\Advance = adv : EndIf
  Next
  ProcedureReturn *f
EndProcedure

; --- Small accessors, so the host never reaches into the structure ---------

; > 0.0 when the font advances by a constant; 0.0 when it is proportional.
Procedure.f GLFontFixedAdvance(*f.GLFont)
  If Not *f : ProcedureReturn 0.0 : EndIf
  ProcedureReturn *f\FixedAdvance
EndProcedure

; What the face itself measures per cell, unrounded. Always available, even
; on a proportional font, where it is the width of a "0".
Procedure.f GLFontMeasuredAdvance(*f.GLFont)
  If Not *f : ProcedureReturn 0.0 : EndIf
  ProcedureReturn *f\MeasuredAdvance
EndProcedure

Procedure.f GLFontLineHeight(*f.GLFont)
  If Not *f : ProcedureReturn 0.0 : EndIf
  ProcedureReturn *f\LineHeight
EndProcedure

; Make an existing font fixed (or, with 0.0, proportional again). Only affects
; glyphs cached from here on plus the ASCII re-stamped below.
Procedure GLFontSetFixedAdvance(*f.GLFont, Advance.f)
  If Not *f : ProcedureReturn : EndIf
  *f\FixedAdvance = Advance
  Protected i.i, *g.GLGlyph
  For i = 32 To 126
    *g = GLF_Slot(*f, i)
    If *g
      If Advance > 0.0
        *g\Advance = Advance
      Else
        *g\Advance = *g\Width + (*f\BaseSize * 0.05)
      EndIf
    EndIf
  Next
EndProcedure

; Round each glyph's x to a whole pixel before it is drawn. Off by default -
; it changes where existing text lands by up to half a pixel.
Procedure GLFontSetSnapToPixel(*f.GLFont, On.b)
  If *f : *f\SnapToPixel = On : EndIf
EndProcedure

; Draw C0/C1 control characters as tofu instead of skipping them. Off by
; default: the emulator's serial pane renders raw bytes from the emulated
; program, and turning every stray 0x07 into a box would change a shipped
; picture. An EDITOR should turn it on - a control character hiding in a
; source file is exactly the thing you want to see.
Procedure GLFontSetShowControls(*f.GLFont, On.b)
  If *f : *f\ShowControls = On : EndIf
EndProcedure

; How many atlas pages this font may own before it starts recycling them.
; Clamped to [2, #GLF_MAX_PAGES] because page 0 is pinned and there must be at
; least one page left that eviction is allowed to take.
Procedure GLFontSetPageBudget(*f.GLFont, Pages.i)
  If Not *f : ProcedureReturn : EndIf
  If Pages < 2 : Pages = 2 : EndIf
  If Pages > #GLF_MAX_PAGES : Pages = #GLF_MAX_PAGES : EndIf
  *f\PageBudget = Pages
EndProcedure

; Diagnostics: pages in use, glyphs rasterised, pages recycled.
Procedure.i GLFontPageCount(*f.GLFont)
  If Not *f : ProcedureReturn 0 : EndIf
  ProcedureReturn *f\PageCount
EndProcedure
Procedure.i GLFontMisses(*f.GLFont)
  If Not *f : ProcedureReturn 0 : EndIf
  ProcedureReturn *f\Misses
EndProcedure
Procedure.i GLFontEvictions(*f.GLFont)
  If Not *f : ProcedureReturn 0 : EndIf
  ProcedureReturn *f\Evictions
EndProcedure

; Ask what happened to one codepoint: #GLF_EMPTY / #GLF_RESIDENT / #GLF_BLANK
; / #GLF_TOFU. This is how a test proves a fallback box was drawn rather than
; assuming it from a picture.
Procedure.i GLFontGlyphState(*f.GLFont, cp.i)
  If Not *f : ProcedureReturn #GLF_EMPTY : EndIf
  Protected *g.GLGlyph = GLF_Glyph(*f, cp)
  If *g = 0 : ProcedureReturn #GLF_EMPTY : EndIf
  ProcedureReturn *g\State
EndProcedure

; ============================================================================
; FONTS BY PIXEL HEIGHT, AND A CACHE KEYED BY THE SIZE ACTUALLY USED
; ============================================================================
; CreateGLFont takes POINTS, and in a DPI-aware process PureBasic scales a
; point size by the desktop factor - so "14" means different numbers of texels
; on different monitors. Every consumer in this repo works around that with its
; own private VFontSize() that divides the request by DesktopResolutionX(),
; and GlUIChrome.pbi carries a whole converge loop for the same reason. Three
; copies of one answer is how they drift.
;
; A RESOLUTION-NATIVE application needs the opposite contract anyway: it says
; how many PIXELS tall the text should be and the engine rasterises exactly
; that, because nothing downstream will scale it any more. Ask, measure the
; height the rasteriser really produced with the SAME TextHeight("A") that
; CreateGLFont measures with, and correct - at most six probes on an 8x8
; scratch image, no GL texture built until the answer is known.
; ============================================================================
Procedure.i GLFontPointsForPixelHeight(FontName.s, WantPixels.i, Style.i = 0)
  Protected pt.i = Round(WantPixels * 0.75, #PB_Round_Nearest)
  Protected pass.i, h.i, fnt.i, img.i, np.i
  If pt < 5 : pt = 5 : EndIf
  For pass = 1 To 6
    h = 0
    fnt = LoadFont(#PB_Any, FontName, pt, Style)
    img = CreateImage(#PB_Any, 8, 8, 32)
    If fnt And img And StartDrawing(ImageOutput(img))
      DrawingFont(FontID(fnt))
      h = TextHeight("A")
      StopDrawing()
    EndIf
    If img : FreeImage(img) : EndIf
    If fnt : FreeFont(fnt) : EndIf
    If h <= 0 : Break : EndIf
    If Abs(WantPixels - h) <= 1 : Break : EndIf
    np = Round(pt * (WantPixels / h), #PB_Round_Nearest)
    If np < 5 : np = 5 : EndIf
    If np = pt : Break : EndIf
    pt = np
  Next
  ProcedureReturn pt
EndProcedure

; A font whose LineHeight is WantPixels pixels, whatever the desktop is doing.
Procedure.i CreateGLFontPx(FontName.s, WantPixels.i, Style.i = 0)
  ProcedureReturn CreateGLFont(FontName, GLFontPointsForPixelHeight(FontName, WantPixels, Style), Style)
EndProcedure

; The same, with a genuinely constant advance - the editor's font.
Procedure.i CreateGLFontFixedPx(FontName.s, WantPixels.i, Style.i = 0, AdvanceOverride.f = 0.0)
  ProcedureReturn CreateGLFontFixed(FontName, GLFontPointsForPixelHeight(FontName, WantPixels, Style),
                                    Style, AdvanceOverride)
EndProcedure

; ----------------------------------------------------------------------------
; THE REGISTRY - one atlas per (face, pixel size, style, fixed), not per ask.
;
; A resolution-native IDE re-asks for its fonts whenever the DPI changes, the
; window moves between monitors, or the user changes the text size. Without a
; registry each of those calls CreateGLFont again and the old atlas - up to
; eight megabytes of it - is simply abandoned, because until this rewrite the
; engine had no FreeGLFont at all. Drag a window between two monitors a few
; times and the leak is measured in tens of megabytes.
;
; GLFontFor() hands back the same font for the same request. Each call stamps
; the entry; GLFontsPurgeUnused() then frees everything that has NOT been
; asked for since the previous purge. So the host's DPI-change handler is:
; re-acquire every font it wants, then purge - and whatever it no longer wants
; goes away without the host having to track what those were.
; ----------------------------------------------------------------------------
Structure GLFontRegEntry
  *f.GLFont
  Stamp.q
EndStructure
Global NewMap GLF_Registry.GLFontRegEntry()
Global GLF_RegStamp.q
Global GLF_PurgeMark.q

Procedure.i GLFontFor(FontName.s, PixelHeight.i, Style.i = 0, FixedAdvance.b = #False)
  Protected key.s = LCase(FontName) + "|" + Str(PixelHeight) + "|" + Str(Style) + "|" + Str(FixedAdvance)
  GLF_RegStamp + 1
  If FindMapElement(GLF_Registry(), key)
    GLF_Registry()\Stamp = GLF_RegStamp
    ProcedureReturn GLF_Registry()\f
  EndIf
  Protected *nf.GLFont
  If FixedAdvance
    *nf = CreateGLFontFixedPx(FontName, PixelHeight, Style)
  Else
    *nf = CreateGLFontPx(FontName, PixelHeight, Style)
  EndIf
  If *nf = 0 : ProcedureReturn 0 : EndIf
  AddMapElement(GLF_Registry(), key)
  GLF_Registry()\f = *nf
  GLF_Registry()\Stamp = GLF_RegStamp
  ProcedureReturn *nf
EndProcedure

Declare FreeGLFont(*f.GLFont)

; Free every registered font not asked for since the last purge. Returns how
; many went. The keys are collected FIRST and deleted afterwards rather than
; deleting inside the ForEach, because a map being mutated under its own
; iterator is not a thing to be clever about.
Procedure.i GLFontsPurgeUnused()
  Protected NewList doomed.s()
  Protected freed.i = 0
  ForEach GLF_Registry()
    If GLF_Registry()\Stamp <= GLF_PurgeMark
      AddElement(doomed()) : doomed() = MapKey(GLF_Registry())
    EndIf
  Next
  ForEach doomed()
    If FindMapElement(GLF_Registry(), doomed())
      FreeGLFont(GLF_Registry()\f)
      DeleteMapElement(GLF_Registry())
      freed + 1
    EndIf
  Next
  GLF_PurgeMark = GLF_RegStamp
  ProcedureReturn freed
EndProcedure

Procedure.i GLFontsRegistered()
  ProcedureReturn MapSize(GLF_Registry())
EndProcedure

Procedure FreeGLFont(*f.GLFont)
  If Not *f : ProcedureReturn : EndIf
  Protected i.i
  For i = 0 To *f\PageCount - 1
    If *f\Pages[i]\TextureID : glDeleteTextures_(1, @*f\Pages[i]\TextureID) : EndIf
  Next
  For i = 0 To #GLF_BLOCKS - 1
    If *f\Block[i] : FreeMemory(*f\Block[i]) : *f\Block[i] = 0 : EndIf
  Next
  If *f\PBFont : FreeFont(*f\PBFont) : *f\PBFont = 0 : EndIf
  Protected e.i
  For e = 0 To 3 : If *f\EastFont[e] > 0 : FreeFont(*f\EastFont[e]) : EndIf : *f\EastFont[e] = 0 : Next
  FreeStructure(*f)
EndProcedure

; ----------------------------------------------------------------------------
; GetGLTextWidth()
; Description: The width the SAME string would occupy if DrawGLText drew it.
;
; It shares GLF_Glyph with the renderer, which is the point: the old version
; carried its own copy of the 32..126 test, so a measurement and a picture
; could disagree and the alignment computed from the measurement was wrong in
; the same silent way.
; ----------------------------------------------------------------------------
Procedure.f GetGLTextWidth(*f.GLFont, Text.s)
  If Not *f Or Text = "" : ProcedureReturn 0.0 : EndIf

  ; The fixed-advance shortcut. An editor asks for this on every caret move
  ; and every selection drag, and on a monospaced font the answer is a
  ; multiply - there is no reason to walk the string for it.
  Protected n.i
  Protected *p.Character = @Text
  Protected cp.i, lo.i
  Protected TotalW.f = 0.0
  Protected *g.GLGlyph

  While *p\c
    cp = *p\c
    *p + SizeOf(Character)
    ; A codepoint above the BMP arrives as a surrogate pair. Decode it, or
    ; the two halves are two separate unrenderable characters.
    If cp >= $D800 And cp <= $DBFF And *p\c >= $DC00 And *p\c <= $DFFF
      lo = *p\c
      *p + SizeOf(Character)
      cp = $10000 + ((cp - $D800) << 10) + (lo - $DC00)
    EndIf
    If cp < 32 Or cp = $7F
      ; Tab, CR and LF are layout, not text - the host splits on them. Kept
      ; zero-width, exactly as before.
      If Not *f\ShowControls : Continue : EndIf
    EndIf
    If *f\FixedAdvance > 0.0
      TotalW + *f\FixedAdvance
      Continue
    EndIf
    *g = GLF_Glyph(*f, cp)
    If *g : TotalW + *g\Advance : EndIf
  Wend
  ProcedureReturn TotalW
EndProcedure

; ----------------------------------------------------------------------------
; GLTextXForColumn() / GLTextColumnForX()
; Description: Column <-> pixel, using the SAME arithmetic DrawGLText uses.
;
; THIS IS THE API THE EDITOR SHOULD USE, on a proportional font as well as a
; monospaced one. The fiddliest correctness area in a text editor is the point
; where a mouse x becomes a caret column, and the reliable way to get it wrong
; is for the editor to keep its own copy of the advance rule. On a fixed font
; both of these are O(1); on a proportional one they are a prefix sum, and the
; caller does not have to know which.
;
; Column is 0-based and counts CODEPOINTS, not UTF-16 units, so an astral
; character is one column.
; ----------------------------------------------------------------------------
Procedure.f GLTextXForColumn(*f.GLFont, Text.s, Col.i)
  If Not *f Or Col <= 0 : ProcedureReturn 0.0 : EndIf
  If *f\FixedAdvance > 0.0 : ProcedureReturn Col * *f\FixedAdvance : EndIf
  Protected *p.Character = @Text
  Protected cp.i, lo.i, n.i = 0
  Protected x.f = 0.0
  Protected *g.GLGlyph
  While *p\c And n < Col
    cp = *p\c
    *p + SizeOf(Character)
    If cp >= $D800 And cp <= $DBFF And *p\c >= $DC00 And *p\c <= $DFFF
      lo = *p\c : *p + SizeOf(Character)
      cp = $10000 + ((cp - $D800) << 10) + (lo - $DC00)
    EndIf
    n + 1
    If cp < 32 Or cp = $7F
      If Not *f\ShowControls : Continue : EndIf
    EndIf
    *g = GLF_Glyph(*f, cp)
    If *g : x + *g\Advance : EndIf
  Wend
  ProcedureReturn x
EndProcedure

Procedure.i GLTextColumnForX(*f.GLFont, Text.s, X.f)
  If Not *f Or X <= 0.0 : ProcedureReturn 0 : EndIf
  If *f\FixedAdvance > 0.0
    ; Half a cell, so the caret snaps to the nearer edge of the glyph the
    ; pointer is over rather than always to its left edge.
    Protected c.i = Int((X + *f\FixedAdvance * 0.5) / *f\FixedAdvance)
    Protected maxc.i = 0
    Protected *q.Character = @Text
    While *q\c : maxc + 1 : *q + SizeOf(Character) : Wend
    If c > maxc : c = maxc : EndIf
    ProcedureReturn c
  EndIf
  Protected *p.Character = @Text
  Protected cp.i, lo.i, n.i = 0
  Protected acc.f = 0.0
  Protected *g.GLGlyph
  While *p\c
    cp = *p\c
    *p + SizeOf(Character)
    If cp >= $D800 And cp <= $DBFF And *p\c >= $DC00 And *p\c <= $DFFF
      lo = *p\c : *p + SizeOf(Character)
      cp = $10000 + ((cp - $D800) << 10) + (lo - $DC00)
    EndIf
    Protected adv.f = 0.0
    If cp >= 32 And cp <> $7F Or *f\ShowControls
      *g = GLF_Glyph(*f, cp)
      If *g : adv = *g\Advance : EndIf
    EndIf
    If X < acc + adv * 0.5 : ProcedureReturn n : EndIf
    acc + adv
    n + 1
  Wend
  ProcedureReturn n
EndProcedure

; ----------------------------------------------------------------------------
; THE DRAW LOG - what was drawn, as a list, not as pixels
; ----------------------------------------------------------------------------
; A picture of text is not a reference: two machines rasterise the same face
; differently. What a UI DID draw is: which primitive, where, how big, in what
; colour, with which text and inside which clip. While the log is on,
; DrawGLBox, DrawGLText and DrawGLPolygon each add one entry, with the
; arguments as the caller passed them (canvas units, before the camera), and
; whatever sets the GL scissor for a canvas rectangle says so through
; GL_DrawLogClip (the UI kit's Neon_ScissorSet / Neon_ScissorClear do), so
; every entry carries the clip in force. A check compares the list; a port to
; another machine compares its own list with the same one.
;
; Off by default, and then the only cost is one test of a global per draw.
; Drawing is unchanged with it on: the log is kept beside the draw, not
; instead of it.
; ----------------------------------------------------------------------------
#GL_LOG_BOX    = 1
#GL_LOG_TEXT   = 2
#GL_LOG_POLY   = 3
#GL_LOG_CLIP   = 4             ; a clip was set (X, Y, W, H the canvas rectangle)
#GL_LOG_NOCLIP = 5             ; the clip was taken away

Structure GLDrawLogEntry
  Kind.i
  X.f : Y.f : W.f : H.f        ; box: as passed; text: origin, measured width, line height; poly: centre and radii
  R.f : G.f : B.f : A.f
  Text.s                       ; the text drawn (text entries)
  *Font.GLFont                 ; its face (text entries)
  Sides.i                      ; poly entries: sides; and Solid in bit 16
  Flags.i                      ; bit 0 Scaled, bit 1 IgnoreCamera
  Clip.b                       ; a clip was in force ...
  CX.f : CY.f : CW.f : CH.f    ; ... this canvas rectangle
EndStructure

Global GL_DrawLogOn.b
Global NewList GL_DrawLog.GLDrawLogEntry()
Global GL_LogClipOn.b, GL_LogClipX.f, GL_LogClipY.f, GL_LogClipW.f, GL_LogClipH.f

; Empty the log and start recording.
Procedure GL_DrawLogStart()
  ClearList(GL_DrawLog())
  GL_DrawLogOn = #True
EndProcedure

; Stop recording; the entries stay until the next start.
Procedure GL_DrawLogStop()
  GL_DrawLogOn = #False
EndProcedure

Procedure GL_DrawLogAdd(Kind.i, X.f, Y.f, W.f, H.f, R.f, G.f, B.f, A.f, Flags.i, Text.s = "", *Font = 0, Sides.i = 0)
  AddElement(GL_DrawLog())
  GL_DrawLog()\Kind = Kind
  GL_DrawLog()\X = X : GL_DrawLog()\Y = Y : GL_DrawLog()\W = W : GL_DrawLog()\H = H
  GL_DrawLog()\R = R : GL_DrawLog()\G = G : GL_DrawLog()\B = B : GL_DrawLog()\A = A
  GL_DrawLog()\Text = Text : GL_DrawLog()\Font = *Font : GL_DrawLog()\Sides = Sides
  GL_DrawLog()\Flags = Flags
  GL_DrawLog()\Clip = GL_LogClipOn
  GL_DrawLog()\CX = GL_LogClipX : GL_DrawLog()\CY = GL_LogClipY
  GL_DrawLog()\CW = GL_LogClipW : GL_DrawLog()\CH = GL_LogClipH
EndProcedure

; The clip now in force, in canvas units (On = #False: none). Kept whether or
; not the log is on, so a log started mid-frame still knows the clip.
Procedure GL_DrawLogClip(On.b, X.f = 0.0, Y.f = 0.0, W.f = 0.0, H.f = 0.0)
  GL_LogClipOn = On
  If On
    GL_LogClipX = X : GL_LogClipY = Y : GL_LogClipW = W : GL_LogClipH = H
  Else
    GL_LogClipX = 0 : GL_LogClipY = 0 : GL_LogClipW = 0 : GL_LogClipH = 0
  EndIf
  If GL_DrawLogOn
    If On
      GL_DrawLogAdd(#GL_LOG_CLIP, X, Y, W, H, 0, 0, 0, 0, 0)
    Else
      GL_DrawLogAdd(#GL_LOG_NOCLIP, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    EndIf
  EndIf
EndProcedure

; ----------------------------------------------------------------------------
; DrawGLText()
; Description: Renders text using the font's glyph cache.
; Parameters:
;   ScreenX, ScreenY - The top-left anchor point for the text.
;   Scaled           - If #True, maps to virtual BaseWidth/Height.
;   IgnoreCamera     - Defaults to #True (Sticks to screen for UI/HUD).
;
; Two behaviours changed, both of them removing a silent wrong answer:
;
;   1. A string longer than 256 characters used to be TRUNCATED, in silence -
;      `If Len > 256 : Len = 256`. A source line of 300 characters simply
;      stopped. The buffer is now flushed and refilled instead, so length is
;      unbounded.
;   2. The draw count was Len*6, the length of the STRING, not the number of
;      quads actually built. Every skipped character left six zeroed vertices
;      in the middle of the buffer that were still handed to the GPU. They
;      collapsed to a degenerate triangle and drew nothing, so it never
;      showed - but the engine was asking the driver to rasterise geometry it
;      had not written.
; ----------------------------------------------------------------------------
Procedure DrawGLText(*f.GLFont, ScreenX.f, ScreenY.f, Text.s, R.f=1.0, G.f=1.0, B.f=1.0, A.f=1.0, Scaled.b=#False, IgnoreCamera.b=#True)
  If Not *f Or Text = "" : ProcedureReturn : EndIf
  GL_StatTextCalls + 1
  If GL_DrawLogOn
    GL_DrawLogAdd(#GL_LOG_TEXT, ScreenX, ScreenY, GetGLTextWidth(*f, Text), *f\LineHeight, R, G, B, A,
                  Bool(Scaled) | (Bool(IgnoreCamera) << 1), Text, *f)
  EndIf

  Protected TW.f = Util_WinWidth, TH.f = Util_WinHeight
  If Scaled : TW = Util_BaseWidth : TH = Util_BaseHeight : EndIf
  If TW <= 0.0 Or TH <= 0.0 : ProcedureReturn : EndIf

  glUseProgram(Util_TextShader)
  glUniform4f(Util_TextLoc_Color, R, G, B, A)
  glActiveTexture(#GL_TEXTURE0)
  glUniform1i(Util_TextLoc_Tex, 0)
  glBindVertexArray(Util_TextVAO)
  glBindBuffer(#GL_ARRAY_BUFFER, Util_TextVBO)

  ; #GLF_BATCH_QUADS is the VBO's capacity in quads (24576 bytes / 96 bytes
  ; per quad). The buffer is flushed when it fills OR when the next glyph
  ; lives on a different atlas page.
  #GLF_BATCH_QUADS = 256
  ; ONE STAGING BUFFER FOR THE PROCESS, not one per call.
  ;
  ; The old code did AllocateMemory(Len*96) / FreeMemory on every single
  ; DrawGLText. Measured on an editor-shaped screen that is 392 malloc/free
  ; pairs per redraw, for a buffer whose maximum size is known at compile
  ; time and which is dead before the call returns. The first draft of this
  ; rewrite made it WORSE by allocating the full 24 KB every time regardless
  ; of the string length - which is how a "faster" rewrite quietly buys back
  ; its own gains.
  ;
  ; DrawGLText is not re-entrant (it holds no state across the call and
  ; nothing it calls can re-enter it), so one buffer is enough.
  If GLF_QuadBuf = 0
    GLF_QuadBuf = AllocateMemory(#GLF_BATCH_QUADS * 6 * 4 * 4)
    If GLF_QuadBuf = 0 : glBindVertexArray(0) : ProcedureReturn : EndIf
  EndIf
  Protected *Buffer = GLF_QuadBuf
  Protected *Ptr.Float = *Buffer
  Protected quads.i = 0, curPage.i = -1

  Protected CursorX.f = ScreenX, CursorY.f = ScreenY
  Protected *p.Character = @Text
  Protected cp.i, lo.i
  Protected *g.GLGlyph
  Protected W.f, H.f, RenderX.f, RenderY.f, RenderW.f, RenderH.f
  Protected nx1.f, ny1.f, nx2.f, ny2.f, u1.f, v1.f, u2.f, v2.f
  Protected CamCenterX.f = TW / 2.0, CamCenterY.f = TH / 2.0
  Protected tex.l

  While *p\c
    cp = *p\c
    *p + SizeOf(Character)
    If cp >= $D800 And cp <= $DBFF And *p\c >= $DC00 And *p\c <= $DFFF
      lo = *p\c
      *p + SizeOf(Character)
      cp = $10000 + ((cp - $D800) << 10) + (lo - $DC00)
    EndIf
    If cp < 32 Or cp = $7F
      If Not *f\ShowControls : Continue : EndIf
    EndIf

    *g = GLF_Glyph(*f, cp)
    If *g = 0 : Continue : EndIf
    If *g\State = #GLF_BLANK
      CursorX + *g\Advance
      Continue
    EndIf

    ; A page change forces a flush - one texture per draw call, always.
    If *g\Page <> curPage And quads > 0
      GLF_Clock + 1
      *f\Pages[curPage]\LastUse = GLF_Clock
      glBindTexture_(#GL_TEXTURE_2D, *f\Pages[curPage]\TextureID)
      CompilerIf #PB_Compiler_Processor = #PB_Processor_Arm64 Or #PB_Compiler_Processor = #PB_Processor_Arm32
        glBufferData(#GL_ARRAY_BUFFER, 24576, #Null, #GL_DYNAMIC_DRAW)
      CompilerEndIf
      glBufferSubData(#GL_ARRAY_BUFFER, 0, quads * 6 * 4 * 4, *Buffer)
      glDrawArrays_(#GL_TRIANGLES, 0, quads * 6)
      GL_StatDrawCalls + 1 : GL_StatTextDraws + 1 : GL_StatBufferUploads + 1 : GL_StatGlyphs + quads
      quads = 0 : *Ptr = *Buffer
    EndIf
    curPage = *g\Page

    W = *g\Width : H = *g\Height
    RenderX = CursorX : RenderY = CursorY : RenderW = W : RenderH = H
    If *f\SnapToPixel
      RenderX = Round(RenderX, #PB_Round_Nearest)
      RenderY = Round(RenderY, #PB_Round_Nearest)
    EndIf

    If Not IgnoreCamera
      RenderX = CamCenterX + ((RenderX - GL_CameraX - CamCenterX) * GL_CameraZoom)
      RenderY = CamCenterY + ((RenderY - GL_CameraY - CamCenterY) * GL_CameraZoom)
      RenderW = W * GL_CameraZoom : RenderH = H * GL_CameraZoom
    EndIf

    nx1 = (RenderX / TW) * 2.0 - 1.0 : ny1 = 1.0 - (RenderY / TH) * 2.0
    nx2 = ((RenderX + RenderW) / TW) * 2.0 - 1.0 : ny2 = 1.0 - ((RenderY + RenderH) / TH) * 2.0
    u1 = *g\u1 : v1 = *g\v1 : u2 = *g\u2 : v2 = *g\v2

    *Ptr\f = nx1 : *Ptr+4 : *Ptr\f = ny1 : *Ptr+4 : *Ptr\f = u1 : *Ptr+4 : *Ptr\f = v1 : *Ptr+4
    *Ptr\f = nx1 : *Ptr+4 : *Ptr\f = ny2 : *Ptr+4 : *Ptr\f = u1 : *Ptr+4 : *Ptr\f = v2 : *Ptr+4
    *Ptr\f = nx2 : *Ptr+4 : *Ptr\f = ny1 : *Ptr+4 : *Ptr\f = u2 : *Ptr+4 : *Ptr\f = v1 : *Ptr+4
    *Ptr\f = nx1 : *Ptr+4 : *Ptr\f = ny2 : *Ptr+4 : *Ptr\f = u1 : *Ptr+4 : *Ptr\f = v2 : *Ptr+4
    *Ptr\f = nx2 : *Ptr+4 : *Ptr\f = ny2 : *Ptr+4 : *Ptr\f = u2 : *Ptr+4 : *Ptr\f = v2 : *Ptr+4
    *Ptr\f = nx2 : *Ptr+4 : *Ptr\f = ny1 : *Ptr+4 : *Ptr\f = u2 : *Ptr+4 : *Ptr\f = v1 : *Ptr+4
    quads + 1
    CursorX + *g\Advance

    If quads >= #GLF_BATCH_QUADS
      GLF_Clock + 1
      *f\Pages[curPage]\LastUse = GLF_Clock
      glBindTexture_(#GL_TEXTURE_2D, *f\Pages[curPage]\TextureID)
      CompilerIf #PB_Compiler_Processor = #PB_Processor_Arm64 Or #PB_Compiler_Processor = #PB_Processor_Arm32
        glBufferData(#GL_ARRAY_BUFFER, 24576, #Null, #GL_DYNAMIC_DRAW)
      CompilerEndIf
      glBufferSubData(#GL_ARRAY_BUFFER, 0, quads * 6 * 4 * 4, *Buffer)
      glDrawArrays_(#GL_TRIANGLES, 0, quads * 6)
      GL_StatDrawCalls + 1 : GL_StatTextDraws + 1 : GL_StatBufferUploads + 1 : GL_StatGlyphs + quads
      quads = 0 : *Ptr = *Buffer
    EndIf
  Wend

  If quads > 0
    GLF_Clock + 1
    *f\Pages[curPage]\LastUse = GLF_Clock
    glBindTexture_(#GL_TEXTURE_2D, *f\Pages[curPage]\TextureID)
    CompilerIf #PB_Compiler_Processor = #PB_Processor_Arm64 Or #PB_Compiler_Processor = #PB_Processor_Arm32
      glBufferData(#GL_ARRAY_BUFFER, 24576, #Null, #GL_DYNAMIC_DRAW)
    CompilerEndIf
    glBufferSubData(#GL_ARRAY_BUFFER, 0, quads * 6 * 4 * 4, *Buffer)
    glDrawArrays_(#GL_TRIANGLES, 0, quads * 6)
    GL_StatDrawCalls + 1 : GL_StatTextDraws + 1 : GL_StatBufferUploads + 1 : GL_StatGlyphs + quads
  EndIf

  glBindVertexArray(0)
EndProcedure

; --- Instrumentation readout ------------------------------------------------
Procedure GL_StatsReset()
  GL_StatDrawCalls = 0 : GL_StatTextCalls = 0 : GL_StatTextDraws = 0
  GL_StatGlyphs = 0 : GL_StatBufferUploads = 0
EndProcedure

; ----------------------------------------------------------------------------
; DrawGLPolygon()
; Description: Draws mathematically perfect geometric shapes.
; Parameters:
;   RadiusX, RadiusY - Dimensions of the shape (make them equal for circles).
;   Sides            - Number of vertices (3=Triangle, 4=Diamond, 32=Circle).
;   Solid            - #True fills the shape, #False draws a wireframe outline.
;   IgnoreCamera     - Defaults to #False (Moves with the game world).
; ----------------------------------------------------------------------------
Procedure DrawGLPolygon(X.f, Y.f, RadiusX.f, RadiusY.f, Sides.i, R.f=1.0, G.f=1.0, B.f=1.0, A.f=1.0, Solid.b=#True, Scaled.b=#False, IgnoreCamera.b=#False)
  If Sides < 3 : ProcedureReturn : EndIf
  If GL_DrawLogOn
    GL_DrawLogAdd(#GL_LOG_POLY, X, Y, RadiusX, RadiusY, R, G, B, A, Bool(Scaled) | (Bool(IgnoreCamera) << 1), "", 0,
                  Sides | (Bool(Solid) << 16))
  EndIf
  glUseProgram(Util_ShapeShader) : glUniform4f(Util_ShapeLoc_Color, R, G, B, A) : glBindVertexArray(Util_ShapeVAO)
  Define TW.f = Util_WinWidth, TH.f = Util_WinHeight : If Scaled : TW = Util_BaseWidth : TH = Util_BaseHeight : EndIf
  
  ;CAMERA MATH
  If Not IgnoreCamera
    Define CamCenterX.f = TW / 2.0, CamCenterY.f = TH / 2.0
    X = CamCenterX + ((X - GL_CameraX - CamCenterX) * GL_CameraZoom)
    Y = CamCenterY + ((Y - GL_CameraY - CamCenterY) * GL_CameraZoom)
    RadiusX * GL_CameraZoom : RadiusY * GL_CameraZoom
  EndIf
  
  Define VertCount = Sides + 2, *Buffer = AllocateMemory(VertCount * 2 * 4), *Ptr.Float = *Buffer
  Define i, Angle.f, nx.f, ny.f
  If Solid
    *Ptr\f = (X / TW) * 2.0 - 1.0 : *Ptr+4 : *Ptr\f = 1.0 - (Y / TH) * 2.0 : *Ptr+4
  Else : VertCount = Sides : EndIf
  For i = 0 To Sides
    Angle = (i * 2.0 * #PI) / Sides
    nx = ((X + Cos(Angle) * RadiusX) / TW) * 2.0 - 1.0 : ny = 1.0 - ((Y + Sin(Angle) * RadiusY) / TH) * 2.0
    *Ptr\f = nx : *Ptr+4 : *Ptr\f = ny : *Ptr+4
  Next
  glBindBuffer(#GL_ARRAY_BUFFER, Util_ShapeVBO) 
  
  ; --- BUFFER ORPHANING (Raspberry Pi ARM Only) ---
  CompilerIf #PB_Compiler_Processor = #PB_Processor_Arm64 Or #PB_Compiler_Processor = #PB_Processor_Arm32
    glBufferData(#GL_ARRAY_BUFFER, 65536, #Null, #GL_DYNAMIC_DRAW)
  CompilerEndIf
  
  glBufferSubData(#GL_ARRAY_BUFFER, 0, VertCount * 8, *Buffer)
  If Solid : glDrawArrays_(#GL_TRIANGLE_FAN, 0, VertCount) : Else : glDrawArrays_(#GL_LINE_LOOP, 0, VertCount) : EndIf
  GL_StatDrawCalls + 1 : GL_StatBufferUploads + 1
  glBindVertexArray(0) : FreeMemory(*Buffer)
EndProcedure

; ----------------------------------------------------------------------------
; DrawGLBox()
; Description: High-speed drawing for standard untextured rectangles.
; Parameters:
;   W, H         - Width and Height.
;   IgnoreCamera - Defaults to #False (Moves with the game world).
; ----------------------------------------------------------------------------
Procedure DrawGLBox(X.f, Y.f, W.f, H.f, R.f=1.0, G.f=1.0, B.f=1.0, A.f=1.0, Scaled.b=#False, IgnoreCamera.b=#False)
  If GL_DrawLogOn : GL_DrawLogAdd(#GL_LOG_BOX, X, Y, W, H, R, G, B, A, Bool(Scaled) | (Bool(IgnoreCamera) << 1)) : EndIf
  glUseProgram(Util_ShapeShader) : glUniform4f(Util_ShapeLoc_Color, R, G, B, A) : glBindVertexArray(Util_ShapeVAO)
  Define TW.f = Util_WinWidth, TH.f = Util_WinHeight : If Scaled : TW = Util_BaseWidth : TH = Util_BaseHeight : EndIf
  
  ;CAMERA MATH 
  If Not IgnoreCamera
    Define CamCenterX.f = TW / 2.0, CamCenterY.f = TH / 2.0
    X = CamCenterX + ((X - GL_CameraX - CamCenterX) * GL_CameraZoom)
    Y = CamCenterY + ((Y - GL_CameraY - CamCenterY) * GL_CameraZoom)
    W * GL_CameraZoom : H * GL_CameraZoom
  EndIf
  
  Define nx1.f = (X / TW) * 2.0 - 1.0, ny1.f = 1.0 - (Y / TH) * 2.0
  Define nx2.f = ((X + W) / TW) * 2.0 - 1.0, ny2.f = 1.0 - ((Y + H) / TH) * 2.0
  Define *Buffer = AllocateMemory(12 * 4), *Ptr.Float = *Buffer
  *Ptr\f = nx1 : *Ptr+4 : *Ptr\f = ny1 : *Ptr+4 : *Ptr\f = nx1 : *Ptr+4 : *Ptr\f = ny2 : *Ptr+4 : *Ptr\f = nx2 : *Ptr+4 : *Ptr\f = ny1 : *Ptr+4
  *Ptr\f = nx1 : *Ptr+4 : *Ptr\f = ny2 : *Ptr+4 : *Ptr\f = nx2 : *Ptr+4 : *Ptr\f = ny2 : *Ptr+4 : *Ptr\f = nx2 : *Ptr+4 : *Ptr\f = ny1 : *Ptr+4
  glBindBuffer(#GL_ARRAY_BUFFER, Util_ShapeVBO) 
  
  ; --- BUFFER ORPHANING (Raspberry Pi ARM Only) ---
  CompilerIf #PB_Compiler_Processor = #PB_Processor_Arm64 Or #PB_Compiler_Processor = #PB_Processor_Arm32
    glBufferData(#GL_ARRAY_BUFFER, 65536, #Null, #GL_DYNAMIC_DRAW)
  CompilerEndIf
  
  glBufferSubData(#GL_ARRAY_BUFFER, 0, 48, *Buffer) 
  
  glDrawArrays_(#GL_TRIANGLES, 0, 6)
  GL_StatDrawCalls + 1 : GL_StatBufferUploads + 1
  glBindVertexArray(0) : FreeMemory(*Buffer)
EndProcedure

Structure GLStaticMesh : VAO.l : VBO.l : VertexCount.i : EndStructure
Procedure.i CreateGLStaticLines(Array Lines.f(1))
  Define *Mesh.GLStaticMesh = AllocateMemory(SizeOf(GLStaticMesh))
  *Mesh\VertexCount = (ArraySize(Lines()) + 1) / 2
  Define i, nx.f, ny.f, *Buffer = AllocateMemory(*Mesh\VertexCount * 8), *Ptr.Float = *Buffer
  For i = 0 To ArraySize(Lines()) Step 2
    nx = (Lines(i) / Util_BaseWidth) * 2.0 - 1.0 : ny = 1.0 - (Lines(i+1) / Util_BaseHeight) * 2.0
    *Ptr\f = nx : *Ptr+4 : *Ptr\f = ny : *Ptr+4
  Next
  glGenVertexArrays(1, @*Mesh\VAO) : glGenBuffers(1, @*Mesh\VBO)
  glBindVertexArray(*Mesh\VAO) : glBindBuffer(#GL_ARRAY_BUFFER, *Mesh\VBO)
  glBufferData(#GL_ARRAY_BUFFER, *Mesh\VertexCount * 8, *Buffer, #GL_STATIC_DRAW)
  glVertexAttribPointer(0, 2, #GL_FLOAT, #GL_FALSE, 2 * 4, #Null) : glEnableVertexAttribArray(0)
  glBindVertexArray(0) : FreeMemory(*Buffer)
  ProcedureReturn *Mesh
EndProcedure

Procedure DrawGLStaticLines(*Mesh.GLStaticMesh, R.f=1.0, G.f=1.0, B.f=1.0, A.f=1.0, LimitVertices.i = 0)
  If Not *Mesh : ProcedureReturn : EndIf
  glUseProgram(Util_ShapeShader) : glUniform4f(Util_ShapeLoc_Color, R, G, B, A) : glBindVertexArray(*Mesh\VAO)
  Define DrawCount = *Mesh\VertexCount
  If LimitVertices > 0 And LimitVertices < *Mesh\VertexCount : DrawCount = LimitVertices : EndIf
  glDrawArrays_(#GL_LINES, 0, DrawCount) : GL_StatDrawCalls + 1 : glBindVertexArray(0)
EndProcedure

; Procedure GL_ResizeFBO(Width.i, Height.i)
;   If Util_FBOTex
;     glBindTexture_(#GL_TEXTURE_2D, Util_FBOTex)
;     glTexImage2D_(#GL_TEXTURE_2D, 0, #GL_RGBA, Width, Height, 0, #GL_RGBA, #GL_UNSIGNED_BYTE, #Null)
;   EndIf
; EndProcedure

Procedure InitRetroCRT(Width.i, Height.i)
  ; 1. Generate the Framebuffer
  glGenFramebuffers(1, @Util_FBO)
  glBindFramebuffer(#GL_FRAMEBUFFER, Util_FBO)

  ; 2. Generate the blank texture
  glGenTextures_(1, @Util_FBOTex)
  glBindTexture_(#GL_TEXTURE_2D, Util_FBOTex)
  glTexImage2D_(#GL_TEXTURE_2D, 0, #GL_RGBA, Width, Height, 0, #GL_RGBA, #GL_UNSIGNED_BYTE, #Null)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MIN_FILTER, #GL_LINEAR)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MAG_FILTER, #GL_LINEAR)
  glFramebufferTexture2D(#GL_FRAMEBUFFER, #GL_COLOR_ATTACHMENT0, #GL_TEXTURE_2D, Util_FBOTex, 0)

  If glCheckFramebufferStatus(#GL_FRAMEBUFFER) <> 36053 ; GL_FRAMEBUFFER_COMPLETE
    MessageRequester("Error", "Your GPU does not support FBOs!")
  EndIf
  glBindFramebuffer(#GL_FRAMEBUFFER, 0) 

  ; 3. Compile the CRT Shader
  Define Vert.s = "#version 140" + #LF$ + "#extension GL_ARB_explicit_attrib_location : enable" + #LF$ + "layout (location = 0) in vec2 vertex;" + #LF$ + "layout (location = 1) in vec2 uv;" + #LF$ + "out vec2 TexCoords;" + #LF$ + "void main() { gl_Position = vec4(vertex.x, vertex.y, 0.0, 1.0); TexCoords = uv; }"

  Define Frag.s = "#version 140" + #LF$ + "out vec4 FragColor; in vec2 TexCoords; uniform sampler2D screenTex; uniform float time;" + #LF$ + 
  "void main() {" + #LF$ + 
  "  vec2 uv = TexCoords * 2.0 - 1.0;" + #LF$ + 
  "  uv += uv * dot(uv, uv) * 0.015;" + #LF$ + 
  "  uv = uv * 0.5 + 0.5;" + #LF$ + 
  "  if(uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) { FragColor = vec4(0.0,0.0,0.0,1.0); return; }" + #LF$ + 
  "  vec4 color = texture(screenTex, uv);" + #LF$ + 
  "  float scanline = sin(uv.y * 800.0 - (time * 10.0)) * 0.04;" + #LF$ + 
  "  color.rgb -= scanline;" + #LF$ + 
  "  color.rgb *= smoothstep(0.8, 0.3, distance(uv, vec2(0.5)));" + #LF$ + 
  "  FragColor = color;" + #LF$ + 
  "}"

  Util_PostShader = Util_CompileProgram(Vert, Frag)
  
  ; 3.5 Compile the Passthrough Shader
  Define FragPass.s = "#version 140" + #LF$ + "in vec2 TexCoords;" + #LF$ + "out vec4 FragColor;" + #LF$ + "uniform sampler2D screenTex;" + #LF$ + "void main() { FragColor = texture(screenTex, TexCoords); }"
  Util_PassShader = Util_CompileProgram(Vert, FragPass)
  
  
  Define *TexName = UTF8("screenTex") : Util_PostLoc_Tex = glGetUniformLocation(Util_PostShader, *TexName) : FreeMemory(*TexName)
  Define *TimeName = UTF8("time") : Util_PostLoc_Time = glGetUniformLocation(Util_PostShader, *TimeName) : FreeMemory(*TimeName)

  ; 4. Setup the Fullscreen Quad Geometry
  glGenVertexArrays(1, @Util_PostVAO) : glGenBuffers(1, @Util_PostVBO)
  glBindVertexArray(Util_PostVAO) : glBindBuffer(#GL_ARRAY_BUFFER, Util_PostVBO)
  Define *Quad = AllocateMemory(24 * 4) : Define *Ptr.Float = *Quad
  *Ptr\f = -1.0: *Ptr+4: *Ptr\f = -1.0: *Ptr+4: *Ptr\f = 0.0: *Ptr+4: *Ptr\f = 0.0: *Ptr+4
  *Ptr\f = 1.0: *Ptr+4: *Ptr\f = -1.0: *Ptr+4: *Ptr\f = 1.0: *Ptr+4: *Ptr\f = 0.0: *Ptr+4
  *Ptr\f = -1.0: *Ptr+4: *Ptr\f = 1.0: *Ptr+4: *Ptr\f = 0.0: *Ptr+4: *Ptr\f = 1.0: *Ptr+4
  *Ptr\f = -1.0: *Ptr+4: *Ptr\f = 1.0: *Ptr+4: *Ptr\f = 0.0: *Ptr+4: *Ptr\f = 1.0: *Ptr+4
  *Ptr\f = 1.0: *Ptr+4: *Ptr\f = -1.0: *Ptr+4: *Ptr\f = 1.0: *Ptr+4: *Ptr\f = 0.0: *Ptr+4
  *Ptr\f = 1.0: *Ptr+4: *Ptr\f = 1.0: *Ptr+4: *Ptr\f = 1.0: *Ptr+4: *Ptr\f = 1.0: *Ptr+4
  glBufferData(#GL_ARRAY_BUFFER, 96, *Quad, #GL_STATIC_DRAW)
  glVertexAttribPointer(0, 2, #GL_FLOAT, #GL_FALSE, 16, 0) : glEnableVertexAttribArray(0)
  glVertexAttribPointer(1, 2, #GL_FLOAT, #GL_FALSE, 16, 8) : glEnableVertexAttribArray(1)
  glBindVertexArray(0) : FreeMemory(*Quad)
EndProcedure

Procedure DrawRetroCRT(ElapsedSeconds.f)
  glUseProgram(Util_PostShader)
  glUniform1f(Util_PostLoc_Time, ElapsedSeconds)
  glActiveTexture(#GL_TEXTURE0)
  glBindTexture_(#GL_TEXTURE_2D, Util_FBOTex)
  glUniform1i(Util_PostLoc_Tex, 0)
  glBindVertexArray(Util_PostVAO)
  glDrawArrays_(#GL_TRIANGLES, 0, 6)
  GL_StatDrawCalls + 1
  glBindVertexArray(0)
EndProcedure

Procedure DrawPassthrough()
  glUseProgram(Util_PassShader)
  glActiveTexture(#GL_TEXTURE0)
  glBindTexture_(#GL_TEXTURE_2D, Util_FBOTex)
  glBindVertexArray(Util_PostVAO)
  glDrawArrays_(#GL_TRIANGLES, 0, 6)
  GL_StatDrawCalls + 1
  glBindVertexArray(0)
EndProcedure

;Call this from the main event loop when #PB_Event_SizeWindow is triggered
; ----------------------------------------------------------------------------
; GL_HandleResize()
; Description: Calculates aspect-correct letterboxing. Call this ONLY when 
;              the OS triggers a #PB_Event_SizeWindow event.
; Parameters:
;   GadgetID - The ID returned by OpenGLWindow().
; ----------------------------------------------------------------------------

Procedure GL_HandleResize(GadgetID.i)
  ; THE CLIENT AREA, NOT THE OUTER WINDOW.
  ;
  ; WindowWidth()/WindowHeight() return the OUTER size by default - the
  ; client area PLUS the borders and the title bar. Those values were then
  ; used for two things that both need the inner size:
  ;
  ;   ResizeGadget(GadgetID, 0, 0, CurW, CurH)   - sizes the GL canvas
  ;   the letterbox math below                    - sizes the viewport
  ;
  ; so the canvas was made taller than the area that is actually visible,
  ; by exactly the title bar plus one border. The bottom strip of the
  ; layout was drawn outside the client rectangle and simply never seen -
  ; on the emulator that is the row of totals under the Variables panel.
  ;
  ; Reported by sparrow2: the bottom was cut off until the window was
  ; maximized. It reads as a layout that is too tall for the window, which
  ; sends you looking at the layout; the layout was always right and the
  ; window it was being fitted into was mismeasured.
  ;
  ; #PB_Window_InnerCoordinate asks for the drawable area, which is what
  ; both users of these numbers meant all along.
  Define CurW = WindowWidth(Util_MainWindowID, #PB_Window_InnerCoordinate)
  Define CurH = WindowHeight(Util_MainWindowID, #PB_Window_InnerCoordinate)
  Define PhysW.i, PhysH.i

  ; On Windows, GetClientRect is the final authority for the drawable pixels.
  ; The window API and the GUI toolkit do not always agree during a maximized
  ; DPI transition: at 125% a 1920x1080 desktop was reported tall enough to
  ; scale the 1600x950 emulator from its width, putting the bottom 70 authored
  ; pixels (the control bar) below the real client. Using the OS client rect
  ; here, then converting only for ResizeGadget's logical units, makes the
  ; render viewport and the actually visible surface the same rectangle.
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected client.RECT
    If GetClientRect_(WindowID(Util_MainWindowID), @client)
      PhysW = client\right - client\left
      PhysH = client\bottom - client\top
      Protected dpiX.f = DesktopResolutionX()
      Protected dpiY.f = DesktopResolutionY()
      If dpiX <= 0.0 : dpiX = 1.0 : EndIf
      If dpiY <= 0.0 : dpiY = 1.0 : EndIf
      CurW = Round(PhysW / dpiX, #PB_Round_Nearest)
      CurH = Round(PhysH / dpiY, #PB_Round_Nearest)
    EndIf
  CompilerElse
    PhysW = CurW * Linux_DPIScale
    PhysH = CurH * Linux_DPIScale
  CompilerEndIf

  ; Prevent crashing or division by zero if the window is minimized (0x0)
  If CurW <= 0 Or CurH <= 0
    ProcedureReturn
  EndIf
  If PhysW <= 0 Or PhysH <= 0
    CompilerIf #PB_Compiler_OS = #PB_OS_Windows
      PhysW = DesktopScaledX(CurW) : PhysH = DesktopScaledY(CurH)
    CompilerElse
      PhysW = CurW * Linux_DPIScale : PhysH = CurH * Linux_DPIScale
    CompilerEndIf
  EndIf
  
  Util_WinWidth = CurW
  Util_WinHeight = CurH
  
  ;GL_ResizeFBO(CurW, CurH)
  
  ; Make the OpenGL canvas fill the ENTIRE physical window
  ResizeGadget(GadgetID, 0, 0, CurW, CurH)

  ; --- FIXED APPLICATION CANVAS: fill, do not letterbox ----------------
  If GL_ViewportMode = #GL_VIEWPORT_STRETCH
    GL_ViewportX = 0 : GL_ViewportY = 0
    GL_ViewportW = PhysW : GL_ViewportH = PhysH
    ProcedureReturn
  EndIf

  ; --- NATIVE: no canvas, no bars, no scaling ---------------------------
  ; The whole client area is the viewport and one canvas unit is one physical
  ; pixel, so a window twice as wide holds twice as much text at the same
  ; size instead of the same text at twice the size.
  If GL_ViewportMode = #GL_VIEWPORT_NATIVE
    GL_ViewportX = 0
    GL_ViewportY = 0
    GL_ViewportW = PhysW
    GL_ViewportH = PhysH
    If GL_ViewportW < 1 : GL_ViewportW = 1 : EndIf
    If GL_ViewportH < 1 : GL_ViewportH = 1 : EndIf
    ; Util_BaseWidth/Height ARE the viewport here. That is what makes
    ; MapPhysicalToVirtual (GlUI.pbi) come out as identity - it computes
    ; GL_ViewportW / Util_BaseWidth, and nothing there needs to change.
    Util_BaseWidth  = GL_ViewportW
    Util_BaseHeight = GL_ViewportH
    Util_WinWidth   = GL_ViewportW
    Util_WinHeight  = GL_ViewportH
    ProcedureReturn
  EndIf

  ; --- Aspect Correct Letterboxing Math ---
  Define TargetW.f = CurW
  Define TargetH.f = CurW * (Util_BaseHeight / Util_BaseWidth)
  
  If TargetH > CurH
    TargetH = CurH
    TargetW = CurH * (Util_BaseWidth / Util_BaseHeight)
  EndIf
  
  Define OffsetX.f = (CurW - TargetW) / 2.0
  Define OffsetY.f = (CurH - TargetH) / 2.0
  
  CompilerIf #PB_Compiler_OS = #PB_OS_Linux
    GL_ViewportX = OffsetX * Linux_DPIScale
    GL_ViewportY = OffsetY * Linux_DPIScale
    GL_ViewportW = TargetW * Linux_DPIScale
    GL_ViewportH = TargetH * Linux_DPIScale
  CompilerElse
    GL_ViewportX = DesktopScaledX(OffsetX)
    GL_ViewportY = DesktopScaledY(OffsetY)
    GL_ViewportW = DesktopScaledX(TargetW)
    GL_ViewportH = DesktopScaledY(TargetH)
  CompilerEndIf
EndProcedure

; ======================================================================
; RENDER TARGETS - an offscreen picture you draw INTO, then draw like a sprite
; ======================================================================
; Added 2026-10-27 for the Nintendo 64 emulator (its VI scales the console's
; framebuffer into one, and the window or full screen shows that). Nothing
; above this section was changed; a program that does not call these is
; exactly as before.
;
; WHY NOT InitRetroCRT: that framebuffer is a single global tied to the CRT
; post-process shader. These are any number of independent targets with no
; shader of their own.
;
; USE:
;     *Vi.GLRenderTarget = GL_CreateRenderTarget(640, 480)   ; linear filter
;     ...each frame:
;     GL_BeginRenderTarget(*Vi)          ; draw calls now land in *Vi, in its
;       glClear_(...)                    ; own pixels: Util_BaseWidth/Height,
;       DrawGLSprite(..., #True)         ; Util_WinWidth/Height and GL_Viewport*
;     GL_EndRenderTarget(*Vi)            ; are the target's until End
;     DrawGLSprite(@*Vi\Sprite, x, y, 0.0, k, ..., #True)   ; show it
;
; THE TRAPS:
;   - Begin / End must pair, and do not nest: End puts back the size
;     globals, the viewport and framebuffer 0 exactly as Begin found them.
;     A host that sizes its canvas once per frame (the 1:1 hosting of
;     GlUIChrome.pbi section 5a) is unaffected.
;   - Draw into the target with Scaled = #True: in the target, the canvas
;     IS the target (Util_BaseWidth/Height = its size), and logical = base.
;   - The texture's first row is the BOTTOM of the picture, like every
;     texture the engine draws, so *T\Sprite shows it upright.
;   - Neon chrome (scissors, menus) is not for use inside a target: it reads
;     the window's mouse and the window's scissor flip.
;   - GL_FreeRenderTarget before the GL context goes away.
; ======================================================================
Structure GLRenderTarget
  FBO.l
  Tex.l
  Width.i
  Height.i
  Sprite.GLSprite          ; the target as a sprite (TextureID = Tex)
  SavedBaseW.f : SavedBaseH.f : SavedWinW.f : SavedWinH.f
  SavedVX.i : SavedVY.i : SavedVW.i : SavedVH.i
EndStructure

Prototype GL_DeleteFramebuffers_Type(n.l, *framebuffers)
Global GL_DeleteFramebuffersFn.GL_DeleteFramebuffers_Type

; A target of Width x Height pixels, RGBA8. Linear = #True filters it when it is drawn larger or smaller.
; Returns 0 if the GPU has no framebuffer objects.
Procedure.i GL_CreateRenderTarget(Width.i, Height.i, Linear.i = #True)
  Protected *T.GLRenderTarget, f.i = #GL_NEAREST
  If Not glGenFramebuffers Or Not glBindFramebuffer Or Not glFramebufferTexture2D : ProcedureReturn 0 : EndIf
  *T = AllocateStructure(GLRenderTarget)
  If Linear : f = #GL_LINEAR : EndIf
  glGenTextures_(1, @*T\Tex)
  glBindTexture_(#GL_TEXTURE_2D, *T\Tex)
  glTexImage2D_(#GL_TEXTURE_2D, 0, #GL_RGBA, Width, Height, 0, #GL_RGBA, #GL_UNSIGNED_BYTE, #Null)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MIN_FILTER, f)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_MAG_FILTER, f)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_WRAP_S, #GL_CLAMP_TO_EDGE)
  glTexParameteri_(#GL_TEXTURE_2D, #GL_TEXTURE_WRAP_T, #GL_CLAMP_TO_EDGE)
  glGenFramebuffers(1, @*T\FBO)
  glBindFramebuffer(#GL_FRAMEBUFFER, *T\FBO)
  glFramebufferTexture2D(#GL_FRAMEBUFFER, #GL_COLOR_ATTACHMENT0, #GL_TEXTURE_2D, *T\Tex, 0)
  If glCheckFramebufferStatus And glCheckFramebufferStatus(#GL_FRAMEBUFFER) <> 36053   ; GL_FRAMEBUFFER_COMPLETE
    glBindFramebuffer(#GL_FRAMEBUFFER, 0)
    glDeleteTextures_(1, @*T\Tex) : FreeStructure(*T)
    ProcedureReturn 0
  EndIf
  glBindFramebuffer(#GL_FRAMEBUFFER, 0)
  *T\Width = Width : *T\Height = Height
  *T\Sprite\TextureID = *T\Tex : *T\Sprite\Width = Width : *T\Sprite\Height = Height
  ProcedureReturn *T
EndProcedure

; A new size (the contents are lost).
Procedure GL_ResizeRenderTarget(*T.GLRenderTarget, Width.i, Height.i)
  If Not *T : ProcedureReturn : EndIf
  glBindTexture_(#GL_TEXTURE_2D, *T\Tex)
  glTexImage2D_(#GL_TEXTURE_2D, 0, #GL_RGBA, Width, Height, 0, #GL_RGBA, #GL_UNSIGNED_BYTE, #Null)
  *T\Width = Width : *T\Height = Height : *T\Sprite\Width = Width : *T\Sprite\Height = Height
EndProcedure

; Draw calls go into *T, in its own pixels, until GL_EndRenderTarget.
Procedure GL_BeginRenderTarget(*T.GLRenderTarget)
  If Not *T : ProcedureReturn : EndIf
  *T\SavedBaseW = Util_BaseWidth : *T\SavedBaseH = Util_BaseHeight
  *T\SavedWinW = Util_WinWidth : *T\SavedWinH = Util_WinHeight
  *T\SavedVX = GL_ViewportX : *T\SavedVY = GL_ViewportY : *T\SavedVW = GL_ViewportW : *T\SavedVH = GL_ViewportH
  glBindFramebuffer(#GL_FRAMEBUFFER, *T\FBO)
  Util_BaseWidth = *T\Width : Util_BaseHeight = *T\Height
  Util_WinWidth = *T\Width : Util_WinHeight = *T\Height
  GL_ViewportX = 0 : GL_ViewportY = 0 : GL_ViewportW = *T\Width : GL_ViewportH = *T\Height
  glViewport_(0, 0, *T\Width, *T\Height)
EndProcedure

; Back to the window: framebuffer 0, and the size globals and viewport as GL_BeginRenderTarget found them.
Procedure GL_EndRenderTarget(*T.GLRenderTarget)
  If Not *T : ProcedureReturn : EndIf
  glBindFramebuffer(#GL_FRAMEBUFFER, 0)
  Util_BaseWidth = *T\SavedBaseW : Util_BaseHeight = *T\SavedBaseH
  Util_WinWidth = *T\SavedWinW : Util_WinHeight = *T\SavedWinH
  GL_ViewportX = *T\SavedVX : GL_ViewportY = *T\SavedVY : GL_ViewportW = *T\SavedVW : GL_ViewportH = *T\SavedVH
  glViewport_(GL_ViewportX, GL_ViewportY, GL_ViewportW, GL_ViewportH)
EndProcedure

Procedure GL_FreeRenderTarget(*T.GLRenderTarget)
  If Not *T : ProcedureReturn : EndIf
  If Not GL_DeleteFramebuffersFn : GL_DeleteFramebuffersFn = GetGLProc("glDeleteFramebuffers") : EndIf
  If GL_DeleteFramebuffersFn : GL_DeleteFramebuffersFn(1, @*T\FBO) : EndIf
  glDeleteTextures_(1, @*T\Tex)
  FreeStructure(*T)
EndProcedure

; ======================================================================
; HOST SERVICES - what an emulator needs from the OS beyond a window
; ======================================================================
; Added 2026-10-30 for the Nintendo 64 emulator, which until then called
; Win32 for these and so did not build on Linux. An application built on
; this engine calls THESE, never the OS: each has a Windows and a Linux
; branch here, and a program that does not call them is exactly as before.
;
;   GL_HostPrepare()                  first thing, before any window: on Linux the
;                                     X11 shield and XInitThreads (item 2 of
;                                     "HiDPI: THE FIVE THINGS"); on Windows
;                                     per-monitor v2 DPI awareness
;   GL_HostScaleRead(Gadget)          after the window: Linux_DPIScale from GTK
;   GL_Micros()                       a monotonic clock in microseconds
;   GL_PhysicalCores()                the host's physical cores (not hardware
;                                     threads) this process may run on
;   GL_ReserveZeroed(Bytes)           a large zeroed block whose pages the OS
;   GL_ReleaseReserved(*Mem, Bytes)   gives as they are first written (4 GB of
;                                     scaled framebuffer costs only what is drawn)
;   GL_KeyHeld(Key)                   is the key down NOW (not an event), Key a
;                                     #PB_Shortcut_ code; false if the keyboard
;                                     state cannot be read
;   GL_KeyName(Key)                   the keyboard's own name for a key
;   GL_KeysSnapshot()                 read the whole keyboard once (a frame);
;   GL_KeySnap(Key)                   then is Key down in that read
;   #GL_Key_*                         Shift / Control / Alt, their Left / Right,
;                                     and the punctuation keys, for both OSes
;   GL_KeyEventCode(Key)              a key code from the OpenGL gadget's
;                                     KeyDown / KeyUp event, made the same for
;                                     both: on Linux KeyUp gives a letter's
;                                     lower-case keysym ($61), KeyDown $41
;   GL_FullscreenEnter(Win)          borderless over the monitor the window is
;   GL_FullscreenLeave(Win)           on, no display-mode change; Leave puts the
;   GL_FullscreenIsOn()               window back exactly where it was
;   GL_FullscreenRect(*R.GLHostRect)  the monitor it covers, in physical pixels
;   GL_WindowRect(Win, *R.GLHostRect) the window's outer rectangle, physical pixels
;   GL_CursorShow(Win, Gadget, Show)  hide / show the pointer over the window
;   GL_ProgramBase()                  where the program is loaded: an
;                                     OnErrorAddress() minus this is the
;                                     offset to look up in the build
;   GL_SharedContextCreate()          a second GL context sharing textures and
;   GL_SharedContextBind(*C)          buffers with the CURRENT one, for a worker
;   GL_SharedContextFree(*C)          thread (Create on the window's thread with
;                                     its context current; Bind on the worker)
;   GL_AudioOpen(Rate, Pairs, Count)  16-bit stereo out: Count buffers of Pairs
;   GL_AudioNext()                    pairs; Next gives a buffer to fill (0 when
;   GL_AudioPlay(*Buffer)             all are queued), Play queues it
;   GL_AudioQueued()                  pairs played into the card and not yet heard
;   GL_AudioClose()
;   GL_NoPowerThrottling()            keep full speed with the window behind
;                                     another (Windows 11 EcoQoS; Linux nothing)
;   GL_TimerFine(On)                  Delay(1) waits about 1 ms, not 15.6 (Windows;
;                                     Linux timers are fine already)
;   GL_WorkArea(*R.GLHostRect)        the primary desktop minus its taskbars, in
;                                     LOGICAL units (what OpenWindow takes)
;   GL_ClientPixels(Win, *W, *H)      the window's inner size in PHYSICAL pixels
;   GL_WindowPlaceGet(Win, *R)        the window's normal (not maximized) place,
;   GL_WindowPlaceSet(Win, *R, Max)   and whether it is maximized; Set puts it back
;                                     and says #False (doing nothing) when that
;                                     place is on no monitor now
;   GL_PadRead(Port, *P.GLPadState)   an Xbox-layout pad (XInput bits, triggers
;                                     0-255, sticks -32768..32767 up positive)
;   GL_JoyRead(Id, *J.GLJoyState)     any other controller: 32 buttons, 6 axes
;                                     0-65535, the hat in hundredths of a degree
;                                     ($FFFF centred), its name
;
; THE TRAPS:
;   - Keys are #PB_Shortcut_ codes. On Windows they equal the virtual-key
;     codes; on Linux they are X keysyms. Store them as such in settings
;     files, and a file written on one OS maps differently on the other.
;   - LINUX, THE SHARED CONTEXT: GLX, so the host must run on X11 - the
;     GDK_BACKEND=x11 shield of "HiDPI: THE FIVE THINGS" item 2, which every
;     Linux host here already sets. The worker's context is current on a
;     16x16 pbuffer of the window context's own FBConfig: draw nothing to
;     the window from it. Xlib is called from two threads, so the host
;     must also call XInitThreads() before the first window (it is in the
;     shield block) - GL_HostPrepare() does both.
;   - LINUX, AUDIO: ALSA's "default" device (under WSLg and most desktops
;     that is PulseAudio/PipeWire behind it), non-blocking.
;   - LINUX, GL_PhysicalCores: counts distinct (package, core) pairs in
;     /proc/cpuinfo; it does not read the affinity mask.
;   - LINUX, PADS: the kernel joystick devices /dev/input/js0..15 (Id = N of
;     jsN). GL_PadRead takes the devices whose name has "box" in it (the
;     xpad driver's Xbox pads) in that layout; GL_JoyRead takes any.
;   - GL_WindowPlaceGet/Set: Windows gives physical pixels (the normal place
;     even while maximized); Linux gives the toolkit's units and, while
;     maximized, the maximized place. Store what Get gave and hand it to Set
;     on the same machine; do not mix it with OpenWindow sizes.
; ======================================================================

CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  ImportC ""
    GL_clock_gettime.l(clk.l, *ts) As "clock_gettime"
    GL_mmap(*addr, length.i, prot.l, flags.l, fd.l, offset.i) As "mmap"
    GL_munmap.l(*addr, length.i) As "munmap"
    GL_sched_getaffinity.l(pid.l, size.i, *mask) As "sched_getaffinity"
    GL_dl_iterate_phdr.l(*callback, *data) As "dl_iterate_phdr"
    GL_gtk_window_fullscreen(*window) As "gtk_window_fullscreen"
    GL_gtk_window_unfullscreen(*window) As "gtk_window_unfullscreen"
    GL_gtk_widget_get_window(*widget) As "gtk_widget_get_window"
    GL_gdk_window_set_cursor(*window, *cursor) As "gdk_window_set_cursor"
    GL_gdk_cursor_new_for_display(*display, type.l) As "gdk_cursor_new_for_display"
    GL_gdk_display_get_default() As "gdk_display_get_default"
    GL_gtk_widget_get_scale_factor.l(*widget) As "gtk_widget_get_scale_factor"
  EndImport
  ImportC "-lX11"
    GL_XInitThreads.l() As "XInitThreads"
    GL_XOpenDisplay(*name) As "XOpenDisplay"
    GL_XQueryKeymap.l(*display, *keys) As "XQueryKeymap"
    GL_XKeysymToKeycode(*display, keysym.i) As "XKeysymToKeycode"
    GL_XKeysymToString(keysym.i) As "XKeysymToString"
    GL_XFree.l(*data) As "XFree"
    GL_XSetErrorHandler(*handler) As "XSetErrorHandler"
    GL_XQueryExtension.l(*display, name.p-ascii, *major, *event, *error) As "XQueryExtension"
    GL_XCloseDisplay.l(*display) As "XCloseDisplay"
  EndImport
  ImportC "-lGL"
    GL_glXGetCurrentDisplay() As "glXGetCurrentDisplay"
    GL_glXGetCurrentContext() As "glXGetCurrentContext"
    GL_glXQueryContext.l(*display, *ctx, attribute.l, *value) As "glXQueryContext"
    GL_glXChooseFBConfig(*display, screen.l, *attribs, *count) As "glXChooseFBConfig"
    GL_glXCreateNewContext(*display, *config, renderType.l, *share, direct.l) As "glXCreateNewContext"
    GL_glXCreatePbuffer(*display, *config, *attribs) As "glXCreatePbuffer"
    GL_glXDestroyPbuffer(*display, pbuffer.i) As "glXDestroyPbuffer"
    GL_glXMakeContextCurrent.l(*display, drawable.i, readable.i, *ctx) As "glXMakeContextCurrent"
    GL_glXDestroyContext(*display, *ctx) As "glXDestroyContext"
  EndImport
  ImportC "-lasound"
    GL_snd_pcm_open.l(*pcm, name.p-ascii, stream.l, mode.l) As "snd_pcm_open"
    GL_snd_pcm_set_params.l(*pcm, format.l, access.l, channels.l, rate.l, resample.l, latency.l) As "snd_pcm_set_params"
    GL_snd_pcm_avail_update(*pcm) As "snd_pcm_avail_update"
    GL_snd_pcm_writei(*pcm, *buffer, frames.i) As "snd_pcm_writei"
    GL_snd_pcm_recover.l(*pcm, err.l, silent.l) As "snd_pcm_recover"
    GL_snd_pcm_drop.l(*pcm) As "snd_pcm_drop"
    GL_snd_pcm_delay.l(*pcm, *delay) As "snd_pcm_delay"
    GL_snd_pcm_close.l(*pcm) As "snd_pcm_close"
  EndImport
CompilerEndIf

Structure GLHostRect
  X.i : Y.i : W.i : H.i
EndStructure

; --- the host's start ---
CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  ; Some X servers (WSLg's, measured 2026-10-13 and 2026-10-31) refuse ONE optional
  ; GLX request while an OpenGL gadget is set up - GLXBadContextTag answering
  ; X_GLXVendorPrivate (minor 16), the kind used to set the swap interval - and the
  ; context works regardless. GDK's own X error handler ends the program on it, so
  ; no OpenGL gadget could open there. This handler lets exactly that error through
  ; and hands every other one to the handler it replaced, unchanged.
  Structure GLXErrorEvent
    type.l : pad.l
    *display
    resourceid.i
    serial.i
    error_code.a : request_code.a : minor_code.a
  EndStructure
  Global GL_XGlxOpcode.i, GL_XPrevHandler.i, GL_XIgnoredGlx.i
  ProcedureC.l GL_XErrorFilter(*display, *e.GLXErrorEvent)
    If GL_XGlxOpcode And *e\request_code = GL_XGlxOpcode And *e\minor_code = 16
      GL_XIgnoredGlx + 1
      ProcedureReturn 0
    EndIf
    If GL_XPrevHandler : ProcedureReturn CallCFunctionFast(GL_XPrevHandler, *display, *e) : EndIf
    ProcedureReturn 0
  EndProcedure
  Procedure GL_XErrorFilterInstall()
    Protected *dpy, major.l, ev.l, er.l
    If GL_XGlxOpcode = 0
      *dpy = GL_XOpenDisplay(0)                     ; the opcode is the server's, the same on every connection
      If *dpy
        If GL_XQueryExtension(*dpy, "GLX", @major, @ev, @er) : GL_XGlxOpcode = major : EndIf
        GL_XCloseDisplay(*dpy)
      EndIf
    EndIf
    Protected prev.i = GL_XSetErrorHandler(@GL_XErrorFilter())
    If prev <> @GL_XErrorFilter() : GL_XPrevHandler = prev : EndIf
  EndProcedure
CompilerEndIf

Procedure GL_HostPrepare()
  CompilerIf #PB_Compiler_OS = #PB_OS_Linux
    SetEnvironmentVariable("GDK_BACKEND", "x11")
    GL_XInitThreads()
    GL_XErrorFilterInstall()
  CompilerElseIf #PB_Compiler_OS = #PB_OS_Windows
    ; per-monitor v2 DPI awareness before any window (GlUIChrome.pbi, the HiDPI
    ; section): /DPIAWARE alone is only system-DPI aware, and Windows then
    ; bitmap-stretches the window on a monitor with a different scale.
    ; Loaded dynamically: the call exists from Windows 10 1607.
    Protected lib.i, fn.i
    lib = OpenLibrary(#PB_Any, "user32.dll")
    If lib
      fn = GetFunction(lib, "SetProcessDpiAwarenessContext")
      If fn : CallFunctionFast(fn, -4) : EndIf   ; DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2
      CloseLibrary(lib)
    EndIf
  CompilerEndIf
EndProcedure

Procedure GL_HostScaleRead(Gadget.i)
  CompilerIf #PB_Compiler_OS = #PB_OS_Linux
    Linux_DPIScale = GL_gtk_widget_get_scale_factor(GadgetID(Gadget))
    If Linux_DPIScale <= 0 : Linux_DPIScale = 1.0 : EndIf
  CompilerEndIf
EndProcedure

; --- the clock ---
Global GL_MicrosFreq.q
Procedure.q GL_Micros()
  Protected c.q
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    If GL_MicrosFreq = 0 : QueryPerformanceFrequency_(@GL_MicrosFreq) : EndIf
    QueryPerformanceCounter_(@c)
    ProcedureReturn c * 1000000 / GL_MicrosFreq
  CompilerElse
    Protected Dim ts.q(1)
    GL_clock_gettime(1, @ts(0))                     ; CLOCK_MONOTONIC: seconds, nanoseconds
    ProcedureReturn ts(0) * 1000000 + ts(1) / 1000
  CompilerEndIf
EndProcedure

; --- an event wait for idle applications ---
; GL_HostWait(Milliseconds) blocks in the toolkit until a window event or the deadline.
; It returns the event just like WaitWindowEvent: process it BEFORE calling WindowEvent again,
; so EventGadget/EventType and the rest still refer to that event. No polling or spin loop.
; A non-positive timeout is a non-blocking event read; callers use a positive deadline to sleep.
; PureBasic supplies the Windows message wait and the Linux GTK main-context wait here.
Procedure.i GL_HostWait(Milliseconds.i)
  If Milliseconds <= 0 : ProcedureReturn WindowEvent() : EndIf
  ProcedureReturn WaitWindowEvent(Milliseconds)
EndProcedure

; --- the cores ---
Procedure.i GL_PhysicalCores()
  Protected n.i
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    ; each core's mask of hardware threads (GetLogicalProcessorInformation) against the process's affinity
    Protected lib.i, fn.i, aff.i, sysaff.i, need.l, *buf, k.i
    lib = OpenLibrary(#PB_Any, "kernel32.dll")
    If lib
      fn = GetFunction(lib, "GetLogicalProcessorInformation")
      If fn And GetProcessAffinityMask_(GetCurrentProcess_(), @aff, @sysaff)
        CallFunctionFast(fn, 0, @need)
        If need > 0
          *buf = AllocateMemory(need)
          If *buf And CallFunctionFast(fn, *buf, @need)
            For k = 0 To need / 32 - 1             ; (32 bytes an entry: the mask, the relationship, its data)
              If PeekL(*buf + k * 32 + 8) = 0 And PeekI(*buf + k * 32) & aff : n + 1 : EndIf   ; RelationProcessorCore
            Next
          EndIf
          If *buf : FreeMemory(*buf) : EndIf
        EndIf
      EndIf
      CloseLibrary(lib)
    EndIf
  CompilerElse
    Protected f.i, line.s, pkg.s, NewMap seen.i()
    f = ReadFile(#PB_Any, "/proc/cpuinfo")
    If f
      While Not Eof(f)
        line = ReadString(f)
        If Left(line, 11) = "physical id" : pkg = Trim(StringField(line, 2, ":")) : EndIf
        If Left(line, 7) = "core id" : seen(pkg + "/" + Trim(StringField(line, 2, ":"))) = 1 : EndIf
      Wend
      CloseFile(f)
      n = MapSize(seen())
    EndIf
    ; THE AFFINITY (2026-11-02): /proc/cpuinfo is the whole machine; the process may be allowed fewer CPUs (taskset,
    ; cgroups, a container). sched_getaffinity says how many; two hardware threads a core, so half of them are
    ; cores - and never more than cpuinfo's cores. (An N64 emulator started cpuinfo's cores of spinning helpers on
    ; 4 allowed CPUs: 6% of real time.)
    Protected Dim aff.q(15), bits.i, i.i, w.q
    If GL_sched_getaffinity(0, 128, @aff(0)) = 0
      For i = 0 To 15
        w = aff(i)
        While w : bits + 1 : w & (w - 1) : Wend
      Next
      If bits > 0
        Protected cpus.i = CountCPUs(#PB_System_ProcessCPUs), allowed.i = bits
        If cpus > n And bits > 1 : allowed = (bits * n + cpus - 1) / cpus : EndIf   ; (SMT: cpus / n threads a core)
        If allowed < 1 : allowed = 1 : EndIf
        If allowed < n : n = allowed : EndIf
      EndIf
    EndIf
  CompilerEndIf
  If n < 1 Or n > CountCPUs(#PB_System_ProcessCPUs) : n = CountCPUs(#PB_System_ProcessCPUs) : EndIf
  ProcedureReturn n
EndProcedure

; --- large zeroed memory, committed as it is written ---
Procedure GL_ReserveZeroed(Bytes.i)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    ProcedureReturn VirtualAlloc_(0, Bytes, #MEM_RESERVE | #MEM_COMMIT, #PAGE_READWRITE)
  CompilerElse
    Protected *m = GL_mmap(0, Bytes, 3, $22, -1, 0)  ; PROT_READ|PROT_WRITE, MAP_PRIVATE|MAP_ANONYMOUS
    If *m = -1 : ProcedureReturn 0 : EndIf        ; (MAP_FAILED)
    ProcedureReturn *m
  CompilerEndIf
EndProcedure

Procedure GL_ReleaseReserved(*Mem, Bytes.i)
  If *Mem = 0 : ProcedureReturn : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    VirtualFree_(*Mem, 0, #MEM_RELEASE)
  CompilerElse
    GL_munmap(*Mem, Bytes)
  CompilerEndIf
EndProcedure

; --- keys ---
CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  Global *GL_KeyDisplay
CompilerEndIf

Procedure.i GL_KeyHeld(Key.i)
  If Key = 0 : ProcedureReturn #False : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    ProcedureReturn Bool(GetAsyncKeyState_(Key) & $8000)
  CompilerElse
    Protected Dim keys.a(31), code.i
    If *GL_KeyDisplay = 0 : *GL_KeyDisplay = GL_XOpenDisplay(0) : EndIf
    If *GL_KeyDisplay = 0 : ProcedureReturn #False : EndIf
    code = GL_XKeysymToKeycode(*GL_KeyDisplay, Key) & $FF
    If code = 0 : ProcedureReturn #False : EndIf
    GL_XQueryKeymap(*GL_KeyDisplay, @keys(0))
    ProcedureReturn Bool(keys(code >> 3) & (1 << (code & 7)))
  CompilerEndIf
EndProcedure

; Keys PureBasic has no #PB_Shortcut_ code for (modifiers alone, left/right
; sides, punctuation): the virtual-key code on Windows, the X keysym on Linux,
; the same codes GL_KeyHeld, GL_KeySnap, GL_KeyName and the OpenGL gadget's
; #PB_OpenGL_Key use. Shift / Control / Alt are either side on Windows; on
; Linux X has no either-side keysym, so they are the LEFT key there.
; PureBasic's own Linux #PB_Shortcut_LeftWindows ($5B, the '[' keysym),
; #PB_Shortcut_Capital and #PB_Shortcut_Menu (both 0) are wrong: use these.
CompilerIf #PB_Compiler_OS = #PB_OS_Windows
  #GL_Key_Shift        = $10 : #GL_Key_Control      = $11 : #GL_Key_Alt          = $12
  #GL_Key_ShiftLeft    = $A0 : #GL_Key_ShiftRight   = $A1
  #GL_Key_ControlLeft  = $A2 : #GL_Key_ControlRight = $A3
  #GL_Key_AltLeft      = $A4 : #GL_Key_AltRight     = $A5
  #GL_Key_CapsLock     = $14 : #GL_Key_SuperLeft    = $5B : #GL_Key_SuperRight   = $5C
  #GL_Key_Minus        = $BD : #GL_Key_Equals       = $BB
  #GL_Key_BracketLeft  = $DB : #GL_Key_BracketRight = $DD : #GL_Key_Backslash = $DC
  #GL_Key_Semicolon    = $BA : #GL_Key_Apostrophe   = $DE : #GL_Key_Grave     = $C0
  #GL_Key_Comma        = $BC : #GL_Key_Period       = $BE : #GL_Key_Slash     = $BF
CompilerElse
  #GL_Key_Shift        = $FFE1 : #GL_Key_Control      = $FFE3 : #GL_Key_Alt        = $FFE9
  #GL_Key_ShiftLeft    = $FFE1 : #GL_Key_ShiftRight   = $FFE2
  #GL_Key_ControlLeft  = $FFE3 : #GL_Key_ControlRight = $FFE4
  #GL_Key_AltLeft      = $FFE9 : #GL_Key_AltRight     = $FFEA
  #GL_Key_CapsLock     = $FFE5 : #GL_Key_SuperLeft    = $FFEB : #GL_Key_SuperRight   = $FFEC
  #GL_Key_Minus        = $2D   : #GL_Key_Equals       = $3D
  #GL_Key_BracketLeft  = $5B   : #GL_Key_BracketRight = $5D   : #GL_Key_Backslash = $5C
  #GL_Key_Semicolon    = $3B   : #GL_Key_Apostrophe   = $27   : #GL_Key_Grave     = $60
  #GL_Key_Comma        = $2C   : #GL_Key_Period       = $2E   : #GL_Key_Slash     = $2F
CompilerEndIf

; One read of the whole keyboard per frame, for a host that tests many keys:
; GL_KeysSnapshot() once, then GL_KeySnap(Key) per key answers from it (same
; codes as GL_KeyHeld). GL_KeyHeld costs one OS call - one X server round trip
; on Linux - per key; ~70 keys a frame that way cost 14 ms on Windows.
Global Dim GL_KeySnapState.a(255)
Procedure GL_KeysSnapshot()
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    If GetKeyboardState_(@GL_KeySnapState(0)) = 0 : FillMemory(@GL_KeySnapState(0), 256, 0) : EndIf
  CompilerElse
    If *GL_KeyDisplay = 0 : *GL_KeyDisplay = GL_XOpenDisplay(0) : EndIf
    If *GL_KeyDisplay = 0 : FillMemory(@GL_KeySnapState(0), 256, 0) : ProcedureReturn : EndIf
    GL_XQueryKeymap(*GL_KeyDisplay, @GL_KeySnapState(0))   ; 32 bytes: one bit per X keycode
  CompilerEndIf
EndProcedure

Procedure.i GL_KeySnap(Key.i)
  If Key = 0 : ProcedureReturn #False : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    If Key > 255 : ProcedureReturn #False : EndIf
    ProcedureReturn Bool(GL_KeySnapState(Key) & $80)
  CompilerElse
    Protected code.i
    If *GL_KeyDisplay = 0 : ProcedureReturn #False : EndIf
    code = GL_XKeysymToKeycode(*GL_KeyDisplay, Key) & $FF   ; answered from Xlib's cached keyboard map
    If code = 0 : ProcedureReturn #False : EndIf
    ProcedureReturn Bool(GL_KeySnapState(code >> 3) & (1 << (code & 7)))
  CompilerEndIf
EndProcedure

; Pass #PB_OpenGL_Key through this for every KeyDown and KeyUp. Measured under
; WSLg (PureBasic 6.41 Linux): 'a' comes as $41 (#PB_Shortcut_A) on KeyDown and
; as $61, the raw lower-case keysym, on KeyUp, so a key table never saw a letter
; released. On Windows $61-$7A are other keys (numpad, F-keys): left alone.
Procedure.i GL_KeyEventCode(Key.i)
  CompilerIf #PB_Compiler_OS = #PB_OS_Linux
    If Key >= $61 And Key <= $7A : ProcedureReturn Key - $20 : EndIf
  CompilerEndIf
  ProcedureReturn Key
EndProcedure

Procedure.s GL_KeyName(Key.i)
  If Key = 0 : ProcedureReturn "" : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected buf.s = Space(64), sc.i, ext.i
    Select Key                                   ; the keys whose scan code needs the extended bit to name right
      Case #VK_LEFT, #VK_RIGHT, #VK_UP, #VK_DOWN, #VK_PRIOR, #VK_NEXT, #VK_END, #VK_HOME, #VK_INSERT, #VK_DELETE, #VK_DIVIDE, #VK_NUMLOCK
        ext = 1 << 24
    EndSelect
    sc = MapVirtualKey_(Key, 0)
    If sc And GetKeyNameText_((sc << 16) | ext, @buf, 64) > 0 : ProcedureReturn buf : EndIf
    ProcedureReturn "Key " + Str(Key)
  CompilerElse
    Protected *s = GL_XKeysymToString(Key)
    If *s : ProcedureReturn PeekS(*s, -1, #PB_Ascii) : EndIf
    ProcedureReturn "Key " + Str(Key)
  CompilerEndIf
EndProcedure

; --- full screen ---
Global GL_FullOn.i, GL_FullMonX.i, GL_FullMonY.i, GL_FullMonW.i, GL_FullMonH.i
CompilerIf #PB_Compiler_OS = #PB_OS_Windows
  Global GL_FullPlace.WINDOWPLACEMENT, GL_FullStyle.i
CompilerElse
  ImportC ""
    GL_gdk_display_get_monitor_at_window(*display, *window) As "gdk_display_get_monitor_at_window"
    GL_gdk_monitor_get_geometry(*monitor, *rect) As "gdk_monitor_get_geometry"
    GL_gdk_monitor_get_scale_factor.l(*monitor) As "gdk_monitor_get_scale_factor"
  EndImport
CompilerEndIf

Procedure GL_FullscreenEnter(Win.i)
  If GL_FullOn : ProcedureReturn : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected hwnd.i = WindowID(Win), mi.MONITORINFO
    GL_FullPlace\length = SizeOf(WINDOWPLACEMENT)
    GetWindowPlacement_(hwnd, @GL_FullPlace)
    GL_FullStyle = GetWindowLongPtr_(hwnd, #GWL_STYLE)
    mi\cbSize = SizeOf(MONITORINFO)
    GetMonitorInfo_(MonitorFromWindow_(hwnd, #MONITOR_DEFAULTTONEAREST), @mi)
    GL_FullMonX = mi\rcMonitor\left : GL_FullMonY = mi\rcMonitor\top : GL_FullMonW = mi\rcMonitor\right - mi\rcMonitor\left : GL_FullMonH = mi\rcMonitor\bottom - mi\rcMonitor\top
    SetWindowLongPtr_(hwnd, #GWL_STYLE, (GL_FullStyle & ~#WS_OVERLAPPEDWINDOW) | #WS_POPUP)
    SetWindowPos_(hwnd, #HWND_TOP, mi\rcMonitor\left, mi\rcMonitor\top, mi\rcMonitor\right - mi\rcMonitor\left, mi\rcMonitor\bottom - mi\rcMonitor\top, #SWP_FRAMECHANGED | #SWP_NOOWNERZORDER | #SWP_SHOWWINDOW)
  CompilerElse
    Protected Dim g.l(3), *mon = GL_gdk_display_get_monitor_at_window(GL_gdk_display_get_default(), GL_gtk_widget_get_window(WindowID(Win))), sc.i = 1
    If *mon : GL_gdk_monitor_get_geometry(*mon, @g(0)) : sc = GL_gdk_monitor_get_scale_factor(*mon) : EndIf
    GL_FullMonX = g(0) * sc : GL_FullMonY = g(1) * sc : GL_FullMonW = g(2) * sc : GL_FullMonH = g(3) * sc
    GL_gtk_window_fullscreen(WindowID(Win))         ; GTK picks the window's monitor and keeps its placement
  CompilerEndIf
  GL_FullOn = 1
EndProcedure

Procedure GL_FullscreenLeave(Win.i)
  If GL_FullOn = 0 : ProcedureReturn : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected hwnd.i = WindowID(Win)
    SetWindowLongPtr_(hwnd, #GWL_STYLE, GL_FullStyle)
    SetWindowPlacement_(hwnd, @GL_FullPlace)
    SetWindowPos_(hwnd, 0, 0, 0, 0, 0, #SWP_NOMOVE | #SWP_NOSIZE | #SWP_NOZORDER | #SWP_NOOWNERZORDER | #SWP_FRAMECHANGED)
  CompilerElse
    GL_gtk_window_unfullscreen(WindowID(Win))
  CompilerEndIf
  GL_FullOn = 0
EndProcedure

Procedure.i GL_FullscreenIsOn()
  ProcedureReturn GL_FullOn
EndProcedure

Procedure GL_FullscreenRect(*R.GLHostRect)
  *R\X = GL_FullMonX : *R\Y = GL_FullMonY : *R\W = GL_FullMonW : *R\H = GL_FullMonH
EndProcedure

Procedure GL_WindowRect(Win.i, *R.GLHostRect)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected r.RECT
    GetWindowRect_(WindowID(Win), @r)
    *R\X = r\left : *R\Y = r\top : *R\W = r\right - r\left : *R\H = r\bottom - r\top
  CompilerElse
    Protected s.d = Linux_DPIScale
    If s <= 0 : s = 1.0 : EndIf
    *R\X = WindowX(Win, #PB_Window_FrameCoordinate) * s : *R\Y = WindowY(Win, #PB_Window_FrameCoordinate) * s
    *R\W = WindowWidth(Win, #PB_Window_FrameCoordinate) * s : *R\H = WindowHeight(Win, #PB_Window_FrameCoordinate) * s
  CompilerEndIf
EndProcedure
; --- the pointer ---
Global GL_CursorHidden.i
Procedure GL_CursorShow(Win.i, Gadget.i, Show.i)
  If Bool(Show) = Bool(GL_CursorHidden = 0) : ProcedureReturn : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    ShowCursor_(Bool(Show))
  CompilerElse
    Protected *gw = GL_gtk_widget_get_window(GadgetID(Gadget))
    If *gw
      If Show : GL_gdk_window_set_cursor(*gw, 0) : Else : GL_gdk_window_set_cursor(*gw, GL_gdk_cursor_new_for_display(GL_gdk_display_get_default(), -2)) : EndIf   ; GDK_BLANK_CURSOR
    EndIf
  CompilerEndIf
  GL_CursorHidden = Bool(Show = 0)
EndProcedure

; --- where the program is loaded ---
CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  Global GL_ProgramBaseAt.i
  ProcedureC.l GL_ProgramBaseCb(*info, size.i, *data)   ; dl_iterate_phdr: the first object is the program
    If GL_ProgramBaseAt = 0 : GL_ProgramBaseAt = PeekI(*info) : EndIf   ; dlpi_addr
    ProcedureReturn 1
  EndProcedure
CompilerEndIf

Procedure.i GL_ProgramBase()
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    ProcedureReturn GetModuleHandle_(0)
  CompilerElse
    If GL_ProgramBaseAt = 0 : GL_dl_iterate_phdr(@GL_ProgramBaseCb(), 0) : EndIf
    ProcedureReturn GL_ProgramBaseAt
  CompilerEndIf
EndProcedure

; --- a second GL context for a worker thread ---
Structure GLSharedContext
  Context.i
  Surface.i        ; Windows: the hidden window's DC; Linux: the pbuffer
  Window.i         ; Windows: the hidden window; Linux: the X display
  Error.s
EndStructure

Procedure GL_SharedContextFree(*C.GLSharedContext)
  If *C = 0 : ProcedureReturn : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    If *C\Context : wglDeleteContext_(*C\Context) : EndIf
    If *C\Surface : ReleaseDC_(*C\Window, *C\Surface) : EndIf
    If *C\Window : DestroyWindow_(*C\Window) : EndIf
  CompilerElse
    If *C\Context : GL_glXDestroyContext(*C\Window, *C\Context) : EndIf
    If *C\Surface : GL_glXDestroyPbuffer(*C\Window, *C\Surface) : EndIf
  CompilerEndIf
  FreeStructure(*C)
EndProcedure

; The context: *C with \Error "" on success. On failure \Error says why and the
; caller frees *C (its fields are what was made before it failed). With a
; context current it shares that one's objects; with none (a program with no
; window, such as a test run) it is a context of its own.
Procedure GL_SharedContextCreate()
  Protected *C.GLSharedContext = AllocateStructure(GLSharedContext)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected share.i = wglGetCurrentContext_(), dc.i = wglGetCurrentDC_(), pfd.PIXELFORMATDESCRIPTOR, fmt.i
    *C\Window = CreateWindowEx_(0, "STATIC", "gl worker", #WS_POPUP, 0, 0, 16, 16, 0, 0, GetModuleHandle_(0), 0)
    If *C\Window = 0 : *C\Error = "no window for the worker's context" : ProcedureReturn *C : EndIf
    *C\Surface = GetDC_(*C\Window)
    pfd\nSize = SizeOf(PIXELFORMATDESCRIPTOR) : pfd\nVersion = 1
    If share And dc
      fmt = GetPixelFormat_(dc) : DescribePixelFormat_(dc, fmt, SizeOf(PIXELFORMATDESCRIPTOR), @pfd)   ; the window's own format
    Else
      pfd\dwFlags = #PFD_DRAW_TO_WINDOW | #PFD_SUPPORT_OPENGL | #PFD_DOUBLEBUFFER : pfd\iPixelType = #PFD_TYPE_RGBA
      pfd\cColorBits = 32 : pfd\cDepthBits = 24 : pfd\iLayerType = #PFD_MAIN_PLANE
    EndIf
    fmt = ChoosePixelFormat_(*C\Surface, @pfd)
    If fmt = 0 Or SetPixelFormat_(*C\Surface, fmt, @pfd) = 0 : *C\Error = "no pixel format for the worker's context" : ProcedureReturn *C : EndIf
    *C\Context = wglCreateContext_(*C\Surface)
    If *C\Context = 0 : *C\Error = "the worker's context cannot be made" : ProcedureReturn *C : EndIf
    If share And wglShareLists_(share, *C\Context) = 0 : *C\Error = "the GL contexts cannot share" : ProcedureReturn *C : EndIf
  CompilerElse
    Protected *dpy = GL_glXGetCurrentDisplay(), *cur = GL_glXGetCurrentContext(), id.l, n.l, *cfgs, *cfg
    Protected Dim a.l(8)
    If *dpy And *cur
      GL_glXQueryContext(*dpy, *cur, $8013, @id)    ; GLX_FBCONFIG_ID: the window context's own
      a(0) = $8013 : a(1) = id : a(2) = 0
    Else
      *cur = 0 : *dpy = GL_XOpenDisplay(0)
      If *dpy = 0 : *C\Error = "no X display for a GL context (the host must run on X11)" : ProcedureReturn *C : EndIf
      a(0) = $8010 : a(1) = 4 : a(2) = $8011 : a(3) = 1 : a(4) = 0   ; GLX_DRAWABLE_TYPE pbuffer, GLX_RENDER_TYPE RGBA
    EndIf
    *C\Window = *dpy
    *cfgs = GL_glXChooseFBConfig(*dpy, 0, @a(0), @n)
    If *cfgs = 0 Or n < 1 : *C\Error = "the window context's FBConfig is not found" : ProcedureReturn *C : EndIf
    *cfg = PeekI(*cfgs) : GL_XFree(*cfgs)
    a(0) = $8041 : a(1) = 16 : a(2) = $8040 : a(3) = 16 : a(4) = 0   ; GLX_PBUFFER_WIDTH, GLX_PBUFFER_HEIGHT
    *C\Surface = GL_glXCreatePbuffer(*dpy, *cfg, @a(0))
    If *C\Surface = 0 : *C\Error = "no pbuffer for the worker's context" : ProcedureReturn *C : EndIf
    *C\Context = GL_glXCreateNewContext(*dpy, *cfg, $8014, *cur, #True)   ; GLX_RGBA_TYPE, sharing *cur, direct
    If *C\Context = 0 : *C\Error = "the worker's context cannot be made" : ProcedureReturn *C : EndIf
  CompilerEndIf
  ProcedureReturn *C
EndProcedure

; On the worker thread: its context current there. #True if it is.
Procedure.i GL_SharedContextBind(*C.GLSharedContext)
  If *C = 0 Or *C\Context = 0 : ProcedureReturn #False : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    ProcedureReturn Bool(wglMakeCurrent_(*C\Surface, *C\Context))
  CompilerElse
    ProcedureReturn Bool(GL_glXMakeContextCurrent(*C\Window, *C\Surface, *C\Surface, *C\Context))
  CompilerEndIf
EndProcedure

; --- sound out ---
Global GL_AudioPairs.i, GL_AudioCount.i, GL_AudioOn.i
CompilerIf #PB_Compiler_OS = #PB_OS_Windows
  Structure GLWaveFormat
    wFormatTag.w : nChannels.w : nSamplesPerSec.l : nAvgBytesPerSec.l : nBlockAlign.w : wBitsPerSample.w : cbSize.w
  EndStructure
  Structure GLWaveHeader
    *lpData : dwBufferLength.l : dwBytesRecorded.l : *dwUser : dwFlags.l : dwLoops.l : *lpNext : *reserved
  EndStructure
  Import "winmm.lib"
    GL_waveOutOpen(*handle, device.l, *format, callback.i, instance.i, flags.l) As "waveOutOpen"
    GL_waveOutPrepareHeader(handle.i, *header, size.l) As "waveOutPrepareHeader"
    GL_waveOutUnprepareHeader(handle.i, *header, size.l) As "waveOutUnprepareHeader"
    GL_waveOutWrite(handle.i, *header, size.l) As "waveOutWrite"
    GL_waveOutReset(handle.i) As "waveOutReset"
    GL_waveOutClose(handle.i) As "waveOutClose"
  EndImport
  Global GL_AudioHandle.i, *GL_AudioHeaders, *GL_AudioData
CompilerElse
  Global *GL_AudioPcm, *GL_AudioData
  ; Linux has more than one sound system: a sound server - PulseAudio, or PipeWire, which answers PulseAudio's
  ; clients (WSLg's is one: PULSE_SERVER names its socket) - or ALSA alone. GL_AudioOpen asks the server when one
  ; is there (its socket: PULSE_SERVER, or pulse/native or pipewire-0 under XDG_RUNTIME_DIR) and libpulse-simple
  ; loads (at run time: a system without it is not refused), else ALSA's default device. GL_AUDIO=alsa or
  ; GL_AUDIO=pulse chooses. GL_AudioDriver names what is in use: "PulseAudio", "PipeWire (PulseAudio)", "ALSA".
  Structure GLPaSampleSpec : format.l : rate.l : channels.a : EndStructure
  Structure GLPaBufferAttr : maxlength.l : tlength.l : prebuf.l : minreq.l : fragsize.l : EndStructure
  PrototypeC.i GLPaSimpleNew(*server, name.p-utf8, dir.l, *dev, stream.p-utf8, *ss, *map, *attr, *err)
  PrototypeC.l GLPaSimpleWrite(*s, *data, bytes.i, *err)
  PrototypeC.q GLPaSimpleLatency(*s, *err)
  PrototypeC.l GLPaSimpleFlush(*s, *err)
  PrototypeC GLPaSimpleFree(*s)
  Global GL_PaLib.i, *GL_Pa, GL_PaRate.i, GL_PaCap.i, GL_PaNew.GLPaSimpleNew, GL_PaWrite.GLPaSimpleWrite, GL_PaLatency.GLPaSimpleLatency
  Global GL_PaFlush.GLPaSimpleFlush, GL_PaFree.GLPaSimpleFree
  ; What the server still holds, counted here: the pairs written since the anchor less the time since it at the
  ; rate. The server's own latency cannot be used for this - it adds the sink's delay, a fixed 143 ms under WSLg,
  ; so the queue looked full for ever, nothing more was written, and almost every sample was dropped.
  Global GL_PaWritten.q, GL_PaT0.q
  Procedure.i GL_PaQueued()
    Protected q.q = GL_PaWritten - (ElapsedMilliseconds() - GL_PaT0) * GL_PaRate / 1000
    If q < 0 : GL_PaWritten = 0 : GL_PaT0 = ElapsedMilliseconds() : q = 0 : EndIf   ; (ran dry: count afresh from now)
    ProcedureReturn q
  EndProcedure
CompilerEndIf
Global GL_AudioDriver.s                           ; what plays the sound: "waveOut", "PulseAudio", "PipeWire (PulseAudio)", "ALSA", "" none

CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  ; The sound server's kind, if there is one to ask: "" none, else "PulseAudio" or "PipeWire (PulseAudio)".
  Procedure.s GL_AudioServer()
    Protected run.s = GetEnvironmentVariable("XDG_RUNTIME_DIR"), srv.s = GetEnvironmentVariable("PULSE_SERVER")
    If run <> "" And FileSize(run + "/pipewire-0") >= 0 : ProcedureReturn "PipeWire (PulseAudio)" : EndIf   ; (a socket: there, size 0)
    If srv <> "" : ProcedureReturn "PulseAudio" : EndIf
    If run <> "" And FileSize(run + "/pulse/native") >= 0 : ProcedureReturn "PulseAudio" : EndIf
    ProcedureReturn ""
  EndProcedure

  ; The stream on the sound server: 16-bit stereo at Rate, its buffer Pairs * Count pairs. #False: it cannot.
  Procedure.i GL_AudioOpenPulse(Rate.i, Pairs.i, Count.i)
    Protected ss.GLPaSampleSpec, at.GLPaBufferAttr, err.l
    If GL_PaLib = 0
      GL_PaLib = OpenLibrary(#PB_Any, "libpulse-simple.so.0")
      If GL_PaLib = 0 : ProcedureReturn #False : EndIf
      GL_PaNew = GetFunction(GL_PaLib, "pa_simple_new") : GL_PaWrite = GetFunction(GL_PaLib, "pa_simple_write")
      GL_PaLatency = GetFunction(GL_PaLib, "pa_simple_get_latency") : GL_PaFlush = GetFunction(GL_PaLib, "pa_simple_flush")
      GL_PaFree = GetFunction(GL_PaLib, "pa_simple_free")
    EndIf
    If GL_PaNew = 0 Or GL_PaWrite = 0 Or GL_PaLatency = 0 Or GL_PaFree = 0 : ProcedureReturn #False : EndIf
    ss\format = 3 : ss\rate = Rate : ss\channels = 2   ; PA_SAMPLE_S16LE, stereo
    ; The queue kept on the server: the buffers' worth, and at least 150 ms - a server takes the sound in bursts
    ; (WSLg's: 64 ms down to 21 between two writes), and a queue that ran under that went dry, the sound dropping.
    ; It starts playing at half of that (prebuf; at the server's default, the whole queue, it never began, as
    ; GL_AudioNext keeps it just under that).
    GL_PaCap = Pairs * Count : If GL_PaCap < Rate * 150 / 1000 : GL_PaCap = Rate * 150 / 1000 : EndIf
    at\maxlength = -1 : at\tlength = GL_PaCap * 4 : at\prebuf = (GL_PaCap / 2) * 4 : at\minreq = -1 : at\fragsize = -1
    *GL_Pa = GL_PaNew(#Null, GetFilePart(ProgramFilename()), 1, #Null, "playback", @ss, #Null, @at, @err)   ; PA_STREAM_PLAYBACK
    If *GL_Pa = 0 : ProcedureReturn #False : EndIf
    GL_PaRate = Rate : GL_PaWritten = 0 : GL_PaT0 = ElapsedMilliseconds()
    ProcedureReturn #True
  EndProcedure
CompilerEndIf

Procedure GL_AudioClose()
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected i.i
    If GL_AudioHandle
      GL_waveOutReset(GL_AudioHandle)
      For i = 0 To GL_AudioCount - 1 : GL_waveOutUnprepareHeader(GL_AudioHandle, *GL_AudioHeaders + i * SizeOf(GLWaveHeader), SizeOf(GLWaveHeader)) : Next
      GL_waveOutClose(GL_AudioHandle) : GL_AudioHandle = 0
    EndIf
    If *GL_AudioHeaders : FreeMemory(*GL_AudioHeaders) : *GL_AudioHeaders = 0 : EndIf
  CompilerElse
    If *GL_AudioPcm : GL_snd_pcm_drop(*GL_AudioPcm) : GL_snd_pcm_close(*GL_AudioPcm) : *GL_AudioPcm = 0 : EndIf
    If *GL_Pa : If GL_PaFlush : GL_PaFlush(*GL_Pa, #Null) : EndIf : GL_PaFree(*GL_Pa) : *GL_Pa = 0 : EndIf
  CompilerEndIf
  If *GL_AudioData : FreeMemory(*GL_AudioData) : *GL_AudioData = 0 : EndIf
  GL_AudioOn = 0 : GL_AudioDriver = ""
EndProcedure

; #True when the sound card is open.
Procedure.i GL_AudioOpen(Rate.i, Pairs.i, Count.i)
  GL_AudioClose()
  GL_AudioPairs = Pairs : GL_AudioCount = Count
  *GL_AudioData = AllocateMemory(Pairs * 4 * Count)
  If *GL_AudioData = 0 : ProcedureReturn #False : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected fmt.GLWaveFormat, i.i, *h.GLWaveHeader
    fmt\wFormatTag = 1 : fmt\nChannels = 2 : fmt\nSamplesPerSec = Rate : fmt\wBitsPerSample = 16
    fmt\nBlockAlign = 4 : fmt\nAvgBytesPerSec = Rate * 4
    If GL_waveOutOpen(@GL_AudioHandle, -1, @fmt, 0, 0, 0) <> 0 : GL_AudioHandle = 0 : GL_AudioClose() : ProcedureReturn #False : EndIf
    *GL_AudioHeaders = AllocateMemory(SizeOf(GLWaveHeader) * Count)
    For i = 0 To Count - 1
      *h = *GL_AudioHeaders + i * SizeOf(GLWaveHeader)
      *h\lpData = *GL_AudioData + i * Pairs * 4 : *h\dwBufferLength = Pairs * 4 : *h\dwFlags = 1   ; WHDR_DONE: free
    Next
  CompilerElse
    Protected want.s = LCase(GetEnvironmentVariable("GL_AUDIO")), server.s = GL_AudioServer()
    If want <> "alsa" And (server <> "" Or want = "pulse") And GL_AudioOpenPulse(Rate, Pairs, Count)
      GL_AudioDriver = server : If GL_AudioDriver = "" : GL_AudioDriver = "PulseAudio" : EndIf
    Else
      If GL_snd_pcm_open(@*GL_AudioPcm, "default", 0, 1) < 0 : *GL_AudioPcm = 0 : GL_AudioClose() : ProcedureReturn #False : EndIf   ; playback, non-blocking
      ; S16_LE, interleaved read/write, stereo; latency: the buffers' worth
      If GL_snd_pcm_set_params(*GL_AudioPcm, 2, 3, 2, Rate, 1, Pairs * Count * 1000000 / Rate) < 0 : GL_AudioClose() : ProcedureReturn #False : EndIf
      GL_AudioDriver = "ALSA"
    EndIf
  CompilerEndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows : GL_AudioDriver = "waveOut" : CompilerEndIf
  GL_AudioOn = 1
  ProcedureReturn #True
EndProcedure

; A buffer of Pairs pairs to fill and GL_AudioPlay, or 0 while all are queued.
Procedure GL_AudioNext()
  If GL_AudioOn = 0 : ProcedureReturn 0 : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected i.i, *h.GLWaveHeader
    For i = 0 To GL_AudioCount - 1
      *h = *GL_AudioHeaders + i * SizeOf(GLWaveHeader)
      If *h\dwFlags & 1                          ; WHDR_DONE
        If *h\dwFlags & 2 : GL_waveOutUnprepareHeader(GL_AudioHandle, *h, SizeOf(GLWaveHeader)) : EndIf   ; WHDR_PREPARED
        *h\dwFlags = 0
        ProcedureReturn *h\lpData
      EndIf
    Next
    ProcedureReturn 0
  CompilerElse
    If *GL_Pa                                    ; (the server: room while what it holds is under the buffers' worth)
      Protected lat.q = GL_PaQueued()
      If lat + GL_AudioPairs > GL_PaCap : ProcedureReturn 0 : EndIf
      ProcedureReturn *GL_AudioData
    EndIf
    Protected room.i = GL_snd_pcm_avail_update(*GL_AudioPcm)
    If room < 0 : GL_snd_pcm_recover(*GL_AudioPcm, room, 1) : ProcedureReturn 0 : EndIf
    If room < GL_AudioPairs : ProcedureReturn 0 : EndIf
    ProcedureReturn *GL_AudioData                ; (one scratch buffer: Play copies it to ALSA at once)
  CompilerEndIf
EndProcedure

Procedure GL_AudioPlay(*Buffer)
  If GL_AudioOn = 0 Or *Buffer = 0 : ProcedureReturn : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected *h.GLWaveHeader = *GL_AudioHeaders + ((*Buffer - *GL_AudioData) / (GL_AudioPairs * 4)) * SizeOf(GLWaveHeader)
    GL_waveOutPrepareHeader(GL_AudioHandle, *h, SizeOf(GLWaveHeader))
    GL_waveOutWrite(GL_AudioHandle, *h, SizeOf(GLWaveHeader))
  CompilerElse
    If *GL_Pa : GL_PaQueued() : GL_PaWrite(*GL_Pa, *Buffer, GL_AudioPairs * 4, #Null) : GL_PaWritten + GL_AudioPairs : ProcedureReturn : EndIf
    Protected r.i = GL_snd_pcm_writei(*GL_AudioPcm, *Buffer, GL_AudioPairs)
    If r < 0 : GL_snd_pcm_recover(*GL_AudioPcm, r, 1) : EndIf
  CompilerEndIf
EndProcedure

; Pairs given to GL_AudioPlay that the card has not played yet (0 = it has run
; dry). Divide by Pairs, rounding up, for buffers. A buffer GL_AudioNext handed
; out and not yet played is not counted.
Procedure.i GL_AudioQueued()
  If GL_AudioOn = 0 : ProcedureReturn 0 : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected i.i, n.i, *h.GLWaveHeader
    For i = 0 To GL_AudioCount - 1
      *h = *GL_AudioHeaders + i * SizeOf(GLWaveHeader)
      If *h\dwFlags & 3 = 2 : n + 1 : EndIf      ; WHDR_PREPARED, not WHDR_DONE: written, playing or waiting
    Next
    ProcedureReturn n * GL_AudioPairs
  CompilerElse
    If *GL_Pa : ProcedureReturn GL_PaQueued() : EndIf   ; (the pairs written less those played since: GL_PaQueued)
    Protected d.i                                ; snd_pcm_sframes_t: 8 bytes on x64
    If GL_snd_pcm_delay(*GL_AudioPcm, @d) < 0 : ProcedureReturn 0 : EndIf
    If d < 0 : d = 0 : EndIf
    ProcedureReturn d
  CompilerEndIf
EndProcedure

; --- power throttling ---
; Windows 11 EcoQoS slows a process whose window is behind another; a program
; keeping real time opts out once at start. Loaded at run time, so a Windows
; without the call skips it; Linux has no such throttling.
Procedure GL_NoPowerThrottling()
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected lib.i, fn.i, Dim st.l(2)
    lib = OpenLibrary(#PB_Any, "kernel32.dll")
    If lib
      fn = GetFunction(lib, "SetProcessInformation")
      If fn
        st(0) = 1 : st(1) = 1 : st(2) = 0          ; Version 1, ControlMask EXECUTION_SPEED, StateMask 0 = never throttle
        CallFunctionFast(fn, -1, 4, @st(0), 12)    ; GetCurrentProcess(), ProcessPowerThrottling
      EndIf
      CloseLibrary(lib)
    EndIf
  CompilerEndIf
EndProcedure

; --- the system timer ---
Procedure GL_TimerFine(On.i)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Static lib.i
    If lib = 0 : lib = OpenLibrary(#PB_Any, "winmm.dll") : EndIf
    If lib
      If On : CallFunction(lib, "timeBeginPeriod", 1) : Else : CallFunction(lib, "timeEndPeriod", 1) : EndIf
    EndIf
  CompilerEndIf
EndProcedure

; --- the desktop and the window's place ---

CompilerIf #PB_Compiler_OS = #PB_OS_Linux
  ImportC ""
    GL_gdk_display_get_primary_monitor(*display) As "gdk_display_get_primary_monitor"
    GL_gdk_display_get_monitor(*display, n.l) As "gdk_display_get_monitor"
    GL_gdk_monitor_get_workarea(*monitor, *rect) As "gdk_monitor_get_workarea"
  EndImport
CompilerEndIf

Procedure GL_WorkArea(*R.GLHostRect)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected wa.RECT, s.f = 1.0, lib.i, fn.i
    lib = OpenLibrary(#PB_Any, "user32.dll")
    If lib
      fn = GetFunction(lib, "GetDpiForSystem")
      If fn : s = CallFunctionFast(fn) / 96.0 : EndIf
      CloseLibrary(lib)
    EndIf
    If s < 1.0 : s = 1.0 : EndIf
    SystemParametersInfo_(#SPI_GETWORKAREA, 0, @wa, 0)
    *R\X = wa\left / s : *R\Y = wa\top / s : *R\W = (wa\right - wa\left) / s : *R\H = (wa\bottom - wa\top) / s
  CompilerElse
    Protected Dim g.l(3), *mon = GL_gdk_display_get_primary_monitor(GL_gdk_display_get_default())
    If *mon = 0 : *mon = GL_gdk_display_get_monitor(GL_gdk_display_get_default(), 0) : EndIf
    If *mon
      GL_gdk_monitor_get_workarea(*mon, @g(0))      ; GdkRectangle: x, y, width, height (application pixels)
      *R\X = g(0) : *R\Y = g(1) : *R\W = g(2) : *R\H = g(3)
    Else
      ExamineDesktops() : *R\X = 0 : *R\Y = 0 : *R\W = DesktopWidth(0) : *R\H = DesktopHeight(0)
    EndIf
  CompilerEndIf
EndProcedure

Procedure GL_ClientPixels(Win.i, *W.Integer, *H.Integer)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected r.RECT
    GetClientRect_(WindowID(Win), @r)
    *W\i = r\right - r\left : *H\i = r\bottom - r\top
  CompilerElse
    Protected s.d = Linux_DPIScale
    If s <= 0 : s = 1.0 : EndIf
    *W\i = WindowWidth(Win, #PB_Window_InnerCoordinate) * s : *H\i = WindowHeight(Win, #PB_Window_InnerCoordinate) * s
  CompilerEndIf
EndProcedure

; #True when the window is maximized.
Procedure.i GL_WindowPlaceGet(Win.i, *R.GLHostRect)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected wp.WINDOWPLACEMENT
    wp\length = SizeOf(WINDOWPLACEMENT)
    If GetWindowPlacement_(WindowID(Win), @wp) = 0 : ProcedureReturn #False : EndIf
    *R\X = wp\rcNormalPosition\left : *R\Y = wp\rcNormalPosition\top
    *R\W = wp\rcNormalPosition\right - wp\rcNormalPosition\left : *R\H = wp\rcNormalPosition\bottom - wp\rcNormalPosition\top
    ProcedureReturn Bool(wp\showCmd = #SW_SHOWMAXIMIZED)
  CompilerElse
    *R\X = WindowX(Win) : *R\Y = WindowY(Win) : *R\W = WindowWidth(Win) : *R\H = WindowHeight(Win)
    ProcedureReturn Bool(GetWindowState(Win) = #PB_Window_Maximize)
  CompilerEndIf
EndProcedure

Procedure.i GL_WindowPlaceSet(Win.i, *R.GLHostRect, Max.i)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected wp.WINDOWPLACEMENT, wr.RECT
    wr\left = *R\X : wr\top = *R\Y : wr\right = *R\X + *R\W : wr\bottom = *R\Y + *R\H
    If MonitorFromRect_(@wr, 0) = 0 : ProcedureReturn #False : EndIf   ; MONITOR_DEFAULTTONULL: on no monitor
    wp\length = SizeOf(WINDOWPLACEMENT) : GetWindowPlacement_(WindowID(Win), @wp)
    wp\rcNormalPosition = wr
    If Max : wp\showCmd = #SW_SHOWMAXIMIZED : Else : wp\showCmd = #SW_SHOWNORMAL : EndIf
    SetWindowPlacement_(WindowID(Win), @wp)
  CompilerElse
    Protected k.i, n.i = ExamineDesktops(), on.i
    For k = 0 To n - 1
      If *R\X + *R\W > DesktopX(k) And *R\X < DesktopX(k) + DesktopWidth(k) And *R\Y + *R\H > DesktopY(k) And *R\Y < DesktopY(k) + DesktopHeight(k) : on = 1 : EndIf
    Next
    If on = 0 : ProcedureReturn #False : EndIf
    ResizeWindow(Win, *R\X, *R\Y, *R\W, *R\H)
    If Max : SetWindowState(Win, #PB_Window_Maximize) : EndIf
  CompilerEndIf
  ProcedureReturn #True
EndProcedure

; --- game controllers ---
Structure GLPadState
  Buttons.u : LT.a : RT.a : LX.w : LY.w : RX.w : RY.w   ; (XInput's XINPUT_GAMEPAD, field for field)
EndStructure
Structure GLJoyState
  Buttons.l : Axis.l[6] : POV.l : Name.s
EndStructure

CompilerIf #PB_Compiler_OS = #PB_OS_Windows
  Prototype.l GL_ProtoXInputGetState(index.l, *state)
  Prototype.l GL_ProtoXInputSetState(index.l, *vibration)
  Prototype.l GL_ProtoJoyGetPosEx(id.l, *info)
  Prototype.l GL_ProtoJoyGetDevCaps(id.i, *caps, size.l)
  Global GL_XInputGetState.GL_ProtoXInputGetState, GL_JoyGetPosEx.GL_ProtoJoyGetPosEx, GL_JoyGetDevCaps.GL_ProtoJoyGetDevCaps, GL_PadLibsTried.i
  Global GL_XInputSetState.GL_ProtoXInputSetState
  Procedure GL_PadLibs()
    Protected lib.i
    If GL_PadLibsTried : ProcedureReturn : EndIf
    GL_PadLibsTried = 1
    lib = OpenLibrary(#PB_Any, "xinput1_4.dll")
    If lib = 0 : lib = OpenLibrary(#PB_Any, "xinput9_1_0.dll") : EndIf
    If lib : GL_XInputGetState = GetFunction(lib, "XInputGetState") : GL_XInputSetState = GetFunction(lib, "XInputSetState") : EndIf
    lib = OpenLibrary(#PB_Any, "winmm.dll")
    If lib : GL_JoyGetPosEx = GetFunction(lib, "joyGetPosEx") : GL_JoyGetDevCaps = GetFunction(lib, "joyGetDevCapsW") : EndIf
  EndProcedure
CompilerElse
  ImportC ""
    GL_open.l(path.p-ascii, flags.l) As "open"
    GL_read(fd.l, *buf, n.i) As "read"
    GL_close.l(fd.l) As "close"
    GL_ioctl.l(fd.l, request.i, *arg) As "ioctl"
    GL_errno() As "__errno_location"
    GL_write(fd.l, *buf, n.i) As "write"
  EndImport
  Structure GLJsDevice
    fd.l : tried.q : Buttons.q : Axis.l[8] : Name.s
  EndStructure
  Global Dim GL_Js.GLJsDevice(15)
  ; The device's events since the last call into its state; #False when it is not there (looked for again a second later).
  Procedure.i GL_JsPoll(id.i)
    Protected *d.GLJsDevice = @GL_Js(id), ev.q, v.i, num.i, *nm
    If *d\fd <= 0
      If ElapsedMilliseconds() < *d\tried : ProcedureReturn #False : EndIf
      *d\tried = ElapsedMilliseconds() + 1000
      *d\fd = GL_open("/dev/input/js" + Str(id), $800)   ; O_RDONLY | O_NONBLOCK
      If *d\fd <= 0 : *d\fd = 0 : ProcedureReturn #False : EndIf
      *d\Buttons = 0 : FillMemory(@*d\Axis[0], 32, 0)
      *nm = AllocateMemory(129)
      If GL_ioctl(*d\fd, $80806A13, *nm) > 0 : *d\Name = PeekS(*nm, -1, #PB_UTF8) : Else : *d\Name = "controller " + Str(id + 1) : EndIf   ; JSIOCGNAME(128)
      FreeMemory(*nm)
    EndIf
    Protected got.i
    Repeat
      got = GL_read(*d\fd, @ev, 8)                   ; js_event: time.l, value.w, type.a, number.a
      If got <> 8 : Break : EndIf
      v = PeekW(@ev + 4) : num = PeekA(@ev + 7)
      Select PeekA(@ev + 6) & $7F
        Case 1 : If num < 64 : If v : *d\Buttons | (1 << num) : Else : *d\Buttons & ~(1 << num) : EndIf : EndIf
        Case 2 : If num < 8 : *d\Axis[num] = v : EndIf
      EndSelect
    ForEver
    If got < 0 And PeekL(GL_errno()) <> 11           ; anything but EAGAIN (nothing new): unplugged
      GL_close(*d\fd) : *d\fd = 0 : ProcedureReturn #False
    EndIf
    ProcedureReturn #True
  EndProcedure
CompilerEndIf

; #True when an Xbox-layout pad answers on Port (0-3).
Procedure.i GL_PadRead(Port.i, *P.GLPadState)
  FillMemory(*P, SizeOf(GLPadState), 0)
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected Dim st.q(1)                             ; XINPUT_STATE: dwPacketNumber, then the pad
    GL_PadLibs()
    If GL_XInputGetState = 0 Or GL_XInputGetState(Port, @st(0)) <> 0 : ProcedureReturn #False : EndIf
    CopyMemory(@st(0) + 4, *P, SizeOf(GLPadState))
    ProcedureReturn #True
  CompilerElse
    Protected *d.GLJsDevice, b.q, hx.i, hy.i
    If Port < 0 Or Port > 15 Or GL_JsPoll(Port) = #False : ProcedureReturn #False : EndIf
    *d = @GL_Js(Port)
    If FindString(LCase(*d\Name), "box") = 0 : ProcedureReturn #False : EndIf
    b = *d\Buttons                                   ; xpad: A B X Y LB RB Back Start; axes LX LY LT RX RY RT hatX hatY
    If b & 1 : *P\Buttons | $1000 : EndIf : If b & 2 : *P\Buttons | $2000 : EndIf
    If b & 4 : *P\Buttons | $4000 : EndIf : If b & 8 : *P\Buttons | $8000 : EndIf
    If b & 16 : *P\Buttons | $100 : EndIf : If b & 32 : *P\Buttons | $200 : EndIf
    If b & 64 : *P\Buttons | $20 : EndIf : If b & 128 : *P\Buttons | $10 : EndIf
    hx = *d\Axis[6] : hy = *d\Axis[7]
    If hy < 0 : *P\Buttons | 1 : ElseIf hy > 0 : *P\Buttons | 2 : EndIf
    If hx < 0 : *P\Buttons | 4 : ElseIf hx > 0 : *P\Buttons | 8 : EndIf
    *P\LX = *d\Axis[0] : *P\LY = -1 - *d\Axis[1] : *P\RX = *d\Axis[3] : *P\RY = -1 - *d\Axis[4]   ; (Linux: down positive)
    *P\LT = (*d\Axis[2] + 32767) * 255 / 65534 : *P\RT = (*d\Axis[5] + 32767) * 255 / 65534
    ProcedureReturn #True
  CompilerEndIf
EndProcedure

; THE GAMEPAD'S VIBRATION (2026-11-02): pad Port's motors at Strength (0 off .. 65535 full), both motors alike.
; Windows: XInputSetState. Linux: the js device's event node (/sys/class/input/jsN/device/eventM) and a force-
; feedback rumble effect on it (EVIOCSFF uploads it - again with each strength - and an EV_FF event plays or stops
; it). A pad that cannot vibrate, or a node that will not open for writing, is left alone.
CompilerIf #PB_Compiler_OS <> #PB_OS_Windows
  Global GL_FfFd.l = -1, GL_FfPort.i = -1, GL_FfId.i = -1
  Procedure GL_FfOpen(Port.i)
    Protected d.i, n.s
    If GL_FfFd > 0 : GL_close(GL_FfFd) : EndIf
    GL_FfFd = -1 : GL_FfId = -1 : GL_FfPort = Port
    d = ExamineDirectory(#PB_Any, "/sys/class/input/js" + Str(Port) + "/device/", "event*")
    If d
      While NextDirectoryEntry(d)
        n = DirectoryEntryName(d)
        If Left(n, 5) = "event" : GL_FfFd = GL_open("/dev/input/" + n, $802) : Break : EndIf   ; O_RDWR | O_NONBLOCK
      Wend
      FinishDirectory(d)
    EndIf
    If GL_FfFd <= 0 : GL_FfFd = -1 : EndIf
  EndProcedure
CompilerEndIf
Procedure GL_PadRumble(Port.i, Strength.i)
  If Strength < 0 : Strength = 0 : ElseIf Strength > 65535 : Strength = 65535 : EndIf
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected vib.l
    GL_PadLibs()
    If GL_XInputSetState = 0 Or Port < 0 Or Port > 3 : ProcedureReturn : EndIf
    vib = Strength | (Strength << 16)                ; XINPUT_VIBRATION: the left (low-frequency) and right motors
    GL_XInputSetState(Port, @vib)
  CompilerElse
    Protected *e = AllocateMemory(48), *ev = AllocateMemory(24)
    If Port < 0 Or Port > 15 : FreeMemory(*e) : FreeMemory(*ev) : ProcedureReturn : EndIf
    If Port <> GL_FfPort : GL_FfOpen(Port) : EndIf
    If GL_FfFd > 0
      If Strength
        PokeU(*e, $50) : PokeW(*e + 2, GL_FfId)      ; struct ff_effect: FF_RUMBLE, the id (-1: a new one), replay length 0 (on until stopped)
        PokeU(*e + 16, Strength) : PokeU(*e + 18, Strength)   ; strong and weak magnitude
        If GL_ioctl(GL_FfFd, $40304580, *e) >= 0     ; EVIOCSFF
          GL_FfId = PeekW(*e + 2)
          PokeU(*ev + 16, $15) : PokeU(*ev + 18, GL_FfId) : PokeL(*ev + 20, 1)   ; struct input_event: EV_FF, the effect, play
          GL_write(GL_FfFd, *ev, 24)
        EndIf
      ElseIf GL_FfId >= 0
        PokeU(*ev + 16, $15) : PokeU(*ev + 18, GL_FfId) : PokeL(*ev + 20, 0)       ; stop
        GL_write(GL_FfFd, *ev, 24)
      EndIf
    EndIf
    FreeMemory(*e) : FreeMemory(*ev)
  CompilerEndIf
EndProcedure

; #True when controller Id (0-15) answers.
Procedure.i GL_JoyRead(Id.i, *J.GLJoyState)
  Protected k.i
  *J\Buttons = 0 : *J\POV = $FFFF : *J\Name = ""
  For k = 0 To 5 : *J\Axis[k] = 32767 : Next
  CompilerIf #PB_Compiler_OS = #PB_OS_Windows
    Protected j.JOYINFOEX, *caps
    GL_PadLibs()
    If GL_JoyGetPosEx = 0 : ProcedureReturn #False : EndIf
    j\dwSize = SizeOf(JOYINFOEX) : j\dwFlags = $FF   ; JOY_RETURNALL
    If GL_JoyGetPosEx(Id, @j) <> 0 : ProcedureReturn #False : EndIf
    *J\Buttons = j\dwButtons
    *J\Axis[0] = j\dwXpos & $FFFF : *J\Axis[1] = j\dwYpos & $FFFF : *J\Axis[2] = j\dwZpos & $FFFF
    *J\Axis[3] = j\dwRpos & $FFFF : *J\Axis[4] = j\dwUpos & $FFFF : *J\Axis[5] = j\dwVpos & $FFFF
    *J\POV = j\dwPOV & $FFFF
    *J\Name = "controller " + Str(Id + 1)
    *caps = AllocateMemory(1024)
    If GL_JoyGetDevCaps And GL_JoyGetDevCaps(Id, *caps, 1024) = 0 : *J\Name = Trim(PeekS(*caps + 4, 32, #PB_Unicode)) : EndIf
    FreeMemory(*caps)
  CompilerElse
    Protected *d.GLJsDevice, hx.i, hy.i
    If Id < 0 Or Id > 15 Or GL_JsPoll(Id) = #False : ProcedureReturn #False : EndIf
    *d = @GL_Js(Id)
    *J\Buttons = *d\Buttons & $FFFFFFFF : *J\Name = *d\Name
    For k = 0 To 5 : *J\Axis[k] = *d\Axis[k] + 32767 : Next
    hx = *d\Axis[6] : hy = *d\Axis[7]                ; the hat as two axes: to hundredths of a degree from up
    If hx Or hy
      If hy < 0 And hx = 0 : *J\POV = 0 : ElseIf hy < 0 And hx > 0 : *J\POV = 4500 : ElseIf hy = 0 And hx > 0 : *J\POV = 9000
      ElseIf hy > 0 And hx > 0 : *J\POV = 13500 : ElseIf hy > 0 And hx = 0 : *J\POV = 18000 : ElseIf hy > 0 And hx < 0 : *J\POV = 22500
      ElseIf hy = 0 And hx < 0 : *J\POV = 27000 : Else : *J\POV = 31500 : EndIf
    EndIf
  CompilerEndIf
  ProcedureReturn #True
EndProcedure


; Persistent blocking worker. Create/start/wait/close belong to one owner thread.
; Job data is owned by the callback from Start through Wait; semaphore handoff
; publishes its writes. Callbacks must not call UI functions. Build with /THREAD.
Prototype GLWorkFn(*data)
Structure GLWorkerS
  fn.GLWorkFn
  *data
  thread.i
  go.i
  done.i
  busy.i
  stop.i
EndStructure
Procedure GL_WorkerLoop(*w.GLWorkerS)
  Repeat
    WaitSemaphore(*w\go)
    If *w\stop : Break : EndIf
    *w\fn(*w\data)
    SignalSemaphore(*w\done)
  ForEver
EndProcedure
Procedure.i GL_WorkerCreate(fn.GLWorkFn, *data)
  Protected *w.GLWorkerS = AllocateMemory(SizeOf(GLWorkerS))
  If Not *w : ProcedureReturn 0 : EndIf
  *w\fn = fn : *w\data = *data
  *w\go = CreateSemaphore() : *w\done = CreateSemaphore()
  If *w\go And *w\done : *w\thread = CreateThread(@GL_WorkerLoop(), *w) : EndIf
  If Not *w\thread
    If *w\go : FreeSemaphore(*w\go) : EndIf
    If *w\done : FreeSemaphore(*w\done) : EndIf
    FreeMemory(*w) : ProcedureReturn 0
  EndIf
  ProcedureReturn *w
EndProcedure
Procedure.i GL_WorkerStart(*w.GLWorkerS)
  If Not *w Or *w\busy Or *w\stop : ProcedureReturn #False : EndIf
  *w\busy = #True : SignalSemaphore(*w\go)
  ProcedureReturn #True
EndProcedure
Procedure GL_WorkerWait(*w.GLWorkerS)
  If *w And *w\busy
    WaitSemaphore(*w\done) : *w\busy = #False
  EndIf
EndProcedure
Procedure GL_WorkerClose(*w.GLWorkerS)
  If Not *w : ProcedureReturn : EndIf
  GL_WorkerWait(*w)
  *w\stop = #True : SignalSemaphore(*w\go)
  WaitThread(*w\thread)
  FreeSemaphore(*w\go) : FreeSemaphore(*w\done) : FreeMemory(*w)
EndProcedure

; IDE Options = PureBasic 6.21 (Windows - x64)
; CursorPosition = 661
; FirstLine = 637
; Folding = ------
; EnableXP
; DPIAware

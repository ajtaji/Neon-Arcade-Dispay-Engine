; ============================================================================
; GlUIFlutterAccess.pbi - what a screen reader is told, and what it asks for
; ============================================================================
; Automatically included by GlUIFlutter.pbi. Do not include standalone.
; Every widget says what it is while it is drawn. NeonF_OverlayEnd makes a tree
; of that; on Windows the OpenGL gadget's window gives it out through UI
; Automation, which Narrator, NVDA and JAWS read. What they ask for - press,
; toggle, set a value, take the focus - is done by the next frame the way the
; keyboard would do it.
; Texts a program draws with Neon_Text are in the tree by themselves, unless a
; widget covers them. Provides NeonF_Describe, NeonF_NameNext, NeonF_Announce.
; ============================================================================

; What a thing is
#NEONF_ROLE_TEXT     = 0
#NEONF_ROLE_BUTTON   = 1
#NEONF_ROLE_CHECK    = 2
#NEONF_ROLE_RADIO    = 3
#NEONF_ROLE_SLIDER   = 4
#NEONF_ROLE_PROGRESS = 5
#NEONF_ROLE_SPINNER  = 6
#NEONF_ROLE_EDIT     = 7
#NEONF_ROLE_COMBO    = 8
#NEONF_ROLE_TAB      = 9
#NEONF_ROLE_LIST     = 10
#NEONF_ROLE_LISTITEM = 11
#NEONF_ROLE_TABLE    = 12
#NEONF_ROLE_ROW      = 13
#NEONF_ROLE_HEADER   = 14
#NEONF_ROLE_TREE     = 15
#NEONF_ROLE_TREEITEM = 16
#NEONF_ROLE_MENU     = 17
#NEONF_ROLE_MENUITEM = 18
#NEONF_ROLE_DIALOG   = 19
#NEONF_ROLE_LINK     = 20
#NEONF_ROLE_IMAGE    = 21
#NEONF_ROLE_GROUP    = 22
#NEONF_ROLE_DOCUMENT = 23

; How it stands, added up
#NEONF_IS_DISABLED   = 1
#NEONF_IS_CHECKED    = 2
#NEONF_IS_SELECTED   = 4
#NEONF_IS_EXPANDABLE = 8
#NEONF_IS_EXPANDED   = 16
#NEONF_IS_PASSWORD   = 32
#NEONF_IS_READONLY   = 64
#NEONF_IS_MULTILINE  = 128
#nfIsHidden          = 4096        ; scrolled out of sight
#nfIsRanged          = 8192
#nfIsIcon            = 16384       ; called after its icon, for want of a better name

Structure nfAccNode
  ID.i                             ; the same as long as the thing is there
  Key.s
  Role.i
  Name.s
  Value.s
  Help.s
  X.f : Y.f : W.f : H.f
  Zone.i
  Parent.i                         ; its place in the tree, -1 = the window
  Flags.i
  Num.f : MinV.f : MaxV.f : StepV.f
  Pos.i : Count.i                  ; the how manieth of how many
  Level.i                          ; how deep in a tree, from 1
  Caret.i : Anchor.i               ; in a text input
  Edit.i                           ; its ID: how it broke its lines, and where they are
EndStructure

Structure nfAccText
  Text.s
  X.f : Y.f : W.f : H.f
  Before.i                         ; the widgets that had spoken before it
  Parent.i
EndStructure

#nfAccMax = 1023
Global Dim nfSaid.nfAccNode(#nfAccMax), nfSaidCount.i = 0          ; being said this frame
Global Dim nfAcc.nfAccNode(#nfAccMax * 2 + 1), nfAccCount.i = 0    ; the whole tree of the frame just gone
Global Dim nfAccTexts.nfAccText(#nfAccMax), nfAccTextCount.i = 0
Global Dim nfAccStack.i(15), nfAccDepth.i = 0
Global NewMap nfAccIDs.i(), nfAccNextID.i = 1
Global NewMap nfAccTwins.i()
Global nfAccNextName.s = "", nfAccNextHelp.s = ""
Global nfAccFocusID.i = 0                                          ; the thing with the focus, 0 = none

; What was asked for from outside, done by the next frame
#nfAskNone  = 0
#nfAskFocus = 1
#nfAskPress = 2
#nfAskText  = 3
#nfAskNum   = 4
#nfAskCaret = 5
Global nfAsk.i = 0, nfAskZone.i = 0, nfAskText.s = "", nfAskNum.f = 0.0
Structure nfAskWait
  What.i
  Zone.i
  Text.s
  Num.f
EndStructure
Global NewList nfAskNext.nfAskWait()                               ; one a frame
Global nfAccNavAs.i = 0                                            ; the focus is on a part of the control Neon_NavID names
Global nfAccAsCombo.i = 0                                          ; the text field drawn next belongs to a combo box: 1 shut, 2 open
Global nfAccSaid.s = ""                                           ; announced last, for the check
Global nfAccHush.b = #False                                        ; what is written now is said some other way
Global nfAccMark.s = "", nfAccMarkNow.s = ""

Declare nfAccAnnounce(Text.s, Now.b = #False)
Declare nfAccChanged(Tree.b, Focus.b)
Declare nfAccSync()
Declare.i nfEditAfter(Text.s, Pos.i)
Declare nfWordAt(Text.s, Pos.i, *From.Integer, *Till.Integer)
Declare.b nfLineOf(Edit.i, Text.s, Pos.i, *A.Integer, *B.Integer)
Declare.b nfLineSpot(Edit.i, Text.s, Line.i, A.i, B.i, *X.Float, *Y.Float, *W.Float, *H.Float)
Declare.i nfTextHit(Edit.i, Text.s, X.f, Y.f)
Declare nfAccTextSeen(X.f, Y.f, W.f, H.f, Text.s)

; Everything here costs next to nothing until a screen reader, or a program like one, looks at the window. A program or a
; test can have the tree without one: NeonF_Access().
Global nfAccOn.b = #False

; A program that answers screen readers, or works with input methods, itself sets these to #False before the first frame.
Global NeonF_AccessAuto.b = #True, NeonF_ImeAuto.b = #True
Procedure NeonF_Access(State.b = #True)
  nfAccOn = State
  If State : nbTold = @nfAccTextSeen() : Else : nbTold = 0 : EndIf
EndProcedure

; The words a screen reader is given that are not in the program's own texts: a program may put them in its language.
Global NeonF_WordIcons.s = "|Add|Close|Done|Play|Edit|Search|Menu|Settings|Open|Close|Previous|Next|Back|Forward|Home|Folder|File|Save|Delete|" +
                           "Star|Heart|Refresh|Information|Warning|Lock|Show|Volume|Download|Upload|More|Less|Copy|Pause|Power|Security|List|" +
                           "Web|Colour|Wi-Fi|Adjust|Notifications|Expand"
Global NeonF_WordClear.s = "Clear", NeonF_WordRemove.s = "Remove", NeonF_WordIncrease.s = "Increase", NeonF_WordDecrease.s = "Decrease"
Global NeonF_WordFromTo.s = "from|to", NeonF_WordDivider.s = "Divider", NeonF_WordSorted.s = "sorted down|sorted up"
Global NeonF_WordColourParts.s = "Saturation and brightness|Hue|Opacity", NeonF_WordTime.s = "Hour|Minute"


Procedure nfResetAccess()
  nfSaidCount = 0 : nfAccCount = 0 : nfAccTextCount = 0 : nfAccDepth = 0
  nfAccNextName = "" : nfAccNextHelp = "" : nfAccFocusID = 0
  nfAsk = #nfAskNone : nfAskZone = 0 : ClearList(nfAskNext())
  nfAccHush = #False : nfAccNavAs = 0 : nfAccAsCombo = 0 : nfAccMark = "" : nfAccMarkNow = ""
EndProcedure

; ----------------------------------------------------------------------------
; SAYING
; ----------------------------------------------------------------------------
Procedure.i nfSayIf(Condition.i, Flag.i)
  If Condition : ProcedureReturn Flag : EndIf
  ProcedureReturn 0
EndProcedure

Procedure nfSay(Role.i, Name.s, X.f, Y.f, W.f, H.f, Zone.i = 0, Flags.i = 0, Value.s = "", Always.b = #False)
  Protected *N.nfAccNode, p.i, x1.f, y1.f, x2.f, y2.f, dx.f = nbX(X, W)
  If Not nfAccOn : ProcedureReturn : EndIf
  X = nfOutside(X, W)
  If nfAccNextName <> "" : Flags & ~#nfIsIcon : Name = nfAccNextName : nfAccNextName = "" : EndIf
  If nfSaidCount > #nfAccMax Or nfPageHold : nfAccNextHelp = "" : ProcedureReturn : EndIf
  If Not Always And NeonF_OverlayBlocksMouse() : nfAccNextHelp = "" : ProcedureReturn : EndIf
  *N = @nfSaid(nfSaidCount) : nfSaidCount + 1
  *N\Role = Role : *N\Name = Name : *N\Value = Value : *N\Help = nfAccNextHelp : nfAccNextHelp = ""
  *N\X = X : *N\Y = Y : *N\W = W : *N\H = H : *N\Zone = Zone : *N\Flags = Flags
  *N\Num = 0.0 : *N\MinV = 0.0 : *N\MaxV = 0.0 : *N\StepV = 0.0 : *N\Pos = 0 : *N\Count = 0 : *N\Level = 0
  *N\Caret = 0 : *N\Anchor = 0 : *N\Edit = 0
  *N\Parent = -1 : If nfAccDepth > 0 : *N\Parent = nfAccStack(nfAccDepth - 1) : EndIf
  If nfScissorDepth > 0
    p = nfScissorDepth - 1 : If p > 31 : p = 31 : EndIf
    x1 = nfMax(dx, nfScissorStack(p)\X) : x2 = nfMin(dx + W, nfScissorStack(p)\X + nfScissorStack(p)\W)
    y1 = nfMax(Y, nfScissorStack(p)\Y) : y2 = nfMin(Y + H, nfScissorStack(p)\Y + nfScissorStack(p)\H)
    If x2 - x1 < 1.0 Or y2 - y1 < 1.0 : *N\Flags | #nfIsHidden : EndIf
  EndIf
EndProcedure

; More about the thing said last
Procedure nfSayRange(Num.f, MinV.f, MaxV.f, StepV.f)
  If nfSaidCount <= 0 Or Not nfAccOn : ProcedureReturn : EndIf
  nfSaid(nfSaidCount - 1)\Num = Num : nfSaid(nfSaidCount - 1)\MinV = MinV : nfSaid(nfSaidCount - 1)\MaxV = MaxV
  nfSaid(nfSaidCount - 1)\StepV = StepV : nfSaid(nfSaidCount - 1)\Flags | #nfIsRanged
EndProcedure

Procedure nfSayPlace(Pos.i, Count.i)
  If nfSaidCount <= 0 Or Not nfAccOn : ProcedureReturn : EndIf
  nfSaid(nfSaidCount - 1)\Pos = Pos : nfSaid(nfSaidCount - 1)\Count = Count
EndProcedure

; Icons have no words of their own
Procedure.s nfIconName(Icon.i)
  ProcedureReturn StringField(NeonF_WordIcons, Icon + 1, "|")
EndProcedure

; What has no words is called by its icon
Procedure nfSayIcon(Icon.i)
  If nfSaidCount <= 0 Or Not nfAccOn : ProcedureReturn : EndIf
  If nfSaid(nfSaidCount - 1)\Name = "" : nfSaid(nfSaidCount - 1)\Name = nfIconName(Icon) : nfSaid(nfSaidCount - 1)\Flags | #nfIsIcon : EndIf
EndProcedure

Procedure.s nfSayJoin(A.s, B.s, C.s = "")
  If B <> "" : A + ", " + B : EndIf
  If C <> "" : A + ", " + C : EndIf
  ProcedureReturn A
EndProcedure

; A text input: its label, or else what stands in it while it is empty
Procedure nfSayInput(Label.s, Placeholder.s, X.f, Y.f, W.f, H.f, Zone.i, Value.s, Enabled.b, Blocked.b, Secret.b, Multi.b = #False)
  Protected role.i = #NEONF_ROLE_EDIT, flags.i, was.i = nfSaidCount
  If Not nfAccOn Or Blocked : ProcedureReturn : EndIf
  If Label = "" : Label = Placeholder : Placeholder = "" : EndIf
  If nfAccAsCombo : role = #NEONF_ROLE_COMBO : flags = #NEONF_IS_EXPANDABLE | nfSayIf(Bool(nfAccAsCombo = 2), #NEONF_IS_EXPANDED) : EndIf
  If Not Enabled : flags | #NEONF_IS_DISABLED : EndIf
  If Secret : flags | #NEONF_IS_PASSWORD : Value = "" : EndIf
  If Multi : flags | #NEONF_IS_MULTILINE : EndIf
  nfSay(role, Label, X, Y, W, H, Zone, flags, Value, #True)
  If nfSaidCount > was And nfSaid(nfSaidCount - 1)\Help = "" : nfSaid(nfSaidCount - 1)\Help = Placeholder : EndIf
EndProcedure

; Where the caret of the text input said last is
Procedure nfSayCaret(Edit.i, Caret.i, Anchor.i)
  If nfSaidCount <= 0 Or Not nfAccOn : ProcedureReturn : EndIf
  nfSaid(nfSaidCount - 1)\Edit = Edit : nfSaid(nfSaidCount - 1)\Caret = Caret : nfSaid(nfSaidCount - 1)\Anchor = Anchor
EndProcedure

Procedure nfSayHelp(Text.s)
  If nfSaidCount > 0 And nfAccOn : nfSaid(nfSaidCount - 1)\Help = Text : EndIf
EndProcedure

Procedure nfSayMore(Value.s, Level.i = 0)
  If nfSaidCount <= 0 Or Not nfAccOn : ProcedureReturn : EndIf
  nfSaid(nfSaidCount - 1)\Value = Value : nfSaid(nfSaidCount - 1)\Level = Level
EndProcedure

; A tooltip belongs to what stands in the same place; what only had its icon's name is called by it
Procedure nfSayTip(X.f, Y.f, W.f, H.f, Text.s)
  Protected i.i
  If Not nfAccOn : ProcedureReturn : EndIf
  X = nfOutside(X, W)
  For i = nfSaidCount - 1 To 0 Step -1
    If Abs(nfSaid(i)\X - X) < 2.0 And Abs(nfSaid(i)\Y - Y) < 2.0 And Abs(nfSaid(i)\W - W) < 4.0 And Abs(nfSaid(i)\H - H) < 4.0
      If nfSaid(i)\Flags & #nfIsIcon : nfSaid(i)\Name = Text : nfSaid(i)\Flags & ~#nfIsIcon : ElseIf nfSaid(i)\Name <> Text : nfSaid(i)\Help = Text : EndIf
      Break
    EndIf
  Next
EndProcedure

; What is said between these two is inside the thing said first
Procedure nfSayBegin(Role.i, Name.s, X.f, Y.f, W.f, H.f, Always.b = #False)
  Protected was.i = nfSaidCount
  If Not nfAccOn : ProcedureReturn : EndIf
  nfSay(Role, Name, X, Y, W, H, 0, 0, "", Always)
  If nfAccDepth < 16
    If nfSaidCount > was
      nfAccStack(nfAccDepth) = nfSaidCount - 1
    ElseIf nfAccDepth > 0
      nfAccStack(nfAccDepth) = nfAccStack(nfAccDepth - 1)
    Else
      nfAccStack(nfAccDepth) = -1
    EndIf
  EndIf
  nfAccDepth + 1
EndProcedure

Procedure nfSayEnd()
  If nfAccDepth > 0 : nfAccDepth - 1 : EndIf
EndProcedure

; Neon_Text tells what it draws (GlUIChrome.pbi, nbTold)
Procedure nfAccTextSeen(X.f, Y.f, W.f, H.f, Text.s)
  Protected p.i
  If nfAccTextCount > #nfAccMax Or nfAccHush Or nfPageHold Or Trim(Text) = "" Or NeonF_OverlayBlocksMouse() : ProcedureReturn : EndIf
  If nfScissorDepth > 0
    p = nfScissorDepth - 1 : If p > 31 : p = 31 : EndIf
    If Y + H * 0.5 < nfScissorStack(p)\Y Or Y + H * 0.5 > nfScissorStack(p)\Y + nfScissorStack(p)\H : ProcedureReturn : EndIf
    If nbX(X, W) + W * 0.5 < nfScissorStack(p)\X Or nbX(X, W) + W * 0.5 > nfScissorStack(p)\X + nfScissorStack(p)\W : ProcedureReturn : EndIf
  EndIf
  X = nfOutside(X, W)
  nfAccTexts(nfAccTextCount)\Text = Text : nfAccTexts(nfAccTextCount)\Before = nfSaidCount
  nfAccTexts(nfAccTextCount)\X = X : nfAccTexts(nfAccTextCount)\Y = Y : nfAccTexts(nfAccTextCount)\W = W : nfAccTexts(nfAccTextCount)\H = H
  nfAccTexts(nfAccTextCount)\Parent = -1 : If nfAccDepth > 0 : nfAccTexts(nfAccTextCount)\Parent = nfAccStack(nfAccDepth - 1) : EndIf
  nfAccTextCount + 1
EndProcedure


; What there is to read in a text input or a styled text, and the piece of it around a place: 0 a character, 1 a word with
; the spaces after it, 2 the line as it is shown, 3 a paragraph, 4 all. A line has its line break with it.
Procedure.s nfAccTextOf(Index.i)
  If nfAcc(Index)\Role = #NEONF_ROLE_DOCUMENT : ProcedureReturn nfAcc(Index)\Name : EndIf
  ProcedureReturn nfAcc(Index)\Value
EndProcedure

Procedure nfAccPiece(Index.i, Text.s, Pos.i, Kind.i, *A.Integer, *B.Integer)
  Protected a.i, b.i, n.i = Len(Text), lo.i, hi.i
  If Pos > n : Pos = n : EndIf
  If Pos < 0 : Pos = 0 : EndIf
  a = Pos : b = Pos
  Select Kind
    Case 0 : If Pos < n : b = nfEditAfter(Text, Pos) : EndIf
    Case 1
      If Pos < n And Mid(Text, Pos + 1, 1) = #LF$
        b = Pos + 1
      ElseIf Pos < n
        nfWordAt(Text, Pos, @lo, @hi) : a = lo : b = hi
        If Trim(Mid(Text, a + 1, b - a)) = "" And a > 0 And Mid(Text, a, 1) <> #LF$ : nfWordAt(Text, a - 1, @lo, @hi) : a = lo : EndIf      ; the spaces go with the word before
        While b < n And Mid(Text, b + 1, 1) = " " : b + 1 : Wend
        lo = FindString(Text, #LF$, a + 1) - 1 : If lo > a And lo < b : b = lo : EndIf
      EndIf
    Case 4 : a = 0 : b = n
    Default
      If Kind <> 2 Or Not nfLineOf(nfAcc(Index)\Edit, Text, Pos, @a, @b)
        While a > 0 And Mid(Text, a, 1) <> #LF$ : a - 1 : Wend
        While b < n And Mid(Text, b + 1, 1) <> #LF$ : b + 1 : Wend
        If b < n : b + 1 : EndIf
      EndIf
  EndSelect
  *A\i = a : *B\i = b
EndProcedure

; The row of a list the arrows stand on while the focus is elsewhere: spoken once
Procedure nfAccMarked(Text.s)
  nfAccMarkNow = Text
EndProcedure

; ----------------------------------------------------------------------------
; FOR THE PROGRAM
; ----------------------------------------------------------------------------
; Tells a screen reader about something the program draws itself: its role (#NEONF_ROLE_), name, value and state
; (#NEONF_IS_). Zone is the hot zone it answers to, 0 when it cannot be pressed.
Procedure NeonF_Describe(Role.i, Name.s, X.f, Y.f, W.f, H.f, Value.s = "", Flags.i = 0, Zone.i = 0)
  nfSay(Role, Name, X, Y, W, H, Zone, Flags & $FFF, Value)
EndProcedure

; The name, and a word of help, for the widget drawn next: for a button that shows only an icon.
Procedure NeonF_NameNext(Name.s, Help.s = "")
  nfAccNextName = Name : nfAccNextHelp = Help
EndProcedure

; Has a screen reader say Text now, whatever has the focus.
Procedure NeonF_Announce(Text.s)
  If Text <> "" : nfAccAnnounce(Text) : EndIf
EndProcedure

; ----------------------------------------------------------------------------
; THE TREE OF A FRAME
; ----------------------------------------------------------------------------
Procedure nfAccPut(*N.nfAccNode)
  Protected key.s, kind.i = (*N\Zone >> 42) & $3FFFFF
  If nfAccCount > #nfAccMax * 2 : ProcedureReturn : EndIf
  ; A thing with a number of its own is known by that; one known by its place, and a text, by its words
  If *N\Zone And Not ((kind >= 20 And kind <= 22) Or kind = 64)
    key = "z" + Str(*N\Zone) + "." + Str(*N\Role)
  Else
    key = Str(*N\Role) + ":" + *N\Name
  EndIf
  nfAccTwins(key) + 1
  If nfAccTwins(key) > 1 : key + "#" + Str(nfAccTwins(key)) : EndIf
  If Not FindMapElement(nfAccIDs(), key) : nfAccIDs(key) = nfAccNextID : nfAccNextID + 1 : EndIf
  CopyStructure(*N, @nfAcc(nfAccCount), nfAccNode)
  nfAcc(nfAccCount)\Key = key : nfAcc(nfAccCount)\ID = nfAccIDs(key)
  nfAccCount + 1
EndProcedure

Global NewMap nfAccZones.b(), nfAccDialog.i = 0, nfAccNodeAt.i = 0

; Has the program draw a frame, whatever it is waiting for
Procedure nfAccWake()
  If IsWindow(Util_MainWindowID) And IsGadget(Util_MainGadgetID)
    PostEvent(#PB_Event_Gadget, Util_MainWindowID, Util_MainGadgetID, #PB_EventType_MouseMove)
  EndIf
EndProcedure

; Called by NeonF_OverlayEnd
Procedure nfAccBuild()
  Protected i.i, j.i, t.i, inside.b, cx.f, cy.f, node.nfAccNode, over.i, sum.q, focus.i = 0
  Static lastSum.q
  Protected Dim place.i(#nfAccMax)
  Protected nav.i = Neon_NavID, kind.i, said.s
  If nfAccNavAs : nav = nfAccNavAs : nfAccNavAs = 0 : EndIf
  nfAsk = #nfAskNone : nfAskZone = 0                                  ; what nobody took this frame is not done later
  If FirstElement(nfAskNext())
    nfAsk = nfAskNext()\What : nfAskZone = nfAskNext()\Zone : nfAskText = nfAskNext()\Text : nfAskNum = nfAskNext()\Num
    DeleteElement(nfAskNext()) : nfAccWake()
  EndIf
  If Not nfAccOn : ProcedureReturn : EndIf

  ; What registered a place to press but said nothing - the standard kit, a program's own - is called by the texts in it
  ForEach nfAccZones() : nfAccZones() = 0 : Next
  over = NeonF_OverlayBlocksMouse()
  For i = 0 To nfSaidCount - 1 : If nfSaid(i)\Zone : nfAccZones(Str(nfSaid(i)\Zone)) = 1 : EndIf : Next
  For i = 0 To Neon_HotCount - 1
    kind = (Neon_Hot(i)\id >> 42) & $3FFFFF
    If over And (kind < 2 Or kind > 4) : Continue : EndIf                       ; something lies over it
    If nfSaidCount > #nfAccMax Or kind = 31 Or kind = 32 Or kind = 48 Or nfAccZones(Str(Neon_Hot(i)\id)) : Continue : EndIf
    nfAccZones(Str(Neon_Hot(i)\id)) = 1 : said = ""
    For t = 0 To nfAccTextCount - 1
      cx = nfAccTexts(t)\X + nfAccTexts(t)\W * 0.5 : cy = nfAccTexts(t)\Y + nfAccTexts(t)\H * 0.5
      If cx >= Neon_Hot(i)\x And cx < Neon_Hot(i)\x + Neon_Hot(i)\w And cy >= Neon_Hot(i)\y And cy < Neon_Hot(i)\y + Neon_Hot(i)\h
        If said <> "" : said + ", " : EndIf
        said + nfAccTexts(t)\Text
      EndIf
    Next
    t = #NEONF_ROLE_BUTTON
    Select kind
      Case 2, 3, 4 : t = #NEONF_ROLE_MENUITEM
      Case 5, 6    : t = #NEONF_ROLE_TAB
      Case 9       : t = #NEONF_ROLE_EDIT
      Case 10      : t = #NEONF_ROLE_LISTITEM
    EndSelect
    nfAccDepth = 0 : nfAccNextName = ""
    nfSay(t, said, Neon_Hot(i)\x, Neon_Hot(i)\y, Neon_Hot(i)\w, Neon_Hot(i)\h, Neon_Hot(i)\id, nfSayIf(Bool(kind = 9), #NEONF_IS_READONLY), "", #True)
    nfAccNodeAt = nfSaidCount - 1
    If kind = 9 : nfSaid(nfAccNodeAt)\Value = said : nfSaid(nfAccNodeAt)\Name = "" : EndIf
  Next
  t = 0
  nfAccCount = 0 : ClearMap(nfAccTwins())
  If MapSize(nfAccIDs()) > 20000 : ClearMap(nfAccIDs()) : EndIf       ; a program that has shown very many different things
  For i = 0 To nfSaidCount
    ; the program's own texts, where they were drawn between the widgets
    While t < nfAccTextCount And nfAccTexts(t)\Before <= i
      cx = nfAccTexts(t)\X + nfAccTexts(t)\W * 0.5 : cy = nfAccTexts(t)\Y + nfAccTexts(t)\H * 0.5 : inside = #False
      For j = 0 To nfSaidCount - 1
        Select nfSaid(j)\Role
          Case #NEONF_ROLE_LIST, #NEONF_ROLE_TABLE, #NEONF_ROLE_TREE, #NEONF_ROLE_MENU, #NEONF_ROLE_DIALOG, #NEONF_ROLE_GROUP
            If nfSaid(j)\Name = nfAccTexts(t)\Text And cy > nfSaid(j)\Y - nfAccTexts(t)\H And cy < nfSaid(j)\Y + nfSaid(j)\H : inside = #True : EndIf
          Default
            If cx >= nfSaid(j)\X And cx < nfSaid(j)\X + nfSaid(j)\W And cy >= nfSaid(j)\Y And cy < nfSaid(j)\Y + nfSaid(j)\H
              inside = #True
            ElseIf nfSaid(j)\Name = nfAccTexts(t)\Text And Abs(cy - nfSaid(j)\Y) < nfAccTexts(t)\H * 1.5 And cx >= nfSaid(j)\X - 2.0 And cx < nfSaid(j)\X + nfSaid(j)\W
              inside = #True                                          ; its label, on or above its edge
            EndIf
        EndSelect
        If inside : Break : EndIf
      Next
      If Not inside
        If nfAccTexts(t)\Parent >= 0 : over = place(nfAccTexts(t)\Parent) : Else : over = -1 : EndIf
        node\Role = #NEONF_ROLE_TEXT : node\Name = nfAccTexts(t)\Text : node\Parent = over : node\Zone = 0 : node\Flags = 0
        node\X = nfAccTexts(t)\X : node\Y = nfAccTexts(t)\Y : node\W = nfAccTexts(t)\W : node\H = nfAccTexts(t)\H
        nfAccPut(@node)
      EndIf
      t + 1
    Wend
    If i < nfSaidCount
      place(i) = nfAccCount
      If nfSaid(i)\Parent >= 0 : nfSaid(i)\Parent = place(nfSaid(i)\Parent) : EndIf
      nfAccPut(@nfSaid(i))
    EndIf
  Next

  ; Who has the focus: the text input with the keyboard, else what the focus stands on
  For i = 0 To nfAccCount - 1
    sum = (sum * 31 + nfAcc(i)\ID) & $FFFFFFFFFFFF
    If nfAcc(i)\Zone And focus = 0
      If Neon_FocusID <> 0
        If nfAcc(i)\Zone = Neon_HotKey(9, Neon_FocusID, 0) Or nfAcc(i)\Zone = Neon_HotKey(46, Neon_FocusID, 0) : focus = nfAcc(i)\ID : EndIf
      ElseIf Neon_NavOn And nfAcc(i)\Zone = nav
        focus = nfAcc(i)\ID
      EndIf
    EndIf
  Next
  kind = (nav >> 42) & $3FFFFF
  If focus = 0 And Neon_FocusID = 0 And Neon_NavOn And ((kind >= 20 And kind <= 22) Or kind = 42 Or kind = 43)
    ; known by its place, and that is moving: a dialog coming up
    cx = Neon_NavX + Neon_NavW * 0.5 : cy = Neon_NavY + Neon_NavH * 0.5
    For i = 0 To nfAccCount - 1
      If ((nfAcc(i)\Zone >> 42) & $3FFFFF) = kind And cx >= nfAcc(i)\X And cx < nfAcc(i)\X + nfAcc(i)\W And cy >= nfAcc(i)\Y And cy < nfAcc(i)\Y + nfAcc(i)\H : focus = nfAcc(i)\ID : EndIf
    Next
  EndIf
  nfSaidCount = 0 : nfAccTextCount = 0 : nfAccDepth = 0 : nfAccNextName = "" : nfAccNextHelp = ""
  ; a dialog that has just come up is spoken with what stands under its title
  t = 0
  For i = 0 To nfAccCount - 1
    If nfAcc(i)\Role = #NEONF_ROLE_DIALOG And (nfAcc(i)\Name <> "" Or nfAcc(i)\Help <> "") : t = nfAcc(i)\ID : j = i : EndIf
  Next
  If t And t <> nfAccDialog : nfAccAnnounce(nfAcc(j)\Name + ". " + nfAcc(j)\Help) : EndIf
  nfAccDialog = t
  If nfAccMarkNow <> nfAccMark : nfAccMark = nfAccMarkNow : If nfAccMark <> "" : nfAccAnnounce(nfAccMark, #True) : EndIf : EndIf
  nfAccMarkNow = ""
  If sum <> lastSum Or focus <> nfAccFocusID
    i = Bool(focus <> nfAccFocusID And focus <> 0) : nfAccFocusID = focus
    nfAccChanged(Bool(sum <> lastSum), i)
    lastSum = sum
  EndIf
  nfAccSync()
EndProcedure

Procedure.i nfAccFind(ID.i)
  Protected i.i
  For i = 0 To nfAccCount - 1 : If nfAcc(i)\ID = ID : ProcedureReturn i : EndIf : Next
  ProcedureReturn -1
EndProcedure

; Asked for from outside: kept for the next frame, and the program is woken for it
Procedure nfAccAsk(What.i, Zone.i, Text.s = "", Num.f = 0.0)
  If nfAsk = #nfAskNone Or (nfAsk = #nfAskFocus And nfAskZone = Zone And ListSize(nfAskNext()) = 0 And What = #nfAskPress)      ; a press brings the focus with it
    nfAsk = What : nfAskZone = Zone : nfAskText = Text : nfAskNum = Num
  ElseIf ListSize(nfAskNext()) < 64
    LastElement(nfAskNext()) : AddElement(nfAskNext())
    nfAskNext()\What = What : nfAskNext()\Zone = Zone : nfAskNext()\Text = Text : nfAskNext()\Num = Num
  EndIf
  nfAccWake()
EndProcedure

; A number or a text set from outside, for the widget whose zone this is. Once.
Procedure.b nfAskedNum(Zone.i, *Num.Float)
  If nfAsk <> #nfAskNum Or nfAskZone <> Zone : ProcedureReturn #False : EndIf
  *Num\f = nfAskNum : nfAsk = #nfAskNone
  ProcedureReturn #True
EndProcedure

Procedure.b nfAskedCaret(Zone.i, Length.i, *Pos.Integer, *Anchor.Integer)
  If nfAsk <> #nfAskCaret Or nfAskZone <> Zone : ProcedureReturn #False : EndIf
  *Pos\i = nfClamp(nfAskNum, 0, Length) : *Anchor\i = *Pos\i
  If nfAskText <> "" : *Anchor\i = nfClamp(Val(nfAskText), 0, Length) : EndIf          ; the other end of what is to be selected
  nfAsk = #nfAskNone
  ProcedureReturn #True
EndProcedure

Procedure.b nfAskedText(Zone.i)
  If nfAsk <> #nfAskText Or nfAskZone <> Zone : ProcedureReturn #False : EndIf
  nfAsk = #nfAskNone
  ProcedureReturn #True
EndProcedure

CompilerIf #PB_Compiler_OS = #PB_OS_Windows
; ----------------------------------------------------------------------------
; WINDOWS: UI AUTOMATION
; ----------------------------------------------------------------------------
; One object serves twelve interfaces: as many pointers to method tables stand at its start, and an interface is the address of
; one of them. UI Automation calls it on the window's own thread (UseComThreading), while the program fetches its
; messages: never while a frame is drawn.
#nfUiaFaces = 12
Structure nfUiaObj
  *Face[#nfUiaFaces]
  Ref.i
  Node.i                           ; nfAccNode\ID, 0 = the window itself
EndStructure
Structure nfUiaRect
  left.d : top.d : width.d : height.d
EndStructure

Prototype.i nfUiaReturn_Type(hwnd.i, wParam.i, lParam.i, *el)
Prototype.i nfUiaHost_Type(hwnd.i, *out)
Prototype.i nfUiaListening_Type()
Prototype.i nfUiaProp_Type(*prov, id.l, *was, *now)
Prototype.i nfUiaNone_Type(*out)
Prototype.i nfSafePut_Type(*sa, *index, *what)
Prototype.i nfUiaEvent_Type(*prov, id.l)
Prototype.i nfUiaStructure_Type(*prov, kind.l, *rid, count.l)
Prototype.i nfUiaNotify_Type(*prov, kind.l, processing.l, *text, *activity)
Prototype.i nfSafeArray_Type(vt.l, low.l, count.l)
Prototype.i nfSafeData_Type(*sa, *out)
Prototype.i nfSafeUn_Type(*sa)

Global nfUiaLib.i = 0, nfOleLib.i = 0, nfUiaTried.b = #False
Global nfUiaReturn.nfUiaReturn_Type, nfUiaHost.nfUiaHost_Type, nfUiaListening.nfUiaListening_Type, nfUiaEvent.nfUiaEvent_Type
Global nfUiaProp.nfUiaProp_Type, nfUiaNone.nfUiaNone_Type, nfSafePut.nfSafePut_Type
Global nfUiaStructure.nfUiaStructure_Type, nfUiaNotify.nfUiaNotify_Type
Global nfSafeArray.nfSafeArray_Type, nfSafeData.nfSafeData_Type, nfSafeUn.nfSafeUn_Type
Global Dim *nfUiaTable(#nfUiaFaces - 1)
Global nfUiaAsked.b = #False       ; a screen reader or the like has looked at this window
Global nfUiaLive.i = 0             ; objects out there, for the check

#nfUiaGone = $80040201             ; UIA_E_ELEMENTNOTAVAILABLE
#nfUiaNo   = $80004002             ; E_NOINTERFACE

DataSection
  nfIidUnknown:  : Data.l $00000000 : Data.w $0000, $0000 : Data.b $C0, $00, $00, $00, $00, $00, $00, $46
  nfIidFaces:
  Data.l $D6DD68D1 : Data.w $86FD, $4332 : Data.b $86, $66, $9A, $BE, $DE, $A2, $D2, $4C    ; 0 IRawElementProviderSimple
  Data.l $F7063DA8 : Data.w $8359, $439C : Data.b $92, $97, $BB, $C5, $29, $9A, $7D, $87    ; 1 ...Fragment
  Data.l $620CE2A5 : Data.w $AB8F, $40A9 : Data.b $86, $CB, $DE, $3C, $75, $59, $9B, $58    ; 2 ...FragmentRoot
  Data.l $54FCB24B : Data.w $E18E, $47A2 : Data.b $B4, $D3, $EC, $CB, $E7, $75, $99, $A2    ; 3 IInvokeProvider
  Data.l $56D00BD0 : Data.w $C4F4, $433C : Data.b $A8, $36, $1A, $52, $A5, $7E, $08, $92    ; 4 IToggleProvider
  Data.l $C7935180 : Data.w $6FB3, $4201 : Data.b $B1, $74, $7D, $F7, $3A, $DB, $F6, $4A    ; 5 IValueProvider
  Data.l $36DC7AEF : Data.w $33E6, $4691 : Data.b $AF, $E1, $2B, $E7, $27, $4B, $3D, $33    ; 6 IRangeValueProvider
  Data.l $2ACAD808 : Data.w $B2D4, $452D : Data.b $A4, $07, $91, $FF, $1A, $D1, $67, $B2    ; 7 ISelectionItemProvider
  Data.l $D847D3A5 : Data.w $CAB0, $4A98 : Data.b $8C, $32, $EC, $B4, $5C, $59, $AD, $24    ; 8 IExpandCollapseProvider
  Data.l $2360C714 : Data.w $4BF1, $4B26 : Data.b $BA, $65, $9B, $21, $31, $61, $27, $EB    ; 9 IScrollItemProvider
  Data.l $3589C92C : Data.w $63F3, $4367 : Data.b $99, $BB, $AD, $A6, $53, $B7, $7C, $F2    ; 10 ITextProvider
  Data.l $0DC5E6ED : Data.w $3E16, $4BF1 : Data.b $8F, $9A, $A9, $79, $87, $8B, $C1, $95    ; 11 ITextProvider2
EndDataSection

; The object an interface pointer belongs to: its first field says which of them it is
Procedure.i nfUiaBase(*This)
  Protected i.i, *table = PeekI(*This)
  For i = 0 To #nfUiaFaces - 1
    If *table = *nfUiaTable(i) : ProcedureReturn *This - i * SizeOf(Integer) : EndIf
  Next
  ProcedureReturn *This
EndProcedure

Procedure.i nfUiaMake(Node.i)
  Protected *O.nfUiaObj = AllocateStructure(nfUiaObj), i.i
  If Not *O : ProcedureReturn 0 : EndIf
  For i = 0 To #nfUiaFaces - 1 : *O\Face[i] = *nfUiaTable(i) : Next
  *O\Ref = 1 : *O\Node = Node : nfUiaLive + 1
  ProcedureReturn *O
EndProcedure

; Can its text be read place by place? A password's never
Procedure.b nfUiaReads(Index.i)
  Protected role.i = nfAcc(Index)\Role, flags.i = nfAcc(Index)\Flags
  ProcedureReturn Bool(Not flags & #NEONF_IS_PASSWORD And (role = #NEONF_ROLE_DOCUMENT Or ((role = #NEONF_ROLE_EDIT Or role = #NEONF_ROLE_COMBO) And Not flags & #NEONF_IS_READONLY)))
EndProcedure

; What this node can do: its faces besides the first two
Procedure.b nfUiaHas(Index.i, Face.i)
  Protected role.i, flags.i
  If Index < 0 : ProcedureReturn Bool(Face = 2) : EndIf
  role = nfAcc(Index)\Role : flags = nfAcc(Index)\Flags
  Select Face
    Case 3
      Select role
        Case #NEONF_ROLE_BUTTON, #NEONF_ROLE_LINK, #NEONF_ROLE_MENUITEM, #NEONF_ROLE_HEADER, #NEONF_ROLE_LISTITEM, #NEONF_ROLE_ROW, #NEONF_ROLE_TREEITEM
          ProcedureReturn Bool(nfAcc(Index)\Zone <> 0)
      EndSelect
    Case 4 : ProcedureReturn Bool(role = #NEONF_ROLE_CHECK Or (role = #NEONF_ROLE_MENUITEM And flags & #NEONF_IS_CHECKED))
    Case 5 : ProcedureReturn Bool(role = #NEONF_ROLE_EDIT Or role = #NEONF_ROLE_COMBO Or role = #NEONF_ROLE_DOCUMENT Or (nfAcc(Index)\Value <> "" And Not flags & #nfIsRanged))
    Case 6 : ProcedureReturn Bool(flags & #nfIsRanged)
    Case 7
      Select role
        Case #NEONF_ROLE_RADIO, #NEONF_ROLE_TAB, #NEONF_ROLE_LISTITEM, #NEONF_ROLE_ROW, #NEONF_ROLE_TREEITEM : ProcedureReturn #True
      EndSelect
      ProcedureReturn Bool(flags & #NEONF_IS_SELECTED)
    Case 8 : ProcedureReturn Bool(flags & #NEONF_IS_EXPANDABLE)
    Case 9 : ProcedureReturn Bool(nfAcc(Index)\Zone <> 0)
    Case 10, 11 : ProcedureReturn nfUiaReads(Index)
  EndSelect
  ProcedureReturn #False
EndProcedure

Procedure.i nfUiaQuery(*This, *iid, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This), i.i, index.i
  If Not *out : ProcedureReturn $80004003 : EndIf
  *out\i = 0
  If CompareMemory(*iid, ?nfIidUnknown, 16) : *out\i = *O : *O\Ref + 1 : ProcedureReturn 0 : EndIf
  For i = 0 To #nfUiaFaces - 1
    If CompareMemory(*iid, ?nfIidFaces + i * 16, 16)
      If i >= 2
        If *O\Node = 0 : If i <> 2 : ProcedureReturn #nfUiaNo : EndIf
        Else
          index = nfAccFind(*O\Node)
          If index < 0 Or Not nfUiaHas(index, i) : ProcedureReturn #nfUiaNo : EndIf
        EndIf
      EndIf
      *out\i = *O + i * SizeOf(Integer) : *O\Ref + 1
      ProcedureReturn 0
    EndIf
  Next
  ProcedureReturn #nfUiaNo
EndProcedure

Procedure.i nfUiaAddRef(*This)
  Protected *O.nfUiaObj = nfUiaBase(*This)
  *O\Ref + 1
  ProcedureReturn *O\Ref
EndProcedure

Procedure.i nfUiaRelease(*This)
  Protected *O.nfUiaObj = nfUiaBase(*This)
  *O\Ref - 1
  If *O\Ref <= 0 : nfUiaLive - 1 : FreeStructure(*O) : ProcedureReturn 0 : EndIf
  ProcedureReturn *O\Ref
EndProcedure

; --- IRawElementProviderSimple ---
Procedure.i nfUiaOptions(*This, *out.Long)
  *out\l = $2 | $20                ; server side - 1 would be client side, whose events Windows drops without a word - and on the window's thread
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaPattern(*This, id.l, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i, face.i = -1
  *out\i = 0
  If *O\Node = 0 : ProcedureReturn 0 : EndIf
  index = nfAccFind(*O\Node) : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  Select id
    Case 10000 : face = 3
    Case 10015 : face = 4
    Case 10002 : face = 5
    Case 10003 : face = 6
    Case 10010 : face = 7
    Case 10005 : face = 8
    Case 10017 : face = 9
    Case 10014 : face = 10
    Case 10024 : face = 11
  EndSelect
  If face > 0 And nfUiaHas(index, face) : *out\i = *O + face * SizeOf(Integer) : *O\Ref + 1 : EndIf
  ProcedureReturn 0
EndProcedure

Procedure nfUiaSetText(*var, Text.s)
  PokeW(*var, 8) : PokeI(*var + 8, SysAllocString_(@Text))
EndProcedure
Procedure nfUiaSetLong(*var, Value.i)
  PokeW(*var, 3) : PokeL(*var + 8, Value)
EndProcedure
Procedure nfUiaSetBool(*var, State.i)
  PokeW(*var, 11) : If State : PokeW(*var + 8, -1) : Else : PokeW(*var + 8, 0) : EndIf
EndProcedure

Procedure.i nfUiaType(Role.i, Flags.i)
  Select Role
    Case #NEONF_ROLE_BUTTON   : ProcedureReturn 50000
    Case #NEONF_ROLE_CHECK    : ProcedureReturn 50002
    Case #NEONF_ROLE_RADIO    : ProcedureReturn 50013
    Case #NEONF_ROLE_SLIDER   : ProcedureReturn 50015
    Case #NEONF_ROLE_PROGRESS : ProcedureReturn 50012
    Case #NEONF_ROLE_SPINNER  : ProcedureReturn 50016
    Case #NEONF_ROLE_EDIT     : ProcedureReturn 50004
    Case #NEONF_ROLE_COMBO    : ProcedureReturn 50003
    Case #NEONF_ROLE_TAB      : ProcedureReturn 50019
    Case #NEONF_ROLE_LIST     : ProcedureReturn 50008
    Case #NEONF_ROLE_LISTITEM : ProcedureReturn 50007
    Case #NEONF_ROLE_TABLE    : ProcedureReturn 50008      ; rows that are read whole: a list of them
    Case #NEONF_ROLE_ROW      : ProcedureReturn 50007
    Case #NEONF_ROLE_HEADER   : ProcedureReturn 50035
    Case #NEONF_ROLE_TREE     : ProcedureReturn 50023
    Case #NEONF_ROLE_TREEITEM : ProcedureReturn 50024
    Case #NEONF_ROLE_MENU     : ProcedureReturn 50009
    Case #NEONF_ROLE_MENUITEM : ProcedureReturn 50011
    Case #NEONF_ROLE_DIALOG   : ProcedureReturn 50033
    Case #NEONF_ROLE_LINK     : ProcedureReturn 50005
    Case #NEONF_ROLE_IMAGE    : ProcedureReturn 50006
    Case #NEONF_ROLE_GROUP    : ProcedureReturn 50026
    Case #NEONF_ROLE_DOCUMENT : ProcedureReturn 50020
  EndSelect
  ProcedureReturn 50020
EndProcedure

Procedure.i nfUiaProperty(*This, id.l, *var)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i, *N.nfAccNode, hidden.b
  FillMemory(*var, 24)
  If *O\Node = 0
    Select id
      Case 30005 : nfUiaSetText(*var, GetWindowTitle(Util_MainWindowID))
      Case 30003 : nfUiaSetLong(*var, 50033)
      Case 30016, 30017, 30010, 30009 : nfUiaSetBool(*var, #True)
      Case 30024 : nfUiaSetText(*var, "NeonArcade")
    EndSelect
    ProcedureReturn 0
  EndIf
  index = nfAccFind(*O\Node) : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  *N = @nfAcc(index)
  Select id
    Case 30005 : nfUiaSetText(*var, *N\Name)
    Case 30003 : nfUiaSetLong(*var, nfUiaType(*N\Role, *N\Flags))
    Case 30010 : nfUiaSetBool(*var, Bool(Not *N\Flags & #NEONF_IS_DISABLED))
    Case 30009 : nfUiaSetBool(*var, Bool(*N\Zone <> 0 And Not *N\Flags & #NEONF_IS_DISABLED))
    Case 30008 : nfUiaSetBool(*var, Bool(*N\ID = nfAccFocusID))
    Case 30011 : nfUiaSetText(*var, "neon" + Str(*N\ID))
    Case 30013 : If *N\Help <> "" : nfUiaSetText(*var, *N\Help) : EndIf
    Case 30016, 30017 : nfUiaSetBool(*var, #True)
    Case 30019 : nfUiaSetBool(*var, *N\Flags & #NEONF_IS_PASSWORD)
    Case 30022 : nfUiaSetBool(*var, *N\Flags & #nfIsHidden)
    Case 30024 : nfUiaSetText(*var, "NeonArcade")
    Case 30152 : If *N\Count > 0 : nfUiaSetLong(*var, *N\Pos) : EndIf
    Case 30154 : If *N\Level > 0 : nfUiaSetLong(*var, *N\Level) : EndIf
    Case 30153 : If *N\Count > 0 : nfUiaSetLong(*var, *N\Count) : EndIf
    Case 30174 : nfUiaSetBool(*var, Bool(*N\Role = #NEONF_ROLE_DIALOG))
  EndSelect
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaHostProvider(*This, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This)
  *out\i = 0
  If *O\Node = 0 And nfUiaHost And IsGadget(Util_MainGadgetID) : ProcedureReturn nfUiaHost(GadgetID(Util_MainGadgetID), *out) : EndIf
  ProcedureReturn 0
EndProcedure

; --- IRawElementProviderFragment ---
Procedure.i nfUiaNavigate(*This, direction.l, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = -1, i.i, parent.i, found.i = 0, *made
  *out\i = 0
  If *O\Node : index = nfAccFind(*O\Node) : If index < 0 : ProcedureReturn #nfUiaGone : EndIf : EndIf
  Select direction
    Case 0                         ; parent
      If *O\Node = 0 : ProcedureReturn 0 : EndIf
      found = 0 : If nfAcc(index)\Parent >= 0 : found = nfAcc(nfAcc(index)\Parent)\ID : EndIf
      *made = nfUiaMake(found) : If *made : *out\i = *made + SizeOf(Integer) : EndIf
      ProcedureReturn 0
    Case 1                         ; next
      If *O\Node = 0 : ProcedureReturn 0 : EndIf
      parent = nfAcc(index)\Parent
      For i = index + 1 To nfAccCount - 1 : If nfAcc(i)\Parent = parent : found = nfAcc(i)\ID : Break : EndIf : Next
    Case 2                         ; previous
      If *O\Node = 0 : ProcedureReturn 0 : EndIf
      parent = nfAcc(index)\Parent
      For i = index - 1 To 0 Step -1 : If nfAcc(i)\Parent = parent : found = nfAcc(i)\ID : Break : EndIf : Next
    Case 3                         ; first child
      For i = 0 To nfAccCount - 1 : If nfAcc(i)\Parent = index : found = nfAcc(i)\ID : Break : EndIf : Next
    Case 4                         ; last child
      For i = nfAccCount - 1 To 0 Step -1 : If nfAcc(i)\Parent = index : found = nfAcc(i)\ID : Break : EndIf : Next
  EndSelect
  If found : *made = nfUiaMake(found) : If *made : *out\i = *made + SizeOf(Integer) : EndIf : EndIf
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaRuntimeId(*This, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This), *sa, *data
  *out\i = 0
  If *O\Node = 0 Or Not nfSafeArray : ProcedureReturn 0 : EndIf
  *sa = nfSafeArray(3, 0, 2)
  If *sa And nfSafeData(*sa, @*data) = 0
    PokeL(*data, 3) : PokeL(*data + 4, *O\Node)        ; UiaAppendRuntimeId, then our own number
    nfSafeUn(*sa)
    *out\i = *sa
  EndIf
  ProcedureReturn 0
EndProcedure

; Canvas units to pixels of the screen
Procedure nfUiaToScreen(X.f, Y.f, W.f, H.f, *R.nfUiaRect)
  Protected pt.POINT, sx.d = 1.0, sy.d = 1.0
  If Util_BaseWidth > 0.0 : sx = GL_ViewportW / Util_BaseWidth : EndIf
  If Util_BaseHeight > 0.0 : sy = GL_ViewportH / Util_BaseHeight : EndIf
  If IsGadget(Util_MainGadgetID) : ClientToScreen_(GadgetID(Util_MainGadgetID), @pt) : EndIf
  *R\left = pt\x + GL_ViewportX + X * sx : *R\top = pt\y + GL_ViewportY + Y * sy
  *R\width = W * sx : *R\height = H * sy
EndProcedure

Procedure.i nfUiaBounds(*This, *R.nfUiaRect)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i, x.f
  *R\left = 0.0 : *R\top = 0.0 : *R\width = 0.0 : *R\height = 0.0
  If *O\Node = 0 : nfUiaToScreen(0.0, 0.0, Util_BaseWidth, Util_BaseHeight, *R) : ProcedureReturn 0 : EndIf
  index = nfAccFind(*O\Node) : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  x = nfAcc(index)\X : If Neon_MirrorX : x = Util_BaseWidth - x - nfAcc(index)\W : EndIf
  If Not nfAcc(index)\Flags & #nfIsHidden : nfUiaToScreen(x, nfAcc(index)\Y, nfAcc(index)\W, nfAcc(index)\H, *R) : EndIf
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaRoots(*This, *out.Integer)
  *out\i = 0
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaSetFocus(*This)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i
  If IsGadget(Util_MainGadgetID) : SetFocus_(GadgetID(Util_MainGadgetID)) : EndIf
  If *O\Node = 0 : ProcedureReturn 0 : EndIf
  index = nfAccFind(*O\Node) : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If nfAcc(index)\Zone : nfAccAsk(#nfAskFocus, nfAcc(index)\Zone) : EndIf
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaFragmentRoot(*This, *out.Integer)
  Protected *made = nfUiaMake(0)
  *out\i = 0 : If *made : *out\i = *made + 2 * SizeOf(Integer) : EndIf
  ProcedureReturn 0
EndProcedure

; --- IRawElementProviderFragmentRoot ---
Procedure.i nfUiaFromPoint(*This, x.d, y.d, *out.Integer)
  Protected r.nfUiaRect, i.i, best.i = 0, *made, cx.f, cy.f, nx.f
  *out\i = 0
  nfUiaToScreen(0.0, 0.0, Util_BaseWidth, Util_BaseHeight, @r)
  If r\width <= 0.0 Or r\height <= 0.0 : ProcedureReturn 0 : EndIf
  cx = (x - r\left) / r\width * Util_BaseWidth : cy = (y - r\top) / r\height * Util_BaseHeight
  If Neon_MirrorX : cx = Util_BaseWidth - cx : EndIf
  For i = 0 To nfAccCount - 1      ; the last one said lies on top
    nx = nfAcc(i)\X
    If Not nfAcc(i)\Flags & #nfIsHidden And cx >= nx And cx < nx + nfAcc(i)\W And cy >= nfAcc(i)\Y And cy < nfAcc(i)\Y + nfAcc(i)\H : best = nfAcc(i)\ID : EndIf
  Next
  *made = nfUiaMake(best) : If *made : *out\i = *made + SizeOf(Integer) : EndIf
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaGetFocus(*This, *out.Integer)
  Protected *made
  *out\i = 0
  If nfAccFocusID And nfAccFind(nfAccFocusID) >= 0 : *made = nfUiaMake(nfAccFocusID) : If *made : *out\i = *made + SizeOf(Integer) : EndIf : EndIf
  ProcedureReturn 0
EndProcedure

; --- what a node can be asked to do ---
Procedure.i nfUiaPress(*This)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If nfAcc(index)\Flags & #NEONF_IS_DISABLED : ProcedureReturn $80040200 : EndIf      ; UIA_E_ELEMENTNOTENABLED
  nfAccAsk(#nfAskPress, nfAcc(index)\Zone)
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaState(*This, *out.Long, Flag.i)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  *out\l = 0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  *out\l = Bool(nfAcc(index)\Flags & Flag)
  ProcedureReturn 0
EndProcedure
Procedure.i nfUiaToggleState(*This, *out.Long) : ProcedureReturn nfUiaState(*This, *out, #NEONF_IS_CHECKED) : EndProcedure
Procedure.i nfUiaIsSelected(*This, *out.Long)  : ProcedureReturn nfUiaState(*This, *out, #NEONF_IS_SELECTED) : EndProcedure
Procedure.i nfUiaExpandState(*This, *out.Long) : ProcedureReturn nfUiaState(*This, *out, #NEONF_IS_EXPANDED) : EndProcedure
Procedure.i nfUiaIsReadOnly(*This, *out.Long)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  *out\l = 1 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  Select nfAcc(index)\Role
    Case #NEONF_ROLE_EDIT, #NEONF_ROLE_COMBO, #NEONF_ROLE_SLIDER, #NEONF_ROLE_SPINNER : *out\l = Bool(nfAcc(index)\Flags & (#NEONF_IS_READONLY | #NEONF_IS_DISABLED))
  EndSelect
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaNothing(*This)
  ProcedureReturn $80131509        ; UIA_E_INVALIDOPERATION: one thing at a time is selected here
EndProcedure

Procedure.i nfUiaContainer(*This, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  *out\i = 0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If nfAcc(index)\Parent >= 0 : *out\i = nfUiaMake(nfAcc(nfAcc(index)\Parent)\ID) : EndIf
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaExpandTo(*This, Open.b)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If Bool(nfAcc(index)\Flags & #NEONF_IS_EXPANDED) = Open : ProcedureReturn 0 : EndIf
  If nfAcc(index)\Role = #NEONF_ROLE_TREEITEM Or ((nfAcc(index)\Zone >> 42) & $3FFFFF) = 9
    nfAccAsk(#nfAskNum, nfAcc(index)\Zone, "", Open)      ; a press would select it, or put the caret in it
  Else
    nfAccAsk(#nfAskPress, nfAcc(index)\Zone)
  EndIf
  ProcedureReturn 0
EndProcedure
Procedure.i nfUiaExpand(*This)   : ProcedureReturn nfUiaExpandTo(*This, #True)  : EndProcedure
Procedure.i nfUiaCollapse(*This) : ProcedureReturn nfUiaExpandTo(*This, #False) : EndProcedure

Procedure.i nfUiaSetValue(*This, *text)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If (nfAcc(index)\Role <> #NEONF_ROLE_EDIT And nfAcc(index)\Role <> #NEONF_ROLE_COMBO) Or nfAcc(index)\Flags & (#NEONF_IS_READONLY | #NEONF_IS_DISABLED) : ProcedureReturn $80040200 : EndIf
  If *text : nfAccAsk(#nfAskText, nfAcc(index)\Zone, PeekS(*text)) : EndIf
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaGetValue(*This, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node), text.s
  *out\i = 0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  text = nfAcc(index)\Value : If nfAcc(index)\Flags & #NEONF_IS_PASSWORD : text = "" : EndIf      ; never a password
  *out\i = SysAllocString_(@text)
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaSetNum(*This, value.d)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If nfAcc(index)\Flags & (#NEONF_IS_READONLY | #NEONF_IS_DISABLED) : ProcedureReturn $80040200 : EndIf
  If value < nfAcc(index)\MinV Or value > nfAcc(index)\MaxV : ProcedureReturn $80070057 : EndIf
  nfAccAsk(#nfAskNum, nfAcc(index)\Zone, "", value)
  ProcedureReturn 0
EndProcedure

Procedure.i nfUiaNum(*This, *out.Double, Which.i)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  *out\d = 0.0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  Select Which
    Case 0 : *out\d = nfAcc(index)\Num
    Case 1 : *out\d = nfAcc(index)\MaxV
    Case 2 : *out\d = nfAcc(index)\MinV
    Case 3 : *out\d = nfAcc(index)\StepV * 5.0
    Case 4 : *out\d = nfAcc(index)\StepV
  EndSelect
  *out\d = Round(*out\d * 100000.0, #PB_Round_Nearest) / 100000.0      ; 0.65, not what a short float makes of it
  ProcedureReturn 0
EndProcedure
Procedure.i nfUiaNumNow(*This, *out.Double)   : ProcedureReturn nfUiaNum(*This, *out, 0) : EndProcedure
Procedure.i nfUiaNumMax(*This, *out.Double)   : ProcedureReturn nfUiaNum(*This, *out, 1) : EndProcedure
Procedure.i nfUiaNumMin(*This, *out.Double)   : ProcedureReturn nfUiaNum(*This, *out, 2) : EndProcedure
Procedure.i nfUiaNumLarge(*This, *out.Double) : ProcedureReturn nfUiaNum(*This, *out, 3) : EndProcedure
Procedure.i nfUiaNumSmall(*This, *out.Double) : ProcedureReturn nfUiaNum(*This, *out, 4) : EndProcedure

Procedure.i nfUiaScrollTo(*This)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If nfAcc(index)\Zone : nfAccAsk(#nfAskFocus, nfAcc(index)\Zone) : EndIf
  ProcedureReturn 0
EndProcedure

XIncludeFile #PB_Compiler_FilePath + "GlUIFlutterAccessText.pbi"

; The tables: three methods every interface begins with, then its own in the order of its definition
Procedure nfUiaTableMake(Face.i, *m0, *m1 = 0, *m2 = 0, *m3 = 0, *m4 = 0, *m5 = 0, *m6 = 0)
  Protected *t = AllocateMemory(10 * SizeOf(Integer))
  PokeI(*t, @nfUiaQuery()) : PokeI(*t + 8, @nfUiaAddRef()) : PokeI(*t + 16, @nfUiaRelease())
  PokeI(*t + 24, *m0) : PokeI(*t + 32, *m1) : PokeI(*t + 40, *m2) : PokeI(*t + 48, *m3) : PokeI(*t + 56, *m4) : PokeI(*t + 64, *m5) : PokeI(*t + 72, *m6)
  *nfUiaTable(Face) = *t
EndProcedure

Procedure.b nfUiaReady()
  If nfUiaTried : ProcedureReturn Bool(nfUiaReturn <> 0) : EndIf
  nfUiaTried = #True
  nfUiaLib = OpenLibrary(#PB_Any, "UIAutomationCore.dll") : nfOleLib = OpenLibrary(#PB_Any, "oleaut32.dll")
  If Not nfUiaLib Or Not nfOleLib : ProcedureReturn #False : EndIf
  nfUiaReturn = GetFunction(nfUiaLib, "UiaReturnRawElementProvider") : nfUiaHost = GetFunction(nfUiaLib, "UiaHostProviderFromHwnd")
  nfUiaListening = GetFunction(nfUiaLib, "UiaClientsAreListening") : nfUiaEvent = GetFunction(nfUiaLib, "UiaRaiseAutomationEvent")
  nfUiaStructure = GetFunction(nfUiaLib, "UiaRaiseStructureChangedEvent") : nfUiaNotify = GetFunction(nfUiaLib, "UiaRaiseNotificationEvent")
  nfSafeArray = GetFunction(nfOleLib, "SafeArrayCreateVector") : nfSafeData = GetFunction(nfOleLib, "SafeArrayAccessData") : nfSafeUn = GetFunction(nfOleLib, "SafeArrayUnaccessData")
  nfUiaProp = GetFunction(nfUiaLib, "UiaRaiseAutomationPropertyChangedEvent") : nfUiaNone = GetFunction(nfUiaLib, "UiaGetReservedNotSupportedValue")
  nfSafePut = GetFunction(nfOleLib, "SafeArrayPutElement")
  If Not nfSafePut Or Not nfSafeArray Or Not nfSafeData Or Not nfSafeUn : nfUiaReturn = 0 : EndIf
  nfUiaTableMake(0, @nfUiaOptions(), @nfUiaPattern(), @nfUiaProperty(), @nfUiaHostProvider())
  nfUiaTableMake(1, @nfUiaNavigate(), @nfUiaRuntimeId(), @nfUiaBounds(), @nfUiaRoots(), @nfUiaSetFocus(), @nfUiaFragmentRoot())
  nfUiaTableMake(2, @nfUiaFromPoint(), @nfUiaGetFocus())
  nfUiaTableMake(3, @nfUiaPress())
  nfUiaTableMake(4, @nfUiaPress(), @nfUiaToggleState())
  nfUiaTableMake(5, @nfUiaSetValue(), @nfUiaGetValue(), @nfUiaIsReadOnly())
  nfUiaTableMake(6, @nfUiaSetNum(), @nfUiaNumNow(), @nfUiaIsReadOnly(), @nfUiaNumMax(), @nfUiaNumMin(), @nfUiaNumLarge(), @nfUiaNumSmall())
  nfUiaTableMake(7, @nfUiaPress(), @nfUiaNothing(), @nfUiaNothing(), @nfUiaIsSelected(), @nfUiaContainer())
  nfUiaTableMake(8, @nfUiaExpand(), @nfUiaCollapse(), @nfUiaExpandState())
  nfUiaTableMake(9, @nfUiaScrollTo())
  nfReadTables()
  ProcedureReturn Bool(nfUiaReturn <> 0)
EndProcedure

; WM_GETOBJECT for UI Automation: the window's own element, with everything in it below
Procedure.i nfUiaGetObject(hwnd.i, wParam.i, lParam.i)
  Protected *root, result.i
  If (lParam & $FFFFFFFF) <> $FFFFFFE7 Or Not nfUiaReady() : ProcedureReturn 0 : EndIf      ; UiaRootObjectId = -25
  nfUiaAsked = #True : If Not nfAccOn : NeonF_Access() : nfAccWake() : EndIf
  *root = nfUiaMake(0) : If Not *root : ProcedureReturn 0 : EndIf
  result = nfUiaReturn(hwnd, wParam, lParam, *root)
  nfUiaRelease(*root)
  ProcedureReturn result
EndProcedure

Procedure nfAccChanged(Tree.b, Focus.b)
  Protected *made
  If Not nfUiaAsked Or Not nfUiaReady() : ProcedureReturn : EndIf
  If nfUiaListening : If Not nfUiaListening() : ProcedureReturn : EndIf : EndIf
  If Tree And nfUiaStructure
    *made = nfUiaMake(0) : If *made : nfUiaStructure(*made, 2, 0, 0) : nfUiaRelease(*made) : EndIf      ; the children are others now
  EndIf
  If Focus And nfUiaEvent
    *made = nfUiaMake(nfAccFocusID) : If *made : nfUiaEvent(*made, 20005) : nfUiaRelease(*made) : EndIf
  EndIf
EndProcedure

Procedure nfAccAnnounce(Text.s, Now.b = #False)
  Protected how.l = 2, *made, *a, *b, id.s = "NeonF"
  nfAccSaid = Text
  If Not nfUiaAsked Or Not nfUiaReady() Or Not nfUiaNotify : ProcedureReturn : EndIf
  *made = nfUiaMake(0) : If Not *made : ProcedureReturn : EndIf
  If Now : how = 1 : EndIf                       ; in place of what is being said, else after it
  *a = SysAllocString_(@Text) : *b = SysAllocString_(@id)
  nfUiaNotify(*made, 4, how, *a, *b)
  SysFreeString_(*a) : SysFreeString_(*b)
  nfUiaRelease(*made)
EndProcedure

; What has changed since the last frame, for whoever listens
Structure nfTold
  Name.s : Value.s
  Flags.i
  Num.f
  Caret.i : Anchor.i
  Round.i
EndStructure
Global NewMap nfTold.nfTold(), nfToldRound.i = 0

Procedure nfTellState(*made, Id.i, Kind.i, State.i)   ; Kind: 3 a number, 11 yes or no
  Protected Dim a.q(2), Dim b.q(2)                     ; VARIANTs
  If Kind = 11
    nfUiaSetBool(@a(0), Bool(Not State)) : nfUiaSetBool(@b(0), State)
  Else
    nfUiaSetLong(@a(0), Bool(Not State)) : nfUiaSetLong(@b(0), State)
  EndIf
  nfUiaProp(*made, Id, @a(0), @b(0))
EndProcedure
Procedure nfTellText(*made, Id.i, Was.s, Now.s)
  Protected Dim a.q(2), Dim b.q(2)
  nfUiaSetText(@a(0), Was) : nfUiaSetText(@b(0), Now)
  nfUiaProp(*made, Id, @a(0), @b(0))
  SysFreeString_(a(1)) : SysFreeString_(b(1))
EndProcedure

Procedure nfAccSync()
  Protected i.i, *N.nfAccNode, *T.nfTold, *made, diff.i, Dim a.q(2), Dim b.q(2)
  If Not nfUiaAsked Or Not nfUiaReady() Or Not nfUiaProp : ProcedureReturn : EndIf
  If nfUiaListening : If Not nfUiaListening() : ClearMap(nfTold()) : ProcedureReturn : EndIf : EndIf
  nfToldRound + 1
  For i = 0 To nfAccCount - 1
    *N = @nfAcc(i)
    If FindMapElement(nfTold(), Str(*N\ID))
      *T = @nfTold() : *made = 0
      diff = *T\Flags ! *N\Flags
      If diff Or *T\Num <> *N\Num Or *T\Value <> *N\Value Or *T\Name <> *N\Name Or *T\Caret <> *N\Caret Or *T\Anchor <> *N\Anchor
        *made = nfUiaMake(*N\ID)
        If *made
          If *T\Name <> *N\Name : nfTellText(*made, 30005, *T\Name, *N\Name) : EndIf
          If diff & #NEONF_IS_DISABLED : nfTellState(*made, 30010, 11, Bool(Not *N\Flags & #NEONF_IS_DISABLED)) : EndIf
          If diff & #NEONF_IS_CHECKED And nfUiaHas(i, 4) : nfTellState(*made, 30086, 3, Bool(*N\Flags & #NEONF_IS_CHECKED)) : EndIf
          If diff & #NEONF_IS_EXPANDED : nfTellState(*made, 30070, 3, Bool(*N\Flags & #NEONF_IS_EXPANDED)) : EndIf
          If diff & #NEONF_IS_SELECTED
            nfTellState(*made, 30079, 11, Bool(*N\Flags & #NEONF_IS_SELECTED))
            If *N\Flags & #NEONF_IS_SELECTED : nfUiaEvent(*made, 20012) : EndIf      ; it is the one that is selected now
          EndIf
          If *T\Num <> *N\Num And *N\Flags & #nfIsRanged
            PokeW(@a(0), 5) : PokeD(@a(1), *T\Num) : PokeW(@b(0), 5) : PokeD(@b(1), *N\Num) : nfUiaProp(*made, 30047, @a(0), @b(0))
          EndIf
          If *T\Value <> *N\Value And Not *N\Flags & #NEONF_IS_PASSWORD
            nfTellText(*made, 30045, *T\Value, *N\Value) : If nfUiaReads(i) : nfUiaEvent(*made, 20015) : EndIf
          EndIf
          If (*T\Caret <> *N\Caret Or *T\Anchor <> *N\Anchor) And nfUiaReads(i) : nfUiaEvent(*made, 20014) : EndIf
          nfUiaRelease(*made)
        EndIf
      EndIf
    Else
      *T = AddMapElement(nfTold(), Str(*N\ID))
    EndIf
    *T\Name = *N\Name : *T\Value = *N\Value : *T\Flags = *N\Flags : *T\Num = *N\Num : *T\Caret = *N\Caret : *T\Anchor = *N\Anchor : *T\Round = nfToldRound
  Next
  ForEach nfTold() : If nfTold()\Round <> nfToldRound : DeleteMapElement(nfTold()) : EndIf : Next
EndProcedure

CompilerElse
  XIncludeFile #PB_Compiler_FilePath + "GlUIFlutterAccessLinux.pbi"
CompilerEndIf

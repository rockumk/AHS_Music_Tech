-- @description Numbers2Notes shared colors
-- @version 1.0.4
-- @author Rock Kennedy
-- @noindex
-- Edit the reference hue once to update every linked treatment on restart.
-- Reference and track values are 0xRRGGBB. UI values are packed for ReaImGui.
local C = {}
C.reference = {
    ["1"]=0xF96868, b2=0xD33500, ["2"]=0xF88E4C, b3=0xB45A00,
    ["3"]=0xC6A822, ["4"]=0x49AB3C, b5=0x007E88, ["5"]=0x5FA2F9,
    b6=0x6D65DA, ["6"]=0xA672FB, b7=0xBF0BD7, ["7"]=0xF963C6
}
local function rgb(c) return {c>>16,(c>>8)&255,c&255} end
-- Set the darkest and lightest RGB channels for each treatment. Rescaling
-- the remaining channel preserves the reference hue, including pure red.
local function shade(key,lo,hi)
    local v=rgb(C.reference[key])
    local a,b=math.min(table.unpack(v)),math.max(table.unpack(v))
    local n=0
    for _,x in ipairs(v) do
        n=(n<<8) | math.floor(.5+(a==b and (lo+hi)/2 or lo+(hi-lo)*(x-a)/(b-a)))
    end
    return n
end
-- Colored ink on dark backgrounds, using the brighter chromatic palette.
-- Tint percentages are relative to the Ruler's standard upper/lower lane fills.
C.harmony={
    tint=133, offsets={b2=12,b3=12},
    ink={["6"]=shade("6",120,251)}
}
function C.harmonyCommand()
    local colors,tints={},{}
    for i,k in ipairs({"1","b2","2","b3","3","4","b5","5","b6","6","b7","7"}) do
        colors[i]=("%06X"):format(C.harmony.ink[k] or C.reference[k])
        local level=C.harmony.tint+(C.harmony.offsets[k] or 0)
        tints[i]=("%03d"):format(math.max(0,math.min(500,level)))
    end
    -- Mode 01 is the MIDI-map treatment with colored numbers and letters.
    return "01"..table.concat(colors)..table.concat(tints)
end
C.tracks={
    chord=shade("1",150,207), audio=shade("2",136,214), midi=shade("3",106,228),
    topline=shade("4",162,197), step=shade("b5",160,207), bass=shade("5",160,207),
    split=shade("6",139,210), reverb=0xADAED4, delay=0x86B5AF,
    black=0x494B50, white=0xE6E6E6, drums=0x909090, chart=0x969696
}
local S={
    Intro=rgb(shade("b5",20,102)), Verse=rgb(shade("5",51,102)),
    ["Pre-Chorus"]=rgb(shade("6",51,102)), Chorus=rgb(shade("1",41,102)),
    Turn=rgb(0x48475C), Bridge=rgb(shade("3",20,102)),
    Solo=rgb(shade("4",20,82)), Outro=rgb(shade("b5",51,82)),
    ["Count-In"]=rgb(0x474747), Default=rgb(0x47475C), ["else"]=rgb(0x353535)
}
S.Ramp,S["Middle 8"],S.Turnaround=S["Pre-Chorus"],S.Bridge,S.Turn
S["Count In"],S["#"]=S["Count-In"],S["Count-In"]
for _,name in ipairs({"Drop","Breakdown","Fadeout","User 1","User 2","User 3"}) do
    S[name]=rgb(0x383838)
end
C.sections=S
local function solid(hex) return (hex<<8)|255 end
C.ui={
    TitleBg=0xD5D5D5FF,
    TitleBgActive=0xD5D5D5FF,
    TitleBgCollapsed=0xD5D5D5FF,
    MenuBarBg=0xD5D5D5FF,
    InputTextCursor=0x000000FF,
    Text=0x000000FF,
    ChildBg=0xC8858500,
    PopupBg=0xE3E8EEFF,
    BorderShadow=0x466C9000,
    FrameBg=0xFFFFFFFE,
    FrameBgHovered=0xD7EAF4FF,
    FrameBgActive=0xC0DBEAFF,
    ScrollbarBg=0x82589E87,
    TabHovered=0xFFFFFFFF,
    TabUnfocused=0xB7C4D0FF,
    TableHeaderBg=0xC9BB00FF,
    DockingEmptyBg=0x00F2FFFF,
    TableRowBg=0xFF000000,
    TableBorderLight=0x0000FFFF,
    window=solid(shade("5",80,112)), charcoal=0x393B3DFF,
    button=solid(C.tracks.step), hover=0xD0E8E9FF, pressed=0x7DA9ADFF,
    tab=0xD8DCDEFF, selected=solid(C.tracks.step), utility=0xEAECEEFF
}
-- Keep the active chord red and the progress line teal on both paper colors.
C.webcast={
    dock=C.ui.window>>8,
    accent=shade("1",20,156), darkAccent=shade("1",172,255),
    line=shade("b5",0,121), darkLine=shade("b5",115,234)
}
C.entry={}
for key in pairs(C.reference) do
    local flat=key:sub(1,1)=="b"
    C.entry[key]=rgb(shade(key,flat and 10 or (key=="6" and 82 or 52),flat and 178 or 255))
end
-- Resolve subdued fills against the same fixed charcoal on every theme.
-- The returned button and its hover and press states are fully opaque.
local function entryFill(color)
    local weight=color & 255
    if weight==255 then return color end
    local result=255
    for shift=8,24,8 do
        local a,b=(color>>shift)&255,(C.ui.charcoal>>shift)&255
        result=result | (((a*weight+b*(255-weight)+127)//255)<<shift)
    end
    return result
end
C.naturalRoots={"1","2","3","4","5","6","7"}
C.flatRoots={"1","b2","b3","4","b5","b6","b7"}
C.bright,C.subdued={},{}
for root,v in pairs(C.entry) do
    local hex=(v[1]<<16)|(v[2]<<8)|v[3]
    C.bright[root]=solid(hex)
    C.subdued[root]=entryFill((hex<<8)|51) -- 20% pitch, 80% charcoal
end
-- Harmony and bass strips. Larger divisors produce darker fills.
C.guides={diatonic=375,chromatic=575}
-- Editor accents use packed RGBA, just like the main window.
C.ui.record=solid(C.tracks.chord)
C.ui.play=solid(C.tracks.topline)
C.ui.gold=solid(C.tracks.midi)
C.ui.panel=solid(shade("5",32,45))
C.ui.panelHover=solid(shade("b5",52,72))
C.ui.progress=solid(shade("4",85,229))
-- Generated section names may include a number or pattern variant.
-- Unknown regions retain their project color. Never recolor the project here.
local sectionNames={}
for label,color in pairs(S) do
    sectionNames[label:lower():gsub("[%s%-]","")]=color
end
function C.sectionRGB(name)
    local key=(name or ""):lower():gsub("[%s%-]","")
    return sectionNames[key] or sectionNames[(key:gsub("%d+[abcd]?$",""))]
end
return C

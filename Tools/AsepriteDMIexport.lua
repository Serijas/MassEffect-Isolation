--[[
  Export as DMI  -  saves the open Aseprite sprite as a BYOND icon file (.dmi)

  INSTALL
    1. In Aseprite: File > Scripts > Open Scripts Folder
    2. Put this file in that folder
    3. File > Scripts > Rescan Scripts Folder
    4. Run it from File > Scripts > Export as DMI

  HOW A SPRITE BECOMES A DMI
    - The canvas is the size of ONE icon (for example 64x128).
    - Each tag in the timeline is one icon state, named after the tag.
      With no tags, the whole timeline is a single state.
    - Directions are frames, always in BYOND's order:
        4 directions: South, North, East, West
        8 directions: South, North, East, West, SE, SW, NE, NW
    - Only visible layers are exported.
    - Frame durations become BYOND delays (100 ms = 1 tick of delay).
    - Ping-pong tags become "rewind" states, and a tag's repeat count
      becomes BYOND's loop count.

  PER-STATE OPTIONS
    Add square brackets to the end of a tag name. They are not part of the
    state name in the .dmi.
        testplayer [4]        4 directions
        testfloor [1]         1 direction
        testplayer [4 move]   4 directions, movement state
    States without a number use the Directions setting in the window.

  COMMAND LINE
    aseprite -b file.aseprite --script-param out=file.dmi
             --script-param dirs=4 --script-param order=direction
             --script "Export as DMI.lua"
    (order is "direction" or "pose"; name= sets the state name if untagged)
]]

local ORDER_BY_DIR  = "All frames of South, then North..."
local ORDER_BY_POSE = "Pose 1 in every direction, then pose 2..."

---------------------------------------------------------------------------
-- PNG helpers

local crcTable = {}
for i = 0, 255 do
  local c = i
  for _ = 1, 8 do
    if c & 1 == 1 then c = 0xEDB88320 ~ (c >> 1) else c = c >> 1 end
  end
  crcTable[i] = c
end

local function crc32(s)
  local c = 0xFFFFFFFF
  for i = 1, #s do
    c = crcTable[(c ~ s:byte(i)) & 0xFF] ~ (c >> 8)
  end
  return c ~ 0xFFFFFFFF
end

local function adler32(s)
  local a, b = 1, 0
  for i = 1, #s do
    a = (a + s:byte(i)) % 65521
    b = (b + a) % 65521
  end
  return (b << 16) | a
end

-- A valid zlib stream made of uncompressed blocks. The text is tiny, so
-- there is nothing to gain from compressing it.
local function zlibStore(s)
  local out = { "\x78\x01" }
  local pos = 1
  repeat
    local block = s:sub(pos, pos + 65534)
    pos = pos + #block
    local final = pos > #s and 1 or 0
    out[#out + 1] = string.pack("<BI2I2", final, #block, ~#block & 0xFFFF)
    out[#out + 1] = block
  until pos > #s
  out[#out + 1] = string.pack(">I4", adler32(s))
  return table.concat(out)
end

-- Rebuilds a PNG with the DMI text in it, keeping only the chunks that
-- BYOND needs.
local function addDescription(png, text)
  if png:sub(1, 8) ~= "\x89PNG\r\n\x1a\n" then
    error("Aseprite did not produce a readable PNG.", 0)
  end
  local keep = { IHDR = true, PLTE = true, tRNS = true, IDAT = true, IEND = true }
  local out = { png:sub(1, 8) }
  local pos, added = 9, false
  while pos <= #png do
    local len, kind = string.unpack(">I4c4", png, pos)
    if kind == "IDAT" and not added then
      local body = "zTXt" .. "Description\0\0" .. zlibStore(text)
      out[#out + 1] = string.pack(">I4", #body - 4) .. body
                      .. string.pack(">I4", crc32(body))
      added = true
    end
    if keep[kind] then out[#out + 1] = png:sub(pos, pos + len + 11) end
    pos = pos + len + 12
  end
  return table.concat(out)
end

---------------------------------------------------------------------------
-- Reading the sprite

-- "walk [4 move]" -> "walk", 4, true. Brackets holding anything else are
-- left alone as part of the name.
local function parseName(raw)
  local name, options = raw:match("^(.-)%s*%[([^%[%]]*)%]%s*$")
  if not name then return raw, nil, false end
  local dirs, move, any = nil, false, false
  for word in options:gmatch("[^%s,]+") do
    any = true
    word = word:lower()
    if word == "1" or word == "4" or word == "8" then
      dirs = tonumber(word)
    elseif word == "move" or word == "movement" then
      move = true
    else
      return raw, nil, false
    end
  end
  if not any then return raw, nil, false end
  return name, dirs, move
end

local function formatDelay(seconds)
  local s = string.format("%.3f", seconds * 10):gsub("0+$", ""):gsub("%.$", "")
  return s == "0" and "0.01" or s
end

local function plural(n, word)
  return n .. " " .. word .. (n == 1 and "" or "s")
end

-- Returns the list of states, or raises a readable error.
local function collectStates(sprite, opts, warnings)
  local sources = {}
  for _, tag in ipairs(sprite.tags) do
    local hasRepeats, repeats = pcall(function() return tag.repeats end)
    sources[#sources + 1] = {
      raw = tag.name,
      first = tag.fromFrame.frameNumber,
      last = tag.toFrame.frameNumber,
      aniDir = tag.aniDir,
      repeats = hasRepeats and repeats or 0,
    }
  end
  if #sources == 0 then
    sources[1] = { raw = opts.name, first = 1, last = #sprite.frames,
                   aniDir = AniDir.FORWARD, repeats = 0 }
  else
    local used, unused = {}, 0
    for _, s in ipairs(sources) do
      for f = s.first, s.last do used[f] = true end
    end
    for f = 1, #sprite.frames do
      if not used[f] then unused = unused + 1 end
    end
    if unused > 0 then
      warnings[#warnings + 1] = plural(unused, "frame") .. " outside any tag: not exported."
    end
  end
  table.sort(sources, function(a, b)
    if a.first ~= b.first then return a.first < b.first end
    if a.last ~= b.last then return a.last < b.last end
    return a.raw < b.raw
  end)

  local states, seen, problems = {}, {}, {}
  for _, src in ipairs(sources) do
    local name, dirs, move = parseName(src.raw)
    dirs = dirs or opts.dirs
    local total = src.last - src.first + 1

    local key = name .. (move and "\1" or "\0")
    if seen[key] then
      problems[#problems + 1] = '"' .. name .. '" is used by more than one tag.'
    end
    seen[key] = true

    if total % dirs ~= 0 then
      problems[#problems + 1] = string.format(
        '"%s" has %s, which does not divide into %d directions.',
        name, plural(total, "frame"), dirs)
    else
      local count = total // dirs
      local reverse = false
      local pingpong = false
      if src.aniDir == AniDir.REVERSE then
        reverse = true
      elseif src.aniDir == AniDir.PING_PONG then
        pingpong = true
      elseif AniDir.PING_PONG_REVERSE and src.aniDir == AniDir.PING_PONG_REVERSE then
        reverse, pingpong = true, true
      end

      -- Aseprite counts each half of a ping-pong as a repeat, BYOND counts
      -- the round trip.
      local loop = src.repeats
      if pingpong and loop == 1 then
        pingpong = false
      elseif pingpong then
        loop = (loop + 1) // 2
      end

      local function frameAt(dir, pose)   -- both from 0
        if reverse then pose = count - 1 - pose end
        if opts.order == "pose" then return src.first + pose * dirs + dir end
        return src.first + dir * count + pose
      end

      local st = { name = name, dirs = dirs, count = count, move = move,
                   rewind = pingpong, loop = loop, frames = {}, delays = {} }
      local mixed = false
      for pose = 0, count - 1 do
        local delay = formatDelay(sprite.frames[frameAt(0, pose)].duration)
        st.delays[#st.delays + 1] = delay
        for dir = 0, dirs - 1 do
          local f = frameAt(dir, pose)
          st.frames[#st.frames + 1] = f
          if formatDelay(sprite.frames[f].duration) ~= delay then mixed = true end
        end
      end
      if mixed and count > 1 then
        warnings[#warnings + 1] = '"' .. name .. '": frame times differ between'
          .. " directions, so South's were used."
      end
      states[#states + 1] = st
    end
  end

  if #problems > 0 then
    problems[#problems + 1] = ""
    problems[#problems + 1] = "To set one state's directions, end its tag name with [1], [4] or [8]."
    error(table.concat(problems, "\n"), 0)
  end
  return states
end

local function describe(sprite, states)
  local out = { "# BEGIN DMI", "version = 4.0",
                "\twidth = " .. sprite.width, "\theight = " .. sprite.height }
  local function add(line) out[#out + 1] = line end
  for _, st in ipairs(states) do
    add('state = "' .. st.name:gsub("\\", "\\\\"):gsub('"', '\\"') .. '"')
    add("\tdirs = " .. st.dirs)
    add("\tframes = " .. st.count)
    if st.count > 1 then
      add("\tdelay = " .. table.concat(st.delays, ","))
      if st.loop > 0 then add("\tloop = " .. st.loop) end
      if st.rewind then add("\trewind = 1") end
    end
    if st.move then add("\tmovement = 1") end
  end
  add("# END DMI")
  return table.concat(out, "\n") .. "\n"
end

---------------------------------------------------------------------------
-- Export

local function readFile(path)
  local f, err = io.open(path, "rb")
  if not f then error("Could not read " .. path .. "\n" .. tostring(err), 0) end
  local data = f:read("a")
  f:close()
  return data
end

local function export(sprite, opts)
  local warnings = {}
  local states = collectStates(sprite, opts, warnings)

  local cells = {}
  for _, st in ipairs(states) do
    for _, f in ipairs(st.frames) do cells[#cells + 1] = f end
  end
  local w, h = sprite.width, sprite.height
  local cols = math.ceil(math.sqrt(#cells))
  local rows = math.ceil(#cells / cols)

  local sheet = Image(w * cols, h * rows, ColorMode.RGB)
  sheet:clear()
  for i, f in ipairs(cells) do
    local cell = Image(w, h, ColorMode.RGB)
    cell:clear()
    cell:drawSprite(sprite, f)
    sheet:drawImage(cell, Point(((i - 1) % cols) * w, ((i - 1) // cols) * h),
                    255, BlendMode.SRC)
  end

  -- Aseprite only writes images by extension, so the sheet goes through a
  -- temporary .png first. The .dmi is not touched until that has worked.
  -- The name depends on the target, so two exports at once cannot mix.
  local temp = app.fs.joinPath(app.fs.tempPath,
    string.format("aseprite_dmi_%08x.png", crc32(opts.out)))
  if not sheet:saveAs(temp) then
    error("Could not write the temporary file " .. temp, 0)
  end
  local png = readFile(temp)
  os.remove(temp)
  local dmi = addDescription(png, describe(sprite, states))

  local f, err = io.open(opts.out, "wb")
  if not f then error("Could not write " .. opts.out .. "\n" .. tostring(err), 0) end
  local ok, werr = f:write(dmi)
  local closed, cerr = f:close()
  if not ok or not closed then
    error("Could not finish writing " .. opts.out .. "\n" .. tostring(werr or cerr), 0)
  end
  return states, warnings
end

---------------------------------------------------------------------------
-- Window

local function lines(text)
  local t = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do t[#t + 1] = line end
  return t
end

local function defaultPath(sprite)
  local folder = app.fs.filePath(sprite.filename)
  local title = app.fs.fileTitle(sprite.filename)
  if title == "" then title = "icon" end
  if folder == "" then folder = app.fs.userDocsPath end
  return app.fs.joinPath(folder, title .. ".dmi"), title
end

local function withDmiExtension(path)
  if app.fs.fileExtension(path):lower() ~= "dmi" then path = path .. ".dmi" end
  return path
end

local function runWindow(sprite)
  -- Settings are remembered per file until Aseprite closes.
  DMI_EXPORT_SETTINGS = DMI_EXPORT_SETTINGS or {}
  local path, title = defaultPath(sprite)
  local last = DMI_EXPORT_SETTINGS[sprite.filename]
    or { out = path, dirs = "1", order = ORDER_BY_DIR, name = title }

  while true do
    local dlg = Dialog("Export as DMI")
    dlg:label{ label = "Icon size:", text = sprite.width .. " x " .. sprite.height }
    if #sprite.tags == 0 then
      dlg:entry{ id = "name", label = "State name:", text = last.name }
    else
      dlg:label{ label = "States:", text = #sprite.tags .. " (one per tag)" }
    end
    dlg:combobox{ id = "dirs", label = "Directions:", option = last.dirs,
                  options = { "1", "4", "8" } }
    dlg:combobox{ id = "order", label = "Frame order:", option = last.order,
                  options = { ORDER_BY_DIR, ORDER_BY_POSE } }
    dlg:file{ id = "out", label = "Save to:", title = "Export as DMI", save = true,
              filename = last.out, filetypes = { "dmi" } }
    dlg:separator()
    dlg:label{ text = "Directions go South, North, East, West, SE, SW, NE, NW." }
    dlg:newrow()
    dlg:label{ text = "End a tag name with [1], [4] or [8] to set that state alone." }
    dlg:button{ id = "ok", text = "&Export", focus = true }
    dlg:button{ id = "cancel", text = "&Cancel" }
    dlg:show()

    local d = dlg.data
    if not d.ok then return end
    last = { out = d.out, dirs = d.dirs, order = d.order, name = d.name or last.name }
    DMI_EXPORT_SETTINGS[sprite.filename] = last

    local go = true
    if d.out == nil or d.out == "" then
      app.alert{ title = "Export as DMI", text = "Choose where to save the .dmi first." }
      go = false
    else
      last.out = withDmiExtension(d.out)
      if app.fs.isFile(last.out) then
        go = app.alert{ title = "Export as DMI",
          text = { app.fs.fileName(last.out) .. " already exists.",
                   "Every icon state in it will be replaced by this sprite's." },
          buttons = { "&Replace", "&Cancel" } } == 1
      end
    end

    if go then
      local ok, states, warnings = pcall(export, sprite, {
        out = last.out, dirs = tonumber(last.dirs), name = last.name,
        order = last.order == ORDER_BY_POSE and "pose" or "direction" })
      if ok then
        local msg = { "Saved " .. plural(#states, "icon state") .. " to "
                      .. app.fs.fileName(last.out) .. "." }
        for _, w in ipairs(warnings) do msg[#msg + 1] = w end
        app.alert{ title = "Export as DMI", text = msg }
        return
      end
      app.alert{ title = "Export as DMI", text = lines(tostring(states)) }
    end
  end
end

local function runCommandLine(sprite)
  local p = app.params
  local path, title = defaultPath(sprite)
  local dirs = tonumber(p.dirs or "1")
  if dirs ~= 1 and dirs ~= 4 and dirs ~= 8 then error("dirs must be 1, 4 or 8", 0) end
  local out = withDmiExtension(p.out or path)
  local states, warnings = export(sprite, {
    out = out, dirs = dirs, name = p.name or title,
    order = p.order == "pose" and "pose" or "direction" })
  print("Saved " .. plural(#states, "icon state") .. " to " .. out)
  for _, w in ipairs(warnings) do print("Warning: " .. w) end
end

local sprite = app.activeSprite
if not sprite then
  if app.isUIAvailable then
    app.alert{ title = "Export as DMI", text = "Open a sprite first." }
  else
    print("Open a sprite first.")
  end
elseif app.isUIAvailable then
  runWindow(sprite)
else
  runCommandLine(sprite)
end

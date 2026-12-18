-- ReaperPrep bridge. Run this deferred ReaScript inside REAPER.
local sep = package.config:sub(1, 1)
local root = reaper.GetResourcePath() .. sep .. "ReaperPrep"
local queue_path = root .. sep .. "queue.tsv"
local track_operations_path = root .. sep .. "track-operations.tsv"
local track_operations_result_path = root .. sep .. "track-operations-result.tsv"
local track_operations_journal_path = root .. sep .. "track-operations-journal.tsv"
local import_journal_path = root .. sep .. "import-journal.tsv"
local plugin_catalog_path = root .. sep .. "plugin-catalog.tsv"
local plugin_catalog_request_path = root .. sep .. "plugin-catalog-request.txt"
local state_path = root .. sep .. "state.txt"
local result_path = root .. sep .. "result.txt"
local progress_path = root .. sep .. "import-progress.tsv"
local heartbeat_path = root .. sep .. "heartbeat.txt"

local bridge_protocol_version = 14
local INSTANCE_SECTION = "ReaperPrep"
local INSTANCE_KEY = "bridge_instance"
local instance_token = tostring(os.time()) .. "-" .. tostring(math.floor(math.random() * 1000000000))

local job_ui_prevented = false
local job_undo_open = false
local active_job = ""
local import_progress_state = { completed = 0, total = 0 }
local job_original_cursor = nil

local function instance_is_current()
  return reaper.GetExtState(INSTANCE_SECTION, INSTANCE_KEY) == instance_token
end

local function decode(value)
  return (value:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end))
end

local function split(line)
  local fields = {}
  for field in (line .. "\t"):gmatch("(.-)\t") do fields[#fields + 1] = decode(field) end
  return fields
end

-- Percent-encode every byte outside a fixed ASCII safe set. The Lua pattern
-- class %w is locale-dependent: with a non-C locale some UTF-8 bytes count as
-- alphanumeric, which used to leave half-encoded multibyte characters and
-- produce invalid UTF-8 in the TSV files.
local SAFE_BYTES = {}
for char in ("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~"):gmatch(".") do
  SAFE_BYTES[char] = true
end
local function encode(value)
  if value == nil or value == "" then return "" end
  return (value:gsub("[^A-Za-z0-9%-_%.~]", function(char)
    return string.format("%%%02X", string.byte(char))
  end))
end

-- Write via a temporary file and rename. POSIX rename replaces the destination
-- atomically, so readers never observe a missing or half-written file.
local function write_atomic(path, writer)
  local temporary = path .. ".tmp." .. instance_token
  local file, open_err = io.open(temporary, "w")
  if not file then return false, open_err end
  local ok, err = pcall(writer, file)
  local closed, close_err = file:close()
  if not ok then
    os.remove(temporary)
    return false, err
  end
  if not closed then
    os.remove(temporary)
    return false, close_err
  end
  local renamed, rename_err = os.rename(temporary, path)
  if not renamed then
    os.remove(temporary)
    return false, rename_err
  end
  return true
end

local function write_heartbeat()
  return write_atomic(heartbeat_path, function(file)
    file:write(tostring(os.time()))
  end)
end

local last_job_heartbeat = 0
local function touch_job_heartbeat()
  local now = os.time()
  if now > last_job_heartbeat then
    last_job_heartbeat = now
    write_heartbeat()
  end
end

local function write_import_progress(completed, total, filename, phase)
  write_atomic(progress_path, function(file)
    file:write("IMPORT\t", completed, "\t", total, "\t", encode(filename or ""), "\t", phase, "\n")
  end)
end

local function write_result(path, rows)
  return write_atomic(path, function(file)
    for _, row in ipairs(rows) do file:write(row, "\n") end
  end)
end

local function read_job_file(path)
  local file = io.open(path, "r")
  if not file then return nil, nil end
  local lines = {}
  for line in file:lines() do
    if line ~= "" then lines[#lines + 1] = line end
  end
  file:close()
  local job_id = "-"
  if #lines > 0 then
    local fields = split(lines[1])
    if fields[1] == "JOB" then
      job_id = fields[2] or "-"
      table.remove(lines, 1)
    end
  end
  return job_id, lines
end

local function read_journal(path)
  local file = io.open(path, "r")
  if not file then return nil, nil end
  local job_id = nil
  local entries = {}
  for line in file:lines() do
    if job_id == nil then
      local fields = split(line)
      job_id = fields[1] == "JOB" and (fields[2] or "-") or "-"
    else
      local separator = line:find("\t", 1, true)
      if separator then
        local index = tonumber(line:sub(1, separator - 1))
        if index and index > 0 then entries[index] = line:sub(separator + 1) end
      end
    end
  end
  file:close()
  return job_id or "-", entries
end

local function open_journal(path, job_id)
  local file = io.open(path, "w")
  if not file then return nil end
  file:write("JOB\t", job_id, "\n")
  file:flush()
  return file
end

local function append_journal(file, index, outcome)
  if not file then return end
  file:write(tostring(index), "\t", outcome, "\n")
  file:flush()
end

local function journal_recovery(path, job_id, lines, name_field)
  local journal_job, entries = read_journal(path)
  if not journal_job then return nil end
  if journal_job ~= job_id then
    os.remove(path)
    return nil
  end
  local outcomes = {}
  for index, line in ipairs(lines) do
    local outcome = entries[index]
    if not outcome then
      local fields = split(line)
      outcome = "ERROR\t" .. encode(fields[name_field] or "") .. "\t桥接任务上次中断，未执行"
    end
    outcomes[index] = outcome
  end
  return outcomes
end

local function remove_orphan_journal(path)
  local file = io.open(path, "r")
  if file then
    file:close()
    os.remove(path)
  end
end

local function track_fx_name(track, index)
  local _, name = reaper.TrackFX_GetFXName(track, index, "")
  return name or ""
end

local function write_state()
  local temporary = state_path .. ".tmp." .. instance_token
  local file = io.open(temporary, "w")
  if not file then return false end
  local by_depth = {}
  local ok, err = pcall(function()
    file:write("BRIDGE\t", bridge_protocol_version, "\n")
    local undo_desc = reaper.Undo_CanUndo2 and reaper.Undo_CanUndo2(0) or nil
    local redo_desc = reaper.Undo_CanRedo2 and reaper.Undo_CanRedo2(0) or nil
    local can_undo = (undo_desc ~= nil and undo_desc ~= "" and undo_desc ~= false) and "1" or "0"
    local can_redo = (redo_desc ~= nil and redo_desc ~= "" and redo_desc ~= false) and "1" or "0"
    local undo_entries = 0
    if reaper.Undo_GetNumEntries then undo_entries = reaper.Undo_GetNumEntries(0) or 0 end
    local undo_text = type(undo_desc) == "string" and undo_desc or ""
    local redo_text = type(redo_desc) == "string" and redo_desc or ""
    file:write("HISTORY\t", can_undo, "\t", can_redo, "\t", undo_entries,
      "\t", encode(undo_text), "\t", encode(redo_text), "\n")
    local master = reaper.GetMasterTrack(0)
    local master_fx_names = {}
    local master_fx_enabled = {}
    if master then
      for j = 0, reaper.TrackFX_GetCount(master) - 1 do
        local _, fx_name = reaper.TrackFX_GetFXName(master, j, "")
        master_fx_names[#master_fx_names + 1] = fx_name
        master_fx_enabled[#master_fx_enabled + 1] = reaper.TrackFX_GetEnabled(master, j) and "1" or "0"
      end
    end
    file:write("MASTER\t", #master_fx_names, "\t",
      encode(table.concat(master_fx_names, string.char(31))), "\t",
      encode(table.concat(master_fx_enabled, string.char(31))), "\n")
    for i = 0, reaper.CountTracks(0) - 1 do
      local track = reaper.GetTrack(0, i)
      local _, name = reaper.GetTrackName(track, "")
      local guid = reaper.GetTrackGUID(track)
      local routes = {}
      local route_guids = {}
      local send_rows = {}
      for j = 0, reaper.GetTrackNumSends(track, 0) - 1 do
        local destination = reaper.GetTrackSendInfo_Value(track, 0, j, "P_DESTTRACK")
        if destination then
          local _, destination_name = reaper.GetTrackName(destination, "")
          routes[#routes + 1] = destination_name
          local destination_guid = reaper.GetTrackGUID(destination)
          route_guids[#route_guids + 1] = destination_guid
          local send_volume = reaper.GetTrackSendInfo_Value(track, 0, j, "D_VOL")
          local send_mute = reaper.GetTrackSendInfo_Value(track, 0, j, "B_MUTE")
          local send_mode = reaper.GetTrackSendInfo_Value(track, 0, j, "I_SENDMODE")
          local send_mono = reaper.GetTrackSendInfo_Value(track, 0, j, "B_MONO")
          local send_pan = reaper.GetTrackSendInfo_Value(track, 0, j, "D_PAN")
          send_rows[#send_rows + 1] = {
            destination_guid = destination_guid,
            index = j,
            volume = send_volume,
            muted = send_mute ~= nil and send_mute > 0,
            mode = send_mode and math.floor(send_mode + 0.5) or 0,
            mono = send_mono ~= nil and send_mono > 0,
            pan = send_pan or 0,
          }
        end
      end
      local sends_to_master = reaper.GetMediaTrackInfo_Value(track, "B_MAINSEND") > 0
      if sends_to_master then routes[#routes + 1] = "MASTER" end
      local channels = math.floor(reaper.GetMediaTrackInfo_Value(track, "I_NCHAN") or 2)
      local fx_count = reaper.TrackFX_GetCount(track)
      local native_color = reaper.GetTrackColor(track)
      local has_color = native_color ~= 0 and 1 or 0
      local red, green, blue = 0, 0, 0
      if has_color == 1 then red, green, blue = reaper.ColorFromNative(native_color % 16777216) end
      local depth = reaper.GetTrackDepth(track)
      local parent_guid = ""
      if depth > 0 and by_depth[depth] then
        parent_guid = reaper.GetTrackGUID(by_depth[depth])
      end
      by_depth[depth + 1] = track
      local fx_names = {}
      local fx_enabled = {}
      for j = 0, fx_count - 1 do
        local _, fx_name = reaper.TrackFX_GetFXName(track, j, "")
        fx_names[#fx_names + 1] = fx_name
        fx_enabled[#fx_enabled + 1] = reaper.TrackFX_GetEnabled(track, j) and "1" or "0"
      end
      local selected = reaper.IsTrackSelected(track) and 1 or 0
      file:write("TRACK\t", i, "\t", encode(guid), "\t", encode(name), "\t", channels, "\t", fx_count,
        "\t", has_color, "\t", red, "\t", green, "\t", blue, "\t", depth,
        "\t", encode(table.concat(routes, " → ")), "\t", encode(table.concat(fx_names, string.char(31))),
        "\t", encode(table.concat(route_guids, string.char(31))), "\t", encode(parent_guid),
        "\t", selected, "\t", encode(table.concat(fx_enabled, string.char(31))),
        "\t", sends_to_master and "1" or "0", "\n")
      for _, send_row in ipairs(send_rows) do
        file:write("SEND\t", encode(guid), "\t", encode(send_row.destination_guid), "\t", send_row.index,
          "\t", string.format("%.6f", send_row.volume or 1.0), "\t", send_row.muted and "1" or "0",
          "\t", send_row.mode, "\t", send_row.mono and "1" or "0",
          "\t", string.format("%.6f", send_row.pan or 0), "\n")
      end
      if name:match(" MIX$") or name == "DRUM FX" then file:write("MIX\t", encode(name), "\n") end
    end
  end)
  local closed, close_err = file:close()
  if not ok then
    os.remove(temporary)
    return false, err
  end
  if not closed then
    os.remove(temporary)
    return false, close_err
  end
  local renamed, rename_err = os.rename(temporary, state_path)
  if not renamed then
    os.remove(temporary)
    return false, rename_err
  end
  return true
end

local function catalog_is_usable()
  local file = io.open(plugin_catalog_path, "r")
  if not file then return false end
  local header = file:read("*l") or ""
  local fields = split(header)
  if fields[1] ~= "CATALOG"
      or tonumber(fields[2]) ~= bridge_protocol_version
      or not tonumber(fields[4]) then
    file:close()
    return false
  end
  local declared = tonumber(fields[4])
  local count = 0
  for line in file:lines() do
    if line:sub(1, 7) == "PLUGIN\t" then count = count + 1 end
  end
  file:close()
  return count == declared
end

local function write_plugin_catalog(request_id)
  local lines = {}
  local index = 0
  while true do
    local ok, name, ident = reaper.EnumInstalledFX(index)
    if not ok then break end
    lines[#lines + 1] = "PLUGIN\t" .. encode(name or "") .. "\t" .. encode(ident or "") .. "\n"
    index = index + 1
    if index % 100 == 0 then touch_job_heartbeat() end
  end
  return write_atomic(plugin_catalog_path, function(file)
    file:write("CATALOG\t", bridge_protocol_version, "\t", encode(request_id or "-"), "\t", tostring(#lines), "\n")
    file:write(table.concat(lines))
  end)
end

local function process_plugin_catalog_request()
  local request = io.open(plugin_catalog_request_path, "r")
  if not request then return end
  local line = request:read("*l") or ""
  request:close()
  local fields = split(line)
  if fields[1] ~= "REFRESH" then return end
  local request_id = fields[2] or "-"
  if write_plugin_catalog(request_id) then
    local check = io.open(plugin_catalog_request_path, "r")
    if check then
      local current = check:read("*l") or ""
      check:close()
      if current == line then os.remove(plugin_catalog_request_path) end
    end
  end
end

local function find_track(name)
  if not name or name == "" then return nil end
  for i = 0, reaper.CountTracks(0) - 1 do
    local track = reaper.GetTrack(0, i)
    local _, track_name = reaper.GetTrackName(track, "")
    if track_name == name then return track end
  end
  return nil
end

local function find_track_guid(guid)
  if not guid or guid == "" then return nil end
  for i = 0, reaper.CountTracks(0) - 1 do
    local track = reaper.GetTrack(0, i)
    if reaper.GetTrackGUID(track) == guid then return track end
  end
  return nil
end

-- Create a Mix bus for a group the app knows about but the project does not.
-- It is appended at the project end; process_queue turns it into a folder
-- parent when files are imported under it. The call runs inside the batch's
-- undo block, so one undo removes the bus and its new children.
local function create_mix_track(name)
  if not name or name == "" then return nil end
  local existing = find_track(name)
  if existing then return existing end
  local index = reaper.CountTracks(0)
  reaper.InsertTrackAtIndex(index, true)
  local track = reaper.GetTrack(0, index)
  if not track then return nil end
  reaper.GetSetMediaTrackInfo_String(track, "P_NAME", name, true)
  reaper.SetMediaTrackInfo_Value(track, "I_FOLDERDEPTH", 0)
  return track
end

local function resolve_queue_destination(destination_key, label)
  if destination_key:sub(1, 7) == "CREATE:" then
    local name = label
    if name == "" then name = destination_key:sub(8) end
    return create_mix_track(name)
  end
  return find_track_guid(destination_key) or find_track(destination_key)
end

local function restore_job_state()
  local had_state = job_ui_prevented or job_undo_open
  if job_original_cursor ~= nil then
    pcall(reaper.SetEditCurPos, job_original_cursor, false, false)
    job_original_cursor = nil
  end
  if job_ui_prevented then
    job_ui_prevented = false
    pcall(reaper.PreventUIRefresh, -1)
  end
  if job_undo_open then
    job_undo_open = false
    pcall(reaper.Undo_EndBlock2, 0, "ReaperPrep: " .. active_job .. "（自动收尾）", -1)
  end
  if had_state then
    pcall(reaper.TrackList_AdjustWindows, false)
    pcall(reaper.UpdateArrange)
  end
end

-- Every bridge job runs under xpcall. If an API call throws, the UI refresh
-- counter and the undo block are restored and the app receives an ERROR row
-- instead of waiting forever for a result file.
local function run_protected(name, job, report_result)
  active_job = name
  job_ui_prevented = false
  job_undo_open = false
  local ok, err = xpcall(job, function(message)
    return tostring(message) .. "\n" .. debug.traceback("", 2)
  end)
  if ok then
    if job_ui_prevented or job_undo_open then restore_job_state() end
    return true
  end
  restore_job_state()

  local message = "桥接执行失败（" .. name .. "）：" .. tostring(err)
  if report_result == "import" then
    pcall(write_result, result_path, { "ERROR\t\t" .. encode(message) })
    pcall(write_import_progress, import_progress_state.completed, import_progress_state.total, "", "COMPLETE")
    pcall(os.remove, queue_path)
    pcall(os.remove, import_journal_path)
  elseif report_result == "track" then
    pcall(write_result, track_operations_result_path, { "ERROR\t\t" .. encode(message) })
    pcall(os.remove, track_operations_path)
    pcall(os.remove, track_operations_journal_path)
  end
  pcall(reaper.ShowConsoleMsg, message .. "\n")
  return false
end

local function process_track_operations()
  local job_id, lines = read_job_file(track_operations_path)
  if not lines then
    remove_orphan_journal(track_operations_journal_path)
    return
  end
  if #lines == 0 then
    os.remove(track_operations_path)
    os.remove(track_operations_journal_path)
    return
  end
  local recovery = journal_recovery(track_operations_journal_path, job_id, lines, 2)
  if recovery then
    if write_result(track_operations_result_path, recovery) then
      os.remove(track_operations_path)
      os.remove(track_operations_journal_path)
    end
    pcall(write_state)
    return
  end
  local journal = open_journal(track_operations_journal_path, job_id)
  if not journal then return end

  if #lines == 1 and (split(lines[1])[1] == "UNDO" or split(lines[1])[1] == "REDO") then
    local is_redo = split(lines[1])[1] == "REDO"
    local changed = is_redo and reaper.Undo_DoRedo2(0) or (not is_redo and reaper.Undo_DoUndo2(0))
    pcall(write_state)
    local outcome = changed and ("OK\t\t" .. (is_redo and "REDO" or "UNDO"))
      or ("ERROR\t\t" .. (is_redo and "REDO" or "UNDO") .. "\t没有可" .. (is_redo and "重做" or "撤销") .. "的操作")
    append_journal(journal, 1, outcome)
    journal:close()
    if write_result(track_operations_result_path, { outcome }) then
      os.remove(track_operations_path)
      os.remove(track_operations_journal_path)
    end
    return
  end

  local outcomes = {}
  local tracks_by_guid = {}
  for i = 0, reaper.CountTracks(0) - 1 do
    local candidate = reaper.GetTrack(0, i)
    tracks_by_guid[reaper.GetTrackGUID(candidate)] = candidate
  end
  reaper.Undo_BeginBlock2(0)
  job_undo_open = true
  reaper.PreventUIRefresh(1)
  job_ui_prevented = true
  for line_index, line in ipairs(lines) do
    local outcome_start = #outcomes
    touch_job_heartbeat()
    local fields = split(line)
    local operation = fields[1]
    local guid = fields[2]
    local track = tracks_by_guid[guid]
    if operation == "INSERT_TRACK" then
      local new_name = fields[3] or ""
      reaper.InsertTrackAtIndex(reaper.CountTracks(0), true)
      local inserted = reaper.GetTrack(0, reaper.CountTracks(0) - 1)
      if inserted and new_name ~= "" then
        reaper.GetSetMediaTrackInfo_String(inserted, "P_NAME", new_name, true)
      end
      outcomes[#outcomes + 1] = inserted and "OK\t\tINSERT_TRACK" or "ERROR\t\tINSERT_TRACK\t无法新建轨道"
    elseif operation == "CREATE_FOLDER" then
      local folder_name = fields[3] or "新建文件夹"
      local child_guids = {}
      for token in (fields[4] or ""):gmatch("[^|]+") do child_guids[#child_guids + 1] = token end
      local index_by_guid = {}
      local parent_by_guid = {}
      local depth_stack = {}
      for i = 0, reaper.CountTracks(0) - 1 do
        local candidate = reaper.GetTrack(0, i)
        local candidate_guid = reaper.GetTrackGUID(candidate)
        local candidate_depth = reaper.GetTrackDepth(candidate)
        local parent = candidate_depth > 0 and depth_stack[candidate_depth] or nil
        index_by_guid[candidate_guid] = i
        parent_by_guid[candidate_guid] = parent and reaper.GetTrackGUID(parent) or ""
        depth_stack[candidate_depth + 1] = candidate
      end
      local children = {}
      local failed = false
      for _, child_guid in ipairs(child_guids) do
        local child = tracks_by_guid[child_guid]
        local child_index = index_by_guid[child_guid]
        if not child or not child_index then failed = true break end
        local folder_depth = reaper.GetMediaTrackInfo_Value(child, "I_FOLDERDEPTH") or 0
        if folder_depth > 0 then
          outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid or "") .. "\t只能把没有子轨的轨道包进新文件夹"
          failed = true
          break
        end
        children[#children + 1] = {
          track = child,
          index = child_index,
          guid = child_guid,
          depth = reaper.GetTrackDepth(child),
          parent_guid = parent_by_guid[child_guid] or "",
          folder_depth = folder_depth
        }
      end
      if not failed then
        table.sort(children, function(a, b) return a.index < b.index end)
        for i = 2, #children do
          if children[i].depth ~= children[1].depth or children[i].parent_guid ~= children[1].parent_guid then
            outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid or "") .. "\t所选轨道必须位于同一文件夹层级"
            failed = true
            break
          end
        end
      end
      if not failed then
        for i = 2, #children do
          if children[i].index ~= children[1].index + i - 1 then
            outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid or "") .. "\t所选轨道必须连续"
            failed = true
            break
          end
        end
      end
      if not failed then
        if #children == 0 then
          outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid or "") .. "\t没有选择轨道"
        else
          reaper.InsertTrackAtIndex(children[1].index, true)
          local parent = reaper.GetTrack(0, children[1].index)
          reaper.GetSetMediaTrackInfo_String(parent, "P_NAME", folder_name, true)
          reaper.SetMediaTrackInfo_Value(parent, "I_FOLDERDEPTH", 1)
          local last_guid = children[#children].guid
          local previous_closing = children[#children].folder_depth or 0
          for i = 0, reaper.CountTracks(0) - 1 do
            local candidate = reaper.GetTrack(0, i)
            if reaper.GetTrackGUID(candidate) == last_guid then
              reaper.SetMediaTrackInfo_Value(candidate, "I_FOLDERDEPTH", previous_closing - 1)
              break
            end
          end
          outcomes[#outcomes + 1] = "OK\t\tCREATE_FOLDER"
        end
      end
    elseif operation == "MASTER_ADD_FX" then
      local fx_name = fields[3] or ""
      local fx_alias = fields[4] or ""
      local master = reaper.GetMasterTrack(0)
      if fx_name == "" and fx_alias == "" then
        outcomes[#outcomes + 1] = "ERROR\t\tMASTER_ADD_FX\t插件名称为空"
      elseif not master then
        outcomes[#outcomes + 1] = "ERROR\t\tMASTER_ADD_FX\t找不到 MASTER 轨道"
      else
        local fx_index = -1
        if fx_name ~= "" then fx_index = reaper.TrackFX_AddByName(master, fx_name, false, -1) end
        if fx_index < 0 and fx_alias ~= "" and fx_alias ~= fx_name then
          fx_index = reaper.TrackFX_AddByName(master, fx_alias, false, -1)
        end
        if fx_index >= 0 then outcomes[#outcomes + 1] = "OK\t\tMASTER_ADD_FX"
        else outcomes[#outcomes + 1] = "ERROR\t\tMASTER_ADD_FX\t无法插入插件：" .. encode(fx_name ~= "" and fx_name or fx_alias) end
      end
    elseif operation == "MASTER_MOVE_FX" then
      local master = reaper.GetMasterTrack(0)
      local from_index = tonumber(fields[3])
      local to_index = tonumber(fields[4])
      local expected_name = fields[5] or ""
      local fx_count = master and reaper.TrackFX_GetCount(master) or 0
      if not from_index or not to_index or from_index < 0 or from_index >= fx_count or to_index < 0 or to_index >= fx_count then
        outcomes[#outcomes + 1] = "ERROR\t\tMASTER_MOVE_FX\t插件位置已变化，请刷新后重试"
      elseif expected_name ~= "" and track_fx_name(master, from_index) ~= expected_name then
        outcomes[#outcomes + 1] = "ERROR\t\tMASTER_MOVE_FX\t插件位置已变化，请刷新后重试"
      else
        reaper.TrackFX_CopyToTrack(master, from_index, master, to_index, true)
        outcomes[#outcomes + 1] = "OK\t\tMASTER_MOVE_FX"
      end
    elseif operation == "MASTER_REMOVE_FX" then
      local master = reaper.GetMasterTrack(0)
      local index = tonumber(fields[3])
      local expected_name = fields[4] or ""
      local fx_count = master and reaper.TrackFX_GetCount(master) or 0
      if not index or index < 0 or index >= fx_count then
        outcomes[#outcomes + 1] = "ERROR\t\tMASTER_REMOVE_FX\t插件位置已变化，请刷新后重试"
      elseif expected_name ~= "" and track_fx_name(master, index) ~= expected_name then
        outcomes[#outcomes + 1] = "ERROR\t\tMASTER_REMOVE_FX\t插件位置已变化，请刷新后重试"
      else
        local removed = reaper.TrackFX_Delete(master, index)
        if removed then outcomes[#outcomes + 1] = "OK\t\tMASTER_REMOVE_FX"
        else outcomes[#outcomes + 1] = "ERROR\t\tMASTER_REMOVE_FX\t无法移除插件" end
      end
    elseif operation == "MASTER_SET_FX_ENABLED" then
      local master = reaper.GetMasterTrack(0)
      local index = tonumber(fields[3])
      local enabled = fields[4] == "1"
      local expected_name = fields[5] or ""
      local fx_count = master and reaper.TrackFX_GetCount(master) or 0
      if not index or index < 0 or index >= fx_count then
        outcomes[#outcomes + 1] = "ERROR\t\tMASTER_SET_FX_ENABLED\t插件位置已变化，请刷新后重试"
      elseif expected_name ~= "" and track_fx_name(master, index) ~= expected_name then
        outcomes[#outcomes + 1] = "ERROR\t\tMASTER_SET_FX_ENABLED\t插件位置已变化，请刷新后重试"
      else
        reaper.TrackFX_SetEnabled(master, index, enabled)
        outcomes[#outcomes + 1] = "OK\t\tMASTER_SET_FX_ENABLED"
      end
    elseif not track then
      outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid or "") .. "\t轨道已不存在"
    elseif operation == "RENAME" then
      local name = fields[3] or ""
      if name ~= "" then
        reaper.GetSetMediaTrackInfo_String(track, "P_NAME", name, true)
        outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tRENAME"
      else
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t轨道名称不能为空"
      end
    elseif operation == "COLOR" then
      local red = math.max(0, math.min(255, tonumber(fields[3]) or 0))
      local green = math.max(0, math.min(255, tonumber(fields[4]) or 0))
      local blue = math.max(0, math.min(255, tonumber(fields[5]) or 0))
      local color = reaper.ColorToNative(red, green, blue) | 0x1000000
      reaper.SetTrackColor(track, color)
      outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tCOLOR"
    elseif operation == "CLEAR_COLOR" then
      reaper.SetMediaTrackInfo_Value(track, "I_CUSTOMCOLOR", 0)
      outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tCLEAR_COLOR"
    elseif operation == "ADD_FX" then
      local fx_name = fields[3] or ""
      local fx_alias = fields[4] or ""
      if fx_name == "" and fx_alias == "" then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t插件名称为空"
      else
        -- Protocol 6 sends the unique ident first and the display name as a
        -- fallback, so localized or duplicate display names still resolve.
        local fx_index = -1
        if fx_name ~= "" then fx_index = reaper.TrackFX_AddByName(track, fx_name, false, -1) end
        if fx_index < 0 and fx_alias ~= "" and fx_alias ~= fx_name then
          fx_index = reaper.TrackFX_AddByName(track, fx_alias, false, -1)
        end
        if fx_index >= 0 then outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tADD_FX"
        else outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t无法插入插件：" .. encode(fx_name ~= "" and fx_name or fx_alias) end
      end
    elseif operation == "MOVE_FX" then
      local from_index = tonumber(fields[3])
      local to_index = tonumber(fields[4])
      local expected_name = fields[5] or ""
      local fx_count = reaper.TrackFX_GetCount(track)
      if not from_index or not to_index or from_index < 0 or from_index >= fx_count or to_index < 0 or to_index >= fx_count then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t插件位置已变化，请刷新后重试"
      elseif expected_name ~= "" and track_fx_name(track, from_index) ~= expected_name then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t插件位置已变化，请刷新后重试"
      else
        reaper.TrackFX_CopyToTrack(track, from_index, track, to_index, true)
        outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tMOVE_FX"
      end
    elseif operation == "DELETE_TRACK" then
      local folder_depth = reaper.GetMediaTrackInfo_Value(track, "I_FOLDERDEPTH")
      if folder_depth > 0 then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t文件夹父轨道不能直接删除；请先取消文件夹"
      else
        reaper.DeleteTrack(track)
        outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tDELETE_TRACK"
      end
    elseif operation == "UNFOLDER" then
      local folder_depth = reaper.GetMediaTrackInfo_Value(track, "I_FOLDERDEPTH")
      if folder_depth <= 0 then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t这不是文件夹父轨道"
      else
        local parent_index = nil
        for i = 0, reaper.CountTracks(0) - 1 do
          if reaper.GetTrackGUID(reaper.GetTrack(0, i)) == guid then parent_index = i break end
        end
        local parent_depth = parent_index and reaper.GetTrackDepth(track) or 0
        local last_child = nil
        if parent_index then
          for i = parent_index + 1, reaper.CountTracks(0) - 1 do
            local candidate = reaper.GetTrack(0, i)
            if reaper.GetTrackDepth(candidate) <= parent_depth then break end
            last_child = candidate
          end
        end
        reaper.SetMediaTrackInfo_Value(track, "I_FOLDERDEPTH", 0)
        if last_child then
          local closing = reaper.GetMediaTrackInfo_Value(last_child, "I_FOLDERDEPTH") or 0
          reaper.SetMediaTrackInfo_Value(last_child, "I_FOLDERDEPTH", closing + folder_depth)
        end
        outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tUNFOLDER"
      end
    elseif operation == "REMOVE_FX" then
      local index = tonumber(fields[3])
      local expected_name = fields[4] or ""
      local fx_count = reaper.TrackFX_GetCount(track)
      if not index or index < 0 or index >= fx_count then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t插件位置已变化，请刷新后重试"
      elseif expected_name ~= "" and track_fx_name(track, index) ~= expected_name then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t插件位置已变化，请刷新后重试"
      else
        local removed = reaper.TrackFX_Delete(track, index)
        if removed then outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tREMOVE_FX"
        else outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t无法移除插件" end
      end
    elseif operation == "SET_FX_ENABLED" then
      local index = tonumber(fields[3])
      local enabled = fields[4] == "1"
      local expected_name = fields[5] or ""
      local fx_count = reaper.TrackFX_GetCount(track)
      if not index or index < 0 or index >= fx_count then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t插件位置已变化，请刷新后重试"
      elseif expected_name ~= "" and track_fx_name(track, index) ~= expected_name then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t插件位置已变化，请刷新后重试"
      else
        reaper.TrackFX_SetEnabled(track, index, enabled)
        outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tSET_FX_ENABLED"
      end
    elseif operation == "SELECT_TRACK" then
      for i = 0, reaper.CountTracks(0) - 1 do
        reaper.SetTrackSelected(reaper.GetTrack(0, i), false)
      end
      reaper.SetTrackSelected(track, true)
      outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tSELECT_TRACK"
    elseif operation == "MASTER_SEND" then
      local enabled = fields[3] == "1"
      reaper.SetMediaTrackInfo_Value(track, "B_MAINSEND", enabled and 1 or 0)
      outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tMASTER_SEND"
    elseif operation == "SEND_ROUTE" then
      local destination_guid = fields[3] or ""
      local destination = tracks_by_guid[destination_guid]
      if not destination then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t找不到路由目标轨道"
      elseif destination == track then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t不能将轨道发送到自身"
      else
        local enabled = fields[4] == "1"
        local matches = {}
        for send_index = 0, reaper.GetTrackNumSends(track, 0) - 1 do
          if reaper.GetTrackSendInfo_Value(track, 0, send_index, "P_DESTTRACK") == destination then
            matches[#matches + 1] = send_index
          end
        end
        if enabled and #matches == 0 then
          local created = reaper.CreateTrackSend(track, destination)
          if created and created >= 0 then outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tSEND_ROUTE"
          else outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t无法创建发送路由" end
        elseif not enabled and #matches > 0 then
          for i = #matches, 1, -1 do reaper.RemoveTrackSend(track, 0, matches[i]) end
          outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tSEND_ROUTE"
        else
          outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tSEND_ROUTE"
        end
      end
    elseif operation == "CLEAR_SENDS" then
      for send_index = reaper.GetTrackNumSends(track, 0) - 1, 0, -1 do
        reaper.RemoveTrackSend(track, 0, send_index)
      end
      outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tCLEAR_SENDS"
    elseif operation == "SET_SEND" then
      local destination_guid = fields[3] or ""
      local destination = tracks_by_guid[destination_guid]
      local send_index = tonumber(fields[4])
      local send_volume = tonumber(fields[5])
      local muted = fields[6] == "1"
      local send_mode = tonumber(fields[7])
      local mono = fields[8] == "1"
      local pan = tonumber(fields[9])
      local send_count = reaper.GetTrackNumSends(track, 0)
      local mode_valid = send_mode == 0 or send_mode == 1 or send_mode == 2 or send_mode == 3 or send_mode == 8
      if not destination or not send_index or send_index < 0 or send_index >= send_count
        or reaper.GetTrackSendInfo_Value(track, 0, send_index, "P_DESTTRACK") ~= destination then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t发送位置已变化，请刷新后重试"
      elseif not send_volume or send_volume ~= send_volume or send_volume < 0 or send_volume > 64
        or not mode_valid or not pan or pan ~= pan or pan < -1 or pan > 1 then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t发送设置无效"
      else
        local ok_volume = reaper.SetTrackSendInfo_Value(track, 0, send_index, "D_VOL", send_volume)
        local ok_mute = reaper.SetTrackSendInfo_Value(track, 0, send_index, "B_MUTE", muted and 1 or 0)
        local ok_mode = reaper.SetTrackSendInfo_Value(track, 0, send_index, "I_SENDMODE", send_mode)
        local ok_mono = reaper.SetTrackSendInfo_Value(track, 0, send_index, "B_MONO", mono and 1 or 0)
        local ok_pan = reaper.SetTrackSendInfo_Value(track, 0, send_index, "D_PAN", pan)
        if ok_volume and ok_mute and ok_mode and ok_mono and ok_pan then
          outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tSET_SEND"
        else
          outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t无法设置发送参数"
        end
      end
    elseif operation == "REMOVE_SEND" then
      local destination_guid = fields[3] or ""
      local destination = tracks_by_guid[destination_guid]
      local send_index = tonumber(fields[4])
      local send_count = reaper.GetTrackNumSends(track, 0)
      if not destination or not send_index or send_index < 0 or send_index >= send_count
        or reaper.GetTrackSendInfo_Value(track, 0, send_index, "P_DESTTRACK") ~= destination then
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t发送位置已变化，请刷新后重试"
      elseif reaper.RemoveTrackSend(track, 0, send_index) then
        outcomes[#outcomes + 1] = "OK\t" .. encode(guid) .. "\tREMOVE_SEND"
      else
        outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid) .. "\t无法移除发送"
      end
    else
      outcomes[#outcomes + 1] = "ERROR\t" .. encode(guid or "") .. "\t未知操作"
    end
    for i = outcome_start + 1, #outcomes do
      append_journal(journal, line_index, outcomes[i])
    end
  end
  journal:close()
  reaper.PreventUIRefresh(-1)
  job_ui_prevented = false
  reaper.TrackList_AdjustWindows(false)
  reaper.UpdateArrange()
  reaper.Undo_EndBlock2(0, "ReaperPrep: 管理轨道", -1)
  job_undo_open = false
  pcall(write_state)
  if write_result(track_operations_result_path, outcomes) then
    os.remove(track_operations_path)
    os.remove(track_operations_journal_path)
  end
end

local function track_index(target)
  for i = 0, reaper.CountTracks(0) - 1 do
    if reaper.GetTrack(0, i) == target then return i end
  end
  return reaper.CountTracks(0)
end

local function insert_media_track(item, index, color_track, folder_child)
  reaper.InsertTrackAtIndex(index, true)
  local track = reaper.GetTrack(0, index)
  reaper.GetSetMediaTrackInfo_String(track, "P_NAME", item.name, true)
  reaper.SetMediaTrackInfo_Value(track, "D_PAN", item.pan)
  if folder_child then reaper.SetMediaTrackInfo_Value(track, "I_FOLDERDEPTH", 0) end
  if color_track then
    local color = reaper.GetTrackColor(color_track)
    if color and color ~= 0 then reaper.SetTrackColor(track, color) end
  end
  reaper.SetOnlyTrackSelected(track)
  reaper.SetEditCurPos(0, false, false)
  local inserted = reaper.InsertMedia(item.path, 0)
  if inserted and inserted >= 0 then return track end
  reaper.DeleteTrack(track)
  return nil
end

local function process_queue()
  local job_id, lines = read_job_file(queue_path)
  if not lines then
    remove_orphan_journal(import_journal_path)
    return
  end
  if #lines == 0 then
    os.remove(queue_path)
    os.remove(import_journal_path)
    return
  end
  local total = #lines
  local recovery = journal_recovery(import_journal_path, job_id, lines, 2)
  if recovery then
    local wrote = write_result(result_path, recovery)
    pcall(write_state)
    pcall(write_import_progress, total, total, "", "COMPLETE")
    if wrote then
      os.remove(queue_path)
      os.remove(import_journal_path)
    end
    return
  end
  local journal = open_journal(import_journal_path, job_id)
  if not journal then return end

  local outcomes = {}
  local grouped = {}
  local group_order = {}
  local group_labels = {}
  local unassigned = {}
  local completed = 0
  import_progress_state.completed = 0
  import_progress_state.total = total
  write_import_progress(0, total, "", "RUNNING")

  local function record(outcome, item)
    outcomes[#outcomes + 1] = outcome
    append_journal(journal, item.index, outcome)
    completed = completed + 1
    import_progress_state.completed = completed
    write_import_progress(completed, total, item.name, "RUNNING")
    touch_job_heartbeat()
  end

  for line_index, line in ipairs(lines) do
    local fields = split(line)
    local item = {
      index = line_index,
      path = fields[1],
      name = fields[2],
      destination = fields[3] or "",
      pan = tonumber(fields[4]) or 0,
      label = fields[5] or fields[3] or "",
    }
    if item.destination == "" then
      unassigned[#unassigned + 1] = item
    else
      if not grouped[item.destination] then
        grouped[item.destination] = {}
        group_order[#group_order + 1] = item.destination
        group_labels[item.destination] = item.label
      end
      grouped[item.destination][#grouped[item.destination] + 1] = item
    end
  end

  reaper.Undo_BeginBlock2(0)
  job_undo_open = true
  reaper.PreventUIRefresh(1)
  job_ui_prevented = true
  local original_cursor = reaper.GetCursorPosition()
  job_original_cursor = original_cursor
  for _, destination_key in ipairs(group_order) do
    -- Protocol 6 sends the destination track GUID (or CREATE:<group> for a missing
    -- Mix). Fall back to a track name so
    -- a queue written by an older app still works.
    local label = group_labels[destination_key] or ""
    local destination = resolve_queue_destination(destination_key, label)
    local items = grouped[destination_key]
    if not destination then
      for _, item in ipairs(items) do
        record("ERROR\t" .. encode(item.name) .. "\t找不到 Mix 轨道：" .. encode(label), item)
      end
    else
      local initial_depth = math.floor(reaper.GetMediaTrackInfo_Value(destination, "I_FOLDERDEPTH") or 0)
      -- A zero-depth Mix becomes a folder parent. If it currently closes an
      -- outer folder, move that close marker to the last imported child while
      -- opening a nested folder for this Mix.
      local make_folder = initial_depth <= 0
      if make_folder then reaper.SetMediaTrackInfo_Value(destination, "I_FOLDERDEPTH", 1) end
      local added = {}
      local destination_index = track_index(destination)
      for _, item in ipairs(items) do
        touch_job_heartbeat()
        local index = destination_index + 1 + #added
        local folder_child = true
        local source = insert_media_track(item, index, destination, folder_child)
        if source then
          added[#added + 1] = source
          record("OK\t" .. encode(item.name) .. "\t" .. encode(label), item)
        else
          record("ERROR\t" .. encode(item.name) .. "\t素材导入失败", item)
        end
      end
      if make_folder then
        if #added > 0 then reaper.SetMediaTrackInfo_Value(added[#added], "I_FOLDERDEPTH", initial_depth - 1)
        else reaper.SetMediaTrackInfo_Value(destination, "I_FOLDERDEPTH", initial_depth) end
      end
    end
  end

  for _, item in ipairs(unassigned) do
    touch_job_heartbeat()
    local source = insert_media_track(item, reaper.CountTracks(0), nil, false)
    if source then record("OK\t" .. encode(item.name) .. "\tUNASSIGNED", item)
    else record("ERROR\t" .. encode(item.name) .. "\t素材导入失败", item) end
  end
  reaper.SetEditCurPos(original_cursor, false, false)
  job_original_cursor = nil
  reaper.PreventUIRefresh(-1)
  job_ui_prevented = false
  reaper.TrackList_AdjustWindows(false)
  reaper.UpdateArrange()
  reaper.Undo_EndBlock2(0, "ReaperPrep: 导入并路由音频", -1)
  job_undo_open = false
  journal:close()

  local wrote = write_result(result_path, outcomes)
  pcall(write_state)
  pcall(write_import_progress, total, total, "", "COMPLETE")
  if wrote then
    os.remove(queue_path)
    os.remove(import_journal_path)
  end
end

local last_state_write = 0
local last_heartbeat_write = 0
local last_job_poll = -1
local last_project_change = nil
local precise_clock = os.clock
local has_precise_clock, precise_clock_fn = pcall(function() return reaper.time_precise end)
if has_precise_clock and precise_clock_fn then
  precise_clock = function()
    local ok, value = pcall(precise_clock_fn)
    if ok and type(value) == "number" then return value end
    return os.clock()
  end
end

local function loop()
  -- A newer instance (or a stopped instance) invalidates our token. Finish the
  -- current job, then stop this defer chain instead of writing a second copy of
  -- state every second.
  local current_ok, is_current = pcall(instance_is_current)
  if not current_ok or not is_current then return end

  local now = os.time()
  if now > last_heartbeat_write then
    pcall(write_heartbeat)
    last_heartbeat_write = now
  end

  local change_ok, change = pcall(reaper.GetProjectStateChangeCount, 0)
  if not change_ok then change = last_project_change end
  if (change ~= last_project_change or now >= last_state_write + 5) and now > last_state_write then
    last_project_change = change
    last_state_write = now
    pcall(write_state)
  end

  local precise = precise_clock()
  if precise >= last_job_poll + 0.1 then
    last_job_poll = precise
    run_protected("导入并路由音频", process_queue, "import")
    run_protected("管理轨道", process_track_operations, "track")
    run_protected("刷新插件目录", process_plugin_catalog_request, nil)
  end
  reaper.defer(loop)
end

reaper.SetExtState(INSTANCE_SECTION, INSTANCE_KEY, instance_token, true)
reaper.atexit(function()
  local ok, current = pcall(instance_is_current)
  if ok and current then
    reaper.SetExtState(INSTANCE_SECTION, INSTANCE_KEY, "", true)
  end
end)

if not catalog_is_usable() then pcall(write_plugin_catalog) end
pcall(write_state)
pcall(write_heartbeat)
local initial_change_ok, initial_change = pcall(reaper.GetProjectStateChangeCount, 0)
last_project_change = initial_change_ok and initial_change or nil
last_state_write = os.time()
last_heartbeat_write = os.time()
loop()

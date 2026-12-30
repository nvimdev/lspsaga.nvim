local api, lsp = vim.api, vim.lsp
local config = require('lspsaga').config
local win = require('lspsaga.window')
local util = require('lspsaga.util')

---lines of a buffer, or of its file when the buffer is not loaded
local function get_lines(bufnr)
  if api.nvim_buf_is_loaded(bufnr) then
    return api.nvim_buf_get_lines(bufnr, 0, -1, false)
  end
  local fname = api.nvim_buf_get_name(bufnr)
  if vim.fn.filereadable(fname) == 0 then
    return {}
  end
  return vim.tbl_map(function(line)
    return (line:gsub('\r$', ''))
  end, vim.fn.readfile(fname))
end

---diff between the current text of a buffer and its text with the changes
local function get_file_diff(bufnr, changes, offset_encoding)
  local tmp_buf = api.nvim_create_buf(false, false)
  vim.bo[tmp_buf].bufhidden = 'wipe'
  local lines = get_lines(bufnr)
  api.nvim_buf_set_lines(tmp_buf, 0, -1, false, lines)
  lsp.util.apply_text_edits(changes, tmp_buf, offset_encoding)

  local data = api.nvim_buf_get_lines(tmp_buf, 0, -1, false)
  data = vim.tbl_map(function(line)
    return line .. '\n'
  end, data)

  lines = vim.tbl_map(function(line)
    return line .. '\n'
  end, lines)

  api.nvim_buf_delete(tmp_buf, { force = true })
  ---@diagnostic disable-next-line: missing-fields
  return vim.diff(table.concat(lines), table.concat(data), {
    algorithm = 'minimal',
    ctxlen = 0,
  })
end

local function get_action_diff(main_buf, tuple)
  if not tuple or not tuple[2] then
    return
  end
  local id, action = unpack(tuple)
  local client = lsp.get_client_by_id(id)
  local act = require('lspsaga.codeaction')
  if not action.edit and client and act:support_resolve(client) then
    action = act:get_resolve_action(client, action, main_buf)
    if not action then
      return
    end
    tuple[2] = action
  end
  if not action.edit then
    return
  end

  local all_changes = {}
  local renamed = {}
  if action.edit.documentChanges then
    for _, item in ipairs(action.edit.documentChanges) do
      if item.kind == 'rename' then
        renamed[item.newUri] = renamed[item.oldUri] or item.oldUri
      elseif item.textDocument then
        local uri = renamed[item.textDocument.uri] or item.textDocument.uri
        all_changes[uri] = vim.list_extend(all_changes[uri] or {}, item.edits)
      end
    end
  elseif action.edit.changes then
    all_changes = action.edit.changes
  end

  local main_uri = vim.uri_from_bufnr(main_buf)
  local diff, other_files = '', {}
  for uri, changes in pairs(all_changes) do
    -- an unnamed buffer can only be found by its uri
    local bufnr = uri == main_uri and main_buf or vim.uri_to_bufnr(uri)
    local file_diff = get_file_diff(bufnr, changes, client.offset_encoding)
    if bufnr == main_buf then
      diff = file_diff
    elseif #file_diff > 0 then
      local fname = vim.fn.fnamemodify(api.nvim_buf_get_name(bufnr), ':~:.')
      other_files[#other_files + 1] = '+++ ' .. fname .. '\n' .. file_diff
    end
  end
  table.sort(other_files)
  diff = diff .. table.concat(other_files)

  if #diff == 0 then
    return
  end

  diff = vim.tbl_filter(function(item)
    return not item:find('@@%s')
    ---@diagnostic disable-next-line: param-type-mismatch
  end, vim.split(diff, '\n'))
  return diff
end

local preview_buf, preview_winid

---get the preview window options according given window
---default is under the given window
local function get_preview_opt(content, main_winid)
  -- Get the configuration of the main window
  local win_conf = api.nvim_win_get_config(main_winid)
  local opt = {
    relative = win_conf.relative,
    win = win_conf.win,
    col = util.is_ten and win_conf.col or win_conf.col[false],
    anchor = win_conf.anchor,
    focusable = false,
  }

  -- Determine content width and apply constraints
  local content_width = util.get_max_content_length(content)
  local max_win_width = api.nvim_win_get_width(win_conf.win)
  opt.width = math.min(max_win_width, math.max(content_width, win_conf.width))

  -- Get dimensions of the main window
  local winheight = api.nvim_win_get_height(win_conf.win)
  local margin = config.ui.border == 'none' and 0 or 2
  local north = win_conf.anchor:sub(1, 1) == 'N'
  local row = util.is_ten and win_conf.row or win_conf.row[false]

  -- Edges of the main window, the border included
  local top = north and row or row - win_conf.height - margin
  local bottom = north and row + win_conf.height + margin or row

  -- Content height that fits above (anchor S) and below (anchor N) the main window
  local valid_height = { S = top - margin, N = winheight - bottom - margin }

  -- Prefer the side of the cursor line, unless the content is too long and fits better on the other
  local side = north and 'S' or 'N'
  local other = north and 'N' or 'S'
  if valid_height[side] < #content and valid_height[side] < valid_height[other] then
    side = other
  end

  opt.anchor = side .. win_conf.anchor:sub(2, 2)
  opt.row = side == 'S' and top or bottom
  opt.height = math.max(1, math.min(#content, valid_height[side]))
  return opt
end

---create a preview window according given window
local function create_preview_win(content, main_winid)
  preview_buf, preview_winid = win
    :new_float(get_preview_opt(content, main_winid), false, true)
    :setlines(content)
    :bufopt({
      ['filetype'] = 'diff',
      ['bufhidden'] = 'wipe',
      ['buftype'] = 'nofile',
      ['modifiable'] = false,
      ['buflisted'] = false,
    })
    :winhl('ActionPreviewNormal', 'ActionPreviewBorder')
    :wininfo()
end

local function action_preview(main_winid, main_buf, tuple)
  local diff = get_action_diff(main_buf, tuple)
  if not diff or #diff == 0 then
    if preview_winid and api.nvim_win_is_valid(preview_winid) then
      api.nvim_win_close(preview_winid, true)
      preview_buf = nil
      preview_winid = nil
    end
    return
  end

  if not preview_winid or not api.nvim_win_is_valid(preview_winid) then
    create_preview_win(diff, main_winid)
  else
    --reuse before window
    vim.bo[preview_buf].modifiable = true
    api.nvim_buf_set_lines(preview_buf, 0, -1, false, diff)
    vim.bo[preview_buf].modifiable = false
    api.nvim_win_set_config(preview_winid, get_preview_opt(diff, main_winid))
  end

  return preview_buf, preview_winid
end

local function preview_win_close()
  if preview_winid and api.nvim_win_is_valid(preview_winid) then
    api.nvim_win_close(preview_winid, true)
    preview_winid = nil
    preview_buf = nil
  end
end

return {
  action_preview = action_preview,
  preview_win_close = preview_win_close,
}

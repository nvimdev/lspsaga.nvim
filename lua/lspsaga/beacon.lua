local uv = vim.version().minor >= 10 and vim.uv or vim.loop
local api = vim.api
local config = require('lspsaga').config
local win = require('lspsaga.window')

local function jump_beacon(bufpos, width)
  if not config.beacon.enable then
    return
  end

  if not width or width <= 0 then
    return
  end

  local parent_win = api.nvim_get_current_win()
  local float_opt = {
    relative = 'win',
    bufpos = bufpos,
    height = 1,
    width = width,
    row = 0,
    col = 0,
    anchor = 'NW',
    focusable = false,
    noautocmd = true,
    border = 'none',
    zindex = (api.nvim_win_get_config(parent_win).zindex or 0) + 1,
  }

  local _, winid = win
    :new_float(float_opt, false, true)
    :bufopt({
      ['filetype'] = 'beacon',
      ['bufhidden'] = 'wipe',
      ['buftype'] = 'nofile',
    })
    :winopt('winhl', 'NormalFloat:SagaBeacon')
    :wininfo()

  local timer = uv.new_timer()
  local close_event
  local function close_beacon()
    if close_event then
      api.nvim_del_autocmd(close_event)
      close_event = nil
    end
    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end
    if api.nvim_win_is_valid(winid) then
      api.nvim_win_close(winid, true)
    end
  end

  close_event = api.nvim_create_autocmd('WinClosed', {
    pattern = tostring(parent_win),
    callback = close_beacon,
  })
  timer:start(
    0,
    60,
    vim.schedule_wrap(function()
      if not api.nvim_win_is_valid(winid) then
        close_beacon()
        return
      end
      local blend = vim.wo[winid].winblend + config.beacon.frequency
      if blend > 100 then
        blend = 100
      end
      vim.wo[winid].winblend = blend
      if vim.wo[winid].winblend == 100 then
        close_beacon()
      end
    end)
  )
end

return {
  jump_beacon = jump_beacon,
}

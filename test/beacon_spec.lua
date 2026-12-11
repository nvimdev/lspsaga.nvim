local api = vim.api
require('lspsaga').setup({})
local beacon = require('lspsaga.beacon')

describe('beacon module', function()
  local initial_win

  before_each(function()
    initial_win = api.nvim_get_current_win()
  end)

  after_each(function()
    for _, win in ipairs(api.nvim_list_wins()) do
      if win ~= initial_win and api.nvim_win_is_valid(win) then
        api.nvim_win_close(win, true)
      end
    end
  end)

  it('ignores nil, zero, and negative widths without opening a window', function()
    local before = #api.nvim_list_wins()
    assert.has_no.errors(function()
      beacon.jump_beacon({ 0, 0 }, nil)
      beacon.jump_beacon({ 0, 0 }, 0)
      beacon.jump_beacon({ 0, 1 }, -1)
    end)
    assert.equal(before, #api.nvim_list_wins())
  end)

  it('opens a beacon window for positive widths', function()
    local buf = api.nvim_create_buf(false, true)
    api.nvim_buf_set_lines(buf, 0, -1, false, { 'local foo = 1' })
    api.nvim_win_set_buf(initial_win, buf)

    local before = #api.nvim_list_wins()
    beacon.jump_beacon({ 0, 0 }, 5)
    assert.equal(before + 1, #api.nvim_list_wins())

    api.nvim_buf_delete(buf, { force = true })
  end)

  for _, parent_zindex in ipairs({ 0, 50, 100 }) do
    it('preserves cursor above parent zindex ' .. parent_zindex, function()
      local buf = api.nvim_create_buf(false, true)
      api.nvim_buf_set_lines(buf, 0, -1, false, { 'local foo = 1' })
      if parent_zindex == 0 then
        api.nvim_win_set_buf(initial_win, buf)
      else
        api.nvim_open_win(buf, true, {
          relative = 'editor',
          row = 0,
          col = 0,
          width = 20,
          height = 1,
          zindex = parent_zindex,
        })
      end

      local parent_win = api.nvim_get_current_win()
      beacon.jump_beacon({ 0, 0 }, 5)

      local beacon_zindex
      for _, win in ipairs(api.nvim_list_wins()) do
        if vim.bo[api.nvim_win_get_buf(win)].filetype == 'beacon' then
          beacon_zindex = api.nvim_win_get_config(win).zindex
        end
      end

      assert.is_not_nil(beacon_zindex)
      assert.is_true(beacon_zindex > parent_zindex, 'beacon must remain above its parent')
      -- Nvim dims the cursor when an overlapping float is at least 50 levels above it.
      assert.is_true(beacon_zindex < parent_zindex + 50, 'beacon must not dim the cursor')
      assert.equal(parent_win, api.nvim_get_current_win())

      api.nvim_buf_delete(buf, { force = true })
    end)
  end

  it('closes the beacon when its parent float closes', function()
    local buf = api.nvim_create_buf(false, true)
    api.nvim_buf_set_lines(buf, 0, -1, false, { 'local foo = 1' })
    local parent_win = api.nvim_open_win(buf, true, {
      relative = 'editor',
      row = 0,
      col = 0,
      width = 20,
      height = 1,
      zindex = 50,
    })
    beacon.jump_beacon({ 0, 0 }, 5)

    local beacon_win
    for _, win in ipairs(api.nvim_list_wins()) do
      if vim.bo[api.nvim_win_get_buf(win)].filetype == 'beacon' then
        beacon_win = win
      end
    end

    assert.is_not_nil(beacon_win)
    api.nvim_win_close(parent_win, true)
    assert.is_false(api.nvim_win_is_valid(beacon_win))
    api.nvim_buf_delete(buf, { force = true })
  end)
end)

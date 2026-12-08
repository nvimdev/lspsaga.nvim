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
end)

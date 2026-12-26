local api = vim.api
require('lspsaga').setup({})
local hover = require('lspsaga.hover')
local eq = assert.equal

describe('hover module', function()
  it('keeps markdown signs out of the hover window', function()
    local source = api.nvim_get_current_win()
    local signcolumn = vim.wo[source].signcolumn
    hover:open_floating_preview({ '```lua', 'local a = 1', '```' })
    api.nvim_buf_set_extmark(hover.bufnr, api.nvim_create_namespace(''), 0, 0, { sign_text = 'X' })
    vim.cmd('redraw')
    local offset = vim.fn.getwininfo(hover.winid)[1].textoff
    api.nvim_win_close(hover.winid, true)
    eq(0, offset)
    eq(signcolumn, vim.wo[source].signcolumn)
  end)

  it('does not replace the global markdown highlights query', function()
    local query = vim.treesitter.query.get('markdown', 'highlights')
    hover:open_floating_preview({ '```lua', 'local a = 1', '```' })
    eq(query, vim.treesitter.query.get('markdown', 'highlights'))
    api.nvim_win_close(hover.winid, true)
  end)
end)

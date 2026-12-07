local api = vim.api
require('lspsaga').setup({})
local hover = require('lspsaga.hover')
local eq = assert.equal

describe('hover module', function()
  it('does not replace the global markdown highlights query', function()
    local query = vim.treesitter.query.get('markdown', 'highlights')
    hover:open_floating_preview({ '```lua', 'local a = 1', '```' })
    eq(query, vim.treesitter.query.get('markdown', 'highlights'))
    api.nvim_win_close(hover.winid, true)
  end)
end)

local api = vim.api
local open_float = vim.diagnostic.open_float
require('lspsaga').setup({})
local diag = require('lspsaga.diagnostic')
local eq = assert.same

describe('diagnostic module', function()
  it('leaves the standard diagnostic floating window function in place', function()
    assert.equal(open_float, vim.diagnostic.open_float)
  end)

  it('keeps the lsp range of cursor diagnostics', function()
    local bufnr = api.nvim_create_buf(false, true)
    api.nvim_set_current_buf(bufnr)
    api.nvim_buf_set_lines(bufnr, 0, -1, false, { '中 wrod' })
    local range = { start = { line = 0, character = 2 }, ['end'] = { line = 0, character = 6 } }
    vim.diagnostic.set(api.nvim_create_namespace('test'), bufnr, {
      { lnum = 0, col = 4, end_col = 8, message = 'typo', user_data = { lsp = { range = range } } },
    })
    api.nvim_win_set_cursor(0, { 1, 5 })
    eq(range, diag:get_cursor_diagnostic()[1].range)
    api.nvim_buf_delete(bufnr, { force = true })
  end)
end)

local api = vim.api
local open_float = vim.diagnostic.open_float
require('lspsaga').setup({})
local diag = require('lspsaga.diagnostic')
local eq = assert.same

describe('diagnostic module', function()
  it('preserves the standard diagnostic floating window API', function()
    local bufnr = api.nvim_create_buf(false, true)
    api.nvim_set_current_buf(bufnr)
    api.nvim_buf_set_lines(bufnr, 0, -1, false, { 'typo' })
    vim.diagnostic.set(api.nvim_create_namespace('float-test'), bufnr, {
      { lnum = 0, col = 0, message = 'typo' },
    })

    eq(open_float, vim.diagnostic.open_float)
    local float_buf, float_win = vim.diagnostic.open_float({ bufnr = bufnr })
    assert.is_true(api.nvim_buf_is_valid(float_buf))
    assert.is_true(api.nvim_win_is_valid(float_win))

    api.nvim_win_close(float_win, true)
    api.nvim_buf_delete(bufnr, { force = true })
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

local api = vim.api
require('lspsaga').setup({})
local action = require('lspsaga.codeaction')

describe('code action module', function()
  it('sends LSP diagnostics for the current line when no context is supplied', function()
    local bufnr = api.nvim_create_buf(false, true)
    local diagnostics
    local request = stub(vim.lsp, 'buf_request_all', function(_, _, params)
      diagnostics = params.context.diagnostics
    end)
    finally(function()
      request:revert()
      action:clean_context()
      api.nvim_buf_delete(bufnr, { force = true })
    end)

    api.nvim_set_current_buf(bufnr)
    api.nvim_buf_set_lines(bufnr, 0, -1, false, { 'first', 'a typo' })
    api.nvim_win_set_cursor(0, { 2, 0 })
    vim.diagnostic.set(api.nvim_create_namespace('test'), bufnr, {
      { lnum = 0, col = 0, end_col = 5, message = 'other line' },
      { lnum = 1, col = 2, end_col = 6, message = 'typo' },
    })

    action:send_request(bufnr)
    assert.same(1, #diagnostics)
    assert.same('typo', diagnostics[1].message)
    assert.same({ line = 1, character = 2 }, diagnostics[1].range.start)
  end)
end)

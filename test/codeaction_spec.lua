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

  it('sends the range given to the command', function()
    vim.cmd.runtime('plugin/lspsaga.lua')
    local bufnr = api.nvim_create_buf(false, true)
    local range
    local request = stub(vim.lsp, 'buf_request_all', function(_, _, params)
      range = params.range
    end)
    finally(function()
      request:revert()
      action.pending_request = false
      action:clean_context()
      api.nvim_buf_delete(bufnr, { force = true })
    end)

    api.nvim_set_current_buf(bufnr)
    api.nvim_buf_set_lines(bufnr, 0, -1, false, { 'one', 'two three', 'four', '' })

    local function range_of(keys)
      action.pending_request = false
      api.nvim_win_set_cursor(0, { 2, 4 })
      api.nvim_feedkeys(api.nvim_replace_termcodes(keys, true, true, true), 'xt', false)
      return { range.start.line, range.start.character, range['end'].line, range['end'].character }
    end

    assert.same({ 1, 0, 2, 4 }, range_of('Vj:Lspsaga code_action<CR>'))
    assert.same({ 1, 4, 1, 9 }, range_of('viw:Lspsaga code_action<CR>'))
    assert.same({ 1, 4, 1, 9 }, range_of('v$:Lspsaga code_action<CR>'))
    -- other lines than the last selection
    assert.same({ 0, 0, 1, 9 }, range_of(':1,2Lspsaga code_action<CR>'))
    -- without a range the cursor position is used
    assert.same({ 1, 4, 1, 4 }, range_of(':Lspsaga code_action<CR>'))
    assert.has_no.errors(function()
      range_of('VG:Lspsaga code_action<CR>')
    end)
  end)
end)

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

  describe('preview', function()
    local preview = require('lspsaga.codeaction.preview')
    local bufnr, menu, get_client

    -- code action that removes the first lines of the buffer
    local function remove_lines(count)
      local range = {
        start = { line = 0, character = 0 },
        ['end'] = { line = count, character = 0 },
      }
      local changes = { [vim.uri_from_bufnr(bufnr)] = { { range = range, newText = '' } } }
      return { 1, { title = 'remove', edit = { changes = changes } } }
    end

    local function open_menu()
      api.nvim_set_current_buf(bufnr)
      api.nvim_win_set_cursor(0, { 1, 0 })
      menu = select(2, require('lspsaga.window'):new_float({ height = 1, width = 10 }):wininfo())
    end

    before_each(function()
      bufnr = api.nvim_create_buf(false, true)
      api.nvim_buf_set_lines(bufnr, 0, -1, false, vim.split(('line\n'):rep(20), '\n'))
      get_client = stub(vim.lsp, 'get_client_by_id').returns({ offset_encoding = 'utf-16' })
    end)

    after_each(function()
      preview.preview_win_close()
      api.nvim_win_close(menu, true)
      get_client:revert()
      vim.cmd('silent! only')
      api.nvim_buf_delete(bufnr, { force = true })
    end)

    it('has the height of the change of the selected action', function()
      open_menu()
      for _, count in ipairs({ 1, 10, 3 }) do
        local buf, winid = preview.action_preview(menu, bufnr, remove_lines(count))
        assert.same(api.nvim_buf_line_count(buf), api.nvim_win_get_height(winid))
      end
    end)

    it('opens in a window with few lines', function()
      vim.cmd('split')
      api.nvim_win_set_height(0, 4)
      open_menu()
      local _, winid = preview.action_preview(menu, bufnr, remove_lines(1))
      assert.is_true(api.nvim_win_is_valid(winid))
    end)

    it('shows the changes of other files under their name', function()
      -- the temp directory is a symlink on macOS, buffer names are resolved
      local fname = vim.fn.resolve(vim.fn.tempname())
      vim.fn.writefile({ 'one', 'two', 'three' }, fname)
      open_menu()

      local range = { start = { line = 1, character = 0 }, ['end'] = { line = 1, character = 3 } }
      local tuple = remove_lines(1)
      tuple[2].edit.changes[vim.uri_from_fname(fname)] = { { range = range, newText = 'TWO' } }
      local buf = preview.action_preview(menu, bufnr, tuple)

      assert.same(
        { '-line', '+++ ' .. vim.fn.fnamemodify(fname, ':~:.'), '-two', '+TWO', '' },
        api.nvim_buf_get_lines(buf, 0, -1, false)
      )
      vim.fn.delete(fname)
    end)

    it('shows the content of a new file', function()
      local uri = vim.uri_from_fname(vim.fn.resolve(vim.fn.tempname()))
      open_menu()

      local start = { line = 0, character = 0 }
      local edits = { { range = { start = start, ['end'] = start }, newText = 'one\ntwo' } }
      local changes =
        { { kind = 'create', uri = uri }, { textDocument = { uri = uri }, edits = edits } }
      local action = { title = 'new file', edit = { documentChanges = changes } }
      local buf = preview.action_preview(menu, bufnr, { 1, action })

      local fname = vim.fn.fnamemodify(vim.uri_to_fname(uri), ':~:.')
      assert.same(
        { '+++ ' .. fname, '+one', '+two', '' },
        api.nvim_buf_get_lines(buf, 0, -1, false)
      )
    end)
  end)
end)

local api = vim.api
require('lspsaga').setup({})

describe('go to definition from a peek', function()
  it('opens the previewed file in the editor without losing its edits', function()
    local definition = require('lspsaga.definition')
    local command = require('lspsaga.command')
    local original = api.nvim_get_current_win()
    local source = api.nvim_get_current_buf()
    local number = vim.wo.number
    local beacon = require('lspsaga').config.beacon
    local enabled = beacon.enable
    beacon.enable = false
    local file = vim.fn.tempname()
    vim.fn.writefile({ 'target' }, file)
    local uri = vim.uri_from_fname(file)
    local location = { uri = uri, range = { start = { line = 0, character = 0 } } }
    local client = stub(vim.lsp, 'get_client_by_id', function()
      return { offset_encoding = 'utf-16', config = { root_dir = vim.fn.fnamemodify(file, ':h') } }
    end)
    local request = stub(vim.lsp, 'buf_request', function(_, _, _, callback)
      callback(nil, { location }, { client_id = 1 })
    end)
    local scratch = api.nvim_create_buf(false, true)
    finally(function()
      beacon.enable = enabled
      request:revert()
      client:revert()
      if definition.list and #definition.list > 0 then
        definition:close_all()
      end
      api.nvim_win_set_buf(original, source)
      vim.wo[original].number = number
      api.nvim_buf_delete(scratch, { force = true })
      local target = vim.fn.bufnr(file)
      if target ~= -1 then
        api.nvim_buf_delete(target, { force = true })
      end
      vim.fn.delete(file)
    end)

    api.nvim_set_current_buf(scratch)
    api.nvim_buf_set_lines(scratch, 0, -1, false, { 'target' })
    vim.wo.number = true
    command.load_command('peek_definition', {})
    local preview = api.nvim_get_current_win()
    assert.is_not.equal(original, preview)
    api.nvim_buf_set_lines(0, 0, -1, false, { 'edited' })

    command.load_command('goto_definition', {})

    assert.equal(original, api.nvim_get_current_win())
    assert.is_false(api.nvim_win_is_valid(preview))
    assert.is_true(vim.wo.number)
    assert.equal('', vim.bo.bufhidden)
    assert.equal('edited', api.nvim_get_current_line())
  end)
end)

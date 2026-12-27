require('lspsaga').setup({})

describe('type hierarchy', function()
  it('uses the selected client encoding for the prepare request', function()
    local hierarchy = require('lspsaga.typehierarchy')
    local util = require('lspsaga.util')
    local buf = vim.api.nvim_create_buf(false, true)
    local clients = stub(util, 'get_client_by_method', function()
      return { { offset_encoding = 'utf-32' } }
    end)
    local position
    local request = stub(util, 'client_request', function(_, _, params)
      position = params.position
    end)
    finally(function()
      request:revert()
      clients:revert()
      vim.api.nvim_buf_delete(buf, { force = true })
    end)

    vim.api.nvim_set_current_buf(buf)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { '🌐x' })
    vim.api.nvim_win_set_cursor(0, { 1, 4 })
    hierarchy.send_prepare_type({})

    assert.same({ line = 0, character = 1 }, position)
  end)
end)

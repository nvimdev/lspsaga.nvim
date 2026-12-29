require('lspsaga').setup({})

describe('hierarchy jump', function()
  local util = require('lspsaga.util')

  it('jumps to the target location with the current Neovim API', function()
    local file = vim.fn.tempname()
    vim.fn.writefile({ 'first line', 'second line', 'third line' }, file)
    local uri = vim.uri_from_fname(file)
    local buf = vim.uri_to_bufnr(uri)
    finally(function()
      if vim.api.nvim_buf_is_valid(buf) then
        vim.api.nvim_buf_delete(buf, { force = true })
      end
      vim.fn.delete(file)
    end)

    util.jump_to_location({
      uri = uri,
      range = {
        start = { line = 1, character = 2 },
        ['end'] = { line = 1, character = 2 },
      },
    }, 'utf-16')

    assert.same({ 2, 2 }, vim.api.nvim_win_get_cursor(0))
  end)
end)

for _, name in ipairs({ 'callhierarchy', 'typehierarchy' }) do
  describe(name .. ' icons', function()
    local hierarchy = require('lspsaga.' .. name)
    local buf

    before_each(function()
      buf = vim.api.nvim_create_buf(false, true)
    end)

    after_each(function()
      vim.api.nvim_buf_delete(buf, { force = true })
    end)

    it('skips the icon if the kind is missing', function()
      hierarchy.set_data_icon({ left_bufnr = buf }, 0, { kind = 0 }, 0)

      assert.is_equal(0, #vim.api.nvim_buf_get_extmarks(buf, -1, 0, -1, {}))
    end)

    it('keeps the icon and highlight for a known kind', function()
      hierarchy.set_data_icon({ left_bufnr = buf }, 0, { kind = 12 }, 0)

      local marks = vim.api.nvim_buf_get_extmarks(buf, -1, 0, -1, { details = true })
      local icon = require('lspsaga.lspkind').kind[12][2]
      assert.same({ { icon, 'SagaFunction' } }, marks[1][4].virt_text)
    end)
  end)
end

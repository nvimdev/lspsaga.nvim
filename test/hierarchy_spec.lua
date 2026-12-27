require('lspsaga').setup({})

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

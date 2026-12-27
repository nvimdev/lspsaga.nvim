local api = vim.api

describe('outline on_detach', function()
  local head
  local outline

  local function sample_symbols()
    return {
      {
        name = 'foo',
        kind = 12,
        range = { start = { line = 0, character = 0 }, ['end'] = { line = 0, character = 24 } },
        selectionRange = {
          start = { line = 0, character = 15 },
          ['end'] = { line = 0, character = 18 },
        },
      },
    }
  end

  before_each(function()
    require('lspsaga').setup({
      beacon = {
        enable = false,
      },
      outline = {
        layout = 'normal',
        auto_preview = false,
      },
    })
    head = require('lspsaga.symbol.head')
    outline = require('lspsaga.symbol.outline')
    for k in pairs(head) do
      head[k] = nil
    end
  end)

  after_each(function()
    local curwin = api.nvim_get_current_win()
    for _, winid in ipairs(api.nvim_list_wins()) do
      if winid ~= curwin and api.nvim_win_is_valid(winid) then
        pcall(api.nvim_win_close, winid, true)
      end
    end
  end)

  it('does not error when deleting main buffer after outline was already closed', function()
    local buf = api.nvim_create_buf(true, false)
    api.nvim_win_set_buf(0, buf)
    api.nvim_buf_set_lines(buf, 0, -1, false, { 'local function foo() end' })
    head[buf] = { symbols = sample_symbols() }

    outline:outline(buf)
    assert.is_not_nil(outline.winid)
    -- Close outline first (clears self.winid / self.bufnr)
    outline:outline(buf)
    assert.is_nil(outline.winid)

    head[buf] = nil
    assert.has_no.errors(function()
      vim.cmd('bdelete! ' .. buf)
      vim.wait(50)
    end)
  end)

  it(
    'closes outline cleanly without error when last symbol buffer is deleted while open',
    function()
      local buf = api.nvim_create_buf(true, false)
      api.nvim_win_set_buf(0, buf)
      api.nvim_buf_set_lines(buf, 0, -1, false, { 'local function foo() end' })
      head[buf] = { symbols = sample_symbols() }

      outline:outline(buf)
      local outline_buf = outline.bufnr
      assert.is_not_nil(outline_buf)

      head[buf] = nil
      assert.has_no.errors(function()
        vim.cmd('bdelete! ' .. buf)
        vim.wait(50)
      end)
      assert.is_false(api.nvim_buf_is_valid(outline_buf))
    end
  )

  it('does not error if outline buffer is wiped before deferred detach cleanup runs', function()
    local buf = api.nvim_create_buf(true, false)
    api.nvim_win_set_buf(0, buf)
    api.nvim_buf_set_lines(buf, 0, -1, false, { 'local function foo() end' })
    head[buf] = { symbols = sample_symbols() }

    outline:outline(buf)
    local outline_buf = outline.bufnr
    head[buf] = nil

    assert.has_no.errors(function()
      vim.cmd('bdelete! ' .. buf)
      if outline_buf and api.nvim_buf_is_valid(outline_buf) then
        api.nvim_buf_delete(outline_buf, { force = true })
      end
      vim.wait(50)
    end)
  end)

  it('can be opened again after it was closed as the last window', function()
    local buf = api.nvim_create_buf(true, false)
    api.nvim_win_set_buf(0, buf)
    api.nvim_buf_set_lines(buf, 0, -1, false, { 'local function foo() end' })
    head[buf] = { symbols = sample_symbols() }

    outline:outline(buf)
    local outline_buf = outline.bufnr
    assert.has_no.errors(function()
      vim.cmd.wincmd('p')
      vim.cmd.close()
    end)
    assert.is_false(api.nvim_buf_is_valid(outline_buf))
    assert.is_nil(outline.winid)

    api.nvim_win_set_buf(0, buf)
    assert.has_no.errors(function()
      outline:outline(buf)
    end)
    assert.is_true(api.nvim_win_is_valid(outline.winid))
  end)
end)

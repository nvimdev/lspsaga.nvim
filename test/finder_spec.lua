require('lspsaga').setup({})

local finder = require('lspsaga.finder')

describe('finder module', function()
  local lbufnr
  local rbufnr
  local autocmd

  before_each(function()
    lbufnr = vim.api.nvim_create_buf(false, true)
    rbufnr = vim.api.nvim_create_buf(false, true)
    finder.lbufnr = lbufnr
    finder.rbufnr = rbufnr
    finder.cleaned = false
    finder.clean = function(self)
      self.cleaned = true
    end
    autocmd = vim.api.nvim_create_autocmd('BufEnter', {
      callback = function() end,
    })
  end)

  after_each(function()
    pcall(vim.api.nvim_del_autocmd, autocmd)
    for _, bufnr in ipairs({ lbufnr, rbufnr }) do
      if vim.api.nvim_buf_is_valid(bufnr) then
        vim.api.nvim_buf_delete(bufnr, { force = true })
      end
    end
    finder.lbufnr = nil
    finder.rbufnr = nil
    finder.cleaned = nil
    finder.clean = nil
  end)

  it('keeps the finder open when entering finder buffers', function()
    finder:close_on_bufenter({ buf = lbufnr, id = autocmd })

    assert.is_false(finder.cleaned)
    assert.is_equal(1, #vim.api.nvim_get_autocmds({ id = autocmd }))
  end)

  it('schedules cleanup after entering another buffer', function()
    local other = vim.api.nvim_create_buf(false, true)

    finder:close_on_bufenter({ buf = other, id = autocmd })

    assert.is_equal(0, #vim.api.nvim_get_autocmds({ id = autocmd }))
    vim.wait(100, function()
      return finder.cleaned
    end)
    assert.is_true(finder.cleaned)

    vim.api.nvim_buf_delete(other, { force = true })
  end)
end)

describe('finder jumps', function()
  it('returns to the original position after opening a reference in the same buffer', function()
    local api = vim.api
    vim.cmd.new()
    local buf = api.nvim_get_current_buf()
    local name = vim.fn.tempname()
    api.nvim_buf_set_name(buf, name)
    api.nvim_buf_set_lines(buf, 0, -1, false, { 'before', 'origin', 'after', 'target' })
    api.nvim_win_set_cursor(0, { 2, 2 })
    vim.cmd.clearjumps()
    local client = stub(vim.lsp, 'get_client_by_id', function()
      return { offset_encoding = 'utf-16' }
    end)
    finally(function()
      client:revert()
      api.nvim_buf_delete(buf, { force = true })
    end)

    finder.list = {
      value = {
        winline = 1,
        client_id = 1,
        bufnr = buf,
        uri = vim.uri and vim.uri.from_fname(name) or vim.uri_from_fname(name),
        range = { start = { line = 3, character = 1 } },
      },
    }
    finder.layout = 'float'
    finder:init_layout()
    vim.cmd('normal o')
    assert.same({ 4, 1 }, api.nvim_win_get_cursor(0))
    vim.cmd([[execute "normal! \<C-O>"]])
    assert.same({ 2, 2 }, api.nvim_win_get_cursor(0))
  end)
end)

describe('finder preview mappings', function()
  it('restores the original keys after previewing a buffer twice', function()
    local api = vim.api
    local keys = require('lspsaga').config.finder.keys
    local shuttle = keys.shuttle
    keys.shuttle = { '<CR>', '[w' }
    vim.cmd.new()
    local buf = api.nvim_get_current_buf()
    api.nvim_buf_set_name(buf, vim.fn.tempname())
    api.nvim_buf_set_lines(buf, 0, -1, false, { 'target' })
    local callback = function() end
    vim.keymap.set('n', '<CR>', callback, { buffer = buf })
    vim.keymap.set('n', keys.close, 'zz', { buffer = buf })
    local client = stub(vim.lsp, 'get_client_by_id', function()
      return { offset_encoding = 'utf-16', config = {} }
    end)
    finally(function()
      client:revert()
      keys.shuttle = shuttle
      if finder.lwinid then
        finder:clean()
      end
      api.nvim_buf_delete(buf, { force = true })
    end)

    finder.list = {
      value = {
        winline = 1,
        client_id = 1,
        bufnr = buf,
        range = { start = { line = 0, character = 0 }, ['end'] = { line = 0, character = 6 } },
      },
    }
    finder.layout = 'float'
    finder:init_layout()
    for _ = 1, 2 do
      api.nvim_exec_autocmds('CursorMoved', { buffer = finder.lbufnr })
    end
    api.nvim_set_current_win(finder.rwinid)
    assert.is_not_equal(callback, vim.fn.maparg('<CR>', 'n', false, true).callback)
    finder:clean()

    assert.is_equal(callback, vim.fn.maparg('<CR>', 'n', false, true).callback)
    assert.is_equal('zz', vim.fn.maparg(keys.close, 'n'))
    assert.is_not_equal(1, vim.fn.maparg('[w', 'n', false, true).buffer)
  end)
end)

describe('finder results', function()
  local api = vim.api
  local names, bufs, client

  local function location(name, line)
    return {
      uri = vim.uri_from_fname(names[name]),
      range = { start = { line = line, character = 0 }, ['end'] = { line = line, character = 6 } },
    }
  end

  -- the text of every line in the finder window, with file paths cut to the file name
  local function render(results)
    finder.list = require('lspsaga.slist').new()
    finder.layout = 'float'
    finder:handler('textDocument/references', results, function() end, true)
    return vim.tbl_map(function(line)
      return (line:gsub('^( +).*/', '%1'))
    end, api.nvim_buf_get_lines(finder.lbufnr, 0, -1, false))
  end

  before_each(function()
    names, bufs = {}, {}
    local dir = vim.fn.tempname()
    for _, name in ipairs({ 'main', 'log' }) do
      names[name] = dir .. '/' .. name
      local buf = vim.fn.bufadd(names[name])
      vim.fn.bufload(buf)
      api.nvim_buf_set_lines(buf, 0, -1, false, { name .. ' 1', name .. ' 2' })
      bufs[#bufs + 1] = buf
    end
    client = stub(vim.lsp, 'get_client_by_id', function()
      return { offset_encoding = 'utf-16', config = {} }
    end)
  end)

  after_each(function()
    if finder.lwinid then
      finder:clean()
    end
    client:revert()
    for _, buf in ipairs(bufs) do
      api.nvim_buf_delete(buf, { force = true })
    end
  end)

  it('lists every reference below its own file', function()
    local lines = render({
      { result = { location('main', 0), location('log', 0), location('main', 1) } },
    })
    assert.same({
      '  REFERENCES',
      '    main',
      '      main 1',
      '      main 2',
      '    log',
      '      log 1',
    }, lines)
    -- the entries still point at the location they show
    local node = require('lspsaga.slist').find_node(finder.list, 4)
    assert.is_equal(bufs[1], node.value.bufnr)
    assert.is_equal(1, node.value.range.start.line)
  end)

  it('repeats the file name when another client returns the same file', function()
    local lines = render({
      { result = { location('main', 0), location('log', 0) } },
      { result = { location('main', 1) } },
    })
    assert.same({
      '  REFERENCES',
      '    main',
      '      main 1',
      '    log',
      '      log 1',
      '  REFERENCES',
      '    main',
      '      main 2',
    }, lines)
  end)
end)

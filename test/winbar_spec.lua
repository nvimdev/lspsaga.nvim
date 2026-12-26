local api = vim.api
require('lspsaga').setup({})
local util = require('lspsaga.util')
local symbol = util.nvim_ten() and require('lspsaga.symbol.head') or require('lspsaga.symbol')
local winbar = require('lspsaga.symbol.winbar')
local eq = assert.equal

describe('winbar module', function()
  local bufnr

  before_each(function()
    bufnr = api.nvim_create_buf(false, true)
    api.nvim_set_current_buf(bufnr)
  end)

  after_each(function()
    symbol[bufnr] = nil
    vim.wo.winbar = ''
    api.nvim_buf_delete(bufnr, { force = true })
  end)

  local function render(node)
    local pos = { line = 0, character = 0 }
    node.kind = 8
    node.location = { range = { start = pos, ['end'] = pos } }
    symbol[bufnr] = { symbols = { node } }
    winbar.get_bar()
    return api.nvim_eval_statusline(vim.wo.winbar, { use_winbar = true }).str
  end

  it('renders a symbol whose name contains a percent sign', function()
    local bar = render({ name = 'div.max-w-[90%]' })
    eq('div.max-w-[90]', bar:match('div%S*'))
  end)

  it('renders a symbol whose container name contains a percent sign', function()
    local bar = render({ name = 'p.text', containerName = 'div.max-w-[90%].flex-col' })
    eq('div.max-w-[90].flex-col', bar:match('div%S*'))
    eq('p.text', bar:match('p%.text'))
  end)
end)

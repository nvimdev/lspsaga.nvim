local api, lsp = vim.api, vim.lsp
require('lspsaga').setup({})
local def = require('lspsaga.definition')
local eq = assert.equal

local function fake_server(uri)
  return function(dispatchers)
    local closing = false
    local id = 0
    return {
      request = function(method, _, callback)
        id = id + 1
        local result
        if method == 'initialize' then
          result = { capabilities = { definitionProvider = true } }
        elseif method == 'textDocument/definition' then
          result = {
            {
              uri = uri,
              range = { start = { line = 0, character = 6 }, ['end'] = { line = 0, character = 7 } },
            },
          }
        end
        vim.schedule(function()
          callback(nil, result)
        end)
        return true, id
      end,
      notify = function(method)
        if method == 'exit' then
          dispatchers.on_exit(0, 15)
        end
      end,
      is_closing = function()
        return closing
      end,
      terminate = function()
        closing = true
      end,
    }
  end
end

local function float_count()
  local count = 0
  for _, winid in ipairs(api.nvim_list_wins()) do
    if api.nvim_win_get_config(winid).relative ~= '' then
      count = count + 1
    end
  end
  return count
end

describe('definition module', function()
  it('opens one peek window when several servers respond', function()
    local fname = vim.fn.tempname() .. '.lua'
    vim.fn.writefile({ 'local x = 1', 'print(x)' }, fname)
    vim.cmd.edit(fname)
    local bufnr = api.nvim_get_current_buf()
    local uri = vim.uri_from_fname(fname)
    local clients = {}
    for _, name in ipairs({ 'one', 'two' }) do
      clients[#clients + 1] = lsp.start({ name = name, cmd = fake_server(uri) }, { bufnr = bufnr })
    end
    vim.wait(1000, function()
      return #lsp.get_clients({ bufnr = bufnr, method = 'textDocument/definition' }) == 2
    end)
    api.nvim_win_set_cursor(0, { 2, 6 })

    def:init(1, 1)
    vim.wait(1000, function()
      return #def.list > 0 and not def.pending_request
    end)
    vim.wait(100)
    eq(1, float_count())

    for _, node in ipairs(vim.deepcopy(def.list)) do
      api.nvim_win_close(node.winid, true)
    end
    for _, id in ipairs(clients) do
      lsp.get_client_by_id(id):stop(true)
    end
    vim.cmd('bwipeout! ' .. bufnr)
  end)
end)

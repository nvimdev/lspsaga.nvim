if vim.g.lspsaga_version then
  return
end

vim.g.lspsaga_version = '0.3.1'

vim.api.nvim_create_user_command('Lspsaga', function(args)
  local range = args.range > 0 and { args.line1, args.line2 } or nil
  require('lspsaga.command').load_command(args.fargs[1], vim.list_slice(args.fargs, 2), range)
end, {
  range = true,
  nargs = '+',
  complete = function(arg)
    local list = require('lspsaga.command').command_list()
    return vim.tbl_filter(function(s)
      return string.match(s, '^' .. arg)
    end, list)
  end,
})

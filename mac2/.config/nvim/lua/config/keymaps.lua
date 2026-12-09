-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
vim.keymap.set("n", "<C-h>", "<Cmd>NvimTmuxNavigateLeft<CR>", {})
vim.keymap.set("n", "<C-j>", "<Cmd>NvimTmuxNavigateDown<CR>", {})
vim.keymap.set("n", "<C-k>", "<Cmd>NvimTmuxNavigateUp<CR>", {})
vim.keymap.set("n", "<C-l>", "<Cmd>NvimTmuxNavigateRight<CR>", {})
vim.keymap.set("n", "<C-\\>", "<Cmd>NvimTmuxNavigateLastActive<CR>", {})

-- send a command to the snacks terminal (same one as <c-/>)
local function term_send(cmd)
  local term = Snacks.terminal.get(nil, { cwd = LazyVim.root() })
  vim.fn.chansend(vim.b[term.buf].terminal_job_id, cmd .. "\r")
end

vim.keymap.set("n", "<leader>tc", function()
  term_send("cd " .. vim.fn.fnameescape(vim.fn.expand("%:p:h")))
end, { desc = "Terminal: cd to file dir" })

vim.keymap.set("x", "<leader>tp", function()
  vim.cmd('normal! "zy')
  local term = Snacks.terminal.get(nil, { cwd = LazyVim.root() })
  vim.fn.chansend(vim.b[term.buf].terminal_job_id, vim.fn.getreg("z"))
end, { desc = "Terminal: paste selection (no Enter)" })

-- vim.keymap.set("n", "<Leader>yy", "^yg_", { noremap = true }) --copy line without begining whitespacel

-- Copy visual block selection removing as much whitespace as first line has
vim.keymap.set("x", "<Leader>yy", function()
  -- First, yank the visual selection normally
  vim.cmd('normal! "' .. vim.v.register .. "y")

  -- Now get what was just yanked as a string and split it
  local yanked_str = vim.fn.getreg(vim.v.register)
  local lines = vim.split(yanked_str, "\n", { plain = true })

  -- Only process if we have lines
  if #lines > 0 and lines[1] then
    -- Count leading whitespace in first line
    local first_line_whitespace = lines[1]:match("^(%s*)") or ""
    local whitespace_count = #first_line_whitespace

    -- Remove that amount of whitespace from each line
    for i, line in ipairs(lines) do
      if type(line) == "string" and whitespace_count > 0 and #line >= whitespace_count then
        lines[i] = line:sub(whitespace_count + 1)
      end
    end

    -- Put the processed content back in the register as a string
    vim.fn.setreg(vim.v.register, table.concat(lines, "\n"))
  end
end, { noremap = true, desc = "Copy removing first line's leading whitespace" })
-- vim.keymap.set("n", "<C-Space>", "<Cmd>NvimTmuxNavigateNext<CR>", {})
-- vim.keymap.set(
--   "n",
--   ";",
--   "<cmd>FzfLua buffers sort_mru=true previewer=false sort_lastused=true<cr>",
--   { desc = "Bufers noPreview" }
-- )
vim.keymap.set("n", ";", function()
  Snacks.picker.buffers({ current = false, sort_lastused = true })
end, { desc = "Bufers" })
vim.keymap.set("n", "<leader>,", function()
  Snacks.picker.buffers({ current = false, sort_lastused = true })
end, { desc = "Bufers" })

-- explorer: open it, or jump back into it when it is open but focus is elsewhere, or close it
vim.keymap.set("n", "-", function()
  local explorer = Snacks.picker.get({ source = "explorer" })[1]
  if explorer and not explorer:is_focused() then
    explorer:focus()
  else
    Snacks.explorer({ cwd = LazyVim.root() })
  end
end, { desc = "Explorer: open / focus / close" })

-- same, but with the bookmarks-only filter already on (B toggles it inside the explorer too)
vim.keymap.set("n", ",B", function()
  local explorer = Snacks.picker.get({ source = "explorer" })[1]
  if explorer and not explorer:is_focused() then
    explorer:focus()
  else
    explorer = Snacks.explorer({ cwd = LazyVim.root() })
  end
  vim.schedule(function()
    if explorer and not explorer.opts.bookmarks_only then
      explorer.opts.actions.bookmarks_only(explorer)
    end
  end)
end, { desc = "Explorer: bookmarks only" })
-- Ctrl-x: toggle zoom (same as <leader>wm) from any mode, terminal mode included. A Lua function
-- mapping runs without leaving the current mode, so the terminal zoom keeps insert/Normal mode.
-- Replaces the built-in Ctrl-x: number decrement (n/x) and the insert-mode completion prefix.
vim.keymap.set({ "n", "i", "x", "t" }, "<C-x>", function()
  Snacks.zen.zoom()
end, { desc = "Toggle zoom" })

vim.keymap.set("n", "<leader>cd", "<cmd>lcd %:p:h<CR>", {})
--
vim.keymap.set("n", "<leader>dd", vim.diagnostic.open_float, { desc = "Line Diagnostics" })

vim.api.nvim_create_user_command("Dir", function()
  -- vim.fn.setreg("+", vim.fn.expand("%:h:"))
  vim.fn.setreg("+", vim.fn.substitute(vim.fn.getcwd(), vim.env.HOME, "~", ""))
end, { nargs = 0 })

vim.api.nvim_create_user_command("File", function()
  vim.fn.setreg("+", vim.fn.expand("%:p:."))
end, { nargs = 0 })

vim.api.nvim_create_user_command("Path", function()
  vim.fn.setreg("+", vim.fn.expand("%:p"))
end, { nargs = 0 })

vim.api.nvim_create_user_command("Name", function()
  vim.fn.setreg("+", vim.fn.expand("%:t:r"))
end, { nargs = 0 })
-- <leader>fl
-- { "<leader>fF", LazyVim.pick("files", { root = false }), desc = "Find Files (cwd)" },
vim.keymap.set(
  "n",
  "<leader>fl",
  LazyVim.pick("files", { cwd = vim.fn.expand("%:h:") }),
  { desc = "Pick files under current buffer" }
)
vim.keymap.set("n", ",fl", function()
  LazyVim.pick("files", { cwd = vim.fn.expand("%:h") })()
end, { desc = "Pick files under current buffer" })
vim.keymap.set("n", "<leader>sB", function()
  Snacks.picker.grep_buffers()
end, { desc = "Grep Open Buffers" })

vim.keymap.set(
  "n",
  "<leader>tl",
  "<cmd>!tmux send-keys -t right Up Enter<CR><CR>",
  { desc = "tmux right last command" }
)
vim.keymap.set(
  "n",
  "<leader>tj",
  "<cmd>!tmux send-keys -t bottom Up Enter<CR><CR>",
  { desc = "tmux down last command" }
)
-- " nmap \r :!tmux send-keys -t bottom-left Up Enter <CR><CR>
-- " nmap \rr :!tmux send-keys -t top-left Up Enter <CR><CR>
-- nmap \r :!tmux send-keys -t bottom Up Enter <CR><CR>

vim.keymap.set({ "n", "v" }, "<leader>gY", function()
  Snacks.gitbrowse({
    open = function(url)
      vim.fn.setreg("+", url)
      vim.notify("Copied: " .. url, vim.log.levels.INFO)
    end,
  })
end, { desc = "Copy git link" })

-- Run shell code in the same terminal <c-/> uses (Snacks keys a terminal by cmd + cwd, so nil cmd
-- and LazyVim.root() match it). That shell keeps running, so variables, cd, aliases and functions
-- persist between runs. Focus stays on the code; <C-/> or <C-w>j to type in the terminal.
-- Snacks keys a terminal by count AND cwd, so from a file in another project, count 1 would start
-- a second "terminal 1" there (named term://1-<n>). Treat the number as global: reuse any shell
-- terminal with it.
local function term_by_count(n)
  for _, term in ipairs(Snacks.terminal.list()) do
    local info = vim.b[term.buf].snacks_terminal
    if info and info.id == n and not info.cmd then -- shells only, not lazygit and other commands
      return term
    end
  end
end

-- count: the count typed before the key, read at the start of the mapping, because input() and
-- :normal inside the mapping reset v:count. 0 means terminal 2 (the one 2<C-/> opens).
local function zsh_send(code, count)
  count = count > 0 and count or 2
  local term = term_by_count(count) or Snacks.terminal.get(nil, {
    cwd = LazyVim.root(),
    count = count,
    start_insert = false,
    win = { position = "bottom", size = 0.3, enter = false },
  })
  if vim.fn.bufwinid(term.buf) == -1 then
    term:show() -- the window was closed, but the shell in the buffer is still running
  end
  vim.fn.chansend(vim.b[term.buf].terminal_job_id, code:gsub("%s+$", "") .. "\r")
end

vim.keymap.set("x", "<leader>ts", function()
  local count = vim.v.count
  -- marks '< '> are not set yet inside a visual-mode callback, so yank the selection
  vim.cmd('normal! "zy')
  zsh_send(vim.fn.getreg("z"), count)
end, { desc = "Shell: run selection" })

vim.keymap.set("n", "<leader>ts", function()
  local count = vim.v.count
  local code = vim.fn.input("zsh: ")
  if code ~= "" then
    zsh_send(code, count)
  end
end, { desc = "Shell: run command" })

vim.keymap.set("n", "<leader>tl", function()
  zsh_send(vim.api.nvim_get_current_line(), vim.v.count)
end, { desc = "Shell: run line" })

-- pick a terminal, with the last command run in it (stored by a TermRequest autocmd). Snacks
-- terminals are unlisted buffers, so hidden = true. <CR> shows the picked one in its own snacks
-- window (bottom split), like <C-/>, instead of replacing the current buffer.
vim.keymap.set("n", "<leader>tt", function()
  Snacks.picker.buffers({
    title = "Terminals",
    hidden = true,
    layout = { preview = false },
    transform = function(item)
      if vim.bo[item.buf].buftype ~= "terminal" then
        return false
      end
      item.last_cmd = vim.b[item.buf].term_last_cmd or ""
      -- the mode the terminal was left in, which is the mode it opens in (same letters as the winbar)
      item.term_mode = vim.b[item.buf].term_left_normal and "N" or "T"
      item.text = item.file .. " " .. item.last_cmd -- the search matches the command too
    end,
    format = function(item)
      return {
        { item.term_mode, "SnacksPickerSpecial" },
        { "  " },
        { item.file, "SnacksPickerFile" },
        { "  " },
        { item.last_cmd, "SnacksPickerComment" },
      }
    end,
    confirm = function(picker, item)
      picker:close()
      if not item then
        return
      end
      -- The picker leaves insert mode with stopinsert, which lands later. Open the terminal only
      -- after that, or the late stopinsert switches the terminal to Normal mode. The WinEnter
      -- autocmd then restores the mode the terminal was left in.
      local tries = 0
      local function open()
        tries = tries + 1
        if vim.fn.mode():find("^i") and tries < 50 then
          return vim.defer_fn(open, 10)
        end
        for _, term in ipairs(Snacks.terminal.list()) do
          if term.buf == item.buf then
            return term:show():focus()
          end
        end
        vim.api.nvim_set_current_buf(item.buf) -- a terminal not made by snacks
      end
      vim.schedule(open)
    end,
  })
end, { desc = "Terminals: pick" })

-- Terminal N, the same one from any project (see term_by_count): open it, focus it, or hide it
-- when it is the current window. Used by ,t1 ,t2 ,t3 and by N<C-/>, which replaces LazyVim's
-- <C-/>: that one starts a separate terminal per project root (term://1-<n> names).
local function term_toggle(n)
  local term = term_by_count(n)
  if not term then
    return Snacks.terminal.focus(nil, { cwd = LazyVim.root(), count = n })
  end
  if vim.api.nvim_get_current_buf() == term.buf then
    term:hide()
  else
    term:show():focus()
  end
end

for _, n in ipairs({ 1, 2, 3 }) do
  vim.keymap.set({ "n", "t" }, "<leader>t" .. n, function()
    term_toggle(n)
  end, { desc = "Terminal " .. n })
end

-- ,to: like :only, but for terminals. Text windows stay as they are; every terminal window is hidden
-- except the current one (run from a terminal) or terminal 1 (run from a text window).
vim.keymap.set("n", "<leader>to", function()
  local keep = vim.api.nvim_get_current_buf()
  if vim.bo[keep].buftype ~= "terminal" then
    local t1 = term_by_count(1)
    keep = t1 and t1.buf or -1
  end
  local snacks_term = {}
  for _, term in ipairs(Snacks.terminal.list()) do
    snacks_term[term.buf] = term
  end
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].buftype == "terminal" and buf ~= keep and vim.api.nvim_win_is_valid(win) then
      if snacks_term[buf] then
        snacks_term[buf]:hide() -- the shell keeps running; <C-/> or ,tN shows it again
      else
        pcall(vim.api.nvim_win_close, win, false) -- a :terminal not made by snacks
      end
    end
  end
end, { desc = "Terminals: only this one (or terminal 1)" })

vim.keymap.set({ "n", "t" }, "<C-/>", function()
  term_toggle(vim.v.count1)
end, { desc = "Terminal (count, default 1)" })
vim.keymap.set({ "n", "t" }, "<C-_>", function() -- what some terminals send for <C-/>
  term_toggle(vim.v.count1)
end, { desc = "which_key_ignore" })

-- Runs as one script (zsh <file>), so loops, heredocs and exit behave like a real run and the
-- terminal gets a single command. Unsaved changes are written to a temp file.
vim.keymap.set("n", "<leader>tb", function()
  local count = vim.v.count
  local path = vim.api.nvim_buf_get_name(0)
  if path == "" or vim.bo.modified then
    path = vim.fn.tempname() .. ".zsh"
    vim.fn.writefile(vim.api.nvim_buf_get_lines(0, 0, -1, false), path)
  end
  zsh_send("zsh " .. vim.fn.fnameescape(path), count)
end, { desc = "Shell: run buffer as script" })
-- Theme switch, F1 or :Color, for this session only. :Color with no argument toggles.
local function set_theme(flavour)
  if flavour ~= "latte" and flavour ~= "frappe" then
    flavour = vim.g.colors_name == "catppuccin-latte" and "frappe" or "latte"
  end
  vim.o.background = flavour == "latte" and "light" or "dark"
  vim.cmd.colorscheme("catppuccin-" .. flavour)
end

vim.api.nvim_create_user_command("Color", function(opts)
  set_theme(opts.args)
end, {
  nargs = "?",
  complete = function() return { "latte", "frappe" } end,
  desc = "Switch catppuccin theme; no argument toggles light and dark",
})

vim.keymap.set({ "n", "i", "v", "t" }, "<F1>", function() set_theme() end, { desc = "Toggle catppuccin light and dark" })

-- :Blink flashes the current window green for a moment, to find it on a busy screen
vim.api.nvim_create_user_command("Blink", function()
  vim.api.nvim_set_hl(0, "BlinkFlash", { bg = "#40a02b" }) -- set here: :colorscheme (,ub) clears it
  local win = vim.api.nvim_get_current_win()
  local saved = vim.wo[win].winhighlight
  local flash = "Normal:BlinkFlash,NormalNC:BlinkFlash,EndOfBuffer:BlinkFlash,SignColumn:BlinkFlash"
  vim.wo[win].winhighlight = (saved ~= "" and saved .. "," or "") .. flash
  vim.defer_fn(function()
    if vim.api.nvim_win_is_valid(win) then
      vim.wo[win].winhighlight = saved
    end
  end, 150)
end, { desc = "Flash the current window green" })
-- replaces Ctrl-Q = visual block (Ctrl-V still does it) and insert-literal (Ctrl-V too)
vim.keymap.set({ "n", "i", "v", "t" }, "<C-q>", "<Cmd>Blink<CR>", { desc = "Flash the current window green" })

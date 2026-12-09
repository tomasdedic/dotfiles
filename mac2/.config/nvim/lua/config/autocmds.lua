-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "text" },
  callback = function()
    vim.opt_local.spell = false
  end,
})

local function remove_link_underlines()
  vim.api.nvim_set_hl(0, "@markup.link", { underline = false })
  vim.api.nvim_set_hl(0, "@markup.link.url", { italic = true, underline = false, fg = "#9cb7e8" })
  vim.api.nvim_set_hl(0, "@markup.link.label", { underline = false, fg = "#8caaee" })
  vim.api.nvim_set_hl(0, "@string.special.url", { italic = true, underline = false, fg = "#9cb7e8" })
  vim.api.nvim_set_hl(0, "markdownLinkText", { underline = false, fg = "#8caaee" })
  vim.api.nvim_set_hl(0, "markdownUrl", { underline = false, fg = "#9cb7e8" })
end

-- Apply now (colorscheme already loaded by the time VeryLazy fires)
remove_link_underlines()

-- Re-apply if colorscheme changes
vim.api.nvim_create_autocmd("ColorScheme", {
  callback = remove_link_underlines,
})

local function set_terminal_light_bg()
  vim.api.nvim_set_hl(0, "SnacksTerminalNormal", { bg = "#eff1f5", fg = "#4c4f69" })
  -- the colorscheme Visual is made for a dark background; use catppuccin latte's on the light one
  vim.api.nvim_set_hl(0, "SnacksTerminalVisual", { bg = "#bcc0cc" })
  vim.api.nvim_set_hl(0, "SnacksTerminalCursorLine", { bg = "#dce0e8" }) -- latte crust
end

set_terminal_light_bg()

vim.api.nvim_create_autocmd("ColorScheme", {
  callback = set_terminal_light_bg,
})

vim.api.nvim_create_autocmd("TermOpen", {
  pattern = "*",
  callback = function()
    local win = vim.api.nvim_get_current_win()
    local whl = vim.wo[win].winhighlight
    if not whl:find("SnacksTerminalNormal") then
      vim.wo[win].winhighlight = (whl ~= "" and whl .. "," or "")
        .. "Normal:SnacksTerminalNormal,Visual:SnacksTerminalVisual,CursorLine:SnacksTerminalCursorLine"
    end
  end,
})

-- winhighlight is window-local, so the light terminal colors stay on a window after it switches to
-- a normal buffer (:e in the only window, or a split that copies the terminal window's options).
-- Keep them in sync with the buffer the window shows; other winhighlight entries are left alone.
local TERM_HL = {
  "Normal:SnacksTerminalNormal",
  "NormalFloat:SnacksTerminalNormal",
  "Visual:SnacksTerminalVisual",
  "CursorLine:SnacksTerminalCursorLine",
}
-- Checked for every window of the tab page, one tick later: a file can be opened into the terminal
-- window from another window (a picker), and snacks then moves it out with :sbuffer into a new
-- window that copies the terminal window's options, so the current window is not always the one.
local function sync_term_hl()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    local whl = vim.wo[win].winhighlight
    local parts = vim.tbl_filter(function(p)
      return p ~= "" and not vim.tbl_contains(TERM_HL, p)
    end, vim.split(whl, ","))
    if vim.bo[buf].buftype == "terminal" then
      vim.list_extend(parts, TERM_HL)
    end
    local new = table.concat(parts, ",")
    if new ~= whl then
      vim.wo[win].winhighlight = new
    end
  end
end

vim.api.nvim_create_autocmd({ "BufWinEnter", "WinEnter", "WinNew" }, {
  callback = function()
    vim.schedule(sync_term_hl)
  end,
})

-- Name snacks terminals term://1, term://2, ... after their count (1<C-/>, 2<C-/>) instead of
-- term://<cwd>//<pid>:<shell>. The "://" is needed: Nvim prepends the cwd to any other name, as if
-- it were a file. Names must be unique, so a count already in use (same count, another directory)
-- gets the buffer number appended.
local function buf_by_name(name)
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_get_name(b) == name then
      return b
    end
  end
end

vim.api.nvim_create_autocmd("TermOpen", {
  callback = function(ev)
    local term = vim.b[ev.buf].snacks_terminal
    if not term then
      return
    end
    local old = vim.api.nvim_buf_get_name(ev.buf)
    local name = "term://" .. (term.id or 1)
    local taken = buf_by_name(name)
    if taken and taken ~= ev.buf then
      name = name .. "-" .. ev.buf
    end
    if not pcall(vim.api.nvim_buf_set_name, ev.buf, name) then
      return
    end
    -- renaming keeps the old name in a new, empty, unlisted buffer; drop it
    local stale = buf_by_name(old)
    if stale and stale ~= ev.buf then
      pcall(vim.api.nvim_buf_delete, stale, { force = true })
    end
  end,
})

-- Remember the last command run in each terminal (for the ,tt picker). oh-my-zsh sets the title
-- to the command line before it runs (OSC 2 "cmd", then OSC 1 "first word") and back to
-- "user@host:dir" at the prompt, so b:term_title loses it. Take an OSC 2 that is followed by an
-- OSC 1 and is not the prompt title; a program's own title (pi) comes without OSC 1.
vim.api.nvim_create_autocmd("TermRequest", {
  callback = function(ev)
    local seq = ev.data.sequence or ""
    local title = seq:match("^\27%]2;(.*)")
    if title then
      vim.b[ev.buf].term_pending_cmd = title
    elseif seq:match("^\27%]1;") then
      local cmd = vim.b[ev.buf].term_pending_cmd
      if cmd and not cmd:find("^" .. vim.pesc(vim.env.USER or "") .. "@") then
        vim.b[ev.buf].term_last_cmd = cmd
      end
      vim.b[ev.buf].term_pending_cmd = nil
    end
  end,
})

-- zsh vi-mode colors the cursor with OSC 12. Nvim's terminal does not apply it itself, so map it to
-- TermCursor, the highlight 'guicursor' uses in terminal mode. "default" restores the colorscheme value.
local term_cursor_default
vim.api.nvim_create_autocmd("TermRequest", {
  callback = function(ev)
    local seq = ev.data.sequence
    local color = seq:match("^\27%]12;(.+)")
    if not color then
      return
    end
    term_cursor_default = term_cursor_default or vim.api.nvim_get_hl(0, { name = "TermCursor" })
    if color == "default" then -- sent by ~/.zshrc instead of OSC 112, which Nvim drops
      vim.api.nvim_set_hl(0, "TermCursor", term_cursor_default)
    else
      vim.api.nvim_set_hl(0, "TermCursor", { bg = color, fg = "#ffffff" })
    end
  end,
})

-- Programs such as pi redraw their whole output when the terminal is resized (zoom, a terminal
-- opened next to it), so the buffer gets longer or shorter and a line number then points at other
-- text. So remember the text at the cursor and find it again afterwards. The anchor is the first
-- line at or below the cursor with some real content (6+ non-blank characters), plus the next two.
-- Last line of a terminal buffer that has text. Below the output a terminal buffer has blank rows,
-- as many as the window is tall, so the buffer end moves when the window height changes (zoom):
-- "distance from the end" must be measured from the last text line, not the buffer end.
local function term_last(buf)
  local n = vim.api.nvim_buf_line_count(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, math.max(0, n - 300), n, false)
  for i = #lines, 1, -1 do
    if lines[i]:find("%S") then
      return n - #lines + i
    end
  end
  return n
end

local function term_anchor(buf, view)
  local lines = vim.api.nvim_buf_get_lines(buf, view.lnum - 1, view.lnum + 20, false)
  for k, line in ipairs(lines) do
    if #line:gsub("%s", "") >= 6 then
      return {
        text = { line, lines[k + 1] or "", lines[k + 2] or "" },
        delta = k - 1, -- anchor line minus cursor line
        row = view.lnum - view.topline, -- cursor row on screen
        col = view.col,
        ratio = view.lnum / vim.api.nvim_buf_line_count(buf),
      }
    end
  end
end

-- cursor line for an anchor in the buffer as it is now. First the exact three lines (height
-- change). After a width change the program wraps its lines differently, so the three lines no
-- longer exist; then match the start of the anchor line, which still starts a screen line. With
-- several matches, take the one nearest the same relative position in the buffer.
local function find_anchor(buf, a)
  local all = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local want = a.ratio * #all
  local function nearest(match)
    local best, dist
    for i = 1, #all do
      if match(i) then
        local d = math.abs(i - a.delta - want)
        if not dist or d < dist then
          best, dist = i - a.delta, d
        end
      end
    end
    return best
  end
  local prefix = a.text[1]:sub(1, 30)
  -- the anchor line can itself be the 2nd part of a wrapped line; then look for pieces of its text
  -- anywhere in a line (start, middle, end, 16 characters each; one of them is not cut by the wrap)
  local body = vim.trim(a.text[1])
  local mid = math.floor(#body / 2)
  local pieces = #body <= 16 and { body } or { body:sub(1, 16), body:sub(mid - 7, mid + 8), body:sub(-16) }
  return nearest(function(i)
    return all[i] == a.text[1] and (all[i + 1] or "") == a.text[2] and (all[i + 2] or "") == a.text[3]
  end) or nearest(function(i)
    return all[i]:sub(1, #prefix) == prefix
  end) or nearest(function(i)
    for _, piece in ipairs(pieces) do
      if all[i]:find(piece, 1, true) then
        return true
      end
    end
  end)
end

-- Put a terminal window back where you were reading (st = view, at_bottom, view_last, anchor):
--   end of output on screen -> keep it at the bottom, cursor the same distance above the end
--   else                    -> the anchor text, at the same row on screen
-- Nvim scrolls the window again when the resized terminal is redrawn, and that can come late (a busy
-- TUI such as pi repaints only after it gets the resize). So hold the view for one second, and stop
-- at the first key pressed in that window, so this never fights your own movement.
local holds = {} -- window -> { stop = fn, cancelled = bool } of the hold running in it

local function hold_view(win, buf, st)
  if holds[win] then
    holds[win].stop() -- a newer one replaces it
  end
  local view = st.view
  vim.w[win].term_holding = true
  local function apply()
    vim.api.nvim_win_call(win, function()
      local target = view
      local height = vim.api.nvim_win_get_height(win)
      if st.at_bottom then
        local now_last = term_last(buf)
        local lnum = math.max(1, now_last - (st.view_last - view.lnum))
        target = { lnum = lnum, col = view.col, topline = math.max(1, math.min(now_last - height + 1, lnum)) }
      elseif st.anchor then
        local lnum = find_anchor(buf, st.anchor) or view.lnum
        local row = st.anchor.row < height and st.anchor.row or math.floor(height / 2)
        target = { lnum = lnum, col = st.anchor.col, topline = math.max(1, lnum - row) }
      end
      local now = vim.fn.winsaveview()
      if now.lnum ~= target.lnum or now.topline ~= target.topline then
        vim.fn.winrestview(target)
      end
    end)
  end
  local timer = assert(vim.uv.new_timer())
  local ns ---@type integer?
  local hold = { cancelled = false }
  -- runs once; a timer tick queued before a newer hold replaced this one can call it again, and that
  -- must not clear the newer hold
  local function stop()
    if hold.stopped then
      return
    end
    hold.stopped = true
    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end
    if ns then
      vim.on_key(nil, ns)
      ns = nil
    end
    if holds[win] == hold then
      holds[win] = nil
      if vim.api.nvim_win_is_valid(win) then
        vim.w[win].term_holding = nil
      end
    end
  end
  hold.stop = stop
  holds[win] = hold
  -- only keys you type count (not keys run by :normal or a mapping), and on_key also reports the
  -- key that caused this (the o of ,to), so ignore the first 150 ms
  local started = vim.uv.now()
  ns = vim.on_key(function(_, typed)
    if not typed or typed == "" or vim.uv.now() - started < 150 then
      return
    end
    hold.cancelled = true -- at once: the stop below only runs later
    vim.schedule(function()
      if vim.api.nvim_get_current_win() == win then
        stop()
      end
    end)
  end)
  local ticks = 0
  timer:start(
    0,
    50,
    vim.schedule_wrap(function()
      ticks = ticks + 1
      if ticks > 20 or timer:is_closing() or not vim.api.nvim_win_is_valid(win) or vim.api.nvim_win_get_buf(win) ~= buf then
        return stop()
      end
      apply()
    end)
  )
end

-- A terminal window only follows new output when its cursor is on the last buffer line. The terminal
-- cursor is usually higher (blank rows below the prompt), so leaving from terminal mode froze the view.
-- Leaving from terminal mode now parks the cursor on the last line; leaving from terminal Normal
-- mode keeps your position, so you can read scrollback in another window.
-- The mode is also remembered, so coming back restores it (see WinEnter below).
-- Snacks sometimes makes a terminal window current without autocmds for a moment (to stack a new
-- terminal next to it) and then leaves it, which still fires WinLeave. Only a window that was
-- really entered (WinEnter fired) counts, or such a visit from a text window, in Normal mode,
-- would record "left in Normal mode" for a terminal you left in terminal mode.
vim.api.nvim_create_autocmd("WinEnter", {
  callback = function()
    vim.w.term_entered = true
  end,
})

vim.api.nvim_create_autocmd("WinLeave", {
  callback = function()
    if vim.bo.buftype ~= "terminal" or not vim.w.term_entered then
      return
    end
    vim.w.term_entered = nil
    local terminal_mode = vim.fn.mode() == "t"
    vim.b.term_left_normal = not terminal_mode
    if terminal_mode then
      vim.api.nvim_win_set_cursor(0, { vim.api.nvim_buf_line_count(0), 0 })
    else
      -- hiding the terminal (<C-/>) closes its window, and showing it opens a new one with a fresh
      -- view, so remember where you were reading
      local view = vim.fn.winsaveview()
      vim.b.term_view = view
      vim.b.term_view_last = term_last(0)
      vim.b.term_at_bottom = view.topline + vim.api.nvim_win_get_height(0) - 1 >= vim.b.term_view_last
      vim.b.term_anchor = term_anchor(0, view)
    end
  end,
})

-- mini.animate (LazyVim extra) animates every cursor jump. In terminals the jumps come from
-- terminal mode moving the cursor and from restoring your place, so animating them only shows
-- the cursor travelling across the output.
vim.api.nvim_create_autocmd("TermOpen", {
  callback = function(ev)
    vim.b[ev.buf].minianimate_disable = true
  end,
})

-- Snacks terminal windows:
-- 1. winhighlight is window-local, so zoom (<leader>wm) shows the buffer in a new float with snacks'
--    own colors. Re-apply the light background there.
-- 2. snacks' auto_insert always enters terminal mode on BufEnter, which also jumps the view to the
--    job cursor at the end of the buffer. If you left the terminal in Normal mode (or zoom from
--    Normal mode), go back to Normal mode and to the place you were reading.
-- Scheduled because snacks.win sets its own window options after the window is entered.
vim.api.nvim_create_autocmd("WinEnter", {
  callback = function(ev)
    if not vim.b[ev.buf].snacks_terminal then
      return
    end
    local win = vim.api.nvim_get_current_win()

    -- Zoom opens a float on the same buffer, and WinLeave does not fire for it, so the mode and the
    -- view come from the window we came from. Any other entry uses the mode stored by WinLeave.
    local prev = vim.fn.win_getid(vim.fn.winnr("#"))
    local zoom = prev ~= 0
      and prev ~= win
      and vim.api.nvim_win_is_valid(prev)
      and vim.api.nvim_win_get_buf(prev) == ev.buf
    local want_normal, view, at_bottom, anchor
    local last = term_last(ev.buf)
    -- Back to a window that stayed open, and its text did not move while you were away (no zoom,
    -- resize or redraw in between): the line under the snapshot anchor is still the same text.
    -- Then nothing needs restoring.
    local snap = not zoom and vim.w[win].term_snap
    local same_window = false
    if snap then
      if snap.anchor then
        local lnum = snap.view.lnum + snap.anchor.delta
        same_window = (vim.api.nvim_buf_get_lines(ev.buf, lnum - 1, lnum, false)[1] or "") == snap.anchor.text[1]
      else
        same_window = snap.view_last == last
      end
    end
    local view_last = last -- buffer length when `view` was taken
    -- the end of the buffer was on screen (a TUI such as pi keeps its cursor well above it),
    -- so the window was showing the live output, not scrollback
    local function bottom(v, w)
      return v.topline + vim.api.nvim_win_get_height(w) - 1 >= last
    end
    local zoom_out = zoom and vim.api.nvim_win_get_config(win).relative == "" and vim.w[win].term_snap
    if zoom_out then
      -- zoom out: back in the original window, at its own width again, where the program redraws
      -- the same lines as before zoom in. Its snapshot from before zoom in matches exactly; the
      -- zoomed view does not (other width, other line breaks).
      local st = vim.w[win].term_snap
      want_normal = vim.fn.mode() ~= "t"
      view, at_bottom, view_last, anchor = st.view, st.at_bottom, st.view_last, st.anchor
    elseif zoom then
      -- zoom in: the window we came from still shows the old layout, before the resize
      want_normal = vim.fn.mode() ~= "t"
      view = vim.api.nvim_win_call(prev, vim.fn.winsaveview)
      at_bottom = bottom(view, prev)
      anchor = term_anchor(ev.buf, view)
    elseif same_window then
      -- the text is where it was, but the window's own cursor can have drifted while the buffer
      -- was reflowed (zoom in and out): put back the snapshot view exactly, no text search
      want_normal = vim.b[ev.buf].term_left_normal == true
      view = snap.view
      at_bottom = false
    elseif snap then
      -- the window stayed open but its text moved (zoom out: the program redrew at another width):
      -- find your place from this window's own snapshot. The buffer's view from the last WinLeave
      -- is older, because zoom in does not fire WinLeave.
      want_normal = vim.b[ev.buf].term_left_normal == true
      view, at_bottom, view_last, anchor = snap.view, snap.at_bottom, snap.view_last, snap.anchor
    else
      want_normal = vim.b[ev.buf].term_left_normal == true
      view = vim.b[ev.buf].term_view or vim.fn.winsaveview()
      at_bottom = vim.b[ev.buf].term_at_bottom == true
      view_last = vim.b[ev.buf].term_view_last or last
      anchor = vim.b[ev.buf].term_anchor
    end

    if not want_normal and not zoom then
      vim.cmd("startinsert") -- now, before the screen is drawn with the cursor parked at the end
    elseif want_normal and vim.fn.mode() == "t" then
      -- coming from another terminal in terminal mode: Nvim keeps terminal mode, which would show
      -- the cursor at this job's cursor. Leave it now, before the screen is drawn.
      vim.cmd("stopinsert")
    end

    vim.schedule(function()
      if not vim.api.nvim_win_is_valid(win) then
        return
      end
      -- A new split first shows the current buffer and gets its own buffer after WinEnter: a new
      -- terminal (nothing saved: stays in terminal mode), or one shown again next to another
      -- terminal (restore what was saved when you left it).
      local buf = vim.api.nvim_win_get_buf(win)
      if buf ~= ev.buf then
        local b = vim.b[buf]
        if not b.snacks_terminal or not b.term_view then
          return
        end
        want_normal = b.term_left_normal == true
        view, at_bottom, anchor = b.term_view, b.term_at_bottom == true, b.term_anchor
        view_last = b.term_view_last or term_last(buf)
      end
      vim.wo[win].winhighlight =
        "Normal:SnacksTerminalNormal,NormalFloat:SnacksTerminalNormal,Visual:SnacksTerminalVisual,CursorLine:SnacksTerminalCursorLine"
      if vim.api.nvim_get_current_win() ~= win then
        return
      end
      -- snacks' auto_insert is off (lua/plugins/snacks.lua): enter terminal mode here, and only if
      -- you left it in terminal mode. Left in Normal mode, the window kept its view, so leave it.
      if not want_normal then
        vim.cmd("startinsert")
        return
      end
      if same_window and vim.fn.mode() ~= "t" then
        local now = vim.fn.winsaveview()
        if now.lnum == view.lnum and now.topline == view.topline then
          return -- nothing moved: leave the window alone
        end
      end
      -- terminal mode carried over from the terminal you came from, or the text moved: back to
      -- Normal mode and to your place
      vim.cmd("stopinsert")
      -- stopinsert takes effect on the next loop pass and moves the cursor to the job cursor, so the
      -- view is restored after it
      hold_view(win, buf, { view = view, at_bottom = at_bottom, view_last = view_last, anchor = anchor })
    end)
  end,
})

-- Opening another terminal (or any split) resizes the terminal windows next to it. A resized
-- terminal reflows its lines, and pi redraws everything, so a window you were reading in Normal
-- mode loses its place. The entered window is handled on WinEnter; restore the others here, from
-- the view saved when you last left them. Windows left in terminal mode follow the output anyway.
--
-- The view to restore is a snapshot per window, taken whenever you move or scroll in it in Normal
-- mode (not on a resize). That also covers the current window, e.g. ,to run inside a terminal:
-- hiding the other terminals widens it, and you do not enter it again, so WinEnter does not run.
local function term_snapshot(win)
  local buf = vim.api.nvim_win_get_buf(win)
  local view = vim.api.nvim_win_call(win, vim.fn.winsaveview)
  local last = term_last(buf)
  return {
    view = view,
    view_last = last,
    at_bottom = view.topline + vim.api.nvim_win_get_height(win) - 1 >= last,
    anchor = term_anchor(buf, view),
  }
end

-- a window to track: a terminal in Normal mode (the current one) or left in Normal mode (others)
local function term_reading(win)
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].buftype ~= "terminal" then
    return false
  end
  if win == vim.api.nvim_get_current_win() then
    return vim.fn.mode() ~= "t"
  end
  return vim.b[buf].term_left_normal == true
end

vim.api.nvim_create_autocmd({ "CursorMoved", "WinLeave" }, {
  callback = function()
    local win = vim.api.nvim_get_current_win()
    if vim.bo.buftype == "terminal" and vim.fn.mode() ~= "t" then
      vim.w[win].term_snap = term_snapshot(win)
    end
  end,
})

vim.api.nvim_create_autocmd("WinScrolled", {
  callback = function()
    for id, delta in pairs(vim.v.event) do
      local win = tonumber(id)
      if win and vim.api.nvim_win_is_valid(win) and delta.width == 0 and delta.height == 0 -- a scroll, not a resize
        and not vim.w[win].term_holding and term_reading(win)
        -- not a window hidden behind zoom of the same buffer: the redraw while zoomed scrolls it,
        -- and its snapshot from before zoom in is what zoom out restores
        and not (win ~= vim.api.nvim_get_current_win()
          and vim.api.nvim_win_get_buf(win) == vim.api.nvim_get_current_buf()) then
        vim.w[win].term_snap = term_snapshot(win)
      end
    end
  end,
})

vim.api.nvim_create_autocmd("WinResized", {
  callback = function()
    for _, win in ipairs(vim.v.event.windows or {}) do
      -- a hold still running (e.g. from WinEnter, terminal shown again) knows better than this
      -- window's snapshot, unless you cancelled it by typing (e.g. ,to after moving around)
      local running = holds[win] and not holds[win].cancelled
      if vim.api.nvim_win_is_valid(win) and not running and term_reading(win) then
        local buf = vim.api.nvim_win_get_buf(win)
        local b = vim.b[buf]
        -- a new window (terminal shown again) has no snapshot yet: use the one saved on WinLeave
        local st = vim.w[win].term_snap
          or (b.term_view and {
            view = b.term_view,
            at_bottom = b.term_at_bottom == true,
            view_last = b.term_view_last or term_last(buf),
            anchor = b.term_anchor,
          })
        if st then
          hold_view(win, buf, st)
        end
      end
    end
  end,
})

-- Session restore (,qs / ,ql / ,qS) loads the saved buffers but keeps the ones already open. Sessions
-- never save terminals, so terminals open before the restore were left over from the old session.
-- Wipe them first. This ends the programs running in them.
vim.api.nvim_create_autocmd("User", {
  pattern = "PersistenceLoadPre",
  callback = function()
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.bo[buf].buftype == "terminal" then
        pcall(vim.api.nvim_buf_delete, buf, { force = true })
      end
    end
  end,
})

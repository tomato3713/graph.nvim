-- lua/graph/float.lua (浮動ウィンドウ) のテスト
local float = require('graph.float')

local eq = MiniTest.expect.equality

--- テスト中に開いた浮動ウィンドウを閉じる
local close_floats = function()
	for _, win in ipairs(vim.api.nvim_list_wins()) do
		if vim.api.nvim_win_get_config(win).relative ~= '' then
			vim.api.nvim_win_close(win, true)
		end
	end
end

local T = MiniTest.new_set({
	hooks = {
		post_case = close_floats,
	},
})

T['open'] = MiniTest.new_set()

T['open']['浮動ウィンドウを開き buf を返す'] = function()
	local wins_before = #vim.api.nvim_list_wins()
	local buf = float.open({ 'line-1', 'line-2' }, ' test title ')
	eq(#vim.api.nvim_list_wins(), wins_before + 1)
	-- カレントウィンドウが浮動ウィンドウ (enter = true)
	local cfg = vim.api.nvim_win_get_config(0)
	eq(cfg.relative, 'editor')
	eq(cfg.border[2], '─') -- single ボーダーの上辺
	eq(cfg.title[1][1], ' test title ')
	eq(vim.api.nvim_buf_get_lines(buf, 0, -1, false), { 'line-1', 'line-2' })
end

T['open']['サイズは端末の 90% に収まる'] = function()
	local saved_lines, saved_cols = vim.o.lines, vim.o.columns
	vim.o.lines = 20
	vim.o.columns = 60
	float.open({ string.rep('x', 200), 'a' }, ' t ')
	local cfg = vim.api.nvim_win_get_config(0)
	eq(cfg.width <= math.floor(60 * 0.9), true)
	eq(cfg.height <= math.floor(20 * 0.9), true)
	vim.o.lines, vim.o.columns = saved_lines, saved_cols
end

T['q'] = MiniTest.new_set()

T['q']['浮動ウィンドウで押すと閉じる'] = function()
	local wins_before = #vim.api.nvim_list_wins()
	float.open({ 'x' }, ' t ')
	eq(#vim.api.nvim_list_wins(), wins_before + 1)
	-- 'm' でバッファローカルマップを適用して即実行する ('n' だけだと remap されない)
	vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('q', true, false, true), 'mx', false)
	eq(#vim.api.nvim_list_wins(), wins_before)
end

T['on_cr'] = MiniTest.new_set()

T['on_cr']['<CR> でカーソル行番号とともに呼ばれる'] = function()
	local got = nil
	float.open({ 'a', 'b' }, ' t ', {
		on_cr = function(lnum)
			got = lnum
		end,
	})
	vim.api.nvim_win_set_cursor(0, { 1, 0 })
	vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<CR>', true, false, true), 'mx', false)
	eq(got, 1)
end

return T

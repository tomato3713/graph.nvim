-- lua/graph/sink.lua (内蔵 sink) のテスト
local graph = require('graph')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set({
	hooks = {
		-- float sink は浮動ウィンドウを開くので、テスト後の掃除をする
		post_case = function()
			for _, win in ipairs(vim.api.nvim_list_wins()) do
				if vim.api.nvim_win_get_config(win).relative ~= '' then
					vim.api.nvim_win_close(win, true)
				end
			end
		end,
	},
})

T['clip'] = MiniTest.new_set()

T['clip']['+ レジスタに入れる'] = function()
	-- クリップボードプロバイダが無い環境 (x11 無しの CI 等) では setreg が機能しない
	vim.fn.setreg('+', 'probe')
	if vim.fn.getreg('+') ~= 'probe' then
		return
	end
	graph.emit('clip', { 'l1', 'l2' }, {})
	eq(vim.fn.getreg('+'), 'l1\nl2')
end

T['file'] = MiniTest.new_set()

T['file']['書き出す'] = function()
	local path = vim.fn.tempname()
	graph.emit('file', { 'a', 'b' }, { file = path })
	eq(vim.fn.readfile(path), { 'a', 'b' })
end

T['file']['path 無しではエラーを通知する'] = function()
	local notified = nil
	local orig = vim.notify
	vim.notify = function(msg)
		notified = msg
	end
	graph.emit('file', { 'x' }, {})
	vim.notify = orig
	eq(tostring(notified):find('PATH', 1, true) ~= nil, true)
end

T['float'] = MiniTest.new_set()

T['float']['浮動ウィンドウを開く'] = function()
	local wins_before = #vim.api.nvim_list_wins()
	graph.emit('float', { 'x' }, { title = ' graph: test ' })
	local wins = vim.api.nvim_list_wins()
	eq(#wins, wins_before + 1)
	local cfg = vim.api.nvim_win_get_config(wins[#wins])
	eq(cfg.relative, 'editor')
end

T['float']['title が無ければ ctx.view から作る'] = function()
	graph.emit('float', { 'x' }, { view = 'mermaid' })
	local cfg = vim.api.nvim_win_get_config(vim.api.nvim_list_wins()[#vim.api.nvim_list_wins()])
	eq(cfg.title[1][1], ' graph: mermaid ')
end

return T

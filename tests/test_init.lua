-- lua/graph/init.lua (view / sink の登録 API) のテスト
local graph = require('graph')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

T['登録'] = MiniTest.new_set()

T['登録']['view は登録して使える'] = function()
	graph.register_view('test-only', function()
		return { 'hello' }
	end)
	eq(vim.list_contains(graph.views(), 'test-only'), true)
	eq(graph.apply('test-only', {})[1], 'hello')
end

T['登録']['同名の登録は上書きされる'] = function()
	graph.register_view('override', function()
		return { 'first' }
	end)
	graph.register_view('override', function()
		return { 'second' }
	end)
	eq(graph.apply('override', {})[1], 'second')
end

T['登録']['同名の sink も上書きされる'] = function()
	local got
	graph.register_sink('capture-1', function(lines)
		got = lines[1]
	end)
	graph.register_sink('capture-1', function(lines)
		got = lines[1] .. '!'
	end)
	graph.emit('capture-1', { 'x' }, {})
	eq(got, 'x!')
end

T['登録']['views と sinks はソート済みで返る'] = function()
	graph.register_view('z-view', function() end)
	graph.register_view('a-view', function() end)
	local views = graph.views()
	local za, az
	for i, name in ipairs(views) do
		if name == 'z-view' then
			za = i
		end
		if name == 'a-view' then
			az = i
		end
	end
	eq(za ~= nil and az ~= nil, true)
	eq(az < za, true)
end

T['apply'] = MiniTest.new_set()

T['apply']['未知の view は一覧付きのエラーになる'] = function()
	local ok, err = pcall(graph.apply, 'nope', {})
	eq(ok, false)
	eq(tostring(err):find('ascii', 1, true) ~= nil, true)
end

T['apply']['view に focus を渡す'] = function()
	local got
	graph.register_view('capture-opts', function(_, opts)
		got = opts
		return {}
	end)
	graph.apply('capture-opts', {}, { focus = 'some-plugin' })
	eq(got.focus, 'some-plugin')
end

T['emit'] = MiniTest.new_set()

T['emit']['未知の sink は一覧付きのエラーになる'] = function()
	local ok, err = pcall(graph.emit, 'nope', { 'x' }, {})
	eq(ok, false)
	eq(tostring(err):find('float', 1, true) ~= nil, true)
end

T['emit']['sink に ctx を渡す'] = function()
	local got
	graph.register_sink('capture-ctx', function(_, ctx)
		got = ctx
	end)
	graph.emit('capture-ctx', { 'x' }, { view = 'dot', focus = 'f', file = 'p', title = 't' })
	eq(got.view, 'dot')
	eq(got.focus, 'f')
	eq(got.file, 'p')
	eq(got.title, 't')
end

T['render'] = MiniTest.new_set({
	hooks = {
		-- render は既定で浮動ウィンドウを開くので、テスト後の掃除をする
		post_case = function()
			for _, win in ipairs(vim.api.nvim_list_wins()) do
				if vim.api.nvim_win_get_config(win).relative ~= '' then
					vim.api.nvim_win_close(win, true)
				end
			end
		end,
	},
})

T['render']['view のエラーを通知して握りつぶす'] = function()
	local notified = nil
	local orig = vim.notify
	vim.notify = function(msg)
		notified = msg
	end
	graph.register_view('broken', function()
		error('boom')
	end)
	graph.render({ view = 'broken', jgf = {} })
	vim.notify = orig
	eq(tostring(notified):find('boom', 1, true) ~= nil, true)
end

T['render']['view と既定 sink (float) をつなげる'] = function()
	local wins_before = #vim.api.nvim_list_wins()
	graph.render({ jgf = { nodes = {}, edges = {} }, view = 'ascii' })
	eq(#vim.api.nvim_list_wins(), wins_before + 1)
end

T['render']['既定の view は ascii になる'] = function()
	local buf = vim.api.nvim_create_buf(false, true)
	local orig_open = vim.api.nvim_open_win
	-- float sink が開いたバッファの内容を捉える
	vim.api.nvim_open_win = function(b, ...)
		buf = b
		return orig_open(b, ...)
	end
	graph.render({ jgf = { nodes = { { id = 'solo' } }, edges = {} }, sink = 'float', title = ' t ' })
	vim.api.nvim_open_win = orig_open
	local content = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n')
	eq(content:find('solo', 1, true) ~= nil, true)
end

T['has_cycle'] = MiniTest.new_set()

T['has_cycle']['JGF から循環を判定する'] = function()
	local cyclic = {
		nodes = { { id = 'a' }, { id = 'b' } },
		edges = { { source = 'a', target = 'b' }, { source = 'b', target = 'a' } },
	}
	eq(graph.has_cycle(cyclic), true)
	local chain = {
		nodes = { { id = 'a' }, { id = 'b' } },
		edges = { { source = 'a', target = 'b' } },
	}
	eq(graph.has_cycle(chain), false)
end

return T

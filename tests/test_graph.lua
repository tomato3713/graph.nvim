-- graph.nvim のテスト
-- 実行: graph.nvim/ で `make test`
local graph = require('graph')
local layout = require('graph.layout')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

-- ---- layout (JGF → 隣接索引) ----
T['layout'] = MiniTest.new_set()

T['layout']['index は既知ノード間の辺だけを採用する'] = function()
	local jgf = {
		nodes = { { id = 'b' }, { id = 'a' } },
		edges = {
			{ source = 'a', target = 'b' },
			{ source = 'a', target = 'ghost' }, -- 未登録ノードへの辺
			{ source = 'a', target = 'a' }, -- 自己ループ
		},
	}
	local index = layout.index(jgf)
	eq(index.ids[1], 'a')
	eq(index.ids[2], 'b')
	eq(#index.out.a, 1)
	eq(index.out.a[1], 'b')
	eq(index.inn.b[1], 'a')
end

T['layout']['index は辺の重複を潰しソートする'] = function()
	local jgf = {
		nodes = { { id = 'a' }, { id = 'b' }, { id = 'c' } },
		edges = {
			{ source = 'a', target = 'c' },
			{ source = 'a', target = 'b' },
			{ source = 'a', target = 'b' },
		},
	}
	local index = layout.index(jgf)
	eq(#index.out.a, 2)
	eq(index.out.a[1], 'b')
	eq(index.out.a[2], 'c')
end

T['layout']['has_cycle は循環を検出する'] = function()
	local cyclic = {
		nodes = { { id = 'a' }, { id = 'b' } },
		edges = { { source = 'a', target = 'b' }, { source = 'b', target = 'a' } },
	}
	eq(layout.has_cycle(layout.index(cyclic)), true)
	local chain = {
		nodes = { { id = 'a' }, { id = 'b' }, { id = 'c' } },
		edges = { { source = 'c', target = 'b' } },
	}
	eq(layout.has_cycle(layout.index(chain)), false)
end

T['layout']['cluster は出辺と入辺の双向きに辿る'] = function()
	local jgf = {
		nodes = { { id = 'a' }, { id = 'b' }, { id = 'c' } },
		edges = { { source = 'c', target = 'b' } },
	}
	local index = layout.index(jgf)
	local members = layout.cluster(index, 'c')
	eq(members.c, true)
	eq(members.b, true)
	eq(members.a, nil)
end

-- ---- ascii view ----
T['ascii'] = MiniTest.new_set()

T['ascii']['state 付きノードにマークを付ける'] = function()
	local jgf = {
		nodes = { { id = 'solo', metadata = { state = 'loaded' } } },
		edges = {},
	}
	local joined = table.concat(graph.apply('ascii', jgf), '\n')
	eq(joined:find('│ ● solo', 1, true) ~= nil, true)
end

T['ascii']['state の無いノードはマーク無しで描く'] = function()
	local jgf = { nodes = { { id = 'solo' } }, edges = {} }
	local lines = graph.apply('ascii', jgf)
	local joined = table.concat(lines, '\n')
	eq(joined:find('│ solo', 1, true) ~= nil, true)
	eq(joined:find('●', 1, true) == nil, true)
end

T['ascii']['依存の矢印が子の箱の真上に向く'] = function()
	local jgf = {
		nodes = { { id = 'lib1' }, { id = 'app' } },
		edges = { { source = 'app', target = 'lib1', relation = 'depends' } },
	}
	local lines = graph.apply('ascii', jgf)
	local box_i = 0
	for i, l in ipairs(lines) do
		if l:find('lib1', 1, true) then
			box_i = i
		end
	end
	eq(box_i > 0, true)
	-- lib1 の箱の下: 出口 ┬ → レール │ → 矢頭 ▼ (app の箱の真上)
	eq(lines[box_i + 1]:find('┬', 1, true) ~= nil, true)
	eq(lines[box_i + 2]:find('│', 1, true) ~= nil, true)
	eq(lines[box_i + 3]:find('▼', 1, true) ~= nil, true)
end

T['ascii']['┬ から子の分岐行まで縦のレールが繋がる'] = function()
	local jgf = {
		nodes = { { id = 'lib1' }, { id = 'app' }, { id = 'other' } },
		edges = {
			{ source = 'app', target = 'lib1' },
			{ source = 'other', target = 'lib1' },
		},
	}
	local lines = graph.apply('ascii', jgf)
	local box_i = 0
	for i, l in ipairs(lines) do
		if l:find('lib1', 1, true) then
			box_i = i
		end
	end
	eq(box_i > 0, true)
	-- レールの列 (lib1 の箱の左辺から 3 文字右) は ┬ の下で途切れない
	local rail = function(offset)
		return vim.fn.strcharpart(lines[box_i + offset], 3, 1)
	end
	eq(rail(1), '┬')
	eq(rail(2), '│')
	eq(rail(3), '├')
	-- 1 つ目の子 (app) のサブツリーの横もレールが続く
	eq(rail(5), '│')
	eq(rail(7), '│')
	eq(rail(8), '└')
end

T['ascii']['木は横に並べて高さを抑える'] = function()
	local jgf = {
		nodes = { { id = 'solo-a' }, { id = 'solo-b' } },
		edges = {},
	}
	local lines = graph.apply('ascii', jgf)
	local ya, yb
	for i, l in ipairs(lines) do
		if l:find('solo-a', 1, true) then
			ya = i
		end
		if l:find('solo-b', 1, true) then
			yb = i
		end
	end
	eq(ya ~= nil and yb ~= nil, true)
	-- 独立した 2 つの木は同じ棚 (行帯) に並ぶ
	eq(math.abs(ya - yb) <= 1, true)
end

T['ascii']['focus でクラスタに絞り込める'] = function()
	local jgf = {
		nodes = { { id = 'app' }, { id = 'lib1' }, { id = 'unrelated' } },
		edges = { { source = 'app', target = 'lib1' } },
	}
	local joined = table.concat(graph.apply('ascii', jgf, { focus = 'app' }), '\n')
	eq(joined:find('app', 1, true) ~= nil, true)
	eq(joined:find('lib1', 1, true) ~= nil, true)
	eq(joined:find('unrelated', 1, true) == nil, true)
end

T['ascii']['循環の輪は root 代わりの 1 人から描く'] = function()
	local jgf = {
		nodes = { { id = 'loop-a' }, { id = 'loop-b' } },
		edges = { { source = 'loop-a', target = 'loop-b' }, { source = 'loop-b', target = 'loop-a' } },
	}
	local lines = graph.apply('ascii', jgf, { focus = 'loop-a' })
	local joined = table.concat(lines, '\n')
	eq(joined:find('loop-a', 1, true) ~= nil, true)
	eq(joined:find('loop-b', 1, true) ~= nil, true)
	-- 輪は 1 回りだけ描く (箱は各 1 回、▲ の戻りエッジ行を除いて数える)
	for _, name in ipairs({ 'loop-a', 'loop-b' }) do
		local n = 0
		for _, l in ipairs(lines) do
			if l:find(name, 1, true) and not l:find('▲', 1, true) then
				n = n + 1
			end
		end
		eq(n, 1)
	end
end

T['ascii']['循環の輪は全体グラフでも 1 回だけ描かれる'] = function()
	local jgf = {
		nodes = { { id = 'loop-a' }, { id = 'loop-b' }, { id = 'solo' } },
		edges = { { source = 'loop-a', target = 'loop-b' }, { source = 'loop-b', target = 'loop-a' } },
	}
	local lines = graph.apply('ascii', jgf)
	local joined = table.concat(lines, '\n')
	-- 輪の代表だけが root になり、もう片方は戻りエッジ (▲) で閉じる
	eq(joined:find('▲', 1, true) ~= nil, true)
	for _, name in ipairs({ 'loop-a', 'loop-b' }) do
		local n = 0
		for _, l in ipairs(lines) do
			if l:find(name, 1, true) and not l:find('▲', 1, true) then
				n = n + 1
			end
		end
		eq(n, 1)
	end
end

T['ascii']['循環の戻りエッジは線でターゲットの箱まで接続される'] = function()
	local jgf = {
		nodes = { { id = 'loop-a' }, { id = 'loop-b' } },
		edges = { { source = 'loop-a', target = 'loop-b' }, { source = 'loop-b', target = 'loop-a' } },
	}
	local lines = graph.apply('ascii', jgf, { focus = 'loop-a' })
	-- ▲ はターゲット (loop-a) の箱の下辺に埋め込まれている
	local ar, ac
	for i, l in ipairs(lines) do
		for j = 1, vim.fn.strchars(l) do
			if vim.fn.strcharpart(l, j - 1, 1) == '▲' then
				ar, ac = i, j
			end
		end
	end
	eq(ar ~= nil, true)
	-- 矢頭の下から縦線が下り、横線の角 (┘) に届く
	local hr
	for r = ar + 1, #lines do
		local ch = vim.fn.strcharpart(lines[r], ac - 1, 1)
		if ch == '┘' then
			hr = r
			break
		elseif ch ~= '│' then
			break
		end
	end
	eq(hr ~= nil, true)
	-- 横線を右に辿ると rail 側の角 (┘) があり、その上は相手の rail (│)
	local hc
	for c = ac + 1, vim.fn.strchars(lines[hr]) do
		local ch = vim.fn.strcharpart(lines[hr], c - 1, 1)
		if ch == '┘' then
			hc = c
			break
		elseif ch ~= '─' then
			break
		end
	end
	eq(hc ~= nil, true)
	eq(vim.fn.strcharpart(lines[hr - 1], hc - 1, 1), '│')
end

T['ascii']['経路が塞がれている参照はラベルになる'] = function()
	-- lib → app1 → app2 の順に描かれ、app2 からの戻り (app1 へ) は
	-- lib の分岐横線と経路が衝突するため線で接続できずラベルになる
	local jgf = {
		nodes = { { id = 'lib' }, { id = 'app1' }, { id = 'app2' } },
		edges = {
			{ source = 'app1', target = 'lib' },
			{ source = 'app2', target = 'lib' },
			{ source = 'app1', target = 'app2' },
		},
	}
	local joined = table.concat(graph.apply('ascii', jgf), '\n')
	eq(joined:find('──▲ app1', 1, true) ~= nil, true)
end

T['ascii']['ビューポートに収まらないときは行間を詰める'] = function()
	local jgf = {
		nodes = { { id = 'solo-a' }, { id = 'solo-b' }, { id = 'solo-c' }, { id = 'solo-d' } },
		edges = {},
	}
	-- lines が小さいと高さの予算を超えるので、棚間の空行が詰められる
	local saved_lines, saved_cols = vim.o.lines, vim.o.columns
	vim.o.lines = 13
	vim.o.columns = 40 -- 1 棚 2 木 × 2 棚。ゆとりありなら 7 行で予算 (6) を超える
	local lines = graph.apply('ascii', jgf)
	vim.o.lines, vim.o.columns = saved_lines, saved_cols
	local ya, yd
	for i, l in ipairs(lines) do
		if l:find('solo-a', 1, true) then
			ya = i
		end
		if l:find('solo-d', 1, true) then
			yd = i
		end
	end
	eq(ya ~= nil and yd ~= nil, true)
	-- 詰め描画: 3 行の棚が 2 つ、棚間の空行なし (ゆとりありなら 7 行)
	eq(#lines, 6)
	eq(yd - ya, 3)
end

-- ---- dot view ----
T['dot'] = MiniTest.new_set()

T['dot']['依存が上に来て lazy-source を破線にする'] = function()
	local jgf = {
		label = 'test',
		nodes = { { id = 'fs' }, { id = 'vsnip', metadata = { state = 'lazy' } } },
		edges = { { source = 'vsnip', target = 'fs', relation = 'lazy-source' } },
	}
	local joined = table.concat(graph.apply('dot', jgf), '\n')
	eq(joined:find('digraph "test"', 1, true) ~= nil, true)
	eq(joined:find('rankdir = "BT"', 1, true) ~= nil, true)
	eq(joined:find('"vsnip" -> "fs" [style = "dashed"]', 1, true) ~= nil, true)
	eq(joined:find('fillcolor = "#f5f5f5"', 1, true) ~= nil, true)
end

T['dot']['id は引用符で囲まれる'] = function()
	local jgf = { nodes = { { id = 'a.b-c' } }, edges = {} }
	local joined = table.concat(graph.apply('dot', jgf), '\n')
	eq(joined:find('"a.b-c" [label = "a.b-c"];', 1, true) ~= nil, true)
end

-- ---- mermaid view ----
T['mermaid'] = MiniTest.new_set()

T['mermaid']['id をサニタイズして lazy-source を破線にする'] = function()
	local jgf = {
		nodes = { { id = 'a.b', metadata = { state = 'loaded' } }, { id = 'c-d' } },
		edges = { { source = 'a.b', target = 'c-d', relation = 'depends' } },
	}
	local joined = table.concat(graph.apply('mermaid', jgf), '\n')
	eq(joined:find('flowchart BT', 1, true) ~= nil, true)
	eq(joined:find('a_b["a.b"]:::loaded', 1, true) ~= nil, true)
	eq(joined:find('a_b --> c_d', 1, true) ~= nil, true)
	eq(joined:find('classDef loaded', 1, true) ~= nil, true)
end

T['mermaid']['focus でクラスタに絞り込める'] = function()
	local jgf = {
		nodes = { { id = 'app' }, { id = 'lib1' }, { id = 'unrelated' } },
		edges = { { source = 'app', target = 'lib1' } },
	}
	local joined = table.concat(graph.apply('mermaid', jgf, { focus = 'app' }), '\n')
	eq(joined:find('app', 1, true) ~= nil, true)
	eq(joined:find('lib1', 1, true) ~= nil, true)
	eq(joined:find('unrelated', 1, true) == nil, true)
end

-- ---- jgf view ----
T['jgf'] = MiniTest.new_set()

T['jgf']['JSON に round-trip できる'] = function()
	local jgf = { nodes = { { id = 'x', metadata = { state = 'lazy' } } }, edges = {} }
	local lines = graph.apply('jgf', jgf)
	local decoded = vim.json.decode(lines[1])
	eq(decoded.nodes[1].id, 'x')
	eq(decoded.nodes[1].metadata.state, 'lazy')
end

-- ---- 登録 API ----
T['api'] = MiniTest.new_set()

T['api']['view は登録して使える'] = function()
	graph.register_view('test-only', function()
		return { 'hello' }
	end)
	eq(vim.list_contains(graph.views(), 'test-only'), true)
	eq(graph.apply('test-only', {})[1], 'hello')
end

T['api']['同名の登録は上書きされる'] = function()
	graph.register_view('override', function()
		return { 'first' }
	end)
	graph.register_view('override', function()
		return { 'second' }
	end)
	eq(graph.apply('override', {})[1], 'second')
end

T['api']['未知の view は一覧付きのエラーになる'] = function()
	local ok, err = pcall(graph.apply, 'nope', {})
	eq(ok, false)
	eq(tostring(err):find('ascii', 1, true) ~= nil, true)
end

T['api']['未知の sink は一覧付きのエラーになる'] = function()
	local ok, err = pcall(graph.emit, 'nope', { 'x' }, {})
	eq(ok, false)
	eq(tostring(err):find('float', 1, true) ~= nil, true)
end

T['api']['render は view のエラーを通知して握りつぶす'] = function()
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

-- ---- 内蔵 sink ----
T['sinks'] = MiniTest.new_set()

T['sinks']['clip は + レジスタに入れる'] = function()
	-- クリップボードプロバイダが無い環境 (x11 無しの CI 等) では setreg が機能しない
	vim.fn.setreg('+', 'probe')
	if vim.fn.getreg('+') ~= 'probe' then
		return
	end
	graph.emit('clip', { 'l1', 'l2' }, {})
	eq(vim.fn.getreg('+'), 'l1\nl2')
end

T['sinks']['file は書き出す'] = function()
	local path = vim.fn.tempname()
	graph.emit('file', { 'a', 'b' }, { file = path })
	eq(vim.fn.readfile(path), { 'a', 'b' })
end

T['sinks']['file は path 無しではエラーを通知する'] = function()
	local notified = nil
	local orig = vim.notify
	vim.notify = function(msg)
		notified = msg
	end
	graph.emit('file', { 'x' }, {})
	vim.notify = orig
	eq(tostring(notified):find('PATH', 1, true) ~= nil, true)
end

T['sinks']['float は浮動ウィンドウを開く'] = function()
	local wins_before = #vim.api.nvim_list_wins()
	graph.emit('float', { 'x' }, { title = ' graph: test ' })
	local wins = vim.api.nvim_list_wins()
	eq(#wins, wins_before + 1)
	local cfg = vim.api.nvim_win_get_config(wins[#wins])
	eq(cfg.relative, 'editor')
	vim.api.nvim_win_close(wins[#wins], true)
end

return T

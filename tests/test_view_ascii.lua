-- lua/graph/view_ascii.lua のテスト
local graph = require('graph')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

T['マーク'] = MiniTest.new_set()

T['マーク']['3 状態に対応するマークを付ける (●○×)'] = function()
	local jgf = {
		nodes = {
			{ id = 'loaded-1', metadata = { state = 'loaded' } },
			{ id = 'lazy-1', metadata = { state = 'lazy' } },
			{ id = 'error-1', metadata = { state = 'error' } },
		},
		edges = {},
	}
	local joined = table.concat(graph.apply('ascii', jgf), '\n')
	eq(joined:find('● loaded-1', 1, true) ~= nil, true)
	eq(joined:find('○ lazy-1', 1, true) ~= nil, true)
	eq(joined:find('× error-1', 1, true) ~= nil, true)
end

T['マーク']['state 付きノードにマークを付ける'] = function()
	local jgf = {
		nodes = { { id = 'solo', metadata = { state = 'loaded' } } },
		edges = {},
	}
	local joined = table.concat(graph.apply('ascii', jgf), '\n')
	eq(joined:find('│ ● solo', 1, true) ~= nil, true)
end

T['マーク']['state の無いノードはマーク無しで描く'] = function()
	local jgf = { nodes = { { id = 'solo' } }, edges = {} }
	local lines = graph.apply('ascii', jgf)
	local joined = table.concat(lines, '\n')
	eq(joined:find('│ solo', 1, true) ~= nil, true)
	eq(joined:find('●', 1, true) == nil, true)
end

T['箱'] = MiniTest.new_set()

T['箱']['囲み箱は 3 行で幅は名前の長さに揃う'] = function()
	local jgf = { nodes = { { id = 'solo' } }, edges = {} }
	local lines = graph.apply('ascii', jgf)
	-- マーク無し: 幅 = #name + 4
	eq(lines[1], '┌──────┐')
	eq(lines[2], '│ solo │')
	eq(lines[3], '└──────┘')
end

T['箱']['空のグラフは行を返さない'] = function()
	local lines = graph.apply('ascii', { nodes = {}, edges = {} })
	eq(#lines, 0)
end

T['接続'] = MiniTest.new_set()

T['接続']['依存の矢印が子の箱の真上に向く'] = function()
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

T['接続']['┬ から子の分岐行まで縦のレールが繋がる'] = function()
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

T['接続']['複数の子は ├ と └ で分岐する'] = function()
	local jgf = {
		nodes = { { id = 'lib1' }, { id = 'app' }, { id = 'other' } },
		edges = {
			{ source = 'app', target = 'lib1' },
			{ source = 'other', target = 'lib1' },
		},
	}
	local lines = graph.apply('ascii', jgf)
	local branch_rows = {}
	for _, l in ipairs(lines) do
		if l:find('──▼', 1, true) then
			table.insert(branch_rows, l:find('├', 1, true) ~= nil)
		end
	end
	eq(#branch_rows, 2)
end

T['接続']['深い鎖は 1 段ずつインデントして描く'] = function()
	local jgf = {
		nodes = { { id = 'lib' }, { id = 'app' }, { id = 'plugin' } },
		edges = { { source = 'app', target = 'lib' }, { source = 'plugin', target = 'app' } },
	}
	local lines = graph.apply('ascii', jgf)
	local pos = {}
	for name, _ in pairs({ lib = true, app = true, plugin = true }) do
		for _, l in ipairs(lines) do
			if l:find('│ ' .. name, 1, true) then
				pos[name] = l:find('│ ' .. name, 1, true)
			end
		end
	end
	-- 使う側ほど右 (深い) に描かれる
	eq(pos.lib < pos.app, true)
	eq(pos.app < pos.plugin, true)
end

T['棚詰め'] = MiniTest.new_set()

T['棚詰め']['木は横に並べて高さを抑える'] = function()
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

T['棚詰め']['ビューポートに収まらないときは行間を詰める'] = function()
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

T['focus'] = MiniTest.new_set()

T['focus']['クラスタに絞り込める'] = function()
	local jgf = {
		nodes = { { id = 'app' }, { id = 'lib1' }, { id = 'unrelated' } },
		edges = { { source = 'app', target = 'lib1' } },
	}
	local joined = table.concat(graph.apply('ascii', jgf, { focus = 'app' }), '\n')
	eq(joined:find('app', 1, true) ~= nil, true)
	eq(joined:find('lib1', 1, true) ~= nil, true)
	eq(joined:find('unrelated', 1, true) == nil, true)
end

T['focus']['循環の輪は root 代わりの 1 人から描く'] = function()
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

T['循環'] = MiniTest.new_set()

T['循環']['輪は全体グラフでも 1 回だけ描かれる'] = function()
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

T['循環']['独立した 2 つの輪をそれぞれ 1 回ずつ描く'] = function()
	local jgf = {
		nodes = { { id = 'c1-a' }, { id = 'c1-b' }, { id = 'c2-a' }, { id = 'c2-b' } },
		edges = {
			{ source = 'c1-a', target = 'c1-b' },
			{ source = 'c1-b', target = 'c1-a' },
			{ source = 'c2-a', target = 'c2-b' },
			{ source = 'c2-b', target = 'c2-a' },
		},
	}
	local lines = graph.apply('ascii', jgf)
	local arrows = 0
	for _, l in ipairs(lines) do
		for j = 1, vim.fn.strchars(l) do
			if vim.fn.strcharpart(l, j - 1, 1) == '▲' then
				arrows = arrows + 1
			end
		end
	end
	-- 輪ごとに戻りエッジ 1 本 (同じ棚に並ぶと 2 つの ▲ が同じ行になるので文字で数える)
	eq(arrows, 2)
	for _, name in ipairs({ 'c1-a', 'c1-b', 'c2-a', 'c2-b' }) do
		local n = 0
		for _, l in ipairs(lines) do
			if l:find(name, 1, true) and not l:find('▲', 1, true) then
				n = n + 1
			end
		end
		eq(n, 1)
	end
end

T['循環']['戻りエッジは線でターゲットの箱まで接続される'] = function()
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

T['循環']['経路が塞がれている参照はラベルになる'] = function()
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

return T

-- lua/graph/view_dot.lua のテスト
local graph = require('graph')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

T['構造'] = MiniTest.new_set()

T['構造']['依存が上に来て lazy-source を破線にする'] = function()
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

T['構造']['relation の無い辺は実線になる'] = function()
	local jgf = {
		nodes = { { id = 'a' }, { id = 'b' } },
		edges = { { source = 'a', target = 'b' } },
	}
	local joined = table.concat(graph.apply('dot', jgf), '\n')
	eq(joined:find('"a" -> "b";', 1, true) ~= nil, true)
	eq(joined:find('dashed', 1, true) == nil, true)
end

T['構造']['label の無いグラフは "graph" になる'] = function()
	local joined = table.concat(graph.apply('dot', { nodes = {}, edges = {} }), '\n')
	eq(joined:find('digraph "graph"', 1, true) ~= nil, true)
end

T['ノード'] = MiniTest.new_set()

T['ノード']['id は引用符で囲まれる'] = function()
	local jgf = { nodes = { { id = 'a.b-c' } }, edges = {} }
	local joined = table.concat(graph.apply('dot', jgf), '\n')
	eq(joined:find('"a.b-c" [label = "a.b-c"];', 1, true) ~= nil, true)
end

T['ノード']['state の無いノードは色属性を持たない'] = function()
	local jgf = { nodes = { { id = 'plain' } }, edges = {} }
	local joined = table.concat(graph.apply('dot', jgf), '\n')
	eq(joined:find('"plain" [label = "plain"];', 1, true) ~= nil, true)
	eq(joined:find('fillcolor', 1, true) == nil, true)
end

T['ノード']['label が id と異なれば label を使う'] = function()
	local jgf = { nodes = { { id = 'x', label = 'my x' } }, edges = {} }
	local joined = table.concat(graph.apply('dot', jgf), '\n')
	eq(joined:find('"x" [label = "my x"];', 1, true) ~= nil, true)
end

T['ノード']['引用符とバックスラッシュをエスケープする'] = function()
	local jgf = { nodes = { { id = 'q"b\\c' } }, edges = {} }
	local joined = table.concat(graph.apply('dot', jgf), '\n')
	-- 出力: "q\"b\\c" [label = "q\"b\\c"];
	eq(joined:find('"q\\"b\\\\c"', 1, true) ~= nil, true)
end

T['focus'] = MiniTest.new_set()

T['focus']['クラスタに絞り込める'] = function()
	local jgf = {
		nodes = { { id = 'app' }, { id = 'lib1' }, { id = 'unrelated' } },
		edges = { { source = 'app', target = 'lib1' } },
	}
	local joined = table.concat(graph.apply('dot', jgf, { focus = 'app' }), '\n')
	eq(joined:find('"app"', 1, true) ~= nil, true)
	eq(joined:find('"lib1"', 1, true) ~= nil, true)
	eq(joined:find('unrelated', 1, true) == nil, true)
end

return T

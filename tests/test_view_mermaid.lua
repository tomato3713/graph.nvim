-- lua/graph/view_mermaid.lua のテスト
local graph = require('graph')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

T['辺'] = MiniTest.new_set()

T['辺']['lazy-source を破線にする'] = function()
	local jgf = {
		nodes = { { id = 'fs' }, { id = 'vsnip' } },
		edges = { { source = 'vsnip', target = 'fs', relation = 'lazy-source' } },
	}
	local joined = table.concat(graph.apply('mermaid', jgf), '\n')
	eq(joined:find('vsnip -.-> fs', 1, true) ~= nil, true)
end

T['辺']['relation の無い辺は実線になる'] = function()
	local jgf = {
		nodes = { { id = 'a' }, { id = 'b' } },
		edges = { { source = 'a', target = 'b' } },
	}
	local joined = table.concat(graph.apply('mermaid', jgf), '\n')
	eq(joined:find('a --> b', 1, true) ~= nil, true)
	eq(joined:find('-.->', 1, true) == nil, true)
end

T['ノード'] = MiniTest.new_set()

T['ノード']['id をサニタイズする'] = function()
	local jgf = {
		nodes = { { id = 'a.b', metadata = { state = 'loaded' } }, { id = 'c-d' } },
		edges = { { source = 'a.b', target = 'c-d', relation = 'depends' } },
	}
	local joined = table.concat(graph.apply('mermaid', jgf), '\n')
	eq(joined:find('flowchart BT', 1, true) ~= nil, true)
	eq(joined:find('a_b["a.b"]:::loaded', 1, true) ~= nil, true)
	eq(joined:find('a_b --> c_d', 1, true) ~= nil, true)
end

T['ノード']['id 衝突時は枝番を付ける'] = function()
	local jgf = {
		nodes = { { id = 'a-b' }, { id = 'a_b' } },
		edges = {},
	}
	local joined = table.concat(graph.apply('mermaid', jgf), '\n')
	-- 両方 a_b に正規化されるが、id は重複しない
	eq(joined:find('a_b["a-b"]', 1, true) ~= nil, true)
	eq(joined:find('a_b_2["a_b"]', 1, true) ~= nil, true)
end

T['ノード']['label の引用符は置き換えられる'] = function()
	local jgf = { nodes = { { id = 'x', label = 'say "hi"' } }, edges = {} }
	local joined = table.concat(graph.apply('mermaid', jgf), '\n')
	eq(joined:find('x["say \'hi\'"]', 1, true) ~= nil, true)
end

T['ノード']['state の無いノードに class を付けない'] = function()
	local jgf = { nodes = { { id = 'plain' } }, edges = {} }
	local lines = graph.apply('mermaid', jgf)
	local node_line = lines[2] -- 1 行目は flowchart BT
	eq(node_line:find(':::', 1, true) == nil, true)
end

T['class'] = MiniTest.new_set()

T['class']['3 状態の classDef を出力する'] = function()
	local joined = table.concat(graph.apply('mermaid', { nodes = {}, edges = {} }), '\n')
	eq(joined:find('classDef loaded', 1, true) ~= nil, true)
	eq(joined:find('classDef lazy', 1, true) ~= nil, true)
	eq(joined:find('classDef error', 1, true) ~= nil, true)
end

T['focus'] = MiniTest.new_set()

T['focus']['クラスタに絞り込める'] = function()
	local jgf = {
		nodes = { { id = 'app' }, { id = 'lib1' }, { id = 'unrelated' } },
		edges = { { source = 'app', target = 'lib1' } },
	}
	local joined = table.concat(graph.apply('mermaid', jgf, { focus = 'app' }), '\n')
	eq(joined:find('app', 1, true) ~= nil, true)
	eq(joined:find('lib1', 1, true) ~= nil, true)
	eq(joined:find('unrelated', 1, true) == nil, true)
end

return T

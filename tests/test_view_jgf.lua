-- lua/graph/view_jgf.lua のテスト
local graph = require('graph')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

T['round-trip'] = MiniTest.new_set()

T['round-trip']['ノードの metadata を保持する'] = function()
	local jgf = { nodes = { { id = 'x', metadata = { state = 'lazy' } } }, edges = {} }
	local lines = graph.apply('jgf', jgf)
	local decoded = vim.json.decode(lines[1])
	eq(decoded.nodes[1].id, 'x')
	eq(decoded.nodes[1].metadata.state, 'lazy')
end

T['round-trip']['辺を保持する'] = function()
	local jgf = {
		nodes = { { id = 'a' }, { id = 'b' } },
		edges = { { source = 'a', target = 'b', relation = 'lazy-source' } },
	}
	local lines = graph.apply('jgf', jgf)
	local decoded = vim.json.decode(lines[1])
	eq(#decoded.edges, 1)
	eq(decoded.edges[1].source, 'a')
	eq(decoded.edges[1].target, 'b')
	eq(decoded.edges[1].relation, 'lazy-source')
end

T['round-trip']['空のグラフを変換できる'] = function()
	local lines = graph.apply('jgf', { nodes = {}, edges = {} })
	local decoded = vim.json.decode(lines[1])
	eq(#decoded.nodes, 0)
	eq(#decoded.edges, 0)
end

T['出力形式'] = MiniTest.new_set()

T['出力形式']['単一行の JSON になる'] = function()
	local jgf = {
		nodes = { { id = 'a' }, { id = 'b' } },
		edges = { { source = 'a', target = 'b' } },
	}
	local lines = graph.apply('jgf', jgf)
	eq(#lines, 1)
	eq(lines[1]:find('\n', 1, true) == nil, true)
end

return T

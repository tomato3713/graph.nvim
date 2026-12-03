-- lua/graph/layout.lua のテスト
local layout = require('graph.layout')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

T['index'] = MiniTest.new_set()

T['index']['空のグラフから空の索引を作る'] = function()
	local index = layout.index({ nodes = {}, edges = {} })
	eq(#index.ids, 0)
	eq(#index.out, 0)
	eq(#index.inn, 0)
end

T['index']['id の無いノードをスキップする'] = function()
	local index = layout.index({ nodes = { {}, { id = 'a' } }, edges = {} })
	eq(#index.ids, 1)
	eq(index.ids[1], 'a')
end

T['index']['既知ノード間の辺だけを採用する'] = function()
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

T['index']['辺の重複を潰しソートする'] = function()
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
	eq(#index.inn.c, 1)
	eq(index.inn.b[1], 'a')
end

T['index']['自己ループは棄却される'] = function()
	local index = layout.index({ nodes = { { id = 'a' } }, edges = { { source = 'a', target = 'a' } } })
	eq(#index.out.a, 0)
end

T['index']['双方向の索引を作る (出辺と入辺が対応する)'] = function()
	local jgf = {
		nodes = { { id = 'a' }, { id = 'b' } },
		edges = { { source = 'a', target = 'b' } },
	}
	local index = layout.index(jgf)
	eq(index.out.a[1], 'b')
	eq(index.inn.b[1], 'a')
	eq(#index.out.b, 0)
	eq(#index.inn.a, 0)
end

T['has_cycle'] = MiniTest.new_set()

T['has_cycle']['2 ノードの循環を検出する'] = function()
	local cyclic = {
		nodes = { { id = 'a' }, { id = 'b' } },
		edges = { { source = 'a', target = 'b' }, { source = 'b', target = 'a' } },
	}
	eq(layout.has_cycle(layout.index(cyclic)), true)
end

T['has_cycle']['3 ノードの循環を検出する'] = function()
	local cyclic = {
		nodes = { { id = 'a' }, { id = 'b' }, { id = 'c' } },
		edges = { { source = 'a', target = 'b' }, { source = 'b', target = 'c' }, { source = 'c', target = 'a' } },
	}
	eq(layout.has_cycle(layout.index(cyclic)), true)
end

T['has_cycle']['非連結な循環を検出する'] = function()
	local jgf = {
		nodes = { { id = 'x' }, { id = 'y' }, { id = 'p' }, { id = 'q' } },
		edges = {
			{ source = 'x', target = 'y' }, -- 非循環の成分
			{ source = 'p', target = 'q' },
			{ source = 'q', target = 'p' }, -- 循環の成分
		},
	}
	eq(layout.has_cycle(layout.index(jgf)), true)
end

T['has_cycle']['diamond は循環とみなさない'] = function()
	local diamond = {
		nodes = { { id = 'a' }, { id = 'b' }, { id = 'c' }, { id = 'd' } },
		edges = {
			{ source = 'a', target = 'b' },
			{ source = 'a', target = 'c' },
			{ source = 'b', target = 'd' },
			{ source = 'c', target = 'd' },
		},
	}
	eq(layout.has_cycle(layout.index(diamond)), false)
end

T['has_cycle']['鎖は循環とみなさない'] = function()
	local chain = {
		nodes = { { id = 'a' }, { id = 'b' }, { id = 'c' } },
		edges = { { source = 'c', target = 'b' }, { source = 'b', target = 'a' } },
	}
	eq(layout.has_cycle(layout.index(chain)), false)
end

T['cluster'] = MiniTest.new_set()

T['cluster']['出辺と入辺の双向きに辿る'] = function()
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

T['cluster']['循環の輪を含む'] = function()
	local jgf = {
		nodes = { { id = 'a' }, { id = 'b' } },
		edges = { { source = 'a', target = 'b' }, { source = 'b', target = 'a' } },
	}
	local index = layout.index(jgf)
	local members = layout.cluster(index, 'a')
	eq(members.a, true)
	eq(members.b, true)
end

T['cluster']['深い鎖を transitive に辿る'] = function()
	local jgf = {
		nodes = { { id = 'a' }, { id = 'b' }, { id = 'c' }, { id = 'z' } },
		edges = { { source = 'c', target = 'b' }, { source = 'b', target = 'a' } },
	}
	local index = layout.index(jgf)
	local members = layout.cluster(index, 'c')
	eq(members.c, true)
	eq(members.b, true)
	eq(members.a, true)
	eq(members.z, nil)
end

T['cluster']['辺の無いノードは自分だけ'] = function()
	local index = layout.index({ nodes = { { id = 'a' } }, edges = {} })
	local members = layout.cluster(index, 'a')
	eq(members.a, true)
end

return T

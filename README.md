# graph.nvim

JSON Graph Format (JGF) のグラフを Neovim で描く。

- **ASCII** — 依存関係を囲み箱 (`┌─┐││└─┘`) のツリーで表示。木を高い順に棚詰めして端末の幅に収める
- **DOT / Mermaid** — graphviz や GitHub (Mermaid は README・PR でネイティブ描画) へ出力
- **view / sink は登録制** — 内蔵の実装もユーザー定義も同じ API で登録し、自由に組み合わせられる

## 使い方

```lua
local graph = require('graph')

local jgf = {
	directed = true,
	multigraph = false,
	label = 'my-deps',
	nodes = {
		{ id = 'app', metadata = { state = 'lazy' } },
		{ id = 'lib' },
	},
	edges = {
		{ source = 'app', target = 'lib', relation = 'depends' },
	},
}

-- ASCII の箱ツリーを浮動ウィンドウで開く
graph.render({ jgf = jgf })

-- Mermaid でクリップボードへ (GitHub の README や PR に貼れる)
graph.render({ jgf = jgf, view = 'mermaid', sink = 'clip' })

-- graphviz 用の DOT をファイルに保存
graph.render({ jgf = jgf, view = 'dot', sink = 'file', file = 'deps.dot' })

-- view だけを実行して行配列を受け取る
local lines = graph.apply('ascii', jgf, { focus = 'lib' })
```

## 入力契約: JSON Graph Format

view が受け取るのは JGF v2 の graph オブジェクト (`{ directed, multigraph, label, nodes, edges }`)。
辺は `source` (使う側) → `target` (依存される側) の向きで持ち、既知ノード間の辺だけが採用される。

JGF の metadata / relation には次の規約 (プロファイル) を使う:

| 場所 | 値 | 意味 |
|---|---|---|
| `node.metadata.state` | `'loaded' \| 'lazy' \| 'error'` | ASCII のマーク (●○×) と出力の色。無ければマーク無しで描く |
| `edge.relation` | `'depends'` | 実線 (通常の依存) |
| `edge.relation` | `'lazy-source'` | 破線 (遅延読み込みのきっかけ) |

## API

| 関数 | 説明 |
|---|---|
| `register_view(name, fn)` | view を登録。`fn(jgf, opts) → string[]` の純関数。同名は上書き |
| `register_sink(name, fn)` | sink を登録。`fn(lines, ctx)`。ctx = `{ view, focus?, file?, title? }` |
| `apply(name, jgf, opts)` | view を実行して行配列を受け取る |
| `emit(name, lines, ctx)` | sink を実行する |
| `render(opts)` | `{ jgf, view?, sink?, focus?, file?, title? }` で view → sink。エラーは通知して握りつぶす |
| `views()` / `sinks()` | 登録名の一覧 |
| `has_cycle(jgf)` | 循環の有無 |

内蔵: view は `ascii` / `dot` / `mermaid` / `jgf`、sink は `float` / `clip` / `file`。
内蔵の元実装は `graph.view_*` モジュールから参照できる。

## 開発

```sh
make test
make lint
```

mini.test によるテスト (ネットワークなしで動く。初回だけ mini.nvim を clone する)。
Lint は luacheck (`.luacheckrc` 設定)。警告の無視 (`--luacheck: ignore` など) は禁止。CI で test と併せて走る。

## License

MIT

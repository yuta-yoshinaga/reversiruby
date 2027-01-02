# ReversiRuby

[![CI](https://github.com/yuta-yoshinaga/reversiruby/actions/workflows/ci.yml/badge.svg?branch=develop)](https://github.com/yuta-yoshinaga/reversiruby/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/yuta-yoshinaga/reversiruby)](https://github.com/yuta-yoshinaga/reversiruby/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

ブラウザで遊べるリバーシです。ルールの判定と CPU の思考は、Ruby on Rails のサーバーが行います。

**[遊んでみる](https://reversiruby.onrender.com/)**（しばらくアクセスがないとサーバーが止まるため、最初の表示に時間がかかることがあります）

<img src="docs/images/board.png" alt="対局中の画面" width="480">

## できること

- CPU との対戦（弱い・普通・やや強い・強い、先手か後手を選択）と、1 台での二人対戦
- 6×6 から 16×16 までの盤
- 置ける場所と、裏返せる石の数の表示（アシストモード）
- キーボードでの操作。盤の上では矢印キーで動き、Enter で石を置きます
- ゲームの速さと、終了時のアニメーションの切り替え
- 待ったと、棋譜の一覧
- CPU の強さごとの戦績（ブラウザに保存。待ったを使った対局は数えません）
- 石、マス、枠線の色と、17 種類のテーマの変更

設定はブラウザに保存されます。色、テーマ、アシスト、ゲームの速さ、終了アニメーションは、対局を続けたまま変えられます。ほかの設定を変えると、新しい対局が始まります（対局中なら、先に確認します）。ページを再読み込みしても、同じブラウザなら対局を続けられます。サーバーが再起動したあとも続きます。

## 動かし方

Docker が必要です。Ruby を入れる必要はありません。

```sh
git clone https://github.com/yuta-yoshinaga/reversiruby.git
cd reversiruby
scripts/run.sh
```

<http://localhost:3000/> を開きます。初回はイメージを作るため、数分かかることがあります。

本番と同じイメージで動かすときは、次のようにします。

```sh
docker build -t reversiruby .
docker run --rm -p 3000:3000 reversiruby
```

## 仕組み

クラスの説明は [API ドキュメント](https://yuta-yoshinaga.github.io/reversiruby/) で読めます。`develop` にマージするたびに更新されます。

ブラウザは、押されたマスの座標を `POST /FrontController` でサーバーに送ります。サーバーは石を置けるかを判定し、CPU の手まで進めて、描画の指示を JSON で返します。対局は設定と棋譜として cookie に保存し、読み込むときに棋譜を再生します。

Ruby 4.0 と Rails 8.1 で動いています。

| 場所 | 役割 |
|---|---|
| `app/models/` | リバーシのルール、CPU、対局の進行、設定 |
| `app/controllers/front_controller_controller.rb` | リクエストの解釈と、描画の指示の作成 |
| `public/` | 画面（HTML、CSS、jQuery）。[reversigo](https://github.com/yuta-yoshinaga/reversigo) と共通で、直すときは reversigo 側を直します |
| `test/` | テスト。記録した対局と照らし合わせ、対局の動作が変わっていないことも確かめます |
| `scripts/` | 開発用のコマンド |

## ほかの版

同じリバーシを、ほかの言語でも作っています。

[Go](https://github.com/yuta-yoshinaga/reversigo) ／ [Rust](https://github.com/yuta-yoshinaga/reversirust) ／ [Zig](https://github.com/yuta-yoshinaga/reversizig) ／ [Kotlin](https://github.com/yuta-yoshinaga/reversikotlin) ／ [Swift](https://github.com/yuta-yoshinaga/reversiswift) ／ [Haskell](https://github.com/yuta-yoshinaga/reversihaskell) ／ [Elixir](https://github.com/yuta-yoshinaga/reversielixir) ／ [PHP](https://github.com/yuta-yoshinaga/reversiphp) ／ [Python](https://github.com/yuta-yoshinaga/ReversiPython) ／ [Java](https://github.com/yuta-yoshinaga/reversijava) ／ [Node.js](https://github.com/yuta-yoshinaga/reversinodejs) ／ [ASP.NET Core](https://github.com/yuta-yoshinaga/ReversiAspDotNetCore) ／ [Spring Boot](https://github.com/yuta-yoshinaga/reversispring) ／ [4 色の Java 版](https://github.com/yuta-yoshinaga/reversi4colorjava) ／ [4 色の PHP 版](https://github.com/yuta-yoshinaga/reversi4colorphp) ／ [C](https://github.com/yuta-yoshinaga/reversic) ／ [C++](https://github.com/yuta-yoshinaga/reversicplusplus) ／ [D](https://github.com/yuta-yoshinaga/reversid) ／ [Objective-C](https://github.com/yuta-yoshinaga/reversiobjectivec) ／ [COBOL](https://github.com/yuta-yoshinaga/reversicobol)

PC に入れて遊ぶアプリもあります。

2 色: [Electron（Windows・Mac・Linux）](https://github.com/yuta-yoshinaga/electron_reversi) ／ [WPF（Windows）](https://github.com/yuta-yoshinaga/reversiwpf) ／ [Windows Forms（Windows）](https://github.com/yuta-yoshinaga/reversiform)

4 色: [Electron（Windows・Mac・Linux）](https://github.com/yuta-yoshinaga/electron_reversi4color) ／ [WPF（Windows）](https://github.com/yuta-yoshinaga/reversi4colorwpf) ／ [Windows Forms（Windows）](https://github.com/yuta-yoshinaga/reversi4colorform)

## 開発

Docker のほかに、`jq` と Python 3 を使います。

| コマンド | 内容 |
|---|---|
| `scripts/run.sh` | 開発用サーバーの起動 |
| `scripts/test.sh` | テスト。`test/models/Reversi_test.rb` のようにパスを渡すと、そのファイルだけを実行 |
| `scripts/lint.sh` | 静的解析（RuboCop） |
| `scripts/api-docs.sh` | API ドキュメントを `_site/` に作成。説明の漏れがあると失敗 |
| `scripts/check.sh` | 下の 2 つを除く、すべての確認をまとめて実行 |
| `scripts/shared-page.sh check` | 画面が reversigo の版と一致するかの確認（ネットワークが必要） |
| `scripts/shared-hooks.sh check` | エージェント用の安全 hook が repo-standards の版と一致するかの確認（ネットワークが必要） |

ほかのコマンドと開発の決まりは [CLAUDE.md](CLAUDE.md) にあります。変更は `develop` 向けの Pull Request で送ってください。

| ブランチ | 反映先 |
|---|---|
| `develop` | なし。次のリリースに入る変更をまとめます |
| `master` | [本番環境](https://reversiruby.onrender.com/)。[Release](https://github.com/yuta-yoshinaga/reversiruby/releases) も作られます |

依存関係と画面の更新は自動で Pull Request になり、マージは人が行います。詳しくは [CLAUDE.md](CLAUDE.md) を見てください。

## コントリビューション

コントリビューション歓迎です！手順は [CONTRIBUTING.md](CONTRIBUTING.md) を参照してください。

1. Fork する
2. `develop` からブランチを作る (`git switch -c feat/amazing-feature`)
3. コミットする (`git commit -m 'feat: add amazing feature'`)
4. push する (`git push origin feat/amazing-feature`)
5. `develop` へ Pull Request を送る

## ライセンス

[MIT](LICENSE)

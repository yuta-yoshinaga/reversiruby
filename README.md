# ReversiRuby

[![CI](https://github.com/yuta-yoshinaga/reversiruby/actions/workflows/ci.yml/badge.svg?branch=develop)](https://github.com/yuta-yoshinaga/reversiruby/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/yuta-yoshinaga/reversiruby)](https://github.com/yuta-yoshinaga/reversiruby/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

ブラウザで遊べるリバーシです。ルールの判定と CPU の思考は、Ruby on Rails のサーバーが行います。

**[遊んでみる](https://reversiruby.onrender.com/)**（しばらくアクセスがないとサーバーが止まるため、最初の表示に時間がかかることがあります）

<img src="docs/images/board.png" alt="対局中の画面" width="480">

## できること

- CPU との対戦（弱い・普通・強い、先手か後手を選択）と、1 台での二人対戦
- 6×6 から 16×16 までの盤
- 置ける場所と、裏返せる石の数の表示（アシストモード）
- キーボードでの操作。盤の上では矢印キーで動き、Enter で石を置きます
- ゲームの速さと、終了時のアニメーションの切り替え
- 石、マス、枠線の色と、17 種類のテーマの変更

設定はブラウザに保存されます。色とテーマは対局中でも変えられます。ほかの設定を変えると、新しい対局が始まります（対局中なら、先に確認します）。ページを再読み込みしたときも、新しい対局になります。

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

ブラウザは、押されたマスの座標を `POST /FrontController` でサーバーに送ります。サーバーは石を置けるかを判定し、CPU の手まで進めて、描画の指示を JSON で返します。対局の状態は、データベース（SQLite）に置いたセッションに保存します。ブラウザに保存した設定は、対局を始めるときにサーバーへ送ります。

Ruby 4.0 と Rails 8.1 で動いています。

| 場所 | 役割 |
|---|---|
| `app/models/` | リバーシのルール、CPU、対局の進行、設定 |
| `app/controllers/front_controller_controller.rb` | リクエストの解釈と、描画の指示の作成 |
| `public/` | 画面（HTML、CSS、jQuery）。[reversigo](https://github.com/yuta-yoshinaga/reversigo) と共通で、直すときは reversigo 側を直します |
| `test/` | テスト。71 局分の記録と照らし合わせ、対局の動作が変わっていないことも確かめます |
| `scripts/` | 開発用のコマンド |

## 開発

Docker のほかに、`jq` と Python 3 を使います。

| コマンド | 内容 |
|---|---|
| `scripts/run.sh` | 開発用サーバーの起動 |
| `scripts/test.sh` | テスト。`test/models/Reversi_test.rb` のようにパスを渡すと、そのファイルだけを実行 |
| `scripts/lint.sh` | 静的解析（RuboCop） |
| `scripts/check.sh` | 下の画面の確認を除く、すべての確認をまとめて実行 |
| `scripts/shared-page.sh check` | 画面が reversigo の版と一致するかの確認（ネットワークが必要） |

ほかのコマンドと開発の決まりは [CLAUDE.md](CLAUDE.md) にあります。

変更は `develop` 向けの Pull Request で送ってください。

| ブランチ | 反映先 |
|---|---|
| `develop` | [開発環境](https://reversiruby-dev.onrender.com/) |
| `master` | [本番環境](https://reversiruby.onrender.com/)。[Release](https://github.com/yuta-yoshinaga/reversiruby/releases) も作られます |

gem、Ruby の修正版、GitHub Actions の更新は、Renovate が週 1 回 Pull Request にします。脆弱性の修正は、Dependabot が Pull Request にします。Ruby と Rails の新しい系列やサポート終了は、issue で知らせます。reversigo の画面が新しくなると、週 1 回の確認で Pull Request が作られます。いずれも自動ではマージしません。

## ライセンス

[MIT](LICENSE)

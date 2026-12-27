# ReversiRuby
リバーシアルゴリズムをRuby On Railsで実装

## Description
リバーシのアルゴリズムをRubyで実装したプロジェクトです。
対応環境は Ruby 4.0.10 / Rails 8.1.x です。
フロントエンドからクリックされたマスの座標を通知されると、そのマスに置けるか否か、置いた結果のマス状況などをレスポンスするようにサーバーサイドが実装されています。
マスの状況はセッションに保存されており、フロントエンドのGUI設定などはWeb Storageに保存されて、ゲーム開始時にフロントエンドからサーバーへ通知されます。

## Usage
### Install
```sh
git clone https://github.com/yuta-yoshinaga/reversiruby.git
cd reversiruby
rails server
```

### 開発
Docker だけで開発できます。起動は `scripts/run.sh`、テストは `scripts/test.sh`、一括確認は `scripts/check.sh` を使います。詳しくは [CLAUDE.md](CLAUDE.md) を参照してください。

### Deploy
[render live](https://reversiruby.onrender.com/)
[render dev](https://reversiruby-dev.onrender.com/)

## Future Releases
TensorFlowを使って、AIの更新がしたい。

## Contribution
1. Fork it  
2. Create your feature branch  
3. Commit your changes  
4. Push to the branch  
5. Create new Pull Request

## License
[MIT](LICENSE)
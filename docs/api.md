# ReversiRuby

ブラウザで遊べるリバーシの、サーバー側のクラスの説明です。遊び方と動かし方は [GitHub のリポジトリ](https://github.com/yuta-yoshinaga/reversiruby)にあります。

| クラス | 役割 |
|---|---|
| {FrontControllerController} | リクエストの解釈と、描画の指示の作成 |
| {ReversiPlay} | 対局の進行、待った、CPU の手番 |
| {Reversi} | 盤とルール |
| {ReversiBoard} | 棋譜の再生と先読みに使う、速い盤 |
| {ReversiSearch} | 「強い」と「やや強い」の CPU の先読み |
| {ReversiSave} | 対局と cookie の文字列との変換 |
| {ReversiSetting} | 対局の設定 |
| {ReversiConst} | 定数 |

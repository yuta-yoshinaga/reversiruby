# ReversiPoint.rb
# リバーシポイントクラス実装ファイル
# Author: Yuta Yoshinaga
# Date: 2018.04.01
#
# Copyright (c) 2018 Yuta Yoshinaga.
#
# Released under the MIT License. See the LICENSE file for details.

# リバーシポイントクラス
class ReversiPoint
	attr_accessor :x												# X座標
	attr_accessor :y												# Y座標

    # コンストラクタ
    # @return [void]
    def initialize
        @x = 0
        @y = 0
    end
end

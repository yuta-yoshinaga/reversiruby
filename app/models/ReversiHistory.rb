# ReversiHistory.rb
# リバーシ履歴クラス実装ファイル
# Author: Yuta Yoshinaga
# Date: 2018.04.01
#
# Copyright (c) 2018 Yuta Yoshinaga.
#
# Released under the MIT License. See the LICENSE file for details.

require_relative './ReversiPoint.rb'

# リバーシ履歴クラス
class ReversiHistory
	attr_accessor :point									# リバーシポイント
	attr_accessor :color									# カラー

	# コンストラクタ
	# @return [void]
	def initialize
		@point = ReversiPoint.new()
		self.reset()
	end

	# リセット
	# @return [void]
	def reset
		@point.x = -1
		@point.y = -1
		@color = -1
	end
end


require 'test_helper'

class ReversiBoardTest < ActiveSupport::TestCase
	test 'rows constructor and take back restore the stones' do
		rows = [[0, 2, 1, 0], [0, 1, 2, 0], [0, 0, 0, 0], [0, 0, 0, 0]]
		board = ReversiBoard.from_rows(rows)
		assert_equal rows, board.rows
		square = board.at(0, 0)
		flipped = board.play(square, 1)
		assert_equal [board.at(0, 1)], flipped
		board.take_back(square, 1, flipped)
		assert_equal rows, board.rows
	end

	test 'board API and legal moves match Reversi' do
		srand(8128)
		[6, 7, 8, 10].each do |size|
			board = ReversiBoard.new(size)
			game = Reversi.new(20, 20)
			game.setMasuCnt(size)
			game.reset
			color = 1
			loop do
				(size * size).times do |i|
					y = i / size
					x = i % size
					assert_equal game.getMasuSts(y, x), board.stone(y, x)
					[1, 2].each { |c| assert_equal game.getMasuStsEna(c, y, x) != 0, board.legal?(board.at(y, x), c) }
				end
				break if game.getGameEndSts != 0
				if game.getColorEna(color) != 0
					color = color == 1 ? 2 : 1
					next
				end
				point = game.getPoint(color, rand(game.getPointCnt(color)))
				y, x = point.y, point.x # setMasuSts reuses the point
				turned = board.play(board.at(y, x), color)
				assert_equal game.getMasuStsCnt(color, y, x), turned.size
				assert_nil board.play(board.at(y, x), color)
				game.setMasuSts(color, y, x)
				color = color == 1 ? 2 : 1
			end
		end
	end
end

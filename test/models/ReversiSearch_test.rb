require 'test_helper'

class ReversiSearchTest < ActiveSupport::TestCase
  # A position of a random game with this many empty squares, and the color to move.
  def position(size, empty, random)
    loop do
      board = ReversiBoard.new(size)
      color = 1
      loop do
        color = 3 - color unless board.can_move?(color)
        moves = legal(board, color)
        break if moves.empty?
        return [board, color] if board.stones.count(0) == empty
        board.play(moves.sample(random: random), color)
        color = 3 - color
      end
    end
  end

  def legal(board, color) = board.squares.select { |square| board.legal?(square, color) }

  def lead(board, color) = board.stones.count(color) - board.stones.count(3 - color)

  # The best final lead that color can reach, without any shortcut.
  def solve(board, color, passed: false)
    moves = legal(board, color)
    return passed ? lead(board, color) : -solve(board, 3 - color, passed: true) if moves.empty?
    moves.map { |move| after(board, move, color) }.max
  end

  def after(board, move, color)
    flipped = board.play(move, color)
    value = -solve(board, 3 - color)
    board.take_back(move, color, flipped)
    value
  end

  test 'finds every best move at the end of the game' do
    random = Random.new(7)
    15.times do |i|
      board, color = position(6, 3 + i % 4, random)
      moves = legal(board, color)
      values = moves.map { |move| after(board, move, color) }
      stones = board.stones.dup
      best = moves.select.with_index { |_, k| values[k] == values.max }
      assert_equal best, ReversiSearch.new(board, 10_000_000).best(moves, color).sort
      assert_equal stones, board.stones
    end
  end

  test 'takes a corner and keeps away from the squares beside an empty one' do
    rows = Array.new(8) { Array.new(8, 0) }
    # 1 can take the corner a1, or c3 on the other diagonal.
    rows[0][1] = rows[4][4] = rows[3][3] = 2
    rows[0][2] = rows[5][5] = 1
    board = ReversiBoard.from_rows(rows)
    assert_equal [board.at(0, 0)], ReversiSearch.new(board, 1).best(legal(board, 1), 1)

    rows = Array.new(8) { Array.new(8, 0) }
    # b2 gives the corner away, f6 does not.
    rows[2][2] = rows[4][5] = 2
    rows[3][3] = rows[3][5] = 1
    board = ReversiBoard.from_rows(rows)
    moves = [board.at(1, 1), board.at(5, 5)]
    assert_equal moves, moves & legal(board, 1)
    assert_equal [moves[1]], ReversiSearch.new(board, 1).best(moves, 1)
  end

  test 'a small budget still gives legal moves and the same ones each time' do
    board, color = position(10, 60, Random.new(3))
    moves = legal(board, color)
    stones = board.stones.dup
    [1, 5_000, 50_000].each do |budget|
      best = ReversiSearch.new(board, budget).best(moves, color)
      assert_not_empty best
      assert_empty best - moves
      assert_equal best, ReversiSearch.new(board, budget).best(moves, color)
      assert_equal stones, board.stones
    end
  end

  test 'budgets by level, board and move' do
    strong = [0, 1, 99].map { |turn| ReversiSearch.budget(8, turn, false) }
    fair = [6, 8, 20].map { |size| ReversiSearch.budget(size, 0, true) }
    assert_equal [[300_000, 150_000, 0], [3_600, 6_400, 40_000]], [strong, fair]
    assert_equal 3_200, ReversiSearch.budget(8, 1, true)
  end
end

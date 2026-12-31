require 'test_helper'

class ReversiTest < ActiveSupport::TestCase
  def setup
    @obj = Reversi.new(8, 8)
  end

  SQUARES = (0...8).to_a.product((0...8).to_a)

  # An empty board with these stones, given as [color, y, x].
  def place(*stones)
    SQUARES.each { |y, x| @obj.setMasuStsForcibly(0, y, x) }
    stones.each { |stone| @obj.setMasuStsForcibly(*stone) }
  end

  def stones(color) = SQUARES.select { |y, x| @obj.getMasuSts(y, x) == color }

  def points(color)
    Array.new(@obj.getPointCnt(color)) { |i| [@obj.getPoint(color, i).y, @obj.getPoint(color, i).x] }
  end

  test 'reset creates the legal opening and four one-stone moves' do
    @obj.setMasuSts(1, 2, 4)
    @obj.reset
    assert_equal [[3, 3], [4, 4]], stones(1)
    assert_equal [[3, 4], [4, 3]], stones(2)
    assert_equal [2, 2, 0], [@obj.getBetCnt(1), @obj.getBetCnt(2), @obj.getHistoryCnt]
    { 1 => [[2, 4], [3, 5], [4, 2], [5, 3]], 2 => [[2, 3], [3, 2], [4, 5], [5, 4]] }.each do |color, moves|
      assert_equal moves, points(color)
      # All of them turn the most stones, which is 1.
      marks = moves.map { |y, x| [@obj.getMasuStsEna(color, y, x), @obj.getMasuStsCnt(color, y, x)] }
      assert_equal [[2, 1]] * 4, marks
    end
  end

  test 'a move turns stones and is kept with the board before it' do
    assert_equal 0, @obj.setMasuSts(1, 2, 4)
    assert_equal [[2, 4], [3, 3], [3, 4], [4, 4]], stones(1)
    assert_equal [4, 1], [@obj.getBetCnt(1), @obj.getBetCnt(2)]
    assert_equal [0, 2], [@obj.getMasuStsOld(2, 4), @obj.getMasuStsOld(3, 4)]
    assert_equal [[2, 3], [2, 5], [4, 5]], points(2)
    move = @obj.getHistory(0)
    assert_equal [1, 1, 2, 4], [@obj.getHistoryCnt, move.color, move.point.y, move.point.x]
  end

  test 'squares outside of the board have no state' do
    [[-1, 0], [0, -1], [8, 0], [0, 8]].each do |y, x|
      state = [@obj.getMasuSts(y, x), @obj.getMasuStsOld(y, x), @obj.getMasuStsEna(1, y, x), @obj.getMasuStsCnt(1, y, x)]
      assert_equal [-1, -1, 0, -1], state
    end
    assert_nil @obj.getPoint(1, -1)
    assert_nil @obj.getHistory(-1)
  end

  # The lists have room for the largest board, so a smaller one must end at its own last number.
  test 'point and history numbers end before the number of squares' do
    @obj.setMasuCnt(6)
    [1, 2].each do |color|
      assert_instance_of ReversiPoint, @obj.getPoint(color, 35)
      assert_nil @obj.getPoint(color, 36)
    end
    assert_instance_of ReversiHistory, @obj.getHistory(35)
    assert_nil @obj.getHistory(36)
  end

  test 'setters report invalid moves and board sizes' do
    assert_equal(-1, @obj.setMasuSts(1, 0, 0))
    assert_equal 0, @obj.setMasuStsForcibly(1, 0, 0)
    @obj.setMasuStsForcibly(2, 0, 0)
    assert_equal [2, 1], [@obj.getMasuSts(0, 0), @obj.getMasuStsOld(0, 0)]
    assert_equal(-1, @obj.setMasuCnt(21))
    assert_equal 0, @obj.setMasuCnt(6)
    assert_equal 6, @obj.mMasuCnt
    assert_equal [1, 0], [@obj.getMasuSts(2, 2), @obj.getMasuSts(0, 0)]
  end

  test 'makeMasuSts marks the legal moves and those that turn the most stones' do
    place([1, 3, 5], [2, 3, 3], [2, 3, 4], [2, 4, 5])
    assert_equal 0, @obj.makeMasuSts(1)
    assert_equal [[3, 2], [5, 5]], points(1)
    assert_equal [2, 2], [@obj.getMasuStsEna(1, 3, 2), @obj.getMasuStsCnt(1, 3, 2)]
    assert_equal [1, 1], [@obj.getMasuStsEna(1, 5, 5), @obj.getMasuStsCnt(1, 5, 5)]
    assert_equal [1, 3], [@obj.getBetCnt(1), @obj.getBetCnt(2)]
    place([1, 3, 3])
    assert_equal(-1, @obj.makeMasuSts(2))
    assert_equal [], points(2)
  end

  test 'revMasuSts turns only the lines that end with a stone of the same color' do
    directions = [-1, 0, 1].product([-1, 0, 1]) - [[0, 0]]
    directions.each do |dy, dx|
      line = (0..3).map { |i| [3 + i * dy, 3 + i * dx] }
      others = directions - [[dy, dx]]
      place([1, 3, 3], [1, *line[3]], *line[1, 2].map { |square| [2, *square] },
            *others.map { |y, x| [2, 3 + y, 3 + x] })
      @obj.revMasuSts(1, 3, 3)
      assert_equal line.sort, stones(1)
    end
  end

  test 'the squares at and near the corners' do
    { getEdgeSideZero: [[0, 0], [0, 7], [7, 0], [7, 7]],
      getEdgeSideOne: [[0, 1], [0, 6], [1, 0], [1, 1], [1, 6], [1, 7], [6, 0], [6, 1], [6, 6], [6, 7], [7, 1], [7, 6]],
      getEdgeSideTwo: [[0, 2], [0, 5], [2, 0], [2, 2], [2, 5], [2, 7], [5, 0], [5, 2], [5, 5], [5, 7], [7, 2], [7, 5]],
      getEdgeSideThree: [[0, 3], [0, 4], [3, 0], [3, 7], [4, 0], [4, 7], [7, 3], [7, 4]] }.each do |name, squares|
      found = SQUARES.select { |y, x| @obj.public_send(name, y, x) == 0 }
      assert_equal squares, found, name
    end
  end

  test 'checkEdge accepts a square beside a corner when only own stones follow it' do
    # The square and the next one that it looks at.
    { [0, 1] => [0, 2], [1, 0] => [2, 0], [1, 1] => [2, 2],
      [0, 6] => [0, 5], [1, 7] => [2, 7], [1, 6] => [2, 5],
      [6, 0] => [5, 0], [7, 1] => [7, 2], [6, 1] => [5, 2],
      [6, 7] => [5, 7], [7, 6] => [7, 5], [6, 6] => [5, 5] }.each do |(y, x), (y2, x2)|
      behind = [2 * y2 - y, 2 * x2 - x]
      place
      assert_equal 0, @obj.checkEdge(1, y, x)
      place([1, y2, x2])
      assert_equal 1, @obj.checkEdge(1, y, x), [y, x]
      assert_equal 0, @obj.checkEdge(2, y, x)
      place([1, y2, x2], [2, *behind])
      assert_equal 0, @obj.checkEdge(1, y, x), [y, x]
    end
    place([1, 3, 4])
    assert_equal 0, @obj.checkEdge(1, 3, 3)
  end

  test 'checkEdge gives the same answer for mirrored boards' do
    answers = []
    [6, 8].each do |size|
      random = Random.new(size)
      @obj.setMasuCnt(size)
      last = size - 1
      squares = (0..last).to_a.product((0..last).to_a)
      mirrors = [->(y, x) { [y, x] }, ->(y, x) { [y, last - x] }, ->(y, x) { [last - y, x] }, ->(y, x) { [last - y, last - x] }]
      300.times do
        stones = squares.to_h { |square| [square, random.rand(3)] }
        [[0, 1], [1, 0], [1, 1]].each do |beside|
          # The CPU asks only about squares where it can play.
          found = mirrors.map do |mirror|
            squares.each { |square| @obj.setMasuStsForcibly(square == beside ? 0 : stones[square], *mirror.call(*square)) }
            [1, 2].map { |color| @obj.checkEdge(color, *mirror.call(*beside)) }
          end
          assert_equal [found.first] * 4, found, [size, beside, stones].inspect
          answers.concat(found.first)
        end
      end
    end
    assert_equal [0, 1], answers.uniq.sort
  end
end

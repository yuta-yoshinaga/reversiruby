require 'test_helper'

class ReversiSaveTest < ActiveSupport::TestCase
  class Events
    attr_reader :list

    def initialize
      @list = []
    end

    [:ViewMsgDlg, :DrawSingle, :CurColMsg, :CurStsMsg, :Wait, :LastMove, :Moves, :GameResult].each do |name|
      define_method(name) { |*args| @list << [name, *args] }
    end
  end

  def new_game(values)
    game = ReversiPlay.new
    values.each { |name, value| game.mSetting.public_send("#{name}=", value) }
    game.reset
    game
  end

  # The events of one turn. The seed makes the CPU of two games choose alike.
  def turn(game, seed)
    srand(seed)
    game.mDelegate = Events.new
    count = game.mReversi.getPointCnt(game.mCurColor)
    y, x = 0, 0
    if count > 0
      point = game.mReversi.getPoint(game.mCurColor, seed % count)
      y, x = point.y, point.x
    end
    game.reversiPlay(y, x)
    events = game.mDelegate.list
    game.mDelegate = nil
    events
  end

  def redrawn(game)
    game.mDelegate = Events.new
    game.redraw
    events = game.mDelegate.list
    game.mDelegate = nil
    events
  end

  # Before every turn the game is saved and restored, and both must go on alike.
  def assert_plays_on(values, seed)
    srand(seed)
    game = new_game(values)
    turns = 0
    loop do
      text = ReversiSave.dump(game)
      restored = ReversiSave.load(text)
      assert_not_nil restored, text
      assert_equal text, ReversiSave.dump(restored)
      assert_equal redrawn(game), redrawn(restored), text
      break if game.mGameEndSts == 1
      seed += 1
      assert_equal turn(game, seed), turn(restored, seed), text
      assert_equal ReversiSave.dump(game), ReversiSave.dump(restored)
      turns += 1
      assert_operator turns, :<, 200
    end
  end

  [[1, 1, 0], [0, 1, 0], [0, 2, 0], [0, 1, 1], [0, 2, 1], [0, 1, 2], [0, 2, 2], [0, 1, 3], [0, 2, 3]].each do |mode, player, type|
    test "a restored game plays on like the saved one, mode #{mode} player #{player} type #{type}" do
      sizes = type >= 2 ? [6] : [6, 8]
      sizes.product([0, 1]).each_with_index do |(size, flag), i|
        assert_plays_on({ mMode: mode, mPlayer: player, mType: type, mMasuCnt: size, mAssist: flag, mEndAnim: 1 - flag,
                          mGameSpd: i % 3, mEndDrawInterVal: 7, mEndInterVal: 11 }, 40 + i)
      end
    end
  end

  GAME = '1.1.0.1.1.0.0.8.15.500.0.2425'.freeze

  test 'the format of a saved game does not change' do
    game = ReversiSave.load(GAME)
    assert_equal GAME, ReversiSave.dump(game)
    # Older versions saved the interval that the page sent.
    assert_equal GAME, ReversiSave.dump(ReversiSave.load(GAME.sub('.15.', '.100.')))
    assert_equal [[1, 2, 4], [2, 2, 5]], game.moves
    assert_equal 1, ReversiSave.load('1.1.0.1.1.0.0.8.100.500.1.').mUndone
  end

  test 'a text that cannot come from a game is refused' do
    fields = GAME.split('.')
    bad = [nil, '', '.', 'x', "\xFF", "\xFF#{GAME}", "#{GAME}\0", "#{GAME}\n", " #{GAME}", "2#{GAME[1..]}", "#{GAME}.", fields[0...-1].join('.'),
           GAME.chop, 'x' * 5000, "#{GAME}#{'0' * 1000}"]
    bad += (1..9).flat_map { |i| ['21', '99999', '123456', '-1', '', 'a', '1.5'].map { |value| fields.dup.tap { |f| f[i] = value }.join('.') } }
           .reject { |text| text.match?(/\A(\d+\.){8}21\.|\A(\d+\.){9}21\./) } # a delay of 21 is fine
    bad += ['2', '-1', '', '01'].map { |value| [*fields[0, 10], value, '24'].join('.') }
    # An occupied square, no stone turned, outside the board, upper case, a move that only the other color has.
    bad += ['33', '00', '2424', '80', '08', 'zz', '2A', '2426', '25', '23'].map { |moves| [*fields[0, 11], moves].join('.') }
    bad.each { |text| assert_nil ReversiSave.load(text), text.inspect }
  end

  test 'a game against the CPU is refused on the turn of the CPU' do
    assert_nil ReversiSave.load('1.0.0.1.1.0.0.8.100.500.0.24')
    assert_nil ReversiSave.load('1.0.0.2.1.0.0.8.100.500.0.')
    assert_equal 2, ReversiSave.load('1.0.0.2.1.0.0.8.100.500.0.24').mCurColor
  end

  test 'moves after the end are refused' do
    srand(1)
    game = new_game(mMode: 1, mMasuCnt: 6, mEndAnim: 0)
    turn(game, 1) until game.mGameEndSts == 1
    text = ReversiSave.dump(game)
    assert_equal 1, ReversiSave.load(text).mGameEndSts
    squares = (0...6).to_a.product((0...6).to_a)
    squares.each { |y, x| assert_nil ReversiSave.load("#{text}#{y}#{x}") }
  end
end

require 'test_helper'

class ReversiPlayTest < ActiveSupport::TestCase

  def setup
    @reversiConst = ReversiConst.new()
    #Rails.logger.debug @reversiConst.to_yaml
    @obj = ReversiPlay.new()
    #Rails.logger.debug @obj.to_yaml
  end

  test "initialize" do
    res = false
    if (@obj != nil) then
      res = true
    end
    assert res
  end

  test "reversiPlay" do
    res = true
    @obj.reversiPlay(2,4)
    assert res
  end

  test "reversiPlaySub" do
    [0, 1, 2, 3].each do |type|
      game = new_game(mType: type)
      game.mReversi.setMasuSts(1, 1, 3)
      game.reversiPlaySub(1, 2)
      assert_equal [1, 2], game.moves.map(&:first)
    end
  end

  test "reversiPlayEnd" do
    res = true
    @obj.reversiPlayEnd()
    assert res
  end

  test "reversiPlayPass" do
    res = true
    @obj.reversiPlayPass(@reversiConst.REVERSI_STS_BLACK)
    assert res
  end

  test "reversiPlayCpu" do
    game = new_game({})
    assert_equal 0, game.reversiPlayCpu(1, 0, 0)
    assert_equal [], game.moves
    assert_equal 1, game.reversiPlayCpu(1, 1, 0)
    assert_equal [1], game.moves.map(&:first)
  end

  test "drawUpdate" do
    res = true
    @obj.drawUpdate(@reversiConst.DEF_ASSIST_ON)
    assert res
  end

  test "drawUpdateForcibly" do
    res = true
    @obj.drawUpdateForcibly(@reversiConst.DEF_ASSIST_ON)
    assert res
  end

  test "reset clears move history" do
    @obj.mSetting.mMode = 1
    @obj.reset()
    @obj.reversiPlay(2,4)
    assert_equal 1, @obj.mReversi.getHistoryCnt()
    @obj.reset()
    assert_equal 0, @obj.mReversi.getHistoryCnt()
  end

  test "gameEndAnimExec" do
    res = true
    @obj.gameEndAnimExec()
    assert res
  end

  test "sendDrawMsg" do
    res = true
    @obj.sendDrawMsg(0,0)
    assert res
  end

  test "sendDrawInfoMsg" do
    res = true
    @obj.sendDrawInfoMsg(0,0)
    assert res
  end

  test "execMessage" do
    res = true
    @obj.execMessage(@reversiConst.LC_MSG_CUR_COL,nil)
    assert res
  end

  class Screen
    attr_reader :marks, :messages

    def initialize
      @marks = {}
      @messages = []
    end

    # The last drawing of a square decides what the player sees.
    def DrawSingle(y, x, _sts, bk, text)
      @marks[[y, x]] = [bk, text]
    end

    def LastMove(*) = nil
    def Moves(*) = nil
    def GameResult(*) = nil

    def ViewMsgDlg(title, _text)
      @messages << title
    end

    def CurColMsg(_text) = nil
    def CurStsMsg(_text) = nil
    def Wait(_time) = nil

    def marked
      @marks.reject { |_, (bk, text)| bk == 0 && text.to_s == '0' }.keys.sort
    end
  end

  # Player 1 has to pass after the last move, so player 2 goes on.
  def two_player_pass(assist)
    screen = Screen.new
    @obj.mSetting.mMode = @reversiConst.DEF_MODE_TWO
    @obj.mSetting.mMasuCnt = 6
    @obj.mSetting.mAssist = assist
    @obj.mDelegate = screen
    @obj.reset
    [[3, 1], [4, 3], [5, 4], [5, 3], [4, 4], [4, 5], [2, 4], [5, 5]].each { |y, x| @obj.reversiPlay(y, x) }
    screen
  end

  test "marks the legal squares after a pass between two players" do
    screen = two_player_pass(@reversiConst.DEF_ASSIST_ON)
    assert_equal 1, screen.messages.length
    assert_equal @reversiConst.REVERSI_STS_WHITE, @obj.mCurColor
    assert_equal [[1, 1], [1, 3], [2, 1]], screen.marked
  end

  test "marks nothing after a pass without the assist" do
    screen = two_player_pass(@reversiConst.DEF_ASSIST_OFF)
    assert_equal 1, screen.messages.length
    assert_equal [], screen.marked
  end


  class Events
    attr_reader :list

    def initialize
      @list = []
    end

    [:ViewMsgDlg, :DrawSingle, :CurColMsg, :CurStsMsg, :Wait, :LastMove, :Moves, :GameResult].each do |name|
      define_method(name) { |*args| @list << [name, *args] }
    end

    def of(name) = @list.select { |event| event.first == name }
  end

  def finished_game(end_anim)
    game = ReversiPlay.new
    game.mSetting.mMode = 1
    game.mSetting.mMasuCnt = 6
    game.mSetting.mEndAnim = end_anim
    game.reset
    until game.mGameEndSts == 1
      point = game.mReversi.getPoint(game.mCurColor, 0)
      point ? game.reversiPlay(point.y, point.x) : game.reversiPlay(0, 0)
    end
    game
  end

  test 'redraw of an ended game repeats its result and changes nothing' do
    [0, 1].each do |end_anim|
      game = finished_game(end_anim)
      last = game.mReversi.getHistory(game.mReversi.getHistoryCnt - 1).point
      before = Marshal.dump(game)
      events = Events.new
      game.mDelegate = events
      game.redraw
      game.mDelegate = nil
      assert_equal before, Marshal.dump(game)
      assert_equal ['ゲーム終了'], events.of(:ViewMsgDlg).pluck(1)
      # The end animation sorted the stones, so no square is the last move.
      assert_equal [end_anim == 1 ? [:LastMove, -1, -1] : [:LastMove, last.y, last.x]], events.of(:LastMove)
      assert_equal false, game.canContinue?(game.mSetting)
    end
  end

  test 'a game continues only with the settings that affect play' do
    game = ReversiPlay.new
    game.reset
    assert_equal true, game.canContinue?(ReversiSetting.from_json('{"mBorderColor":"#123456","mMasuCntMenu":1}'))
    { mMode: 1, mType: 0, mPlayer: 2, mAssist: 0, mGameSpd: 0, mEndAnim: 0, mMasuCnt: 6 }.each do |name, value|
      assert_equal false, game.canContinue?(ReversiSetting.from_json({ name => value }.to_json)), name
    end
  end

  def new_game(values)
    game = ReversiPlay.new
    { mType: 0, mMasuCnt: 6, mEndAnim: 0 }.merge(values).each { |name, value| game.mSetting.public_send("#{name}=", value) }
    game.mDelegate = Events.new
    game.reset
    game
  end

  def play_legal(game)
    point = game.mReversi.getPoint(game.mCurColor, rand(game.mReversi.getPointCnt(game.mCurColor)))
    game.reversiPlay(point.y, point.x)
  end

  test 'undo returns to each position before a move of the player' do
    srand(5)
    [[1, 1, 0], [0, 1, 0], [0, 2, 1], [0, 1, 2]].each do |mode, player, type|
      3.times do
        game = new_game(mMode: mode, mPlayer: player, mType: type)
        positions = []
        loop do
          before = [game.moves, game.mCurColor, game.mReversi.mMasuSts.flatten]
          break if game.mReversi.getPointCnt(game.mCurColor) == 0
          play_legal(game)
          break if game.mGameEndSts == 1
          positions << before
        end
        # The end cannot be taken back, so go on from the last position before it.
        ended = game.moves
        game.undo
        assert_equal [ended, 0, 1], [game.moves, game.mUndone, game.mGameEndSts]
        game = new_game(mMode: mode, mPlayer: player, mType: type)
        assert_equal true, game.restore(positions.last[0].map { |_, y, x| [y, x] })
        positions[0...-1].reverse_each do |before|
          game.undo
          assert_equal before, [game.moves, game.mCurColor, game.mReversi.mMasuSts.flatten]
          assert_operator game.mReversi.getPointCnt(game.mCurColor), :>, 0
          assert_equal 1, game.mUndone
        end
        # The first move of the CPU stays.
        assert_equal [player == 2 ? 1 : 0, nil], [game.moves.size, game.mDelegate.of(:Moves).last[2]]
        game.undo
        assert_equal positions[0], [game.moves, game.mCurColor, game.mReversi.mMasuSts.flatten]
        game.reset
        assert_equal 0, game.mUndone
      end
    end
  end

  test 'Moves lists every move and says whether one can be taken back' do
    game = new_game(mMode: 1, mMasuCnt: 8)
    game.reversiPlay(2, 4)
    game.reversiPlay(2, 5)
    game.reversiPlay(0, 0)
    game.undo
    game.undo
    sent = game.mDelegate.of(:Moves).map { |event| event.drop(1) }
    assert_equal [['', nil], ['1e3', '1'], ['1e3 2f3', '1'], ['1e3 2f3', '1'], ['1e3', '1'], ['', nil]], sent
  end

  test 'the result names the winner, and the player and the level when it counts' do
    outcomes = []
    [[0, 1, 0], [0, 2, 1], [1, 1, 0]].each do |mode, player, type|
      6.times do |seed|
        srand(seed)
        game = new_game(mMode: mode, mPlayer: player, mType: type, mEndAnim: seed % 2)
        play_legal(game) until game.mGameEndSts == 1
        black, white = game.mReversi.getBetCnt(1), game.mReversi.getBetCnt(2)
        winner = black == white ? 0 : black > white ? 1 : 2
        result = [:GameResult, winner, *(mode == 0 ? [player, type] : [0, 0])]
        assert_equal [result], game.mDelegate.of(:GameResult)
        # The page takes the first result, and makes one itself from the message.
        names = game.mDelegate.list.map(&:first)
        assert_equal :GameResult, names[names.rindex(:ViewMsgDlg) - 1]
        game.redraw
        assert_equal [result, result], game.mDelegate.of(:GameResult)
        outcomes << winner
      end
    end
    assert_equal [1, 2], outcomes.uniq.sort - [0]
  end

  test 'a draw has no winner' do
    game = new_game(mMode: 0)
    game.sendResult
    assert_equal [[:GameResult, 0, 1, 0]], game.mDelegate.of(:GameResult)
  end

  test 'the result says that a game with an undo does not count' do
    note = "\n待ったを使ったので、戦績には数えません。"
    [[0, false, false], [0, true, true], [1, true, false]].each do |mode, undo, noted|
      srand(3)
      game = new_game(mMode: mode)
      play_legal(game)
      game.undo if undo
      play_legal(game) until game.mGameEndSts == 1
      message = game.mDelegate.of(:ViewMsgDlg).last
      assert_equal ['ゲーム終了', noted], [message[1], message[2].end_with?(note)]
      counted = game.mDelegate.of(:GameResult).map { |event| event.drop(2) }
      assert_equal [mode == 0 && !undo ? [1, 0] : [0, 0]], counted
    end
  end

  # Games of two CPU levels. The second one plays through a game of its own from the same position.
  def wins(level, other, games)
    games.times.sum do |seed|
      srand(seed)
      player = seed % 2 + 1
      game = new_game(mMode: 0, mPlayer: player, mType: level, mAssist: 0)
      helper = new_game(mMode: 0, mPlayer: 3 - player, mType: other, mAssist: 0)
      until game.mGameEndSts == 1
        helper.mReversi.restore(game.mReversi.mMasuSts.first(6).map { |row| row.first(6) }, [])
        y, x = other == 1 ? helper.normalMove(player) : helper.searchMove(player, 0)
        game.reversiPlay(y, x)
      end
      game.mReversi.getBetCnt(3 - player) <=> game.mReversi.getBetCnt(player)
    end
  end

  test 'the levels differ in strength' do
    assert_operator wins(3, 1, 20), :>=, 8
    assert_operator wins(2, 3, 10), :>=, 6
  end
end

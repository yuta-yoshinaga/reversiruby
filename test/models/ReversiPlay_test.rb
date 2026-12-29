require 'test_helper'

class ReversiPlayTest < ActiveSupport::TestCase

  def setup
    @reversiConst = ReversiConst.new()
    #Rails.logger.debug @reversiConst.to_yaml
    @obj = ReversiPlay.new()
    #Rails.logger.debug @obj.to_yaml
  end

  test 'initialize and opening move update the board' do
    assert_equal [0, 0, 0], [@obj.mCurColor, @obj.mGameEndSts, @obj.mPlayLock]
    @obj.mSetting.mMode = 1
    @obj.reset
    @obj.reversiPlay(2, 4)
    stones = [[2, 4], [3, 4], [3, 3], [4, 3]].map { |y, x| @obj.mReversi.getMasuSts(y, x) }
    assert_equal [1, 1, 1, 2], stones
    assert_equal 1, @obj.mReversi.getHistoryCnt
  end

  test 'reversiPlaySub' do
    [0, 1, 2, 3].each do |type|
      game = new_game(mType: type)
      game.mReversi.setMasuSts(1, 1, 3)
      game.reversiPlaySub(1, 2)
      assert_equal [1, 2], game.moves.map(&:first)
    end
  end

  test 'reversiPlayEnd records finish events once' do
    events = Events.new
    @obj.mSetting.mEndAnim = 0
    @obj.mDelegate = events
    @obj.reversiPlayEnd
    assert_equal 1, @obj.mGameEndSts
    assert_equal 1, events.of(:GameResult).length
    assert_equal ['ゲーム終了'], (events.of(:ViewMsgDlg).map { |event| event[1] })
    assert_equal 1, events.of(:Wait).length
    @obj.reversiPlayEnd
    assert_equal 1, events.of(:GameResult).length
  end

  test 'reversiPlayPass records each pass message' do
    events = Events.new
    @obj.mDelegate = events
    @obj.mSetting.mMode = 0
    @obj.mCurColor = 1
    [[1, 'あなたはパスです。'], [2, 'CPUはパスです。']].each do |color, message|
      @obj.reversiPlayPass(color)
      assert_equal message, events.of(:ViewMsgDlg).last[2]
    end
    @obj.mSetting.mMode = 1
    [[1, 'プレイヤー1はパスです。'], [2, 'プレイヤー2はパスです。']].each do |color, message|
      @obj.reversiPlayPass(color)
      assert_equal message, events.of(:ViewMsgDlg).last[2]
    end
  end

  test 'reversiPlayCpu' do
    game = new_game({})
    assert_equal 0, game.reversiPlayCpu(1, 0, 0)
    assert_equal [], game.moves
    assert_equal 1, game.reversiPlayCpu(1, 1, 0)
    assert_equal [1], game.moves.map(&:first)
  end

  test 'drawUpdate draws the changed squares and drawUpdateForcibly the board' do
    game = new_game(mMasuCnt: 8)
    events = game.mDelegate
    events.list.clear
    game.mReversi.setMasuSts(1, 2, 4)
    game.drawUpdate(0)
    assert_equal [[:DrawSingle, 2, 4, 1, 0, 0], [:DrawSingle, 3, 4, 1, 0, 0]], events.of(:DrawSingle)
    assert_equal [[:CurColMsg, 'あなたはプレイヤー1です ']], events.of(:CurColMsg)
    assert_equal [[:CurStsMsg, 'プレイヤー1 = 4 プレイヤー2 = 1']], events.of(:CurStsMsg)

    # The board, then the marks or their removal.
    { 1 => 6, 0 => 3 }.each do |assist, marks|
      events.list.clear
      game.drawUpdateForcibly(assist)
      drawn = events.of(:DrawSingle)
      assert_equal [128, marks], [drawn.length, drawn.count { |event| event[4] != 0 }]
      assert_equal [[:LastMove, 2, 4]], events.of(:LastMove)
      assert_equal 1, events.of(:Moves).length
    end
  end

  test 'reset clears move history' do
    @obj.mSetting.mMode = 1
    @obj.reset()
    @obj.reversiPlay(2,4)
    assert_equal 1, @obj.mReversi.getHistoryCnt()
    @obj.reset()
    assert_equal 0, @obj.mReversi.getHistoryCnt()
  end

  test 'execMessage sends what each message asks for' do
    game = new_game(mMasuCnt: 8)
    events = game.mDelegate
    events.list.clear
    game.sendDrawMsg(3, 3)
    game.sendDrawInfoMsg(2, 4)
    point = ReversiPoint.new
    point.y = point.x = 3
    game.execMessage(@reversiConst.LC_MSG_ERASE, point)
    game.execMessage(@reversiConst.LC_MSG_ERASE_INFO, point)
    squares = [[3, 3, 1, 0, 0], [2, 4, 0, 2, 1], [3, 3, 0, 0, '0'], [3, 3, 1, 0, '0']]
    assert_equal squares.map { |square| [:DrawSingle, *square] }, events.list

    # The squares drawn, those with a stone and those with a mark.
    { DRAW_ALL: [64, 4, 4], ERASE_ALL: [64, 0, 0], DRAW_INFO_ALL: [64, 4, 4], ERASE_INFO_ALL: [64, 4, 0],
      DRAW_ALL_RESET: [0, 0, 0], MSG_DLG: [0, 0, 0] }.each do |name, counts|
      events.list.clear
      game.execMessage(@reversiConst.public_send("LC_MSG_#{name}"), nil)
      drawn = events.of(:DrawSingle)
      assert_equal counts, [events.list.length, drawn.count { |event| event[3] != 0 }, drawn.count { |event| event[4] != 0 }], name
    end

    events.list.clear
    [:CUR_COL, :CUR_COL_ERASE, :CUR_STS, :CUR_STS_ERASE].each do |name|
      game.execMessage(@reversiConst.public_send("LC_MSG_#{name}"), nil)
    end
    texts = [[:CurColMsg, 'あなたはプレイヤー1です '], [:CurColMsg, ''], [:CurStsMsg, 'プレイヤー1 = 2 プレイヤー2 = 2'], [:CurStsMsg, '']]
    assert_equal texts, events.list
    { [0, 2] => 'あなたはプレイヤー2です ', [1, 1] => 'プレイヤー1の番です ', [1, 2] => 'プレイヤー2の番です ' }.each do |(mode, color), text|
      game.mSetting.mMode = mode
      game.mCurColor = color
      game.execMessage(@reversiConst.LC_MSG_CUR_COL, nil)
      assert_equal [:CurColMsg, text], events.list.last
    end

    game.mPlayLock = 1
    game.execMessage(@reversiConst.LC_MSG_DRAW_END, nil)
    assert_equal 0, game.mPlayLock
  end

  test 'gameEndAnimExec lines up the stones of both players' do
    game = new_game(mEndAnim: 1)
    game.mReversi.setMasuSts(1, 1, 3)
    events = game.mDelegate
    events.list.clear
    game.gameEndAnimExec
    assert_equal [[:CurColMsg, ''], [:CurStsMsg, '']], events.list.first(2)
    drawn = events.of(:DrawSingle)
    erased, stones = drawn.partition { |event| event[3] == 0 }
    assert_equal 36, erased.length
    stones = stones.map { |event| event[1, 3] }
    assert_equal [[0, 0, 1], [5, 5, 2], [0, 1, 1], [0, 2, 1], [0, 3, 1]], stones

    game = new_game(mEndAnim: 0)
    game.mDelegate.list.clear
    game.gameEndAnimExec
    assert_equal [], game.mDelegate.list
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

  test 'marks the legal squares after a pass between two players' do
    screen = two_player_pass(@reversiConst.DEF_ASSIST_ON)
    assert_equal 1, screen.messages.length
    assert_equal @reversiConst.REVERSI_STS_WHITE, @obj.mCurColor
    assert_equal [[1, 1], [1, 3], [2, 1]], screen.marked
  end

  test 'marks nothing after a pass without the assist' do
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
    { mMode: 1, mType: 0, mPlayer: 2, mMasuCnt: 6 }.each do |name, value|
      assert_equal false, game.canContinue?(ReversiSetting.from_json({ name => value }.to_json)), name
    end
    { mAssist: 0, mGameSpd: 0, mEndAnim: 0 }.each do |name, value|
      assert_equal true, game.canContinue?(ReversiSetting.from_json({ name => value }.to_json)), name
    end
  end

  test 'reset chooses the end draw interval for each speed and board size' do
    expected = { 6 => [27, 83, 166], 8 => [15, 46, 93], 16 => [3, 11, 23] }
    expected.each do |size, intervals|
      intervals.each_with_index do |interval, speed|
        game = ReversiPlay.new
        game.mSetting.mMasuCnt = size
        game.mSetting.mGameSpd = speed
        game.reset
        assert_equal interval, game.mSetting.mEndDrawInterVal, "size #{size}, speed #{speed}"
      end
    end
  end

  test 'changing settings during a game updates the end animation wait' do
    srand(5)
    game = new_game(mMode: 1, mEndAnim: 1)
    game.reversiPlay(2, 4)
    setting = ReversiSetting.new
    setting.mMode = 1
    setting.mMasuCnt = 6
    setting.mGameSpd = 2
    setting.mEndAnim = 1
    setting.mEndInterVal = 77
    before = [game.moves, game.mCurColor, game.mUndone, game.mReversi.mMasuSts.map(&:dup)]
    game.changeSetting(setting)
    assert_equal 166, setting.mEndDrawInterVal
    assert_equal before, [game.moves, game.mCurColor, game.mUndone, game.mReversi.mMasuSts]
    until game.mGameEndSts == 1
      count = game.mReversi.getPointCnt(game.mCurColor)
      if count > 0
        play_legal(game)
      else
        game.reversiPlay(0, 0)
      end
    end
    waits = game.mDelegate.of(:Wait).map { |event| event[1] }
    assert_includes waits, 77
    assert_includes waits, 166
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
        assert_equal true, (game.restore(positions.last[0].map { |_, y, x| [y, x] }))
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

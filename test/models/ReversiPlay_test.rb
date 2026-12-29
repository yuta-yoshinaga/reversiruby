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
    res = true
    @obj.reversiPlaySub(1,@reversiConst.REVERSI_STS_WHITE)
    assert res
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
    res = true
    @obj.reversiPlayCpu(@reversiConst.REVERSI_STS_WHITE,1)
    assert res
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

    [:ViewMsgDlg, :DrawSingle, :CurColMsg, :CurStsMsg, :Wait, :LastMove].each do |name|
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
end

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

  test "reset" do
    res = true
    @obj.reset()
    assert res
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

end

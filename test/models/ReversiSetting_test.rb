require 'test_helper'

class ReversiSettingTest < ActiveSupport::TestCase

  def setup
    @reversiConst = ReversiConst.new()
    #Rails.logger.debug @reversiConst.to_yaml
    @obj = ReversiSetting.new()
    #Rails.logger.debug @obj.to_yaml
  end

  test "initialize" do
    res = false
    if (@obj != nil) then
      res = true
    end
    assert res
  end

  test "reset" do
    res = true
    @obj.reset()
    if (@obj.mMode != @reversiConst.DEF_MODE_ONE) then
      res = false
    end
    if (@obj.mType != @reversiConst.DEF_TYPE_HARD) then
      res = false
    end
    if (@obj.mPlayer != @reversiConst.REVERSI_STS_BLACK) then
      res = false
    end
    if (@obj.mAssist != @reversiConst.DEF_ASSIST_ON) then
      res = false
    end
    if (@obj.mGameSpd != @reversiConst.DEF_GAME_SPD_MID) then
      res = false
    end
    if (@obj.mEndAnim != @reversiConst.DEF_END_ANIM_ON) then
      res = false
    end
    if (@obj.mMasuCntMenu != @reversiConst.DEF_MASU_CNT_8_VAL) then
      res = false
    end
    if (@obj.mMasuCnt != @reversiConst.DEF_MASU_CNT_8_VAL) then
      res = false
    end
    if (@obj.mPlayCpuInterVal != @reversiConst.DEF_GAME_SPD_MID_VAL2) then
      res = false
    end
    if (@obj.mPlayDrawInterVal != @reversiConst.DEF_GAME_SPD_MID_VAL) then
      res = false
    end
    if (@obj.mEndDrawInterVal != 100) then
      res = false
    end
    if (@obj.mEndInterVal != 500) then
      res = false
    end
    if (@obj.mPlayerColor1 != "#000000") then
      res = false
    end
    if (@obj.mPlayerColor2 != "#FFFFFF") then
      res = false
    end
    if (@obj.mBackGroundColor != "#00FF00") then
      res = false
    end
    if (@obj.mBorderColor != "#000000") then
      res = false
    end
    assert res
  end


  test 'from_json keeps defaults, reads numbers in strings and ignores unknown names' do
    default = ReversiSetting.new
    names = ReversiSetting::ALLOWED.keys + ReversiSetting::COLORS
    empty = ReversiSetting.from_json('{}')
    names.each { |name| assert_equal default.public_send(name), empty.public_send(name), name }
    setting = ReversiSetting.from_json('{"mMasuCnt":"10","mPlayer":2,"mPlayerColor1":"#112233","mTheme":"x"}')
    assert_equal [10, 2, '#112233'], [setting.mMasuCnt, setting.mPlayer, setting.mPlayerColor1]
  end
end

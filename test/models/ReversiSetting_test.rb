require 'test_helper'

class ReversiSettingTest < ActiveSupport::TestCase
  test 'reset restores the defaults' do
    setting = ReversiSetting.new
    setting.instance_variables.grep(/@m/).each { |name| setting.instance_variable_set(name, -1) }
    setting.reset
    assert_equal [0, 2, 1, 1, 1, 1, 8, 8, 500, 50, 100, 500, '#000000', '#FFFFFF', '#00FF00', '#000000'],
      [setting.mMode, setting.mType, setting.mPlayer, setting.mAssist, setting.mGameSpd, setting.mEndAnim, setting.mMasuCntMenu, setting.mMasuCnt,
       setting.mPlayCpuInterVal, setting.mPlayDrawInterVal, setting.mEndDrawInterVal, setting.mEndInterVal, setting.mPlayerColor1, setting.mPlayerColor2,
       setting.mBackGroundColor, setting.mBorderColor]
  end

  test 'from_json keeps defaults, parses numbers in strings and ignores unknown names' do
    default = ReversiSetting.new
    names = ReversiSetting::ALLOWED.keys + ReversiSetting::COLORS
    empty = ReversiSetting.from_json('{}')
    names.each { |name| assert_equal default.public_send(name), empty.public_send(name), name }
    setting = ReversiSetting.from_json('{"mMasuCnt":"10","mPlayer":2,"mPlayerColor1":"#112233","mTheme":"x"}')
    assert_equal [10, 2, '#112233'], [setting.mMasuCnt, setting.mPlayer, setting.mPlayerColor1]
  end
end

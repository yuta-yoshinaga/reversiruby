require 'test_helper'

class ReversiHistoryTest < ActiveSupport::TestCase
  test 'initialize and reset clear the move' do
    history = ReversiHistory.new
    assert_equal [-1, -1, -1], [history.point.y, history.point.x, history.color]
    history.point.y = 2
    history.point.x = 4
    history.color = 1
    history.reset
    assert_equal [-1, -1, -1], [history.point.y, history.point.x, history.color]
  end
end

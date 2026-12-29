require 'test_helper'

class ReversiPointTest < ActiveSupport::TestCase
  test 'initialize sets zero coordinates' do
    point = ReversiPoint.new
    assert_equal [0, 0], [point.y, point.x]
  end
end

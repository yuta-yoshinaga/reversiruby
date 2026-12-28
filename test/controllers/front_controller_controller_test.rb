require 'test_helper'
require 'json'

class FrontControllerControllerTest < ActionDispatch::IntegrationTest
  def setting(mode: 1, player: 1, size: 8, assist: 1)
    {
      mMode: mode, mType: 0, mPlayer: player, mAssist: assist, mGameSpd: 0,
      mEndAnim: 0, mMasuCntMenu: size, mMasuCnt: size,
      mPlayCpuInterVal: 0, mPlayDrawInterVal: 0, mEndDrawInterVal: 0, mEndInterVal: 0,
      mPlayerColor1: '#000000', mPlayerColor2: '#FFFFFF',
      mBackGroundColor: '#00FF00', mBorderColor: '#000000'
    }.to_json
  end

  def request_func(func, values = {})
    post '/FrontController', params: { func: func }.merge(values)
    JSON.parse(response.body)
  end

  def callback_list(json)
    json.fetch('callbacks').fetch('funcs').values
  end

  # Colour of every occupied square after the last draw: 1 is black, 2 is white.
  def board(json)
    draws = callback_list(json).select { |call| call['func'] == 'DrawSingle' }
    squares = draws.each_with_object({}) { |call, seen| seen[call.values_at('param1', 'param2')] = call['param3'] }
    squares.reject { |_, colour| colour == 0 }
  end

  OPENING = { [3, 3] => 1, [3, 4] => 2, [4, 3] => 2, [4, 4] => 1 }.freeze

  test 'setSetting and reset draw the opening board' do
    json = request_func('setSetting', para: setting)
    assert_equal '[SUCCESS]', json.fetch('auth')
    assert_equal OPENING, board(json)
    first = callback_list(json).first
    assert_equal({ 'func' => 'DrawSingle', 'param1' => 0, 'param2' => 0, 'param3' => 0, 'param4' => 0, 'param5' => 0 }, first)

    request_func('reversiPlay', y: 2, x: 4)
    reset = request_func('reset')
    assert_equal '[SUCCESS]', reset.fetch('auth')
    assert_equal OPENING, board(reset)
  end

  test 'moves build on the session board and stay isolated per session' do
    request_func('setSetting', para: setting)
    first = request_func('reversiPlay', y: 2, x: 4)
    assert_equal '[SUCCESS]', first.fetch('auth')
    assert_equal({ [2, 4] => 1, [3, 3] => 1, [3, 4] => 1, [4, 3] => 2, [4, 4] => 1 }, board(first))

    other = open_session
    other.post '/FrontController', params: { func: 'setSetting', para: setting }
    assert_equal OPENING, board(JSON.parse(other.response.body))
    # Legal only after the first session's move.
    other.post '/FrontController', params: { func: 'reversiPlay', y: 2, x: 5 }
    assert_equal(['ViewMsgDlg'], callback_list(JSON.parse(other.response.body)).map { |call| call['func'] })

    second = request_func('reversiPlay', y: 2, x: 5)
    assert_equal({ [2, 4] => 1, [2, 5] => 2, [3, 3] => 1, [3, 4] => 2, [4, 3] => 2, [4, 4] => 1 }, board(second))
  end

  test 'invalid move and unknown function have their legacy responses' do
    request_func('setSetting', para: setting)
    invalid = request_func('reversiPlay', y: 0, x: 0)
    assert_equal '[SUCCESS]', invalid.fetch('auth')
    assert_equal(['ViewMsgDlg'], callback_list(invalid).map { |call| call['func'] })

    unknown = request_func('mystery')
    assert_not unknown.key?('auth')
    assert_equal({}, unknown.fetch('callbacks'))
  end

  test 'every move without a saved game is a conflict and starts no game' do
    moves = (0...20).to_a.product((0...20).to_a)
    statuses = moves.map do |y, x|
      reset!
      post '/FrontController', params: { func: 'reversiPlay', y: y, x: x }
      response.status
    end
    assert_equal({ 409 => 400 }, statuses.tally)
    assert_equal({ 'auth' => '', 'callbacks' => {} }, JSON.parse(response.body))

    # The refused move saved no game, so the next one is refused too.
    request_func('reversiPlay', y: 8, x: 9)
    assert_response :conflict
  end

  test 'reset without a saved game is a conflict and setSetting starts one' do
    assert_equal({ 'auth' => '', 'callbacks' => {} }, request_func('reset'))
    assert_response :conflict

    assert_equal OPENING, board(request_func('setSetting', para: setting))
    assert_response :success
    assert_equal OPENING, board(request_func('reset'))
    assert_response :success
  end

  test 'malformed setting JSON raises parser error' do
    assert_raises(JSON::ParserError) { post '/FrontController', params: { func: 'setSetting', para: '{broken' } }
  end
end

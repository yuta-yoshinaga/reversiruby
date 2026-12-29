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

  REFUSED = { 'auth' => '', 'callbacks' => {} }.freeze

  def last_moves(json)
    callback_list(json).select { |call| call['func'] == 'LastMove' }.map { |call| call.values_at('param1', 'param2') }
  end

  test 'settings the game does not support are refused and keep the game' do
    request_func('setSetting', para: setting)
    before = board(request_func('reversiPlay', y: 2, x: 4))
    bad = [nil, '', '{broken', '[]', 'null', '"x"', { a: 1 }] +
          [{ mMasuCnt: 21 }, { mMasuCnt: 5 }, { mMasuCnt: -1 }, { mMode: 2 }, { mType: 3 }, { mPlayer: 0 }, { mPlayer: '1x' },
           { mGameSpd: nil }, { mEndInterVal: 10_001 }, { mPlayerColor1: 'a' * 65 }, { mBorderColor: 1 }].map(&:to_json)
    %w[setSetting resume].each do |func|
      bad.each do |para|
        assert_equal REFUSED, request_func(func, para: para), "#{func} #{para.inspect}"
        assert_equal 400, response.status, "#{func} #{para.inspect}"
      end
    end
    assert_equal before, board(request_func('redraw'))
  end

  test 'only a started game is saved' do
    assert_no_difference -> { Session.count } do
      request_func('mystery')
      request_func('reset')
      request_func('redraw')
      request_func('setSetting', para: '[]')
      get '/up'
      assert_response :success
    end
    assert_difference(-> { Session.count }, 1) { request_func('setSetting', para: setting) }
  end

  test 'starting a game removes sessions older than a day' do
    Session.create!(session_id: 'old', updated_at: 25.hours.ago)
    Session.create!(session_id: 'recent', updated_at: 23.hours.ago)
    request_func('setSetting', para: setting)
    assert_equal [false, true], [Session.exists?(session_id: 'old'), Session.exists?(session_id: 'recent')]
  end

  test 'resume continues the game with the same settings and starts one otherwise' do
    assert_equal OPENING, board(request_func('resume', para: setting))
    request_func('reversiPlay', y: 2, x: 4)
    played = board(request_func('reversiPlay', y: 2, x: 5))
    resumed = request_func('resume', para: setting)
    assert_equal played, board(resumed)
    assert_equal [[2, 5]], last_moves(resumed)
    # The page offers the legal squares of the color to move.
    marks = callback_list(resumed).select { |call| call['func'] == 'DrawSingle' && call['param4'] > 0 }
    assert_not_empty marks

    assert_equal OPENING, board(request_func('resume', para: setting(assist: 0)))
  end

  test 'resume does not repeat the first move of the CPU' do
    started = request_func('setSetting', para: setting(mode: 0, player: 2))
    assert_equal 5, board(started).size
    3.times { assert_equal board(started), board(request_func('resume', para: setting(mode: 0, player: 2))) }
  end

  test 'moves name their square and a new game has none' do
    assert_equal [[-1, -1]], last_moves(request_func('setSetting', para: setting))
    assert_equal [[2, 4]], last_moves(request_func('reversiPlay', y: 2, x: 4))
    assert_equal [[2, 4]], last_moves(request_func('redraw'))
    assert_equal [[-1, -1]], last_moves(request_func('reset'))
  end
end

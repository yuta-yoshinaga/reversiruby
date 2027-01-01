require 'test_helper'
require 'json'

class FrontControllerControllerTest < ActionDispatch::IntegrationTest
  def setting(mode: 1, player: 1, size: 8, assist: 1, game_spd: 0, type: 0)
    {
      mMode: mode, mType: type, mPlayer: player, mAssist: assist, mGameSpd: game_spd,
      mEndAnim: 0, mMasuCntMenu: size, mMasuCnt: size,
      mPlayCpuInterVal: 0, mPlayDrawInterVal: 0, mEndDrawInterVal: 0, mEndInterVal: 0,
      mPlayerColor1: '#000000', mPlayerColor2: '#FFFFFF',
      mBackGroundColor: '#00FF00', mBorderColor: '#000000'
    }.to_json
  end

  def request_func(func, values = {}, headers = {})
    post '/FrontController', params: { func: func }.merge(values), headers: headers
    JSON.parse(response.body)
  end

  def callback_list(json)
    json.fetch('callbacks').fetch('funcs').values
  end

  test 'version reports the Render commit without setting a cookie' do
    original = ENV['RENDER_GIT_COMMIT']
    ENV['RENDER_GIT_COMMIT'] = 'a' * 40
    get '/version'
    assert_response :success
    assert_equal "#{'a' * 40}\n", response.body
    assert_equal 'text/plain; charset=utf-8', response.headers['Content-Type']
    assert_equal 'no-store', response.headers['Cache-Control']
    assert_nil response.headers['Set-Cookie']
    assert_equal 'nosniff', response.headers['X-Content-Type-Options']
    assert_equal 'same-origin', response.headers['Referrer-Policy']
  ensure
    original.nil? ? ENV.delete('RENDER_GIT_COMMIT') : ENV['RENDER_GIT_COMMIT'] = original
  end

  test 'version reports unknown when the Render commit is unset or empty' do
    original = ENV['RENDER_GIT_COMMIT']
    [nil, ''].each do |value|
      value.nil? ? ENV.delete('RENDER_GIT_COMMIT') : ENV['RENDER_GIT_COMMIT'] = value
      get '/version'
      assert_response :success
      assert_equal "unknown\n", response.body
      assert_nil response.headers['Set-Cookie']
    end
  ensure
    original.nil? ? ENV.delete('RENDER_GIT_COMMIT') : ENV['RENDER_GIT_COMMIT'] = original
  end

  # Colour of every occupied square after the last draw: 1 is black, 2 is white.
  def board(json)
    draws = callback_list(json).select { |call| call['func'] == 'DrawSingle' }
    squares = draws.each_with_object({}) { |call, seen| seen[call.values_at('param1', 'param2')] = call['param3'] }
    squares.reject { |_, colour| colour == 0 }
  end

  # The squares that are marked as legal after the last draw.
  def marks(json)
    draws = callback_list(json).select { |call| call['func'] == 'DrawSingle' }
    draws.to_h { |call| [call.values_at('param1', 'param2'), call['param4']] }.select { |_, mark| mark > 0 }.keys
  end

  OPENING = { [3, 3] => 1, [3, 4] => 2, [4, 3] => 2, [4, 4] => 1 }.freeze
  OPENING_6 = { [2, 2] => 1, [2, 3] => 2, [3, 2] => 2, [3, 3] => 1 }.freeze

  test 'protection headers cover pages and controller responses' do
    expected = { 'X-Content-Type-Options' => 'nosniff', 'Referrer-Policy' => 'same-origin' }
    ['/', '/js/func.js'].each do |path|
      get path
      assert_response :success
      expected.each { |name, value| assert_equal value, response.headers[name], name }
    end

    request_func('setSetting', para: setting)
    expected.each { |name, value| assert_equal value, response.headers[name], name }

    request_func('setSetting', { para: setting }, { 'Origin' => 'https://other.example' })
    assert_response :forbidden
    expected.each { |name, value| assert_equal value, response.headers[name], name }
  end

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

  test 'moves build on the cookie board and stay isolated per browser' do
    request_func('setSetting', para: setting)
    first = request_func('reversiPlay', y: 2, x: 4)
    assert_equal '[SUCCESS]', first.fetch('auth')
    assert_equal({ [2, 4] => 1, [3, 3] => 1, [3, 4] => 1, [4, 3] => 2, [4, 4] => 1 }, board(first))

    other = open_session
    other.post '/FrontController', params: { func: 'setSetting', para: setting }
    assert_equal OPENING, board(JSON.parse(other.response.body))
    # Legal only after the first browser's move.
    other.post '/FrontController', params: { func: 'reversiPlay', y: 2, x: 5 }
    assert_equal(['ViewMsgDlg', 'Moves'], callback_list(JSON.parse(other.response.body)).map { |call| call['func'] })

    second = request_func('reversiPlay', y: 2, x: 5)
    assert_equal({ [2, 4] => 1, [2, 5] => 2, [3, 3] => 1, [3, 4] => 2, [4, 3] => 2, [4, 4] => 1 }, board(second))
  end

  test 'invalid move and unknown function have their legacy responses' do
    request_func('setSetting', para: setting)
    invalid = request_func('reversiPlay', y: 0, x: 0)
    assert_equal '[SUCCESS]', invalid.fetch('auth')
    assert_equal(['ViewMsgDlg', 'Moves'], callback_list(invalid).map { |call| call['func'] })

    unknown = request_func('mystery')
    assert_not unknown.key?('auth')
    assert_equal({}, unknown.fetch('callbacks'))
  end

  test 'a move outside of the largest board is an invalid move' do
    request_func('setSetting', para: setting(size: 20))
    [[20, 0], [0, 20], [-1, 0], [99, 99]].each do |y, x|
      json = request_func('reversiPlay', y: y, x: x)
      assert_response :success
      assert_equal ['エラー'], callback_list(json).select { |call| call['func'] == 'ViewMsgDlg' }.pluck('param1')
    end
  end

  test 'commands without a valid game cookie are conflicts and start no game' do
    moves = (0...20).to_a.product((0...20).to_a)
    statuses = moves.map do |y, x|
      reset!
      post '/FrontController', params: { func: 'reversiPlay', y: y, x: x }
      response.status
    end
    assert_equal({ 409 => 400 }, statuses.tally)
    assert_equal({ 'auth' => '', 'callbacks' => {} }, JSON.parse(response.body))

    post '/FrontController', params: { func: 'undo' }
    assert_response :conflict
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
          [{ mMasuCnt: 21 }, { mMasuCnt: 5 }, { mMasuCnt: -1 }, { mMode: 2 }, { mType: 4 }, { mPlayer: 0 }, { mPlayer: '1x' },
           { mGameSpd: nil }, { mEndInterVal: 10_001 }, { mPlayerColor1: 'a' * 65 }, { mBorderColor: 1 }].map(&:to_json)
    %w[setSetting resume].each do |func|
      bad.each do |para|
        assert_equal REFUSED, request_func(func, para: para), "#{func} #{para.inspect}"
        assert_equal 400, response.status, "#{func} #{para.inspect}"
      end
    end
    assert_equal before, board(request_func('redraw'))
  end

  test 'only commands for a game write the plain cookie' do
    post '/FrontController', params: { func: 'mystery' }
    assert_nil response.headers['Set-Cookie']
    post '/FrontController', params: { func: 'setSetting', para: '[]' }
    assert_nil response.headers['Set-Cookie']
    request_func('setSetting', para: setting)
    header = response.headers.fetch('Set-Cookie')
    assert_includes header, 'reversi-game='
    assert_includes header, 'path=/FrontController'
    assert_includes header, 'httponly'
    assert_includes header, 'samesite=lax'
    assert_not_includes header, 'secure'
    assert_equal 1, header.scan(/(?:\A|,\s*)[A-Za-z0-9_-]+=/).length
  end

  test 'a new browser can continue from only the game cookie' do
    request_func('setSetting', para: setting)
    cookie = response.headers.fetch('Set-Cookie').split(';', 2).first
    other = open_session
    other.host! 'www.example.com'
    other.post '/FrontController', params: { func: 'reversiPlay', y: 2, x: 4 }, headers: { 'Cookie' => cookie }
    assert_equal '[SUCCESS]', JSON.parse(other.response.body).fetch('auth')
    assert_equal({ [2, 4] => 1, [3, 3] => 1, [3, 4] => 1, [4, 3] => 2, [4, 4] => 1 }, board(JSON.parse(other.response.body)))
  end

  test 'tampered game cookies conflict and resume starts a fresh game' do
    %w[undo redraw reset reversiPlay].each do |func|
      post '/FrontController', params: { func: func, y: 2, x: 4 }, headers: { 'Cookie' => 'reversi-game=broken' }
      assert_response :conflict, func
    end
    post '/FrontController', params: { func: 'resume', para: setting }, headers: { 'Cookie' => 'reversi-game=broken' }
    assert_response :success
    assert_equal OPENING, board(JSON.parse(response.body))
  end

  test 'undo takes back a move and tells the page whether there is another one' do
    moves = ->(json) { callback_list(json).select { |call| call['func'] == 'Moves' }.map { |call| call.values_at('param1', 'param2') } }
    assert_equal [['', nil]], moves.call(request_func('setSetting', para: setting))
    assert_equal [['1e3', '1']], moves.call(request_func('reversiPlay', y: 2, x: 4))
    undone = request_func('undo')
    assert_equal [['', nil]], moves.call(undone)
    assert_equal OPENING, board(undone)
    assert_equal OPENING, board(request_func('undo'))
  end

  test 'an ended game can be drawn again and reset' do
    request_func('setSetting', para: setting(size: 6))
    ended = nil
    40.times do
      legal = callback_list(request_func('redraw')).select { |call| call['func'] == 'DrawSingle' && call['param4'] > 0 }
      break if legal.empty?
      ended = request_func('reversiPlay', y: legal.first['param1'], x: legal.first['param2'])
    end
    result = callback_list(ended).select { |call| call['func'] == 'ViewMsgDlg' }.last
    counted = callback_list(ended).find { |call| call['func'] == 'GameResult' }
    assert_includes [0, 1, 2], counted['param1']
    assert_equal [0, 0], counted.values_at('param2', 'param3')
    assert_equal 'ゲーム終了', result['param1']
    redrawn = request_func('redraw')
    repeated = callback_list(redrawn).select { |call| call['func'] == 'ViewMsgDlg' }
    assert_equal [result], repeated
    reset = request_func('reset')
    assert_equal 4, board(reset).size
    assert_response :success
  end

  test 'secure game cookie follows forwarded HTTPS' do
    post '/FrontController', params: { func: 'setSetting', para: setting }, headers: { 'X-Forwarded-Proto' => 'https' }
    assert_includes response.headers.fetch('Set-Cookie'), '; secure'
  end

  test 'resume continues the game with the same settings and starts one otherwise' do
    assert_equal OPENING, board(request_func('resume', para: setting))
    request_func('reversiPlay', y: 2, x: 4)
    played = board(request_func('reversiPlay', y: 2, x: 5))
    resumed = request_func('resume', para: setting)
    assert_equal played, board(resumed)
    assert_equal [[2, 5]], last_moves(resumed)
    # The page offers the legal squares of the color to move.
    assert_not_empty marks(resumed)

    assisted_off = request_func('resume', para: setting(assist: 0))
    assert_equal played, board(assisted_off)
    assert_equal [[2, 5]], last_moves(assisted_off)
    assert_empty marks(assisted_off)
    # The updated setting is saved with the game and used by the next redraw.
    assert_empty marks(request_func('redraw'))
  end

  test 'resume keeps the used undo state when settings change' do
    srand(5)
    request_func('setSetting', para: setting(mode: 0))
    request_func('reversiPlay', y: 2, x: 4)
    request_func('undo')
    resumed = request_func('resume', para: setting(mode: 0, game_spd: 1))
    assert_equal OPENING, board(resumed)
    left = callback_list(resumed).find { |call| call['func'] == 'Moves' }
    assert_equal ['', nil], left.values_at('param1', 'param2')
    result = nil
    100.times do
      current = request_func('redraw')
      legal = callback_list(current).find { |call| call['func'] == 'DrawSingle' && call['param4'] > 0 }
      current = request_func('reversiPlay', y: legal['param1'], x: legal['param2']) if legal
      result = callback_list(current).find { |call| call['func'] == 'GameResult' }
      break if result
      request_func('reversiPlay', y: 0, x: 0) unless legal
    end
    assert_not_nil result
    assert_equal 0, result['param2']
  end

  test 'resume starts a new game when a play setting changes' do
    [{ mode: 0 }, { player: 2 }, { size: 6 }, { type: 1 }].each do |changed|
      request_func('setSetting', para: setting)
      request_func('reversiPlay', y: 2, x: 4)
      resumed = request_func('resume', para: setting(**changed))
      expected = changed.key?(:size) ? OPENING_6 : OPENING
      assert_equal expected, board(resumed), changed.inspect
      assert_equal [[-1, -1]], last_moves(resumed), changed.inspect
    end
  end

  test 'resume after the game ends starts a new game' do
    request_func('setSetting', para: setting(size: 6))
    ended = false
    50.times do
      legal = callback_list(request_func('redraw')).select { |call| call['func'] == 'DrawSingle' && call['param4'] > 0 }
      if legal.empty?
        ended = true
        break
      end
      request_func('reversiPlay', y: legal.first['param1'], x: legal.first['param2'])
    end
    assert ended
    resumed = request_func('resume', para: setting(size: 6))
    assert_equal OPENING_6, board(resumed)
    assert_equal [[-1, -1]], last_moves(resumed)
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

  test 'refuses commands from other sites and leaves the game alone' do
    host! 'www.example.com'
    request_func('setSetting', para: setting)
    move = { y: 2, x: 4 }
    refused_headers = [
      { 'Origin' => 'https://evil.example' },
      { 'Origin' => 'null' },
      { 'Origin' => 'http://www.example.com.evil.example' },
      { 'Origin' => 'http://www.example.com:81' },
      { 'Origin' => 'broken origin' },
      { 'Origin' => '' },
      { 'Sec-Fetch-Site' => 'cross-site' },
      { 'Sec-Fetch-Site' => 'same-site' },
      { 'Sec-Fetch-Site' => 'cross-site', 'Origin' => 'http://www.example.com' }
    ]
    refused_headers.each do |headers|
      assert_equal REFUSED, request_func('reversiPlay', move, headers), headers.inspect
      assert_response :forbidden, headers.inspect
      assert_nil response.headers['Set-Cookie'], headers.inspect
    end
    %w[mystery setSetting].each do |func|
      assert_equal REFUSED, request_func(func, { para: setting }, { 'Origin' => 'https://evil.example' })
      assert_response :forbidden
      assert_nil response.headers['Set-Cookie']
    end

    played = request_func('reversiPlay', move)
    assert_equal '[SUCCESS]', played.fetch('auth')
    assert_equal({ [2, 4] => 1, [3, 3] => 1, [3, 4] => 1, [4, 3] => 2, [4, 4] => 1 }, board(played))
  end

  test 'accepts commands from its own page' do
    host! 'www.example.com'
    request_func('setSetting', para: setting)
    accepted_headers = [
      {},
      { 'Origin' => 'http://www.example.com' },
      { 'Origin' => 'https://www.example.com' },
      { 'Sec-Fetch-Site' => 'same-origin' },
      { 'Sec-Fetch-Site' => 'none' },
      { 'Sec-Fetch-Site' => 'same-origin', 'Origin' => 'https://evil.example' }
    ]
    accepted_headers.each do |headers|
      request_func('redraw', {}, headers)
      assert_response :success, headers.inspect
    end
  end
end

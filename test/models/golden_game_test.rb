require 'test_helper'
require 'digest'
require 'json'

class GoldenGameTest < ActiveSupport::TestCase
  FIXTURE = Rails.root.join('test/fixtures/files/golden_games.json')

  class Recorder
    attr_reader :calls

    def initialize
      @calls = []
    end

    [:ViewMsgDlg, :DrawSingle, :CurColMsg, :CurStsMsg, :Wait].each do |name|
      define_method(name) { |*args| @calls << { func: name.to_s, args: args } }
    end

    # The recording is older than these events.
    def LastMove(*) = nil
    def Moves(*) = nil
    def GameResult(*) = nil
  end

  def scenarios(seed_offset = 0)
    sizes = [6, 8, 10]
    rows = []
    [0, 1].each do |mode|
      types = mode == 0 ? [0, 1, 2, 3] : [0]
      players = mode == 0 ? [1, 2] : [1]
      types.each do |type|
        players.each do |player|
          sizes.each do |size|
            [0, 1].each do |assist|
              seeds = mode == 0 ? [17 + seed_offset, 91 + seed_offset] : [17 + seed_offset]
              # The strong CPU on a 10x10 board takes over two seconds a game; one is enough.
              next if type == 2 && size == 10 && (player != 1 || assist != 0)
              seeds = seeds.first(1) if type == 2 && size == 10
              seeds.each do |seed|
                rows << [mode, type, player, size, assist, seed]
              end
            end
          end
        end
      end
    end
    rows
  end

  def play_scene(scene)
    mode, type, player, size, assist, seed = scene
    old_seed = srand(seed)
    begin
      game = ReversiPlay.new
      game.mSetting.mMode = mode
      game.mSetting.mType = type
      game.mSetting.mPlayer = player
      game.mSetting.mMasuCnt = size
      game.mSetting.mAssist = assist
      game.mSetting.mEndAnim = 0
      recorder = Recorder.new
      game.mDelegate = recorder
      game.reset
      moves = 0
      max_moves = size * size * 2
      while game.mGameEndSts == 0 && moves < max_moves
        color = game.mCurColor
        if mode == 1 || color == player
          count = game.mReversi.getPointCnt(color)
          if count > 0
            point = game.mReversi.getPoint(color, (moves * 7 + seed) % count)
            game.reversiPlay(point.y, point.x)
          else
            game.reversiPlay(0, 0)
          end
        else
          game.reversiPlay(0, 0)
        end
        moves += 1
      end
      assert game.mGameEndSts != 0, "game exceeded #{max_moves} turns: #{scene.inspect}"
      calls = recorder.calls
      {
        scene: scene,
        turns: moves,
        black: game.mReversi.getBetCnt(1),
        white: game.mReversi.getBetCnt(2),
        game_end: game.mGameEndSts,
        callback_sha256: Digest::SHA256.hexdigest(JSON.generate(calls)),
        first_callbacks: calls.first(5)
      }
    ensure
      srand(old_seed)
    end
  end

  test 'golden games match recorded behavior' do
    if ENV['UPDATE_GOLDEN'] == '1'
      FileUtils.mkdir_p(File.dirname(FIXTURE))
      File.write(FIXTURE, JSON.pretty_generate(scenarios.map { |scene| play_scene(scene) }) + "\n")
      skip 'golden fixture updated; run again to compare'
    end
    expected = JSON.parse(File.read(FIXTURE))
    assert_not_empty expected, 'golden fixture must not be empty'
    actual = scenarios.map { |scene| play_scene(scene) }
    assert_equal expected.map { |row| row['scene'] }, actual.map { |row| row[:scene] }, 'fixture scene list differs'
    assert_equal expected, JSON.parse(JSON.generate(actual))
  end

  test 'same seed repeats and another seed changes at least one game' do
    scenes = scenarios.select { |scene| scene[0] == 0 && scene[3] == 6 }
    first = scenes.map { |scene| play_scene(scene) }
    assert_equal(first, scenes.map { |scene| play_scene(scene) })
    other = scenes.map { |scene| play_scene([*scene[0..4], scene[5] + 1]) }
    assert first.zip(other).any? { |a, b| a != b }, 'changing the CPU seed should change a recorded game'
  end
end

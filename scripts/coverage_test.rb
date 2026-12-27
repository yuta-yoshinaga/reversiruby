require "minitest/autorun"
require_relative "coverage"

class CoverageGateTest < Minitest::Test
  def test_exact_minimum_passes_and_below_fails
    path = "/myapp/app/models/Test.rb"
    assert CoverageGate.evaluate({ path => Array.new(100, 1).tap { |a| a[0, 20] = Array.new(20, 0) } }, [path], exceptions: {}).first
    refute CoverageGate.evaluate({ path => Array.new(100, 1).tap { |a| a[0, 21] = Array.new(21, 0) } }, [path], exceptions: {}).first
  end

  def test_exception_table
    path = "/myapp/app/models/Reversi.rb"
    other = "/myapp/app/models/ReversiPlay.rb"
    reversi_77 = Array.new(100, 1).tap { |a| a[0, 23] = Array.new(23, 0) }
    reversi_76 = Array.new(100, 1).tap { |a| a[0, 24] = Array.new(24, 0) }
    play_50 = Array.new(100, 1).tap { |a| a[0, 50] = Array.new(50, 0) }
    assert CoverageGate.evaluate({ path => reversi_77, other => play_50 }, [path, other]).first
    ok, = CoverageGate.evaluate({ path => reversi_76, other => play_50 }, [path, other])
    refute ok
  end

  def test_reversi_play_exact_minimum_passes_and_below_fails
    path = "/myapp/app/models/ReversiPlay.rb"
    other = "/myapp/app/models/Reversi.rb"
    at_minimum = Array.new(100, 1).tap { |a| a[0, 50] = Array.new(50, 0) }
    below = Array.new(100, 1).tap { |a| a[0, 51] = Array.new(51, 0) }
    assert CoverageGate.evaluate({ path => at_minimum, other => [1] }, [path, other]).first
    refute CoverageGate.evaluate({ path => below, other => [1] }, [path, other]).first
  end

  def test_unloaded_model_fails
    ok, messages = CoverageGate.evaluate({ "unused" => [1] }, ["/myapp/app/models/Missing.rb"], exceptions: {})
    refute ok
    assert_includes messages.join(" "), "not loaded"
  end

  def test_unloaded_non_model_is_display_only
    ok, messages = CoverageGate.evaluate({ "unused" => [1] }, ["/myapp/app/controllers/missing.rb"], exceptions: {})
    assert ok
    assert_includes messages.join(" "), "not loaded (display only)"
  end

  def test_empty_results_fail
    refute CoverageGate.evaluate({}, ["/myapp/app/models/X.rb"], exceptions: {}).first
  end

  def test_missing_exception_file_fails
    ok, messages = CoverageGate.evaluate({ "unused" => [1] }, [], exceptions: { "app/models/Gone.rb" => 50 })
    refute ok
    assert_includes messages.join(" "), "exception file missing"
  end

  def test_test_failure_status_is_preserved
    ok, = CoverageGate.evaluate({ "x" => [1] }, [], root: "", test_status: 7)
    refute ok
  end
end

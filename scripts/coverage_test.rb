require "minitest/autorun"
require_relative "coverage"

class CoverageGateTest < Minitest::Test
  def test_exact_minimum_passes_and_below_fails
    path = "/myapp/app/models/Test.rb"
    assert CoverageGate.evaluate({ path => Array.new(100, 1).tap { |a| a[0, 20] = Array.new(20, 0) } }, [path], exceptions: {}).first
    refute CoverageGate.evaluate({ path => Array.new(100, 1).tap { |a| a[0, 21] = Array.new(21, 0) } }, [path], exceptions: {}).first
  end

  def test_exception_lowers_the_minimum_for_one_file_only
    listed = "/myapp/app/models/Listed.rb"
    other = "/myapp/app/models/Other.rb"
    exceptions = { "app/models/Listed.rb" => 50 }
    at_50 = Array.new(50, 1) + Array.new(50, 0)
    at_49 = Array.new(49, 1) + Array.new(51, 0)
    assert CoverageGate.evaluate({ listed => at_50, other => [1] }, [listed, other], exceptions: exceptions).first
    refute CoverageGate.evaluate({ listed => at_49, other => [1] }, [listed, other], exceptions: exceptions).first
    refute CoverageGate.evaluate({ listed => at_50, other => at_50 }, [listed, other], exceptions: exceptions).first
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

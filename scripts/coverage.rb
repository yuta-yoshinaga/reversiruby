require "coverage"

module CoverageGate
  DEFAULT_MINIMUM = 80
  EXCEPTIONS = {}.freeze

  # Each line reports only its first run, because counting every run makes the CPU search very slow.
  def self.lines(results)
    results.to_h do |path, result|
      counts = Coverage.line_stub(path)
      result.fetch(:oneshot_lines).each { |line| counts[line - 1] = 1 }
      [path, counts]
    end
  end

  def self.evaluate(results, files, root: "/myapp/app", minimum: DEFAULT_MINIMUM, exceptions: EXCEPTIONS, test_status: 0)
    return [false, ["coverage results are empty"]] if results.nil? || results.empty?

    messages = []
    ok = test_status == 0
    messages << "tests failed with status #{test_status}" unless test_status == 0
    exceptions.each_key do |key|
      absolute = File.join("/myapp", key)
      unless files.include?(absolute)
        messages << "exception file missing: #{key}"
        ok = false
      end
    end
    files.each do |path|
      rel = path.sub(%r{\A#{Regexp.escape(root)}/?}, "")
      key = "app/#{rel}"
      if !rel.start_with?("models/")
        if results.key?(path)
          counts = results[path].compact
          percent = counts.empty? ? 100.0 : counts.count { |count| count.to_i > 0 } * 100.0 / counts.length
          messages << format("%s: %.1f%% (display only)", key, percent)
        else
          messages << "#{key}: not loaded (display only)"
        end
        next
      end
      threshold = exceptions.fetch(key, minimum)
      unless results.key?(path)
        messages << "#{key}: not loaded (0%, minimum #{threshold}%)"
        ok = false
        next
      end
      counts = results[path]
      lines = counts.compact
      percent = lines.empty? ? 100.0 : lines.count { |count| count.to_i > 0 } * 100.0 / lines.length
      messages << format("%s: %.1f%% (minimum %d%%)", key, percent, threshold)
      ok = false if percent < threshold
    end
    [ok, messages]
  end
end

if $PROGRAM_NAME != __FILE__ && ARGV.any? { |arg| arg == "test" || arg.end_with?("_test.rb") }
  Coverage.start(oneshot_lines: true)
  at_exit do
    test_status = $!.is_a?(SystemExit) ? $!.status : ($!.nil? ? 0 : 1)
    at_exit do
      files = Dir.glob("/myapp/app/**/*.rb")
      results = CoverageGate.lines(Coverage.result.slice(*files))
      ok, messages = CoverageGate.evaluate(results, files, test_status: test_status)
      messages.each { |message| warn message }
      exit 1 unless ok
    end
  end
end

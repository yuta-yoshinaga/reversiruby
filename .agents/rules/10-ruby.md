---
trigger: always_on
---
# Ruby Rules

- Run `scripts/lint.sh` and resolve new Lint and Security findings. Do not add `.rubocop_todo.yml` entries.
- Run tests with `scripts/test.sh [test-file]`; Ruby is not installed on the host.
- Coverage is line coverage, with an 80% default for `app/models` and exceptions in `scripts/coverage.rb`.
- Keep tests deterministic. `ReversiPlay.rb` uses `rand`; arrange board states with confirmed helpers such as `setMasuStsForcibly` from `app/models/Reversi.rb`.
- Compare expected values with `assert_equal`. Avoid tests that set `res = true` and assert only `res`.
- Preserve CRLF and tab indentation in `ReversiConst.rb`, `ReversiPlay.rb`, and `ReversiSetting.rb`.
- `Marshal.load` restores session data. Never pass user input to it; changing model instance variables can break saved sessions.

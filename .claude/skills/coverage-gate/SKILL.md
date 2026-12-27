---
name: coverage-gate
description: Measure Ruby line coverage with the repository coverage command and explain its limits.
allowed-tools: Read, Grep, Glob, Bash
argument-hint: ""
---

# Coverage Gate

Run the repository command:

```bash
scripts/coverage.sh
```

Coverage is line coverage, not branch coverage. The default minimum is 80%. The exceptions listed in `scripts/coverage.rb` are `Reversi.rb` at 77% and `ReversiPlay.rb` at 50%; do not lower the minimum. Add tests to reach 80%, then remove the exceptions.

Coverage only shows that a line ran. A test such as `res = true; assert res` always passes and checks no behavior, so coverage is not evidence that the code was meaningfully tested. Use assertions against expected results and targeted mutation checks to establish that a test detects a regression.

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

Coverage is line coverage, not branch coverage. Every file in `app/models` needs 80%. Do not lower the minimum or add exceptions in `scripts/coverage.rb`; add tests instead.

Coverage only shows that a line ran. A test such as `res = true; assert res` always passes and checks no behavior, so coverage is not evidence that the code was meaningfully tested. Use assertions against expected results and targeted mutation checks to establish that a test detects a regression.

---
name: mutation-proof
description: Prove a Minitest detects a targeted Ruby code change by running it once with a literal mutation and again after byte-exact restoration.
allowed-tools: Read, Grep, Glob, Bash
argument-hint: "<file> <old-literal> <new-literal> -- <test command...>"
---

# Mutation Proof

Use this after adding a test that claims to cover a behavior:

```bash
bash .claude/skills/mutation-proof/scripts/mutate.sh app/models/ReversiHistory.rb '@point.x = -1' '@point.x = 0' -- scripts/test.sh test/models/ReversiHistory_test.rb
```

Choose a mutation that breaks the behavior asserted by the test. The literal must match exactly once; zero or multiple matches abort. The script restores the original bytes before the second run and on interruption, including CRLF files.

`PROVEN` means the mutated run failed with at least one Minitest failure or error, and the restored run passed. `NOT PROVEN` means the test passed under mutation. `BROKEN BASELINE` means the restored test failed. A nonzero mutation run with zero runs or no Minitest summary is `INCONCLUSIVE`, since the test process may not have started correctly. More than the default three failures plus errors triggers a collateral failure warning. Set `MUTATION_MAX_FAILURES` to change that threshold.

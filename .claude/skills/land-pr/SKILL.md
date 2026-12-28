---
name: land-pr
description: Verify required CI checks for a PR (head SHA and completed checks). Use when checking whether a PR is ready to merge.
allowed-tools: Read, Grep, Glob, Bash
argument-hint: "<pr-number>"
---

# Land PR

Run the read-only gate and review its output:

```sh
bash .claude/skills/land-pr/scripts/merge-gate.sh <pr-number> [expected-head-sha]
```

The gate checks that the PR head matches the expected commit, no checks are pending or failing, and the required `Hook Tests`, `Rails Checks`, `Deploy Image`, and `Shared Page` checks all exist with bucket `pass`.

Read all review comments, including inline comments, and confirm whether outdated comments were addressed:

```sh
gh pr view <pr-number> --json comments --jq '.comments[].body'
gh api repos/{owner}/{repo}/pulls/<pr-number>/comments --jq '.[]|"\(.path):\(.line // "outdated")\n\(.body)\n---"'
```

If any gate condition fails, stop and report it. The gate script is read-only and never merges.

Merge only when the user has explicitly instructed you to merge this PR in the current session. Without that instruction, report the gate result and stop. The gate script itself never merges.

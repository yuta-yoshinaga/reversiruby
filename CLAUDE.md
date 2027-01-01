# ReversiRuby

## Overview

ReversiRuby is a small Rails 8.1 web app for Reversi. Rails serves `public/index.html` at `/`. `POST /FrontController` is handled by `app/controllers/front_controller_controller.rb`; `func` may be `setSetting`, `resume`, `reset`, `redraw`, `reversiPlay`, or `undo`. Settings that the game does not support get a 400, and a command for a game the browser no longer has gets a 409. Commands from other sites get a 403, checked with `Sec-Fetch-Site` or, when absent, by comparing `Origin` with `Host`. The response contains JSON callbacks for the browser. The controller is the `ReversiPlay` delegate and collects `ViewMsgDlg`, `DrawSingle`, `CurColMsg`, `CurStsMsg`, `Wait`, `LastMove`, `Moves`, and `GameResult` calls as callbacks.

There is no database and no session. `ReversiSave` writes the game, also a finished one, as settings and moves into the cookie `reversi-game`, and replays the moves on every request, so games survive a restart or a deploy. The cookie is not signed, because the server makes a new secret at each start: treat it as hostile input. Its first field is a format number. Changing the fields needs a new number, and code that keeps reading the one before it.

## Requirements

- Docker, `jq`, and Python 3. Ruby is not needed on the host.
- Do not use `make`.
- The first script run builds the Docker image and can take a few minutes.

## Commands

```sh
scripts/test.sh [test/models/Reversi_test.rb]
scripts/lint.sh
scripts/coverage.sh
scripts/scripts-test.sh
scripts/hooks-test.sh   # after editing .claude/ or .agents/
scripts/shared-hooks.sh check  # compare the shared hooks with the repo-standards commit they came from
scripts/api-docs.sh     # build the API docs in _site/; a missing description fails
scripts/smoke.sh        # start a real server and check that a game can be saved
scripts/smoke-image.sh <image>  # check a deploy image using its default command
scripts/check.sh        # run all checks except shared-page.sh and shared-hooks.sh, which need the network
scripts/dev.sh <command>  # run an arbitrary command in the container
scripts/shared-page.sh check  # compare public/ with the reversigo release it came from
scripts/run.sh          # serve at http://127.0.0.1:3000
```

## Architecture

- `Reversi.rb` implements the board and rules. `ReversiBoard.rb` is a small, fast version of them for replaying moves; a test compares the two.
- `ReversiPlay.rb` manages turns, undo, and CPU play. `ReversiSave.rb` turns a game into the cookie text and back.
- `ReversiSearch.rb` looks ahead for the strong (`mType` 2) and the fairly strong (3) CPU. Its budget counts work, not time, and sets both the strength and the reply time; it relies on YJIT, which is on in production.
- `ReversiConst.rb`, `ReversiHistory.rb`, `ReversiPoint.rb`, and `ReversiSetting.rb` hold constants, history, point, and settings logic.
- Model filenames use CamelCase. Zeitwerk loads them, so each file name must match its class name exactly.
- The app serves its page and assets directly from `public/`; there is no asset pipeline, and Action Mailer, Active Job, and Action Cable are not loaded. The deploy image runs in production and generates `SECRET_KEY_BASE` at startup when it is unset. `scripts/run.sh` uses development.

## API documentation

`app/` is documented with YARD comments. `.github/workflows/api-docs.yml` builds them on every pull request to `develop`, and publishes https://yuta-yoshinaga.github.io/reversiruby/ on every push to it. A YARD warning, or a class, method, constant, or attribute without a description, also a private one, fails the build. `.yardopts` holds the options, `docs/api.md` is the first page, and `docker/dev/yard/` has the gems. Do not commit `_site/`.

## Testing and lint

Coverage is line coverage. Every file in `app/models` needs 80%. Do not lower the threshold or add exceptions. RuboCop runs only Lint and Security; existing findings are recorded in `.rubocop_todo.yml`. Do not add new todo entries.

CPU play uses `rand`. Make deterministic tests by arranging the board directly with confirmed helpers such as `setMasuStsForcibly` in `app/models/Reversi.rb`. Tests compare values with `assert_equal`.

`test/models/golden_game_test.rb` replays full games and compares them with a recording. The games of the level weak and of two players were recorded on Ruby 2.6, those of normal after the fix of `checkEdge`, and the others with the search. If it fails, game behavior changed. Rerecord with `scripts/dev.sh env UPDATE_GOLDEN=1 bundle exec rails test test/models/golden_game_test.rb` only when that change is intended.

## File care

The page (`public/index.html`, `public/manifest.json`, and `public/js`, `css`, `images`, `fonts`) is a copy from [reversigo](https://github.com/yuta-yoshinaga/reversigo). Fix the page there, not here. `scripts/shared-page.version` names the release. To move to another release, run `scripts/shared-page.sh sync <tag>`; it replaces those files and sets the start line of `index.html`. The CI job Shared Page fails when the copy differs. The page speaks the older form of the contract through `dialect: 'legacy'`; `features` names what this server supports beyond it. When the server learns more, add it to the start line in `scripts/shared-page.sh`.

The agent safety hooks listed in `.claude/hooks/shared-hooks.manifest` are copies from [repo-standards](https://github.com/yuta-yoshinaga/repo-standards). Fix them there, not here. `scripts/shared-hooks.conf` names the commit. To move to another commit on its `main` branch, run `scripts/shared-hooks.sh sync <40-digit SHA>` and read the diff. The CI job Hook Tests fails when a copy differs. Put checks that only this repository needs in a separate hook.

`app/models/ReversiConst.rb`, `app/models/ReversiPlay.rb`, and `app/models/ReversiSetting.rb` use CRLF on every line and tabs for indentation. Preserve both; do not normalize line endings or indentation.

Render production (`reversiruby`) uses the root Dockerfile for automatic deployment. There is no development site; the CI job Deploy Image builds the same image and checks it on every pull request. The Dockerfiles use Ruby 4.0. The root one installs the gems in the full image and runs the server from the slim one, without compilers and not as root; a gem that needs a system library at run time needs it there too. The service deploys only when a commit pushed to `master` changes a file that the site uses. Its build filter lists `Dockerfile`, `.dockerignore`, `Gemfile`, `Gemfile.lock`, `entrypoint.sh`, `config.ru`, `Rakefile`, `app/**`, `bin/**`, `config/**`, and `public/**`. When the image needs another file, add it to the filter, or a change to it is not deployed and nothing reports it. `render services update <service ID> --confirm` replaces the list, and removes it when the command does not name it, also when only another setting should change. So always pass `--health-check-path /up` and every `--build-filter-path` together, and compare the settings of the service before and after.

After changing the production image, verify with `docker build` and `scripts/smoke-image.sh`.

`/version` reports `RENDER_GIT_COMMIT` for production deploy verification. `scripts/verify-deploy.sh` waits for Render to run the expected commit or one with the same site files. `scripts/browser-test.sh <image>` runs reversigo's live browser test against a deploy image; CI runs it in Deploy Image.

## Updates

Renovate (`renovate.json`) opens weekly pull requests for gem, Ruby image, and GitHub Actions updates. It pins the Ruby images to a digest, so Debian fixes under the same tag arrive as pull requests too. Dependabot opens only security fixes, which is a repository setting. Version Watch opens an issue for new Ruby or Rails series starting at X.Y.1 and upcoming support deadlines. Shared Page Update checks the latest reversigo release weekly and opens a pull request; if an update stops, it opens an issue. Closing a pull request skips that release, and the workflow never merges it. None of them merges changes. No pull request check runs `release-tag.yml`, so review its action updates by hand. Schedules in public repositories stop after 60 days without activity and must be restarted from the Actions page.

## Git workflow

- `develop` is the default branch and pull request target.
- Pushes to `master` automatically deploy production `reversiruby`, unless no file in its build filter changes. `develop` is not deployed.
- Pushing to `master` creates a tag and GitHub Release through `.github/workflows/release-tag.yml`.
- Pushes and pull request merges require the user's explicit instruction in the current session.
- Both branches require the CI and CodeQL checks. `develop` also requires `Build API Docs`; do not add it to `master`, where it does not run on pull requests. A required check that never runs blocks every merge, so change the branch protection when a job gets another name or goes away. GitHub holds back the checks of a Shared Page Update pull request until a person approves them on its page.
- Use Conventional Commits: `<type>[optional scope]: <description>`.

## Skill routing

- Coverage analysis: `coverage-gate` skill.
- Preparing and landing a pull request: `land-pr` skill. A merge needs explicit user instruction.
- Proving a test detects a regression: `mutation-proof` skill.
- Reviewing tests for assertions that do not check behavior: `vacuous-test-hunter` agent.
- Ruby rules: `.claude/rules/ruby.md`.

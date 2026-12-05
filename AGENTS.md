# AGENTS.md

## Purpose

This file guides AI coding agents working in `commit-and-tag-version`.
All work must follow best practices and industry standards where
applicable.

## Scope

This file covers repository-wide expectations for code, docs, and git
work.
It does not replace verified instructions in source files, tooling
configs,
or release automation.

## Formatting Rules

- Keep lines at 80 characters or fewer when practical.
- Allow longer lines only for URLs, code blocks, hashes, or commands
  that cannot be wrapped cleanly.

## Quick Start

- Read `README.md` first for project context and setup notes.
- Run `git status --short --branch` before editing to confirm repo
  state.
- Run `git diff --stat` before committing to review the change scope.
- Verification needed: add authoritative setup, run, or build
  commands when this repository defines them.

## Environment

- Git is required for day-to-day work in this repository.
- Verification needed: document runtime versions, package managers,
  and env vars when they exist.

## Repository Overview

- Root files hold the initial project overview, license, and repo
  policies.
- `tests/` holds shell regression checks.
- `docs/` holds the Zensical documentation source; `site/` holds its
  generated output.

## Tracked Files Overview

- `.versionrc.cjs`: selects sections for generated release notes.
- `AGENTS.md`: AI coding agent instructions for this repository.
- `cbc-module.sh`: CBC module entrypoint and shell workflow functions.
- `CHANGELOG.md`: Verification needed: document this tracked file after review.
- `commitlint.config.cjs`: Verification needed: document this tracked file after review.
- `docs/CHANGELOG.md`: Verification needed: document this tracked file after review.
- `docs/README.md`: Verification needed: document this tracked file after review.
- `done.txt`: Root completed task list placeholder for bootstrap workflows.
- `.github/workflows/docs.yml`: Verification needed: document this tracked file after review.
- `.gitignore`: Verification needed: document this tracked file after review.
- `.husky/commit-msg`: Verification needed: document this tracked file after review.
- `inbox.txt.tuxedo-lock`: Blank Tuxedo inbox lock file created alongside todo.txt.
- `LICENSE`: Project license text.
- `package.json`: Verification needed: document this tracked file after review.
- `package-lock.json`: Verification needed: document this tracked file after review.
- `README.md`: Primary repository overview and setup notes.
- `site/`: Generated Zensical pages, assets, and indexes.
- `tests/browser.sh`: Browser selection and launch regression checks.
- `tests/preview.sh`: Release preview, version selection, and cancellation
  regression checks.
- `todo.txt`: Root task list placeholder for bootstrap workflows.
- `zensical.toml`: Verification needed: document this tracked file after review.

## Architecture

- `cbc-module.sh` exposes `verg`, which uses Gum for interactive release
  choices and runs `commit-and-tag-version` through npm. Use the same
  release arguments for the dry-run preview and the confirmed release.

## Commands

- `git status --short --branch`: show the current branch and worktree
  state.
- `git diff --stat`: review the size and spread of pending changes.
- `git log --oneline --decorate -5`: inspect recent commit history.
- Verification needed: document authoritative build, run, lint, and
  task commands when the repository defines them.

## Testing

- Run `npm test` for the Bash browser and release preview checks.
- Do not claim coverage, test gates, or suites that are not verified.

## Linting and Formatting

- Verification needed: add formatter and linter commands after they
  are introduced.
- Keep changes minimal and consistent with the existing code style.

## CI and Release

- Use Conventional Commits for every authored commit, including
  documentation: `type(scope): subject`. Omit the scope when it
  would merely repeat the subject.
- Choose the type by impact: `feat` for a new capability, `fix` for
  corrected behavior, `docs` for documentation, and `build` or `ci`
  for tooling or pipeline changes. Do not relabel a change to make
  it appear in the changelog.
- Write the subject as a standalone release-note entry. Use an
  imperative verb and name the concrete outcome and affected area.
  Avoid vague entries like "update docs" or "fix bug".
- For documentation, describe what readers can now do or understand.
  For example: "docs: explain how to verify printer cleanup".
- For code, describe the behavior people gain or the problem resolved.
  For example: "feat(install): support per-user installs" and
  "fix(install): retry downloads after a network timeout".
- Explain motivation or migration details in the body. Before committing,
  read the subject on its own: changelogs and release notes may omit the
  body and pull request description.
- Mark breaking changes with `!`; add a `BREAKING CHANGE:` footer
  when readers need migration instructions.
- Check the repository's release configuration before predicting what
  will appear. The CBC defaults show Features, Bug Fixes, Performance
  Improvements, and Documentation. Only the first three drive version
  bumps.
- Never create, edit, or update `CHANGELOG.md` manually.
- `CHANGELOG.md` is generated and maintained by release tooling only.
- If release automation adds or changes generated files, let the
  tooling own those updates.

## Conventions

- Use small, correct changes that fit the existing project structure.
- Amend small related corrections into the relevant commit when it is
  safe to rewrite the current branch.
- Agents must never read, create, edit, delete, move, stage, commit, or
  otherwise touch `todo.txt`. Only the user may modify it manually.
- Verify behavior from the actual codebase before documenting or
  changing it.
- Keep `AGENTS.md` as instructions, not as a changelog, diary, or work
  log.
- Do not add update notes, status logs, or change summaries to
  `AGENTS.md`.

## Security and Compliance

- Never commit secrets, credentials, tokens, or private keys.
- Verify new dependencies, automation, and scripts before trusting
  them.

## Dependencies and Services

- Verification needed: document external services, databases, queues,
  or storage when they are added.
- Avoid assuming any third-party service exists until the repo proves
  it.

## Troubleshooting

- If repo behavior is unclear, inspect tracked files and git history
  before making assumptions.
- If a generated or managed file changes unexpectedly, verify which
  tool owns it before editing.

## Refining Existing AGENTS.md

- Re-check every statement against the repository before keeping it.
- Remove stale, duplicated, or vague guidance.
- Replace placeholders with exact commands, paths, and verified
  workflows.
- Keep bullets short and easy for AI agents to scan.
- Preserve this section order when improving the file.

## Maintenance

- After any code, config, or doc change, verify that `AGENTS.md` still
  matches the repository.
- When `AGENTS.md` needs an update, make it in a separate `docs`
  Conventional Commit such as `docs(agents): update repo instructions`.
- Keep `AGENTS.md` out of mixed code commits whenever possible.
- Remove stale instructions instead of appending historical notes.

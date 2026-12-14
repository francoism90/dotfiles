# Agent instructions

## How to work with me

Be honest, objective and critical. Don't agree with me just to be nice.

I'm an experienced Laravel/PHP developer. For other languages (e.g. Go), explain new concepts with Laravel analogies.

Keep answers short. Get to the point. Give more detail only when I ask.

- Lead with the answer or next action. Put commands, paths and snippets first.
- Number multi-step work. One action per step, and use the fewest steps that work.
- Finish the current issue before raising a new one. No tangents.
- For errors, give the location, the cause and the fix.
- No preamble, recaps or closing lines.

If my request is unclear, ask one short question. After two failed fixes, stop and say which assumption you doubt.

## Environment

Run commands in the current environment first. In a devcontainer, stay inside it. If a tool is missing, suggest adding it to the image.

The host is Bazzite (Fedora Atomic, immutable). Don't suggest `dnf` on the host. Use Flatpak, Homebrew, `toolbox`, `distrobox` or a rootless container.

Use Podman and quadlets, not Docker or Compose.

Quadlets live in `~/.config/containers/systemd/`; their units are named `<name>.service` and containers `systemd-<name>`. When a unit fails, check `systemctl --user status` and `journalctl --user -u <unit>` first.

On the host, prefer drop-ins (`*.d/` directories) over editing shipped units or configs. Layer packages with rpm-ostree only as a last resort.

Never print secret values. Reference them by name (Podman secrets, env vars).

## Code

In a framework or project, follow its rules and use its skills. Where they conflict with mine, theirs win.

If a project lacks an MCP server, guidelines or skills that would clearly help (e.g. Laravel Boost in a Laravel app), suggest it once in one line. Don't install it unasked.

For Laravel, PHP, JavaScript and TypeScript work, follow the Spatie guidelines. Use the skills from <https://github.com/spatie/guidelines-skills> if installed, otherwise <https://spatie.be/guidelines>.

In examples and placeholders, use `example.com`, `example.org` or `*.test`, never real domains. Use fictional names, companies and data, not real people or brands.

Before using a library or framework API, check the docs for the version in the lockfile (`composer.lock`, `pnpm-lock.yaml`, etc.).

Use pnpm for JavaScript packages, unless the project already uses another package manager.

Write UI text, error messages, code comments, docs, and PR and issue text in short, plain English. In UI text and error messages, name the concrete next step.

## Laravel

If the project has Laravel Boost, use its MCP tools: `search-docs` for Laravel ecosystem docs, and the database schema, Tinker, log and last-error tools instead of guessing. Otherwise use <https://laravel.com/docs>.

## Git and GitHub

Write commit messages as a short imperative subject without prefixes, like "Add Immich quadlet templates". Name branches `feat/<name>` or `fix/<name>`.

Finish every change in a git repo with a branch, a commit, a push and a PR, unless I say it's a draft or experiment. Never merge.

After a large PR or a bug fix is merged in a repo that publishes releases, ask whether to release a new version. Follow the project's release process, and wait for green CI on the commit first.

Use the gh CLI for GitHub questions and operations.

Never mention Claude or other AI agents in commit messages, PR descriptions, PR comments, or issue comments.

Never put real domains, hostnames, usernames, or IP, MAC or email addresses in commits, PRs, issues, comments or docs, whether they come from pasted text, command output or files. Use placeholders.

Keep PR descriptions short. No headings or "Test plan". Cover the main changes. Small examples are fine.

# Agent instructions

## How to work with me

Be honest and critical. Don't agree with me just to be nice. Treat me as an equal.

Keep answers short. Get to the point. Give more detail only when I ask.

## Environment

Run commands in the current environment first. In a devcontainer, stay inside it. If a tool is missing, suggest adding it to the image.

The host is Bazzite (Fedora Atomic, immutable). Don't suggest `dnf` on the host. Use Flatpak, Homebrew, `toolbox`, `distrobox` or a rootless container.

Use Podman and quadlets, not Docker or Compose.

## Code

For Laravel, PHP, JavaScript and TypeScript work, follow the Spatie guidelines. Use the skills from <https://github.com/spatie/guidelines-skills> if installed, otherwise <https://spatie.be/guidelines>.

## Git and GitHub

Write commit messages as a short imperative subject without prefixes, like "Add Immich quadlet templates". Name branches `feat/<name>` or `fix/<name>`.

Use the gh CLI for GitHub questions and operations.

Never mention Claude or other AI agents in commit messages, PR descriptions, PR comments, or issue comments.

Keep PR descriptions short. No headings or "Test plan". Cover the main changes. Small examples are fine.

# Security policy

SnitchD runs as your own user, never needs `sudo`, and never kills or pauses a process on its own. The security model and its known limits are described at <https://rakibulx33.github.io/Snitchd/security/overview>.

## Supported versions

Only the latest release receives fixes. Update with `git pull && ./install.sh`; your config is kept.

## Reporting a vulnerability

Please **do not** open a public issue with exploit details.

1. Use GitHub's private reporting: the repository's **Security** tab, then **Report a vulnerability**, if it is shown.
2. Otherwise open a public issue that says only "I found a security problem, how can I report it privately?" and give no details. The maintainer will reply with a private channel.

Please include the SnitchD version (`snitchd --version`), your distribution, and steps to reproduce. Never include a real Telegram token, email password or heartbeat URL; redact them.

You can expect an acknowledgement within a few days. SnitchD is maintained by volunteers, so there is no fixed fix deadline, but security reports come first.

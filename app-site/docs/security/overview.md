---
description: "SnitchD's security model: it runs as you, never needs sudo, never acts automatically, and protects your token."
---

# Security Overview

SnitchD watches your machine and can signal processes, and it can talk to Telegram, so it is worth knowing exactly what it is allowed to do and how it protects you. This page is the summary; the pages that follow go into detail.

## The permission model

| Question | Answer |
| --- | --- |
| **Which user does it run as?** | Your own. Cron, the optional systemd user timer and the bot service all run as you. |
| **Does it need `sudo`?** | Never. Installation writes only under your home directory. |
| **What can it signal?** | Only processes **you** own. Other users' processes are refused (unless you ran it as root, which you should not need to). |
| **Does it act on its own?** | **No.** It never kills or pauses a process automatically. Every action starts with you. |
| **What does it read?** | Kernel data in `/proc`, disk space from `df`, and its own config and state files. |
| **What does it send out?** | Alert text to Telegram (`api.telegram.org`) and/or to your mail server via `msmtp`, plus an optional ping to your heartbeat URL. |
| **Does it listen on a network port?** | No. The Telegram bot makes outgoing requests only. |

## Protections at a glance

| Area | Protection | Details |
| --- | --- | --- |
| Config file | Refuses to start if group or others can read it. Installed with mode `600`. | [Configuration and Credentials](/security/config-and-credentials) |
| Token | Passed to `curl` on standard input, never on a command line. Hidden when typed. Masked in `config get`. | [Configuration and Credentials](/security/config-and-credentials) |
| Config writes | Only 16 known keys, with strict values, because the file is run as shell code. | [Configuration File](/configuration/config-file#validation-rules) |
| State folder | Mode `700`. | [Logging Configuration](/configuration/logging) |
| Telegram control | Answers only the configured **private** chat. One-time codes and buttons. | [Telegram Access](/security/telegram-access) |
| Process control | Confirmation first, start time re-checked, critical processes refused. | [Process Control Safeguards](/security/process-safeguards) |
| Hostile input | Process names are cleaned of control characters before display or logging. | [Process Explorer](/user-guide/process-explorer#odd-process-names) |

## Security considerations (known limits)

Being honest about limits is part of security.

1. **Alert text is briefly visible to other users.** Telegram alerts (which contain the host name and process names) are given to `curl` as an argument while being sent, so other users on the same machine could see them with `ps` for a moment. On a shared machine, keep this in mind. The token itself is **not** exposed this way.
2. **The config file is code.** It is read with the shell's `source`. Anyone who can write to it can run commands as you. Keep it mode `600` in a directory only you can write to. SnitchD's own writes are restricted to safe values.
3. **A Telegram bot token is powerful.** Whoever holds it controls your bot. It can read what is sent to the bot and impersonate it. The bot only *obeys* the configured private chat, but protect the token anyway.
4. **Messages travel through Telegram's servers.** Alert text (host, process names, memory figures) is not end-to-end encrypted by SnitchD. Do not rely on alerts to carry secrets. Process names are shown; command lines are not sent in alerts.
5. **Email security is `msmtp`'s job.** Its password lives in your `~/.msmtprc`; protect that file (mode `600`).
6. **A heartbeat URL is a secret.** Anyone with it can fake "I am alive" pings.
7. **Signals are real.** `SIGKILL` gives a program no chance to save its work. SnitchD asks before it uses it.

## Reporting a security problem

Please do not post exploit details in a public issue. Contact the repository owner through GitHub and describe the problem privately first; see [Reporting Bugs](/development/reporting-bugs).

## Related

[Configuration and Credentials](/security/config-and-credentials) · [Telegram Access](/security/telegram-access) · [Process Control Safeguards](/security/process-safeguards)

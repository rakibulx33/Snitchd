---
description: Configure HEARTBEAT_URL so an outside service warns you when SnitchD or the whole machine goes silent.
---

# Heartbeat Configuration

## Why a heartbeat?

SnitchD can warn you about problems, but **nothing on a dead machine can warn you that it died**. A *heartbeat* (also called a dead-man's switch) solves this the other way round: SnitchD tells an outside service "I am alive" after every sample, and the service alerts **you** when the calls stop.

## `HEARTBEAT_URL`

| | |
| --- | --- |
| **Purpose** | A web address called after every successful sample. |
| **Default** | empty (no heartbeat) |
| **Accepted** | Empty, or an address starting with `https://` using only URL-safe characters (letters, digits and `. _ ~ : / ? & = % + -`) |

```bash
read -rsp 'Heartbeat URL: ' u; echo; printf '%s' "$u" | snitchd config set HEARTBEAT_URL; unset u
```

(Use a ping URL from a service such as healthchecks.io; the address is the service's, never invent one.)

### What happens

At the end of `snitchd sample`, SnitchD makes one `curl` request to the address with a 10-second timeout and ignores the result. A failure to reach it never breaks the sample. It is **not** called in dry-run mode.

### Choosing the service's schedule

Set the service's expected period to a little longer than your `SAMPLE_INTERVAL_MIN` (for example a 5-minute interval with a few minutes of grace). If your interval is 5 minutes and the service waits 10, one missed sample will not raise a false alarm.

### Treat the URL as a secret

Anyone who has it can send fake "I am alive" pings. SnitchD therefore:

- passes it to `curl` through standard input, never as a command-line argument,
- shows it as `set` / `not set` in `config get`,
- hides it when you type it in the dashboard.

Keep the config file at mode `600`.

**Common mistakes.** Using an `http://` address (refused); a URL with spaces or quotes (refused); forgetting that sampling must run for pings to be sent.

## Remove it

```bash
printf '' | snitchd config set HEARTBEAT_URL
```

Or in the dashboard: **F4 → Heartbeat URL → Enter**, type `-`, press `Enter`.

## Heartbeat versus built-in checks

| Mechanism | Catches | Needs |
| --- | --- | --- |
| `snitchd health` and the dashboard warning | Samples stopped, while you are looking | You to run or open it |
| Bot warning | Samples stopped, but the machine and bot still run | `snitchd bot install` |
| **Heartbeat** | The machine, network or SnitchD is down | An outside service |

See also [Heartbeat Notifications](/notifications/heartbeat-notifications).

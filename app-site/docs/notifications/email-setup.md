---
description: Send SnitchD alerts by email using msmtp, step by step, with a test at every stage.
---

# Email Setup

**Objective:** get alerts by email.

**Prerequisites:** an email account you can send from (for Gmail, an *app password*), and `sudo apt install msmtp`.

SnitchD does not talk to a mail server itself. It pipes each message into **`msmtp`**, a small mail-sending program, so `msmtp` must work on its own first.

## 1. Install msmtp

```bash
sudo apt install msmtp
```

## 2. Configure msmtp

Create `~/.msmtprc` with your provider's details. This is a generic template with placeholders; follow `msmtp`'s own documentation and your provider's instructions for the exact values.

```text
defaults
auth on
tls on
tls_trust_file /etc/ssl/certs/ca-certificates.crt

account default
host smtp.example.com
port 587
from you@example.com
user you@example.com
passwordeval "cat ~/.msmtp-password"
```

Keep the file private, because it refers to a password:

```bash
chmod 600 ~/.msmtprc
```

::: warning Use an app password, never your main password
The example SnitchD config itself recommends a Gmail app password. Store it in a file only you can read, and never commit it anywhere.
:::

## 3. Test msmtp alone

```bash
printf 'To: you@example.com\nSubject: msmtp test\n\nhello\n' | msmtp -- you@example.com
```

If that mail arrives, msmtp works. If not, fix this before involving SnitchD.

## 4. Tell SnitchD

```bash
echo you@example.com | snitchd config set EMAIL_TO
echo 1 | snitchd config set EMAIL_ENABLED
```

Or use **F4 Settings → Send email / Email address**.

## 5. Test SnitchD

```bash
snitchd test-alert
```

You should get `test alert sent` and an email with the subject `[snitchd] snitchd · myhost · 14:35` (the first line of the message, cut at 100 characters) and the full text in the body.

## How SnitchD sends

- Needs `EMAIL_ENABLED=1` and a non-empty `EMAIL_TO`.
- If `msmtp` is not installed, sending fails and the event is logged as not notified.
- The address is given to `msmtp` after `--`, so it can never be read as an option.
- Email has no buttons, so leftover and zombie alerts include the suggested command instead (e.g. `snitchd pause PID`).

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| `test alert failed` with only email enabled | Test `msmtp` by itself (step 3). Check `~/.msmtprc`, the password, and your provider's rules. |
| Email lands in spam | Add the sender to your contacts, or check your provider's SPF/DKIM guidance. |
| Nothing is sent from cron but works in a terminal | `msmtp` must find `~/.msmtprc` in cron's environment. Use the default account file in your home directory. |
| `EMAIL_TO` is refused | Use a plain address like `you@example.com`. |

More: [Missing Notifications](/troubleshooting/notifications).

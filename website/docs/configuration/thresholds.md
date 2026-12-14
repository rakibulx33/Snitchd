---
description: "Reference for the seven alert limits: memory, swap, CPU, disk, one process, and leftover CPU and RAM."
---

# Monitoring Thresholds

Thresholds decide when SnitchD raises an alert. Each rule and its alert text is described in [Alert Types](/notifications/alert-types).

::: info Setting a value
Examples use `snitchd config set KEY` (value on standard input), or change them on dashboard screen **F4**.
:::

## `MEM_AVAIL_MIN_PCT`

| | |
| --- | --- |
| **Purpose** | Alert when **available** RAM drops below this percent of total. |
| **Default** | `10` |
| **Accepted** | Number 0 to 100, up to two decimals. |
| **Rule** | `low_memory` (high) |

```bash
echo 15 | snitchd config set MEM_AVAIL_MIN_PCT
```

**Explanation.** "Available" is memory the kernel can give to programs without swapping, so a healthy machine can show little *free* memory. The alert fires when available % is below the limit, at once (no second sample needed).

**Common mistakes.** Thinking the value is "used %" (it is the opposite: raising it makes alerts *more* frequent). Setting it to `0` disables the alert in effect, since available % cannot go below zero.

## `SWAP_USED_MAX_PCT`

| | |
| --- | --- |
| **Purpose** | Alert when swap is fuller than this percent. |
| **Default** | `50` |
| **Accepted** | Number 0 to 100, up to two decimals. |
| **Rule** | `swap_pressure` (medium) |

```bash
echo 70 | snitchd config set SWAP_USED_MAX_PCT
```

**Explanation.** Heavy swap use means the machine is running out of RAM. Machines **without swap** are skipped (the rule needs a non-zero swap total).

**Common mistakes.** Expecting an alert on a machine with no swap.

## `CPU_MAX_PCT`

| | |
| --- | --- |
| **Purpose** | Alert when total CPU use stays above this percent. |
| **Default** | `90` |
| **Accepted** | Number 0 to 100, up to two decimals. |
| **Rule** | `cpu_high` (medium) |

```bash
echo 80 | snitchd config set CPU_MAX_PCT
```

**Explanation.** It must be exceeded in **two samples in a row**, so one spike does not alert. With the default 5-minute interval that means roughly five minutes of sustained load.

**Common mistakes.** Expecting an alert after one busy sample. Note that the dashboard banner turns red on a single sample above the limit, while the alert message needs two.

## `DISK_USED_MAX_PCT`

| | |
| --- | --- |
| **Purpose** | Alert when a local disk is fuller than this percent. |
| **Default** | `90` |
| **Accepted** | Number 0 to 100, up to two decimals. |
| **Rule** | `disk_full` (high) |

```bash
echo 85 | snitchd config set DISK_USED_MAX_PCT
```

**Explanation.** Uses `df -P -l` and ignores `tmpfs`, `devtmpfs`, `squashfs`, `overlay` and `efivarfs` filesystems. Only the **fullest** disk is reported, with its mount point and free space. A hung network disk cannot block it (5-second timeout, and only local disks are listed).

**Common mistakes.** Expecting network or temporary filesystems to be checked.

## `PROC_RSS_MAX_MB`

| | |
| --- | --- |
| **Purpose** | A single process using more resident memory than this is a "RAM hog". |
| **Default** | `2048` (MiB) |
| **Accepted** | Whole number, up to 7 digits. |
| **Rule** | `ram_hog` (medium) |

```bash
echo 4096 | snitchd config set PROC_RSS_MAX_MB
```

**Explanation.** Only the biggest process of each sample is checked. The alert names it and suggests `snitchd kill PID`.

**Common mistakes.** Using GiB instead of MiB (`4` means 4 MiB, which would alert constantly).

## `LEFTOVER_CPU_PCT`

| | |
| --- | --- |
| **Purpose** | A leftover program (see [Orphan Processes](/user-guide/orphan-processes)) is reported above this CPU percent. |
| **Default** | `5` |
| **Accepted** | Whole number (no decimals), up to 7 digits. |
| **Rule** | `leftover` (low) |

```bash
echo 10 | snitchd config set LEFTOVER_CPU_PCT
```

**Explanation.** CPU is measured between two samples. Either this limit **or** `LEFTOVER_RSS_MB` triggers the alert.

**Common mistakes.** Typing a decimal such as `2.5`. This setting must be a whole number.

## `LEFTOVER_RSS_MB`

| | |
| --- | --- |
| **Purpose** | ...or a leftover program holding more memory than this. |
| **Default** | `200` (MiB) |
| **Accepted** | Whole number, up to 7 digits. |
| **Rule** | `leftover` (low) |

```bash
echo 500 | snitchd config set LEFTOVER_RSS_MB
```

**Explanation.** Catches a forgotten program that is idle but large. The leftover rule needs the same process in two samples in a row.

**Common mistakes.** Setting it very low: nearly every forgotten terminal program will qualify.

## Choosing sensible values

| Goal | Try |
| --- | --- |
| Fewer, more serious alerts | Memory `7`, CPU `95`, swap `70` |
| Earlier warnings | Memory `20`, CPU `80`, swap `30` |
| A small server with 1 GiB RAM | `PROC_RSS_MAX_MB=512` |

Change one value at a time and watch [History](/user-guide/history) to see how often it fires.

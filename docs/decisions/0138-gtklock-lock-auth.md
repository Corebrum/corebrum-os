# 0138. gtklock lock-auth helper

Date: 2026-12-01
Status: Accepted

## Context

Super+Escape and idle autolock run gtklock 4. It checks the account password through PAM as the logged-in user. greetd checks the same password as root during login. On some installs, including this Jetson reference image, the setgid `unix_chkpwd` helper cannot verify the caller's password, so gtklock reports login failed while greetd still accepts `nvidia` / `nvidia`.

## Decision

- The desktop profile builds `/usr/local/sbin/corebrum-lock-auth`, mode `4755`, before gtklock. It reads one password line on stdin and runs PAM as root for `getuid()` only.
- The gtklock 4 source build copies `scripts/desktop/gtklock-auth.c` over upstream `auth.c`. When the helper is executable, gtklock runs that binary instead of calling PAM directly in the session uid.
- Noble and resolute both build gtklock 4 from source with this auth layer. Resolute no longer installs archive gtklock from apt.

## Consequences

After `sudo corebrum install desktop` on a machine that showed the lock mismatch, Super+Escape and autolock accept the same account password as the greetd login. Existing installs that already built gtklock need another desktop install so the helper and rebuilt gtklock land on disk.

The first `gtklock-auth.c` helper pipe used `PIPE_PARENT` and `PIPE_CHILD` like gtklock's status pipes. Password bytes must use the kernel read and write ends the other way round, or `corebrum-lock-auth` never receives stdin and unlock always fails. The installer keeps a gtklock auth checksum under `/usr/local/share/corebrum/` so a gtklock rebuild runs when that source changes.
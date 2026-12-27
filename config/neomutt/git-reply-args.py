"""Print the git send-email command for replying to the mail on stdin.

Bound to "gr" in neomutt (machines/*/email.nix). The command is also put on
the clipboard, minus the patch argument, so it can be pasted into a shell
and completed there. Arguments are own addresses to keep out of To/Cc.
"""

import base64
import email
import email.policy
import os
import shlex
import subprocess
import sys


def addresses(msg, *headers):
    return [a for h in headers for v in msg.get_all(h, []) for a in v.addresses]


def copy(text):
    data = text.encode()
    try:
        if os.environ.get("TMUX"):
            subprocess.run(["tmux", "load-buffer", "-w", "-"], input=data, check=True)
        else:
            # OSC 52, for terminals that take it without tmux in between.
            with open("/dev/tty", "wb") as tty:
                tty.write(b"\033]52;c;" + base64.b64encode(data) + b"\a")
    except (OSError, subprocess.CalledProcessError) as err:
        print(f"not copied: {err}", file=sys.stderr)


def main():
    own = {a.lower() for a in sys.argv[1:]}
    msg = email.message_from_binary_file(sys.stdin.buffer, policy=email.policy.default)
    msgid = (msg["Message-ID"] or "").strip()
    if not msgid:
        sys.exit("no Message-ID header")

    # Reply to all: the author in To, everyone else in Cc.
    seen = set(own)
    args = [f"--in-reply-to={shlex.quote(msgid)}"]
    for flag, group in (
        ("--to", addresses(msg, "Reply-To") or addresses(msg, "From")),
        ("--cc", addresses(msg, "To", "Cc")),
    ):
        for addr in group:
            if addr.addr_spec.lower() not in seen:
                seen.add(addr.addr_spec.lower())
                args.append(f"{flag}={shlex.quote(str(addr))}")

    command = " ".join(["git send-email", *args])
    copy(command + " ")
    print(command)


main()

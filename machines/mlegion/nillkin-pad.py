"""The Nillkin Cube Pocket Keyboard 2's pad as a multitouch touchpad.

The pad's HID descriptor names its fingers by Transducer Index where the kernel wants Contact ID, so
hid-generic drives it and its evdev node reads as a one-finger touchscreen. This replays the raw
reports through uinput and grabs that node. Usage: nillkin-pad.py /dev/hidrawN
"""
import fcntl
import glob
import os
import select
import struct
import sys
import time

EV_SYN, EV_KEY, EV_ABS = 0, 1, 3
BTN_LEFT, BTN_FINGER, BTN_TOUCH, BTN_2TAP, BTN_3TAP, BTN_4TAP = 0x110, 0x145, 0x14a, 0x14d, 0x14e, 0x14f
ABS_X, ABS_Y, MT_SLOT, MT_X, MT_Y, MT_ID = 0, 1, 0x2f, 0x35, 0x36, 0x39
UI_DEV_CREATE, UI_DEV_SETUP, UI_ABS_SETUP = 0x5501, 0x405c5503, 0x401c5504
UI_SET_EVBIT, UI_SET_KEYBIT, UI_SET_ABSBIT, UI_SET_PROPBIT = 0x40045564, 0x40045565, 0x40045567, 0x4004556e
EVIOCGRAB = 0x40044590
PROP_POINTER, PROP_BUTTONPAD = 0, 2
# From the descriptor: logical maxima, and units per mm.
XMAX, YMAX, RES = 1887, 2015, 20
REPORT, LENGTH, SLOTS = 6, 20, 4
# The pad reports every 10 ms while a finger is down, and sometimes skips the report that lifts it.
STUCK = 0.1


def fingers(report):
    """Per slot, (x, y) of a finger that is down, else None. Report 6 is: id, scan time u16,
    buttons u8, then per finger a byte of tip | confidence << 1 | index << 2 and x, y in 12 bits each."""
    out = []
    for i in range(SLOTS):
        flags, lo, mid, hi = report[4 + 4 * i: 8 + 4 * i]
        v = lo | mid << 8 | hi << 16
        # The pad counts Y from its bottom edge.
        out.append((v & 0xfff, YMAX - (v >> 12)) if flags & 3 == 3 else None)
    return out


assert fingers(bytes.fromhex('062c010003fe3150071a1435080000000c000000')) == [(510, 732), (1050, 1166), None, None]


def touchscreen(hidraw):
    """The evdev node the kernel made for the pad; it shows up a moment after the hidraw node."""
    pattern = f'/sys/class/hidraw/{os.path.basename(hidraw)}/device/input/input*'
    for _ in range(20):
        for dev in glob.glob(pattern):
            if open(dev + '/name').read().strip().endswith('Touchpad'):
                return '/dev/input/' + os.path.basename(glob.glob(dev + '/event*')[0])
        time.sleep(0.1)
    sys.exit('no Touchpad input node beside ' + hidraw)


def touchpad():
    ui = os.open('/dev/uinput', os.O_WRONLY)
    for e in (EV_KEY, EV_ABS):
        fcntl.ioctl(ui, UI_SET_EVBIT, e)
    for k in (BTN_LEFT, BTN_FINGER, BTN_TOUCH, BTN_2TAP, BTN_3TAP, BTN_4TAP):
        fcntl.ioctl(ui, UI_SET_KEYBIT, k)
    for prop in (PROP_POINTER, PROP_BUTTONPAD):
        fcntl.ioctl(ui, UI_SET_PROPBIT, prop)
    for code, hi, res in ((ABS_X, XMAX, RES), (ABS_Y, YMAX, RES), (MT_X, XMAX, RES), (MT_Y, YMAX, RES),
                          (MT_SLOT, SLOTS - 1, 0), (MT_ID, 65535, 0)):
        fcntl.ioctl(ui, UI_SET_ABSBIT, code)
        fcntl.ioctl(ui, UI_ABS_SETUP, struct.pack('H2x6i', code, 0, 0, hi, 0, 0, res))
    name = b'Cube Pocket Keyboard 2 Multitouch'
    fcntl.ioctl(ui, UI_DEV_SETUP, struct.pack('4H80sI', 5, 0x21ce, 0xb907, 1, name, 0))
    fcntl.ioctl(ui, UI_DEV_CREATE)
    return ui


def main(hidraw):
    raw = os.open(hidraw, os.O_RDONLY)
    old = os.open(touchscreen(hidraw), os.O_RDONLY)
    fcntl.ioctl(old, EVIOCGRAB, 1)
    ui = touchpad()
    ids = [-1] * SLOTS
    next_id = 0
    buttons = 0
    while True:
        down = any(i >= 0 for i in ids)
        if select.select([raw], [], [], STUCK if down else None)[0]:
            try:
                report = os.read(raw, 64)
            except OSError:
                return
            if len(report) != LENGTH or report[0] != REPORT:
                continue
        else:
            report = bytes([REPORT, 0, 0, buttons]) + bytes(4 * SLOTS)
        buttons = report[3]
        ev, first = [], None
        for slot, at in enumerate(fingers(report)):
            if at:
                ev.append((EV_ABS, MT_SLOT, slot))
                if ids[slot] < 0:
                    ids[slot] = next_id = (next_id + 1) % 65536
                    ev.append((EV_ABS, MT_ID, ids[slot]))
                ev += [(EV_ABS, MT_X, at[0]), (EV_ABS, MT_Y, at[1])]
                first = first or at
            elif ids[slot] >= 0:
                ids[slot] = -1
                ev += [(EV_ABS, MT_SLOT, slot), (EV_ABS, MT_ID, -1)]
        n = sum(i >= 0 for i in ids)
        ev += [(EV_KEY, BTN_TOUCH, n > 0), (EV_KEY, BTN_FINGER, n == 1), (EV_KEY, BTN_2TAP, n == 2),
               (EV_KEY, BTN_3TAP, n == 3), (EV_KEY, BTN_4TAP, n == 4), (EV_KEY, BTN_LEFT, buttons & 3 != 0)]
        if first:
            ev += [(EV_ABS, ABS_X, first[0]), (EV_ABS, ABS_Y, first[1])]
        ev.append((EV_SYN, 0, 0))
        os.write(ui, b''.join(struct.pack('qqHHi', 0, 0, t, c, v) for t, c, v in ev))


if __name__ == '__main__':
    main(sys.argv[1])

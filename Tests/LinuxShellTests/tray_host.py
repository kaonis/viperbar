#!/usr/bin/env python3
"""Exercise the actual tray executable on a private D-Bus and a virtual display."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

WATCHER = "org.kde.StatusNotifierWatcher"
ITEM = "org.kde.StatusNotifierItem"
PROPERTIES = "org.freedesktop.DBus.Properties"
APP = "com.kaonis.ViperBar"
SAVER = "org.freedesktop.ScreenSaver"
LOGIN = "org.freedesktop.login1"


class ScreenSaver(dbus.service.Object):
    def __init__(self, bus):
        self.name = dbus.service.BusName(SAVER, bus, do_not_queue=True)
        super().__init__(self.name, "/ScreenSaver")

    @dbus.service.method(SAVER, out_signature="b")
    def GetActive(self):
        return False

    @dbus.service.signal(SAVER, signature="b")
    def ActiveChanged(self, active):
        pass

    @dbus.service.method(SAVER, in_signature="b")
    def SetActive(self, active):
        self.ActiveChanged(active)


class Login(dbus.service.Object):
    def __init__(self, bus):
        self.name = dbus.service.BusName(LOGIN, bus, do_not_queue=True)
        super().__init__(self.name, "/org/freedesktop/login1")

    @dbus.service.signal(LOGIN + ".Manager", signature="b")
    def PrepareForSleep(self, active):
        pass

    @dbus.service.method(LOGIN + ".Manager", in_signature="b")
    def SimulateSleep(self, active):
        self.PrepareForSleep(active)


class Watcher(dbus.service.Object):
    def __init__(self, bus, output):
        self.output = output
        self.name = dbus.service.BusName(WATCHER, bus, do_not_queue=True)
        super().__init__(self.name, "/StatusNotifierWatcher")

    @dbus.service.method("org.freedesktop.DBus.Introspectable", out_signature="s")
    def Introspect(self):
        # Qt checks the property type in the interface metadata before reading it.
        return """<node><interface name="org.kde.StatusNotifierWatcher">
          <property name="IsStatusNotifierHostRegistered" type="b" access="read"/>
          <property name="ProtocolVersion" type="i" access="read"/>
          <method name="RegisterStatusNotifierItem"><arg type="s" direction="in"/></method>
        </interface></node>"""

    @dbus.service.method(PROPERTIES, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        assert interface == WATCHER
        return dict(IsStatusNotifierHostRegistered=dbus.Boolean(True), ProtocolVersion=dbus.Int32(0),
                    RegisteredStatusNotifierItems=dbus.Array([], signature="s"))

    @dbus.service.method(PROPERTIES, in_signature="ss", out_signature="v")
    def Get(self, interface, name):
        return self.GetAll(interface)[name]

    @dbus.service.method(WATCHER, in_signature="s", sender_keyword="sender")
    def RegisterStatusNotifierItem(self, address, sender=None):
        service, path = (sender, address) if address.startswith("/") else (address, "/StatusNotifierItem")
        with self.output.open("a") as out:
            print(service, path, file=out)


def wait_for(predicate, process, timeout=6):
    deadline = time.monotonic() + timeout
    context = GLib.MainContext.default()
    while time.monotonic() < deadline:
        while context.pending():
            context.iteration(False)
        assert process.poll() is None, f"Tray exited early, code {process.returncode}"
        value = predicate()
        if value:
            return value
        time.sleep(0.025)
    raise AssertionError(f"Timed out waiting for {predicate.__name__}")


def usage(pid):
    proc = Path("/proc") / str(pid)
    stat = (proc / "stat").read_text().split(") ", 1)[1].split()
    cpu = (int(stat[11]) + int(stat[12])) / os.sysconf("SC_CLK_TCK")
    mem = {line.split(":")[0]: int(line.split()[1]) for line in (proc / "smaps_rollup").read_text().splitlines()
           if line.startswith(("Pss:", "Rss:"))}
    switches = sum(int(line.split()[1]) for task in (proc / "task").iterdir()
                   for line in (task / "status").read_text().splitlines()
                   if line.startswith(("voluntary_ctxt_switches:", "nonvoluntary_ctxt_switches:")))
    return time.monotonic(), cpu, mem, switches


def check_mouse(home, process, labels, click):
    """Only the temporary test build reads this tree and simulates feature reports."""
    root = Path(home) / "hidraw-fixture"
    root.mkdir()

    def connect(number):
        usb = Path(home) / "sys" / f"1-{number}"
        interface = usb / f"1-{number}:1.3"
        device = interface / "hidraw" / f"hidraw{number}"
        device.mkdir(parents=True)
        (usb / "idVendor").write_text("1532\n")
        (usb / "idProduct").write_text(f"00e{number}\n")
        (interface / "bInterfaceNumber").write_text("03\n")
        (device / "dev").write_text(f"241:{number}\n")
        node = root / device.name
        node.symlink_to(device)
        return node

    def refresh(expected):
        click("Refresh Now")
        wait_for(lambda: any(expected in label for label in labels()), process)

    receiver = connect(6)
    refresh("39% · On battery · Wireless")
    cable = connect(5)
    refresh("39% · Charging · USB")
    cable.unlink()
    refresh("39% · On battery · Wireless")
    receiver.unlink()
    refresh("Connect the mouse")
    print("Verified simulated receiver, cable priority, return to wireless and unplug in the tray.")


def check_panel(item, process, click):
    """Activate the real tray item and check only the windows on our private Xvfb."""
    from Xlib import X, display

    connection = display.Display()

    def visible():
        return [window.get_wm_name() for window in connection.screen().root.query_tree().children
                if window.get_attributes().map_state == X.IsViewable]

    try:
        assert "ViperBar" not in visible()
        for expected in (True, False):
            dbus.Interface(item, ITEM).Activate(dbus.Int32(20), dbus.Int32(5))
            wait_for(lambda: ("ViperBar" in visible()) == expected, process)
        click("Settings…")
        wait_for(lambda: "ViperBar Settings" in visible(), process)
        click("About ViperBar")
        wait_for(lambda: "About ViperBar" in visible(), process)
        print("Verified tray click to open, second click to close, Settings and About.")
    finally:
        connection.close()


def check(bus, registrations, process, binary, home):
    rows = wait_for(lambda: registrations.read_text().splitlines(), process)
    service, path = rows[0].split()
    item = bus.get_object(service, path)
    properties = dbus.Interface(item, PROPERTIES).GetAll(ITEM)
    assert properties["IconPixmap"] or properties["IconName"]
    menu = dbus.Interface(bus.get_object(service, properties["Menu"]), "com.canonical.dbusmenu")

    def labels():
        _, root = menu.GetLayout(0, 1, dbus.Array([], signature="s"))
        return {str(data.get("label", "")): int(key) for key, data, _ in root[2]}

    def disconnected():
        actions = labels()
        return actions if any("Connect the mouse" in label for label in actions) else None

    actions = wait_for(disconnected, process)
    for title in ("Refresh Now", "Settings…", "About ViperBar", "Quit ViperBar"):
        assert title in actions, list(actions)
    assert bus.name_has_owner(APP)

    def click(title):
        menu.Event(actions[title], "clicked", dbus.Int32(0), dbus.UInt32(0))

    if sys.argv[2:] == ["--simulate-usb"]:
        check_mouse(home, process, labels, click)
        click("Quit ViperBar")
        assert process.wait(timeout=5) == 0
        return

    click("Refresh Now")
    time.sleep(0.4)
    cached = disconnected()
    assert cached
    idle = int(os.environ.get("VIPERBAR_IDLE_SECONDS", "1"))
    before, cpu, memory, switches = usage(process.pid)
    time.sleep(idle)
    after, total, footprint, after_switches = usage(process.pid)
    print(f"Disconnected for {after - before:.2f}s. CPU {total - cpu:.3f}s. "
          f"PSS {memory['Pss']} to {footprint['Pss']} KiB. RSS {footprint['Rss']} KiB. "
          f"Thread context switches {after_switches - switches}.")
    assert labels() == cached, "Cached tray actions unexpectedly changed"

    # Keep both the session and system interfaces on this disposable bus.
    screen = dbus.Interface(bus.get_object(SAVER, "/ScreenSaver"), SAVER)
    login = dbus.Interface(bus.get_object(LOGIN, "/org/freedesktop/login1"), LOGIN + ".Manager")
    screen.SetActive(True)
    wait_for(lambda: any("Waiting for" in key for key in labels()), process)
    login.SimulateSleep(True)
    screen.SetActive(False)
    click("Refresh Now")
    time.sleep(1.2)
    assert not disconnected(), "A refresh ran while sleep was still active"
    login.SimulateSleep(False)
    wait_for(disconnected, process)
    print("Verified pause while locked, overlapping suspend and one settled resume.")
    if os.getenv("QT_QPA_PLATFORM") == "xcb":
        check_panel(item, process, click)
    for flag in ("--settings", "--about"):
        subprocess.run([binary, flag], check=True, timeout=4)
    assert len(registrations.read_text().splitlines()) == 1, "Second instance registered another tray item"
    click("Quit ViperBar")
    assert process.wait(timeout=5) == 0
    print("Verified StatusNotifierItem, D-Bus menu, single instance, offline state and clean quit.")


def main():
    if os.getenv("VIPERBAR_PRIVATE_BUS") != "1":
        sys.exit("Run this test through test-linux-tray.sh on an isolated bus.")
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    if sys.argv[1] == "--watcher":
        screen = ScreenSaver(bus)
        login = Login(bus)
        watcher = Watcher(bus, Path(sys.argv[2]))
        GLib.MainLoop().run()
        return
    binary = Path(sys.argv[1]).resolve(strict=True)
    assert not bus.name_has_owner(WATCHER) and not bus.name_has_owner(APP)
    with tempfile.TemporaryDirectory() as home:
        os.environ.update(HOME=home, XDG_CONFIG_HOME=home, XDG_RUNTIME_DIR=home,
                          DBUS_SYSTEM_BUS_ADDRESS=os.environ["DBUS_SESSION_BUS_ADDRESS"])
        # The host must respond to Qt's synchronous queries while the test calls the tray.
        registrations = Path(home) / "items"
        registrations.touch()
        with subprocess.Popen([sys.executable, __file__, "--watcher", registrations]) as watcher:
            try:
                wait_for(lambda: bus.name_has_owner(WATCHER), watcher)
                with subprocess.Popen([binary], cwd=home) as process:
                    try:
                        check(bus, registrations, process, binary, home)
                    finally:
                        if process.poll() is None:
                            process.terminate()
            finally:
                watcher.terminate()


if __name__ == "__main__":
    main()

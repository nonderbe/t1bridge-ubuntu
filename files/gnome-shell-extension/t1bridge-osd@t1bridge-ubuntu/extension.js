// T1Bridge Touch Bar OSD: org.gnome.Shell's own ShowOSD only accepts calls from
// gnome-settings-daemon, so the T1Bridge desktop provider (which changes volume
// and backlight outside gsd-media-keys) cannot show the OSD itself. This
// extension exports a tiny method on the shell's session-bus connection:
//   org.t1bridge.Osd.Show(s icon, d level)   on /org/t1bridge/Osd
// Only a fixed set of themed icons and a level clamped to 0..1 are accepted.
import Gio from 'gi://Gio';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const OBJECT_PATH = '/org/t1bridge/Osd';
const INTERFACE = `
<node>
  <interface name="org.t1bridge.Osd">
    <method name="Show">
      <arg type="s" name="icon" direction="in"/>
      <arg type="d" name="level" direction="in"/>
    </method>
  </interface>
</node>`;

const ICONS = new Set([
    'audio-volume-muted-symbolic',
    'audio-volume-low-symbolic',
    'audio-volume-medium-symbolic',
    'audio-volume-high-symbolic',
    'display-brightness-symbolic',
    'keyboard-brightness-symbolic',
]);

class OsdService {
    Show(icon, level) {
        if (!ICONS.has(icon))
            throw new Error(`unsupported icon: ${icon}`);
        if (!Number.isFinite(level))
            level = 0;
        level = Math.min(Math.max(level, 0), 1);
        Main.osdWindowManager.showAll(Gio.ThemedIcon.new(icon), null, level, 1);
    }
}

export default class T1BridgeOsdExtension extends Extension {
    enable() {
        this._exported = Gio.DBusExportedObject.wrapJSObject(INTERFACE, new OsdService());
        this._exported.export(Gio.DBus.session, OBJECT_PATH);
    }

    disable() {
        this._exported?.unexport();
        this._exported = null;
    }
}

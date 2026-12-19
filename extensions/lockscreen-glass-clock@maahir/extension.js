import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class LockscreenGlassClockExtension extends Extension {
    enable() {
        this._idleId = null;
        this._dialogSig = null;
        if (Main.sessionMode.currentMode !== 'unlock-dialog')
            return;

        this._applyLayout();
        this._idleId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 120, () => {
            this._idleId = null;
            this._applyLayout();
            return GLib.SOURCE_REMOVE;
        });
    }

    _applyLayout() {
        try {
            const dialog = Main.screenShield?._dialog;
            const clock = dialog?._clock;
            if (!clock)
                return;
            clock.y_align = Clutter.ActorAlign.START;
            clock.y_expand = true;
            // Put date above time (macOS Tahoe Lock Screen order)
            if (clock._date && clock._time && clock._date.get_parent() === clock && clock._time.get_parent() === clock)
                clock.set_child_below_sibling(clock._date, clock._time);
            if (clock._hint) {
                clock._hint.y_align = Clutter.ActorAlign.END;
                clock._hint.y_expand = true;
            }
        } catch {
            // Safe fallback: CSS styling still applies cleanly
        }
    }

    disable() {
        if (this._idleId) {
            GLib.source_remove(this._idleId);
            this._idleId = null;
        }
    }
}

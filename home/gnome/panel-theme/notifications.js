import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {NotificationMessage} from 'resource:///org/gnome/shell/ui/messageList.js';
import {Urgency} from 'resource:///org/gnome/shell/ui/messageTray.js';

export function separateNotifications() {
    const dateMenu = Main.panel.statusArea.dateMenu;
    const view = dateMenu?._messageList?._messageView;
    if (!view) {
        console.error('Catppuccin Panel: the clock menu notification view is unavailable');
        return () => {};
    }

    const tray = Main.messageTray;
    const messages = new Map();
    const sources = new Set();
    let enabled = true;
    let installed = false;

    const insertionIndex = notification =>
        view._playerToMessage.size + (notification.urgency === Urgency.CRITICAL ? 0 :
            [...messages.keys()].filter(item => item.urgency === Urgency.CRITICAL).length);

    const add = notification => {
        const message = new NotificationMessage(notification);
        messages.set(notification, message);
        view._addMessageAtIndex(message, insertionIndex(notification));
        notification.connectObject('notify::urgency', () => {
            const index = view.messages.indexOf(message);
            if (!messages.has(notification) || index < 0)
                return;
            view.messages.splice(index, 1);
            view.messages.splice(insertionIndex(notification), 0, message);
            view.queue_relayout();
        }, message);
    };

    const remove = notification => {
        const message = messages.get(notification);
        if (messages.delete(notification))
            view._removeMessage(message);
    };

    const watch = source => {
        sources.add(source);
        source.connectObject(
            'notification-added', (_, notification) => add(notification),
            'notification-removed', (_, notification) => remove(notification), view);
    };

    const install = () => {
        if (!enabled)
            return;
        installed = true;
        tray.disconnectObject(view);
        for (const group of view._notificationSourceToGroup.values())
            group.get_parent().destroy();
        view._notificationSourceToGroup.clear();
        view._nUrgent = 0;

        tray.connectObject(
            'source-added', (_, source) => {
                watch(source);
                source.notifications.forEach(add);
            },
            'source-removed', (_, source) => {
                source.disconnectObject(view);
                sources.delete(source);
                source.notifications.forEach(remove);
            }, view);

        const existing = tray.getSources();
        existing.forEach(watch);
        existing.flatMap(source => source.notifications)
            .sort((a, b) => a.datetime.compare(b.datetime))
            .forEach(add);
        view.notify('empty');
        view.notify('can-clear');
    };

    // An open group owns an overlay over the other cards. Let it collapse before replacing it.
    if (view.expandedGroup) {
        const collapsed = view._setExpandedGroup(null);
        dateMenu.menu.close({animate: false});
        collapsed.then(install).catch(logError);
    } else {
        install();
    }

    return () => {
        enabled = false;
        if (!installed)
            return;
        tray.disconnectObject(view);
        for (const source of sources)
            source.disconnectObject(view);
        for (const message of view.messages.filter(item => item instanceof NotificationMessage))
            message.get_parent().destroy();
        view._setupNotifications();
        view.notify('empty');
        view.notify('can-clear');
    };
}

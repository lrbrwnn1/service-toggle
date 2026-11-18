import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root

    // Parsed service list from configuration
    property var services: {
        try { return JSON.parse(Plasmoid.configuration.services) } catch(e) { return [] }
    }

    // Tracks active/inactive state per unit name, e.g. { "jellyfin.service": true }
    property var activeStates: ({})

    function setActiveState(unit, active) {
        // Replace the object so QML bindings see the change
        var s = Object.assign({}, activeStates)
        s[unit] = active
        activeStates = s
    }

    // Converts a systemd unit name to its D-Bus object path.
    // Non-alphanumeric characters are encoded as _XX (hex).
    function unitToPath(unit) {
        var result = ""
        for (var i = 0; i < unit.length; i++) {
            var c = unit[i]
            if (/[A-Za-z0-9_]/.test(c)) result += c
            else result += "_" + c.charCodeAt(0).toString(16).padStart(2, "0")
        }
        return "/org/freedesktop/systemd1/unit/" + result
    }

    // System services live on the system bus; entries with "scope": "user" are
    // units of the user's own systemd instance, reached over the session bus.
    function busFor(unit) {
        for (var i = 0; i < services.length; i++)
            if (services[i].unit === unit && services[i].scope === "user")
                return DBus.SessionBus
        return DBus.SystemBus
    }

    // Queries the ActiveState of a unit over D-Bus and updates activeStates
    function queryState(unit) {
        const reply = busFor(unit).asyncCall({
            service: "org.freedesktop.systemd1",
            path: unitToPath(unit),
            iface: "org.freedesktop.DBus.Properties",
            member: "GetAll",
            arguments: ["org.freedesktop.systemd1.Unit"]
        }) as DBus.DBusPendingReply

        const u = unit
        reply.finished.connect(() => {
            if (!reply.isError) {
                var v = reply.value
                var state = v ? (v["ActiveState"] ?? v.ActiveState) : undefined
                // D-Bus variants arrive wrapped as { value: "..." } — unwrap before comparing
                var stateStr = (state && typeof state === "object") ? state.value : state
                setActiveState(u, stateStr === "active")
            }
            reply.destroy()
        })
    }

    function refreshAll() {
        for (var i = 0; i < services.length; i++)
            queryState(services[i].unit)
    }

    // Poll every 5 seconds to keep state in sync
    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshAll()
    }

    // After a toggle, re-query the unit shortly after to confirm the state change
    Timer {
        id: recheckTimer
        property string pendingUnit: ""
        interval: 1500
        repeat: false
        onTriggered: root.queryState(pendingUnit)
    }

    // Sends a Start or Stop command to systemd over D-Bus.
    // State is updated optimistically and re-checked after a short delay.
    function toggleService(unit) {
        const active = activeStates[unit] || false
        setActiveState(unit, !active)
        const member = active ? "StopUnit" : "StartUnit"

        const reply = busFor(unit).asyncCall({
            service: "org.freedesktop.systemd1",
            path: "/org/freedesktop/systemd1",
            iface: "org.freedesktop.systemd1.Manager",
            member: member,
            arguments: [unit, "replace"]
        }) as DBus.DBusPendingReply

        const u = unit
        reply.finished.connect(() => {
            if (reply.isError) {
                // Revert the optimistic update if the call failed
                queryState(u)
            } else {
                recheckTimer.pendingUnit = u
                recheckTimer.restart()
            }
            reply.destroy()
        })
    }

    // Single tray icon — left-click toggles the popup
    compactRepresentation: Item {
        Kirigami.Icon {
            anchors.fill: parent
            source: "preferences-system"
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: root.expanded = !root.expanded
        }
    }

    // Popup: one row per service showing its icon, name, toggle switch, and optional URL button
    fullRepresentation: ColumnLayout {
        spacing: 0
        implicitWidth: Kirigami.Units.gridUnit * 16

        Repeater {
            model: root.services

            delegate: PlasmaComponents.ItemDelegate {
                required property var modelData

                Layout.fillWidth: true

                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: modelData.icon || "server-database"
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: Kirigami.Units.iconSizes.small
                    }

                    PlasmaComponents.Label {
                        text: modelData.name
                        Layout.fillWidth: true
                    }

                    PlasmaComponents.Switch {
                        checked: root.activeStates[modelData.unit] || false
                        onToggled: root.toggleService(modelData.unit)
                    }

                    // Only shown for services that have a URL configured
                    PlasmaComponents.ToolButton {
                        icon.name: "internet-web-browser"
                        visible: !!modelData.url
                        onClicked: Qt.openUrlExternally(modelData.url)
                    }
                }
            }
        }
    }
}

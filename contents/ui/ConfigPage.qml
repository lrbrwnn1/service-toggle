import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.iconthemes as KIconThemes
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support

Item {
    id: configPage

    property string cfg_services
    property string cfg_servicesDefault: "[]"
    property string title: "Services"


    function parseServices() {
        try {
            var p = JSON.parse(cfg_services)
            return Array.isArray(p) ? p : []
        } catch(e) {
            return []
        }
    }

    readonly property var services: parseServices()
    function removeService(index) {
    if (index < 0 || index >= services.length) {
        console.warn("Invalid remove index:", index)
        return
    }

    let copy = services.slice()
    copy.splice(index, 1)
    cfg_services = JSON.stringify(copy)
}
    function upsertService(index, entry) {
    let copy = services.slice()

    if (index < 0) {
        // new item
        copy.push(entry)
    } else if (index < copy.length) {
        // update existing
        copy[index] = entry
    } else {
        console.warn("Invalid upsert index:", index)
        return
    }

    cfg_services = JSON.stringify(copy)
}

    property int editingIndex: -1

    // ── Service picker ────────────────────────────────────────────────
    // Installed units, filled by contents/code/list-services.sh
    property var availableUnits: []
    property bool loadingUnits: false

    // Names of OS / desktop-session plumbing hidden by "Hide OS services"
    readonly property var osPatterns: [
        /^systemd-/, /^dbus/, /getty/, /^user(@|-runtime-dir)/, /^modprobe/, /^kmod/, /^ldconfig/,
        /^initrd/, /^emergency/, /^rescue/, /^debug-shell/, /^console-/, /^plymouth/,
        /^polkit/, /^udisks2/, /^upower/, /^accounts-daemon/, /^rtkit/, /^seatd/,
        /^NetworkManager/, /^wpa_supplicant/, /^iwd/, /^ModemManager/, /^netctl/, /^dhcpcd/,
        /-wait-online/, /^(arp|eb|ip6?)tables/, /^nftables/, /^audit/, /^lvm/, /^dmraid/,
        /^blk-availability/, /^canberra-/, /^nvidia-/, /^lastlog/, /^e2scrub/, /^xfs_/,
        /^sshdgenkeys/, /^fsidd/, /^gssproxy/, /^rpcbind/, /^sudo_logsrvd/,
        /^(plasmalogin|sddm|gdm|lightdm|display-manager)/, /^power-profiles-daemon/, /^cpupower/,
        /^ostree/, /^overlayfs/, /^pci-latency/, /^lm_sensors/, /^alsa-/, /^bluetooth/,
        /^(ananicy|scx_loader|limine|snapper|healthd)/, /^pacman/, /^archlinux-keyring/,
        /^shadow/, /^man-db/, /^updatedb/, /^logrotate/,
        /^(pipewire|wireplumber|filter-chain)/, /^xdg-/, /^(plasma-|kde|org\.kde|org\.freedesktop)/,
        /^at-spi/, /^gvfs/, /^(gpg-agent|dirmngr|keyboxd|ssh-agent|p11-kit)/, /^obex/, /^dconf/,
        /^kwallet/, /^drkonqi/, /^speech-dispatcher/, /^grub-boot/, /^app-/, /^ksecretd/,
        /^kglobalaccel/, /^gcr-/, /^gnome-keyring/, /^mpris-proxy/
    ]
    // Unit file states that aren't meaningful to toggle by hand
    readonly property var helperStates: ["static", "alias", "indirect", "generated",
        "transient", "masked", "masked-runtime", "bad", ""]

    // Units written by the user (admin or ~/.config) are never treated as helpers
    function isCustomUnit(u) {
        return u.path.startsWith("/etc/") || u.path.indexOf("/.config/systemd/") !== -1
    }

    function isOsUnit(u)     { return osPatterns.some(re => re.test(u.id)) }
    function isHelperUnit(u) { return !isCustomUnit(u) && helperStates.indexOf(u.state) !== -1 }

    function isAdded(u) {
        return services.some(s => s.unit === u.id && (s.scope === "user" ? "user" : "system") === u.scope)
    }

    function filteredUnits() {
        var q = searchField.text.trim().toLowerCase()
        var scope = ["all", "system", "user"][scopeBox.currentIndex]
        return availableUnits.filter(u =>
            (scope === "all" || u.scope === scope)
            && !(hideOsBox.checked && isOsUnit(u))
            && !(hideHelperBox.checked && isHelperUnit(u))
            && !(hideAddedBox.checked && isAdded(u))
            && (q === "" || u.id.toLowerCase().indexOf(q) !== -1
                         || u.description.toLowerCase().indexOf(q) !== -1))
    }

    // "jellyfin.service" → "Jellyfin"
    function prettyName(unit) {
        var stem = unit.replace(/\.service$/, "")
        return stem.charAt(0).toUpperCase() + stem.slice(1)
    }

    function loadUnits() {
        loadingUnits = true
        var script = decodeURIComponent(Qt.resolvedUrl("../code/list-services.sh").toString().replace(/^file:\/\//, ""))
        unitLister.connectSource("sh '" + script.replace(/'/g, "'\\''") + "'")
    }

    P5Support.DataSource {
        id: unitLister
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var list = []
            var lines = (data["stdout"] || "").split("\n")
            for (var i = 0; i < lines.length; i++) {
                var f = lines[i].split("\t")
                if (f.length < 6) continue
                list.push({ scope: f[0], id: f[1], state: f[2], active: f[3], path: f[4],
                            description: f.slice(5).join("\t") })
            }
            list.sort((a, b) => a.id.localeCompare(b.id, undefined, { sensitivity: "base" }))
            configPage.availableUnits = list
            configPage.loadingUnits = false
            disconnectSource(source)
        }
    }

    function openPicker() {
        searchField.text = ""
        if (availableUnits.length === 0 && !loadingUnits) loadUnits()
        pickerDialog.open()
        searchField.forceActiveFocus()
    }

    function pickUnit(u) {
        pickerDialog.close()
        openEdit(-1)
        nameField.text = prettyName(u.id)
        unitField.text = u.id
        userScopeBox.checked = u.scope === "user"
    }

    function openEdit(index) {
        editingIndex = index
        if (index < 0) {
            nameField.text = ""
            unitField.text = ""
            iconField.text = ""
            urlField.text  = ""
            userScopeBox.checked = false
        } else {
            var svc = services[index]
            nameField.text = svc.name ?? ""
            unitField.text = svc.unit ?? ""
            iconField.text = svc.icon ?? ""
            urlField.text  = svc.url  ?? ""
            userScopeBox.checked = svc.scope === "user"
        }
        editDialog.open()
    }

    KIconThemes.IconDialog {
        id: iconDialog
        onIconNameChanged: iconName => { iconField.text = iconName }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Column {
                width: parent.width
                spacing: 1

                Repeater {
                    model: configPage.services

                    delegate: Rectangle {
                        required property var modelData
                        required property int index

                        width: parent.width
                        height: row.implicitHeight + Kirigami.Units.largeSpacing * 2
                        color: index % 2 === 0 ? Qt.rgba(1,1,1,0.03) : "transparent"
                        radius: 4

                        RowLayout {
                            id: row
                            anchors {
                                left: parent.left
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: Kirigami.Units.largeSpacing
                                rightMargin: Kirigami.Units.smallSpacing
                            }
                            spacing: Kirigami.Units.largeSpacing

                            Kirigami.Icon {
                                source: modelData.icon || "server-database"
                                implicitWidth: Kirigami.Units.iconSizes.medium
                                implicitHeight: Kirigami.Units.iconSizes.medium
                            }

                            ColumnLayout {
                                spacing: 2
                                Layout.fillWidth: true

                                QQC2.Label {
                                    text: modelData.name
                                    font.weight: Font.Medium
                                }
                                QQC2.Label {
                                    text: modelData.unit + (modelData.scope === "user" ? " (user)" : "") + (modelData.url ? "  ·  " + modelData.url : "")
                                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                                    opacity: 0.6
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            PlasmaComponents.Button {
                                icon.name: "document-edit"
                                implicitWidth: 28
                                implicitHeight: 28
                                onClicked: configPage.openEdit(index)
                            }
                            PlasmaComponents.Button {
                                icon.name: "list-remove"
                                implicitWidth: 28
                                implicitHeight: 28
                                onClicked: configPage.removeService(index)
                            }
                        }
                    }
                }
            }
        }

        PlasmaComponents.Button {
            text: "Add Service…"
            icon.name: "list-add"
            Layout.alignment: Qt.AlignLeft
            onClicked: configPage.openPicker()
        }
    }

    QQC2.Dialog {
        id: pickerDialog

        anchors.centerIn: parent
        title: "Add Service"
        modal: true
        width: Math.min(parent.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 36)
        height: Math.min(parent.height - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 30)

        // Recomputed whenever any filter input or the unit list changes
        readonly property var results: {
            configPage.availableUnits; configPage.services
            searchField.text; scopeBox.currentIndex
            hideOsBox.checked; hideHelperBox.checked; hideAddedBox.checked
            return configPage.filteredUnits()
        }

        footer: QQC2.DialogButtonBox {
            QQC2.Button {
                text: "Enter Manually…"
                icon.name: "document-edit"
                QQC2.DialogButtonBox.buttonRole: QQC2.DialogButtonBox.ActionRole
                onClicked: { pickerDialog.close(); configPage.openEdit(-1) }
            }
            QQC2.Button {
                text: "Cancel"
                QQC2.DialogButtonBox.buttonRole: QQC2.DialogButtonBox.RejectRole
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true

                Kirigami.SearchField {
                    id: searchField
                    Layout.fillWidth: true
                    placeholderText: "Search by name or description…"
                    // Enter adds the top match
                    onAccepted: if (pickerDialog.results.length > 0) configPage.pickUnit(pickerDialog.results[0])
                }
                QQC2.ComboBox {
                    id: scopeBox
                    model: ["All", "System", "User"]
                }
                QQC2.ToolButton {
                    icon.name: "view-refresh"
                    enabled: !configPage.loadingUnits
                    onClicked: configPage.loadUnits()
                    QQC2.ToolTip.text: "Reload service list"
                    QQC2.ToolTip.visible: hovered
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                QQC2.CheckBox {
                    id: hideOsBox
                    text: "Hide OS services"
                    checked: true
                    QQC2.ToolTip.text: "Hide core system and desktop-session plumbing (systemd-*, dbus, NetworkManager, pipewire…)"
                    QQC2.ToolTip.visible: hovered
                }
                QQC2.CheckBox {
                    id: hideHelperBox
                    text: "Hide helper units"
                    checked: true
                    QQC2.ToolTip.text: "Hide static, alias, generated and masked units. Your own units in /etc or ~/.config are always shown."
                    QQC2.ToolTip.visible: hovered
                }
                QQC2.CheckBox {
                    id: hideAddedBox
                    text: "Hide already added"
                    checked: false
                }
            }

            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                ListView {
                    id: unitList
                    model: pickerDialog.results
                    reuseItems: true

                    delegate: QQC2.ItemDelegate {
                        required property var modelData
                        readonly property bool added: configPage.isAdded(modelData)

                        width: ListView.view.width
                        onClicked: configPage.pickUnit(modelData)

                        contentItem: RowLayout {
                            spacing: Kirigami.Units.largeSpacing

                            // Running indicator
                            Rectangle {
                                implicitWidth: Kirigami.Units.smallSpacing * 2
                                implicitHeight: implicitWidth
                                radius: width / 2
                                color: modelData.active === "active" ? Kirigami.Theme.positiveTextColor
                                     : modelData.active === "failed" ? Kirigami.Theme.negativeTextColor
                                     : Kirigami.Theme.disabledTextColor
                                QQC2.ToolTip.text: modelData.active
                            }

                            ColumnLayout {
                                spacing: 0
                                Layout.fillWidth: true

                                QQC2.Label {
                                    text: modelData.id
                                    font.family: "monospace"
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                QQC2.Label {
                                    text: modelData.description
                                    visible: text !== "" && text !== modelData.id
                                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                                    opacity: 0.6
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            QQC2.Label {
                                text: "added"
                                visible: added
                                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                                color: Kirigami.Theme.positiveTextColor
                            }
                            QQC2.Label {
                                text: modelData.scope
                                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                                opacity: 0.6
                            }
                        }
                    }

                    Kirigami.PlaceholderMessage {
                        anchors.centerIn: parent
                        width: parent.width - Kirigami.Units.gridUnit * 4
                        visible: unitList.count === 0
                        icon.name: configPage.loadingUnits ? "view-refresh" : "edit-none"
                        text: configPage.loadingUnits ? "Loading services…" : "No matching services"
                        explanation: configPage.loadingUnits ? ""
                            : "Try clearing the search or unticking a filter."
                    }
                }
            }

            QQC2.Label {
                text: configPage.loadingUnits ? ""
                    : "Showing " + pickerDialog.results.length + " of " + configPage.availableUnits.length + " services"
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.85
                opacity: 0.6
            }
        }
    }

    QQC2.Dialog {
        id: editDialog

        anchors.centerIn: parent
        title: configPage.editingIndex < 0 ? "Add Service" : "Edit Service"
        modal: true
        standardButtons: QQC2.Dialog.Ok | QQC2.Dialog.Cancel
        width: 400
        height: 400

        onAccepted: {
            if (unitField.text.trim() === "") return
            configPage.upsertService(configPage.editingIndex, {
                name: nameField.text.trim() || unitField.text.trim(),
                unit: unitField.text.trim(),
                icon: iconField.text.trim() || "server-database",
                url:  urlField.text.trim(),
                scope: userScopeBox.checked ? "user" : "system"
            })
        }

Kirigami.FormLayout {
    width: parent.width

    RowLayout {
        Kirigami.FormData.label: "Icon:"
        spacing: Kirigami.Units.smallSpacing

        QQC2.Button {
            implicitWidth: Kirigami.Units.iconSizes.medium + Kirigami.Units.smallSpacing * 2
            implicitHeight: implicitWidth
            onClicked: iconDialog.open()
            QQC2.ToolTip.text: "Choose icon…"
            QQC2.ToolTip.visible: hovered

            Kirigami.Icon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.medium
                height: Kirigami.Units.iconSizes.medium
                source: iconField.text || "server-database"
            }
        }

        QQC2.TextField {
            id: iconField
            placeholderText: "server-database (optional)"
            Layout.fillWidth: true
        }
    }

    QQC2.TextField {
        id: nameField
        Kirigami.FormData.label: "Name:"
        placeholderText: "My Service"
        Layout.fillWidth: true
    }

    QQC2.TextField {
        id: unitField
        Kirigami.FormData.label: "Unit:"
        placeholderText: "myservice.service"
        font.family: "monospace"
        Layout.fillWidth: true
    }

    QQC2.TextField {
        id: urlField
        Kirigami.FormData.label: "URL:"
        placeholderText: "http://localhost:8080 (optional)"
        Layout.fillWidth: true
    }

    QQC2.CheckBox {
        id: userScopeBox
        Kirigami.FormData.label: "Scope:"
        text: "User service (systemctl --user)"
    }
}
}
}
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.iconthemes as KIconThemes
import org.kde.plasma.components as PlasmaComponents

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
            text: "Add Service"
            icon.name: "list-add"
            Layout.alignment: Qt.AlignLeft
            onClicked: configPage.openEdit(-1)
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
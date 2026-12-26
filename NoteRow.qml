import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// One note: a checkbox and its text, cut to a few lines until expanded. A
// folder has its icon for the checkbox and says how many open notes it holds.
// The buttons show while the cursor is on the row, and a text field takes the
// text's place while editing. Both are built only then, to keep long lists light.
CursorSurface {
  id: row

  property var note: ({ text: "", done: false })
  property bool editing: false
  property bool folder: false
  property int openNotes: 0
  // Picked up to go to another folder.
  property bool picked: false
  // A search result: styled text with the words marked, and its folder's name
  // where the buttons would be.
  property bool result: false
  property string markup: ""
  property string place: ""
  // Shows the whole text rather than its first lines.
  property bool expanded: false
  readonly property bool truncated: label.truncated
  property string expandTip: ""
  property string collapseTip: ""
  property string fontFamily: Style.font.family
  property string sendTip: ""
  property string editTip: ""
  property string deleteTip: ""

  // The pointer is over the row, at this place in the window.
  signal pointed(real x, real y)
  signal toggled()
  signal expandRequested()
  signal sendRequested()
  signal editRequested()
  signal deleteRequested()
  signal committed(string text)
  signal canceled()

  implicitHeight: Math.max(Style.spacing.popupRowHeight,
    (editing ? editor.implicitHeight : label.implicitHeight) + Style.space(10))

  // As wide as PanelActionButton makes itself.
  readonly property real buttonSize:
    Math.round(Math.max(Style.space(22), Style.font.icon + Style.spacing.sm * 2)) | 1
  readonly property bool done: note.done === true

  MouseArea {
    anchors.fill: parent
    enabled: !row.editing
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onPositionChanged: function(mouse) {
      var at = mapToItem(null, mouse.x, mouse.y)
      row.pointed(at.x, at.y)
    }
    onClicked: row.toggled()
  }

  Text {
    id: box
    textFormat: Text.PlainText
    anchors.left: parent.left
    anchors.leftMargin: Style.space(8)
    anchors.verticalCenter: parent.verticalCenter
    text: row.folder ? "󰉋" : (row.picked ? "󰉒" : (row.done ? "󰄵" : "󰄱"))
    color: row.foreground
    opacity: row.done ? 0.5 : 1
    font.family: row.fontFamily
    font.pixelSize: Style.font.icon
  }

  Text {
    id: label
    visible: !row.editing
    anchors.left: box.right
    anchors.leftMargin: Style.space(8)
    anchors.right: parent.right
    // Always reserved, so text doesn't rewrap as the cursor passes.
    anchors.rightMargin: row.buttonSize * 3 + Style.space(14)
    anchors.verticalCenter: parent.verticalCenter
    horizontalAlignment: Text.AlignLeft
    textFormat: row.markup !== "" ? Text.StyledText : Text.PlainText
    text: row.markup !== "" ? row.markup : row.note.text
    wrapMode: Text.Wrap
    maximumLineCount: row.expanded ? 1000 : (row.result ? 2 : 6)
    elide: Text.ElideRight
    // Softer around the marked words, which are in the full colour.
    color: row.markup !== "" ? Qt.rgba(row.foreground.r, row.foreground.g, row.foreground.b, 0.6) : row.foreground
    opacity: row.done ? 0.5 : 1
    font.family: row.fontFamily
    font.pixelSize: Style.font.body
    font.strikeout: row.done
  }

  // Under the checkbox of a note that is cut off, so it shows there is more.
  Loader {
    active: (row.truncated || row.expanded) && !row.editing && !row.result
    anchors.horizontalCenter: box.horizontalCenter
    anchors.top: box.bottom
    sourceComponent: PanelActionButton {
      iconText: row.expanded ? "󰅃" : "󰅀"
      tooltipText: row.expanded ? row.collapseTip : row.expandTip
      foreground: row.foreground
      fontFamily: row.fontFamily
      onClicked: row.expandRequested()
    }
  }

  Loader {
    active: row.folder && (!row.hasCursor || row.result) && !row.editing
    anchors.right: parent.right
    anchors.rightMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    sourceComponent: Text {
      textFormat: Text.PlainText
      text: Commons.I18n.formatNumber(row.openNotes) + (Commons.I18n.rightToLeft ? " 󰅁" : " 󰅂")
      color: row.foreground
      opacity: 0.6
      font.family: row.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  Loader {
    active: row.hasCursor && !row.editing && !row.result
    anchors.right: parent.right
    anchors.rightMargin: Style.space(4)
    anchors.verticalCenter: parent.verticalCenter
    sourceComponent: Row {
      spacing: Style.space(2)

      PanelActionButton {
        visible: !row.folder
        iconText: "󰚩"
        tooltipText: row.sendTip
        foreground: row.foreground
        fontFamily: row.fontFamily
        onClicked: row.sendRequested()
      }
      PanelActionButton {
        iconText: "󰏫"
        tooltipText: row.editTip
        foreground: row.foreground
        fontFamily: row.fontFamily
        onClicked: row.editRequested()
      }
      PanelActionButton {
        iconText: "󰆴"
        tooltipText: row.deleteTip
        foreground: row.foreground
        hoverColor: Commons.Color.urgent
        fontFamily: row.fontFamily
        onClicked: row.deleteRequested()
      }
    }
  }

  Loader {
    active: row.place !== ""
    anchors.right: parent.right
    anchors.rightMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    sourceComponent: Text {
      textFormat: Text.PlainText
      width: Math.min(implicitWidth, row.buttonSize * 3)
      elide: Text.ElideRight
      text: row.place
      color: row.foreground
      opacity: 0.6
      font.family: row.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  Loader {
    id: editor
    active: row.editing
    anchors.left: box.right
    anchors.leftMargin: Style.space(4)
    anchors.right: parent.right
    anchors.rightMargin: Style.space(4)
    anchors.verticalCenter: parent.verticalCenter
    onLoaded: {
      item.text = row.note.text
      item.forceActiveFocus()
      item.selectAll()
    }
    sourceComponent: TextField {
      verticalPadding: Style.space(4)
      maximumLength: row.folder ? 60 : 1000
      foreground: row.foreground
      font.family: row.fontFamily
      Keys.onPressed: function(event) {
        // Accepted here, or Return would go on to the panel and tick the note.
        // Accepted first: ending the edit takes this field away.
        var known = [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Escape, Qt.Key_Tab, Qt.Key_Backtab]
        if (known.indexOf(event.key) < 0) return
        event.accepted = true
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) row.committed(text)
        else if (event.key === Qt.Key_Escape) row.canceled()
      }
    }
  }
}

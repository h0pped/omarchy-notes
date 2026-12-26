import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// One note: a checkbox and its text, cut to a few lines until expanded. A
// folder has its icon for the checkbox and says how many open notes it holds,
// where a note says when it was last updated.
// The buttons show while the cursor is on the row, and a text box that grows
// takes the text's place while editing. Both are built only then, to keep long
// lists light.
CursorSurface {
  id: row

  property var note: ({ text: "", done: false })
  property bool editing: false
  // What the text box starts with, and the most it takes.
  property string draft: ""
  property int maxLength: 1000
  property bool folder: false
  property int openNotes: 0
  // When the note was last updated, as shown; "" when that isn't known.
  property string updated: ""
  // Picked up to go to another folder.
  property bool picked: false
  // A search result: styled text with the words marked, and the folder it is in
  // where the buttons would be.
  property bool result: false
  property string markup: ""
  // A note's text as styled text when it has links, else "".
  property string linked: ""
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
  signal linkClicked(string url)
  signal expandRequested()
  signal sendRequested()
  signal editRequested()
  signal deleteRequested()
  signal drafted(string text)
  // Where the text cursor is in the row, as it moves.
  signal caretMoved(real top, real bottom)
  signal committed(string text)
  signal canceled()

  // The row with the cursor looks as selected as the others, plus its border.
  fill: current ? currentFill : Style.hoverFillFor(foreground, accent)

  // The highlight is drawn here, as CursorSurface always fades its own. When a
  // note changes rows its highlight has to be there with it, not trail behind.
  property bool jumping: false
  property alias shade: highlight.color
  color: "transparent"
  Rectangle {
    id: highlight
    z: -1
    anchors.fill: parent
    radius: row.radius
    color: row.hasCursor ? row.fill : (row.current ? row.currentFill : "transparent")
    Behavior on color { enabled: !row.jumping; ColorAnimation { duration: Style.duration(60) } }
  }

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
    onClicked: function(mouse) {
      var at = mapToItem(label, mouse.x, mouse.y)
      var url = row.linked !== "" ? label.linkAt(at.x, at.y) : ""
      if (url !== "") row.linkClicked(url)
      else row.toggled()
    }
  }

  Text {
    id: box
    textFormat: Text.PlainText
    anchors.left: parent.left
    anchors.leftMargin: Style.space(8)
    anchors.verticalCenter: parent.verticalCenter
    text: row.picked ? "󰉒" : (row.folder ? "󰉋" : (row.done ? "󰄵" : "󰄱"))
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
    textFormat: row.markup !== "" || row.linked !== "" ? Text.StyledText : Text.PlainText
    text: row.markup || row.linked || row.note.text
    linkColor: row.foreground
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
    active: (row.folder || row.updated !== "") && (!row.hasCursor || row.result) && !row.editing
    anchors.right: parent.right
    anchors.rightMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    sourceComponent: Text {
      textFormat: Text.PlainText
      text: row.folder ? Commons.I18n.formatNumber(row.openNotes) + (Commons.I18n.rightToLeft ? " 󰅁" : " 󰅂") : row.updated
      color: row.foreground
      opacity: row.folder ? 0.6 : 0.4
      font.family: row.fontFamily
      font.pixelSize: row.folder ? Style.font.bodySmall : Style.font.caption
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
      item.text = row.draft
      item.forceActiveFocus()
      item.cursorPosition = item.length
      if (row.folder) item.selectAll()
    }
    sourceComponent: Controls.TextArea {
      id: area
      readonly property var spec: Border.controlSpec("focus", row.foreground, Commons.Color.accent)
      textFormat: TextEdit.PlainText
      wrapMode: TextEdit.Wrap
      color: row.foreground
      selectionColor: Style.selectionFillFor(row.foreground, Commons.Color.accent)
      selectedTextColor: row.foreground
      font.family: row.fontFamily
      font.pixelSize: Style.font.body
      leftPadding: Style.spacing.controlPaddingX
      rightPadding: Style.spacing.controlPaddingX
      topPadding: Style.space(4) + Border.top(spec)
      bottomPadding: Style.space(4) + Border.bottom(spec)
      background: BorderSurface {
        color: Style.controlFill(true, false, row.foreground, Commons.Color.accent)
        borderSpec: area.spec
        radius: Style.cornerRadius
      }
      onTextChanged: {
        // Takes no more than fits, as a text field does: what was just typed or
        // pasted ends at the cursor.
        var extra = length - row.maxLength
        if (extra > 0) remove(Math.max(0, cursorPosition - extra), Math.max(extra, cursorPosition))
        else row.drafted(text)
      }
      onCursorRectangleChanged: row.caretMoved(editor.y + cursorRectangle.y - topPadding,
        editor.y + cursorRectangle.y + cursorRectangle.height + bottomPadding)
      Keys.onPressed: function(event) {
        // Accepted here, or Return would go on to the panel and tick the note.
        // Accepted first: ending the edit takes this box away.
        var enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
        if (!enter && [Qt.Key_Escape, Qt.Key_Tab, Qt.Key_Backtab].indexOf(event.key) < 0) return
        event.accepted = true
        if (enter && (event.modifiers & Qt.ShiftModifier) && !row.folder) {
          remove(selectionStart, selectionEnd)
          insert(cursorPosition, "\n")
        } else if (enter) row.committed(text)
        else if (event.key === Qt.Key_Escape) row.canceled()
      }
    }
  }
}

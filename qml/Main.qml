import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts
import FlashRead.WebView 1.0

ApplicationWindow {
    id: window

    width: 1240
    height: 800
    minimumWidth: 860
    minimumHeight: 540
    visible: true
    title: (documentController.title.length > 0 ? documentController.title : "FlashRead")
        + (documentController.isModified ? " • (未保存)" : "") + " - FlashRead"

    function themeFor(id) {
        if (id === "github-dark") {
            return { window: "#0d1117", chrome: "#161b22", panel: "#161b22", reader: "#0d1117",
                border: "#30363d", text: "#e6edf3", muted: "#848d97", accent: "#2f81f7",
                hover: "#21262d", pressed: "#30363d", drop: "#1c2128", scroll: "#30363d",
                code: "#161b22", codeBorder: "#30363d", codeHeader: "#1c2128", codeLineBorder: "#262c36", quote: "#161b22", table: "#161b22" }
        }
        if (id === "dracula") {
            return { window: "#282a36", chrome: "#21222c", panel: "#21222c", reader: "#282a36",
                border: "#44475a", text: "#f8f8f2", muted: "#6272a4", accent: "#bd93f9",
                hover: "#343746", pressed: "#44475a", drop: "#282a36", scroll: "#44475a",
                code: "#1e1f29", codeBorder: "#44475a", codeHeader: "#242633", codeLineBorder: "#343746", quote: "#21222c", table: "#21222c" }
        }
        if (id === "nord") {
            return { window: "#2e3440", chrome: "#3b4252", panel: "#3b4252", reader: "#2e3440",
                border: "#434c5e", text: "#eceff4", muted: "#7b88a1", accent: "#88c0d0",
                hover: "#434c5e", pressed: "#4c566a", drop: "#3b4252", scroll: "#434c5e",
                code: "#242933", codeBorder: "#434c5e", codeHeader: "#2b303c", codeLineBorder: "#353c4a", quote: "#3b4252", table: "#3b4252" }
        }
        if (id === "one-dark") {
            return { window: "#282c34", chrome: "#21252b", panel: "#21252b", reader: "#282c34",
                border: "#3e4451", text: "#abb2bf", muted: "#5c6370", accent: "#61afef",
                hover: "#2c313a", pressed: "#3e4451", drop: "#21252b", scroll: "#3e4451",
                code: "#1e2227", codeBorder: "#3e4451", codeHeader: "#23272e", codeLineBorder: "#2c313a", quote: "#21252b", table: "#21252b" }
        }
        if (id === "vitepress") {
            return { window: "#ffffff", chrome: "#f6f6f7", panel: "#f6f6f7", reader: "#ffffff",
                border: "#e2e2e3", text: "#213547", muted: "#606067", accent: "#10b981",
                hover: "#f1f1f2", pressed: "#e2e2e3", drop: "#f6f6f7", scroll: "#e2e2e3",
                code: "#f6f8fa", codeBorder: "#e2e8f0", codeHeader: "#eef0f3", codeLineBorder: "#e2e8f0", quote: "#f6f6f7", table: "#f6f6f7" }
        }
        if (id === "vscode-dark") {
            return { window: "#1e1e1e", chrome: "#252526", panel: "#252526", reader: "#1e1e1e",
                border: "#3c3c3c", text: "#cccccc", muted: "#858585", accent: "#007acc",
                hover: "#2a2d2e", pressed: "#37373d", drop: "#252526", scroll: "#424242",
                code: "#1e1e1e", codeBorder: "#333333", codeHeader: "#252526", codeLineBorder: "#2a2d2e", quote: "#252526", table: "#252526" }
        }
        if (id === "paper") {
            return { window: "#fffaf0", chrome: "#f7f0e1", panel: "#f7f0e1", reader: "#fffaf0",
                border: "#d7c9b4", text: "#3b3228", muted: "#76695a", accent: "#9a5b2d",
                hover: "#ece1ce", pressed: "#dfcdae", drop: "#f7f0e1", scroll: "#d7c9b4",
                code: "#f4ece0", codeBorder: "#d8ccb5", codeHeader: "#e9decb", codeLineBorder: "#ded2bd", quote: "#f7f0e1", table: "#f7f0e1" }
        }
        return { window: "#ffffff", chrome: "#f6f8fa", panel: "#f6f8fa", reader: "#ffffff",
            border: "#d0d7de", text: "#1f2328", muted: "#656d76", accent: "#0969da",
            hover: "#eaeef2", pressed: "#d0d7de", drop: "#f6f8fa", scroll: "#d0d7de",
            code: "#f8fafc", codeBorder: "#e2e8f0", codeHeader: "#f1f5f9", codeLineBorder: "#e2e8f0", quote: "#f8fafc", table: "#f8fafc" }
    }

    property var theme: themeFor(workspaceController.themeId)
    property bool hasDocument: documentController.filePath.length > 0 || documentController.content.length > 0
    property bool outlineManuallyClosed: false
    property bool hasOutline: documentController.outline.length > 0
    property bool outlineVisible: hasOutline && !outlineManuallyClosed && !zenMode
    property real outlineWidth: 236

    // Interaction Modes: "read" | "split" | "edit"
    property string viewMode: "read"

    // Split View Proportional Width (keeps Editor & Preview balanced at any window/sidebar size)
    property real splitRatio: 0.46
    property real availableSplitWidth: Math.max(520, contentArea.width - (hasDocument && outlineVisible ? outlineWidth : 0))
    property real editorWidth: Math.max(260, Math.min(availableSplitWidth - 260, Math.round(availableSplitWidth * splitRatio)))

    // Modern UX States
    property string activeHeadingTitle: ""
    property string outlineFilterText: ""
    property bool pinnedSectionExpanded: true
    property bool recentSectionExpanded: true
    property bool recentShowAll: false
    property bool foldersSectionExpanded: true
    property bool findBarVisible: false
    property int findCurrentIndex: 0
    property int findTotalCount: 0
    property bool syncScrollEnabled: true
    property bool autoSaveEnabled: true
    property bool zenMode: false
    property string toastText: ""

    // State for creating and renaming
    property string creatingType: "" // "" | "file" | "folder"
    property string creatingTargetFolder: ""
    property string renamingPath: ""

    function showToast(msg) {
        if (!msg || msg.length === 0) return
        toastText = msg
        toastHideTimer.restart()
    }

    function toggleZenMode() {
        zenMode = !zenMode
        if (zenMode) {
            workspaceController.sidebarVisible = false
            window.showFullScreen()
            showToast("已进入沉浸阅读模式 (按 F11 退出)")
        } else {
            window.showNormal()
            workspaceController.sidebarVisible = true
            showToast("已退出沉浸模式")
        }
    }

    function openFindBar() {
        findBarVisible = true
        findInput.forceActiveFocus()
        findInput.selectAll()
        if (findInput.text.length > 0) {
            triggerFind(true)
        }
    }

    function closeFindBar() {
        findBarVisible = false
        findCurrentIndex = 0
        findTotalCount = 0
        if (markdownWebView && markdownWebView.ready) {
            markdownWebView.clearFind()
        }
    }

    function triggerFind(forward) {
        let q = findInput.text.trim()
        if (q.length === 0) {
            findCurrentIndex = 0
            findTotalCount = 0
            if (markdownWebView && markdownWebView.ready) markdownWebView.clearFind()
            return
        }
        if (viewMode !== "edit" && markdownWebView && markdownWebView.ready) {
            markdownWebView.findInPage(q, forward)
        } else if (editorTextArea) {
            let text = editorTextArea.text.toLowerCase()
            let needle = q.toLowerCase()
            let matches = []
            let pos = text.indexOf(needle)
            while (pos !== -1) {
                matches.push(pos)
                pos = text.indexOf(needle, pos + needle.length)
            }
            findTotalCount = matches.length
            if (matches.length === 0) {
                findCurrentIndex = 0
                return
            }
            if (forward) {
                findCurrentIndex = (findCurrentIndex % matches.length) + 1
            } else {
                findCurrentIndex = ((findCurrentIndex - 2 + matches.length) % matches.length) + 1
            }
            let matchPos = matches[findCurrentIndex - 1]
            editorTextArea.select(matchPos, matchPos + q.length)
        }
    }

    function startCreate(type, folderPath) {
        creatingTargetFolder = (folderPath && folderPath.length > 0) ? folderPath : workspaceController.currentFolderPath
        creatingType = type
        foldersSectionExpanded = true
    }

    function cancelCreate() {
        creatingType = ""
        creatingTargetFolder = ""
    }

    function startRename(path, title) {
        renamingPath = path
    }

    function cancelRename() {
        renamingPath = ""
    }

    function triggerNewFile() {
        if (workspaceController.hasMountedFolders) {
            startCreate("file", workspaceController.currentFolderPath)
        } else {
            workspaceController.newUntitledDocument()
            if (viewMode === "read") viewMode = "split"
        }
    }

    function triggerNewFolder() {
        if (workspaceController.hasMountedFolders) {
            startCreate("folder", workspaceController.currentFolderPath)
        } else {
            folderDialog.open()
        }
    }

    function confirmDelete(path, title) {
        deleteConfirmDialog.targetPath = path
        deleteConfirmDialog.targetTitle = title
        deleteConfirmDialog.open()
    }

    function saveDocument() {
        if (viewMode !== "read" && editorTextArea) {
            documentController.updateContent(editorTextArea.text)
        }
        if (documentController.filePath.length === 0) {
            saveAsDialog.open()
        } else {
            if (documentController.saveContent(viewMode !== "read" && editorTextArea ? editorTextArea.text : documentController.content)) {
                showToast("✓ 文档已保存: " + documentController.title)
            }
        }
    }

    function formatText(prefix, suffix, defaultPlaceholder) {
        if (viewMode === "read") viewMode = "split"
        let start = editorTextArea.selectionStart
        let end = editorTextArea.selectionEnd
        let sel = editorTextArea.selectedText
        if (sel.length === 0) sel = defaultPlaceholder
        let replacement = prefix + sel + suffix
        editorTextArea.remove(start, end)
        editorTextArea.insert(start, replacement)
        editorTextArea.select(start + prefix.length, start + prefix.length + sel.length)
        editorTextArea.forceActiveFocus()
    }

    function activateHistoryItem(item) {
        if (!item.available) {
            missingItemDialog.targetPath = item.path
            missingItemDialog.targetTitle = item.title
            missingItemDialog.open()
            return
        }
        if (item.type === "folder") {
            workspaceController.addWorkspaceFolder(item.path)
        } else {
            workspaceController.openPath(item.path)
        }
    }

    Connections {
        target: documentController
        function onDocumentChanged() {
            outlineManuallyClosed = false
        }
        function onDocumentLoaded() {
            if (editorTextArea && editorTextArea.text !== documentController.content) {
                let oldCursor = editorTextArea.cursorPosition
                let oldScrollY = editorFlickable ? editorFlickable.contentY : 0
                editorTextArea.text = documentController.content
                editorTextArea.cursorPosition = Math.min(oldCursor, editorTextArea.length)
                if (editorFlickable) {
                    editorFlickable.contentY = Math.min(oldScrollY, Math.max(0, editorFlickable.contentHeight - editorFlickable.height))
                }
            }
        }
        function onDocumentHotReloaded(fileName) {
            showToast("⚡ 检测到外部更新，已自动热重载: " + fileName)
        }
    }

    Component.onCompleted: {
        if (documentController.content.length > 0 && editorTextArea) {
            editorTextArea.text = documentController.content
        }
    }

    onViewModeChanged: {
        if (viewMode !== "read" && editorTextArea) {
            editorTextArea.forceActiveFocus()
        }
    }

    palette {
        window: theme.window
        windowText: theme.text
        base: theme.reader
        text: theme.text
        button: theme.chrome
        buttonText: theme.text
        highlight: theme.accent
        highlightedText: "white"
        mid: theme.border
    }

    // Modern Custom Vector Icon Component
    component AppIcon: Canvas {
        id: canvasIcon
        property string name: "file"
        property color color: theme.text
        property real size: 16
        implicitWidth: size
        implicitHeight: size
        width: size
        height: size
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate

        onColorChanged: requestPaint()
        onNameChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            var s = width / 16.0
            ctx.scale(s, s)
            ctx.lineWidth = 1.4
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.strokeStyle = color
            ctx.fillStyle = color

            if (name === "file") {
                ctx.beginPath();
                ctx.moveTo(3.5, 2); ctx.lineTo(10, 2); ctx.lineTo(13, 5); ctx.lineTo(13, 14); ctx.lineTo(3.5, 14); ctx.closePath();
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(10, 2); ctx.lineTo(10, 5); ctx.lineTo(13, 5);
                ctx.stroke();
            } else if (name === "file-plus") {
                ctx.beginPath();
                ctx.moveTo(3.5, 2); ctx.lineTo(10, 2); ctx.lineTo(13, 5); ctx.lineTo(13, 14); ctx.lineTo(3.5, 14); ctx.closePath();
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(10, 2); ctx.lineTo(10, 5); ctx.lineTo(13, 5);
                ctx.moveTo(8.25, 7.5); ctx.lineTo(8.25, 11.5);
                ctx.moveTo(6.25, 9.5); ctx.lineTo(10.25, 9.5);
                ctx.stroke();
            } else if (name === "folder") {
                ctx.beginPath();
                ctx.moveTo(2, 4); ctx.lineTo(6, 4); ctx.lineTo(7.5, 5.5); ctx.lineTo(14, 5.5); ctx.lineTo(14, 13); ctx.lineTo(2, 13); ctx.closePath();
                ctx.stroke();
            } else if (name === "folder-plus") {
                ctx.beginPath();
                ctx.moveTo(2, 4); ctx.lineTo(6, 4); ctx.lineTo(7.5, 5.5); ctx.lineTo(14, 5.5); ctx.lineTo(14, 13); ctx.lineTo(2, 13); ctx.closePath();
                ctx.moveTo(8, 7.5); ctx.lineTo(8, 11);
                ctx.moveTo(6.25, 9.25); ctx.lineTo(9.75, 9.25);
                ctx.stroke();
            } else if (name === "folder-open") {
                ctx.beginPath();
                ctx.moveTo(2, 4); ctx.lineTo(6, 4); ctx.lineTo(7.5, 5.5); ctx.lineTo(13, 5.5);
                ctx.moveTo(2, 7); ctx.lineTo(4, 13); ctx.lineTo(14, 13); ctx.lineTo(15, 7); ctx.closePath();
                ctx.stroke();
            } else if (name === "refresh") {
                ctx.beginPath();
                ctx.arc(8, 8, 4.8, -0.4, Math.PI * 1.55);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(6, 1.5); ctx.lineTo(9.2, 2.8); ctx.lineTo(8, 6);
                ctx.stroke();
            } else if (name === "sidebar") {
                ctx.strokeRect(2.5, 2.5, 11, 11);
                ctx.beginPath();
                ctx.moveTo(6.5, 2.5); ctx.lineTo(6.5, 13.5);
                ctx.stroke();
            } else if (name === "save") {
                ctx.beginPath();
                ctx.moveTo(3, 2.5); ctx.lineTo(11, 2.5); ctx.lineTo(13, 4.5); ctx.lineTo(13, 13.5); ctx.lineTo(3, 13.5); ctx.closePath();
                ctx.stroke();
                ctx.strokeRect(5.5, 8.5, 5, 5);
                ctx.beginPath();
                ctx.moveTo(5.5, 2.5); ctx.lineTo(5.5, 5.5); ctx.lineTo(10.5, 5.5); ctx.lineTo(10.5, 2.5);
                ctx.stroke();
            } else if (name === "search") {
                ctx.beginPath();
                ctx.arc(6.8, 6.8, 4, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(9.8, 9.8); ctx.lineTo(13.5, 13.5);
                ctx.stroke();
            } else if (name === "mode-read") {
                ctx.beginPath();
                ctx.moveTo(2, 8);
                ctx.quadraticCurveTo(8, 3, 14, 8);
                ctx.quadraticCurveTo(8, 13, 2, 8);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(8, 8, 1.8, 0, Math.PI * 2);
                ctx.stroke();
            } else if (name === "mode-split") {
                ctx.strokeRect(2.5, 2.5, 11, 11);
                ctx.beginPath();
                ctx.moveTo(8, 2.5); ctx.lineTo(8, 13.5);
                ctx.stroke();
            } else if (name === "mode-edit") {
                ctx.beginPath();
                ctx.moveTo(10.5, 3.5); ctx.lineTo(12.5, 5.5);
                ctx.moveTo(3, 13); ctx.lineTo(3.5, 10.5); ctx.lineTo(10.5, 3.5); ctx.lineTo(12.5, 5.5); ctx.lineTo(5.5, 12.5); ctx.closePath();
                ctx.stroke();
            } else if (name === "palette") {
                ctx.beginPath();
                ctx.arc(8, 8, 5.5, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(5.5, 6, 0.8, 0, Math.PI * 2);
                ctx.arc(8, 5, 0.8, 0, Math.PI * 2);
                ctx.arc(10.5, 6.5, 0.8, 0, Math.PI * 2);
                ctx.fill();
            } else if (name === "toc") {
                ctx.beginPath();
                ctx.moveTo(6, 4); ctx.lineTo(13.5, 4);
                ctx.moveTo(6, 8); ctx.lineTo(11.5, 8);
                ctx.moveTo(6, 12); ctx.lineTo(13, 12);
                ctx.moveTo(3, 4); ctx.lineTo(3.5, 4);
                ctx.moveTo(3, 8); ctx.lineTo(3.5, 8);
                ctx.moveTo(3, 12); ctx.lineTo(3.5, 12);
                ctx.stroke();
            } else if (name === "history") {
                ctx.beginPath();
                ctx.arc(8, 8, 5.5, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(8, 5); ctx.lineTo(8, 8); ctx.lineTo(10.5, 9.5);
                ctx.stroke();
            } else if (name === "trash") {
                ctx.beginPath();
                ctx.moveTo(3.5, 5); ctx.lineTo(12.5, 5);
                ctx.moveTo(4.8, 5); ctx.lineTo(5.2, 13); ctx.lineTo(10.8, 13); ctx.lineTo(11.2, 5);
                ctx.moveTo(6.5, 3); ctx.lineTo(9.5, 3);
                ctx.stroke();
            } else if (name === "close") {
                ctx.beginPath();
                ctx.moveTo(4, 4); ctx.lineTo(12, 12);
                ctx.moveTo(12, 4); ctx.lineTo(4, 12);
                ctx.stroke();
            } else if (name === "check") {
                ctx.beginPath();
                ctx.moveTo(3.5, 8.5); ctx.lineTo(6.5, 11.5); ctx.lineTo(12.5, 4.5);
                ctx.stroke();
            } else if (name === "more") {
                ctx.beginPath();
                ctx.arc(4, 8, 1.1, 0, Math.PI * 2);
                ctx.arc(8, 8, 1.1, 0, Math.PI * 2);
                ctx.arc(12, 8, 1.1, 0, Math.PI * 2);
                ctx.fill();
            } else if (name === "chevron-down") {
                ctx.beginPath();
                ctx.moveTo(4.5, 6.5); ctx.lineTo(8, 10); ctx.lineTo(11.5, 6.5);
                ctx.stroke();
            } else if (name === "chevron-right") {
                ctx.beginPath();
                ctx.moveTo(6.5, 4.5); ctx.lineTo(10, 8); ctx.lineTo(6.5, 11.5);
                ctx.stroke();
            } else if (name === "bold") {
                ctx.beginPath();
                ctx.moveTo(5, 3); ctx.lineTo(9, 3); ctx.arc(9, 5.5, 2.5, -Math.PI/2, Math.PI/2);
                ctx.lineTo(9.5, 8); ctx.arc(9.5, 10.5, 2.5, -Math.PI/2, Math.PI/2); ctx.lineTo(5, 13); ctx.closePath();
                ctx.stroke();
            } else if (name === "italic") {
                ctx.beginPath();
                ctx.moveTo(9, 3); ctx.lineTo(6, 13);
                ctx.moveTo(7, 3); ctx.lineTo(11, 3);
                ctx.moveTo(4, 13); ctx.lineTo(8, 13);
                ctx.stroke();
            } else if (name === "code") {
                ctx.beginPath();
                ctx.moveTo(5.5, 5); ctx.lineTo(2.5, 8); ctx.lineTo(5.5, 11);
                ctx.moveTo(10.5, 5); ctx.lineTo(13.5, 8); ctx.lineTo(10.5, 11);
                ctx.stroke();
            } else if (name === "quote") {
                ctx.beginPath();
                ctx.moveTo(3.5, 3); ctx.lineTo(3.5, 13);
                ctx.moveTo(6.5, 6); ctx.lineTo(12.5, 6);
                ctx.moveTo(6.5, 10); ctx.lineTo(10.5, 10);
                ctx.stroke();
            } else if (name === "list") {
                ctx.beginPath();
                ctx.moveTo(6, 4.5); ctx.lineTo(13.5, 4.5);
                ctx.moveTo(6, 8.5); ctx.lineTo(13.5, 8.5);
                ctx.moveTo(6, 12.5); ctx.lineTo(13.5, 12.5);
                ctx.arc(3.5, 4.5, 0.9, 0, Math.PI * 2);
                ctx.arc(3.5, 8.5, 0.9, 0, Math.PI * 2);
                ctx.arc(3.5, 12.5, 0.9, 0, Math.PI * 2);
                ctx.stroke();
            } else if (name === "chevron-up") {
                ctx.beginPath();
                ctx.moveTo(4.5, 9.5); ctx.lineTo(8, 6); ctx.lineTo(11.5, 9.5);
                ctx.stroke();
            } else if (name === "plus") {
                ctx.beginPath();
                ctx.moveTo(8, 3.5); ctx.lineTo(8, 12.5);
                ctx.moveTo(3.5, 8); ctx.lineTo(12.5, 8);
                ctx.stroke();
            } else if (name === "copy") {
                ctx.strokeRect(5.5, 5.5, 8, 8);
                ctx.beginPath();
                ctx.moveTo(10.5, 5.5); ctx.lineTo(10.5, 2.5); ctx.lineTo(2.5, 2.5); ctx.lineTo(2.5, 10.5); ctx.lineTo(5.5, 10.5);
                ctx.stroke();
            } else if (name === "export") {
                ctx.beginPath();
                ctx.moveTo(8, 10.5); ctx.lineTo(8, 2.5);
                ctx.moveTo(5, 5.5); ctx.lineTo(8, 2.5); ctx.lineTo(11, 5.5);
                ctx.moveTo(3, 10.5); ctx.lineTo(3, 13.5); ctx.lineTo(13, 13.5); ctx.lineTo(13, 10.5);
                ctx.stroke();
            } else if (name === "table") {
                ctx.strokeRect(2.5, 3, 11, 10);
                ctx.beginPath();
                ctx.moveTo(2.5, 6.5); ctx.lineTo(13.5, 6.5);
                ctx.moveTo(2.5, 9.8); ctx.lineTo(13.5, 9.8);
                ctx.moveTo(8, 3); ctx.lineTo(8, 13);
                ctx.stroke();
            } else if (name === "link") {
                ctx.beginPath();
                ctx.arc(5.5, 8, 2.8, Math.PI * 0.5, Math.PI * 1.5);
                ctx.lineTo(7, 5.2);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(10.5, 8, 2.8, -Math.PI * 0.5, Math.PI * 0.5);
                ctx.lineTo(9, 10.8);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(6, 8); ctx.lineTo(10, 8);
                ctx.stroke();
            } else if (name === "task") {
                ctx.strokeRect(2.5, 3, 11, 10);
                ctx.beginPath();
                ctx.moveTo(5, 8); ctx.lineTo(7, 10); ctx.lineTo(11, 5.5);
                ctx.stroke();
            } else if (name === "zen") {
                ctx.beginPath();
                ctx.moveTo(2.5, 6); ctx.lineTo(2.5, 2.5); ctx.lineTo(6, 2.5);
                ctx.moveTo(10, 2.5); ctx.lineTo(13.5, 2.5); ctx.lineTo(13.5, 6);
                ctx.moveTo(13.5, 10); ctx.lineTo(13.5, 13.5); ctx.lineTo(10, 13.5);
                ctx.moveTo(6, 13.5); ctx.lineTo(2.5, 13.5); ctx.lineTo(2.5, 10);
                ctx.stroke();
            } else if (name === "pin") {
                ctx.beginPath();
                ctx.moveTo(9.5, 2.5);
                ctx.lineTo(13.5, 6.5);
                ctx.lineTo(11, 8.5);
                ctx.lineTo(11.5, 11);
                ctx.lineTo(5, 4.5);
                ctx.lineTo(7.5, 5);
                ctx.closePath();
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(7.8, 8.2);
                ctx.lineTo(3, 13);
                ctx.stroke();
            }
        }
    }

    // Reusable Icon Button
    component IconButton: Button {
        id: iconBtn
        property string iconName: "file"
        property real iconSize: 14
        property string tooltip: ""
        property color iconColor: hovered ? theme.text : theme.muted
        implicitWidth: 28
        implicitHeight: 28
        ToolTip.visible: hovered && tooltip.length > 0
        ToolTip.text: tooltip
        contentItem: AppIcon {
            anchors.centerIn: parent
            name: iconBtn.iconName
            size: iconBtn.iconSize
            color: iconBtn.iconColor
        }
        background: Rectangle {
            radius: 4
            color: iconBtn.down ? theme.pressed : (iconBtn.hovered ? theme.hover : "transparent")
        }
    }

    component ActionButton: Button {
        id: control
        implicitHeight: 30
        implicitWidth: 88
        font.pixelSize: 13
        contentItem: Label {
            text: control.text
            color: theme.text
            font: control.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 5
            color: control.down ? theme.pressed : control.hovered ? theme.hover : "transparent"
            border.width: 1
            border.color: theme.border
        }
    }

    component ContextMenu: Menu {
        popupType: Popup.Window
        implicitWidth: 190
        padding: 6
        background: Rectangle {
            radius: 8
            color: theme.chrome
            border.width: 1
            border.color: theme.border
        }
    }

    component ContextMenuItem: MenuItem {
        id: control
        implicitHeight: 34
        leftPadding: 10
        rightPadding: 10
        contentItem: Label {
            text: control.text
            color: control.enabled ? theme.text : theme.muted
            font.pixelSize: 12
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 5
            color: control.highlighted ? theme.hover : "transparent"
        }
    }

    component ContextMenuSeparator: MenuSeparator {
        topPadding: 5
        bottomPadding: 5
        contentItem: Rectangle {
            implicitHeight: 1
            color: theme.border
        }
    }

    component AppScrollBar: ScrollBar {
        id: control
        policy: ScrollBar.AsNeeded
        width: 6
        hoverEnabled: false
        padding: 1
        minimumSize: 0.025
        background: Rectangle {
            implicitWidth: control.width
            implicitHeight: control.height
            color: "transparent"
        }
        contentItem: Rectangle {
            implicitWidth: 4
            height: Math.max(20, control.visualSize * control.availableHeight * 0.72)
            radius: 2
            color: theme.scroll
            opacity: control.size < 1.0 ? 0.45 : 0
            border.width: 0
        }
    }

    FileDialog {
        id: fileDialog
        title: "打开 Markdown 或文本"
        nameFilters: ["Markdown / 文本 (*.md *.markdown *.mdown *.txt)", "所有文件 (*)"]
        onAccepted: workspaceController.handleUrl(selectedFile)
    }

    FolderDialog {
        id: folderDialog
        title: "选择工作区文件夹"
        onAccepted: workspaceController.handleUrl(selectedFolder)
    }

    FileDialog {
        id: saveAsDialog
        title: "保存 Markdown 文档"
        fileMode: FileDialog.SaveFile
        nameFilters: ["Markdown 文档 (*.md)", "所有文件 (*)"]
        defaultSuffix: "md"
        onAccepted: {
            let path = selectedFile.toString()
            if (path.startsWith("file:///")) {
                path = decodeURIComponent(path.substring(8))
            }
            if (documentController.saveContentAs(path, editorTextArea.text)) {
                showToast("✓ 已另存为: " + path)
            }
        }
    }

    FileDialog {
        id: exportHtmlDialog
        title: "导出为独立 HTML 网页"
        fileMode: FileDialog.SaveFile
        nameFilters: ["HTML 网页 (*.html)", "所有文件 (*)"]
        defaultSuffix: "html"
        onAccepted: {
            if (documentController.exportHtml(selectedFile.toString())) {
                showToast("✓ 已成功导出独立 HTML 文档")
            }
        }
    }

    ContextMenu {
        id: sidebarAddMenu
        ContextMenuItem { text: "添加文档目录到侧栏…"; onTriggered: folderDialog.open() }
        ContextMenuItem { text: "打开本地 Markdown 文档…"; onTriggered: fileDialog.open() }
        ContextMenuSeparator {}
        ContextMenuItem { text: "新建 Markdown 文档 (Ctrl+N)"; onTriggered: triggerNewFile() }
    }

    ContextMenu {
        id: recentMenu
        property string targetPath: ""
        property bool targetPinned: false
        ContextMenuItem {
            text: "打开阅读"
            onTriggered: workspaceController.openPath(recentMenu.targetPath)
        }
        ContextMenuItem {
            text: "进入分屏编辑模式"
            onTriggered: {
                workspaceController.openPath(recentMenu.targetPath)
                viewMode = "split"
                if (editorTextArea) {
                    editorTextArea.forceActiveFocus()
                }
            }
        }
        ContextMenuItem {
            text: recentMenu.targetPinned ? "取消置顶收藏" : "置顶收藏"
            onTriggered: {
                workspaceController.togglePin(recentMenu.targetPath)
                showToast(recentMenu.targetPinned ? "已取消置顶" : "✓ 已置顶到侧栏顶部")
            }
        }
        ContextMenuItem {
            text: "将所在目录加入左侧文档目录"
            onTriggered: {
                workspaceController.addFileParentToWorkspace(recentMenu.targetPath)
                showToast("✓ 已将所在目录添加到左侧文档目录")
            }
        }
        ContextMenuItem { text: "复制路径"; onTriggered: { workspaceController.copyPath(recentMenu.targetPath); showToast("✓ 路径已复制"); } }
        ContextMenuItem { text: "在资源管理器显示"; onTriggered: workspaceController.revealPath(recentMenu.targetPath) }
        ContextMenuSeparator {}
        ContextMenuItem { text: "从历史记录移除"; onTriggered: workspaceController.removeHistoryItem(recentMenu.targetPath) }
    }

    ContextMenu {
        id: tabContextMenu
        property string targetPath: ""
        property string targetTitle: ""
        property bool targetIsExternal: false
        property bool targetPinned: false
        ContextMenuItem {
            text: "关闭标签 (Ctrl+W)"
            onTriggered: workspaceController.closeTab(tabContextMenu.targetPath)
        }
        ContextMenuItem {
            text: "关闭其他标签"
            enabled: workspaceController.openTabs.length > 1
            onTriggered: workspaceController.closeOtherTabs(tabContextMenu.targetPath)
        }
        ContextMenuItem {
            text: "关闭右侧标签"
            onTriggered: workspaceController.closeTabsToRight(tabContextMenu.targetPath)
        }
        ContextMenuItem {
            text: "关闭全部标签"
            onTriggered: workspaceController.closeAllTabs()
        }
        ContextMenuSeparator {}
        ContextMenuItem {
            text: tabContextMenu.targetPinned ? "取消置顶收藏" : "置顶收藏"
            onTriggered: {
                workspaceController.togglePin(tabContextMenu.targetPath)
                showToast(tabContextMenu.targetPinned ? "已取消置顶" : "✓ 已置顶到侧栏顶部")
            }
        }
        ContextMenuItem {
            text: "将所在目录加入左侧文档目录"
            visible: tabContextMenu.targetIsExternal
            onTriggered: {
                workspaceController.addFileParentToWorkspace(tabContextMenu.targetPath)
                workspaceController.sidebarVisible = true
                showToast("✓ 已添加到左侧文档目录")
            }
        }
        ContextMenuItem { text: "复制文件路径"; onTriggered: { workspaceController.copyPath(tabContextMenu.targetPath); showToast("✓ 路径已复制"); } }
        ContextMenuItem { text: "在资源管理器中显示"; onTriggered: workspaceController.revealPath(tabContextMenu.targetPath) }
    }

    Popup {
        id: allTabsPopup
        popupType: Popup.Window
        parent: Overlay.overlay
        width: 290
        padding: 8
        background: Rectangle {
            radius: 8
            color: theme.chrome
            border.width: 1
            border.color: theme.border
        }
        contentItem: ColumnLayout {
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 4
                Label {
                    Layout.fillWidth: true
                    text: "已打开文档 (" + workspaceController.openTabs.length + ")"
                    color: theme.muted
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
                Button {
                    visible: workspaceController.openTabs.length > 1
                    implicitHeight: 22
                    implicitWidth: 62
                    contentItem: Label {
                        text: "关闭其他"
                        color: theme.muted
                        font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 4
                        color: parent.hovered ? theme.hover : "transparent"
                    }
                    onClicked: {
                        if (documentController.filePath.length > 0) {
                            workspaceController.closeOtherTabs(documentController.filePath)
                        }
                        allTabsPopup.close()
                    }
                }
                Button {
                    visible: workspaceController.openTabs.length > 0
                    implicitHeight: 22
                    implicitWidth: 62
                    contentItem: Label {
                        text: "关闭全部"
                        color: "#ff7b72"
                        font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 4
                        color: parent.hovered ? theme.hover : "transparent"
                    }
                    onClicked: {
                        workspaceController.closeAllTabs()
                        allTabsPopup.close()
                    }
                }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.border }
            ListView {
                id: allTabsListView
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(320, workspaceController.openTabs.length * 40)
                clip: true
                model: workspaceController.openTabs
                ScrollBar.vertical: AppScrollBar {}
                delegate: Rectangle {
                    required property var modelData
                    width: allTabsListView.width
                    height: 40
                    radius: 5
                    color: modelData.active ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.14)
                         : (allTabRowMouse.containsMouse ? theme.hover : "transparent")
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 6
                        spacing: 6
                        AppIcon {
                            name: "file"
                            size: 13
                            color: modelData.active ? theme.accent : theme.muted
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 1
                            Label {
                                width: parent.width
                                text: modelData.title + (modelData.modified ? " •" : "")
                                elide: Text.ElideRight
                                color: modelData.active ? theme.accent : theme.text
                                font.pixelSize: 12
                                font.weight: modelData.active ? Font.DemiBold : Font.Normal
                            }
                            Label {
                                width: parent.width
                                text: modelData.folderName || ""
                                elide: Text.ElideRight
                                color: theme.muted
                                font.pixelSize: 10
                            }
                        }
                        IconButton {
                            iconName: "close"
                            iconSize: 10
                            implicitWidth: 22
                            implicitHeight: 22
                            tooltip: "关闭标签"
                            onClicked: workspaceController.closeTab(modelData.path)
                        }
                    }
                    MouseArea {
                        id: allTabRowMouse
                        anchors.fill: parent
                        anchors.rightMargin: 28
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            workspaceController.activateTab(modelData.path)
                            allTabsPopup.close()
                        }
                    }
                }
            }
        }
    }

    ContextMenu {
        id: folderFileMenu
        property string targetPath: ""
        property string targetTitle: ""
        property bool targetPinned: false
        ContextMenuItem { text: "打开阅读"; onTriggered: workspaceController.openPath(folderFileMenu.targetPath) }
        ContextMenuItem { text: "进入编辑模式"; onTriggered: { workspaceController.openPath(folderFileMenu.targetPath); viewMode = "split"; } }
        ContextMenuItem {
            text: folderFileMenu.targetPinned ? "取消置顶收藏" : "置顶收藏"
            onTriggered: {
                workspaceController.togglePin(folderFileMenu.targetPath)
                showToast(folderFileMenu.targetPinned ? "已取消置顶" : "✓ 已置顶到侧栏顶部")
            }
        }
        ContextMenuSeparator {}
        ContextMenuItem { text: "重命名…"; onTriggered: startRename(folderFileMenu.targetPath, folderFileMenu.targetTitle) }
        ContextMenuItem { text: "复制文件路径"; onTriggered: { workspaceController.copyPath(folderFileMenu.targetPath); showToast("✓ 路径已复制"); } }
        ContextMenuItem { text: "在文件管理器显示"; onTriggered: workspaceController.revealPath(folderFileMenu.targetPath) }
        ContextMenuSeparator {}
        ContextMenuItem { text: "删除文件"; onTriggered: confirmDelete(folderFileMenu.targetPath, folderFileMenu.targetTitle) }
    }

    ContextMenu {
        id: folderMenu
        property string targetPath: ""
        property string targetTitle: ""
        property bool isRootFolder: false
        ContextMenuItem { text: "在此目录新建文档 (Ctrl+N)"; onTriggered: startCreate("file", folderMenu.targetPath) }
        ContextMenuItem { text: "新建子文件夹"; onTriggered: startCreate("folder", folderMenu.targetPath) }
        ContextMenuSeparator {}
        ContextMenuItem {
            text: "重命名…"
            visible: !folderMenu.isRootFolder
            onTriggered: startRename(folderMenu.targetPath, folderMenu.targetTitle)
        }
        ContextMenuItem { text: "复制文件夹路径"; onTriggered: { workspaceController.copyPath(folderMenu.targetPath); showToast("✓ 路径已复制"); } }
        ContextMenuItem { text: "在文件管理器显示"; onTriggered: workspaceController.revealPath(folderMenu.targetPath) }
        ContextMenuSeparator {}
        ContextMenuItem {
            text: "从侧栏移出此目录（不删除文件）"
            visible: folderMenu.isRootFolder
            onTriggered: {
                workspaceController.removeWorkspaceFolder(folderMenu.targetPath)
                showToast("已从侧栏移出目录: " + folderMenu.targetTitle)
            }
        }
    }

    ContextMenu {
        id: settingsMenu
        ContextMenuItem {
            text: "外观主题 ›"
            onTriggered: {
                settingsMenu.close()
                appearanceMenu.popup(settingsButton, settingsButton.width + 4, -appearanceMenu.implicitHeight)
            }
        }
    }

    ContextMenu {
        id: appearanceMenu
        ContextMenuItem { text: "GitHub Light (经典浅色)"; onTriggered: workspaceController.setThemeId("github-light") }
        ContextMenuItem { text: "GitHub Dark (现代深色)"; onTriggered: workspaceController.setThemeId("github-dark") }
        ContextMenuItem { text: "VitePress (文档绿白)"; onTriggered: workspaceController.setThemeId("vitepress") }
        ContextMenuItem { text: "One Dark Pro (经典暗黑)"; onTriggered: workspaceController.setThemeId("one-dark") }
        ContextMenuItem { text: "Dracula (吸血鬼暗色)"; onTriggered: workspaceController.setThemeId("dracula") }
        ContextMenuItem { text: "Nord (北欧极光冷杉)"; onTriggered: workspaceController.setThemeId("nord") }
        ContextMenuSeparator {}
        ContextMenuItem { text: "VS Code Dark+"; onTriggered: workspaceController.setThemeId("vscode-dark") }
        ContextMenuItem { text: "Paper (暖色纸张)"; onTriggered: workspaceController.setThemeId("paper") }
    }

    Popup {
        id: missingItemDialog
        popupType: Popup.Window
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: 360
        modal: true
        focus: true
        padding: 18
        property string targetPath: ""
        property string targetTitle: ""
        background: Rectangle {
            radius: 10
            color: theme.chrome
            border.width: 1
            border.color: theme.border
        }
        contentItem: ColumnLayout {
            spacing: 12
            Label { text: "这个项目已无法打开"; color: theme.text; font.pixelSize: 16; font.weight: Font.DemiBold }
            Label {
                Layout.fillWidth: true
                text: missingItemDialog.targetTitle + " 的路径已不存在。要从最近访问中删除吗？"
                color: theme.muted
                wrapMode: Text.Wrap
                font.pixelSize: 13
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { text: "保留"; implicitWidth: 64; onClicked: missingItemDialog.close() }
                ActionButton {
                    text: "删除"
                    implicitWidth: 64
                    onClicked: {
                        workspaceController.removeHistoryItem(missingItemDialog.targetPath)
                        missingItemDialog.close()
                    }
                }
            }
        }
    }

    Popup {
        id: deleteConfirmDialog
        popupType: Popup.Window
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: 360
        modal: true
        focus: true
        padding: 18
        property string targetPath: ""
        property string targetTitle: ""
        background: Rectangle {
            radius: 10
            color: theme.chrome
            border.width: 1
            border.color: theme.border
        }
        contentItem: ColumnLayout {
            spacing: 12
            Label { text: "确认删除文件"; color: theme.text; font.pixelSize: 16; font.weight: Font.DemiBold }
            Label {
                Layout.fillWidth: true
                text: "确定要永久删除 \"" + deleteConfirmDialog.targetTitle + "\" 吗？此操作无法撤销。"
                color: theme.muted
                wrapMode: Text.Wrap
                font.pixelSize: 13
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { text: "取消"; implicitWidth: 64; onClicked: deleteConfirmDialog.close() }
                Button {
                    implicitHeight: 30
                    implicitWidth: 64
                    text: "删除"
                    font.pixelSize: 13
                    contentItem: Label {
                        text: parent.text
                        color: "#ff7b72"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 4
                        color: parent.down ? theme.pressed : parent.hovered ? theme.hover : "transparent"
                        border.width: 1
                        border.color: "#ff7b72"
                    }
                    onClicked: {
                        workspaceController.deletePath(deleteConfirmDialog.targetPath)
                        deleteConfirmDialog.close()
                    }
                }
            }
        }
    }

    Popup {
        id: quickOpen
        popupType: Popup.Window
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(560, window.width - 48)
        height: 390
        modal: true
        focus: true
        padding: 0
        property var results: workspaceController.searchRecent(quickOpenInput.text)
        property int selectedIndex: 0
        onOpened: {
            quickOpenInput.text = ""
            selectedIndex = 0
            quickOpenInput.forceActiveFocus()
        }
        background: Rectangle {
            radius: 12
            color: theme.chrome
            border.width: 1
            border.color: theme.border
        }
        contentItem: ColumnLayout {
            spacing: 0
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 66
                color: "transparent"
                TextField {
                    id: quickOpenInput
                    anchors.fill: parent
                    anchors.margins: 14
                    placeholderText: "快速跳转：输入文件名或路径..."
                    font.pixelSize: 15
                    background: Rectangle { radius: 7; color: theme.reader; border.width: 1; border.color: theme.border }
                    onTextChanged: quickOpen.selectedIndex = 0
                    onAccepted: {
                        if (quickOpen.results.length > 0) {
                            activateHistoryItem(quickOpen.results[quickOpen.selectedIndex])
                            quickOpen.close()
                        }
                    }
                    Keys.onDownPressed: function(event) {
                        if (quickOpen.results.length > 0)
                            quickOpen.selectedIndex = Math.min(quickOpen.selectedIndex + 1, quickOpen.results.length - 1)
                        event.accepted = true
                    }
                    Keys.onUpPressed: function(event) {
                        if (quickOpen.results.length > 0)
                            quickOpen.selectedIndex = Math.max(quickOpen.selectedIndex - 1, 0)
                        event.accepted = true
                    }
                    Keys.onEscapePressed: function(event) {
                        quickOpen.close()
                        event.accepted = true
                    }
                }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.border }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.topMargin: 10
                text: quickOpenInput.text.length === 0 ? "最近访问" : "搜索结果"
                color: theme.muted
                font.pixelSize: 11
            }
            ListView {
                id: quickOpenList
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 8
                clip: true
                model: quickOpen.results
                currentIndex: quickOpen.selectedIndex
                delegate: Rectangle {
                    required property var modelData
                    width: quickOpenList.width
                    height: 52
                    radius: 6
                    color: quickMouse.containsMouse || ListView.isCurrentItem ? theme.hover : "transparent"
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        AppIcon {
                            name: modelData.type === "folder" ? "folder" : "file"
                            size: 16
                            color: theme.accent
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2
                            Label { width: parent.width; text: modelData.title; elide: Text.ElideRight; color: modelData.available ? theme.text : theme.muted; font.pixelSize: 13; font.weight: Font.Medium }
                            Label { width: parent.width; text: modelData.path; elide: Text.ElideMiddle; color: theme.muted; font.pixelSize: 11 }
                        }

                        Rectangle {
                            visible: modelData.badge !== undefined && modelData.badge.length > 0
                            implicitHeight: 20
                            implicitWidth: badgeLbl.implicitWidth + 12
                            radius: 4
                            color: theme.window
                            border.width: 1
                            border.color: theme.border
                            Label {
                                id: badgeLbl
                                anchors.centerIn: parent
                                text: modelData.badge || ""
                                color: theme.muted
                                font.pixelSize: 10
                            }
                        }
                    }
                    MouseArea {
                        id: quickMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            activateHistoryItem(modelData)
                            quickOpen.close()
                        }
                    }
                }
            }
        }
    }

    // Global Shortcuts
    Shortcut { sequence: "Ctrl+K"; onActivated: quickOpen.open() }
    Shortcut { sequence: "Meta+K"; onActivated: quickOpen.open() }
    Shortcut { sequence: "Ctrl+F"; onActivated: openFindBar() }
    Shortcut { sequence: "Meta+F"; onActivated: openFindBar() }
    Shortcut { sequence: "F11"; onActivated: toggleZenMode() }
    Shortcut {
        sequence: "Ctrl+W"
        onActivated: {
            if (documentController.filePath.length > 0) {
                workspaceController.closeTab(documentController.filePath)
            }
        }
    }
    Shortcut { sequence: "Ctrl+Tab"; onActivated: workspaceController.activateNextTab() }
    Shortcut { sequence: "Ctrl+PgDown"; onActivated: workspaceController.activateNextTab() }
    Shortcut { sequence: "Ctrl+Shift+Tab"; onActivated: workspaceController.activatePrevTab() }
    Shortcut { sequence: "Ctrl+PgUp"; onActivated: workspaceController.activatePrevTab() }
    Shortcut { sequence: "Ctrl+B"; onActivated: workspaceController.sidebarVisible = !workspaceController.sidebarVisible }
    Shortcut { sequence: "Meta+B"; onActivated: workspaceController.sidebarVisible = !workspaceController.sidebarVisible }
    Shortcut { sequence: "Ctrl+N"; onActivated: triggerNewFile() }
    Shortcut { sequence: "Meta+N"; onActivated: triggerNewFile() }
    Shortcut { sequence: "Ctrl+S"; onActivated: saveDocument() }
    Shortcut { sequence: "Meta+S"; onActivated: saveDocument() }
    Shortcut {
        sequence: "Ctrl+E"
        onActivated: {
            if (viewMode === "read") viewMode = "split"
            else if (viewMode === "split") viewMode = "edit"
            else viewMode = "read"
        }
    }
    Shortcut {
        sequence: "Meta+E"
        onActivated: {
            if (viewMode === "read") viewMode = "split"
            else if (viewMode === "split") viewMode = "edit"
            else viewMode = "read"
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ==========================================
        // LEFT SIDEBAR: Unified Single-View Navigation (Pinned + Recent Reading + Mounted Folders)
        // ==========================================
        Rectangle {
            id: sidebar
            Layout.fillHeight: true
            Layout.preferredWidth: workspaceController.sidebarVisible ? workspaceController.sidebarWidth : 0
            visible: workspaceController.sidebarVisible
            clip: true
            color: theme.panel

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // 1. Sidebar Brand Header + Quick Add Menu
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    color: "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 6

                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            color: theme.accent
                        }

                        Label {
                            text: "FlashRead"
                            color: theme.text
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }

                        IconButton {
                            id: sidebarAddBtn
                            iconName: "plus"
                            iconSize: 13
                            implicitWidth: 26
                            implicitHeight: 26
                            tooltip: "添加文档目录 / 打开或新建文档"
                            onClicked: sidebarAddMenu.popup(sidebarAddBtn, 0, sidebarAddBtn.height + 4)
                        }

                        IconButton {
                            iconName: "sidebar"
                            iconSize: 13
                            implicitWidth: 26
                            implicitHeight: 26
                            tooltip: "收起侧栏 (Ctrl+B)"
                            onClicked: workspaceController.sidebarVisible = false
                        }
                    }
                }

                // 2. Unified Search Filter Box (Filters Pinned, Recent & Mounted Folders together)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    Layout.bottomMargin: 8
                    radius: 6
                    color: theme.window
                    border.width: 1
                    border.color: wsFilterInput.activeFocus ? theme.accent : theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 6
                        spacing: 6

                        AppIcon {
                            name: "search"
                            size: 12
                            color: wsFilterInput.activeFocus ? theme.accent : theme.muted
                        }

                        TextField {
                            id: wsFilterInput
                            Layout.fillWidth: true
                            placeholderText: "筛选置顶、最近与目录..."
                            placeholderTextColor: theme.muted
                            font.pixelSize: 12
                            color: theme.text
                            padding: 0
                            verticalAlignment: Text.AlignVCenter
                            background: Item {}
                            onTextChanged: workspaceController.workspaceFilter = text
                            Keys.onEscapePressed: {
                                text = ""
                                focus = false
                            }
                        }

                        IconButton {
                            iconName: "close"
                            iconSize: 10
                            implicitWidth: 20
                            implicitHeight: 20
                            visible: wsFilterInput.text.length > 0
                            tooltip: "清除筛选"
                            onClicked: wsFilterInput.text = ""
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.border }

                // 3. SECTION 1: PINNED FAVORITES (Visible only when user pins documents)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    visible: workspaceController.pinnedFiles.length > 0

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        color: theme.chrome
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: theme.border }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 6

                            AppIcon {
                                name: window.pinnedSectionExpanded ? "chevron-down" : "chevron-right"
                                size: 10
                                color: theme.muted
                            }
                            AppIcon {
                                name: "pin"
                                size: 11
                                color: theme.accent
                            }
                            Label {
                                Layout.fillWidth: true
                                text: "置顶收藏 (" + workspaceController.pinnedFiles.length + ")"
                                color: theme.text
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.pinnedSectionExpanded = !window.pinnedSectionExpanded
                        }
                    }

                    ListView {
                        id: pinnedListView
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.pinnedSectionExpanded ? Math.min(130, workspaceController.pinnedFiles.length * 30) : 0
                        visible: height > 0
                        clip: true
                        model: workspaceController.pinnedFiles
                        ScrollBar.vertical: AppScrollBar {}

                        delegate: Rectangle {
                            required property var modelData
                            width: pinnedListView.width
                            height: 30
                            color: modelData.active ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.14)
                                 : (pinMouse.containsMouse ? theme.hover : "transparent")

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 3
                                visible: modelData.active
                                color: theme.accent
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 6
                                spacing: 6

                                AppIcon {
                                    name: "file"
                                    size: 12
                                    color: modelData.active ? theme.accent : theme.muted
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: modelData.title
                                    elide: Text.ElideRight
                                    color: modelData.active ? theme.accent : (modelData.available ? theme.text : theme.muted)
                                    font.pixelSize: 12
                                    font.weight: modelData.active ? Font.DemiBold : Font.Normal
                                }

                                IconButton {
                                    iconName: "pin"
                                    iconSize: 11
                                    implicitWidth: 22
                                    implicitHeight: 22
                                    iconColor: theme.accent
                                    visible: pinMouse.containsMouse
                                    tooltip: "取消置顶"
                                    onClicked: {
                                        workspaceController.togglePin(modelData.path)
                                        showToast("已取消置顶")
                                    }
                                }
                            }

                            MouseArea {
                                id: pinMouse
                                anchors.fill: parent
                                anchors.rightMargin: pinMouse.containsMouse ? 26 : 0
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.RightButton) {
                                        recentMenu.targetPath = modelData.path
                                        recentMenu.targetPinned = true
                                        recentMenu.popup(pinMouse, mouse.x, mouse.y)
                                    } else {
                                        activateHistoryItem(modelData)
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.border }
                }

                // 4. SECTION 2: RECENT READING (Pure Document History Timeline)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    property bool showExpandedList: window.recentShowAll || workspaceController.workspaceFilter.length > 0
                    property var displayedRecent: showExpandedList
                        ? workspaceController.recentFiles
                        : workspaceController.recentFiles.slice(0, 5)

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        color: theme.chrome
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: theme.border }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 6
                            spacing: 5

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                AppIcon {
                                    name: window.recentSectionExpanded ? "chevron-down" : "chevron-right"
                                    size: 10
                                    color: theme.muted
                                }
                                AppIcon {
                                    name: "history"
                                    size: 12
                                    color: theme.accent
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: "最近阅读"
                                    color: theme.text
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: window.recentSectionExpanded = !window.recentSectionExpanded
                                }
                            }

                            Button {
                                visible: window.recentSectionExpanded
                                    && workspaceController.recentFiles.length > 5
                                    && workspaceController.workspaceFilter.length === 0
                                implicitHeight: 20
                                implicitWidth: expandRecentLbl.implicitWidth + 10
                                contentItem: Label {
                                    id: expandRecentLbl
                                    text: window.recentShowAll ? "收起" : ("全部 (" + workspaceController.recentFiles.length + ")")
                                    color: theme.accent
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                                background: Rectangle {
                                    radius: 4
                                    color: parent.hovered ? theme.hover : "transparent"
                                }
                                onClicked: window.recentShowAll = !window.recentShowAll
                            }

                            IconButton {
                                iconName: "trash"
                                iconSize: 11
                                implicitWidth: 22
                                implicitHeight: 22
                                visible: window.recentSectionExpanded && workspaceController.recentFiles.length > 0
                                tooltip: "清空最近阅读历史"
                                onClicked: {
                                    workspaceController.clearRecent()
                                    showToast("已清空最近阅读记录")
                                }
                            }
                        }
                    }

                    ListView {
                        id: recentListView
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.recentSectionExpanded
                            ? (parent.displayedRecent.length > 0
                                ? Math.min(parent.showExpandedList ? 250 : 190, parent.displayedRecent.length * 38)
                                : 32)
                            : 0
                        visible: height > 0
                        clip: true
                        model: parent.displayedRecent
                        ScrollBar.vertical: AppScrollBar {}

                        delegate: Rectangle {
                            required property var modelData
                            width: recentListView.width
                            height: 38
                            color: modelData.active ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.14)
                                 : (recentMouse.containsMouse ? theme.hover : "transparent")

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 3
                                visible: modelData.active
                                color: theme.accent
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 6
                                spacing: 7

                                AppIcon {
                                    name: "file"
                                    size: 13
                                    color: modelData.active ? theme.accent : (modelData.available ? theme.muted : theme.border)
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Label {
                                        width: parent.width
                                        text: modelData.title
                                        elide: Text.ElideRight
                                        color: modelData.active ? theme.accent : (modelData.available ? theme.text : theme.muted)
                                        font.pixelSize: 12
                                        font.weight: modelData.active ? Font.DemiBold : Font.Normal
                                    }
                                    Label {
                                        width: parent.width
                                        text: (modelData.parentName || "") + " · " + (modelData.timeText || "")
                                        elide: Text.ElideRight
                                        color: theme.muted
                                        font.pixelSize: 10
                                    }
                                }

                                IconButton {
                                    visible: recentMouse.containsMouse || modelData.pinned
                                    iconName: "pin"
                                    iconSize: 11
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    iconColor: modelData.pinned ? theme.accent : theme.muted
                                    tooltip: modelData.pinned ? "取消置顶" : "置顶收藏"
                                    onClicked: {
                                        workspaceController.togglePin(modelData.path)
                                        showToast(modelData.pinned ? "已取消置顶" : "✓ 已置顶到侧栏顶部")
                                    }
                                }

                                IconButton {
                                    visible: recentMouse.containsMouse
                                    iconName: "close"
                                    iconSize: 10
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    tooltip: "从最近阅读移除"
                                    onClicked: workspaceController.removeHistoryItem(modelData.path)
                                }
                            }

                            MouseArea {
                                id: recentMouse
                                anchors.fill: parent
                                anchors.rightMargin: recentMouse.containsMouse ? 44 : (modelData.pinned ? 24 : 0)
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                hoverEnabled: true
                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.RightButton) {
                                        recentMenu.targetPath = modelData.path
                                        recentMenu.targetPinned = !!modelData.pinned
                                        recentMenu.popup(recentMouse, mouse.x, mouse.y)
                                    } else {
                                        activateHistoryItem(modelData)
                                    }
                                }
                                onDoubleClicked: function(mouse) {
                                    if (mouse.button === Qt.LeftButton) {
                                        activateHistoryItem(modelData)
                                        viewMode = "split"
                                        if (editorTextArea) {
                                            editorTextArea.forceActiveFocus()
                                        }
                                    }
                                }
                            }
                        }

                        Label {
                            visible: recentListView.count === 0
                            anchors.centerIn: parent
                            text: workspaceController.workspaceFilter.length > 0 ? "无匹配的最近文档" : "暂无最近阅读记录"
                            color: theme.muted
                            font.pixelSize: 11
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.border }
                }

                // 5. SECTION 3: MOUNTED DOCUMENT FOLDERS (User-curated multi-folder bookshelf)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        color: theme.chrome
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: theme.border }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 6
                            spacing: 5

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                AppIcon {
                                    name: window.foldersSectionExpanded ? "chevron-down" : "chevron-right"
                                    size: 10
                                    color: theme.muted
                                }
                                AppIcon {
                                    name: "folder-open"
                                    size: 12
                                    color: theme.accent
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: "文档目录"
                                    color: theme.text
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: window.foldersSectionExpanded = !window.foldersSectionExpanded
                                }
                            }

                            IconButton {
                                iconName: "folder-plus"
                                iconSize: 13
                                implicitWidth: 22
                                implicitHeight: 22
                                tooltip: "添加文档目录"
                                onClicked: folderDialog.open()
                            }

                            IconButton {
                                iconName: "refresh"
                                iconSize: 11
                                implicitWidth: 22
                                implicitHeight: 22
                                visible: workspaceController.hasMountedFolders
                                tooltip: "刷新所有文档目录"
                                onClicked: {
                                    workspaceController.refreshWorkspace()
                                    showToast("✓ 文档目录已刷新")
                                }
                            }
                        }
                    }

                    // Inline Create Input Box
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        Layout.margins: 6
                        radius: 4
                        visible: creatingType.length > 0 && window.foldersSectionExpanded
                        color: theme.hover
                        border.width: 1
                        border.color: theme.accent

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 4
                            spacing: 6

                            AppIcon {
                                name: creatingType === "folder" ? "folder" : "file"
                                size: 13
                                color: theme.accent
                            }

                            TextField {
                                id: inlineCreateInput
                                Layout.fillWidth: true
                                placeholderText: creatingType === "folder" ? "新建文件夹名称 (Enter确认)" : "新建文档名称.md (Enter确认)"
                                font.pixelSize: 12
                                color: theme.text
                                padding: 0
                                verticalAlignment: Text.AlignVCenter
                                background: Item {}

                                onVisibleChanged: {
                                    if (visible) {
                                        text = ""
                                        forceActiveFocus()
                                    }
                                }

                                onAccepted: {
                                    let name = text.trim()
                                    if (name.length > 0) {
                                        if (creatingType === "folder") {
                                            workspaceController.createFolder(creatingTargetFolder, name)
                                        } else {
                                            workspaceController.createFile(creatingTargetFolder, name)
                                            viewMode = "split"
                                            if (editorTextArea) {
                                                editorTextArea.forceActiveFocus()
                                            }
                                        }
                                    }
                                    cancelCreate()
                                }

                                Keys.onEscapePressed: cancelCreate()
                            }

                            IconButton {
                                iconName: "check"
                                iconSize: 12
                                tooltip: "确认创建"
                                onClicked: inlineCreateInput.accepted()
                            }

                            IconButton {
                                iconName: "close"
                                iconSize: 11
                                tooltip: "取消"
                                onClicked: cancelCreate()
                            }
                        }
                    }

                    // Multi-Root Mounted Folder Tree
                    ListView {
                        id: folderTreeList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        visible: window.foldersSectionExpanded && workspaceController.workspaceItems.length > 0
                        model: workspaceController.workspaceItems
                        ScrollBar.vertical: AppScrollBar {}

                        delegate: Rectangle {
                            required property var modelData
                            width: folderTreeList.width
                            height: 30
                            property bool isRenaming: renamingPath === modelData.path
                            property bool isRootFolder: modelData.type === "rootFolder"
                            property bool isSubfolder: modelData.type === "subfolder"
                            property bool isFolderItem: isRootFolder || isSubfolder
                            property bool isActiveDoc: !isFolderItem && documentController.filePath === modelData.path
                            property int itemDepth: modelData.depth !== undefined ? modelData.depth : 0
                            color: isActiveDoc ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.14)
                                 : (isRootFolder ? (itemMouse.containsMouse ? theme.hover : Qt.rgba(theme.border.r, theme.border.g, theme.border.b, 0.18))
                                 : (itemMouse.containsMouse ? theme.hover : "transparent"))

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 3
                                radius: 1.5
                                visible: isActiveDoc && !isRenaming
                                color: theme.accent
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8 + itemDepth * 14
                                anchors.rightMargin: 6
                                spacing: 5
                                visible: !isRenaming

                                AppIcon {
                                    visible: isFolderItem
                                    name: (modelData.expanded !== undefined ? modelData.expanded : true) ? "chevron-down" : "chevron-right"
                                    size: 10
                                    color: theme.muted
                                }

                                AppIcon {
                                    name: isFolderItem ? ((modelData.expanded !== undefined ? modelData.expanded : true) ? "folder-open" : "folder") : "file"
                                    size: 13
                                    color: isFolderItem ? theme.accent : (isActiveDoc ? theme.accent : theme.muted)
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: modelData.title
                                    elide: Text.ElideRight
                                    color: isActiveDoc ? theme.accent : (modelData.available ? theme.text : theme.muted)
                                    font.pixelSize: 12
                                    font.weight: (isRootFolder || isActiveDoc) ? Font.DemiBold : Font.Normal
                                }

                                // Root folder file count badge
                                Label {
                                    visible: isRootFolder && !itemMouse.containsMouse && modelData.fileCount !== undefined
                                    text: modelData.fileCount
                                    color: theme.muted
                                    font.pixelSize: 10
                                    rightPadding: 2
                                }

                                // Root folder quick actions
                                IconButton {
                                    visible: isRootFolder && itemMouse.containsMouse
                                    iconName: "file-plus"
                                    iconSize: 12
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    tooltip: "在此目录新建文档"
                                    onClicked: startCreate("file", modelData.path)
                                }

                                // File pin toggle
                                IconButton {
                                    visible: !isFolderItem && (itemMouse.containsMouse || !!modelData.pinned)
                                    iconName: "pin"
                                    iconSize: 11
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    iconColor: modelData.pinned ? theme.accent : theme.muted
                                    tooltip: modelData.pinned ? "取消置顶" : "置顶收藏"
                                    onClicked: {
                                        workspaceController.togglePin(modelData.path)
                                        showToast(modelData.pinned ? "已取消置顶" : "✓ 已置顶到侧栏顶部")
                                    }
                                }

                                IconButton {
                                    visible: itemMouse.containsMouse
                                    iconName: "more"
                                    iconSize: 12
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    tooltip: "操作"
                                    onClicked: {
                                        if (isFolderItem) {
                                            folderMenu.targetPath = modelData.path
                                            folderMenu.targetTitle = modelData.title
                                            folderMenu.isRootFolder = isRootFolder
                                            folderMenu.popup(this, 0, height)
                                        } else {
                                            folderFileMenu.targetPath = modelData.path
                                            folderFileMenu.targetTitle = modelData.title
                                            folderFileMenu.targetPinned = !!modelData.pinned
                                            folderFileMenu.popup(this, 0, height)
                                        }
                                    }
                                }

                                IconButton {
                                    visible: isRootFolder && itemMouse.containsMouse
                                    iconName: "close"
                                    iconSize: 10
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    tooltip: "从侧栏移出此目录（不删除硬盘文件）"
                                    onClicked: {
                                        workspaceController.removeWorkspaceFolder(modelData.path)
                                        showToast("已从侧栏移出目录: " + modelData.title)
                                    }
                                }
                            }

                            // Inline Rename
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8 + itemDepth * 14
                                anchors.rightMargin: 6
                                spacing: 4
                                visible: isRenaming

                                TextField {
                                    id: inlineRenameInput
                                    Layout.fillWidth: true
                                    text: modelData.title
                                    font.pixelSize: 12
                                    color: theme.text
                                    background: Rectangle { radius: 3; color: theme.reader; border.width: 1; border.color: theme.accent }

                                    Component.onCompleted: {
                                        forceActiveFocus()
                                        selectAll()
                                    }

                                    onAccepted: {
                                        let newName = text.trim()
                                        if (newName.length > 0 && newName !== modelData.title) {
                                            workspaceController.renamePath(modelData.path, newName)
                                            showToast("✓ 已重命名为: " + newName)
                                        }
                                        cancelRename()
                                    }

                                    Keys.onEscapePressed: cancelRename()
                                }

                                IconButton { iconName: "check"; iconSize: 11; onClicked: inlineRenameInput.accepted() }
                                IconButton { iconName: "close"; iconSize: 10; onClicked: cancelRename() }
                            }

                            MouseArea {
                                id: itemMouse
                                anchors.fill: parent
                                anchors.rightMargin: itemMouse.containsMouse ? (isRootFolder ? 66 : 44) : (!isFolderItem && modelData.pinned ? 24 : 0)
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                hoverEnabled: true
                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.RightButton) {
                                        if (isFolderItem) {
                                            folderMenu.targetPath = modelData.path
                                            folderMenu.targetTitle = modelData.title
                                            folderMenu.isRootFolder = isRootFolder
                                            folderMenu.popup(itemMouse, mouse.x, mouse.y)
                                        } else {
                                            folderFileMenu.targetPath = modelData.path
                                            folderFileMenu.targetTitle = modelData.title
                                            folderFileMenu.targetPinned = !!modelData.pinned
                                            folderFileMenu.popup(itemMouse, mouse.x, mouse.y)
                                        }
                                    } else if (isFolderItem) {
                                        workspaceController.toggleFolderNode(modelData.path)
                                    } else {
                                        workspaceController.openPath(modelData.path)
                                    }
                                }
                                onDoubleClicked: function(mouse) {
                                    if (mouse.button === Qt.LeftButton) {
                                        if (isFolderItem) {
                                            workspaceController.toggleFolderNode(modelData.path)
                                        } else {
                                            workspaceController.openPath(modelData.path)
                                            viewMode = "split"
                                            if (editorTextArea) {
                                                editorTextArea.forceActiveFocus()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Clean Empty Mounted Folders Guide
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: window.foldersSectionExpanded && workspaceController.workspaceItems.length === 0

                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 24
                            spacing: 10

                            Label {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: workspaceController.workspaceFilter.length > 0
                                    ? "目录中无匹配的文档"
                                    : "手动添加常用文档目录，或直接将文件夹拖入窗口"
                                color: theme.muted
                                font.pixelSize: 11
                            }

                            ActionButton {
                                visible: workspaceController.workspaceFilter.length === 0
                                Layout.alignment: Qt.AlignHCenter
                                text: "📂 添加文档目录"
                                implicitWidth: 124
                                implicitHeight: 28
                                font.pixelSize: 11
                                onClicked: folderDialog.open()
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: !window.foldersSectionExpanded
                    }
                }

                // 6. Sidebar Bottom Settings Bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    color: theme.chrome
                    Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: theme.border }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 6

                        IconButton {
                            iconName: "search"
                            iconSize: 13
                            tooltip: "快速跳转 (Ctrl+K)"
                            onClicked: quickOpen.open()
                        }

                        Label {
                            text: "Ctrl+K 快速跳转"
                            color: theme.muted
                            font.pixelSize: 11
                            Layout.fillWidth: true
                        }

                        Button {
                            id: settingsButton
                            implicitHeight: 26
                            implicitWidth: 26
                            ToolTip.visible: hovered
                            ToolTip.text: "外观主题设置"
                            contentItem: AppIcon {
                                anchors.centerIn: parent
                                name: "palette"
                                size: 14
                                color: parent.hovered ? theme.text : theme.muted
                            }
                            background: Rectangle {
                                radius: 4
                                color: parent.hovered ? theme.hover : "transparent"
                            }
                            onClicked: settingsMenu.popup(settingsButton, 0, -settingsMenu.implicitHeight)
                        }
                    }
                }
            }
        }

        // Sidebar Draggable Splitter
        Item {
            id: sidebarSplitter
            Layout.fillHeight: true
            Layout.preferredWidth: 5
            visible: workspaceController.sidebarVisible
            z: 20

            Rectangle {
                anchors.centerIn: parent
                width: 1
                height: parent.height
                color: splitterMouse.pressed || splitterMouse.containsMouse ? theme.accent : theme.border
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            MouseArea {
                id: splitterMouse
                anchors.fill: parent
                anchors.leftMargin: -2
                anchors.rightMargin: -2
                hoverEnabled: true
                cursorShape: Qt.SplitHCursor
                preventStealing: true

                property real startX: 0
                property real startWidth: 0

                onPressed: function(mouse) {
                    startX = mouse.x
                    startWidth = workspaceController.sidebarWidth
                }

                onPositionChanged: function(mouse) {
                    if (pressed) {
                        let delta = mouse.x - startX
                        let maxAllowed = Math.min(500, Math.floor(window.width * 0.45))
                        let newWidth = Math.max(180, Math.min(maxAllowed, startWidth + delta))
                        workspaceController.setSidebarWidth(newWidth)
                    }
                }
            }
        }

        // ==========================================
        // MAIN CONTENT AREA: With View Modes (Read, Split, Edit)
        // ==========================================
        Item {
            id: contentArea
            Layout.fillWidth: true
            Layout.fillHeight: true

            Rectangle {
                anchors.fill: parent
                color: theme.window
            }

            // Top Bar
            Rectangle {
                id: readerTopBar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 42
                color: theme.chrome
                z: 18

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: theme.border
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 12
                    spacing: 6

                    IconButton {
                        iconName: "sidebar"
                        iconSize: 14
                        tooltip: workspaceController.sidebarVisible ? "收起侧栏 (Ctrl+B)" : "展开侧栏 (Ctrl+B)"
                        onClicked: workspaceController.sidebarVisible = !workspaceController.sidebarVisible
                    }

                    // Document Title + Metadata + Unsaved dot
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Label {
                            text: documentController.title.length > 0 ? documentController.title : "FlashRead"
                            color: theme.text
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: theme.accent
                            visible: documentController.isModified
                        }

                        Label {
                            text: "(未保存)"
                            color: theme.accent
                            font.pixelSize: 11
                            visible: documentController.isModified
                        }

                        Rectangle {
                            visible: hasDocument && documentController.wordCount > 0
                            implicitHeight: 20
                            implicitWidth: metaQuickLabel.implicitWidth + 12
                            radius: 4
                            color: theme.window
                            border.width: 1
                            border.color: theme.border
                            Label {
                                id: metaQuickLabel
                                anchors.centerIn: parent
                                text: documentController.wordCount + " 字 · 约 " + documentController.readingMinutes + " 分钟"
                                color: theme.muted
                                font.pixelSize: 10
                            }
                        }
                    }

                    // --- Mode Switcher Pill: [ 阅读 | 分屏 | 编辑 ] ---
                    Rectangle {
                        height: 28
                        width: 204
                        radius: 6
                        color: theme.window
                        border.width: 1
                        border.color: theme.border

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            Repeater {
                                model: [
                                    { id: "read", text: "阅读", icon: "mode-read", tip: "纯阅读模式 (Ctrl+E 切换)" },
                                    { id: "split", text: "分屏", icon: "mode-split", tip: "分屏编辑与实时预览 (Ctrl+E 切换)" },
                                    { id: "edit", text: "编辑", icon: "mode-edit", tip: "全屏编辑模式 (Ctrl+E 切换)" }
                                ]

                                delegate: Rectangle {
                                    id: modeRect
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 5
                                    color: viewMode === modelData.id ? theme.hover : "transparent"
                                    border.width: viewMode === modelData.id ? 1 : 0
                                    border.color: theme.border
                                    ToolTip.visible: modeMouse.containsMouse
                                    ToolTip.text: modelData.tip

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        AppIcon {
                                            name: modelData.icon
                                            size: 13
                                            color: viewMode === modelData.id ? theme.accent : theme.muted
                                        }

                                        Label {
                                            text: modelData.text
                                            font.pixelSize: 11
                                            font.weight: viewMode === modelData.id ? Font.DemiBold : Font.Normal
                                            color: viewMode === modelData.id ? theme.text : theme.muted
                                        }
                                    }

                                    MouseArea {
                                        id: modeMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: viewMode = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Save Button (Ctrl+S)
                    Button {
                        id: saveDocBtn
                        implicitHeight: 28
                        implicitWidth: 66
                        visible: hasDocument || viewMode !== "read"
                        ToolTip.visible: hovered
                        ToolTip.text: "保存修改 (Ctrl+S)"
                        contentItem: RowLayout {
                            anchors.centerIn: parent
                            spacing: 4
                            AppIcon {
                                name: "save"
                                size: 13
                                color: documentController.isModified ? theme.accent : theme.muted
                            }
                            Label {
                                text: "保存"
                                color: documentController.isModified ? theme.accent : theme.muted
                                font.pixelSize: 12
                                font.weight: documentController.isModified ? Font.DemiBold : Font.Normal
                            }
                        }
                        background: Rectangle {
                            radius: 5
                            color: documentController.isModified ? theme.hover : "transparent"
                            border.width: documentController.isModified ? 1 : 0
                            border.color: theme.accent
                        }
                        onClicked: saveDocument()
                    }

                    // In-Page Search Button (Ctrl+F)
                    IconButton {
                        iconName: "search"
                        iconSize: 14
                        tooltip: "页内查找关键词 (Ctrl+F)"
                        visible: hasDocument
                        iconColor: findBarVisible || hovered ? theme.accent : theme.muted
                        onClicked: {
                            if (findBarVisible) closeFindBar()
                            else openFindBar()
                        }
                    }

                    // Copy Full Markdown Button
                    IconButton {
                        iconName: "copy"
                        iconSize: 13
                        tooltip: "复制全文 Markdown 源码"
                        visible: hasDocument
                        onClicked: {
                            documentController.copyMarkdown()
                            showToast("✓ 已复制全文 Markdown 到剪贴板")
                        }
                    }

                    // Export Standalone HTML Button
                    IconButton {
                        iconName: "export"
                        iconSize: 13
                        tooltip: "导出为独立 HTML 网页"
                        visible: hasDocument
                        onClicked: exportHtmlDialog.open()
                    }

                    // Zen Fullscreen Toggle Button (F11)
                    IconButton {
                        iconName: "zen"
                        iconSize: 13
                        tooltip: zenMode ? "退出沉浸模式 (F11)" : "进入沉浸全屏阅读 (F11)"
                        iconColor: zenMode || hovered ? theme.accent : theme.muted
                        onClicked: toggleZenMode()
                    }

                    // Theme Picker Button
                    IconButton {
                        id: themeButton
                        iconName: "palette"
                        iconSize: 14
                        tooltip: "切换外观主题"
                        onClicked: appearanceMenu.popup(themeButton, -appearanceMenu.implicitWidth + themeButton.width, themeButton.height + 4)
                    }

                    // Outline TOC Button
                    Button {
                        id: outlineBtn
                        visible: hasOutline
                        implicitHeight: 28
                        implicitWidth: 68
                        ToolTip.visible: hovered
                        ToolTip.text: outlineVisible ? "收起目录" : "展开目录"
                        contentItem: RowLayout {
                            anchors.centerIn: parent
                            spacing: 4
                            AppIcon {
                                name: "toc"
                                size: 13
                                color: outlineBtn.hovered || outlineVisible ? theme.accent : theme.muted
                            }
                            Label {
                                text: "目录"
                                color: outlineBtn.hovered || outlineVisible ? theme.text : theme.muted
                                font.pixelSize: 12
                            }
                        }
                        background: Rectangle {
                            radius: 5
                            color: outlineVisible ? theme.hover : (outlineBtn.down ? theme.pressed : (outlineBtn.hovered ? theme.hover : "transparent"))
                            border.width: outlineVisible ? 1 : 0
                            border.color: theme.border
                        }
                        onClicked: outlineManuallyClosed = !outlineManuallyClosed
                    }
                }
            }

            // Multi-Document Open Tabs Bar
            Rectangle {
                id: openTabsBar
                anchors.top: readerTopBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: workspaceController.openTabs.length > 0 && !zenMode ? 34 : 0
                visible: height > 0
                color: theme.panel
                clip: true
                z: 17

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: theme.border
                }

                Connections {
                    target: workspaceController
                    function onWorkspaceChanged() {
                        let idx = workspaceController.activeTabIndex
                        if (idx >= 0 && idx < tabsListView.count) {
                            tabsListView.positionViewAtIndex(idx, ListView.Contain)
                        }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 8
                    spacing: 4

                    ListView {
                        id: tabsListView
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        orientation: ListView.Horizontal
                        clip: true
                        spacing: 3
                        model: workspaceController.openTabs

                        WheelHandler {
                            onWheel: function(event) {
                                let maxX = Math.max(0, tabsListView.contentWidth - tabsListView.width)
                                if (maxX > 0) {
                                    tabsListView.contentX = Math.max(0, Math.min(maxX, tabsListView.contentX - event.angleDelta.y * 0.7))
                                    event.accepted = true
                                }
                            }
                        }

                        delegate: Rectangle {
                            id: tabDelegate
                            required property var modelData
                            width: Math.min(220, Math.max(115, tabLabel.implicitWidth + (disambigLabel.visible ? disambigLabel.implicitWidth + 8 : 0) + 56))
                            height: tabsListView.height - 4
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 5
                            color: modelData.active ? theme.window : (tabMouse.containsMouse ? theme.hover : "transparent")
                            border.width: modelData.active ? 1 : 0
                            border.color: theme.border

                            ToolTip.visible: tabMouse.containsMouse
                            ToolTip.delay: 600
                            ToolTip.text: modelData.path

                            // Active top accent indicator
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                height: 2
                                radius: 1
                                visible: modelData.active
                                color: theme.accent
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9
                                anchors.rightMargin: 5
                                spacing: 5

                                AppIcon {
                                    name: "file"
                                    size: 12
                                    color: modelData.active ? theme.accent : theme.muted
                                }

                                Label {
                                    id: tabLabel
                                    Layout.fillWidth: true
                                    text: modelData.title
                                    elide: Text.ElideRight
                                    color: modelData.active ? theme.text : theme.muted
                                    font.pixelSize: 11
                                    font.weight: modelData.active ? Font.DemiBold : Font.Normal
                                }

                                Label {
                                    id: disambigLabel
                                    visible: modelData.disambiguator !== undefined && modelData.disambiguator.length > 0
                                    text: modelData.disambiguator || ""
                                    color: theme.muted
                                    opacity: 0.75
                                    font.pixelSize: 10
                                }

                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    visible: !!modelData.modified
                                    color: theme.accent
                                }

                                Rectangle {
                                    width: 16
                                    height: 16
                                    radius: 3
                                    color: closeTabMouse.containsMouse ? theme.pressed : "transparent"

                                    AppIcon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        size: 9
                                        color: closeTabMouse.containsMouse ? theme.text : theme.muted
                                        opacity: modelData.active || tabMouse.containsMouse || closeTabMouse.containsMouse ? 0.9 : 0.0
                                    }

                                    MouseArea {
                                        id: closeTabMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: workspaceController.closeTab(modelData.path)
                                    }
                                }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                anchors.rightMargin: 22
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.MiddleButton) {
                                        workspaceController.closeTab(modelData.path)
                                    } else if (mouse.button === Qt.RightButton) {
                                        tabContextMenu.targetPath = modelData.path
                                        tabContextMenu.targetTitle = modelData.title
                                        tabContextMenu.targetIsExternal = !!modelData.isExternal
                                        tabContextMenu.targetPinned = !!modelData.pinned
                                        tabContextMenu.popup(tabMouse, mouse.x, mouse.y)
                                    } else {
                                        workspaceController.activateTab(modelData.path)
                                    }
                                }
                            }
                        }
                    }

                    IconButton {
                        iconName: "plus"
                        iconSize: 11
                        implicitWidth: 24
                        implicitHeight: 24
                        tooltip: "新建文档 (Ctrl+N)"
                        onClicked: triggerNewFile()
                    }

                    // Tab Overflow / Batch Manager Button
                    Button {
                        id: allTabsBtn
                        visible: workspaceController.openTabs.length > 0
                        implicitHeight: 22
                        implicitWidth: allTabsBtnLbl.implicitWidth + 14
                        ToolTip.visible: hovered
                        ToolTip.text: "查看与管理所有已打开标签 (" + workspaceController.openTabs.length + ")"
                        contentItem: Label {
                            id: allTabsBtnLbl
                            text: "▾ " + workspaceController.openTabs.length
                            color: theme.text
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            radius: 4
                            color: parent.hovered ? theme.hover : theme.window
                            border.width: 1
                            border.color: theme.border
                        }
                        onClicked: {
                            let pos = allTabsBtn.mapToItem(null, allTabsBtn.width - allTabsPopup.width, allTabsBtn.height + 4)
                            allTabsPopup.x = Math.max(8, Math.min(window.width - allTabsPopup.width - 8, pos.x))
                            allTabsPopup.y = Math.max(8, pos.y)
                            allTabsPopup.open()
                        }
                    }

                    // Single clean action to mount current external document's parent folder into left sidebar
                    Button {
                        visible: workspaceController.isCurrentFileExternal && workspaceController.currentFileParentName.length > 0
                        implicitHeight: 22
                        implicitWidth: loadTabDirLbl.implicitWidth + 12
                        ToolTip.visible: hovered
                        ToolTip.text: "将当前文档所在文件夹 (" + workspaceController.currentFileParentName + ") 添加到左侧文档目录"
                        contentItem: Label {
                            id: loadTabDirLbl
                            text: "📂 加入目录"
                            color: theme.accent
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            radius: 4
                            color: parent.hovered ? theme.hover : theme.window
                            border.width: 1
                            border.color: theme.accent
                        }
                        onClicked: {
                            workspaceController.addCurrentFileParentToWorkspace()
                            workspaceController.sidebarVisible = true
                            showToast("✓ 已添加到左侧文档目录: " + workspaceController.currentFileParentName)
                        }
                    }

                    // Right side file info & quick path actions
                    Label {
                        visible: documentController.filePath.length > 0 && window.width > 980
                        text: (documentController.fileSizeText.length > 0 ? documentController.fileSizeText : "")
                            + (documentController.lastModifiedTime.length > 0 ? " · " + documentController.lastModifiedTime : "")
                        color: theme.muted
                        font.pixelSize: 10
                        rightPadding: 2
                    }

                    IconButton {
                        visible: documentController.filePath.length > 0
                        iconName: "folder-open"
                        iconSize: 12
                        implicitWidth: 24
                        implicitHeight: 24
                        tooltip: "在资源管理器中定位当前文件"
                        onClicked: workspaceController.revealPath(documentController.filePath)
                    }
                }
            }

            // In-Page Find Bar (Ctrl+F)
            Rectangle {
                id: findBar
                anchors.top: openTabsBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: findBarVisible ? 38 : 0
                visible: findBarVisible
                color: theme.chrome
                clip: true
                z: 17

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: theme.border
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    AppIcon {
                        name: "search"
                        size: 13
                        color: theme.accent
                    }

                    TextField {
                        id: findInput
                        Layout.preferredWidth: 260
                        Layout.preferredHeight: 26
                        placeholderText: "在当前文档中查找 (Enter 下一个)..."
                        placeholderTextColor: theme.muted
                        font.pixelSize: 12
                        color: theme.text
                        leftPadding: 8
                        rightPadding: 8
                        verticalAlignment: Text.AlignVCenter
                        background: Rectangle {
                            radius: 5
                            color: theme.window
                            border.width: 1
                            border.color: findInput.activeFocus ? theme.accent : theme.border
                        }
                        onTextChanged: triggerFind(true)
                        onAccepted: triggerFind(true)
                        Keys.onEscapePressed: closeFindBar()
                    }

                    Label {
                        text: findInput.text.length === 0 ? ""
                            : (findTotalCount > 0 ? (findCurrentIndex + " / " + findTotalCount + " 处匹配") : "无匹配结果")
                        color: findTotalCount > 0 ? theme.accent : theme.muted
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }

                    IconButton {
                        iconName: "chevron-up"
                        iconSize: 12
                        implicitWidth: 24
                        implicitHeight: 24
                        tooltip: "上一个匹配"
                        enabled: findTotalCount > 0
                        onClicked: triggerFind(false)
                    }

                    IconButton {
                        iconName: "chevron-down"
                        iconSize: 12
                        implicitWidth: 24
                        implicitHeight: 24
                        tooltip: "下一个匹配 (Enter)"
                        enabled: findTotalCount > 0
                        onClicked: triggerFind(true)
                    }

                    Item { Layout.fillWidth: true }

                    IconButton {
                        iconName: "close"
                        iconSize: 11
                        implicitWidth: 24
                        implicitHeight: 24
                        tooltip: "关闭查找栏 (Esc)"
                        onClicked: closeFindBar()
                    }
                }
            }

            // External File Modification Conflict Banner (when user has unsaved edits AND file changed on disk)
            Rectangle {
                id: externalConflictBanner
                anchors.top: findBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: documentController.hasExternalConflict ? 38 : 0
                visible: documentController.hasExternalConflict
                color: theme.chrome
                clip: true
                z: 17

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: theme.accent
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    AppIcon {
                        name: "refresh"
                        size: 13
                        color: theme.accent
                    }

                    Label {
                        Layout.fillWidth: true
                        text: "⚡ 该文档已在外部被其他程序更新，但您当前有未保存的编辑内容："
                        color: theme.text
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    ActionButton {
                        text: "加载外部最新内容"
                        implicitWidth: 118
                        implicitHeight: 26
                        font.pixelSize: 11
                        onClicked: {
                            documentController.acceptExternalReload()
                            showToast("✓ 已同步外部最新文档内容")
                        }
                    }

                    ActionButton {
                        text: "保留当前编辑"
                        implicitWidth: 92
                        implicitHeight: 26
                        font.pixelSize: 11
                        onClicked: documentController.dismissExternalConflict()
                    }
                }
            }

            // Welcome Guide (when no document loaded and in read mode)
            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(parent.width - 64, 480)
                visible: !hasDocument && viewMode === "read"
                spacing: 12

                AppIcon {
                    Layout.alignment: Qt.AlignHCenter
                    name: "mode-edit"
                    size: 42
                    color: theme.accent
                }

                Label { text: "FlashRead"; color: theme.accent; font.pixelSize: 18; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
                Label { text: "开始极速阅读与记录"; color: theme.text; font.pixelSize: 26; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
                Label { text: "支持拖入 Markdown 文件或文件夹，随时快捷书写。"; color: theme.muted; font.pixelSize: 13; Layout.alignment: Qt.AlignHCenter }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 12
                    ActionButton { text: "打开文件"; implicitWidth: 92; onClicked: fileDialog.open() }
                    ActionButton { text: "新建文档"; implicitWidth: 92; onClicked: triggerNewFile() }
                }
            }

            // --- EDITOR PANE (Visible in Split or Edit mode) ---
            Rectangle {
                id: editorContainer
                anchors.top: externalConflictBanner.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                width: viewMode === "edit" ? parent.width : (viewMode === "split" ? editorWidth : 0)
                visible: viewMode !== "read"
                color: theme.window
                clip: true

                // Formatting Toolbar
                Rectangle {
                    id: formatBar
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 34
                    color: theme.chrome
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: theme.border }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 2

                        // Heading quick buttons
                        Repeater {
                            model: [
                                { label: "H1", prefix: "\n# ", tip: "一级标题" },
                                { label: "H2", prefix: "\n## ", tip: "二级标题" },
                                { label: "H3", prefix: "\n### ", tip: "三级标题" }
                            ]
                            delegate: Button {
                                required property var modelData
                                implicitWidth: 26
                                implicitHeight: 24
                                ToolTip.visible: hovered
                                ToolTip.text: modelData.tip
                                contentItem: Label {
                                    text: modelData.label
                                    color: parent.hovered ? theme.text : theme.muted
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                                background: Rectangle {
                                    radius: 4
                                    color: parent.hovered ? theme.hover : "transparent"
                                }
                                onClicked: formatText(modelData.prefix, "\n", "章节标题")
                            }
                        }

                        Rectangle { width: 1; height: 16; color: theme.border; Layout.leftMargin: 2; Layout.rightMargin: 2 }

                        IconButton {
                            iconName: "bold"
                            iconSize: 13
                            implicitWidth: 26
                            implicitHeight: 24
                            tooltip: "加粗 (**文本**)"
                            onClicked: formatText("**", "**", "加粗文本")
                        }

                        IconButton {
                            iconName: "italic"
                            iconSize: 13
                            implicitWidth: 26
                            implicitHeight: 24
                            tooltip: "斜体 (*文本*)"
                            onClicked: formatText("*", "*", "斜体文本")
                        }

                        IconButton {
                            iconName: "code"
                            iconSize: 13
                            implicitWidth: 26
                            implicitHeight: 24
                            tooltip: "插入代码块 (```)"
                            onClicked: formatText("\n```cpp\n", "\n```\n", "// 在此编写代码")
                        }

                        IconButton {
                            iconName: "quote"
                            iconSize: 13
                            implicitWidth: 26
                            implicitHeight: 24
                            tooltip: "引用区块 (> 文本)"
                            onClicked: formatText("\n> ", "\n", "引用内容")
                        }

                        IconButton {
                            iconName: "list"
                            iconSize: 13
                            implicitWidth: 26
                            implicitHeight: 24
                            tooltip: "无序列表 (- 条目)"
                            onClicked: formatText("\n- ", "\n", "列表项")
                        }

                        IconButton {
                            iconName: "task"
                            iconSize: 13
                            implicitWidth: 26
                            implicitHeight: 24
                            tooltip: "任务待办清单 (- [ ] 待办)"
                            onClicked: formatText("\n- [ ] ", "\n", "待办事项")
                        }

                        IconButton {
                            iconName: "table"
                            iconSize: 13
                            implicitWidth: 26
                            implicitHeight: 24
                            tooltip: "插入 Markdown 表格"
                            onClicked: formatText("\n| 列标题 1 | 列标题 2 | 列标题 3 |\n| --- | --- | --- |\n| ", " | 内容 2 | 内容 3 |\n", "内容 1")
                        }

                        IconButton {
                            iconName: "link"
                            iconSize: 13
                            implicitWidth: 26
                            implicitHeight: 24
                            tooltip: "插入超链接 ([标题](https://...))"
                            onClicked: formatText("[", "](https://)", "链接描述")
                        }

                        Item { Layout.fillWidth: true }

                        // Scroll Sync Toggle Pill (visible in Split mode)
                        Button {
                            visible: viewMode === "split"
                            implicitHeight: 22
                            implicitWidth: 64
                            ToolTip.visible: hovered
                            ToolTip.text: "编辑与右侧预览同步滚动"
                            contentItem: Label {
                                text: syncScrollEnabled ? "⇅ 同步开" : "⇅ 同步关"
                                color: syncScrollEnabled ? theme.accent : theme.muted
                                font.pixelSize: 10
                                font.weight: syncScrollEnabled ? Font.DemiBold : Font.Normal
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                radius: 4
                                color: syncScrollEnabled ? theme.hover : "transparent"
                                border.width: 1
                                border.color: syncScrollEnabled ? theme.accent : theme.border
                            }
                            onClicked: {
                                syncScrollEnabled = !syncScrollEnabled
                                showToast(syncScrollEnabled ? "✓ 已开启分屏同步滚动" : "已关闭分屏同步滚动")
                            }
                        }

                        // Auto-Save Toggle Pill
                        Button {
                            implicitHeight: 22
                            implicitWidth: 68
                            ToolTip.visible: hovered
                            ToolTip.text: "停止输入 1.5 秒后自动落盘保存"
                            contentItem: Label {
                                text: autoSaveEnabled ? "⚡自动保存" : "手动保存"
                                color: autoSaveEnabled ? theme.accent : theme.muted
                                font.pixelSize: 10
                                font.weight: autoSaveEnabled ? Font.DemiBold : Font.Normal
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                radius: 4
                                color: autoSaveEnabled ? theme.hover : "transparent"
                                border.width: 1
                                border.color: autoSaveEnabled ? theme.accent : theme.border
                            }
                            onClicked: {
                                autoSaveEnabled = !autoSaveEnabled
                                showToast(autoSaveEnabled ? "✓ 已开启自动保存" : "已切换为手动保存 (Ctrl+S)")
                            }
                        }
                    }
                }

                // Main Writing Area (between formatBar and editorStatusBar)
                Item {
                    id: editorMainArea
                    anchors.top: formatBar.bottom
                    anchors.bottom: editorStatusBar.top
                    anchors.left: parent.left
                    anchors.right: parent.right

                    // Line Numbers Gutter
                    Rectangle {
                        id: lineGutter
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        width: 42
                        color: theme.chrome
                        clip: true
                        z: 2

                        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: theme.border }

                        Column {
                            y: -editorFlickable.contentY + editorTextArea.topPadding
                            width: parent.width - 8
                            spacing: 0

                            Repeater {
                                model: Math.max(1, Math.min(2500, editorTextArea.lineCount))
                                delegate: Label {
                                    width: parent.width
                                    height: 22
                                    text: (index + 1)
                                    color: theme.muted
                                    opacity: 0.45
                                    font.family: editorTextArea.font.family
                                    font.pixelSize: 11
                                    horizontalAlignment: Text.AlignRight
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: editorTextArea.forceActiveFocus()
                        }
                    }

                    // Editor Scrollable Canvas
                    Flickable {
                        id: editorFlickable
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: lineGutter.right
                        anchors.right: parent.right
                        clip: true
                        contentWidth: width
                        contentHeight: Math.max(height, editorTextArea.implicitHeight + 80)
                        boundsBehavior: Flickable.StopAtBounds

                        onContentYChanged: {
                            if (viewMode === "split" && syncScrollEnabled && markdownWebView && markdownWebView.ready) {
                                let maxScroll = Math.max(1, contentHeight - height)
                                let ratio = Math.max(0, Math.min(1.0, contentY / maxScroll))
                                markdownWebView.scrollToProgress(ratio)
                            }
                        }

                        TextArea.flickable: TextArea {
                            id: editorTextArea
                            width: editorFlickable.width
                            height: Math.max(editorFlickable.height, implicitHeight)
                            leftPadding: 16
                            rightPadding: 16
                            topPadding: 12
                            bottomPadding: 64
                            color: theme.text
                            selectionColor: theme.accent
                            selectedTextColor: "white"
                            placeholderText: "在此开始书写 Markdown 内容..."
                            placeholderTextColor: theme.muted
                            font.family: "'JetBrains Mono', 'Cascadia Code', 'Consolas', 'Segoe UI', monospace"
                            font.pixelSize: 13
                            wrapMode: TextEdit.Wrap
                            textFormat: TextEdit.PlainText
                            selectByMouse: true
                            focus: true
                            activeFocusOnPress: true
                            background: Rectangle {
                                color: theme.window
                            }

                            Timer {
                                id: previewDebounceTimer
                                interval: 110
                                repeat: false
                                onTriggered: {
                                    documentController.updateContent(editorTextArea.text)
                                }
                            }

                            Timer {
                                id: autoSaveTimer
                                interval: 1500
                                repeat: false
                                onTriggered: {
                                    if (autoSaveEnabled && documentController.filePath.length > 0 && documentController.isModified) {
                                        documentController.saveContent(editorTextArea.text)
                                    }
                                }
                            }

                            onTextChanged: {
                                if (activeFocus) {
                                    previewDebounceTimer.restart()
                                    if (autoSaveEnabled && documentController.filePath.length > 0) {
                                        autoSaveTimer.restart()
                                    }
                                }
                            }

                            Keys.onTabPressed: function(event) {
                                insert(cursorPosition, "    ")
                                event.accepted = true
                            }

                            Keys.onReturnPressed: function(event) {
                                if (event.modifiers & Qt.ShiftModifier) {
                                    event.accepted = false
                                    return
                                }
                                let pos = cursorPosition
                                let before = text.substring(0, pos)
                                let lastNl = before.lastIndexOf("\n")
                                let currentLine = before.substring(lastNl + 1)

                                // 1. Empty list item -> clear prefix and exit list
                                let emptyMatch = currentLine.match(/^(\s*(?:[-*+]\s+\[[ xX]\]\s+|[-*+]\s+|\d+\.\s+|>\s+))$/)
                                if (emptyMatch) {
                                    remove(lastNl + 1, pos)
                                    event.accepted = true
                                    return
                                }

                                // 2. Task list continuation: - [ ] or - [x]
                                let taskMatch = currentLine.match(/^(\s*[-*+]\s+)\[[ xX]\](\s+).+$/)
                                if (taskMatch) {
                                    insert(pos, "\n" + taskMatch[1] + "[ ]" + taskMatch[2])
                                    event.accepted = true
                                    return
                                }

                                // 3. Bullet list or blockquote continuation
                                let bulletMatch = currentLine.match(/^(\s*(?:[-*+]|>)\s+).+$/)
                                if (bulletMatch) {
                                    insert(pos, "\n" + bulletMatch[1])
                                    event.accepted = true
                                    return
                                }

                                // 4. Numbered list continuation
                                let numMatch = currentLine.match(/^(\s*)(\d+)(\.\s+).+$/)
                                if (numMatch) {
                                    let nextNum = parseInt(numMatch[2], 10) + 1
                                    insert(pos, "\n" + numMatch[1] + nextNum + numMatch[3])
                                    event.accepted = true
                                    return
                                }

                                event.accepted = false
                            }
                        }

                        ScrollBar.vertical: AppScrollBar {}
                    }

                    // Click anywhere in empty area to focus editor
                    MouseArea {
                        anchors.fill: parent
                        z: -1
                        onClicked: {
                            editorTextArea.forceActiveFocus()
                        }
                    }
                }

                // Editor Bottom Mini Status Bar
                Rectangle {
                    id: editorStatusBar
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 24
                    color: theme.chrome
                    Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: theme.border }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Label {
                            text: "字数: " + documentController.wordCount
                            color: theme.muted
                            font.pixelSize: 11
                        }

                        Label {
                            text: "行数: " + documentController.lineCount
                            color: theme.muted
                            font.pixelSize: 11
                        }

                        Label {
                            text: documentController.isModified ? "• 未保存修改" : "✓ 已保存"
                            color: documentController.isModified ? theme.accent : theme.muted
                            font.pixelSize: 11
                            font.weight: documentController.isModified ? Font.DemiBold : Font.Normal
                        }

                        Item { Layout.fillWidth: true }

                        Label {
                            text: "Markdown (UTF-8)"
                            color: theme.muted
                            font.pixelSize: 11
                        }
                    }
                }
            }

            // Splitter between Editor and WebView (visible in Split mode)
            Item {
                id: editorSplitter
                width: 6
                anchors.top: externalConflictBanner.bottom
                anchors.bottom: parent.bottom
                x: editorWidth - 3
                visible: viewMode === "split"
                z: 20

                Rectangle {
                    anchors.centerIn: parent
                    width: 1
                    height: parent.height
                    color: editorSplitterMouse.pressed || editorSplitterMouse.containsMouse ? theme.accent : theme.border
                }

                MouseArea {
                    id: editorSplitterMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.SplitHCursor
                    preventStealing: true

                    property real startX: 0
                    property real startWidth: 0

                    onPressed: function(mouse) {
                        startX = mouse.x
                        startWidth = editorWidth
                    }

                    onPositionChanged: function(mouse) {
                        if (pressed) {
                            let delta = mouse.x - startX
                            let targetW = Math.max(240, Math.min(availableSplitWidth - 240, startWidth + delta))
                            splitRatio = targetW / Math.max(1, availableSplitWidth)
                        }
                    }
                }
            }

            // --- WEBVIEW RENDER PANE (Visible in Read or Split mode) ---
            MarkdownWebView {
                id: markdownWebView
                anchors.top: externalConflictBanner.bottom
                anchors.left: viewMode === "split" ? editorSplitter.right : parent.left
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.rightMargin: hasDocument && outlineVisible ? outlineWidth : 0
                visible: hasDocument && viewMode !== "edit"
                documentPath: documentController.filePath
                htmlContent: documentController.renderedContent
                themeId: workspaceController.themeId

                onLinkClicked: function(url) {
                    Qt.openUrlExternally(url)
                }

                onHeadingReached: function(id) {
                    window.activeHeadingTitle = id
                }

                onFindResultsUpdated: function(current, total) {
                    window.findCurrentIndex = current
                    window.findTotalCount = total
                }

                onTaskToggled: function(taskIndex, checked) {
                    documentController.toggleTaskItem(taskIndex, checked)
                    showToast(checked ? "✓ 已完成该待办事项" : "已取消勾选待办事项")
                }

                onToastRequested: function(message) {
                    showToast(message)
                }

                onFilesDropped: function(urls) {
                    if (urls && urls.length > 0) {
                        workspaceController.handleDroppedUrls(urls)
                        showToast("✓ 已打开拖入的文档或添加目录")
                    }
                }
            }

            // --- FALLBACK READER PANE (Visible while WebView is initializing or if unavailable) ---
            Flickable {
                id: fallbackReaderPane
                anchors.top: externalConflictBanner.bottom
                anchors.left: viewMode === "split" ? editorSplitter.right : parent.left
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.rightMargin: hasDocument && outlineVisible ? outlineWidth : 0
                visible: hasDocument && viewMode !== "edit" && !markdownWebView.ready
                contentWidth: width
                contentHeight: fallbackReaderContent.height + 96
                clip: true
                ScrollBar.vertical: AppScrollBar {}

                Item {
                    id: fallbackReaderContent
                    width: fallbackReaderPane.width
                    height: fallbackReaderText.implicitHeight + 112

                    Text {
                        id: fallbackReaderText
                        width: Math.min(parent.width - 96, 800)
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 40
                        text: documentController.renderedContent
                        wrapMode: Text.Wrap
                        textFormat: Text.RichText
                        font.family: systemFontFamily
                        font.pixelSize: 15
                        lineHeight: 1.5
                        color: theme.text
                    }
                }
            }

            // Outline Table of Contents Panel (Right side)
            Rectangle {
                id: outlinePanel
                anchors.top: externalConflictBanner.bottom
                anchors.bottom: parent.bottom
                width: outlineWidth
                x: hasDocument && outlineVisible ? parent.width - outlineWidth : parent.width
                visible: x < parent.width
                clip: true
                color: theme.panel
                z: 25
                opacity: hasDocument && outlineVisible ? 1.0 : 0.0
                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 130 } }

                Item {
                    id: outlineSplitter
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 6
                    z: 10

                    Rectangle {
                        anchors.left: parent.left
                        width: 1
                        height: parent.height
                        color: outlineSplitterMouse.pressed || outlineSplitterMouse.containsMouse ? theme.accent : theme.border
                    }

                    MouseArea {
                        id: outlineSplitterMouse
                        anchors.fill: parent
                        anchors.leftMargin: -2
                        anchors.rightMargin: -2
                        hoverEnabled: true
                        cursorShape: Qt.SplitHCursor
                        preventStealing: true

                        property real startX: 0
                        property real startWidth: 0

                        onPressed: function(mouse) {
                            startX = mouse.x
                            startWidth = outlineWidth
                        }

                        onPositionChanged: function(mouse) {
                            if (pressed) {
                                let delta = startX - mouse.x
                                let maxAllowed = Math.min(420, Math.floor(window.width * 0.4))
                                outlineWidth = Math.max(180, Math.min(maxAllowed, startWidth + delta))
                            }
                        }

                        onDoubleClicked: {
                            outlineWidth = 236
                        }
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        AppIcon { name: "toc"; size: 13; color: theme.accent }
                        Label { text: "文档大纲"; color: theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Item { Layout.fillWidth: true }
                        Label { text: documentController.outline.length + " 节"; color: theme.muted; font.pixelSize: 11; rightPadding: 4 }
                        IconButton {
                            iconName: "close"
                            iconSize: 10
                            implicitWidth: 22
                            implicitHeight: 22
                            tooltip: "关闭目录"
                            onClicked: outlineManuallyClosed = true
                        }
                    }

                    // TOC Section Filter Input
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: 5
                        color: theme.window
                        border.width: 1
                        border.color: tocFilterInput.activeFocus ? theme.accent : theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 6
                            spacing: 5

                            AppIcon {
                                name: "search"
                                size: 11
                                color: tocFilterInput.activeFocus ? theme.accent : theme.muted
                            }

                            TextField {
                                id: tocFilterInput
                                Layout.fillWidth: true
                                placeholderText: "筛选章节..."
                                placeholderTextColor: theme.muted
                                font.pixelSize: 11
                                color: theme.text
                                padding: 0
                                verticalAlignment: Text.AlignVCenter
                                background: Item {}
                                onTextChanged: window.outlineFilterText = text.trim()
                            }

                            IconButton {
                                iconName: "close"
                                iconSize: 9
                                implicitWidth: 18
                                implicitHeight: 18
                                visible: tocFilterInput.text.length > 0
                                onClicked: tocFilterInput.text = ""
                            }
                        }
                    }

                    ListView {
                        id: outlineList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: documentController.outline
                        spacing: 2
                        ScrollBar.vertical: AppScrollBar {}
                        delegate: Rectangle {
                            required property var modelData
                            property bool matchesFilter: window.outlineFilterText.length === 0
                                || (modelData.title && modelData.title.toLowerCase().indexOf(window.outlineFilterText.toLowerCase()) !== -1)
                            property bool isCurrentSection: window.activeHeadingTitle.length > 0 && modelData.title === window.activeHeadingTitle
                            width: outlineList.width - 4
                            height: matchesFilter ? 29 : 0
                            visible: matchesFilter
                            radius: 5
                            color: isCurrentSection ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.14)
                                 : (outlineMouse.containsMouse ? theme.hover : "transparent")

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 5
                                anchors.bottomMargin: 5
                                width: 3
                                radius: 1.5
                                visible: isCurrentSection
                                color: theme.accent
                            }

                            Label {
                                anchors.left: parent.left
                                anchors.leftMargin: 10 + Math.min((modelData.level - 1) * 11, 33)
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.title
                                elide: Text.ElideRight
                                color: isCurrentSection ? theme.accent : (modelData.level === 1 ? theme.text : theme.muted)
                                font.pixelSize: 12
                                font.weight: (isCurrentSection || modelData.level === 1) ? Font.DemiBold : Font.Normal
                            }

                            MouseArea {
                                id: outlineMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    window.activeHeadingTitle = modelData.title
                                    if (markdownWebView.ready) {
                                        if (modelData.title && modelData.title.length > 0) {
                                            markdownWebView.scrollToHeading(modelData.title)
                                        } else {
                                            markdownWebView.scrollToProgress(modelData.progress)
                                        }
                                    } else {
                                        fallbackReaderPane.contentY = Math.max(0,
                                            modelData.progress * Math.max(0, fallbackReaderPane.contentHeight - fallbackReaderPane.height))
                                    }
                                }
                            }
                        }
                    }

                    // Bottom Reading Progress Bar in Outline Panel
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: 6
                        color: theme.chrome
                        border.width: 1
                        border.color: theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Label {
                                text: "阅读进度"
                                color: theme.muted
                                font.pixelSize: 10
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 5
                                radius: 2.5
                                color: theme.border

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1.0, markdownWebView.scrollProgress))
                                    height: parent.height
                                    radius: 2.5
                                    color: theme.accent
                                }
                            }

                            Label {
                                text: Math.round(markdownWebView.scrollProgress * 100) + "%"
                                color: theme.accent
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }

            // Sleek Floating Toast Notification Banner
            Rectangle {
                id: toastBanner
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: toastText.length > 0 ? 28 : 12
                implicitWidth: toastLabel.implicitWidth + 32
                implicitHeight: 36
                radius: 18
                color: theme.chrome
                border.width: 1
                border.color: theme.accent
                opacity: toastText.length > 0 ? 0.96 : 0.0
                visible: opacity > 0.01
                z: 50
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Behavior on anchors.bottomMargin { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                Timer {
                    id: toastHideTimer
                    interval: 2300
                    repeat: false
                    onTriggered: window.toastText = ""
                }

                Label {
                    id: toastLabel
                    anchors.centerIn: parent
                    text: window.toastText
                    color: theme.text
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }

            // Loading Mask
            Rectangle {
                anchors.fill: parent
                color: theme.window
                visible: documentController.isLoading
                opacity: documentController.isLoading ? 0.7 : 0.0
                z: 30
                Behavior on opacity { NumberAnimation { duration: 100 } }

                Label {
                    anchors.centerIn: parent
                    text: "正在极速加载…"
                    color: theme.muted
                    font.pixelSize: 13
                }
            }
        }
    }

    // Window-wide External File/Folder Drop Catcher (non-WebView regions)
    DropArea {
        id: globalDropArea
        anchors.fill: parent
        z: 95
        onEntered: function(drag) {
            drag.accepted = drag.hasUrls
        }
        onDropped: function(drop) {
            if (drop.hasUrls && drop.urls.length > 0) {
                workspaceController.handleDroppedUrls(drop.urls)
                showToast("✓ 已打开拖入的文档或添加目录")
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 8
            radius: 10
            visible: globalDropArea.containsDrag
            color: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.08)
            border.width: 2
            border.color: theme.accent

            Rectangle {
                anchors.centerIn: parent
                implicitWidth: globalDropLbl.implicitWidth + 32
                implicitHeight: 44
                radius: 10
                color: theme.chrome
                border.width: 1
                border.color: theme.accent

                Label {
                    id: globalDropLbl
                    anchors.centerIn: parent
                    text: "📂 松开鼠标即可打开 Markdown 文档或添加目录"
                    color: theme.text
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}

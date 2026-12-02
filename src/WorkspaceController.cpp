#include "WorkspaceController.h"

#include "DocumentController.h"

#include <QClipboard>
#include <QDate>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QSettings>
#include <QTimer>
#include <QVariantMap>

#include <algorithm>

namespace {
constexpr qsizetype RecentHistoryLimit = 40;
constexpr qsizetype OpenTabLimit = 24;
constexpr qsizetype FolderEntryLimit = 600;

bool isKnownTheme(const QString &themeId)
{
    return themeId == "github-light" || themeId == "github-dark"
        || themeId == "dracula" || themeId == "nord"
        || themeId == "one-dark" || themeId == "vitepress"
        || themeId == "vscode-dark" || themeId == "paper";
}

QString normalizePath(const QString &path)
{
    if (path.trimmed().isEmpty()) return {};
    return QDir::fromNativeSeparators(QFileInfo(path).absoluteFilePath());
}

QString displayName(const QFileInfo &fileInfo)
{
    const QFileInfo cleanInfo(QDir::cleanPath(fileInfo.absoluteFilePath()));
    const QString name = cleanInfo.fileName();
    return name.isEmpty() ? cleanInfo.absoluteFilePath() : name;
}

bool isBrowsableComponent(const QDir &root, const QFileInfo &fileInfo)
{
    const QStringList components = root.relativeFilePath(fileInfo.absoluteFilePath()).split('/');
    for (const QString &component : components) {
        if (component.startsWith('.') || component == "build" || component == "dist"
            || component == "node_modules" || component == "_deps" || component == "CMakeFiles") {
            return false;
        }
    }
    return true;
}

bool collectFolderTree(const QDir &rootDir, const QDir &currentDir, int depth,
                       QVariantList &outEntries, QVariantList &outFiles)
{
    if (outEntries.size() >= FolderEntryLimit || depth > 8) return false;

    bool hasAnyDoc = false;

    // 1. Subdirectories first — include only if they contain at least one Markdown/text doc
    const QFileInfoList subDirs = currentDir.entryInfoList(
        QDir::Dirs | QDir::NoDotAndDotDot,
        QDir::Name | QDir::IgnoreCase
    );
    for (const QFileInfo &dirInfo : subDirs) {
        if (outEntries.size() >= FolderEntryLimit) break;
        if (!isBrowsableComponent(rootDir, dirInfo)) continue;

        const QString absPath = QDir::fromNativeSeparators(dirInfo.absoluteFilePath());
        QVariantList childEntries;
        QVariantList childFiles;
        if (!collectFolderTree(rootDir, QDir(absPath), depth + 1, childEntries, childFiles)) {
            continue;
        }

        hasAnyDoc = true;
        const QString relPath = rootDir.relativeFilePath(absPath);
        outEntries.append(QVariantMap {
            {"title", displayName(dirInfo)},
            {"path", absPath},
            {"relativePath", relPath},
            {"type", QStringLiteral("subfolder")},
            {"kind", QStringLiteral("DIR")},
            {"depth", depth},
            {"available", true}
        });
        outEntries.append(childEntries);
        outFiles.append(childFiles);
    }

    // 2. Markdown & Text files in current directory
    const QFileInfoList files = currentDir.entryInfoList(
        {"*.md", "*.markdown", "*.mdown", "*.txt"},
        QDir::Files | QDir::NoDotAndDotDot,
        QDir::Name | QDir::IgnoreCase
    );
    for (const QFileInfo &fileInfo : files) {
        if (outEntries.size() >= FolderEntryLimit) break;
        if (!isBrowsableComponent(rootDir, fileInfo)) continue;

        hasAnyDoc = true;
        const QString absPath = QDir::fromNativeSeparators(fileInfo.absoluteFilePath());
        const QString relPath = rootDir.relativeFilePath(absPath);
        const QString kind = fileInfo.suffix().toUpper();

        outFiles.append(QVariantMap {
            {"title", displayName(fileInfo)},
            {"path", absPath},
            {"kind", kind},
            {"relativePath", relPath}
        });

        outEntries.append(QVariantMap {
            {"title", displayName(fileInfo)},
            {"path", absPath},
            {"relativePath", relPath},
            {"type", QStringLiteral("folderFile")},
            {"kind", kind},
            {"depth", depth},
            {"available", true}
        });
    }

    return hasAnyDoc;
}

QString formatRelativeTime(qint64 timestampMs)
{
    if (timestampMs <= 0) return QStringLiteral("最近");
    const QDateTime then = QDateTime::fromMSecsSinceEpoch(timestampMs);
    const QDateTime now = QDateTime::currentDateTime();
    const qint64 secs = then.secsTo(now);
    if (secs < 60) return QStringLiteral("刚刚");
    if (secs < 3600) return QStringLiteral("%1 分钟前").arg(secs / 60);
    if (then.date() == now.date()) return QStringLiteral("%1 小时前").arg(secs / 3600);
    if (then.date().daysTo(now.date()) == 1) return QStringLiteral("昨天");
    const qint64 days = then.date().daysTo(now.date());
    if (days > 1 && days < 7) return QStringLiteral("%1 天前").arg(days);
    return then.toString(QStringLiteral("MM-dd"));
}
} // namespace

WorkspaceController::WorkspaceController(DocumentController *documentController, QObject *parent)
    : QObject(parent)
    , m_documentController(documentController)
{
    m_workspaceWatchTimer.setSingleShot(true);
    m_workspaceWatchTimer.setInterval(250);
    connect(&m_workspaceWatchTimer, &QTimer::timeout, this, [this]() {
        if (!m_mountedFolders.isEmpty()) {
            refreshFolderFiles();
            emit workspaceChanged();
        }
    });
    connect(&m_workspaceWatcher, &QFileSystemWatcher::directoryChanged, this, [this](const QString &) {
        m_workspaceWatchTimer.start();
    });

    loadSettings();
    if (m_documentController) {
        m_documentController->setThemeId(m_themeId);
        connect(m_documentController, &DocumentController::documentChanged, this, &WorkspaceController::workspaceChanged);
        connect(m_documentController, &DocumentController::modifiedChanged, this, &WorkspaceController::workspaceChanged);
    }
}

QVariantList WorkspaceController::pinnedFiles() const
{
    QVariantList items;
    const QString activePath = m_documentController ? normalizePath(m_documentController->filePath()) : QString();
    const QString needle = m_workspaceFilter.trimmed();

    for (const QString &rawPath : m_pinnedPaths) {
        const QFileInfo info(rawPath);
        const QString absPath = normalizePath(rawPath);
        const QString title = displayName(info);
        const QString parentName = displayName(QFileInfo(info.absolutePath()));
        if (!needle.isEmpty() && !title.contains(needle, Qt::CaseInsensitive)
            && !parentName.contains(needle, Qt::CaseInsensitive)) {
            continue;
        }
        items.append(QVariantMap {
            {"title", title},
            {"path", absPath},
            {"parentName", parentName},
            {"type", QStringLiteral("file")},
            {"active", absPath == activePath},
            {"available", info.isFile()}
        });
    }
    return items;
}

QVariantList WorkspaceController::recentFiles() const
{
    QVariantList items;
    const QString activePath = m_documentController ? normalizePath(m_documentController->filePath()) : QString();
    const QString needle = m_workspaceFilter.trimmed();

    for (const QVariant &entry : m_recentEntries) {
        const QVariantMap entryMap = entry.toMap();
        const QFileInfo info(entryMap.value("path").toString());
        const QString absPath = normalizePath(info.absoluteFilePath());
        if (absPath.isEmpty()) continue;

        const QString title = displayName(info);
        const QString parentName = displayName(QFileInfo(info.absolutePath()));
        if (!needle.isEmpty() && !title.contains(needle, Qt::CaseInsensitive)
            && !parentName.contains(needle, Qt::CaseInsensitive)
            && !absPath.contains(needle, Qt::CaseInsensitive)) {
            continue;
        }

        const qint64 ts = entryMap.value("timestamp").toLongLong();
        items.append(QVariantMap {
            {"title", title},
            {"path", absPath},
            {"parentName", parentName},
            {"type", QStringLiteral("file")},
            {"timestamp", ts},
            {"timeText", formatRelativeTime(ts)},
            {"active", absPath == activePath},
            {"opened", m_openTabPaths.contains(absPath)},
            {"pinned", m_pinnedPaths.contains(absPath)},
            {"available", info.isFile()}
        });
    }
    return items;
}

QVariantList WorkspaceController::recentItems() const
{
    return recentFiles();
}

QVariantList WorkspaceController::workspaceItems() const
{
    QVariantList items;
    const QString needle = m_workspaceFilter.trimmed();

    for (const QString &rawRoot : m_mountedFolders) {
        const QString normRoot = normalizePath(rawRoot);
        const QFileInfo rootInfo(normRoot);
        const bool available = rootInfo.isDir();
        const QString rootTitle = displayName(rootInfo);
        const QVariantList tree = m_folderTrees.value(normRoot);
        const int fileCount = static_cast<int>(m_folderFileLists.value(normRoot).size());

        if (!needle.isEmpty()) {
            QVariantList matchingEntries;
            for (const QVariant &entry : tree) {
                QVariantMap map = entry.toMap();
                if (map.value("type").toString() != QStringLiteral("folderFile")) continue;
                const QString entryTitle = map.value("title").toString();
                const QString entryRel = map.value("relativePath").toString();
                if (entryTitle.contains(needle, Qt::CaseInsensitive)
                    || entryRel.contains(needle, Qt::CaseInsensitive)) {
                    map["pinned"] = m_pinnedPaths.contains(map.value("path").toString());
                    map["expanded"] = true;
                    matchingEntries.append(map);
                }
            }
            if (matchingEntries.isEmpty() && !rootTitle.contains(needle, Qt::CaseInsensitive)) {
                continue;
            }
            items.append(QVariantMap {
                {"title", rootTitle},
                {"path", normRoot},
                {"relativePath", QString()},
                {"type", QStringLiteral("rootFolder")},
                {"depth", 0},
                {"available", available},
                {"expanded", true},
                {"fileCount", fileCount}
            });
            items.append(matchingEntries);
            continue;
        }

        const bool rootExpanded = !m_collapsedFolders.contains(normRoot);
        items.append(QVariantMap {
            {"title", rootTitle},
            {"path", normRoot},
            {"relativePath", QString()},
            {"type", QStringLiteral("rootFolder")},
            {"depth", 0},
            {"available", available},
            {"expanded", rootExpanded},
            {"fileCount", fileCount}
        });
        if (!available || !rootExpanded) continue;

        for (const QVariant &entry : tree) {
            QVariantMap map = entry.toMap();
            const QString entryPath = map.value("path").toString();
            const QString entryType = map.value("type").toString();

            bool hiddenByCollapsedParent = false;
            for (const QString &collapsedDir : m_collapsedFolders) {
                if (entryPath.startsWith(collapsedDir + '/') && entryPath != collapsedDir) {
                    hiddenByCollapsedParent = true;
                    break;
                }
            }
            if (hiddenByCollapsedParent) continue;

            if (entryType == QStringLiteral("subfolder")) {
                map["expanded"] = !m_collapsedFolders.contains(entryPath);
            } else {
                map["pinned"] = m_pinnedPaths.contains(entryPath);
            }
            items.append(map);
        }
    }
    return items;
}

bool WorkspaceController::isPathInsideMountedFolders(const QString &filePath) const
{
    if (m_mountedFolders.isEmpty() || filePath.isEmpty()) return false;
    const QString fileNorm = normalizePath(filePath);
    for (const QString &rawRoot : m_mountedFolders) {
        const QString rootNorm = normalizePath(rawRoot);
        if (fileNorm == rootNorm || fileNorm.startsWith(rootNorm + '/')) {
            return true;
        }
    }
    return false;
}

QVariantList WorkspaceController::openTabs() const
{
    QVariantList tabs;
    const QString activePath = m_documentController ? normalizePath(m_documentController->filePath()) : QString();
    const bool activeModified = m_documentController ? m_documentController->isModified() : false;

    QHash<QString, int> titleCounts;
    for (const QString &path : m_openTabPaths) {
        const QFileInfo info(path);
        if (!info.exists()) continue;
        titleCounts[displayName(info)]++;
    }

    for (const QString &path : m_openTabPaths) {
        const QFileInfo info(path);
        if (!info.exists()) continue;
        const QString absPath = normalizePath(info.absoluteFilePath());
        const QString title = displayName(info);
        const QString parentDir = QDir::fromNativeSeparators(info.absolutePath());
        const QString folderName = displayName(QFileInfo(parentDir));
        const bool isActive = (absPath == activePath);

        tabs.append(QVariantMap {
            {"title", title},
            {"path", absPath},
            {"parentDir", parentDir},
            {"folderName", folderName},
            {"disambiguator", titleCounts.value(title) > 1 ? folderName : QString()},
            {"active", isActive},
            {"isExternal", !isPathInsideMountedFolders(absPath)},
            {"pinned", m_pinnedPaths.contains(absPath)},
            {"modified", isActive && activeModified}
        });
    }
    return tabs;
}

int WorkspaceController::activeTabIndex() const
{
    const QString activePath = m_documentController ? normalizePath(m_documentController->filePath()) : QString();
    if (activePath.isEmpty()) return -1;
    int idx = 0;
    for (const QString &path : m_openTabPaths) {
        if (!QFileInfo(path).exists()) continue;
        if (normalizePath(path) == activePath) return idx;
        ++idx;
    }
    return -1;
}

bool WorkspaceController::isCurrentFileExternal() const
{
    if (!m_documentController || m_documentController->filePath().isEmpty()) return false;
    return !isPathInsideMountedFolders(m_documentController->filePath());
}

QString WorkspaceController::currentFileParentName() const
{
    if (!m_documentController || m_documentController->filePath().isEmpty()) return {};
    const QFileInfo info(m_documentController->filePath());
    return displayName(QFileInfo(info.absolutePath()));
}

QString WorkspaceController::workspaceFilter() const
{
    return m_workspaceFilter;
}

void WorkspaceController::setWorkspaceFilter(const QString &filter)
{
    if (m_workspaceFilter == filter) return;
    m_workspaceFilter = filter;
    emit workspaceChanged();
}

bool WorkspaceController::hasMountedFolders() const
{
    return !m_mountedFolders.isEmpty();
}

bool WorkspaceController::hasActiveFolder() const
{
    return hasMountedFolders();
}

bool WorkspaceController::folderViewActive() const
{
    return false;
}

QString WorkspaceController::currentFolderPath() const
{
    return m_mountedFolders.isEmpty() ? QString() : m_mountedFolders.first();
}

QString WorkspaceController::themeId() const { return m_themeId; }
int WorkspaceController::sidebarWidth() const { return m_sidebarWidth; }
bool WorkspaceController::sidebarVisible() const { return m_sidebarVisible; }
QString WorkspaceController::lastActiveFile() const { return m_lastActiveFile; }

void WorkspaceController::ensureOpenTab(const QString &path)
{
    const QString norm = normalizePath(path);
    if (norm.isEmpty() || !QFileInfo(norm).isFile()) return;
    if (!m_openTabPaths.contains(norm)) {
        m_openTabPaths.append(norm);
        while (m_openTabPaths.size() > OpenTabLimit) {
            m_openTabPaths.removeFirst();
        }
    }
}

void WorkspaceController::activateTab(const QString &path)
{
    const QFileInfo info(path);
    if (!info.isFile()) return;
    const QString absPath = normalizePath(info.absoluteFilePath());
    m_documentController->openPath(absPath);
    m_lastActiveFile = absPath;
    ensureOpenTab(absPath);
    rememberFile(absPath);
    emit workspaceChanged();
}

void WorkspaceController::closeTab(const QString &path)
{
    const QString norm = normalizePath(path);
    const int idx = m_openTabPaths.indexOf(norm);
    if (idx < 0) return;
    m_openTabPaths.removeAt(idx);

    const QString activeNorm = m_documentController ? normalizePath(m_documentController->filePath()) : QString();
    if (m_documentController && activeNorm == norm) {
        if (!m_openTabPaths.isEmpty()) {
            const int nextIdx = std::min(idx, static_cast<int>(m_openTabPaths.size()) - 1);
            const QString nextPath = m_openTabPaths.at(nextIdx);
            m_lastActiveFile = nextPath;
            m_documentController->openPath(nextPath);
        } else {
            m_lastActiveFile.clear();
            m_documentController->openPath(QString());
        }
    }
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
    emit workspaceChanged();
}

void WorkspaceController::closeOtherTabs(const QString &keepPath)
{
    const QString norm = normalizePath(keepPath);
    if (!m_openTabPaths.contains(norm)) return;
    m_openTabPaths = QStringList{ norm };
    const QString activeNorm = m_documentController ? normalizePath(m_documentController->filePath()) : QString();
    if (m_documentController && activeNorm != norm) {
        m_lastActiveFile = norm;
        m_documentController->openPath(norm);
    }
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
    emit workspaceChanged();
}

void WorkspaceController::closeTabsToRight(const QString &fromPath)
{
    const QString norm = normalizePath(fromPath);
    const int idx = m_openTabPaths.indexOf(norm);
    if (idx < 0 || idx >= m_openTabPaths.size() - 1) return;

    const QString activeNorm = m_documentController ? normalizePath(m_documentController->filePath()) : QString();
    bool activeRemoved = false;
    while (m_openTabPaths.size() > idx + 1) {
        const QString removed = m_openTabPaths.takeLast();
        if (removed == activeNorm) activeRemoved = true;
    }
    if (activeRemoved && m_documentController) {
        m_lastActiveFile = norm;
        m_documentController->openPath(norm);
    }
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
    emit workspaceChanged();
}

void WorkspaceController::closeAllTabs()
{
    if (m_openTabPaths.isEmpty()) return;
    m_openTabPaths.clear();
    m_lastActiveFile.clear();
    if (m_documentController) {
        m_documentController->openPath(QString());
    }
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
    emit workspaceChanged();
}

void WorkspaceController::activateNextTab()
{
    if (m_openTabPaths.size() < 2) return;
    const int cur = activeTabIndex();
    const int next = (cur < 0) ? 0 : (cur + 1) % static_cast<int>(m_openTabPaths.size());
    activateTab(m_openTabPaths.at(next));
}

void WorkspaceController::activatePrevTab()
{
    if (m_openTabPaths.size() < 2) return;
    const int cur = activeTabIndex();
    const int count = static_cast<int>(m_openTabPaths.size());
    const int prev = (cur < 0) ? 0 : (cur - 1 + count) % count;
    activateTab(m_openTabPaths.at(prev));
}

void WorkspaceController::handleUrl(const QUrl &url)
{
    if (!url.isLocalFile()) return;
    const QFileInfo fileInfo(url.toLocalFile());
    if (fileInfo.isDir()) addWorkspaceFolder(fileInfo.absoluteFilePath());
    else openPath(fileInfo.absoluteFilePath());
}

void WorkspaceController::handleDroppedUrls(const QVariantList &urls)
{
    if (urls.isEmpty()) return;

    QString firstFileToOpen;
    QStringList foldersAdded;

    for (const QVariant &v : urls) {
        QUrl url = v.toUrl();
        if (!url.isValid() || !url.isLocalFile()) {
            const QString str = v.toString();
            if (QFileInfo::exists(str)) {
                url = QUrl::fromLocalFile(str);
            } else {
                url = QUrl(str);
            }
        }
        if (!url.isLocalFile()) continue;

        const QFileInfo info(url.toLocalFile());
        if (info.isDir()) {
            const QString normDir = normalizePath(info.absoluteFilePath());
            addWorkspaceFolder(normDir);
            foldersAdded.append(normDir);
        } else if (info.isFile()) {
            const QString absPath = normalizePath(info.absoluteFilePath());
            ensureOpenTab(absPath);
            rememberFile(absPath);
            if (firstFileToOpen.isEmpty()) {
                firstFileToOpen = absPath;
            }
        }
    }

    if (!firstFileToOpen.isEmpty()) {
        openPath(firstFileToOpen);
    } else if (!foldersAdded.isEmpty() && (!m_documentController || m_documentController->filePath().isEmpty())) {
        const QVariantList files = m_folderFileLists.value(foldersAdded.first());
        if (!files.isEmpty()) {
            QString bestFile = files.first().toMap().value("path").toString();
            for (const QVariant &f : files) {
                const QVariantMap fmap = f.toMap();
                if (fmap.value("title").toString().compare(QStringLiteral("README.md"), Qt::CaseInsensitive) == 0) {
                    bestFile = fmap.value("path").toString();
                    break;
                }
            }
            if (!bestFile.isEmpty()) {
                openFolderDocument(bestFile);
            }
        }
    }

    QTimer::singleShot(0, this, [this]() { saveSettings(); });
    emit workspaceChanged();
}

void WorkspaceController::openPath(const QString &path)
{
    const QFileInfo fileInfo(path);
    if (fileInfo.isDir()) {
        addWorkspaceFolder(fileInfo.absoluteFilePath());
        return;
    }
    if (!fileInfo.isFile()) {
        m_documentController->openPath(path);
        emit workspaceChanged();
        return;
    }
    const QString absPath = normalizePath(fileInfo.absoluteFilePath());
    m_documentController->openPath(absPath);
    m_lastActiveFile = absPath;
    ensureOpenTab(absPath);
    rememberFile(absPath);
    emit workspaceChanged();
}

void WorkspaceController::openFolderDocument(const QString &path)
{
    openPath(path);
}

void WorkspaceController::openFolder(const QString &path)
{
    addWorkspaceFolder(path);
}

void WorkspaceController::addWorkspaceFolder(const QString &path)
{
    const QFileInfo folderInfo(path);
    if (!folderInfo.isDir()) return;
    const QString normDir = normalizePath(folderInfo.absoluteFilePath());
    if (!m_mountedFolders.contains(normDir)) {
        m_mountedFolders.append(normDir);
    }
    m_collapsedFolders.remove(normDir);
    refreshFolderFiles();
    updateWorkspaceWatcher();
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
    emit workspaceChanged();
}

void WorkspaceController::removeWorkspaceFolder(const QString &path)
{
    const QString normDir = normalizePath(path);
    if (!m_mountedFolders.removeAll(normDir)) return;
    m_folderTrees.remove(normDir);
    m_folderFileLists.remove(normDir);
    m_collapsedFolders.remove(normDir);
    updateWorkspaceWatcher();
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
    emit workspaceChanged();
}

void WorkspaceController::toggleFolderNode(const QString &path)
{
    const QString normDir = normalizePath(path);
    if (normDir.isEmpty()) return;
    if (m_collapsedFolders.contains(normDir)) {
        m_collapsedFolders.remove(normDir);
    } else {
        m_collapsedFolders.insert(normDir);
    }
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
    emit workspaceChanged();
}

void WorkspaceController::addCurrentFileParentToWorkspace()
{
    if (!m_documentController || m_documentController->filePath().isEmpty()) return;
    addFileParentToWorkspace(m_documentController->filePath());
}

void WorkspaceController::addFileParentToWorkspace(const QString &filePath)
{
    const QFileInfo info(filePath);
    if (!info.exists()) return;
    const QString parentDir = info.isDir() ? info.absoluteFilePath() : info.absolutePath();
    if (!parentDir.isEmpty() && QFileInfo(parentDir).isDir()) {
        addWorkspaceFolder(parentDir);
    }
}

void WorkspaceController::openCurrentFileParentFolder()
{
    addCurrentFileParentToWorkspace();
}

void WorkspaceController::openFileParentFolder(const QString &filePath)
{
    addFileParentToWorkspace(filePath);
}

void WorkspaceController::togglePin(const QString &path)
{
    const QString norm = normalizePath(path);
    if (norm.isEmpty()) return;
    if (m_pinnedPaths.contains(norm)) {
        m_pinnedPaths.removeAll(norm);
    } else {
        m_pinnedPaths.prepend(norm);
    }
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
    emit workspaceChanged();
}

bool WorkspaceController::isPinned(const QString &path) const
{
    return m_pinnedPaths.contains(normalizePath(path));
}

void WorkspaceController::removeRecentFile(const QString &path)
{
    removeHistoryItem(path);
}

void WorkspaceController::removeHistoryItem(const QString &path)
{
    const QString norm = normalizePath(path);
    bool removed = false;
    for (auto it = m_recentEntries.begin(); it != m_recentEntries.end();) {
        if (normalizePath(it->toMap().value("path").toString()) == norm) {
            it = m_recentEntries.erase(it);
            removed = true;
        } else {
            ++it;
        }
    }
    if (removed) {
        emit workspaceChanged();
        QTimer::singleShot(0, this, [this]() { saveSettings(); });
    }
}

void WorkspaceController::clearRecent()
{
    if (m_recentEntries.isEmpty()) return;
    m_recentEntries.clear();
    emit workspaceChanged();
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
}

void WorkspaceController::copyPath(const QString &path)
{
    QGuiApplication::clipboard()->setText(QDir::toNativeSeparators(QFileInfo(path).absoluteFilePath()));
}

void WorkspaceController::revealPath(const QString &path)
{
    const QFileInfo fileInfo(path);
    const QString folderPath = fileInfo.isDir() ? fileInfo.absoluteFilePath() : fileInfo.absolutePath();
    QDesktopServices::openUrl(QUrl::fromLocalFile(folderPath));
}

QVariantList WorkspaceController::searchRecent(const QString &query) const
{
    const QString needle = query.trimmed();
    QVariantList matches;
    QSet<QString> seenPaths;

    // 1. Pinned files first
    for (const QString &rawPath : m_pinnedPaths) {
        const QFileInfo info(rawPath);
        const QString absPath = normalizePath(rawPath);
        const QString title = displayName(info);
        if (!needle.isEmpty() && !title.contains(needle, Qt::CaseInsensitive)
            && !absPath.contains(needle, Qt::CaseInsensitive)) {
            continue;
        }
        seenPaths.insert(absPath);
        matches.append(QVariantMap {
            {"title", title},
            {"path", absPath},
            {"type", QStringLiteral("file")},
            {"badge", QStringLiteral("置顶")},
            {"available", info.isFile()}
        });
        if (matches.size() >= 20) return matches;
    }

    // 2. Recent reading history
    for (const QVariant &entry : m_recentEntries) {
        const QString absPath = normalizePath(entry.toMap().value("path").toString());
        if (absPath.isEmpty() || seenPaths.contains(absPath)) continue;
        const QFileInfo info(absPath);
        const QString title = displayName(info);
        if (!needle.isEmpty() && !title.contains(needle, Qt::CaseInsensitive)
            && !absPath.contains(needle, Qt::CaseInsensitive)) {
            continue;
        }
        seenPaths.insert(absPath);
        matches.append(QVariantMap {
            {"title", title},
            {"path", absPath},
            {"type", QStringLiteral("file")},
            {"badge", QStringLiteral("最近阅读")},
            {"available", info.isFile()}
        });
        if (matches.size() >= 20) return matches;
    }

    // 3. All mounted document folders
    for (const QString &rawRoot : m_mountedFolders) {
        const QString rootName = displayName(QFileInfo(rawRoot));
        const QVariantList files = m_folderFileLists.value(normalizePath(rawRoot));
        for (const QVariant &fileEntry : files) {
            const QVariantMap fileMap = fileEntry.toMap();
            const QString absPath = fileMap.value("path").toString();
            if (seenPaths.contains(absPath)) continue;
            const QString title = fileMap.value("title").toString();
            const QString relPath = fileMap.value("relativePath").toString();
            if (!needle.isEmpty() && !title.contains(needle, Qt::CaseInsensitive)
                && !relPath.contains(needle, Qt::CaseInsensitive)) {
                continue;
            }
            seenPaths.insert(absPath);
            matches.append(QVariantMap {
                {"title", title},
                {"path", absPath},
                {"type", QStringLiteral("file")},
                {"badge", rootName},
                {"available", QFileInfo(absPath).isFile()}
            });
            if (matches.size() >= 24) return matches;
        }
    }
    return matches;
}

bool WorkspaceController::createFile(const QString &folderPath, const QString &fileName)
{
    QString folder = folderPath.trimmed();
    if (folder.isEmpty() && !m_mountedFolders.isEmpty()) {
        folder = m_mountedFolders.first();
    }
    if (folder.isEmpty() || !QFileInfo(folder).isDir()) {
        return false;
    }

    QString name = fileName.trimmed();
    if (name.isEmpty()) return false;
    if (!name.endsWith(QStringLiteral(".md"), Qt::CaseInsensitive)
        && !name.endsWith(QStringLiteral(".markdown"), Qt::CaseInsensitive)
        && !name.endsWith(QStringLiteral(".txt"), Qt::CaseInsensitive)) {
        name += QStringLiteral(".md");
    }

    QDir dir(folder);
    const QString fullPath = normalizePath(dir.filePath(name));
    if (QFileInfo::exists(fullPath)) {
        openPath(fullPath);
        return true;
    }

    QFile file(fullPath);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        return false;
    }

    const QString baseTitle = QFileInfo(name).completeBaseName();
    const QString initialContent = QStringLiteral("# %1\n\n在此开始编写内容...\n").arg(baseTitle);
    file.write(initialContent.toUtf8());
    file.close();

    refreshFolderFiles();
    emit workspaceChanged();
    openPath(fullPath);
    return true;
}

bool WorkspaceController::createFolder(const QString &parentPath, const QString &folderName)
{
    QString parentDir = parentPath.trimmed();
    if (parentDir.isEmpty() && !m_mountedFolders.isEmpty()) {
        parentDir = m_mountedFolders.first();
    }
    if (parentDir.isEmpty() || !QFileInfo(parentDir).isDir()) {
        return false;
    }

    const QString name = folderName.trimmed();
    if (name.isEmpty()) return false;

    QDir dir(parentDir);
    if (!dir.mkdir(name)) {
        return false;
    }

    refreshFolderFiles();
    emit workspaceChanged();
    return true;
}

bool WorkspaceController::renamePath(const QString &oldPath, const QString &newName)
{
    const QFileInfo oldInfo(oldPath);
    if (!oldInfo.exists()) return false;

    QString cleanNewName = newName.trimmed();
    if (cleanNewName.isEmpty()) return false;

    if (oldInfo.isFile() && !cleanNewName.contains('.')) {
        cleanNewName += QStringLiteral(".") + oldInfo.suffix();
    }

    QDir parentDir = oldInfo.dir();
    const QString newPath = normalizePath(parentDir.filePath(cleanNewName));
    if (QFileInfo::exists(newPath)) return false;

    bool ok = false;
    const QString oldAbs = normalizePath(oldInfo.absoluteFilePath());
    if (oldInfo.isDir()) {
        ok = parentDir.rename(oldInfo.fileName(), cleanNewName);
        if (ok) {
            const int mIdx = m_mountedFolders.indexOf(oldAbs);
            if (mIdx >= 0) m_mountedFolders[mIdx] = newPath;
        }
    } else {
        ok = QFile::rename(oldAbs, newPath);
        if (ok) {
            const int tabIdx = m_openTabPaths.indexOf(oldAbs);
            if (tabIdx >= 0) m_openTabPaths[tabIdx] = newPath;
            const int pinIdx = m_pinnedPaths.indexOf(oldAbs);
            if (pinIdx >= 0) m_pinnedPaths[pinIdx] = newPath;
            if (m_lastActiveFile == oldAbs) m_lastActiveFile = newPath;
            if (m_documentController && normalizePath(m_documentController->filePath()) == oldAbs) {
                m_documentController->openPath(newPath);
            }
        }
    }

    if (ok) {
        refreshFolderFiles();
        QTimer::singleShot(0, this, [this]() { saveSettings(); });
        emit workspaceChanged();
    }
    return ok;
}

bool WorkspaceController::deletePath(const QString &path)
{
    const QFileInfo info(path);
    if (!info.exists()) return false;

    bool ok = false;
    const QString absPath = normalizePath(info.absoluteFilePath());
    if (info.isDir()) {
        ok = QDir(absPath).removeRecursively();
        if (ok) {
            for (int i = m_openTabPaths.size() - 1; i >= 0; --i) {
                if (m_openTabPaths[i].startsWith(absPath + '/')) {
                    m_openTabPaths.removeAt(i);
                }
            }
            m_mountedFolders.removeAll(absPath);
        }
    } else {
        ok = QFile::remove(absPath);
        if (ok) {
            m_openTabPaths.removeAll(absPath);
            m_pinnedPaths.removeAll(absPath);
            if (m_documentController && normalizePath(m_documentController->filePath()) == absPath) {
                if (!m_openTabPaths.isEmpty()) {
                    m_lastActiveFile = m_openTabPaths.last();
                    m_documentController->openPath(m_lastActiveFile);
                } else {
                    m_lastActiveFile.clear();
                    m_documentController->openPath(QString());
                }
            }
        }
    }

    if (ok) {
        refreshFolderFiles();
        QTimer::singleShot(0, this, [this]() { saveSettings(); });
        emit workspaceChanged();
    }
    return ok;
}

void WorkspaceController::refreshWorkspace()
{
    refreshFolderFiles();
    updateWorkspaceWatcher();
    emit workspaceChanged();
}

void WorkspaceController::newUntitledDocument()
{
    if (m_documentController) {
        m_documentController->newUntitled();
    }
}

void WorkspaceController::closeWorkspaceFolder()
{
    if (!m_mountedFolders.isEmpty()) {
        removeWorkspaceFolder(m_mountedFolders.first());
    }
}

void WorkspaceController::setThemeId(const QString &themeId)
{
    if (!isKnownTheme(themeId) || m_themeId == themeId) return;
    m_themeId = themeId;
    if (m_documentController) {
        m_documentController->setThemeId(m_themeId);
    }
    emit themeChanged();
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
}

void WorkspaceController::rememberFile(const QString &path)
{
    const QString absPath = normalizePath(path);
    if (absPath.isEmpty()) return;

    for (auto it = m_recentEntries.begin(); it != m_recentEntries.end();) {
        if (normalizePath(it->toMap().value("path").toString()) == absPath) {
            it = m_recentEntries.erase(it);
        } else {
            ++it;
        }
    }
    m_recentEntries.prepend(QVariantMap {
        {"path", absPath},
        {"timestamp", QDateTime::currentMSecsSinceEpoch()}
    });
    while (m_recentEntries.size() > RecentHistoryLimit) {
        m_recentEntries.removeLast();
    }
    QTimer::singleShot(0, this, [this]() { saveSettings(); });
}

void WorkspaceController::updateWorkspaceWatcher()
{
    const QStringList oldDirs = m_workspaceWatcher.directories();
    if (!oldDirs.isEmpty()) {
        m_workspaceWatcher.removePaths(oldDirs);
    }
    int watched = 0;
    for (const QString &root : m_mountedFolders) {
        if (QFileInfo(root).isDir()) {
            m_workspaceWatcher.addPath(root);
            if (++watched >= 48) return;
        }
        const QVariantList tree = m_folderTrees.value(root);
        for (const QVariant &entry : tree) {
            const QVariantMap map = entry.toMap();
            if (map.value("type").toString() == QStringLiteral("subfolder")) {
                const QString subPath = map.value("path").toString();
                if (QFileInfo(subPath).isDir()) {
                    m_workspaceWatcher.addPath(subPath);
                    if (++watched >= 48) return;
                }
            }
        }
    }
}

void WorkspaceController::refreshFolderFiles()
{
    m_folderTrees.clear();
    m_folderFileLists.clear();

    for (const QString &rawRoot : m_mountedFolders) {
        const QString normRoot = normalizePath(rawRoot);
        if (!QFileInfo(normRoot).isDir()) continue;

        QVariantList entries;
        QVariantList files;
        const QDir rootDir(normRoot);
        collectFolderTree(rootDir, rootDir, 1, entries, files);
        m_folderTrees.insert(normRoot, entries);
        m_folderFileLists.insert(normRoot, files);
    }
}

void WorkspaceController::loadSettings()
{
    QSettings settings;

    // 1. Mounted Folders (with legacy workspace/activeFolder migration)
    if (settings.contains("workspace/mountedFolders")) {
        const QStringList savedMounted = settings.value("workspace/mountedFolders").toStringList();
        for (const QString &dir : savedMounted) {
            const QString norm = normalizePath(dir);
            if (!norm.isEmpty() && QFileInfo(norm).isDir() && !m_mountedFolders.contains(norm)) {
                m_mountedFolders.append(norm);
            }
        }
    } else {
        const QString legacyActive = settings.value("workspace/activeFolder").toString();
        if (!legacyActive.isEmpty() && QFileInfo(legacyActive).isDir()) {
            m_mountedFolders.append(normalizePath(legacyActive));
        }
    }

    const QStringList collapsedList = settings.value("workspace/collapsedFolders").toStringList();
    for (const QString &c : collapsedList) {
        const QString norm = normalizePath(c);
        if (!norm.isEmpty()) m_collapsedFolders.insert(norm);
    }

    // 2. Pinned Files
    const QStringList savedPinned = settings.value("workspace/pinnedFiles").toStringList();
    for (const QString &p : savedPinned) {
        const QString norm = normalizePath(p);
        if (!norm.isEmpty() && !m_pinnedPaths.contains(norm)) {
            m_pinnedPaths.append(norm);
        }
    }

    // 3. Recent Reading Docs (pure files, migrating legacy recentEntries if needed)
    if (settings.contains("workspace/recentDocEntries")) {
        m_recentEntries = settings.value("workspace/recentDocEntries").toList();
    } else {
        const QVariantList legacyEntries = settings.value("workspace/recentEntries").toList();
        const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
        for (const QVariant &entry : legacyEntries) {
            const QVariantMap map = entry.toMap();
            if (map.value("type").toString() == QStringLiteral("folder")) continue;
            const QString norm = normalizePath(map.value("path").toString());
            if (!norm.isEmpty()) {
                m_recentEntries.append(QVariantMap {{"path", norm}, {"timestamp", nowMs}});
            }
        }
        if (m_recentEntries.isEmpty()) {
            const QStringList legacyFiles = settings.value("workspace/recentFiles").toStringList();
            for (const QString &f : legacyFiles) {
                const QString norm = normalizePath(f);
                if (!norm.isEmpty()) {
                    m_recentEntries.append(QVariantMap {{"path", norm}, {"timestamp", nowMs}});
                }
            }
        }
    }

    // 4. Open Tabs & Last Active File
    const QStringList savedTabs = settings.value("workspace/openTabs").toStringList();
    for (const QString &tabPath : savedTabs) {
        if (QFileInfo(tabPath).isFile()) {
            ensureOpenTab(tabPath);
        }
    }
    m_lastActiveFile = normalizePath(settings.value("workspace/lastActiveFile").toString());

    refreshFolderFiles();
    updateWorkspaceWatcher();

    const QString savedTheme = settings.value("appearance/themeId", m_themeId).toString();
    if (isKnownTheme(savedTheme)) m_themeId = savedTheme;
    m_sidebarWidth = settings.value("workspace/sidebarWidth", 248).toInt();
    if (m_sidebarWidth < 190 || m_sidebarWidth > 500) m_sidebarWidth = 248;
    m_sidebarVisible = settings.value("workspace/sidebarVisible", true).toBool();
}

void WorkspaceController::saveSettings()
{
    QSettings settings;
    settings.setValue("workspace/mountedFolders", m_mountedFolders);
    settings.setValue("workspace/collapsedFolders", QStringList(m_collapsedFolders.cbegin(), m_collapsedFolders.cend()));
    settings.setValue("workspace/pinnedFiles", m_pinnedPaths);
    settings.setValue("workspace/recentDocEntries", m_recentEntries);
    settings.setValue("workspace/openTabs", m_openTabPaths);
    settings.setValue("workspace/lastActiveFile", m_lastActiveFile);
    settings.setValue("appearance/themeId", m_themeId);
    settings.setValue("workspace/sidebarWidth", m_sidebarWidth);
    settings.setValue("workspace/sidebarVisible", m_sidebarVisible);
}

void WorkspaceController::setSidebarWidth(int width)
{
    const int clamped = std::clamp(width, 180, 500);
    if (m_sidebarWidth != clamped) {
        m_sidebarWidth = clamped;
        emit sidebarWidthChanged();
        QTimer::singleShot(0, this, [this]() { saveSettings(); });
    }
}

void WorkspaceController::setSidebarVisible(bool visible)
{
    if (m_sidebarVisible != visible) {
        m_sidebarVisible = visible;
        emit sidebarVisibleChanged();
        QTimer::singleShot(0, this, [this]() { saveSettings(); });
    }
}

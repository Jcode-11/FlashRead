#pragma once

#include <QFileSystemWatcher>
#include <QHash>
#include <QObject>
#include <QSet>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QUrl>
#include <QVariantList>

class DocumentController;

class WorkspaceController final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList pinnedFiles READ pinnedFiles NOTIFY workspaceChanged)
    Q_PROPERTY(QVariantList recentFiles READ recentFiles NOTIFY workspaceChanged)
    Q_PROPERTY(QVariantList recentItems READ recentItems NOTIFY workspaceChanged)
    Q_PROPERTY(QVariantList workspaceItems READ workspaceItems NOTIFY workspaceChanged)
    Q_PROPERTY(QVariantList openTabs READ openTabs NOTIFY workspaceChanged)
    Q_PROPERTY(int activeTabIndex READ activeTabIndex NOTIFY workspaceChanged)
    Q_PROPERTY(bool isCurrentFileExternal READ isCurrentFileExternal NOTIFY workspaceChanged)
    Q_PROPERTY(QString currentFileParentName READ currentFileParentName NOTIFY workspaceChanged)
    Q_PROPERTY(QString workspaceFilter READ workspaceFilter WRITE setWorkspaceFilter NOTIFY workspaceChanged)
    Q_PROPERTY(bool hasMountedFolders READ hasMountedFolders NOTIFY workspaceChanged)
    Q_PROPERTY(bool hasActiveFolder READ hasActiveFolder NOTIFY workspaceChanged)
    Q_PROPERTY(bool folderViewActive READ folderViewActive NOTIFY workspaceChanged)
    Q_PROPERTY(QString currentFolderPath READ currentFolderPath NOTIFY workspaceChanged)
    Q_PROPERTY(QString themeId READ themeId WRITE setThemeId NOTIFY themeChanged)
    Q_PROPERTY(int sidebarWidth READ sidebarWidth WRITE setSidebarWidth NOTIFY sidebarWidthChanged)
    Q_PROPERTY(bool sidebarVisible READ sidebarVisible WRITE setSidebarVisible NOTIFY sidebarVisibleChanged)

public:
    explicit WorkspaceController(DocumentController *documentController, QObject *parent = nullptr);

    QVariantList pinnedFiles() const;
    QVariantList recentFiles() const;
    QVariantList recentItems() const;
    QVariantList workspaceItems() const;
    QVariantList openTabs() const;
    int activeTabIndex() const;
    bool isCurrentFileExternal() const;
    QString currentFileParentName() const;
    QString workspaceFilter() const;
    void setWorkspaceFilter(const QString &filter);
    bool hasMountedFolders() const;
    bool hasActiveFolder() const;
    bool folderViewActive() const;
    QString currentFolderPath() const;
    QString themeId() const;
    int sidebarWidth() const;
    bool sidebarVisible() const;

    Q_INVOKABLE QString lastActiveFile() const;
    Q_INVOKABLE void handleUrl(const QUrl &url);
    Q_INVOKABLE void handleDroppedUrls(const QVariantList &urls);
    Q_INVOKABLE void openPath(const QString &path);
    Q_INVOKABLE void openFolderDocument(const QString &path);
    Q_INVOKABLE void openFolder(const QString &path);
    Q_INVOKABLE void addWorkspaceFolder(const QString &path);
    Q_INVOKABLE void removeWorkspaceFolder(const QString &path);
    Q_INVOKABLE void toggleFolderNode(const QString &path);
    Q_INVOKABLE void addCurrentFileParentToWorkspace();
    Q_INVOKABLE void addFileParentToWorkspace(const QString &filePath);
    Q_INVOKABLE void openCurrentFileParentFolder();
    Q_INVOKABLE void openFileParentFolder(const QString &filePath);
    Q_INVOKABLE void togglePin(const QString &path);
    Q_INVOKABLE bool isPinned(const QString &path) const;

    Q_INVOKABLE void activateTab(const QString &path);
    Q_INVOKABLE void closeTab(const QString &path);
    Q_INVOKABLE void closeOtherTabs(const QString &keepPath);
    Q_INVOKABLE void closeTabsToRight(const QString &fromPath);
    Q_INVOKABLE void closeAllTabs();
    Q_INVOKABLE void activateNextTab();
    Q_INVOKABLE void activatePrevTab();

    Q_INVOKABLE void removeRecentFile(const QString &path);
    Q_INVOKABLE void removeHistoryItem(const QString &path);
    Q_INVOKABLE void clearRecent();
    Q_INVOKABLE void copyPath(const QString &path);
    Q_INVOKABLE void revealPath(const QString &path);
    Q_INVOKABLE QVariantList searchRecent(const QString &query) const;
    Q_INVOKABLE bool createFile(const QString &folderPath, const QString &fileName);
    Q_INVOKABLE bool createFolder(const QString &parentPath, const QString &folderName);
    Q_INVOKABLE bool renamePath(const QString &oldPath, const QString &newName);
    Q_INVOKABLE bool deletePath(const QString &path);
    Q_INVOKABLE void refreshWorkspace();
    Q_INVOKABLE void newUntitledDocument();
    Q_INVOKABLE void closeWorkspaceFolder();
    Q_INVOKABLE void setThemeId(const QString &themeId);
    Q_INVOKABLE void setSidebarWidth(int width);
    Q_INVOKABLE void setSidebarVisible(bool visible);

signals:
    void workspaceChanged();
    void themeChanged();
    void sidebarWidthChanged();
    void sidebarVisibleChanged();

private:
    void rememberFile(const QString &path);
    void ensureOpenTab(const QString &path);
    bool isPathInsideMountedFolders(const QString &filePath) const;
    void refreshFolderFiles();
    void updateWorkspaceWatcher();
    void loadSettings();
    void saveSettings();

    DocumentController *m_documentController;
    QFileSystemWatcher m_workspaceWatcher;
    QTimer m_workspaceWatchTimer;
    QStringList m_mountedFolders;
    QSet<QString> m_collapsedFolders;
    QStringList m_pinnedPaths;
    QStringList m_openTabPaths;
    QVariantList m_recentEntries;
    QHash<QString, QVariantList> m_folderTrees;
    QHash<QString, QVariantList> m_folderFileLists;
    QString m_lastActiveFile;
    QString m_workspaceFilter;
    QString m_themeId = QStringLiteral("github-light");
    int m_sidebarWidth = 248;
    bool m_sidebarVisible = true;
};

#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <atomic>

class DocumentController final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString content READ content NOTIFY documentChanged)
    Q_PROPERTY(QString renderedContent READ renderedContent NOTIFY documentChanged)
    Q_PROPERTY(QString filePath READ filePath NOTIFY documentChanged)
    Q_PROPERTY(QString title READ title NOTIFY documentChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY documentChanged)
    Q_PROPERTY(bool truncated READ truncated NOTIFY documentChanged)
    Q_PROPERTY(bool isLoading READ isLoading NOTIFY documentChanged)
    Q_PROPERTY(QVariantList outline READ outline NOTIFY documentChanged)
    Q_PROPERTY(bool isModified READ isModified WRITE setModified NOTIFY modifiedChanged)
    Q_PROPERTY(bool hasExternalConflict READ hasExternalConflict NOTIFY externalConflictChanged)
    Q_PROPERTY(int wordCount READ wordCount NOTIFY documentChanged)
    Q_PROPERTY(int charCount READ charCount NOTIFY documentChanged)
    Q_PROPERTY(int lineCount READ lineCount NOTIFY documentChanged)
    Q_PROPERTY(int readingMinutes READ readingMinutes NOTIFY documentChanged)
    Q_PROPERTY(QString lastModifiedTime READ lastModifiedTime NOTIFY documentChanged)
    Q_PROPERTY(QString fileSizeText READ fileSizeText NOTIFY documentChanged)

public:
    explicit DocumentController(QObject *parent = nullptr);

    [[nodiscard]] QString content() const;
    [[nodiscard]] QString renderedContent() const;
    [[nodiscard]] QString filePath() const;
    [[nodiscard]] QString title() const;
    [[nodiscard]] QString statusMessage() const;
    [[nodiscard]] bool truncated() const;
    [[nodiscard]] bool isLoading() const;
    [[nodiscard]] QVariantList outline() const;
    [[nodiscard]] bool isModified() const;
    [[nodiscard]] bool hasExternalConflict() const;
    [[nodiscard]] int wordCount() const;
    [[nodiscard]] int charCount() const;
    [[nodiscard]] int lineCount() const;
    [[nodiscard]] int readingMinutes() const;
    [[nodiscard]] QString lastModifiedTime() const;
    [[nodiscard]] QString fileSizeText() const;

    Q_INVOKABLE void openUrl(const QUrl &url);
    void openPath(const QString &path, bool isHotReload = false);
    Q_INVOKABLE void newUntitled(const QString &defaultTitle = QString());
    Q_INVOKABLE void updateContent(const QString &newContent);
    Q_INVOKABLE bool saveContent(const QString &content);
    Q_INVOKABLE bool saveContentAs(const QString &newPath, const QString &content);
    Q_INVOKABLE bool saveCurrentDocument();
    Q_INVOKABLE void setModified(bool modified);
    Q_INVOKABLE void reload();
    Q_INVOKABLE void acceptExternalReload();
    Q_INVOKABLE void dismissExternalConflict();
    Q_INVOKABLE void setThemeId(const QString &themeId);
    Q_INVOKABLE void copyMarkdown() const;
    Q_INVOKABLE bool exportHtml(const QString &targetPath) const;
    Q_INVOKABLE void toggleTaskItem(int taskIndex, bool checked);

signals:
    void documentChanged();
    void modifiedChanged();
    void externalConflictChanged();
    void documentLoaded();
    void documentHotReloaded(const QString &fileName);

private:
    void updateWatchedFile(const QString &path);
    void checkExternalFileChange();

    QString m_content;
    QString m_renderedContent;
    QString m_filePath;
    QString m_title;
    QString m_statusMessage;
    QString m_themeId = QStringLiteral("github-light");
    QString m_lastModifiedTime;
    QString m_fileSizeText;
    bool m_truncated = false;
    bool m_isLoading = false;
    bool m_isModified = false;
    bool m_hasExternalConflict = false;
    qint64 m_lastKnownMtimeMs = 0;
    qint64 m_lastKnownFileSize = -1;
    qint64 m_ignoreWatchUntilMs = 0;
    QFileSystemWatcher m_fileWatcher;
    QTimer m_watchDebounceTimer;
    QTimer m_pollTimer;
    QVariantList m_outline;
    std::atomic<quint64> m_currentRequestId {0};
};

#include "DocumentController.h"
#include "MarkdownRenderer.h"
#include "src/web/IndexHtmlTemplate.h"

#include <QClipboard>
#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QRegularExpression>
#include <QThreadPool>
#include <QVariantMap>
#include <algorithm>

namespace {
constexpr qint64 MaxDirectReadBytes = 512 * 1024;

QString formatFileSize(qint64 bytes)
{
    if (bytes < 1024) return QStringLiteral("%1 B").arg(bytes);
    if (bytes < 1024 * 1024) return QStringLiteral("%1 KB").arg(static_cast<double>(bytes) / 1024.0, 0, 'f', 1);
    return QStringLiteral("%1 MB").arg(static_cast<double>(bytes) / (1024.0 * 1024.0), 0, 'f', 2);
}

struct ParseResult {
    quint64 requestId = 0;
    QString filePath;
    QString title;
    QString content;
    QString renderedContent;
    QString statusMessage;
    QString lastModifiedTime;
    QString fileSizeText;
    qint64 mtimeMs = 0;
    qint64 fileSize = -1;
    bool truncated = false;
    bool isHotReload = false;
    QVariantList outline;
    bool success = false;
};
} // namespace

DocumentController::DocumentController(QObject *parent)
    : QObject(parent)
{
    m_watchDebounceTimer.setSingleShot(true);
    m_watchDebounceTimer.setInterval(120);
    connect(&m_watchDebounceTimer, &QTimer::timeout, this, &DocumentController::checkExternalFileChange);

    connect(&m_fileWatcher, &QFileSystemWatcher::fileChanged, this, [this](const QString &) {
        m_watchDebounceTimer.start();
    });
    connect(&m_fileWatcher, &QFileSystemWatcher::directoryChanged, this, [this](const QString &) {
        m_watchDebounceTimer.start();
    });

    m_pollTimer.setInterval(1000);
    connect(&m_pollTimer, &QTimer::timeout, this, &DocumentController::checkExternalFileChange);
    m_pollTimer.start();
}

QString DocumentController::content() const
{
    return m_content;
}

QString DocumentController::renderedContent() const
{
    return m_renderedContent;
}

QString DocumentController::filePath() const
{
    return m_filePath;
}

QString DocumentController::title() const
{
    return m_title;
}

QString DocumentController::statusMessage() const
{
    return m_statusMessage;
}

bool DocumentController::truncated() const
{
    return m_truncated;
}

bool DocumentController::isLoading() const
{
    return m_isLoading;
}

QVariantList DocumentController::outline() const
{
    return m_outline;
}

bool DocumentController::isModified() const
{
    return m_isModified;
}

bool DocumentController::hasExternalConflict() const
{
    return m_hasExternalConflict;
}

int DocumentController::wordCount() const
{
    if (m_content.isEmpty()) return 0;
    int count = 0;
    bool inWord = false;
    for (const QChar &ch : m_content) {
        if (ch.isLetterOrNumber()) {
            if (!inWord) {
                inWord = true;
                count++;
            }
        } else if (ch.script() == QChar::Script_Han) {
            count++;
            inWord = false;
        } else {
            inWord = false;
        }
    }
    return count;
}

int DocumentController::charCount() const
{
    int count = 0;
    for (const QChar &ch : m_content) {
        if (!ch.isSpace()) count++;
    }
    return count;
}

int DocumentController::lineCount() const
{
    if (m_content.isEmpty()) return 0;
    return m_content.count('\n') + 1;
}

int DocumentController::readingMinutes() const
{
    int words = wordCount();
    if (words <= 0) return 1;
    return std::max(1, (words + 319) / 320);
}

QString DocumentController::lastModifiedTime() const
{
    return m_lastModifiedTime;
}

QString DocumentController::fileSizeText() const
{
    return m_fileSizeText;
}

void DocumentController::setModified(bool modified)
{
    if (m_isModified != modified) {
        m_isModified = modified;
        emit modifiedChanged();
    }
}

void DocumentController::openUrl(const QUrl &url)
{
    if (!url.isLocalFile()) {
        m_statusMessage = tr("Only local files can be opened.");
        emit documentChanged();
        return;
    }

    openPath(url.toLocalFile());
}

void DocumentController::openPath(const QString &path, bool isHotReload)
{
    const quint64 reqId = ++m_currentRequestId;

    if (path.isEmpty()) {
        updateWatchedFile(QString());
        m_content.clear();
        m_renderedContent.clear();
        m_filePath.clear();
        m_title.clear();
        m_statusMessage.clear();
        m_lastModifiedTime.clear();
        m_fileSizeText.clear();
        m_lastKnownMtimeMs = 0;
        m_lastKnownFileSize = -1;
        m_truncated = false;
        m_isLoading = false;
        if (m_hasExternalConflict) {
            m_hasExternalConflict = false;
            emit externalConflictChanged();
        }
        m_outline.clear();
        emit documentChanged();
        return;
    }

    const QFileInfo fileInfo(path);
    const QString absolutePath = fileInfo.absoluteFilePath();
    const QString activeTheme = m_themeId;
    m_filePath = absolutePath;
    m_title = fileInfo.fileName();
    if (!isHotReload) {
        m_isLoading = true;
        m_statusMessage = tr("Loading...");
        emit documentChanged();
    }
    updateWatchedFile(absolutePath);

    QThreadPool::globalInstance()->start([this, absolutePath, reqId, activeTheme, isHotReload]() {
        QFile file(absolutePath);
        QFileInfo fInfo(absolutePath);
        fInfo.setCaching(false);
        ParseResult result;
        result.requestId = reqId;
        result.filePath = absolutePath;
        result.title = fInfo.fileName();
        result.isHotReload = isHotReload;
        if (fInfo.exists()) {
            result.lastModifiedTime = fInfo.lastModified().toString(QStringLiteral("yyyy-MM-dd HH:mm"));
            result.fileSizeText = formatFileSize(fInfo.size());
            result.mtimeMs = fInfo.lastModified().toMSecsSinceEpoch();
            result.fileSize = fInfo.size();
        }

        if (!file.open(QIODevice::ReadOnly)) {
            result.statusMessage = tr("Unable to open this file.");
            result.success = false;
        } else {
            QByteArray bytes = file.read(MaxDirectReadBytes);
            const bool reachedReadLimit = bytes.size() == MaxDirectReadBytes;
            if (reachedReadLimit) {
                const qsizetype lastNewline = bytes.lastIndexOf('\n');
                if (lastNewline > 0) {
                    bytes.truncate(lastNewline + 1);
                }
            }

            result.content = QString::fromUtf8(bytes);
            result.renderedContent = MarkdownRenderer::render(bytes, activeTheme);
            result.truncated = file.size() > bytes.size();
            result.statusMessage = result.truncated
                ? tr("Showing the first 512 KB. The rest will be parsed in the background.")
                : tr("Ready");
            result.success = true;

            const QRegularExpression headingExpression(
                QStringLiteral(R"(^(#{1,6})\s+(.+?)\s*#*\s*$)"),
                QRegularExpression::MultilineOption
            );
            QRegularExpressionMatchIterator it = headingExpression.globalMatch(result.content);
            while (it.hasNext()) {
                const auto match = it.next();
                result.outline.append(QVariantMap {
                    {"title", match.captured(2).trimmed()},
                    {"level", match.captured(1).size()},
                    {"progress", result.content.isEmpty() ? 0.0 : static_cast<double>(match.capturedStart()) / result.content.size()}
                });
            }
        }

        QMetaObject::invokeMethod(this, [this, res = std::move(result)]() mutable {
            if (res.requestId != m_currentRequestId.load()) {
                return; // User has switched to another file, drop stale result
            }

            const bool wasHotReload = res.isHotReload;
            m_content = std::move(res.content);
            m_renderedContent = std::move(res.renderedContent);
            m_filePath = std::move(res.filePath);
            m_title = std::move(res.title);
            m_statusMessage = std::move(res.statusMessage);
            m_lastModifiedTime = std::move(res.lastModifiedTime);
            m_fileSizeText = std::move(res.fileSizeText);
            m_lastKnownMtimeMs = res.mtimeMs;
            m_lastKnownFileSize = res.fileSize;
            m_truncated = res.truncated;
            m_outline = std::move(res.outline);
            m_isLoading = false;
            m_isModified = false;
            if (m_hasExternalConflict) {
                m_hasExternalConflict = false;
                emit externalConflictChanged();
            }
            updateWatchedFile(m_filePath);
            emit modifiedChanged();
            emit documentChanged();
            emit documentLoaded();
            if (wasHotReload) {
                emit documentHotReloaded(m_title);
            }
        }, Qt::QueuedConnection);
    });
}

void DocumentController::newUntitled(const QString &defaultTitle)
{
    ++m_currentRequestId;
    updateWatchedFile(QString());
    m_filePath.clear();
    m_title = defaultTitle.isEmpty() ? tr("未命名.md") : defaultTitle;
    QString baseName = QFileInfo(m_title).completeBaseName();
    m_content = QStringLiteral("# %1\n\n在此开始编写内容...\n").arg(baseName);
    m_renderedContent = MarkdownRenderer::render(m_content.toUtf8(), m_themeId);
    m_statusMessage = tr("草稿");
    m_lastModifiedTime = QDateTime::currentDateTime().toString(QStringLiteral("yyyy-MM-dd HH:mm"));
    m_fileSizeText = formatFileSize(m_content.toUtf8().size());
    m_lastKnownMtimeMs = 0;
    m_lastKnownFileSize = -1;
    m_truncated = false;
    m_isLoading = false;
    if (m_hasExternalConflict) {
        m_hasExternalConflict = false;
        emit externalConflictChanged();
    }
    m_outline.clear();
    m_outline.append(QVariantMap {
        {"title", baseName},
        {"level", 1},
        {"progress", 0.0}
    });
    m_isModified = true;
    emit modifiedChanged();
    emit documentChanged();
    emit documentLoaded();
}

void DocumentController::updateContent(const QString &newContent)
{
    m_content = newContent;
    m_renderedContent = MarkdownRenderer::render(newContent.toUtf8(), m_themeId);
    m_fileSizeText = formatFileSize(newContent.toUtf8().size());

    m_outline.clear();
    const QRegularExpression headingExpression(
        QStringLiteral(R"(^(#{1,6})\s+(.+?)\s*#*\s*$)"),
        QRegularExpression::MultilineOption
    );
    QRegularExpressionMatchIterator it = headingExpression.globalMatch(m_content);
    while (it.hasNext()) {
        const auto match = it.next();
        m_outline.append(QVariantMap {
            {"title", match.captured(2).trimmed()},
            {"level", match.captured(1).size()},
            {"progress", m_content.isEmpty() ? 0.0 : static_cast<double>(match.capturedStart()) / m_content.size()}
        });
    }

    if (!m_isModified) {
        m_isModified = true;
        emit modifiedChanged();
    }
    emit documentChanged();
}

bool DocumentController::saveContent(const QString &content)
{
    if (m_filePath.isEmpty()) {
        return false;
    }
    m_ignoreWatchUntilMs = QDateTime::currentMSecsSinceEpoch() + 900;
    QFile file(m_filePath);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        return false;
    }
    file.write(content.toUtf8());
    file.close();

    QFileInfo fInfo(m_filePath);
    fInfo.setCaching(false);
    m_lastModifiedTime = fInfo.lastModified().toString(QStringLiteral("yyyy-MM-dd HH:mm"));
    m_fileSizeText = formatFileSize(fInfo.size());
    m_lastKnownMtimeMs = fInfo.lastModified().toMSecsSinceEpoch();
    m_lastKnownFileSize = fInfo.size();
    m_content = content;
    m_renderedContent = MarkdownRenderer::render(content.toUtf8(), m_themeId);
    m_statusMessage = tr("已保存");
    m_isModified = false;
    if (m_hasExternalConflict) {
        m_hasExternalConflict = false;
        emit externalConflictChanged();
    }
    updateWatchedFile(m_filePath);
    emit modifiedChanged();
    emit documentChanged();
    return true;
}

bool DocumentController::saveCurrentDocument()
{
    return saveContent(m_content);
}

bool DocumentController::saveContentAs(const QString &newPath, const QString &content)
{
    if (newPath.isEmpty()) return false;
    m_ignoreWatchUntilMs = QDateTime::currentMSecsSinceEpoch() + 900;
    QFile file(newPath);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        return false;
    }
    file.write(content.toUtf8());
    file.close();

    openPath(newPath);
    return true;
}

void DocumentController::reload()
{
    if (!m_filePath.isEmpty()) {
        openPath(m_filePath, true);
    }
}

void DocumentController::acceptExternalReload()
{
    if (m_hasExternalConflict) {
        m_hasExternalConflict = false;
        emit externalConflictChanged();
    }
    if (!m_filePath.isEmpty()) {
        openPath(m_filePath, true);
    }
}

void DocumentController::dismissExternalConflict()
{
    if (m_hasExternalConflict) {
        m_hasExternalConflict = false;
        emit externalConflictChanged();
    }
}

void DocumentController::setThemeId(const QString &themeId)
{
    if (themeId.isEmpty() || m_themeId == themeId) return;
    m_themeId = themeId;
    if (!m_content.isEmpty()) {
        m_renderedContent = MarkdownRenderer::render(m_content.toUtf8(), m_themeId);
        emit documentChanged();
    }
}

void DocumentController::copyMarkdown() const
{
    if (!m_content.isEmpty()) {
        QGuiApplication::clipboard()->setText(m_content);
    }
}

bool DocumentController::exportHtml(const QString &targetPath) const
{
    if (targetPath.isEmpty() || m_renderedContent.isEmpty()) return false;
    QString cleanPath = targetPath;
    if (cleanPath.startsWith(QStringLiteral("file:///"))) {
        cleanPath = QUrl(cleanPath).toLocalFile();
    }
    QFile file(cleanPath);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) return false;

    QString html = QString::fromUtf8(FlashRead::Web::INDEX_HTML);
    html.replace(QStringLiteral("data-theme=\"github-light\""),
                 QStringLiteral("data-theme=\"%1\"").arg(m_themeId));
    html.replace(QStringLiteral("<title>FlashRead</title>"),
                 QStringLiteral("<title>%1 - FlashRead</title>").arg(m_title.toHtmlEscaped()));
    html.replace(QStringLiteral("<div id=\"markdown-container\"></div>"),
                 QStringLiteral("<div id=\"markdown-container\">%1</div>").arg(m_renderedContent));
    file.write(html.toUtf8());
    file.close();
    return true;
}

void DocumentController::toggleTaskItem(int taskIndex, bool checked)
{
    if (taskIndex < 0 || m_content.isEmpty()) return;
    static const QRegularExpression taskRegex(
        QStringLiteral(R"(^(\s*[-*+]\s+\[)([ xX])(\]\s+))"),
        QRegularExpression::MultilineOption
    );
    QRegularExpressionMatchIterator it = taskRegex.globalMatch(m_content);
    int currentIdx = 0;
    while (it.hasNext()) {
        auto match = it.next();
        if (currentIdx == taskIndex) {
            qsizetype pos = match.capturedStart(2);
            m_content.replace(pos, 1, checked ? QStringLiteral("x") : QStringLiteral(" "));
            m_renderedContent = MarkdownRenderer::render(m_content.toUtf8(), m_themeId);
            if (!m_filePath.isEmpty() && !m_isModified) {
                m_ignoreWatchUntilMs = QDateTime::currentMSecsSinceEpoch() + 900;
                QFile file(m_filePath);
                if (file.open(QIODevice::WriteOnly | QIODevice::Text)) {
                    file.write(m_content.toUtf8());
                    file.close();
                    QFileInfo fInfo(m_filePath);
                    fInfo.setCaching(false);
                    m_lastKnownMtimeMs = fInfo.lastModified().toMSecsSinceEpoch();
                    m_lastKnownFileSize = fInfo.size();
                    m_lastModifiedTime = fInfo.lastModified().toString(QStringLiteral("yyyy-MM-dd HH:mm"));
                }
            } else {
                m_isModified = true;
                emit modifiedChanged();
            }
            emit documentChanged();
            emit documentLoaded();
            break;
        }
        currentIdx++;
    }
}

void DocumentController::updateWatchedFile(const QString &path)
{
    const QStringList oldFiles = m_fileWatcher.files();
    if (!oldFiles.isEmpty()) {
        m_fileWatcher.removePaths(oldFiles);
    }
    const QStringList oldDirs = m_fileWatcher.directories();
    if (!oldDirs.isEmpty()) {
        m_fileWatcher.removePaths(oldDirs);
    }
    if (path.isEmpty()) return;

    QFileInfo info(path);
    if (info.exists() && info.isFile()) {
        m_fileWatcher.addPath(info.absoluteFilePath());
        const QString parentDir = info.absolutePath();
        if (!parentDir.isEmpty()) {
            m_fileWatcher.addPath(parentDir);
        }
    }
}

void DocumentController::checkExternalFileChange()
{
    if (m_filePath.isEmpty() || m_isLoading) return;
    if (QDateTime::currentMSecsSinceEpoch() < m_ignoreWatchUntilMs) return;

    QFileInfo info(m_filePath);
    info.setCaching(false);
    if (!info.exists() || !info.isFile()) return;

    // Re-attach watcher if file was replaced via atomic rename
    if (!m_fileWatcher.files().contains(m_filePath)) {
        m_fileWatcher.addPath(m_filePath);
    }

    const qint64 diskMtime = info.lastModified().toMSecsSinceEpoch();
    const qint64 diskSize = info.size();
    if (m_lastKnownMtimeMs > 0 && diskMtime == m_lastKnownMtimeMs && diskSize == m_lastKnownFileSize) {
        return;
    }

    // Verify content actually changed on disk
    QFile file(m_filePath);
    if (!file.open(QIODevice::ReadOnly)) return;
    QByteArray bytes = file.read(MaxDirectReadBytes);
    if (bytes.size() == MaxDirectReadBytes) {
        const qsizetype lastNl = bytes.lastIndexOf('\n');
        if (lastNl > 0) bytes.truncate(lastNl + 1);
    }
    const QString diskContent = QString::fromUtf8(bytes);

    m_lastKnownMtimeMs = diskMtime;
    m_lastKnownFileSize = diskSize;

    if (diskContent == m_content) {
        return;
    }

    if (!m_isModified) {
        // Auto hot-reload seamlessly
        openPath(m_filePath, true);
    } else {
        // User has unsaved edits in editor -> surface conflict banner
        if (!m_hasExternalConflict) {
            m_hasExternalConflict = true;
            emit externalConflictChanged();
        }
    }
}


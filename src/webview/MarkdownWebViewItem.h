#pragma once

#include <QQuickItem>
#include <QString>
#include <QUrl>
#include <QVariantList>
#include <QJsonObject>
#include <QJsonDocument>
#include <memory>

#ifdef _WIN32
#include <windows.h>
#include <wrl/client.h>
#include "WebView2.h"

typedef HRESULT(STDAPICALLTYPE *CreateCoreWebView2EnvironmentWithOptionsFn)(
    PCWSTR browserExecutableFolder,
    PCWSTR userDataFolder,
    ICoreWebView2EnvironmentOptions *environmentOptions,
    ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler *environmentCreatedHandler);
#endif

class MarkdownWebViewItem : public QQuickItem
{
    Q_OBJECT
    Q_PROPERTY(QString htmlContent READ htmlContent WRITE setHtmlContent NOTIFY htmlContentChanged)
    Q_PROPERTY(QString documentPath READ documentPath WRITE setDocumentPath NOTIFY documentPathChanged)
    Q_PROPERTY(QString themeId READ themeId WRITE setThemeId NOTIFY themeIdChanged)
    Q_PROPERTY(qreal scrollProgress READ scrollProgress NOTIFY scrollProgressChanged)
    Q_PROPERTY(bool ready READ isReady NOTIFY readyChanged)

public:
    explicit MarkdownWebViewItem(QQuickItem *parent = nullptr);
    ~MarkdownWebViewItem() override;

    QString htmlContent() const { return m_htmlContent; }
    void setHtmlContent(const QString &html);

    QString documentPath() const { return m_documentPath; }
    void setDocumentPath(const QString &path);

    QString themeId() const { return m_themeId; }
    void setThemeId(const QString &theme);

    qreal scrollProgress() const { return m_scrollProgress; }
    bool isReady() const { return m_isReady; }

    Q_INVOKABLE void scrollToHeading(const QString &headingId);
    Q_INVOKABLE void scrollToProgress(qreal progress);
    Q_INVOKABLE void findInPage(const QString &query, bool forward = true);
    Q_INVOKABLE void clearFind();
    Q_INVOKABLE void reloadDocument();
    Q_INVOKABLE void capturePreviewToFile(const QString &filePath);

signals:
    void htmlContentChanged();
    void documentPathChanged();
    void themeIdChanged();
    void scrollProgressChanged();
    void readyChanged();
    void linkClicked(const QString &url);
    void headingReached(const QString &id);
    void findResultsUpdated(int current, int total);
    void taskToggled(int taskIndex, bool checked);
    void toastRequested(const QString &message);
    void filesDropped(const QVariantList &urls);

protected:
    void itemChange(ItemChange change, const ItemChangeData &value) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;

private:
    void initWebView();
#ifdef _WIN32
    void startCreateEnvironment(const QString &userDataFolder, bool isFallback = false);
#endif
    void updateNativeBounds();
    void executeScript(const QString &js);
    void sendContentToWebview();
    void handleWebMessage(const QString &messageJson);

    QString m_htmlContent;
    QString m_documentPath;
    QString m_themeId = QStringLiteral("github-light");
    qreal m_scrollProgress = 0.0;
    bool m_isReady = false;
    bool m_isInitializing = false;
    bool m_pendingContentUpdate = false;

#ifdef _WIN32
    HWND m_hwnd = nullptr;
    Microsoft::WRL::ComPtr<ICoreWebView2Environment> m_environment;
    Microsoft::WRL::ComPtr<ICoreWebView2Controller> m_controller;
    Microsoft::WRL::ComPtr<ICoreWebView2> m_webview;
    EventRegistrationToken m_messageToken{};
    EventRegistrationToken m_navToken{};
    EventRegistrationToken m_navStartingToken{};
    CreateCoreWebView2EnvironmentWithOptionsFn m_pfnCreate = nullptr;
    QString m_currentUdfPath;
    bool m_isFallback = false;
#endif
};

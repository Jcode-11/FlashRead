#include "MarkdownWebViewItem.h"
#include "WebViewCallback.h"
#include "src/web/IndexHtmlTemplate.h"

#include <QQuickWindow>
#include <QCoreApplication>
#include <QDir>
#include <QStandardPaths>
#include <QFile>
#include <QFileInfo>
#include <QDebug>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>
#include <cmath>

#ifdef _WIN32
#include <wrl/client.h>
#include <shlwapi.h>
#include "WebView2.h"

namespace {
constexpr GUID kIID_ICoreWebView2Controller4 = {
    0x97d418d5, 0xa426, 0x4e49, { 0xa1, 0x51, 0xe1, 0xa1, 0x0f, 0x32, 0x7d, 0x9e }
};
constexpr GUID kIID_ICoreWebView2File = {
    0xf2c19559, 0x6bc1, 0x4583, { 0xa7, 0x57, 0x90, 0x02, 0x1b, 0xe9, 0xaf, 0xec }
};
constexpr GUID kIID_ICoreWebView2ObjectCollectionView = {
    0x0f36fd87, 0x4f69, 0x4415, { 0x98, 0xda, 0x88, 0x8f, 0x89, 0xfb, 0x9a, 0x33 }
};
constexpr GUID kIID_ICoreWebView2WebMessageReceivedEventArgs2 = {
    0x06fc7ab7, 0xc90c, 0x4297, { 0x93, 0x89, 0x33, 0xca, 0x01, 0xcf, 0x6d, 0x5e }
};
} // namespace
#endif

MarkdownWebViewItem::MarkdownWebViewItem(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents, false);
    setAcceptedMouseButtons(Qt::AllButtons);
    connect(this, &QQuickItem::visibleChanged, this, &MarkdownWebViewItem::updateNativeBounds);
    connect(this, &QQuickItem::xChanged, this, &MarkdownWebViewItem::updateNativeBounds);
    connect(this, &QQuickItem::yChanged, this, &MarkdownWebViewItem::updateNativeBounds);
    connect(this, &QQuickItem::widthChanged, this, &MarkdownWebViewItem::updateNativeBounds);
    connect(this, &QQuickItem::heightChanged, this, &MarkdownWebViewItem::updateNativeBounds);
}

MarkdownWebViewItem::~MarkdownWebViewItem()
{
#ifdef _WIN32
    if (m_webview && m_messageToken.value != 0) {
        m_webview->remove_WebMessageReceived(m_messageToken);
        m_messageToken.value = 0;
    }
    if (m_webview && m_navToken.value != 0) {
        m_webview->remove_NavigationCompleted(m_navToken);
        m_navToken.value = 0;
    }
    if (m_webview && m_navStartingToken.value != 0) {
        m_webview->remove_NavigationStarting(m_navStartingToken);
        m_navStartingToken.value = 0;
    }
    if (m_controller) {
        m_controller->put_IsVisible(FALSE);
        m_controller->Close();
        m_controller = nullptr;
    }
    m_webview = nullptr;
    m_environment = nullptr;
    if (m_hwnd) {
        DestroyWindow(m_hwnd);
        m_hwnd = nullptr;
    }
    if (m_isFallback && !m_currentUdfPath.isEmpty()) {
        QDir(m_currentUdfPath).removeRecursively();
    }
#endif
}

void MarkdownWebViewItem::itemChange(ItemChange change, const ItemChangeData &value)
{
    QQuickItem::itemChange(change, value);

    if (change == ItemSceneChange) {
        if (window()) {
            connect(window(), &QQuickWindow::xChanged, this, &MarkdownWebViewItem::updateNativeBounds, Qt::UniqueConnection);
            connect(window(), &QQuickWindow::yChanged, this, &MarkdownWebViewItem::updateNativeBounds, Qt::UniqueConnection);
            connect(window(), &QQuickWindow::widthChanged, this, &MarkdownWebViewItem::updateNativeBounds, Qt::UniqueConnection);
            connect(window(), &QQuickWindow::heightChanged, this, &MarkdownWebViewItem::updateNativeBounds, Qt::UniqueConnection);
            connect(window(), &QQuickWindow::visibleChanged, this, &MarkdownWebViewItem::updateNativeBounds, Qt::UniqueConnection);
            
            if (!m_hwnd && !m_isInitializing) {
                initWebView();
            }
        }
    } else if (change == ItemVisibleHasChanged) {
        updateNativeBounds();
    }
}

void MarkdownWebViewItem::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    updateNativeBounds();
}

void MarkdownWebViewItem::setHtmlContent(const QString &html)
{
    qDebug() << "[MarkdownWebViewItem] setHtmlContent length:" << html.size();
    if (m_htmlContent == html) return;
    m_htmlContent = html;
    emit htmlContentChanged();
    sendContentToWebview();
}

void MarkdownWebViewItem::setDocumentPath(const QString &path)
{
    if (m_documentPath == path) return;
    m_documentPath = path;
    emit documentPathChanged();
}

void MarkdownWebViewItem::setThemeId(const QString &theme)
{
    if (m_themeId == theme) return;
    m_themeId = theme;
    emit themeIdChanged();
    
    if (m_isReady) {
        executeScript(QStringLiteral("if (window.setTheme) window.setTheme('%1');").arg(theme));
    }
}

void MarkdownWebViewItem::scrollToHeading(const QString &headingId)
{
    if (!m_isReady) return;
    QJsonDocument doc(QJsonObject{{"id", headingId}});
    QString jsonStr = QString::fromUtf8(doc.toJson(QJsonDocument::Compact));
    executeScript(QStringLiteral("if (window.scrollToHeading) window.scrollToHeading(%1.id);").arg(jsonStr));
}

void MarkdownWebViewItem::scrollToProgress(qreal progress)
{
    if (!m_isReady) return;
    executeScript(QStringLiteral("if (window.scrollToProgress) window.scrollToProgress(%1);").arg(progress));
}

void MarkdownWebViewItem::findInPage(const QString &query, bool forward)
{
    if (!m_isReady) return;
    QJsonDocument doc(QJsonObject{{"q", query}, {"forward", forward}});
    QString jsonStr = QString::fromUtf8(doc.toJson(QJsonDocument::Compact));
    executeScript(QStringLiteral("if (window.findInDocument) window.findInDocument(%1.q, %1.forward);").arg(jsonStr));
}

void MarkdownWebViewItem::clearFind()
{
    if (!m_isReady) return;
    executeScript(QStringLiteral("if (window.clearDocumentFind) window.clearDocumentFind();"));
}

void MarkdownWebViewItem::reloadDocument()
{
    sendContentToWebview();
}

void MarkdownWebViewItem::capturePreviewToFile(const QString &filePath)
{
#ifdef _WIN32
    if (!m_webview) {
        qWarning() << "[MarkdownWebViewItem] capturePreviewToFile: webview is null";
        return;
    }
    IStream *stream = nullptr;
    QString nativePath = QDir::toNativeSeparators(filePath);
    HRESULT hr = SHCreateStreamOnFileEx(
        reinterpret_cast<PCWSTR>(nativePath.utf16()),
        STGM_READWRITE | STGM_CREATE | STGM_SHARE_DENY_NONE,
        FILE_ATTRIBUTE_NORMAL,
        TRUE,
        nullptr,
        &stream
    );
    qDebug() << "[MarkdownWebViewItem] SHCreateStreamOnFileEx path:" << nativePath << "hr:" << hr << "stream:" << (stream != nullptr);
    if (FAILED(hr) || !stream) {
        qWarning() << "[MarkdownWebViewItem] SHCreateStreamOnFileEx failed:" << hr;
        return;
    }

    auto handler = FlashRead::WebView::MakeHandler<ICoreWebView2CapturePreviewCompletedHandler, HRESULT>(
        [stream, filePath](HRESULT res) -> HRESULT {
            stream->Release();
            qDebug() << "[MarkdownWebViewItem] CapturePreview finished res:" << res << "saved to:" << filePath;
            return S_OK;
        }
    );

    HRESULT capHr = m_webview->CapturePreview(COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG, stream, handler.Get());
    qDebug() << "[MarkdownWebViewItem] m_webview->CapturePreview returned hr:" << capHr;
#endif
}

void MarkdownWebViewItem::executeScript(const QString &js)
{
#ifdef _WIN32
    if (!m_webview) return;
    auto handler = FlashRead::WebView::MakeHandler<ICoreWebView2ExecuteScriptCompletedHandler, HRESULT, PCWSTR>(
        [](HRESULT hr, PCWSTR resultJson) -> HRESULT {
            if (FAILED(hr)) {
                qWarning() << "[MarkdownWebViewItem] ExecuteScript error HR:" << hr;
            }
            return S_OK;
        }
    );
    m_webview->ExecuteScript(reinterpret_cast<PCWSTR>(js.utf16()), handler.Get());
#endif
}

void MarkdownWebViewItem::sendContentToWebview()
{
    qDebug() << "[MarkdownWebViewItem] sendContentToWebview webview:" << (m_webview != nullptr) << "isReady:" << m_isReady << "html len:" << m_htmlContent.size();
    if (!m_webview) {
        m_pendingContentUpdate = true;
        return;
    }

    QJsonObject obj;
    obj[QStringLiteral("html")] = m_htmlContent;
    obj[QStringLiteral("theme")] = m_themeId;
    obj[QStringLiteral("docPath")] = m_documentPath;

    QJsonDocument doc(obj);
    QString jsonStr = QString::fromUtf8(doc.toJson(QJsonDocument::Compact));

    QString script = QStringLiteral(
        "(function() {\n"
        "    const data = %1;\n"
        "    window.__latestDoc = data;\n"
        "    if (window.updateDocument) {\n"
        "        window.updateDocument(data.html, data.theme, undefined, data.docPath);\n"
        "    }\n"
        "})();"
    ).arg(jsonStr);

    executeScript(script);
}

void MarkdownWebViewItem::handleWebMessage(const QString &messageJson)
{
    qDebug() << "[MarkdownWebViewItem] handleWebMessage raw:" << messageJson;
    QJsonParseError err{};
    QJsonDocument doc = QJsonDocument::fromJson(messageJson.toUtf8(), &err);
    if (err.error != QJsonParseError::NoError || !doc.isObject()) return;

    QJsonObject obj = doc.object();
    QString type = obj.value(QStringLiteral("type")).toString();

    if (type == QStringLiteral("webviewReady")) {
        m_isReady = true;
        emit readyChanged();
        if (m_pendingContentUpdate || !m_htmlContent.isEmpty()) {
            sendContentToWebview();
        }
    } else if (type == QStringLiteral("openExternal")) {
        QString url = obj.value(QStringLiteral("url")).toString();
        emit linkClicked(url);
    } else if (type == QStringLiteral("headingVisible")) {
        QString id = obj.value(QStringLiteral("id")).toString();
        emit headingReached(id);
    } else if (type == QStringLiteral("scrollProgress")) {
        m_scrollProgress = obj.value(QStringLiteral("progress")).toDouble();
        emit scrollProgressChanged();
    } else if (type == QStringLiteral("findResult")) {
        int current = obj.value(QStringLiteral("current")).toInt();
        int total = obj.value(QStringLiteral("total")).toInt();
        emit findResultsUpdated(current, total);
    } else if (type == QStringLiteral("toggleTask")) {
        int index = obj.value(QStringLiteral("index")).toInt();
        bool checked = obj.value(QStringLiteral("checked")).toBool();
        emit taskToggled(index, checked);
    } else if (type == QStringLiteral("toast")) {
        QString msg = obj.value(QStringLiteral("message")).toString();
        emit toastRequested(msg);
    }
}

void MarkdownWebViewItem::initWebView()
{
#ifdef _WIN32
    if (m_hwnd || m_isInitializing || !window()) return;
    m_isInitializing = true;

    HWND parentHwnd = reinterpret_cast<HWND>(window()->winId());
    if (!parentHwnd) {
        m_isInitializing = false;
        return;
    }

    // Set WS_CLIPCHILDREN on Qt Window so DirectX swapchain doesn't overwrite child HWND
    LONG_PTR style = GetWindowLongPtrW(parentHwnd, GWL_STYLE);
    SetWindowLongPtrW(parentHwnd, GWL_STYLE, style | WS_CLIPCHILDREN);

    HINSTANCE hInstance = GetModuleHandleW(nullptr);

    static bool s_classRegistered = false;
    if (!s_classRegistered) {
        WNDCLASSEXW wc = { sizeof(WNDCLASSEXW) };
        wc.lpfnWndProc = DefWindowProcW;
        wc.hInstance = hInstance;
        wc.lpszClassName = L"FlashReadWebViewHostClass";
        wc.hbrBackground = nullptr;
        RegisterClassExW(&wc);
        s_classRegistered = true;
    }

    qreal dpr = window()->devicePixelRatio();
    QPointF scenePos = mapToScene(QPointF(0, 0));
    int initX = static_cast<int>(std::round(scenePos.x() * dpr));
    int initY = static_cast<int>(std::round(scenePos.y() * dpr));
    int initW = static_cast<int>(std::round(std::max(10.0, width() * dpr)));
    int initH = static_cast<int>(std::round(std::max(10.0, height() * dpr)));

    // Create host window without WS_VISIBLE; updateNativeBounds will show it once controller is ready
    m_hwnd = CreateWindowExW(
        WS_EX_NOPARENTNOTIFY,
        L"FlashReadWebViewHostClass",
        L"",
        WS_CHILD | WS_CLIPCHILDREN | WS_CLIPSIBLINGS,
        initX, initY, initW, initH,
        parentHwnd,
        nullptr,
        hInstance,
        nullptr
    );

    if (!m_hwnd) {
        qWarning() << "[MarkdownWebViewItem] CreateWindowExW failed:" << GetLastError();
        m_isInitializing = false;
        return;
    }

    // Locate WebView2Loader.dll
    QString appDir = QCoreApplication::applicationDirPath();
    QString loaderPath = appDir + QStringLiteral("/WebView2Loader.dll");
    if (!QFile::exists(loaderPath)) {
        loaderPath = appDir + QStringLiteral("/../3rdparty/webview2/build/native/x64/WebView2Loader.dll");
    }
    if (!QFile::exists(loaderPath)) {
        loaderPath = QStringLiteral("WebView2Loader.dll");
    }

    QString nativeLoaderPath = QDir::toNativeSeparators(loaderPath);
    HMODULE hLoader = LoadLibraryW(reinterpret_cast<PCWSTR>(nativeLoaderPath.utf16()));
    if (!hLoader) {
        hLoader = LoadLibraryW(L"WebView2Loader.dll");
    }

    if (!hLoader) {
        qWarning() << "[MarkdownWebViewItem] Failed to load WebView2Loader.dll from" << loaderPath;
        m_isInitializing = false;
        return;
    }

    m_pfnCreate = reinterpret_cast<CreateCoreWebView2EnvironmentWithOptionsFn>(
        GetProcAddress(hLoader, "CreateCoreWebView2EnvironmentWithOptions")
    );

    if (!m_pfnCreate) {
        qWarning() << "[MarkdownWebViewItem] CreateCoreWebView2EnvironmentWithOptions not found in DLL";
        m_isInitializing = false;
        return;
    }

    // Use AppLocalDataLocation (AppData/Local) rather than Roaming to satisfy Chromium UDF requirements
    QString primaryDataPath = QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation) + QStringLiteral("/WebView2_Data");
    startCreateEnvironment(primaryDataPath, false);
#endif
}

#ifdef _WIN32
void MarkdownWebViewItem::startCreateEnvironment(const QString &userDataFolder, bool isFallback)
{
    if (!m_pfnCreate || !m_hwnd) {
        m_isInitializing = false;
        return;
    }

    m_isFallback = isFallback;
    m_currentUdfPath = userDataFolder;
    QDir().mkpath(userDataFolder);

    qDebug() << "[MarkdownWebViewItem] startCreateEnvironment UDF:" << userDataFolder << "isFallback:" << isFallback;

    // Use a named QString so the utf16() buffer remains valid for the duration of the call
    QString nativeDataPath = QDir::toNativeSeparators(userDataFolder);

    auto envHandler = FlashRead::WebView::MakeHandler<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler, HRESULT, ICoreWebView2Environment*>(
        [this, isFallback](HRESULT res, ICoreWebView2Environment *env) -> HRESULT {
            if (FAILED(res) || !env) {
                qWarning() << "[MarkdownWebViewItem] CreateCoreWebView2Environment failed:" << res;
                if (!isFallback) {
                    QString fallbackPath = QStandardPaths::writableLocation(QStandardPaths::TempLocation)
                        + QStringLiteral("/FlashRead_WV2_") + QString::number(QCoreApplication::applicationPid())
                        + QStringLiteral("_") + QString::number(QDateTime::currentMSecsSinceEpoch());
                    qWarning() << "[MarkdownWebViewItem] Retrying environment creation with fallback data path:" << fallbackPath;
                    startCreateEnvironment(fallbackPath, true);
                    return S_OK;
                }
                m_isInitializing = false;
                return S_OK;
            }

            m_environment = env;
            auto controllerHandler = FlashRead::WebView::MakeHandler<ICoreWebView2CreateCoreWebView2ControllerCompletedHandler, HRESULT, ICoreWebView2Controller*>(
                [this, isFallback](HRESULT ctrlRes, ICoreWebView2Controller *controller) -> HRESULT {
                    if (FAILED(ctrlRes) || !controller) {
                        qWarning() << "[MarkdownWebViewItem] CreateCoreWebView2Controller failed:" << ctrlRes;
                        if (!isFallback) {
                            m_environment = nullptr;
                            QString fallbackPath = QStandardPaths::writableLocation(QStandardPaths::TempLocation)
                                + QStringLiteral("/FlashRead_WV2_") + QString::number(QCoreApplication::applicationPid())
                                + QStringLiteral("_") + QString::number(QDateTime::currentMSecsSinceEpoch());
                            qWarning() << "[MarkdownWebViewItem] Retrying controller creation with fallback data path:" << fallbackPath;
                            startCreateEnvironment(fallbackPath, true);
                            return S_OK;
                        }
                        m_isInitializing = false;
                        return S_OK;
                    }

                    m_isInitializing = false;
                    m_controller = controller;
                    m_controller->get_CoreWebView2(&m_webview);

                    if (!m_webview) {
                        qWarning() << "[MarkdownWebViewItem] get_CoreWebView2 returned null";
                        return S_OK;
                    }

                    Microsoft::WRL::ComPtr<ICoreWebView2Controller4> controller4;
                    if (SUCCEEDED(m_controller->QueryInterface(kIID_ICoreWebView2Controller4,
                            reinterpret_cast<void**>(controller4.GetAddressOf()))) && controller4) {
                        controller4->put_AllowExternalDrop(TRUE);
                    }

                    qInfo() << "[MarkdownWebViewItem] WebView2 controller initialized successfully!";

                    // Settings
                    Microsoft::WRL::ComPtr<ICoreWebView2Settings> settings;
                    if (SUCCEEDED(m_webview->get_Settings(&settings)) && settings) {
                        settings->put_IsScriptEnabled(TRUE);
                        settings->put_AreDefaultContextMenusEnabled(FALSE);
                        settings->put_AreDevToolsEnabled(FALSE);
                        settings->put_IsStatusBarEnabled(FALSE);
                        settings->put_IsBuiltInErrorPageEnabled(FALSE);
                        settings->put_AreDefaultScriptDialogsEnabled(TRUE);
                    }

                    // Web message handler (including dropped file paths via AdditionalObjects)
                    auto msgHandler = FlashRead::WebView::MakeHandler<ICoreWebView2WebMessageReceivedEventHandler, ICoreWebView2*, ICoreWebView2WebMessageReceivedEventArgs*>(
                        [this](ICoreWebView2*, ICoreWebView2WebMessageReceivedEventArgs *args) -> HRESULT {
                            LPWSTR rawMsg = nullptr;
                            if (SUCCEEDED(args->get_WebMessageAsJson(&rawMsg)) && rawMsg) {
                                QString msg = QString::fromWCharArray(rawMsg);
                                CoTaskMemFree(rawMsg);

                                QJsonParseError parseErr{};
                                QJsonDocument msgDoc = QJsonDocument::fromJson(msg.toUtf8(), &parseErr);
                                if (parseErr.error == QJsonParseError::NoError && msgDoc.isObject()
                                    && msgDoc.object().value(QStringLiteral("type")).toString() == QStringLiteral("filesDropped")) {
                                    Microsoft::WRL::ComPtr<ICoreWebView2WebMessageReceivedEventArgs2> args2;
                                    if (SUCCEEDED(args->QueryInterface(kIID_ICoreWebView2WebMessageReceivedEventArgs2,
                                            reinterpret_cast<void**>(args2.GetAddressOf()))) && args2) {
                                        Microsoft::WRL::ComPtr<ICoreWebView2ObjectCollectionView> objects;
                                        if (SUCCEEDED(args2->get_AdditionalObjects(objects.GetAddressOf())) && objects) {
                                            UINT32 count = 0;
                                            objects->get_Count(&count);
                                            QVariantList droppedUrls;
                                            for (UINT32 i = 0; i < count; ++i) {
                                                Microsoft::WRL::ComPtr<IUnknown> item;
                                                if (SUCCEEDED(objects->GetValueAtIndex(i, item.GetAddressOf())) && item) {
                                                    Microsoft::WRL::ComPtr<ICoreWebView2File> fileObj;
                                                    if (SUCCEEDED(item->QueryInterface(kIID_ICoreWebView2File,
                                                            reinterpret_cast<void**>(fileObj.GetAddressOf()))) && fileObj) {
                                                        LPWSTR rawPath = nullptr;
                                                        if (SUCCEEDED(fileObj->get_Path(&rawPath)) && rawPath) {
                                                            QString filePath = QDir::fromNativeSeparators(QString::fromWCharArray(rawPath));
                                                            CoTaskMemFree(rawPath);
                                                            if (!filePath.isEmpty()) {
                                                                droppedUrls.append(QUrl::fromLocalFile(filePath));
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                            if (!droppedUrls.isEmpty()) {
                                                QMetaObject::invokeMethod(this, [this, droppedUrls]() {
                                                    emit filesDropped(droppedUrls);
                                                }, Qt::QueuedConnection);
                                            }
                                        }
                                    }
                                    return S_OK;
                                }

                                handleWebMessage(msg);
                            }
                            return S_OK;
                        }
                    );
                    m_webview->add_WebMessageReceived(msgHandler.Get(), &m_messageToken);

                    // Navigation starting: fallback file:// drop interception & external http/https guard
                    auto navStartingHandler = FlashRead::WebView::MakeHandler<ICoreWebView2NavigationStartingEventHandler, ICoreWebView2*, ICoreWebView2NavigationStartingEventArgs*>(
                        [this](ICoreWebView2*, ICoreWebView2NavigationStartingEventArgs *args) -> HRESULT {
                            LPWSTR rawUri = nullptr;
                            if (SUCCEEDED(args->get_Uri(&rawUri)) && rawUri) {
                                QString uri = QString::fromWCharArray(rawUri);
                                CoTaskMemFree(rawUri);
                                if (uri.startsWith(QStringLiteral("file://"), Qt::CaseInsensitive)) {
                                    args->put_Cancel(TRUE);
                                    QUrl localUrl(uri);
                                    if (localUrl.isLocalFile()) {
                                        QMetaObject::invokeMethod(this, [this, localUrl]() {
                                            emit filesDropped(QVariantList{ localUrl });
                                        }, Qt::QueuedConnection);
                                    }
                                } else if (uri.startsWith(QStringLiteral("http://"), Qt::CaseInsensitive)
                                        || uri.startsWith(QStringLiteral("https://"), Qt::CaseInsensitive)
                                        || uri.startsWith(QStringLiteral("mailto:"), Qt::CaseInsensitive)) {
                                    args->put_Cancel(TRUE);
                                    QMetaObject::invokeMethod(this, [this, uri]() {
                                        emit linkClicked(uri);
                                    }, Qt::QueuedConnection);
                                }
                            }
                            return S_OK;
                        }
                    );
                    m_webview->add_NavigationStarting(navStartingHandler.Get(), &m_navStartingToken);

                    // Navigation completed
                    auto navHandler = FlashRead::WebView::MakeHandler<ICoreWebView2NavigationCompletedEventHandler, ICoreWebView2*, ICoreWebView2NavigationCompletedEventArgs*>(
                        [this](ICoreWebView2*, ICoreWebView2NavigationCompletedEventArgs *args) -> HRESULT {
                            BOOL success = FALSE;
                            args->get_IsSuccess(&success);
                            if (success) {
                                m_isReady = true;
                                emit readyChanged();
                                if (m_pendingContentUpdate || !m_htmlContent.isEmpty()) {
                                    sendContentToWebview();
                                }
                            }
                            return S_OK;
                        }
                    );
                    m_webview->add_NavigationCompleted(navHandler.Get(), &m_navToken);

                    // Load self-contained template
                    QString templateHtml = QString::fromUtf8(FlashRead::Web::INDEX_HTML);
                    m_webview->NavigateToString(reinterpret_cast<PCWSTR>(templateHtml.utf16()));

                    updateNativeBounds();
                    return S_OK;
                }
            );

            m_environment->CreateCoreWebView2Controller(m_hwnd, controllerHandler.Get());
            return S_OK;
        }
    );

    HRESULT createHr = m_pfnCreate(
        nullptr,
        reinterpret_cast<PCWSTR>(nativeDataPath.utf16()),
        nullptr,
        envHandler.Get()
    );
    qDebug() << "[MarkdownWebViewItem] CreateCoreWebView2EnvironmentWithOptions returned:" << createHr;
    if (FAILED(createHr)) {
        if (!isFallback) {
            QString fallbackPath = QStandardPaths::writableLocation(QStandardPaths::TempLocation)
                + QStringLiteral("/FlashRead_WV2_") + QString::number(QCoreApplication::applicationPid())
                + QStringLiteral("_") + QString::number(QDateTime::currentMSecsSinceEpoch());
            startCreateEnvironment(fallbackPath, true);
        } else {
            m_isInitializing = false;
        }
    }
}
#endif

void MarkdownWebViewItem::updateNativeBounds()
{
#ifdef _WIN32
    if (!m_hwnd || !window()) return;

    bool shouldBeVisible = isVisible() && window()->isVisible() && width() > 1 && height() > 1 && m_controller != nullptr;
    qDebug() << "[MarkdownWebViewItem] updateNativeBounds shouldBeVisible:" << shouldBeVisible << "width:" << width() << "height:" << height() << "isVisible():" << isVisible() << "windowVisible:" << window()->isVisible() << "hasController:" << (m_controller != nullptr);

    if (!shouldBeVisible) {
        ShowWindow(m_hwnd, SW_HIDE);
        if (m_controller) {
            m_controller->put_IsVisible(FALSE);
        }
        return;
    }

    qreal dpr = window()->devicePixelRatio();
    QPointF scenePos = mapToScene(QPointF(0, 0));

    int x = static_cast<int>(std::round(scenePos.x() * dpr));
    int y = static_cast<int>(std::round(scenePos.y() * dpr));
    int w = static_cast<int>(std::round(width() * dpr));
    int h = static_cast<int>(std::round(height() * dpr));
    qDebug() << "[MarkdownWebViewItem] SetWindowPos x:" << x << "y:" << y << "w:" << w << "h:" << h << "dpr:" << dpr;

    SetWindowPos(m_hwnd, HWND_TOP, x, y, w, h, SWP_NOACTIVATE | SWP_SHOWWINDOW);
    ShowWindow(m_hwnd, SW_SHOW);

    if (m_controller) {
        m_controller->put_Bounds(RECT{ 0, 0, w, h });
        m_controller->put_IsVisible(TRUE);
    }
#endif
}

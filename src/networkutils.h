#ifndef NETWORKUTILS_H
#define NETWORKUTILS_H

#include <QNetworkRequest>
#include <QUrl>
#include <QString>

inline QNetworkRequest authorizedRequest(const QUrl &url, const QString &token, bool json = true)
{
    QNetworkRequest request(url);
    request.setRawHeader("Authorization", QStringLiteral("Bearer %1").arg(token).toUtf8());
    if (json) {
        request.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    }
    return request;
}

#endif // NETWORKUTILS_H

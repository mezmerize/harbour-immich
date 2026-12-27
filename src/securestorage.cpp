#include "securestorage.h"
#include <QDebug>
#include <QEventLoop>
#include <QFile>
#include <unistd.h>

using namespace Sailfish::Secrets;

static const QString COLLECTION_NAME = QStringLiteral("immich");

SecureStorage::SecureStorage(QObject *parent)
    : QObject(parent)
    , m_interactionMode(SecretManager::SystemInteraction)
    , m_collectionName(COLLECTION_NAME)
    , m_initialized(false)
    , m_identityLogged(false)
    , m_lastErrorCode(0)
    , m_cacheLoaded(false)
{
}

void SecureStorage::setHeadless(bool headless)
{
    m_interactionMode = headless ? SecretManager::PreventInteraction : SecretManager::SystemInteraction;
}

int SecureStorage::lastErrorCode() const
{
    return m_lastErrorCode;
}

QString SecureStorage::lastErrorMessage() const
{
    return m_lastErrorMessage;
}

void SecureStorage::initialize()
{
    if (!m_identityLogged) {
        m_identityLogged = true;
        QString booster = QStringLiteral("none");
        QFile cgroupFile(QStringLiteral("/proc/self/cgroup"));
        if (cgroupFile.open(QIODevice::ReadOnly)) {
            const QByteArrayList lines = cgroupFile.readAll().split('\n');
            for (const QByteArray &line : lines) {
                if (line.contains(":name=booster:")) {
                    booster = QString::fromUtf8(line);
                    break;
                }
            }
        }
        qInfo().noquote() << "SecureStorage: Caller identity - exe:" << QFile::symLinkTarget(QStringLiteral("/proc/self/exe")) << "booster:" << booster << "uid:" << getuid() << "egid:" << getegid();
    }
    ensureCollection();
}

void SecureStorage::ensureCollection()
{
    CreateCollectionRequest *request = new CreateCollectionRequest(this);
    request->setManager(&m_secretManager);
    request->setCollectionName(m_collectionName);
    request->setAccessControlMode(SecretManager::OwnerOnlyMode);
    request->setCollectionLockType(CreateCollectionRequest::DeviceLock);
    request->setDeviceLockUnlockSemantic(SecretManager::DeviceLockKeepUnlocked);
    request->setStoragePluginName(SecretManager::DefaultEncryptedStoragePluginName);
    request->setEncryptionPluginName(SecretManager::DefaultEncryptedStoragePluginName);
    request->setUserInteractionMode(m_interactionMode);

    connect(request, &CreateCollectionRequest::statusChanged, this, [this, request]() {
        if (request->status() == Request::Finished) {
            if (request->result().code() == Result::Succeeded || request->result().errorCode() == Result::CollectionAlreadyExistsError) {
                qInfo() << "SecureStorage: Collection" << (request->result().code() == Result::Succeeded ? "created" : "already exists");
                m_lastErrorCode = 0;
                m_lastErrorMessage.clear();
                m_initialized = true;
                // Load cached credentials
                m_cachedServerUrl = getSecret(QStringLiteral("serverUrl"));
                m_cachedAccessToken = getSecret(QStringLiteral("accessToken"));
                m_cachedEmail = getSecret(QStringLiteral("email"));
                m_cachedPassword = getSecret(QStringLiteral("password"));
                m_cachedClientCert = getSecret(QStringLiteral("clientCert"));
                m_cachedClientCertPassword = getSecret(QStringLiteral("clientCertPassword"));
                m_cacheLoaded = true;
                emit initialized();
            } else {
                m_lastErrorCode = request->result().errorCode();
                m_lastErrorMessage = request->result().errorMessage();
                qWarning() << "Failed to create secrets collection:" << m_lastErrorCode << m_lastErrorMessage;
                emit error(m_lastErrorMessage);
            }
            request->deleteLater();
        }
    });

    request->startRequest();
}

void SecureStorage::storeSecret(const QString &name, const QString &value)
{
    // First delete any existing secret with this name (to allow updates)
    DeleteSecretRequest *deleteRequest = new DeleteSecretRequest(this);
    deleteRequest->setManager(&m_secretManager);
    deleteRequest->setIdentifier(Secret::Identifier(name, m_collectionName, SecretManager::DefaultEncryptedStoragePluginName));
    deleteRequest->setUserInteractionMode(m_interactionMode);

    connect(deleteRequest, &DeleteSecretRequest::statusChanged, this, [this, deleteRequest, name, value]() {
        if (deleteRequest->status() == Request::Finished) {
            deleteRequest->deleteLater();

            // Now store the new secret
            Secret secret(Secret::Identifier(name, m_collectionName, SecretManager::DefaultEncryptedStoragePluginName));
            secret.setData(value.toUtf8());
            secret.setType(Secret::TypeBlob);

            StoreSecretRequest *storeRequest = new StoreSecretRequest(this);
            storeRequest->setManager(&m_secretManager);
            storeRequest->setSecretStorageType(StoreSecretRequest::CollectionSecret);
            storeRequest->setUserInteractionMode(m_interactionMode);
            storeRequest->setSecret(secret);

            connect(storeRequest, &StoreSecretRequest::statusChanged, this, [storeRequest, name]() {
                if (storeRequest->status() == Request::Finished) {
                    if (storeRequest->result().code() != Result::Succeeded) {
                        qWarning() << "Failed to store secret" << name << ":" << storeRequest->result().errorMessage();
                    }
                    storeRequest->deleteLater();
                }
            });

            storeRequest->startRequest();
        }
    });

    deleteRequest->startRequest();
}

QString SecureStorage::getSecret(const QString &name) const
{
    StoredSecretRequest request;
    request.setManager(const_cast<SecretManager*>(&m_secretManager));
    request.setIdentifier(Secret::Identifier(name, m_collectionName, SecretManager::DefaultEncryptedStoragePluginName));
    request.setUserInteractionMode(m_interactionMode);

    // Use event loop for synchronous retrieval
    QEventLoop loop;
    QObject::connect(&request, &StoredSecretRequest::statusChanged, &loop, [&loop, &request]() {
        if (request.status() == Request::Finished) {
            loop.quit();
        }
    });

    request.startRequest();

    if (request.status() != Request::Finished) {
        loop.exec();
    }

    if (request.result().code() == Result::Succeeded) {
        return QString::fromUtf8(request.secret().data());
    }

    if (request.result().errorCode() != Result::InvalidSecretError) {
        m_lastErrorCode = request.result().errorCode();
        m_lastErrorMessage = request.result().errorMessage();
        qWarning() << "SecureStorage: Reading" << name << "failed:" << m_lastErrorCode << m_lastErrorMessage;
    }

    return QString();
}

void SecureStorage::deleteSecret(const QString &name)
{
    DeleteSecretRequest *request = new DeleteSecretRequest(this);
    request->setManager(&m_secretManager);
    request->setIdentifier(Secret::Identifier(name, m_collectionName, SecretManager::DefaultEncryptedStoragePluginName));
    request->setUserInteractionMode(m_interactionMode);

    connect(request, &DeleteSecretRequest::statusChanged, this, [request]() {
        if (request->status() == Request::Finished) {
            request->deleteLater();
        }
    });

    request->startRequest();
}

void SecureStorage::saveServerUrl(const QString &url)
{
    m_cachedServerUrl = url;
    storeSecret(QStringLiteral("serverUrl"), url);
}

QString SecureStorage::loadServerUrl() const
{
    if (m_cacheLoaded) {
        return m_cachedServerUrl;
    }
    return getSecret(QStringLiteral("serverUrl"));
}

void SecureStorage::saveAccessToken(const QString &token)
{
    m_cachedAccessToken = token;
    storeSecret(QStringLiteral("accessToken"), token);
}

QString SecureStorage::loadAccessToken() const
{
    if (m_cacheLoaded) {
        return m_cachedAccessToken;
    }
    return getSecret(QStringLiteral("accessToken"));
}

void SecureStorage::saveEmail(const QString &email)
{
    m_cachedEmail = email;
    storeSecret(QStringLiteral("email"), email);
}

QString SecureStorage::loadEmail() const
{
    if (m_cacheLoaded) {
        return m_cachedEmail;
    }
    return getSecret(QStringLiteral("email"));
}

void SecureStorage::savePassword(const QString &password)
{
    m_cachedPassword = password;
    storeSecret(QStringLiteral("password"), password);
}

QString SecureStorage::loadPassword() const
{
    if (m_cacheLoaded) {
        return m_cachedPassword;
    }
    return getSecret(QStringLiteral("password"));
}

void SecureStorage::saveClientCert(const QString &base64Data)
{
    m_cachedClientCert = base64Data;
    storeSecret(QStringLiteral("clientCert"), base64Data);
}

QString SecureStorage::loadClientCert() const
{
    if (m_cacheLoaded) {
        return m_cachedClientCert;
    }
    return getSecret(QStringLiteral("clientCert"));
}

void SecureStorage::saveClientCertPassword(const QString &password)
{
    m_cachedClientCertPassword = password;
    storeSecret(QStringLiteral("clientCertPassword"), password);
}

QString SecureStorage::loadClientCertPassword() const
{
    if (m_cacheLoaded) {
        return m_cachedClientCertPassword;
    }
    return getSecret(QStringLiteral("clientCertPassword"));
}

void SecureStorage::clearClientCert()
{
    m_cachedClientCert.clear();
    m_cachedClientCertPassword.clear();
    deleteSecret(QStringLiteral("clientCert"));
    deleteSecret(QStringLiteral("clientCertPassword"));
}

void SecureStorage::clearAll()
{
    m_cachedServerUrl.clear();
    m_cachedAccessToken.clear();
    m_cachedEmail.clear();
    m_cachedPassword.clear();

    // Delete secrets
    deleteSecret(QStringLiteral("serverUrl"));
    deleteSecret(QStringLiteral("accessToken"));
    deleteSecret(QStringLiteral("email"));
    deleteSecret(QStringLiteral("password"));
}

#ifndef SETTINGSMANAGER_H
#define SETTINGSMANAGER_H

#include <QObject>
#include <QSettings>
#include <QStringList>

class SettingsManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString detailQuality READ detailQuality WRITE setDetailQuality NOTIFY detailQualityChanged)
    Q_PROPERTY(int assetsPerRow READ assetsPerRow WRITE setAssetsPerRow NOTIFY assetsPerRowChanged)
    Q_PROPERTY(int memoriesThumbnailSize READ memoriesThumbnailSize WRITE setMemoriesThumbnailSize NOTIFY memoriesThumbnailSizeChanged)
    Q_PROPERTY(bool showMemoriesBar READ showMemoriesBar WRITE setShowMemoriesBar NOTIFY showMemoriesBarChanged)
    Q_PROPERTY(bool showTimelineScrubber READ showTimelineScrubber WRITE setShowTimelineScrubber NOTIFY showTimelineScrubberChanged)
    Q_PROPERTY(int timelineScrubberSize READ timelineScrubberSize WRITE setTimelineScrubberSize NOTIFY timelineScrubberSizeChanged)
    Q_PROPERTY(bool motionPhotosEnabled READ motionPhotosEnabled WRITE setMotionPhotosEnabled NOTIFY motionPhotosEnabledChanged)
    Q_PROPERTY(bool videoAutoPlay READ videoAutoPlay WRITE setVideoAutoPlay NOTIFY videoAutoPlayChanged)
    Q_PROPERTY(bool videoAutoPlayWifiOnly READ videoAutoPlayWifiOnly WRITE setVideoAutoPlayWifiOnly NOTIFY videoAutoPlayWifiOnlyChanged)
    Q_PROPERTY(QString scrollToTopPosition READ scrollToTopPosition WRITE setScrollToTopPosition NOTIFY scrollToTopPositionChanged)
    Q_PROPERTY(QString selectedCountPosition READ selectedCountPosition WRITE setSelectedCountPosition NOTIFY selectedCountPositionChanged)
    Q_PROPERTY(bool backupEnabled READ backupEnabled WRITE setBackupEnabled NOTIFY backupEnabledChanged)
    Q_PROPERTY(QStringList backupFolders READ backupFolders WRITE setBackupFolders NOTIFY backupFoldersChanged)
    Q_PROPERTY(bool backupPhotosOnCellular READ backupPhotosOnCellular WRITE setBackupPhotosOnCellular NOTIFY backupPhotosOnCellularChanged)
    Q_PROPERTY(bool backupVideosOnCellular READ backupVideosOnCellular WRITE setBackupVideosOnCellular NOTIFY backupVideosOnCellularChanged)
    Q_PROPERTY(bool backupOnlyWhileCharging READ backupOnlyWhileCharging WRITE setBackupOnlyWhileCharging NOTIFY backupOnlyWhileChargingChanged)
    Q_PROPERTY(bool backupDeleteAfter READ backupDeleteAfter WRITE setBackupDeleteAfter NOTIFY backupDeleteAfterChanged)
    Q_PROPERTY(QString backupFromDate READ backupFromDate WRITE setBackupFromDate NOTIFY backupFromDateChanged)
    Q_PROPERTY(int backupScanInterval READ backupScanInterval WRITE setBackupScanInterval NOTIFY backupScanIntervalChanged)
    Q_PROPERTY(bool backupAutoDisable READ backupAutoDisable WRITE setBackupAutoDisable NOTIFY backupAutoDisableChanged)
    Q_PROPERTY(bool backupSkipVerification READ backupSkipVerification WRITE setBackupSkipVerification NOTIFY backupSkipVerificationChanged)
    Q_PROPERTY(bool backupShowStatusIcon READ backupShowStatusIcon WRITE setBackupShowStatusIcon NOTIFY backupShowStatusIconChanged)
    Q_PROPERTY(QString backupMode READ backupMode WRITE setBackupMode NOTIFY backupModeChanged)
    Q_PROPERTY(bool backupNotifications READ backupNotifications WRITE setBackupNotifications NOTIFY backupNotificationsChanged)
    Q_PROPERTY(bool showDeviceMediaOnTimeline READ showDeviceMediaOnTimeline WRITE setShowDeviceMediaOnTimeline NOTIFY showDeviceMediaOnTimelineChanged)
    Q_PROPERTY(bool coverShowAssets READ coverShowAssets WRITE setCoverShowAssets NOTIFY coverShowAssetsChanged)
    Q_PROPERTY(bool coverSlideshow READ coverSlideshow WRITE setCoverSlideshow NOTIFY coverSlideshowChanged)
    Q_PROPERTY(QString downloadFolder READ downloadFolder WRITE setDownloadFolder NOTIFY downloadFolderChanged)
    Q_PROPERTY(QStringList customBrowseFolders READ customBrowseFolders WRITE setCustomBrowseFolders NOTIFY customBrowseFoldersChanged)
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    Q_PROPERTY(QString actionBarLabels READ actionBarLabels WRITE setActionBarLabels NOTIFY actionBarLabelsChanged)
    Q_PROPERTY(QString albumHeroMode READ albumHeroMode WRITE setAlbumHeroMode NOTIFY albumHeroModeChanged)

public:
    explicit SettingsManager(QObject *parent = nullptr);

    QString detailQuality() const;
    void setDetailQuality(const QString &quality);

    int assetsPerRow() const;
    void setAssetsPerRow(int count);

    int memoriesThumbnailSize() const;
    void setMemoriesThumbnailSize(int size);

    bool showMemoriesBar() const;
    void setShowMemoriesBar(bool show);

    bool showTimelineScrubber() const;
    void setShowTimelineScrubber(bool show);

    int timelineScrubberSize() const;
    void setTimelineScrubberSize(int size);

    bool motionPhotosEnabled() const;
    void setMotionPhotosEnabled(bool enabled);

    bool videoAutoPlay() const;
    void setVideoAutoPlay(bool enabled);

    bool videoAutoPlayWifiOnly() const;
    void setVideoAutoPlayWifiOnly(bool enabled);

    QString scrollToTopPosition() const;
    void setScrollToTopPosition(const QString &position);

    QString selectedCountPosition() const;
    void setSelectedCountPosition(const QString &position);

    bool backupEnabled() const;
    void setBackupEnabled(bool enabled);

    QStringList backupFolders() const;
    void setBackupFolders(const QStringList &folders);
    static QStringList normalizeFolders(const QStringList &folders);
    static bool isPathWithin(const QString &path, const QString &folder);
    Q_INVOKABLE QStringList normalizedFolders(const QStringList &folders) const {
        return normalizeFolders(folders);
    }

    bool backupPhotosOnCellular() const;
    void setBackupPhotosOnCellular(bool allow);

    bool backupVideosOnCellular() const;
    void setBackupVideosOnCellular(bool allow);

    bool backupOnlyWhileCharging() const;
    void setBackupOnlyWhileCharging(bool only);

    bool backupDeleteAfter() const;
    void setBackupDeleteAfter(bool deleteAfter);

    QString backupFromDate() const;
    void setBackupFromDate(const QString &date);
    qint64 backupFromDateMs() const;

    int backupScanInterval() const;
    void setBackupScanInterval(int minutes);

    bool backupAutoDisable() const;
    void setBackupAutoDisable(bool autoDisable);

    bool backupSkipVerification() const;
    void setBackupSkipVerification(bool skip);

    bool backupShowStatusIcon() const;
    void setBackupShowStatusIcon(bool show);

    QString backupMode() const;
    void setBackupMode(const QString &mode);

    bool backupNotifications() const;
    void setBackupNotifications(bool enabled);

    void reload();

    bool showDeviceMediaOnTimeline() const;
    void setShowDeviceMediaOnTimeline(bool show);

    QString backupServerUrl() const;
    void setBackupServerUrl(const QString &url);

    bool coverShowAssets() const;
    void setCoverShowAssets(bool show);

    bool coverSlideshow() const;
    void setCoverSlideshow(bool enabled);

    QString downloadFolder() const;
    void setDownloadFolder(const QString &folder);

    QStringList customBrowseFolders() const;
    void setCustomBrowseFolders(const QStringList &folders);
    Q_INVOKABLE void addCustomBrowseFolder(const QString &folder);
    Q_INVOKABLE void removeCustomBrowseFolder(const QString &folder);
    Q_INVOKABLE QStringList validCustomBrowseFolders();

    Q_INVOKABLE QString homePath() const;
    Q_INVOKABLE bool folderExists(const QString &path) const;
    Q_INVOKABLE void clearImageCache();

    QString language() const;
    void setLanguage(const QString &language);
    Q_INVOKABLE QVariantList availableLanguages() const;

    QString actionBarLabels() const;
    void setActionBarLabels(const QString &mode);

    QString albumHeroMode() const;
    void setAlbumHeroMode(const QString &mode);

signals:
    void detailQualityChanged();
    void assetsPerRowChanged();
    void memoriesThumbnailSizeChanged();
    void showMemoriesBarChanged();
    void showTimelineScrubberChanged();
    void timelineScrubberSizeChanged();
    void motionPhotosEnabledChanged();
    void videoAutoPlayChanged();
    void videoAutoPlayWifiOnlyChanged();
    void scrollToTopPositionChanged();
    void selectedCountPositionChanged();
    void backupEnabledChanged();
    void backupFoldersChanged();
    void backupPhotosOnCellularChanged();
    void backupVideosOnCellularChanged();
    void backupOnlyWhileChargingChanged();
    void backupDeleteAfterChanged();
    void backupFromDateChanged();
    void backupScanIntervalChanged();
    void backupAutoDisableChanged();
    void backupSkipVerificationChanged();
    void backupShowStatusIconChanged();
    void backupModeChanged();
    void backupNotificationsChanged();
    void showDeviceMediaOnTimelineChanged();
    void coverShowAssetsChanged();
    void coverSlideshowChanged();
    void downloadFolderChanged();
    void customBrowseFoldersChanged();
    void languageChanged();
    void actionBarLabelsChanged();
    void albumHeroModeChanged();

private:
    QSettings m_settings;
};

#endif

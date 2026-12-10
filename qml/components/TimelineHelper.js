.pragma library

function computeDateRange(startDate, endDate) {
    if (!startDate || !endDate) return ""
    var fmt = function(d) {
        var dd = d.getDate()
        var mm = d.getMonth() + 1
        var yyyy = d.getFullYear()
        return (dd < 10 ? "0" + dd : dd) + "." + (mm < 10 ? "0" + mm : mm) + "." + yyyy
    }
    var first = new Date(startDate)
    var last = new Date(endDate)
    if (first > last) {
        var tmp = first
        first = last
        last = tmp
    }
    if (first.getFullYear() === last.getFullYear() && first.getMonth() === last.getMonth() && first.getDate() === last.getDate()) {
        return fmt(first)
    } else {
        return fmt(first) + " - " + fmt(last)
    }
}

function favoritesNotification(isFavorite, count) {
   if (isFavorite) {
       return count === 1
           //% "Added asset to favorites"
           ? qsTrId("notification.addedAssetToFavorites")
           //% "Added %1 assets to favorites"
           : qsTrId("notification.addedAssetsToFavorites").arg(count)
   }
   return count === 1
       //% "Removed asset from favorites"
       ? qsTrId("notification.removedAssetFromFavorites")
       //% "Removed %1 assets from favorites"
       : qsTrId("notification.removedAssetsFromFavorites").arg(count)
}

function deletedNotification(count) {
   return count === 1
       //% "Deleted asset"
       ? qsTrId("notification.deletedAsset")
       //% "Deleted %1 assets"
       : qsTrId("notification.deletedAssets").arg(count)
}

function downloadingNotification(count) {
    return count === 1
        //% "Downloading asset"
        ? qsTrId("notification.downloadingAsset")
        //% "Downloading %1 assets"
        : qsTrId("notification.downloadingAssets").arg(count)
}

function deletingNotification(count) {
    return count === 1
        //% "Deleting asset"
        ? qsTrId("notification.deletingAsset")
        //% "Deleting %1 assets"
        : qsTrId("notification.deletingAssets").arg(count)
}

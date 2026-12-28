%bcond_with harbour

Name:       harbour-immich

Summary:    Immich client for Sailfish OS
Version:    0.10.0
Release:    1
Group:      Applications/Multimedia
License:    GPLv3
URL:        https://github.com/mezmerize/harbour-immich
Source0:    %{name}-%{version}.tar.bz2

Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   sailfishsecretsdaemon-secretsplugins-default
Requires:   qt5-qtmultimedia

BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(Qt5Network)
BuildRequires:  pkgconfig(Qt5Sql)
BuildRequires:  pkgconfig(Qt5Multimedia)
BuildRequires:  pkgconfig(Qt5DBus)
BuildRequires:  pkgconfig(sailfishsecrets)
%if %{without harbour}
BuildRequires:  pkgconfig(keepalive)
BuildRequires:  pkgconfig(nemonotifications-qt5)
%endif
BuildRequires:  desktop-file-utils

%description
A native Immich client for Sailfish OS that allows you to browse, view, and manage your photos stored on an Immich server.

%if 0%{?_chum}
Title: Immich
Type: desktop-application
DeveloperName: Zdeněk Vaník (mezmerize)
Categories:
 - AudioVideo
Custom:
  Repo: https://github.com/mezmerize/harbour-immich
PackageIcon: https://raw.githubusercontent.com/mezmerize/harbour-immich/main/icons/172x172/harbour-immich.png
Screenshots:
 - https://raw.githubusercontent.com/mezmerize/harbour-immich/main/screenshots/Timeline.png
 - https://raw.githubusercontent.com/mezmerize/harbour-immich/main/screenshots/Albums.png
 - https://raw.githubusercontent.com/mezmerize/harbour-immich/main/screenshots/Album_detail.png
 - https://raw.githubusercontent.com/mezmerize/harbour-immich/main/screenshots/Asset_detail.png
Links:
  Homepage: https://github.com/mezmerize/harbour-immich
  Bugtracker: https://github.com/mezmerize/harbour-immich/issues
  Help: https://github.com/mezmerize/harbour-immich/discussions
%endif

%prep
%setup -q -n %{name}-%{version}

%build

%if %{with harbour}
%qmake5 CONFIG+=harbour
%else
%qmake5
%endif

%make_build

%install
%qmake5_install

%if %{with harbour}
sed -i 's|Exec=harbour-immich %%u|Exec=harbour-immich|' %{buildroot}%{_datadir}/applications/%{name}.desktop
sed -i '/^MimeType=/d' %{buildroot}%{_datadir}/applications/%{name}.desktop
sed -i '/^X-Maemo-/d' %{buildroot}%{_datadir}/applications/%{name}.desktop
sed -i '/^X-DBusActivatable=/d' %{buildroot}%{_datadir}/applications/%{name}.desktop
sed -i '/^ExecDBus=/d' %{buildroot}%{_datadir}/applications/%{name}.desktop
%endif

desktop-file-install --delete-original       \
  --dir %{buildroot}%{_datadir}/applications             \
   %{buildroot}%{_datadir}/applications/*.desktop

%if %{without harbour}
mkdir -p %{buildroot}/usr/lib/systemd/user/post-user-session.target.wants
ln -s ../harbour-immich-backup.path %{buildroot}/usr/lib/systemd/user/post-user-session.target.wants/harbour-immich-backup.path

%post
systemctl-user daemon-reload || :
systemctl-user try-restart harbour-immich-backup.service || :

%preun
if [ $1 -eq 0 ]; then
    systemctl-user stop harbour-immich-backup.path harbour-immich-backup.service || :
fi
%endif

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
%if %{without harbour}
%{_datadir}/dbus-1/services/mezmerize.harbour-immich.service
/usr/lib/systemd/user/harbour-immich-backup.service
/usr/lib/systemd/user/harbour-immich-backup.path
/usr/lib/systemd/user/post-user-session.target.wants/harbour-immich-backup.path
%endif

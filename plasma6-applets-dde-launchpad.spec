%global debug_package %{nil}
%global skyler_version %(cat %{_sourcedir}/VERSION)

Name:           plasma6-applets-dde-launchpad
Version:        %{skyler_version}
Release:        1%{?dist}
Summary:        KDE Plasma 6 applet porting the Deepin DDE Launchpad

License:        GPL-3.0-only
URL:            https://github.com/SkyShadowHero/plasma-dde-launchpad
Source0:        https://github.com/SkyShadowHero/plasma-dde-launchpad/archive/refs/tags/%{skyler_version}.tar.gz

BuildArch:      x86_64

BuildRequires:  cmake
BuildRequires:  extra-cmake-modules
BuildRequires:  gcc-c++
BuildRequires:  cmake(Qt6Core)
BuildRequires:  cmake(Qt6Gui)
BuildRequires:  cmake(Qt6Qml)
BuildRequires:  cmake(Qt6Quick)
BuildRequires:  cmake(Qt6QuickControls2)
BuildRequires:  cmake(Qt6Svg)
BuildRequires:  cmake(Qt6DBus)
BuildRequires:  cmake(Qt6Concurrent)
BuildRequires:  cmake(KF6Config)
BuildRequires:  cmake(KF6I18n)
BuildRequires:  cmake(KF6Service)
BuildRequires:  cmake(KF6KIO)
BuildRequires:  cmake(KF6IconThemes)
BuildRequires:  cmake(KF6KCMUtils)
BuildRequires:  cmake(Plasma)
BuildRequires:  cmake(PlasmaQuick)
BuildRequires:  gettext

Requires:       plasma-workspace
Requires:       libplasma

%description
A KDE Plasma 6 plasmoid that ports the Deepin DDE Launchpad: a full-screen
and a windowed application launcher with category side bar, search, folders,
drag-and-drop arrangement, frequently-used and recently-installed views.

The applet is installed as org.kde.plasma.launchpad.skyler and named
"DDE Launchpad".

%prep
%autosetup -n plasma-dde-launchpad-%{version} -p1

%build
%cmake
%cmake_build

%install
%cmake_install

%find_lang plasma_applet_org.kde.plasma.launchpad.skyler || true

%files -f plasma_applet_org.kde.plasma.launchpad.skyler.lang
%doc README.md READMECN.md ATTRIBUTION.md
%{_libdir}/liblaunchpad-compat.so*
%{_libdir}/qt6/plugins/plasma/applets/org.kde.plasma.launchpad.skyler.so
%{_datadir}/plasma/plasmoids/org.kde.plasma.launchpad.skyler/

%changelog
* Fri Dec 25 2026 SkyShadowHero <a1233456333@163.com> - 0.0.1-1
- feat: initial release — Plasma 6 port of the Deepin DDE Launchpad

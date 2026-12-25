# Maintainer: SkyShadowHero <a1233456333@163.com>
pkgname=plasma6-applets-dde-launchpad
_pkgname=plasma-dde-launchpad
pkgver="$(<"${startdir}/VERSION")"
pkgrel=1
pkgdesc="KDE Plasma 6 applet porting the Deepin DDE Launchpad (fullscreen and windowed start menu)."
arch=('x86_64')
url="https://github.com/SkyShadowHero/plasma-dde-launchpad"
license=('GPL-3.0-only')
depends=(
    # plasma runtime: shell, applet container, libplasma
    'plasma-workspace'
    'libplasma'
    # KF6
    'kservice'
    'ki18n'
    'kconfig'
    'kiconthemes'
    'kio'
    'kcmutils'
    # QML-only dependencies of the applet
    'kirigami'
    'qt6-declarative'
    'qt6-svg'
    'qt6-base'
)
makedepends=(
    'cmake'
    'extra-cmake-modules'
)
source=(
    "${_pkgname}-${pkgver}.tar.gz::https://github.com/SkyShadowHero/plasma-dde-launchpad/archive/refs/tags/${pkgver}.tar.gz"
)
# The tag archive changes with every release; run `updpkgsums` once the
# ${pkgver} tag exists upstream to replace SKIP with the real checksum.
sha256sums=('SKIP')

# Do not emit a separate -debug package: releases ship only the applet package.
options=('!debug')

build() {
    cmake -B build -S "${_pkgname}-${pkgver}" \
        -DCMAKE_BUILD_TYPE=None \
        -DCMAKE_INSTALL_PREFIX=/usr
    cmake --build build
}

package() {
    DESTDIR="$pkgdir" cmake --install build
}

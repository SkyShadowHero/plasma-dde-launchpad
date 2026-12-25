cmake_minimum_required(VERSION 3.20)
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" SKYLER_VERSION)
project(SkylerPlasmaDdeLaunchpad VERSION ${SKYLER_VERSION})

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# ── KDE ECM ──────────────────────────────────────────
find_package(ECM REQUIRED CONFIG)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH} ${ECM_KDE_MODULE_DIR})

# KDE install dirs are auto-detected by ECM (KDEInstallDirs).
# Do not override them here; the distro multiarch path
# (e.g. x86_64-linux-gnu/qt6/plugins) is the correct default.

# Plasma macros set LIBRARY_OUTPUT_DIRECTORY based on CMAKE_LIBRARY_OUTPUT_DIRECTORY
if(NOT DEFINED CMAKE_LIBRARY_OUTPUT_DIRECTORY)
    set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR})
endif()

# ── Qt ───────────────────────────────────────────────
find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Svg DBus Concurrent LinguistTools)

# ── KF6 (separate packages for cleaner dependency management) ──
find_package(KF6 REQUIRED COMPONENTS I18n Service ConfigWidgets KCMUtils)
find_package(KF6Config REQUIRED)    # → KF6::ConfigGui
find_package(KF6KIO REQUIRED)       # → KF6::KIOCore KF6::KIOGui KF6::KIOFileWidgets
find_package(KF6IconThemes REQUIRED)
find_package(Plasma REQUIRED)       # → Plasma::Plasma (standalone, not under KF6)
find_package(PlasmaQuick REQUIRED)  # → Plasma::PlasmaQuick

# ── Build ────────────────────────────────────────────
add_subdirectory(launchpad-skyler)

# ── Install translations ────────────────────────────
install(
    DIRECTORY launchpad-skyler/po/
    DESTINATION "${CMAKE_INSTALL_PREFIX}/share/locale"
    FILES_MATCHING
    PATTERN "*.mo"
)

# ── Uninstall ────────────────────────────────────────
if(NOT TARGET uninstall)
    configure_file(
        "${CMAKE_CURRENT_SOURCE_DIR}/cmake_uninstall.cmake.in"
        "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake"
        @ONLY)
    add_custom_target(uninstall
        COMMAND ${CMAKE_COMMAND} -P ${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake)
endif()

# ── Debian package (CPack) ───────────────────────────
# The CPack settings below are inert for a normal build on non-Debian systems;
# they only take effect when `cpack -G DEB` is actually run. Required tools
# (file, dpkg-shlibdeps) are checked by tools/build-deb.sh, NOT here — putting
# a FATAL_ERROR here would break configure on Arch/Fedora, which have no dpkg.
set(CPACK_GENERATOR "DEB")
set(CPACK_PACKAGE_NAME "plasma6-applets-dde-launchpad")
set(CPACK_PACKAGE_VENDOR "SkyShadowHero")
set(CPACK_PACKAGE_CONTACT "SkyShadowHero <a1233456333@163.com>")
set(CPACK_PACKAGE_VERSION "${PROJECT_VERSION}")
set(CPACK_PACKAGE_HOMEPAGE_URL "https://github.com/SkyShadowHero/plasma-dde-launchpad")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY
    "KDE Plasma 6 applet porting the DDE Launchpad (fullscreen and windowed start menu)")
set(CPACK_DEBIAN_PACKAGE_SECTION "kde")
set(CPACK_DEBIAN_PACKAGE_PRIORITY "optional")
set(CPACK_DEBIAN_PACKAGE_HOMEPAGE "${CPACK_PACKAGE_HOMEPAGE_URL}")
set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
set(CPACK_DEBIAN_PACKAGE_DEPENDS "plasma-workspace")
include(CPack)

# ── Status ───────────────────────────────────────────
message(STATUS "")
message(STATUS "Plasma DDE Launchpad ${PROJECT_VERSION}")
message(STATUS "  Install prefix: ${CMAKE_INSTALL_PREFIX}")
message(STATUS "  Plugin ID:")
message(STATUS "    - org.kde.plasma.launchpad.skyler (DDE Launchpad)")
message(STATUS "")

add_definitions(-DTRANSLATION_DOMAIN=\"plasma_applet_org.kde.plasma.launchpad.skyler\")

# ── DTK compatibility QML module ─────────────────────
# Provides the small set of DTK-style primitives (DciIcon, SearchEdit,
# Palette, Menu, ToolButton, ...) backed by Plasma/Kirigami components so the
# ported upstream QML stays close to a 1:1 transcription.
set_source_files_properties(
    qml/compat/DTK.qml
    qml/compat/ApplicationHelper.qml
    qml/compat/ColorSelector.qml
    qml/compat/KdeAccent.qml
    PROPERTIES QT_QML_SINGLETON_TYPE TRUE
)
qt_add_qml_module(launchpad-compat
    URI launchpad.compat
    VERSION 1.0
    # Standard QML import path so Plasma's engine finds the module without
    # extra addImportPath(":/") calls: qrc:/qt/qml/launchpad/compat/qmldir
    RESOURCE_PREFIX /qt/qml
    NO_PLUGIN
    QML_FILES
        qml/compat/DTK.qml
        qml/compat/ApplicationHelper.qml
        qml/compat/ColorSelector.qml
        qml/compat/KdeAccent.qml
        qml/compat/Palette.qml
        qml/compat/DciIcon.qml
        qml/compat/SearchEdit.qml
        qml/compat/Menu.qml
        qml/compat/MenuGlassPrewarm.qml
        qml/compat/MenuItem.qml
        qml/compat/MenuSeparator.qml
        qml/compat/ToolButton.qml
        qml/compat/ActionButton.qml
        qml/compat/Button.qml
        qml/compat/WarningButton.qml
        qml/compat/ScrollBar.qml
        qml/compat/Win11ScrollBar.qml
        qml/compat/FastWheelHandler.qml
        qml/compat/ItemBackground.qml
        qml/compat/FocusBoxBorder.qml
        qml/compat/OutsideBoxBorder.qml
        qml/compat/IconLabel.qml
    RESOURCES
        qml/compat/shaders/glass_shadow.frag.qsb
        qml/compat/shaders/glass_stroke.frag.qsb
)
target_link_libraries(launchpad-compat PUBLIC
    Qt::Core Qt::Gui Qt::Qml Qt::Quick Qt::QuickControls2
    Plasma::Plasma
)

set_source_files_properties(qml/Helper.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

plasma_add_applet(org.kde.plasma.launchpad.skyler
RESOURCES
    main.xml
CPP_SOURCES
    src/launchercontroller.h
    src/launchercontroller.cpp
    src/desktopintegration.h
    src/desktopintegration.cpp
    src/debughelper.h
    src/debughelper.cpp
    src/inputeventitem.h
    src/inputeventitem.cpp
    src/models/appsmodel.h
    src/models/appsmodel.cpp
    src/models/itemarrangementproxymodel.h
    src/models/itemarrangementproxymodel.cpp
    src/models/proxymodels.h
    src/models/proxymodels.cpp
    src/utils/categoryutils.h
    src/utils/categoryutils.cpp
    src/utils/blurhash.hpp
    src/utils/blurhash.cpp
    src/quick/blurhashimageprovider.h
    src/quick/blurhashimageprovider.cpp
    src/quick/iconproviders.h
    src/quick/iconproviders.cpp
GENERATE_APPLET_CLASS
)

# Register QML sources with explicit PATH so subdirectory names are preserved
# in the resource aliases (upstream has same-named files in qml/ and qml/windowed/).
ecm_target_qml_sources(org.kde.plasma.launchpad.skyler
    PRIVATE
    SOURCES config.qml ConfigGeneral.qml main.qml
)
ecm_target_qml_sources(org.kde.plasma.launchpad.skyler
    PATH qml
    SOURCES
        qml/Helper.qml
)
ecm_target_qml_sources(org.kde.plasma.launchpad.skyler
    PATH qml
    PRIVATE
    SOURCES
        qml/FullscreenFrame.qml
        qml/AppItemMenu.qml
        qml/DummyAppItemMenu.qml
        qml/FolderGridViewPopup.qml
        qml/IconItemDelegate.qml
        qml/GridViewContainer.qml
        qml/DrawerFolder.qml
        qml/DebugBounding.qml
        qml/DebugDialog.qml
)
ecm_target_qml_sources(org.kde.plasma.launchpad.skyler
    PATH qml/windowed
    PRIVATE
    SOURCES
        qml/windowed/WindowedFrame.qml
        qml/windowed/SideBar.qml
        qml/windowed/BottomBar.qml
        qml/windowed/AppList.qml
        qml/windowed/AppListView.qml
        qml/windowed/FreeSortListView.qml
        qml/windowed/AlphabetCategoryPopup.qml
        qml/windowed/CategoryJumpPopup.qml
        qml/windowed/AnalysisView.qml
        qml/windowed/FrequentlyUsedView.qml
        qml/windowed/RecentlyOpenedView.qml
        qml/windowed/SearchResultView.qml
        qml/windowed/WindowedGridViewContainer.qml
        qml/windowed/WindowedIconItemDelegate.qml
        qml/windowed/WindowedItemBackground.qml
        qml/windowed/AppToolTip.qml
)

# Compile the bundled DDE icons directly into the plugin. Passing icons.qrc
# through `RESOURCES` above would only store the .qrc file as a raw QML module
# resource, leaving `:/icons/*.png` unavailable to the image provider.
file(GLOB LAUNCHPAD_ICON_FILES CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/icons/*.png")
qt_add_resources(org.kde.plasma.launchpad.skyler "launcher_icons"
    PREFIX "/icons"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}/icons"
    FILES ${LAUNCHPAD_ICON_FILES}
)

target_include_directories(org.kde.plasma.launchpad.skyler PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
    ${CMAKE_CURRENT_SOURCE_DIR}/src/models
    ${CMAKE_CURRENT_SOURCE_DIR}/src/utils
    ${CMAKE_CURRENT_SOURCE_DIR}/src/quick
    ${CMAKE_CURRENT_BINARY_DIR}
)

find_package(ICU COMPONENTS i18n uc QUIET)
if (ICU_FOUND)
    target_link_libraries(org.kde.plasma.launchpad.skyler PRIVATE ICU::i18n ICU::uc)
    target_compile_definitions(org.kde.plasma.launchpad.skyler PRIVATE HAVE_ICU=1)
endif()

target_link_libraries(org.kde.plasma.launchpad.skyler PRIVATE
    launchpad-compat
    Qt::Core
    Qt::Gui
    Qt::Qml
    Qt::Quick
    Qt::QuickControls2
    Qt::Svg
    Qt::DBus
    Qt::Concurrent
    KF6::ConfigGui
    KF6::I18n
    KF6::Service
    KF6::KIOCore
    KF6::KIOGui
    KF6::KIOFileWidgets
    KF6::IconThemes
    KF6::KCMUtils
    Plasma::Plasma
    Plasma::PlasmaQuick
)

# ── Plugin embedded metadata (no KPlugin.Id) ──────────
# Generated plugin source embeds "metadata.json" resolved relative to the
# build dir; the KPackage keeps KPlugin.Id in metadata.json, while the
# embedded variant must omit it or KPluginFactory warns about an explicit Id.
configure_file(plugin-metadata.json ${CMAKE_CURRENT_BINARY_DIR}/metadata.json COPYONLY)

# ── Runtime package installation ─────────────────────
# The applet .so links against liblaunchpad-compat.so (which also carries the
# compiled-in launchpad.compat QML types), so install it alongside the other
# KDE libraries and make sure the applet can locate it in custom prefixes too.
install(TARGETS launchpad-compat DESTINATION "${KDE_INSTALL_LIBDIR}")
# RPM's check-rpaths rejects any installed RUNPATH containing "$ORIGIN/..".
# Under /usr the compatibility library is already on the default library path,
# so only add the relative search path for custom (e.g. ~/.local) prefixes.
string(REGEX REPLACE "/$" "" _launchpad_install_prefix "${CMAKE_INSTALL_PREFIX}")
if(NOT _launchpad_install_prefix STREQUAL "/usr")
    set_target_properties(org.kde.plasma.launchpad.skyler PROPERTIES
        INSTALL_RPATH "\$ORIGIN/../../../..")
endif()

set(LAUNCHPAD_PACKAGE_DIR "${CMAKE_INSTALL_PREFIX}/share/plasma/plasmoids/org.kde.plasma.launchpad.skyler")
install(FILES metadata.json main.xml DESTINATION "${LAUNCHPAD_PACKAGE_DIR}")
install(DIRECTORY qml/ DESTINATION "${LAUNCHPAD_PACKAGE_DIR}/qml"
    FILES_MATCHING PATTERN "*.qml" PATTERN "*.js")
install(DIRECTORY icons/ DESTINATION "${LAUNCHPAD_PACKAGE_DIR}/icons"
    FILES_MATCHING PATTERN "*.png")

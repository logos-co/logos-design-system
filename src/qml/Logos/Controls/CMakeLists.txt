# STATIC qt_add_qml_module for Logos.Controls. See sibling Theme/ for the
# per-module CMakeLists rationale.
#
# IMPORTS Logos.Theme + Logos.Icons — several controls (LogosComboBox,
# LogosSearchBar, LogosPaginator, LogosTable, LogosWarningDialog,
# LogosCopyButton) import Logos.Icons; every control transitively depends
# on Logos.Theme's palette / typography singletons. Declaring both under
# IMPORTS lets qmlcachegen resolve their types at build time and AOT-compile
# the bindings; the target_link_libraries below ensures both plugin
# registrations end up in every binary that pulls in Controls.

# Used by the controls themselves; not part of the module's API.
set_source_files_properties(LongPressToolTips.qml PROPERTIES QT_QML_INTERNAL_TYPE TRUE)
set_source_files_properties(CardShadow.qml PROPERTIES QT_QML_INTERNAL_TYPE TRUE)
set_source_files_properties(BrowserTabRow.qml PROPERTIES QT_QML_INTERNAL_TYPE TRUE)
set_source_files_properties(TabScrollArrow.qml PROPERTIES QT_QML_INTERNAL_TYPE TRUE)
# LogosQrCode's encoder, imported by relative path; not a type of the module.
set_source_files_properties(qrcodegen.js PROPERTIES QT_QML_SKIP_QMLDIR_ENTRY TRUE)

qt_add_qml_module(logos_controls_qml
    URI Logos.Controls
    VERSION 1.0
    STATIC
    RESOURCE_PREFIX /qt/qml
    OUTPUT_TARGETS logos_controls_extra_targets
    IMPORTS Logos.Theme Logos.Icons
    SOURCES
        ItemSizing.h
        ItemSizing.cpp
    QML_FILES
        LogosListView.qml
        LogosAbstractButton.qml
        LogosButton.qml
        LogosIcon.qml
        LogosArtwork.qml
        LogosTile.qml
        LogosIconButton.qml
        LogosText.qml
        LogosSelectableText.qml
        LogosCopyButton.qml
        LogosCopyableText.qml
        LogosLink.qml
        LogosTextField.qml
        LogosTabButton.qml
        LogosTabBar.qml
        LogosBrowserTab.qml
        LogosBrowserTabBar.qml
        LogosCheckbox.qml
        LogosSearchBar.qml
        LogosComboBox.qml
        LogosPaginator.qml
        LogosTable.qml
        LogosTableColumn.qml
        LogosSpinner.qml
        LogosDotMatrix.qml
        LogosScrollBar.qml
        LogosTextArea.qml
        LogosSwitch.qml
        LogosProgressBar.qml
        LogosRadioButton.qml
        LogosSlider.qml
        LogosMenu.qml
        LogosMenuItem.qml
        LogosDialog.qml
        LogosWarningDialog.qml
        LogosToolBar.qml
        LogosToolButton.qml
        LogosFrame.qml
        LogosNotice.qml
        LogosStatCard.qml
        LogosInfoButton.qml
        LogosStage.qml
        LogosStageLane.qml
        LogosToast.qml
        LogosGroupBox.qml
        LogosSpinBox.qml
        LogosBadge.qml
        LogosScrollView.qml
        LogosToolTip.qml
        LongPressToolTips.qml
        CardShadow.qml
        BrowserTabRow.qml
        TabScrollArrow.qml
        LogosItemDelegate.qml
        LogosDrawer.qml
        LogosStackView.qml
        LogosMenuSeparator.qml
        LogosToolSeparator.qml
        LogosSearchToggle.qml
        LogosListRow.qml
        LogosButtonRow.qml
        LogosStateView.qml
        LogosSegmentedControl.qml
        LogosQrCode.qml
        qrcodegen.js
        LogosAccountItem.qml
        LogosSurface.qml
)

target_link_libraries(logos_controls_qml PRIVATE logos_theme_qml logos_icons_qml Qt6::Quick)

set(logos_controls_extra_targets ${logos_controls_extra_targets} PARENT_SCOPE)

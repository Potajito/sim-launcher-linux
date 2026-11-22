# UI Visual Consistency Rules

These rules govern UI development, styling, and Qt Quick layout practices in Sim Launcher.

## 1. Component Usage
- Never use unstyled standard controls (`QtQuick.Controls.Button`, `ComboBox`, `TabBar`, `TabButton`).
- Always use the custom components provided in `src/sim_launcher/qml/`:
  - `SimButton`: Unified button with `primary`, `secondary`, `danger`, and `outline` variants.
  - `SimComboBox`: Dark motorsport dropdown with styled indicator and popup list.
  - `SimTabBar` & `SimTabButton`: Dark styled tab container and tabs with active state highlights.
- Ensure `QQuickStyle.setStyle("Basic")` is initialized in `sim_launcher.ui` to prevent the host system from applying platform Qt Widgets / Fusion styles.

## 2. Text and Typography
- Never use emojis as leading prefixes for button or tab text (e.g. use "Setup Wizard", "Session", "Profiles", not "🧙 Setup Wizard" or "🚀 Session").
- Due to varying Linux fontconfig installations, emojis frequently render as invisible glyphs, missing boxes, or excessive whitespace.
- Labels must start directly with clean text, proper capitalization, and standard padding.

## 3. Layout Bounding and Sizing
- All views, navigation bars, and headers must fit within the minimum window bounds of 850×680 without horizontal or vertical truncation.
- Vector `Image` items inside `RowLayout` or `ColumnLayout` must specify `Layout.preferredWidth`, `Layout.preferredHeight`, and `sourceSize` to prevent intrinsic SVG dimensions (e.g. 256px) from distorting the layout.
- Horizontal scrolling rows (e.g., preset chips in `ScrollView`) must specify `implicitWidth: 0` and use `Row` rather than `RowLayout` to prevent children's implicit widths from propagating to parent layouts.
- Long descriptive text items must use `wrapMode: Text.WordWrap`, `Layout.fillWidth: true`, and `elide: Text.ElideRight` where appropriate.

## 4. App Branding and Icons
- The application icon is the SVG wheel with arrow located at:
  - `src/sim_launcher/qml/sim-launcher.svg`
  - `packaging/appimage/sim-launcher.svg`
- Keep both files synchronized whenever branding changes are made.

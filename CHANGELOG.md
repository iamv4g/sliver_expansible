## 0.3.0

- **Breaking:** migrate from the deprecated `package:flutter/material.dart` to
  the standalone [`material_ui`](https://pub.dev/packages/material_ui) package
  (`^1.4.0`).
- **Breaking:** minimum Flutter is now `3.47.0` and minimum Dart SDK is `3.13.0`
  (required by `material_ui`).
- `SliverExpansionTile` now resolves `Theme`/`ExpansionTileThemeData` from
  `package:material_ui`. Apps still using `package:flutter/material.dart` should
  migrate with `dart fix --apply --code=migrate_design_widgets`.

## 0.2.0

- Fix Gif demo url not show in pub.dev

## 0.1.0

- Initial release.
- Add `SliverExpansible` + `SliverExpansibleController` (expand/collapse a body sliver with animation).
- Add `SliverExpansionTile` (Material-style sliver expansion tile with optional pinned header and lazy children).

# Local changes to tom_d4rt_flutter 1.2.0

This directory is a copy of the `tom_d4rt_flutter` package, version 1.2.0
(https://github.com/al-the-bear/tom_d4rt). It is MIT-licensed: see `LICENSE`
(original work by Moustapha Kodjo Amadou, extended by Peter Nicolai Alexis
Kyaw). Only `lib/`, `pubspec.yaml` and `LICENSE` are kept here; the rest of the
package (tests, tools, docs, caches) is not needed to build Dart IDE.

It is vendored because it is **not** the package as published on pub.dev: the
generated bridge files were changed (below), and pub.dev cannot provide that.

## What differs from the published 1.2.0

Compared file by file with the original 1.2.0 bridge files (kept outside the
repository). Sizes are in bytes.

- Every one of the 18 files in `lib/src/bridges/*.b.dart` is different from the
  original, and each is roughly 15-25% larger. For example
  `widgets_bridges.b.dart` 7,262,375 -> 8,837,491 and
  `rendering_bridges.b.dart` 6,887,549 -> 8,394,473.
- `flutter_relaxers.b.dart` went from 70,372,262 bytes to **1,492 bytes**: it is
  a stub now, not the original file.
- No file was added and none was removed.

## Why

The reason was not written down when the change was made. From the notes of the
first build setup: the bridges of the published 1.2.0 referred to Flutter APIs
that the SDK in use did not have (`ScrollCacheExtent`, `ShapedInputBorder`,
`ThemeMode.isSystem`, `showRawDialog`, `CarouselView.infinite` and others). The
larger files suggest that the bridges were regenerated against the Flutter SDK
in use (3.44.7); that is an inference from the sizes, not a record.

## Known consequences

- The relaxers stub: the original file held a very large amount of generated
  code (70 MB). What it was needed for at run time was not checked. Preview UI
  works for the widgets tried on a phone.
- Release builds need `--no-tree-shake-icons` (the interpreter makes icons at
  run time, so unused icons cannot be removed from the font).
- Release builds are slow (15-25 minutes) because of the size of this code.

## Tested on a phone (27 November 2026)

Preview UI with this copy, on the test phone (script files PreviewTests T1-T7):

- Lists of widgets in every common way: literal lists, `map().toList()`,
  `List<Widget>` with `for` and `add`, collection `if` / `for`,
  `List.generate`, `GridView.count`, `ListView.builder`: all correct.
- Classes with a type argument: `DropdownButton<String>`,
  `ValueListenableBuilder<int>`, `FutureBuilder<String>`,
  `StreamBuilder<int>`, `PopupMenuButton<String>`, `SegmentedButton<String>`,
  typed list and map literals: all correct.
- Own `StatelessWidget` class, `TweenAnimationBuilder<double>`, gradient and
  shadow lists, `TextSpan` lists, switch / checkbox / slider / text field,
  a 1000-row `ListView.builder`: all correct.

So the relaxers stub did not break any of these.

State also works (28 November 2026, T8 and T9): a `StatefulWidget` with
`setState` (a counter and a switch) and a `StatefulBuilder` both react to taps.

The first Preview of each script takes noticeably longer than the second one
of the same script (lazy bridges are built when a class is first used): about
8-15 seconds in a debug build on the test phone (release was not measured yet).

## Upstream (checked 23 November 2026)

- pub.dev has `tom_d4rt_flutter` 1.12.0. It needs `tom_d4rt` ^1.279.0 and, from
  1.5.0 on, Flutter 3.47 or newer. This app is on Flutter 3.44.7 and
  `tom_d4rt` 1.229.0.
- From 1.9.1 the relaxers file was split into parts, but the total size stayed
  about the same (about 93 MB).
- The changelog of 1.12.0 lists many interpreter fixes (scopes in `async`
  functions, `await` in more places). Whether the two bugs found in this app
  (`async` + `return null` with `try/finally`, `async` + `on FormatException`)
  are fixed was not tested.

## How to drop this copy

After the first release, on a branch: upgrade Flutter to 3.47 or newer, depend
on `tom_d4rt` ^1.279.0 and `tom_d4rt_flutter` ^1.12.0 from pub.dev, delete
`third_party/tom_d4rt_flutter`, and compare Preview UI, running programs, the
release build time and the app size. If all is well, this directory is no
longer needed.

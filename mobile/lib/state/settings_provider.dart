/// Estado persistente de preferencias del usuario en RArchiver.
///
/// Usa `shared_preferences` para guardar el tema visual, modo de vista,
/// criterios de ordenamiento, visibilidad de archivos ocultos y formato
/// de compresión predeterminado.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:shared_preferences/shared_preferences.dart';

class AppSettingsState {
  const AppSettingsState({
    this.themeMode = ThemeMode.dark,
    this.viewMode = ViewMode.list,
    this.showHidden = false,
    this.foldersFirst = true,
    this.sortBy = rust.SortField.name,
    this.ascending = true,
    this.defaultFormat = rust.ArchiveFormat.zip,
    this.defaultCompressionLevel = 6,
    this.bookmarks = const [
      '/storage/emulated/0/Download',
      '/storage/emulated/0/Documents',
      '/storage/emulated/0/Pictures',
    ],
    this.showDebugMonitor = false,
    this.showSplashAnimation = true,
  });

  final ThemeMode themeMode;
  final ViewMode viewMode;
  final bool showHidden;
  final bool foldersFirst;
  final rust.SortField sortBy;
  final bool ascending;
  final rust.ArchiveFormat defaultFormat;
  final int defaultCompressionLevel;
  final List<String> bookmarks;
  final bool showDebugMonitor;
  final bool showSplashAnimation;

  rust.ListOptions get listOptions => rust.ListOptions(
        showHidden: showHidden,
        sortBy: sortBy,
        ascending: ascending,
        foldersFirst: foldersFirst,
      );

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    ViewMode? viewMode,
    bool? showHidden,
    bool? foldersFirst,
    rust.SortField? sortBy,
    bool? ascending,
    rust.ArchiveFormat? defaultFormat,
    int? defaultCompressionLevel,
    List<String>? bookmarks,
    bool? showDebugMonitor,
    bool? showSplashAnimation,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      viewMode: viewMode ?? this.viewMode,
      showHidden: showHidden ?? this.showHidden,
      foldersFirst: foldersFirst ?? this.foldersFirst,
      sortBy: sortBy ?? this.sortBy,
      ascending: ascending ?? this.ascending,
      defaultFormat: defaultFormat ?? this.defaultFormat,
      defaultCompressionLevel:
          defaultCompressionLevel ?? this.defaultCompressionLevel,
      bookmarks: bookmarks ?? this.bookmarks,
      showDebugMonitor: showDebugMonitor ?? this.showDebugMonitor,
      showSplashAnimation: showSplashAnimation ?? this.showSplashAnimation,
    );
  }
}

class SettingsNotifier extends Notifier<AppSettingsState> {
  static const _kTheme = 'theme_mode';
  static const _kView = 'view_mode';
  static const _kHidden = 'show_hidden';
  static const _kFoldersFirst = 'folders_first';
  static const _kFormat = 'default_format';
  static const _kLevel = 'default_level';
  static const _kBookmarks = 'bookmarks';
  static const _kDebugMonitor = 'show_debug_monitor';
  static const _kShowSplash = 'show_splash_animation';

  @override
  AppSettingsState build() {
    _hydrate();
    return const AppSettingsState();
  }

  Future<void> _hydrate() async {
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted) return;
    final themeIdx = prefs.getInt(_kTheme) ?? ThemeMode.dark.index;
    final viewIdx = prefs.getInt(_kView) ?? ViewMode.list.index;
    final formatIdx = prefs.getInt(_kFormat) ?? rust.ArchiveFormat.zip.index;

    final hydratedFormat = rust.ArchiveFormat
        .values[formatIdx.clamp(0, rust.ArchiveFormat.values.length - 1)];

    state = state.copyWith(
      themeMode: ThemeMode.values[themeIdx.clamp(0, ThemeMode.values.length - 1)],
      viewMode: ViewMode.values[viewIdx.clamp(0, ViewMode.values.length - 1)],
      showHidden: prefs.getBool(_kHidden) ?? false,
      foldersFirst: prefs.getBool(_kFoldersFirst) ?? true,
      defaultFormat: hydratedFormat == rust.ArchiveFormat.rar
          ? rust.ArchiveFormat.zip
          : hydratedFormat,
      defaultCompressionLevel: prefs.getInt(_kLevel) ?? 6,
      bookmarks: prefs.getStringList(_kBookmarks) ?? state.bookmarks,
      showDebugMonitor: prefs.getBool(_kDebugMonitor) ?? false,
      showSplashAnimation: prefs.getBool(_kShowSplash) ?? true,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kTheme, mode.index);
  }

  Future<void> toggleViewMode() async {
    final next = state.viewMode == ViewMode.list ? ViewMode.grid : ViewMode.list;
    state = state.copyWith(viewMode: next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kView, next.index);
  }

  Future<void> setShowHidden(bool value) async {
    state = state.copyWith(showHidden: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kHidden, value);
  }

  Future<void> setFoldersFirst(bool value) async {
    state = state.copyWith(foldersFirst: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kFoldersFirst, value);
  }

  void setSort(rust.SortField sortBy, bool ascending) {
    state = state.copyWith(sortBy: sortBy, ascending: ascending);
  }

  Future<void> setDefaultFormat(rust.ArchiveFormat format) async {
    final safeFormat =
        format == rust.ArchiveFormat.rar ? rust.ArchiveFormat.zip : format;
    state = state.copyWith(defaultFormat: safeFormat);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kFormat, safeFormat.index);
  }

  Future<void> setDefaultCompressionLevel(int level) async {
    final clamped = level.clamp(0, 9);
    state = state.copyWith(defaultCompressionLevel: clamped);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kLevel, clamped);
  }

  Future<void> toggleBookmark(String path) async {
    final current = List<String>.from(state.bookmarks);
    if (current.contains(path)) {
      current.remove(path);
    } else {
      current.add(path);
    }
    state = state.copyWith(bookmarks: current);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kBookmarks, current);
  }

  Future<void> setShowDebugMonitor(bool value) async {
    state = state.copyWith(showDebugMonitor: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDebugMonitor, value);
  }

  Future<void> setShowSplashAnimation(bool value) async {
    state = state.copyWith(showSplashAnimation: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kShowSplash, value);
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettingsState>(SettingsNotifier.new);

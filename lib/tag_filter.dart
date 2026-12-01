import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'portable_data.dart';

/// Per-source tag switches. A tag that is off hides preview items carrying it.
/// Searching the tag list never reads or writes this selection.
class TagFilter extends ChangeNotifier {
  TagFilter(this._file);

  final File _file;
  final _off = <String, Set<String>>{};
  var _disposed = false;

  static File preferenceFile() {
    final root =
        portableDataPath ??
        '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}userdata';
    return File('$root${Platform.pathSeparator}tag-filter.json');
  }

  Future<void> load() async {
    try {
      if (await _file.exists()) {
        final decoded = jsonDecode(await _file.readAsString());
        final sources = decoded is Map ? decoded['off'] : null;
        if (sources is Map) {
          for (final entry in sources.entries) {
            final tags = entry.value;
            if (tags is List) {
              _off['${entry.key}'] = tags.whereType<String>().toSet();
            }
          }
        }
      }
    } catch (_) {}
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  bool allows(String source, Drama drama) {
    final hidden = _off[source];
    if (hidden == null || hidden.isEmpty) return true;
    for (final tag in drama.tags) {
      if (hidden.contains(tag)) return false;
    }
    return true;
  }

  bool isOn(String source, String tag) => !(_off[source]?.contains(tag) ?? false);

  int closedCount(String source) => _off[source]?.length ?? 0;

  void setOn(String source, String tag, bool on) {
    final hidden = _off.putIfAbsent(source, () => {});
    final changed = on ? hidden.remove(tag) : hidden.add(tag);
    if (!changed) return;
    if (hidden.isEmpty) _off.remove(source);
    notifyListeners();
    unawaited(_save());
  }

  void selectAll(String source) {
    if (_off.remove(source) == null) return;
    notifyListeners();
    unawaited(_save());
  }

  void selectNone(String source, Iterable<String> tags) {
    _off[source] = {...tags};
    notifyListeners();
    unawaited(_save());
  }

  Future<void> _save() async {
    try {
      final body = {
        'off': {
          for (final entry in _off.entries)
            entry.key: (entry.value.toList()..sort()),
        },
      };
      await _file.parent.create(recursive: true);
      final temporary = File('${_file.path}.tmp');
      await temporary.writeAsString(jsonEncode(body));
      if (await _file.exists()) await _file.delete();
      await temporary.rename(_file.path);
    } catch (_) {}
  }
}

class SourceTags {
  const SourceTags(this.counts);

  final Map<String, int> counts;

  List<String> get names {
    final items = counts.keys.toList();
    items.sort((a, b) {
      final byCount = (counts[b] ?? 0).compareTo(counts[a] ?? 0);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
    return items;
  }

  SourceTags merge(Iterable<String> extra) {
    if (extra.isEmpty) return this;
    final counts = Map<String, int>.of(this.counts);
    for (final tag in extra) {
      final name = tag.trim();
      if (name.isEmpty) continue;
      counts.putIfAbsent(name, () => 0);
    }
    return SourceTags(counts);
  }

  static Future<SourceTags> load(String source) async {
    final root =
        portableDataPath ??
        '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}userdata';
    final file = File(
      '$root${Platform.pathSeparator}cache${Platform.pathSeparator}catalogs.json',
    );
    if (!await file.exists()) return const SourceTags({});
    try {
      final counts = await compute(_countTags, {
        'path': file.path,
        'source': source,
      });
      return SourceTags(counts);
    } catch (_) {
      return const SourceTags({});
    }
  }
}

Map<String, int> _countTags(Map<String, String> args) {
  final decoded = jsonDecode(File(args['path']!).readAsStringSync());
  final catalogs = decoded is Map ? decoded['catalogs'] : null;
  final counts = <String, int>{};
  if (catalogs is! Map) return counts;
  final source = args['source']!;
  for (final entry in catalogs.entries) {
    final key = '${entry.key}';
    if (key != source && !key.startsWith('$source|')) continue;
    final items = entry.value;
    if (items is! List) continue;
    for (final item in items) {
      if (item is! Map) continue;
      final tags = item['tags'];
      if (tags is! List) continue;
      for (final tag in tags) {
        if (tag is! String) continue;
        final name = tag.trim();
        if (name.isEmpty) continue;
        counts[name] = (counts[name] ?? 0) + 1;
      }
    }
  }
  return counts;
}

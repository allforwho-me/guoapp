final blockedLatin = RegExp(
  r'\b(loli|shota|cub|toddler|underage|minor|preteen|jailbait|schoolgirl|lolicon|shotacon)\b',
  caseSensitive: false,
);

final blockedChinese = RegExp('萝莉|正太|幼女|未成年|小学生|初中生|高中生|青春期|高三|高中|初中|小学');

bool comicBlocked(Iterable<String> parts) {
  for (final part in parts) {
    final text = part.trim();
    if (text.isEmpty) continue;
    if (blockedLatin.hasMatch(text) || blockedChinese.hasMatch(text)) {
      return true;
    }
  }
  return false;
}

/// Session title derivation — 1:1 port of upstream
/// `src/features/chat/utils/sessionTitleFromText.ts` (and the host fallback in
/// `host/plugins/chat-pipeline/src/summary.ts` fallbackSessionMetadata):
/// whitespace-normalize, strip leading/trailing ASCII + CJK punctuation,
/// take the first 20 chars; null when empty.
library;

const String _cjkPunctuation = '，。！？；：、“”‘’（）【】《》「」『』…—～·';

bool _isRemovable(String char) {
  final code = char.codeUnitAt(0);
  final isAsciiPunct = (code >= 0x21 && code <= 0x2F) ||
      (code >= 0x3A && code <= 0x40) ||
      (code >= 0x5B && code <= 0x60) ||
      (code >= 0x7B && code <= 0x7E);
  return isAsciiPunct || _cjkPunctuation.contains(char);
}

String? sessionTitleFromText(String? text) {
  final normalized =
      (text ?? '').split(RegExp(r'\s+')).where((s) => s.isNotEmpty).join(' ');
  final chars = normalized.split('');
  var start = 0;
  var end = chars.length;
  while (start < end && _isRemovable(chars[start])) {
    start++;
  }
  while (end > start && _isRemovable(chars[end - 1])) {
    end--;
  }
  final cleaned = chars.sublist(start, end);
  return cleaned.isNotEmpty ? cleaned.take(20).join('') : null;
}

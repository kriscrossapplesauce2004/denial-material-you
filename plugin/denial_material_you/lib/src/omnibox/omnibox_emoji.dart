/// Compressed Unicode 16 emoji, typographic symbols, NerdFont glyphs, and
/// LaTeX math catalog with skin-tone memory and fast lookup.
library;

import 'omnibox_fzy.dart';
import 'omnibox_models.dart';

/// Fitzpatrick skin-tone modifiers (`0 = none`, `1..5 = light..dark`).
const List<String> kEmojiSkinTones = <String>[
  '',
  '\u{1F3FB}',
  '\u{1F3FC}',
  '\u{1F3FD}',
  '\u{1F3FE}',
  '\u{1F3FF}',
];

/// Applies [skinToneIndex] (`0..5`) to [item] when it supports skin tones.
String applySkinTone(OmniboxEmojiItem item, int skinToneIndex) {
  if (!item.supportsSkinTone ||
      skinToneIndex <= 0 ||
      skinToneIndex >= kEmojiSkinTones.length) {
    return item.glyph;
  }
  return '${item.glyph}${kEmojiSkinTones[skinToneIndex]}';
}

/// Curated compact table of Unicode emojis, arrows/symbols, NerdFont icons,
/// and LaTeX math symbols (`\alpha`, `->`, `:sparkles:`).
const List<OmniboxEmojiItem> kOmniboxEmojiCatalog = <OmniboxEmojiItem>[
  // --- Unicode Emoji ---
  OmniboxEmojiItem(
    glyph: '✨',
    name: 'Sparkles',
    keywords: ['sparkles', 'magic', 'shine', 'stars'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':sparkles:',
  ),
  OmniboxEmojiItem(
    glyph: '🔥',
    name: 'Fire',
    keywords: ['fire', 'flame', 'hot', 'lit'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':fire:',
  ),
  OmniboxEmojiItem(
    glyph: '🚀',
    name: 'Rocket',
    keywords: ['rocket', 'launch', 'ship', 'fast'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':rocket:',
  ),
  OmniboxEmojiItem(
    glyph: '👍',
    name: 'Thumbs Up',
    keywords: ['thumbsup', 'yes', 'ok', 'approve', '+1'],
    category: OmniboxEmojiCategory.emoji,
    supportsSkinTone: true,
    shortcode: ':+1:',
  ),
  OmniboxEmojiItem(
    glyph: '👎',
    name: 'Thumbs Down',
    keywords: ['thumbsdown', 'no', '-1'],
    category: OmniboxEmojiCategory.emoji,
    supportsSkinTone: true,
    shortcode: ':-1:',
  ),
  OmniboxEmojiItem(
    glyph: '👋',
    name: 'Waving Hand',
    keywords: ['wave', 'hello', 'hi', 'bye'],
    category: OmniboxEmojiCategory.emoji,
    supportsSkinTone: true,
    shortcode: ':wave:',
  ),
  OmniboxEmojiItem(
    glyph: '🙌',
    name: 'Raising Hands',
    keywords: ['celebrate', 'hooray', 'hands'],
    category: OmniboxEmojiCategory.emoji,
    supportsSkinTone: true,
    shortcode: ':raised_hands:',
  ),
  OmniboxEmojiItem(
    glyph: '👏',
    name: 'Clapping Hands',
    keywords: ['clap', 'applause', 'bravo'],
    category: OmniboxEmojiCategory.emoji,
    supportsSkinTone: true,
    shortcode: ':clap:',
  ),
  OmniboxEmojiItem(
    glyph: '🙏',
    name: 'Folded Hands',
    keywords: ['pray', 'thanks', 'please'],
    category: OmniboxEmojiCategory.emoji,
    supportsSkinTone: true,
    shortcode: ':pray:',
  ),
  OmniboxEmojiItem(
    glyph: '🎉',
    name: 'Party Popper',
    keywords: ['tada', 'party', 'celebration'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':tada:',
  ),
  OmniboxEmojiItem(
    glyph: '❤️',
    name: 'Red Heart',
    keywords: ['heart', 'love', 'red'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':heart:',
  ),
  OmniboxEmojiItem(
    glyph: '💜',
    name: 'Purple Heart',
    keywords: ['purple', 'heart', 'love'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':purple_heart:',
  ),
  OmniboxEmojiItem(
    glyph: '😊',
    name: 'Smiling Face',
    keywords: ['smile', 'happy', 'blush'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':blush:',
  ),
  OmniboxEmojiItem(
    glyph: '😂',
    name: 'Tears of Joy',
    keywords: ['joy', 'laugh', 'lol'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':joy:',
  ),
  OmniboxEmojiItem(
    glyph: '🤔',
    name: 'Thinking Face',
    keywords: ['think', 'hmm', 'ponder'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':thinking:',
  ),
  OmniboxEmojiItem(
    glyph: '😎',
    name: 'Sunglasses',
    keywords: ['cool', 'sunglasses'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':sunglasses:',
  ),
  OmniboxEmojiItem(
    glyph: '🥳',
    name: 'Partying Face',
    keywords: ['party', 'birthday', 'celebrate'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':partying_face:',
  ),
  OmniboxEmojiItem(
    glyph: '🤯',
    name: 'Exploding Head',
    keywords: ['mindblown', 'wow', 'shock'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':exploding_head:',
  ),
  OmniboxEmojiItem(
    glyph: '✅',
    name: 'Check Mark',
    keywords: ['check', 'done', 'pass', 'green'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':white_check_mark:',
  ),
  OmniboxEmojiItem(
    glyph: '❌',
    name: 'Cross Mark',
    keywords: ['cross', 'fail', 'error', 'x'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':x:',
  ),
  OmniboxEmojiItem(
    glyph: '⚠️',
    name: 'Warning',
    keywords: ['warning', 'alert', 'caution'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':warning:',
  ),
  OmniboxEmojiItem(
    glyph: '💡',
    name: 'Light Bulb',
    keywords: ['idea', 'bulb', 'tip'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':bulb:',
  ),
  OmniboxEmojiItem(
    glyph: '🐛',
    name: 'Bug',
    keywords: ['bug', 'insect', 'debug'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':bug:',
  ),
  OmniboxEmojiItem(
    glyph: '🔧',
    name: 'Wrench',
    keywords: ['wrench', 'fix', 'tool', 'config'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':wrench:',
  ),
  OmniboxEmojiItem(
    glyph: '⚡',
    name: 'High Voltage',
    keywords: ['zap', 'fast', 'lightning', 'bolt'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':zap:',
  ),
  OmniboxEmojiItem(
    glyph: '📌',
    name: 'Pushpin',
    keywords: ['pin', 'pushpin'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':pushpin:',
  ),
  OmniboxEmojiItem(
    glyph: '🔒',
    name: 'Locked',
    keywords: ['lock', 'secure', 'private'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':lock:',
  ),
  OmniboxEmojiItem(
    glyph: '🎨',
    name: 'Artist Palette',
    keywords: ['art', 'palette', 'color', 'theme'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':art:',
  ),
  OmniboxEmojiItem(
    glyph: '🎵',
    name: 'Musical Note',
    keywords: ['music', 'note', 'audio'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':musical_note:',
  ),
  OmniboxEmojiItem(
    glyph: '🌙',
    name: 'Crescent Moon',
    keywords: ['moon', 'night', 'dark'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':crescent_moon:',
  ),
  OmniboxEmojiItem(
    glyph: '☀️',
    name: 'Sun',
    keywords: ['sun', 'light', 'bright'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':sunny:',
  ),
  OmniboxEmojiItem(
    glyph: '🌊',
    name: 'Water Wave',
    keywords: ['wave', 'liquid', 'ocean', 'water'],
    category: OmniboxEmojiCategory.emoji,
    shortcode: ':ocean:',
  ),
  // --- Typographic Symbols ---
  OmniboxEmojiItem(
    glyph: '→',
    name: 'Right Arrow',
    keywords: ['->', 'arrow', 'right', r'\to', r'\rightarrow'],
    category: OmniboxEmojiCategory.symbol,
    shortcode: '->',
  ),
  OmniboxEmojiItem(
    glyph: '←',
    name: 'Left Arrow',
    keywords: ['<-', 'arrow', 'left', r'\leftarrow'],
    category: OmniboxEmojiCategory.symbol,
    shortcode: '<-',
  ),
  OmniboxEmojiItem(
    glyph: '↔',
    name: 'Left Right Arrow',
    keywords: ['<->', 'arrow', 'both', r'\leftrightarrow'],
    category: OmniboxEmojiCategory.symbol,
    shortcode: '<->',
  ),
  OmniboxEmojiItem(
    glyph: '⇒',
    name: 'Implies',
    keywords: ['=>', 'implies', r'\Rightarrow'],
    category: OmniboxEmojiCategory.symbol,
    shortcode: '=>',
  ),
  OmniboxEmojiItem(
    glyph: '—',
    name: 'Em Dash',
    keywords: ['---', 'emdash', 'dash'],
    category: OmniboxEmojiCategory.symbol,
    shortcode: '---',
  ),
  OmniboxEmojiItem(
    glyph: '·',
    name: 'Middle Dot',
    keywords: ['dot', 'middot', 'bullet', r'\cdot'],
    category: OmniboxEmojiCategory.symbol,
    shortcode: ':middot:',
  ),
  OmniboxEmojiItem(
    glyph: '…',
    name: 'Ellipsis',
    keywords: ['...', 'ellipsis', 'dots'],
    category: OmniboxEmojiCategory.symbol,
    shortcode: '...',
  ),
  OmniboxEmojiItem(
    glyph: '°',
    name: 'Degree',
    keywords: ['deg', 'degree', 'temp'],
    category: OmniboxEmojiCategory.symbol,
    shortcode: ':deg:',
  ),
  // --- LaTeX Math ---
  OmniboxEmojiItem(
    glyph: 'α',
    name: 'Alpha',
    keywords: [r'\alpha', 'alpha', 'greek'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\alpha',
  ),
  OmniboxEmojiItem(
    glyph: 'β',
    name: 'Beta',
    keywords: [r'\beta', 'beta', 'greek'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\beta',
  ),
  OmniboxEmojiItem(
    glyph: 'γ',
    name: 'Gamma',
    keywords: [r'\gamma', 'gamma', 'greek'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\gamma',
  ),
  OmniboxEmojiItem(
    glyph: 'δ',
    name: 'Delta',
    keywords: [r'\delta', 'delta', 'greek'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\delta',
  ),
  OmniboxEmojiItem(
    glyph: 'ζ',
    name: 'Zeta',
    keywords: [r'\zeta', 'zeta', 'damping', 'greek'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\zeta',
  ),
  OmniboxEmojiItem(
    glyph: 'λ',
    name: 'Lambda',
    keywords: [r'\lambda', 'lambda', 'greek'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\lambda',
  ),
  OmniboxEmojiItem(
    glyph: 'π',
    name: 'Pi',
    keywords: [r'\pi', 'pi', 'greek'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\pi',
  ),
  OmniboxEmojiItem(
    glyph: 'σ',
    name: 'Sigma',
    keywords: [r'\sigma', 'sigma', 'greek'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\sigma',
  ),
  OmniboxEmojiItem(
    glyph: 'ω',
    name: 'Omega',
    keywords: [r'\omega', 'omega', 'greek'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\omega',
  ),
  OmniboxEmojiItem(
    glyph: '∑',
    name: 'Summation',
    keywords: [r'\sum', 'sum', 'sigma', 'math'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\sum',
  ),
  OmniboxEmojiItem(
    glyph: '∞',
    name: 'Infinity',
    keywords: [r'\infty', 'infinity', 'inf', 'math'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\infty',
  ),
  OmniboxEmojiItem(
    glyph: '≈',
    name: 'Almost Equal',
    keywords: [r'\approx', 'approx', 'about', 'math'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\approx',
  ),
  OmniboxEmojiItem(
    glyph: '≠',
    name: 'Not Equal',
    keywords: [r'\neq', '!=', 'notequal', 'math'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\neq',
  ),
  OmniboxEmojiItem(
    glyph: '≤',
    name: 'Less Than or Equal',
    keywords: [r'\leq', '<=', 'le', 'math'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\leq',
  ),
  OmniboxEmojiItem(
    glyph: '≥',
    name: 'Greater Than or Equal',
    keywords: [r'\geq', '>=', 'ge', 'math'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\geq',
  ),
  OmniboxEmojiItem(
    glyph: '×',
    name: 'Multiplication',
    keywords: [r'\times', 'times', 'multiply', 'math'],
    category: OmniboxEmojiCategory.latex,
    shortcode: r'\times',
  ),
  // --- NerdFont Glyphs ---
  OmniboxEmojiItem(
    glyph: '\u{E725}',
    name: 'NerdFont Git Branch',
    keywords: ['git', 'branch', 'nf', 'nerdfont'],
    category: OmniboxEmojiCategory.nerdfont,
    shortcode: 'nf-dev-git_branch',
  ),
  OmniboxEmojiItem(
    glyph: '\u{F120}',
    name: 'NerdFont Terminal',
    keywords: ['terminal', 'shell', 'nf', 'nerdfont'],
    category: OmniboxEmojiCategory.nerdfont,
    shortcode: 'nf-fa-terminal',
  ),
  OmniboxEmojiItem(
    glyph: '\u{F07B}',
    name: 'NerdFont Folder',
    keywords: ['folder', 'dir', 'nf', 'nerdfont'],
    category: OmniboxEmojiCategory.nerdfont,
    shortcode: 'nf-fa-folder',
  ),
  OmniboxEmojiItem(
    glyph: '\u{F15B}',
    name: 'NerdFont File',
    keywords: ['file', 'doc', 'nf', 'nerdfont'],
    category: OmniboxEmojiCategory.nerdfont,
    shortcode: 'nf-fa-file',
  ),
  OmniboxEmojiItem(
    glyph: '\u{F31B}',
    name: 'NerdFont Linux',
    keywords: ['linux', 'tux', 'nf', 'nerdfont'],
    category: OmniboxEmojiCategory.nerdfont,
    shortcode: 'nf-linux-tux',
  ),
  OmniboxEmojiItem(
    glyph: '\u{E7A8}',
    name: 'NerdFont Rust',
    keywords: ['rust', 'cargo', 'nf', 'nerdfont'],
    category: OmniboxEmojiCategory.nerdfont,
    shortcode: 'nf-dev-rust',
  ),
  OmniboxEmojiItem(
    glyph: '\u{E798}',
    name: 'NerdFont Dart',
    keywords: ['dart', 'flutter', 'nf', 'nerdfont'],
    category: OmniboxEmojiCategory.nerdfont,
    shortcode: 'nf-dev-dart',
  ),
  OmniboxEmojiItem(
    glyph: '\u{F013}',
    name: 'NerdFont Gear',
    keywords: ['gear', 'settings', 'config', 'nf', 'nerdfont'],
    category: OmniboxEmojiCategory.nerdfont,
    shortcode: 'nf-fa-cog',
  ),
];

/// Searches [kOmniboxEmojiCatalog] by name, shortcode, or keywords.
List<OmniboxEmojiItem> searchOmniboxEmojis(
  String query, {
  List<String> recentGlyphs = const <String>[],
  int limit = 64,
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) {
    if (recentGlyphs.isEmpty) {
      return kOmniboxEmojiCatalog.take(limit).toList();
    }
    final byGlyph = <String, OmniboxEmojiItem>{
      for (final e in kOmniboxEmojiCatalog) e.glyph: e,
    };
    final out = <OmniboxEmojiItem>[];
    final seen = <String>{};
    for (final g in recentGlyphs) {
      final item = byGlyph[g];
      if (item != null && seen.add(g)) out.add(item);
    }
    for (final e in kOmniboxEmojiCatalog) {
      if (seen.add(e.glyph)) out.add(e);
      if (out.length >= limit) break;
    }
    return out;
  }

  final scored = <(OmniboxEmojiItem, double)>[];
  for (final item in kOmniboxEmojiCatalog) {
    var best = double.negativeInfinity;
    if (item.shortcode != null && item.shortcode!.toLowerCase() == q) {
      best = 200.0;
    }
    final nameScore = fzyScore(q, item.name);
    if (nameScore > best) best = nameScore;
    if (item.shortcode != null) {
      final scScore = fzyScore(q, item.shortcode!);
      if (scScore > best) best = scScore;
    }
    for (final kw in item.keywords) {
      if (kw.toLowerCase() == q) {
        best = 180.0;
        break;
      }
      final ks = fzyScore(q, kw);
      if (ks > best) best = ks;
    }
    if (best.isFinite) {
      scored.add((item, best));
    }
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2));
  return <OmniboxEmojiItem>[for (final s in scored.take(limit)) s.$1];
}

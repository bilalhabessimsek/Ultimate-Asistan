/// Kullanıcının girdiği GitHub API/proxy adresini kullanılabilir bir istek
/// adresine dönüştüren yardımcılar.
///
/// Desteklenen girişler:
/// - Boş bırakılırsa: `https://api.github.com/users/<kullanıcı>/repos`
/// - Yalnızca taban adres: `https://proxy.example.com`
///   → `https://proxy.example.com/users/<kullanıcı>/repos`
/// - `{username}` / `:username` içeren tam uç nokta:
///   `https://proxy.example.com/repos?username={username}`
///   → adres olduğu gibi çağrılır, yalnızca yer tutucu doldurulur.
/// - Kullanıcı adı içermeyen hazır uç nokta:
///   `https://proxy.example.com/api/projeler` → olduğu gibi çağrılır;
///   bu durumda GitHub kullanıcı adı boş bırakılabilir.
///
/// Özel API'ye GitHub'a özgü `per_page` / `sort` / `type` parametreleri
/// eklenmez; böylece sistem gerçekten kullanıcının girdiği adrese göre çalışır.
library;

import 'dart:convert';

final RegExp _userPlaceholder = RegExp(
  r'\{(username|user)\}|:(username|user)\b',
  caseSensitive: false,
);

final RegExp _trailingSlashes = RegExp(r'/+$');

/// GitHub repo listesini çekmek için istek adresini oluşturur.
///
/// [apiUrl] boşsa varsayılan GitHub API'si kullanılır ve [username] zorunludur.
/// [apiUrl] doluysa adres olduğu gibi korunur; yalnızca `{username}` benzeri
/// yer tutucular doldurulur. Taban adres verilirse GitHub uyumlu
/// `/users/<kullanıcı>/repos` yolu eklenir.
Uri buildGithubReposUri({
  required String apiUrl,
  required String username,
}) {
  final user = username.trim();
  final input = apiUrl.trim();
  final usesDefaultApi = input.isEmpty;

  if (usesDefaultApi && user.isEmpty) {
    throw const FormatException('GitHub kullanıcı adı boş olamaz.');
  }

  var raw = usesDefaultApi ? 'https://api.github.com' : input;
  if (!raw.toLowerCase().startsWith('http://') &&
      !raw.toLowerCase().startsWith('https://')) {
    raw = 'https://$raw';
  }

  final hasPlaceholder = _userPlaceholder.hasMatch(raw);
  if (hasPlaceholder && user.isEmpty) {
    throw const FormatException(
      'API adresinde {username} yer tutucusu var; GitHub kullanıcı adını da yaz.',
    );
  }

  final encodedUser = Uri.encodeComponent(user);
  raw = raw.replaceAllMapped(_userPlaceholder, (_) => encodedUser);

  final parsed = Uri.tryParse(raw);
  if (parsed == null || parsed.host.isEmpty) {
    throw const FormatException(
      'Geçerli bir API adresi gir (örn. https://proxy.example.com).',
    );
  }

  final query = <String, String>{...parsed.queryParameters};
  final normalizedQueryKeys = query.keys.map((key) => key.toLowerCase());
  final hasUserQuery = normalizedQueryKeys.any(
    (key) => key == 'username' || key == 'user' || key == 'login',
  );

  var path = parsed.path;
  final lowerPath = path.toLowerCase();
  final isGithubHost = parsed.host.toLowerCase() == 'api.github.com';
  final looksLikeGithubReposEndpoint =
      lowerPath.endsWith('/repos') || lowerPath.contains('/repos/');
  final hasUserInPath = lowerPath.contains('/users/') ||
      (encodedUser.isNotEmpty && path.contains(encodedUser)) ||
      (user.isNotEmpty && path.contains(user));

  final trimmedPath = path.replaceFirst(_trailingSlashes, '');
  final isBaseUrl = trimmedPath.isEmpty || trimmedPath == '/';

  if (usesDefaultApi) {
    path = '/users/$encodedUser/repos';
    query.putIfAbsent('per_page', () => '100');
  } else if (isBaseUrl) {
    // Yalnızca taban adres verildi: GitHub uyumlu yolu biz kuruyoruz.
    if (user.isEmpty) {
      throw const FormatException(
        'API taban adresi kullanılıyor; GitHub kullanıcı adını da yaz.',
      );
    }
    path = '/users/$encodedUser/repos';
    query.putIfAbsent('per_page', () => '100');
  } else {
    // Tam uç nokta: kullanıcının yazdığı adresi bozmadan kullan.
    path = trimmedPath;
    if (looksLikeGithubReposEndpoint &&
        !hasUserInPath &&
        !hasUserQuery &&
        user.isNotEmpty) {
      // GitHub biçimli `/repos` uç noktaları kullanıcı adını sorgudan
      // bekleyebilir. Başka bir parametre eklenmez.
      query['username'] = user;
    }
  }

  if (isGithubHost) {
    query.putIfAbsent('per_page', () => '100');
    query.putIfAbsent('sort', () => 'updated');
    query.putIfAbsent('type', () => 'owner');
  }

  if (query.isEmpty) {
    return Uri(
      scheme: parsed.scheme,
      userInfo: parsed.userInfo.isEmpty ? null : parsed.userInfo,
      host: parsed.host,
      port: parsed.hasPort ? parsed.port : null,
      path: path,
      fragment: parsed.hasFragment ? parsed.fragment : null,
    );
  }
  return parsed.replace(path: path, queryParameters: query);
}

/// GitHub veya bir proxy'nin döndürdüğü JSON içinden repo listesini çıkarır.
///
/// Doğrudan dizi, `{repos: [...]}`, `{data: [...]}`, `{items: [...]}`,
/// `{result: {projects: [...]}}` gibi yaygın sarmalayıcıları destekler.
List<Map<String, dynamic>> extractGithubRepoItems(dynamic payload) {
  dynamic current = payload;

  for (var depth = 0; depth < 5; depth++) {
    if (current is List) {
      return current
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    if (current is! Map) return [];

    final map = Map<String, dynamic>.from(current);
    const preferredKeys = [
      'repos',
      'repositories',
      'projects',
      'items',
      'results',
      'result',
      'data',
      'payload',
    ];

    var moved = false;
    for (final key in preferredKeys) {
      final value = map[key];
      if (value is List) {
        return value
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
      if (value is Map) {
        current = value;
        moved = true;
        break;
      }
    }
    if (moved) continue;

    // Bilinmeyen bir sarmalayıcıysa ilk nesne listesini dene.
    for (final value in map.values) {
      if (value is List) {
        return value
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    }
    return [];
  }

  return [];
}

const Set<String> _secretQueryKeys = {
  'token',
  'key',
  'apikey',
  'api_key',
  'access_token',
  'refresh_token',
  'secret',
  'client_secret',
  'auth',
  'authorization',
  'password',
  'pwd',
  'pass',
  'signature',
  'sig',
};

bool _isSecretQueryKey(String key) =>
    _secretQueryKeys.contains(key.toLowerCase());

String _decodedKey(String raw) {
  try {
    return Uri.decodeComponent(raw).toLowerCase();
  } catch (_) {
    return raw.toLowerCase();
  }
}

int _authorityEnd(String url, int start) {
  var end = url.length;
  for (final char in ['/', '?', '#']) {
    final index = url.indexOf(char, start);
    if (index >= 0 && index < end) end = index;
  }
  return end;
}

String _stripUserInfo(String url) {
  final scheme = url.indexOf('://');
  if (scheme < 0) return url;
  final start = scheme + 3;
  final at = url.indexOf('@', start);
  final end = _authorityEnd(url, start);
  if (at < 0 || at >= end) return url;
  return url.substring(0, start) + url.substring(at + 1);
}

String? _rawUserInfo(String url) {
  final scheme = url.indexOf('://');
  if (scheme < 0) return null;
  final start = scheme + 3;
  final at = url.indexOf('@', start);
  final end = _authorityEnd(url, start);
  if (at < 0 || at >= end) return null;
  return url.substring(start, at);
}

({String raw, String key}) _queryPair(String segment) {
  final equals = segment.indexOf('=');
  return equals < 0
      ? (raw: segment, key: segment)
      : (raw: segment, key: segment.substring(0, equals));
}

List<({String raw, String key})> _queryPairs(String url) {
  final question = url.indexOf('?');
  if (question < 0) return const [];
  var end = url.indexOf('#', question);
  if (end < 0) end = url.length;
  return url
      .substring(question + 1, end)
      .split('&')
      .where((segment) => segment.isNotEmpty)
      .map(_queryPair)
      .toList();
}

String _replaceQuery(String url, Iterable<String> kept) {
  final question = url.indexOf('?');
  if (question < 0) return url;
  var end = url.indexOf('#', question);
  if (end < 0) end = url.length;
  final rest = kept.join('&');
  if (rest.isEmpty) return '${url.substring(0, question)}${url.substring(end)}';
  return '${url.substring(0, question + 1)}$rest${url.substring(end)}';
}

/// API adresindeki gizli parçaları (userinfo, `token`/`key`) ayırır.
///
/// Sorgu değerleri ham (form-decode edilmemiş) olarak saklanır: `+` gibi
/// baytlar korunur, yinelenen anahtarların hiçbiri kaybolmaz. Bozuk adresler
/// de aynı şekilde temizlenir; hiçbir sır [cleanUrl] içinde kalmaz.
({String cleanUrl, String secret}) splitApiSecret(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return (cleanUrl: trimmed, secret: '');

  final secret = <String, dynamic>{};
  var clean = trimmed;

  final userInfo = _rawUserInfo(trimmed);
  if (userInfo != null && userInfo.isNotEmpty) {
    secret['userInfo'] = userInfo;
    clean = _stripUserInfo(clean);
  }

  final sensitive = <String, List<String>>{};
  final kept = <String>[];
  for (final pair in _queryPairs(trimmed)) {
    if (_isSecretQueryKey(_decodedKey(pair.key))) {
      sensitive.putIfAbsent(pair.key, () => <String>[]).add(pair.raw);
    } else {
      kept.add(pair.raw);
    }
  }
  if (sensitive.isNotEmpty) {
    secret['query'] = sensitive;
    clean = _replaceQuery(clean, kept);
  }

  if (secret.isEmpty) return (cleanUrl: trimmed, secret: '');
  return (cleanUrl: clean, secret: jsonEncode(secret));
}

/// Temiz adrese sırrı yalnızca bellek içinde geri ekler; hiçbir yere yazmaz.
String attachApiSecret(String cleanUrl, String secret) {
  if (secret.isEmpty) return cleanUrl;

  Map<String, dynamic> decoded;
  try {
    decoded = jsonDecode(secret) as Map<String, dynamic>;
  } catch (_) {
    return cleanUrl;
  }

  var url = cleanUrl;
  final userInfo = decoded['userInfo']?.toString();
  if (userInfo != null && userInfo.isNotEmpty) {
    final scheme = url.indexOf('://');
    if (scheme >= 0) {
      final start = scheme + 3;
      final end = _authorityEnd(url, start);
      final existing = url.indexOf('@', start);
      if (existing < 0 || existing >= end) {
        url = '${url.substring(0, start)}$userInfo@${url.substring(start)}';
      }
    }
  }

  final rawQuery = decoded['query'];
  if (rawQuery is Map && rawQuery.isNotEmpty) {
    final pairs = <String>[];
    rawQuery.forEach((_, value) {
      if (value is List) {
        pairs.addAll(value.map((item) => item.toString()));
      } else if (value != null) {
        pairs.add(value.toString());
      }
    });
    if (pairs.isNotEmpty) {
      final hash = url.indexOf('#');
      final before = hash < 0 ? url : url.substring(0, hash);
      final fragment = hash < 0 ? '' : url.substring(hash);
      final separator = before.contains('?') ? '&' : '?';
      url = '$before$separator${pairs.join('&')}$fragment';
    }
  }
  return url;
}

/// Hata metnine gömülü istek adresindeki kullanıcı bilgisi ve sırrı siler.
String sanitizeApiErrorText(String text) => text.replaceAllMapped(
      RegExp(r'https?://[^\s,;)\]]+'),
      (match) => splitApiSecret(match.group(0)!).cleanUrl,
    );

/// Proxy'nin hata gövdesinden okunabilir bir mesaj çıkarır.
String githubApiErrorMessage(dynamic payload) {
  if (payload is Map) {
    for (final key in ['error', 'message', 'detail', 'error_description']) {
      final value = payload[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is Map) {
        final nested = githubApiErrorMessage(value);
        if (nested.isNotEmpty) return nested;
      }
    }
  }
  return '';
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ultimate_mobile/utils/github_api.dart';

void main() {
  group('GitHub repo istek adresi', () {
    test('API boşken varsayılan GitHub adresi kurulur', () {
      final uri = buildGithubReposUri(apiUrl: '', username: 'bilal');

      expect(uri.host, 'api.github.com');
      expect(uri.path, '/users/bilal/repos');
      expect(uri.queryParameters['per_page'], '100');
      expect(uri.queryParameters['sort'], 'updated');
      expect(uri.queryParameters['type'], 'owner');
    });

    test('yalnızca taban adres verilirse GitHub yolu eklenir', () {
      final uri = buildGithubReposUri(
        apiUrl: 'https://proxy.example.com/',
        username: 'bilal',
      );

      expect(uri.host, 'proxy.example.com');
      expect(uri.path, '/users/bilal/repos');
      expect(uri.queryParameters['per_page'], '100');
      expect(uri.queryParameters.containsKey('sort'), isFalse);
      expect(uri.queryParameters.containsKey('type'), isFalse);
    });

    test('tam uç nokta olduğu gibi kullanılır ve yer tutucu doldurulur', () {
      final uri = buildGithubReposUri(
        apiUrl: 'https://proxy.example.com/api/repos?username={username}',
        username: 'bilal',
      );

      expect(uri.path, '/api/repos');
      expect(uri.queryParameters['username'], 'bilal');
      expect(uri.queryParameters.containsKey('per_page'), isFalse);
    });

    test('iki nokta yer tutucusu ve büyük harf desteklenir', () {
      final uri = buildGithubReposUri(
        apiUrl: 'https://proxy.example.com/users/:username/repos',
        username: 'bilal',
      );
      expect(uri.path, '/users/bilal/repos');

      final upper = buildGithubReposUri(
        apiUrl: 'https://proxy.example.com/repos?login={USERNAME}',
        username: 'bilal',
      );
      expect(upper.queryParameters['login'], 'bilal');
    });

    test('kullanıcı adı içermeyen hazır uç nokta boş kullanıcıyla çalışır',
        () {
      final uri = buildGithubReposUri(
        apiUrl: 'https://myapi.dev/api/projeler',
        username: '',
      );

      expect(uri.toString(), 'https://myapi.dev/api/projeler');
    });

    test('mevcut sorgu parametreleri korunur', () {
      final uri = buildGithubReposUri(
        apiUrl: 'https://proxy.example.com/items?token=abc&page=2',
        username: '',
      );

      expect(uri.queryParameters['token'], 'abc');
      expect(uri.queryParameters['page'], '2');
    });

    test('GitHub biçimli /repos uç noktasına kullanıcı adı eklenir', () {
      final uri = buildGithubReposUri(
        apiUrl: 'https://proxy.example.com/api/repos',
        username: 'bilal',
      );

      expect(uri.path, '/api/repos');
      expect(uri.queryParameters['username'], 'bilal');
      expect(uri.queryParameters.containsKey('per_page'), isFalse);
    });

    test('yer tutucu varken boş kullanıcı adı hata verir', () {
      expect(
        () => buildGithubReposUri(
          apiUrl: 'https://proxy.example.com/repos?username={username}',
          username: ' ',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('taban adres ve boş kullanıcı adı hata verir', () {
      expect(
        () => buildGithubReposUri(
          apiUrl: 'https://proxy.example.com',
          username: '',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('geçersiz adres hata verir', () {
      expect(
        () => buildGithubReposUri(apiUrl: 'https://', username: 'bilal'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('API sırrı ayrıştırma / geri ekleme', () {
    test('userinfo ve token çıkarılır, temiz URL sır içermez', () {
      final split = splitApiSecret(
        'https://user:pass@proxy.example.com/api/repos?token=s3cr3t&page=2&username={username}',
      );

      expect(split.cleanUrl,
          'https://proxy.example.com/api/repos?page=2&username={username}');
      expect(split.cleanUrl, isNot(contains('user:pass')));
      expect(split.cleanUrl, isNot(contains('s3cr3t')));
      expect(split.secret, contains('user:pass'));
      expect(split.secret, contains('s3cr3t'));
    });

    test('key parametresi de çıkarılır', () {
      final split =
          splitApiSecret('https://proxy.example.com/api/projeler?key=abc123');
      expect(split.cleanUrl, 'https://proxy.example.com/api/projeler');
      expect(split.secret, contains('abc123'));
    });

    test('geri ekleme kullanılabilir URL üretir', () {
      final split = splitApiSecret(
        'https://u:p@proxy.example.com/repos?token=abc&page=2',
      );
      final uri = Uri.parse(attachApiSecret(split.cleanUrl, split.secret));

      expect(uri.userInfo, 'u:p');
      expect(uri.queryParameters['token'], 'abc');
      expect(uri.queryParameters['page'], '2');
    });

    test('yer tutucu korunur ve istek adresinde doldurulur', () {
      final split = splitApiSecret(
        'https://proxy.example.com/repos?username={username}&token=t',
      );
      expect(split.cleanUrl,
          'https://proxy.example.com/repos?username={username}');

      final uri = buildGithubReposUri(
        apiUrl: attachApiSecret(split.cleanUrl, split.secret),
        username: 'bilal',
      );
      expect(uri.queryParameters['username'], 'bilal');
      expect(uri.queryParameters['token'], 't');
    });

    test('sırsız adres değişmeden geçer', () {
      const url = 'https://proxy.example.com/api/projeler?x=1';
      final split = splitApiSecret(url);
      expect(split.cleanUrl, url);
      expect(split.secret, '');
      expect(attachApiSecret(split.cleanUrl, split.secret), url);
    });
  });

  group('API sırrı — ham değer koruma ve hata güvenliği', () {
    test('+ içeren token ham baytlarıyla korunur', () {
      final split =
          splitApiSecret('https://proxy.example.com/api?token=a+b&x=1');
      expect(split.cleanUrl, 'https://proxy.example.com/api?x=1');
      expect(split.secret, contains('a+b'));

      final attached = attachApiSecret(split.cleanUrl, split.secret);
      expect(attached, 'https://proxy.example.com/api?x=1&token=a+b');
      expect(attached, isNot(contains('token=a%20b')));
    });

    test('apikey / password / sig gibi sır anahtarları temizlenir', () {
      final split = splitApiSecret(
        'https://proxy.example.com/api?API_KEY=s3cr3t&apikey=x&password=pw&sig=sg',
      );

      expect(split.cleanUrl, 'https://proxy.example.com/api');
      expect(split.secret, contains('API_KEY=s3cr3t'));
      expect(split.secret, contains('apikey=x'));
      expect(split.secret, contains('password=pw'));
      expect(split.secret, contains('sig=sg'));
      expect(sanitizeApiErrorText('boom https://proxy.example.com/api?API_KEY=s3cr3t'),
          isNot(contains('s3cr3t')));
    });

    test('access_token içindeki + ham baytlarıyla korunur', () {
      final split = splitApiSecret(
        'https://proxy.example.com/api?access_token=a+b&x=1',
      );

      expect(split.cleanUrl, 'https://proxy.example.com/api?x=1');
      expect(split.secret, contains('a+b'));
      expect(attachApiSecret(split.cleanUrl, split.secret),
          'https://proxy.example.com/api?x=1&access_token=a+b');
    });

    test('yinelenen token parametrelerinin hiçbiri kaybolmaz', () {
      final split = splitApiSecret(
        'https://proxy.example.com/api?token=a&token=b&page=1',
      );
      expect(split.cleanUrl, 'https://proxy.example.com/api?page=1');

      final attached = attachApiSecret(split.cleanUrl, split.secret);
      expect(attached,
          'https://proxy.example.com/api?page=1&token=a&token=b');
    });

    test('bozuk adreslerdeki sır temiz URL\'ye sızmaz', () {
      for (final raw in [
        'https://[::1/api?token=s3cr3t',
        'ht tp://user:pass@proxy.example.com/api?token=s3cr3t',
      ]) {
        final split = splitApiSecret(raw);
        expect(split.cleanUrl, isNot(contains('s3cr3t')), reason: raw);
        expect(split.cleanUrl, isNot(contains('user:pass')), reason: raw);
        expect(split.secret, isNotEmpty, reason: raw);
        expect(attachApiSecret(split.cleanUrl, split.secret),
            contains('s3cr3t'), reason: raw);
      }
    });

    test('hata metnindeki istek adresinin sırrı silinir', () {
      final error = HttpException(
        'boom',
        uri: Uri.parse(
            'https://user:pass@proxy.example.com/api?token=s3cr3t'),
      ).toString();
      final safe = sanitizeApiErrorText(error);

      expect(error, contains('s3cr3t'));
      expect(safe, isNot(contains('user:pass')));
      expect(safe, isNot(contains('s3cr3t')));
      expect(safe, contains('boom'));
    });
  });

  group('API yanıtı çözümleme', () {
    test('doğrudan dizi okunur', () {
      final items = extractGithubRepoItems([
        {'name': 'bir'},
        {'name': 'iki'},
      ]);
      expect(items, hasLength(2));
    });

    test('iç içe sarmalayıcılar bulunur', () {
      final items = extractGithubRepoItems({
        'result': {
          'projects': [
            {'name': 'bir'},
          ],
        },
      });
      expect(items.single['name'], 'bir');
    });

    test('bilinmeyen sarmalayıcıdaki ilk liste bulunur', () {
      final items = extractGithubRepoItems({
        'meta': {'count': 1},
        'kayitlar': [
          {'name': 'bir'},
        ],
      });
      expect(items.single['name'], 'bir');
    });

    test('hata mesajı iç içe gövdeden okunur', () {
      final message = githubApiErrorMessage({
        'error': {'message': 'Token geçersiz'},
      });
      expect(message, 'Token geçersiz');
    });
  });
}

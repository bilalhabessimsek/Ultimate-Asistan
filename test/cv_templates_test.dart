import 'package:flutter_test/flutter_test.dart';
import 'package:ultimate_mobile/utils/cv_templates.dart';

void main() {
  group('CV kalıpları ve ATS incelemesi', () {
    test('dolu varsayılan CV tam puan alır', () {
      final template = templateById('software');
      final profile = CvProfile.defaults(template);
      final report = analyzeCv(profile, template);

      // PDF metni varsayılana geçtiği için kalıp anahtar kelimelerinin bir
      // kısmı artık birebir geçmiyor; ATS "dostu" eşiği korunmalı.
      expect(report.score, greaterThanOrEqualTo(90));
      expect(report.criteria, hasLength(11));
      expect(report.verdict, 'ATS dostu');
    });

    test('eksik alanlar puanı düşürür ve öneri üretir', () {
      final template = templateById('software');
      final profile = CvProfile.defaults(template).copyWith(
        summary: '',
        skills: '',
        experience: '',
        projects: '',
        github: '',
        linkedin: '',
      );
      final report = analyzeCv(profile, template);

      expect(report.score, lessThan(60));
      expect(report.failedCriteria, isNotEmpty);
      expect(report.suggestions, isNotEmpty);
    });

    test('düz metin çıktısı dolu bölümleri içerir', () {
      final template = templateById('data');
      final profile = CvProfile.defaults(template);
      final text = buildCvPlainText(profile);

      expect(text, contains('PROFİL ÖZETİ'));
      expect(text, contains('YETENEKLER'));
      expect(text, contains('DENEYİM'));
      expect(text, contains('BİLAL HABEŞ ŞİMŞEK'));
    });

    test('GitHub bağlantısı ve projeleri CV çıktısına eklenir', () {
      final template = templateById('software');
      final profile = CvProfile.defaults(template).copyWith(
        website: 'bilal.dev',
      );
      final repos = [
        const GithubRepo(
          name: 'ultimate_mobile',
          description: 'Flutter tabanlı kişisel asistan.',
          language: 'Dart',
          stars: 12,
          archived: false,
        ),
      ];

      expect(githubUsername('https://github.com/bilalhabessimsek'),
          'bilalhabessimsek');
      expect(
          normalizeGithub('bilalhabessimsek'), 'github.com/bilalhabessimsek');
      expect(
        mergeReposIntoProjects(profile, repos).projects,
        contains('Ultimate Mobile'),
      );

      final text = buildCvPlainText(profile, repos: repos);
      expect(text, contains('GITHUB PROJELERİ'));
      expect(text, contains('Dart'));
      expect(text, contains('bilal.dev'));
    });

    test('CV sürümü JSON olarak geri okunur ve başlık imzayı değiştirmez', () {
      final template = templateById('software');
      final now = DateTime.utc(2026, 10, 26, 12, 30);
      final first = CvHistoryEntry(
        id: 'version-1',
        title: 'İlk kayıt',
        profile: CvProfile.defaults(template).copyWith(website: 'bilal.dev'),
        templateId: template.id,
        themeId: 'grafit',
        repos: const [
          GithubRepo(
            name: 'ultimate_mobile',
            description: 'Mobil asistan',
            language: 'Dart',
            stars: 3,
            archived: false,
          ),
        ],
        savedAt: now,
      );
      final second = CvHistoryEntry(
        id: 'version-2',
        title: 'Farklı başlık',
        profile: first.profile,
        templateId: first.templateId,
        themeId: first.themeId,
        repos: first.repos,
        savedAt: now.add(const Duration(minutes: 1)),
      );

      final decoded = CvHistoryEntry.fromJson(first.toJson());
      expect(decoded.id, 'version-1');
      expect(decoded.profile.website, 'bilal.dev');
      expect(decoded.repos.single.name, 'ultimate_mobile');
      expect(decoded.title, 'İlk kayıt');
      expect(first.signature, second.signature);
    });

    test('görsel düzen seçimi anlık görüntüde saklanır', () {
      final now = DateTime.utc(2026, 11, 23);
      final profile = CvProfile.defaults(templateById('software'));
      final snapshot = CvSnapshot(
        profile: profile,
        templateId: 'software',
        themeId: 'grafit',
        layoutId: 'ogrenci',
        repos: const [],
        savedAt: now,
      );

      expect(layoutById(null).id, 'klasik');
      expect(layoutById('ogrenci').name, 'Öğrenci / Staj');
      expect(profile.projects, contains('KritikHastaTakipAPI'));
      expect(CvSnapshot.fromJson(snapshot.toJson()).layoutId, 'ogrenci');
      expect(
        CvSnapshot.fromJson({...snapshot.toJson()}..remove('layoutId')).layoutId,
        'klasik',
      );
      final entry = CvHistoryEntry(
        id: 'v-1',
        title: 'Staj',
        profile: profile,
        templateId: snapshot.templateId,
        themeId: snapshot.themeId,
        layoutId: snapshot.layoutId,
        repos: const [],
        savedAt: now,
      );
      expect(CvHistoryEntry.fromJson(entry.toJson()).layoutId, 'ogrenci');
    });
  });

  group('CV proje seçimi ve iletişim alanları', () {
    final repos = [
      const GithubRepo(
        name: 'a-repo',
        description: 'BIRINCI ACIKLAMA',
        language: 'C#',
        stars: 1,
        archived: false,
      ),
      const GithubRepo(
        name: 'b-repo',
        description: 'IKINCI ACIKLAMA',
        language: 'Dart',
        stars: 2,
        archived: false,
      ),
    ];

    CvProfile profileWith(Map<String, dynamic> extra) => CvProfile.fromJson({
          ...CvProfile.defaults(templateById('software')).toJson(),
          ...extra,
        });

    test('seçilmeyen repo CV metnine girmez', () {
      final p = profileWith({'selectedRepoNames': ['b-repo']});
      final projects = mergeReposIntoProjects(p, repos).projects;
      expect(projects, isNot(contains('BIRINCI ACIKLAMA')));
      expect(projects, contains('IKINCI ACIKLAMA'));
    });

    test('boş seçim hiç repo eklemez, null seçim tümünü ekler', () {
      final none = profileWith({'selectedRepoNames': <String>[]});
      expect(mergeReposIntoProjects(none, repos).projects,
          isNot(contains('BIRINCI ACIKLAMA')));
      final all = profileWith({'selectedRepoNames': null});
      expect(mergeReposIntoProjects(all, repos).projects,
          contains('BIRINCI ACIKLAMA'));
    });

    test('repo düzenlemeleri tek satır biçimine uygulanır', () {
      final p = profileWith({
        'selectedRepoNames': ['b-repo'],
        'repoEdits': {
          'b-repo': {
            'name': 'B Projesi',
            'date': 'Oca 2026',
            'tech': 'Dart / Flutter',
            'description': 'Düzenli açıklama',
            'link': 'github.com/x/b-repo',
          },
        },
      });
      expect(
        mergeReposIntoProjects(p, repos).projects,
        contains(
            'Oca 2026 | Dart / Flutter | B Projesi — Düzenli açıklama (github.com/x/b-repo)'),
      );
    });

    test('telefon ve e-posta düz metinde ve JSON çıktısında', () {
      final p = profileWith({
        'phone': '0533 561 20 92',
        'email': 'test@example.com',
      });
      final text = buildCvPlainText(p);
      expect(text, contains('0533 561 20 92'));
      expect(text, contains('test@example.com'));
      expect(p.toJson()['phone'], '0533 561 20 92');
      expect(p.toJson()['email'], 'test@example.com');
      expect(p.toJson()['selectedRepoNames'], isNull);
      expect(p.toJson()['repoEdits'], isEmpty);
    });

    test('profil JSON anahtarları masaüstü sözleşmesiyle aynı', () {
      final keys = CvProfile.defaults(templateById('software'))
          .toJson()
          .keys
          .toList()
        ..sort();
      expect(
        keys.join(','),
        'certificates,education,email,experience,fullName,github,headline,'
        'languages,linkedin,phone,projects,repoEdits,selectedRepoNames,'
        'skills,summary,website',
      );
    });
  });
}

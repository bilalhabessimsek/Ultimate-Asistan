# CV: PDF içeriği + GitHub proje seçimi — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: `superpowers:executing-plans` (self-execution) veya `superpowers:subagent-driven-development`. İlerleme `- [ ]` kutularıyla izlenir.

**Goal:** PDF'deki CV bilgilerini iki uygulamanın CV ekranına taşımak; GitHub repo'larından çoklu seçim ve seçilen repo alanlarının (ad/tarih/teknoloji/açıklama/link) düzenlenmesini sağlamak. Seçim ve düzenlemeler `career_cv_profile` JSON'unda cihazlar arası senkronize olur.

**Architecture:** İki bağımsız istemci (masaüstü Tauri v2 + React/TS, mobil Flutter/Dart) **aynı profil JSON sözleşmesini** kullanır; bu yüzden tek plan, faz 1 masaüstü / faz 2 mobil. Yeni bulut anahtarı, yeni Supabase tablosu, yeni npm dependency yok. Mevcut `career_*` 8 anahtarı ve `CvSnapshot` envelope'ı değişmez — yeni alanlar `career_cv_profile` hücresinin içinde taşınır.

**Constraint (kullanıcı talimatı):** Commit / push / PR **yok**. Tüm değişiklikler iki working tree'de kalır. Mevcut kullanıcı değişiklikleri korunur; dosyalar sıfırdan yazılmaz.

**Tech Stack:** TypeScript 5 / React 18 / Tauri v2; Dart 3 / Flutter 3.35.4 (`C:\flutter\bin\flutter.bat`); Node v26 (`esbuild` ile yerel assert çalıştırması — yeni bağımlılık değil, Vite'ın mevcut bağımlılığı).

---

## Shared contract (her iki uygulama birebir aynı)

`career_cv_profile` JSON'u artık şu 4 anahtarı da içerir:

```ts
phone: string                    // yoksa ''
email: string                    // yoksa ''
selectedRepoNames: string[] | null  // null = eski davranış (tüm repo'lar), [] = hiçbiri
repoEdits: Record<string, {       // key = repo'nun ORİJİNAL name alanı
  name?: string; date?: string; tech?: string; description?: string; link?: string
}>
```

- Eski kayıtlarda bu anahtarlar yoksa parser `''` / `null` / `{}` üretir. Bilinmeyen anahtarlar tolere edilir.
- Repo modeline `htmlUrl` eklenir (GitHub `html_url`); `repoEdits[key].link` varsa onu geçersiz kılar.
- Tek çıktı biçimi: `[tarih | ]teknoloji | ad — açıkla­ma (link)` — boş parçalar atlanır, link `https://` / `www.` / son `/` temizlenir.
- `projects` serbest metni **korunur**, seçimden bağımsız olarak eklenmeye devam eder.

### PDF varsayılanları (`cv_pdf_clean.txt`)
`fullName='Bilal Habeş Şimşek'`, `headline='Bilgisayar Mühendisliği Öğrencisi · Full-Stack Yazılım Geliştirici'`, `phone='0533 561 20 92'`, `email='bilalhabessimsek12@gmail.com'`, `summary`= kaynak satır 6, `skills`= satır 9-11 (`\n` ile), `experience`= satır 14-18 (`\n` ile), `education='Gazi Üniversitesi · Bilgisayar Mühendisliği · Beklenen mezuniyet: 2027'`, `languages='Türkçe · Ana Dil · İngilizce · B2'`. `github`/`linkedin` mevcut değerleri korunur. `certificates` ve `projects` mevcut varsayılanları korunur (PDF'de yok / 5 proje GitHub repo'su olarak gelir).

---

## Phase 1 — Masaüstü (`C:\Users\bilal\OneDrive\Desktop\PROJELER\2-Kisisel (Hobi)\ULTİMATE`)

- [ ] **D1 — Model ve senkron tesisatı**
  - `src/lib/cvTemplates.ts:182`: `CvProfile`'a `phone`, `email`, `selectedRepoNames`, `repoEdits` alanları; yanına `RepoEdit` interface'i.
  - `src/lib/cvTemplates.ts:215`: `RepoInfo`'ya `htmlUrl: string`.
  - `src/lib/cvSync.ts:100-131`: `parseProfile` → `phone/email` `stringValue`, `selectedRepoNames` dizi ise `map(String)` aksi halde `null`, `repoEdits` düz nesne ise 5 alanlı kayıt, aksi halde `{}`.
  - `src/lib/cvSync.ts:133-152`: `parseRepos` → `htmlUrl: String(item.html_url ?? item.htmlUrl ?? '')`.
  - `src/lib/cvSync.ts:207-224` `mergeProfiles` ve `:657-678` `cvSignature`: 4 yeni alanı ekle (aksi halde bulut birleştirmede kaybolur / geçmiş dedupe yanlış çalışır).
  - `src/components/GithubView.tsx:812-821`: `handleConnect` içinde `htmlUrl: String(raw.html_url ?? '')`.

- [ ] **D2 — Tek render kaynağı**
  - `src/lib/cvTemplates.ts` içine iki küçük yardımcı:
    - `effectiveRepos(profile, repos): RepoInfo[]` → `selectedRepoNames === null || includes(r.name)` filtresi; repo alanlarını **değiştirmez** (düzenleme anahtarı orijinal ad olsun).
    - `resolveRepo(profile, repo): { name, date, tech, description, link }` → `repoEdits[repo.name]` değerleri `||` ile repo alanlarının üzerine yazılır; `link` yoksa `repo.htmlUrl`.
    - `repoProjectLine(resolved): string` → `[date, tech, name].filter(Boolean).join(' | ') + ' — ' + description + (link ? ' (cleanLink(link))' : '')`.
  - `mergeReposIntoProjects` (`:434`) bu yardımcıları kullansın.
  - `buildCvPlainText` (`:455`): iletişim satırına `phone`, `email`; `GITHUB PROJELERİ` bloğu (`:490-511`) `effectiveRepos` + `repoProjectLine` kullansın (sabit "Başarı" cümleleri kalkar).
  - `buildCvHtml` (`:517`): contact bloğu (`:524-531`) ve `repoHtml` (`:544-559`) aynı yardımcıları kullansın.
  - `GithubView.tsx:1103-1124` görsel önizleme: `effectiveRepos(...)` + `resolveRepo(...)` ile edilen ad/teknoloji/açıklama gösterilsin (8'lik `slice` korunur).

- [ ] **D3 — UI**
  - `GithubView.tsx:200-237` state: `phone`, `email`, `selectedRepoNames: string[] | null`, `repoEdits: Record<string, RepoEdit>`; `buildProfile()` (`:341-354`) bunları döndürsün.
  - Hydrate (`:574-626`), yerel kalıcılık (`:532-571`), autosave (`:628-667`), `applyTemplate` (`:458-481`), `handleFillAll` (`:494-530`), sürüm yükle/kaydet (`:388-443`) — yeni state alanlarını da taşısın.
  - Profil formuna (`:1844-1968`) `CvField` ile **Telefon** ve **E-posta** inputları.
  - Repo satırına (`:1990-2030`) onay kutusu: `checked = selectedRepoNames === null || selectedRepoNames.includes(repo.name)`; toggle ilk değişiklikte `repos.map(r=>r.name)` listesini somutlaştırıp `null`'dan çıkarır. Mevcut "Kodu İncele", arşiv kilidi ve uzak "Düzenle" akışı **bozulmadan kalır**.
  - Satıra ayrı bir **"CV Düzenle"** butonu: 5 alanlı (ad/tarih/teknoloji/açıklama/link) modal açar; ilk değerler `repoEdits[repo.name]` varsa ondan, yoksa repo alanlarından; kaydet → `setRepoEdits(prev => ({...prev, [repo.name]: {...}}))`.
  - "Tümü" seçeneği: checkbox grubu üstünde `selectedRepoNames=null`'a döndüren küçük bir buton (geriye uyumluluk davranışına dönüş).

- [ ] **D4 — PDF varsayılanları**
  - `defaultProfile` (`cvTemplates.ts:198-213`) yukarıdaki PDF metniyle doldurulsun; `phone`, `email`, `selectedRepoNames: null`, `repoEdits: {}` eklensin. Kalıp değiştirme (`applyTemplate`) mevcut davranışını korur.

- [ ] **D5 — Doğrulama**
  - `npm run build` (tsc + vite) geçmeli.
  - Geçici assert dosyası (repo dışı, `AppData\Local\Temp\opencode\sdd-ultimate\cv_assert.ts`): `esbuild --bundle --platform=node --format=cjs` ile derlenip `node` ile çalıştırılır. Kontroller: `selectedRepoNames=null` → tüm repo; `[]` → hiçbiri; isimle seçim; `repoEdits` üzerine yazma; çıktı biçimi `tarih | teknoloji | ad — açıklama (link)`; phone/email düz metinde.
  - `npm run tauri build` + NSIS `/S` kurulumu; CDP ile gerçek CV metin önizlemesinde telefon/e-posta ve seçili repo satırı görünürlüğü (debug portu sonrasında kapatılır).

---

## Phase 2 — Mobil (`C:\Users\bilal\OneDrive\Desktop\PROJELER\2-Kisisel (Hobi)\ultimate_mobile`)

- [ ] **M1 — Model ve senkron tesisatı**
  - `lib/utils/cv_templates.dart:249`: `GithubRepo`'ya `htmlUrl`; `fromJson` `html_url|htmlUrl|link` fallback, `toJson` `'htmlUrl'`.
  - `lib/utils/cv_templates.dart:456`: `CvProfile`'a 4 alan; `RepoEdit` sınıfı (5 nullable String, `fromJson`/`toJson`); `defaults`, `fromJson`, `toJson` güncellensin.
  - `copyWith` (`:535`): yeni alanlar için parametreler; `selectedRepoNames` için `Object?` sentinel kullanılır (aksi halde `null` = "tümü" durumuna dönülemez).
  - `CvHistoryEntry.signature` (`:433-453`): yeni profil alanları + `htmlUrl` eklensin.
  - `career_screen.dart:1127-1135`: `htmlUrl: '${item['html_url'] ?? ''}'`.
  - `cv_sync_store.dart`: envelope/anahtar listesi **değişmez**; profil JSON'u `toJson()` üzerinden otomatik taşınır. `_decodeProfile` zaten `CvProfile.fromJson` kullanıyor.

- [ ] **M2 — Tek render kaynağı**
  - `cv_templates.dart` içine `effectiveRepos(profile, repos)`, `resolveRepo(profile, repo)`, `repoProjectLine(resolved)` — masaüstüyle aynı davranış.
  - `mergeReposIntoProjects` (`:328`) yardımcıları kullansın.
  - `buildCvPlainText` (`:767-810`): iletişime phone/email; `GITHUB PROJELERİ` bloğu (`:794-803`) seçili repo + yeni biçim.
  - `career_screen.dart:1936-1945` `_buildPreviewCard`: `effectiveRepos` + `resolveRepo` (yıldız sayısı gösterimi kalkabilir, seçim uygulanmalı).
  - ATS yolları (`_effectiveProfile()` `:159`, geçmiş `:1352-1362`) `mergeReposIntoProjects` üzerinden zaten güncellenir — ayrıca birşey yapılmaz.

- [ ] **M3 — UI**
  - `career_screen.dart:30-42`: `_phoneController`, `_emailController`; `_controllers` getter'ı (`:61-75`) ve dispose (`:82-95`) güncellensin.
  - `_buildProfileCard()` (`:606-650`): Telefon ve E-posta `_cvField`'leri.
  - State: `_selectedRepoNames`, `_repoEdits`; `_currentProfile()` (`:142-157`) bunları profil nesnesine koysun; `_load()` (`:98-140`) hidrasyonu, `_save()` (`:189-219`) / `_snapshot()` (`:163-172`) kaydı kapsasın.
  - `_repoRow()` (`:831-896`): `Checkbox` (legacy `null` → tümü seçili), toggle ilk değişiklikte listeyi somutlaştırır; "Tümü" butonu `null`'a döndürür. Mevcut repo satır düzeni korunur.
  - "CV Düzenle" butonu: `showDialog` içinde 5 `TextField`; kaydet `_repoEdits[repo.name] = RepoEdit(...)` ve `_save()`. Mobil reposunda "Kodu İncele / arşiv kilidi" mevcut değil — **eklenmez** (tasarımdaki eski varsayım, gerçek kaynakta yok).

- [ ] **M4 — PDF varsayılanları**
  - `CvProfile.defaults` yukarıdaki PDF metniyle doldurulsun; `phone/email`, `selectedRepoNames: null`, `repoEdits: {}` eklensin.

- [ ] **M5 — Testler ve doğrulama**
  - `test/cv_templates_test.dart`: mevcut 5 testin `GithubRepo`/`CvProfile` fixture'ları yeni alanlarla güncellensin; ekle: seçim filtresi (null/[ ]/isim), `repoEdits` override, yeni satır biçimi, phone/email düz metinde, JSON round-trip'te yeni alanlar.
  - `C:\flutter\bin\flutter.bat test test/cv_templates_test.dart test/github_api_test.dart test/sync_races_test.dart`
  - `C:\flutter\bin\flutter.bat analyze --no-pub` ve `flutter test --no-pub` (87/87 mevcut test bozulmamalı).

---

## Phase 3 — Çapraz doğrulama

- [ ] İki uygulamanın `toJson()` çıktısı aynı anahtarları üretiyor; masaüstünde kaydedilen profil mobilde okunup aynı seçili repo satırını basıyor (ve tersi).
- [ ] `career_cv_profile` dışında hiçbir Supabase anahtarı eklenmedi; `CvSnapshot` envelope'ı değişmedi.
- [ ] Hiçbir commit/push/PR oluşturulmadı; `git status --short` çıktısında yalnızca bilinen dosyalar.
- [ ] Son kullanıcıya Türkçe, `file:line` referanslı kısa özet + atlananlar/riskler.

## Riskler / notlar
- Eski profillerde seçim `null` başlar (kasıtlı): kullanıcı bir kez seçim yapana kadar tüm repo'lar görünür.
- `repoEdits` anahtarı orijinal repo adıdır; ad düzenlense bile eşleşme korunur (yardımcı repo adını değiştirmez, sadece çıktıda kullanır).
- `htmlUrl` GitHub API yanıtında yoksa link boş kalır; kullanıcı link alanını elle doldurabilir.
- Masaüstünde otomatik test altyapısı yok; D5 geçici assert dosyası repo dışında tutulur, kalıcı test eklenmez.
- PDF metni mojibake'den geri çevrildi; görsel karşılaştırma yapılamadı (kaynak `cv_pdf_clean.txt` doğrulanmış kabul edildi).

# CV: PDF içeriği + proje seçimi — Tasarım

Tarih: 2026-11-19
Kapsam: masaüstü `ULTİMATE` + `ultimate_mobile` (iki uygulama, ortak CV bulut senkronu)

## İstek
1. PDF'deki her bilgi (iletişim, profil, yetkinlikler, deneyim, projeler, eğitim, diller) iki uygulamadaki CV ekranında da bulunsun.
2. GitHub repo'larından çoklu seçim yapılabilsin; CV'ye hangi projelerin gireceği kullanıcı tarafından belirlensin.
3. Seçilen repo'nun adı, tarihi, teknolojisi, açıklaması ve linki düzenlenebilsin; GitHub yalnızca başlangıç değeri doldursun.

## Onaylanan kararlar
- Proje kaynağı: **GitHub repo'larından çoklu seçim** (PDF'nin 5 sabit projesi ayrı kart olarak eklenmeyecek).
- Repo alanları: **tamamı düzenlenebilir** (ad / tarih / teknoloji / açıklama / link); GitHub ilk değerleri koyar.
- İletişim alanları: **CV profiline eklenir + senkronize edilir** (cihazbazlı değil).

## Mevcut yapı (doğrulandı)
| | Mobil | Masaüstü |
|---|---|---|
| CV modeli | `CvProfile` 12 String alan (`cv_templates.dart:456-535`) | `CvProfile` aynı 12 alan (`cvTemplates.ts:182-195`) |
| Senkron | 8 `career_*` anahtarı; profil JSON'u `career_cv_profile` (`cv_sync_store.dart:35-42,81-90`) | aynı 8 anahtar (`cvSync.ts:50-59`) |
| Repo modeli | `GithubRepo{name,description,language,stars,archived}` — `html_url` YOK (`cv_templates.dart:249-315`) | `RepoInfo{name,desc,lang,stars,archived}` — `html_url` YOK (`cvTemplates.ts:215-221`) |
| Seçim | YOK — çekilen tüm repo'lar kullanılır (`career_screen.dart:640,787-869`) | YOK — tüm repo'lar CV'ye girer (`GithubView.tsx:701-844`) |
| Projeler | serbest metin `projects` + `mergeReposIntoProjects` (`cv_templates.dart:328-342`) | serbest metin + `mergeReposIntoProjects` (`cvTemplates.ts:259-405`) |
| Varsayılan içerik | `CvProfile.defaults` (`cv_templates.dart:486-501`) | `defaultProfile` (`cvTemplates.ts:198-213`) |

## Tasarım

### 1. İletişim alanları
`CvProfile` modeline iki alan eklenir: `phone`, `email`.

- Mobil: `CvProfile.fromJson` / `toJson` / `copyWith` ve `career_screen.dart` içindeki ilgili `TextEditingController`'lar + iki yeni alan widget'ı.
- Masaüstü: TS interface + `parseProfile`/`buildProfile` ve `GithubView.tsx` içinde iki yeni input.

**Senkron:** Bu alanlar `career_cv_profile` JSON'ının içinde taşınır; yeni bulut anahtarı veya şema değişikliği **gerekmez**. Eski kayıtlarda alan yoksa boş string varsayılır (her iki parser da `?? ''` ile toleranslı olmalı).

### 2. PDF içeriği varsayılan olarak
`CvProfile.defaults` (mobil) ve `defaultProfile` (masaüstü), PDF'deki gerçek metinle doldurulur:

- `fullName`: `Bilal Habes Şimşek`
- `headline`: `Bilgisayar Mühendisliği Öğrencisi · Full-Stack Yazılım Geliştirici`
- `phone` / `email` / `github` / `linkedin`: PDF'deki değerler
- `summary`: PDF PROFİL paragrafı (Gazi Üniversitesi, 2027, C/Kotlin/TypeScript/C#, React/Node/Supabase, temiz kod/test, staj arıyor)
- `skills`: PDF'in 3 grubu (Programlama / Web & Mobil / Platform & Veri) birebir
- `experience`: PDF deneyim metni (Full-Stack Geliştirici · Serbest / Kişisel Projeler, 2024–Günümüz)
- `education`: Gazi Üniversitesi · Bilgisayar Mühendisliği · 2027
- `languages`: PDF DİLLER bölümü
- `certificates`: PDF'de yoksa mevcut değer korunur (bilgi kaybı olmasın)

> PDF metni çıkarıldı ve mojibake (sistematik `?` değişimi) bağlamdan deterministik olarak geri çevrildi. Doğrulanmış temiz kaynak: `C:\Users\bilal\AppData\Local\Temp\opencode\sdd-ultimate\cv_pdf_clean.txt`. Uygulama bu dosyadaki metni birebir kullanır; model görüntü girdisi desteklemediği için görsel karşılaştırma yapılamadı — karakterler Türkçe bağlamdan ve PDF başlıklarından doğrulandı.

Serbest metin `projects` alanı **korunur** — PDF'deki 5 proje GitHub repo'su değilse kullanıcı bunları buraya yazabilir, hiçbir bilgi kaybolmaz.

### 3. Proje seçimi + düzenlenebilir repo alanları
`CvProfile` modeline iki alan eklenir:

```
selectedRepoNames: string[] | null     // null = eski davranış (tüm repo'lar), [] = hiçbiri
repoEdits: Record<string, {
  name?: string; date?: string; tech?: string; description?: string; link?: string
}>
```

- `null` seçimi, mevcut kullanıcıların davranışını bozmaz (yükseltmeden sonra eskisi gibi tüm repo'lar görünür). Kullanıcı bir kez seçim yaptığında liste somutlaşır.
- `repoEdits` anahtarı repo `name` değeridir; değerler düzenlenebilir 5 alanı tutar.

**Repo linki için:** `GithubRepo` / `RepoInfo` modeline `html_url` eklenir (GitHub API yanıtında mevcut, şu an `extractGithubRepoItems` tarafından atılıyor). Düzenleme paneli ilk değerleri şöyle doldurur: `name ← repo.name`, `description ← repo.description`, `tech ← repo.language`, `link ← repo.html_url`, `date ← ''`.

**UI:**
- İki uygulamadaki repo listesindeki her satıra onay kutusu eklenir → `selectedRepoNames` güncellenir.
- Seçili repo için "Düzenle" paneli: ad / tarih / teknoloji / açıklama / link alanları; kaydet → `repoEdits[repo.name]`.
- Mevcut "Kodu İncele" ve arşiv kilidi davranışı korunur.

**Render:** `mergeReposIntoProjects` (iki uygulamada da) artık:
1. `selectedRepoNames === null` ise tüm repo'lar, değilse yalnızca seçilenler,
2. her repo için `repoEdits` ile alanların üzerine yazılır,
3. çıktı `tarih | teknoloji | ad — açıklama (link)` biçiminde yapılandırılır,
4. serbest metin `projects` olduğu gibi eklenir.

Tüm render yolları bu tek kaynağı kullanmalı: masaüstü `buildCvPlainText` (`cvTemplates.ts:455-514`), `buildCvHtml` (`:517-613`), görsel önizleme (`GithubView.tsx:1098-1124`), ATS (`:356-360,691-696`); mobil düz metin önizleme (`cv_templates.dart:767-810`) ve ATS (`career_screen.dart:1332-1333`). Uygulama sırasında her yol tek tek doğrulanır — repoları doğrudan basan bir yol kalırsa seçim orada da uygulanır.

### 4. Senkron ve geriye uyumluluk
- Yeni alanlar `career_cv_profile` JSON'ında taşındığı için **yeni bulut anahtarı yok**, `CvSnapshot` envelope'ı değişmez.
- Eski profillerde `selectedRepoNames` / `repoEdits` / `phone` / `email` yoksa varsayılanlar uygulanır.
- İki uygulamanın profil parser'ı bilinmeyen anahtarlara toleranslı olmalı (şu an `??` kullanılıyor — korunur).

## Kapsam dışı
- PDF üretim düzeninde değişiklik (masaüstü HTML → CTRL+P akışı aynen kalır).
- ATS puanlama algoritmasının değiştirilmesi (yalnızca seçilen projeleri kullanacak şekilde beslenir).
- Yeni Supabase tablosu / RLS değişikliği.
- Mobil PDF oluşturma (yok).

## Riskler
- PDF metin çıkarımı mojibake veriyor → varsayılan içerik birebir kopyalanmadan önce kaynak metin görsel olarak doğrulanmalı.
- GitHub API yanıtında `html_url` alanı `extractGithubRepoItems` tarafından şu an çıkarılmıyor → her iki uygulamada güncellenmeli, aksi halde link alanı boş kalır.
- Mevcut kullanıcı profillerinde seçim `null` olarak başlar; ilk seçim yapılana kadar tüm repo'lar görünmeye devam eder (kasıtlı geriye uyumluluk).

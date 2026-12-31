# 13. Riskler ve teknik borç

Olasılık ve etki kişisel değerlendirme: düşük, orta, yüksek.

## Strateji riskleri

| | Risk | Olasılık | Etki | Ne yapmalı? | Belirtisi |
|---|---|---|---|---|---|
| S1 | Proje sahipleri gömülü hedef istemez, ya da yalnızca kendi kod üreticileriyle ister | Orta | Yüksek | İlk sprintte sor. Bütün iş derleyicinin dışında yürüyebilsin. Yedek: C üretmek ([14](14_ARCHITECTURAL_DECISIONS.md), ADR-1) | Cevap yok ya da "sonra" |
| S2 | Dil genç ve iş sürerken değişiyor | Yüksek | Orta | Her sürüm için tek derleyici commit'i sabitle, bilerek ilerlet. Yalnızca 0.23.0 bile 0.22.0'ın kabul ettiği şeyleri reddediyor | Her güncellemede bozulma |
| S3 | Tek geliştirici, çok çip | Yüksek | Yüksek | İki çipi iyi yap. Sonraki her biri için bir sahip | Kimsede olmayan çipler için açık kayıtlar |
| S4 | "C'nin yerine" sözünü erken vermek | Orta | Yüksek | Önce sınırları yayınla: sabit bellek, listedeki çipler | Hayal kırıklığına uğrayan kullanıcılar |
| S5 | Kullanılır ürün yerine derleyici parçaları yapmak | Yüksek | Orta | Her aşama, kullanıcının çalıştırabildiği bir şeyle biter | Aylarca sürüm yok |

## Teknik riskler

| | Risk | Kanıt | Olasılık | Etki | Ne yapmalı? |
|---|---|---|---|---|---|
| T1 | iyi'nin ara kod metni haber vermeden değişir | İç biçim. İlk satırı `; iyi-ir 1` (E12) | Yüksek | Orta | Sürüm denetimi, bilinmeyeni ret, sabit ve en yeni kaynakta test |
| T2 | Çevirici programın anlamını değiştirir | İki dil arasında elle yazılmış kod | Orta | Yüksek | Bilgisayara karşı karşılaştırmalı test; bilinmeyen işareti silmek yerine reddet. **E12'nin betiği birkaçını siliyor, `trunc` üstündeki `nsw` bunlardan biri** |
| T3 | wasm32 kuralları ARM koduna sızar | Yapıların adresle gitmesi (E13), ayrı yığın, `size_t` | Yüksek | Orta | Gerçek düzenler gelene kadar yalnızca sayı ve işaretçi |
| T4 | Gizli bellek ayırma | `Class.new`, `malloc`'a bağlanıyor (E6). C kütüphanesiyle bağlanan bir proje `malloc`'u *bulur* ve hiç hata vermez | Yüksek | Yüksek | Her seferinde bağlamadan önce nesneyi denetle |
| T5 | Bir görev ya da kesme başka kodla yarışır | `Share` yalnızca iyi'nin görevlerini kapsıyor | Yüksek | Yüksek | `Interrupts.masked`; belgele; ileride derleyici kuralı |
| T6 | Cortex-M0+'da atomik işlemler | Yazma beklenirken kütüphane çağrısı (E5) | `:monotonic` ile kesin | Orta | Register'larda `:not_atomic`; orada oku-değiştir-yaz reddedilsin |
| T7 | Modüller arası trait çağrısı dolaylı çağrıya mal olur | `SPEC.md:53` | BİLİNMİYOR | HAL için yüksek | 5. aşamanın başında ölç |
| T8 | Her yerde 64 bit boyut ve adres | Çalışma ortamı arayüzlerinde `UInt64` | Kesin | Düşük ile orta | Ölç. Sabitse LLVM çoğunu eritir |
| T9 | Yığın taşması sessiz | Mikrodenetleyicide denetim yok; kendi üreticilerin denetimi koruma sayfası varsayıyor | Yüksek | Yüksek | Yığın RAM'in altında; MPU bölgesi; raporlar |
| T10 | Büyük programlar küçüklerden farklı davranır | Yaklaşık 100 satırdan uzunu denenmedi | Orta | BİLİNMİYOR | 1. aşamada 2.000 satırlık bir program |
| T11 | Hata ayıklayıcıda satır yok | Denenmedi | Yüksek | Orta | 9. aşama; o zamana kadar söyle |
| T12 | Donanım emülatörden farklı | Donanım kullanılmadı | Yüksek | Yüksek | 4. aşamanın devam ya da dur kararı |
| T13 | Hesaplanan sabit sıfır okunur | Yalnızca `main` yazıyor (E17) | Dikkat edilmezse kesin | Yüksek: yanlış değer, mesaj yok | Başlangıç `main`'i çağırır; ilk test takımında böyle bir sabit |
| T14 | Kendi kod üreticisinde 64 bit sayıları bölmek | Kaynak ağacında örneği yok | C yolu seçilirse kesin | Yüksek | Tek başına test edilen ayrı bir adım |

## Okurken görülen teknik borç

Bunlar eleştiri değil, gözlem. Kendi kendini derleyen derleyici birkaç haftalık.

| | Yer | Burada neden önemli? |
|---|---|---|
| D1 | `src/compiler/platform/target.iyi:136` | Hiçbir kod üreticisi bilmediği hâlde `arm` ve `avr` genişliklerini biliyor |
| D2 | `src/compiler/platform/target.iyi:61` | `thumbv7em` ARM olarak tanınmıyor; `arm*` mimari sürümünü kaybediyor, mikrodenetleyiciye gereken de tam o |
| D3 | `src/compiler/ir/layout.iyi:77` | Aile wasm32 değilse sekiz bayt: yeni 32 bit düzen birkaç yere eklenmeli |
| D4 | `src/compiler/native/regalloc_linear.iyi:35` | Sabit genişlik |
| D5 | `src/compiler/backend/backend.iyi:9` | Boş bir varsayılan üretici tablosu, hepsi için "llvm" diyor; derleyicide ise LLVM yok. Geçiş döneminin izi |
| D6 | `src/iyi/prelude.iyi:11968` | ARM'ı binlerce satır önce reddeden çekirdekte bir `flag?(:arm)` dalı |
| D7 | `__crystal_*` adları | Derleyici bağımsız programdan `__crystal_raise_overflow` istiyor (E12), bir panikte `__crystal_raise_closure_to_c` adını veriyor (E14). Gömülü kütüphane, değişeceği kesin adlara bağlanır |
| D8 | `src/compiler/lower/primitives.iyi:1110` | Sessizce `malloc`'a dönmek bilgisayarda makul, çipte yanlış |

## Bu planın yaratacağı borç

| | | Ne zaman ödenir? |
|---|---|---|
| Derleyicinin dışında bir çevirici | Ara kodu iki yer biliyor | Kendi kod üreticileri ya da resmî bir dışa verme gelince |
| `std` yanında ikinci bir temel kütüphane | Sayılar, metinler ve koleksiyonlar için çift bakım | Yığın belleği ve sistem istemeyen modülleri paylaşarak. `std/int` bunlardan biri (E16), 126 modülün kaçının öyle olduğu BİLİNMİYOR |
| `iyi build` yanında bir derleme aracı | Öğrenilecek iki komut | Proje kartları içine alırsa |

## Önce çözülecek bilinmeyenler

1. Proje sahiplerinin cevabı.
2. Gerçek bir Cortex-M33 bu kodla açılıyor mu?
3. Modüller arası trait çağrısı neye mal oluyor?
4. `std/int` gibi `--prelude empty` ile derlenen başka hangi `std` modülleri var?

3 ve 4 donanım istemez.

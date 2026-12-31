# 04. Bellek ve çalışma ortamı modeli

## Bugünkü çalışma ortamı

| Bölüm | Yer | Satır | Neye ihtiyacı var? | Mikrodenetleyiciye uygun mu? |
|---|---|---|---|---|
| Çekirdek: bellek, çöp toplayıcı, platform katmanı, yazdırma | `src/iyi/prelude.iyi` | 13.852 | İşletim sistemi ya da WASI | Hayır |
| Eşzamanlılık: görev yöneticisi, fiber, kanal | `src/iyi/concurrency.iyi` | 9.447 | epoll, kqueue ya da IOCP; fiber yığınları | Hayır |
| İş parçacıkları ve hepsini durdurma | `src/iyi/thread.iyi` | 1.800 | İşletim sistemi iş parçacıkları, sinyaller | Hayır |
| Makine işlemleri | `src/iyi/primitives.iyi` | 366 | Hiçbir şey | **Evet** |

| Davranış | Bulgu | Kanıt |
|---|---|---|
| Çöp toplayıcı | iyi'nin kendisinin, bütün normal hedeflerde. `-Dgc_none` 0.23'te kalktı: `src/compiler/command/removed.iyi:59` | DOĞRULANDI |
| Yığın belleği (heap) | Sistemden parça parça alınıyor, wasm32'de `memory.grow` ile | DOĞRULANDI: `src/iyi/prelude.iyi:10494` |
| Çağrı yığını (stack) | Her görev için 256 KiB: `src/iyi/concurrency.iyi:780` | DOĞRULANDI. Çoğu mikrodenetleyicinin toplam belleğinden fazla |
| Başlangıç | `_start` programı yerleştirir, iş parçacığı belleğini kurar, `main`'i çağırır | DOĞRULANDI: `src/compiler/native/driver.iyi:1135` |
| Değeri yazılı global değişkenler | `.data`/`.bss` bölümünde | DOĞRULANDI (E2) |
| Değeri hesaplanan global değişkenler, çekirdekle | İlk kullanımda, şununla korunarak: `src/iyi/prelude.iyi:12557` | DOĞRULANDI |
| Panik | Yazdırır, bekleyen `defer`leri çalıştırır, çıkar. Yığın çözme tablosu istemez | DOĞRULANDI: `src/iyi/prelude.iyi:12624` |
| Hatalar | Exception değil, birleşim tipinde değer | DOĞRULANDI: `SPEC.md:2229` |
| Sistem çağrıları | Linux'ta doğrudan, başka yerde kütüphaneyle | DOĞRULANDI |
| En küçük normal program | x86-64 Linux'ta release ile 234 KB (E15) | DOĞRULANDI |

Bunların ikisi gömülü kullanım için büyük kolaylık. **Hatalar değerdir ve panik yığını çözmez.** Yani C++'taki exception tabloları gibi kaldırılacak bir şey yok.

## Asıl soru

**iyi; çöp toplayıcı, işletim sistemi, bellek ayırıcı ya da normal çalışma ortamı olmadan program çalıştırabilir mi?**

**Evet. DOĞRULANDI**: 0.22.0 ile Cortex-M3'te (E2), 0.23 geliştirmeyle dışa verilen ara kod üzerinden Cortex-M3 ve RV32'de (E12). Böyle bir programın kullanabildikleri az: temel işlemler, işlevler, bloklar, yapılar, sınıf metotları, sınıf değişkenleri ve yanında getirdiği kütüphane.

Kullanamadıkları ve ne olduğu:

| Yapı | Yığın belleği olmadan | Kanıt |
|---|---|---|
| `yield` ve bloklar | Sorunsuz, yerine açılıyor, bellek ayrılmıyor | DOĞRULANDI: bir blok iki komut oldu |
| Yapılar, tuple'lar, değer birleşimleri | Sorunsuz olması bekleniyor | KISMEN DOĞRULANDI |
| `Class.new` | Derleniyor ve `malloc` çağırıyor | DOĞRULANDI (E6) |
| `Array`, `Hash`, metin oluşturma | `primitives.iyi` içinde yok, çekirdektekiler yığın belleği istiyor | DOĞRULANDI |
| Sabit metinler | Sorunsuz, flash'ta sabit | DOĞRULANDI (E2) |
| `group`, `spawn`, `sleep`, kanallar | Yok | DOĞRULANDI |
| Değeri hesaplanan sabit | **Sıfır**, başlangıç kodu programın `main`'ini çağırmazsa | DOĞRULANDI (E17) |

## Çalışma profilleri (ÖNERİ)

```mermaid
flowchart TD
  P[primitives.iyi<br/>herkes için ortak] --> H[Normal<br/>bugünkü çekirdek]
  P --> C[core<br/>sayılar, metin okuma, sabit diziler, bir hedefe yazdırma]
  C --> B[Bare-metal<br/>başlangıç, panik kancası, kesmeler]
  C --> R[RTOS<br/>RTOS'un görevleri ve kilitleri]
  C --> F[Bağımsız<br/>varsayım yok: çekirdekler, C kütüphaneleri]
  A[bellek ayırıcı: isteğe bağlı] -.-> B
  A -.-> R
```

| | Normal | Bağımsız | Bare-metal | RTOS |
|---|---|---|---|---|
| Giriş | `main` | Başkasının çağırdığı işlevler | Reset işleyicisi | RTOS'un bir görevi |
| Çöp toplayıcı | Var | Yok | Yok | Yok |
| Bellek ayırma | Serbest | Yok | Yok, ya da isteyen açar | Yok, ya da RTOS'un belleği |
| Panik | Mesaj, çıkış 1 | Kullanıcının tanımladığı işlev | Mesaj, sonra dur ya da yeniden başla | Görevi durdur ya da yeniden başla |
| Eşzamanlılık | iyi'ninki | Yok | Kesmeler | RTOS'unki |
| Kütüphane | `std` | `core` | `core` + HAL | `core` + tanımlar |

Normal profil değişmez. Çöp toplayıcı hiçbir yerden kaldırılmaz.

## Gömülü programlarda bellek (ÖNERİ)

Tercih ve yapılma sırasıyla:

1. **Statik.** Sınıf değişkenleri ve `StaticArray`. Boyutu bağlarken belli. Bugün çalışıyor.
2. **Çağrı yığını.** Yapılar, tuple'lar, `uninitialized StaticArray`. Bugün çalışıyor. Derinliği denetlenmiyor, aşağıya bak.
3. **Sabit boyutlu koleksiyonlar.** `FixedArray(T, N)`, `RingBuffer(T, N)`, `FixedString(N)`: yapılardan oluşan sıradan bir kütüphane. Dolunca büyümez, hata değeri döndürür.
4. **Havuzlar.** `Pool(T, N)` aynı boyda yerleri sabit sürede verip geri alır. Kesmeden kullanmak yalnızca kesme kapatılmışken güvenli.
5. **Açıkça seçilen bellek ayırıcı.** Program bir bölge belirtir, `Class.new` ancak o zaman kullanılır. İki türü değer: açılışta kurulum için hiç boşaltmayan basit ayırıcı, sonra genel bir ayırıcı.
6. **Çöp toplayıcı: planda yok.** TinyGo bir tane sunuyor ve davranışının öngörülemez olduğunu, çünkü her bellek ayırmanın bir toplama başlatabileceğini [kendi belgesinde](https://tinygo.org/docs/reference/usage/important-options/) söylüyor. Megabaytlarca belleği olan çipler için ileride yeniden düşünülebilir.

### `Class.new` ne yapmalı?

| Profil | Davranış |
|---|---|
| Bellek ayırıcı yok (varsayılan) | Derlerken reddedilir, satırı ve çözümü gösterilir ([03](03_LANGUAGE_REQUIREMENTS.md), P3) |
| Bellek ayırıcı seçilmiş | Onu çağırır. Bellek biterse, istenen boyutu yazan bir panik |

Yeri hazır: indirme adımı `malloc`'a dönmeden önce programın kendi ayırıcısını arıyor (`src/compiler/lower/primitives.iyi:1109`).

### Belleği kim boşaltacak?

Çöp toplayıcı yoksa kimse. iyi'de bunu yapabilecek bir sahiplik kuralı da yok. Bütün planın en derin açık sorusu bu. En sadeden en iddialıya üç cevap:

| | Sonucu |
|---|---|
| Hiç boşaltma (statik, yığın, havuz, açılışta basit ayırıcı) | Güvenli. Özenli firmware'lerin çoğu böyle yazılır. **Tavsiye edilen** |
| Açıkça `free` | Boşaltılmış belleği kullanma hatası, başka yerde bunu engelleyen bir dilde mümkün olur. Yalnızca `@[Unsafe]` modüllerde |
| Sahiplik ya da referans sayma | Rust ya da Swift ölçeğinde bir dil değişikliği. Kapsam dışı |

Yani iyi, C'nin sabit bellek kullandığı yerde C'nin yerini alabilir. Firmware boşaltılan bir yığın belleğine dayanıyorsa bunu henüz güvenli biçimde yapamaz. Bu sınır herkese açıkça söylenmeli.

## Söz vermeye değer garantiler

| Garanti | Nasıl sağlanır? |
|---|---|
| Gizli bellek ayırma yok | P3 ve nesnede tanımsız `malloc` olmadığını denetleyen bir test |
| RAM ve flash miktarı bağlarken belli | ELF'ten okunan boyutları derleme yazdırır |
| Yığın derinliği belli | İleride çağrı ağacı raporu. O zamana kadar çalışırken boyanmış yığınla ölçüm, MPU'su olan çipte koruma bölgesi |
| `main`'den önce yalnızca kopyalama ve sıfırlama | Hesaplanan sabitleri başlangıç kodu çalıştırır, bunun için programın `main`'ini çağırmalı (E17); ya da reddedilirler |

## Kabul ölçütleri

- `core` kütüphanesinin tamamı ARM ve RV32 için `--prelude empty` ile derlenir, panik işlevi dışında tanımsız sembol kalmaz.
- Boş bir bare-metal program, kesme tablosu hariç Cortex-M4'te 1 KB'tan az flash ve 64 bayttan az statik bellek kullanır.
- Bellek ayıran on programın her biri doğru satırda reddedilir.
- Deponun bütün normal testleri önceki sonucunu verir.

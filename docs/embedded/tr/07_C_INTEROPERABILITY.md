# 07. C ve C++ ile birlikte çalışma

Üretici SDK'larında yılların emeği ve çip hatalarına bulunmuş çözümler var. iyi onlara bağlanmalı, onları yeniden yazmamalı.

## Çalışanlar

| | Bulgu | Kanıt |
|---|---|---|
| iyi, C'yi çağırıyor | `lib X; fun f(...) : T; end` | Cortex-M3'te DOĞRULANDI (E4) |
| C, iyi'yi çağırıyor | En üst düzeydeki her `fun`, dışa açık bir C sembolü | DOĞRULANDI (E4) |
| Yapıları değerle geçme ve döndürme, küçük ve büyük | 0.22.0 ile ARM'da doğru | DOĞRULANDI (E4) |
| Kayan noktalı sayılardan oluşan yapılar | Çalıştırılmadı | ARM'da BİLİNMİYOR |
| Değişken sayıda argüman | Çalışıyor | DOĞRULANDI (E4) |
| İşlev işaretçileri, geri çağırma | `->f(Int32)` ve değişken yakalamayan proc'lar | 0.22'de DOĞRULANDI (E4), 0.23'te yardımcı ister (E14) |
| Değişken yakalayan closure'ı C'ye vermek | Bilerek, çalışırken reddediliyor | DOĞRULANDI: `src/iyi/prelude.iyi:96` |
| `lib` içinde enum, union, sıkıştırılmış yapı | Derleniyor | DOĞRULANDI |
| C'nin global değişkenleri | `lib` içinde `$ad : T` | DOĞRULANDI (E2'deki bağlayıcı sembolleri) |
| Statik kütüphaneler ve üretici nesneleri | Dış bağlayıcı alıyor | Nesneler için DOĞRULANDI |
| `@[Link("ad")]` | Normal programlar için kütüphane adı | DOĞRULANDI: `src/compiler/platform/linker.iyi:6` |

## Çalışmayanlar

| | Bulgu |
|---|---|
| 0.23'te 32 bit ARM ve RISC-V'nin C kuralları | YOK. Bilinmeyen mimarinin aldığı: `src/compiler/lower/c_abi.iyi:94`. wasm32 kurallarıyla yapılar adresle gidiyor, bu yanlış (E13) |
| C başlık dosyalarından tanım üretmek | YOK. `iyi bind` C başlıkları için değil Crystal kütüphaneleri içindi ve kaldırıldı: `src/compiler/command/removed.iyi:14` |
| C'nin makroları ve `static inline` işlevleri | Sembol değiller, onlara bağlanılamaz. CMSIS ve Pico SDK'nın büyük bölümü böyle |
| C bit alanları | `lib` içinde karşılığı yok |
| C++ | Ad kodlaması, sınıf ve exception yok. `extern "C"` sarmalayıcı ister. Planda yok |

### Çağrı kuralları düzelene kadar geçerli kural

B yolunda ([02](02_COMPILER_ARCHITECTURE.md)) ve wasm32 kurallarıyla C'ye **yalnızca sayı ve işaretçi** geç. ST'ninki gibi, ayar yapısına işaretçi alan üretici HAL'leri bu kuralla çalışır. Kural kaldırılmadan önce ABI testleri gelmeli.

Uygulanacak kurallar herkese açık: Arm'ın AAPCS32'si ve RISC-V psABI (ilp32). `CPass` bir yapının gidebileceği üç yolu zaten anlatıyor (`src/compiler/lower/c_abi.iyi:36`), yani bu tek dosyaya bir ekleme.

## Ara katman: pratik bir yol

```mermaid
flowchart LR
  A[iyi uygulaması] --> B[Tanımlar<br/>lib blokları] --> S[shim.c<br/>makroları ve inline işlevleri sarar] --> V[Üretici SDK'sı<br/>kendi derleme düzeni]
  V -->|geri çağırma| A
```

1. Üreticinin kodunu üreticinin derleme düzeni derler. Onun yerine geçilmez.
2. Küçük bir C dosyası, SDK'nın yalnızca makro ya da inline olarak sunduklarını dışa verir.
3. iyi'nin nesnesi, C girişi olan bir kütüphane gibi bağlanır.

İşin sırası da bu. İlk yararlı şey, **bir C projesinin içinde bir iyi nesnesi**. Bizden başlangıç kodu, bağlayıcı betiği ve HAL istemez.

## SDK SDK

| SDK | Nasıl derleniyor? | Giriş | iyi'ye ne gerekir? | Zorluk |
|---|---|---|---|---|
| CMSIS-Core | Başlık dosyaları, neredeyse hepsi inline | Yok | Ara katman ya da yeniden yazılan birkaç işlev: NVIC, SysTick, bariyerler | Düşük |
| STM32 HAL | C dosyaları | `main` | Tanımlar; yapılar işaretçiyle; *adla* geri çağırma (`HAL_UART_RxCpltCallback`), en üst düzeydeki `fun` bunu sağlar | Düşük ile orta |
| STM32 LL | Inline işlevler | `main` | Her işlev için ara katman, ya da register'ları iyi ile yazmak. Kazancı az | Değmez |
| Pico SDK | CMake, C ve assembly, çoğu inline | `main` | Ara katman, iyi nesnesi bir CMake kütüphanesi olarak | Orta |
| ESP-IDF | CMake bileşenleri, içinde FreeRTOS | `app_main`, bir görev | iyi nesnesi bir bileşen olarak; tanımlar; Wi-Fi yalnızca bu yolla | Orta |
| FreeRTOS | C dosyaları, çok makro | Görevler | Makrolar için ara katman, bkz. [08](08_BARE_METAL_AND_RTOS.md) | Orta |
| Zephyr | CMake, devicetree, üretilen makrolar | `main` | Her arayüz için ara katman; devicetree değerleri iyi'ye yalnızca C üzerinden ulaşır | Yüksek |

Üreticisi ESP-IDF'i CMake tabanlı ve bütün çip serilerini kapsayan bir çatı olarak anlatıyor ([tanıtım](https://developer.espressif.com/tags/esp-idf/)). Pico SDK da başlıkları, kütüphaneleri ve derleme düzenini bir arada veriyor ([README](https://github.com/raspberrypi/pico-sdk)). İkisi de derlemenin sahibi olmayı bekliyor. iyi orada konuk olmalı.

## Tanım üretici (ÖNERİ)

| Karar | Seçim |
|---|---|
| Çözümleyici | clang'in AST çıktısı (`-Xclang -ast-dump=json`), kendi C çözümleyicimiz değil |
| Yeri | Derleyicinin dışında ayrı bir araç |
| Çıktı | Depoya konan ve insanların okuduğu düz bir `lib` dosyası |
| Kapsam | İşlevler, yapılar, birleşimler, enum'lar, typedef'ler, sayı makroları |
| Kapsam dışı | Bit alanları, işlev gibi makrolar: ara katman için dosyanın sonunda listelenir |
| Denetim | Her boyut ve konum için `_Static_assert` içeren, üreticinin derleyicisiyle derlenen bir C dosyası |

Son satır en önemlisi. Yoksa düzen hataları ancak kart çökünce bulunur.

## Kabul ölçütleri

- 30 ABI durumu (1 ile 24 bayt arası boyutlar, karışık alanlar, kayan nokta, değişken argüman, geri çağırma), ARM'ın iki kayan nokta kuralında ve ilp32'de clang ile aynı sonucu verir.
- İçinde bir iyi bileşeni olan ESP-IDF projesi yalnızca `idf.py build` ile derlenir.
- Örneklerin kullandığı STM32 HAL bölümlerinin tanımları elle düzeltmeden üretilir ve denetimleri geçer.

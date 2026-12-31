# 12. Geliştirme yol haritası

**Süre varsayımı.** Tam zamanlı, deneyimli tek geliştirici. Sayılar ölçüm değil, tahmin. Yarı zamanlı ya da gömülü sistemleri bir yandan öğrenerek: iki ile dört katı. Derleyicinin sahiplerinden cevap bekleme süresi dahil değil.

**Sıra.** İstenen inceleme önce derleyici bölümünü öneriyordu. Bu plan bir noktada farklı: C ile *bağlanarak* çalışma (6a) erken geliyor, çünkü ucuz ve tek başına yararlı.

```mermaid
flowchart LR
  P0[0 İnceleme<br/>bitti] --> P1[1 Bağımsız derleme<br/>ve ara kodu dışa verme]
  P1 --> P2[2 Bellek ve<br/>düşük seviye özellikler]
  P1 --> P6a[6a C projesinde<br/>iyi nesnesi]
  P2 --> P3[3 ARM ve RISC-V]
  P3 --> P4[4 Başlangıç,<br/>ilk kart]
  P4 --> P5[5 core ve HAL]
  P5 --> P6b[6b Tanım üretici]
  P6b --> P7[7 RTOS]
  P7 --> P8[8 Başka çipler]
  P5 --> P9[9 Araçlar ve<br/>üretime hazırlık]
  P8 --> P9
```

## Karıştırılmaması gereken üç düzey

| Düzey | Anlamı | Ne zaman? |
|---|---|---|
| **En küçük kullanılabilir** | Tek kartta LED, düğme, seri port ve zamanlayıcı; tek komut; emülatör testleri; bellek ayırma yok | 4. aşamadan sonra |
| **Üretime hazır** | İki çip ailesi, CI'da donanım testi, satır numaralı hata ayıklama, kararlı sürümler, yazılı sınırlar | 9. aşamadan sonra, yalnızca listedeki çipler için |
| **Genel olarak C/C++ yerine** | Birçok üretici, güvenlik sertifikası, uzun süreli destek | Bu boyda hiçbir planda yok |

## Aşama 0. İnceleme ve yapılabilirlik

Bu belgelerle bitti. Açık kalanlar: proje sahiplerinin görüşü, donanımda deneme, büyük programlar.

## Aşama 1. Bağımsız derleme mimarisi

| | |
|---|---|
| 1. Amaç | Yığın belleği kullanmayan her iyi programı, tek ve yinelenebilir bir komutla ARM ya da RV32 için ELF olur |
| 2. Derleyici | Yalnızca düzeni bilinen hedeflerde `--emit ir`, iki 32 bit düzen ([02](02_COMPILER_ARCHITECTURE.md)). Kabul edilene kadar derleyicinin kaynağından derlenen bir araç |
| 3. Dil | Yok |
| 4. Çalışma ortamı | Adı konmuş bağımsız giriş: `--prelude empty` ve üstünde bir paket |
| 5. Kütüphane | `core`'un başlangıcı: sayılar, `times`, metin okuma, bir hedefe yazdırma |
| 6. Araçlar | iyi ara kodundan LLVM koduna, bilmediğini reddeden gerçek bir çevirici |
| 7. Neye bağlı? | Aşama 0 |
| 8. Riskler | Ara kod biçimi değişir, değişiklik kabul edilmez |
| 9. Zorluk | Orta; 4 ile 8 hafta |
| 10. Kabul | 30 program iki emülatörde de bilgisayardaki çıktıyı verir; çeviricide bilerek yapılan bir hata yakalanır |
| 11. Teslim | Çevirici, paket, CI'da testler |
| 12. Sonraki için | Proje sahiplerinden bir cevap, ne olursa olsun |

## Aşama 2. Bellek modeli ve düşük seviye özellikler

| | |
|---|---|
| 1. Amaç | Yanlışlıkla bellek ayıramayan ve neyin nereye konacağını söyleyebilen firmware kodu |
| 2. Derleyici | P3 (bellek ayırma reddi), P2 (bölüm, hizalama) |
| 3. Dil | İki işaret, volatile erişim için herkese açık bir ad (P1) |
| 4. Çalışma ortamı | Panik kancası, bellek ayırıcı kancası |
| 5. Kütüphane | `Register`, `FixedArray`, `RingBuffer`, `Pool`; `std/int` olduğu gibi |
| 6. Araçlar | P3 gelene kadar nesnede `malloc` denetimi |
| 7. Neye bağlı? | 1 |
| 8. Riskler | İşaretler anlaşma ister; hesaplanan sabitler (E17) |
| 9. Zorluk | Orta; 4 ile 6 hafta |
| 10. Kabul | [04](04_MEMORY_AND_RUNTIME_MODEL.md) ölçütleri tutar; her düzeyde volatile testleri |
| 11. Teslim | `core` 0.1, projeye iki öneri |
| 12. Sonraki için | Profilin belgesinde bellekle ilgili açık soru yok |

## Aşama 3. ARM Cortex-M ve RISC-V hedefleri

| | |
|---|---|
| 1. Amaç | clang'in davranışına göre denetlenen iki mimari |
| 2. Derleyici | `c_abi.iyi` içinde AAPCS32 ve ilp32 |
| 3. Dil | Yok |
| 4. Çalışma ortamı | compiler-rt yardımcıları bağlanır, RV32IMC'de zorlanmış atomik |
| 5. Kütüphane | Her mimaride kesmeleri kapatma |
| 6. Araçlar | clang'e karşı ABI testi üretici |
| 7. Neye bağlı? | 1 |
| 8. Riskler | ARM'ın kayan nokta çeşitleri, Cortex-M0+ atomik işlemleri |
| 9. Zorluk | Orta; 4 ile 6 hafta |
| 10. Kabul | 30 imza her ABI'de iki yönde geçer |
| 11. Teslim | Düzeyleriyle hedef tablosu |
| 12. Sonraki için | Emülatör testleri her değişiklikte çalışır |

## Aşama 4. Başlangıç kodu ve ilk kart

| | |
|---|---|
| 1. Amaç | İlk gerçek LED |
| 2. Derleyici | Yok |
| 3. Dil | Yok |
| 4. Çalışma ortamı | iyi ile reset, `.data`/`.bss`, kesme tablosu, hata işleyicisi |
| 5. Kütüphane | Tek çipin saatleri, GPIO, zamanlayıcı, UART |
| 6. Araçlar | Çip tanımından bağlayıcı betiği; dosya; yükleme; `mcu new`, `run`, `doctor` |
| 7. Neye bağlı? | 2, 3 |
| 8. Riskler | Donanımla ilk temas: açılış ROM'u, saatler, kablolar. **Planın en belirsiz adımı** |
| 9. Zorluk | Orta ile yüksek; 4 ile 8 hafta |
| 10. Kabul | LED, düğme ve seri port 1.000 yeniden başlatmada çalışır; yeni başlayan biri 15 dakikada yapar |
| 11. Teslim | İlk açık sürüm |
| 12. Sonraki için | **Devam ya da dur kararı.** Donanım yaklaşımın hatalarını gösterirse burada durup yeniden düşün |

## Aşama 5. Gömülü kütüphane ve HAL

| | |
|---|---|
| 1. Amaç | Baştan sona bir sensör projesi |
| 2. Derleyici | Modüller arası trait çağrısını ölç, pahalıysa özelleştirme iste |
| 3. Dil | Yok |
| 4. Çalışma ortamı | Yok |
| 5. Kütüphane | I2C, SPI, ADC, PWM, watchdog; beş sürücü |
| 6. Araçlar | SVD'den register üretici |
| 7. Neye bağlı? | 4 |
| 8. Riskler | Erken soyutlama, derinlik yerine genişlik |
| 9. Zorluk | Yüksek; 8 ile 12 hafta |
| 10. Kabul | On örnek; [10](10_TESTING_AND_BENCHMARK_STRATEGY.md)'daki donanım testleri geçer; örneklerde `@[Unsafe]` yok |
| 11. Teslim | HAL 0.1, İngilizce ve Türkçe rehber |
| 12. Sonraki için | Başka biri bununla bir şey yaptı |

## Aşama 6. C ve C++ SDK'ları

| | |
|---|---|
| 1. Amaç | 6a: üretici projesinde bir iyi nesnesi. 6b: üretilmiş tanımlar |
| 2. Derleyici | 3. aşamanın ötesinde yok |
| 3. Dil | Yok |
| 4. Çalışma ortamı | Kütüphane girişi: reset işleyicisi yok |
| 5. Kütüphane | CMSIS ve bir SDK için ara katman |
| 6. Araçlar | Denetimleriyle tanım üretici |
| 7. Neye bağlı? | 6a: 1. 6b: 3 |
| 8. Riskler | Inline işlevler ve makrolar, SDK sürümleri |
| 9. Zorluk | 6a düşük, 2 hafta. 6b orta, 6 ile 8 hafta |
| 10. Kabul | [07](07_C_INTEROPERABILITY.md) ölçütleri |
| 11. Teslim | İki örnek proje, üretici araç |
| 12. Sonraki için | ESP-IDF bileşeni çalışıyor |

## Aşama 7. RTOS

| | |
|---|---|
| 1. Amaç | iyi tarzında FreeRTOS görevleri, kuyrukları ve mutex'leri |
| 2. Derleyici | Görev için değişken yakalayan bloğu reddet, mümkünse derlerken |
| 3. Dil | Yok |
| 4. Çalışma ortamı | RTOS profili |
| 5. Kütüphane | `freertos` paketi, yalnızca statik nesneler |
| 6. Araçlar | Yığın raporları |
| 7. Neye bağlı? | 6 |
| 8. Riskler | iyi'nin görmediği veri yarışları |
| 9. Zorluk | Orta; 6 hafta |
| 10. Kabul | [08](08_BARE_METAL_AND_RTOS.md)'deki 24 saatlik test |
| 11. Teslim | ESP-IDF üzerinden Wi-Fi'li ESP32-C3 örneği |
| 12. Sonraki için | Örneklerden biri her gün kullanılıyor |

## Aşama 8. Başka mimariler ve çipler

| | |
|---|---|
| 1. Amaç | Bir çipin derleyici değişikliği değil, veri ve kütüphane olduğunu göstermek |
| 2. Derleyici | ARMv6-M atomik işlemleri; Espressif'in LLVM'iyle Xtensa; AVR yalnızca istenirse. Proje isterse kendi Thumb-2 üreticisi |
| 3. Dil | Yok |
| 4. Çalışma ortamı | Mimari paketleri |
| 5. Kütüphane | STM32F4, nRF52; ortak arayüz paketi |
| 6. Araçlar | Çip ekleme rehberi |
| 7. Neye bağlı? | 5 |
| 8. Riskler | Bakım yükü her çiple büyür |
| 9. Zorluk | Yüksek; bir çip ailesi 6 ile 10 hafta, kendi kod üreticisi 6 ay ve üstü |
| 10. Kabul | Bir çipi, ilkini yazmayan biri ekler |
| 11. Teslim | İki aile daha |
| 12. Sonraki için | Desteklenen her çipin bir sahibi var |

## Aşama 9. Araçlar, hata ayıklama, hazırlık

| | |
|---|---|
| 1. Amaç | Güvenilebilecek bir şey |
| 2. Derleyici | Ara kod boyunca satır bilgisi |
| 3. Dil | Yok |
| 4. Çalışma ortamı | Dosya ve satırla hata raporları |
| 5. Kütüphane | Sürümler, eskiyenler için kurallar |
| 6. Araçlar | CI'da donanım, boyut bütçeleri, hata ayıklama komutu |
| 7. Neye bağlı? | 5, 8 |
| 8. Riskler | Tek bakımcı |
| 9. Zorluk | Yüksek ve hiç bitmez. İlk hâli için 3 ay |
| 10. Kabul | Altı ay boyunca kullanıcıların bulduğu yanlış derleme yok; ölçümler herkese açık |
| 11. Teslim | Listedeki çipler için 1.0 |
| 12. Sonrası | Kullanıcılar belirler |

## Takvim

| Ay | Ulaşılan yer |
|---|---|
| 3 | 1'den 3'e aşamalar, 4'ün başı |
| 6 | 4 ve 6a, 5'in yarısı: **en küçük kullanılabilir** |
| 12 | 5 ve 6b, 7'nin başı |
| 18 | 7, bir çip ailesi daha ya da ilk kendi kod üreticisi; ikisi birden değil |
| 24 ve sonrası | İki üç çip ailesi için üretime hazır |

## Kart seçimi

| | Pico 2 (RP2350) | Pico (RP2040) | STM32 Nucleo-F4 | ESP32-C3 | nRF52840 DK |
|---|---|---|---|---|---|
| Çekirdek | Cortex-M33 **ve** RV32 | Cortex-M0+ | Cortex-M4F | RV32IMC | Cortex-M4F |
| Dışa verilen ara kodla | Beklenir; M33 kodu 0.22 ile üretildi, çalıştırılmadı | Atomik işlemler sorunlu (E5) | Çalıştırılana en yakın | Beklenir | Beklenir |
| Başlangıçtaki zorluk | Açılış bilgi bloğu | İkinci aşama açılış yükleyicisi | En düşük: flash'tan başlar | Üreticinin açılış yükleyicisi ya da dosya biçimi | Düşük |
| Üzerinde hata ayıklayıcı | Yok: ikinci kart ya da Debug Probe | Yok | Var, seri portla birlikte | Birçok kartta USB-JTAG | Var |
| Araçsız yükleme | Sürükle bırak (UF2) | Sürükle bırak | Sürücüye kopyala | esptool | Araçla |
| Emülatör | QEMU listesinde bulunamadı | Bulunamadı | QEMU'da akrabaları var (F405) | Espressif'in QEMU'su | Renode'da nRF52840 var |
| Wi-Fi | Yok (Pico 2 W: ayrı çip) | Yok | Yok | Var | Bluetooth |
| Önemi | Tek çevre birimi takımıyla iki mimari | Çok kullanıcı | Sanayi | IoT, çok kullanıcı | Düşük güç |

Fiyatlar değişir ve bakılmadı. DK bunların açık arayla en pahalısı.

**İlk kart: hata ayıklama aracıyla birlikte Raspberry Pi Pico 2.** Yaygın olduğu için değil. İkinci mimariyi aynı çevre birimleri, aynı HAL ve aynı kablolarla denemeyi sağladığı için. RISC-V'de bir şey çalışmazsa neden kart olmaz. Çipin çekirdekleri açılışta Cortex-M33 ile Hazard3 arasında seçilebiliyor ([ürün özeti](https://datasheets.raspberrypi.com/rp2350/rp2350-product-brief.pdf)).

Zayıf yanı, üzerinde hata ayıklayıcı olmadan ilk açılış. En kolay ilk günü isteyen bunun yerine **STM32 Nucleo** almalı. Plan onunla da yürür. Nucleo zaten 8. aşamada önerilen *ikinci üretici*.

**İkinci mimari:** aynı çipin RISC-V çekirdekleri, sonra başka üreticinin farklı bir RISC-V çipi olarak **ESP32-C3**.

**Hepsinden önce:** burada kullanılan iki emülatör.

### İlk kilometre taşında bulunması gerekenler

Derleyicinin çıktısı, ELF, bağlayıcı ayarı ve kaynağı, başlangıç kodu, yükleme adımları, kartın videosu ya da kaydı, hata ayıklayıcı bağlama anlatımı. Hepsi tek depoda, yabancı birinin yineleyebileceği biçimde.

## Birinci sprint

İki hafta. Derleyicide değişiklik yok.

| | İş | Ne zaman bitti sayılır? |
|---|---|---|
| 1 | E12'nin iki emülatör programıyla `iyi-mcu` deposu | `make test` ikisini de çalıştırıp çıktıyı karşılaştırır |
| 2 | Çeviriciyi yeniden yazmak: ara kodu çözümler, bilmediğini reddeder | Uydurma bir komut adıyla reddedilir |
| 3 | iyi kaynağının ve LLVM'in sürümünü sabitlemek, aracı derleyen betik | Temiz Linux'ta ve 8 GB artı takas alanı olan Mac'te çalışır (derleyiciyi derlemek burada 8 GB'tan fazlasını istedi) |
| 4 | 0.22'deki E2 gibi, 0.23 geliştirmede başlangıç ve kesme kullanımı iyi ile | ARM testinde C dosyası yok |
| 5 | Bugünkü hatayı (E13) *gösteren* beş ABI testi ve bir hesaplanan sabit (E17) | İlki beklenen hata olarak işaretli, sonuncusu yeşil |
| 6 | E12 eklenmiş olarak proje sahiplerine soru: kod üreticisi olmayan hedefler için `--emit ir` ister misiniz? | Gönderildi |
| 7 | Kartı ve hata ayıklama aracını sipariş etmek | |

6. iş, sonraki her şeyi değiştirebilir. Sonda değil, ilk günlerde gönderilmeli.

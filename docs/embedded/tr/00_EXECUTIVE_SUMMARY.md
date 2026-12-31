# 00. Yönetici özeti

*[English](../00_EXECUTIVE_SUMMARY.md)*

Konu: `iyilang/iyi` deposunun `510ea8d857` commit'i (29 Aralık 2026, 0.23.0'a giden yol) ve yayınlanmış derleyici 0.22.0.
Yöntem: Kaynak kod okundu ve iki derleyici de çalıştırıldı. Bütün deneyler (E1'den E17'ye) sonuçlarıyla birlikte [01](01_CURRENT_COMPILER_AUDIT.md#deneyler) numaralı belgede.
Derleyicide, çalışma ortamında, testlerde ve derleme düzeninde hiçbir şey değiştirilmedi.

## Belgelerde kullanılan kanıt etiketleri

| Etiket | Anlamı | İngilizcesi |
|---|---|---|
| **DOĞRULANDI** | Kaynak kodda görüldü ya da çalıştırılarak denendi | VERIFIED |
| **KISMEN DOĞRULANDI** | Bir bölümünün çalıştığı görüldü, tamamı kesin değil | PARTIALLY VERIFIED |
| **YOK** | Olmadığı kesin | NOT IMPLEMENTED |
| **BİLİNMİYOR** | Araştırma, çalıştırma ya da gerçek donanım gerekiyor | UNKNOWN |
| **ÖNERİ** | Bu belgelerin önerisi, henüz yok | PROPOSED |

Gerçek bir mikrodenetleyici kullanılmadı. "Çalıştı" denen her şey QEMU emülatöründe çalıştı.

## Ana sorunun cevabı

> iyi, uygulama geliştirme yönünü kaybetmeden, mikrodenetleyicilerde C ve C++ yerine geçebilecek taşınabilir ve öngörülebilir bir sistem diline nasıl dönüşebilir?

Bugünkü yapıyı değiştirerek değil, yanına işletim sistemi istemeyen bir **bağımsız profil** ekleyerek. Ayrıca yeni kod üreticileri yazmadan önce derleyicinin **ara koduna (IR) ikinci bir çıkış** vererek. Dilin ön yüzü, tip sistemi, ara kodu ve dilin büyük bölümü buna bugün hazır. Hedef desteği, bağlayıcı (linker), çalışma ortamı ve kütüphane hazır değil.

## Planı değiştiren bulgu

**iyi, LLVM'i bırakıyor.** İstenen inceleme LLVM'i ortak kod üreticisi sayıyordu. Bu 0.22.0 için doğruydu, 0.23.0 olacak derleyici için doğru değil:

- Karar alınmış ve yazılı: `SPEC.md:9442`. LLVM'e dayanan derleyici 0.24.0'da silinecek (`CONTRIBUTING.md:20`).
- Yeni derleyicinin yalnızca x86-64, AArch64 ve WebAssembly için kendi kod üreticisi var (`src/compiler/native/targets.iyi:41`). **DOĞRULANDI**
- Denenen bütün mikrodenetleyici hedeflerini reddediyor: `arm-none-eabi`, `thumbv7em-none-eabihf`, `riscv32-unknown-none-elf`, `avr-unknown-unknown` (E9). **DOĞRULANDI**

Yani 0.22.0 Cortex-M ve AVR kodu üretebiliyor, ardılı üretemiyor. 0.22.0'ın LLVM yoluna kurulan bir plan, kaldırılacağı tarih belli olan bir şeye dayanır.

**Çıkış yolu var.** Yeni derleyicinin ara kodu metin biçiminde ve LLVM'inkine çok yakın. 30 satırlık bir deneme betiği onu LLVM koduna çevirdi. Aynı iyi programı hem emülatördeki Cortex-M3'te hem de 32 bit RISC-V'de çalıştı (E12). Bu bir deney olarak **DOĞRULANDI**, ürün değil.

```mermaid
flowchart LR
  S[iyi kaynağı] --> F[Ön yüz<br/>bugün çalışıyor] --> L[Ara koda indirme<br/>bugün çalışıyor]
  L --> N[Kendi kod üreticileri<br/>x86-64, AArch64, wasm32]
  L -. ÖNERİ, E12'de gösterildi .-> X[Ara kodu dışa verme] --> V[Dış LLVM<br/>ARM, RISC-V, AVR]
  L -. ÖNERİ, sonra .-> T[Kendi Thumb-2 ve RV32 üreticileri]
  V --> E[Firmware ELF]
  T --> E
```

## Bugün ne çalışıyor?

| | 0.22.0 | 0.23 geliştirme sürümü |
|---|---|---|
| Çöp toplayıcı, işletim sistemi, bellek ayırıcı ve çalışma ortamı olmadan kod | DOĞRULANDI (E1, E2) | DOĞRULANDI (E10) |
| Cortex-M makine kodu | DOĞRULANDI (E1) | YOK; dışa verilen ara kodla DOĞRULANDI (E12) |
| RV32 makine kodu | YOK; elle düzeltilen LLVM koduyla DOĞRULANDI (E8) | YOK; dışa verilen ara kodla DOĞRULANDI (E12) |
| iyi ile yazılmış kesme işleyici ve `.data`/`.bss` hazırlığı | DOĞRULANDI (E2) | BİLİNMİYOR (yinelenmedi, E12'nin başlangıç kodu C) |
| Register'lara volatile erişim | DOĞRULANDI (E5) | DOĞRULANDI (E11) |
| ARM'da C çağırmak ve C'den çağrılmak | DOĞRULANDI (E4) | Değer olarak geçen yapılar wasm32 kurallarıyla yanlış gidiyor (E13) |
| Bunların belgelenmesi ya da proje tarafından desteklenmesi | Yok | Yok |

Küçük bir program (kesmeli ve taşma denetimli termostat) hız ayarında iyi ile 1.024, C ile 1.027 bayt tuttu. Boyut ayarında 736'ya 680 bayt (E3). Bu tek bir program. Dilin kendisinden gelen bir yük olmadığını gösterir, ama bir performans ölçümü değildir.

## Sorulan soruların cevapları

1. **Bugünkü mimari teknik olarak uygun mu?** Ön yüz, ara kod ve indirme adımı: evet, E10 ve E12 ile DOĞRULANDI. Kod üreticisi, bağlayıcı ve çalışma ortamı: yalnızca örnek alınabilir, hiçbiri olduğu gibi mikrodenetleyiciye yaramaz.
2. **Büyük bir yeniden yazım olmadan genişletilebilir mi?** Evet. Çalışma ortamı şimdiden ayrılabiliyor (`--prelude empty`), kod üreticisine de üç yerden giriliyor (`src/compiler/native/targets.iyi:3`). 32 bit için kendi kod üreticisini yazmak büyük bir iş, ama bir ekleme.
3. **En kritik beş engel.**
   1. 0.22.0'dan sonra derleyicide mikrodenetleyici hedefi yok ve LLVM gidiyor.
   2. Desteklenen bir bağımsız profil yok. Özel bir çekirdek reddediliyor (`src/compiler/loader.iyi:1400`), bu yüzden `primitives.iyi` üstündeki her şey elle kurulmalı.
   3. Çöp toplayıcı olmadan bir bellek modeli yok: `Class.new` sessizce `malloc` çağrısına dönüşüyor (E6).
   4. Kaynak koddan bir sembolü belirli bir bağlayıcı bölümüne koymanın yolu yok (E7). Kendi ELF bağlayıcısı da yalnızca 64 bit Linux programı yazıyor.
   5. Projeyle bir anlaşma yok. Belirtimde mikrodenetleyiciden söz edilmiyor. Kasım 2026'da seçilen yön (kendi kod üreticisi, dış araç yok) hangi çözümün kabul edileceğini belirler.
4. **Önce hangi dil özellikleri?** Zaten var olan işlemlerin üstüne herkese açık bir volatile/register tipi, bölüme yerleştirme, gömülü profilde "bellek ayırmak hatadır" kuralı ve seçilen hedefin C çağrı kuralları. Bkz. [03](03_LANGUAGE_REQUIREMENTS.md).
5. **Çalışma ortamı nasıl değişmeli?** Değişmemeli. Yanına ikinci, küçük bir ortam eklenir: çöp toplayıcı ve görev yöneticisi yok, panik kancası var, bellek ayırıcı isteğe bağlı. Bkz. [04](04_MEMORY_AND_RUNTIME_MODEL.md).
6. **LLVM ortak altyapı olabilir mi?** Teknik olarak evet, dışa verilen ara kodu okuyan *dış* bir araç olarak. Derleyicinin içinde hayır, proje buna karşı karar verdi. Bkz. [14](14_ARCHITECTURAL_DECISIONS.md), ADR-1.
7. **Önce hangi mimariler?** ARMv7-M/ARMv8-M Mainline (Cortex-M3, M4, M33), sonra RV32IMC. AVR ve Xtensa daha sonra. Cortex-M0+ için önce atomik işlemlere karar verilmeli.
8. **İlk donanım hangisi?** Önce emülatör, sonra hata ayıklama aracıyla birlikte Raspberry Pi Pico 2 (RP2350). Tek çipte hem Cortex-M33 hem RISC-V çekirdek var, böylece taşınabilirlik başka her şey sabitken denenir. İkinci kart ESP32-C3. Bkz. [12](12_DEVELOPMENT_ROADMAP.md#kart-seçimi).
9. **Üreticilerin SDK'ları nasıl kullanılır?** Bağlanarak. iyi, C işlevlerini bugün `lib` ile tanımlayabiliyor ve C'den çağrılabiliyor. Eksik olan, tanımları üreten bir araç ve her hedef için doğru çağrı kuralları. Bkz. [07](07_C_INTEROPERABILITY.md).
10. **C/C++ yerine geçmenin gerçekçi yolu?** Topluca değil. Önce C SDK'sı üstünde firmware'in uygulama katmanı, sonra birkaç çipin sürücüleri, sonra o çiplerde firmware'in tamamı iyi ile yazılır. Sertifikalı araç, üretici desteği ya da az bulunan çipler belirleyiciyse C ve C++ kalır.
11. **Tek kişi ne yapabilir?** Aşağıdaki tabloya bak.
12. **İlk sprint?** [12](12_DEVELOPMENT_ROADMAP.md#birinci-sprint): E12'yi derleyici deposunun dışında, emülatör testleriyle, tek komutla yinelenebilir hâle getirmek ve proje sahiplerine tek bir soru sormak.

### Tek kişi ne yapabilir?

Bunlar ölçüm değil, planlama tahmini. Tam zamanlı çalışan deneyimli bir geliştirici varsayılıyor. Gömülü sistemleri bir yandan öğrenen ya da akşamları çalışan biri iki ile dört katını düşünmeli.

| Süre | Gerçekçi | Gerçekçi değil |
|---|---|---|
| 3 ay | Ara kod yolu, paket olarak bağımsız profil, ARM ve RISC-V'de QEMU testleri, tek kartta LED, düğme ve seri port | Kendi kod üreticisi |
| 6 ay | Tek çipte GPIO, UART, zamanlayıcı, I2C, ADC; aynı örnekler RISC-V çekirdeklerinde; sabit bellek modeli; yükleme komutu | Birkaç çip ailesi |
| 12 ay | İkinci çip ailesi, üretilmiş tanımlarla C SDK'sına bağlanma, isteğe bağlı bellek ayırıcı, hata ayıklama rehberi, on belgeli örnek | Wi-Fi, USB host, sertifika |
| 18 ay | FreeRTOS tanımları, ESP-IDF üzerinden ESP32-C3, proje **isterse** ilk kendi Thumb-2 üreticisi | Rust ya da C ekosistemine yetişmek |

## Son değerlendirme

| | |
|---|---|
| **Teknik yapılabilirlik** | Küçük programlar için iki mimaride emülatörle gösterildi. Gerçek donanım, büyük programlar ve bellek ayıran her şey için bilinmiyor |
| **Mimari riskler** | Ara kod metni iç kullanım için (`; iyi-ir 1`), her commit'te değişebilir. Kendi kod üreticilerinde 64 bit sayıları 32 bite bölmenin örneği yok |
| **Zorluk** | Profil ve ara kod yolu için düşük, HAL ve araçlar için orta, 32 bit kendi kod üreticisi için yüksek |
| **Kritik bağımlılıklar** | Proje sahiplerinin onayı, kendi üreticiler gelene kadar dış LLVM, kararlı bir ara kod ya da bu iş için yapılmış bir dışa verme |
| **Önerilen sıra** | Anlaşma ve ara kodu dışa verme, bağımsız profil, tek çip, ikinci mimari, C SDK'ları, RTOS, başka çipler, kendi kod üreticileri |

Proje gömülü kullanıma **hazır değil**. İşin başlamasına hazır.

## Belgeler

| | |
|---|---|
| [01](01_CURRENT_COMPILER_AUDIT.md) | Derleyicinin bugünkü hâli, dosya referansları ve deneyler |
| [02](02_COMPILER_ARCHITECTURE.md) | Hedefler nasıl eklenir, beş yolun karşılaştırması |
| [03](03_LANGUAGE_REQUIREMENTS.md) | Dil özellikleri: var, kısmen var, yok |
| [04](04_MEMORY_AND_RUNTIME_MODEL.md) | Çalışma ortamı ve onsuz çalışma |
| [05](05_TARGET_AND_PLATFORM_ARCHITECTURE.md) | Mimari, çip, kart, profil |
| [06](06_HARDWARE_ABSTRACTION_LAYER.md) | HAL ve register'lar |
| [07](07_C_INTEROPERABILITY.md) | C ve üretici SDK'ları |
| [08](08_BARE_METAL_AND_RTOS.md) | Başlangıç, kesmeler, RTOS |
| [09](09_TOOLCHAIN_AND_DEBUGGING.md) | Derleme, yükleme, hata ayıklama |
| [10](10_TESTING_AND_BENCHMARK_STRATEGY.md) | Testler ve ölçümler |
| [11](11_COMPETITOR_ANALYSIS.md) | Diğerlerinden öğrenilecekler |
| [12](12_DEVELOPMENT_ROADMAP.md) | Aşamalar, donanım, ilk sprint |
| [13](13_RISKS_AND_TECHNICAL_DEBT.md) | Riskler |
| [14](14_ARCHITECTURAL_DECISIONS.md) | Önerilen kararlar ve seçenekleri |

## Kısa sözlük

| Terim | Anlamı |
|---|---|
| Bare-metal | İşletim sistemi olmadan, doğrudan donanımda çalışmak |
| IR (ara kod) | Derleyicinin kaynak kod ile makine kodu arasında kullandığı biçim |
| ABI | İşlevlerin birbirini çağırırken uyduğu kurallar: hangi değer hangi yerde taşınır |
| Register (çevre birimi) | Yazınca donanıma iş yaptıran özel bellek adresi |
| Volatile | Derleyicinin atlayamayacağı, birleştiremeyeceği bellek erişimi |
| Linker (bağlayıcı) | Derlenmiş parçaları tek programda birleştiren araç |
| HAL | Donanımı kolay kullanılır hâle getiren kütüphane katmanı |
| SDK | Çip üreticisinin verdiği hazır C kütüphanesi ve araçlar |
| RTOS | Mikrodenetleyiciler için küçük, zamanlaması belli işletim sistemi |
| GC | Kullanılmayan belleği kendiliğinden toplayan mekanizma |

# 10. Test ve ölçüm stratejisi

## Projenin kendi ölçüsü

Depo, her iddiayı bir *kapı* ile tutuyor: `bench/` içinde karşılaştırma yapan bir betik ve karşılaştırmanın başarısız olabildiğini kanıtlayan bilerek yapılmış bir bozma (`SPEC.md:9491`). Gömülü çalışma da böyle olmalı: **başarısız olduğu hiç görülmemiş bir test hiçbir şeyi kanıtlamaz.**

## Katmanlar

| Katman | Nerede çalışır? | Ne zaman? | Ne gerekir? |
|---|---|---|---|
| 1. Kod üretimi | Bilgisayar | Her değişiklikte | LLVM araçları |
| 2. clang'e karşı ABI | Emülatör | Her değişiklikte | QEMU, clang |
| 3. Programlar | Emülatör | Her değişiklikte | QEMU |
| 4. Çevre birimleri | Çipi modelliyorsa Renode | Her gün | Renode |
| 5. Donanım | Masadaki kart, sonra bir test makinesi | Yayından önce | Kart, hata ayıklama aracı |

## 1. Derleyici testleri

| Test | Neyi tutar? | Bugün |
|---|---|---|
| Hedefe derleme | Her deneme programı her hedef için derlenir | E1, E12 elle |
| Düzen | `sizeof`, `alignof`, `offsetof`, sıkıştırılmış olan ve olmayan 100 yapıda clang ile aynı | Birkaçı DOĞRULANDI |
| ABI | İki yönde 30 imza | 0.22'de altısı DOĞRULANDI (E4) |
| İşaretçiler | Adres alanının uçlarında aritmetik ve dönüştürme | Yapılmadı |
| Volatile | Eşit iki yazma iki kalır, atılan okuma kalır, sıra korunur; her iyileştirme düzeyinde | Bir durum için DOĞRULANDI (E5, E11) |
| Atomik | Komutu olan her çekirdekte kütüphane çağrısı yok, olmayanda reddedilir | Bilinen bir hata: Cortex-M0+'da `:monotonic` (E5) |
| Satır içi assembly | İşlenenler, bozulanlar; yanlış komut derlerken hata | Kısmen |
| Bölümler | Sembol, adı verilen bölümde | YOK |
| Gizli bellek ayırma yok | Nesnede tanımsız `malloc` yok | Bugün `llvm-nm` ile yapılabilir |
| Çevirici | Ara kodun her komutu, tipi ve yerleşik işlevi için bir karşılık var, ya da adıyla reddedilir. Bilinmeyen hiçbir zaman olduğu gibi geçmez | E12'nin betiği bilinmeyeni geçiriyor: **olduğu gibi kullanılmamalı** |
| Denetimli aritmetik | Taşma, her genişlikte ve her iyileştirme düzeyinde panik | `Int32` toplaması için DOĞRULANDI |

Karşılaştırmalı test bunların hepsinden değerli: girdisi olmayan ve bellek ayırmayan küçük rastgele programlar üret, bilgisayarın kendi kod üreticisinde ve emülatörde çalıştır, çıktıyı karşılaştır. Depoda kendi üreticileri için böyle araçlar var (`bench/native_amd64_gen.py`), oradan başlanabilir.

## 2. Emülatörler

| | Kapsadığı | Ne için? | Sınırı |
|---|---|---|---|
| QEMU, `lm3s6965evb` | Cortex-M3, seri port, SysTick | Temel testler. **Burada kullanıldı** | Eski çip, az çevre birimi |
| QEMU, `mps2-an386`, `mps2-an505` | Cortex-M4, Cortex-M33 | FPU ve ARMv8-M kodu | Üretici çevre birimi yok |
| QEMU, `netduinoplus2`, `olimex-stm32-h405` | STM32F405 | STM32 register'larına ilk bakış | Çevre birimlerinin bir bölümü |
| QEMU, `microbit` | Cortex-M0, nRF51 | ARMv6-M kodu | |
| QEMU, `virt` (riscv32) | RV32 | RISC-V temel testleri. **Burada kullanıldı** | Çip yok |
| Renode | Çevre birimleriyle birçok çip, betikle test | Donanımsız I2C, SPI ve sensör | Destek çipe göre değişir, tek tek bak |

QEMU'nun kartları [kendi belgesinde](https://qemu.readthedocs.io/en/master/system/target-arm.html), Renode'unkiler [kendi sayfasında](https://renode.readthedocs.io/en/latest/introduction/supported-boards.html). Renode'un RP2350 ya da ESP32-C3'ü yeterince modelleyip modellemediği BİLİNMİYOR, okunan sayfalarda ikisi de görülmedi. Espressif'in kendi çipleri için ayrı bir QEMU'su var (denenmedi).

**Emülatörün kanıtlamadıkları**: zamanlama, saatler, açılış ROM'u, flash bekleme süreleri, çip hataları, elektriksel davranış. Donanımın reddettiği erişimleri de kabul edebilir.

## 3. Donanım testleri

Her birinde kart kendini denetleyebilsin diye bir çıkış bir girişe bağlanır.

| | Senaryo | Geçme koşulu |
|---|---|---|
| GPIO | Çıkış girişe bağlı, 10.000 değişim | Hepsi görülür |
| UART | TX, RX'e bağlı, 256 baytın hepsi, üç hız | 115.200'de bir saat kayıpsız |
| SPI | MOSI, MISO'ya bağlı; sonra bir flash çipinin kimliği | Birebir |
| I2C | Bir sensörün kimliği; sonra kablo çekilir | Kimlik doğru; donma değil, hata değeri |
| ADC | Direnç ve kondansatör üzerinden bir PWM çıkışı | Belirtilen hata payı içinde |
| PWM | Zamanlayıcı girişiyle ölçülür | %1 içinde |
| Kesmeler | Bir pin 100.000 tane üretir | Belirtilen hızda hiçbiri kaybolmaz |
| DMA | Bellekten belleğe, sonra UART | Baytlar doğru, tamponun ötesi değişmez |
| Zamanlayıcı | Bilgisayarın saatine karşı on dakika | Kristalin payı içinde |
| Watchdog | Program bilerek durur | Yeniden başlar, nedeni raporlanır |
| Güç ve yeniden başlatma | Anahtarlı USB çoklayıcıyla 1.000 kez güç kesme | Hepsi açılır |

Güvenlik: Bunlar yalnızca USB gücü ve 3,3 V sinyal kullanır. Hiçbir testte şebeke gerilimi yok.

## 4. Performans ölçümleri

### Kurallar

1. Aynı algoritma, aynı tipler ve genişlikler, aynı çevre birimleri.
2. clang ve iyi için aynı LLVM sürümü. Böylece derleyicinin yaşı değil, dil ölçülür. GCC ikinci satır olarak verilir.
3. Aynı iyileştirme düzeyi: hem `-Oz` hem `-O3`.
4. **Taşma denetimi iki yönlü**: denetimli iyi, `__builtin_add_overflow` kullanan C'ye karşı; `&+` kullanan iyi, düz C'ye karşı.
5. Boyutlar bağlanmış ELF'ten, bölüm bölüm. Süreler emülatörden değil, donanımın döngü sayacından.
6. Kaynaklar, komutlar ve ham sayılar yayınlanır. iyi'nin kaybettiği sonuç da yayınlanır.

### Ne ölçülecek?

| | Nasıl? |
|---|---|
| Flash, statik RAM | `llvm-size` |
| Yığın | Boyanmış bellek, testten sonra en yüksek iz |
| Çalışma süresi | Cortex-M'de `DWT.CYCCNT`, RISC-V'de `mcycle` |
| Kesme gecikmesi | Pin girişi, pin çıkışı, lojik analizör; 10.000 örnek; ortalama değil, en kötü durum |
| Açılış | Resetten uygulamanın ilk komutuna |
| Enerji | Arada uyuyan bir sensör programında güç ölçer, yalnızca göreli değerler |

Programlar: LED, termostat, CRC-32, FIR filtresi (tam sayı ve kayan nokta), Modbus RTU çözümleyici, JSON benzeri biçimleme, kesme ile ana döngü arasında kuyruk. C++ sürümleri alanın alışılmış tarzıyla yazılır: exception ve RTTI yok.

### Şimdiye kadarki sonuçlar

| Program | Ayar | iyi 0.22 | C, clang 18 |
|---|---|---|---|
| Taşma denetimli termostat, Cortex-M3 | Hız | 1.024 bayt | 1.027 bayt |
| | Boyut | 736 (`-Oz`) | 680 (`-Os`) |

Tek program, tek çekirdek, iki farklı LLVM sürümü, `.text`+`.data`+`.bss`. **Hız hiç ölçülmedi. Bundan üstünlük sonucu çıkarılamaz.**

## Stratejinin kendi kabul ölçütleri

- Bir değişiklik önerisi, 1'den 3'e katmanlardan on dakika içinde cevap alır.
- Her katmanın, yakaladığı gösterilmiş en az bir bilerek yapılmış hatası var.
- Ölçüm sayfası tek komutla üretilir.

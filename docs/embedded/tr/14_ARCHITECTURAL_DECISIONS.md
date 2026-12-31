# 14. Mimari kararlar

Hepsi **ÖNERİ**. Hiçbiri iyi'nin sahipleriyle konuşulmadı. "Projeye bağlı" yazanlar onların onayını ister.

## ADR-1. Mikrodenetleyici kodu nasıl üretilecek?

**Durum.** LLVM, yazılı ve uygulanan bir kararla 0.23.0'da derleyiciden çıkıyor (`SPEC.md:9442`). Mikrodenetleyici için kendi kod üreticisi yok.

**Karar.** iyi'nin ara kodunu dışa ver ve derleyicinin dışında LLVM koduna çevir. Proje isterse kendi Thumb-2 ve RV32 üreticileri sonra gelir ve bu yolla denetlenir.

**Seçenekler.**

| | Neden değil? |
|---|---|
| 0.22.0'da kalmak | Düzeltme yok, gelecek yok; yalnızca ARM ve AVR |
| LLVM'i geri koymak | Crystal ve LLVM'i iyi nedenlerle çıkaran Kasım 2026 kararını geri alır |
| Önce kendi kod üreticileri | İlk sonuçtan önce aylar ve karşılaştıracak bir şey yok |
| C üretmek | Gerçek bir seçenek: kararlı çıktı, Xtensa dahil her üreticinin derleyicisi. Bedeli yeni bir üretici; C'nin tanımsız davranışlarından bilerek kaçınmak; `#line` ile hata ayıklama. **Ara kod yolu reddedilir ya da kararsız çıkarsa yedek bu** |
| Çipte WebAssembly | C ile yazılmış bir ana program ve çok daha fazla bellek ister |

**Sonuçları.** Gömülü geliştirici LLVM kurmak zorunda, sıradan iyi kullanıcısı değil. Çevirici ara kodu izlemek zorunda.

**Kanıt.** E12. **Projeye bağlı:** evet, desteklenen bir `--emit ir` için.

## ADR-2. Gömülü destek nerede duracak?

**Karar.** Kendi deposunda ve paketlerinde. Derleyici yalnızca hiçbir paketin yapamayacağını alır: düzenler, çağrı kuralları, işaretler, hata mesajları.

**Neden.** Derleyicinin kuralları, CI'ı ve sürüm düzeni başka tür bir programa göre. Ayrılığın işe yarayabildiğini TinyGo gösteriyor.

**Sonucu.** Projenin daha az ilgisi, hızla yanılma özgürlüğü.

| Derleyici deposu | `iyi-mcu` deposu | İleride, ayrı paketler |
|---|---|---|
| `platform/target.iyi`: hedef adları | Çevirici, derleme aracı | Çip HAL'leri |
| `ir/layout.iyi`: iki düzen | `core` kütüphanesi | Kartlar |
| `lower/c_abi.iyi`: iki ABI | ARM ve RISC-V başlangıç kodu | Sürücüler |
| Bölüm ve hizalama işaretleri | Çip ve kart tanımları | `freertos` |
| Bellek ayırmanın reddi | Emülatör ve donanım testleri | HAL arayüzleri |

Önerilen en küçük düzen:

```text
iyi-mcu/
  core/          sayılar, sabit koleksiyonlar, biçimleme
  arch/arm/      reset, kesme tablosu, kesmeler
  arch/riscv/
  chips/rp2350/  chip.toml, register'lar, HAL
  boards/pico2/  board.toml, adlar
  tool/          mcu komutu, çevirici
  examples/
  test/          emülatör, donanım
```

Bir çip, yazarı dışında bir sahibi olunca kendi deposuna taşınır.

## ADR-3. Mikrodenetleyicide çöp toplayıcı yok

**Karar.** Varsayılan statik bellek ve çağrı yığını. Bellek ayırıcı yalnızca program adını verirse. Çöp toplayıcı yok.

**Seçenekler.** Küçük bir çöp toplayıcı: duraklamaları öngörülemez. Referans sayma: derleyici ve dil değişikliği.

**Sonucu.** `std`'nin büyük bölümü kullanılamaz. Normal programların çöp toplayıcısına dokunulmaz.

**Projeye bağlı:** bellek ayırmanın reddi (P3).

## ADR-4. Volatile, erişimin özelliğidir

**Karar.** Bir `Register` tipi ve projeden istenen, `Pointer` üstünde herkese açık volatile okuma ve yazma. Anahtar sözcük ve volatile değişken yok.

**Neden.** C'nin deneyimi: değişkendeki `volatile`, hangi erişimin önemli olduğunu gizler. Temel işlem var ve çalışıyor (E5, E11).

## ADR-5. Derleyici çip bilmez

**Karar.** Mimariler ve çağrı kuralları derleyicide, çipler ve kartlar paketlerde veri ve kod olarak.

**Sonucu.** `iyi build --board` yok, bunu derleme aracı yapar.

## ADR-6. Üretici SDK'larına bağlanılır, yeniden yazılmaz

**Karar.** Wi-Fi, USB, telsiz ve RTOS için iyi, üreticinin derlemesinde konuk olur. GPIO, UART, zamanlayıcı, I2C, SPI ve ADC iyi ile yazılır; küçüktürler ve kullanıcının dokunduğu yer oradır.

**Sonucu.** İki derleme biçimi: tam program ve kütüphane. İkisi de baştan.

## ADR-7. Kendi RTOS'umuz ve görev yöneticimiz yok

**Karar.** Önce FreeRTOS tanımları. `group` ve `spawn` mikrodenetleyicide yok.

**Neden.** Projenin kendi kuralı: modeli taşıyamayan platform, taklit yerine hiçbir şey almaz.

## ADR-8. İlk donanım

**Karar.** İki emülatör, sonra hata ayıklama aracıyla Raspberry Pi Pico 2, sonra onun RISC-V çekirdekleri, sonra ESP32-C3, sonra bir STM32.

**Seçenek.** Üzerindeki hata ayıklayıcı için önce STM32 Nucleo. Elinde ikinci bir kart olmayan için doğru. Plan değişmez.

**Seçilmeyen.** RP2040: Cortex-M0+ çekirdeğinde atomik komutlar yok (E5). Sonra gelebilir.

## ADR-9. Arayüzler ikinci çipten sonra

**Karar.** İki üreticinin iki çip ailesinde HAL olana kadar ortak HAL arayüzü yok.

**Neden.** Tek çipten çıkarılan arayüz yalnızca o çipi anlatır.

## ADR-10. İddialar ölçüm ister

**Karar.** "C'den küçük", "hızlı", "güvenli" sözleri ancak başkalarının yineleyebileceği bir program, bir komut ve bir sayıyla söylenir. iyi'nin kaybettikleri de dahil.

**Neden.** Derleyici projesinin de alışkanlığı bu: README'si her sayının arkasındaki komutu adıyla veriyor.

## Açık bırakılan kararlar

| | Ne gerekiyor? |
|---|---|
| Profilin temel kütüphanesi `std`'nin ne kadarını paylaşabilir? | `std/int` kullanılabiliyor (E16), diğerleri denenmeli |
| Varsayılan `-Oz` mi `-O2` mi? | Ölçümler |
| Varsayılan probe-rs mi OpenOCD mi? | Mac, Linux ve Windows'ta deneme |
| İşlevleri derlerken çalıştırmak | Makroların yetmediği bir kullanım |
| AVR hiç olsun mu? | Talep. 16 bit işaretçiler kütüphanenin çoğuna dokunur |

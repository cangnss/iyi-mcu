# 05. Hedef ve platform mimarisi

## Kolayca karıştırılan on şey

| Kavram | Örnek | Kim bilmeli? | Bugün |
|---|---|---|---|
| İşlemci mimarisi | ARMv7E-M, RV32IMC | Derleyici | Yalnızca adı: `src/compiler/platform/target.iyi:17` |
| Hedef adı (triple) | `thumbv7em-none-eabihf` | Derleyici | Çözümleniyor, mikrodenetleyicilerin hepsi sonra reddediliyor |
| ABI | AAPCS yazılımla ya da donanımla kayan nokta, ilp32 | Derleyici | Dört tane, 32 bit ARM ya da RISC-V yok: `src/compiler/lower/c_abi.iyi:89` |
| Çip ailesi | STM32F4, RP235x | Çip paketi | YOK |
| Çip modeli | STM32F401RE: 512 KB flash, 96 KB RAM | Çip paketi | YOK |
| Kart | Nucleo-F401RE: LED PA5'te | Kart paketi | YOK |
| BSP | Kartın LED'i, düğmesi ve seri portu için adlar; saat ayarı | Kart paketi | YOK |
| HAL | `Pin`, `Uart`, `I2c` | Ortak arayüzler üstünde çip paketi | YOK |
| RTOS | FreeRTOS, Zephyr | RTOS paketi | YOK |
| Araçlar | LLD, picotool, probe-rs | Derleme aracı | YOK |

**Çizgi üçüncü satırdan sonra çekilir.** Derleyici mimarileri ve çağrı kurallarını öğrenir. Çip ve kartla ilgili her şey, paketlerdeki veri ve kütüphanelerdir. Bu, var olana uyuyor: derleyicinin çip kavramı yok, `iyi.mod` sürümlü paketleri zaten taşıyor, derleme bayrakları zaten kod seçiyor.

```mermaid
flowchart BT
  subgraph Derleyici
    ISA[Mimari] --> TT[Hedef adı] --> ABI
  end
  subgraph Paketler
    CORE[core kütüphanesi] --> HALT[HAL arayüzleri]
    HALT --> CHIP[çip: rp235x, stm32f4, esp32c3]
    CHIP --> BOARD[kart: pico2, nucleo-f401re]
    DRV[sürücüler: sensör, ekran] --> HALT
    RTOS[freertos, zephyr] --> CORE
  end
  ABI --> CORE
  BOARD --> APP[Uygulama]
  DRV --> APP
```

Bir sürücü yalnızca arayüzlere bağlıdır, hiçbir zaman bir çipe değil. Uygulama bir kart adı verir, kendi donanımı varsa çip adı.

## Derleyiciyle uyumlu mu?

| İhtiyaç | Bulgu |
|---|---|
| Mimariye göre kod seçmek | `{% if flag?(:x) %}`. Bayraklar hedef adından (`src/compiler/platform/flags.iyi:8`) ve `-D` ile gelir. DOĞRULANDI |
| Çipe göre kod seçmek | `-D rp2350` her bayrak gibi çalışır. `-D`'nin varlığı DOĞRULANDI |
| Arayüz olarak trait | Soyut metotlu `trait`, tanımlandığı yerde denetleniyor. Modül içindeki genel çağrı özelleştiriliyor (R-4). Modüller *arası* trait çağrısının firmware'de dolaylı çağrıya mal olup olmadığı BİLİNMİYOR, ölçülmeli. Belirtim, sözlük geçirildiğini söylüyor: `SPEC.md:53` |
| Paketler | `iyi.mod`, en düşük uygun sürüm seçimi, sağlama toplamları. DOĞRULANDI |
| Mimari içi özellikler | `--mattr` ve `--mcpu` 0.23'te kodu değiştirmiyor. Dışa verilen ara kodla LLVM'e verilir |

Üçüncü satır önemli. Her pin yazımında dolaylı çağrı yapan bir HAL, C ile karşılaştırmayı kaybeder. Belirtimde bir çıkış öneriliyor: `@[Monomorphize]`. Ek B'de tavsiye olarak geçiyor.

## Tanımlar veri olarak (ÖNERİ)

Her çip ve her kart için, derleme aracının okuduğu bir dosya. TOML seçildi, çünkü standart kütüphanede okuyucusu var (`src/std/toml.iyi`).

```toml
# chips/rp2350.toml            ÖNERİ
name   = "rp2350"
family = "rp235x"

[[core]]
name   = "arm"
triple = "thumbv8m.main-none-eabihf"
cpu    = "cortex-m33"

[[core]]
name   = "riscv"
triple = "riscv32-none-elf"
cpu    = "hazard3"

[memory]
flash = { origin = 0x10000000, length = "4M" }
ram   = { origin = 0x20000000, length = "512K" }

[image]
kind  = "uf2"
block = "rp2350"    # açılış ROM'unun aradığı bilgi bloğu
```

```toml
# boards/pico2.toml            ÖNERİ
chip  = "rp2350"
flash = "picotool"

[pins]
led = 25
```

Araç bunlardan bağlayıcı betiğini, LLVM seçeneklerini ve yükleme komutunu çıkarır. Buradaki değerler örnek içindir. Dosya yazılırken her biri çipin veri sayfasından alınmalı.

## Çalışma profili ayrı bir eksen

`--profile bare | rtos | freestanding` çalışma ortamını seçer ([04](04_MEMORY_AND_RUNTIME_MODEL.md)), kart ise çipi. `pico2` ile `bare` ve `pico2` ile `rtos`, HAL'in her satırını paylaşır.

## Mimarilerin sırası

| | Neden burada? | Başlıca engel |
|---|---|---|
| 1. ARMv7-M, ARMv7E-M (Cortex-M3, M4) | En yaygını, emülatörü var, burada DOĞRULANDI | LLVM üzerinden yok |
| 2. ARMv8-M Mainline (Cortex-M33) | İlk kart | Bazı çiplerde açılışta güvenli mod |
| 3. RV32IMC(A) | Taşınabilirlik testi, sade komut seti, burada emülatörde DOĞRULANDI | Kesme girişi, A eklentisi olmadan atomik işlemler |
| 4. ARMv6-M (Cortex-M0, M0+) | RP2040 ve ucuz çipler | Karşılaştırıp değiştirme yok. Volatile için `:not_atomic` şart (E5) |
| 5. Xtensa (ESP32, S3) | Yaygın kartlar | Espressif'in LLVM kopyası gerekir, iki farklı register penceresi kuralı var |
| 6. AVR | Arduino Uno | 16 bit işaretçi ve ayrı flash adres alanı, her yerde `Int32` pahalı. 0.22 nesne üretti, hiçbir şey çalıştırılmadı |
| İşletim sistemsiz Cortex-A, RV64 | Farklı bir sorun: MMU, önbellek | Bu planda yok. Linux ile AArch64 zaten destekleniyor |

## Kabul ölçütleri

- Bilinen bir mimarinin yeni çipini eklemek, derleyicide ve `core`'da hiçbir dosyayı değiştirmez.
- Tek bir uygulama kaynağı, yalnızca kart adı değişerek iki farklı mimarideki çip için derlenir.
- Bilinmeyen kart, pin ya da profil, bilinenlerin listesiyle reddedilir.

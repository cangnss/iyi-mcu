# 06. Donanım soyutlama katmanı (HAL)

DOĞRULANDI yazmayan her şey **ÖNERİ**.

## Üç katman

```mermaid
flowchart LR
  A[Uygulama, sürücüler] --> T[Arayüzler<br/>OutputPin, InputPin, SerialWriter, I2cBus, SpiBus, Delay]
  T --> H[Çip HAL'i<br/>Pin, Uart, I2c]
  H --> R[Register'lar<br/>SVD'den üretilir]
  R --> M[(Belleğe eşlenmiş donanım)]
```

| Katman | İçinde ne var? | Nerede? |
|---|---|---|
| Register'lar | Bir çipin adresleri ve alanları, üretilmiş | Çip paketi |
| HAL | Bir çevre birimini kuran ve kullanan tipler | Çip paketi |
| Arayüzler | Bir sürücünün her çipten bekleyebileceği | Tek küçük ortak paket |

Arayüz ve çip ayrımı Rust'ın `embedded-hal` projesinden alındı. Onun amacı, bir kez yazılan sürücünün birçok platformda çalışması ([depo](https://github.com/rust-embedded/embedded-hal)).

## Register'lar

| İhtiyaç | Bulgu |
|---|---|
| Volatile davranış | DOĞRULANDI: her erişim, sırasıyla, tek komut olarak korunuyor (E1, E5, E11) |
| Gizli maliyet yok | DOĞRULANDI: bir register yazımı iki ya da üç komut, C ile aynı. Çağrı ve bellek ayırma yok (E1) |
| Genişlik | 32 bit DOĞRULANDI. 8 bit RISC-V denemesinde (E8) DOĞRULANDI, 16 bit BİLİNMİYOR |
| Yapı olarak düzen | `lib` yapılarında C düzeni ve `offsetof` var (DOĞRULANDI). Ama alan okumak volatile değil, sıradan erişim. **Çevre birimlerini `lib` yapılarıyla eşleme** |
| Bit alanları | Dilde yok. Üretilmiş metotlar kullan |
| Bellek bariyerleri | `asm("dsb" ::: "memory" : "volatile")` ARM'da DOĞRULANDI. Derleyicide `fence` işlemi var: `src/compiler/lower/primitives.iyi:728` |
| Atomik kurma ve silme | Çipin kendi kurma/silme register'larını kullan (RP2350, STM32 `BSRR`). Yoksa kesmeleri kapat |
| Hizalama | Adresten doğal olarak gelir |

Volatile erişim, sıradan bellek için bariyer değildir. DMA tamponu yazıldıktan sonra ve aktarım başlamadan önce bariyer ister.

### Üretilen register'lar

Üreticiler çiplerini SVD dosyalarında tarif eder. Bir araç bunlardan iyi kodu yazar:

```crystal
# ÖNERİ: üretilmiş kod
struct Sio
  BASE = 0xd0000000_u64

  def self.gpio_out_set : Register
    Register.new(BASE + 0x14_u64)
  end
end
```

Alanlar, küçük sayı ya da enum alıp veren metotlar olur. Üretilen kod `--release` ile sabitlere inmeli. Testi, komutları C'ninkiyle karşılaştırmaktır.

### Kesmeye karşı güvenli erişim

Bir kesmenin de dokunduğu register'ı ya da değişkeni okuyup değiştirip yazmak yarış durumudur. iyi'nin `Share` kuralları *görevler* arasındaki yarışları denetler (`SPEC.md:3006`), kesmelerden habersizdir. YOK ve varmış gibi söylenmemeli.

İlk sürümler için öneri: `Interrupts.masked { ... }`. Bir işleyiciyle paylaşılan durum, yalnızca böyle bir blokla erişilen bir tipte dursun. İleride: denetime, dışa açık bir işleyicinin ayrı bir birim olduğu öğretilir.

## Arayüzler

```crystal
# ÖNERİ
pub trait OutputPin
  abstract def set(on : Bool) : Nil
end

pub trait I2cBus
  abstract def write(address : UInt8, bytes : Bytes) : Nil | I2cError
  abstract def read(address : UInt8, into : Bytes) : Nil | I2cError
end
```

Hatalar, iyi'nin her yerinde olduğu gibi cevabın tipinde yer alır. C'nin durum kodlarına göre gerçek bir üstünlük: derleyici çağırana hatayı baktırır.

## Bir uygulama nasıl görünmeli?

Amaç, projenin hedefinden geliyor: yeni başlayan biri kullanabilsin.

```crystal
# ÖNERİ: bu adların hiçbiri yok
import board::{LED, BUTTON}
import mcu/pin::{Pin}
import mcu/time::{wait}

led    = Pin.output(LED)
button = Pin.input(BUTTON)

loop do
  led.set(button.pressed?)
  wait 10
end
```

İçinde register, adres ve `@[Unsafe]` yok. Güvensiz modüller paketlerin içinde.

## Çevre birimleri nereye ait?

| | Ortak paketteki arayüz | Kim yazar? | Ne zaman? |
|---|---|---|---|
| GPIO | `OutputPin`, `InputPin` | Çip | İlk |
| Zamanlayıcı, bekleme | `Delay`, `Clock` | Çip; SysTick Cortex-M'lerde ortak | İlk |
| UART | Bayt üstünde `Reader`, `Writer` | Çip | İlk |
| Kesmeler | Yok, çok farklı | Mimari paketi (NVIC, PLIC) | İlk |
| Watchdog | `Watchdog#feed` | Çip | İlk UART ile |
| I2C, SPI | `I2cBus`, `SpiBus` | Çip | İkinci |
| ADC, PWM | `AnalogInput`, `PwmOutput` | Çip | İkinci |
| DMA | Başta yok, HAL'in içinde | Çip | Üçüncü |
| Flash, RTC | Küçük arayüzler | Çip | Üçüncü |
| CAN | Ayrı paket | Çip | İstenince, sanayi için önemli |
| DAC | `AnalogOutput` | Çip | İstenince |
| USB cihazı | Başta yalnızca seri port | Çip, ya da TinyUSB gibi bir C kütüphanesi | Seri dönüştürücüsü olmayan kartlarda erken, çünkü hata mesajları buradan geçer |
| Ethernet, Wi-Fi | Yok | Üreticinin C kütüphaneleri | [07](07_C_INTEROPERABILITY.md) üzerinden |

**iyi'nin standart kütüphanesinde değil.** Bunların hiçbiri `src/std` içine ait değil. Arayüz paketi, iki farklı üreticinin iki çip ailesi onu kullandığında resmî olmayı isteyebilir.

## Erken soyutlamadan kaçınmak

İlk çipin HAL'ini arayüz olmadan yaz. İkincisini yaz. Sonra ikisinde aynı çıkanı arayüz yap. Tek bir çipten çıkarılan arayüz yalnızca o çipi anlatır.

## Kabul ölçütleri

- Pin sabitse `led.set(true)`, release ayarında C SDK'sının yerine açılan çağrısıyla aynı sayıda komuta derlenir.
- Bir I2C sensör sürücüsü, farklı üreticilerin iki çipinde değişmeden çalışır.
- Yalnızca HAL kullanan uygulama `@[Unsafe]` olmadan derlenir.
- Çipte olmayan pin reddedilir; pin sabitse derlerken.

# iyi-mcu

*[English](README.md)*

[iyi](https://iyi.dev) ile mikrodenetleyici programları: altında işletim sistemi, çöp toplayıcı ve C yok.

> **Erken bir deneme.** Programlar üç farklı işlemci türünde, emülatörde çalışıyor. Raspberry Pi Pico 2 için derleniyor, ama gerçek kartta henüz denenmedi.

```crystal
struct Oven
  @@heat : Int32 = 285

  def self.warm(by : Int32) : Nil
    @@heat = @@heat + by
  end

  def self.heat : Int32
    @@heat
  end
end

6.times do |i|
  Oven.warm 5
  print "step "
  print i + 1
  puts Oven.heat > 300 ? ": lamp on" : ": lamp off"
end
```

## Dene

Mac'te:

```bash
brew install llvm lld qemu
./mcu setup
./mcu run examples/thermostat.iyi
./mcu run examples/temperature.iyi qemu-rv32
```

Debian ya da Ubuntu'da ilk satır şu: `sudo apt install clang lld llvm qemu-system-arm qemu-system-misc git curl`.

`setup` bir kez çalıştırılır. İndirmelerden sonra yaklaşık bir dakika sürer ve 7 GB'a kadar bellek kullanır. Bilgisayarında iyi kurulu olması gerekmez, kuruluysa ona dokunulmaz.

| Komut | Ne yapar? |
|---|---|
| `./mcu run PROGRAM.iyi [KART]` | Programı derler ve çalıştırır |
| `./mcu build PROGRAM.iyi [KART]` | Derler, ne kadar yer kapladığını söyler |
| `./mcu listen` | USB'deki kartın yazdıklarını gösterir |
| `./mcu test` | Bütün testleri bütün kartlarda çalıştırır |
| `./mcu doctor` | Hangi araçların eksik olduğunu söyler |
| `./mcu boards` | Kartları listeler |

| Kart | İşlemci |
|---|---|
| `qemu-cortex-m3` (kart yazılmazsa bu) | ARM Cortex-M3, emülatörde |
| `qemu-cortex-m33` | Pico 2'deki tür olan ARM Cortex-M33, emülatörde |
| `qemu-rv32` | 32 bit RISC-V, emülatörde |
| `pico2` | Raspberry Pi Pico 2, gerçek kart. **Henüz denenmedi** |

## Pico 2'de LED yakmak

```crystal
led = Pin.output(LED)

while true
  led.toggle
  wait 500
end
```

```bash
./mcu run examples/blink.iyi pico2
```

İlk seferde USB kablosunu takarken kartın BOOTSEL düğmesini basılı tut. Program karta kopyalanır, kendiliğinden başlar ve `puts` ile yazdıkları terminalde görünür. Sonraki yüklemelerde düğme gerekmez: `./mcu run`, çalışan programdan yerini bırakmasını ister.

`./mcu listen`, kartta zaten bulunan programın yazdıklarını gösterir. Dinleyen yokken son bir kilobayt saklanır.

| Programda | Ne yapar? |
|---|---|
| `Pin.output(25)` | Açıp kapatılan pin: `on`, `off`, `toggle`, `set(true)`. `LED` kartın üzerindeki ışıktır |
| `Pin.input(15)` | Pin ile GND arasındaki düğme için: `pressed?` |
| `wait 500` | 500 milisaniye bekler |
| `microseconds` | Başlangıçtan beri geçen süre; 71 dakikada bir 0'dan başlar |
| `puts` | USB'den bilgisayara ve GP0'daki seri porta (saniyede 115200 bit) yazar |
| `Usb.read?` | Bilgisayarın gönderdiği sıradaki bayt, yoksa `nil` |

Panik yapan program ışığı hızlı yakıp söndürür.

## Nasıl çalışıyor?

iyi'nin derleyicisi bilgisayarlar için kod üretir, mikrodenetleyicileri reddeder. Ama makine kodundan önce programı ara bir biçimde yazar (IR, ara kod). iyi-mcu bunu alır, gerisini LLVM'e yaptırır:

```
program.iyi ── iyi'nin derleyicisi ──> ara kod ── köprü ──> LLVM ──> çip için program
```

Köprünün tek kuralı var: tanımadığı şeyi adını söyleyerek reddeder. Derlenen program ya yazdığını yapar ya da durup nedenini söyler.

| Klasör | İçinde ne var? |
|---|---|
| `bridge/` | Kütüphane olarak iyi'nin derleyicisi ve LLVM metnini yazan bölüm |
| `core/` | Her programda bulunanlar: `puts`, `times`, ondalıklı sayılar, register'lar, panik, açılış |
| `arch/` | İşlemciye özel olanlar: ARM, RISC-V |
| `chips/` | Çipe özel olanlar: saatler, pinler, zaman, USB |
| `boards/` | Karta özel olanlar: belleği, ışığı |
| `docs/embedded/tr/` | Bu işin başladığı inceleme |

iyi'nin derleyicisi tek bir commit'ten alınır, çünkü ara kod başka bir commit'te değişebilir. `bridge/compiler.patch` bu kopyada tek satır değiştirir. Böylece C'ye değer olarak verilen bir yapı görülür ve reddedilir.

## Ondalıklı sayılar

Küçük çiplerin çoğunda `Float64` için komut yoktur. iyi-mcu bu hesapları tam sayılarla, iyi içinde yapar (`core/soft_float.iyi`) ve bilgisayarla aynı bitleri verir. Bunu `test/programs/arithmetic.iyi`, `test/oracle/arithmetic.c` ile karşılaştırarak denetler.

Bedeli yer ve zamandır: Ondalıklı sayı kullanan program yaklaşık 5 KB büyür. `Int32`'nin tek komutla yaptığı işlem burada çok sayıda komut ister. Her baytın ya da mikrosaniyenin önemli olduğu yerde onda birlerle say: 23,5 derece için 235.

`puts` noktadan sonra en fazla altı basamak yazar.

## Henüz yapamadıkları

- Gerçek kartta çalıştığını söylemek. Pico 2'nin adresleri Raspberry Pi'nin kendi dosyalarıyla karşılaştırıldı (`test/oracle/rp2350.sh`), programlar da başkasının yazdığı bir emülatörde çalıştı ([rp2350sim](https://github.com/akhenakh/rp2350sim)). Kartın kendisi henüz denenmedi.
- USB ürünü olarak satılmak: Kendini tanıttığı numaralar [pid.codes'un](https://pid.codes/1209/0001/) deneme numaraları.
- Sensör okumak: I2C, SPI, analog giriş ve PWM yok.
- Nesne oluşturmak: sınıfların `.new`'u, `Array`, `Hash` ve içinde `#{}` olan metinler bellek ister. Bunlar reddedilir.
- Karekök, sinüs gibi `std/math` işlemleri. Dört işlem, karşılaştırma ve yuvarlama çalışıyor.
- C'ye bir yapıyı değer olarak vermek. İşaretçisini ver.
- Hata ayıklayıcıda kaynak satırlarını göstermek.

Bir kesmenin de değiştirdiği değişken, `Register` üzerinden okunup yazılmalı. Bunu senin yerine denetleyen bir şey yok; nasıl yapıldığını `test/programs/interrupt.iyi` gösteriyor.

## Lisans

Apache-2.0

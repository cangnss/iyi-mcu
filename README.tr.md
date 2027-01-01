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
MCU_SECONDS=0 ./mcu run examples/oven.iyi
```

Debian ya da Ubuntu'da ilk satır şu: `sudo apt install clang lld llvm qemu-system-arm qemu-system-misc git curl`.

Sonuncusu Ctrl-C'ye basana kadar sürer.

`setup` bir kez çalıştırılır. İndirmelerden sonra yaklaşık bir dakika sürer ve 7 GB'a kadar bellek kullanır. Bilgisayarında iyi kurulu olması gerekmez, kuruluysa ona dokunulmaz.

| Komut | Ne yapar? |
|---|---|
| `./mcu run PROGRAM.iyi [KART]` | Programı derler ve çalıştırır |
| `./mcu build PROGRAM.iyi [KART]` | Derler, ne kadar yer kapladığını söyler |
| `./mcu upload PROGRAM.iyi [KART]` | Programı gerçek karta koyar, USB portunu başka programlara bırakır |
| `./mcu listen` | USB'deki kartın yazdıklarını gösterir |
| `./mcu find` | USB'de hangi kartın takılı olduğunu söyler, hiçbir şeyi değiştirmez |
| `./mcu test` | Bütün testleri bütün kartlarda çalıştırır |
| `./mcu doctor` | Hangi araçların eksik olduğunu söyler |
| `./mcu boards` | Kartları listeler |

| Ayar | Ne yapar? |
|---|---|
| `MCU_SECONDS=30` | Programın emülatörde en fazla kaç saniye çalışacağı: yazılmazsa 10, 0 ise sınırsız |
| `MCU_LINE=DOSYA` | Emülatörün seri hattı ekrana yazılmaz, kartın USB portu gibi başka bir programa açık kalır. Hattın adı, program çalıştığı sürece `DOSYA`'da durur. Hat açılmadan önce yazılanlar kaybolur |
| `MCU_OUT=KLASÖR` | Derlenenlerin yeri, `KLASÖR/KART/PROGRAM/` biçiminde: yazılmazsa `.build` |

`./mcu`'yu çağıran bir program yazıyorsan: SIGTERM ya da SIGINT ile durdurulduğunda emülatör de kapanır, SIGKILL ile kapanmaz. `./mcu find`, program bekleyen kart için `pico2 drive YER`, iyi programı çalıştıran kart için `pico2 running PORT` yazar. Kart yoksa 1 koduyla biter.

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

Kartın yeni mi geldi? [Kartın geldiği gün](docs/first-day.tr.md) deneme sırasını anlatıyor.

`./mcu listen`, kartta zaten bulunan programın yazdıklarını gösterir. Dinleyen yokken son bir kilobayt saklanır.

| Programda | Ne yapar? |
|---|---|
| `Pin.output(25)` | Açıp kapatılan pin: `on`, `off`, `toggle`, `set(true)`. `LED` kartın üzerindeki ışıktır |
| `Pin.input(15)` | Pin ile GND arasındaki düğme için: `pressed?` |
| `wait 500` | 500 milisaniye bekler |
| `microseconds` | Başlangıçtan beri geçen süre; 71 dakikada bir 0'dan başlar |
| `puts` | USB'den bilgisayara ve GP0'daki seri porta (saniyede 115200 bit) yazar |
| `chip_temperature` | Çipin sıcaklığı, derece olarak, `Float64`. Kaba bir sayıdır, birkaç derece sapması olağandır |
| `Usb.read?` | Bilgisayarın gönderdiği sıradaki bayt, yoksa `nil` |

Panik yapan program ışığı hızlı yakıp söndürür.

## Ayar düğmesi, parlaklık, servo

```crystal
knob = Pin.analog(26)
light = Pin.pwm(LED)

while true
  light.share = knob.read * 16
  wait 10
end
```

`examples/knob.iyi` için bir ayar düğmesi (10 kOhm potansiyometre) gerekir: iki ucu 3V3 ve GND'ye, ortası GP26'ya. `examples/breathe.iyi` için karttan başka bir şey gerekmez.

| Programda | Ne yapar? |
|---|---|
| `Pin.analog(26)` | Gerilim ölçen pin: GP26, GP27 ya da GP28 |
| `knob.read`, `knob.millivolts` | 0-4095 ya da 0-3300: on altı ölçümün ortalaması |
| `Pin.pwm(15)`, `Pin.pwm(15, 50)` | Hızla açılıp kapanan pin: saniyede 1000 ya da 50 kez |
| `light.percent = 30` | Zamanın yüzde 30'unda açık. `light.share` aynı işi 0-65535 arasında yapar |
| `servo.microseconds = 1500` | Her seferinde bu kadar süre açık, servonun istediği gibi |

Bir pine asla 3,3 volttan fazlasını verme, çip bozulur. Pin tek başına motor çalıştıramaz, bunun için sürücü gerekir. GP14 ile GP15 gibi komşuların PWM hızı ortaktır, GP0 ile GP16'nın çıkışı ortaktır: fazlasını isteyen program panik yapar.

## Modbus cihazı

Modbus, fabrikada sayaçların, sürücülerin ve PLC'lerin konuştuğu dildir. Yazdığın program böyle bir cihaz olabilir: `Modbus` sayıları tutar ve bilgisayara cevap verir.

```crystal
led = Pin.output(LED)
Modbus.start 1

while true
  Modbus.set_input 0, (chip_temperature * 10.0).round.to_i
  led.set Modbus.coil?(0)
  Modbus.serve 10
end
```

`examples/modbus_device.iyi` bunun saat eklenmiş hâlidir. Pico 2'ye koy, sonra bilgisayardan [iyi-modbus](https://github.com/cangnss/iyi-modbus) ile sor. Bunun için bilgisayarda [iyi](https://iyi.dev) 0.22 kurulu olmalı:

```bash
./mcu upload examples/modbus_device.iyi pico2
cd examples/computer
iyi run light.iyi -- /dev/cu.usbmodemiyi1
iyi run light.iyi -- /dev/cu.usbmodemiyi1 on
```

İlk `iyi run` sıcaklığı ve ışığın durumunu yazar, ikincisi ışığı yakar. Linux'ta port `/dev/ttyACM0` ya da benzeridir.

| Programda | Ne yapar? |
|---|---|
| `Modbus.start 1` | Bu cihazın numarası 1 olur ve hat Modbus'a geçer: `puts` artık oraya yazmaz |
| `Modbus.serve 10` | `wait` yerine kullanılır, 10 milisaniye boyunca cevap verir. Bunu çağırmayan program cevap vermez |
| `Modbus.set_input 0, 235` | Bilgisayarın okuduğu sayı (input register) |
| `Modbus.holding(0)`, `set_holding` | İki tarafın da okuyup yazdığı sayı (holding register) |
| `Modbus.set_discrete 0, true` | Bilgisayarın okuduğu evet/hayır (discrete input) |
| `Modbus.coil?(0)`, `set_coil` | İki tarafın da okuyup yazdığı evet/hayır (coil) |

Her türden 64 tane var, adresler 0'dan başlar. Modbus RTU olarak 1-6, 15 ve 16 numaralı işlevlere cevap verir. Hatta bağlı olan herkes yazabilir: Modbus'ta parola yoktur.

Pico 2'de hat, USB kablosudur. Fabrikadaki gibi RS-485 hattı henüz yok.

## Sensör

BME280 havanın sıcaklığını, nemini ve basıncını ölçer. I2C ile konuşur: birçok sensörün paylaşabildiği iki kablo. Kabloları USB takılı değilken bağla:

| BME280 | Pico 2 |
|---|---|
| VIN ya da VCC | 3V3 (36. bacak) |
| GND | GND (38. bacak) |
| SDA | GP4 (6. bacak) |
| SCL | GP5 (7. bacak) |

```bash
./mcu run examples/i2c_scan.iyi pico2
./mcu run examples/weather.iyi pico2
```

İlki hangi adreslerin cevap verdiğini söyler: BME280 için 118 ya da 119. Cevap veren yoksa kablolardan biri yanlıştır. İkincisi değerleri iki saniyede bir yazar.

| Programda | Ne yapar? |
|---|---|
| `Bme280.read` | Bir kez ölçer. Sensör cevap vermezse `false`. Sensör sonradan da takılabilir |
| `Bme280.temperature`, `humidity`, `pressure` | Son değerler: santigrat derece, yüzde, hPa |
| `Bme280.humidity?` | Sensörün nem ölçüp ölçmediği. Sık sık BME280 diye satılan BMP280 ölçmez |
| `I2C.start 6, 7` | SDA ve SCL için başka pinler: bir çift sayı ve sonraki. Yazılmazsa GP4 ve GP5 |
| `I2C.read(0x76, 0xd0)` | Sensörün bir register'ı, cevap yoksa `nil` |
| `I2C.write(0x76, 0xf4, 0x25_u8)` | Bir register'a yazar. Cevap yoksa `false` |

`examples/weather_station.iyi` değerleri Modbus'tan verir, `examples/computer/weather.iyi` bilgisayarda okur:

```bash
./mcu upload examples/weather_station.iyi pico2
cd examples/computer
iyi run weather.iyi -- /dev/cu.usbmodemiyi1
```

BME280'in hesapları Bosch'un kendi sürücüsündekilerdir ve aynı sayıları verir (`test/oracle/bme280.sh`).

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
| `chips/` | Çipe özel olanlar: saatler, pinler, zaman, USB, I2C, analog giriş, PWM, sıcaklık ölçer |
| `parts/` | Her kartın kullanabildikleri: Modbus, BME280 |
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
- SPI konuşmak. Pinler, I2C, analog giriş ve PWM yalnızca Pico 2'de çalışıyor.
- RS-485 üzerinden Modbus konuşmak.
- Nesne oluşturmak: sınıfların `.new`'u, `Array`, `Hash` ve içinde `#{}` olan metinler bellek ister. Bunlar reddedilir.
- Karekök, sinüs gibi `std/math` işlemleri. Dört işlem, karşılaştırma ve yuvarlama çalışıyor.
- C'ye bir yapıyı değer olarak vermek. İşaretçisini ver.
- Hata ayıklayıcıda kaynak satırlarını göstermek.

Bir kesmenin de değiştirdiği değişken, `Register` üzerinden okunup yazılmalı. Bunu senin yerine denetleyen bir şey yok; nasıl yapıldığını `test/programs/interrupt.iyi` gösteriyor.

## Lisans

Apache-2.0

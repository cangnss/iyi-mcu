# iyi-mcu

*[English](README.md)*

[iyi](https://iyi.dev) ile mikrodenetleyici programları: altında işletim sistemi, çöp toplayıcı ve C yok.

> **Erken bir deneme.** Programlar iki farklı işlemci türünde, emülatörde çalışıyor. Henüz gerçek bir çipte hiçbir şey çalıştırılmadı.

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
| `./mcu test` | Bütün testleri bütün kartlarda çalıştırır |
| `./mcu doctor` | Hangi araçların eksik olduğunu söyler |
| `./mcu boards` | Kartları listeler |

| Kart | İşlemci |
|---|---|
| `qemu-cortex-m3` (kart yazılmazsa bu) | ARM Cortex-M3, emülatörde |
| `qemu-rv32` | 32 bit RISC-V, emülatörde |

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
| `boards/` | Karta özel olanlar: belleği, seri portu |
| `docs/embedded/tr/` | Bu işin başladığı inceleme |

iyi'nin derleyicisi tek bir commit'ten alınır, çünkü ara kod başka bir commit'te değişebilir. `bridge/compiler.patch` bu kopyada tek satır değiştirir. Böylece C'ye değer olarak verilen bir yapı görülür ve reddedilir.

## Ondalıklı sayılar

Küçük çiplerin çoğunda `Float64` için komut yoktur. iyi-mcu bu hesapları tam sayılarla, iyi içinde yapar (`core/soft_float.iyi`) ve bilgisayarla aynı bitleri verir. Bunu `test/programs/arithmetic.iyi`, `test/oracle/arithmetic.c` ile karşılaştırarak denetler.

Bedeli yer ve zamandır: Ondalıklı sayı kullanan program yaklaşık 5 KB büyür. `Int32`'nin tek komutla yaptığı işlem burada çok sayıda komut ister. Her baytın ya da mikrosaniyenin önemli olduğu yerde onda birlerle say: 23,5 derece için 235.

`puts` noktadan sonra en fazla altı basamak yazar.

## Henüz yapamadıkları

- Gerçek kartta çalışmak.
- Nesne oluşturmak: sınıfların `.new`'u, `Array`, `Hash` ve içinde `#{}` olan metinler bellek ister. Bunlar reddedilir.
- Karekök, sinüs gibi `std/math` işlemleri. Dört işlem, karşılaştırma ve yuvarlama çalışıyor.
- C'ye bir yapıyı değer olarak vermek. İşaretçisini ver.
- Hata ayıklayıcıda kaynak satırlarını göstermek.

Bir kesmenin de değiştirdiği değişken, `Register` üzerinden okunup yazılmalı. Bunu senin yerine denetleyen bir şey yok; nasıl yapıldığını `test/programs/interrupt.iyi` gösteriyor.

## Lisans

Apache-2.0

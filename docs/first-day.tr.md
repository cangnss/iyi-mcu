# Kartın geldiği gün

*[English](first-day.md)*

Pico 2'yi ilk kez denerken izlenecek sıra. Her adım bir öncekine dayanır: biri olmazsa sonrakine geçme, aşağıdaki tabloya bak.

Gerekenler: Pico 2 ve **veri taşıyan** bir Micro-USB kablosu. Bazı kablolar yalnızca şarj eder. Karta ilk beş adımda hiçbir şey bağlama.

## 1. Kartı gör

BOOTSEL düğmesini basılı tutarak kabloyu tak, sonra düğmeyi bırak.

```bash
./mcu find
```

Beklenen: `pico2 drive /Volumes/RP2350`. Mac aksesuara izin isterse izin ver.

## 2. Işığı yak

```bash
./mcu run examples/blink.iyi pico2
```

Beklenen: Karttaki yeşil ışık yarım saniyede bir yanıp söner. Mac "Disk düzgün çıkarılmadı" diyebilir, bu normaldir: Kart programı alınca disk olmaktan çıkar. Ctrl-C terminali bırakır, program kartta sürer.

## 3. Düğmesiz yükle, kart kendini denesin

BOOTSEL'e **basmadan**:

```bash
./mcu run examples/check_board.iyi pico2
```

Beklenen: Bütün satırlar `ok` ile başlar, sonunda `everything is as it should be` yazar. `LOOK` ile başlayan satır, neyin beklendiği gibi olmadığını söyler. Çıktının tamamını sakla.

## 4. Kartı çıkar, tak

Düğmeye basmadan çıkarıp tak. Beklenen: Program kendiliğinden başlar, ışık iki saniye kadar sonra yanıp söner. `./mcu find`, `pico2 running /dev/cu.usbmodemiyi1` yazar.

## 5. Modbus

```bash
./mcu upload examples/modbus_device.iyi pico2
cd examples/computer
iyi run light.iyi -- /dev/cu.usbmodemiyi1
iyi run light.iyi -- /dev/cu.usbmodemiyi1 on
```

Beklenen: İlki çipin sıcaklığını yazar, ikincisi ışığı yakar.

## 6. Sensör

Önce **USB'yi çıkar**, sonra BME280'i README'deki tabloya göre bağla, kabloları iki kez kontrol et ve USB'yi tak.

```bash
cd ../..
./mcu run examples/i2c_scan.iyi pico2
./mcu run examples/weather.iyi pico2
```

Beklenen: İlki 118 ya da 119 yazar. İkincisi odanın sıcaklığını, nemini ve basıncını verir. Parmağını sensöre yaklaştırınca sıcaklık artar.

## Olmazsa

Kart ya da sensör ısınıyorsa, yanık kokusu varsa önce **USB'yi hemen çıkar**.

| Ne oluyor? | Neye bakmalı? |
|---|---|
| 1. adımda kart görünmüyor | Başka kablo dene. Bilgisayara çoğaltıcı olmadan tak. Düğmeye takmadan önce bas, takarken bırakma |
| Kart görünüyor, 2. adımda ışık yanmıyor | Program açılmıyor olabilir. `./mcu find` çıktısını sakla |
| Işık yanıyor, terminalde yazı yok | USB tarafında sorun olabilir. Kartı düğmesiz çıkarıp tak, `ls /dev/cu.*` çıktısını sakla |
| Işık çok hızlı yanıp sönüyor | Program panik yaptı. `./mcu listen` nedenini yazar |
| 3. adım düğme istiyor | Çalışan program yerini bırakmadı. BOOTSEL ile tak, sonra devam et ve bunu not et |
| `nobody answers` | SDA ile SCL yer değiştirmiş ya da 3V3 veya GND takılı değil |
| Nem satırı yok | Sensör BME280 değil BMP280 |

Bir hatayı bildirirken adımın numarasını, komutu ve çıktının tamamını yaz.

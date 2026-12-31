# 09. Araçlar, yükleme ve hata ayıklama

## Bugün

| | Durum |
|---|---|
| `iyi build --target T --cross-compile` | Nesne yazar ve bağlama komutunu gösterir. Yalnızca desteklenen hedefler için |
| `--emit obj` | Var: `src/compiler/command/driver.iyi:2563` |
| `--link-flags` | Normal bağlama için var: `src/compiler/command/driver.iyi:2639` |
| Bağlayıcı betiği, bellek haritası | YOK |
| BIN, HEX, UF2 | YOK |
| Yükleme, hata ayıklama, boyut komutları | YOK |
| Hata ayıklama bilgisi | x86-64 ve AArch64 için DWARF: `src/compiler/native/obj/dwarf_info.iyi`. Dışa verilen ara kod için BİLİNMİYOR, denenmedi |

## Yazılacak değil, kullanılacak araçlar

| İş | Seçim | Notlar |
|---|---|---|
| Kod | LLVM'in `llc` ya da `clang`'i | B yolunda. Sürümü sabitlenir: E12'nin betiği, LLVM 18'in bilmediği işaretleri silmek zorunda kaldı |
| Bağlama | Aynı LLVM'den LLD | Bağlayıcı betikleriyle DOĞRULANDI (E2, E12) |
| Küçük yardımcı işlevler | compiler-rt ya da libgcc | ARM'da 64 bit bölme `__aeabi_ldivmod` istiyor. Tanımsız sembol olarak DOĞRULANDI |
| BIN, HEX | `llvm-objcopy` | |
| UF2 | picotool, ya da 100 satır iyi | Biçimi basit |
| ARM ve RISC-V'de yükleme ve hata ayıklama | Önce **probe-rs** | ELF, BIN ve HEX alıyor, GDB ve DAP üzerinden hata ayıklayıcı sunuyor ([paket sayfası](https://docs.rs/crate/probe-rs/latest)). Araçlar: CMSIS-DAP, J-Link, ST-Link, FTDI ([site](https://probe.rs/)) |
| Seçenekler | GDB ile OpenOCD; J-Link'in ve ST'nin kendi araçları | probe-rs'in bilmediği çipler için |
| ESP32 | esptool, `idf.py` üzerinden | |
| GNU araçları | Yalnızca üretici SDK'sı isterse | Bağlamayı onlar yapar, iyi nesne verir |

## Kullanıcı için tek komut (ÖNERİ)

İstenen incelemedeki örnekler `flash` ve `debug` komutlarını `iyi`'nin içine koyuyordu. **Tavsiye: henüz değil.** Proje, derleyicinin hiçbir dış araç başlatmamasına karar verdi (`SPEC.md:9459`). Burada `mcu` denen ayrı bir program istediğini başlatabilir, her hafta değişebilir ve `std/process` ile `std/toml` kullanılarak iyi ile yazılabilir.

| Komut | Ne yapar? |
|---|---|
| `mcu new blink --board pico2` | Çalışan tek programlı bir proje açar |
| `mcu build` | ELF ve kartın dosyasını üretir, kullanılan flash ve RAM'i yazar |
| `mcu run` | Derler, yükler, kartın çıktısını gösterir. `--board qemu-m3` ile emülatör |
| `mcu test` | Emülatörde ya da kartta test |
| `mcu size` | Yeri hangi işlev kaplıyor? |
| `mcu debug` | Hata ayıklama sunucusunu başlatır, nasıl bağlanılacağını söyler |
| `mcu doctor` | Hangi araç eksik, hangi komutla kurulur? |

`doctor` lüks değil. Yeni başlayan için gömülü işin en kötü bölümü ilk saattir.

Kendini kanıtlarsa `iyi build --board` olup olmayacağına proje karar verir.

### `mcu build` içinde

```mermaid
flowchart LR
  A[board.toml, chip.toml] --> L[bağlayıcı betiği]
  S[*.iyi] -->|iyi, emit ir| I[ara kod] --> T[LLVM kodu] -->|llc| O[nesne]
  O --> K[LLD]
  L --> K
  C[C dosyaları, üretici kütüphaneleri] --> K
  K --> E[ELF] --> U[UF2 / BIN / HEX]
  E --> Z[boyut raporu]
```

## Ayarlar

| Ayar | Öneri |
|---|---|
| İyileştirme | Varsayılan boyut (`-Oz`), çünkü sınır çoğunlukla flash. iyi'nin kendi düzeylerinde boyut yok (`src/compiler/ir/opt/pipeline.iyi:67`), işi LLVM'inki yapar |
| Geliştirme derlemesi | Denetimler ve mesajlar kalır, iyileştirme `-Og` benzeri |
| Hata ayıklama sembolleri | ELF'te her zaman, çipe gitmez |
| Bağlayıcı betiği | Üretilir, proje kendininkini verebilir |
| Bağımlılıklar | Olduğu gibi `iyi.mod` |
| Yinelenebilir derleme | iyi, LLVM ve paketlerin sürümü sabit; çıktıda tarih ve yol yok; CI'da iki derleme karşılaştırılır |

## Hata ayıklama

| | Durum ve plan |
|---|---|
| İşlev adıyla durma noktası | Sembol tablosu olan her yerde çalışır. KISMEN DOĞRULANDI: semboller ELF'te |
| Satırlar ve değişkenler | Dışa verilen ara kod için BİLİNMİYOR. Metinde ve çeviricide satır bilgisi ister |
| Yazdırma | Önce seri port, sonra pin istemeyen RTT |
| Panik | Dosya ve satırla mesaj |
| Hata işleyicisi | HardFault, program sayacını ve nedenini yazdırır, araç bunu satıra çevirir |

Satır bilgisi çalışana kadar gömülü iyi'de hata, yazdırarak aranır. C'ye göre gerçek bir eksiklik ve kullanıcı belgesinde yazmalı.

## Kabul ölçütleri

- Temiz bir Mac'te ve temiz bir Linux'ta, daha önce yapmamış biri, en çok beş komut ve 15 dakikada sıfırdan yanıp sönen LED'e ulaşır.
- `mcu build` iki kez, iki makinede aynı baytları verir.
- Boyut raporu, bağlayıcının bölümleriyle tutar.
- ARM'da bir iyi satırına konan durma noktası orada durur.

# 03. Dilden beklenenler

iyi dilinde düşük seviyeli işler için neler var? Derlenerek denendi. "0.23", [01](01_CURRENT_COMPILER_AUDIT.md#deneyler) numaralı belgedeki geliştirme sürümü.

## Özellik özellik

| Özellik | Durum | Kanıt ve notlar |
|---|---|---|
| Ham işaretçiler | **Var** | `Pointer(T)`, `T*`: `src/iyi/primitives.iyi:214`. ARM'da DOĞRULANDI |
| Adresten işaretçi | **Var** | `Pointer(UInt32).new(0x40020014_u64)`. Adres her hedefte 64 bit yazılıyor. DOĞRULANDI (E5) |
| İşaretçi aritmetiği | **Var** | `Int64` sayıda öğeyle `+`, ve `-`: `src/iyi/primitives.iyi:245`. `[]` temel işlemlerde değil, çekirdekte (prelude) |
| İşaretçi dönüştürme | **Var** | `.as(Pointer(UInt8))`. DOĞRULANDI (E2) |
| Yapıların bellek düzeni | `lib` içinde **var** | C düzeni. `sizeof`, `alignof`, `offsetof` ARM'da doğru. DOĞRULANDI |
| `lib` dışında yapı düzeni | **Kısmen** | `@[Extern]` derleyicide var: `src/compiler/semantic/top_level.iyi:10677`. Burada derlenemedi, deneme daha önce çekirdeğin `property` makrosunda takıldı. KISMEN DOĞRULANDI |
| Sıkıştırılmış yapılar | **Var** | `lib` içinde `@[Packed]`: bir bayt ve bir sözcük için boyut 5, konum 1. DOĞRULANDI |
| Birleşimler (union) | **Var** | `lib` içinde. DOĞRULANDI |
| Hizalamayı belirleme | **Yok** | İşaret yok. Ara kodda özelliği var. Derleyici değişikliği ister |
| Bit alanları | **Yok** | Sözdizimi yok, `lib` içinde C bit alanı da yok. Kütüphaneyle çözülebilir, bkz. [06](06_HARDWARE_ABSTRACTION_LAYER.md) |
| Volatile erişim | **Kısmen** | İşlem var ve doğru: `IyiAtomic.load(p, :not_atomic, true)`: `src/iyi/primitives.iyi:267`. DOĞRULANDI (E5, E11). Herkese açık bir adı yok, atomik işlemlerin içinde gizli |
| Atomik işlemler | **Var**, hedefe göre | Toplama, değiş tokuş ve karşılaştırıp değiştirme Cortex-M4'te `ldrex`/`strex` oluyor. Cortex-M0+'da var olmayan kütüphane çağrılarına dönüşüyor. Okuma ve yazma için DOĞRULANDI |
| Satır içi assembly | 0.22'de ARM için **var** | İşlenenler, bozulanlar, `volatile`. DOĞRULANDI (`mrs`, `dsb`, `wfi`). 0.23'te metin ara koddan denetlenmeden geçiyor, kendi assembler'ı x86-64 ve AArch64 biliyor |
| Derlerken hesaplama | **Kısmen** | Makrolar ve `{% if flag?(...) %}`. Sıradan işlevler derlerken çalıştırılmıyor |
| Hesaplanan sabitler | **Kısmen** | Çekirdek yoksa değeri çalışırken programın ana işlevi yazıyor. **Başka yerden başlayan firmware sıfır okur** (E17). DOĞRULANDI |
| Dış işlev tanımı | **Var** | `lib X; fun f(...); end`, değişken argümanlı olanlar dahil. DOĞRULANDI (E4) |
| C çağrı kuralları | 0.22 ARM'da **var**, 0.23'te 32 bit hedefler için **yok** | E4, E13 |
| Sembol adları | **Var** | En üst düzeydeki `fun ad` adı olduğu gibi dışa verir, `fun systick = "SysTick_Handler"` adı seçer. DOĞRULANDI |
| Bağlayıcı bölümü | **Yok** | İşaret yok (E7). Ara kodda `section` var. Derleyici değişikliği ister |
| Zayıf semboller (weak) | Kaynakta **yok** | Ara kodda var: `src/compiler/backend/llvm/translate.iyi:24`. Derleyici değişikliği ister |
| Statik değişkenler | **Var** | Bir tip içinde `@@x : Int32 = 0`. `.data` ya da `.bss` bölümüne konur. DOĞRULANDI (E2) |
| Statik diziler | **Kısmen** | `uninitialized` yer olarak `StaticArray(T, N)`: DOĞRULANDI. Kurucuları ve `[]` `std` içinde |
| Kesme işleyicileri | Cortex-M'de **var** | Orada argümansız, dışa açık bir `fun` yeterli. DOĞRULANDI (E2, SysTick). RISC-V farklı bir giriş ve dönüş ister |
| Naked işlevler | **Var** | `@[Naked]`. 0.22 ile ARM'da derlendiği DOĞRULANDI |
| Hazırlanmamış bellek | **Var** | `x = uninitialized T`. DOĞRULANDI |
| Güvensiz işlemler | **Var** | Modülde `@[Unsafe("neden")]`: `SPEC.md:10278` |
| Taşma denetimi | **Var** | `+` denetler, `&+` sarar. Taşınca çağrılacak işlevi program tanımlar. DOĞRULANDI (E2) |
| C'ye closure vermek | **Kısmen** | 0.22'de çalışıyor (E4). 0.23'te bir yardımcı tanımlanmalı (E14) |

## Başkalarında olanlar bize gerekli mi?

| Kavram | Karar | Neden |
|---|---|---|
| `unsafe` | Var | `@[Unsafe("neden")]` modülü işaretler. Blok biçimini proje sayılarla değerlendirip reddetmiş: `SPEC.md:10441`. Yeniden açma |
| `volatile` | Anahtar sözcük değil, kütüphane tipi | Volatile değişkenin değil, erişimin özelliğidir. Aşağıya bak |
| `extern "C"` | Var | Çağırmak için `lib`, çağrılmak için en üst düzeyde `fun` |
| `no_mangle` | Var | En üst düzeydeki `fun` zaten bu |
| `link_section` | Gerekli | Bir işaret olarak, aşağıya bak |
| `inline` | Var | `@[AlwaysInline]`, `@[NoInline]` |
| `comptime` | Şimdilik hayır | Register tanımları için makrolar yetiyor. Derlerken hesaplanan tablolar kolaylık olur, eksikliği engel değil |
| `no_std` | Derleme profili olarak gerekli | Düzeneği `--prelude empty`. Adı, kütüphanesi ve sözü yok |

## Öneriler

> Bu bölümdeki her şey **ÖNERİ**. Aksi yazmıyorsa bugün derlenmez.

### P1. Volatile erişime bir ad (öncelik 1, yalnızca kütüphane)

Var olan işlemin üstüne bir register tipi. Güvensiz işaretli bir dosyada **bu kod bugün derleniyor** (E2 ve E5 bunun üstüne kurulu):

```crystal
struct Register
  def initialize(@address : UInt64)
  end

  def value : UInt32
    IyiAtomic.load(Pointer(UInt32).new(@address), :not_atomic, true)
  end

  def value=(value : UInt32) : Nil
    IyiAtomic.store(Pointer(UInt32).new(@address), value, :not_atomic, true)
  end
end
```

Projeden istenen: buna belgelenmiş bir yer. Örneğin diğer temel işlemlerin yanında `Pointer(T)#read_volatile` ve `#write_volatile`. Böylece gömülü kod `Atomic`'in iç ayrıntılarına bağlı kalmaz.

Kabul ölçütü: `--release` ile, kaynaktaki N erişim, desteklenen her çekirdekte sırası bozulmadan, doğru genişlikte N okuma ya da yazma komutu olur.

### P2. Yerleştirme (öncelik 1, küçük derleyici değişikliği)

```crystal
@[Section(".vectors")]          # ÖNERİ
@[Align(256)]                   # ÖNERİ
```

Ara kod ikisini de taşıyor. İş, `src/compiler/semantic/top_level.iyi:9257` satırında, sınıf değişkenleri için karşılığında ve indirme adımında. O zamana kadar bağlayıcı betiği, E2'de olduğu gibi, kesme tablosunu sembollerden kurabilir.

### P3. "Burada bellek ayrılmaz" (öncelik 1, derleyici)

Bellek ayırıcısı olmayan gömülü profilde `Class.new`, dizi yazımı, metin içine değer yerleştirme ve değişken yakalayan closure, yazıldığı satırda reddedilmeli. Bugün satır derleniyor, `malloc` diye şikâyet eden *bağlayıcı* oluyor (E6). Böylece dil sunucusu ve `iyi check` de hatayı yazarken gösterir.

### P4. Kesme işlevleri (öncelik 2)

Cortex-M için bir şey gerekmiyor. RISC-V için ya bir çağrı kuralı (`@[CallConvention("RISCV_Interrupt")]`: işaret var, bu değer yok) ya da register'ları saklayıp `fun`'ı çağıran küçük bir naked giriş. İkincisiyle başla, derleyici değişikliği istemez.

### P5. Tam sayı genişlikleri (öncelik 2, kütüphane)

`primitives.iyi` bilerek yalnızca `Int32`, `Int64`, `UInt8`, `UInt64` ve `Float64` tiplerini kapsıyor (`src/iyi/primitives.iyi:13`). Donanım register'ları ise `UInt32`, `UInt16` ve `UInt8`. 0.22.0'da `UInt32` için `&+` bile yoktu, 0.23 geliştirme sürümü `&` ve `&+` işlemlerini içe aktarma olmadan kabul etti. Gerisini `std/int` ekliyor. `std/int`, 0.23 geliştirmede çekirdek olmadan derleniyor (E16, DOĞRULANDI), yani gömülü kütüphane onu yeniden yazmadan kullanabilir.

### P6. Boyutların genişliği (öncelik 3)

Uzunluklar 32 bit hedeflerde bile `UInt64`. Cortex-M'de bu, register ve kod harcar. Değiştirmeden önce ölç.

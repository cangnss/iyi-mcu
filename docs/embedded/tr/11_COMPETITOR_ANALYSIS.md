# 11. Diğer diller ve onlardan öğrenilecekler

Diğer projelerle ilgili bilgiler Aralık 2026'da kendi sayfalarından okundu, bir bölümü saklanmış kopyadan. Bağlantı verilmeyen yerler alanda genel bilinen şeylerdir ve yeniden denetlenmedi.

## Yan yana

| | C / C++ | Rust | Zig | Ada/SPARK | Embedded Swift | TinyGo | Bugünkü iyi |
|---|---|---|---|---|---|---|---|
| Kod üreticisi | GCC, LLVM, üretici derleyicileri | LLVM | LLVM ve kendisinin | GCC, LLVM | LLVM | LLVM | Kendisinin, mikrodenetleyici yok |
| İşletim sistemsiz Cortex-M | Her yerde | 2. düzey | Var | Var | Var | Var | 0.22, desteksiz |
| İşletim sistemsiz RV32 | Her yerde | imc ve imac için 2. düzey | Var | Var | Var | Var | Deney |
| Bellek | Elle | Sahiplik | Elle, açık ayırıcılar | Statik, havuz, elle | Referans sayma; bellek ayırmayan bir kip | Çöp toplayıcı ya da yok | Çöp toplayıcı, deneyde yok |
| Gömülüde çalışma ortamı | Yalnızca başlangıç | `core`, yok | Yok | Light, Light-Tasking, Embedded | Küçük | Görev yöneticisi ve toplayıcı, ikisi de isteğe bağlı | Yok |
| Hatalar | Kodlar, exception genelde kapalı | `Result` | Hata birleşimleri | Kısıtlı exception | Tipli throw | Değerler | Birleşimde değer |
| Taşma | Tanımsız ya da sessiz | Geliştirmede panik, release'te sarar | Güvenli kiplerde denetlenir | Denetlenir | Durdurur | Sarar | Her zaman panik |
| C çağırma | Kendisi | bindgen tanımları | Başlıkları okur | Elle ya da üretilmiş | Başlıkları okur | CGo'nun bir bölümü | Elle |
| Buradaki olgunluk | Ölçüt | Üretimde | Kullanılıyor, dil hâlâ değişiyor | Onlarca yıldır sertifikalı işlerde | Genç | Hobiden küçük ürünlere | Yok |

Kaynaklar: [Rust'ın platform listesi](https://doc.rust-lang.org/rustc/platform-support.html) ve [RV32 sayfası](https://doc.rust-lang.org/rustc/platform-support/riscv32-unknown-none-elf.html); [Zig 0.15.1](https://ziglang.org/download/0.15.1/release-notes.html); [GNAT çalışma ortamları](https://docs.adacore.com/gnat_ugx-docs/html/gnat_ugx/gnat_ugx/gnat_runtimes.html); [Embedded Swift](https://swift.org/get-started/embedded/), [Swift 6.2.3'teki durumu](https://sources.debian.org/src/swiftlang/6.2.3-1/swift/docs/EmbeddedSwift/EmbeddedSwiftStatus.md) ve [6.4'ün getirdikleri](https://swift.org/blog/embedded-swift-improvements-coming-in-swift-6.4/); [TinyGo seçenekleri](https://tinygo.org/docs/reference/usage/important-options/).

## Her birinden ne alınabilir?

### C ve C++: ürün, ekosistemin kendisi

Üreticiler C veriyor. Çip hatalarının çözümleri, sertifikalı kütüphaneler ve telsiz sürücüleri C. **iyi için fikir:** önce iyi bir konuk ol. Bir C projesindeki iyi nesnesi, tam bir iyi HAL'inden yıllar önce işe yarar.

### Rust: üç katman ve söz verdiğinden fazlasını söylemeyen hedefler

- İşletim sistemsiz `core`, bellek ayırıcıyla `alloc`, her şeyle `std`. Kütüphane hangisine ihtiyacı olduğunu söyler. **Fikir:** iyi'nin `core`'u ve isteğe bağlı ayırıcısı, aynı görünürlükle ([04](04_MEMORY_AND_RUNTIME_MODEL.md)).
- Düzeyler: "derlenmesi garanti" ile "çalışması garanti" farklı şeyler. **Fikir:** iyi için böyle bir tablo ilk günden yayınlansın.
- `embedded-hal`: her çipten ayrı, küçük arayüzler. **Fikir:** [06](06_HARDWARE_ABSTRACTION_LAYER.md)'ya alındı, ama ancak iki çipten sonra.
- RV32IMC, düz okuma ve yazmalar tek çekirdekte yetsin diye *zorlanmış atomik* ayarıyla derleniyor. **Fikir:** E8 ve E12'de aynı seçenek gerekti, böyle hedeflerde kural olmalı.
- Alınmayacak olan: sahiplik. Rust'ın çöp toplayıcısız belleğe cevabı bu ve iyi'ye sonradan eklenecek bir özellik değil.

### Zig: LLVM'i erken bırakmadan kendi kod üreticileri

iyi'nin bugünkü yoluna en yakın örnek Zig. Hızlı derleme için kendi kod üreticilerini yazıyor. 0.15.1 sürümü *geliştirme* derlemelerinde kendi x86 üreticisini varsayılan yaptı, AArch64 yoldaydı. Mikrodenetleyiciler dahil gerisi için LLVM kaldı. 0.16.0 notları (kaynağından değil, bir haber sitesinden okundu) Zig'in **C kod üreticisine** ya da dış bir LLVM'e ihtiyaç duyan hedeflerden söz ediyor.

**Fikir:** Bir proje, denediği sistemlerde kendi araçlarına sahip olup başkaları için bir kapıyı açık bırakabilir. Bu belgelerin iyi'den istediği o kapı. Zig'de iki biçimi var: LLVM ve üretilen C. İkisi de [02](02_COMPILER_ARCHITECTURE.md)'deki karşılaştırmada yer alıyor.

Zig'den bir şey daha: bellek ayırıcı argüman olarak geçer, okuyan hangi kodun bellek ayırdığını görür. iyi'de `Class.new` bunu gizliyor. Derlerken reddedilmesinin istenmesi bu yüzden.

### Ada/SPARK: sözleşme olarak profil

GNAT, Light'tan (görev yok, sertifika ve az bellek için) Standard'a dört çalışma ortamı sunuyor ve her Cortex-M çekirdeği için adıyla bir Light ortamı veriyor. Kısıtları derleyici denetliyor. **Fikir:** profil daha küçük bir kütüphane değil, derleyicinin *reddettiği* şeylerin listesidir. P3 önerisi bu.

SPARK, çalışma hatası olmadığını kanıtlar. iyi'de buna yakın bir şey yok. iyi, kritik sistemler için "güvenli" diye tanıtılmamalı.

### Embedded Swift: küçültülmüş büyük bir dil

Dil tarafındaki en yakın örnek: sınıflar, çalışma ortamı, genel tipler ve firmware için bir alt küme. Çalışırken tip bilgisi isteyenleri çıkararak başladı, genel tipleri özelleştiriyor, bellek ayırmanın hata olduğu bir kipi var. Alt küme büyüyor: Swift 6.4, önceki sürümlerin reddettiği `any` tiplerini geri getiriyor. Swift 6.2.3 ile gelen durum sayfası, bir şirketin yıllar süren emeğinden sonra hâlâ deneysel diyordu. **Fikirler:** alt küme, reddedilenlerle tanımlanır; genel tipler modüller arasında da özelleştirilir (iyi modüller arasında sözlük geçiriyor, bkz. [05](05_TARGET_AND_PLATFORM_ARCHITECTURE.md)); örnekler gerçek kartlar için tam projeler olarak gelir. Bir de süre konusunda uyarı.

### TinyGo: küçük yerler için ikinci bir derleyici

TinyGo, Go'nun kendi ön yüzünü ve LLVM'i kullanan ayrı bir derleyici. `-gc=none` seçeneği her bellek ayırmayı bağlama hatasına çeviriyor ve bunu yalnızca bu yerleri bulmak için öneriyor. **Fikirler:** dil projesiyle gömülü projenin ayrılması işe yaradı, ADR-2'nin örneği bu; kart dosyaları veri; daha az garanti veren ama hoş bir dilin hobicileri kazandığını gösteriyor, iyi'nin ilk kullanıcıları da onlar. Bellek ayırmayı bağlarken yakalamak P3'ün zayıf biçimi.

## iyi nerede daha iyi olabilir? Dürüst cevap

| İddia | Durumu |
|---|---|
| Taşma, release derlemesinde de yakalanıyor | Burada DOĞRULANDI. C, C++ ve Go yakalamıyor, Rust varsayılan release'te yakalamıyor |
| Hatalar, derleyicinin baktırdığı değerler | Dil için doğru. Rust ve Zig için de |
| Ruby gibi okunuyor | Doğru. Zevk meselesi ve yeni başlayanlar için bir neden |
| Küçük firmware | Tek bir küçük program öyle diyor |
| Rust'tan hızlı öğrenilir | Akla yatkın, ölçülmedi |
| Çöp toplayıcısız güvenli | **Yanlış.** Bkz. [04](04_MEMORY_AND_RUNTIME_MODEL.md) |

Hedeflenecek yer MicroPython ile Rust arası: derlenen, denetleyen, hoş; sabit bellekle firmware yazanlar için. "Her yerde C'nin yerine" değil.

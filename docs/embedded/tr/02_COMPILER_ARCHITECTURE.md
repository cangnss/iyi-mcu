# 02. Gömülü hedefler için derleyici mimarisi

## Bir hedef bugün derleyiciye nereden giriyor? (DOĞRULANDI)

| Adım | Yer |
|---|---|
| Hedef adı çözümlenir | `src/compiler/platform/target.iyi:15` |
| Derleme bayrakları çıkarılır (`flag?(:linux)`) | `src/compiler/platform/flags.iyi:8` |
| Derlenemeyen hedef reddedilir | `src/compiler/command/execute.iyi:272` |
| Boyutlar ve hizalama | `src/compiler/ir/layout.iyi:56` |
| C çağrı kuralları | `src/compiler/lower/c_abi.iyi:97` |
| Tanım, komut seçici, kodlayıcı | `src/compiler/native/targets.iyi:30`, `src/compiler/native/targets.iyi:45`, `src/compiler/native/targets.iyi:57` |
| Ortak adımların sorduğu işlevler | `src/compiler/native/target.iyi:191` ve çevresi |
| Nesne biçimi | `src/compiler/native/obj/` |
| Bağlama | `src/compiler/native/driver.iyi:1360` |

Yeni bir mimari bunların hepsine dokunur. Bilinen bir mimarinin yeni *çipi* ise hiçbirine dokunmamalı. [05](05_TARGET_AND_PLATFORM_ARCHITECTURE.md) numaralı belgenin amacı bu.

## Mikrodenetleyiciye giden beş yol

| | A. 0.22.0'da kalmak | B. Ara kodu dışa vermek, dış LLVM | C. iyi ile kendi kod üreticileri | D. C kodu üretmek | E. Çipte WebAssembly motoru |
|---|---|---|---|---|---|
| Burada çalıştığı gösterildi | Evet, ARM (E1, E2) | Evet, ARM ve RV32 (E12) | Hayır | Hayır | Yalnızca bilgisayarda |
| Mimariler | ARM, AVR | LLVM'in hepsi | Teker teker | C derleyicisi olan hepsi | Motoru olanlar |
| Projenin Kasım 2026 kararına uygunluk | Terk edilen yol | Derleyici LLVM'siz kalır, firmware'in *derlenmesi* kalmaz | Tam uygun | Kısmen | Uygun |
| Ömür | Biter: 0.23.0'dan sonra düzeltme yok | Ara kodun kararlılığına bağlı | Kalıcı | Kalıcı | Kalıcı |
| Kod kalitesi | LLVM | LLVM | Sıfırdan geliştirilecek. `--release` bugün bazı programlarda LLVM'in gerisinde (`doc/migrating-0.23.0.md:66`) | C derleyicisininki | Yorumlanan ya da önceden derlenen |
| Hata ayıklama bilgisi | Var | Taşınması gerekir | Yazılması gerekir (ELF32 DWARF) | `#line` ile | Zayıf |
| İş miktarı | Yok | Az ile orta | Çok | Orta | Az, ama C'nin yerine geçmez |

**Tavsiye (ÖNERİ): Şimdi B. Sonra C; teker teker ve yalnızca proje sahipleriyle birlikte.** A incelemek için yararlı. D, ara kodu dışa verme reddedilirse yedek yol, çünkü çıktısı kararlı bir dil. E bu amaca hizmet etmiyor: C ile yazılmış bir ana program ve çok daha fazla bellek istiyor.

### Neden önce C değil?

Var olan kod üreticilerinin boyu işin büyüklüğünü gösteriyor (bu commit'te iyi satırı): `native/aarch64` 7.800, `native/amd64` 12.300, `native/wasm` 5.700. Ortak 3.000 satırlık register dağıtıcı, nesne yazıcılar ve bağlayıcılar bunun dışında.

32 bit bir işlemci, var olanların hiçbirinde olmayan şeyler de ister:

1. 64 bit sayıları iki register'a bölmek: elde, kaydırma, karşılaştırma, çarpma ve bölme için çağrılar. wasm32'nin yalnızca işaretçileri 32 bit.
2. 32 bitlik yığın yerleri ve değerler.
3. ARM ya da RISC-V yer değiştirmeleriyle ELF32.
4. Thumb-2'nin iki boyutlu komutları, IT blokları, sabit havuzları ve dallanma sınırları.
5. FPU'su olmayan çekirdeklerde yazılımla kayan nokta.
6. Bellek haritasına uyan bir bağlayıcı.

Bu, ilk LED yanmadan önce aylar sürecek uzmanlık işi. B yolu oraya günler içinde götürür ve kararı açık bırakır.

### B yolu güvenilir olmak için ne istiyor?

| | Durum |
|---|---|
| Yayınlanan komutta ara kod çıktısı | YOK. `--emit ir` yalnızca geliştirme aracında var: `src/compiler/tools/compile_native.iyi:183` |
| 32 bit düzeni ve C kuralları olan bir hedef | YOK. E12, wasm32'ninkini ödünç aldı; C yapılarını yanlış geçiriyor (E13) |
| Wasm'a özgü kuralların dışarıda kalması | wasm32 ayrı bir yığın ve dışa verme işaretleri getiriyor. E12'yi bozmadı, büyük programlarda BİLİNMİYOR |
| Ara kodun tamamını bilen çevirici | YOK. Betik yalnızca denemeleri kapsıyor. Tam eşleme için örnek: `src/compiler/backend/llvm/translate.iyi:1`, 758 satır |
| Hata ayıklama bilgisi | Denenen metin biçiminde YOK |
| Kararlılık sözü | Yok. Metin bir sürüm satırı taşıyor, `; iyi-ir 1` (E12'nin çıktısında DOĞRULANDI) |

## Derleyicide en küçük değişiklik (ÖNERİ)

```mermaid
flowchart TD
  subgraph S1 ["Derleyici deposu"]
    T[platform/target.iyi<br/>thumbv7em, thumbv8m.main, riscv32] --> Y[ir/layout.iyi<br/>iki 32 bit düzen]
    Y --> AB[lower/c_abi.iyi<br/>AAPCS, ilp32]
    AB --> EM["komut: kod üreticisi olmayan hedefte --emit ir"]
  end
  subgraph S2 ["Gömülü paket, ayrı depo"]
    TR[Ara koddan LLVM koduna] --> LL[llc ya da clang] --> LD[Çipin bellek haritasıyla LLD] --> FW[ELF, BIN, HEX, UF2]
  end
  EM --> TR
```

1. **"Yalnızca düzeni bilinen" hedefler.** `Target`, `DataLayout.for` ve `abi_of`; `thumbv7em-none-eabi`, `thumbv8m.main-none-eabi` ve `riscv32-none-elf` adlarını öğrenir. `native_target?` bunlar için yanlış kalır.
2. **Böyle bir hedefte `iyi build` içinde `--emit ir`**, bugünkü ret yerine. Program yazmaz ve dış araç başlatmaz, böylece "derleyici hiçbir dış program başlatmaz" kuralı korunur.
3. **`--prelude empty` çalışmayı sürdürür** ve bağımsız programların girişi olarak belgelenir.

Kabul ölçütü: Deneme programlarında `iyi build --target thumbv7em-none-eabi --emit ir` her seferinde aynı baytları verir, çevirici hepsini kabul eder ve [10](10_TESTING_AND_BENCHMARK_STRATEGY.md) numaralı belgedeki ABI testleri geçer. Var olan hiçbir testin sonucu değişmez.

Bu bile kabul edilmezse, yapıları doğru geçirmek dışında her şey dışarıda yapılabilir: E12'deki gibi geliştirme aracı derleyicinin kaynağından derlenir.

## İleride kendi kod üreticileri istenirse

- Sıra: önce ARMv7-M için Thumb-2 (en yaygını), sonra RV32IMC (komutları en sade olanı).
- `TargetDesc` ikisini de tanımlayabilir, her `isa` için `target.iyi` işlevleri eklenir.
- 64 bit bölme, komut seçiminden önce ayrı bir adım olsun ve ikisi ortak kullansın. Böylece bir kez test edilir.
- B yolu ölçüt olarak kullanılsın. Proje kendi ilk üreticilerini LLVM ile böyle denetledi: aynı program, iki yol, emülatörde aynı çıktı.
- Kod doğru olana kadar bağlamayı dış bağlayıcı yapsın, kendi bağlayıcı sonra bölge ve betik desteği alsın.

## Korunması gereken sınırlar

| Sınır | Kural |
|---|---|
| Derleyici ve çip | Derleyici mimarileri ve çağrı kurallarını bilir. Hiçbir çipi ya da kartı bilmez |
| Ara kod ve kod üreticisi | Bir çipin koddan istediği her şey (bölüm, hizalama, volatile, naked) ara kodda bir özelliktir. Ara kodda bunlar var: `src/compiler/ir/function.iyi:55`, `src/compiler/ir/inst.iyi:223` |
| Normal ve bağımsız kullanım | Tek ön yüz, tek iyileştirici, iki çalışma ortamı |

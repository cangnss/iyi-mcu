# 01. Bugünkü derleyicinin incelemesi

Commit `510ea8d857`. Satır numaraları bu commit'e ait.

## Depoda iki derleyici var

| | Eski derleyici | Kendi kendini derleyen yeni derleyici |
|---|---|---|
| Kaynak | `src/compiler/iyi/**/*.cr`, Crystal ile yazılmış | `src/compiler/**/*.iyi`, iyi ile yazılmış |
| Kod üreticisi | LLVM | Kendisinin |
| Yayınlandığı sürüm | 0.22.0 ve öncesi | 0.23.0 (bu belge yazılırken yayınlanmamıştı) |
| Bugünkü görevi | Yenisinin karşılaştırıldığı ölçüt | Asıl derleyici |
| Sonu | 0.24.0'da silinecek | |

**DOĞRULANDI**: `Makefile:9`, `doc/migrating-0.23.0.md:3`, `SPEC.md:15947`. Aşağıda başka bir şey yazmıyorsa yeni derleyici anlatılıyor.

## İşlem sırası

```mermaid
flowchart TD
  A[ayrıştırma<br/>syntax/] --> B[tanımlar<br/>semantic/top_level] --> C[gövdeler<br/>semantic/main_visitor]
  C --> D[ara koda indirme<br/>lower/] --> E[doğrulama<br/>ir/verifier] --> F[iyileştirme<br/>ir/opt/] --> G[makine kodu<br/>native/*/isel, regalloc, encode] --> H[bağlama<br/>native/link/]
```

Aşamaların adları: `src/compiler/PIPELINE.md:10`.

| Bölüm | Yer | Bulgu | Kanıt |
|---|---|---|---|
| Sözcük ve sözdizimi çözümleme, AST | `src/compiler/syntax/` | `asm` dışında hedeflerden habersiz | DOĞRULANDI |
| Tanımlar ve tipler | `src/compiler/semantic/top_level.iyi:9257` | `lib`, `fun`, `@[Packed]`, `@[Naked]`, `@[NoInline]`, `@[CallConvention]` kabul ediliyor | DOĞRULANDI |
| Güvensiz kod kuralı | `SPEC.md:10278` | Ham bellek yalnızca `@[Unsafe("neden")]` işaretli modülde | DOĞRULANDI |
| Ara kod | `src/compiler/ir/module.iyi:14` | SSA biçiminde, tipli, metin olarak yazılabilir, LLVM'e yakın. Volatile, atomik, bölüm, hizalama ve asm bilgisi var | DOĞRULANDI |
| Ara kodu yazma ve okuma | `src/compiler/ir/printer.iyi:10` | Yazılan geri okunabiliyor. Metin `; iyi-ir 1` ile başlıyor | DOĞRULANDI (E12) |
| Bellek düzeni | `src/compiler/ir/layout.iyi:73` | Beş hedef, gerisi reddediliyor. Birinde (wasm32) işaretçi 32 bit | DOĞRULANDI |
| İyileştirici | `src/compiler/ir/opt/` | Üç düzey: yok, varsayılan, release. Boyut düzeyi yok | DOĞRULANDI: `src/compiler/ir/opt/pipeline.iyi:67` |
| Komut seçimi | `src/compiler/native/{amd64,aarch64}/isel.iyi` | Her mimari için elle yazılmış bir seçici | DOĞRULANDI |
| İşlemci register'larını dağıtma | `src/compiler/native/regalloc_linear.iyi:3` | İki mimari ortak kullanıyor | DOĞRULANDI |
| Nesne dosyaları | `src/compiler/native/obj/elf.iyi:3` | x86-64 ve AArch64 için ELF64, Mach-O, COFF, wasm | DOĞRULANDI |
| Bağlayıcı | `src/compiler/native/link/elf_exe.iyi:3` | Linux programı yazar. Bağlayıcı betiği ve sabit adres yok | DOĞRULANDI |

## İncelemede sorulanlar

### 1. Mimari, işletim sistemsiz derlemeyi destekleyebilir mi?

Ara koda kadar evet: **DOĞRULANDI** (E10, E12). Sonrası için hayır. Hedef listesi `src/compiler/native/driver.iyi:1089` satırında kapalı ve bağlayıcı yalnızca işletim sistemi programı yazıyor.

### 2. Ön yüzü yeniden yazmadan yeni hedef eklenebilir mi?

Evet. Kod üreticisi `src/compiler/native/targets.iyi:30` ile seçiliyor ve `src/compiler/native/target.iyi:27` ile tanımlanıyor. Oradaki açıklama, ortak adımların hiçbir register'ı ya da platformu doğrudan adıyla anmadığını söylüyor. WebAssembly de sonradan eklenmiş bir üretici örneği (`src/compiler/native/driver.iyi:1098`). **DOĞRULANDI**

### 3. Derleyici çalışma ortamına ne kadar bağlı?

Gevşek, yalnızca adlarla. Program iyi'nin çekirdeğini kullanıyorsa `__iyi_new`, `__iyi_once`, `__iyi_preempt` gibi işlevler çağrılıyor, kullanmıyorsa onlarsız da oluyor: `src/compiler/lower/preempt.iyi:43`, `src/compiler/lower/primitives.iyi:1110`. **DOĞRULANDI**

### 4. İşletim sistemine bağlı olmayan kod üretebilir mi?

Evet, `--prelude empty` ve `primitives.iyi` dosyasını `require` ederek. E10'da çıkan nesnede, kaynağın kendi andıklarından başka tanımsız sembol yok. x86-64, AArch64 ve wasm32 için **DOĞRULANDI**.

### 5. Hangi parçalar olduğu gibi kullanılabilir?

Çözümleyiciler, tip denetimi, makrolar, ara kod, doğrulayıcı, iyileştirici (boyut düzeyi eksik), paket yöneticisi, biçimleyici, dil sunucusu, test koşucusunun ön bölümü. Okuyarak **DOĞRULANDI**; iyileştirici ve indirme adımı ayrıca E12 ile.

### 6. Hangileri değişmeli?

| Parça | Neden |
|---|---|
| Register dağıtıcı | Yığına taşınan her değer sekiz bayt: `src/compiler/native/regalloc_linear.iyi:35` |
| Makine ara kodu | Tam sayı işlemleri 64 bit: `src/compiler/native/mir.iyi:56` |
| 64 bit sayıları bölme | Bugün hiçbir hedefin buna ihtiyacı yok: x86-64, AArch64 ve wasm32'nin hepsinde 64 bit işlem var. 32 bit ARM ve RISC-V için gerekir. **YOK** |
| ELF | Yalnızca 64 bit: `src/compiler/native/obj/elf.iyi:25` |
| Bağlayıcı | Betik, bellek bölgesi ve sabit adres yok |
| Çekirdek (prelude) | Tanımadığı platformu reddediyor: `src/iyi/prelude.iyi:1883` |

### 7. Hedefe özel varsayımlar koda yayılmış mı?

Orta düzeyde. `src/compiler` altında 119 `.iyi` dosyası bir mimari adı anıyor. Bunların 40'ı `native/`, `llvm/` ve `tools/` dışında, çoğu yalnızca açıklama satırında. `native/` dışında karar veren yerler az: `src/compiler/lower/c_abi.iyi:97`, `src/compiler/ir/layout.iyi:56`, `src/compiler/platform/target.iyi:131` ve `src/compiler/lower/preempt.iyi`. **DOĞRULANDI**

### 8. Birbirinden bağımsız birden çok hedef ayarını destekliyor mu?

Hedef adı (triple) düzeyinde evet, çip düzeyinde hayır. `--mcpu` ad kabul ediyor, ama kod mimarinin en temel hâli için üretiliyor (`src/compiler/platform/cpu_names.iyi:2`). Bellek boyutu, özellikler ya da bağlayıcı düzeni için bir ayar nesnesi yok. **DOĞRULANDI**

## LLVM'den ne kaldı?

| | Durum |
|---|---|
| 0.22.0'da | X86, AArch64, ARM, AVR ve WebAssembly var: `scripts/build-static-llvm.sh:67`. RISC-V ve Xtensa yok |
| Yeni derleyicinin komutunda | Yok. `--emit llvm-ir` adıyla reddediliyor: `src/compiler/command/removed.iyi:45` |
| Kaynak ağacında | Testler için, iyi ara kodundan LLVM'in C arayüzüne bir köprü var: `src/compiler/backend/llvm/translate.iyi:1`. 0.24.0'dan sonra ne olacağı **BİLİNMİYOR** |

Üç şey birbirine karıştırılmamalı:

| | ARM Cortex-M | RV32 | AVR | Xtensa |
|---|---|---|---|---|
| LLVM'de kod üreticisi var | Evet | Evet | Evet | Ana sürümde deneysel, Espressif kendi kopyasını sürdürüyor |
| iyi 0.22.0 kod üretiyor | DOĞRULANDI | YOK | DOĞRULANDI (yalnızca nesne) | YOK |
| iyi 0.23 geliştirme kod üretiyor | YOK | YOK | YOK | YOK |
| iyi bir çip için tam firmware üretiyor | YOK | YOK | YOK | YOK |

64 bit ARM Linux için program üretebilmek, bunların hiçbiri hakkında bir şey söylemez.

`pointer_bit_width` işlevi `arm` ve `avr` için hâlâ cevap veriyor (`src/compiler/platform/target.iyi:136`). Bu destek değil, eski derleyiciden aktarımın izi.

## Kod üreticisinin ayarları

| | Durum |
|---|---|
| Kod modeli | Yalnızca `small`: `src/compiler/command/removed.iyi:36` |
| Yer değiştirme modeli | Linux'ta static PIE, seçenek yok |
| İyileştirme düzeyi | `-O 0`, varsayılan, `--release`. Diğer bütün düzeyler release'i seçiyor: `src/compiler/command/execute.iyi:267` |
| Kullanılmayanı atma | Kullanılmayan işlevleri derleyici ayıklıyor, kullanıcıya seçenek yok. KISMEN DOĞRULANDI |

## Deneyler

Ortam: x86-64 Linux, LLVM 18.1.3 araçları, QEMU 8.2.2. "0.22", yayınlanmış `iyi 0.22.0`. "0.23 geliştirme", bu commit'in 0.22.0 ile `scripts/stage.sh` üzerinden derlenen birinci aşaması. İkinci ve üçüncü aşama derlenmedi, yani yayınlanacak derleyicinin birebir aynısı değil. `cn`, onunla derlenen `src/compiler/tools/compile_native.iyi`.

| | Ne çalıştırıldı? | Sonuç |
|---|---|---|
| E1 | 0.22: `iyi build --release --cross-compile --prelude mcu --target arm-none-eabi --mcpu cortex-m3`. `mcu.iyi`, `primitives.iyi` kopyası üstünde küçük bir dosya | Thumb-2 nesnesi. Üç register yazımı üç `str` komutu, çalışma ortamı çağrısı yok |
| E2 | LLD ve bir bağlayıcı betiğiyle bağlanan termostat, `qemu-system-arm -M lm3s6965evb` ile | Başlangıç, kesme tablosu (bağlayıcı betiğinden), SysTick kesmesi, seri çıktı ve taşma paniği çalışıyor. C ve assembly dosyası yok |
| E3 | Aynı program C ile (clang 18, taşma denetimi `__builtin_add_overflow` ile) | Hız ayarı: iyi 1.024 bayt, C 1.027. Boyut ayarı: iyi `-Oz` 736, `-Os` 800, C `-Os` 680. `.text`+`.data`+`.bss` |
| E4 | 0.22, clang ile derlenen C'ye bağlı, Cortex-M3: küçük ve büyük yapıları değerle geçme ve döndürme, değişken sayıda argüman, geri çağırma, C'nin iyi'yi yapıyla çağırması | Hepsi doğru |
| E5 | 0.22: `IyiAtomic.load/store`, sıra `:not_atomic`, volatile `true` | Düz `ldr`/`str`, yinelenen erişimler korunuyor, Cortex-M0+ ve M4. Cortex-M0+'da `:monotonic` ile yazma, kütüphane çağrısına dönüşüyor |
| E6 | Yığın belleği (heap) olmayan programda `Class.new` | Derleniyor. Nesne `malloc` istiyor. Uyarı yok. 0.23 ara kodunda da aynı |
| E7 | `@[Section(...)]`, `@[LinkSection(...)]` | "undefined constant": böyle bir işaret yok |
| E8 | 0.22 `--emit llvm-ir`, hedef adı ve düzen elle değiştirildi, `llc -march=riscv32` | `qemu-system-riscv32 -M virt` üzerinde çalışıyor |
| E9 | 0.23 geliştirme, desteklenmeyen altı hedefle `--target` | Hepsi, desteklenen altı hedefin listesiyle reddedildi |
| E10 | 0.23 geliştirme, `iyi build --cross-compile --prelude empty` ve `require "./primitives"` | x86-64 ve AArch64 için bağımsız nesne. `--prelude mcu` reddediliyor |
| E11 | E5'in programı `cn --emit ir` ile | `volatile load` ve `volatile store`, `--release` hiçbirini silmiyor |
| E12 | `cn app.iyi --emit ir --release --target wasm32-unknown-unknown`, LLVM koduna çeviren 30 satırlık betik, `thumbv7m` ve `riscv32` için `llc`, küçük bir C başlangıcı, LLD | Termostat iki emülatörde de çalışıyor. C bölümüyle 988 ve 1.284 bayt |
| E13 | C'ye değerle geçen bir yapı, wasm32 ara kodu | Adres olarak geçiyor (wasm32 kuralı). ARM ve RISC-V için yanlış |
| E14 | 0.23 geliştirmede `--prelude empty` ile C işlevine proc vermek | Nedenini söyleyerek duruyor: program `__crystal_raise_closure_to_c` tanımlamalı |
| E15 | 0.23 geliştirmede sıradan `hello`, x86-64 Linux | Düz 320 KB, release 234 KB: normal çalışma ortamının boyutu |
| E16 | 0.23 geliştirme, `--prelude empty`, `import std/int` | Derleniyor, `UInt32` üstünde bit işlemleri çalışıyor |
| E17 | 0.23 geliştirme, `--prelude empty`, dışa açık bir `fun` içinde okunan `TABLE = 3 &* twice(7)` sabiti | Değeri `__crystal_main` yazıyor; ilk okumada değil, dosyanın içinde de değil. Kendi `fun`'ından başlayan ve `main` çağırmayan program **hiçbir uyarı olmadan 0 okuyor** |

Denenmeyenler: gerçek donanım, baştan sona Cortex-M0+ firmware'i, ARM'da kayan noktalı sayıların çağrı kuralları, yaklaşık 100 satırdan uzun programlar, hata ayıklayıcı oturumu.

### E12'nin betiği

Yalnızca deneme programlarında geçen yapıları tanır. Sonuç yinelenebilsin diye buraya kondu.

```python
"""Research tool: iyi's IR text -> LLVM IR text for a 32-bit bare-metal triple."""
import re, sys
T = {"arm": ("thumbv7m-unknown-none-eabi", "e-m:e-p:32:32-Fi8-i64:64-v128:64:128-a:0:32-n32-S64"),
     "riscv": ("riscv32-unknown-none-elf", "e-m:e-p:32:32-i64:64-n32-S128")}[sys.argv[1]]
out, used = [], {}
for l in sys.stdin.read().split("\n"):
    if l.startswith("target triple"): l = f'target triple = "{T[0]}"'
    elif l.startswith("target datalayout"): l = f'target datalayout = "{T[1]}"'
    l = l.replace("iyicc ", "")
    if re.match(r"(define|declare) ", l):
        l = re.sub(r"\) \[[^\]]*\]( \{)?$", lambda m: ")" + (m.group(1) or ""), l)
    if " = phi " in l: l = re.sub(r"label (%[^ ,\]]+)", r"\1", l)
    m = re.match(r"(\s*(?:%\S+ = )?)(volatile )?(load|store) (.*), align (\d+)(?: atomic (\w+))?$", l)
    if m:
        pre, vol, op, body, al, order = m.groups()
        l = f"{pre}{op} {'atomic ' if order else ''}{vol or ''}{body}{' ' + order if order else ''}, align {al}"
    l = l.replace("\\x", "\\")  # a name's escapes
    def intrinsic(m):
        name = m.group(1)
        t = name.rsplit(".", 1)[1]
        used.setdefault(name, None)
        ty = "{ %s, i1 }" % t if "with.overflow" in name else t if "expect" in name else "void"
        args = [a.split(" ")[0] for a in re.split(r", (?=[ip]\w* )", m.group(2)[1:-1])]
        used[name] = f"declare {ty} @{name}({', '.join(args)})"
        return f"call {ty} @{name}{m.group(2)}"
    l = re.sub(r"intrinsic (llvm\.[\w.]+)(\(.*\))", intrinsic, l)
    l = re.sub(r"^(\s+(?:%\S+ = )?call .*\)) \[[^\]]*\]$", r"\1", l)
    l = re.sub(r"= trunc (?:nuw |nsw )+", "= trunc ", l)  # newer than LLVM 18
    out.append(l)
print("\n".join(out + list(used.values())))
```

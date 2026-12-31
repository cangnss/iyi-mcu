# 08. Bare-metal ve RTOS

## Bare-metal

### Kim ne yapıyor?

| Görev | Bugün | Önerilen sahibi |
|---|---|---|
| Reset işleyicisi | iyi ile DOĞRULANDI: en üst düzeyde `fun reset : NoReturn` (E2) | Mimari paketi |
| Yığın işaretçisi | Cortex-M kesme tablosundan alıyor. RISC-V iki komut assembly istiyor (E8, E12) | Kesme tablosu; naked bir `fun` |
| `.data` kopyalama, `.bss` sıfırlama | iyi ile DOĞRULANDI (E2) | Mimari paketi |
| Kesme tablosu | DOĞRULANDI. Kaynaktan bir sembol yerleştirilemediği için (E7) bağlayıcı betiği sembollerden yazıyor | Şimdi bağlayıcı betiği, sonra `@[Section]` |
| Bağlayıcı betiği | Elle yazıldı (E2) | Çip tanımından üretilir |
| Kesme işleyicileri | Cortex-M'de DOĞRULANDI: dışa açık bir `fun` (E2) | HAL üzerinden kullanıcı kodu |
| Saatler ve PLL | Dokunulmadı | Çip paketi |
| Panik | DOĞRULANDI: `__crystal_raise_overflow` işlevini program tanımlıyor ve yazdırıyor (E2) | Profil, bir kancayla |
| Açılış bilgisi | RP2350'nin açılış ROM'u bir bilgi bloğu arıyor, bulamazsa programı başlatmıyor ([bir anlatım](https://metebalci.com/blog/using-a-pico2-rp2350-without-the-pico-sdk-build-system/)) | Çip paketi |
| Çalışırken hesaplanan sabitler | Yalnızca programın `main`'i yazıyor, yoksa sessizce sıfır (DOĞRULANDI, E17) | Başlangıç `main`'i çağırır, bir test bunu denetler |

Derleyicinin payı küçük: doğru kod, dışa açık adlar, bölümler. **Derleyiciye başlangıç kodu konmamalı.**

### Bir programın başlaması

```mermaid
sequenceDiagram
  participant ROM as Açılış ROM'u / donanım
  participant R as reset (iyi)
  participant C as Saat ayarı (çip)
  participant A as Uygulama
  ROM->>R: SP ve PC'yi yükler
  R->>R: .data kopyala, .bss sıfırla
  R->>C: saatler, watchdog
  C->>A: main (hesaplanan sabitler, sonra program)
  A-->>R: dönmek paniktir
```

Kopyalama döngüsü bellek henüz geçerli değilken çalışır. Bu yüzden volatile erişim kullanmalı ve hiçbir değişkene dokunmamalı. E2'deki öyle yapıyor. Derleyici onu `memcpy` çağrısına çevirse bile, `memcpy` ancak flash'taysa ve böyle değişkenlere dokunmuyorsa doğru olurdu. Bunun testi, komutları okumaktır.

### Bellek haritası

| Bölge | İçinde ne var? |
|---|---|
| Flash | Kesme tablosu, kod, sabit metinler, `.data`'nın ilk değerleri |
| RAM, alt | `.data`, `.bss`, havuzlar, isteğe bağlı yığın belleği |
| RAM, üst | Aşağı doğru büyüyen çağrı yığını |

Çalıştıktan sonra tavsiye: yığını RAM'in *altına* koy. Böylece taşınca değişkenlerin üstüne yazmak yerine hata verir.

### Kesmeler

| | Cortex-M | RISC-V |
|---|---|---|
| Bir işleyici | Sıradan bir işlev | Kullandığı her şeyi saklayan ve `mret` ile biten işlev |
| iyi'de | DOĞRULANDI | Naked bir giriş ister. YOK |
| Öncelikler | NVIC | Çipe özgü (CLINT, PLIC, Espressif'inki) |

**Yanlış yazılan bir ad geçmemeli.** İşleyicinin adı hiçbir kesmeye uymuyorsa derleme başarısız olmalı. C'de bu hata insanlara günler kaybettiriyor. Üretilen bağlayıcı betiği bunu denetleyebilir.

Bir işleyicinin yapmaması gerekenler: bellek ayırmak, beklemek, yavaş bir seri porttan uzun mesajla panik yapmak. İlkini profil engeller, diğerleri belgede anlatılır.

### Panik

Her program için üç seçenek: yazdır ve dur (geliştirme), yeniden başla (sahada) ya da bir işlev çağır. Flash'tan kazanmak için mesajlar çıkarılabilir. Hiç istenmeyen bir taşma denetimi `&+` ile yazılır. Bütün denetimleri kapatan bir düğme yok, önerilmiyor da.

## RTOS

**Yenisini yazma.** Var olana bağlan.

### iyi'nin burada kendi eşzamanlılığı gerekli mi?

Başta hayır. iyi'nin `group` ve `spawn`'ı bir görev yöneticisi, büyüyen yığınlar ve çöp toplayıcının işbirliğini ister (`src/iyi/prelude.iyi:39`). Projenin kendi kuralı, bunu taşıyamayan hedefe taklit vermek yerine hiçbir şey vermemek. Mikrodenetleyiciler için de aynı kural geçerli olmalı.

| Kavram | FreeRTOS | Zephyr | iyi'de ilk sürüm (ÖNERİ) |
|---|---|---|---|
| Görev | `xTaskCreateStatic` | `k_thread_create` | `Task(STACK).start { ... }`, statik yığın, değişken yakalamayan blok |
| Mutex | `xSemaphoreCreateMutexStatic` | `k_mutex` | `RtosMutex(T)`, değere yalnızca `lock { }` içinde ulaşılır |
| Semafor | `xSemaphoreCreateBinaryStatic` | `k_sem` | `Semaphore` |
| Kuyruk | `xQueueCreateStatic` | `k_msgq` | Düz değerlerden `Queue(T, N)` |
| Zamanlayıcı | `xTimerCreateStatic` | `k_timer` | `Every.new(ms, ->f)` |
| Kesmeden kullanım | `...FromISR` işlevleri | Çoğunlukla aynı işlevler | Ayrı metotlar, `send_from_interrupt` |
| Göreve özel bellek | Birkaç işaretçi | Derleyicinin TLS'i | Sunulmaz |

Hepsi *statik* biçimleri kullanır: yığın belleği yok.

| | |
|---|---|
| Derleyici ne yapmalı? | Yeni bir şey değil. Görevler, tek işaretçi argümanı olan C işlevleri |
| Neye dikkat? | Göreve verilen blok değişken yakalamamalı. 0.23'te denetim yalnızca çalışırken var (E14) |
| Veri yarışları | `Share`, iyi'nin kendi `spawn`'ını denetler, RTOS görevini değil. Bunu açıkça yaz |
| `std`'nin `Mutex`'i | iyi'nin görev yöneticisindeki fiber'ları bekletir. RTOS altında kullanılmamalı |

İleride, tanımlar kendini kanıtlarsa, `group` RTOS görevlerinin üstüne kurulabilir. Bu araştırma konusu.

### Sıra

1. **FreeRTOS**, çünkü ESP-IDF'in içinde var: tek tanım hem ESP32-C3'e hem yalın kartlara yarar.
2. **Zephyr**, konuk olarak: Zephyr uygulamasında bir iyi nesnesi. Derleme düzeni ve devicetree'si yeniden yapılmaz.
3. Diğerleri istenince.

## Kabul ölçütleri

Bare-metal:
- Bir program, yalnızca iyi ile yazılmış başlangıç koduyla emülatördeki Cortex-M3 ve RV32'de açılır.
- Yanlış adlı bir işleyici derlemeyi durdurur.
- Gerçek bir kart 1.000 kez yeniden başlatılınca hepsinde `main`'e ulaşır.

RTOS:
- İki görev ve bir kuyruk, yığın belleği kullanmadan 24 saat çalışır, en yüksek yığın kullanımları raporlanır.
- Bir kesme, kuyruk üzerinden bir görevi uyandırır. Gecikme, aynı programın C'siyle yan yana ölçülür.

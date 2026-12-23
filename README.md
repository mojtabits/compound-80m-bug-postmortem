<div align="center">

# 🛡️ Compound Finance $80M Single-Character Bug — Security Post-Mortem

**کالبدشکافی امنیتی باگ ۸۰ میلیون دلاری کامپاند: چگونه جا افتادن یک علامت `=` بزرگ‌ترین فاجعه منطقی دیفای را رقم زد؟**

[![Severity](https://img.shields.io/badge/Severity-CRITICAL-EF4444?style=for-the-badge)](https://github.com)
[![Impact](https://img.shields.io/badge/Financial%20Exposure-$80M%2B-F59E0B?style=for-the-badge)](https://github.com)
[![Category](https://img.shields.io/badge/Category-Smart%20Contract%20Logic%20Flaw-3B82F6?style=for-the-badge)](https://github.com)
[![Author](https://img.shields.io/badge/Researcher-Mojtaba%20Ghadimi%20(%40mojtabit)-10B981?style=for-the-badge)](https://instagram.com/mojtabit)

*Curated & Analyzed by **Mojtaba Ghadimi (`@mojtabit`)** — Blockchain Security Researcher & Smart Contract Auditor*

</div>

---

## 📌 Executive Summary | خلاصه اجرایی (فارسی)

در تاریخ **۳۰ سپتامبر ۲۰۲۱**، پس از اجرای پروپوزال ۶۲ (Proposal 62) روی پروتکل دیفای **Compound Finance**، یک اشتباه تایپیِ به ظاهر بی‌اهمیت — استفاده از عملگر **`>`** به جای **`>=`** در فایل `Comptroller.sol` — باعث شد بیش از **۸۰ میلیون دلار** توکن `COMP` به صورت ناخواسته از خزانه پروتکل خارج شود.

این گزارش یک **مطالعه موردی دفاعی و آموزشی (Educational Security Post-Mortem)** است تا توسعه‌دهندگان قرارداد هوشمند و متخصصان تست نفوذ بلاک‌چین دقیقاً ببینند:
1. چرا یک کاراکتر اشتباه در منطق قرارداد هوشمند می‌تواند کل سرمایه یک پروتکل را به خطر بیندازد.
2. مکانیزم ریاضی و فنی بروز این خطا چگونه بوده است.
3. چگونه با چک‌لیست آدیت و تست‌های Invariant جلوی تکرار چنین فاجعه‌ای را بگیریم.

---

## 🔍 The $80,000,000 Single-Character Diff | دقیقاً همان یک خط کد

در تابع توزیع پاداش (`distributeSupplierComp`) داخل قرارداد `Comptroller.sol`، قرار بود اگر شاخص اولیه کاربر صفر (`0`) بود و بازار تازه مهاجرت کرده بود، شاخص کاربر با `compInitialIndex` (`1e36`) برابر شود تا پاداشِ گذشته‌ای که به او تعلق نداشته محاسبه نشود:

```diff
  // Comptroller.sol — Proposal 62 vs Proposal 64 (Patched)
  function distributeSupplierComp(address cToken, address supplier) internal {
      CompMarketState storage supplyState = compSupplyState[cToken];
      Double memory supplyIndex = Double({mantissa: supplyState.index});
      Double memory supplierIndex = Double({mantissa: compSupplierIndex[cToken][supplier]});
      compSupplierIndex[cToken][supplier] = supplyIndex.mantissa;

-     if (supplierIndex.mantissa == 0 && supplyIndex.mantissa > compInitialIndex) {
+     if (supplierIndex.mantissa == 0 && supplyIndex.mantissa >= compInitialIndex) {
          supplierIndex.mantissa = compInitialIndex;
      }

      Double memory deltaIndex = sub_(supplyIndex, supplierIndex);
      uint supplierTokens = CToken(cToken).balanceOf(supplier);
      uint supplierDelta = mul_(supplierTokens, deltaIndex);
      compAccrued[supplier] = add_(compAccrued[supplier], supplierDelta);
  }
```

> **نکته کلیدی:** در لحظه مهاجرت بازار، مقدار `supplyIndex` دقیقاً برابر با `compInitialIndex` (`1e36`) بود. چون شرط به جای `>=` به صورت اکید `>` نوشته شده بود، عبارت `1e36 > 1e36` مقدار `false` برگرداند!

---

## 🧠 Root-Cause Flow | نمودار مکانیزم بروز باگ

```mermaid
flowchart TD
    A["Proposal 62 Executed<br/>supplyIndex = compInitialIndex (1e36)"] --> B["User Interacts with Market<br/>supplierIndex == 0"]
    B --> C{"Strict Check:<br/>supplyIndex > compInitialIndex ?"}
    C -- "1e36 > 1e36 = FALSE ❌" --> D["supplierIndex Remains 0!"]
    D --> E["Reward Calculation:<br/>Delta = 1e36 - 0 = 1e36"]
    E --> F["Massive Unintended COMP Payout<br/>($80M+ Exposure, Locked by Timelock)"]
    C -- "Patched (>=) = TRUE ✅" --> G["supplierIndex = 1e36<br/>Delta = 0 (Safe)"]
```

---

## 🧮 Mathematical Breakdown | تحلیل ریاضی خطا

| Parameter | Intended (Patched `>=`) | Vulnerable (`>`) |
| :--- | :---: | :---: |
| `supplyIndex` | `1e36` | `1e36` |
| `compInitialIndex` | `1e36` | `1e36` |
| `supplierIndex` (after check) | `1e36` | **`0`** |
| `deltaIndex = supplyIndex - supplierIndex` | `0` | **`1e36`** |
| **Result** | **0 extra COMP** ✅ | **$80M+ unintended COMP drained** ❌ |

و بدتر از همه: به دلیل تغییرناپذیری قراردادهای هوشمند (Immutability) و قفل زمانی حاکمیت (Governance Timelock)، تیم توسعه‌دهنده نتوانست این یک کاراکتر را در لحظه اصلاح کند و مجبور شد چند روز برای اجرای Proposal 64 صبر کند!

---

## 🛡️ 5-Step Smart-Contract Logic Audit Checklist | چک‌لیست ۵ مرحله‌ای آدیت

برای مطالعه کامل نسخه فارسی چک‌لیست، فایل [CHECKLIST_FA.md](./CHECKLIST_FA.md) را ببینید:

1. **Boundary & Off-by-One Audit (`>` vs `>=`, `<` vs `<=`):** هر شرط مقایسه‌ای روی Index، Timestamp، Balance و Threshold باید دقیقاً در نقطه مرزی (`==`) تست شود.
2. **State Migration & Initialization Tests:** هر آپگرید یا پروپوزال حاکمیتی باید روی فورک شبکه اصلی (Mainnet Fork) با وضعیت واقعی کاربران قدیمی (`0` و غیرصفر) شبیه‌سازی شود.
3. **Invariant & Fuzz Testing (Foundry):** تعریف قوانین شکست‌ناپذیر (مثلاً: *«پاداش قابل برداشت یک کاربر هرگز نمی‌تواند از سقف بودجه دوره بیشتر شود»*).
4. **Circuit Breakers & Emergency Pause:** داشتن مکانیزم توقف اضطراری (Guardian / Pause) برای جلوگیری از تخلیه کامل خزانه در زمان Timelock.
5. **Independent White-Hat Audit Before Mainnet:** بازبینی کد توسط متخصص تست نفوذ مستقل پیش از نهایی‌سازی پروپوزال یا دیپلوی روی شبکه اصلی.

---

## 📂 Repository Structure

- [`README.md`](./README.md) — Executive Bilingual Post-Mortem Report
- [`CHECKLIST_FA.md`](./CHECKLIST_FA.md) — چک‌لیست کامل فارسی آدیت خطاهای منطقی قرارداد هوشمند
- [`VulnerableComptrollerSnippet.sol`](./VulnerableComptrollerSnippet.sol) — Annotated educational snippet of the `>` bug
- [`PatchedComptrollerSnippet.sol`](./PatchedComptrollerSnippet.sol) — Patched `>=` implementation with boundary invariant notes

---

## ⚠️ Disclaimer
This repository is strictly for **defensive cybersecurity research and smart-contract auditing education**, documenting a historical, publicly disclosed, and long-patched vulnerability (Compound Finance Proposal 62, 2021).

---

<div align="center">

**Mojtaba Ghadimi — Blockchain Security & Smart Contract Auditing**  
Instagram: [@mojtabit](https://instagram.com/mojtabit)

</div>

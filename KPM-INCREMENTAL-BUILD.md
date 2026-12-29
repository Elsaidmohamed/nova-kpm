# إصلاح KPM والبناء التزايدي — nova-kpm

هذا الدليل يشرح استعادة شجرة النواة المعدّلة والبناء من دون إعادة بناء نظيفة. أصول الإصلاح الجديدة موجودة في Release `v1.0.0-kpm` تحت أسماء تحمل التاريخ `20261229`؛ الأصول القديمة لم تُستبدل.

## ما الذي اتصلح؟

1. تفعيل `CONFIG_KPM=y` بصورة دائمة في Kconfig و`root-options.fragment`، وفرض التفعيل والتحقق منه قبل كل build. ويُفرض كذلك `CONFIG_KALLSYMS=y` و`CONFIG_KALLSYMS_ALL=y` المطلوبان لـnon-GKI.
2. مواءمة UAPI وجسر KPM مع Nova، مع احترام سقف `kpimg` المرفق: يقبل واجهة manager حتى 8192 بايت لكن لا يمرر للـbackend أكثر من 4096 بايت. العمليات الأحدث غير المتاحة ترجع `-EOPNOTSUPP` لتستعمل `ksud` الـfallback الرسمي.
3. إخراج `Image.kpm` مستقلًا عن `Image` الخام، ثم التحقق منه آليًا باستخدام `kptools` واشتراط `patched=true`.
4. إصلاح SELinuxFS بإزالة الرفض المبكر الذي كان يحدث قبل حجز transaction؛ وإزالة تعديل البايت في hook `setprocattr` حتى يتولى parser الأصلي التحقق.

لم تُضف ملفات أو hooks لـSUSFS. البناء وفحص الصورة لا يعادلان اختبار الإقلاع على الهاتف؛ التشغيل الفعلي يظل بحاجة إلى اختبار على الجهاز.

## المتطلبات

- Linux ARM64؛ البيئة المستخدمة للبناء كانت Ubuntu 24.04 ARM64.
- LLVM/Clang 14 وأدوات بناء kernel المعتادة. أداة toolchain المرفقة مخصصة لـLinux ARM64.
- مساحة قرص كافية لشجرة kernel و`out/` وملف workspace المضغوط.

## تنزيل واستعادة المصدر الصحيح

من clone للمستودع نفسه:

```sh
gh release download v1.0.0-kpm \
  --repo Elsaidmohamed/nova-kpm \
  --pattern 'nova-kpm-workspace-20261229.tar.gz' \
  --pattern 'clang14-toolchain-linux-arm64.tar.gz' \
  --pattern 'Kernel419-Nova-KPM-4.19.259-SELinux-fix-20261229.zip' \
  --pattern 'SHA256SUMS-20261229.txt'
sha256sum -c SHA256SUMS-20261229.txt
sudo tar -xzf clang14-toolchain-linux-arm64.tar.gz -C /
tar -xzf nova-kpm-workspace-20261229.tar.gz -C .
```

الـworkspace ينشئ `kernel419/` و`release-assets/` بجوارهما في جذر المستودع. احتفظ بـ`kernel419/out/` وملف `out/.config`؛ فهما جزء من حالة البناء التزايدي.

## البناء التزايدي

لا تشغّل `make clean` أو `make mrproper`؛ ذلك يمسح حالة `out/` ويحوّل البناء إلى بناء كامل. شغّل من جذر المستودع:

```sh
./build-incremental.sh
```

السكربت يفعّل خيارات KPM وKALLSYMS، يشغّل `olddefconfig`، ويتأكد من أن الخيارات الثلاثة تساوي `y`، ثم يبني `Image` و`dtbo.img` باستخدام Clang 14. بعد ذلك يستخدم `release-assets/kptools-sukisu-v0.14.0` و`release-assets/kpimg-sukisu-v0.14.0-abi-v2` لإنشاء:

```text
kernel419/out/arch/arm64/boot/Image.kpm
```

نجاح السكربت يتضمن تحقق `kptools -l` من أن الصورة `patched=true`. لا تومض `Image` الخام؛ صورة KPM المعدّلة هي `Image.kpm`.

## تحديث ZIP بعد البناء

فك حزمة AnyKernel3 الإصلاحية، واستبدل صورة النواة بالصورة المعدّلة، ثم أعد ضغط محتويات الحزمة من داخل مجلدها:

```sh
mkdir -p package-incremental
unzip -q Kernel419-Nova-KPM-4.19.259-SELinux-fix-20261229.zip -d package-incremental
cp kernel419/out/arch/arm64/boot/Image.kpm package-incremental/kernels/miui/Image
# إذا تغيّر dtbo في بنائك، حدّثه أيضًا:
cp kernel419/out/arch/arm64/boot/dtbo.img package-incremental/kernels/miui/dtbo.img
rm -f Kernel419-Nova-KPM-4.19.259-SELinux-fix-20261229.zip
(cd package-incremental && zip -qr ../Kernel419-Nova-KPM-4.19.259-SELinux-fix-20261229.zip .)
unzip -t Kernel419-Nova-KPM-4.19.259-SELinux-fix-20261229.zip
```

تأكد أن `kernels/miui/Image` داخل ZIP هو `Image.kpm` لا `Image` الخام. ولا تعتبر اجتياز فحص ZIP أو `kptools` دليلًا على أن النواة أقلعت على هاتفك؛ لم يُجرَ اختبار تشغيل للهاتف في عملية الإصلاح هذه.

## حدود التشخيص

المقارنة تثبت وجود اختلاف بين واجهة Nova الحديثة ونسخة `kpimg` المرفقة، كما تثبت أن حد قائمة `ksud` القياسية 1024 بايت، أي أقل من سقف backend البالغ 4096. لذلك لا يمكن نسبة رسالة `EINVAL` وحدها إلى تجاوز حجم القائمة. الإصلاح يطابق الجسر مع الـbackend المتاح ويستخدم fallbacks Nova؛ تأكيد سلوك التطبيق نفسه يتطلب اختبار التشغيل على الجهاز.

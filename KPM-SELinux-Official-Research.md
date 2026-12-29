# نتائج مقارنة Nova الرسمية وإصلاح KPM وSELinux

تاريخ الفحص والبناء: 2026-12-29. تمت مقارنة التنفيذ المحلي مع SukiSU-Nova الرسمي عند commit `4d2be92086794b33afad813e7e032dab99a97623`، ومع واجهة SukiSU الأساسية عند commit `c8051be35821675e3ccda269f7743a3b840d1144`، ومع KernelPatch عند commit `1c5b608916357ac86a94cc736e235db1fac4a29d`.

## تفعيل KPM على Linux 4.19

طريقة Nova الرسمية تتطلب `CONFIG_KPM=y`. وفي non-GKI تتطلب أيضًا `CONFIG_KALLSYMS=y` و`CONFIG_KALLSYMS_ALL=y`. تعريف KPM الرسمي يعتمد على `KSU && 64BIT` ويختار خياري KALLSYMS. دليل الدمج يوصي لـARM64 4.19+ بخيار `CONFIG_KSU_HACK_ARM64_BRANCH_LINK=y` بدل الاعتماد على تعديلات يدوية لمداخل الفروع. وفق README الرسمي، backport `set_memory.h` مطلوب لما دون 4.19، لا لـ4.19.259. [1] [2] [3]

في إعداد الهدف كان `out/.config` يحوي KPM وKALLSYMS مفعّلة، لكن `root-options.fragment` كان يصرّح `# CONFIG_KPM is not set`، وكان Kconfig المحلي يضع `default n`. عُدّل المصدران ومسار البناء كي يفرض الخيارات الثلاثة ويفحصها قبل التجميع.

## عدم تطابق واجهة KPM

UAPI الرسمي يضيف `HOST=9` و`COMMANDS=10` و`CONTROL_OUT=11` و`CONFIG=12`، ويعرّف layouts الخاصة بـ`ksu_kpm_config_cmd` و`ksu_kpm_control_out_cmd`. [4]

`ksud` الرسمي يتعامل مع بعض هذه العمليات عبر fallback: `HOST` يعود إلى `VERSION` عند عدم الدعم، و`COMMANDS` إلى ملف KPM المثبّت، و`CONTROL_OUT` إلى `CONTROL`. كما يعود `LOAD_EVENT` إلى `LOAD` عند `-EOPNOTSUPP`. قائمة الوحدات تطلب 1024 بايت، بينما إخراج `ctl0` قد يطلب 8192 بايت. [5]

لكن `kpimg` و`kptools` المضمّنين هنا مبنيان من KernelPatch عند commit `1c5b608...`: ذلك backend يدعم عمليات supercall من 0 إلى 8 فقط، ويحدّ buffers إلى 4096 بايت؛ العملية غير المعروفة ترجع `-EOPNOTSUPP`. [6] [7]

لذلك عُدّل الجسر المحلي ليفصل حد واجهة manager (8192) عن حد backend (4096)، ويقصّ buffers الممرّرة إلى `kpimg` عند 4096. كما يجيب عن هوية المضيف عبر probe المدعوم، ويعيد `-EOPNOTSUPP` للامتدادات غير المتاحة كي يعمل fallback الرسمي. ومن ضمن ذلك تقييد إخراج `COMMANDS` أيضًا إلى حد backend.

هذا يثبت وجود فجوة بين واجهة Nova الإدارية ونسخة backend المضمّنة، لكنه لا يثبت أن هذه الفجوة وحدها سببت `EINVAL` الظاهرة في التطبيق: قائمة `ksud` الرسمية حجمها 1024 فقط، ولا تتجاوز حد backend. لا تتوافر قراءة runtime لمدخلات ioctl التي أرسلتها نسخة التطبيق عند ظهور الخطأ؛ لذا لا أنسب الرسالة إلى تجاوز حجم القائمة.

## شذوذ SELinuxFS same-FD

في Linux 4.19، `selinux_transaction_write()` يستدعي `simple_transaction_get()` قبل `write_op[]`. والدالة تحجز `file->private_data` قبل نسخ الإدخال أو تحليل SELinux؛ لذلك تُستهلك معاملة الـFD حتى إذا أرجع parser خطأً، وتُرفض المحاولة الثانية على FD نفسه كـbusy. [8] [9]

الـwrapper المحلي كان يفحص النص قبل استدعاء الدالة الأصلية، ويرجع `-EINVAL` مباشرة عند تطابق نوع مخفي. هذا يتجاوز حجز transaction، ويطابق نتيجة الاختبار: أول كتابة `EINVAL` ثم نجاح الكتابة الثانية على FD ذاته. Nova الرسمي يعالج `/context` و`/access` داخل دوال `write_op` بعد بدء معاملة SELinuxFS، فلا يتجاوز حجزها. أزيل الفحص المحلي المبكر، فتمر الطلبات الآن إلى مسار SELinux الأصلي، مع إبقاء معالجة ناتج `/access` الموجودة. [10]

## فرق توقيت setprocattr

الـhook المحلي كان يبحث عن نوع KSU ثم يغيّر `str[1]` إلى `;` قبل parser الأصلي. هذا يجعل النص المستهدف يسلك مسار تحليل مختلفًا عن النوع غير الصالح العادي، ويتوافق مع فرق التوقيت الذي أظهره القياس. Nova الرسمي لا يغيّر بايتًا من قيمة السياق قبل parser؛ يمررها إلى `security_context_to_sid_live()` ويتعامل مع `-EAGAIN` عبر parse احتياطي. أزيل تعديل البايت المحلي، وبات parser الأصلي في Linux 4.19 مسؤولًا وحده عن التحقق. [10]

## نتيجة البناء والتغليف

نجح `build-incremental.sh` برمز خروج 0. الإعداد النهائي يثبت `CONFIG_KPM=y` و`CONFIG_KALLSYMS=y` و`CONFIG_KALLSYMS_ALL=y`، ويحتوي `vmlinux` على `do_kpm` و`sukisu_kpm_bridge`. أنشأ `kptools` صورة `Image.kpm` بحجم 46,988,912 بايت، وأظهر فحصه `patched=true` مع `kpimg` إصدار `0xe00` وبنية `arm64`.

نُسخت الصورة المتحققة إلى حزمة AnyKernel3، وأُنشئ ZIP جديد. اجتاز `unzip -t` من دون أخطاء، كما طابقت صورة الحزمة `Image.kpm` بايتًا ببايت. بصمة SHA-256 للحزمة:

`9ca062e14a0e772a71eb17c171e4169ef84cab2088fe07e1481b0347b97a3029`

لم تُضف ملفات أو hooks لـSUSFS. لم يُختبر الإقلاع أو تحميل الوحدات على الهاتف؛ فنجاح التجميع وفحص `kptools` لا يثبت نجاح التشغيل على الجهاز.

## المصادر

[1]: https://sukisu.org/guide/installation "SukiSU Nova Installation Guide"
[2]: https://sukisu.org/guide/how-to-integrate "SukiSU Nova Integration Guide"
[3]: https://github.com/SukiSU-Nova/SukiSU-Nova/blob/4d2be92086794b33afad813e7e032dab99a97623/docs/README.md "SukiSU Nova README"
[4]: https://github.com/SukiSU-Nova/SukiSU/blob/c8051be35821675e3ccda269f7743a3b840d1144/kernel/include/uapi/extension.h "SukiSU Kernel UAPI extension.h"
[5]: https://github.com/SukiSU-Nova/SukiSU/blob/c8051be35821675e3ccda269f7743a3b840d1144/userspace/ksud/src/kpm.rs "SukiSU ksud KPM operations"
[6]: https://github.com/SukiSU-Nova/SukiSU_KernelPatch_patch/blob/1c5b608916357ac86a94cc736e235db1fac4a29d/kernel/patch/sukisu/supercall.h "KernelPatch SukiSU supercall ABI"
[7]: https://github.com/SukiSU-Nova/SukiSU_KernelPatch_patch/blob/1c5b608916357ac86a94cc736e235db1fac4a29d/kernel/patch/sukisu/sukisu.c "KernelPatch SukiSU supercall implementation"
[8]: https://github.com/torvalds/linux/blob/v4.19/fs/libfs.c "Linux v4.19 simple_transaction_get"
[9]: https://github.com/torvalds/linux/blob/v4.19/security/selinux/selinuxfs.c "Linux v4.19 SELinuxFS transactions"
[10]: https://github.com/SukiSU-Nova/SukiSU-Nova/blob/4d2be92086794b33afad813e7e032dab99a97623/kernel/feature/selinux_hide.c "SukiSU Nova SELinux Hide implementation"

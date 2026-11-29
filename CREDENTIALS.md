# بيانات الدخول — حسابات المنظّمين التجريبية

> ⚠️ هذا المستودع **عام**. أي أحد يقرأ هذا الملف يقدر يدخل لوحة المنظّم في أي نسخة تشتغل على هذي البيانات التجريبية.
> لا تستخدم هذي الحسابات ولا كلمة المرور في نسخة حقيقية. لنسخة حقيقية، أنشئ حسابات جديدة بكلمات مرور جديدة.

لوحة المنظّم: http://localhost:3200. تطبيق الزائر (http://localhost:3100) ما يحتاج تسجيل دخول.

قاعدة البيانات تحفظ كلمات المرور مشفّرة (scrypt مع salt) وما يمكن عكسها. الكلمات تحت **تم التحقق منها**: جرّبت كل حساب على الـhash المحفوظ في القاعدة بتاريخ 29 نوفمبر 2026.

## المشروع الحالي — المخطط `wanees_v11`

هذا المخطط اللي يستخدمه التطبيق (`DATABASE_URL` … `?schema=wanees_v11`).

| البريد | الدور | كلمة المرور |
|---|---|---|
| `owner@wanees.demo` | OWNER (مالك) | `Wanees2026` |
| `demo@wanees.demo` | VIEWER (مشاهد) | `Wanees2026` |

## مخططات قديمة في نفس القاعدة

### `wanees_final`

| البريد | الدور | كلمة المرور |
|---|---|---|
| `owner@wanees.demo` | OWNER | `Wanees2026` |
| `demo-admin@wanees.demo` | ADMIN | `Wanees2026` |
| `editor@wanees.demo` | EDITOR | `Wanees2026` |
| `operator@wanees.demo` | OPERATOR | `Wanees2026` |
| `analyst@wanees.demo` | ANALYST | `Wanees2026` |
| `demo@wanees.demo` | VIEWER | `Wanees2026` |
| `invite-check-…@example.test` | — (معطّل) | غير معروفة: حساب اختبار دعوة |

### `public`, `wanees_v04`, `qa_e2e`

| المخطط | البريد | الدور | كلمة المرور |
|---|---|---|---|
| `public` | `owner@wanees.demo` | OWNER | غير معروفة: ليست Wanees2026 |
| `public` | `demo-admin@wanees.demo` | ADMIN | غير معروفة: ليست Wanees2026 |
| `public` | `demo@wanees.demo` | VIEWER | غير معروفة: ليست Wanees2026 |
| `wanees_v04` | `owner@wanees.demo` | OWNER | غير معروفة: ليست Wanees2026 |
| `wanees_v04` | `demo@wanees.demo` | VIEWER | بدون كلمة مرور |
| `qa_e2e` | `owner@wanees.demo` | OWNER | غير معروفة: ليست Wanees2026 |
| `qa_e2e` | `demo@wanees.demo` | VIEWER | بدون كلمة مرور |

"غير معروفة" تعني أن الـhash المحفوظ ما يطابق Wanees2026، وما يمكن استرجاع الكلمة منه. لو تحتاج أحد هذي الحسابات، عيّن له كلمة مرور جديدة.

## رموز الجلسات وأكواد الربط

رموز جلسات المنظّمين والزوار وأكواد الربط في النسخة الاحتياطية محفوظة مشفّرة أيضًا، وما يمكن استرجاعها. وما تحتاجها أصلًا: كلها مؤقتة وتنتهي صلاحيتها، وكل تسجيل دخول جديد يصدر رمز جديد.

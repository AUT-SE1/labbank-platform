# labbank-platform

مخزن مشترک کلاس: **کل LabBank روی یک ماشین.** کد هیچ سرویسی اینجا نیست؛ فقط اینکه **کدوم نسخه از هر سرویس** با **چه تنظیماتی** اجرا بشه.

```
versions.env          کدوم Image از هر سرویس (با برچسب و Digest)
env/common.env        تنظیمات مشترک همه (آدرس RabbitMQ و Kafka؛ مال TAها)
env/<service>.env     تنظیمات زمان اجرای هر سرویس (مال تیم همون سرویس)
compose.yaml          شش سرویس، شش PostgreSQL، RabbitMQ و Kafka
scripts/              check-versions، up، smoke-test
.github/workflows/    verify (هر PR) و deploy-staging (بعد از راه‌اندازی سرور)
```

## قانون اصلی

> **هیچ‌کس Staging رو دستی تغییر نمی‌ده.** برای تغییر چیزی که اجرا می‌شه، فایل رو با Pull Request عوض کنید.

## استقرار سرویس تیم (هر بار همین چهار قدم)

1. در ریپوی تیم، `release.yml` روی `main` (یا تگ `vX.Y.Z`) سبز شده و Image در GHCR هست. Package رو **Public** کنید (صفحه‌ی Package ← Package settings ← Change visibility).
2. در این مخزن یه Branch بسازید (`deploy/<service>-<version>`) و فقط خط سرویس خودتون رو در `versions.env` عوض کنید:
   ```
   LEDGER_IMAGE=ghcr.io/<owner>/labbank-ledger:0.8.0@sha256:<digest از Summary اجرای release>
   ```
   اگه تنظیمات تغییر کرده، `env/<service>.env` خودتون رو هم عوض کنید.
3. Pull Request باز کنید و قالبش رو پر کنید. Workflow **verify** روی یه ماشین موقت GitHub کل سیستم رو با همین `versions.env` بالا میاره و Smoke Test می‌زنه. لاگ همه‌ی سرویس‌ها به‌صورت Artifact با نام `staging-logs` ذخیره می‌شه.
4. verify سبز + تأیید TA ← Merge. اگه در این فاصله PR تیم دیگه‌ای Merge شد، GitHub می‌گه Branch قدیمیه: **Update branch** بزنید تا verify با main تازه دوباره اجرا بشه.

## قواعد `versions.env`

- فقط **خط موجود سرویس خودتون** رو عوض کنید؛ خط تازه اضافه نکنید و به خط بقیه دست نزنید. خط توضیح بالای هر سرویس عمداً اونجاست تا PR دو تیم در Git با هم Conflict نخورن.
- همیشه **برچسب و Digest** با هم: `name:tag@sha256:...`. برچسب برای آدم‌هاست، Digest برای ماشین. `latest` ممنوع.
- برچسب باید واقعاً در GHCR وجود داشته باشه و به همون Digest اشاره کنه؛ Digest رو از Summary اجرای release کپی کنید.
- اسم Image حروف کوچک و به شکل `ghcr.io/<owner>/labbank-<service>`. Package باید Public باشه.
- خط خالی یعنی سرویس هنوز مستقر نشده و اجرا نمی‌شه.
- `scripts/check-versions.sh` همه‌ی این‌ها رو چک می‌کنه (از جمله با پرسیدن از خود GHCR) و verify بدون اون جلو نمی‌ره. روی لپ‌تاپ بدون اینترنت: `CHECK_REGISTRY=0`.

## Secretها

For S3-to-S4 authentication, provision `S3_TO_S4_SERVICE_KEY` as a random
secret and `S3_TO_S4_SERVICE_KEY_SHA256` as its lowercase SHA-256 hex digest in
`STAGING_ENV`. Update both together during rotation. Payment must send the key
in `X-Service-Key`; Risk receives only the digest. The verify workflow creates a
matching temporary pair. Do not deploy the new Risk policy before S3 sends the
header.

- هیچ مقدار Secret در این مخزن نیست. `env/<service>.env` فقط `${KEY}` می‌نویسه و مقدارش از `.env` میاد.
- `.env.example` فهرست **همه‌ی** کلیدهاست. verify برای هر کلید اون فایل یه مقدار تصادفی تازه می‌سازه؛ Staging واقعی مقدارها رو از Secret مخزن `STAGING_ENV` می‌گیره.
- Secret مشترک بین دو سرویس (جلسه‌ی ۱۲): اسم `<CALLER>_TO_<CALLEE>_<WHAT>`، مثلاً `S5_TO_S3_WEBHOOK_SECRET`. هر دو تیم در فایل خودشون می‌نویسن `WEBHOOK_SECRET=${S5_TO_S3_WEBHOOK_SECRET}`.
- کلید تازه لازم دارید؟ در همون PR استقرار به `.env.example` اضافه‌ش کنید؛ TA مقدار واقعی رو در `STAGING_ENV` می‌ذاره.
- مقدارها hex تصادفی‌اند. اگه سرویستون قالب دیگه‌ای می‌خواد (کلید PEM، هش توکن)، خودش موقع شروع از همین مقدار بسازه.

## Broker پیام (RabbitMQ و Kafka)

هر دو همیشه بالا میان، چه سرویسی مستقر شده باشه چه نه. هر سرویس اول `env/common.env` و بعد `env/<service>.env` خودش رو می‌خونه؛ مقدار فایل خودتون برنده‌ست.

| Broker | آدرس داخل Compose | متغیر در common.env |
|---|---|---|
| RabbitMQ (exchange `labbank.events`) | `rabbitmq:5672`، vhost `/` | `RABBITMQ_URL` |
| Kafka | `kafka:9092` | `KAFKA_BOOTSTRAP_SERVERS` |

اگه سرویستون اسم دیگه‌ای می‌خونه (مثلاً `KAFKA_S3_BOOTSTRAP_SERVERS`)، همون اسم رو با مقدار `kafka:9092` در `env/<service>.env` خودتون بذارید. Topicها با اولین استفاده ساخته می‌شن. هیچ‌وقت `localhost:9092` نذارید: داخل Container، `localhost` خود Container خودتونه.

## Smoke Test

1. هر سرویس مستقرشده باید به `/ready` جواب بده. این بخش **همیشه** جلوی Merge رو می‌گیره.
2. **M7** (وقتی S1 تا S4 همه مستقرن): ورود مشتری Seed به S1، ساخت انتقال داخلی در S3 با همون توکن، و پیگیری تا `COMPLETED`. مقدارها در `smoke.env`. فعلاً M7 فقط **هشدار** می‌ده و جلوی Merge رو نمی‌گیره؛ بعد از جلسه‌ی ۱۲ (هویت سرویس‌به‌سرویس) با متغیر مخزن `M7_REQUIRED=true` اجباری می‌شه.

## Rollback

نسخه‌ی جدید خراب بود؟ همون Pull Request رو در GitHub **Revert** کنید و Revert رو Merge کنید. پیش‌شرط: Migrationهای نسخه‌ی جدید با Image قبلی سازگار باشن (Expand/Contract).

## اجرای کل سیستم روی لپ‌تاپ («Staging محلی»)

```bash
cp .env.example .env
bash scripts/up.sh
bash scripts/smoke-test.sh
```
Git Bash روی ویندوز کافیه. Smoke Test سرتاسری (M7) به `jq` و هر چهار سرویس S1 تا S4 نیاز داره؛ اگه یکی مستقر نشده باشه، اون بخش رد می‌شه.

## Staging واقعی

وقتی سرور درس آماده بشه، یه Self-hosted Runner با Label `staging` روی اون نصب می‌شه و Workflow **deploy-staging** بعد از هر Merge همین `scripts/up.sh` رو اونجا اجرا می‌کنه. تا اون موقع این Workflow خاموشه (متغیر مخزن `STAGING_ENABLED`) و verify نقش Staging رو داره.

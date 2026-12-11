# قرارداد API کتابخانه موسیقی آوای کویر

این سند قرارداد پیشنهادی برای اتصال اپ Flutter به پنل مدیریت و سرور فعلی است.
تا وقتی endpointهای زیر روی هاست نصب نشده‌اند، اپ نباید وانمود کند که آرشیو آنلاین فعال است.

## احراز هویت
همه درخواست‌های مدیریتی باید از توکن نشست فعلی استفاده کنند:

`Authorization: Bearer <token>`
`Accept: application/json`

## فهرست آهنگ‌ها
`GET /music/tracks.php`

پاسخ موفق:
```json
{
  "success": true,
  "tracks": [
    {
      "id": "track-001",
      "title": "نام آهنگ",
      "artist": "آوای کویر",
      "audio_url": "https://example.com/audio/song.mp3",
      "artwork_url": "https://example.com/images/cover.jpg"
    }
  ]
}
```

## مدیریت آهنگ (فقط مدیر)
`POST /music/tracks.php`

بدنه:
```json
{
  "action": "create",
  "title": "نام آهنگ",
  "artist": "آوای کویر",
  "audio_url": "https://example.com/audio/song.mp3",
  "artwork_url": "https://example.com/images/cover.jpg"
}
```

برای حذف:
```json
{ "action": "delete", "id": "track-001" }
```

## فهرست موزیک‌ویدیوها
`GET /music/videos.php`

پاسخ موفق:
```json
{
  "success": true,
  "videos": [
    {
      "id": "video-001",
      "title": "نام موزیک‌ویدیو",
      "artist": "آوای کویر",
      "video_url": "https://example.com/video/music.mp4",
      "thumbnail_url": "https://example.com/images/video-cover.jpg"
    }
  ]
}
```

## مدیریت موزیک‌ویدیو (فقط مدیر)
`POST /music/videos.php`

بدنه ایجاد:
```json
{
  "action": "create",
  "title": "نام موزیک‌ویدیو",
  "artist": "آوای کویر",
  "video_url": "https://example.com/video/music.mp4",
  "thumbnail_url": "https://example.com/images/video-cover.jpg"
}
```

## الزامات امنیت و فایل
- نقش مدیر باید در سمت سرور بررسی شود؛ مخفی‌کردن دکمه در اپ کافی نیست.
- لینک فایل‌ها باید HTTPS و از دامنه‌های مجاز باشند.
- فایل‌های ارسالی باید از نظر پسوند، MIME، حجم و نام فایل اعتبارسنجی شوند.
- حذف رکورد نباید فایل‌های دیگر را حذف کند.
- پاسخ خطا باید JSON با `success: false` و `message` باشد.
- فایل‌های MP3 و MP4 باید از URL مستقیم قابل پخش باشند و سرور از درخواست‌های Range برای seek پشتیبانی کند.

## وضعیت فعلی
این سند فقط قرارداد اتصال است؛ endpointهای PHP و دیتابیس هنوز در مخزن Flutter موجود نیستند و باید روی هاست API نصب شوند. قبل از آن، اتصال واقعی اپ و پنل به آرشیو قابل آزمایش نیست.

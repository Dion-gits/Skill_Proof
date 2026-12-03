# Cloudinary project covers

Project covers, certificate images, and profile photos are uploaded directly
from the app to Cloudinary. The app stores Cloudinary's `secure_url` in
`public.projects.image_url`, `public.certificates.image_url`, or
`public.profiles.avatar_url`.

## Account settings

The app is preconfigured with the account values shown in your screenshots:

- Cloud name: `rjvqxpf1`
- Unsigned upload preset: `Certificate`
- Accepted image types: JPG, JPEG, and PNG

These are public upload settings, not an API secret. The uploader also checks
the image extension before sending it.

## One-time setup

1. In Supabase SQL Editor, run
   `supabase/migrations/20261202_add_project_image_url.sql` and
   `supabase/migrations/20261202_add_certificate_image_url.sql`, plus
   `supabase/migrations/20261203_add_profile_avatar_url.sql` for profile photos.
2. In Cloudinary, consider setting a maximum file size on the existing
   `Certificate` unsigned preset. The preset already restricts accepted formats
   to JPG, JPEG, and PNG.
3. Do not put an API secret in the Flutter app.

## Run with upload settings

The defaults above are used automatically. To override either value at build
or run time:

```powershell
flutter run `
  --dart-define=CLOUDINARY_CLOUD_NAME=your-cloud-name `
  --dart-define=CLOUDINARY_UPLOAD_PRESET=your-unsigned-preset
```

The project form remains usable without a network connection; image upload
reports any Cloudinary request error in the form.

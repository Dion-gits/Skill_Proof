-- Stores the public Cloudinary delivery URL for a certificate image.
-- Existing Row Level Security policies remain unchanged.
alter table public.certificates
add column if not exists image_url text;

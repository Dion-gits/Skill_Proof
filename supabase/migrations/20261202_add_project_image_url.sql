-- Stores the public Cloudinary delivery URL for a project cover image.
-- Existing Row Level Security policies remain unchanged.
alter table public.projects
add column if not exists image_url text;

-- Connect Liberia: in-feed post sharing / reposts
-- Review and test before applying to the live Supabase project.
-- Existing posts and reactions are not deleted or rewritten.

alter table public.posts
  add column if not exists shared_post_id uuid
  references public.posts(id) on delete set null;

create index if not exists posts_shared_post_id_idx
  on public.posts(shared_post_id)
  where shared_post_id is not null;

comment on column public.posts.shared_post_id is
  'Original post referenced by a repost. The repost row user_id identifies the member sharing it; the original post retains its own author and content.';

-- Connect Liberia Marketplace offers and booking requests
-- PROPOSAL ONLY: review and test on a Supabase staging project before applying.
-- No payment processing or customer charges are created by this migration.
begin;

create table if not exists public.marketplace_offers (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.marketplace_listings(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (length(trim(title)) between 2 and 120),
  offer_type text not null check (length(trim(offer_type)) between 2 and 100),
  description text not null default '',
  details text not null default '',
  price numeric(12,2) check (price is null or price >= 0),
  currency text not null default 'LRD' check (currency in ('LRD','USD')),
  price_unit text not null default 'item'
    check (price_unit in ('night','day','hour','person','item','visit','trip','week','month','package','quote')),
  size_label text,
  capacity integer check (capacity is null or capacity > 0),
  availability text not null default 'available'
    check (availability in ('available','limited','on_request','unavailable')),
  status text not null default 'pending'
    check (status in ('pending','active','paused','removed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists marketplace_offers_listing_status_idx
  on public.marketplace_offers(listing_id,status,created_at desc);
create index if not exists marketplace_offers_owner_idx
  on public.marketplace_offers(owner_id,created_at desc);

alter table public.marketplace_offers enable row level security;

drop policy if exists "Marketplace offers visible when listing is active" on public.marketplace_offers;
create policy "Marketplace offers visible when listing is active"
on public.marketplace_offers for select to authenticated
using (
  owner_id = auth.uid()
  or (
    status = 'active'
    and exists (
      select 1 from public.marketplace_listings l
      where l.id = listing_id and l.status = 'active'
    )
  )
);

drop policy if exists "Owners create offers for their listings" on public.marketplace_offers;
create policy "Owners create offers for their listings"
on public.marketplace_offers for insert to authenticated
with check (
  owner_id = auth.uid()
  and exists (
    select 1 from public.marketplace_listings l
    where l.id = listing_id and l.seller_id = auth.uid()
  )
);

drop policy if exists "Owners update their offers" on public.marketplace_offers;
create policy "Owners update their offers"
on public.marketplace_offers for update to authenticated
using (owner_id = auth.uid())
with check (
  owner_id = auth.uid()
  and exists (
    select 1 from public.marketplace_listings l
    where l.id = listing_id and l.seller_id = auth.uid()
  )
);

drop policy if exists "Owners delete their offers" on public.marketplace_offers;
create policy "Owners delete their offers"
on public.marketplace_offers for delete to authenticated
using (owner_id = auth.uid());

create table if not exists public.marketplace_bookings (
  id uuid primary key default gen_random_uuid(),
  offer_id uuid not null references public.marketplace_offers(id) on delete cascade,
  listing_id uuid not null references public.marketplace_listings(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  business_owner_id uuid not null references auth.users(id) on delete cascade,
  requested_start date not null,
  requested_end date,
  quantity integer not null default 1 check (quantity > 0),
  customer_message text not null default '' check (length(customer_message) <= 1000),
  status text not null default 'pending'
    check (status in ('pending','confirmed','declined','cancelled','completed')),
  business_reply text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint marketplace_booking_dates_check
    check (requested_end is null or requested_end > requested_start)
);

create index if not exists marketplace_bookings_owner_idx
  on public.marketplace_bookings(business_owner_id,status,created_at desc);
create index if not exists marketplace_bookings_customer_idx
  on public.marketplace_bookings(customer_id,created_at desc);
create index if not exists marketplace_bookings_offer_dates_idx
  on public.marketplace_bookings(offer_id,requested_start,requested_end);

alter table public.marketplace_bookings enable row level security;

drop policy if exists "Customers and businesses view their booking requests" on public.marketplace_bookings;
create policy "Customers and businesses view their booking requests"
on public.marketplace_bookings for select to authenticated
using (customer_id = auth.uid() or business_owner_id = auth.uid());

drop policy if exists "Customers request active offers" on public.marketplace_bookings;
create policy "Customers request active offers"
on public.marketplace_bookings for insert to authenticated
with check (
  customer_id = auth.uid()
  and customer_id <> business_owner_id
  and exists (
    select 1
    from public.marketplace_offers o
    join public.marketplace_listings l on l.id = o.listing_id
    where o.id = marketplace_bookings.offer_id
      and o.listing_id = marketplace_bookings.listing_id
      and o.owner_id = marketplace_bookings.business_owner_id
      and o.status = 'active'
      and l.status = 'active'
      and l.seller_id = business_owner_id
  )
);

drop policy if exists "Businesses respond to booking requests" on public.marketplace_bookings;
create policy "Businesses respond to booking requests"
on public.marketplace_bookings for update to authenticated
using (business_owner_id = auth.uid())
with check (
  business_owner_id = auth.uid()
  and status in ('confirmed','declined','cancelled','completed')
);

grant select, insert, update, delete on public.marketplace_offers to authenticated;
create or replace function public.guard_marketplace_booking_response()
returns trigger
language plpgsql
security invoker
set search_path = pg_catalog, public
as $function$
begin
  if new.offer_id is distinct from old.offer_id
    or new.listing_id is distinct from old.listing_id
    or new.customer_id is distinct from old.customer_id
    or new.business_owner_id is distinct from old.business_owner_id
    or new.requested_start is distinct from old.requested_start
    or new.requested_end is distinct from old.requested_end
    or new.quantity is distinct from old.quantity
    or new.customer_message is distinct from old.customer_message then
    raise exception 'Booking request details cannot be changed after submission';
  end if;
  if auth.uid() is distinct from old.business_owner_id then
    raise exception 'Only the business owner may respond to a booking request';
  end if;
  if old.status <> 'pending' or new.status not in ('confirmed','declined','cancelled','completed') then
    raise exception 'This booking request cannot be changed in its current state';
  end if;
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists marketplace_booking_response_guard on public.marketplace_bookings;
create trigger marketplace_booking_response_guard
before update on public.marketplace_bookings
for each row execute function public.guard_marketplace_booking_response();

grant select, insert, update on public.marketplace_bookings to authenticated;

comment on table public.marketplace_offers is
  'Category-specific business offers such as hotel room types, service packages, product details and published prices.';
comment on table public.marketplace_bookings is
  'Free booking/availability requests. Payment is arranged directly with the business; this table does not collect money.';

commit;

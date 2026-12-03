-- HouseFlow Lab 06 Queries
-- Written against the schema in jcarrasco2-systems/architecture/schema.sql
-- and seed data in jcarrasco2-systems/architecture/seed.sql.

-- 1. Active (uncleaned) dirty dishes in Cedar Street House with elapsed time (FR-1 / US-1)
select
    d.id,
    d.logged_by_label,
    d.description,
    d.created_at,
    now() - d.created_at as elapsed_time
from public.dish_entries d
join public.households h on h.id = d.household_id
where h.invite_code = 'CEDAR4'
  and d.cleared_at is null
order by d.created_at asc;

-- 2. Household chore board with status and weekly rotation order (FR-2 / FR-3 / US-2)
select
    c.id,
    c.title,
    c.area,
    c.status,
    c.assigned_to_label,
    c.is_weekly_rotation,
    c.rotation_index,
    c.completed_at
from public.chores c
join public.households h on h.id = c.household_id
where h.invite_code = 'CEDAR4'
order by
    case c.status
        when 'open' then 1
        when 'in_progress' then 2
        when 'completed' then 3
    end,
    c.rotation_index asc nulls last,
    c.created_at asc;

-- 3. Count chores by status for a household (workload overview)
select
    c.status,
    count(*) as chore_count
from public.chores c
where c.household_id = '22222222-2222-4222-8222-222222222201'
group by c.status
order by c.status;

-- 4. Shared supplies that are low or out of stock (FR-5)
select
    s.id,
    s.name,
    s.status,
    s.note,
    s.updated_by_label,
    s.updated_at
from public.supply_items s
where s.household_id = '22222222-2222-4222-8222-222222222201'
  and s.status in ('low', 'out')
order by
    case s.status
        when 'out' then 1
        when 'low' then 2
    end,
    s.updated_at desc;

-- 5. Active repair and landlord maintenance issues (FR-6)
select
    r.id,
    r.title,
    r.location,
    r.status,
    r.logged_by_label,
    r.created_at,
    r.reported_at
from public.repair_issues r
where r.household_id = '22222222-2222-4222-8222-222222222201'
  and r.status <> 'fixed'
order by r.created_at desc;

-- 6. Nightly house rules still unchecked (FR-7)
select
    hr.id,
    hr.title,
    hr.subtitle,
    hr.checked,
    hr.last_checked_at
from public.house_rules hr
where hr.household_id = '22222222-2222-4222-8222-222222222201'
  and hr.checked = false
order by hr.created_at asc;

-- 7. Pending and sent reminders joined with dish entries and chores (US-0 / US-1 / US-3)
select
    rem.id,
    rem.reminder_type,
    rem.target_label,
    rem.status,
    rem.scheduled_for,
    h.garbage_day,
    d.description as dish_description,
    c.title as chore_title
from public.reminders rem
join public.households h on h.id = rem.household_id
left join public.dish_entries d on d.id = rem.dish_entry_id
left join public.chores c on c.id = rem.chore_id
where rem.household_id = '22222222-2222-4222-8222-222222222201'
  and rem.status in ('pending', 'sent')
order by rem.scheduled_for asc;

-- 8. Household dashboard summary across all core tables
select
    h.id as household_id,
    h.name as household_name,
    h.garbage_day,
    count(distinct hm.id) as member_count,
    count(distinct d.id) filter (where d.cleared_at is null) as active_dishes_count,
    count(distinct c.id) filter (where c.status <> 'completed') as open_chores_count,
    count(distinct s.id) filter (where s.status in ('low', 'out')) as low_supplies_count,
    count(distinct r.id) filter (where r.status <> 'fixed') as active_repairs_count,
    count(distinct rem.id) filter (where rem.status = 'pending') as pending_reminders_count
from public.households h
left join public.housemates hm on hm.household_id = h.id
left join public.dish_entries d on d.household_id = h.id
left join public.chores c on c.household_id = h.id
left join public.supply_items s on s.household_id = h.id
left join public.repair_issues r on r.household_id = h.id
left join public.reminders rem on rem.household_id = h.id
group by h.id, h.name, h.garbage_day
order by h.name;

-- 9. Mark a dirty-dish entry cleared in 1 tap and cancel its reminder (US-1)
update public.dish_entries
set cleared_at = now()
where id = '44444444-4444-4444-8444-444444444401'
  and cleared_at is null;

update public.reminders
set status = 'cleared'
where dish_entry_id = '44444444-4444-4444-8444-444444444401'
  and status in ('pending', 'sent');

-- 10. Switch a chore status to completed and update supply stock (US-2 / FR-5)
update public.chores
set status = 'completed',
    completed_at = now()
where id = '55555555-5555-4555-8555-555555555502';

update public.supply_items
set status = 'stocked',
    note = 'Restocked 13-gallon kitchen bags',
    updated_by_label = 'Sam K.',
    updated_at = now()
where id = '66666666-6666-4666-8666-666666666602';

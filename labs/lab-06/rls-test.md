# Lab 06: Row-Level Security (RLS) Test

This document verifies the Row-Level Security policies defined in [architecture/policies.sql](../../jcarrasco2-systems/architecture/policies.sql) against the 9 application tables in [architecture/schema.sql](../../jcarrasco2-systems/architecture/schema.sql):

- `public.households`
- `public.housemates`
- `public.dish_entries`
- `public.chores`
- `public.supply_items`
- `public.repair_issues`
- `public.house_rules`
- `public.reminders`
- `public.ui_preferences`

Every table has RLS enabled and four policies restricted `to authenticated`:
- `SELECT`: `using (user_id = auth.uid())`
- `INSERT`: `with check (user_id = auth.uid())`
- `UPDATE`: `using (user_id = auth.uid()) with check (user_id = auth.uid())`
- `DELETE`: `using (user_id = auth.uid())`

---

## 1. Unauthenticated (`anon`) Access Check — Verified Against Live Supabase

Requesting each table via the public REST endpoint using only the publishable `apikey` (no signed-in user JWT):

```bash
for t in households housemates dish_entries chores supply_items repair_issues house_rules reminders ui_preferences; do
  echo -n "$t: "
  curl -s "https://uawwxkzgeqrqfwecxagt.supabase.co/rest/v1/$t?select=id&limit=1" \
    -H "apikey: <NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY>"
  echo ""
done
```

**Observed result (`HTTP/2 401` on all 9 tables):**

```json
{"code":"42501","details":null,"hint":"Grant the required privileges to the current role with: GRANT SELECT ON public.households TO anon;","message":"permission denied for table households"}
```

All 9 tables returned `42501` (`permission denied for table ...`), confirming anonymous visitors cannot read any application rows.

---

## 2. Automated App & Data-Layer Checks — Verified Locally

- **Test suite:** `npm --prefix jcarrasco2-systems/app test` (`5` test files, `17` tests passed using the in-memory Supabase double in [mockSupabase.ts](../../jcarrasco2-systems/app/src/__tests__/mockSupabase.ts), which enforces `row.user_id === currentUser.id` on `select`, `insert`, `upsert`, `update`, and `delete`).
- **Unauthenticated UI gate ([auth.test.tsx](../../jcarrasco2-systems/app/src/__tests__/auth.test.tsx)):** Confirms unauthenticated visitors see only the Email Sign-In screen (`Sign In with Email`) and cannot view household dishes, chores, supplies, repairs, or rules until signed in.

---

## 3. Two-User Isolation Test (`User A` vs `User B`) — Live Verification Steps

Run these steps once [policies.sql](../../jcarrasco2-systems/architecture/policies.sql) has been executed in the Supabase SQL Editor:

### A. Browser App Test (Two Accounts)
1. Start the app (`npm run dev` in `jcarrasco2-systems/app`) and open `http://localhost:3000`.
2. Sign up / sign in as **User A** (`usera@example.test`).
   - **Expected:** HouseFlow seeds User A's household (`user_id = User A's auth.uid()`). Add a distinctive item (for example, a dish entry `"User A Skillet"`).
3. Click **Sign Out** and sign up / sign in as **User B** (`userb@example.test`).
   - **Expected:** User B sees only their own seeded household and does **not** see `"User A Skillet"`.
4. Reload the page while signed in as **User B** and check **Table Editor** in Supabase.
   - **Expected:** Both users' rows exist in `public.dish_entries` with distinct `user_id` values, and each account only loads rows matching its own `user_id`.

### B. SQL Editor Policy Verification (`SELECT`, `INSERT`, `UPDATE`, `DELETE`)
Run in Supabase **SQL Editor** using simulated JWT claims for two user UUIDs from `auth.users` (`<USER_A_UUID>` and `<USER_B_UUID>`):

```sql
begin;

-- Simulate signed-in User B
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"<USER_B_UUID>","role":"authenticated"}', true);

-- 1. SELECT: User B cannot see User A's rows (expected: 0 rows)
select id, name, user_id
from public.households
where user_id = '<USER_A_UUID>';

-- 2. INSERT: User B cannot insert a row claiming User A's user_id (expected: RLS violation 42501)
insert into public.house_rules (household_id, user_id, title)
values ('<USER_A_HOUSEHOLD_UUID>', '<USER_A_UUID>', 'Cross-user rule test');

-- 3. UPDATE: User B cannot update User A's rows (expected: 0 rows updated)
update public.chores
set status = 'completed'
where user_id = '<USER_A_UUID>';

-- 4. DELETE: User B cannot delete User A's rows (expected: 0 rows deleted)
delete from public.dish_entries
where user_id = '<USER_A_UUID>';

rollback;
```

### Results (Record After Running)

Everything worked for both users and the data reained the same. Both users needed to sign in order to achieve access to it. Ideally, everyone in the house would have their own account to see the tasks.

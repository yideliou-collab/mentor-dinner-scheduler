-- 管理者專用：在 Supabase SQL Editor 執行，或以 CLI 的 db query --read-only 執行。
-- 每列是一個帳號在同一天連續選取的時間範圍。相同 participant_id 代表相同帳號。
-- P001 等標籤便於閱讀；若要跨不同日期或不同次報表精確核對，請使用 participant_id。
-- 不讀取 account_hash、PIN 或 session token；不要將結果發佈到學生網頁。
with labeled_accounts as (
  select
    id as participant_id,
    'P' || lpad(row_number() over (order by created_at, id)::text, 3, '0') as account_label,
    to_char(created_at at time zone 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') as account_created_at_taipei
  from public.participants
), numbered_slots as (
  select
    participant_id,
    day,
    slot::time as start_time,
    (extract(hour from slot::time)::integer * 2 + extract(minute from slot::time)::integer / 30)
      - row_number() over (partition by participant_id, day order by slot::time) as group_number
  from public.availability
  where day between (now() at time zone 'Asia/Taipei')::date and date '2026-12-14'
), continuous_ranges as (
  select
    participant_id,
    day,
    min(start_time) as first_slot,
    max(start_time) as last_slot,
    count(*) as half_hour_slots
  from numbered_slots
  group by participant_id, day, group_number
)
select
  accounts.account_label,
  accounts.participant_id,
  accounts.account_created_at_taipei,
  ranges.day,
  to_char(ranges.first_slot, 'HH24:MI') as start_time,
  case
    when ranges.last_slot = time '23:30' then '24:00'
    else to_char(ranges.last_slot + interval '30 minutes', 'HH24:MI')
  end as end_time,
  ranges.half_hour_slots,
  ranges.half_hour_slots * 30 as minutes_available
from continuous_ranges ranges
join labeled_accounts accounts using (participant_id)
order by accounts.account_label, ranges.day, ranges.first_slot;

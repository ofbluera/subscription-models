{{
    config(
        materialized='table'
    )
}}

-- Grain: one row per subscription_id per revenue_month (first day of month).
-- Caveat: full-month recognition, no mid-month proration.
with recursive

subscriptions as (
    select * from {{ ref('stg_subscriptions') }}
),

months (month_start) as (
    select date_trunc('month', min(started_on))::date
    from subscriptions
    union all
    select (month_start + interval '1 month')::date
    from months
    where month_start < date_trunc('month', current_date)::date
),

recognized as (
    select
        s.subscription_id,
        s.customer_id,
        s.plan_id,
        s.status,
        s.currency,
        m.month_start as revenue_month,
        s.mrr_cents as recognized_mrr_cents
    from subscriptions as s
    inner join months as m
        on m.month_start >= date_trunc('month', s.started_on)::date
        and (
            s.ended_on is null
            or m.month_start <= date_trunc('month', s.ended_on)::date
        )
    where s.status in ('active', 'past_due', 'canceled')
      and s.mrr_cents > 0
)

select
    subscription_id,
    customer_id,
    plan_id,
    status,
    currency,
    revenue_month,
    recognized_mrr_cents,
    recognized_mrr_cents / 100.0 as recognized_mrr
from recognized

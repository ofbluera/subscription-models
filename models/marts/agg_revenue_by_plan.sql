{{
    config(
        materialized='table'
    )
}}

-- Grain: one row per revenue_month per plan_id per currency.
-- Caveat: currencies are not converted; compare plans within one currency.
select
    revenue_month,
    plan_id,
    currency,
    count(distinct subscription_id) as active_subscriptions,
    sum(recognized_mrr_cents) as recognized_mrr_cents,
    sum(recognized_mrr) as recognized_mrr
from {{ ref('fct_subscription_revenue') }}
where status in ('active', 'past_due')
group by 1, 2, 3

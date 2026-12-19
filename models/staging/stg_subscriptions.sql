{{
    config(
        materialized='view'
    )
}}

-- Grain: one row per subscription_id, latest snapshot by updated_at.
with source as (
    select
        subscription_id,
        customer_id,
        plan_id,
        lower(trim(status)) as status,
        cast(started_at as date) as started_on,
        cast(ended_at as date) as ended_on,
        cast(mrr_cents as integer) as mrr_cents,
        upper(trim(currency)) as currency,
        updated_at
    from {{ source('billing', 'subscriptions') }}
),

deduplicated as (
    select
        *,
        row_number() over (
            partition by subscription_id
            order by updated_at desc
        ) as _row_number
    from source
)

select
    subscription_id,
    customer_id,
    plan_id,
    status,
    started_on,
    ended_on,
    mrr_cents,
    currency,
    updated_at
from deduplicated
where _row_number = 1

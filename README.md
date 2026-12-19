# subscription-models

A small dbt metric layer for subscription revenue. It turns raw billing
subscription records into one tested, documented fact table and exposes
recognized MRR as a metric, so finance and product questions use the same
definition.

## What it does

- Deduplicates raw subscription snapshots to one row per `subscription_id`.
- Spreads each subscription's MRR across the months it was active.
- Publishes `fct_subscription_revenue` with an explicit grain and tests.
- Defines the `recognized_mrr` metric on top of that model.

## Install

Requires dbt-core 1.6 or newer and a warehouse adapter (the reference
implementation targets Postgres).

```sh
pip install dbt-core dbt-postgres
# configure a `subscription_models` target in ~/.dbt/profiles.yml
dbt deps
```

## Usage

```sh
dbt build --select +fct_subscription_revenue   # run models and tests
dbt test --select fct_subscription_revenue
dbt show --inline "select * from {{ ref('fct_subscription_revenue') }}"
```

Query the metric through your MetricFlow-compatible client as
`recognized_mrr`, grouped by `revenue_month`, `plan`, or `currency`.

## Layout

```
.
├── dbt_project.yml
├── LICENSE
└── models
    ├── schema.yml                          # sources, tests, semantic model, metric
    ├── staging
    │   └── stg_subscriptions.sql           # grain: one row per subscription_id
    └── marts
        └── fct_subscription_revenue.sql    # grain: one row per subscription_id per revenue_month
```

## Models, grain, tests and caveats

### `stg_subscriptions`
- **Grain:** one row per `subscription_id`.
- **Logic:** trims and lowercases `status`, casts dates and `mrr_cents` to
  integers, and keeps the latest record per subscription by `updated_at`.
- **Tests:** `subscription_id` is unique and not null; `status` is limited to
  `trialing`, `active`, `past_due`, `canceled`.

### `fct_subscription_revenue`
- **Grain:** one row per `subscription_id` per `revenue_month` (first day of
  the month).
- **Logic:** joins subscriptions to a month spine between the month of
  `started_on` and the month of `ended_on` (or the current month when still
  open), excluding trialing subscriptions and zero-MRR rows.
- **Tests:** `subscription_id`, `revenue_month` and `recognized_mrr_cents` are
  not null; `recognized_mrr_cents` is never negative; `status` is limited to
  `active`, `past_due`, `canceled`.
- **Metric:** `recognized_mrr` sums `recognized_mrr_cents` over `revenue_month`.

## Caveats

- **No mid-month proration:** a subscription that starts or ends mid-month is
  recognized for the full month's MRR. Add a daily spine before using this for
  accrual accounting.
- **Snapshot deduplication:** staging relies on `updated_at` being present and
  monotonic in the source table; ties pick an arbitrary row.
- **Currency is not converted:** amounts stay in their source currency;
  `recognized_mrr` is only meaningful once filtered to one currency.
- **Cancellations:** `canceled` subscriptions are recognized through
  `ended_on`; a canceled row with a null `ended_on` keeps earning MRR, which is
  usually a source bug worth alerting on.

## License

MIT, 2026, Iris Visser. See [LICENSE](LICENSE).

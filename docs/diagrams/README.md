# Diagrams

GitHub renders these Mermaid diagrams directly. The linked `.mmd` files are the editable sources; update the corresponding block below when a source changes. AWS routes describe the intended private demo; local routes are shown separately.

## Signup and referrals

[Source](signup-and-referrals.mmd)

```mermaid
flowchart TD
    start([Open landing page]) --> env{Environment?}
    env -->|Private demo| cdn[CloudFront]
    cdn -->|Fetch build| s3[Private S3]
    s3 -->|Return app| browser[Browser app]
    cdn -.->|Strip query on origin request| s3
    env -->|Local development| vite[Vite]
    vite -->|Serve app| browser
    browser -->|Keep landing URL| referral{Exactly one<br/>valid referral?}
    referral -->|Yes| visit[POST referral visit]
    visit -->|Best effort| count[Increment daily<br/>referral counter]
    referral -->|Yes| shown[Show read-only<br/>referral code]
    referral -->|No| omitted[Omit referral code]
    shown --> action{User action?}
    omitted --> action
    action -->|Sign up| signup[POST signup]
    action -->|Sign in| login[POST login]
    signup --> route{Environment?}
    login --> route
    route -->|Private demo| aws[CloudFront → API Gateway<br/>→ Node → Bun]
    route -->|Local| local[Vite → Bun]
    aws --> auth[Account service]
    local --> auth
    auth --> kind{Signup or login?}
    kind -->|Signup: save account<br/>and optional referral| db[(PostgreSQL)]
    db -->|Issue one-hour JWT| wizard[Signup wizard]
    kind -->|Login: issue one-hour JWT| dash[Dashboard]
    wizard -->|Continue| mock[Simulate verification<br/>and DROP preparation]
    mock -->|Continue| product[Choose product]
    wizard -->|Cancel| dash
    dash -->|Choose product| product
    dash -->|Delete account| deleteenv{Environment?}
    deleteenv -->|Private demo| blocked[Request rejected]
    deleteenv -->|Local| password{Password valid?}
    password -->|No| denied[Reject deletion]
    password -->|Yes| history{Attempts or<br/>entitlements exist?}
    history -->|Yes| denied
    history -->|No| deleted[Delete account]
    product -->|Start checkout| checkout[Checkout flow]
```

## Checkout and access

[Source](checkout-and-access.mmd)

```mermaid
flowchart TD
    start([Choose product]) -->|POST checkout:<br/>token, product, attempt ID| env{Environment?}
    env -->|Private demo| route[CloudFront → API Gateway<br/>→ Node → Bun]
    env -->|Local| local[Vite → Bun]
    route --> attempt{Existing attempt?}
    local --> attempt
    attempt -->|Retry| reuse[Reuse saved request,<br/>price and referral]
    attempt -->|New| price[Select test price<br/>and idempotency key]
    price --> previous{Completed checkout<br/>for this account?}
    previous -->|No| copy[Copy signup referral<br/>if present]
    previous -->|Yes| omit[Omit referral]
    copy --> save[Save attempt]
    omit --> save
    reuse --> metadata[Build Stripe request]
    save --> metadata
    metadata -->|Add saved referral to<br/>Session and PaymentIntent| stripeenv{Environment?}
    stripeenv -->|Private demo| secret[Node retrieves<br/>sandbox key]
    stripeenv -->|Local| localkey[Bun uses configured<br/>test key]
    secret -->|Create session| stripe[Stripe Checkout]
    localkey -->|Create session| stripe
    stripe -->|Return session| record[Record session and<br/>pending entitlement]
    record -->|Return checkout URL| browser[Browser]
    browser -->|Open hosted checkout| hosted[Stripe test checkout]
    hosted -->|Success or cancel redirect| return[Return to demo]
    return -->|Redirect alone| pending[Entitlement remains<br/>unconfirmed]
    return -->|Sign in or refresh| status[GET entitlements]
    status --> statusresult{Response?}
    statusresult -->|404| fallback[GET active access]
    statusresult -->|Success| dashboard[Dashboard]
    fallback -->|Return active products| dashboard
    dashboard -->|Link active products| links[Product links]
    dashboard -->|Show pending| unconfirmed[Payment unconfirmed]
    hosted -->|Send signed event| webhookenv{Environment?}
    webhookenv -->|Private demo| hookaws[CloudFront → API Gateway<br/>→ Node → Bun]
    webhookenv -->|Local| hooklocal[Stripe CLI → Bun]
    hookaws --> verify{Signature valid?}
    hooklocal --> verify
    verify -->|No| invalid[Reject event]
    verify -->|Yes| relevant{Relevant paid<br/>test session?}
    relevant -->|No| ignore[Acknowledge;<br/>leave pending unchanged]
    relevant -->|Yes| match{Matches saved purchase<br/>and pending entitlement?}
    match -->|No: unmatched| retry[Return retryable error]
    match -->|Already processed<br/>or activated| duplicate[Acknowledge;<br/>do not extend access]
    match -->|Yes| commit[Commit event, attempt<br/>and active entitlement]
    commit --> term{Product?}
    term -->|Gold or Platinum| year[Access: one year]
    term -->|Diamond| decade[Access: ten years]
```

## V1 database schema

[Source](v1-schema.mmd)

```mermaid
erDiagram
    %% Shared V1 schema for local PostgreSQL and the intended RDS database.
    %% Visits count page loads independently of signup. There is no campaign foreign key.
    %% A new attempt copies the signup code until the first completed checkout.
    %% Retries keep their original attribution. Reporting only, with no payout records.
    USERS_V1 ||--o{ ENTITLEMENTS_V1 : owns
    USERS_V1 ||--o{ CHECKOUT_ATTEMPTS_V1 : starts
    CHECKOUT_ATTEMPTS_V1 ||..o| ENTITLEMENTS_V1 : matches_by_session
    USERS_V1 {
        integer id PK
        text email UK
        text password_hash
        text stripe_customer_id UK "nullable"
        text referral_code "optional signup code"
        integer token_version
    }
    ENTITLEMENTS_V1 {
        integer id PK
        integer user_id FK
        text product_key
        text source_type
        text status
        timestamptz starts_at
        timestamptz ends_at
        text stripe_price_id
        text stripe_checkout_session_id UK
        text stripe_subscription_id UK "nullable"
        timestamptz created_at
        timestamptz updated_at
    }
    CHECKOUT_ATTEMPTS_V1 {
        text id PK
        integer user_id FK
        text product_key
        text stripe_price_id
        text mode
        text stripe_idempotency_key UK
        text request_fingerprint
        text referral_code "copy signup code until first completion, keep on retry"
        text stripe_checkout_session_id UK "nullable until recorded"
        text state
        timestamptz created_at
        timestamptz updated_at
    }
    REFERRAL_VISITS_V1 {
        text referral_code PK "public campaign label"
        date visit_day PK "UTC"
        bigint visits "page loads"
    }
    STRIPE_EVENTS_V1 {
        text event_id PK
        text event_type
        text object_id
        text processing_status
        timestamptz received_at
    }
```

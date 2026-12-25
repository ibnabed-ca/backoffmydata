# Diagrams

GitHub renders these Mermaid diagrams directly. The linked `.mmd` files are the editable sources; update the corresponding block below when a source changes.

## Signup and referrals

[Source](signup-and-referrals.mmd)

```mermaid
flowchart TD
    site["CloudFront serves the stripe-test build from private S3 and strips the query before forwarding *<br/>Local: Vite serves the app directly. The browser retains the landing URL in both cases."]
    site --> code{"Exactly one valid referral in the browser URL?"}
    code -->|Yes| visit["Send a best-effort POST /api/referral-visit via CloudFront, API Gateway and Node to Bun *<br/>Local: Vite proxies the POST to loopback Bun."]
    visit --> count["Increment referral_visits_v1 by code and UTC day in RDS *<br/>Local: Bun updates the same counter in local PostgreSQL."]
    code -->|Yes| field["Sign Up shows the read-only code even if counting fails"]
    code -->|No| direct["Skip the visit. Sign Up omits the code."]
    field --> signup
    direct --> signup
    signup["POST /api/signup via CloudFront, API Gateway and the Node wrapper to Bun *<br/>Local: Vite proxies signup directly to Bun."]
    signup --> user["Bun saves the account and optional referral_code in RDS and issues a JWT *<br/>Local: Bun uses local PostgreSQL and issues the same one-hour token."]
    user --> mock["The static stripe-test build simulates contact verification and DROP preparation in the browser *<br/>Local: Vite development handles /__mock-drop requests. The isolated launcher skips this middleware.<br/>A local production stripe-test build runs the simulation in the browser."]
    mock --> choice["Choose Gold, Platinum or Diamond"]
    user -->|Cancel wizard after signup| dashboard["Signed-in dashboard"]
    site -->|Sign in to an existing account| login["POST /api/login through CloudFront, API Gateway and Node to Bun *<br/>Local: Vite proxies login directly to Bun."]
    login --> dashboard
    dashboard -->|Choose a product| choice
    dashboard -->|Delete account| deletion["The private viewer and wrapper reject POST /api/delete-account *<br/>Local: Vite proxies to Bun. Bun verifies the password and deletes only accounts without attempts or entitlements."]
    choice --> attempt["At checkout, copy the account code only if no attempt has completed.<br/>Retries retain the saved code. Attribution is for reporting only."]
```

## Checkout and access

[Source](checkout-and-access.mmd)

```mermaid
flowchart TD
    start["POST /api/checkout with bearer token, product and attempt ID via CloudFront and API Gateway to Node *<br/>Local: Vite proxies directly to Bun without the viewer or private origin checks."]
    start --> prepare["Node invokes Bun to prepare the attempt in RDS *<br/>Local: Bun prepares it directly in local PostgreSQL."]
    prepare --> offer["Bun selects a one-time test Price and saves a Stripe idempotency key.<br/>A new attempt copies the signup referral only before the first completed checkout.<br/>A retry reuses the saved request and code."]
    offer --> metadata["Include any saved referral_code in the Session and PaymentIntent metadata.<br/>Attribution is for reporting only."]
    metadata --> create["Node uses the sandbox key from Secrets Manager to create a Stripe Checkout Session *<br/>Local: Bun calls Stripe directly with its configured test key."]
    create --> pending["Node asks Bun to record the Session and pending entitlement in RDS before returning the URL *<br/>Local: Bun saves both in local PostgreSQL before returning the URL."]
    pending --> hosted["Browser opens hosted Stripe test Checkout"]
    hosted -->|Success or cancel| back["Return to the configured HTTPS demo root *<br/>Local: the launcher returns to http://127.0.0.1:5173/ for either outcome.<br/>A redirect alone does not activate access."]
    hosted -->|Stripe event| webhook["CloudFront, API Gateway and Node forward the signed webhook to Bun for endpoint signature verification *<br/>Local: Stripe CLI forwards to loopback Bun at /api/stripe/webhook. Bun verifies with the listener secret."]
    webhook --> verify{"Bun checks the signature, event type and saved purchase"}
    verify -->|Matched paid Session and pending entitlement| active["Bun commits the processed event, completed attempt and active entitlement in RDS *<br/>Local: the same transaction runs in local PostgreSQL."]
    verify -->|Processed event or entitlement already past pending| repeat["Acknowledge without extending access"]
    verify -->|Unpaid or irrelevant| wait["Leave any pending entitlement unconfirmed"]
    verify -->|Invalid or unmatched| failure["Reject invalid events. Unmatched paid Sessions return a retryable error."]
    active --> term["From event creation in UTC, Gold and Platinum last one year and Diamond lasts ten.<br/>Repeat delivery does not extend access."]
    back --> status["Sign in again or refresh. GET /api/entitlements goes through CloudFront, API Gateway and Node to Bun and RDS *<br/>Local: Vite proxies to Bun, which reads local PostgreSQL."]
    status -->|HTTP 404| fallback["GET /api/access uses the same AWS route to list active products only *<br/>Local: Vite proxies the fallback to Bun for the active list."]
    status -->|Success| page["The dashboard links active demo products only. Pending shows Payment unconfirmed."]
    fallback --> page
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

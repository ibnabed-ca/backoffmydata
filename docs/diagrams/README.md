# Diagrams

GitHub renders these Mermaid diagrams directly. The linked `.mmd` files are the editable sources; update the corresponding block below when a source changes.

## Signup and referrals

[Source](signup-and-referrals.mmd)

```mermaid
flowchart TD
    site["CloudFront serves<br/>the stripe-test<br/>build from private<br/>S3 and strips the<br/>query before<br/>forwarding *<br/>Local: Vite serves<br/>the app directly.<br/>The browser<br/>retains the<br/>landing URL in<br/>both cases."]
    site --> code{"Exactly one valid<br/>referral in the<br/>browser URL?"}
    code -->|Yes| visit["Send a best-effort<br/>POST<br/>/api/referral-visit<br/>via CloudFront,<br/>API Gateway and<br/>Node to Bun *<br/>Local: Vite<br/>proxies the POST<br/>to loopback Bun."]
    visit --> count["Increment<br/>referral_visits_v1<br/>by code and UTC<br/>day in RDS *<br/>Local: Bun updates<br/>the same counter<br/>in local<br/>PostgreSQL."]
    code -->|Yes| field["Sign Up shows the<br/>read-only code<br/>even if counting<br/>fails"]
    code -->|No| direct["Skip the visit.<br/>Sign Up omits the<br/>code."]
    field --> signup
    direct --> signup
    signup["POST /api/signup<br/>via CloudFront,<br/>API Gateway and<br/>the Node wrapper<br/>to Bun *<br/>Local: Vite<br/>proxies signup<br/>directly to Bun."]
    signup --> user["Bun saves the<br/>account and<br/>optional<br/>referral_code in<br/>RDS and issues a<br/>JWT *<br/>Local: Bun uses<br/>local PostgreSQL<br/>and issues the<br/>same one-hour<br/>token."]
    user --> mock["The static<br/>stripe-test build<br/>simulates contact<br/>verification and<br/>DROP preparation<br/>in the browser *<br/>Local: Vite<br/>development<br/>handles<br/>/__mock-drop<br/>requests. The<br/>isolated launcher<br/>skips this<br/>middleware.<br/>A local production<br/>stripe-test build<br/>runs the<br/>simulation in the<br/>browser."]
    mock --> choice["Choose Gold,<br/>Platinum or<br/>Diamond"]
    user -->|Cancel wizard<br/>after signup| dashboard["Signed-in<br/>dashboard"]
    site -->|Sign in to an<br/>existing account| login["POST /api/login<br/>through<br/>CloudFront, API<br/>Gateway and Node<br/>to Bun *<br/>Local: Vite<br/>proxies login<br/>directly to Bun."]
    login --> dashboard
    dashboard -->|Choose a product| choice
    dashboard -->|Delete account| deletion["The private viewer<br/>and wrapper reject<br/>POST<br/>/api/delete-account<br/>*<br/>Local: Vite<br/>proxies to Bun.<br/>Bun verifies the<br/>password and<br/>deletes only<br/>accounts without<br/>attempts or<br/>entitlements."]
    choice --> attempt["At checkout, copy<br/>the account code<br/>only if no attempt<br/>has completed.<br/>Retries retain the<br/>saved code.<br/>Attribution is for<br/>reporting only."]
```

## Checkout and access

[Source](checkout-and-access.mmd)

```mermaid
flowchart TD
    start["POST /api/checkout<br/>with bearer token,<br/>product and<br/>attempt ID via<br/>CloudFront and API<br/>Gateway to Node *<br/>Local: Vite<br/>proxies directly<br/>to Bun without the<br/>viewer or private<br/>origin checks."]
    start --> prepare["Node invokes Bun<br/>to prepare the<br/>attempt in RDS *<br/>Local: Bun<br/>prepares it<br/>directly in local<br/>PostgreSQL."]
    prepare --> offer["Bun selects a<br/>one-time test<br/>Price and saves a<br/>Stripe idempotency<br/>key.<br/>A new attempt<br/>copies the signup<br/>referral only<br/>before the first<br/>completed<br/>checkout.<br/>A retry reuses the<br/>saved request and<br/>code."]
    offer --> metadata["Include any saved<br/>referral_code in<br/>the Session and<br/>PaymentIntent<br/>metadata.<br/>Attribution is for<br/>reporting only."]
    metadata --> create["Node uses the<br/>sandbox key from<br/>Secrets Manager to<br/>create a Stripe<br/>Checkout Session *<br/>Local: Bun calls<br/>Stripe directly<br/>with its<br/>configured test<br/>key."]
    create --> pending["Node asks Bun to<br/>record the Session<br/>and pending<br/>entitlement in RDS<br/>before returning<br/>the URL *<br/>Local: Bun saves<br/>both in local<br/>PostgreSQL before<br/>returning the URL."]
    pending --> hosted["Browser opens<br/>hosted Stripe test<br/>Checkout"]
    hosted -->|Success or cancel| back["Return to the<br/>configured HTTPS<br/>demo root *<br/>Local: the<br/>launcher returns<br/>to<br/>http://127.0.0.1:5173/<br/>for either<br/>outcome.<br/>A redirect alone<br/>does not activate<br/>access."]
    hosted -->|Stripe event| webhook["CloudFront, API<br/>Gateway and Node<br/>forward the signed<br/>webhook to Bun for<br/>endpoint signature<br/>verification *<br/>Local: Stripe CLI<br/>forwards to<br/>loopback Bun at<br/>/api/stripe/webhook.<br/>Bun verifies with<br/>the listener<br/>secret."]
    webhook --> verify{"Bun checks the<br/>signature, event<br/>type and saved<br/>purchase"}
    verify -->|Matched paid<br/>Session and<br/>pending<br/>entitlement| active["Bun commits the<br/>processed event,<br/>completed attempt<br/>and active<br/>entitlement in RDS<br/>*<br/>Local: the same<br/>transaction runs<br/>in local<br/>PostgreSQL."]
    verify -->|Processed event or<br/>entitlement<br/>already past<br/>pending| repeat["Acknowledge<br/>without extending<br/>access"]
    verify -->|Unpaid or<br/>irrelevant| wait["Leave any pending<br/>entitlement<br/>unconfirmed"]
    verify -->|Invalid or<br/>unmatched| failure["Reject invalid<br/>events. Unmatched<br/>paid Sessions<br/>return a retryable<br/>error."]
    active --> term["From event<br/>creation in UTC,<br/>Gold and Platinum<br/>last one year and<br/>Diamond lasts ten.<br/>Repeat delivery<br/>does not extend<br/>access."]
    back --> status["Sign in again or<br/>refresh. GET<br/>/api/entitlements<br/>goes through<br/>CloudFront, API<br/>Gateway and Node<br/>to Bun and RDS *<br/>Local: Vite<br/>proxies to Bun,<br/>which reads local<br/>PostgreSQL."]
    status -->|HTTP 404| fallback["GET /api/access<br/>uses the same AWS<br/>route to list<br/>active products<br/>only *<br/>Local: Vite<br/>proxies the<br/>fallback to Bun<br/>for the active<br/>list."]
    status -->|Success| page["The dashboard<br/>links active demo<br/>products only.<br/>Pending shows<br/>Payment<br/>unconfirmed."]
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

;; SME Credit Registry Contract
;; Handles SME registration, payment tracking, and credit event recording
;; Part of the trustless SME Credit Rating System

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u101))
(define-constant ERR-ALREADY-REGISTERED (err u102))
(define-constant ERR-NOT-REGISTERED (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-INVALID-PARAMS (err u105))
(define-constant ERR-PAYMENT-NOT-FOUND (err u106))
(define-constant ERR-INSUFFICIENT-BALANCE (err u107))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-COMPANY-NAME-LENGTH u100)
(define-constant MAX-INDUSTRY-LENGTH u50)
(define-constant MAX-EMAIL-LENGTH u100)
(define-constant MIN-ANNUAL-REVENUE u0)
(define-constant MAX-PAYMENT-HISTORY u1000)

;; Data variables
(define-data-var total-registered-smes uint u0)
(define-data-var total-payments-recorded uint u0)
(define-data-var contract-paused bool false)

;; SME Profile structure
(define-map sme-profiles 
    { sme-address: principal }
    {
        company-name: (string-ascii 100),
        industry: (string-ascii 50),
        annual-revenue: uint,
        email: (string-ascii 100),
        registration-block: uint,
        is-active: bool,
        total-payments: uint,
        total-amount-paid: uint,
        on-time-payments: uint,
        late-payments: uint,
        defaults: uint,
        last-activity: uint
    }
)

;; Payment history tracking
(define-map payment-history
    { sme-address: principal, payment-id: uint }
    {
        amount: uint,
        is-on-time: bool,
        payment-block: uint,
        payment-type: (string-ascii 20),
        recipient: principal
    }
)

;; SME payment counters
(define-map sme-payment-counters
    { sme-address: principal }
    { next-payment-id: uint }
)

;; Credit events (defaults, restructures, etc.)
(define-map credit-events
    { sme-address: principal, event-id: uint }
    {
        event-type: (string-ascii 30),
        event-description: (string-ascii 200),
        event-block: uint,
        severity-score: uint,
        is-resolved: bool
    }
)

;; SME event counters
(define-map sme-event-counters
    { sme-address: principal }
    { next-event-id: uint }
)

;; Industry risk factors
(define-map industry-risk-factors
    { industry: (string-ascii 50) }
    { risk-multiplier: uint }
)

;; Contract administration
(define-map contract-admins
    { admin-address: principal }
    { is-admin: bool }
)

;; Public function: Register SME
(define-public (register-sme (company-name (string-ascii 100)) 
                            (industry (string-ascii 50)) 
                            (annual-revenue uint) 
                            (email (string-ascii 100)))
    (let (
        (sme-address tx-sender)
        (current-block stacks-block-height)
    )
        ;; Validation checks
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? sme-profiles { sme-address: sme-address })) ERR-ALREADY-REGISTERED)
        (asserts! (> (len company-name) u0) ERR-INVALID-PARAMS)
        (asserts! (> (len industry) u0) ERR-INVALID-PARAMS)
        (asserts! (> (len email) u0) ERR-INVALID-PARAMS)
        (asserts! (>= annual-revenue MIN-ANNUAL-REVENUE) ERR-INVALID-PARAMS)
        
        ;; Register SME profile
        (map-set sme-profiles
            { sme-address: sme-address }
            {
                company-name: company-name,
                industry: industry,
                annual-revenue: annual-revenue,
                email: email,
                registration-block: current-block,
                is-active: true,
                total-payments: u0,
                total-amount-paid: u0,
                on-time-payments: u0,
                late-payments: u0,
                defaults: u0,
                last-activity: current-block
            }
        )
        
        ;; Initialize payment counter
        (map-set sme-payment-counters
            { sme-address: sme-address }
            { next-payment-id: u0 }
        )
        
        ;; Initialize event counter
        (map-set sme-event-counters
            { sme-address: sme-address }
            { next-event-id: u0 }
        )
        
        ;; Update global counter
        (var-set total-registered-smes (+ (var-get total-registered-smes) u1))
        
        (ok true)
    )
)

;; Public function: Record payment
(define-public (record-payment (sme-address principal) 
                              (amount uint) 
                              (is-on-time bool)
                              (payment-type (string-ascii 20)))
    (let (
        (sme-profile (unwrap! (map-get? sme-profiles { sme-address: sme-address }) ERR-NOT-REGISTERED))
        (payment-counter (unwrap! (map-get? sme-payment-counters { sme-address: sme-address }) ERR-NOT-REGISTERED))
        (current-payment-id (get next-payment-id payment-counter))
        (current-block stacks-block-height)
    )
        ;; Validation
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (get is-active sme-profile) ERR-NOT-AUTHORIZED)
        
        ;; Record payment in history
        (map-set payment-history
            { sme-address: sme-address, payment-id: current-payment-id }
            {
                amount: amount,
                is-on-time: is-on-time,
                payment-block: current-block,
                payment-type: payment-type,
                recipient: tx-sender
            }
        )
        
        ;; Update SME profile
        (map-set sme-profiles
            { sme-address: sme-address }
            (merge sme-profile {
                total-payments: (+ (get total-payments sme-profile) u1),
                total-amount-paid: (+ (get total-amount-paid sme-profile) amount),
                on-time-payments: (if is-on-time 
                                    (+ (get on-time-payments sme-profile) u1) 
                                    (get on-time-payments sme-profile)),
                late-payments: (if (not is-on-time) 
                                 (+ (get late-payments sme-profile) u1) 
                                 (get late-payments sme-profile)),
                last-activity: current-block
            })
        )
        
        ;; Update payment counter
        (map-set sme-payment-counters
            { sme-address: sme-address }
            { next-payment-id: (+ current-payment-id u1) }
        )
        
        ;; Update global counter
        (var-set total-payments-recorded (+ (var-get total-payments-recorded) u1))
        
        (ok current-payment-id)
    )
)

;; Public function: Record credit event
(define-public (record-credit-event (sme-address principal)
                                   (event-type (string-ascii 30))
                                   (event-description (string-ascii 200))
                                   (severity-score uint))
    (let (
        (sme-profile (unwrap! (map-get? sme-profiles { sme-address: sme-address }) ERR-NOT-REGISTERED))
        (event-counter (unwrap! (map-get? sme-event-counters { sme-address: sme-address }) ERR-NOT-REGISTERED))
        (current-event-id (get next-event-id event-counter))
        (current-block stacks-block-height)
    )
        ;; Validation
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (> (len event-type) u0) ERR-INVALID-PARAMS)
        (asserts! (<= severity-score u100) ERR-INVALID-PARAMS)
        
        ;; Record credit event
        (map-set credit-events
            { sme-address: sme-address, event-id: current-event-id }
            {
                event-type: event-type,
                event-description: event-description,
                event-block: current-block,
                severity-score: severity-score,
                is-resolved: false
            }
        )
        
        ;; Update event counter
        (map-set sme-event-counters
            { sme-address: sme-address }
            { next-event-id: (+ current-event-id u1) }
        )
        
        ;; Update SME profile if it's a default
        (if (is-eq event-type "default")
            (map-set sme-profiles
                { sme-address: sme-address }
                (merge sme-profile {
                    defaults: (+ (get defaults sme-profile) u1),
                    last-activity: current-block
                })
            )
            true
        )
        
        (ok current-event-id)
    )
)

;; Public function: Update business information
(define-public (update-business-info (company-name (string-ascii 100))
                                    (industry (string-ascii 50))
                                    (annual-revenue uint)
                                    (email (string-ascii 100)))
    (let (
        (sme-address tx-sender)
        (sme-profile (unwrap! (map-get? sme-profiles { sme-address: sme-address }) ERR-NOT-REGISTERED))
    )
        ;; Validation
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active sme-profile) ERR-NOT-AUTHORIZED)
        (asserts! (> (len company-name) u0) ERR-INVALID-PARAMS)
        (asserts! (> (len industry) u0) ERR-INVALID-PARAMS)
        (asserts! (>= annual-revenue MIN-ANNUAL-REVENUE) ERR-INVALID-PARAMS)
        
        ;; Update profile
        (map-set sme-profiles
            { sme-address: sme-address }
            (merge sme-profile {
                company-name: company-name,
                industry: industry,
                annual-revenue: annual-revenue,
                email: email,
                last-activity: stacks-block-height
            })
        )
        
        (ok true)
    )
)

;; Read-only function: Get SME profile
(define-read-only (get-sme-profile (sme-address principal))
    (map-get? sme-profiles { sme-address: sme-address })
)

;; Read-only function: Get payment details
(define-read-only (get-payment-details (sme-address principal) (payment-id uint))
    (map-get? payment-history { sme-address: sme-address, payment-id: payment-id })
)

;; Read-only function: Get credit event details
(define-read-only (get-credit-event (sme-address principal) (event-id uint))
    (map-get? credit-events { sme-address: sme-address, event-id: event-id })
)

;; Read-only function: Check if SME is registered
(define-read-only (is-sme-registered (sme-address principal))
    (is-some (map-get? sme-profiles { sme-address: sme-address }))
)

;; Read-only function: Get total registered SMEs
(define-read-only (get-total-registered-smes)
    (var-get total-registered-smes)
)

;; Read-only function: Get total payments recorded
(define-read-only (get-total-payments-recorded)
    (var-get total-payments-recorded)
)

;; Read-only function: Get payment statistics for SME
(define-read-only (get-payment-stats (sme-address principal))
    (match (map-get? sme-profiles { sme-address: sme-address })
        sme-profile (ok {
            total-payments: (get total-payments sme-profile),
            total-amount-paid: (get total-amount-paid sme-profile),
            on-time-payments: (get on-time-payments sme-profile),
            late-payments: (get late-payments sme-profile),
            defaults: (get defaults sme-profile),
            payment-ratio: (if (> (get total-payments sme-profile) u0)
                             (/ (* (get on-time-payments sme-profile) u100) (get total-payments sme-profile))
                             u0)
        })
        ERR-NOT-REGISTERED
    )
)

;; Administrative function: Set industry risk factor
(define-public (set-industry-risk-factor (industry (string-ascii 50)) (risk-multiplier uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (<= risk-multiplier u200) ERR-INVALID-PARAMS)
        
        (map-set industry-risk-factors
            { industry: industry }
            { risk-multiplier: risk-multiplier }
        )
        
        (ok true)
    )
)

;; Administrative function: Pause/unpause contract
(define-public (toggle-contract-pause)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set contract-paused (not (var-get contract-paused)))
        (ok (var-get contract-paused))
    )
)

;; Read-only function: Get industry risk factor
(define-read-only (get-industry-risk-factor (industry (string-ascii 50)))
    (default-to { risk-multiplier: u100 } (map-get? industry-risk-factors { industry: industry }))
)


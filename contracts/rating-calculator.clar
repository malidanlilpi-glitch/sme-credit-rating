;; SME Credit Rating Calculator Contract
;; Calculates credit scores and ratings based on SME payment history and business metrics
;; Part of the trustless SME Credit Rating System

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u201))
(define-constant ERR-NOT-REGISTERED (err u202))
(define-constant ERR-INVALID-PARAMS (err u203))
(define-constant ERR-CALCULATION-ERROR (err u204))
(define-constant ERR-INSUFFICIENT-DATA (err u205))
(define-constant ERR-RATING-NOT-FOUND (err u206))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)

;; Cross-contract read-only access (no trait, no writes)
(define-constant CREDIT-REGISTRY .credit-registry)

;; Credit scoring weights (percentages out of 100)
(define-constant PAYMENT-HISTORY-WEIGHT u40)
(define-constant CREDIT-UTILIZATION-WEIGHT u30)
(define-constant ACCOUNT-AGE-WEIGHT u15)
(define-constant TRANSACTION-VOLUME-WEIGHT u10)
(define-constant RISK-FACTORS-WEIGHT u5)

;; Rating scale constants
(define-constant RATING-AAA-MIN u900)
(define-constant RATING-AA-MIN u800)
(define-constant RATING-A-MIN u700)
(define-constant RATING-BBB-MIN u600)
(define-constant RATING-BB-MIN u500)
(define-constant RATING-B-MIN u400)
(define-constant RATING-CCC-MIN u300)
(define-constant RATING-CC-MIN u200)
(define-constant RATING-C-MIN u100)
(define-constant RATING-D-MIN u0)

;; Minimum requirements for rating calculation
(define-constant MIN-PAYMENTS-FOR-RATING u3)
(define-constant MIN-ACCOUNT-AGE-BLOCKS u144) ;; ~1 day
(define-constant BLOCKS-PER-MONTH u4320)      ;; ~30 days
(define-constant MAX-CREDIT-SCORE u1000)

;; Data variables
(define-data-var total-ratings-calculated uint u0)

;; Credit ratings storage
(define-map sme-credit-ratings
    { sme-address: principal }
    {
        credit-score: uint,
        letter-rating: (string-ascii 5),
        last-updated: uint,
        payment-score: uint,
        utilization-score: uint,
        age-score: uint,
        volume-score: uint,
        risk-score: uint,
        rating-confidence: uint
    }
)

;; Rating calculation history
(define-map rating-history
    { sme-address: principal, calculation-id: uint }
    {
        credit-score: uint,
        letter-rating: (string-ascii 5),
        calculation-block: uint,
        calculation-reason: (string-ascii 100)
    }
)

;; SME rating calculation counters
(define-map rating-calculation-counters
    { sme-address: principal }
    { next-calculation-id: uint }
)

;; Industry benchmark data
(define-map industry-benchmarks
    { industry: (string-ascii 50) }
    {
        avg-payment-ratio: uint,
        avg-transaction-volume: uint,
        default-rate: uint,
        risk-adjustment: int
    }
)

;; Credit utilization tracking
(define-map credit-utilization
    { sme-address: principal }
    {
        available-credit: uint,
        used-credit: uint,
        utilization-ratio: uint,
        last-updated: uint
    }
)

;; Public: update credit utilization data
(define-public (update-credit-utilization (sme-address principal)
                                         (available-credit uint)
                                         (used-credit uint))
    (let (
        (utilization-ratio (if (> available-credit u0)
                             (/ (* used-credit u100) available-credit)
                             u0))
    )
        (asserts! (<= used-credit available-credit) ERR-INVALID-PARAMS)
        (map-set credit-utilization
            { sme-address: sme-address }
            {
                available-credit: available-credit,
                used-credit: used-credit,
                utilization-ratio: utilization-ratio,
                last-updated: stacks-block-height
            }
        )
        (ok utilization-ratio)
    )
)

;; Public: set industry benchmark
(define-public (set-industry-benchmark (industry (string-ascii 50))
                                      (avg-payment-ratio uint)
                                      (avg-transaction-volume uint)
                                      (default-rate uint)
                                      (risk-adjustment int))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (<= avg-payment-ratio u100) ERR-INVALID-PARAMS)
        (asserts! (<= default-rate u100) ERR-INVALID-PARAMS)
        (map-set industry-benchmarks
            { industry: industry }
            {
                avg-payment-ratio: avg-payment-ratio,
                avg-transaction-volume: avg-transaction-volume,
                default-rate: default-rate,
                risk-adjustment: risk-adjustment
            }
        )
        (ok true)
    )
)

;; Public: calculate and persist rating based on provided data
(define-public (calculate-credit-rating (sme-address principal)
                                       (payment-ratio uint)
                                       (total-payments uint)
                                       (defaults uint)
                                       (late-payments uint)
                                       (total-amount-paid uint)
                                       (annual-revenue uint)
                                       (account-age uint))
    (begin
        (asserts! (>= total-payments MIN-PAYMENTS-FOR-RATING) ERR-INSUFFICIENT-DATA)
        (asserts! (>= account-age MIN-ACCOUNT-AGE-BLOCKS) ERR-INSUFFICIENT-DATA)
        (let (
            (pmt-score (calculate-payment-score-direct payment-ratio defaults late-payments))
            (util-score (utilization-score-from sme-address))
            (age-score (age-score-from account-age))
            (vol-score (calculate-volume-score-direct total-payments total-amount-paid annual-revenue account-age))
            (risk-score (calculate-risk-score-direct defaults))
            (total-score (+
                (/ (* pmt-score PAYMENT-HISTORY-WEIGHT) u100)
                (/ (* util-score CREDIT-UTILIZATION-WEIGHT) u100)
                (/ (* age-score ACCOUNT-AGE-WEIGHT) u100)
                (/ (* vol-score TRANSACTION-VOLUME-WEIGHT) u100)
                (/ (* risk-score RISK-FACTORS-WEIGHT) u100)
            ))
            (letter (score-to-letter total-score))
            (confidence (calculate-confidence-direct total-payments account-age))
        )
            (map-set sme-credit-ratings
                { sme-address: sme-address }
                {
                    credit-score: total-score,
                    letter-rating: letter,
                    last-updated: stacks-block-height,
                    payment-score: pmt-score,
                    utilization-score: util-score,
                    age-score: age-score,
                    volume-score: vol-score,
                    risk-score: risk-score,
                    rating-confidence: confidence
                }
            )
            (let ((history-id (record-history sme-address total-score letter "periodic-update"))) true)
            (var-set total-ratings-calculated (+ (var-get total-ratings-calculated) u1))
            (ok { credit-score: total-score, letter-rating: letter, confidence: confidence })
        )
    )
)

;; Read-only: fetch rating
(define-read-only (get-credit-rating (sme-address principal))
    (map-get? sme-credit-ratings { sme-address: sme-address })
)

;; Read-only: fetch rating history item
(define-read-only (get-rating-history (sme-address principal) (calc-id uint))
    (map-get? rating-history { sme-address: sme-address, calculation-id: calc-id })
)

;; Read-only: utilization
(define-read-only (get-credit-utilization (sme-address principal))
    (map-get? credit-utilization { sme-address: sme-address })
)

;; Read-only: benchmark
(define-read-only (get-industry-benchmark (industry (string-ascii 50)))
    (map-get? industry-benchmarks { industry: industry })
)

;; Read-only: totals
(define-read-only (get-total-ratings-calculated)
    (var-get total-ratings-calculated)
)

;; Read-only: simple risk assessment based on existing rating
(define-read-only (get-risk-assessment (sme-address principal))
    (match (get-credit-rating sme-address)
        rating
        (ok {
            overall-risk: (rating-to-risk (get letter-rating rating)),
            credit-score: (get credit-score rating),
            confidence: (get rating-confidence rating),
            default-probability: (simple-default-probability (get credit-score rating)),
            recommendation: (recommendation-from rating)
        })
        ERR-RATING-NOT-FOUND
    )
)

;; Private: direct payment score calculation
(define-private (calculate-payment-score-direct (payment-ratio uint) (defaults uint) (late-payments uint))
    (let (
        (base (if (>= payment-ratio u90) u1000 (if (>= payment-ratio u80) u800 (if (>= payment-ratio u70) u600 (if (>= payment-ratio u60) u400 u200)))))
        (pen-def (* defaults u200))
        (pen-late (* late-payments u50))
    )
        (if (> (+ pen-def pen-late) base) u0 (- base (+ pen-def pen-late)))
    )
)

(define-private (calculate-volume-score-direct (total-payments uint) (total-amount-paid uint) (annual-revenue uint) (account-age uint))
    (let (
        (monthly-avg (if (> account-age BLOCKS-PER-MONTH) (/ (* total-payments BLOCKS-PER-MONTH) account-age) total-payments))
    )
        (if (>= monthly-avg u20) u1000 (if (>= monthly-avg u10) u800 (if (>= monthly-avg u5) u600 (if (>= monthly-avg u2) u400 u200))))
    )
)

(define-private (calculate-risk-score-direct (defaults uint))
    (if (> defaults u0) (/ u1000 (+ u1 defaults)) u1000)
)

(define-private (calculate-confidence-direct (total-payments uint) (account-age uint))
    (let (
        (pc (if (>= total-payments u50) u100 (if (>= total-payments u20) u80 (if (>= total-payments u10) u60 (if (>= total-payments u5) u40 u20)))))
        (ac (if (>= account-age (* BLOCKS-PER-MONTH u12)) u100 (if (>= account-age (* BLOCKS-PER-MONTH u6)) u80 (if (>= account-age (* BLOCKS-PER-MONTH u3)) u60 u40))))
    )
        (/ (+ pc ac) u2)
    )
)

(define-private (simple-default-probability (credit-score uint))
    (if (>= credit-score u900) u1 (if (>= credit-score u700) u5 (if (>= credit-score u500) u15 (if (>= credit-score u300) u35 u70))))
)

(define-private (record-history (sme principal) (score uint) (letter (string-ascii 5)) (reason (string-ascii 100)))
    (let (
        (counter (default-to { next-calculation-id: u0 } (map-get? rating-calculation-counters { sme-address: sme })))
        (id (get next-calculation-id counter))
    )
        (map-set rating-history { sme-address: sme, calculation-id: id }
            { credit-score: score, letter-rating: letter, calculation-block: stacks-block-height, calculation-reason: reason })
        (map-set rating-calculation-counters { sme-address: sme } { next-calculation-id: (+ id u1) })
        id
    )
)

(define-private (utilization-score-from (sme-address principal))
    (match (get-credit-utilization sme-address)
        d
        (let (
            (r (get utilization-ratio d))
        )
            (if (<= r u10) u400 (if (<= r u30) u1000 (if (<= r u50) u800 (if (<= r u70) u600 (if (<= r u85) u300 u100)))))
        )
        u500
    )
)

(define-private (age-score-from (age uint))
    (let ((m (/ age BLOCKS-PER-MONTH)))
        (if (>= m u36) u1000 (if (>= m u24) u800 (if (>= m u12) u600 (if (>= m u6) u400 (if (>= m u3) u200 u100)))))
    )
)

;; Private: helpers
(define-private (score-to-letter (score uint))
    (if (>= score RATING-AAA-MIN) "AAA"
        (if (>= score RATING-AA-MIN) "AA"
            (if (>= score RATING-A-MIN) "A"
                (if (>= score RATING-BBB-MIN) "BBB"
                    (if (>= score RATING-BB-MIN) "BB"
                        (if (>= score RATING-B-MIN) "B"
                            (if (>= score RATING-CCC-MIN) "CCC"
                                (if (>= score RATING-CC-MIN) "CC"
                                    (if (>= score RATING-C-MIN) "C" "D")))))))))
)

(define-private (rating-to-risk (letter (string-ascii 5)))
    (if (or (is-eq letter "AAA") (is-eq letter "AA")) "Low"
        (if (or (is-eq letter "A") (is-eq letter "BBB")) "Medium"
            (if (or (is-eq letter "BB") (is-eq letter "B")) "High" "Very High")))
)

(define-private (recommendation-from (rating (tuple (age-score uint) (credit-score uint) (last-updated uint) (letter-rating (string-ascii 5)) (payment-score uint) (rating-confidence uint) (risk-score uint) (utilization-score uint) (volume-score uint))))
    (let ((letter (get letter-rating rating)))
        (if (or (is-eq letter "AAA") (is-eq letter "AA")) "Approve"
            (if (or (is-eq letter "A") (is-eq letter "BBB")) "Approve with conditions"
                (if (or (is-eq letter "BB") (is-eq letter "B")) "Careful review required" "Decline"))))
)

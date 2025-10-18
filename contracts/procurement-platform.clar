;; Energy Procurement Services Platform
;; Smart contract for supply management with market analysis, contract negotiation, and cost optimization

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-unauthorized (err u104))

;; Data Variables
(define-data-var next-contract-id uint u1)
(define-data-var next-supplier-id uint u1)
(define-data-var next-analysis-id uint u1)

;; Data Maps
(define-map suppliers
  { supplier-id: uint }
  {
    principal: principal,
    name: (string-ascii 100),
    energy-type: (string-ascii 50),
    price-per-kwh: uint,
    reliability-score: uint,
    active: bool
  }
)

(define-map procurement-contracts
  { contract-id: uint }
  {
    supplier-id: uint,
    client-principal: principal,
    energy-amount: uint,
    price-per-kwh: uint,
    duration-months: uint,
    status: (string-ascii 20),
    risk-assessment: uint,
    created-at: uint,
    total-cost: uint
  }
)

(define-map market-analysis
  { analysis-id: uint }
  {
    energy-type: (string-ascii 50),
    average-price: uint,
    price-trend: (string-ascii 20),
    market-volatility: uint,
    forecast-accuracy: uint,
    analysis-date: uint,
    recommendations: (string-ascii 500)
  }
)

(define-map contract-negotiations
  { contract-id: uint }
  {
    initial-price: uint,
    negotiated-price: uint,
    cost-savings: uint,
    negotiation-rounds: uint,
    final-terms: (string-ascii 200)
  }
)

(define-map cost-optimization-reports
  { contract-id: uint, report-month: uint }
  {
    actual-usage: uint,
    projected-cost: uint,
    actual-cost: uint,
    savings-achieved: uint,
    optimization-score: uint
  }
)

;; Public Functions

;; Register a new energy supplier
(define-public (register-supplier (supplier-principal principal) (name (string-ascii 100)) (energy-type (string-ascii 50)) (price-per-kwh uint) (reliability-score uint))
  (let ((supplier-id (var-get next-supplier-id)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? suppliers { supplier-id: supplier-id })) err-already-exists)
    (map-set suppliers
      { supplier-id: supplier-id }
      {
        principal: supplier-principal,
        name: name,
        energy-type: energy-type,
        price-per-kwh: price-per-kwh,
        reliability-score: reliability-score,
        active: true
      }
    )
    (var-set next-supplier-id (+ supplier-id u1))
    (ok supplier-id)
  )
)

;; Create a procurement contract
(define-public (create-procurement-contract (supplier-id uint) (client-principal principal) (energy-amount uint) (duration-months uint) (risk-assessment uint))
  (let (
    (contract-id (var-get next-contract-id))
    (supplier-data (unwrap! (map-get? suppliers { supplier-id: supplier-id }) err-not-found))
    (total-cost (* energy-amount (get price-per-kwh supplier-data)))
  )
    (asserts! (get active supplier-data) err-not-found)
    (map-set procurement-contracts
      { contract-id: contract-id }
      {
        supplier-id: supplier-id,
        client-principal: client-principal,
        energy-amount: energy-amount,
        price-per-kwh: (get price-per-kwh supplier-data),
        duration-months: duration-months,
        status: "pending",
        risk-assessment: risk-assessment,
        created-at: stacks-block-height,
        total-cost: total-cost
      }
    )
    (var-set next-contract-id (+ contract-id u1))
    (ok contract-id)
  )
)

;; Update contract status
(define-public (update-contract-status (contract-id uint) (new-status (string-ascii 20)))
  (let (
    (contract-data (unwrap! (map-get? procurement-contracts { contract-id: contract-id }) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get client-principal contract-data))) err-unauthorized)
    (map-set procurement-contracts
      { contract-id: contract-id }
      (merge contract-data { status: new-status })
    )
    (ok true)
  )
)

;; Record market analysis
(define-public (record-market-analysis (energy-type (string-ascii 50)) (average-price uint) (price-trend (string-ascii 20)) (market-volatility uint) (forecast-accuracy uint) (recommendations (string-ascii 500)))
  (let ((analysis-id (var-get next-analysis-id)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set market-analysis
      { analysis-id: analysis-id }
      {
        energy-type: energy-type,
        average-price: average-price,
        price-trend: price-trend,
        market-volatility: market-volatility,
        forecast-accuracy: forecast-accuracy,
        analysis-date: stacks-block-height,
        recommendations: recommendations
      }
    )
    (var-set next-analysis-id (+ analysis-id u1))
    (ok analysis-id)
  )
)

;; Record contract negotiation details
(define-public (record-negotiation (contract-id uint) (initial-price uint) (negotiated-price uint) (negotiation-rounds uint) (final-terms (string-ascii 200)))
  (let (
    (contract-data (unwrap! (map-get? procurement-contracts { contract-id: contract-id }) err-not-found))
    (cost-savings (if (> initial-price negotiated-price) (- initial-price negotiated-price) u0))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set contract-negotiations
      { contract-id: contract-id }
      {
        initial-price: initial-price,
        negotiated-price: negotiated-price,
        cost-savings: cost-savings,
        negotiation-rounds: negotiation-rounds,
        final-terms: final-terms
      }
    )
    ;; Update contract with negotiated price
    (map-set procurement-contracts
      { contract-id: contract-id }
      (merge contract-data { 
        price-per-kwh: negotiated-price,
        total-cost: (* (get energy-amount contract-data) negotiated-price)
      })
    )
    (ok true)
  )
)

;; Record cost optimization report
(define-public (record-cost-optimization (contract-id uint) (report-month uint) (actual-usage uint) (projected-cost uint) (actual-cost uint) (optimization-score uint))
  (let (
    (savings-achieved (if (> projected-cost actual-cost) (- projected-cost actual-cost) u0))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? procurement-contracts { contract-id: contract-id })) err-not-found)
    (map-set cost-optimization-reports
      { contract-id: contract-id, report-month: report-month }
      {
        actual-usage: actual-usage,
        projected-cost: projected-cost,
        actual-cost: actual-cost,
        savings-achieved: savings-achieved,
        optimization-score: optimization-score
      }
    )
    (ok true)
  )
)

;; Update supplier pricing
(define-public (update-supplier-pricing (supplier-id uint) (new-price-per-kwh uint) (new-reliability-score uint))
  (let (
    (supplier-data (unwrap! (map-get? suppliers { supplier-id: supplier-id }) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get principal supplier-data))) err-unauthorized)
    (map-set suppliers
      { supplier-id: supplier-id }
      (merge supplier-data { 
        price-per-kwh: new-price-per-kwh,
        reliability-score: new-reliability-score
      })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get supplier information
(define-read-only (get-supplier (supplier-id uint))
  (map-get? suppliers { supplier-id: supplier-id })
)

;; Get procurement contract details
(define-read-only (get-procurement-contract (contract-id uint))
  (map-get? procurement-contracts { contract-id: contract-id })
)

;; Get market analysis
(define-read-only (get-market-analysis (analysis-id uint))
  (map-get? market-analysis { analysis-id: analysis-id })
)

;; Get negotiation details
(define-read-only (get-negotiation-details (contract-id uint))
  (map-get? contract-negotiations { contract-id: contract-id })
)

;; Get cost optimization report
(define-read-only (get-cost-optimization-report (contract-id uint) (report-month uint))
  (map-get? cost-optimization-reports { contract-id: contract-id, report-month: report-month })
)

;; Get next contract ID
(define-read-only (get-next-contract-id)
  (var-get next-contract-id)
)

;; Get next supplier ID
(define-read-only (get-next-supplier-id)
  (var-get next-supplier-id)
)

;; Get next analysis ID
(define-read-only (get-next-analysis-id)
  (var-get next-analysis-id)
)


;; title: procurement-platform
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;


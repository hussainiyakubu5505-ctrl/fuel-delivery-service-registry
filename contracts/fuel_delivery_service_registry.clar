;; title: fuel_delivery_service_registry
;; version: 1.0.0
;; summary: Smart contract for Fuel Delivery Service Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-SERVICE u400)

(define-data-var service-counter uint u0)
(define-data-var owner principal tx-sender)

(define-map services
  { service-id: uint }
  {
    operator: principal,
    company-name: (string-ascii 100),
    service-area: (string-ascii 100),
    fuel-types: (string-ascii 200),
    rating: uint,
    active: bool,
    created-at: uint,
    delivery-count: uint
  }
)

(define-map service-operators
  { operator: principal }
  { service-id: uint, verified: bool }
)

(define-map delivery-requests
  { request-id: uint }
  {
    service-id: uint,
    customer: principal,
    fuel-amount: uint,
    delivery-price: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map operator-ratings
  { service-id: uint }
  { total-rating: uint, review-count: uint }
)

(define-public (register-fuel-service (company-name (string-ascii 100)) (service-area (string-ascii 100)) (fuel-types (string-ascii 200)))
  (let
    (
      (service-id (var-get service-counter))
      (operator tx-sender)
    )
    (asserts! (is-none (map-get? service-operators { operator: operator })) (err ERR-ALREADY-EXISTS))
    (map-set services
      { service-id: service-id }
      {
        operator: operator,
        company-name: company-name,
        service-area: service-area,
        fuel-types: fuel-types,
        rating: u0,
        active: true,
        created-at: burn-block-height,
        delivery-count: u0
      }
    )
    (map-set service-operators
      { operator: operator }
      { service-id: service-id, verified: false }
    )
    (var-set service-counter (+ service-id u1))
    (ok service-id)
  )
)

(define-public (verify-service (service-id uint))
  (let ((service (map-get? services { service-id: service-id })))
    (asserts! (is-eq tx-sender (var-get owner)) (err ERR-UNAUTHORIZED))
    (asserts! (is-some service) (err ERR-NOT-FOUND))
    (let ((operator (get operator (unwrap! service (err ERR-NOT-FOUND)))))
      (map-set service-operators
        { operator: operator }
        { service-id: service-id, verified: true }
      )
      (ok true)
    )
  )
)

(define-public (request-fuel-delivery (service-id uint) (fuel-amount uint) (delivery-price uint))
  (let
    (
      (service (map-get? services { service-id: service-id }))
      (request-id (+ (var-get service-counter) u1000))
    )
    (asserts! (is-some service) (err ERR-NOT-FOUND))
    (asserts! (get active (unwrap! service (err ERR-NOT-FOUND))) (err ERR-INVALID-SERVICE))
    (map-set delivery-requests
      { request-id: request-id }
      {
        service-id: service-id,
        customer: tx-sender,
        fuel-amount: fuel-amount,
        delivery-price: delivery-price,
        status: "pending",
        created-at: burn-block-height
      }
    )
    (ok request-id)
  )
)

(define-public (complete-delivery (request-id uint) (rating uint))
  (let
    (
      (delivery (map-get? delivery-requests { request-id: request-id }))
      (service-id (get service-id (unwrap! delivery (err ERR-NOT-FOUND))))
      (service (map-get? services { service-id: service-id }))
      (operator (get operator (unwrap! service (err ERR-NOT-FOUND))))
    )
    (asserts! (is-eq tx-sender operator) (err ERR-UNAUTHORIZED))
    (asserts! (<= rating u5) (err ERR-INVALID-SERVICE))
    (map-set delivery-requests
      { request-id: request-id }
      (merge (unwrap! delivery (err ERR-NOT-FOUND)) { status: "completed" })
    )
    (map-set services
      { service-id: service-id }
      (merge (unwrap! service (err ERR-NOT-FOUND)) { delivery-count: (+ (get delivery-count (unwrap! service (err ERR-NOT-FOUND))) u1) })
    )
    (ok true)
  )
)

(define-read-only (get-service-info (service-id uint))
  (map-get? services { service-id: service-id })
)

(define-read-only (get-operator-status (operator principal))
  (map-get? service-operators { operator: operator })
)

(define-read-only (get-delivery-request (request-id uint))
  (map-get? delivery-requests { request-id: request-id })
)

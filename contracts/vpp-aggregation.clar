;; Virtual Power Plant Aggregation Contract
;; Manages distributed energy resources with dispatch and settlement

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-insufficient-capacity (err u105))

;; Data Variables
(define-data-var resource-counter uint u0)
(define-data-var dispatch-counter uint u0)

;; Data Maps
(define-map resources
    { resource-id: uint }
    {
        owner: principal,
        resource-type: (string-ascii 50),
        capacity: uint,
        available-capacity: uint,
        enrolled: bool,
        performance-score: uint
    }
)

(define-map dispatch-events
    { dispatch-id: uint }
    {
        resource-id: uint,
        requested-capacity: uint,
        actual-delivery: uint,
        timestamp: uint,
        settled: bool,
        payment: uint
    }
)

(define-map operator-resources
    { operator: principal }
    { resource-ids: (list 20 uint) }
)

;; Resource Enrollment Functions
(define-public (enroll-resource (resource-type (string-ascii 50)) (capacity uint))
    (let
        (
            (resource-id (+ (var-get resource-counter) u1))
            (current-resources (default-to { resource-ids: (list) } 
                (map-get? operator-resources { operator: tx-sender })))
        )
        (asserts! (> capacity u0) err-insufficient-capacity)
        (map-set resources
            { resource-id: resource-id }
            {
                owner: tx-sender,
                resource-type: resource-type,
                capacity: capacity,
                available-capacity: capacity,
                enrolled: true,
                performance-score: u100
            }
        )
        (map-set operator-resources
            { operator: tx-sender }
            { resource-ids: (unwrap-panic (as-max-len? 
                (append (get resource-ids current-resources) resource-id) u20)) }
        )
        (var-set resource-counter resource-id)
        (ok resource-id)
    )
)

(define-public (update-resource-status (resource-id uint) (enrolled bool))
    (let
        (
            (resource (unwrap! (map-get? resources { resource-id: resource-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner resource)) err-unauthorized)
        (map-set resources
            { resource-id: resource-id }
            (merge resource { enrolled: enrolled })
        )
        (ok true)
    )
)

;; Dispatch Coordination Functions
(define-public (create-dispatch (resource-id uint) (requested-capacity uint))
    (let
        (
            (resource (unwrap! (map-get? resources { resource-id: resource-id }) err-not-found))
            (dispatch-id (+ (var-get dispatch-counter) u1))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (get enrolled resource) err-invalid-status)
        (asserts! (<= requested-capacity (get available-capacity resource)) err-insufficient-capacity)
        
        (map-set resources
            { resource-id: resource-id }
            (merge resource { 
                available-capacity: (- (get available-capacity resource) requested-capacity) 
            })
        )
        
        (map-set dispatch-events
            { dispatch-id: dispatch-id }
            {
                resource-id: resource-id,
                requested-capacity: requested-capacity,
                actual-delivery: u0,
                timestamp: stacks-block-height,
                settled: false,
                payment: u0
            }
        )
        
        (var-set dispatch-counter dispatch-id)
        (ok dispatch-id)
    )
)

(define-public (record-performance (dispatch-id uint) (actual-delivery uint))
    (let
        (
            (dispatch (unwrap! (map-get? dispatch-events { dispatch-id: dispatch-id }) err-not-found))
            (resource (unwrap! (map-get? resources { resource-id: (get resource-id dispatch) }) err-not-found))
            (performance-ratio (if (> (get requested-capacity dispatch) u0)
                (/ (* actual-delivery u100) (get requested-capacity dispatch))
                u0))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (not (get settled dispatch)) err-invalid-status)
        
        (map-set dispatch-events
            { dispatch-id: dispatch-id }
            (merge dispatch { actual-delivery: actual-delivery })
        )
        
        (map-set resources
            { resource-id: (get resource-id dispatch) }
            (merge resource { 
                performance-score: (/ (+ (get performance-score resource) performance-ratio) u2),
                available-capacity: (+ (get available-capacity resource) (get requested-capacity dispatch))
            })
        )
        
        (ok true)
    )
)

(define-public (settle-dispatch (dispatch-id uint) (payment uint))
    (let
        (
            (dispatch (unwrap! (map-get? dispatch-events { dispatch-id: dispatch-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (not (get settled dispatch)) err-invalid-status)
        (asserts! (> (get actual-delivery dispatch) u0) err-invalid-status)
        
        (map-set dispatch-events
            { dispatch-id: dispatch-id }
            (merge dispatch { settled: true, payment: payment })
        )
        
        (ok true)
    )
)

;; Read-only Functions
(define-read-only (get-resource (resource-id uint))
    (ok (map-get? resources { resource-id: resource-id }))
)

(define-read-only (get-dispatch (dispatch-id uint))
    (ok (map-get? dispatch-events { dispatch-id: dispatch-id }))
)

(define-read-only (get-operator-resources (operator principal))
    (ok (map-get? operator-resources { operator: operator }))
)

(define-read-only (get-resource-count)
    (ok (var-get resource-counter))
)

(define-read-only (get-dispatch-count)
    (ok (var-get dispatch-counter))
)


;; Food Redistribution Hub Contract
;; Manages surplus food identification, distribution coordination, safety protocols, and impact measurement

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-expired (err u104))
(define-constant err-invalid-quality (err u105))
(define-constant err-insufficient-quantity (err u106))
(define-constant err-invalid-status (err u107))

;; Data Variables
(define-data-var food-item-nonce uint u0)
(define-data-var distribution-nonce uint u0)
(define-data-var total-meals-served uint u0)
(define-data-var total-weight-redistributed uint u0)

;; Food Quality Grades: 1=excellent, 2=good, 3=fair
;; Food Categories: 1=produce, 2=dairy, 3=protein, 4=grains, 5=prepared
;; Organization Types: 1=donor, 2=recipient, 3=both
;; Distribution Status: 1=requested, 2=matched, 3=in-transit, 4=completed, 5=cancelled

;; Data Maps

;; Organization registration
(define-map organizations
    principal
    {
        org-type: uint,
        name: (string-ascii 100),
        location: (string-ascii 100),
        capacity: uint,
        active: bool,
        total-donated: uint,
        total-received: uint
    }
)

;; Food items registry
(define-map food-items
    uint
    {
        donor: principal,
        category: uint,
        description: (string-ascii 200),
        quantity: uint,
        weight-kg: uint,
        quality-grade: uint,
        expiration-block: uint,
        allergen-info: (string-ascii 100),
        available: bool,
        listed-at: uint
    }
)

;; Distribution records
(define-map distributions
    uint
    {
        food-item-id: uint,
        donor: principal,
        recipient: principal,
        quantity: uint,
        status: uint,
        requested-at: uint,
        completed-at: uint,
        meals-provided: uint,
        transport-temp-verified: bool
    }
)

;; Safety protocol compliance
(define-map safety-records
    uint
    {
        distribution-id: uint,
        temperature-maintained: bool,
        handling-protocol-followed: bool,
        packaging-intact: bool,
        verified-by: principal,
        verified-at: uint
    }
)

;; Impact tracking per organization
(define-map impact-metrics
    principal
    {
        total-meals-served: uint,
        people-helped: uint,
        waste-prevented-kg: uint,
        distributions-completed: uint
    }
)

;; Read-only functions

(define-read-only (get-organization (org principal))
    (map-get? organizations org)
)

(define-read-only (get-food-item (item-id uint))
    (map-get? food-items item-id)
)

(define-read-only (get-distribution (dist-id uint))
    (map-get? distributions dist-id)
)

(define-read-only (get-safety-record (record-id uint))
    (map-get? safety-records record-id)
)

(define-read-only (get-impact-metrics (org principal))
    (map-get? impact-metrics org)
)

(define-read-only (get-total-meals-served)
    (ok (var-get total-meals-served))
)

(define-read-only (get-total-weight-redistributed)
    (ok (var-get total-weight-redistributed))
)

(define-read-only (is-food-item-available (item-id uint))
    (match (map-get? food-items item-id)
        item (ok (and (get available item) (> (get expiration-block item) stacks-block-height)))
        (err err-not-found)
    )
)

;; Public functions

;; Register organization
(define-public (register-organization (org-type uint) (name (string-ascii 100)) (location (string-ascii 100)) (capacity uint))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-none (map-get? organizations caller)) err-already-exists)
        (asserts! (and (>= org-type u1) (<= org-type u3)) (err u108))
        (ok (map-set organizations caller {
            org-type: org-type,
            name: name,
            location: location,
            capacity: capacity,
            active: true,
            total-donated: u0,
            total-received: u0
        }))
    )
)

;; Update organization status
(define-public (update-organization-status (active bool))
    (let
        (
            (caller tx-sender)
            (org (unwrap! (map-get? organizations caller) err-not-found))
        )
        (ok (map-set organizations caller (merge org { active: active })))
    )
)

;; List food item for donation
(define-public (list-food-item 
    (category uint)
    (description (string-ascii 200))
    (quantity uint)
    (weight-kg uint)
    (quality-grade uint)
    (expiration-blocks uint)
    (allergen-info (string-ascii 100))
)
    (let
        (
            (caller tx-sender)
            (org (unwrap! (map-get? organizations caller) err-unauthorized))
            (item-id (+ (var-get food-item-nonce) u1))
            (expiration-block (+ stacks-block-height expiration-blocks))
        )
        (asserts! (get active org) err-unauthorized)
        (asserts! (or (is-eq (get org-type org) u1) (is-eq (get org-type org) u3)) err-unauthorized)
        (asserts! (and (>= quality-grade u1) (<= quality-grade u3)) err-invalid-quality)
        (asserts! (> quantity u0) err-insufficient-quantity)
        
        (map-set food-items item-id {
            donor: caller,
            category: category,
            description: description,
            quantity: quantity,
            weight-kg: weight-kg,
            quality-grade: quality-grade,
            expiration-block: expiration-block,
            allergen-info: allergen-info,
            available: true,
            listed-at: stacks-block-height
        })
        
        (var-set food-item-nonce item-id)
        (map-set organizations caller (merge org { total-donated: (+ (get total-donated org) u1) }))
        (ok item-id)
    )
)

;; Request food distribution
(define-public (request-distribution (food-item-id uint) (quantity-requested uint))
    (let
        (
            (caller tx-sender)
            (recipient-org (unwrap! (map-get? organizations caller) err-unauthorized))
            (food-item (unwrap! (map-get? food-items food-item-id) err-not-found))
            (dist-id (+ (var-get distribution-nonce) u1))
        )
        (asserts! (get active recipient-org) err-unauthorized)
        (asserts! (or (is-eq (get org-type recipient-org) u2) (is-eq (get org-type recipient-org) u3)) err-unauthorized)
        (asserts! (get available food-item) err-invalid-status)
        (asserts! (> (get expiration-block food-item) stacks-block-height) err-expired)
        (asserts! (<= quantity-requested (get quantity food-item)) err-insufficient-quantity)
        
        (map-set distributions dist-id {
            food-item-id: food-item-id,
            donor: (get donor food-item),
            recipient: caller,
            quantity: quantity-requested,
            status: u1,
            requested-at: stacks-block-height,
            completed-at: u0,
            meals-provided: u0,
            transport-temp-verified: false
        })
        
        (var-set distribution-nonce dist-id)
        (ok dist-id)
    )
)

;; Approve and match distribution
(define-public (approve-distribution (dist-id uint))
    (let
        (
            (distribution (unwrap! (map-get? distributions dist-id) err-not-found))
            (food-item (unwrap! (map-get? food-items (get food-item-id distribution)) err-not-found))
        )
        (asserts! (is-eq tx-sender (get donor distribution)) err-unauthorized)
        (asserts! (is-eq (get status distribution) u1) err-invalid-status)
        
        (map-set distributions dist-id (merge distribution { status: u2 }))
        (ok true)
    )
)

;; Mark distribution in transit
(define-public (mark-in-transit (dist-id uint) (temp-verified bool))
    (let
        (
            (distribution (unwrap! (map-get? distributions dist-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get donor distribution)) err-unauthorized)
        (asserts! (is-eq (get status distribution) u2) err-invalid-status)
        
        (map-set distributions dist-id (merge distribution { 
            status: u3,
            transport-temp-verified: temp-verified
        }))
        (ok true)
    )
)

;; Complete distribution and record impact
(define-public (complete-distribution (dist-id uint) (meals-provided uint))
    (let
        (
            (distribution (unwrap! (map-get? distributions dist-id) err-not-found))
            (food-item (unwrap! (map-get? food-items (get food-item-id distribution)) err-not-found))
            (recipient-org (unwrap! (map-get? organizations (get recipient distribution)) err-not-found))
            (donor-org (unwrap! (map-get? organizations (get donor distribution)) err-not-found))
            (recipient-metrics (default-to 
                { total-meals-served: u0, people-helped: u0, waste-prevented-kg: u0, distributions-completed: u0 }
                (map-get? impact-metrics (get recipient distribution))
            ))
        )
        (asserts! (is-eq tx-sender (get recipient distribution)) err-unauthorized)
        (asserts! (is-eq (get status distribution) u3) err-invalid-status)
        
        ;; Update distribution status
        (map-set distributions dist-id (merge distribution { 
            status: u4,
            completed-at: stacks-block-height,
            meals-provided: meals-provided
        }))
        
        ;; Update food item availability
        (if (is-eq (get quantity distribution) (get quantity food-item))
            (map-set food-items (get food-item-id distribution) (merge food-item { available: false }))
            (map-set food-items (get food-item-id distribution) (merge food-item { 
                quantity: (- (get quantity food-item) (get quantity distribution))
            }))
        )
        
        ;; Update recipient organization stats
        (map-set organizations (get recipient distribution) (merge recipient-org {
            total-received: (+ (get total-received recipient-org) u1)
        }))
        
        ;; Update impact metrics
        (map-set impact-metrics (get recipient distribution) {
            total-meals-served: (+ (get total-meals-served recipient-metrics) meals-provided),
            people-helped: (+ (get people-helped recipient-metrics) (/ meals-provided u3)),
            waste-prevented-kg: (+ (get waste-prevented-kg recipient-metrics) (get weight-kg food-item)),
            distributions-completed: (+ (get distributions-completed recipient-metrics) u1)
        })
        
        ;; Update global metrics
        (var-set total-meals-served (+ (var-get total-meals-served) meals-provided))
        (var-set total-weight-redistributed (+ (var-get total-weight-redistributed) (get weight-kg food-item)))
        
        (ok true)
    )
)

;; Record safety compliance
(define-public (record-safety-check 
    (record-id uint)
    (dist-id uint)
    (temp-maintained bool)
    (handling-followed bool)
    (packaging-intact bool)
)
    (let
        (
            (distribution (unwrap! (map-get? distributions dist-id) err-not-found))
        )
        (asserts! (or 
            (is-eq tx-sender (get donor distribution))
            (is-eq tx-sender (get recipient distribution))
        ) err-unauthorized)
        
        (ok (map-set safety-records record-id {
            distribution-id: dist-id,
            temperature-maintained: temp-maintained,
            handling-protocol-followed: handling-followed,
            packaging-intact: packaging-intact,
            verified-by: tx-sender,
            verified-at: stacks-block-height
        }))
    )
)

;; Cancel distribution
(define-public (cancel-distribution (dist-id uint))
    (let
        (
            (distribution (unwrap! (map-get? distributions dist-id) err-not-found))
        )
        (asserts! (or 
            (is-eq tx-sender (get donor distribution))
            (is-eq tx-sender (get recipient distribution))
        ) err-unauthorized)
        (asserts! (< (get status distribution) u4) err-invalid-status)
        
        (map-set distributions dist-id (merge distribution { status: u5 }))
        (ok true)
    )
)


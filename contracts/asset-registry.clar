;; Campus Asset Registry Contract
;; Stores asset details and ownership history

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-asset (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-condition (err u105))
(define-constant err-invalid-value (err u106))

;; Data Variables
(define-data-var asset-counter uint u0)
(define-data-var total-asset-value uint u0)

;; Asset status constants
(define-constant status-available "available")
(define-constant status-on-loan "on-loan")
(define-constant status-maintenance "maintenance")
(define-constant status-retired "retired")

;; Data Maps
(define-map assets
  { asset-id: (string-ascii 50) }
  {
    name: (string-utf8 100),
    category: (string-ascii 50),
    value: uint,
    condition: (string-ascii 20),
    status: (string-ascii 20),
    owner: principal,
    registered-at: uint,
    last-updated: uint,
    acquisition-date: uint,
    location: (string-ascii 100)
  }
)

(define-map asset-history
  { asset-id: (string-ascii 50), sequence: uint }
  {
    previous-owner: principal,
    new-owner: principal,
    transfer-date: uint,
    transfer-reason: (string-utf8 200)
  }
)

(define-map ownership-records
  { owner: principal, asset-id: (string-ascii 50) }
  { owned-since: uint }
)

(define-map authorized-admins
  { admin: principal }
  { authorized: bool, authorized-at: uint }
)

(define-map asset-metadata
  { asset-id: (string-ascii 50) }
  {
    serial-number: (string-ascii 100),
    manufacturer: (string-utf8 100),
    model: (string-utf8 100),
    purchase-order: (string-ascii 50),
    warranty-expiry: uint,
    notes: (string-utf8 500)
  }
)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-authorized-admin)
  (or (is-contract-owner)
      (default-to false (get authorized (map-get? authorized-admins { admin: tx-sender })))
  )
)

;; Public Functions

;; Add authorized administrator
(define-public (add-admin (admin principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set authorized-admins
      { admin: admin }
      { authorized: true, authorized-at: burn-block-height }
    ))
  )
)

;; Remove authorized administrator
(define-public (remove-admin (admin principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-delete authorized-admins { admin: admin }))
  )
)

;; Register new asset
(define-public (register-asset
  (asset-id (string-ascii 50))
  (name (string-utf8 100))
  (category (string-ascii 50))
  (value uint)
  (condition (string-ascii 20))
  (location (string-ascii 100))
  (acquisition-date uint)
)
  (let
    (
      (current-height stacks-block-height)
    )
    (asserts! (is-authorized-admin) err-unauthorized)
    (asserts! (is-none (map-get? assets { asset-id: asset-id })) err-already-exists)
    (asserts! (> value u0) err-invalid-value)
    
    (map-set assets
      { asset-id: asset-id }
      {
        name: name,
        category: category,
        value: value,
        condition: condition,
        status: status-available,
        owner: contract-owner,
        registered-at: current-height,
        last-updated: current-height,
        acquisition-date: acquisition-date,
        location: location
      }
    )
    
    (map-set ownership-records
      { owner: contract-owner, asset-id: asset-id }
      { owned-since: current-height }
    )
    
    (var-set asset-counter (+ (var-get asset-counter) u1))
    (var-set total-asset-value (+ (var-get total-asset-value) value))
    
    (ok true)
  )
)

;; Update asset information
(define-public (update-asset
  (asset-id (string-ascii 50))
  (name (string-utf8 100))
  (condition (string-ascii 20))
  (location (string-ascii 100))
)
  (let
    (
      (asset (unwrap! (map-get? assets { asset-id: asset-id }) err-not-found))
    )
    (asserts! (is-authorized-admin) err-unauthorized)
    
    (ok (map-set assets
      { asset-id: asset-id }
      (merge asset {
        name: name,
        condition: condition,
        location: location,
        last-updated: stacks-block-height
      })
    ))
  )
)

;; Update asset status
(define-public (update-asset-status
  (asset-id (string-ascii 50))
  (new-status (string-ascii 20))
)
  (let
    (
      (asset (unwrap! (map-get? assets { asset-id: asset-id }) err-not-found))
    )
    (asserts! (is-authorized-admin) err-unauthorized)
    
    (ok (map-set assets
      { asset-id: asset-id }
      (merge asset {
        status: new-status,
        last-updated: stacks-block-height
      })
    ))
  )
)

;; Transfer asset ownership
(define-public (transfer-asset
  (asset-id (string-ascii 50))
  (new-owner principal)
  (reason (string-utf8 200))
)
  (let
    (
      (asset (unwrap! (map-get? assets { asset-id: asset-id }) err-not-found))
      (current-owner (get owner asset))
      (history-sequence u0)
    )
    (asserts! (or (is-authorized-admin) (is-eq tx-sender current-owner)) err-unauthorized)
    
    ;; Record history
    (map-set asset-history
      { asset-id: asset-id, sequence: history-sequence }
      {
        previous-owner: current-owner,
        new-owner: new-owner,
        transfer-date: stacks-block-height,
        transfer-reason: reason
      }
    )
    
    ;; Update ownership
    (map-delete ownership-records { owner: current-owner, asset-id: asset-id })
    (map-set ownership-records
      { owner: new-owner, asset-id: asset-id }
      { owned-since: stacks-block-height }
    )
    
    ;; Update asset
    (ok (map-set assets
      { asset-id: asset-id }
      (merge asset {
        owner: new-owner,
        last-updated: stacks-block-height
      })
    ))
  )
)

;; Add asset metadata
(define-public (add-asset-metadata
  (asset-id (string-ascii 50))
  (serial-number (string-ascii 100))
  (manufacturer (string-utf8 100))
  (model (string-utf8 100))
  (purchase-order (string-ascii 50))
  (warranty-expiry uint)
  (notes (string-utf8 500))
)
  (begin
    (asserts! (is-authorized-admin) err-unauthorized)
    (asserts! (is-some (map-get? assets { asset-id: asset-id })) err-not-found)
    
    (ok (map-set asset-metadata
      { asset-id: asset-id }
      {
        serial-number: serial-number,
        manufacturer: manufacturer,
        model: model,
        purchase-order: purchase-order,
        warranty-expiry: warranty-expiry,
        notes: notes
      }
    ))
  )
)

;; Retire asset
(define-public (retire-asset (asset-id (string-ascii 50)))
  (let
    (
      (asset (unwrap! (map-get? assets { asset-id: asset-id }) err-not-found))
    )
    (asserts! (is-authorized-admin) err-unauthorized)
    (asserts! (is-eq (get status asset) status-available) err-invalid-asset)
    
    (var-set total-asset-value (- (var-get total-asset-value) (get value asset)))
    
    (ok (map-set assets
      { asset-id: asset-id }
      (merge asset {
        status: status-retired,
        last-updated: stacks-block-height
      })
    ))
  )
)

;; Read-only Functions

(define-read-only (get-asset (asset-id (string-ascii 50)))
  (ok (map-get? assets { asset-id: asset-id }))
)

(define-read-only (get-asset-metadata (asset-id (string-ascii 50)))
  (ok (map-get? asset-metadata { asset-id: asset-id }))
)

(define-read-only (get-asset-history (asset-id (string-ascii 50)) (sequence uint))
  (ok (map-get? asset-history { asset-id: asset-id, sequence: sequence }))
)

(define-read-only (get-ownership (owner principal) (asset-id (string-ascii 50)))
  (ok (map-get? ownership-records { owner: owner, asset-id: asset-id }))
)

(define-read-only (get-total-assets)
  (ok (var-get asset-counter))
)

(define-read-only (get-total-value)
  (ok (var-get total-asset-value))
)

(define-read-only (is-admin (admin principal))
  (ok (default-to false (get authorized (map-get? authorized-admins { admin: admin }))))
)

;; Private helper functions
(define-private (get-asset-history-count (asset-id (string-ascii 50)))
  ;; In a real implementation, this would track the history count
  ;; For now, returning a placeholder
  u0
)


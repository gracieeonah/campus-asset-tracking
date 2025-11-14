;; Campus Loan Management Contract
;; Tracks borrowing, returning, and approval of campus items

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-already-borrowed (err u203))
(define-constant err-invalid-loan (err u204))
(define-constant err-loan-not-approved (err u205))
(define-constant err-already-returned (err u206))
(define-constant err-overdue (err u207))
(define-constant err-invalid-duration (err u208))
(define-constant err-borrowing-limit-reached (err u209))

;; Data Variables
(define-data-var loan-id-counter uint u0)
(define-data-var total-active-loans uint u0)
(define-data-var max-borrowing-limit uint u5)
(define-data-var max-loan-duration uint u2592000) ;; 30 days in seconds

;; Loan status constants
(define-constant status-pending "pending")
(define-constant status-approved "approved")
(define-constant status-active "active")
(define-constant status-returned "returned")
(define-constant status-overdue "overdue")
(define-constant status-rejected "rejected")

;; Data Maps
(define-map loans
  { loan-id: uint }
  {
    asset-id: (string-ascii 50),
    borrower: principal,
    approver: (optional principal),
    loan-status: (string-ascii 20),
    requested-at: uint,
    approved-at: (optional uint),
    borrowed-at: (optional uint),
    due-date: uint,
    returned-at: (optional uint),
    duration: uint,
    purpose: (string-utf8 300),
    notes: (string-utf8 500)
  }
)

(define-map borrower-records
  { borrower: principal }
  {
    total-loans: uint,
    active-loans: uint,
    completed-loans: uint,
    overdue-count: uint,
    last-loan-date: uint
  }
)

(define-map asset-loan-history
  { asset-id: (string-ascii 50), sequence: uint }
  {
    loan-id: uint,
    borrower: principal,
    borrowed-at: uint,
    returned-at: (optional uint)
  }
)

(define-map authorized-approvers
  { approver: principal }
  { authorized: bool, authorized-at: uint }
)

(define-map loan-extensions
  { loan-id: uint, extension-number: uint }
  {
    extended-by: principal,
    extension-date: uint,
    previous-due-date: uint,
    new-due-date: uint,
    reason: (string-utf8 200)
  }
)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-authorized-approver)
  (or (is-contract-owner)
      (default-to false (get authorized (map-get? authorized-approvers { approver: tx-sender })))
  )
)

;; Public Functions

;; Add authorized approver
(define-public (add-approver (approver principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set authorized-approvers
      { approver: approver }
      { authorized: true, authorized-at: burn-block-height }
    ))
  )
)

;; Remove authorized approver
(define-public (remove-approver (approver principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-delete authorized-approvers { approver: approver }))
  )
)

;; Create loan request
(define-public (create-loan-request
  (asset-id (string-ascii 50))
  (duration uint)
  (purpose (string-utf8 300))
)
  (let
    (
      (new-loan-id (+ (var-get loan-id-counter) u1))
      (borrower-record (default-to
        { total-loans: u0, active-loans: u0, completed-loans: u0, overdue-count: u0, last-loan-date: u0 }
        (map-get? borrower-records { borrower: tx-sender })
      ))
    )
    (asserts! (<= duration (var-get max-loan-duration)) err-invalid-duration)
    (asserts! (< (get active-loans borrower-record) (var-get max-borrowing-limit)) err-borrowing-limit-reached)
    
    (map-set loans
      { loan-id: new-loan-id }
      {
        asset-id: asset-id,
        borrower: tx-sender,
        approver: none,
        loan-status: status-pending,
        requested-at: stacks-block-height,
        approved-at: none,
        borrowed-at: none,
        due-date: (+ stacks-block-height duration),
        returned-at: none,
        duration: duration,
        purpose: purpose,
        notes: u""
      }
    )
    
    (map-set borrower-records
      { borrower: tx-sender }
      (merge borrower-record {
        total-loans: (+ (get total-loans borrower-record) u1),
        active-loans: (+ (get active-loans borrower-record) u1),
        last-loan-date: stacks-block-height
      })
    )
    
    (var-set loan-id-counter new-loan-id)
    (var-set total-active-loans (+ (var-get total-active-loans) u1))
    
    (ok new-loan-id)
  )
)

;; Approve loan request
(define-public (approve-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
    )
    (asserts! (is-authorized-approver) err-unauthorized)
    (asserts! (is-eq (get loan-status loan) status-pending) err-invalid-loan)
    
    (ok (map-set loans
      { loan-id: loan-id }
      (merge loan {
        loan-status: status-approved,
        approver: (some tx-sender),
        approved-at: (some stacks-block-height)
      })
    ))
  )
)

;; Reject loan request
(define-public (reject-loan (loan-id uint) (reason (string-utf8 500)))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (borrower-record (unwrap! (map-get? borrower-records { borrower: (get borrower loan) }) err-not-found))
    )
    (asserts! (is-authorized-approver) err-unauthorized)
    (asserts! (is-eq (get loan-status loan) status-pending) err-invalid-loan)
    
    (map-set borrower-records
      { borrower: (get borrower loan) }
      (merge borrower-record {
        active-loans: (- (get active-loans borrower-record) u1)
      })
    )
    
    (var-set total-active-loans (- (var-get total-active-loans) u1))
    
    (ok (map-set loans
      { loan-id: loan-id }
      (merge loan {
        loan-status: status-rejected,
        notes: reason
      })
    ))
  )
)

;; Start loan (mark as active)
(define-public (start-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
    )
    (asserts! (is-authorized-approver) err-unauthorized)
    (asserts! (is-eq (get loan-status loan) status-approved) err-loan-not-approved)
    
    (ok (map-set loans
      { loan-id: loan-id }
      (merge loan {
        loan-status: status-active,
        borrowed-at: (some stacks-block-height)
      })
    ))
  )
)

;; Return borrowed item
(define-public (return-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (borrower-record (unwrap! (map-get? borrower-records { borrower: (get borrower loan) }) err-not-found))
      (is-overdue (> stacks-block-height (get due-date loan)))
    )
    (asserts! (or (is-eq tx-sender (get borrower loan)) (is-authorized-approver)) err-unauthorized)
    (asserts! (is-eq (get loan-status loan) status-active) err-invalid-loan)
    
    (map-set borrower-records
      { borrower: (get borrower loan) }
      (merge borrower-record {
        active-loans: (- (get active-loans borrower-record) u1),
        completed-loans: (+ (get completed-loans borrower-record) u1),
        overdue-count: (if is-overdue
          (+ (get overdue-count borrower-record) u1)
          (get overdue-count borrower-record)
        )
      })
    )
    
    (var-set total-active-loans (- (var-get total-active-loans) u1))
    
    (ok (map-set loans
      { loan-id: loan-id }
      (merge loan {
        loan-status: (if is-overdue status-overdue status-returned),
        returned-at: (some stacks-block-height)
      })
    ))
  )
)

;; Extend loan duration
(define-public (extend-loan
  (loan-id uint)
  (additional-duration uint)
  (reason (string-utf8 200))
)
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (current-due-date (get due-date loan))
      (new-due-date (+ current-due-date additional-duration))
    )
    (asserts! (is-authorized-approver) err-unauthorized)
    (asserts! (is-eq (get loan-status loan) status-active) err-invalid-loan)
    (asserts! (<= additional-duration (var-get max-loan-duration)) err-invalid-duration)
    
    (ok (map-set loans
      { loan-id: loan-id }
      (merge loan {
        due-date: new-due-date
      })
    ))
  )
)

;; Mark loan as overdue
(define-public (mark-overdue (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
    )
    (asserts! (is-authorized-approver) err-unauthorized)
    (asserts! (is-eq (get loan-status loan) status-active) err-invalid-loan)
    (asserts! (> stacks-block-height (get due-date loan)) err-invalid-loan)
    
    (ok (map-set loans
      { loan-id: loan-id }
      (merge loan {
        loan-status: status-overdue
      })
    ))
  )
)

;; Update max borrowing limit
(define-public (update-borrowing-limit (new-limit uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (var-set max-borrowing-limit new-limit))
  )
)

;; Update max loan duration
(define-public (update-max-duration (new-duration uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (var-set max-loan-duration new-duration))
  )
)

;; Read-only Functions

(define-read-only (get-loan (loan-id uint))
  (ok (map-get? loans { loan-id: loan-id }))
)

(define-read-only (get-borrower-record (borrower principal))
  (ok (map-get? borrower-records { borrower: borrower }))
)

(define-read-only (get-total-active-loans)
  (ok (var-get total-active-loans))
)

(define-read-only (get-max-borrowing-limit)
  (ok (var-get max-borrowing-limit))
)

(define-read-only (get-max-loan-duration)
  (ok (var-get max-loan-duration))
)

(define-read-only (is-approver (approver principal))
  (ok (default-to false (get authorized (map-get? authorized-approvers { approver: approver }))))
)

(define-read-only (is-loan-overdue (loan-id uint))
  (match (map-get? loans { loan-id: loan-id })
    loan (ok (and
      (is-eq (get loan-status loan) status-active)
      (> stacks-block-height (get due-date loan))
    ))
    (err err-not-found)
  )
)

(define-read-only (get-loan-count)
  (ok (var-get loan-id-counter))
)

;; Private helper functions
(define-private (can-borrow (borrower principal))
  (let
    (
      (record (default-to
        { total-loans: u0, active-loans: u0, completed-loans: u0, overdue-count: u0, last-loan-date: u0 }
        (map-get? borrower-records { borrower: borrower })
      ))
    )
    (< (get active-loans record) (var-get max-borrowing-limit))
  )
)

;; title: loan-management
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


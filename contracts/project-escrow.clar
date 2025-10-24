;; project-escrow
;; Manages milestone-based escrow payments for freelance projects

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-expired (err u107))
(define-constant err-not-expired (err u108))
(define-constant err-invalid-split (err u109))

;; Project status constants
(define-constant status-active u1)
(define-constant status-completed u2)
(define-constant status-disputed u3)
(define-constant status-cancelled u4)

;; Milestone status constants
(define-constant milestone-pending u1)
(define-constant milestone-submitted u2)
(define-constant milestone-approved u3)
(define-constant milestone-disputed u4)

;; Data Variables
(define-data-var project-nonce uint u0)
(define-data-var milestone-nonce uint u0)
(define-data-var review-period uint u144) ;; ~1 day in blocks

;; Data Maps
(define-map projects
  uint
  {
    client: principal,
    freelancer: principal,
    total-amount: uint,
    paid-amount: uint,
    status: uint,
    created-at: uint,
    dispute-arbitrator: (optional principal)
  }
)

(define-map milestones
  uint
  {
    project-id: uint,
    amount: uint,
    description: (string-ascii 256),
    status: uint,
    submitted-at: (optional uint),
    approved-at: (optional uint)
  }
)

(define-map project-milestones
  uint
  (list 20 uint)
)

(define-map escrow-balances
  uint
  uint
)

(define-map multi-party-splits
  uint
  (list 10 {recipient: principal, percentage: uint})
)

(define-map dispute-details
  uint
  {
    raised-by: principal,
    reason: (string-ascii 500),
    raised-at: uint,
    resolved: bool
  }
)

;; Private Functions
(define-private (calculate-split (split {recipient: principal, percentage: uint}) (total uint))
  (/ (* total (get percentage split)) u100)
)

;; Read-only Functions
(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones milestone-id)
)

(define-read-only (get-project-milestones (project-id uint))
  (default-to (list) (map-get? project-milestones project-id))
)

(define-read-only (get-escrow-balance (project-id uint))
  (default-to u0 (map-get? escrow-balances project-id))
)

(define-read-only (get-dispute (project-id uint))
  (map-get? dispute-details project-id)
)

(define-read-only (get-review-period)
  (var-get review-period)
)

(define-read-only (can-auto-approve (milestone-id uint))
  (match (map-get? milestones milestone-id)
    milestone
      (match (get submitted-at milestone)
        submitted-time
          (>= stacks-block-height (+ submitted-time (var-get review-period)))
        false)
    false)
)

;; Public Functions
(define-public (create-project (freelancer principal) (total-amount uint))
  (let
    (
      (project-id (+ (var-get project-nonce) u1))
    )
    (asserts! (> total-amount u0) err-invalid-amount)
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    (map-set projects project-id
      {
        client: tx-sender,
        freelancer: freelancer,
        total-amount: total-amount,
        paid-amount: u0,
        status: status-active,
        created-at: stacks-block-height,
        dispute-arbitrator: none
      }
    )
    (map-set escrow-balances project-id total-amount)
    (var-set project-nonce project-id)
    (ok project-id)
  )
)

(define-public (add-milestone (project-id uint) (amount uint) (description (string-ascii 256)))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (milestone-id (+ (var-get milestone-nonce) u1))
      (existing-milestones (default-to (list) (map-get? project-milestones project-id)))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (is-eq (get status project) status-active) err-invalid-status)
    (asserts! (> amount u0) err-invalid-amount)
    (map-set milestones milestone-id
      {
        project-id: project-id,
        amount: amount,
        description: description,
        status: milestone-pending,
        submitted-at: none,
        approved-at: none
      }
    )
    (map-set project-milestones project-id (unwrap-panic (as-max-len? (append existing-milestones milestone-id) u20)))
    (var-set milestone-nonce milestone-id)
    (ok milestone-id)
  )
)

(define-public (submit-milestone (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones milestone-id) err-not-found))
      (project (unwrap! (map-get? projects (get project-id milestone)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get freelancer project)) err-unauthorized)
    (asserts! (is-eq (get status milestone) milestone-pending) err-invalid-status)
    (map-set milestones milestone-id
      (merge milestone {
        status: milestone-submitted,
        submitted-at: (some stacks-block-height)
      })
    )
    (ok true)
  )
)

(define-public (approve-milestone (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones milestone-id) err-not-found))
      (project-id (get project-id milestone))
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (escrow-balance (unwrap! (map-get? escrow-balances project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (is-eq (get status milestone) milestone-submitted) err-invalid-status)
    (asserts! (>= escrow-balance (get amount milestone)) err-insufficient-funds)
    (try! (as-contract (stx-transfer? (get amount milestone) tx-sender (get freelancer project))))
    (map-set milestones milestone-id
      (merge milestone {
        status: milestone-approved,
        approved-at: (some stacks-block-height)
      })
    )
    (map-set escrow-balances project-id (- escrow-balance (get amount milestone)))
    (map-set projects project-id
      (merge project {
        paid-amount: (+ (get paid-amount project) (get amount milestone))
      })
    )
    (ok true)
  )
)

(define-public (auto-approve-milestone (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones milestone-id) err-not-found))
      (project-id (get project-id milestone))
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (escrow-balance (unwrap! (map-get? escrow-balances project-id) err-not-found))
    )
    (asserts! (can-auto-approve milestone-id) err-not-expired)
    (asserts! (is-eq (get status milestone) milestone-submitted) err-invalid-status)
    (asserts! (>= escrow-balance (get amount milestone)) err-insufficient-funds)
    (try! (as-contract (stx-transfer? (get amount milestone) tx-sender (get freelancer project))))
    (map-set milestones milestone-id
      (merge milestone {
        status: milestone-approved,
        approved-at: (some stacks-block-height)
      })
    )
    (map-set escrow-balances project-id (- escrow-balance (get amount milestone)))
    (map-set projects project-id
      (merge project {
        paid-amount: (+ (get paid-amount project) (get amount milestone))
      })
    )
    (ok true)
  )
)

(define-public (raise-dispute (project-id uint) (reason (string-ascii 500)))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get client project)) (is-eq tx-sender (get freelancer project))) err-unauthorized)
    (asserts! (is-eq (get status project) status-active) err-invalid-status)
    (map-set dispute-details project-id
      {
        raised-by: tx-sender,
        reason: reason,
        raised-at: stacks-block-height,
        resolved: false
      }
    )
    (map-set projects project-id
      (merge project { status: status-disputed })
    )
    (ok true)
  )
)

(define-public (resolve-dispute (project-id uint) (freelancer-amount uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (dispute (unwrap! (map-get? dispute-details project-id) err-not-found))
      (escrow-balance (unwrap! (map-get? escrow-balances project-id) err-not-found))
      (client-amount (- escrow-balance freelancer-amount))
    )
    (asserts! (is-eq (some tx-sender) (get dispute-arbitrator project)) err-unauthorized)
    (asserts! (is-eq (get status project) status-disputed) err-invalid-status)
    (asserts! (<= freelancer-amount escrow-balance) err-invalid-amount)
    (if (> freelancer-amount u0)
      (try! (as-contract (stx-transfer? freelancer-amount tx-sender (get freelancer project))))
      true
    )
    (if (> client-amount u0)
      (try! (as-contract (stx-transfer? client-amount tx-sender (get client project))))
      true
    )
    (map-set escrow-balances project-id u0)
    (map-set dispute-details project-id
      (merge dispute { resolved: true })
    )
    (map-set projects project-id
      (merge project {
        status: status-completed,
        paid-amount: (+ (get paid-amount project) freelancer-amount)
      })
    )
    (ok true)
  )
)

(define-public (set-arbitrator (project-id uint) (arbitrator principal))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (map-set projects project-id
      (merge project { dispute-arbitrator: (some arbitrator) })
    )
    (ok true)
  )
)

(define-public (cancel-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (escrow-balance (unwrap! (map-get? escrow-balances project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (is-eq (get status project) status-active) err-invalid-status)
    (if (> escrow-balance u0)
      (try! (as-contract (stx-transfer? escrow-balance tx-sender (get client project))))
      true
    )
    (map-set escrow-balances project-id u0)
    (map-set projects project-id
      (merge project { status: status-cancelled })
    )
    (ok true)
  )
)

(define-public (set-review-period (new-period uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set review-period new-period)
    (ok true)
  )
)

(define-public (setup-multi-party (project-id uint) (splits (list 10 {recipient: principal, percentage: uint})))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (total-percentage (fold + (map get-percentage splits) u0))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (is-eq total-percentage u100) err-invalid-split)
    (map-set multi-party-splits project-id splits)
    (ok true)
  )
)

(define-private (get-percentage (split {recipient: principal, percentage: uint}))
  (get percentage split)
)

;; title: project-escrow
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


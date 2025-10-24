;; reputation-engine
;; Manages reputation scores and reviews for freelancers and clients

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-already-reviewed (err u203))
(define-constant err-invalid-rating (err u204))
(define-constant err-invalid-project (err u205))
(define-constant err-self-review (err u206))
(define-constant err-duplicate-endorsement (err u207))

;; Rating constants
(define-constant min-rating u1)
(define-constant max-rating u5)

;; Weight constants for reputation calculation
(define-constant recent-project-weight u70)
(define-constant older-project-weight u30)
(define-constant recency-threshold u4320) ;; ~30 days in blocks

;; Data Variables
(define-data-var review-nonce uint u0)
(define-data-var endorsement-nonce uint u0)

;; Data Maps
(define-map user-profiles
  principal
  {
    total-projects: uint,
    completed-projects: uint,
    total-earnings: uint,
    reputation-score: uint,
    last-active: uint,
    account-created: uint
  }
)

(define-map project-reviews
  {project-id: uint, reviewer: principal}
  {
    review-id: uint,
    reviewee: principal,
    rating: uint,
    comment: (string-ascii 500),
    quality-score: uint,
    timeline-score: uint,
    communication-score: uint,
    created-at: uint
  }
)

(define-map user-reviews
  principal
  (list 50 uint)
)

(define-map skill-endorsements
  {user: principal, skill: (string-ascii 50)}
  {
    endorsement-count: uint,
    verified-count: uint,
    last-endorsed: uint
  }
)

(define-map endorsement-records
  uint
  {
    endorser: principal,
    endorsee: principal,
    skill: (string-ascii 50),
    project-id: (optional uint),
    verified: bool,
    created-at: uint
  }
)

(define-map project-outcomes
  uint
  {
    freelancer: principal,
    client: principal,
    completed: bool,
    on-time: bool,
    quality-rating: uint,
    completed-at: uint
  }
)

(define-map portfolio-items
  {user: principal, project-id: uint}
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    client-approved: bool,
    added-at: uint
  }
)

(define-map reputation-flags
  principal
  {
    suspicious-activity: bool,
    fake-review-count: uint,
    last-flagged: uint
  }
)

;; Private Functions
(define-private (calculate-weighted-score (reviews (list 50 uint)) (user principal))
  (let
    (
      (profile (default-to 
        {total-projects: u0, completed-projects: u0, total-earnings: u0, reputation-score: u0, last-active: u0, account-created: u0}
        (map-get? user-profiles user)))
    )
    (if (is-eq (len reviews) u0)
      u0
      (/ (fold + (map get-review-rating reviews) u0) (len reviews))
    )
  )
)

(define-private (get-review-rating (review-id uint))
  u5 ;; Simplified - would fetch actual rating in full implementation
)

(define-private (is-recent-project (block-height-created uint))
  (< (- stacks-block-height block-height-created) recency-threshold)
)

;; Read-only Functions
(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles user)
)

(define-read-only (get-review (project-id uint) (reviewer principal))
  (map-get? project-reviews {project-id: project-id, reviewer: reviewer})
)

(define-read-only (get-user-reviews (user principal))
  (default-to (list) (map-get? user-reviews user))
)

(define-read-only (get-skill-endorsement (user principal) (skill (string-ascii 50)))
  (map-get? skill-endorsements {user: user, skill: skill})
)

(define-read-only (get-endorsement (endorsement-id uint))
  (map-get? endorsement-records endorsement-id)
)

(define-read-only (get-project-outcome (project-id uint))
  (map-get? project-outcomes project-id)
)

(define-read-only (get-portfolio-item (user principal) (project-id uint))
  (map-get? portfolio-items {user: user, project-id: project-id})
)

(define-read-only (get-reputation-flags (user principal))
  (map-get? reputation-flags user)
)

(define-read-only (calculate-reputation-score (user principal))
  (let
    (
      (profile (unwrap! (map-get? user-profiles user) (err err-not-found)))
      (reviews (default-to (list) (map-get? user-reviews user)))
      (completion-rate (if (> (get total-projects profile) u0)
        (/ (* (get completed-projects profile) u100) (get total-projects profile))
        u0))
    )
    (ok (/ (+ completion-rate (* (len reviews) u10)) u2))
  )
)

;; Public Functions
(define-public (create-profile)
  (begin
    (asserts! (is-none (map-get? user-profiles tx-sender)) err-unauthorized)
    (map-set user-profiles tx-sender
      {
        total-projects: u0,
        completed-projects: u0,
        total-earnings: u0,
        reputation-score: u0,
        last-active: stacks-block-height,
        account-created: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (submit-review 
  (project-id uint) 
  (reviewee principal) 
  (rating uint) 
  (comment (string-ascii 500))
  (quality-score uint)
  (timeline-score uint)
  (communication-score uint))
  (let
    (
      (review-id (+ (var-get review-nonce) u1))
      (existing-reviews (default-to (list) (map-get? user-reviews reviewee)))
    )
    (asserts! (not (is-eq tx-sender reviewee)) err-self-review)
    (asserts! (and (>= rating min-rating) (<= rating max-rating)) err-invalid-rating)
    (asserts! (and (>= quality-score min-rating) (<= quality-score max-rating)) err-invalid-rating)
    (asserts! (and (>= timeline-score min-rating) (<= timeline-score max-rating)) err-invalid-rating)
    (asserts! (and (>= communication-score min-rating) (<= communication-score max-rating)) err-invalid-rating)
    (asserts! (is-none (map-get? project-reviews {project-id: project-id, reviewer: tx-sender})) err-already-reviewed)
    (map-set project-reviews {project-id: project-id, reviewer: tx-sender}
      {
        review-id: review-id,
        reviewee: reviewee,
        rating: rating,
        comment: comment,
        quality-score: quality-score,
        timeline-score: timeline-score,
        communication-score: communication-score,
        created-at: stacks-block-height
      }
    )
    (map-set user-reviews reviewee (unwrap-panic (as-max-len? (append existing-reviews review-id) u50)))
    (var-set review-nonce review-id)
    (try! (update-reputation-score reviewee))
    (ok review-id)
  )
)

(define-public (record-project-outcome 
  (project-id uint)
  (freelancer principal)
  (client principal)
  (completed bool)
  (on-time bool)
  (quality-rating uint))
  (let
    (
      (result (update-project-stats freelancer completed))
    )
    (asserts! (and (>= quality-rating min-rating) (<= quality-rating max-rating)) err-invalid-rating)
    (map-set project-outcomes project-id
      {
        freelancer: freelancer,
        client: client,
        completed: completed,
        on-time: on-time,
        quality-rating: quality-rating,
        completed-at: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (endorse-skill (endorsee principal) (skill (string-ascii 50)) (project-id (optional uint)))
  (let
    (
      (endorsement-id (+ (var-get endorsement-nonce) u1))
      (existing-endorsement (map-get? skill-endorsements {user: endorsee, skill: skill}))
      (verified (is-some project-id))
    )
    (asserts! (not (is-eq tx-sender endorsee)) err-self-review)
    (map-set endorsement-records endorsement-id
      {
        endorser: tx-sender,
        endorsee: endorsee,
        skill: skill,
        project-id: project-id,
        verified: verified,
        created-at: stacks-block-height
      }
    )
    (match existing-endorsement
      current-endorsement
        (map-set skill-endorsements {user: endorsee, skill: skill}
          {
            endorsement-count: (+ (get endorsement-count current-endorsement) u1),
            verified-count: (if verified (+ (get verified-count current-endorsement) u1) (get verified-count current-endorsement)),
            last-endorsed: stacks-block-height
          }
        )
        (map-set skill-endorsements {user: endorsee, skill: skill}
          {
            endorsement-count: u1,
            verified-count: (if verified u1 u0),
            last-endorsed: stacks-block-height
          }
        )
    )
    (var-set endorsement-nonce endorsement-id)
    (ok endorsement-id)
  )
)

(define-public (add-portfolio-item 
  (project-id uint)
  (title (string-ascii 100))
  (description (string-ascii 500))
  (client-approved bool))
  (begin
    (map-set portfolio-items {user: tx-sender, project-id: project-id}
      {
        title: title,
        description: description,
        client-approved: client-approved,
        added-at: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (approve-portfolio-item (user principal) (project-id uint))
  (let
    (
      (item (unwrap! (map-get? portfolio-items {user: user, project-id: project-id}) err-not-found))
    )
    (map-set portfolio-items {user: user, project-id: project-id}
      (merge item {client-approved: true})
    )
    (ok true)
  )
)

(define-public (flag-suspicious-activity (user principal) (reason (string-ascii 200)))
  (let
    (
      (existing-flags (map-get? reputation-flags user))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match existing-flags
      current-flags
        (map-set reputation-flags user
          {
            suspicious-activity: true,
            fake-review-count: (+ (get fake-review-count current-flags) u1),
            last-flagged: stacks-block-height
          }
        )
        (map-set reputation-flags user
          {
            suspicious-activity: true,
            fake-review-count: u1,
            last-flagged: stacks-block-height
          }
        )
    )
    (ok true)
  )
)

(define-public (clear-flags (user principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set reputation-flags user
      {
        suspicious-activity: false,
        fake-review-count: u0,
        last-flagged: u0
      }
    )
    (ok true)
  )
)

(define-public (update-reputation-score (user principal))
  (let
    (
      (profile (unwrap! (map-get? user-profiles user) err-not-found))
      (reviews (default-to (list) (map-get? user-reviews user)))
      (base-score (if (> (len reviews) u0)
        (/ (fold + (map get-review-rating reviews) u0) (len reviews))
        u50))
      (completion-bonus (if (> (get total-projects profile) u0)
        (/ (* (get completed-projects profile) u20) (get total-projects profile))
        u0))
      (new-score (+ base-score completion-bonus))
    )
    (map-set user-profiles user
      (merge profile {
        reputation-score: new-score,
        last-active: stacks-block-height
      })
    )
    (ok new-score)
  )
)

(define-public (update-project-stats (user principal) (completed bool))
  (let
    (
      (profile (default-to
        {total-projects: u0, completed-projects: u0, total-earnings: u0, reputation-score: u0, last-active: u0, account-created: stacks-block-height}
        (map-get? user-profiles user)))
    )
    (map-set user-profiles user
      {
        total-projects: (+ (get total-projects profile) u1),
        completed-projects: (if completed (+ (get completed-projects profile) u1) (get completed-projects profile)),
        total-earnings: (get total-earnings profile),
        reputation-score: (get reputation-score profile),
        last-active: stacks-block-height,
        account-created: (get account-created profile)
      }
    )
    (ok true)
  )
)

(define-public (update-earnings (user principal) (amount uint))
  (let
    (
      (profile (unwrap! (map-get? user-profiles user) err-not-found))
    )
    (map-set user-profiles user
      (merge profile {
        total-earnings: (+ (get total-earnings profile) amount),
        last-active: stacks-block-height
      })
    )
    (ok true)
  )
)

;; title: reputation-engine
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


;; WorkDAO - Blockchain Workforce DAO
;; A decentralized platform for freelancer collaboration

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-expired (err u106))
(define-constant err-invalid-params (err u107))
(define-constant err-dispute-active (err u108))
(define-constant err-already-voted (err u109))

;; Job status codes
(define-constant status-open u1)
(define-constant status-in-progress u2)
(define-constant status-completed u3)
(define-constant status-disputed u4)
(define-constant status-cancelled u5)

;; Proposal status
(define-constant proposal-pending u1)
(define-constant proposal-accepted u2)
(define-constant proposal-rejected u3)

;; Data Variables
(define-data-var next-job-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var next-dispute-id uint u1)
(define-data-var platform-fee-percent uint u5) ;; 5% platform fee
(define-data-var min-dispute-votes uint u3)

;; Data Maps
(define-map jobs
  uint
  {
    client: principal,
    title: (string-ascii 200),
    budget: uint,
    deadline: uint,
    status: uint,
    freelancer: (optional principal),
    created-at: uint,
    completed-at: (optional uint)
  }
)

(define-map proposals
  uint
  {
    job-id: uint,
    freelancer: principal,
    proposed-amount: uint,
    delivery-time: uint,
    description: (string-ascii 500),
    status: uint,
    created-at: uint
  }
)

(define-map escrows
  uint
  {
    job-id: uint,
    amount: uint,
    released: bool,
    released-at: (optional uint)
  }
)

(define-map milestones
  { job-id: uint, milestone-id: uint }
  {
    description: (string-ascii 200),
    payment-percent: uint,
    completed: bool,
    completed-at: (optional uint)
  }
)

(define-map disputes
  uint
  {
    job-id: uint,
    raised-by: principal,
    reason: (string-ascii 500),
    status: uint,
    votes-for-client: uint,
    votes-for-freelancer: uint,
    created-at: uint,
    resolved-at: (optional uint)
  }
)

(define-map dispute-votes
  { dispute-id: uint, voter: principal }
  { vote-for-client: bool }
)

(define-map user-profiles
  principal
  {
    total-jobs: uint,
    completed-jobs: uint,
    total-earned: uint,
    total-spent: uint,
    rating-sum: uint,
    rating-count: uint,
    joined-at: uint
  }
)

(define-map user-ratings
  { job-id: uint, rater: principal }
  { rating: uint, comment: (string-ascii 200) }
)

(define-map job-proposals
  { job-id: uint, proposal-id: uint }
  bool
)

;; Private Functions

(define-private (calculate-fee (amount uint))
  (/ (* amount (var-get platform-fee-percent)) u100)
)

(define-private (calculate-net-amount (amount uint))
  (- amount (calculate-fee amount))
)

(define-private (get-current-block-height)
  stacks-block-height
)

(define-private (is-job-client (job-id uint) (caller principal))
  (match (map-get? jobs job-id)
    job (is-eq (get client job) caller)
    false
  )
)

(define-private (is-job-freelancer (job-id uint) (caller principal))
  (match (map-get? jobs job-id)
    job (match (get freelancer job)
      freelancer-addr (is-eq freelancer-addr caller)
      false
    )
    false
  )
)

(define-private (init-user-profile (user principal))
  (if (is-none (map-get? user-profiles user))
    (map-set user-profiles user {
      total-jobs: u0,
      completed-jobs: u0,
      total-earned: u0,
      total-spent: u0,
      rating-sum: u0,
      rating-count: u0,
      joined-at: (get-current-block-height)
    })
    true
  )
)

;; Public Functions

;; Create a new job posting
(define-public (create-job (title (string-ascii 200)) (budget uint) (deadline uint))
  (let
    (
      (job-id (var-get next-job-id))
      (caller tx-sender)
    )
    (asserts! (> budget u0) err-invalid-params)
    (asserts! (> deadline (get-current-block-height)) err-invalid-params)
    
    (init-user-profile caller)
    
    (map-set jobs job-id {
      client: caller,
      title: title,
      budget: budget,
      deadline: deadline,
      status: status-open,
      freelancer: none,
      created-at: (get-current-block-height),
      completed-at: none
    })
    
    (var-set next-job-id (+ job-id u1))
    (ok job-id)
  )
)

;; Submit a proposal for a job
(define-public (submit-proposal (job-id uint) (proposed-amount uint) (delivery-time uint) (description (string-ascii 500)))
  (let
    (
      (proposal-id (var-get next-proposal-id))
      (caller tx-sender)
      (job (unwrap! (map-get? jobs job-id) err-not-found))
    )
    (asserts! (is-eq (get status job) status-open) err-invalid-status)
    (asserts! (> proposed-amount u0) err-invalid-params)
    (asserts! (> delivery-time u0) err-invalid-params)
    (asserts! (not (is-eq caller (get client job))) err-unauthorized)
    
    (init-user-profile caller)
    
    (map-set proposals proposal-id {
      job-id: job-id,
      freelancer: caller,
      proposed-amount: proposed-amount,
      delivery-time: delivery-time,
      description: description,
      status: proposal-pending,
      created-at: (get-current-block-height)
    })
    
    (map-set job-proposals { job-id: job-id, proposal-id: proposal-id } true)
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

;; Accept a proposal and move job to in-progress
(define-public (accept-proposal (job-id uint) (proposal-id uint))
  (let
    (
      (caller tx-sender)
      (job (unwrap! (map-get? jobs job-id) err-not-found))
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (escrow-amount (get proposed-amount proposal))
    )
    (asserts! (is-eq caller (get client job)) err-unauthorized)
    (asserts! (is-eq (get status job) status-open) err-invalid-status)
    (asserts! (is-eq (get job-id proposal) job-id) err-invalid-params)
    (asserts! (is-eq (get status proposal) proposal-pending) err-invalid-status)
    
    ;; Transfer funds to escrow (contract)
    (try! (stx-transfer? escrow-amount caller (as-contract tx-sender)))
    
    ;; Update job
    (map-set jobs job-id (merge job {
      status: status-in-progress,
      freelancer: (some (get freelancer proposal))
    }))
    
    ;; Update proposal
    (map-set proposals proposal-id (merge proposal {
      status: proposal-accepted
    }))
    
    ;; Create escrow record
    (map-set escrows job-id {
      job-id: job-id,
      amount: escrow-amount,
      released: false,
      released-at: none
    })
    
    (ok true)
  )
)

;; Create a milestone for a job
(define-public (create-milestone (job-id uint) (milestone-id uint) (description (string-ascii 200)) (payment-percent uint))
  (let
    (
      (caller tx-sender)
      (job (unwrap! (map-get? jobs job-id) err-not-found))
    )
    (asserts! (or (is-eq caller (get client job)) 
                  (match (get freelancer job)
                    freelancer-addr (is-eq caller freelancer-addr)
                    false
                  )) err-unauthorized)
    (asserts! (<= payment-percent u100) err-invalid-params)
    
    (map-set milestones { job-id: job-id, milestone-id: milestone-id } {
      description: description,
      payment-percent: payment-percent,
      completed: false,
      completed-at: none
    })
    
    (ok true)
  )
)

;; Mark milestone as completed
(define-public (complete-milestone (job-id uint) (milestone-id uint))
  (let
    (
      (caller tx-sender)
      (job (unwrap! (map-get? jobs job-id) err-not-found))
      (milestone (unwrap! (map-get? milestones { job-id: job-id, milestone-id: milestone-id }) err-not-found))
    )
    (asserts! (is-job-freelancer job-id caller) err-unauthorized)
    (asserts! (is-eq (get status job) status-in-progress) err-invalid-status)
    
    (map-set milestones { job-id: job-id, milestone-id: milestone-id } (merge milestone {
      completed: true,
      completed-at: (some (get-current-block-height))
    }))
    
    (ok true)
  )
)

;; Complete job and mark as done
(define-public (complete-job (job-id uint))
  (let
    (
      (caller tx-sender)
      (job (unwrap! (map-get? jobs job-id) err-not-found))
    )
    (asserts! (is-job-freelancer job-id caller) err-unauthorized)
    (asserts! (is-eq (get status job) status-in-progress) err-invalid-status)
    
    (map-set jobs job-id (merge job {
      status: status-completed,
      completed-at: (some (get-current-block-height))
    }))
    
    (ok true)
  )
)

;; Release payment to freelancer
(define-public (release-payment (job-id uint))
  (let
    (
      (caller tx-sender)
      (job (unwrap! (map-get? jobs job-id) err-not-found))
      (escrow (unwrap! (map-get? escrows job-id) err-not-found))
      (freelancer-addr (unwrap! (get freelancer job) err-not-found))
      (escrow-amount (get amount escrow))
      (platform-fee (calculate-fee escrow-amount))
      (net-amount (calculate-net-amount escrow-amount))
    )
    (asserts! (is-eq caller (get client job)) err-unauthorized)
    (asserts! (is-eq (get status job) status-completed) err-invalid-status)
    (asserts! (not (get released escrow)) err-invalid-status)
    
    ;; Transfer net amount to freelancer
    (try! (as-contract (stx-transfer? net-amount tx-sender freelancer-addr)))
    
    ;; Transfer platform fee to contract owner
    (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
    
    ;; Update escrow
    (map-set escrows job-id (merge escrow {
      released: true,
      released-at: (some (get-current-block-height))
    }))
    
    ;; Update user profiles
    (match (map-get? user-profiles freelancer-addr)
      profile (map-set user-profiles freelancer-addr (merge profile {
        completed-jobs: (+ (get completed-jobs profile) u1),
        total-earned: (+ (get total-earned profile) net-amount)
      }))
      true
    )
    
    (match (map-get? user-profiles (get client job))
      profile (map-set user-profiles (get client job) (merge profile {
        total-jobs: (+ (get total-jobs profile) u1),
        total-spent: (+ (get total-spent profile) escrow-amount)
      }))
      true
    )
    
    (ok true)
  )
)

;; Raise a dispute
(define-public (raise-dispute (job-id uint) (reason (string-ascii 500)))
  (let
    (
      (caller tx-sender)
      (job (unwrap! (map-get? jobs job-id) err-not-found))
      (dispute-id (var-get next-dispute-id))
    )
    (asserts! (or (is-job-client job-id caller) (is-job-freelancer job-id caller)) err-unauthorized)
    (asserts! (is-eq (get status job) status-in-progress) err-invalid-status)
    
    (map-set jobs job-id (merge job { status: status-disputed }))
    
    (map-set disputes dispute-id {
      job-id: job-id,
      raised-by: caller,
      reason: reason,
      status: status-open,
      votes-for-client: u0,
      votes-for-freelancer: u0,
      created-at: (get-current-block-height),
      resolved-at: none
    })
    
    (var-set next-dispute-id (+ dispute-id u1))
    (ok dispute-id)
  )
)

;; Vote on a dispute
(define-public (vote-on-dispute (dispute-id uint) (vote-for-client bool))
  (let
    (
      (caller tx-sender)
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
      (existing-vote (map-get? dispute-votes { dispute-id: dispute-id, voter: caller }))
    )
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (is-eq (get status dispute) status-open) err-invalid-status)
    
    (map-set dispute-votes { dispute-id: dispute-id, voter: caller } { vote-for-client: vote-for-client })
    
    (if vote-for-client
      (map-set disputes dispute-id (merge dispute {
        votes-for-client: (+ (get votes-for-client dispute) u1)
      }))
      (map-set disputes dispute-id (merge dispute {
        votes-for-freelancer: (+ (get votes-for-freelancer dispute) u1)
      }))
    )
    
    (ok true)
  )
)

;; Resolve a dispute
(define-public (resolve-dispute (dispute-id uint))
  (let
    (
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
      (job (unwrap! (map-get? jobs (get job-id dispute)) err-not-found))
      (escrow (unwrap! (map-get? escrows (get job-id dispute)) err-not-found))
      (total-votes (+ (get votes-for-client dispute) (get votes-for-freelancer dispute)))
      (freelancer-addr (unwrap! (get freelancer job) err-not-found))
    )
    (asserts! (>= total-votes (var-get min-dispute-votes)) err-invalid-params)
    (asserts! (is-eq (get status dispute) status-open) err-invalid-status)
    
    ;; Determine winner and transfer funds
    (if (> (get votes-for-client dispute) (get votes-for-freelancer dispute))
      ;; Client wins - return funds to client
      (begin
        (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get client job))))
        (map-set jobs (get job-id dispute) (merge job { status: status-cancelled }))
      )
      ;; Freelancer wins - pay freelancer
      (begin
        (let ((net-amount (calculate-net-amount (get amount escrow)))
              (platform-fee (calculate-fee (get amount escrow))))
          (try! (as-contract (stx-transfer? net-amount tx-sender freelancer-addr)))
          (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
          (map-set jobs (get job-id dispute) (merge job { status: status-completed }))
        )
      )
    )
    
    (map-set escrows (get job-id dispute) (merge escrow {
      released: true,
      released-at: (some (get-current-block-height))
    }))
    
    (map-set disputes dispute-id (merge dispute {
      status: status-completed,
      resolved-at: (some (get-current-block-height))
    }))
    
    (ok true)
  )
)

;; Rate a user after job completion
(define-public (rate-user (job-id uint) (rating uint) (comment (string-ascii 200)))
  (let
    (
      (caller tx-sender)
      (job (unwrap! (map-get? jobs job-id) err-not-found))
      (rated-user (if (is-eq caller (get client job))
                     (unwrap! (get freelancer job) err-not-found)
                     (get client job)))
    )
    (asserts! (or (is-job-client job-id caller) (is-job-freelancer job-id caller)) err-unauthorized)
    (asserts! (is-eq (get status job) status-completed) err-invalid-status)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-params)
    
    (map-set user-ratings { job-id: job-id, rater: caller } {
      rating: rating,
      comment: comment
    })
    
    (match (map-get? user-profiles rated-user)
      profile (map-set user-profiles rated-user (merge profile {
        rating-sum: (+ (get rating-sum profile) rating),
        rating-count: (+ (get rating-count profile) u1)
      }))
      true
    )
    
    (ok true)
  )
)

;; Cancel a job (only if still open)
(define-public (cancel-job (job-id uint))
  (let
    (
      (caller tx-sender)
      (job (unwrap! (map-get? jobs job-id) err-not-found))
    )
    (asserts! (is-eq caller (get client job)) err-unauthorized)
    (asserts! (is-eq (get status job) status-open) err-invalid-status)
    
    (map-set jobs job-id (merge job { status: status-cancelled }))
    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-job (job-id uint))
  (ok (map-get? jobs job-id))
)

(define-read-only (get-proposal (proposal-id uint))
  (ok (map-get? proposals proposal-id))
)

(define-read-only (get-escrow (job-id uint))
  (ok (map-get? escrows job-id))
)

(define-read-only (get-milestone (job-id uint) (milestone-id uint))
  (ok (map-get? milestones { job-id: job-id, milestone-id: milestone-id }))
)

(define-read-only (get-dispute (dispute-id uint))
  (ok (map-get? disputes dispute-id))
)

(define-read-only (get-user-profile (user principal))
  (ok (map-get? user-profiles user))
)

(define-read-only (get-user-rating (job-id uint) (rater principal))
  (ok (map-get? user-ratings { job-id: job-id, rater: rater }))
)

(define-read-only (get-platform-fee-percent)
  (ok (var-get platform-fee-percent))
)

(define-read-only (calculate-platform-fee (amount uint))
  (ok (calculate-fee amount))
)

(define-read-only (get-user-average-rating (user principal))
  (match (map-get? user-profiles user)
    profile (if (> (get rating-count profile) u0)
               (ok (some (/ (get rating-sum profile) (get rating-count profile))))
               (ok none))
    (ok none)
  )
)

;; title: workdao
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


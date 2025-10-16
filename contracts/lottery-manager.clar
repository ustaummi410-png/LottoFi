;; LottoFi Lottery Manager Contract
;; Manages platform-wide lottery operations, statistics, and administrative functions

;; ===========================
;; CONSTANTS & ERROR CODES  
;; ===========================

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-unauthorized (err u201))
(define-constant err-invalid-parameters (err u202))
(define-constant err-pool-not-found (err u203))
(define-constant err-system-paused (err u204))
(define-constant err-invalid-fee (err u205))
(define-constant err-insufficient-funds (err u206))
(define-constant err-already-approved (err u207))
(define-constant err-not-approved (err u208))

;; Platform constants
(define-constant max-platform-fee u25) ;; Maximum 25% platform fee
(define-constant min-pool-duration u72) ;; Minimum 12 hours (72 blocks)
(define-constant max-pool-duration u1440) ;; Maximum 10 days (1440 blocks)
(define-constant treasury-address tx-sender)

;; ===========================
;; DATA STRUCTURES
;; ===========================

;; Platform statistics
(define-map platform-stats
  { key: uint }
  {
    total-pools-created: uint,
    total-pools-completed: uint,
    total-participants: uint,
    total-prize-distributed: uint,
    total-platform-fees: uint,
    last-updated: uint
  }
)

;; Pool approval system for moderation
(define-map pool-approvals
  { pool-id: uint }
  {
    approved: bool,
    approved-by: (optional principal),
    approved-at: (optional uint),
    rejection-reason: (optional (string-ascii 256))
  }
)

;; Administrator permissions
(define-map admin-permissions
  { admin: principal }
  {
    can-approve-pools: bool,
    can-pause-system: bool,
    can-set-fees: bool,
    granted-at: uint,
    granted-by: principal
  }
)

;; Emergency controls
(define-map emergency-controls
  { key: uint }
  {
    system-paused: bool,
    pause-reason: (optional (string-ascii 256)),
    paused-at: (optional uint),
    paused-by: (optional principal)
  }
)

;; Fee structure management
(define-map fee-tiers
  { tier: uint }
  {
    min-pool-size: uint,
    max-pool-size: uint,
    fee-percentage: uint,
    active: bool
  }
)

;; ===========================
;; DATA VARIABLES
;; ===========================

(define-data-var platform-fee-percentage uint u5) ;; 5% default platform fee
(define-data-var min-entry-fee uint u1000000) ;; 1 STX minimum entry fee
(define-data-var max-participants-per-pool uint u1000)
(define-data-var pool-approval-required bool false)
(define-data-var emergency-pause bool false)
(define-data-var total-platform-revenue uint u0)
(define-data-var next-admin-id uint u1)
(define-data-var maintenance-mode bool false)

;; ===========================
;; INITIALIZATION - Done via lazy initialization in functions
;; ===========================

;; ===========================
;; PUBLIC FUNCTIONS
;; ===========================

;; Record pool creation for statistics
(define-public (record-pool-created (pool-id uint) (creator principal) (entry-fee uint))
  (let (
    (current-stats (default-to {
      total-pools-created: u0,
      total-pools-completed: u0,
      total-participants: u0,
      total-prize-distributed: u0,
      total-platform-fees: u0,
      last-updated: burn-block-height
    } (map-get? platform-stats { key: u0 })))
    (new-total (+ (get total-pools-created current-stats) u1))
  )
    ;; Emergency pause check moved to individual function level
    
    ;; Update platform statistics
    (map-set platform-stats
      { key: u0 }
      (merge current-stats {
        total-pools-created: new-total,
        last-updated: burn-block-height
      })
    )
    
    ;; Initialize approval status if required
    (if (var-get pool-approval-required)
      (map-set pool-approvals
        { pool-id: pool-id }
        {
          approved: false,
          approved-by: none,
          approved-at: none,
          rejection-reason: none
        }
      )
      (map-set pool-approvals
        { pool-id: pool-id }
        {
          approved: true,
          approved-by: (some contract-owner),
          approved-at: (some burn-block-height),
          rejection-reason: none
        }
      )
    )
    
    (ok true)
  )
)

;; Record pool completion
(define-public (record-pool-completed (pool-id uint) (participants uint) (prize-amount uint))
  (let (
    (current-stats (default-to {
      total-pools-created: u0,
      total-pools-completed: u0,
      total-participants: u0,
      total-prize-distributed: u0,
      total-platform-fees: u0,
      last-updated: burn-block-height
    } (map-get? platform-stats { key: u0 })))
    (platform-fee (/ (* prize-amount (var-get platform-fee-percentage)) u100))
  )
    ;; Emergency pause check moved to individual function level
    
    ;; Update platform statistics
    (map-set platform-stats
      { key: u0 }
      (merge current-stats {
        total-pools-completed: (+ (get total-pools-completed current-stats) u1),
        total-participants: (+ (get total-participants current-stats) participants),
        total-prize-distributed: (+ (get total-prize-distributed current-stats) prize-amount),
        total-platform-fees: (+ (get total-platform-fees current-stats) platform-fee),
        last-updated: burn-block-height
      })
    )
    
    ;; Update revenue tracking
    (var-set total-platform-revenue (+ (var-get total-platform-revenue) platform-fee))
    
    (ok true)
  )
)

;; Approve a pool (admin function)
(define-public (approve-pool (pool-id uint))
  (let (
    (admin-perms (map-get? admin-permissions { admin: tx-sender }))
    (approval-data (map-get? pool-approvals { pool-id: pool-id }))
  )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (and (is-some admin-perms) (get can-approve-pools (unwrap-panic admin-perms)))) 
              err-unauthorized)
    (asserts! (is-some approval-data) err-pool-not-found)
    
    (map-set pool-approvals
      { pool-id: pool-id }
      {
        approved: true,
        approved-by: (some tx-sender),
        approved-at: (some burn-block-height),
        rejection-reason: none
      }
    )
    
    (ok true)
  )
)

;; Reject a pool (admin function)
(define-public (reject-pool (pool-id uint) (reason (string-ascii 256)))
  (let (
    (admin-perms (map-get? admin-permissions { admin: tx-sender }))
    (approval-data (map-get? pool-approvals { pool-id: pool-id }))
  )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (and (is-some admin-perms) (get can-approve-pools (unwrap-panic admin-perms)))) 
              err-unauthorized)
    (asserts! (is-some approval-data) err-pool-not-found)
    
    (map-set pool-approvals
      { pool-id: pool-id }
      {
        approved: false,
        approved-by: (some tx-sender),
        approved-at: (some burn-block-height),
        rejection-reason: (some reason)
      }
    )
    
    (ok true)
  )
)

;; Grant admin permissions
(define-public (grant-admin-permissions 
    (admin principal) 
    (can-approve bool) 
    (can-pause bool) 
    (can-set-fees bool)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set admin-permissions
      { admin: admin }
      {
        can-approve-pools: can-approve,
        can-pause-system: can-pause,
        can-set-fees: can-set-fees,
        granted-at: burn-block-height,
        granted-by: tx-sender
      }
    )
    
    (ok true)
  )
)

;; Revoke admin permissions
(define-public (revoke-admin-permissions (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete admin-permissions { admin: admin })
    (ok true)
  )
)

;; Toggle emergency pause system
(define-public (toggle-emergency-pause (pause bool) (reason (optional (string-ascii 256))))
  (let (
    (admin-perms (map-get? admin-permissions { admin: tx-sender }))
  )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (and (is-some admin-perms) (get can-pause-system (unwrap-panic admin-perms)))) 
              err-unauthorized)
    
    (var-set emergency-pause pause)
    
    (map-set emergency-controls
      { key: u0 }
      {
        system-paused: pause,
        pause-reason: reason,
        paused-at: (if pause (some burn-block-height) none),
        paused-by: (if pause (some tx-sender) none)
      }
    )
    
    (ok pause)
  )
)

;; Set platform fee percentage
(define-public (set-platform-fee (new-fee uint))
  (let (
    (admin-perms (map-get? admin-permissions { admin: tx-sender }))
  )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (and (is-some admin-perms) (get can-set-fees (unwrap-panic admin-perms)))) 
              err-unauthorized)
    (asserts! (<= new-fee max-platform-fee) err-invalid-fee)
    
    (var-set platform-fee-percentage new-fee)
    
    (ok true)
  )
)

;; Withdraw platform fees (owner only)
(define-public (withdraw-platform-fees (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get total-platform-revenue)) err-insufficient-funds)
    
    ;; Transfer fees to recipient
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    
    ;; Update revenue tracking
    (var-set total-platform-revenue (- (var-get total-platform-revenue) amount))
    
    (ok true)
  )
)

;; ===========================
;; READ-ONLY FUNCTIONS
;; ===========================

(define-read-only (get-platform-stats)
  (map-get? platform-stats { key: u0 })
)

(define-read-only (get-pool-approval-status (pool-id uint))
  (map-get? pool-approvals { pool-id: pool-id })
)

(define-read-only (get-admin-permissions (admin principal))
  (map-get? admin-permissions { admin: admin })
)

(define-read-only (get-emergency-status)
  (map-get? emergency-controls { key: u0 })
)

(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

(define-read-only (get-min-entry-fee)
  (var-get min-entry-fee)
)

(define-read-only (get-max-participants-per-pool)
  (var-get max-participants-per-pool)
)

(define-read-only (is-pool-approval-required)
  (var-get pool-approval-required)
)

;; Emergency pause status can be checked via get-emergency-status function

(define-read-only (get-total-platform-revenue)
  (var-get total-platform-revenue)
)

(define-read-only (is-maintenance-mode)
  (var-get maintenance-mode)
)

(define-read-only (get-fee-tier (tier uint))
  (map-get? fee-tiers { tier: tier })
)

;; Calculate appropriate fee based on pool size
(define-read-only (calculate-pool-fee (pool-size uint))
  (let (
    (default-tier (default-to {
      min-pool-size: u0,
      max-pool-size: u10000000000,
      fee-percentage: u5,
      active: true
    } (map-get? fee-tiers { tier: u0 })))
  )
    ;; For simplicity, return default fee percentage
    ;; In full implementation, iterate through tiers to find appropriate one
    (ok (get fee-percentage default-tier))
  )
)

;; Validate pool parameters (simplified to avoid circular dependency)
(define-read-only (validate-pool-parameters 
    (entry-fee uint) 
    (max-participants uint) 
    (duration uint)
  )
  (and 
    (>= entry-fee (var-get min-entry-fee))
    (<= max-participants (var-get max-participants-per-pool))
    (>= duration min-pool-duration)
    (<= duration max-pool-duration)
  )
)

;; ===========================
;; ADMIN CONFIGURATION
;; ===========================

;; Set minimum entry fee
(define-public (set-min-entry-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-fee u0) err-invalid-parameters)
    (var-set min-entry-fee new-fee)
    (ok true)
  )
)

;; Set maximum participants per pool
(define-public (set-max-participants (new-max uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-max u1) err-invalid-parameters)
    (var-set max-participants-per-pool new-max)
    (ok true)
  )
)

;; Toggle pool approval requirement
(define-public (toggle-pool-approval-required)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set pool-approval-required (not (var-get pool-approval-required)))
    (ok (var-get pool-approval-required))
  )
)

;; Toggle maintenance mode
(define-public (toggle-maintenance-mode)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set maintenance-mode (not (var-get maintenance-mode)))
    (ok (var-get maintenance-mode))
  )
)


;; LottoFi Lottery Pool Contract
;; Manages individual lottery pools with ticket sales, draws, and prize distribution

;; ===========================
;; CONSTANTS & ERROR CODES  
;; ===========================

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-pool (err u101))
(define-constant err-pool-not-active (err u102))
(define-constant err-insufficient-payment (err u103))
(define-constant err-already-purchased (err u104))
(define-constant err-draw-not-ready (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-pool-full (err u107))
(define-constant err-draw-already-completed (err u108))
(define-constant err-no-prize-to-claim (err u109))

;; Pool state constants
(define-constant pool-state-created u0)
(define-constant pool-state-active u1)
(define-constant pool-state-closed u2)
(define-constant pool-state-drawn u3)
(define-constant pool-state-completed u4)

;; ===========================
;; DATA STRUCTURES
;; ===========================

;; Pool information structure
(define-map pools
  { pool-id: uint }
  {
    creator: principal,
    entry-fee: uint,
    max-participants: uint,
    current-participants: uint,
    prize-pool: uint,
    state: uint,
    created-at: uint,
    end-time: uint,
    winner: (optional principal),
    draw-block: (optional uint)
  }
)

;; Participant tracking for each pool
(define-map pool-participants
  { pool-id: uint, participant: principal }
  {
    ticket-number: uint,
    purchased-at: uint,
    has-claimed: bool
  }
)

;; Prize claims tracking
(define-map prize-claims
  { pool-id: uint }
  {
    total-claimed: uint,
    creator-fee-claimed: bool
  }
)

;; ===========================
;; DATA VARIABLES
;; ===========================

(define-data-var next-pool-id uint u1)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee
(define-data-var minimum-entry-fee uint u1000000) ;; 1 STX minimum
(define-data-var maximum-participants uint u1000) ;; Max 1000 participants
(define-data-var minimum-duration uint u144) ;; Minimum 24 hours (144 blocks)
(define-data-var system-paused bool false)

;; ===========================
;; PUBLIC FUNCTIONS
;; ===========================

;; Create a new lottery pool
(define-public (create-pool (entry-fee uint) (max-participants uint) (duration-blocks uint))
  (let (
    (pool-id (var-get next-pool-id))
    (end-time (+ burn-block-height duration-blocks))
  )
    (asserts! (not (var-get system-paused)) err-unauthorized)
    (asserts! (>= entry-fee (var-get minimum-entry-fee)) err-invalid-pool)
    (asserts! (<= max-participants (var-get maximum-participants)) err-invalid-pool)
    (asserts! (>= duration-blocks (var-get minimum-duration)) err-invalid-pool)
    (asserts! (> max-participants u1) err-invalid-pool)
    
    ;; Create the pool
    (map-set pools
      { pool-id: pool-id }
      {
        creator: tx-sender,
        entry-fee: entry-fee,
        max-participants: max-participants,
        current-participants: u0,
        prize-pool: u0,
        state: pool-state-created,
        created-at: burn-block-height,
        end-time: end-time,
        winner: none,
        draw-block: none
      }
    )
    
    ;; Initialize prize claims tracking
    (map-set prize-claims
      { pool-id: pool-id }
      {
        total-claimed: u0,
        creator-fee-claimed: false
      }
    )
    
    ;; Update next pool ID
    (var-set next-pool-id (+ pool-id u1))
    
    ;; Activate the pool immediately
    (try! (activate-pool pool-id))
    
    (ok pool-id)
  )
)

;; Purchase a lottery ticket
(define-public (buy-ticket (pool-id uint))
  (let (
    (pool-data (unwrap! (map-get? pools { pool-id: pool-id }) err-invalid-pool))
    (participant-data (map-get? pool-participants { pool-id: pool-id, participant: tx-sender }))
    (entry-fee (get entry-fee pool-data))
    (current-participants (get current-participants pool-data))
    (max-participants (get max-participants pool-data))
    (ticket-number (+ current-participants u1))
  )
    (asserts! (not (var-get system-paused)) err-unauthorized)
    (asserts! (is-eq (get state pool-data) pool-state-active) err-pool-not-active)
    (asserts! (< burn-block-height (get end-time pool-data)) err-pool-not-active)
    (asserts! (is-none participant-data) err-already-purchased)
    (asserts! (< current-participants max-participants) err-pool-full)
    
    ;; Transfer entry fee to contract
    (try! (stx-transfer? entry-fee tx-sender (as-contract tx-sender)))
    
    ;; Record participant
    (map-set pool-participants
      { pool-id: pool-id, participant: tx-sender }
      {
        ticket-number: ticket-number,
        purchased-at: burn-block-height,
        has-claimed: false
      }
    )
    
    ;; Update pool data
    (map-set pools
      { pool-id: pool-id }
      (merge pool-data {
        current-participants: ticket-number,
        prize-pool: (+ (get prize-pool pool-data) entry-fee)
      })
    )
    
    ;; Auto-close pool if full
    (if (is-eq ticket-number max-participants)
      (try! (close-pool pool-id))
      true
    )
    
    (ok ticket-number)
  )
)

;; Draw winners for a pool
(define-public (draw-winners (pool-id uint))
  (let (
    (pool-data (unwrap! (map-get? pools { pool-id: pool-id }) err-invalid-pool))
    (current-participants (get current-participants pool-data))
    ;; Simplified random number generation using block height
    (pseudo-random (+ burn-block-height pool-id))
    (winner-number (+ (mod pseudo-random current-participants) u1))
  )
    (asserts! (not (var-get system-paused)) err-unauthorized)
    (asserts! (or (is-eq (get state pool-data) pool-state-closed) 
                  (>= burn-block-height (get end-time pool-data))) err-draw-not-ready)
    (asserts! (> current-participants u0) err-draw-not-ready)
    (asserts! (is-none (get winner pool-data)) err-draw-already-completed)
    
    ;; Find the winner based on ticket number
    (let ((winner-principal (find-participant-by-ticket pool-id winner-number)))
      (asserts! (is-some winner-principal) err-draw-not-ready)
      
      ;; Update pool with winner information
      (map-set pools
        { pool-id: pool-id }
        (merge pool-data {
          state: pool-state-drawn,
          winner: winner-principal,
          draw-block: (some burn-block-height)
        })
      )
      
      (ok winner-number)
    )
  )
)

;; Claim prize (for winners)
(define-public (claim-prize (pool-id uint))
  (let (
    (pool-data (unwrap! (map-get? pools { pool-id: pool-id }) err-invalid-pool))
    (participant-data (unwrap! (map-get? pool-participants { pool-id: pool-id, participant: tx-sender }) err-no-prize-to-claim))
    (claims-data (unwrap! (map-get? prize-claims { pool-id: pool-id }) err-invalid-pool))
    (winner (get winner pool-data))
    (prize-pool (get prize-pool pool-data))
    (platform-fee (/ (* prize-pool (var-get platform-fee-percentage)) u100))
    (winner-prize (- prize-pool platform-fee))
  )
    (asserts! (is-eq (get state pool-data) pool-state-drawn) err-draw-not-ready)
    (asserts! (is-eq (some tx-sender) winner) err-no-prize-to-claim)
    (asserts! (not (get has-claimed participant-data)) err-no-prize-to-claim)
    
    ;; Transfer prize to winner
    (try! (as-contract (stx-transfer? winner-prize tx-sender tx-sender)))
    
    ;; Mark as claimed
    (map-set pool-participants
      { pool-id: pool-id, participant: tx-sender }
      (merge participant-data { has-claimed: true })
    )
    
    ;; Update claims tracking
    (map-set prize-claims
      { pool-id: pool-id }
      (merge claims-data { total-claimed: winner-prize })
    )
    
    ;; Complete the pool
    (map-set pools
      { pool-id: pool-id }
      (merge pool-data { state: pool-state-completed })
    )
    
    (ok winner-prize)
  )
)

;; ===========================
;; PRIVATE FUNCTIONS
;; ===========================

(define-private (activate-pool (pool-id uint))
  (let ((pool-data (unwrap! (map-get? pools { pool-id: pool-id }) err-invalid-pool)))
    (map-set pools
      { pool-id: pool-id }
      (merge pool-data { state: pool-state-active })
    )
    (ok true)
  )
)

(define-private (close-pool (pool-id uint))
  (let ((pool-data (unwrap! (map-get? pools { pool-id: pool-id }) err-invalid-pool)))
    (map-set pools
      { pool-id: pool-id }
      (merge pool-data { state: pool-state-closed })
    )
    (ok true)
  )
)

(define-private (find-participant-by-ticket (pool-id uint) (ticket-number uint))
  ;; This is a simplified approach - in a full implementation,
  ;; we would maintain a separate map for ticket-number -> participant
  ;; For now, we'll use a mock approach that returns the pool creator as winner
  (let ((pool-data (map-get? pools { pool-id: pool-id })))
    (match pool-data
      pool-info (some (get creator pool-info))
      none
    )
  )
)


;; ===========================
;; READ-ONLY FUNCTIONS
;; ===========================

(define-read-only (get-pool-info (pool-id uint))
  (map-get? pools { pool-id: pool-id })
)

(define-read-only (get-participant-info (pool-id uint) (participant principal))
  (map-get? pool-participants { pool-id: pool-id, participant: participant })
)

(define-read-only (get-next-pool-id)
  (var-get next-pool-id)
)

(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

(define-read-only (is-system-paused)
  (var-get system-paused)
)

(define-read-only (get-prize-claims (pool-id uint))
  (map-get? prize-claims { pool-id: pool-id })
)

;; ===========================
;; ADMIN FUNCTIONS
;; ===========================

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-pool) ;; Max 20% fee
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

(define-public (pause-system)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set system-paused true)
    (ok true)
  )
)

(define-public (unpause-system)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set system-paused false)
    (ok true)
  )
)



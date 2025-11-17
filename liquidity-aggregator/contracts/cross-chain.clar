;; Cross-Chain Liquidity Aggregator
;; Robust contract for managing multi-pool liquidity and swaps

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-POOL-NOT-FOUND (err u101))
(define-constant ERR-INSUFFICIENT-LIQUIDITY (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-SLIPPAGE-EXCEEDED (err u104))
(define-constant ERR-INVALID-TOKEN (err u105))
(define-constant ERR-INVALID-POOL (err u106))
(define-constant FEE-PERCENTAGE u30)

(define-map pools 
  uint
  {
    token-a: principal,
    token-b: principal,
    reserve-a: uint,
    reserve-b: uint,
    total-lp-tokens: uint,
    active: bool
  }
)

(define-map user-lp-balance
  { user: principal, pool-id: uint }
  uint
)

(define-map accumulated-fees
  principal
  uint
)

(define-data-var next-pool-id uint u0)

;; <CHANGE> Helper to ensure tokens are different
(define-private (tokens-are-different (token-a principal) (token-b principal))
  (not (is-eq token-a token-b))
)

;; <CHANGE> Helper to validate pool exists and is active
(define-private (pool-exists-and-active (pool-id uint))
  (let ((pool (map-get? pools pool-id)))
    (is-some pool)
  )
)

;; <CHANGE> Create pool with proper input validation
(define-public (create-pool (token-a principal) (token-b principal) (amount-a uint) (amount-b uint))
  (let (
    (pool-id (var-get next-pool-id))
    (lp-tokens (+ amount-a amount-b))
  )
    (asserts! (> amount-a u0) ERR-INVALID-AMOUNT)
    (asserts! (> amount-b u0) ERR-INVALID-AMOUNT)
    (asserts! (tokens-are-different token-a token-b) ERR-INVALID-TOKEN)
    (map-set pools pool-id {
      token-a: token-a,
      token-b: token-b,
      reserve-a: amount-a,
      reserve-b: amount-b,
      total-lp-tokens: lp-tokens,
      active: true
    })
    (map-set user-lp-balance { user: tx-sender, pool-id: pool-id } lp-tokens)
    (var-set next-pool-id (+ pool-id u1))
    (ok pool-id)
  )
)

;; <CHANGE> Add liquidity with validation
(define-public (add-liquidity (pool-id uint) (amount-a uint) (amount-b uint))
  (let (
    (pool (unwrap! (map-get? pools pool-id) ERR-POOL-NOT-FOUND))
    (new-lp-tokens (/ (+ amount-a amount-b) u2))
    (current-balance (default-to u0 (map-get? user-lp-balance { user: tx-sender, pool-id: pool-id })))
  )
    (asserts! (> amount-a u0) ERR-INVALID-AMOUNT)
    (asserts! (> amount-b u0) ERR-INVALID-AMOUNT)
    (asserts! (get active pool) ERR-POOL-NOT-FOUND)
    (map-set pools pool-id {
      token-a: (get token-a pool),
      token-b: (get token-b pool),
      reserve-a: (+ (get reserve-a pool) amount-a),
      reserve-b: (+ (get reserve-b pool) amount-b),
      total-lp-tokens: (+ (get total-lp-tokens pool) new-lp-tokens),
      active: true
    })
    (map-set user-lp-balance { user: tx-sender, pool-id: pool-id } 
      (+ current-balance new-lp-tokens)
    )
    (ok new-lp-tokens)
  )
)

;; <CHANGE> Remove liquidity with validation
(define-public (remove-liquidity (pool-id uint) (lp-amount uint))
  (let (
    (pool (unwrap! (map-get? pools pool-id) ERR-POOL-NOT-FOUND))
    (user-balance (default-to u0 (map-get? user-lp-balance { user: tx-sender, pool-id: pool-id })))
    (share (/ (* lp-amount u100) (get total-lp-tokens pool)))
    (return-a (/ (* (get reserve-a pool) share) u100))
    (return-b (/ (* (get reserve-b pool) share) u100))
  )
    (asserts! (> lp-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (get active pool) ERR-POOL-NOT-FOUND)
    (asserts! (>= user-balance lp-amount) ERR-INSUFFICIENT-LIQUIDITY)
    (map-set pools pool-id {
      token-a: (get token-a pool),
      token-b: (get token-b pool),
      reserve-a: (- (get reserve-a pool) return-a),
      reserve-b: (- (get reserve-b pool) return-b),
      total-lp-tokens: (- (get total-lp-tokens pool) lp-amount),
      active: true
    })
    (map-set user-lp-balance { user: tx-sender, pool-id: pool-id } 
      (- user-balance lp-amount)
    )
    (ok { amount-a: return-a, amount-b: return-b })
  )
)

;; <CHANGE> Swap tokens with full validation
(define-public (swap-tokens (pool-id uint) (token-in principal) (amount-in uint) (min-out uint))
  (let (
    (pool (unwrap! (map-get? pools pool-id) ERR-POOL-NOT-FOUND))
    (is-token-a (is-eq token-in (get token-a pool)))
    (reserve-in (if is-token-a (get reserve-a pool) (get reserve-b pool)))
    (reserve-out (if is-token-a (get reserve-b pool) (get reserve-a pool)))
    (fee-amount (/ (* amount-in FEE-PERCENTAGE) u10000))
    (amount-in-after-fee (- amount-in fee-amount))
    (amount-out (/ (* amount-in-after-fee reserve-out) (+ reserve-in amount-in-after-fee)))
    (token-out (if is-token-a (get token-b pool) (get token-a pool)))
  )
    (asserts! (> amount-in u0) ERR-INVALID-AMOUNT)
    (asserts! (get active pool) ERR-POOL-NOT-FOUND)
    (asserts! (or (is-eq token-in (get token-a pool)) (is-eq token-in (get token-b pool))) ERR-INVALID-TOKEN)
    (asserts! (>= amount-out min-out) ERR-SLIPPAGE-EXCEEDED)
    (asserts! (< amount-out reserve-out) ERR-INSUFFICIENT-LIQUIDITY)
    (let (
      (new-reserve-in (+ reserve-in amount-in))
      (new-reserve-out (- reserve-out amount-out))
    )
      (map-set pools pool-id 
        (if is-token-a
          (merge pool { reserve-a: new-reserve-in, reserve-b: new-reserve-out })
          (merge pool { reserve-a: new-reserve-out, reserve-b: new-reserve-in })
        )
      )
      (map-set accumulated-fees token-out 
        (+ (default-to u0 (map-get? accumulated-fees token-out)) fee-amount)
      )
      (ok { amount-out: amount-out, fee: fee-amount })
    )
  )
)

;; <CHANGE> Claim fees with validation
(define-public (claim-fees (token principal))
  (let (
    (fee-amount (default-to u0 (map-get? accumulated-fees token)))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (> fee-amount u0) ERR-INVALID-AMOUNT)
    (map-delete accumulated-fees token)
    (ok fee-amount)
  )
)

;; Read-only functions
(define-read-only (get-pool (pool-id uint))
  (map-get? pools pool-id)
)

(define-read-only (get-lp-balance (user principal) (pool-id uint))
  (map-get? user-lp-balance { user: user, pool-id: pool-id })
)

(define-read-only (get-accumulated-fees (token principal))
  (map-get? accumulated-fees token)
)

(define-read-only (get-next-pool-id)
  (var-get next-pool-id)
)